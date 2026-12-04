#!/usr/bin/env python3
"""Slice the P1-2 UI atlas sheets into individual transparent PNG pieces.

Sheets come from art_incoming/_v3_pack/ (Canvas PNG exports, 1px gutters).
Outputs to assets/ui/<category>/ plus a manifest assets/ui/ui_atlas_manifest.json.

Usage:
    python tools/slice_ui_atlas.py [--dry-run]
"""

import argparse
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "art_incoming", "_v3_pack")
OUT_DIR = os.path.join(ROOT, "assets", "ui")
PAD = 2  # pixels of transparent margin kept around bbox-cut icons

# token in the TapNow filename -> (category, strategy)
SHEETS = {
    "1796341185623": ("panel", "cell"),      # 3x2 x 256
    "1796341188923": ("button", "cell"),     # 4x2 x 512x200
    "1796341192027": ("bar", "cell"),        # 4x4 x 256x64
    "1796341196501": ("rarity", "cell"),     # 4x1 x 512x192
    "1796341200558": ("slot", "cell"),       # 4x1 x 256x256
    "1796341204101": ("icon", "cluster"),    # 6x4 irregular icons
    "1796341207218": ("portrait", "cluster"),  # 4x2 irregular frames
}

# fixed grid descriptions for the 'cell' strategy.
# (cols, rows, cell_w, cell_h, start_x, start_y, step_x, step_y)
GRIDS = {
    "panel": (3, 2, 256, 256, 8, 8, 264, 264),
    "button": (4, 2, 512, 192, 8, 8, 520, 208),
    "bar": (4, 3, 256, 64, 8, 8, 264, 72),
    "rarity": (4, 1, 512, 192, 8, 8, 520, 200),
    "slot": (4, 1, 256, 256, 8, 8, 264, 264),
}

# semantic names, row-major (left->right, top->bottom). None = skip empty cell.
NAMES = {
    "panel": [
        "panel_1", "panel_2", "panel_3",
        "panel_4", "panel_5", "panel_6",
    ],
    "button": [
        "button_1", "button_2", "button_3", "button_4",
        "button_5", "button_6", "button_7", "button_8",
    ],
    "bar": [
        "bar_1", "bar_2", "bar_3", "bar_4",
        "bar_5", "bar_6", "bar_7", "bar_8",
        "bar_9", "bar_10", "bar_11", "bar_12",
    ],
    "rarity": ["rarity_1", "rarity_2", "rarity_3", "rarity_4"],
    "slot": ["slot_1", "slot_2", "slot_3", "slot_4"],
    "icon": [
        "icon_bell", "icon_shield_cross", "icon_bow_arrow", "icon_coin_circle",
        "icon_drum", "icon_funnel",
        "icon_arrow_up", "icon_flag_red", "icon_rocket_stand", "icon_wheat",
        "icon_leaf_stem", "icon_ring_crest",
        "icon_moon", "icon_mountain_snow", "icon_flag_red_2", "icon_helmet_face",
        "icon_cone_skirt", "icon_scroll",
        "icon_shield_round", "icon_sword_1", "icon_sword_2", "icon_sword_3",
        "icon_tent", "icon_waves",
    ],
    "portrait": [
        "frame_circle_gold", "frame_circle_red", "frame_circle_plain",
        "frame_square_gold", "frame_circle_large", "frame_square_maroon",
    ],
}


def detect_clusters(alpha, axis):
    """Return spans of pixels with alpha>8 along the given axis (1=cols, 0=rows)."""
    proj = (alpha > 8).sum(axis=axis)
    spans = []
    start = None
    for i, v in enumerate(proj):
        if v > 0 and start is None:
            start = i
        elif v == 0 and start is not None:
            spans.append((start, i - 1))
            start = None
    if start is not None:
        spans.append((start, len(proj) - 1))
    return spans


def slice_cell(a, rgba, name, rect, out_dir, dry_run, manifest, src_name):
    x, y, w, h = rect
    if x < 0 or y < 0 or x + w > a.shape[1] or y + h > a.shape[0]:
        print(f"SKIP {name}: rect {rect} out of bounds")
        return
    sub = a[y:y + h, x:x + w]
    if (sub > 8).sum() == 0:
        print(f"SKIP {name}: empty cell {rect}")
        return
    out_path = os.path.join(out_dir, name + ".png")
    os.makedirs(out_dir, exist_ok=True)
    if not dry_run:
        rgba.crop((x, y, x + w, y + h)).save(out_path)
    manifest.append({
        "name": name,
        "source": src_name,
        "x": x, "y": y, "w": w, "h": h,
        "file": os.path.relpath(out_path, ROOT).replace("\\", "/"),
    })
    print(f"  {name} {w}x{h} at ({x},{y})")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--src-dir", default=SRC_DIR)
    ap.add_argument("--out-dir", default=OUT_DIR)
    args = ap.parse_args()

    os.makedirs(args.out_dir, exist_ok=True)
    manifest = []
    matched = set()

    for path in sorted(glob.glob(os.path.join(args.src_dir, "*.png"))):
        base = os.path.basename(path)
        token = base.split("_")[1] if "_" in base else ""
        if token not in SHEETS:
            continue
        category, strategy = SHEETS[token]
        matched.add(token)
        print(f"== {base} -> {category} ({strategy})")
        img = Image.open(path).convert("RGBA")
        a = np.array(img)[:, :, 3]
        out_dir = os.path.join(args.out_dir, category)

        if strategy == "cell":
            cols, rows, cw, ch, sx, sy, step_x, step_y = GRIDS[category]
            names = NAMES[category]
            for r in range(rows):
                for c in range(cols):
                    idx = r * cols + c
                    if idx >= len(names) or names[idx] is None:
                        continue
                    rect = (sx + c * step_x, sy + r * step_y, cw, ch)
                    slice_cell(a, img, names[idx], rect, out_dir, args.dry_run, manifest, base)
        else:  # cluster -> icons
            col_segs = detect_clusters(a, axis=0)  # contiguous content columns
            row_segs = detect_clusters(a, axis=1)  # contiguous content rows
            names = NAMES[category]
            idx = 0
            for (r0, r1) in row_segs:
                for (c0, c1) in col_segs:
                    sub_alpha = a[max(r0, 0):r1 + 1, max(c0, 0):c1 + 1]
                    ys, xs = np.where(sub_alpha > 8)
                    if len(xs) == 0:
                        idx += 1
                        continue
                    if idx >= len(names) or names[idx] is None:
                        idx += 1
                        continue
                    bx0 = c0 + int(xs.min()) - PAD
                    by0 = r0 + int(ys.min()) - PAD
                    bx1 = c0 + int(xs.max()) + PAD + 1
                    by1 = r0 + int(ys.max()) + PAD + 1
                    bx0, by0 = max(0, bx0), max(0, by0)
                    bx1, by1 = min(a.shape[1], bx1), min(a.shape[0], by1)
                    slice_cell(a, img, names[idx], (bx0, by0, bx1 - bx0, by1 - by0),
                               out_dir, args.dry_run, manifest, base)
                    idx += 1

    print(f"SUMMARY sheets={len(matched)} pieces={len(manifest)} dry_run={args.dry_run}")
    if not args.dry_run:
        man_path = os.path.join(args.out_dir, "ui_atlas_manifest.json")
        with open(man_path, "w", encoding="utf-8") as f:
            json.dump({"sheets": sorted(matched), "pieces": manifest},
                      f, ensure_ascii=False, indent=2)
        print("MANIFEST", man_path)
    return 0 if matched == set(SHEETS.keys()) else 1


if __name__ == "__main__":
    sys.exit(main())
