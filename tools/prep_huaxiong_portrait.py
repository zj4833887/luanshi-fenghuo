"""Turn the artist's Hua Xiong JPG into the same 512px transparent bust the
other character-select portraits use.

The delivered file is a dark-armour figure on a smooth grey studio gradient.
A plain flood fill leaves grey halos wherever the gradient is brighter than the
seed tolerance, so this builds a silhouette instead: dark or saturated pixels
are foreground, then the mask is closed and any enclosed hole (bright metal
specular) is refilled before the edge is feathered.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps


def cut_out(source: Path) -> Image.Image:
    rgb = Image.open(source).convert("RGB")
    data = np.asarray(rgb).astype(np.int16)
    luma = data.max(axis=2) * 0.55 + data.min(axis=2) * 0.45
    saturation = data.max(axis=2) - data.min(axis=2)
    # The studio backdrop is neutral grey; the figure is either dark or tinted.
    # Corners of this particular render are a dark vignette, so the background
    # is found by flood-filling the neutral-grey field from the border instead
    # of trusting an absolute luminance cut.
    neutral_bg = (saturation <= 20) & (luma >= 96)
    # `.copy()` matters: an image built straight from a numpy buffer is not
    # reliably writable by ImageDraw.floodfill in Pillow 12.
    bg = Image.fromarray((neutral_bg.astype(np.uint8) * 255), mode="L").copy()
    width, height = bg.size
    # Seed the flood fill from neutral pixels on the border. The extreme corners
    # are a dark vignette, so seeding the literal corner pixels would skip the
    # whole backdrop.
    border: list[tuple[int, int]] = []
    for x in range(0, width, 32):
        border.extend([(x, 0), (x, height - 1)])
    for y in range(0, height, 32):
        border.extend([(0, y), (width - 1, y)])
    for seed in border:
        if neutral_bg[seed[1], seed[0]]:
            ImageDraw.floodfill(bg, seed, 128, thresh=1)
    background = np.asarray(bg) == 128
    foreground = ~background
    mask = Image.fromarray((foreground.astype(np.uint8) * 255), mode="L").copy()

    # The render's vignette corners are darker than the neutral grey test, so
    # they survive as foreground islands. Wipe a thin frame before the
    # connectivity pass; the bust is cropped at the chest anyway.
    frame_x = max(2, int(width * 0.02))
    frame_y = max(2, int(height * 0.02))
    framed = np.asarray(mask).copy()
    framed[:frame_y, :] = 0
    framed[height - frame_y:, :] = 0
    framed[:, :frame_x] = 0
    framed[:, width - frame_x:] = 0
    mask = Image.fromarray(framed, mode="L").copy()

    # Bridge brief specular gaps, then keep only the subject's own component:
    # dark vignette corners survive the colour test, and this drops them.
    mask = mask.filter(ImageFilter.MaxFilter(21)).filter(ImageFilter.MinFilter(21))
    ImageDraw.floodfill(mask, (width // 2, int(height * 0.55)), 128, thresh=1)
    subject = np.asarray(mask) == 128
    if subject.mean() < 0.05:
        raise RuntimeError("subject flood fill found almost nothing; check the seed point")
    mask = Image.fromarray((subject.astype(np.uint8) * 255), mode="L").copy()

    # Refill enclosed highlights that the colour test classified as background.
    inverted = ImageOps.invert(mask).copy()
    for seed in ((0, 0), (width - 1, 0), (0, height - 1), (width - 1, height - 1)):
        ImageDraw.floodfill(inverted, seed, 128, thresh=1)
    holes = np.asarray(inverted) == 255
    mask_array = np.asarray(mask).copy()
    mask_array[holes] = 255
    mask = Image.fromarray(mask_array, mode="L").filter(ImageFilter.GaussianBlur(1.2))

    rgba = Image.open(source).convert("RGBA")
    rgba.putalpha(mask)
    return rgba


def normalize(rgba: Image.Image, target_height: int = 512) -> Image.Image:
    bbox = rgba.getbbox()
    if bbox is not None:
        rgba = rgba.crop(bbox)
    width, height = rgba.size
    scale = target_height / float(height)
    new_size = (max(1, int(round(width * scale))), target_height)
    return rgba.resize(new_size, Image.LANCZOS)


def main() -> int:
    if len(sys.argv) < 3:
        print("usage: prep_huaxiong_portrait.py <source> <dest>")
        return 2
    source = Path(sys.argv[1])
    dest = Path(sys.argv[2])
    dest.parent.mkdir(parents=True, exist_ok=True)
    result = normalize(cut_out(source))
    result.save(dest)
    print(f"{dest} {result.size} {result.mode}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
