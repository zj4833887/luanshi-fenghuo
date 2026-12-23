"""Turn the artist's white-background item icons into engine-ready transparent PNGs.

Input:  art_incoming/ui/icon/icon_<ID>.png   (1600x1600 RGB, off-white background)
Output: assets/ui/icon/icon_<ID>.png         (RGBA, tight crop, longest edge 256)

The drop is a flat near-white plate, so a colour-key on the whole image would eat
the light highlights inside each item. Instead the background is found by
flood-filling from the border (PIL's C implementation, so a 640px pass is fast),
which only removes the outside plate and keeps interior whites.

Usage:
    python tools/slice_item_icons.py            # convert everything
    python tools/slice_item_icons.py --check    # write a contact sheet, no output files
"""

import argparse
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIR = os.path.join(ROOT, "art_incoming", "ui", "icon")
DST_DIR = os.path.join(ROOT, "assets", "ui", "icon")

WORK_SIZE = 640
FINAL_LONG_EDGE = 256
# Flood-fill tolerance against the border colour. The plate drifts between
# 236-250 per channel, so the seed is taken from the actual corner pixel.
FILL_THRESH = 26


def _border_seeds(size):
    w, h = size
    pad = 3
    points = []
    for x in (pad, w // 2, w - 1 - pad):
        for y in (pad, h // 2, h - 1 - pad):
            points.append((x, y))
    return points


def cut_white_background(im):
    """Return an RGBA image whose outside plate is transparent."""
    work = im.convert("RGB").resize((WORK_SIZE, WORK_SIZE), Image.LANCZOS)
    bg = Image.new("RGB", work.size, (255, 0, 255))
    bg.paste(work, (0, 0))
    for point in _border_seeds(work.size):
        ImageDraw.floodfill(bg, point, (255, 0, 255), thresh=FILL_THRESH)
    mask = bg.getchannel("G").point(lambda v: 0 if v == 0 else 255)
    # The flood leaves a hair of near-white at the silhouette edge, which reads
    # as a white halo on the dark battle canvas. Erode the alpha one pixel.
    mask = mask.filter(ImageFilter.MinFilter(3))
    out = work.convert("RGBA")
    out.putalpha(mask)
    return out


def tight_crop(im):
    alpha = im.getchannel("A")
    bbox = alpha.point(lambda v: 255 if v > 12 else 0).getbbox()
    if bbox is None:
        return im
    return im.crop(bbox)


def scale_to_long_edge(im, edge=FINAL_LONG_EDGE):
    w, h = im.size
    scale = edge / float(max(w, h))
    if scale >= 1.0:
        return im
    return im.resize((max(1, int(round(w * scale))), max(1, int(round(h * scale)))), Image.LANCZOS)


def contact_sheet(images, path):
    cols = 8
    cell = 132
    rows = (len(images) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * cell), (34, 30, 26))
    for index, (name, im) in enumerate(images):
        x = (index % cols) * cell
        y = (index // cols) * cell
        thumb = im.copy()
        thumb.thumbnail((cell - 12, cell - 24), Image.LANCZOS)
        sheet.paste(thumb, (x + (cell - thumb.size[0]) // 2, y + 4 + (cell - 28 - thumb.size[1]) // 2), thumb)
        draw = ImageDraw.Draw(sheet)
        draw.text((x + 6, y + cell - 18), name, fill=(220, 200, 150))
    sheet.save(path)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="write a contact sheet only")
    parser.add_argument("--sheet", default=os.path.join(ROOT, "art_incoming", "ui", "icon_check.png"))
    args = parser.parse_args()

    if not os.path.isdir(SRC_DIR):
        print("missing source dir: %s" % SRC_DIR)
        return 1
    names = sorted(n for n in os.listdir(SRC_DIR) if n.startswith("icon_") and n.endswith(".png"))
    if not names:
        print("no icon_*.png found in %s" % SRC_DIR)
        return 1

    results = []
    for name in names:
        src = os.path.join(SRC_DIR, name)
        cut = scale_to_long_edge(tight_crop(cut_white_background(Image.open(src))))
        results.append((os.path.splitext(name)[0], cut))
        if args.check:
            print("%s -> %dx%d" % (name, cut.size[0], cut.size[1]))
            continue
        dst = os.path.join(DST_DIR, name)
        cut.save(dst, "PNG", optimize=True)
        print("wrote %s (%dx%d)" % (os.path.relpath(dst, ROOT), cut.size[0], cut.size[1]))

    if args.check:
        contact_sheet(results, args.sheet)
        print("sheet: %s" % args.sheet)
    else:
        print("total %d icons" % len(results))
    return 0


if __name__ == "__main__":
    sys.exit(main())
