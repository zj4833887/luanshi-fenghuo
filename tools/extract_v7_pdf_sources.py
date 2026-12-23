"""Extract the v7 source-delivery PDFs into engine-ready PNG files.

The artist ships one page per source file. Each page carries the target path on
its first text line, e.g. ``bg/chapter1/chapter1_sky.png`` or
``vfx/slash/slash_01.png``. Transparency is encoded as a PDF SMask, so the base
image and its mask are merged back into a single RGBA PNG.

Usage:
    python tools/extract_v7_pdf_sources.py --backgrounds <bg.pdf>
    python tools/extract_v7_pdf_sources.py --vfx <vfx.pdf>
    python tools/extract_v7_pdf_sources.py --backgrounds bg.pdf --vfx vfx.pdf
"""

from __future__ import annotations

import argparse
import io
import re
from pathlib import Path

import pymupdf
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BG_OUT = ROOT / "art_incoming" / "bg"
VFX_OUT = ROOT / "assets" / "vfx"
TARGET_RE = re.compile(r"^(bg|vfx)/(.+\.png)$")


def _merge_smask(doc: pymupdf.Document, xref: int, smask: int) -> Image.Image:
    info = doc.extract_image(xref)
    base = Image.open(io.BytesIO(info["image"])).convert("RGB")
    if smask:
        mask_info = doc.extract_image(smask)
        mask = Image.open(io.BytesIO(mask_info["image"])).convert("L")
        if mask.size != base.size:
            mask = mask.resize(base.size)
        base.putalpha(mask)
    else:
        base = base.convert("RGBA")
    return base


def _extract(doc: pymupdf.Document, out_root: Path) -> tuple[int, list[str]]:
    written = 0
    problems: list[str] = []
    for page in doc:
        lines = [line.strip() for line in page.get_text().splitlines() if line.strip()]
        target = ""
        for line in lines:
            match = TARGET_RE.match(line.replace("\\", "/"))
            if match:
                target = match.group(2)
                break
        if target == "":
            continue
        images = page.get_images(full=True)
        if not images:
            problems.append("no image: %s" % target)
            continue
        xref, smask = images[0][0], images[0][1]
        try:
            image = _merge_smask(doc, xref, smask)
        except Exception as exc:  # pragma: no cover - defensive
            problems.append("%s: %s" % (target, exc))
            continue
        # Flatten: the engine reads assets/vfx/<frame>.png and
        # art_incoming/bg/<stage>_<layer>.png with no extra subdirectories.
        destination = out_root / Path(target).name
        destination.parent.mkdir(parents=True, exist_ok=True)
        image.save(destination)
        written += 1
        print("wrote %s %s" % (destination.relative_to(ROOT), image.size))
    return written, problems


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--backgrounds", help="layered-background source PDF")
    parser.add_argument("--vfx", help="ink-effect source PDF")
    args = parser.parse_args()
    problems: list[str] = []
    total = 0
    if args.backgrounds:
        doc = pymupdf.open(args.backgrounds)
        count, issues = _extract(doc, BG_OUT)
        total += count
        problems.extend(issues)
        print("backgrounds: %d files" % count)
    if args.vfx:
        doc = pymupdf.open(args.vfx)
        count, issues = _extract(doc, VFX_OUT)
        total += count
        problems.extend(issues)
        print("vfx: %d files" % count)
    if total == 0:
        print("nothing extracted")
        return 2
    if problems:
        print("problems:")
        for problem in problems:
            print("  " + problem)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
