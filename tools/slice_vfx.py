"""Slice the generated ink VFX sheets into transparent frame sequences.

The source sheets are JPGs with a light paper background.  We convert luminance
to alpha, so white paper disappears and the ink strokes stay crisp, then keep a
shared crop box per animation so frames do not jitter.
"""

from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "concept_v2" / "tapnow_all"
OUT = ROOT / "assets" / "vfx"

JOBS = [
    # Pale ink reads well over the dark battle backdrop.
    ("slash", "TapNow_1796310601375_image_1.jpg", 4, 2, (238, 234, 222)),
    ("impact", "TapNow_1796310601296_image_1.jpg", 3, 2, (236, 220, 184)),
    ("dissolve", "TapNow_1796310867147_image_1.jpg", 5, 2, (22, 20, 19)),
    ("burst", "TapNow_1796310862010_image_1.jpg", 2, 3, (236, 220, 184)),
    ("bigburst", "TapNow_1796310862255_image_1.jpg", 4, 2, (238, 224, 190)),
    ("arrow", "TapNow_1796310859291_image_1.jpg", 2, 2, (240, 225, 195)),
]


def ink_frame(cell: Image.Image) -> np.ndarray:
    gray = np.asarray(cell.convert("L"), dtype=np.float32)
    alpha = np.clip((238.0 - gray) / 150.0, 0.0, 1.0) ** 0.85
    alpha[alpha < 0.035] = 0.0
    return alpha


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, filename, cols, rows, rgb in JOBS:
        sheet = Image.open(SRC / filename).convert("RGB")
        cw, ch = sheet.width // cols, sheet.height // rows
        alphas = []
        for row in range(rows):
            for col in range(cols):
                cell = sheet.crop((col * cw, row * ch, (col + 1) * cw, (row + 1) * ch))
                alphas.append(ink_frame(cell))

        union = np.zeros_like(alphas[0], dtype=bool)
        for alpha in alphas:
            union |= alpha > 0.02
        ys, xs = np.where(union)
        if len(xs) == 0:
            raise RuntimeError(f"{name}: no ink pixels found")
        pad = 8
        x0, x1 = max(0, xs.min() - pad), min(union.shape[1], xs.max() + pad + 1)
        y0, y1 = max(0, ys.min() - pad), min(union.shape[0], ys.max() + pad + 1)

        for index, alpha in enumerate(alphas, start=1):
            crop = alpha[y0:y1, x0:x1]
            rgba = np.zeros((*crop.shape, 4), dtype=np.uint8)
            rgba[..., 0], rgba[..., 1], rgba[..., 2] = rgb
            rgba[..., 3] = np.clip(crop * 255.0, 0, 255).astype(np.uint8)
            image = Image.fromarray(rgba, mode="RGBA")
            longest = max(image.size)
            if longest > 512:
                scale = 512.0 / longest
                image = image.resize(
                    (max(1, round(image.width * scale)), max(1, round(image.height * scale))),
                    Image.LANCZOS,
                )
            path = OUT / f"{name}_{index:02d}.png"
            image.save(path)
        print(f"{name}: {len(alphas)} frames {x1 - x0}x{y1 - y0} -> {OUT}")


if __name__ == "__main__":
    main()
