"""Slice the nine P1-1 boss strips into 768x768 individual frames.

The incoming strips are 18 equal-width frames laid out horizontally.  This
script is intentionally self-contained so it can be run before the Godot
editor has imported the new PNGs.

Usage:
    python tools/slice_boss_strips.py --dry-run
    python tools/slice_boss_strips.py
"""

from __future__ import annotations

import argparse
import hashlib
import io
import sys
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_INPUT = ROOT / "art_incoming" / "_v3_pack"
DEFAULT_OUTPUT = ROOT / "assets" / "actors" / "bosses"

FRAME_COUNT = 18
FRAME_WIDTH = 768
FRAME_HEIGHT = 768
STRIP_WIDTH = FRAME_COUNT * FRAME_WIDTH

# Keep this mapping explicit: the delivery filenames use Chinese names while
# the engine and asset paths use stable English ids.
BOSS_NAMES: dict[str, str] = {
    "吕布": "lvbu",
    "张角": "zhangjiao",
    "颜良": "yanliang",
    "文丑": "wenchou",
    "周瑜": "zhouyu",
    "司马懿": "simayi",
    "左慈": "zuoci",
    "孟获": "menghuo",
    "祝融": "zhurong",
}


def _encode_png(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def _sha256(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def _validate_frame(frame: Image.Image, label: str) -> None:
    if frame.size != (FRAME_WIDTH, FRAME_HEIGHT):
        raise SystemExit(
            f"{label}: expected {FRAME_WIDTH}x{FRAME_HEIGHT}, got "
            f"{frame.width}x{frame.height}"
        )
    if frame.mode != "RGBA" or "A" not in frame.getbands():
        raise SystemExit(f"{label}: expected RGBA with an alpha channel")
    alpha = frame.getchannel("A")
    alpha_min, alpha_max = alpha.getextrema()
    if alpha_min >= 255:
        raise SystemExit(f"{label}: alpha has no transparent pixels")
    if alpha_max <= 0:
        raise SystemExit(f"{label}: frame is fully transparent")
    bbox = alpha.getbbox()
    if bbox is None or bbox[2] <= bbox[0] or bbox[3] <= bbox[1]:
        raise SystemExit(f"{label}: frame has no visible content")


def _find_sources(input_dir: Path) -> dict[str, Path]:
    if not input_dir.is_dir():
        raise SystemExit(f"input directory not found: {input_dir}")

    found: dict[str, Path] = {}
    duplicates: list[str] = []
    for path in sorted(input_dir.iterdir()):
        if path.suffix.lower() != ".png" or "18格条带" not in path.name:
            continue
        matched_id = ""
        for chinese_name, boss_id in BOSS_NAMES.items():
            if chinese_name in path.name:
                matched_id = boss_id
                break
        if matched_id == "":
            continue
        if matched_id in found:
            duplicates.append(f"{matched_id}: {found[matched_id].name} / {path.name}")
            continue
        found[matched_id] = path

    if duplicates:
        raise SystemExit("duplicate boss strips:\n  " + "\n  ".join(duplicates))

    missing = [f"{boss_id} ({name})" for name, boss_id in BOSS_NAMES.items()
               if boss_id not in found]
    if missing:
        raise SystemExit("missing boss strips:\n  " + "\n  ".join(missing))
    return found


def _write_or_skip(path: Path, payload: bytes, dry_run: bool) -> str:
    existing = path.read_bytes() if path.is_file() else None
    if existing == payload:
        return "skipped"
    if not dry_run:
        path.write_bytes(payload)
    return "would_write" if dry_run else "written"


def _relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Slice the nine 18-frame boss strips into 768x768 PNGs."
    )
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")

    sources = _find_sources(args.input)
    total_frames = 0
    written = 0
    skipped = 0
    strips_written = 0

    print(f"input : {_relative(args.input)}")
    print(f"output: {_relative(args.output)}")
    print(f"mode  : {'dry-run' if args.dry_run else 'write'}")

    for chinese_name, boss_id in BOSS_NAMES.items():
        source = sources[boss_id]
        source_bytes = source.read_bytes()
        with Image.open(io.BytesIO(source_bytes)) as sheet:
            if sheet.mode != "RGBA" or "A" not in sheet.getbands():
                raise SystemExit(f"{source.name}: expected an RGBA strip")
            if sheet.size != (STRIP_WIDTH, FRAME_HEIGHT):
                raise SystemExit(
                    f"{source.name}: expected {STRIP_WIDTH}x{FRAME_HEIGHT}, "
                    f"got {sheet.width}x{sheet.height}"
                )

            out_dir = args.output / boss_id
            if not args.dry_run:
                out_dir.mkdir(parents=True, exist_ok=True)

            frame_written = 0
            frame_skipped = 0
            for index in range(FRAME_COUNT):
                frame = sheet.crop(
                    (
                        index * FRAME_WIDTH,
                        0,
                        (index + 1) * FRAME_WIDTH,
                        FRAME_HEIGHT,
                    )
                )
                label = f"{boss_id}[{index:02d}]"
                _validate_frame(frame, label)
                payload = _encode_png(frame)
                destination = out_dir / f"{boss_id}_{index:02d}.png"
                result = _write_or_skip(destination, payload, args.dry_run)
                if result in ("written", "would_write"):
                    frame_written += 1
                else:
                    frame_skipped += 1

            strip_destination = out_dir / f"{boss_id}_strip.png"
            strip_result = _write_or_skip(
                strip_destination, source_bytes, args.dry_run
            )
            if strip_result in ("written", "would_write"):
                strips_written += 1

        total_frames += FRAME_COUNT
        written += frame_written
        skipped += frame_skipped
        print(
            f"[OK] {boss_id:9s} {chinese_name}: frames={FRAME_COUNT} "
            f"frame={FRAME_WIDTH}x{FRAME_HEIGHT} "
            f"alpha_transparent={FRAME_COUNT}/{FRAME_COUNT} "
            f"nonempty={FRAME_COUNT}/{FRAME_COUNT} "
            f"{'would_write' if args.dry_run else 'written'}={frame_written} "
            f"skipped={frame_skipped} strip={strip_result} "
            f"sha256={_sha256(source_bytes)[:12]}"
        )

    print(
        f"SUMMARY bosses={len(BOSS_NAMES)} frames={total_frames} "
        f"written={written} skipped={skipped} strips={strips_written} "
        f"dry_run={args.dry_run}"
    )


if __name__ == "__main__":
    main()
