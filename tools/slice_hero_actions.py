"""Slice 18-frame hero sheets into per-action frame sets for the engine.

The artist's hero sheets are a single 4608x420 row: eighteen 256x420 cells
laid out left to right, grouped as

    frames 0-5    idle
    frames 6-11   walk
    frames 12-17  attack

The engine hero loader (game/scripts/combat/hero_action_loader.gd) prefers
per-action assets under assets/actors/heroes/<id>/, either individual frames
<id>_<action>_NN.png or a horizontal <action>_strip.png.  Emitting that
layout lets one hero mix real painted frames with generated frames for the
actions the artist has not drawn yet (skill / hit / death).

The sheets are already RGBA with a cut-out background, but the three action
groups do NOT share a baseline: the painted idle row bottoms out around
y=406 while walk bottoms out near y=392.  Left alone the character jumps
between states, so every group is re-seated on one baseline before writing.

Usage:
    python tools/slice_hero_actions.py --dry-run
    python tools/slice_hero_actions.py
    python tools/slice_hero_actions.py --hero guanyu
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "assets" / "actors"
OUTPUT_DIR = ROOT / "assets" / "actors" / "heroes"

CELL_WIDTH = 256
CELL_HEIGHT = 420
FOOT_Y = 392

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

REAL_HEROES = {
    "guanyu": "guanyu.png",
    "zhaoyun": "zhaoyun.png",
    "huangzhong": "huangzhong.png",
    "zhugeliang": "zhugeliang.png",
}


def _rows(alpha, threshold):
    mask = alpha > threshold
    rows = np.where(mask.any(axis=1))[0]
    if rows.size == 0:
        rows = np.where((alpha > 10).any(axis=1))[0]
    if rows.size == 0:
        return None
    return rows


def _seat_on_baseline(cell, baseline):
    """Move the cell content so its feet land exactly on `baseline`."""
    array = np.asarray(cell)
    alpha = array[:, :, 3]
    if not (alpha > 10).any():
        return cell
    solid = _rows(alpha, 200)
    if solid is None:
        return cell
    bottom = int(solid[-1])
    offset = baseline - bottom
    if offset == 0:
        return cell
    if offset < 0:
        offset = max(offset, -(CELL_HEIGHT - 1 - baseline))
    result = Image.new("RGBA", (CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0))
    result.paste(cell, (0, offset), cell)
    return result


def _fit_width(cell):
    """Keep the figure inside the cell width without stretching it."""
    alpha = np.asarray(cell)[:, :, 3]
    columns = np.where((alpha > 10).any(axis=0))[0]
    if columns.size == 0:
        return cell
    width = int(columns[-1] - columns[0] + 1)
    if width <= CELL_WIDTH:
        return cell
    scale = CELL_WIDTH / float(width)
    new_h = max(int(round(CELL_HEIGHT * scale)), 1)
    resized = cell.resize((CELL_WIDTH, new_h), Image.LANCZOS)
    result = Image.new("RGBA", (CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0))
    result.paste(resized, (0, CELL_HEIGHT - new_h), resized)
    return result


def _resample(cells, wanted):
    """Return exactly `wanted` frames, repeating or dropping as needed."""
    if not cells:
        return []
    if len(cells) == wanted:
        return cells
    if len(cells) > wanted:
        indices = np.linspace(0, len(cells) - 1, wanted).round().astype(int)
        return [cells[i] for i in indices]
    frames = []
    for index in range(wanted):
        phase = index % (len(cells) * 2 - 2) if len(cells) > 1 else 0
        step = phase if phase < len(cells) else (len(cells) * 2 - 2 - phase)
        frames.append(cells[step])
    return frames


def slice_hero(hero_id, sheet_path):
    sheet = Image.open(sheet_path).convert("RGBA")
    if sheet.width != CELL_WIDTH * 18:
        raise SystemExit(
            "%s: expected width %d, got %d"
            % (sheet_path.name, CELL_WIDTH * 18, sheet.width)
        )

    out_dir = OUTPUT_DIR / hero_id
    out_dir.mkdir(parents=True, exist_ok=True)
    written = []
    summary = {}

    for action, (start, end) in SOURCE_GROUPS.items():
        wanted = ACTION_FRAMES[action]
        cells = []
        for index in range(start, end):
            cells.append(
                sheet.crop(
                    (index * CELL_WIDTH, 0, (index + 1) * CELL_WIDTH, CELL_HEIGHT)
                )
            )
        cells = [_seat_on_baseline(cell, FOOT_Y) for cell in cells]
        cells = [_fit_width(cell) for cell in cells]
        frames = _resample(cells, wanted)

        for index, frame in enumerate(frames):
            path = out_dir / ("%s_%s_%02d.png" % (hero_id, action, index))
            frame.save(path)
            written.append(path.name)

        strip = Image.new(
            "RGBA", (len(frames) * CELL_WIDTH, CELL_HEIGHT), (0, 0, 0, 0)
        )
        for index, frame in enumerate(frames):
            strip.paste(frame, (index * CELL_WIDTH, 0), frame)
        strip.save(out_dir / ("%s_strip.png" % action))
        written.append("%s_strip.png" % action)

        summary[action] = {
            "source_frames": end - start,
            "frames": len(frames),
            "width": CELL_WIDTH,
            "height": CELL_HEIGHT,
            "foot_y": FOOT_Y,
        }

    return {
        "hero": hero_id,
        "source": sheet_path.name,
        "files": written,
        "actions": summary,
    }


def main():
    parser = argparse.ArgumentParser(
        description="Slice hero sheets into per-action frame sets."
    )
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--hero", action="append", default=None)
    args = parser.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    heroes = REAL_HEROES
    if args.hero:
        wanted = set(args.hero)
        heroes = dict((k, v) for k, v in REAL_HEROES.items() if k in wanted)
        if not heroes:
            raise SystemExit("no real hero sheets matched %s" % sorted(wanted))

    results = []
    for hero_id, filename in heroes.items():
        sheet_path = SOURCE_DIR / filename
        if not sheet_path.is_file():
            print("[SKIP] %s: %s not found" % (hero_id, filename))
            continue
        if args.dry_run:
            print("[DRY]  %s: would slice %s" % (hero_id, filename))
            results.append({"hero": hero_id, "source": filename})
            continue
        result = slice_hero(hero_id, sheet_path)
        results.append(result)
        print(
            "[OK]   %s: %d files from %s  %s"
            % (
                hero_id,
                len(result["files"]),
                filename,
                " ".join(
                    "%s=%d" % (a, i["frames"]) for a, i in result["actions"].items()
                ),
            )
        )

    if not args.dry_run:
        manifest = OUTPUT_DIR / "manifest.json"
        manifest.write_text(
            json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8"
        )
        print("manifest: %s" % manifest.relative_to(ROOT))


if __name__ == "__main__":
    raise SystemExit(main())
