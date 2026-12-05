"""为新扩充的 12 件道具生成扁平风格图标。

现有 icon_*.png 里有一批是纯色块矢量风（icon_leaf_stem / icon_waves），
这里沿用同一套观感：4 倍超采样、深色描边、元素色填充、透明底。
画师交付专属图后直接同名覆盖即可，代码零改动。
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "ui" / "icon"
SIZE = 256
SS = 4

INK = (34, 28, 24, 255)

COLORS = {
    "G": (214, 164, 65, 255),
    "W": (111, 154, 79, 255),
    "H": (79, 134, 168, 255),
    "F": (192, 85, 58, 255),
    "E": (168, 132, 90, 255),
    "R": (226, 178, 58, 255),
}


def canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def scale(points):
    return [(x * SS, y * SS) for x, y in points]


def poly(d: ImageDraw.ImageDraw, points, fill, outline=INK, width=6):
    d.polygon(scale(points), fill=fill, outline=outline, width=width * SS)


def line(d: ImageDraw.ImageDraw, points, fill=INK, width=6):
    d.line(scale(points), fill=fill, width=width * SS, joint="curve")


def ellipse(d, box, fill, outline=INK, width=6):
    x0, y0, x1, y1 = box
    d.ellipse((x0 * SS, y0 * SS, x1 * SS, y1 * SS), fill=fill,
              outline=outline, width=width * SS)


def arc(d, box, start, end, fill=INK, width=8):
    x0, y0, x1, y1 = box
    d.arc((x0 * SS, y0 * SS, x1 * SS, y1 * SS), start, end,
          fill=fill, width=width * SS)


def bowstring(c):
    """G06 铁胎弓弦：弓臂 + 拉满的弦。"""
    img, d = canvas()
    arc(d, (44, 28, 236, 228), 250, 110, fill=c, width=16)
    line(d, [(72, 62), (72, 194)], fill=INK, width=7)
    line(d, [(72, 62), (176, 128), (72, 194)], fill=c, width=6)
    poly(d, [(168, 120), (200, 128), (168, 136)], c)
    return img


def tally(c):
    """G07 虎符残片：带齿口的半枚虎符。"""
    img, d = canvas()
    body = [(70, 52), (186, 52), (186, 118), (168, 128), (186, 138),
            (186, 204), (70, 204), (70, 138), (88, 128), (70, 118)]
    poly(d, body, c)
    for y in (84, 172):
        line(d, [(92, y), (164, y)], fill=INK, width=7)
    line(d, [(128, 62), (128, 96)], fill=INK, width=6)
    return img


def dao(c):
    """G08 斩马刀铭：弯刀刃 + 铭文刻痕。"""
    img, d = canvas()
    blade = [(58, 196), (96, 176), (188, 52), (208, 64), (128, 196), (74, 212)]
    poly(d, blade, c)
    line(d, [(100, 170), (180, 74)], fill=(250, 244, 230, 255), width=5)
    line(d, [(58, 196), (74, 212)], fill=INK, width=9)
    return img


def scroll_page(c):
    """W06 青囊残页：撕角残页 + 一枝草。"""
    img, d = canvas()
    page = [(66, 46), (180, 46), (196, 74), (196, 206), (66, 206)]
    poly(d, page, (240, 233, 214, 255))
    line(d, [(120, 150), (120, 196)], fill=(96, 132, 72, 255), width=6)
    for y, dx in ((140, -34), (128, 34), (112, -30)):
        poly(d, [(120, y), (120 + dx, y - 26), (120 + dx * 0.55, y - 4)],
             (111, 154, 79, 255), outline=None, width=0)
    line(d, [(90, 92), (150, 92)], fill=INK, width=6)
    line(d, [(90, 112), (128, 112)], fill=INK, width=6)
    return img


def knot(c):
    """W07 同心结：两个交叠的环。"""
    img, d = canvas()
    arc(d, (38, 74, 158, 194), 40, 320, fill=c, width=18)
    arc(d, (98, 74, 218, 194), 220, 140, fill=(150, 190, 112, 255), width=18)
    line(d, [(128, 190), (112, 216)], fill=INK, width=9)
    line(d, [(128, 190), (146, 216)], fill=INK, width=9)
    return img


def blossom(c):
    """W08 杏林春暖：五瓣花。"""
    img, d = canvas()
    cx, cy, r = 128, 124, 44
    for i in range(5):
        a = math.radians(-90 + i * 72)
        px, py = cx + math.cos(a) * r, cy + math.sin(a) * r
        ellipse(d, (px - 34, py - 34, px + 34, py + 34), c)
    ellipse(d, (110, 106, 146, 142), (238, 220, 150, 255))
    line(d, [(128, 158), (128, 214)], fill=(96, 132, 72, 255), width=9)
    return img


def sleeve(c):
    """H06 流云袖：卷云纹的宽袖。"""
    img, d = canvas()
    sleeve = [(52, 96), (128, 70), (206, 104), (192, 168),
              (150, 196), (96, 186), (56, 156)]
    poly(d, sleeve, c)
    line(d, [(78, 132), (118, 116), (150, 134), (184, 118)],
         fill=(226, 240, 248, 255), width=8)
    line(d, [(86, 160), (124, 146), (156, 162), (186, 148)],
         fill=(226, 240, 248, 255), width=8)
    return img


def lake_stone(c):
    """H07 镜湖石：石面 + 倒影横纹。"""
    img, d = canvas()
    ellipse(d, (44, 62, 212, 198), c)
    for y, w in ((102, 52), (128, 40), (152, 26)):
        line(d, [(128 - w, y), (128 + w, y)], fill=(228, 242, 250, 255), width=6)
    ellipse(d, (176, 44, 206, 74), (232, 246, 252, 255))
    return img


def ice_mirror(c):
    """H08 玄冰鉴：六角冰镜。"""
    img, d = canvas()
    pts = [(128, 34), (206, 78), (206, 166), (128, 210), (50, 166), (50, 78)]
    poly(d, pts, c)
    poly(d, [(128, 64), (180, 94), (180, 150), (128, 180), (76, 150), (76, 94)],
         (206, 232, 246, 255), outline=None, width=0)
    line(d, [(128, 74), (128, 170)], fill=(120, 168, 198, 255), width=5)
    line(d, [(92, 104), (164, 146)], fill=(120, 168, 198, 255), width=5)
    return img


def qin(c):
    """F06 焦尾琴弦：琴身 + 五弦。"""
    img, d = canvas()
    body = [(46, 128), (74, 84), (196, 70), (216, 96),
            (196, 178), (74, 172)]
    poly(d, body, c)
    for i in range(4):
        y = 100 + i * 18
        line(d, [(84, y), (196, y + 4)], fill=(250, 238, 214, 255), width=4)
    poly(d, [(46, 128), (60, 106), (60, 150)], (92, 44, 30, 255))
    return img


def token(c):
    """F07 赤焰令：令牌 + 焰纹。"""
    img, d = canvas()
    poly(d, [(74, 44), (182, 44), (182, 212), (128, 190), (74, 212)], c)
    flame = [(128, 96), (150, 132), (138, 132), (156, 166),
             (128, 188), (100, 166), (118, 132), (106, 132)]
    poly(d, flame, (250, 232, 180, 255), outline=None, width=0)
    return img


def feather(c):
    """F08 祝融血羽：羽轴 + 羽枝。"""
    img, d = canvas()
    line(d, [(74, 206), (168, 56)], fill=INK, width=9)
    for i in range(5):
        t = 0.18 + i * 0.15
        x = 74 + (168 - 74) * t
        y = 206 + (56 - 206) * t
        span = 46 - i * 5
        poly(d, [(x, y), (x - span, y - span * 0.35), (x + 6, y - 8)],
             c, outline=None, width=0)
        poly(d, [(x, y), (x + span, y + span * 0.30), (x + 6, y - 8)],
             (214, 118, 92, 255), outline=None, width=0)
    return img


def rammed_earth(c):
    """E06 夯土符：夯土块 + 分层纹。"""
    img, d = canvas()
    poly(d, [(60, 86), (196, 74), (206, 190), (70, 202)], c)
    for y in (112, 138, 164):
        line(d, [(66, y), (200, y - 4)], fill=(120, 92, 62, 255), width=5)
    poly(d, [(112, 46), (144, 42), (150, 92), (116, 96)], (120, 92, 62, 255))
    return img


def mountain_seal(c):
    """E07 镇山印：方形印 + 山形。"""
    img, d = canvas()
    poly(d, [(70, 58), (186, 58), (186, 198), (70, 198)], c)
    poly(d, [(92, 166), (122, 108), (146, 146), (160, 126), (182, 166)],
         (240, 232, 208, 255), outline=None, width=0)
    line(d, [(92, 166), (182, 166)], fill=INK, width=7)
    return img


def cauldron(c):
    """E08 山河鼎：三足鼎。"""
    img, d = canvas()
    body = [(74, 96), (182, 96), (170, 172), (86, 172)]
    poly(d, body, c)
    line(d, [(74, 96), (182, 96)], fill=INK, width=9)
    line(d, [(86, 172), (74, 206)], fill=INK, width=11)
    line(d, [(128, 172), (128, 208)], fill=INK, width=11)
    line(d, [(170, 172), (182, 206)], fill=INK, width=11)
    line(d, [(100, 130), (156, 130)], fill=(240, 232, 208, 255), width=6)
    line(d, [(94, 96), (86, 66)], fill=INK, width=9)
    line(d, [(162, 96), (170, 66)], fill=INK, width=9)
    return img


def tome(c):
    """R06 太平要术：摊开的经卷 + 黄天符。"""
    img, d = canvas()
    left = [(56, 70), (128, 86), (128, 186), (56, 170)]
    right = [(200, 70), (128, 86), (128, 186), (200, 170)]
    poly(d, left, (238, 228, 200, 255))
    poly(d, right, (226, 214, 182, 255))
    poly(d, [(104, 92), (152, 92), (152, 164), (104, 164)], c)
    line(d, [(118, 100), (138, 100)], fill=INK, width=5)
    line(d, [(128, 108), (128, 156)], fill=INK, width=5)
    line(d, [(56, 70), (128, 86), (200, 70)], fill=INK, width=7)
    line(d, [(56, 170), (128, 186), (200, 170)], fill=INK, width=7)
    return img


def halberd(c):
    """R07 霸王戟：月牙刃 + 长杆。"""
    img, d = canvas()
    line(d, [(128, 176), (128, 40)], fill=INK, width=12)
    blade = [(128, 46), (166, 62), (128, 84), (100, 66)]
    poly(d, blade, c)
    moon = [(166, 84), (196, 104), (164, 104), (188, 126), (156, 118)]
    poly(d, moon, c)
    poly(d, [(116, 176), (140, 176), (140, 214), (116, 214)], (250, 236, 200, 255),
          outline=INK, width=6)
    return img


def qingnang(c):
    """R08 青囊天书：医书 + 十字。"""
    img, d = canvas()
    body = [(60, 70), (196, 70), (206, 104), (196, 186), (60, 186), (50, 104)]
    poly(d, body, c)
    line(d, [(60, 70), (196, 70), (206, 104), (196, 186), (60, 186), (50, 104)],
         fill=INK, width=6)
    line(d, [(74, 108), (182, 108)], fill=(238, 232, 206, 255), width=6)
    line(d, [(74, 136), (182, 136)], fill=(238, 232, 206, 255), width=6)
    cross = [(104, 96), (152, 96), (152, 144), (104, 144)]
    poly(d, cross, (224, 238, 224, 255))
    line(d, [(128, 102), (128, 138)], fill=INK, width=7)
    line(d, [(110, 120), (146, 120)], fill=INK, width=7)
    return img


ICONS = {
    "G06": ("bowstring", "G"),
    "G07": ("tally", "G"),
    "G08": ("dao", "G"),
    "W06": ("scroll_page", "W"),
    "W07": ("knot", "W"),
    "W08": ("blossom", "W"),
    "H06": ("sleeve", "H"),
    "H07": ("lake_stone", "H"),
    "H08": ("ice_mirror", "H"),
    "F06": ("qin", "F"),
    "F07": ("token", "F"),
    "F08": ("feather", "F"),
    "E06": ("rammed_earth", "E"),
    "E07": ("mountain_seal", "E"),
    "E08": ("cauldron", "E"),
    "R06": ("tome", "R"),
    "R07": ("halberd", "R"),
    "R08": ("qingnang", "R"),
}

PAINTERS = {
    "bowstring": bowstring,
    "tally": tally,
    "dao": dao,
    "scroll_page": scroll_page,
    "knot": knot,
    "blossom": blossom,
    "sleeve": sleeve,
    "lake_stone": lake_stone,
    "ice_mirror": ice_mirror,
    "qin": qin,
    "token": token,
    "feather": feather,
    "rammed_earth": rammed_earth,
    "mountain_seal": mountain_seal,
    "cauldron": cauldron,
    "tome": tome,
    "halberd": halberd,
    "qingnang": qingnang,
}


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for item_id, (painter, element) in ICONS.items():
        big = PAINTERS[painter](COLORS[element])
        small = big.resize((SIZE, SIZE), Image.LANCZOS)
        target = OUT_DIR / f"icon_{item_id}.png"
        small.save(target)
        print(f"wrote {target.name}")


if __name__ == "__main__":
    main()
