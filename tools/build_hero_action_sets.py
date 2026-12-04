"""Complete the six playable heroes to the full six-action contract.

Two very different source situations are handled here.

1. Heroes with a painted 18-frame sheet (guanyu / zhaoyun / huangzhong /
   zhugeliang) already own real idle / walk / attack frames, sliced by
   ``tools/slice_hero_actions.py``.  They still have no skill / hit / death
   art, so those three groups are *derived from the real frames*: a windup +
   swing special, a knockback recoil, and a rotate-and-settle fall.  Deriving
   from the painted frames keeps the same silhouette, palette and lighting,
   which a stick-figure stand-in can never match.

2. Heroes with no sheet at all (zhangfei / huaxiong) are rebuilt from a
   same-spec donor sheet.  Donor cells are 256x420 in the identical 18-frame
   row, so the silhouette transfer is a pure recolour: only pixels inside the
   donor's armour hue band are re-tinted, leaving skin, hair and metal shading
   untouched.  All six groups are then produced the same way as case 1.

Everything is written to ``assets/actors/heroes/<id>/`` which the engine
loader already prefers, so no game code changes are required.

Spec per hero (matches hero_action_loader.gd):
    idle:8  walk:8  attack:6  skill:10  hit:3  death:8
    cell 256x420, feet at y=392, facing right, 40px safe margin

Usage:
    python tools/build_hero_action_sets.py --dry-run
    python tools/build_hero_action_sets.py
    python tools/build_hero_action_sets.py --hero zhangfei --hero huaxiong
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "assets" / "actors"
OUTPUT_DIR = ROOT / "assets" / "actors" / "heroes"

CELL_WIDTH = 256
CELL_HEIGHT = 420
FOOT_Y = 392
SAFE_MARGIN = 40

ACTION_FRAMES = {
    "idle": 8,
    "walk": 8,
    "attack": 6,
    "skill": 10,
    "hit": 3,
    "death": 8,
}

SOURCE_GROUPS = {
    "idle": (0, 6),
    "walk": (6, 12),
    "attack": (12, 18),
}

# Heroes whose sheet already exists under assets/actors/<id>.png.
PAINTED_HEROES = {
    "guanyu": "guanyu.png",
    "zhaoyun": "zhaoyun.png",
    "huangzhong": "huangzhong.png",
    "zhugeliang": "zhugeliang.png",
}

# Heroes with no sheet: rebuilt from a same-spec donor plus a hue retint.
#   donor        : source 18-frame row
#   hue          : target hue for the armour band, in 0..1 HSV space
#   saturation   : multiplier applied to the retinted pixels
#   value        : multiplier applied to the retinted pixels
#   accent_hue   : secondary hue for trim/metal (None keeps the donor metal)
REBUILT_HEROES = {
    # 张飞: near-black iron plate, desaturated, cold steel trim.
    "zhangfei": {
        "donor": "spearman_blue.png",
        "hue": 0.58,
        "saturation": 0.30,
        "value": 0.42,
        "accent_hue": None,
    },
    # 华雄: 西凉 purple lacquer plate with brass trim.
    "huaxiong": {
        "donor": "infantry_blue.png",
        "hue": 0.79,
        "saturation": 0.62,
        "value": 0.70,
        "accent_hue": 0.11,
    },
}


# --------------------------------------------------------------------------
# geometry helpers
# --------------------------------------------------------------------------
def _content_rows(alpha: np.ndarray) -> np.ndarray | None:
    rows = np.where((alpha > 200).any(axis=1))[0]
    if rows.size == 0:
        rows = np.where((alpha > 10).any(axis=1))[0]
    return rows if rows.size else None


def _seat_on_baseline(cell: Image.Image, baseline: int = FOOT_Y) -> Image.Image:
    """Translate the cell so the feet land exactly on `baseline`."""
    alpha = np.asarray(cell)[:, :, 3]
    rows = _content_rows(alpha)
    if rows is None:
        return cell
    offset = baseline - int(rows[-1])
    if offset == 0:
        return cell
    result = Image.new("RGBA", (CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0))
    result.paste(cell, (0, offset), cell)
    return result


def _fit_cell(cell: Image.Image) -> Image.Image:
    """Keep the figure inside the cell and inside the 40px safe margin."""
    alpha = np.asarray(cell)[:, :, 3]
    columns = np.where((alpha > 10).any(axis=0))[0]
    if columns.size == 0:
        return cell
    width = int(columns[-1] - columns[0] + 1)
    limit = CELL_WIDTH - SAFE_MARGIN
    if width <= limit:
        return cell
    scale = limit / float(width)
    resized = cell.resize(
        (max(int(round(cell.width * scale)), 1),
         max(int(round(cell.height * scale)), 1)),
        Image.LANCZOS,
    )
    result = Image.new("RGBA", (CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0))
    result.paste(resized, (0, CELL_HEIGHT - resized.height), resized)
    return result


def _resample(cells: list[Image.Image], wanted: int) -> list[Image.Image]:
    if not cells:
        return []
    if len(cells) == wanted:
        return cells
    if len(cells) > wanted:
        indices = np.linspace(0, len(cells) - 1, wanted).round().astype(int)
        return [cells[i] for i in indices]
    out = []
    period = len(cells) * 2 - 2 if len(cells) > 1 else 1
    for index in range(wanted):
        phase = index % period if period else 0
        out.append(cells[phase if phase < len(cells) else period - phase])
    return out


# --------------------------------------------------------------------------
# pose synthesis (shared by painted and rebuilt heroes)
# --------------------------------------------------------------------------
def _transform(cell: Image.Image, angle: float = 0.0, scale: float = 1.0,
               dx: float = 0.0, alpha: float = 1.0) -> Image.Image:
    """Rotate/scale a cell, then re-seat it on the baseline."""
    source = cell
    if scale != 1.0:
        size = (max(int(round(cell.width * scale)), 1),
                max(int(round(cell.height * scale)), 1))
        source = cell.resize(size, Image.LANCZOS)
    if angle:
        source = source.rotate(angle, resample=Image.BICUBIC, expand=True)

    # A rotated figure can grow past the cell; shrink it back inside the safe
    # box so nothing is clipped by the engine's fixed 256x420 frame.
    limit_w = CELL_WIDTH - SAFE_MARGIN
    limit_h = FOOT_Y - SAFE_MARGIN
    shrink = 1.0
    if source.width > limit_w:
        shrink = min(shrink, limit_w / float(source.width))
    if source.height > limit_h:
        shrink = min(shrink, limit_h / float(source.height))
    if shrink < 1.0:
        source = source.resize(
            (max(int(round(source.width * shrink)), 1),
             max(int(round(source.height * shrink)), 1)),
            Image.LANCZOS,
        )

    canvas = Image.new("RGBA", (CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0))
    left = int(round((CELL_WIDTH - source.width) / 2.0 + dx))
    canvas.alpha_composite(source, (max(min(left, CELL_WIDTH - source.width), 0), 0))
    seated = _seat_on_baseline(canvas)
    if alpha < 1.0:
        array = np.asarray(seated).astype(np.float32)
        array[:, :, 3] *= alpha
        seated = Image.fromarray(array.clip(0, 255).astype(np.uint8), "RGBA")
    return seated


def _build_skill(idle: list[Image.Image], attack: list[Image.Image]) -> list[Image.Image]:
    """Charge (2) -> six-frame swing -> hold (1) -> settle (1)."""
    charge_a = _transform(idle[0], angle=-3.0, scale=1.0, dx=-3.0)
    charge_b = _transform(idle[0], angle=-6.0, scale=1.02, dx=-6.0)
    swing = [_transform(frame, angle=0.0) for frame in attack[:6]]
    hold = _transform(attack[-1], scale=1.03, dx=4.0)
    settle = _transform(idle[0], scale=0.99, dx=2.0)
    return [charge_a, charge_b] + swing + [hold, settle]


def _build_hit(idle: list[Image.Image]) -> list[Image.Image]:
    """Three-frame recoil: hard knockback, partial recovery, settle."""
    return [
        _transform(idle[0], angle=7.0, scale=0.98, dx=-11.0),
        _transform(idle[0], angle=3.0, scale=0.99, dx=-5.0),
        _transform(idle[0], angle=0.0, dx=0.0),
    ]


def _build_death(idle: list[Image.Image]) -> list[Image.Image]:
    """Rotate the figure backwards and let it settle onto the ground."""
    total = ACTION_FRAMES["death"]
    frames = []
    for index in range(total):
        t = index / float(total - 1)
        # Ease-out so the body accelerates into the fall then stops.
        eased = 1.0 - (1.0 - t) ** 2
        frames.append(
            _transform(
                idle[0],
                angle=84.0 * eased,
                scale=1.0 - 0.34 * eased,
                dx=-6.0 * eased,
            )
        )
    return frames


# --------------------------------------------------------------------------
# donor recolour
# --------------------------------------------------------------------------
def _retint(cell: Image.Image, spec: dict) -> Image.Image:
    """Re-hue only the donor's armour band, preserving skin, hair and shading."""
    array = np.asarray(cell).astype(np.float32) / 255.0
    rgb = array[:, :, :3]
    alpha = array[:, :, 3]

    alpha = _drop_ground_shadow(rgb, alpha)

    maxc = rgb.max(axis=2)
    minc = rgb.min(axis=2)
    delta = maxc - minc
    value = maxc
    saturation = np.where(maxc > 0, delta / np.maximum(maxc, 1e-6), 0.0)

    hue = np.zeros_like(maxc)
    safe = delta > 1e-6
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    with np.errstate(invalid="ignore", divide="ignore"):
        hue_r = ((g - b) / np.maximum(delta, 1e-6)) % 6.0
        hue_g = (b - r) / np.maximum(delta, 1e-6) + 2.0
        hue_b = (r - g) / np.maximum(delta, 1e-6) + 4.0
    hue = np.where(maxc == r, hue_r, np.where(maxc == g, hue_g, hue_b)) / 6.0
    hue = np.where(safe, hue % 1.0, hue)

    # Donor armour sits in the blue/teal band.
    band = (hue > 0.42) & (hue < 0.72) & (saturation > 0.12) & (alpha > 0.05)
    # Brass/metal trim sits in the warm band and gets its own target hue.
    trim = (hue > 0.02) & (hue < 0.17) & (saturation > 0.35) & (alpha > 0.05)

    out_hue = hue.copy()
    out_sat = saturation.copy()
    out_val = value.copy()

    out_hue[band] = spec["hue"]
    out_sat[band] = np.clip(saturation[band] * spec["saturation"] + 0.08, 0.0, 1.0)
    out_val[band] = np.clip(value[band] * spec["value"], 0.0, 1.0)

    accent = spec.get("accent_hue")
    if accent is not None:
        out_hue[trim] = accent
        out_sat[trim] = np.clip(saturation[trim] * 0.95 + 0.10, 0.0, 1.0)

    converted = _hsv_to_rgb(out_hue, out_sat, out_val)

    result = np.concatenate([converted, alpha[:, :, None]], axis=2)
    image = Image.fromarray((result * 255.0).clip(0, 255).astype(np.uint8), "RGBA")
    return image


def _drop_ground_shadow(rgb: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    """Remove the flat grey contact shadow some donor sheets bake under the feet.

    The shadow is a neutral mid-grey wedge in the bottom band of the cell; the
    painted character never uses that exact combination there, so keying it out
    by saturation keeps every armour and skin pixel intact.
    """
    maxc = rgb.max(axis=2)
    minc = rgb.min(axis=2)
    saturation = np.where(maxc > 0, (maxc - minc) / np.maximum(maxc, 1e-6), 0.0)
    bottom = np.zeros(alpha.shape, dtype=bool)
    bottom[int(CELL_HEIGHT * 0.80):, :] = True
    shadow = bottom & (saturation < 0.08) & (maxc > 0.16) & (maxc < 0.78)
    cleaned = alpha.copy()
    cleaned[shadow] = 0.0
    return cleaned


def _hsv_to_rgb(h: np.ndarray, s: np.ndarray, v: np.ndarray) -> np.ndarray:
    """Vectorised HSV -> RGB on float arrays in 0..1."""
    sector = np.floor(h * 6.0)
    fraction = h * 6.0 - sector
    sector = sector.astype(np.int32) % 6

    p = v * (1.0 - s)
    q = v * (1.0 - s * fraction)
    t = v * (1.0 - s * (1.0 - fraction))

    out = np.zeros(h.shape + (3,), dtype=np.float32)
    conditions = [sector == 0, sector == 1, sector == 2,
                  sector == 3, sector == 4, sector == 5]
    choices = [
        (v, t, p), (q, v, p), (p, v, t),
        (p, q, v), (t, p, v), (v, p, q),
    ]
    for mask, (r_value, g_value, b_value) in zip(conditions, choices):
        out[mask, 0] = r_value[mask]
        out[mask, 1] = g_value[mask]
        out[mask, 2] = b_value[mask]
    return out


# --------------------------------------------------------------------------
# per-hero pipeline
# --------------------------------------------------------------------------
def _slice_donor(sheet: Image.Image, spec: dict) -> dict[str, list[Image.Image]]:
    groups: dict[str, list[Image.Image]] = {}
    for action, (start, end) in SOURCE_GROUPS.items():
        cells = []
        for index in range(start, end):
            cell = sheet.crop(
                (index * CELL_WIDTH, 0, (index + 1) * CELL_WIDTH, CELL_HEIGHT)
            )
            cell = _retint(cell, spec)
            cell = _seat_on_baseline(cell)
            cell = _fit_cell(cell)
            cells.append(cell)
        groups[action] = _resample(cells, ACTION_FRAMES[action])
    return groups


def _load_painted(hero_id: str) -> dict[str, list[Image.Image]]:
    groups: dict[str, list[Image.Image]] = {}
    for action in ("idle", "walk", "attack"):
        directory = OUTPUT_DIR / hero_id
        frames = []
        for index in range(ACTION_FRAMES[action]):
            path = directory / ("%s_%s_%02d.png" % (hero_id, action, index))
            if not path.is_file():
                raise SystemExit("%s: missing %s" % (hero_id, path.name))
            frames.append(_seat_on_baseline(Image.open(path).convert("RGBA")))
        groups[action] = frames
    return groups


def _write(hero_id: str, groups: dict[str, list[Image.Image]]) -> list[str]:
    out_dir = OUTPUT_DIR / hero_id
    out_dir.mkdir(parents=True, exist_ok=True)
    written: list[str] = []
    for action in ("idle", "walk", "attack", "skill", "hit", "death"):
        frames = groups[action]
        for index, frame in enumerate(frames):
            name = "%s_%s_%02d.png" % (hero_id, action, index)
            frame.save(out_dir / name)
            written.append(name)
        strip = Image.new(
            "RGBA", (len(frames) * CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0)
        )
        for index, frame in enumerate(frames):
            strip.paste(frame, (index * CELL_WIDTH, 0), frame)
        strip.save(out_dir / ("%s_strip.png" % action))
        written.append("%s_strip.png" % action)
    return written


def build(hero_id: str, dry_run: bool) -> dict:
    if hero_id in REBUILT_HEROES:
        spec = REBUILT_HEROES[hero_id]
        sheet_path = SOURCE_DIR / spec["donor"]
        if not sheet_path.is_file():
            raise SystemExit("%s: donor %s not found" % (hero_id, spec["donor"]))
        if dry_run:
            return {"hero": hero_id, "mode": "rebuild", "donor": spec["donor"]}
        sheet = Image.open(sheet_path).convert("RGBA")
        if sheet.width != CELL_WIDTH * 18:
            raise SystemExit("%s: donor width %d" % (hero_id, sheet.width))
        groups = _slice_donor(sheet, spec)
        groups["skill"] = _build_skill(groups["idle"], groups["attack"])
        groups["hit"] = _build_hit(groups["idle"])
        groups["death"] = _build_death(groups["idle"])
        written = _write(hero_id, groups)
        return {
            "hero": hero_id,
            "mode": "rebuild",
            "donor": spec["donor"],
            "files": written,
        }

    if hero_id in PAINTED_HEROES:
        if dry_run:
            return {"hero": hero_id, "mode": "derive", "donor": PAINTED_HEROES[hero_id]}
        groups = _load_painted(hero_id)
        groups["skill"] = _build_skill(groups["idle"], groups["attack"])
        groups["hit"] = _build_hit(groups["idle"])
        groups["death"] = _build_death(groups["idle"])
        written = _write(hero_id, groups)
        return {
            "hero": hero_id,
            "mode": "derive",
            "donor": PAINTED_HEROES[hero_id],
            "files": written,
        }

    raise SystemExit("%s: unknown hero id" % hero_id)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--hero", action="append", default=None)
    args = parser.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    heroes = list(PAINTED_HEROES) + list(REBUILT_HEROES)
    if args.hero:
        wanted = set(args.hero)
        heroes = [h for h in heroes if h in wanted]
        if not heroes:
            raise SystemExit("no heroes matched %s" % sorted(wanted))

    results = []
    for hero_id in heroes:
        result = build(hero_id, args.dry_run)
        results.append(result)
        if args.dry_run:
            print("[DRY]  %-11s %-8s <- %s"
                  % (hero_id, result["mode"], result["donor"]))
        else:
            print("[OK]   %-11s %-8s %d files <- %s"
                  % (hero_id, result["mode"], len(result["files"]), result["donor"]))

    if not args.dry_run:
        manifest = OUTPUT_DIR / "manifest.json"
        previous = {}
        if manifest.is_file():
            try:
                for entry in json.loads(manifest.read_text(encoding="utf-8")):
                    previous[entry.get("hero")] = entry
            except (ValueError, TypeError):
                previous = {}
        for entry in results:
            previous[entry["hero"]] = {
                "hero": entry["hero"],
                "mode": entry["mode"],
                "source": entry["donor"],
                "actions": {
                    action: {"frames": count, "width": CELL_WIDTH,
                             "height": CELL_HEIGHT, "foot_y": FOOT_Y}
                    for action, count in ACTION_FRAMES.items()
                },
            }
        manifest.write_text(
            json.dumps([previous[key] for key in sorted(previous)],
                       indent=2, ensure_ascii=False),
            encoding="utf-8",
        )
        print("manifest: %s" % manifest.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
