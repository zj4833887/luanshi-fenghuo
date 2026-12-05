"""Remove the baked-in grey "ground plate" from hero action frames.

The delivered hero frames (``assets/actors/heroes/<id>/<id>_<action>_NN.png``)
ship with a flat, desaturated trapezoid drawn between the boots. It was
presumably meant as a contact shadow, but once the figure is composited over
the painted 2.5D floor it reads as a solid light-grey slab floating under the
character, and it is the single most obvious "unfinished" artifact in combat.

The plate is trivially separable from the artwork:

* it is almost perfectly desaturated (max channel - min channel < 24),
* its luminance sits in a narrow band around 110-225,
* it is a large connected blob in the lower part of the cell,
* the pixels inside it have almost no local gradient (flat fill, soft ramp).

Painted cloth, leather and metal all carry either saturation or texture, so a
connected-component test with a flatness check never touches them.

Usage
-----
    python tools/clean_hero_ground_plate.py            # dry run, report only
    python tools/clean_hero_ground_plate.py --apply    # rewrite the PNGs

Only alpha is modified. RGB is left untouched so any anti-aliased edge pixels
that survive the mask keep their original colour.
"""

from __future__ import annotations

import argparse
import sys
from collections import deque
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover - environment guard
    print("Pillow is required: pip install pillow", file=sys.stderr)
    raise SystemExit(2)


ROOT = Path(__file__).resolve().parent.parent
HERO_ROOT = ROOT / "assets" / "actors" / "heroes"

# A pixel may belong to the plate when it is flat and desaturated. The window is
# deliberately generous on luminance because the delivered plate ramps from a
# light grey top edge to a slightly darker bottom edge.
MIN_LUMA = 95
MAX_LUMA = 235
MAX_CHROMA = 26

# The plate is always large; anything smaller is a buckle, a blade highlight or
# an eye, and must be preserved.
MIN_AREA = 900
MIN_WIDTH = 55
MIN_HEIGHT = 26

# Fraction of the cell height below which the plate may appear. The plate is
# drawn between the boots, so it never reaches above the knees.
SEARCH_TOP_RATIO = 0.52


def _is_plate_colour(r: int, g: int, b: int) -> bool:
    chroma = max(r, g, b) - min(r, g, b)
    if chroma > MAX_CHROMA:
        return False
    luma = (r * 299 + g * 587 + b * 114) // 1000
    return MIN_LUMA <= luma <= MAX_LUMA


def _flatness(px, xs: list[int], ys: list[int], step: int) -> float:
    """Mean absolute luminance difference between horizontally adjacent pixels.

    A painted surface (cloth folds, leather grain, metal speculars) always has
    some texture. The plate is a flat fill with a smooth vertical ramp, so its
    horizontal delta stays near zero.
    """
    total = 0.0
    count = 0
    width = len(xs)
    for y in range(ys[0], ys[1], max(1, step)):
        for x in range(xs[0], xs[1] - 1, max(1, step)):
            r1, g1, b1, a1 = px[x, y]
            r2, g2, b2, a2 = px[x + 1, y]
            if a1 < 200 or a2 < 200:
                continue
            l1 = (r1 * 299 + g1 * 587 + b1 * 114) / 1000.0
            l2 = (r2 * 299 + g2 * 587 + b2 * 114) / 1000.0
            total += abs(l1 - l2)
            count += 1
    if count == 0:
        return 999.0
    return total / count


def find_plate_mask(image: Image.Image) -> tuple[bytearray, int]:
    """Return a per-pixel mask (1 = plate) and the number of masked pixels."""
    width, height = image.size
    px = image.load()
    mask = bytearray(width * height)
    y_start = int(height * SEARCH_TOP_RATIO)

    visited = bytearray(width * height)
    removed = 0

    for seed_y in range(y_start, height):
        for seed_x in range(width):
            index = seed_y * width + seed_x
            if visited[index]:
                continue
            r, g, b, a = px[seed_x, seed_y]
            if a < 200 or not _is_plate_colour(r, g, b):
                continue

            # Flood fill the connected desaturated blob.
            blob: list[tuple[int, int]] = []
            queue: deque[tuple[int, int]] = deque([(seed_x, seed_y)])
            visited[index] = 1
            min_x = max_x = seed_x
            min_y = max_y = seed_y
            while queue:
                cx, cy = queue.popleft()
                blob.append((cx, cy))
                min_x = min(min_x, cx)
                max_x = max(max_x, cx)
                min_y = min(min_y, cy)
                max_y = max(max_y, cy)
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if nx < 0 or ny < 0 or nx >= width or ny >= height:
                        continue
                    nindex = ny * width + nx
                    if visited[nindex]:
                        continue
                    nr, ng, nb, na = px[nx, ny]
                    if na < 200 or not _is_plate_colour(nr, ng, nb):
                        continue
                    visited[nindex] = 1
                    queue.append((nx, ny))

            if len(blob) < MIN_AREA:
                continue
            if (max_x - min_x) < MIN_WIDTH or (max_y - min_y) < MIN_HEIGHT:
                continue
            # Reject saturated or heavily textured regions: real clothing.
            if _flatness(px, [min_x, max_x + 1], [min_y, max_y + 1], 3) > 16.0:
                continue
            # The plate sits on the ground and is framed by the boots: it has to
            # touch the bottom of the character's silhouette (not the cell), and
            # its horizontal centre must be roughly the character's centre.
            # Robe folds and pale armour trim fail both tests.
            if not _sits_on_ground(px, width, height, blob, min_x, max_x, min_y, max_y):
                continue
            if not _centred(px, width, height, blob, min_x, max_x):
                continue

            for cx, cy in blob:
                mask[cy * width + cx] = 1
            removed += len(blob)

    return mask, removed


def _opaque_bounds(px, width: int, height: int) -> tuple[int, int, int, int]:
    min_x, min_y = width, height
    max_x, max_y = -1, -1
    for y in range(height):
        for x in range(width):
            if px[x, y][3] >= 200:
                min_x = min(min_x, x)
                max_x = max(max_x, x)
                min_y = min(min_y, y)
                max_y = max(max_y, y)
    return min_x, min_y, max_x, max_y


def _sits_on_ground(px, width: int, height: int, blob, min_x, max_x, min_y, max_y) -> bool:
    """The plate must sit in the bottom quarter of the character silhouette."""
    _bx0, _by0, _bx1, body_bottom = _opaque_bounds(px, width, height)
    if body_bottom < 0:
        return False
    # The plate's lowest row must be within 12% of the silhouette's bottom.
    if (body_bottom - max_y) > max(6, int(height * 0.06)):
        return False
    # ...and the plate must not reach up into the torso.
    return min_y > body_bottom - int(height * 0.42)


def _centred(px, width: int, height: int, blob, min_x, max_x) -> bool:
    """The plate straddles the character's vertical axis, not a single sleeve."""
    body_x0, _y0, body_x1, _y1 = _opaque_bounds(px, width, height)
    if body_x1 < 0:
        return False
    body_centre = (body_x0 + body_x1) * 0.5
    blob_centre = (min_x + max_x) * 0.5
    return abs(body_centre - blob_centre) <= max(14.0, (body_x1 - body_x0) * 0.22)


def clean_file(path: Path, apply: bool) -> tuple[int, int]:
    with Image.open(path) as raw:
        image = raw.convert("RGBA")
    mask, removed = find_plate_mask(image)
    if removed == 0 or not apply:
        return removed, image.size[0] * image.size[1]

    px = image.load()
    width, height = image.size
    for y in range(height):
        row = y * width
        for x in range(width):
            if mask[row + x]:
                r, g, b, _a = px[x, y]
                px[x, y] = (r, g, b, 0)
    image.save(path, optimize=True)
    return removed, width * height


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="rewrite the PNGs")
    parser.add_argument(
        "--hero",
        action="append",
        default=None,
        help="limit to one hero id (repeatable)",
    )
    args = parser.parse_args()

    if not HERO_ROOT.is_dir():
        print(f"missing hero directory: {HERO_ROOT}", file=sys.stderr)
        return 2

    heroes = args.hero or sorted(p.name for p in HERO_ROOT.iterdir() if p.is_dir())
    total_files = 0
    total_touched = 0
    total_pixels = 0

    for hero in heroes:
        directory = HERO_ROOT / hero
        if not directory.is_dir():
            continue
        files = sorted(directory.glob("*.png"))
        touched = 0
        pixels = 0
        for path in files:
            removed, size = clean_file(path, args.apply)
            total_files += 1
            if removed:
                touched += 1
                pixels += removed
        total_touched += touched
        total_pixels += pixels
        print(f"{hero:<12} frames={len(files):<3} cleaned={touched:<3} pixels={pixels}")

    verb = "cleaned" if args.apply else "would clean"
    print(
        f"\n{verb} {total_touched}/{total_files} frames, "
        f"{total_pixels} pixels total"
    )
    if not args.apply and total_touched:
        print("re-run with --apply to rewrite the files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
