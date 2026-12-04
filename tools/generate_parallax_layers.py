"""Generate placeholder 2.5D parallax layers for the three-kingdoms stages.

The output is deliberately flat-vector / ink-silhouette so it matches the
existing chapter panoramas.  A concept artist can overwrite every file with the
same name; the game only cares about the naming contract.

Usage:
    python tools/generate_parallax_layers.py

Output:
    assets/backgrounds/layers/<stage>_{sky,far,mid,near,fore}.png
    assets/backgrounds/layers/<stage>_tile.png
"""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

W, H = 2400, 1080
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "backgrounds" / "layers"


def clamp(value: float) -> int:
    return max(0, min(255, int(value)))


def mix(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        clamp(a[0] + (b[0] - a[0]) * t),
        clamp(a[1] + (b[1] - a[1]) * t),
        clamp(a[2] + (b[2] - a[2]) * t),
    )


def vertical_gradient(top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    image = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    for y in range(H):
        color = mix(top, bottom, y / (H - 1))
        draw.line([(0, y), (W, y)], fill=(*color, 255))
    return image


def glow(image: Image.Image, center: tuple[int, int], radius: int, color, strength: int = 70) -> None:
    halo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(halo)
    draw.ellipse(
        [
            center[0] - radius,
            center[1] - radius,
            center[0] + radius,
            center[1] + radius,
        ],
        fill=(*color, strength),
    )
    halo = halo.filter(ImageFilter.GaussianBlur(radius * 0.55))
    image.alpha_composite(halo)


def grain(image: Image.Image, seed: int, amount: int = 7, samples: int = 52000) -> None:
    rnd = random.Random(seed)
    pixels = image.load()
    for _ in range(samples):
        x = rnd.randrange(W)
        y = rnd.randrange(H)
        r, g, b, a = pixels[x, y]
        if a == 0:
            continue
        noise = rnd.randint(-amount, amount)
        pixels[x, y] = (clamp(r + noise), clamp(g + noise), clamp(b + noise), a)


def draw_mountains(
    draw: ImageDraw.ImageDraw,
    base_y: int,
    peaks: list[tuple[int, int, int]],
    color: tuple[int, int, int, int],
) -> None:
    for center_x, height, width in peaks:
        shoulder = width * 0.5
        points = [
            (center_x - shoulder, base_y),
            (center_x - width * 0.26, base_y - height * 0.42),
            (center_x, base_y - height),
            (center_x + width * 0.22, base_y - height * 0.5),
            (center_x + shoulder, base_y),
        ]
        draw.polygon(points, fill=color)


def draw_tent(
    draw: ImageDraw.ImageDraw,
    x: int,
    base_y: int,
    width: int,
    height: int,
    cloth: tuple[int, int, int, int],
    shadow: tuple[int, int, int, int],
) -> None:
    draw.polygon(
        [(x - width // 2, base_y), (x, base_y - height), (x + width // 2, base_y)],
        fill=cloth,
    )
    draw.polygon(
        [
            (x - width // 6, base_y),
            (x, base_y - height * 0.58),
            (x + width // 6, base_y),
        ],
        fill=shadow,
    )
    draw.line([(x, base_y - height), (x, base_y - height * 1.18)], fill=shadow, width=4)


def draw_banner(
    draw: ImageDraw.ImageDraw,
    x: int,
    base_y: int,
    height: int,
    flag: tuple[int, int, int, int],
    pole: tuple[int, int, int, int],
) -> None:
    draw.line([(x, base_y), (x, base_y - height)], fill=pole, width=5)
    top = base_y - height
    draw.polygon(
        [
            (x + 2, top + 6),
            (x + 52, top + 22),
            (x + 30, top + 40),
            (x + 52, top + 58),
            (x + 2, top + 52),
        ],
        fill=flag,
    )


def draw_palisade(
    draw: ImageDraw.ImageDraw,
    x0: int,
    x1: int,
    base_y: int,
    height: int,
    wood: tuple[int, int, int, int],
) -> None:
    step = 26
    for x in range(x0, x1, step):
        jitter = 8 if (x // step) % 3 == 0 else 0
        draw.polygon(
            [
                (x, base_y),
                (x + 4, base_y - height - jitter),
                (x + 16, base_y - height - jitter + 6),
                (x + 20, base_y),
            ],
            fill=wood,
        )


def draw_spears(
    draw: ImageDraw.ImageDraw,
    positions: list[int],
    base_y: int,
    color: tuple[int, int, int, int],
) -> None:
    for index, x in enumerate(positions):
        height = 150 + (index * 37) % 90
        tilt = 10 if index % 2 == 0 else -12
        draw.line([(x, base_y), (x + tilt, base_y - height)], fill=color, width=4)
        draw.polygon(
            [
                (x + tilt, base_y - height - 18),
                (x + tilt - 7, base_y - height + 2),
                (x + tilt + 7, base_y - height + 2),
            ],
            fill=color,
        )


def draw_grass(
    draw: ImageDraw.ImageDraw,
    rnd: random.Random,
    base_y: int,
    color: tuple[int, int, int, int],
) -> None:
    for _ in range(320):
        x = rnd.randrange(W)
        length = rnd.randint(18, 70)
        lean = rnd.randint(-22, 22)
        draw.line([(x, base_y), (x + lean, base_y - length)], fill=color, width=3)


def draw_wall(
    draw: ImageDraw.ImageDraw,
    base_y: int,
    body: tuple[int, int, int, int],
    edge: tuple[int, int, int, int],
) -> None:
    draw.rectangle([240, base_y - 220, 1900, base_y], fill=body)
    for x in range(240, 1900, 74):
        draw.rectangle([x, base_y - 246, x + 36, base_y - 214], fill=body)
    draw.rectangle([760, base_y - 380, 1300, base_y], fill=body)
    draw.rectangle([720, base_y - 410, 1340, base_y - 372], fill=edge)
    draw.pieslice([930, base_y - 190, 1130, base_y + 40], 180, 360, fill=edge)
    for x in (820, 1180):
        draw.rectangle([x, base_y - 336, x + 112, base_y - 300], fill=edge)
        for window in range(3):
            draw.rectangle(
                [x + 18 + window * 30, base_y - 286, x + 38 + window * 30, base_y - 258],
                fill=(210, 150, 60, 220),
            )


def draw_water(
    draw: ImageDraw.ImageDraw,
    base_y: int,
    color: tuple[int, int, int, int],
    highlight: tuple[int, int, int, int],
    rnd: random.Random,
) -> None:
    draw.rectangle([0, base_y, W, H], fill=color)
    for index in range(46):
        y = base_y + 14 + index * 5
        x = rnd.randrange(-120, W)
        length = rnd.randint(120, 420)
        draw.line([(x, y), (x + length, y)], fill=highlight, width=2)


def draw_ships(
    draw: ImageDraw.ImageDraw,
    base_y: int,
    hull: tuple[int, int, int, int],
    sail: tuple[int, int, int, int],
    positions: list[int],
) -> None:
    for index, x in enumerate(positions):
        width = 260 + (index * 41) % 90
        height = 60 + (index * 17) % 26
        draw.polygon(
            [
                (x - width // 2, base_y),
                (x - width // 2 + 34, base_y + height),
                (x + width // 2 - 28, base_y + height),
                (x + width // 2, base_y),
            ],
            fill=hull,
        )
        mast_top = base_y - 240 - (index * 23) % 70
        draw.line([(x, base_y), (x, mast_top)], fill=hull, width=6)
        draw.polygon(
            [
                (x + 6, mast_top + 20),
                (x + 150, mast_top + 70),
                (x + 6, mast_top + 140),
            ],
            fill=sail,
        )


def draw_ridge(
    draw: ImageDraw.ImageDraw,
    base_y: int,
    color: tuple[int, int, int, int],
    rnd: random.Random,
    amplitude: int = 190,
) -> None:
    points = [(0, H)]
    x = 0
    y = base_y
    while x < W:
        points.append((x, y))
        x += rnd.randint(70, 150)
        y = base_y - rnd.randint(-amplitude // 3, amplitude)
    points.append((W, H))
    draw.polygon(points, fill=color)


def draw_bamboo(
    draw: ImageDraw.ImageDraw,
    base_y: int,
    color: tuple[int, int, int, int],
    rnd: random.Random,
    count: int = 26,
) -> None:
    for _ in range(count):
        x = rnd.randrange(W)
        height = rnd.randint(180, 420)
        lean = rnd.randint(-28, 28)
        draw.line([(x, base_y), (x + lean, base_y - height)], fill=color, width=7)
        for node in range(1, 5):
            t = node / 5.0
            nx = int(x + lean * t)
            ny = int(base_y - height * t)
            draw.line([(nx - 16, ny), (nx + 22, ny - 10)], fill=color, width=3)


def draw_poison_mist(image: Image.Image, rnd: random.Random, color) -> None:
    mist = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mist_draw = ImageDraw.Draw(mist)
    for _ in range(30):
        x = rnd.randrange(W)
        y = rnd.randrange(560, 980)
        rx = rnd.randint(120, 300)
        ry = rnd.randint(40, 90)
        mist_draw.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(*color, rnd.randint(14, 34)))
    mist = mist.filter(ImageFilter.GaussianBlur(28))
    image.alpha_composite(mist)


def chapter1_layers() -> dict[str, Image.Image]:
    sky = vertical_gradient((9, 15, 18), (42, 52, 42))
    sun = (1760, 330)
    glow(sky, sun, 190, (208, 170, 90), 55)
    sky_draw = ImageDraw.Draw(sky)
    sky_draw.ellipse([sun[0] - 76, sun[1] - 76, sun[0] + 76, sun[1] + 76], fill=(214, 178, 104, 210))
    for index in range(9):
        y = 160 + index * 58
        length = 520 + index * 90
        sky_draw.line(
            [(300 + index * 130, y), (300 + index * 130 + length, y - 12)],
            fill=(150, 156, 138, 26),
            width=6,
        )
    grain(sky, 11)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_mountains(
        far_draw,
        790,
        [(260, 320, 780), (830, 430, 980), (1510, 290, 720), (2160, 370, 860)],
        (18, 28, 27, 255),
    )
    haze = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    haze_draw = ImageDraw.Draw(haze)
    for y in range(560, 790, 8):
        alpha = int(26 * (1 - (y - 560) / 230))
        haze_draw.rectangle([0, y, W, y + 8], fill=(160, 168, 142, alpha))
    far.alpha_composite(haze)
    grain(far, 12, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    draw_mountains(
        mid_draw,
        850,
        [(120, 210, 640), (640, 280, 760), (1240, 190, 540), (1880, 250, 680)],
        (13, 22, 21, 255),
    )
    draw_tent(mid_draw, 380, 846, 300, 190, (62, 51, 27, 255), (36, 30, 18, 255))
    draw_tent(mid_draw, 690, 850, 240, 150, (54, 45, 25, 255), (33, 28, 17, 255))
    draw_tent(mid_draw, 1560, 846, 320, 200, (58, 48, 26, 255), (35, 29, 17, 255))
    draw_palisade(mid_draw, 1000, 1420, 852, 132, (28, 24, 17, 255))
    draw_banner(mid_draw, 1050, 852, 250, (132, 38, 30, 255), (36, 30, 20, 255))
    draw_banner(mid_draw, 1980, 854, 210, (118, 34, 27, 255), (34, 29, 20, 255))
    grain(mid, 13, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    near_draw.polygon(
        [(0, 862), (520, 842), (1080, 870), (1660, 846), (2400, 866), (2400, 1080), (0, 1080)],
        fill=(12, 15, 14, 255),
    )
    near_draw.rectangle([0, 986, W, 1080], fill=(9, 12, 11, 255))
    for index in range(14):
        x = 80 + index * 176
        near_draw.line([(x, 986), (x + 6, 930)], fill=(24, 27, 23, 255), width=5)
        near_draw.line([(x + 6, 930), (x + 42, 948)], fill=(24, 27, 23, 255), width=3)
    rnd = random.Random(21)
    draw_grass(near_draw, rnd, 990, (18, 22, 18, 255))
    for index in range(60):
        x = rnd.randrange(W)
        y = rnd.randrange(900, 1070)
        radius = rnd.randint(9, 26)
        near_draw.ellipse([x, y, x + radius, y + radius * 0.5], fill=(20, 23, 20, 255))
    grain(near, 14, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(22)
    for index in range(28):
        x = -60 + index * 96
        height = rnd.randint(120, 260)
        fore_draw.line([(x, 1080), (x + 20, 1080 - height)], fill=(4, 7, 6, 255), width=10)
        fore_draw.line(
            [(x + 20, 1080 - height), (x + 56, 1080 - height + 34)],
            fill=(4, 7, 6, 255),
            width=5,
        )
    draw_spears(fore_draw, [120, 430, 1980, 2260], 1080, (4, 7, 6, 255))
    draw_grass(fore_draw, rnd, 1060, (4, 7, 6, 255))
    grain(fore, 15, 4)

    tile = make_ground_tile((15, 18, 16), (8, 10, 9), 31)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def chapter2_layers() -> dict[str, Image.Image]:
    sky = vertical_gradient((8, 16, 25), (54, 66, 67))
    sun = (1490, 330)
    glow(sky, sun, 210, (214, 176, 104), 62)
    sky_draw = ImageDraw.Draw(sky)
    sky_draw.ellipse([sun[0] - 64, sun[1] - 64, sun[0] + 64, sun[1] + 64], fill=(228, 194, 126, 220))
    for index in range(11):
        y = 130 + index * 46
        length = 620 + index * 80
        sky_draw.line(
            [(80 + index * 90, y), (80 + index * 90 + length, y - 8)],
            fill=(160, 174, 168, 24),
            width=5,
        )
    grain(sky, 41)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_mountains(
        far_draw,
        800,
        [(-40, 340, 760), (410, 460, 940), (1010, 300, 700), (1600, 430, 900), (2180, 330, 820)],
        (16, 32, 42, 255),
    )
    haze = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    haze_draw = ImageDraw.Draw(haze)
    for y in range(520, 800, 8):
        haze_draw.rectangle([0, y, W, y + 8], fill=(170, 168, 138, int(24 * (1 - (y - 520) / 280))))
    far.alpha_composite(haze)
    grain(far, 42, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    draw_wall(mid_draw, 862, (13, 21, 27, 255), (9, 15, 20, 255))
    draw_banner(mid_draw, 690, 862, 330, (139, 38, 30, 255), (18, 22, 27, 255))
    draw_banner(mid_draw, 1330, 862, 310, (132, 35, 28, 255), (18, 22, 27, 255))
    for torch_x in (800, 1250):
        glow(mid, (torch_x, 700), 54, (230, 140, 52), 95)
        mid_draw.ellipse([torch_x - 12, 690, torch_x + 12, 724], fill=(244, 166, 66, 235))
    grain(mid, 43, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    near_draw.polygon(
        [(0, 878), (640, 862), (1260, 884), (1880, 864), (2400, 880), (2400, 1080), (0, 1080)],
        fill=(13, 17, 19, 255),
    )
    near_draw.rectangle([0, 992, W, 1080], fill=(9, 11, 13, 255))
    draw_palisade(near_draw, 0, 540, 900, 118, (24, 22, 18, 255))
    draw_palisade(near_draw, 1920, 2400, 900, 118, (24, 22, 18, 255))
    rnd = random.Random(51)
    draw_grass(near_draw, rnd, 995, (18, 22, 21, 255))
    for index in range(48):
        x = rnd.randrange(W)
        y = rnd.randrange(905, 1075)
        radius = rnd.randint(10, 28)
        near_draw.ellipse([x, y, x + radius, y + radius * 0.45], fill=(22, 25, 24, 255))
    grain(near, 44, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(52)
    for index in range(24):
        x = -40 + index * 110
        height = rnd.randint(150, 280)
        fore_draw.line([(x, 1080), (x + 26, 1080 - height)], fill=(4, 7, 9, 255), width=10)
        fore_draw.polygon(
            [
                (x + 18, 1080 - height - 34),
                (x + 2, 1080 - height + 6),
                (x + 40, 1080 - height + 6),
            ],
            fill=(4, 7, 9, 255),
        )
    draw_spears(fore_draw, [260, 520, 1760, 2110], 1080, (4, 7, 9, 255))
    draw_grass(fore_draw, rnd, 1056, (4, 7, 9, 255))
    grain(fore, 45, 4)

    tile = make_ground_tile((18, 20, 20), (9, 11, 12), 61)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def hulao_layers() -> dict[str, Image.Image]:
    """虎牢关：雄关、箭楼、关门与攻城云梯。"""
    layers = chapter2_layers()
    sky = layers["sky"]
    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    draw_wall(mid_draw, 878, (15, 22, 27, 255), (10, 15, 19, 255))
    mid_draw.rectangle([860, 470, 1540, 878], fill=(17, 24, 29, 255))
    mid_draw.rectangle([820, 436, 1580, 474], fill=(12, 18, 22, 255))
    for merlon in range(9):
        x = 830 + merlon * 86
        mid_draw.rectangle([x, 396, x + 48, 440], fill=(12, 18, 22, 255))
    mid_draw.pieslice([1110, 610, 1290, 890], 180, 360, fill=(7, 11, 14, 255))
    for gate_side in (1096, 1284):
        mid_draw.rectangle([gate_side, 620, gate_side + 18, 878], fill=(88, 44, 30, 255))
    for torch_x in (880, 1520):
        glow(mid, (torch_x, 660), 58, (232, 142, 52), 105)
        mid_draw.ellipse([torch_x - 12, 648, torch_x + 12, 682], fill=(248, 172, 72, 235))
    for ladder_x in (420, 1760):
        mid_draw.line([(ladder_x, 980), (ladder_x + 210, 700)], fill=(52, 40, 24, 255), width=12)
        mid_draw.line([(ladder_x + 46, 980), (ladder_x + 256, 700)], fill=(52, 40, 24, 255), width=12)
        for rung in range(6):
            t = rung / 5.0
            x0 = ladder_x + 46.0 * t
            y0 = 980.0 - 280.0 * t
            mid_draw.line([(x0, y0), (x0 + 46, y0)], fill=(42, 32, 20, 255), width=6)
    grain(mid, 62, 5)
    layers["mid"] = mid
    return layers


def luoyang_layers() -> dict[str, Image.Image]:
    """洛阳焚城：燃烧宫阙、断墙、浓烟与火星。"""
    sky = vertical_gradient((18, 12, 16), (88, 46, 34))
    for index in range(7):
        glow(sky, (240 + index * 360, 420 + (index % 2) * 70), 170, (206, 96, 40), 44)
    grain(sky, 63)
    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_mountains(far_draw, 800, [(-40, 300, 700), (560, 390, 900), (1420, 280, 760), (2140, 360, 860)], (38, 26, 24, 255))
    for index in range(26):
        x = 60 + index * 92
        height = 120 + (index * 47) % 210
        far_draw.polygon([(x - 40, 800), (x, 800 - height), (x + 34, 800)], fill=(30, 22, 22, 255))
    grain(far, 64, 4)
    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    rnd = random.Random(64)
    for index, x in enumerate((180, 720, 1320, 1860)):
        height = 280 + index * 30
        roof_y = 880 - height
        mid_draw.rectangle([x, roof_y, x + 270, 880], fill=(24, 18, 18, 255))
        mid_draw.polygon(
            [(x - 46, roof_y + 6), (x + 60, roof_y - 96), (x + 132, roof_y - 34),
             (x + 208, roof_y - 120), (x + 318, roof_y + 6)],
            fill=(16, 12, 13, 255),
        )
        mid_draw.polygon(
            [(x + 150, roof_y + 4), (x + 196, roof_y + 84), (x + 250, roof_y + 4)],
            fill=(10, 8, 9, 255),
        )
        for column in range(3):
            window_x = x + 34 + column * 76
            mid_draw.rectangle(
                [window_x, roof_y + 70, window_x + 36, roof_y + 160],
                fill=(10, 8, 9, 255),
            )
        for flame in range(9):
            fx = x + 20 + flame * 29
            fy = roof_y + rnd.randint(10, 130)
            flame_h = rnd.randint(36, 96)
            mid_draw.polygon(
                [(fx - 12, fy + flame_h), (fx, fy), (fx + 13, fy + flame_h)],
                fill=(214, 82 + rnd.randint(0, 40), 34, 220),
            )
        glow(mid, (x + 128, roof_y + 110), 110, (232, 108, 38), 104)
        mid_draw.rectangle([x - 40, 860, x + 310, 884], fill=(12, 9, 9, 255))
    for smoke_x in (300, 860, 1460, 2040):
        for puff in range(5):
            px = smoke_x + rnd.randint(-70, 70)
            py = 250 + puff * 82 + rnd.randint(-30, 30)
            radius = 60 + puff * 16
            smoke = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            smoke_draw = ImageDraw.Draw(smoke)
            smoke_draw.ellipse([px - radius, py - radius, px + radius, py + radius], fill=(54, 40, 38, 46))
            smoke = smoke.filter(ImageFilter.GaussianBlur(24))
            mid.alpha_composite(smoke)
    grain(mid, 65, 5)
    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    near_draw.polygon([(0, 900), (700, 882), (1420, 908), (2400, 890), (2400, 1080), (0, 1080)], fill=(20, 15, 14, 255))
    near_draw.rectangle([0, 1010, W, 1080], fill=(12, 9, 9, 255))
    rnd = random.Random(66)
    for _ in range(140):
        x = rnd.randrange(W)
        y = rnd.randrange(880, 1060)
        near_draw.line([(x, y), (x + rnd.randint(-40, 40), y - rnd.randint(8, 40))], fill=(40, 28, 22, 255), width=3)
    for _ in range(90):
        x = rnd.randrange(W)
        y = rnd.randrange(240, 820)
        near_draw.ellipse([x, y, x + 3, y + 3], fill=(246, 156, 62, rnd.randint(90, 220)))
    grain(near, 67, 5)
    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    for index in range(24):
        x = -40 + index * 110
        height = 140 + (index * 53) % 180
        fore_draw.line([(x, 1080), (x + 24, 1080 - height)], fill=(5, 4, 5, 255), width=11)
    draw_poison_mist(fore, random.Random(68), (120, 60, 30))
    grain(fore, 69, 4)
    return {
        "sky": sky,
        "far": far,
        "mid": mid,
        "near": near,
        "fore": fore,
        "tile": make_ground_tile((26, 18, 15), (12, 9, 8), 70),
    }


def chapter3_layers() -> dict[str, Image.Image]:
    """官渡：夜色粮仓，远景营火，中景粮囤与哨塔。"""
    sky = vertical_gradient((6, 10, 18), (36, 38, 40))
    moon = (1980, 250)
    glow(sky, moon, 150, (190, 200, 190), 48)
    sky_draw = ImageDraw.Draw(sky)
    sky_draw.ellipse([moon[0] - 52, moon[1] - 52, moon[0] + 52, moon[1] + 52], fill=(206, 210, 190, 220))
    grain(sky, 71)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_mountains(
        far_draw,
        800,
        [(240, 300, 720), (760, 380, 860), (1420, 260, 640), (2060, 340, 780)],
        (17, 23, 27, 255),
    )
    for torch_x in (620, 1180, 1780):
        glow(far, (torch_x, 780), 42, (220, 132, 48), 80)
        far_draw.ellipse([torch_x - 9, 772, torch_x + 9, 792], fill=(236, 156, 64, 220))
    grain(far, 72, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    for x, height in ((420, 210), (700, 250), (1500, 230), (1800, 200)):
        draw_tent(mid_draw, x, 862, 260, height, (58, 48, 28, 255), (33, 28, 18, 255))
    for granary_x in (980, 1180):
        mid_draw.rectangle([granary_x, 690, granary_x + 150, 862], fill=(46, 38, 24, 255))
        mid_draw.polygon(
            [(granary_x - 18, 690), (granary_x + 75, 604), (granary_x + 168, 690)],
            fill=(66, 54, 30, 255),
        )
    draw_banner(mid_draw, 1340, 862, 300, (128, 36, 28, 255), (30, 26, 18, 255))
    draw_palisade(mid_draw, 60, 380, 866, 120, (26, 23, 16, 255))
    grain(mid, 73, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    near_draw.polygon(
        [(0, 880), (700, 866), (1420, 886), (2400, 872), (2400, 1080), (0, 1080)],
        fill=(14, 16, 16, 255),
    )
    near_draw.rectangle([0, 994, W, 1080], fill=(9, 11, 11, 255))
    rnd = random.Random(81)
    for index in range(30):
        x = rnd.randrange(W)
        y = rnd.randrange(920, 1060)
        radius = rnd.randint(18, 44)
        near_draw.ellipse([x, y, x + radius, y + radius * 0.55], fill=(48, 38, 22, 255))
    draw_grass(near_draw, rnd, 998, (18, 20, 17, 255))
    grain(near, 74, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(82)
    for index in range(22):
        x = -50 + index * 118
        height = rnd.randint(140, 300)
        fore_draw.line([(x, 1080), (x + 18, 1080 - height)], fill=(4, 6, 7, 255), width=12)
        fore_draw.line(
            [(x + 18, 1080 - height), (x + 62, 1080 - height + 40)],
            fill=(4, 6, 7, 255),
            width=6,
        )
    draw_grass(fore_draw, rnd, 1058, (4, 6, 7, 255))
    grain(fore, 75, 4)

    tile = make_ground_tile((17, 18, 16), (9, 10, 9), 91)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def chapter4_layers() -> dict[str, Image.Image]:
    """赤壁：长江水寨，水面、战船、火船余烬。"""
    sky = vertical_gradient((10, 14, 26), (62, 48, 42))
    glow(sky, (760, 360), 240, (206, 118, 52), 70)
    sky_draw = ImageDraw.Draw(sky)
    for index in range(12):
        y = 140 + index * 42
        sky_draw.line(
            [(120 + index * 70, y), (900 + index * 90, y - 10)],
            fill=(170, 140, 116, 22),
            width=6,
        )
    grain(sky, 101)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_mountains(
        far_draw,
        760,
        [(280, 220, 640), (900, 300, 760), (1620, 200, 580), (2140, 260, 700)],
        (26, 30, 36, 255),
    )
    draw_water(far_draw, 800, (18, 28, 34, 255), (86, 96, 96, 46), random.Random(102))
    grain(far, 103, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    draw_ships(mid_draw, 812, (22, 24, 26, 255), (94, 86, 70, 235), [380, 880, 1460, 2020])
    for torch_x in (700, 1220, 1760):
        glow(mid, (torch_x, 720), 52, (232, 136, 48), 100)
        mid_draw.ellipse([torch_x - 11, 712, torch_x + 11, 734], fill=(246, 168, 72, 235))
    grain(mid, 104, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    draw_water(near_draw, 892, (12, 20, 26, 255), (110, 126, 128, 54), random.Random(105))
    for index in range(18):
        x = 40 + index * 136
        height = 40 + (index * 29) % 60
        near_draw.line([(x, 1080), (x + 8, 1080 - height)], fill=(10, 16, 20, 255), width=8)
    grain(near, 106, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(107)
    for index in range(20):
        x = -40 + index * 126
        height = rnd.randint(130, 260)
        fore_draw.line([(x, 1080), (x + 30, 1080 - height)], fill=(5, 8, 10, 255), width=11)
    draw_grass(fore_draw, rnd, 1056, (5, 8, 10, 255))
    grain(fore, 108, 4)

    tile = make_ground_tile((20, 26, 28), (10, 14, 16), 111)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def chapter5_layers() -> dict[str, Image.Image]:
    """北伐：剑阁山道，陡峭山脊与栈道。"""
    sky = vertical_gradient((14, 18, 22), (78, 82, 76))
    glow(sky, (1760, 300), 190, (214, 198, 150), 46)
    grain(sky, 131)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_mountains(
        far_draw,
        820,
        [(120, 520, 720), (720, 640, 820), (1440, 560, 760), (2120, 600, 840)],
        (32, 38, 38, 255),
    )
    grain(far, 132, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    draw_ridge(mid_draw, 860, (24, 30, 30, 255), random.Random(133), 260)
    for index in range(10):
        x = 180 + index * 230
        mid_draw.line([(x, 880), (x + 150, 860)], fill=(48, 42, 30, 255), width=9)
        mid_draw.line([(x + 20, 880), (x + 20, 860)], fill=(36, 32, 24, 255), width=5)
        mid_draw.line([(x + 130, 862), (x + 130, 842)], fill=(36, 32, 24, 255), width=5)
    grain(mid, 134, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    draw_ridge(near_draw, 930, (16, 20, 20, 255), random.Random(135), 150)
    near_draw.rectangle([0, 1000, W, 1080], fill=(11, 14, 14, 255))
    grain(near, 136, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(137)
    draw_bamboo(fore_draw, 1080, (4, 7, 7, 255), rnd, 30)
    grain(fore, 138, 4)

    tile = make_ground_tile((20, 21, 19), (10, 11, 10), 141)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def hidden_nazhong_layers() -> dict[str, Image.Image]:
    """南蛮：毒瘴雨林，藤蔓、图腾、低饱和毒绿。"""
    sky = vertical_gradient((10, 20, 16), (44, 58, 38))
    glow(sky, (1200, 340), 260, (128, 156, 84), 40)
    grain(sky, 151)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_ridge(far_draw, 800, (20, 34, 24, 255), random.Random(152), 220)
    for x in (300, 900, 1500, 2100):
        far_draw.rectangle([x, 560, x + 26, 820], fill=(26, 36, 24, 255))
        far_draw.polygon([(x - 20, 566), (x + 13, 500), (x + 46, 566)], fill=(32, 40, 26, 255))
    grain(far, 153, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    rnd = random.Random(154)
    draw_bamboo(mid_draw, 870, (28, 44, 28, 255), rnd, 20)
    for totem_x in (520, 1280, 1960):
        mid_draw.rectangle([totem_x, 640, totem_x + 40, 870], fill=(44, 36, 26, 255))
        mid_draw.ellipse([totem_x - 12, 606, totem_x + 52, 666], fill=(88, 52, 34, 255))
    grain(mid, 155, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    near_draw.polygon(
        [(0, 900), (700, 880), (1420, 906), (2400, 888), (2400, 1080), (0, 1080)],
        fill=(14, 22, 16, 255),
    )
    near_draw.rectangle([0, 1006, W, 1080], fill=(9, 14, 10, 255))
    draw_grass(near_draw, random.Random(156), 1010, (22, 34, 22, 255))
    grain(near, 157, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(158)
    for index in range(24):
        x = -30 + index * 106
        height = rnd.randint(180, 380)
        fore_draw.line([(x, 1080), (x + 16, 1080 - height)], fill=(4, 8, 6, 255), width=9)
        fore_draw.ellipse([x - 26, 1080 - height - 40, x + 58, 1080 - height + 6], fill=(6, 12, 8, 255))
    draw_poison_mist(fore, rnd, (86, 120, 62))
    grain(fore, 159, 4)

    tile = make_ground_tile((22, 30, 20), (10, 16, 11), 161)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def hidden_beimang_layers() -> dict[str, Image.Image]:
    """北邙：阴云、荒冢、残碑，冷紫灰调。"""
    sky = vertical_gradient((12, 10, 18), (56, 48, 56))
    glow(sky, (1100, 320), 280, (128, 96, 128), 40)
    grain(sky, 171)

    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    far_draw = ImageDraw.Draw(far)
    draw_ridge(far_draw, 830, (28, 24, 32, 255), random.Random(172), 240)
    for x in (360, 860, 1360, 1860):
        far_draw.rectangle([x, 620, x + 54, 830], fill=(38, 32, 42, 255))
        far_draw.polygon([(x - 10, 620), (x + 27, 560), (x + 64, 620)], fill=(44, 36, 48, 255))
    grain(far, 173, 4)

    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mid_draw = ImageDraw.Draw(mid)
    rnd = random.Random(174)
    for index in range(16):
        x = 120 + index * 148
        height = rnd.randint(50, 130)
        width = rnd.randint(40, 90)
        mid_draw.ellipse([x - width, 880 - height, x + width, 890], fill=(24, 22, 28, 255))
        mid_draw.rectangle([x - 7, 880 - height - 90, x + 7, 880], fill=(30, 27, 34, 255))
    for index in range(6):
        x = 260 + index * 380
        mid_draw.polygon(
            [(x, 880), (x + 18, 700), (x + 70, 880)],
            fill=(42, 36, 48, 255),
        )
    grain(mid, 175, 5)

    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    near_draw = ImageDraw.Draw(near)
    near_draw.polygon(
        [(0, 900), (760, 884), (1500, 906), (2400, 890), (2400, 1080), (0, 1080)],
        fill=(16, 14, 18, 255),
    )
    near_draw.rectangle([0, 1006, W, 1080], fill=(10, 9, 12, 255))
    draw_grass(near_draw, random.Random(176), 1010, (26, 22, 30, 255))
    grain(near, 177, 5)

    fore = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fore_draw = ImageDraw.Draw(fore)
    rnd = random.Random(178)
    for index in range(22):
        x = -50 + index * 116
        height = rnd.randint(150, 300)
        fore_draw.line([(x, 1080), (x + 22, 1080 - height)], fill=(5, 4, 7, 255), width=10)
        fore_draw.line(
            [(x + 22, 1080 - height), (x + 66, 1080 - height + 32)],
            fill=(5, 4, 7, 255),
            width=5,
        )
    draw_poison_mist(fore, rnd, (84, 72, 96))
    grain(fore, 179, 4)

    tile = make_ground_tile((20, 18, 22), (10, 9, 12), 181)
    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def make_ground_tile(base, dark, seed: int) -> Image.Image:
    width, height = 1024, 256
    tile = Image.new("RGBA", (width, height), (*base, 255))
    draw = ImageDraw.Draw(tile)
    rnd = random.Random(seed)
    for y in range(0, height, 32):
        draw.line([(0, y), (width, y)], fill=(*dark, 70), width=2)
    for _ in range(180):
        x = rnd.randrange(width)
        y = rnd.randrange(height)
        radius = rnd.randint(2, 9)
        draw.ellipse([x, y, x + radius, y + radius * 0.5], fill=(*dark, 90))
    for _ in range(24):
        x = rnd.randrange(width)
        draw.line([(x, 0), (x + rnd.randint(-40, 40), height)], fill=(*dark, 32), width=2)
    return tile


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    stages = {
        "chapter1": chapter1_layers(),
        "chapter2": chapter2_layers(),
        "c2_hulao": hulao_layers(),
        "c2_luoyang": luoyang_layers(),
        "chapter3": chapter3_layers(),
        "chapter4": chapter4_layers(),
        "chapter5": chapter5_layers(),
        "hidden_nazhong": hidden_nazhong_layers(),
        "hidden_beimang": hidden_beimang_layers(),
    }
    for stage, layers in stages.items():
        for suffix, image in layers.items():
            path = OUT / f"{stage}_{suffix}.png"
            image.save(path, "PNG", optimize=True)
            print(f"wrote {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
