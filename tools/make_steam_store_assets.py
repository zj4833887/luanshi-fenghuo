"""Build Steam store art from assets already tracked in the repository.

The generated files are deterministic composites, not AI-generated art. They
are suitable as Steam-ready layout drafts until the commissioned key art from
docs/art-request-v9-steam.md is delivered.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "steam-store"
LAYERS = ROOT / "assets" / "backgrounds" / "layers"
PORTRAITS = ROOT / "assets" / "portraits"
ARTIFACTS = ROOT / "tests" / "artifacts"

TITLE_FONT = Path(r"C:\Windows\Fonts\STXINGKA.TTF")
BODY_FONT = Path(r"C:\Windows\Fonts\msyh.ttc")
BODY_BOLD_FONT = Path(r"C:\Windows\Fonts\msyhbd.ttc")

IVORY = (244, 232, 205, 255)
GOLD = (224, 171, 77, 255)
RED = (142, 31, 25, 255)
INK = (10, 12, 14, 255)


def font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    if path.exists():
        return ImageFont.truetype(str(path), size)
    fallback = BODY_FONT if BODY_FONT.exists() else BODY_BOLD_FONT
    return ImageFont.truetype(str(fallback), size)


def cover(image: Image.Image, width: int, height: int, focus_y: float = 0.5) -> Image.Image:
    source = image.convert("RGBA")
    scale = max(width / source.width, height / source.height)
    resized = source.resize(
        (max(1, round(source.width * scale)), max(1, round(source.height * scale))),
        Image.Resampling.LANCZOS,
    )
    left = max(0, (resized.width - width) // 2)
    top = max(0, round((resized.height - height) * focus_y))
    return resized.crop((left, top, left + width, top + height))


def contain(image: Image.Image, height: int) -> Image.Image:
    source = image.convert("RGBA")
    height = int(round(height))
    width = max(1, round(source.width * height / source.height))
    return source.resize((width, height), Image.Resampling.LANCZOS)


def composite_background(prefix: str, width: int, height: int) -> Image.Image:
    sky_path = LAYERS / f"{prefix}_sky.png"
    if not sky_path.exists():
        sky_path = ROOT / "assets" / "backgrounds" / f"{prefix}.png"
    canvas = Image.open(sky_path).convert("RGBA")
    for layer in ("far", "mid", "near", "fore"):
        path = LAYERS / f"{prefix}_{layer}.png"
        if path.exists():
            canvas.alpha_composite(Image.open(path).convert("RGBA"))
    return cover(canvas, width, height)


def vertical_gradient(width: int, height: int, top_alpha: int, bottom_alpha: int, color: tuple[int, int, int]) -> Image.Image:
    strip = Image.new("L", (1, height))
    pixels = strip.load()
    for y in range(height):
        ratio = y / max(1, height - 1)
        pixels[0, y] = round(top_alpha + (bottom_alpha - top_alpha) * ratio)
    alpha = strip.resize((width, height))
    overlay = Image.new("RGBA", (width, height), color + (255,))
    overlay.putalpha(alpha)
    return overlay


def horizontal_gradient(width: int, height: int, left_alpha: int, right_alpha: int, color: tuple[int, int, int]) -> Image.Image:
    strip = Image.new("L", (width, 1))
    pixels = strip.load()
    for x in range(width):
        ratio = x / max(1, width - 1)
        pixels[x, 0] = round(left_alpha + (right_alpha - left_alpha) * ratio)
    alpha = strip.resize((width, height))
    overlay = Image.new("RGBA", (width, height), color + (255,))
    overlay.putalpha(alpha)
    return overlay


def add_vignette(image: Image.Image, strength: float = 0.55) -> Image.Image:
    width, height = image.size
    mask = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(mask)
    inset_x = int(width * 0.16)
    inset_y = int(height * 0.10)
    draw.ellipse((inset_x, inset_y, width - inset_x, height - inset_y), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(max(24, width // 12)))
    darkness = Image.new("RGBA", (width, height), (4, 5, 6, 255))
    darkness.putalpha(mask.point(lambda value: round((255 - value) * strength)))
    result = image.convert("RGBA")
    result.alpha_composite(darkness)
    return result


def color_grade(image: Image.Image) -> Image.Image:
    rgb = image.convert("RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(1.06)
    rgb = ImageEnhance.Color(rgb).enhance(0.88)
    return rgb.convert("RGBA")


def glow_layer(portrait: Image.Image, color: tuple[int, int, int], radius: int) -> Image.Image:
    alpha = portrait.getchannel("A").filter(ImageFilter.GaussianBlur(radius))
    glow = Image.new("RGBA", portrait.size, color + (255,))
    glow.putalpha(alpha.point(lambda value: min(255, round(value * 1.4))))
    return glow


def place_portrait(
    canvas: Image.Image,
    name: str,
    center_x: int,
    bottom_y: int,
    target_height: int,
    glow: tuple[int, int, int] = (188, 78, 30),
    flip: bool = False,
    dim: float = 1.0,
) -> None:
    center_x = int(round(center_x))
    bottom_y = int(round(bottom_y))
    target_height = int(round(target_height))
    path = PORTRAITS / f"{name}.png"
    if not path.exists():
        return
    portrait = contain(Image.open(path), target_height)
    if flip:
        portrait = ImageOps.mirror(portrait)
    if dim < 1.0:
        alpha = portrait.getchannel("A")
        rgb = ImageEnhance.Brightness(portrait.convert("RGB")).enhance(dim)
        portrait = rgb.convert("RGBA")
        portrait.putalpha(alpha)
    x = center_x - portrait.width // 2
    y = bottom_y - portrait.height
    radius = max(10, target_height // 45)
    shadow = Image.new("RGBA", portrait.size, (0, 0, 0, 0))
    shadow_alpha = portrait.getchannel("A").filter(ImageFilter.GaussianBlur(radius * 2))
    shadow.putalpha(shadow_alpha.point(lambda value: round(value * 0.7)))
    canvas.alpha_composite(shadow, (x + radius, y + radius))
    canvas.alpha_composite(glow_layer(portrait, glow, radius), (x, y))
    canvas.alpha_composite(portrait, (x, y))


def draw_spaced_text(
    draw: ImageDraw.ImageDraw,
    xy: tuple[int, int],
    text: str,
    text_font: ImageFont.FreeTypeFont,
    fill: tuple[int, int, int, int],
    spacing: int = 0,
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] | None = None,
) -> int:
    x, y = xy
    for char in text:
        draw.text((x, y), char, font=text_font, fill=fill, stroke_width=stroke_width, stroke_fill=stroke_fill)
        box = draw.textbbox((0, 0), char, font=text_font, stroke_width=stroke_width)
        x += box[2] - box[0] + spacing
    return x


def draw_ink_stroke(canvas: Image.Image, box: tuple[int, int, int, int], color: tuple[int, int, int, int]) -> None:
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = box
    draw.polygon(
        [
            (x0, y0 + (y1 - y0) * 0.22),
            (x1 - (x1 - x0) * 0.04, y0),
            (x1, y0 + (y1 - y0) * 0.54),
            (x0 + (x1 - x0) * 0.06, y1),
        ],
        fill=color,
    )
    layer = layer.filter(ImageFilter.GaussianBlur(max(2, canvas.width // 520)))
    canvas.alpha_composite(layer)


def render_key_art(width: int, height: int, background: str = "chapter1") -> Image.Image:
    scale = min(width / 1920, height / 1080)
    canvas = color_grade(composite_background(background, width, height))
    canvas.alpha_composite(horizontal_gradient(width, height, 225, 40, (5, 7, 9)))
    canvas.alpha_composite(vertical_gradient(width, height, 40, 225, (5, 6, 8)))
    canvas = add_vignette(canvas, 0.62)

    glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.ellipse(
        (
            int(width * 0.48),
            int(height * 0.05),
            int(width * 0.95),
            int(height * 0.88),
        ),
        fill=(139, 34, 18, 105),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(int(170 * scale)))
    canvas.alpha_composite(glow)

    draw_ink_stroke(canvas, (int(70 * scale), int(520 * scale), int(1110 * scale), int(690 * scale)), (92, 17, 14, 120))
    place_portrait(canvas, "lvbu", int(1590 * scale), int(1045 * scale), int(650 * scale), (205, 63, 24), flip=True, dim=0.68)
    place_portrait(canvas, "zhangjiao", int(1800 * scale), int(1040 * scale), int(500 * scale), (177, 80, 24), flip=True, dim=0.56)
    place_portrait(canvas, "zhaoyun", int(1080 * scale), int(1085 * scale), int(700 * scale), (178, 112, 42))
    place_portrait(canvas, "zhangfei", int(800 * scale), int(1090 * scale), int(700 * scale), (163, 80, 31))
    place_portrait(canvas, "guanyu", int(500 * scale), int(1100 * scale), int(790 * scale), (212, 126, 39))

    draw = ImageDraw.Draw(canvas)
    title_font = font(TITLE_FONT, int(190 * scale))
    subtitle_font = font(BODY_BOLD_FONT, int(25 * scale))
    small_font = font(BODY_FONT, int(21 * scale))
    badge_font = font(BODY_BOLD_FONT, int(22 * scale))

    title_x = int(102 * scale)
    title_y = int(124 * scale)
    shadow_offset = max(2, int(7 * scale))
    draw_spaced_text(draw, (title_x + shadow_offset, title_y + shadow_offset), "乱世烽火", title_font, (0, 0, 0, 200), int(10 * scale))
    end_x = draw_spaced_text(draw, (title_x, title_y), "乱世烽火", title_font, IVORY, int(10 * scale), max(1, int(2 * scale)), (58, 20, 14, 210))

    line_y = int(360 * scale)
    draw.rectangle((title_x, line_y, int(title_x + 650 * scale), line_y + max(2, int(3 * scale))), fill=GOLD)
    draw_spaced_text(draw, (title_x + int(4 * scale), int(382 * scale)), "THREE KINGDOMS  CO-OP ROGUELITE", subtitle_font, (231, 191, 115, 255), int(4 * scale))
    draw.text((title_x + int(4 * scale), int(425 * scale)), "群雄逐鹿  ·  四人同袍  ·  以战养战", font=small_font, fill=(211, 205, 190, 235))

    badges = ["1–4 人合作", "45 关", "10 首领", "56 道具"]
    badge_x = int(96 * scale)
    badge_y = int(968 * scale)
    badge_h = int(56 * scale)
    for index, label in enumerate(badges):
        bbox = draw.textbbox((0, 0), label, font=badge_font)
        badge_w = bbox[2] - bbox[0] + int(44 * scale)
        draw.rounded_rectangle(
            (badge_x, badge_y, badge_x + badge_w, badge_y + badge_h),
            radius=int(6 * scale),
            fill=(11, 13, 15, 210),
            outline=(178, 124, 49, 220),
            width=max(1, int(2 * scale)),
        )
        draw.text((badge_x + int(22 * scale), badge_y + int(10 * scale)), label, font=badge_font, fill=IVORY)
        badge_x += badge_w + int(14 * scale)

    draw.text(
        (int(width - 430 * scale), int(height - 46 * scale)),
        "STORE KEY ART  ·  PRE-RELEASE COMPOSITE",
        font=font(BODY_FONT, max(12, int(15 * scale))),
        fill=(226, 218, 200, 135),
    )
    return canvas


def render_small_capsule() -> Image.Image:
    width, height = 462, 174
    canvas = color_grade(composite_background("chapter1", width, height))
    canvas.alpha_composite(horizontal_gradient(width, height, 235, 30, (5, 7, 9)))
    canvas = add_vignette(canvas, 0.5)
    place_portrait(canvas, "guanyu", 376, 195, 226, (213, 125, 37))
    draw = ImageDraw.Draw(canvas)
    title_font = font(TITLE_FONT, 74)
    draw_spaced_text(draw, (22, 20), "乱世烽火", title_font, IVORY, 3, 2, (52, 18, 14, 230))
    draw.rectangle((26, 101, 270, 103), fill=GOLD)
    draw.text((27, 111), "四人同袍 · 合作肉鸽", font=font(BODY_BOLD_FONT, 17), fill=(237, 218, 178, 255))
    draw.text((27, 140), "1–4 CO-OP  ·  45 STAGES  ·  10 BOSSES", font=font(BODY_FONT, 10), fill=(222, 205, 171, 220))
    return canvas


def render_library_capsule() -> Image.Image:
    width, height = 600, 900
    canvas = color_grade(composite_background("c2_hulao", width, height))
    canvas.alpha_composite(vertical_gradient(width, height, 180, 245, (4, 6, 8)))
    canvas = add_vignette(canvas, 0.72)
    place_portrait(canvas, "lvbu", 465, 885, 540, (195, 57, 20), flip=True, dim=0.58)
    place_portrait(canvas, "guanyu", 265, 950, 760, (212, 126, 39))
    draw = ImageDraw.Draw(canvas)
    title_font = font(TITLE_FONT, 148)
    draw_spaced_text(draw, (45, 48), "乱世", title_font, IVORY, 20, 3, (46, 15, 11, 235))
    draw_spaced_text(draw, (45, 182), "烽火", title_font, IVORY, 20, 3, (46, 15, 11, 235))
    draw.rectangle((50, 354, 505, 358), fill=GOLD)
    draw.text((54, 374), "三国题材 2.5D 合作肉鸽动作", font=font(BODY_BOLD_FONT, 24), fill=(236, 211, 163, 255))
    draw.text((54, 420), "THREE KINGDOMS CO-OP ROGUELITE", font=font(BODY_BOLD_FONT, 14), fill=(210, 160, 83, 235))
    draw.rounded_rectangle((50, 798, 290, 852), radius=8, fill=(11, 13, 15, 220), outline=GOLD, width=2)
    draw.text((70, 813), "1–4 人合作  ·  10 首领", font=font(BODY_BOLD_FONT, 18), fill=IVORY)
    return canvas


def render_library_hero() -> Image.Image:
    width, height = 3840, 1240
    scale = min(width / 1920, height / 1080)
    canvas = color_grade(composite_background("c2_hulao", width, height))
    canvas.alpha_composite(horizontal_gradient(width, height, 65, 230, (4, 6, 8)))
    canvas.alpha_composite(vertical_gradient(width, height, 20, 175, (4, 5, 7)))
    canvas = add_vignette(canvas, 0.58)
    place_portrait(canvas, "zhaoyun", 1740, 1290, 770 * scale, (173, 106, 42))
    place_portrait(canvas, "zhangfei", 1450, 1290, 790 * scale, (165, 80, 30))
    place_portrait(canvas, "guanyu", 1160, 1300, 880 * scale, (216, 126, 38))
    draw = ImageDraw.Draw(canvas)
    title_font = font(TITLE_FONT, int(210 * scale))
    title_x = int(2380 * scale)
    title_y = int(270 * scale)
    draw_spaced_text(draw, (title_x + 8, title_y + 8), "乱世烽火", title_font, (0, 0, 0, 200), int(12 * scale))
    draw_spaced_text(draw, (title_x, title_y), "乱世烽火", title_font, IVORY, int(12 * scale), 3, (52, 17, 12, 225))
    draw.rectangle((title_x, int(512 * scale), int(title_x + 900 * scale), int(517 * scale)), fill=GOLD)
    draw_spaced_text(
        draw,
        (title_x + 4, int(544 * scale)),
        "THREE KINGDOMS  CO-OP ROGUELITE",
        font(BODY_BOLD_FONT, int(30 * scale)),
        (230, 185, 102, 255),
        int(5 * scale),
    )
    draw.text(
        (title_x + 4, int(612 * scale)),
        "群雄逐鹿  ·  四人同袍  ·  以战养战",
        font=font(BODY_FONT, int(28 * scale)),
        fill=(216, 207, 190, 235),
    )
    return canvas


def render_page_background() -> Image.Image:
    width, height = 1438, 810
    canvas = color_grade(composite_background("chapter5", width, height))
    canvas.alpha_composite(vertical_gradient(width, height, 45, 180, (4, 6, 8)))
    canvas = add_vignette(canvas, 0.78)
    canvas = ImageEnhance.Brightness(canvas.convert("RGB")).enhance(0.72).convert("RGBA")
    return canvas


def render_logo() -> Image.Image:
    width, height = 1280, 720
    canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    seal = (88, 58, 174, 144)
    draw.rounded_rectangle(seal, radius=10, fill=(126, 25, 20, 245), outline=(225, 174, 82, 255), width=5)
    draw.text((107, 73), "烽", font=font(TITLE_FONT, 56), fill=IVORY)
    title_font = font(TITLE_FONT, 180)
    draw_spaced_text(draw, (210, 58), "乱世烽火", title_font, (0, 0, 0, 150), 12)
    draw_spaced_text(draw, (204, 50), "乱世烽火", title_font, IVORY, 12, 3, (54, 17, 12, 230))
    draw.rectangle((210, 278, 1090, 284), fill=GOLD)
    draw_spaced_text(draw, (218, 308), "THREE KINGDOMS  CO-OP ROGUELITE", font(BODY_BOLD_FONT, 34), (232, 190, 108, 255), 5)
    draw.text((218, 370), "群雄逐鹿  ·  四人同袍  ·  以战养战", font=font(BODY_FONT, 30), fill=(230, 222, 203, 240))
    return canvas


def build_contact_sheet(shots_dir: Path, paths: list[Path]) -> None:
    if not paths:
        return
    columns = 2
    rows = math.ceil(len(paths) / columns)
    thumb_w, thumb_h = 768, 432
    gap = 24
    sheet = Image.new("RGB", (columns * thumb_w + (columns + 1) * gap, rows * (thumb_h + 40) + gap), (12, 14, 16))
    draw = ImageDraw.Draw(sheet)
    for index, path in enumerate(paths):
        row, column = divmod(index, columns)
        x = gap + column * (thumb_w + gap)
        y = gap + row * (thumb_h + 40 + gap)
        thumb = Image.open(path).convert("RGB").resize((thumb_w, thumb_h), Image.Resampling.LANCZOS)
        sheet.paste(thumb, (x, y))
        draw.text((x + 8, y + thumb_h + 10), path.stem, font=font(BODY_FONT, 16), fill=(230, 222, 204))
    sheet.save(shots_dir / "contact_sheet.png", optimize=True)


def rebuild_contact_sheet() -> None:
    shots_dir = OUT / "screenshots"
    paths = sorted(
        path for path in shots_dir.glob("screenshot_*.png") if path.name != "contact_sheet.png"
    )
    build_contact_sheet(shots_dir, paths)
    print(f"CONTACT_SHEET_REBUILT count={len(paths)}")


def save_screenshots() -> None:
    sources = [
        ("screenshot_01_main_menu.png", ARTIFACTS / "main_menu.png"),
        ("screenshot_02_character_select.png", ARTIFACTS / "character_select.png"),
        ("screenshot_03_campaign_map.png", ARTIFACTS / "02_campaign_map.png"),
        ("screenshot_04_battle.png", ARTIFACTS / "06_battle_after.png"),
        ("screenshot_05_boss.png", ARTIFACTS / "boss_single.png"),
        ("screenshot_06_loot_shop.png", ARTIFACTS / "shop_in_game.png"),
    ]
    shots_dir = OUT / "screenshots"
    shots_dir.mkdir(parents=True, exist_ok=True)
    saved: list[Path] = []
    for output_name, source in sources:
        if not source.exists():
            continue
        image = Image.open(source).convert("RGB")
        image = ImageOps.fit(image, (1920, 1080), method=Image.Resampling.LANCZOS)
        target = shots_dir / output_name
        image.save(target, optimize=True)
        saved.append(target)
    build_contact_sheet(shots_dir, saved)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--skip-screenshots", action="store_true")
    parser.add_argument("--contact-sheet-only", action="store_true")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)

    if args.contact_sheet_only:
        rebuild_contact_sheet()
        return

    key_art = render_key_art(1920, 1080)
    key_art.convert("RGB").save(OUT / "key_art_master.png", optimize=True)

    main_capsule = render_key_art(1232, 706)
    main_capsule.convert("RGB").save(OUT / "main_capsule.png", optimize=True)

    render_small_capsule().convert("RGB").save(OUT / "small_capsule.png", optimize=True)

    header_capsule = render_key_art(920, 430)
    header_capsule.convert("RGB").save(OUT / "header_capsule.png", optimize=True)

    render_library_capsule().convert("RGB").save(OUT / "library_capsule.png", optimize=True)
    render_library_hero().convert("RGB").save(OUT / "library_hero.png", optimize=True)
    render_page_background().convert("RGB").save(OUT / "page_background.png", optimize=True)
    render_logo().save(OUT / "library_logo.png", optimize=True)

    if not args.skip_screenshots:
        save_screenshots()

    print(f"STEAM_STORE_ASSETS_OK output={OUT}")


if __name__ == "__main__":
    main()
