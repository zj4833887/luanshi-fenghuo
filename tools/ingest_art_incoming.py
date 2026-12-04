"""One-shot pipeline: art_incoming/ -> assets/.

What it does
------------
1. Finds every PDF in art_incoming/ and extracts embedded images + rendered pages
   (with optional backdrop keying, because PDF has no alpha channel).
2. Sorts extracted PNGs into the project layout by filename convention.
3. Reports anything it could not classify so the artist/dev can rename it.
4. Never overwrites a file it is not confident about without --force.

Usage:
    python tools/ingest_art_incoming.py --dry-run      # inspect only
    python tools/ingest_art_incoming.py                # copy into assets/
    python tools/ingest_art_incoming.py --force        # allow overwrite
    python tools/ingest_art_incoming.py --key-bg       # key flattened backdrops

Naming contract (see docs/art-request-v5.md):
    <hero>_<action>.png           -> assets/actors/
    <boss>_<action>.png           -> assets/actors/
    ui_<group>_<name>.png         -> assets/ui/<group>/
    item_<ID>.png                 -> assets/ui/props/
    prop_<name>.png               -> assets/ui/props/
    <stage>_<layer>.png           -> assets/backgrounds/layers/
    <vfx>_NN.png                  -> assets/vfx/
    portrait_<name>.png           -> assets/portraits/
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INCOMING = ROOT / "art_incoming"

sys.path.insert(0, str(ROOT / "tools"))
from extract_art_pdf import safe_name  # noqa: E402

HEROES = {
    "guanyu", "zhaoyun", "zhangfei", "huangzhong", "zhugeliang", "huaxiong",
}
BOSSES = {
    "lvbu", "zhangjiao", "yanliang", "wenchou", "zhouyu",
    "simayi", "menghuo", "zhurong", "zuoci",
}
ENEMIES = {"infantry", "spearman", "archer", "elite_general"}
ACTIONS = {"idle", "walk", "attack", "skill", "hit", "death"}
LAYERS = {"sky", "far", "mid", "near", "fore", "tile"}
STAGES = {
    "chapter1", "chapter2", "chapter3", "chapter4", "chapter5",
    "c2_hulao", "c2_luoyang", "hidden_nazhong", "hidden_beimang",
}
VFX_PREFIXES = {"arrow", "burst", "impact", "slash", "bigburst", "dissolve"}


def classify(name: str) -> tuple[Path, str] | None:
    """Return (destination directory, reason) for a PNG, or None."""
    stem = Path(name).stem
    parts = stem.split("_")

    # <stage>_<layer>.png
    if len(parts) >= 2 and parts[-1] in LAYERS:
        stage = "_".join(parts[:-1])
        if stage in STAGES:
            return ROOT / "assets" / "backgrounds" / "layers", "background layer"

    # ui_<group>_<name>.png
    if parts[0] == "ui" and len(parts) >= 3:
        group = parts[1]
        if group in {"panel", "hud", "icon", "portrait"}:
            return ROOT / "assets" / "ui" / group, "ui component"

    # item_<ID>.png / prop_<name>.png
    if parts[0] in {"item", "prop"}:
        return ROOT / "assets" / "ui" / "props", "item/prop icon"

    # portrait_<name>.png
    if parts[0] == "portrait":
        return ROOT / "assets" / "portraits", "portrait"

    # <vfx>_NN.png
    if parts[0] in VFX_PREFIXES and len(parts) >= 2 and parts[-1].isdigit():
        return ROOT / "assets" / "vfx", "vfx frame"

    # <actor>_<action>.png
    if len(parts) >= 2 and parts[-1] in ACTIONS:
        actor = "_".join(parts[:-1])
        if actor in HEROES or actor in BOSSES or actor in ENEMIES:
            return ROOT / "assets" / "actors", "actor action strip"
        if actor.startswith("elite_"):
            return ROOT / "assets" / "actors", "elite variant strip"

    return None


def collect_pdfs(root: Path) -> list[Path]:
    return sorted(p for p in root.rglob("*.pdf") if p.is_file())


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--key-bg", action="store_true")
    parser.add_argument("--dpi", type=int, default=144)
    args = parser.parse_args()

    if not INCOMING.exists():
        INCOMING.mkdir(parents=True, exist_ok=True)
        print(f"created empty {INCOMING}")
        return 0

    # Step 1: extract PDFs in place.
    pdfs = collect_pdfs(INCOMING)
    extracted_roots: list[Path] = []
    for pdf in pdfs:
        out_root = pdf.parent / f"{safe_name(pdf.stem, 'art')}_extracted"
        print(f"[pdf] {pdf.name} -> {out_root.name}")
        import subprocess
        import sys

        cmd = [
            sys.executable,
            str(ROOT / "tools" / "extract_art_pdf.py"),
            str(pdf),
            "--dpi",
            str(args.dpi),
        ]
        if args.key_bg:
            cmd.append("--key-bg")
        if args.dry_run:
            cmd.append("--embedded-only")
        subprocess.run(cmd, check=False)
        extracted_roots.append(out_root)

    # Step 2: classify every PNG found under art_incoming/.
    pngs: list[Path] = []
    for path in INCOMING.rglob("*.png"):
        if any(part.endswith("_extracted") for part in path.parts):
            continue
        pngs.append(path)
    for root in extracted_roots:
        if root.exists():
            # Only embedded art is meant to become a game asset. Rendered pages
            # are reference sheets, so they stay out of the classification pass.
            embedded = root / "embedded"
            if embedded.exists():
                pngs.extend(p for p in embedded.rglob("*.png") if p.is_file())

    plan: list[dict] = []
    unknown: list[str] = []
    for png in sorted(pngs):
        result = classify(png.name)
        if result is None:
            unknown.append(str(png.relative_to(INCOMING)))
            continue
        dest_dir, reason = result
        plan.append(
            {
                "source": str(png.relative_to(INCOMING)),
                "dest": str((dest_dir / png.name).relative_to(ROOT)),
                "reason": reason,
                "exists": (dest_dir / png.name).exists(),
            }
        )

    # Step 3: copy.
    copied = 0
    skipped = 0
    for entry in plan:
        if entry["exists"] and not args.force:
            skipped += 1
            continue
        if args.dry_run:
            copied += 1
            continue
        dest = ROOT / entry["dest"]
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(INCOMING / entry["source"], dest)
        copied += 1

    report = {
        "pdfs": [str(p.name) for p in pdfs],
        "planned": plan,
        "unknown": unknown,
        "copied": copied,
        "skipped_existing": skipped,
        "dry_run": args.dry_run,
    }
    report_path = INCOMING / "ingest_report.json"
    if not args.dry_run:
        report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    print()
    print(f"pdfs        : {len(pdfs)}")
    print(f"png found   : {len(pngs)}")
    print(f"recognised  : {len(plan)}")
    print(f"unknown     : {len(unknown)}")
    print(f"{'would copy' if args.dry_run else 'copied'}     : {copied}")
    print(f"skipped     : {skipped} (use --force to overwrite)")
    if unknown:
        print("\nunrecognised files (rename per docs/art-request-v5.md):")
        for name in unknown[:40]:
            print("  -", name)
    if not args.dry_run:
        print(f"\nreport: {report_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
