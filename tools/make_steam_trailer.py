"""Build a 30-60s 1920x1080 30fps H.264 MP4 trailer from real 0.6.1 captures.

Uses imageio-ffmpeg (pip install imageio-ffmpeg) + Pillow. Frames are real
game captures (docs/steam-store/screenshots) and the v9 key art / logo; no
synthetic gameplay. The output goes to docs/steam-store/trailer/ so it can be
uploaded to Steamworks directly.

Usage:
    python tools/make_steam_trailer.py
    python tools/make_steam_trailer.py --out docs/steam-store/trailer/luanshi_trailer_v1.mp4
"""

from __future__ import annotations

import argparse
import math
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
STORE = ROOT / "docs" / "steam-store"
SHOTS = STORE / "screenshots"
AUDIO = ROOT / "assets" / "audio"
FPS = 30
W, H = 1920, 1080


def load_rgb(path: Path) -> Image.Image:
    return Image.open(path).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)


def fit_cover(path: Path, size: tuple[int, int]) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    target_w, target_h = size
    scale = max(target_w / image.width, target_h / image.height)
    resized = image.resize(
        (int(image.width * scale + 0.5), int(image.height * scale + 0.5)),
        Image.Resampling.LANCZOS,
    )
    left = (resized.width - target_w) // 2
    top = (resized.height - target_h) // 2
    return resized.crop((left, top, left + target_w, top + target_h))


def ease(value: float) -> float:
    value = max(0.0, min(1.0, value))
    return value * value * (3.0 - 2.0 * value)


def ken_burns(image: Image.Image, t: float, zoom_from: float, zoom_to: float) -> Image.Image:
    zoom = zoom_from + (zoom_to - zoom_from) * ease(t)
    if abs(zoom - 1.0) < 0.0005:
        return image
    crop_w = int(W / zoom)
    crop_h = int(H / zoom)
    left = (W - crop_w) // 2
    top = (H - crop_h) // 2
    cropped = image.crop((left, top, left + crop_w, top + crop_h))
    return cropped.resize((W, H), Image.Resampling.LANCZOS)


def fade_to_black(image: Image.Image, amount: float) -> Image.Image:
    if amount <= 0.0:
        return image
    black = Image.new("RGB", image.size, (0, 0, 0))
    return Image.blend(image, black, min(1.0, amount))


def font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    candidates = [
        r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
        r"C:\Windows\Fonts\simsun.ttc",
    ]
    for path in candidates:
        if Path(path).exists():
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return ImageFont.load_default()


def draw_centered(draw: ImageDraw.ImageDraw, text: str, y: int, text_font, fill, shadow: bool = True) -> None:
    box = draw.textbbox((0, 0), text, font=text_font)
    x = (W - (box[2] - box[0])) // 2
    if shadow:
        draw.text((x + 3, y + 3), text, font=text_font, fill=(0, 0, 0, 220))
    draw.text((x, y), text, font=text_font, fill=fill)


def title_card(duration: float, main_text: str, sub_text: str, bg_path: Path, dim: float = 0.45) -> list[Image.Image]:
    frames: list[Image.Image] = []
    base = fit_cover(bg_path, (W, H))
    dark = Image.new("RGBA", (W, H), (0, 0, 0, int(255 * dim)))
    base = Image.alpha_composite(base, dark).convert("RGB")
    total = int(duration * FPS)
    for index in range(total):
        progress = index / max(1, total - 1)
        alpha = ease(min(1.0, progress / 0.18)) * ease(min(1.0, (1.0 - progress) / 0.18))
        frame = base.copy()
        overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw = ImageDraw.Draw(overlay)
        draw_centered(draw, main_text, 360, font(150), (237, 228, 208, int(255 * alpha)))
        draw_centered(draw, sub_text, 570, font(46, bold=False), (212, 160, 23, int(255 * alpha)))
        frame = Image.alpha_composite(frame.convert("RGBA"), overlay).convert("RGB")
        frames.append(fade_to_black(frame, 1.0 - ease(min(1.0, progress / 0.08)) if progress < 0.08 else 0.0))
    return frames


def shot_clip(path: Path, duration: float, zoom_from: float = 1.0, zoom_to: float = 1.08, caption: str = "") -> list[Image.Image]:
    frames: list[Image.Image] = []
    base = load_rgb(path)
    total = int(duration * FPS)
    for index in range(total):
        progress = index / max(1, total - 1)
        frame = ken_burns(base, progress, zoom_from, zoom_to)
        if caption:
            overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            draw = ImageDraw.Draw(overlay)
            fade_in = ease(min(1.0, progress / 0.12))
            bar_alpha = int(170 * fade_in)
            draw.rectangle((0, 0, W, 96), fill=(10, 12, 14, bar_alpha))
            draw.text((80, 24), caption, font=font(44), fill=(237, 228, 208, int(255 * fade_in)))
            frame = Image.alpha_composite(frame.convert("RGBA"), overlay).convert("RGB")
        frames.append(frame)
    return frames


def crossfade_join(a: Image.Image, b: Image.Image, steps: int = 10) -> list[Image.Image]:
    return [Image.blend(a, b, (i + 1) / (steps + 1)) for i in range(steps)]


def build_plan() -> list[tuple[str, list[Image.Image]]]:
    """Returns list of (clip name, frames). Total target ~48 seconds."""
    logo = STORE / "library_logo.png"
    key_art = STORE / "key_art_master.png"
    plan: list[tuple[str, list[Image.Image]]] = []

    # 1) Title over key art (4.0s)
    frames: list[Image.Image] = []
    base = fit_cover(key_art, (W, H))
    total = int(4.0 * FPS)
    for index in range(total):
        progress = index / max(1, total - 1)
        frame = ken_burns(base, progress, 1.02, 1.08)
        alpha = ease(min(1.0, progress / 0.2)) * ease(min(1.0, (1.0 - progress) / 0.15))
        overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw = ImageDraw.Draw(overlay)
        draw.rectangle((0, 0, W, H), fill=(0, 0, 0, int(60 * alpha)))
        if logo.exists():
            mark = Image.open(logo).convert("RGBA")
            scale = 0.55
            mark = mark.resize((int(mark.width * scale), int(mark.height * scale)), Image.Resampling.LANCZOS)
            mark.putalpha(mark.getchannel("A").point(lambda value: int(value * alpha)))
            overlay.alpha_composite(mark, ((W - mark.width) // 2, 90))
        draw_centered(draw, "三国 · 横版 2.5D · 合作肉鸽", 880, font(48, bold=False), (212, 160, 23, int(255 * alpha)))
        draw_centered(draw, "1–4 人同袍出征", 955, font(36, bold=False), (237, 228, 208, int(220 * alpha)))
        frame = Image.alpha_composite(frame.convert("RGBA"), overlay).convert("RGB")
        frames.append(frame)
    plan.append(("title", frames))

    # 2) Gameplay montage: 8 real screenshots, ~3.2s each with captions.
    clips = [
        ("screenshot_01_main_menu.png", "主菜单 · 单人 / 联机入口", 1.02, 1.08),
        ("screenshot_02_character_select.png", "六名武将 · 各有一套技能与变体", 1.02, 1.10),
        ("screenshot_03_campaign_map.png", "7 章 45 关 · 分支选关", 1.02, 1.10),
        ("screenshot_04_battle.png", "横版 2.5D · 纵深走位与连击", 1.00, 1.10),
        ("screenshot_05_boss.png", "10 位名将 Boss · 场地机制与专属 BGM", 1.00, 1.10),
        ("screenshot_06_coop_lobby.png", "1–4 人联机大厅 · 同袍集结", 1.02, 1.08),
        ("screenshot_07_loot_shop.png", "56 件道具 · 五行 3 件套与协同", 1.02, 1.10),
        ("screenshot_08_revive_or_skill.png", "倒地可救援 · 倒计时 30 秒", 1.00, 1.10),
    ]
    for file_name, caption, zoom_from, zoom_to in clips:
        path = SHOTS / file_name
        if not path.exists():
            print(f"SKIP missing {file_name}")
            continue
        plan.append((file_name, shot_clip(path, 3.2, zoom_from, zoom_to, caption)))

    # 3) Closing card (3.5s) over the key art, with logo + tagline.
    frames = []
    base = fit_cover(key_art, (W, H))
    total = int(3.5 * FPS)
    for index in range(total):
        progress = index / max(1, total - 1)
        frame = ken_burns(base, progress, 1.06, 1.0)
        alpha = ease(min(1.0, progress / 0.22))
        overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        draw = ImageDraw.Draw(overlay)
        draw.rectangle((0, 0, W, H), fill=(0, 0, 0, int(90 * alpha)))
        if logo.exists():
            mark = Image.open(logo).convert("RGBA")
            scale = 0.6
            mark = mark.resize((int(mark.width * scale), int(mark.height * scale)), Image.Resampling.LANCZOS)
            mark.putalpha(mark.getchannel("A").point(lambda value: int(value * alpha)))
            overlay.alpha_composite(mark, ((W - mark.width) // 2, 70))
        draw_centered(draw, "即将登陆 Steam", 880, font(64), (237, 228, 208, int(255 * alpha)))
        draw_centered(draw, "添加愿望单，召集同袍", 975, font(40, bold=False), (212, 160, 23, int(255 * alpha)))
        frame = Image.alpha_composite(frame.convert("RGBA"), overlay).convert("RGB")
        frames.append(fade_to_black(frame, max(0.0, (progress - 0.85) / 0.15)))
    plan.append(("closing", frames))
    return plan


def build_audio(out_path: Path, duration: float) -> Path | None:
    music = AUDIO / "music_battle.wav"
    if not music.exists():
        return None
    audio_path = out_path.with_suffix(".wav")
    try:
        import imageio_ffmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    except Exception as error:  # pragma: no cover - optional dependency
        print(f"AUDIO_SKIP {error}")
        return None
    command = [
        ffmpeg, "-y", "-stream_loop", "-1", "-i", str(music),
        "-t", f"{duration:.3f}", "-af", "afade=t=in:st=0:d=1.2,afade=t=out:st=%.2f:d=1.5" % max(0.0, duration - 1.5),
        "-ar", "44100", "-ac", "2", str(audio_path),
    ]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0:
        print("AUDIO_FAILED", result.stderr[-400:])
        return None
    return audio_path


def main() -> int:
    global FPS
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default=str(STORE / "trailer" / "luanshi_trailer_v1.mp4"))
    parser.add_argument("--fps", type=int, default=FPS)
    args = parser.parse_args()
    FPS = args.fps
    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    plan = build_plan()
    total_frames = sum(len(frames) for _, frames in plan)
    duration = total_frames / FPS
    print(f"TRAILER_PLAN clips={len(plan)} frames={total_frames} duration={duration:.2f}s")

    try:
        import imageio_ffmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    except Exception as error:
        print("FFMPEG_MISSING", error)
        return 1

    audio_path = build_audio(out_path, duration)
    silent_path = out_path.with_name(out_path.stem + "_silent.mp4")
    command = [
        ffmpeg, "-y", "-f", "rawvideo", "-vcodec", "rawvideo",
        "-s", f"{W}x{H}", "-pix_fmt", "rgb24", "-r", str(FPS), "-i", "-",
        "-an", "-vcodec", "libx264", "-preset", "medium", "-crf", "20",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(silent_path),
    ]
    process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    assert process.stdin is not None
    written = 0
    previous: Image.Image | None = None
    for _, frames in plan:
        for frame in frames:
            if previous is not None and frame.size != previous.size:
                frame = frame.resize(previous.size)
            process.stdin.write(frame.tobytes())
            written += 1
        previous = frames[-1] if frames else previous
    process.stdin.close()
    stderr = process.stderr.read().decode("utf-8", errors="ignore") if process.stderr else ""
    code = process.wait()
    if code != 0:
        print("ENCODE_FAILED", stderr[-600:])
        return 1
    print(f"TRAILER_SILENT_OK frames={written} path={silent_path}")

    if audio_path is not None and audio_path.exists():
        mux = [
            ffmpeg, "-y", "-i", str(silent_path), "-i", str(audio_path),
            "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest",
            "-movflags", "+faststart", str(out_path),
        ]
        mux_result = subprocess.run(mux, capture_output=True, text=True)
        if mux_result.returncode == 0:
            silent_path.unlink(missing_ok=True)
            audio_path.unlink(missing_ok=True)
            print(f"TRAILER_OK path={out_path} bytes={out_path.stat().st_size}")
            return 0
        print("MUX_FAILED", mux_result.stderr[-400:])
    silent_path.replace(out_path)
    print(f"TRAILER_OK_NO_AUDIO path={out_path} bytes={out_path.stat().st_size}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
