"""Slice 6x3 actor sheets into transparent, baseline-aligned horizontal strips."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from collections import deque

import numpy as np
from PIL import Image, ImageFilter

COLS = 6
ROWS = 3
TARGET_HEIGHT = 420
FRAME_WIDTH = 256
CONTENT_HEIGHT = 392


def cut_background(
    cell: Image.Image,
    step: float,
    min_luminance: float = 0.0,
    tolerance: float = 26.0,
) -> Image.Image:
    """Key out the neutral studio backdrop of the TapNow actor sheets.

    The sheets are dark-grey studio renders: a mid-grey wall behind the figure and
    a slightly darker floor with a soft contact shadow. Both are almost perfectly
    desaturated (sat <= ~6), while every part of the character — green armour,
    gold belt, black boots, skin — carries noticeably more saturation. So the
    backdrop test is: low saturation + mid luminance, then flood from the border
    so interior dark cloth is never touched.
    """
    rgb = cell.convert("RGB")
    array = np.asarray(rgb).astype(np.int16)
    height, width = array.shape[:2]

    saturation = array.max(axis=2) - array.min(axis=2)
    luminance = (
        0.299 * array[:, :, 0] + 0.587 * array[:, :, 1] + 0.114 * array[:, :, 2]
    )
    backdrop = (
        (saturation <= 14.0)
        & (luminance >= max(min_luminance, 70.0))
        & (luminance <= 200.0)
    )

    # Each cell is framed by a near-white gutter (~18 px). That gutter walls the
    # grey backdrop off from the image border, so let the flood pass through it.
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

    # Soft contact shadows under the feet are desaturated but slightly brighter
    # than the wall, so the luminance gate keeps them. Erode them away from the
    # already-removed area, but only near the floor and only for near-grey pixels,
    # so dark cloth inside the silhouette is never punched through.
    # Boots sit around lum 60; the contact shadow is ~135. Restricting the
    # luminance floor to 100 in the bottom fifth removes the shadow while
    # keeping the (dark, saturated-ish) boots intact.
    soft = (saturation <= 16.0) & (luminance >= 100.0)
    floor_band = int(height * 0.78)
    soft[:floor_band, :] = False
    for _ in range(40):
        grown = removed.copy()
        grown[1:, :] |= removed[:-1, :] & soft[1:, :]
        grown[:-1, :] |= removed[1:, :] & soft[:-1, :]
        grown[:, 1:] |= removed[:, :-1] & soft[:, 1:]
        grown[:, :-1] |= removed[:, 1:] & soft[:, :-1]
        if np.array_equal(grown, removed):
            break
        removed = grown

    alpha = np.where(removed, 0, 255).astype(np.uint8)
    alpha_image = Image.fromarray(alpha, mode="L")
    alpha_image = alpha_image.filter(ImageFilter.MinFilter(3))
    alpha_image = alpha_image.filter(ImageFilter.GaussianBlur(0.7))

    rgba = rgb.convert("RGBA")
    rgba.putalpha(alpha_image)
    return rgba


def content_bbox(image: Image.Image) -> tuple[int, int, int, int] | None:
    return image.getchannel("A").getbbox()


def _union_non_white_box(cells: list[Image.Image]) -> tuple[int, int, int, int]:
    """Return the shared crop box that removes the white gutter around every cell."""
    width, height = cells[0].size
    keep = np.zeros((height, width), dtype=bool)
    for cell in cells:
        array = np.asarray(cell).astype(np.int16)
        # Gutter is near-pure white; the studio backdrop is grey (<= ~215).
        keep |= array.min(axis=2) < 228

    columns = np.where(keep.any(axis=0))[0]
    rows = np.where(keep.any(axis=1))[0]
    if columns.size == 0 or rows.size == 0:
        return (0, 0, width, height)
    return (
        int(columns[0]),
        int(rows[0]),
        int(columns[-1]) + 1,
        int(rows[-1]) + 1,
    )


def slice_sheet(source: Path, destination: Path, softness: float) -> dict:
    """Emit a fixed-cell strip so the engine can use hframes = 18 directly.

    All frames share one crop box and one scale so the character never jitters
    between the idle / walk / attack rows, and every foot lands on the same
    baseline (bottom of the cell).
    """
    sheet = Image.open(source)
    width, height = sheet.size
    cell_w = width // COLS
    cell_h = height // ROWS

    # The sheets have bright white gutters between cells. If a cell crop includes
    # any gutter, the border flood-fill has no valid seed and the whole grey
    # backdrop survives. Trim to the union of non-white content first.
    raw_cells: list[Image.Image] = []
    for row in range(ROWS):
        for col in range(COLS):
            raw_cells.append(
                sheet.crop(
                    (col * cell_w, row * cell_h, (col + 1) * cell_w, (row + 1) * cell_h)
                ).convert("RGB")
            )

    trim = _union_non_white_box(raw_cells)
    cells: list[Image.Image] = [
        cut_background(cell.crop(trim), softness) for cell in raw_cells
    ]

    boxes = [content_bbox(cell) for cell in cells]
    boxes = [box for box in boxes if box]
    if not boxes:
        raise SystemExit(f"no foreground found in {source}")

    crop_w = trim[2] - trim[0]
    crop_h = trim[3] - trim[1]
    left = max(min(box[0] for box in boxes) - 4, 0)
    right = min(max(box[2] for box in boxes) + 4, crop_w)
    top = max(min(box[1] for box in boxes) - 4, 0)
    bottom = min(max(box[3] for box in boxes) + 4, crop_h)

    content_h = max(bottom - top, 1)
    scale = CONTENT_HEIGHT / float(content_h)

    strip = Image.new("RGBA", (FRAME_WIDTH * len(cells), TARGET_HEIGHT), (0, 0, 0, 0))
    baseline = TARGET_HEIGHT - 8
    for index, cell in enumerate(cells):
        frame = cell.crop((left, top, right, bottom))
        out_w = max(int(round(frame.width * scale)), 1)
        out_h = max(int(round(frame.height * scale)), 1)
        frame = frame.resize((out_w, out_h), Image.LANCZOS)
        paste_x = index * FRAME_WIDTH + (FRAME_WIDTH - out_w) // 2
        paste_y = baseline - out_h
        strip.paste(frame, (paste_x, paste_y), frame)

    destination.parent.mkdir(parents=True, exist_ok=True)
    strip.save(destination)
    return {
        "source": source.name,
        "output": destination.name,
        "frames": len(cells),
        "frame_width": FRAME_WIDTH,
        "frame_height": TARGET_HEIGHT,
        "content_box": [left, top, right, bottom],
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--step", type=float, default=4.0)
    args = parser.parse_args()

    jobs = json.loads(args.input.read_text(encoding="utf-8"))
    results = []
    for job in jobs:
        source = Path(job["source"])
        destination = args.output / f"{job['name']}.png"
        result = slice_sheet(source, destination, job.get("step", args.step))
        result["name"] = job["name"]
        results.append(result)
        print(f"{job['name']}: {result['frames']} frames {result['frame_width']}x{result['frame_height']}")

    (args.output / "manifest.json").write_text(
        json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8"
    )


if __name__ == "__main__":
    main()
