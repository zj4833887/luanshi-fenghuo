"""Slice 6x3 actor sheets into transparent, baseline-aligned frames.

Two delivery styles land in ``art_incoming/``:

* grey studio sheets (TapNow), where the backdrop is a desaturated mid-grey;
* pure-white sheets, where the figure is painted straight onto white.

The white sheets are the tricky ones.  Weapons routinely cross the cell
border, so a naive per-cell crop decapitates the spear of frame 4 and glues it
onto frame 5.  Instead of cropping blindly, this tool:

1. keys out the backdrop with a border flood fill (auto-detects white vs grey);
2. erodes each row's foreground into solid "core" blobs (one per figure);
3. labels every foreground pixel by the nearest core, so a spear stays with
   the body that holds it even when it pokes into the next cell;
4. re-seats every frame on one baseline and one shared scale.

Output contracts (unchanged, the engine needs no edits):

* hero  -> ``assets/actors/heroes/<id>/<action>_strip.png`` plus
           ``<id>_<action>_NN.png``; cell 256x420, feet at y=392.
           Source row 0 = idle 6, row 1 = walk 6, row 2 = attack 6; the
           remaining skill/hit/death groups are derived from those frames.
* boss  -> ``assets/actors/bosses/<id>/<id>_NN.png`` (18 files, 768x768,
           feet at y=722) plus ``<id>_strip.png``.

Usage:
    python tools/slice_actor_sheets.py --dry-run
    python tools/slice_actor_sheets.py --hero zhangfei --hero huaxiong
    python tools/slice_actor_sheets.py --boss zhangjiao --boss yanliang
    python tools/slice_actor_sheets.py --jobs jobs.json
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
INCOMING_DIR = ROOT / "art_incoming"
HERO_DIR = ROOT / "assets" / "actors" / "heroes"
BOSS_DIR = ROOT / "assets" / "actors" / "bosses"
ENEMY_DIR = ROOT / "assets" / "actors"

COLS = 6
ROWS = 3

HERO_CELL = (256, 420)
HERO_FOOT_Y = 392
HERO_TOP_MARGIN = 24
HERO_SIDE_MARGIN = 6

# Grunts use the same 6x3 layout as the legacy TapNow strips, so they land in
# assets/actors/<id>.png as one 4608x420 sheet and need no loader changes.
ENEMY_CELL = (256, 420)
ENEMY_FOOT_Y = 392
ENEMY_TOP_MARGIN = 24
ENEMY_SIDE_MARGIN = 6

BOSS_CELL = (768, 768)
BOSS_FOOT_Y = 722
BOSS_TOP_MARGIN = 40
BOSS_SIDE_MARGIN = 20

# Hero source rows are six frames each; the loader wants 8/8/6 for the first
# three groups, so idle and walk are resampled up and attack is kept as-is.
HERO_SOURCE_ACTIONS = {0: "idle", 1: "walk", 2: "attack"}
HERO_ACTION_FRAMES = {
    "idle": 8,
    "walk": 8,
    "attack": 6,
    "skill": 10,
    "hit": 3,
    "death": 8,
}

# art_incoming file stem -> actor id.  Keep this explicit: the delivery uses
# Chinese names in some drops and the engine needs stable English ids.
HERO_SOURCES = {
    "zhangfei": "zhangfei.png",
    "huaxiong": "huaxiong.png",
}
BOSS_SOURCES = {
    "zhangjiao": "zhangjiao.png",
    "yanliang": "yanliang.png",
    "wenchou": "wenchou.png",
    "menghuo": "menghuo.png",
    "zhurong": "zhurong.png",
    "zhouyu": "zhouyu.png",
    "simayi": "simayi.png",
    "zuoci": "zuoci.png",
}

ENEMY_SOURCES = {
    "shield_yellow": "shield_yellow.png",
    "sorcerer_yellow": "sorcerer_yellow.png",
    "cavalry_yellow": "cavalry_yellow.png",
}


# ---------------------------------------------------------------------------
# backdrop keying
# ---------------------------------------------------------------------------
def _border_pixels(array: np.ndarray) -> np.ndarray:
    top = array[0, :, :]
    bottom = array[-1, :, :]
    left = array[:, 0, :]
    right = array[:, -1, :]
    return np.concatenate([top, bottom, left, right], axis=0)


def _is_white_backdrop(array: np.ndarray) -> bool:
    border = _border_pixels(array)
    minimum = border.min(axis=1)
    # A weapon tip can touch the canvas edge, so a single dark border pixel
    # must not veto the white-backdrop branch.  Judge by the bulk of the
    # border instead of its absolute minimum.
    return (
        float(np.median(minimum)) >= 238.0
        and float(np.percentile(minimum, 2)) >= 170.0
    )


def cut_background(
    cell: Image.Image,
    step: float = 4.0,
    min_luminance: float = 0.0,
    tolerance: float = 26.0,
) -> Image.Image:
    """Key out either a pure-white or a desaturated grey studio backdrop.

    White sheets are handled by a border flood fill with a tight threshold,
    which keeps silver blades and white robes because they are enclosed by
    darker outlines.  Grey sheets keep the original saturation+luminance gate.
    """
    rgb = cell.convert("RGB")
    array = np.asarray(rgb).astype(np.int16)
    height, width = array.shape[:2]

    if _is_white_backdrop(array):
        work = rgb.copy()
        # Flood from all four corners so a subject touching one edge cannot
        # block the whole backdrop.
        for seed in ((0, 0), (width - 1, 0), (0, height - 1), (width - 1, height - 1)):
            ImageDraw.floodfill(work, seed, (255, 0, 255), thresh=18)
        marked = np.asarray(work)
        removed = (
            (marked[:, :, 0] == 255)
            & (marked[:, :, 1] == 0)
            & (marked[:, :, 2] == 255)
        )
        # A pose that wraps an arm and a weapon around the backdrop leaves
        # enclosed white pockets the border fill cannot reach.  Real cloth is
        # never uniformly pure white once anti-aliased, so any pure-white blob
        # that is still pure white after eroding by 2px is backdrop.
        pure_white = (array[:, :, 0] == 255) & (array[:, :, 1] == 255) & (array[:, :, 2] == 255)
        pockets = pure_white & (~removed)
        labelled, boxes = _label_components(pockets)
        for root, box in boxes.items():
            if box[4] < 120:
                continue
            blob = labelled == root
            inner = _erode(blob, 2)
            if inner.any() and float(pure_white[inner].mean()) >= 0.985:
                removed |= blob
    else:
        saturation = array.max(axis=2) - array.min(axis=2)
        luminance = (
            0.299 * array[:, :, 0]
            + 0.587 * array[:, :, 1]
            + 0.114 * array[:, :, 2]
        )
        backdrop = (
            (saturation <= 14.0)
            & (luminance >= max(min_luminance, 70.0))
            & (luminance <= 200.0)
        )
        band = 30
        gutter = np.zeros((height, width), dtype=bool)
        gutter[:band, :] = True
        gutter[-band:, :] = True
        gutter[:, :band] = True
        gutter[:, -band:] = True
        backdrop |= gutter & (luminance >= 228.0)

        removed = np.zeros((height, width), dtype=bool)
        queue: deque[tuple[int, int]] = deque()

        def push(y: int, x: int) -> None:
            if removed[y, x] or not backdrop[y, x]:
                return
            removed[y, x] = True
            queue.append((y, x))

        for x in range(width):
            push(0, x)
            push(height - 1, x)
        for y in range(height):
            push(y, 0)
            push(y, width - 1)

        while queue:
            y, x = queue.popleft()
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if ny < 0 or nx < 0 or ny >= height or nx >= width:
                    continue
                push(ny, nx)

    alpha = np.where(removed, 0, 255).astype(np.uint8)
    alpha_image = Image.fromarray(alpha, mode="L")
    alpha_image = alpha_image.filter(ImageFilter.MinFilter(3))
    alpha_image = alpha_image.filter(ImageFilter.GaussianBlur(0.6))

    rgba = rgb.convert("RGBA")
    rgba.putalpha(alpha_image)
    return rgba


# ---------------------------------------------------------------------------
# body-core labelling
# ---------------------------------------------------------------------------
def _erode(mask: np.ndarray, radius: int) -> np.ndarray:
    out = mask.copy()
    for _ in range(radius):
        out = (
            out
            & np.roll(out, 1, 0)
            & np.roll(out, -1, 0)
            & np.roll(out, 1, 1)
            & np.roll(out, -1, 1)
        )
        out[0, :] = False
        out[-1, :] = False
        out[:, 0] = False
        out[:, -1] = False
    return out


def _row_runs(row: np.ndarray) -> list[tuple[int, int]]:
    idx = np.flatnonzero(row)
    if idx.size == 0:
        return []
    breaks = np.flatnonzero(np.diff(idx) > 1)
    starts = np.r_[idx[0], idx[breaks + 1]]
    ends = np.r_[idx[breaks], idx[-1]]
    return list(zip(starts.tolist(), ends.tolist()))


def _label_components(mask: np.ndarray) -> tuple[np.ndarray, dict[int, list[int]]]:
    parent: list[int] = []

    def find(a: int) -> int:
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    def union(a: int, b: int) -> None:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[rb] = ra

    prev: list[tuple[int, int, int]] = []
    rows: list[list[tuple[int, int, int]]] = []
    for y in range(mask.shape[0]):
        cur: list[tuple[int, int, int]] = []
        for start, end in _row_runs(mask[y]):
            rid = len(parent)
            parent.append(rid)
            for pstart, pend, pid in prev:
                if pstart <= end + 1 and start <= pend + 1:
                    union(rid, pid)
            cur.append((start, end, rid))
        rows.append(cur)
        prev = cur

    boxes: dict[int, list[int]] = {}
    for y, row in enumerate(rows):
        for start, end, rid in row:
            root = find(rid)
            box = boxes.get(root)
            if box is None:
                boxes[root] = [start, y, end, y, end - start + 1]
            else:
                box[0] = min(box[0], start)
                box[1] = min(box[1], y)
                box[2] = max(box[2], end)
                box[3] = max(box[3], y)
                box[4] += end - start + 1

    labelled = np.full(mask.shape, -1, dtype=np.int32)
    for y, row in enumerate(rows):
        for start, end, rid in row:
            labelled[y, start : end + 1] = find(rid)
    return labelled, boxes


def _assign_by_core(fg: np.ndarray, cores: list[np.ndarray],
                    free: bool = False) -> np.ndarray:
    """Multi-source BFS: every pixel joins the nearest core.

    All cores enter the queue together, so the first core to reach a pixel is
    the closest one.  ``free=True`` lets the flood cross empty space, which
    turns it into a Voronoi split: when weapons physically connect two poses,
    the shared blade is cut at the midline instead of being dragged to one
    side.  The caller intersects the result with the foreground mask.
    """
    label = np.full(fg.shape, -1, dtype=np.int16)
    queue: deque[tuple[int, int]] = deque()
    for index, core in enumerate(cores):
        ys, xs = np.where(core)
        label[ys, xs] = index
        queue.extend(zip(ys.tolist(), xs.tolist()))

    height, width = fg.shape
    while queue:
        y, x = queue.popleft()
        current = label[y, x]
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if ny < 0 or nx < 0 or ny >= height or nx >= width:
                continue
            if (not free and not fg[ny, nx]) or label[ny, nx] >= 0:
                continue
            label[ny, nx] = current
            queue.append((ny, nx))
    return label


def _close_gaps(mask: np.ndarray, gap: int) -> np.ndarray:
    out = mask.copy()
    if gap <= 0:
        return out
    idx = np.flatnonzero(mask)
    if idx.size == 0:
        return out
    for prev, cur in zip(idx[:-1], idx[1:]):
        if 1 < cur - prev <= gap:
            out[prev : cur + 1] = True
    return out


def _runs_in_band(band: np.ndarray, top_f: float, bottom_f: float,
                  width: int) -> list[tuple[int, int]]:
    height = band.shape[0]
    top = int(height * top_f)
    bottom = int(height * bottom_f)
    if bottom <= top:
        return []
    profile = band[top:bottom].sum(axis=0).astype(np.float32)
    kernel = max(9, int(round(width * 0.012)))
    if kernel % 2 == 0:
        kernel += 1
    smooth = np.convolve(profile, np.ones(kernel, dtype=np.float32) / kernel, mode="same")
    threshold = max(12.0, float(smooth.max()) * 0.22)
    on = _close_gaps(smooth > threshold, int(round(width * 0.012)))

    runs: list[tuple[int, int]] = []
    start: int | None = None
    for x, value in enumerate(on):
        if value and start is None:
            start = x
        elif not value and start is not None:
            runs.append((start, x - 1))
            start = None
    if start is not None:
        runs.append((start, width - 1))

    min_width = max(24, int(round(width * 0.045)))
    return [(a, b) for a, b in runs if b - a + 1 >= min_width]


# Bands are tried in order; the first one that yields exactly one run per
# figure wins.  Upper torso separates overhead weapons; lower legs separate
# figures whose arms nearly touch.
_BODY_BANDS = ((0.18, 0.62),)


def _detect_body_runs(band: np.ndarray) -> list[tuple[int, int]]:
    """Find one horizontal run per figure.

    The delivered sheets are not always an even 6-way split: a big weapon
    frame can push its neighbours aside (Zhang Fei's attack row has five
    poses, not six).  No single vertical band works for every sheet, so try a
    few and keep the one that reads exactly six bodies.  Feet are unreliable
    on their own because two feet read as two separate runs.
    """
    height, width = band.shape
    best: list[tuple[int, int]] = []
    for top_f, bottom_f in _BODY_BANDS:
        runs = _runs_in_band(band, top_f, bottom_f, width)
        if len(runs) == COLS:
            return runs
        if not best or abs(len(runs) - COLS) < abs(len(best) - COLS):
            best = runs
    return best


def _split_at_waist(band: np.ndarray, runs: list[tuple[int, int]]) -> list[tuple[int, int]]:
    """Split runs that hide two figures at the narrowest point of the legs.

    Two poses can lean into each other and merge into one run.  The gap
    between two pairs of legs is a sharp density dip (about a quarter of the
    normal width), so split there until the count matches.
    """
    height, width = band.shape
    profile = band[int(height * 0.55):int(height * 0.95)].sum(axis=0).astype(np.float32)
    split = list(runs)
    while len(split) < COLS:
        index = max(range(len(split)), key=lambda i: split[i][1] - split[i][0])
        start, end = split[index]
        span = end - start
        if span < width * 0.16:
            break
        lo = int(start + span * 0.30)
        hi = int(start + span * 0.70)
        if hi <= lo:
            break
        segment = profile[lo:hi]
        dip = float(segment.min())
        median = float(np.median(segment))
        if median <= 0.0 or dip > median * 0.55:
            break
        mid = lo + int(np.argmin(segment))
        split[index : index + 1] = [(start, mid), (mid + 1, end)]
    return split


def _core_band(band: np.ndarray) -> np.ndarray:
    """Lower-body slice used to seed the growth.

    Weapons are held at chest height or above, so the legs are the part of a
    figure that never picks up a neighbour's blade.
    """
    height = band.shape[0]
    top = int(height * 0.42)
    bottom = int(height * 0.86)
    if bottom <= top:
        return band
    core = np.zeros_like(band)
    core[top:bottom, :] = band[top:bottom, :]
    return core


def _merge_to_expected(runs: list[tuple[int, int]], expected: int) -> list[tuple[int, int]]:
    """Merge the closest neighbouring runs until the count matches.

    A pose that leans hard can split into two torso runs; merging the pair
    with the smallest gap restores one run per figure without inventing
    geometry.
    """
    merged = list(runs)
    while len(merged) > expected and len(merged) > 1:
        gaps = [merged[i + 1][0] - merged[i][1] for i in range(len(merged) - 1)]
        index = int(np.argmin(gaps))
        merged[index] = (merged[index][0], merged[index + 1][1])
        del merged[index + 1]
    return merged


def _split_wide_runs(runs: list[tuple[int, int]], expected: int,
                     cell_w: float, band: np.ndarray | None = None) -> list[tuple[int, int]]:
    """Split over-wide runs until the count matches.

    Two figures whose weapons touch can read as one torso run; split the
    widest run at its lowest-density column (the gap between two torsos).
    """
    split = list(runs)
    if not split:
        return split
    while len(split) < expected:
        index = max(range(len(split)), key=lambda i: split[i][1] - split[i][0])
        start, end = split[index]
        if end - start < cell_w * 0.55:
            break
        mid = (start + end) // 2
        if band is not None:
            height = band.shape[0]
            lo, hi = int(height * 0.18), int(height * 0.62)
            profile = band[lo:hi, start : end + 1].sum(axis=0).astype(np.float32)
            kernel = max(5, int(round(cell_w * 0.04)))
            if kernel % 2 == 0:
                kernel += 1
            smooth = np.convolve(profile, np.ones(kernel, dtype=np.float32) / kernel,
                                 mode="same")
            span = end - start
            low = max(int(span * 0.28), 1)
            high = min(int(span * 0.72), span - 1)
            if high > low:
                mid = start + low + int(np.argmin(smooth[low:high]))
        split[index : index + 1] = [(start, mid), (mid + 1, end)]
    return split


def _split_twin_peaks(runs: list[tuple[int, int]], band: np.ndarray,
                      cell_w: float) -> list[tuple[int, int]]:
    """Split a run that clearly holds two torsos joined by VFX.

    Zhu Rong's flame frames fuse two neighbouring poses into one foreground
    blob.  A genuinely single wide pose (Zhang Fei's final attack) has one
    torso peak, so only split when the smoothed torso profile shows two
    separate peaks with a real valley between them.
    """
    height = band.shape[0]
    lo, hi = int(height * 0.18), int(height * 0.62)
    out: list[tuple[int, int]] = []
    for start, end in runs:
        span = end - start
        if span < cell_w * 1.25:
            out.append((start, end))
            continue
        profile = band[lo:hi, start : end + 1].sum(axis=0).astype(np.float32)
        kernel = max(5, int(round(cell_w * 0.03)))
        if kernel % 2 == 0:
            kernel += 1
        smooth = np.convolve(profile, np.ones(kernel, dtype=np.float32) / kernel,
                             mode="same")
        on = smooth > float(smooth.max()) * 0.42
        segments: list[tuple[int, int]] = []
        index = 0
        while index < on.size:
            if on[index]:
                stop = index
                while stop + 1 < on.size and on[stop + 1]:
                    stop += 1
                segments.append((index, stop))
                index = stop + 1
            else:
                index += 1
        wide = [seg for seg in segments if seg[1] - seg[0] >= span * 0.22]
        if len(wide) != 2:
            out.append((start, end))
            continue
        valley = wide[0][1] + int(np.argmin(smooth[wide[0][1] : wide[1][0] + 1]))
        out.extend([(start, start + valley), (start + valley + 1, end)])
    return out


def _resample_frames(frames: list[dict], wanted: int) -> list[dict]:
    if not frames:
        return []
    if len(frames) == wanted:
        return frames
    if len(frames) > wanted:
        indices = np.linspace(0, len(frames) - 1, wanted).round().astype(int)
        return [frames[int(i)] for i in indices]
    out: list[dict] = []
    period = len(frames) * 2 - 2 if len(frames) > 1 else 1
    for index in range(wanted):
        phase = index % period if period else 0
        out.append(frames[phase if phase < len(frames) else period - phase])
    return out


def split_frames(
    rgba: Image.Image,
    cell_w: float,
    cell_h: float,
    top_margin: int,
    side_margin: int,
) -> list[dict]:
    """Return 18 frames in reading order, each already cropped to its body."""
    alpha = np.asarray(rgba.getchannel("A"))
    height, width = alpha.shape
    fg = alpha > 24

    frames: list[dict] = []
    for row in range(ROWS):
        row_top = int(round(row * cell_h))
        row_bottom = int(round((row + 1) * cell_h))
        band = np.zeros_like(fg)
        band[row_top:row_bottom, :] = fg[row_top:row_bottom, :]

        row_band = band[row_top:row_bottom, :]
        runs = _detect_body_runs(row_band)
        if len(runs) > COLS:
            runs = _merge_to_expected(runs, COLS)
        elif len(runs) < COLS:
            runs = _split_twin_peaks(runs, row_band, cell_w)
        if not runs:
            runs = [(int(round(col * cell_w)), int(round((col + 1) * cell_w)) - 1)
                    for col in range(COLS)]

        # Seed from the lower body only: weapons are held at chest height or
        # above, so legs never pick up a neighbour's blade.
        radius = max(8, int(round(cell_w * 0.035)))
        core = _erode(_core_band(row_band), radius)
        cores: list[np.ndarray] = []
        for start, end in runs:
            picked = np.zeros_like(core)
            picked[:, start : end + 1] = core[:, start : end + 1]
            if not picked.any():
                picked[:, start : end + 1] = row_band[:, start : end + 1]
            cores.append(picked)

        labels = _assign_by_core(row_band, cores, free=False)

        # Split the row between neighbouring torsos instead of using a fixed
        # overhang: a huge halberd may reach far past its own cell, and the
        # empty space until the next body belongs to it.
        edges = [0]
        for index in range(len(runs) - 1):
            edges.append((runs[index][1] + runs[index + 1][0]) // 2)
        edges.append(width)

        for col, (start, end) in enumerate(runs):
            limit_left = edges[col]
            limit_right = edges[col + 1]
            bounds = np.zeros_like(row_band)
            bounds[:, limit_left:limit_right] = True
            mask = (labels == col) & row_band & bounds
            ys, xs = np.where(mask)
            if xs.size == 0:
                # Fall back to the raw cell so a frame is never empty.
                crop = rgba.crop((limit_left, row_top, limit_right, row_bottom))
                crop_array = np.asarray(crop).copy()
                crop_array[:, :, 3] = np.minimum(
                    crop_array[:, :, 3],
                    np.where(band[row_top:row_bottom, limit_left:limit_right], 255, 0)
                    .astype(np.uint8),
                )
                crop = Image.fromarray(crop_array, "RGBA")
                frames.append(
                    {
                        "crop": crop,
                        "width": crop.width,
                        "height": crop.height,
                        "anchor": crop.width // 2,
                        "feet": crop.height - 1,
                        "row": row,
                        "col": col,
                    }
                )
                continue

            x0, x1 = int(xs.min()), int(xs.max()) + 1
            y0, y1 = int(ys.min()), int(ys.max()) + 1
            crop = rgba.crop((x0, row_top + y0, x1, row_top + y1))
            pixels = np.asarray(crop).copy()
            sub = mask[y0:y1, x0:x1]
            pixels[:, :, 3] = np.minimum(
                pixels[:, :, 3], np.where(sub, 255, 0).astype(np.uint8)
            )
            crop = Image.fromarray(pixels, "RGBA")

            core_pixels = np.where(cores[col])
            if core_pixels[0].size:
                anchor = int(np.median(core_pixels[1]))
                feet = int(core_pixels[0].max())
            else:
                anchor = (x0 + x1) // 2
                feet = y1 - 1

            frames.append(
                {
                    "crop": crop,
                    "width": x1 - x0,
                    "height": y1 - y0,
                    "anchor": anchor - x0,
                    "feet": feet - y0,
                    "row": row,
                    "col": col,
                }
            )

    # A row can legitimately contain five poses (Zhang Fei's attack row), so
    # normalise every row back to the six frames the engine expects.
    grouped: list[dict] = []
    for row in range(ROWS):
        row_frames = [frame for frame in frames if frame["row"] == row]
        grouped.extend(_resample_frames(row_frames, COLS))
    return grouped
def _resample(cells: list[Image.Image], wanted: int) -> list[Image.Image]:
    if not cells:
        return []
    if len(cells) == wanted:
        return cells
    if len(cells) > wanted:
        indices = np.linspace(0, len(cells) - 1, wanted).round().astype(int)
        return [cells[int(i)] for i in indices]
    out: list[Image.Image] = []
    period = len(cells) * 2 - 2 if len(cells) > 1 else 1
    for index in range(wanted):
        phase = index % period if period else 0
        out.append(cells[phase if phase < len(cells) else period - phase])
    return out


def _transform(
    cell: Image.Image,
    cell_size: tuple[int, int],
    foot_y: int,
    angle: float = 0.0,
    scale: float = 1.0,
    dx: float = 0.0,
) -> Image.Image:
    width, height = cell_size
    source = cell
    if scale != 1.0:
        source = source.resize(
            (
                max(int(round(cell.width * scale)), 1),
                max(int(round(cell.height * scale)), 1),
            ),
            Image.LANCZOS,
        )
    if angle:
        source = source.rotate(angle, resample=Image.BICUBIC, expand=True)

    limit_w = width - 8
    limit_h = foot_y - 6
    shrink = 1.0
    if source.width > limit_w:
        shrink = min(shrink, limit_w / float(source.width))
    if source.height > limit_h:
        shrink = min(shrink, limit_h / float(source.height))
    if shrink < 1.0:
        source = source.resize(
            (
                max(int(round(source.width * shrink)), 1),
                max(int(round(source.height * shrink)), 1),
            ),
            Image.LANCZOS,
        )

    canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    left = int(round((width - source.width) / 2.0 + dx))
    canvas.alpha_composite(
        source, (max(min(left, width - source.width), 0), 0)
    )
    return _seat_on_baseline(canvas, foot_y)


def _seat_on_baseline(cell: Image.Image, foot_y: int) -> Image.Image:
    alpha = np.asarray(cell)[:, :, 3]
    rows = np.where((alpha > 10).any(axis=1))[0]
    if rows.size == 0:
        return cell
    offset = foot_y - int(rows[-1])
    if offset == 0:
        return cell
    result = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    result.paste(cell, (0, offset), cell)
    return result


def _build_skill(
    idle: list[Image.Image], attack: list[Image.Image], cell_size, foot_y
) -> list[Image.Image]:
    charge_a = _transform(idle[0], cell_size, foot_y, angle=-3.0, dx=-3.0)
    charge_b = _transform(idle[0], cell_size, foot_y, angle=-6.0, scale=1.02, dx=-6.0)
    swing = [_transform(frame, cell_size, foot_y) for frame in attack[:6]]
    hold = _transform(attack[-1], cell_size, foot_y, scale=1.03, dx=4.0)
    settle = _transform(idle[0], cell_size, foot_y, scale=0.99, dx=2.0)
    return [charge_a, charge_b] + swing + [hold, settle]


def _build_hit(idle: list[Image.Image], cell_size, foot_y) -> list[Image.Image]:
    return [
        _transform(idle[0], cell_size, foot_y, angle=7.0, scale=0.98, dx=-11.0),
        _transform(idle[0], cell_size, foot_y, angle=3.0, scale=0.99, dx=-5.0),
        _transform(idle[0], cell_size, foot_y),
    ]


def _build_death(idle: list[Image.Image], cell_size, foot_y) -> list[Image.Image]:
    total = HERO_ACTION_FRAMES["death"]
    frames: list[Image.Image] = []
    for index in range(total):
        t = index / float(total - 1)
        eased = 1.0 - (1.0 - t) ** 2
        frames.append(
            _transform(
                idle[0],
                cell_size,
                foot_y,
                angle=62.0 * eased,
                scale=1.0 - 0.05 * eased,
                dx=-6.0 * eased,
            )
        )
    return frames


def _place(frames: list[dict], cell_size: tuple[int, int], foot_y: int,
           top_margin: int, side_margin: int) -> list[Image.Image]:
    width, height = cell_size
    max_w = max(frame["width"] for frame in frames)
    max_h = max(frame["height"] for frame in frames)
    scale = min(
        (width - 2 * side_margin) / float(max_w),
        (foot_y - top_margin) / float(max_h),
    )
    placed: list[Image.Image] = []
    for frame in frames:
        crop = frame["crop"].resize(
            (
                max(int(round(frame["width"] * scale)), 1),
                max(int(round(frame["height"] * scale)), 1),
            ),
            Image.LANCZOS,
        )
        canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        x = int(round(width / 2.0 - frame["anchor"] * scale))
        y = int(round(foot_y - frame["feet"] * scale))
        canvas.paste(crop, (x, y), crop)
        placed.append(canvas)
    return placed


def _write_hero(hero_id: str, frames: list[Image.Image], dry_run: bool) -> dict:
    out_dir = HERO_DIR / hero_id
    groups = {
        "idle": _resample(frames[0:6], HERO_ACTION_FRAMES["idle"]),
        "walk": _resample(frames[6:12], HERO_ACTION_FRAMES["walk"]),
        "attack": frames[12:18],
    }
    groups["skill"] = _build_skill(groups["idle"], groups["attack"], HERO_CELL, HERO_FOOT_Y)
    groups["hit"] = _build_hit(groups["idle"], HERO_CELL, HERO_FOOT_Y)
    groups["death"] = _build_death(groups["idle"], HERO_CELL, HERO_FOOT_Y)

    written = 0
    if not dry_run:
        out_dir.mkdir(parents=True, exist_ok=True)
    for action, cells in groups.items():
        for index, cell in enumerate(cells):
            if not dry_run:
                cell.save(out_dir / ("%s_%s_%02d.png" % (hero_id, action, index)))
            written += 1
        strip = Image.new(
            "RGBA", (len(cells) * HERO_CELL[0], HERO_CELL[1]), (0, 0, 0, 0)
        )
        for index, cell in enumerate(cells):
            strip.paste(cell, (index * HERO_CELL[0], 0), cell)
        if not dry_run:
            strip.save(out_dir / ("%s_strip.png" % action))
        written += 1
    return {"id": hero_id, "kind": "hero", "frames": written}


def _write_boss(boss_id: str, frames: list[Image.Image], dry_run: bool) -> dict:
    out_dir = BOSS_DIR / boss_id
    if not dry_run:
        out_dir.mkdir(parents=True, exist_ok=True)
    for index, cell in enumerate(frames):
        if not dry_run:
            cell.save(out_dir / ("%s_%02d.png" % (boss_id, index)))
    strip = Image.new(
        "RGBA", (len(frames) * BOSS_CELL[0], BOSS_CELL[1]), (0, 0, 0, 0)
    )
    for index, cell in enumerate(frames):
        strip.paste(cell, (index * BOSS_CELL[0], 0), cell)
    if not dry_run:
        strip.save(out_dir / ("%s_strip.png" % boss_id))
    return {"id": boss_id, "kind": "boss", "frames": len(frames) + 1}


def _write_enemy(enemy_id: str, frames: list[Image.Image], dry_run: bool) -> dict:
    """Write one 18x1 sheet, matching the legacy TapNow strip contract.

    The runtime treats grunt art as a single row of 18 cells (hframes=18),
    which is why the shipped infantry/archer strips are 4608x420.
    """
    cells = _resample(frames, COLS * ROWS)
    strip = Image.new(
        "RGBA", (COLS * ROWS * ENEMY_CELL[0], ENEMY_CELL[1]), (0, 0, 0, 0)
    )
    for index, cell in enumerate(cells):
        strip.paste(cell, (index * ENEMY_CELL[0], 0), cell)
    if not dry_run:
        ENEMY_DIR.mkdir(parents=True, exist_ok=True)
        strip.save(ENEMY_DIR / ("%s.png" % enemy_id))
    return {"id": enemy_id, "kind": "enemy", "frames": 1}


def slice_actor(
    source: Path,
    actor_id: str,
    kind: str,
    dry_run: bool,
) -> dict:
    sheet = Image.open(source)
    rgba = cut_background(sheet.convert("RGB"))
    width, height = rgba.size
    cell_w = width / float(COLS)
    cell_h = height / float(ROWS)

    if kind == "hero":
        cell_size, foot_y, top_margin, side_margin = (
            HERO_CELL,
            HERO_FOOT_Y,
            HERO_TOP_MARGIN,
            HERO_SIDE_MARGIN,
        )
    elif kind == "enemy":
        cell_size, foot_y, top_margin, side_margin = (
            ENEMY_CELL,
            ENEMY_FOOT_Y,
            ENEMY_TOP_MARGIN,
            ENEMY_SIDE_MARGIN,
        )
    else:
        cell_size, foot_y, top_margin, side_margin = (
            BOSS_CELL,
            BOSS_FOOT_Y,
            BOSS_TOP_MARGIN,
            BOSS_SIDE_MARGIN,
        )

    raw = split_frames(rgba, cell_w, cell_h, top_margin, side_margin)
    placed = _place(raw, cell_size, foot_y, top_margin, side_margin)
    if kind == "hero":
        return _write_hero(actor_id, placed, dry_run)
    if kind == "enemy":
        return _write_enemy(actor_id, placed, dry_run)
    return _write_boss(actor_id, placed, dry_run)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--hero", action="append", default=None)
    parser.add_argument("--boss", action="append", default=None)
    parser.add_argument("--enemy", action="append", default=None)
    parser.add_argument("--input", type=Path, default=INCOMING_DIR)
    parser.add_argument("--jobs", type=Path, default=None,
                        help="legacy JSON job list: [{name, source, kind}]")
    args = parser.parse_args()

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    jobs: list[tuple[str, Path, str]] = []
    if args.jobs is not None:
        for entry in json.loads(args.jobs.read_text(encoding="utf-8")):
            jobs.append(
                (
                    str(entry["name"]),
                    Path(entry["source"]),
                    str(entry.get("kind", "boss")),
                )
            )
    else:
        only_heroes = bool(args.hero) and not args.boss and not args.enemy
        only_bosses = bool(args.boss) and not args.hero and not args.enemy
        only_enemies = bool(args.enemy) and not args.hero and not args.boss
        for hero_id, filename in HERO_SOURCES.items():
            if only_bosses or only_enemies:
                continue
            if args.hero and hero_id not in args.hero:
                continue
            jobs.append((hero_id, args.input / filename, "hero"))
        for boss_id, filename in BOSS_SOURCES.items():
            if only_heroes or only_enemies:
                continue
            if args.boss and boss_id not in args.boss:
                continue
            jobs.append((boss_id, args.input / filename, "boss"))
        for enemy_id, filename in ENEMY_SOURCES.items():
            if only_heroes or only_bosses:
                continue
            if args.enemy and enemy_id not in args.enemy:
                continue
            jobs.append((enemy_id, args.input / filename, "enemy"))

    if not jobs:
        raise SystemExit("no jobs selected")

    results = []
    for actor_id, source, kind in jobs:
        if not source.is_file():
            raise SystemExit("missing source: %s" % source)
        result = slice_actor(source, actor_id, kind, args.dry_run)
        results.append(result)
        print(
            "[%s] %-11s %-4s files=%d <- %s"
            % ("DRY" if args.dry_run else "OK", actor_id, kind, result["frames"], source.name)
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
