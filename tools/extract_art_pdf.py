"""Extract art assets from a PDF delivered into art_incoming/.

Handles the three ways a PDF art pack usually arrives:

1. Embedded raster images (each image is a separate XObject) -> extract 1:1,
   keep the original resolution and alpha.
2. Rendered pages (art was flattened into page content) -> rasterise the page
   at a high DPI.
3. Vector art on a page -> rasterise the page too, since Godot needs bitmaps.

Usage:
    python tools/extract_art_pdf.py art_incoming/xxx.pdf
    python tools/extract_art_pdf.py art_incoming/xxx.pdf --dpi 200
    python tools/extract_art_pdf.py art_incoming/xxx.pdf --pages-only
    python tools/extract_art_pdf.py art_incoming/xxx.pdf --key-bg

Note on transparency:
    PDF has no real alpha channel. Most art packs flatten transparency onto a
    white or grey background before saving, so an embedded image often comes out
    as RGB with a solid backdrop. Pass --key-bg to flood-fill that backdrop back
    to transparent (same idea as tools/slice_actor_sheets.py).

Output:
    art_incoming/<pdf-stem>_extracted/
        embedded/  page_0001_img_0001.png ...
        pages/     page_0001.png ...
        report.json
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

import pymupdf
from PIL import Image


def _border_colors(img: Image.Image, band: int = 6) -> list[tuple[int, int, int]]:
    """Sample the pixels hugging the image border."""
    rgb = img.convert("RGB")
    width, height = rgb.size
    pixels = rgb.load()
    samples: list[tuple[int, int, int]] = []
    step = max(1, min(width, height) // 64)
    for x in range(0, width, step):
        samples.append(pixels[x, 0])
        samples.append(pixels[x, height - 1])
    for y in range(0, height, step):
        samples.append(pixels[0, y])
        samples.append(pixels[width - 1, y])
    return samples


def key_out_background(img: Image.Image, tolerance: int = 26) -> Image.Image:
    """Flood-fill a near-uniform backdrop to transparent.

    Only pixels connected to the border and within `tolerance` of the sampled
    border colour are removed, so interior dark cloth is never eaten.
    """
    import numpy as np

    rgb = img.convert("RGB")
    array = np.asarray(rgb).astype(np.int16)
    height, width = array.shape[:2]
    samples = _border_colors(rgb)
    if not samples:
        return img.convert("RGBA")
    stack = np.asarray(samples, dtype=np.float64)
    base = np.median(stack, axis=0)
    distance = np.abs(array - base).max(axis=2)
    candidate = distance <= tolerance

    # Flood from the border so we never punch holes in the subject.
    from collections import deque

    removed = np.zeros((height, width), dtype=bool)
    queue: deque[tuple[int, int]] = deque()
    for x in range(width):
        if candidate[0, x]:
            queue.append((0, x))
        if candidate[height - 1, x]:
            queue.append((height - 1, x))
    for y in range(height):
        if candidate[y, 0]:
            queue.append((y, 0))
        if candidate[y, width - 1]:
            queue.append((y, width - 1))

    while queue:
        y, x = queue.popleft()
        if removed[y, x]:
            continue
        removed[y, x] = True
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < height and 0 <= nx < width:
                if candidate[ny, nx] and not removed[ny, nx]:
                    queue.append((ny, nx))

    out = np.dstack([array.astype(np.uint8), np.full((height, width), 255, np.uint8)])
    out[removed, 3] = 0
    return Image.fromarray(out, mode="RGBA")


def safe_name(value: str, fallback: str) -> str:
    cleaned = re.sub(r"[^0-9A-Za-z_\-\u4e00-\u9fff]+", "_", value).strip("_")
    return cleaned or fallback


def extract_embedded(
    doc: pymupdf.Document, out_dir: Path, key_bg: bool = False, tolerance: int = 26
) -> list[dict]:
    out_dir.mkdir(parents=True, exist_ok=True)
    records: list[dict] = []
    for page_index in range(doc.page_count):
        page = doc[page_index]
        # Art packs usually label each asset with text on the page rather than
        # naming the embedded image, so the first text line is the best guess
        # at the intended filename.
        page_text = page.get_text("text").strip().splitlines()
        label = safe_name(page_text[0], "") if page_text else ""
        for image_index, info in enumerate(page.get_images(full=True)):
            xref = info[0]
            try:
                raw = doc.extract_image(xref)
            except Exception as exc:  # pragma: no cover - corrupt PDFs
                records.append(
                    {
                        "page": page_index + 1,
                        "xref": xref,
                        "error": f"{type(exc).__name__}: {exc}",
                    }
                )
                continue
            ext = str(raw.get("ext", "png")).lower()
            if label:
                name = f"{label}.{ext}"
                if (out_dir / name).exists():
                    name = f"{label}_{image_index + 1:02d}.{ext}"
            else:
                name = f"page_{page_index + 1:04d}_img_{image_index + 1:04d}.{ext}"
            path = out_dir / name
            path.write_bytes(raw["image"])
            width = raw.get("width", 0)
            height = raw.get("height", 0)
            has_alpha = False
            keyed = False
            try:
                with Image.open(path) as img:
                    width, height = img.size
                    has_alpha = img.mode in ("RGBA", "LA") or (
                        img.mode == "P" and "transparency" in img.info
                    )
                    if key_bg and not has_alpha:
                        keyed_img = key_out_background(img, tolerance)
                        keyed_img.save(path)
                        has_alpha = True
                        keyed = True
            except Exception:
                pass
            records.append(
                {
                    "page": page_index + 1,
                    "xref": xref,
                    "file": name,
                    "label": label,
                    "width": width,
                    "height": height,
                    "format": ext,
                    "alpha": has_alpha,
                    "bg_keyed": keyed,
                }
            )
    return records


def render_pages(doc: pymupdf.Document, out_dir: Path, dpi: int) -> list[dict]:
    out_dir.mkdir(parents=True, exist_ok=True)
    zoom = dpi / 72.0
    matrix = pymupdf.Matrix(zoom, zoom)
    records: list[dict] = []
    for page_index in range(doc.page_count):
        page = doc[page_index]
        pix = page.get_pixmap(matrix=matrix, alpha=True)
        name = f"page_{page_index + 1:04d}.png"
        path = out_dir / name
        pix.save(path)
        records.append(
            {
                "page": page_index + 1,
                "file": name,
                "width": pix.width,
                "height": pix.height,
                "format": "png",
                "alpha": True,
            }
        )
    return records


def describe(doc: pymupdf.Document) -> dict:
    pages = []
    for page_index in range(doc.page_count):
        page = doc[page_index]
        pages.append(
            {
                "page": page_index + 1,
                "width_pt": round(page.rect.width, 2),
                "height_pt": round(page.rect.height, 2),
                "images": len(page.get_images(full=True)),
                "drawings": len(page.get_drawings()),
                "text_chars": len(page.get_text("text").strip()),
            }
        )
    return {"pages": pages}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pdf", type=Path)
    parser.add_argument("--dpi", type=int, default=144)
    parser.add_argument("--pages-only", action="store_true")
    parser.add_argument("--embedded-only", action="store_true")
    parser.add_argument(
        "--key-bg",
        action="store_true",
        help="flood-fill the flattened backdrop to transparent",
    )
    parser.add_argument("--tolerance", type=int, default=26)
    parser.add_argument("--out", type=Path, default=None)
    args = parser.parse_args()

    pdf_path: Path = args.pdf
    if not pdf_path.exists():
        print(f"PDF not found: {pdf_path}")
        return 2

    stem = safe_name(pdf_path.stem, "art")
    out_root = args.out or (pdf_path.parent / f"{stem}_extracted")
    out_root.mkdir(parents=True, exist_ok=True)

    # Wipe previous extraction output so re-runs are idempotent instead of
    # accumulating "name_01.png" duplicates.
    for sub in ("embedded", "pages"):
        target = out_root / sub
        if target.exists():
            for stale in target.iterdir():
                if stale.is_file():
                    stale.unlink()

    doc = pymupdf.open(pdf_path)
    report: dict = {
        "source": str(pdf_path),
        "page_count": doc.page_count,
        "dpi": args.dpi,
        "summary": describe(doc),
        "embedded": [],
        "pages": [],
    }

    if not args.pages_only:
        report["embedded"] = extract_embedded(
            doc, out_root / "embedded", args.key_bg, args.tolerance
        )
    if not args.embedded_only:
        report["pages"] = render_pages(doc, out_root / "pages", args.dpi)

    report_path = out_root / "report.json"
    report_path.write_text(
        json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8"
    )

    print(f"pdf            : {pdf_path.name}")
    print(f"pages          : {doc.page_count}")
    print(f"embedded images: {len(report['embedded'])}")
    print(f"rendered pages : {len(report['pages'])}")
    print(f"output         : {out_root}")
    print(f"report         : {report_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
