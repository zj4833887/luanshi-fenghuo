"""Ingest artist background layers from art_incoming/bg/ into the engine.

The engine reads exactly one contract (see docs/art-request-v5.md 5.1):

    assets/backgrounds/layers/<stage>_{sky,far,mid,near,fore,tile}.png
    stage layers: 2400x1080 RGBA   tile: 1024x256 RGBA

Artists rarely deliver that exact spelling, so this script fuzzy-matches
Chinese/English names, validates size + alpha, backs up whatever it replaces,
and writes a machine-readable report.

Usage:
    python tools/ingest_backgrounds.py --dry-run
    python tools/ingest_backgrounds.py
    python tools/ingest_backgrounds.py --source art_incoming/bg --force-size

Exit code: 0 when nothing failed, 2 when at least one file was rejected.
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from datetime import datetime
from pathlib import Path

try:
    from PIL import Image
except ImportError:  # pragma: no cover
    print("ERROR: Pillow is required (python -m pip install pillow)")
    raise SystemExit(2)

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SOURCE = ROOT / "art_incoming" / "bg"
DEST = ROOT / "assets" / "backgrounds" / "layers"
BACKUP_ROOT = ROOT / "art_incoming" / "_bg_backup"
REPORT = ROOT / "art_incoming" / "bg_ingest_report.json"

STAGES = [
    "chapter1", "chapter2", "c2_hulao", "c2_luoyang", "chapter3",
    "chapter4", "chapter5", "hidden_nazhong", "hidden_beimang",
]

# Longest-first so "c2_hulao" wins over "hulao" and "hidden_nazhong" over "nazhong".
STAGE_ALIASES: list[tuple[str, str]] = [
    ("hidden_nazhong", "hidden_nazhong"),
    ("hidden_beimang", "hidden_beimang"),
    ("hiddenbeimang", "hidden_beimang"),
    ("hiddennazhong", "hidden_nazhong"),
    ("c2_hulao", "c2_hulao"),
    ("c2_luoyang", "c2_luoyang"),
    ("c2hulao", "c2_hulao"),
    ("c2luoyang", "c2_luoyang"),
    ("南蛮", "hidden_nazhong"),
    ("北邙", "hidden_beimang"),
    ("虎牢", "c2_hulao"),
    ("洛阳", "c2_luoyang"),
    ("黄巾", "chapter1"),
    ("颍川", "chapter1"),
    ("广宗", "chapter1"),
    ("官渡", "chapter3"),
    ("乌巢", "chapter3"),
    ("赤壁", "chapter4"),
    ("水寨", "chapter4"),
    ("火船", "chapter4"),
    ("入蜀", "chapter5"),
    ("剑阁", "chapter5"),
    ("街亭", "chapter5"),
    ("五丈原", "chapter5"),
    ("chapter1", "chapter1"),
    ("chapter2", "chapter2"),
    ("chapter3", "chapter3"),
    ("chapter4", "chapter4"),
    ("chapter5", "chapter5"),
    ("c1", "chapter1"),
    ("c2", "chapter2"),
    ("c3", "chapter3"),
    ("c4", "chapter4"),
    ("c5", "chapter5"),
    ("第一章", "chapter1"),
    ("第二章", "chapter2"),
    ("第三章", "chapter3"),
    ("第四章", "chapter4"),
    ("第五章", "chapter5"),
]

LAYER_ALIASES: list[tuple[str, str]] = [
    ("tile", "tile"), ("地砖", "tile"), ("地面贴片", "tile"), ("贴片", "tile"),
    ("地面", "tile"), ("地表", "tile"),
    ("fore", "fore"), ("foreground", "fore"), ("前景", "fore"), ("l5", "fore"),
    ("near", "near"), ("nearground", "near"), ("战斗层", "near"), ("近景", "near"),
    ("l4", "near"),
    ("mid", "mid"), ("middle", "mid"), ("中景", "mid"), ("l3", "mid"),
    ("far", "far"), ("远景", "far"), ("l2", "far"),
    ("sky", "sky"), ("天空", "sky"), ("l1", "sky"),
]

EXPECTED = {
    "sky": (2400, 1080),
    "far": (2400, 1080),
    "mid": (2400, 1080),
    "near": (2400, 1080),
    "fore": (2400, 1080),
    "tile": (1024, 256),
}

IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".webp", ".tif", ".tiff", ".bmp"}


def _norm(text: str) -> str:
    return text.lower().replace("-", "_").replace(" ", "").replace("　", "")


def match_stage(stem: str) -> str | None:
    haystack = _norm(stem)
    for alias, stage in STAGE_ALIASES:
        if _norm(alias) in haystack:
            return stage
    return None


def match_layer(stem: str) -> str | None:
    haystack = _norm(stem)
    # "l1".."l5" only count as whole tokens to avoid matching "l1" inside words.
    for alias, layer in LAYER_ALIASES:
        needle = _norm(alias)
        if needle.startswith("l") and needle[1:].isdigit():
            if needle in haystack.replace("layer", ""):
                return layer
            continue
        if needle in haystack:
            return layer
    return None


def load_rgba(path: Path) -> Image.Image:
    image = Image.open(path)
    if image.mode != "RGBA":
        image = image.convert("RGBA")
    return image


def validate(image: Image.Image, layer: str, force_size: bool) -> list[str]:
    problems: list[str] = []
    want_w, want_h = EXPECTED[layer]
    width, height = image.size
    if (width, height) != (want_w, want_h):
        if force_size:
            problems.append(
                f"SIZE_RESIZED {width}x{height} -> {want_w}x{want_h}"
            )
        else:
            problems.append(f"SIZE_MISMATCH got {width}x{height} want {want_w}x{want_h}")
    alpha = image.getchannel("A")
    alpha_min = alpha.getextrema()[0]
    # The foreground plate must be a transparency overlay (mist, branches,
    # embers). Painted far/mid/near plates may also carry real cut-outs (sky
    # gaps, smoke) so only the sky is required to stay fully opaque.
    if layer == "fore" and alpha_min > 20:
        problems.append("FORE_NOT_TRANSPARENT alpha min > 20")
    if layer == "sky" and alpha_min < 200:
        problems.append(
            f"LAYER_TOO_TRANSPARENT alpha min {alpha_min} < 200 "
            "(the sky plate must be full-bleed opaque)"
        )
    return problems


def find_candidates(source: Path) -> list[Path]:
    if not source.exists():
        return []
    files = [
        path for path in source.rglob("*")
        if path.is_file() and path.suffix.lower() in IMAGE_SUFFIXES
    ]
    return sorted(files)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Ingest background layers.")
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--force-size", action="store_true",
                        help="resize instead of rejecting wrong dimensions")
    args = parser.parse_args(argv)

    source: Path = args.source
    if not source.is_absolute():
        source = (Path.cwd() / source).resolve()
    files = find_candidates(source)
    if not files:
        print(f"NO_INPUT {source} has no images")
        if not source.exists():
            print("The folder does not exist. Create it and drop the artist "
                  "layers in (or pass --source <dir>).")
        else:
            print("The folder exists but holds no images. Expected names like "
                  "chapter1_sky.png / 虎牢关_L4_战斗层.png / 第三章_地面.png.")
        print("Nothing was modified. The 9x6 placeholder layers under "
              "assets/backgrounds/layers/ are untouched and the game still runs.")
        return 0

    stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    backup_dir = BACKUP_ROOT / stamp
    DEST.mkdir(parents=True, exist_ok=True)

    accepted: list[dict] = []
    rejected: list[dict] = []
    unmatched: list[str] = []
    seen: dict[tuple[str, str], Path] = {}

    for path in files:
        stage = match_stage(path.stem)
        if stage is None:
            # Artists often put the stage only in the folder name:
            #   art_incoming/bg/虎牢关/天空.png
            for parent in path.parents:
                if parent == source.parent or parent == ROOT.parent:
                    break
                stage = match_stage(parent.name)
                if stage is not None:
                    break
        layer = match_layer(path.stem)
        if stage is not None and layer is None:
            # Most common artist mistake: one flat composite per stage instead
            # of five separate parallax layers.
            rejected.append({
                "source": str(path.relative_to(ROOT)),
                "stage": stage,
                "reason": [
                    "FLAT_COMPOSITE no layer keyword found "
                    "(need separate sky/far/mid/near/fore/tile files)"
                ],
            })
            continue
        if stage is None or layer is None:
            unmatched.append(str(path.relative_to(ROOT)))
            continue
        key = (stage, layer)
        if key in seen:
            rejected.append({
                "source": str(path.relative_to(ROOT)),
                "reason": [f"DUPLICATE of {seen[key].relative_to(ROOT)}"],
            })
            continue
        seen[key] = path
        try:
            image = load_rgba(path)
        except Exception as exc:  # noqa: BLE001
            rejected.append({"source": str(path.relative_to(ROOT)),
                             "reason": [f"UNREADABLE {exc}"]})
            continue

        problems = validate(image, layer, args.force_size)
        hard = [p for p in problems if not p.startswith("SIZE_RESIZED")]
        if hard:
            rejected.append({
                "source": str(path.relative_to(ROOT)),
                "stage": stage,
                "layer": layer,
                "reason": problems,
            })
            continue
        if problems:
            image = image.resize(EXPECTED[layer], Image.LANCZOS)

        target = DEST / f"{stage}_{layer}.png"
        record = {
            "source": str(path.relative_to(ROOT)),
            "target": str(target.relative_to(ROOT)),
            "stage": stage,
            "layer": layer,
            "size": list(image.size),
            "warnings": problems,
            "replaced_existing": target.exists(),
        }
        if not args.dry_run:
            if target.exists():
                backup_dir.mkdir(parents=True, exist_ok=True)
                shutil.copy2(target, backup_dir / target.name)
            image.save(target, "PNG")
            # Drop the stale .import so Godot reimports the new pixels.
            stale_import = target.with_suffix(".png.import")
            if stale_import.exists():
                stale_import.unlink()
        accepted.append(record)

    missing: list[str] = []
    for stage in STAGES:
        for layer in EXPECTED:
            if not (DEST / f"{stage}_{layer}.png").exists():
                missing.append(f"{stage}_{layer}.png")

    report = {
        "generated_at": datetime.now().isoformat(timespec="seconds"),
        "source": str(source.relative_to(ROOT)) if source.is_relative_to(ROOT) else str(source),
        "dry_run": args.dry_run,
        "accepted": accepted,
        "rejected": rejected,
        "unmatched": unmatched,
        "missing_after_ingest": missing,
        "backup_dir": str(backup_dir.relative_to(ROOT)) if accepted and not args.dry_run else "",
    }
    if not args.dry_run:
        REPORT.parent.mkdir(parents=True, exist_ok=True)
        REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"SUMMARY accepted={len(accepted)} rejected={len(rejected)} "
          f"unmatched={len(unmatched)} missing={len(missing)} dry_run={args.dry_run}")
    for item in rejected:
        print(f"  REJECT {item['source']} :: {', '.join(item['reason'])}")
    for item in unmatched:
        print(f"  UNMATCHED {item}")
    if missing:
        print(f"  MISSING {', '.join(missing[:12])}"
              + (" ..." if len(missing) > 12 else ""))
    if accepted and not args.dry_run:
        print(f"  BACKUP {backup_dir.relative_to(ROOT)}")
        print(f"  REPORT {REPORT.relative_to(ROOT)}")
    return 2 if rejected else 0


if __name__ == "__main__":
    raise SystemExit(main())
