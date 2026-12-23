"""Repair vertical smear artifacts in the bottom of painted sky plates.

Several generated `*_sky.png` plates came back with a "drag" artifact: the
region below the horizon was smeared into hard vertical streaks, which then
covered the entire play field because the sky layer is fully opaque. Blurring
does not remove them (the streaks are hundreds of pixels wide), so the fix is
to replace that region with a clean vertical gradient derived from the plate's
own row averages.

Only rows below `--start-ratio` are touched, and the transition is a soft ramp,
so the horizon, hills and tents above it stay byte-identical.

    python tools/repair_sky_streaks.py            # dry run, reports only
    python tools/repair_sky_streaks.py --write    # rewrites the plates in place
"""

from __future__ import annotations

import argparse
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

LAYER_DIR = Path(__file__).resolve().parent.parent / "assets" / "backgrounds" / "layers"
SKY_SUFFIX = "_sky.png"
## Smoothing window for the row profile. Wide enough that the streaks cannot
## bleed back into the gradient, narrow enough to keep the horizon falloff.
PROFILE_WINDOW = 240


def _row_profile(image: np.ndarray) -> np.ndarray:
    """Per-row mean colour, smoothed with an edge-padded box filter."""
    height = image.shape[0]
    rows = image.mean(axis=1)
    half = PROFILE_WINDOW // 2
    padded = np.pad(rows, ((half, half), (0, 0)), mode="edge")
    cumulative = np.cumsum(np.vstack([np.zeros((1, 3)), padded]), axis=0)
    profile = (cumulative[PROFILE_WINDOW:] - cumulative[:-PROFILE_WINDOW]) / PROFILE_WINDOW
    return profile[:height]


def _streak_score(image: np.ndarray, start_ratio: float) -> float:
    """Mean per-column deviation from a wide horizontal average."""
    start = int(image.shape[0] * start_ratio)
    band = image[start:].mean(axis=0).mean(axis=1)
    window = min(101, band.size | 1)
    kernel = np.ones(window) / float(window)
    smoothed = np.convolve(band, kernel, mode="same")
    return float(np.abs(band - smoothed).mean())


def repair(path: Path, start_ratio: float, write: bool) -> tuple[float, float]:
    image = Image.open(path).convert("RGB")
    data = np.asarray(image).astype(np.float32)
    height, width, _ = data.shape

    before = _streak_score(data, start_ratio)
    profile = _row_profile(data)
    fill = np.repeat(profile[:, None, :], width, axis=1)

    start_row = height * start_ratio
    ramp = np.clip((np.arange(height) - start_row) / 230.0, 0.0, 1.0)[:, None, None]
    repaired = data * (1.0 - ramp) + fill * ramp

    after = _streak_score(repaired, start_ratio)
    if write:
        backup = path.with_suffix(".png.bak")
        if not backup.exists():
            shutil.copy2(path, backup)
        Image.fromarray(np.clip(repaired, 0, 255).astype(np.uint8)).save(path)
    return before, after


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true", help="rewrite the plates in place")
    parser.add_argument(
        "--start-ratio",
        type=float,
        default=0.40,
        help="fraction of the plate height where the repair ramp begins",
    )
    parser.add_argument("--dir", type=Path, default=LAYER_DIR)
    args = parser.parse_args()

    plates = sorted(args.dir.glob("*" + SKY_SUFFIX))
    if not plates:
        print(f"no sky plates under {args.dir}")
        return 1
    for plate in plates:
        before, after = repair(plate, args.start_ratio, args.write)
        verdict = "repaired" if args.write else "dry-run"
        print(f"{plate.name:28s} streaks {before:5.2f} -> {after:5.2f}  ({verdict})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
