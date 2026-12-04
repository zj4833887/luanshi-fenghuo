"""Record which background layers are still procedurally generated.

The "is this layer still a placeholder?" question cannot be answered reliably
from pixel statistics: a painted night sky can be almost monochrome, while a
flat-vector gradient can contain hundreds of distinct colours. So instead of
guessing, we stamp the exact SHA-256 of every layer we generate.

`background_audit.gd` reads the manifest and reports a layer as a placeholder
only when the file on disk still hashes to a value we generated. The moment an
artist overwrites a file, its hash no longer matches and it counts as real art.

Usage:
    python tools/stamp_background_provenance.py            # stamp all layers
    python tools/stamp_background_provenance.py chapter1   # stamp one stage

Run this after `paint_backgrounds.py` or `generate_parallax_layers.py`.
"""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LAYERS = ROOT / "assets" / "backgrounds" / "layers"
MANIFEST = LAYERS / "_provenance.json"

STAGES = [
    "chapter1", "chapter2", "c2_hulao", "c2_luoyang", "chapter3",
    "chapter4", "chapter5", "hidden_nazhong", "hidden_beimang",
]
SUFFIXES = ["sky", "far", "mid", "near", "fore", "tile"]


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    stages = [only] if only else STAGES

    data: dict[str, dict[str, str]] = {}
    if MANIFEST.exists():
        try:
            data = json.loads(MANIFEST.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, OSError):
            data = {}

    stamped = 0
    missing = 0
    for stage in stages:
        entry = data.setdefault(stage, {})
        for suffix in SUFFIXES:
            path = LAYERS / f"{stage}_{suffix}.png"
            if not path.exists():
                missing += 1
                continue
            entry[suffix] = sha256_of(path)
            stamped += 1

    MANIFEST.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"stamped={stamped} missing={missing} -> {MANIFEST.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
