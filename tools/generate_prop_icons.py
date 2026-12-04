"""Generate the six interactable prop icons used in battle scenes."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "ui" / "props"
SIZE = 512

GOLD = (208, 168, 82, 255)
GOLD_DIM = (150, 118, 56, 255)
INK = (28, 30, 30, 255)
PAPER = (230, 220, 198, 255)


def canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    image = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    return image, ImageDraw.Draw(image)


def shadow(draw: ImageDraw.ImageDraw, y: int = 432, width: int = 300) -> None:
    draw.ellipse((256 - width // 2, y - 26, 256 + width // 2, y + 26), fill=(0, 0, 0, 90))
    draw.ellipse((256 - width // 3, y - 16, 256 + width // 3, y + 16), fill=(0, 0, 0, 90))


def outline(draw: ImageDraw.ImageDraw, points, fill, edge=GOLD, width=5):
    draw.polygon(points, fill=fill)
    draw.line(points + [points[0]], fill=edge, width=width, joint="curve")


def chest() -> Image.Image:
    image, draw = canvas()
    shadow(draw)
    body_fill = (74, 45, 28, 255)
    outline(draw, [(116, 230), (396, 230), (420, 410), (92, 410)], body_fill)
    draw.rounded_rectangle((108, 190, 404, 268), radius=26, fill=(92, 56, 34, 255), outline=GOLD, width=5)
    draw.rectangle((108, 250, 404, 272), fill=(52, 32, 20, 255))
    for x in (150, 340):
        draw.rectangle((x, 230, x + 22, 410), fill=(48, 30, 19, 255), outline=GOLD_DIM, width=3)
    draw.rounded_rectangle((232, 266, 280, 326), radius=7, fill=(36, 32, 26, 255), outline=GOLD, width=4)
    draw.ellipse((248, 286, 264, 302), fill=GOLD)
    draw.line((116, 258, 396, 258), fill=(255, 208, 110, 110), width=3)
    return image


def shrine() -> Image.Image:
    image, draw = canvas()
    shadow(draw, 438, 320)
    stone = (49, 72, 72, 255)
    stone_dark = (33, 51, 52, 255)
    outline(draw, [(118, 196), (394, 196), (378, 232), (134, 232)], stone)
    outline(draw, [(150, 214), (362, 214), (352, 242), (160, 242)], stone_dark)
    draw.rounded_rectangle((158, 236, 200, 414), radius=8, fill=stone, outline=GOLD, width=4)
    draw.rounded_rectangle((312, 236, 354, 414), radius=8, fill=stone, outline=GOLD, width=4)
    draw.rounded_rectangle((132, 402, 226, 430), radius=5, fill=stone_dark, outline=GOLD_DIM, width=3)
    draw.rounded_rectangle((286, 402, 380, 430), radius=5, fill=stone_dark, outline=GOLD_DIM, width=3)
    draw.polygon([(256, 118), (292, 196), (220, 196)], fill=(42, 62, 62, 255), outline=GOLD, width=4)
    draw.rectangle((246, 150, 266, 190), fill=PAPER)
    draw.rectangle((250, 156, 262, 178), fill=(180, 54, 42, 255))
    draw.line((198, 214, 198, 404), fill=(255, 232, 186, 80), width=2)
    draw.line((314, 214, 314, 404), fill=(255, 232, 186, 80), width=2)
    return image


def war_drum() -> Image.Image:
    image, draw = canvas()
    shadow(draw, 438, 330)
    draw.line((148, 402, 366, 402), fill=(58, 38, 24, 255), width=16)
    draw.line((176, 398, 150, 440), fill=(58, 38, 24, 255), width=14)
    draw.line((336, 398, 364, 440), fill=(58, 38, 24, 255), width=14)
    draw.ellipse((128, 150, 384, 238), fill=(102, 48, 36, 255), outline=GOLD, width=6)
    draw.rounded_rectangle((128, 190, 384, 356), radius=32, fill=(122, 57, 42, 255), outline=GOLD, width=5)
    draw.ellipse((128, 308, 384, 396), fill=(84, 39, 31, 255), outline=GOLD, width=5)
    draw.ellipse((166, 168, 346, 226), fill=(226, 210, 178, 255), outline=(120, 92, 52, 255), width=4)
    draw.ellipse((202, 180, 310, 214), fill=(196, 174, 138, 255))
    for x in range(160, 371, 42):
        draw.ellipse((x - 5, 244, x + 5, 254), fill=GOLD)
        draw.ellipse((x - 5, 300, x + 5, 310), fill=GOLD)
    draw.line((360, 148, 452, 246), fill=(78, 48, 28, 255), width=15)
    draw.line((356, 142, 364, 156), fill=GOLD, width=7)
    return image


def gambling() -> Image.Image:
    image, draw = canvas()
    shadow(draw, 440, 300)
    draw.ellipse((128, 352, 384, 430), fill=(42, 32, 44, 255), outline=GOLD_DIM, width=4)
    outline(draw, [(162, 306), (206, 250), (330, 250), (362, 306), (330, 386), (196, 386)], (52, 40, 58, 255))
    draw.rectangle((196, 298, 330, 386), fill=(38, 29, 42, 255))
    for pos in ((212, 350), (270, 372)):
        draw.ellipse((pos[0] - 20, pos[1] - 8, pos[0] + 20, pos[1] + 8), fill=GOLD, outline=(90, 62, 24, 255), width=2)
    for x, y, value in ((330, 206, 5), (388, 250, 3)):
        draw.rounded_rectangle((x - 52, y - 52, x + 52, y + 52), radius=14, fill=(228, 218, 198, 255), outline=GOLD_DIM, width=5)
        pips = {
            3: [(-22, -22), (0, 0), (22, 22)],
            5: [(-22, -22), (22, -22), (0, 0), (-22, 22), (22, 22)],
        }[value]
        for px, py in pips:
            draw.ellipse((x + px - 8, y + py - 8, x + px + 8, y + py + 8), fill=(150, 40, 34, 255))
    return image


def furnace() -> Image.Image:
    image, draw = canvas()
    shadow(draw, 440, 310)
    draw.line((172, 340, 142, 436), fill=(56, 44, 30, 255), width=18)
    draw.line((340, 340, 370, 436), fill=(56, 44, 30, 255), width=18)
    draw.line((256, 356, 256, 444), fill=(56, 44, 30, 255), width=16)
    draw.ellipse((120, 208, 392, 300), fill=(70, 54, 36, 255), outline=GOLD, width=6)
    outline(draw, [(132, 246), (380, 246), (338, 376), (174, 376)], (86, 64, 42, 255))
    draw.ellipse((160, 238, 352, 286), fill=(34, 28, 24, 255), outline=GOLD_DIM, width=4)
    for x, y, r, color in ((212, 264, 30, (228, 92, 38, 255)), (266, 258, 36, (255, 148, 48, 255)), (312, 270, 24, (214, 68, 32, 255))):
        draw.ellipse((x - r, y - r // 2, x + r, y + r // 2), fill=color)
    draw.arc((198, 88, 268, 248), 250, 80, fill=(200, 196, 188, 130), width=10)
    draw.arc((260, 62, 330, 238), 260, 95, fill=(200, 196, 188, 100), width=8)
    draw.line((156, 300, 356, 300), fill=(255, 196, 110, 100), width=3)
    return image


def blood_altar() -> Image.Image:
    image, draw = canvas()
    shadow(draw, 442, 340)
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse((126, 236, 386, 438), fill=(150, 24, 26, 110))
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(24)))
    draw = ImageDraw.Draw(image)
    outline(draw, [(126, 312), (386, 312), (404, 420), (108, 420)], (62, 42, 42, 255))
    draw.ellipse((152, 296, 360, 356), fill=(116, 18, 22, 255), outline=GOLD_DIM, width=5)
    draw.ellipse((190, 308, 322, 344), fill=(186, 32, 34, 255))
    draw.ellipse((222, 314, 290, 338), fill=(236, 92, 66, 180))
    for x in (100, 388):
        draw.rectangle((x - 12, 232, x + 12, 336), fill=(216, 206, 186, 255), outline=GOLD_DIM, width=2)
        draw.ellipse((x - 9, 206, x + 9, 240), fill=(246, 164, 66, 255))
        draw.ellipse((x - 4, 212, x + 4, 232), fill=(255, 238, 176, 255))
    draw.line((150, 342, 360, 404), fill=(36, 26, 26, 255), width=9)
    draw.line((362, 342, 154, 404), fill=(36, 26, 26, 255), width=9)
    return image


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, builder in (
        ("chest", chest),
        ("shrine", shrine),
        ("war_drum", war_drum),
        ("gambling", gambling),
        ("furnace", furnace),
        ("blood_altar", blood_altar),
    ):
        image = builder()
        image = image.resize((256, 256), Image.LANCZOS)
        image.save(OUT / f"{name}.png")
        print(name, "->", OUT / f"{name}.png")


if __name__ == "__main__":
    main()
