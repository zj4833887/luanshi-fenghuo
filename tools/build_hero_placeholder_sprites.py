"""Generate placeholder action strips for the six playable heroes.

Real artist sheets are still in flight.  Until they land, this script writes
deterministic placeholder PNGs that already match the production spec so the
whole pipeline (loader, animation, scaling, smoke tests) can be developed and
verified against the real size/format contract.

Spec per hero:
    actions = idle:8, walk:8, attack:6, skill:10, hit:3, death:8
    cell    = 256 x 420
    strip   = (frames * 256) x 420
    feet at y=392, facing right, 40px safe margin

Usage:
    python tools/build_hero_placeholder_sprites.py --dry-run
    python tools/build_hero_placeholder_sprites.py
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets" / "actors" / "heroes_placeholder"

CELL_W = 256
CELL_H = 420
FOOT_Y = 392  # baseline of the character's feet inside a cell
SAFE = 40

ACTIONS: dict[str, int] = {
    "idle": 8,
    "walk": 8,
    "attack": 6,
    "skill": 10,
    "hit": 3,
    "death": 8,
}

# Distinct armor tints per hero so the six placeholders are easy to tell apart.
HEROES: dict[str, tuple[tuple[int, int, int], tuple[int, int, int]]] = {
    "guanyu":    ((34, 104, 46), (196, 184, 96)),    # green + gold
    "zhaoyun":   ((148, 156, 168), (216, 218, 224)),  # silver
    "zhangfei":  ((52, 58, 66), (150, 150, 150)),     # dark iron
    "huangzhong":((112, 80, 46), (206, 166, 96)),     # brown + tan
    "zhugeliang":((226, 226, 220), (116, 164, 186)),  # white + blue sash
    "huaxiong":  ((104, 66, 128), (178, 150, 60)),    # purple + brass
}


def _rgba(color: tuple[int, int, int], alpha: int = 255) -> tuple[int, int, int, int]:
    return (color[0], color[1], color[2], alpha)


def _draw_silhouette(draw: ImageDraw.ImageDraw, hero: str, action: str, frame: int, total: int) -> None:
    """Humanoid silhouette facing right, per-action pose hints."""
    armor, accent = HEROES[hero]
    body_color = _rgba(armor)
    trim_color = _rgba(accent)

    # Skeleton (feet at FOOT_Y, head near the top safe margin).
    head_cx = CELL_W * 0.46
    head_cy = 96.0
    head_r = 34.0
    torso_y = head_cy + head_r + 14.0
    hip_y = torso_y + 84.0
    foot_y = FOOT_Y - 8.0

    lean = 0.0
    crouch = 0.0
    if action == "walk":
        phase = (frame / total) * math.tau
        lean = math.sin(phase) * 6.0
        crouch = maxf(0.0, math.sin(phase)) * 8.0
    elif action == "attack":
        lean = -14.0 if frame < total * 0.45 else 6.0
        crouch = 6.0
    elif action == "skill":
        lean = math.sin(frame * 1.4) * 10.0
        crouch = 4.0
    elif action == "hit":
        lean = -18.0 + frame * 6.0
        crouch = 14.0
    elif action == "death":
        t = frame / maxf(total - 1, 1)
        crouch = 26.0 * t

    # Head.
    draw.ellipse(
        [head_cx - head_r + lean, head_cy - head_r + crouch,
         head_cx + head_r + lean, head_cy + head_r + crouch],
        fill=body_color, outline=trim_color, width=3)
    # Neck.
    draw.line([(head_cx + lean, head_cy + head_r + crouch),
               (head_cx + lean, torso_y + crouch)], fill=trim_color, width=8)
    # Torso.
    draw.polygon([
        (head_cx - 22 + lean, torso_y + crouch),
        (head_cx + 26 + lean, torso_y + crouch),
        (head_cx + 30 + lean, hip_y + crouch),
        (head_cx - 18 + lean, hip_y + crouch),
    ], fill=body_color, outline=trim_color)
    # Belt.
    draw.line([(head_cx - 18 + lean, hip_y - 4 + crouch),
               (head_cx + 30 + lean, hip_y - 4 + crouch)], fill=trim_color, width=6)
    # Arms, one raised for attack/skill.
    shoulder_y = torso_y + 10 + crouch
    front_arm = action in ("attack", "skill")
    raise_amt = -46.0 if front_arm else 16.0
    draw.line([(head_cx + 22 + lean, shoulder_y),
               (head_cx + 58 + lean, shoulder_y + raise_amt)],
              fill=body_color, width=12)
    draw.line([(head_cx - 18 + lean, shoulder_y),
               (head_cx - 52 + lean, shoulder_y + 26.0)],
              fill=body_color, width=12)
    # Weapon: blade/staff for attack and skill.
    if action in ("attack", "skill", "idle"):
        draw.line([(head_cx + 58 + lean, shoulder_y + raise_amt),
                   (head_cx + 78 + lean, shoulder_y + raise_amt - 70.0)],
                  fill=trim_color, width=8)
    # Legs.
    leg_spread = 24.0
    if action == "walk":
        phase = (frame / total) * math.tau
        leg_spread = 12.0 + abs(math.sin(phase)) * 22.0
    elif action == "hit":
        leg_spread = 8.0
    draw.line([(head_cx + lean - 6, hip_y + crouch),
               (head_cx + lean - leg_spread, foot_y - crouch * 0.4)],
              fill=body_color, width=14)
    draw.line([(head_cx + lean + 6, hip_y + crouch),
               (head_cx + lean + leg_spread, foot_y - crouch * 0.4)],
              fill=body_color, width=14)
    # Feet.
    draw.ellipse([head_cx + lean - leg_spread - 10, foot_y - 10 - crouch * 0.4,
                  head_cx + lean - leg_spread + 10, foot_y + 2 - crouch * 0.4],
                 fill=trim_color)
    draw.ellipse([head_cx + lean + leg_spread - 10, foot_y - 10 - crouch * 0.4,
                  head_cx + lean + leg_spread + 10, foot_y + 2 - crouch * 0.4],
                 fill=trim_color)


def maxf(a: float, b: float) -> float:
    return a if a > b else b


def _encode_png(image: Image.Image) -> bytes:
    import io
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def _relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def build(args: argparse.Namespace) -> int:
    total_strips = 0
    total_frames = 0
    written = 0
    skipped = 0
    for hero in sorted(HEROES):
        out_dir = OUTPUT / hero
        if not args.dry_run:
            out_dir.mkdir(parents=True, exist_ok=True)
        for action, frames in ACTIONS.items():
            strip = Image.new("RGBA", (frames * CELL_W, CELL_H), (0, 0, 0, 0))
            draw = ImageDraw.Draw(strip)
            for index in range(frames):
                _draw_silhouette(draw, hero, action, index, frames)
            payload = _encode_png(strip)
            strip_dest = out_dir / f"{action}_strip.png"
            result = _write_or_skip(strip_dest, payload, args.dry_run)
            if result in ("written", "would_write"):
                written += 1
            else:
                skipped += 1
            # Individual frames (nice for the loader's "frames first" path).
            for index in range(frames):
                frame = strip.crop(
                    (index * CELL_W, 0, (index + 1) * CELL_W, CELL_H))
                frame_payload = _encode_png(frame)
                frame_dest = out_dir / f"{hero}_{action}_{index:02d}.png"
                result_f = _write_or_skip(frame_dest, frame_payload, args.dry_run)
                if result_f in ("written", "would_write"):
                    written += 1
                else:
                    skipped += 1
            total_frames += frames
            total_strips += 1
            print(f"[OK] {hero:11s} {action:6s} frames={frames} "
                  f"strip={frames*CELL_W}x{CELL_H} "
                  f"{'would_write' if result == 'would_write' else 'written'}={result}")
    print(f"SUMMARY heroes={len(HEROES)} strips={total_strips} frames={total_frames} "
          f"written={written} skipped={skipped} dry_run={args.dry_run}")
    print(f"output: {_relative(OUTPUT)}")
    return 0


def _write_or_skip(path: Path, payload: bytes, dry_run: bool) -> str:
    existing = path.read_bytes() if path.is_file() else None
    if existing == payload:
        return "skipped"
    if not dry_run:
        path.write_bytes(payload)
    return "would_write" if dry_run else "written"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Generate hero placeholder action strips.")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    return build(args)


if __name__ == "__main__":
    raise SystemExit(main())
