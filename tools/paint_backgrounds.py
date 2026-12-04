"""Paint the nine stage backdrops with multi-octave noise terrain.

This replaces the flat-vector placeholders with layered, atmospheric art that
still follows the exact same delivery contract, so a real painter can overwrite
any single file without touching code:

    assets/backgrounds/layers/<stage>_{sky,far,mid,near,fore}.png   2400x1080 RGBA
    assets/backgrounds/layers/<stage>_tile.png                     1024x256  RGBA

The engine only cares about the naming + size contract.  Everything here is
generated from value noise + Pillow compositing, so it runs offline and needs
no external image assets.

Usage:
    python tools/paint_backgrounds.py            # all nine stages
    python tools/paint_backgrounds.py chapter1   # one stage
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 2400, 1080
TILE_W, TILE_H = 1024, 256
GROUND_Y = 980
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "backgrounds" / "layers"


# --------------------------------------------------------------------------
# noise helpers
# --------------------------------------------------------------------------

def value_noise(width: int, height: int, cells: int, seed: int) -> np.ndarray:
    """Smooth 0..1 value noise built by bilinear-upsampling a random grid."""
    rng = np.random.default_rng(seed)
    grid_h = max(2, int(cells * height / max(width, 1)))
    grid = rng.random((max(2, grid_h), max(2, cells))).astype(np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    img = img.resize((width, height), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def fbm(width: int, height: int, octaves: int, base_cells: int, seed: int,
        gain: float = 0.5) -> np.ndarray:
    """Fractal brownian motion: sum of octaves at increasing frequency."""
    out = np.zeros((height, width), dtype=np.float32)
    amp = 1.0
    total = 0.0
    cells = base_cells
    for octave in range(octaves):
        out += value_noise(width, height, cells, seed + octave * 977) * amp
        total += amp
        amp *= gain
        cells *= 2
    return out / max(total, 1e-6)


def ridge_line(width: int, base_y: int, amplitude: int, cells: int, seed: int,
               sharpness: float = 1.6) -> np.ndarray:
    """One silhouette profile in pixel space, ridge-shaped (peaks, not blobs)."""
    n = fbm(width, 1, 5, cells, seed, gain=0.55)[0]
    shaped = np.abs(n - 0.5) * 2.0
    shaped = np.power(np.clip(shaped, 0.0, 1.0), sharpness)
    return base_y - shaped * amplitude


def fill_below(points: np.ndarray, height: int, color: tuple[int, int, int, int]) -> Image.Image:
    """Rasterise a ridge profile into a filled silhouette."""
    layer = Image.new("RGBA", (len(points), height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    poly = [(x, float(points[x])) for x in range(len(points))]
    poly.append((len(points) - 1, height))
    poly.append((0, height))
    draw.polygon(poly, fill=color)
    return layer


def rim_light(points: np.ndarray, height: int, color: tuple[int, int, int],
              width: int = 3, alpha: int = 110) -> Image.Image:
    """Thin light line riding the crest, sells the volume."""
    layer = Image.new("RGBA", (len(points), height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for x in range(1, len(points) - 1):
        slope = points[x + 1] - points[x - 1]
        if slope > 0.6:  # only faces catching light
            continue
        y = float(points[x])
        draw.line([(x, y), (x, y + width)], fill=(*color, alpha), width=1)
    return layer


def soft_mask(width: int, height: int, top: int, bottom: int,
              strength: int = 90) -> Image.Image:
    """Vertical alpha ramp used for atmospheric haze."""
    ramp = np.zeros((height, width), dtype=np.uint8)
    span = max(bottom - top, 1)
    for y in range(top, min(bottom, height)):
        ramp[y, :] = int(strength * (1.0 - (y - top) / span))
    return Image.fromarray(ramp, mode="L")


def apply_haze(image: Image.Image, fog: tuple[int, int, int], top: int, bottom: int,
               strength: int) -> Image.Image:
    haze = Image.new("RGBA", image.size, (*fog, 255))
    haze.putalpha(soft_mask(image.width, image.height, top, bottom, strength))
    return Image.alpha_composite(image, haze)


def paper_grain(image: Image.Image, seed: int, amount: float = 4.0) -> Image.Image:
    rng = np.random.default_rng(seed)
    arr = np.asarray(image, dtype=np.float32)
    noise = rng.normal(0.0, amount, (image.height, image.width, 1)).astype(np.float32)
    rgb = np.clip(arr[:, :, :3] + noise, 0, 255)
    arr[:, :, :3] = rgb
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


# --------------------------------------------------------------------------
# shared scenery primitives
# --------------------------------------------------------------------------

def vertical_gradient(top: tuple[int, int, int], bottom: tuple[int, int, int],
                      height: int = H, width: int = W) -> Image.Image:
    ramp = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    top_arr = np.array(top, dtype=np.float32)[None, None, :]
    bot_arr = np.array(bottom, dtype=np.float32)[None, None, :]
    rgb = top_arr + (bot_arr - top_arr) * ramp
    rgb = np.repeat(rgb, width, axis=1)
    alpha = np.full((height, width, 1), 255.0, dtype=np.float32)
    return Image.fromarray(np.concatenate([rgb, alpha], axis=2).astype(np.uint8), "RGBA")


def add_glow(image: Image.Image, center: tuple[int, int], radius: int,
             color: tuple[int, int, int], strength: int = 70,
             falloff: float = 2.2) -> Image.Image:
    """Radial light with a physically-plausible falloff (not a flat disc)."""
    h, w = image.height, image.width
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.sqrt((xx - center[0]) ** 2 + (yy - center[1]) ** 2) / max(radius, 1)
    intensity = np.clip(1.0 - dist, 0.0, 1.0) ** falloff
    glow = np.zeros((h, w, 4), dtype=np.float32)
    glow[:, :, 0] = color[0]
    glow[:, :, 1] = color[1]
    glow[:, :, 2] = color[2]
    glow[:, :, 3] = intensity * strength
    return Image.alpha_composite(image, Image.fromarray(glow.astype(np.uint8), "RGBA"))


def add_clouds(image: Image.Image, seed: int, color: tuple[int, int, int],
               alpha: int = 70, y_top: int = 40, y_bottom: int = 520,
               scale: int = 14) -> Image.Image:
    """Volumetric-ish clouds: stretched fbm masked by a soft vertical band."""
    n = fbm(W, H, 5, scale, seed, gain=0.58)
    n = np.clip((n - 0.42) * 3.4, 0.0, 1.0)
    band = np.zeros((H, W), dtype=np.float32)
    for y in range(y_top, min(y_bottom, H)):
        t = (y - y_top) / max(y_bottom - y_top, 1)
        band[y, :] = math.sin(math.pi * t) ** 0.8
    mask = (n * band * alpha).astype(np.uint8)
    cloud = Image.new("RGBA", (W, H), (*color, 255))
    cloud.putalpha(Image.fromarray(mask, "L").filter(ImageFilter.GaussianBlur(6)))
    return Image.alpha_composite(image, cloud)


def add_stars(image: Image.Image, seed: int, count: int = 260) -> Image.Image:
    rng = random.Random(seed)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for _ in range(count):
        x = rng.randrange(W)
        y = rng.randrange(0, 520)
        r = rng.choice([1, 1, 1, 2])
        a = rng.randint(40, 190)
        draw.ellipse([x, y, x + r, y + r], fill=(226, 232, 240, a))
    return Image.alpha_composite(image, layer.filter(ImageFilter.GaussianBlur(0.6)))


def add_fog_band(image: Image.Image, seed: int, color: tuple[int, int, int],
                 y_center: int, thickness: int, alpha: int) -> Image.Image:
    rng = random.Random(seed)
    fog = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(fog)
    for _ in range(46):
        x = rng.randrange(-300, W)
        y = y_center + rng.randint(-thickness // 2, thickness // 2)
        rx = rng.randint(320, 760)
        ry = rng.randint(28, 74)
        draw.ellipse([x - rx, y - ry, x + rx, y + ry],
                     fill=(*color, rng.randint(alpha // 3, alpha)))
    fog = fog.filter(ImageFilter.GaussianBlur(38))
    return Image.alpha_composite(image, fog)


def draw_tent(draw: ImageDraw.ImageDraw, x: int, base_y: int, width: int, height: int,
              cloth: tuple[int, int, int, int], shadow: tuple[int, int, int, int],
              light: tuple[int, int, int, int] | None = None) -> None:
    half = width // 2
    draw.polygon([(x - half, base_y), (x, base_y - height), (x + half, base_y)], fill=cloth)
    # shaded right face
    draw.polygon([(x, base_y - height), (x + half, base_y), (x, base_y)], fill=shadow)
    if light is not None:
        draw.polygon([(x - half, base_y), (x, base_y - height), (x - half // 3, base_y)],
                     fill=light)
    draw.line([(x, base_y - height), (x, base_y - int(height * 1.16))],
              fill=shadow, width=4)
    # door slit
    draw.polygon([(x - 10, base_y), (x, base_y - int(height * 0.55)), (x + 10, base_y)],
                 fill=shadow)


def draw_banner(draw: ImageDraw.ImageDraw, x: int, base_y: int, height: int,
                flag: tuple[int, int, int, int], pole: tuple[int, int, int, int]) -> None:
    draw.line([(x, base_y), (x, base_y - height)], fill=pole, width=5)
    top = base_y - height
    draw.polygon([(x + 2, top + 6), (x + 58, top + 24), (x + 30, top + 42),
                  (x + 58, top + 60), (x + 2, top + 54)], fill=flag)


def draw_palisade(draw: ImageDraw.ImageDraw, x0: int, x1: int, base_y: int, height: int,
                  wood: tuple[int, int, int, int],
                  dark: tuple[int, int, int, int]) -> None:
    step = 24
    rng = random.Random(x0 * 31 + base_y)
    for index, x in enumerate(range(x0, x1, step)):
        jitter = rng.randint(-6, 10)
        top = base_y - height + jitter
        draw.polygon([(x, base_y), (x + 4, top), (x + 15, top + 7), (x + 19, base_y)],
                     fill=wood)
        if index % 3 == 0:
            draw.line([(x + 8, base_y), (x + 10, top + 8)], fill=dark, width=1)
    draw.rectangle([x0, base_y - height * 0.45, x1, base_y - height * 0.45 + 8], fill=dark)


def draw_wall(draw: ImageDraw.ImageDraw, base_y: int, body: tuple[int, int, int, int],
              edge: tuple[int, int, int, int], gate: bool = True) -> None:
    draw.rectangle([180, base_y - 240, 2020, base_y], fill=body)
    for x in range(180, 2020, 72):
        draw.rectangle([x, base_y - 268, x + 38, base_y - 234], fill=body)
    draw.rectangle([820, base_y - 430, 1240, base_y], fill=body)
    draw.rectangle([780, base_y - 462, 1280, base_y - 420], fill=edge)
    if gate:
        draw.pieslice([990, base_y - 210, 1070, base_y + 60], 180, 360, fill=edge)
        draw.rectangle([985, base_y - 120, 1075, base_y], fill=edge)
    for x in (860, 1120):
        draw.rectangle([x, base_y - 388, x + 96, base_y - 352], fill=edge)
        for window in range(3):
            draw.rectangle([x + 14 + window * 28, base_y - 336,
                            x + 32 + window * 28, base_y - 306],
                           fill=(226, 158, 66, 210))


def draw_grass(draw: ImageDraw.ImageDraw, rng: random.Random, base_y: int,
               color: tuple[int, int, int, int], count: int = 420,
               spread: int = 70) -> None:
    for _ in range(count):
        x = rng.randrange(-20, W + 20)
        length = rng.randint(10, spread)
        lean = rng.randint(-16, 16)
        draw.line([(x, base_y + rng.randint(-6, 6)), (x + lean, base_y - length)],
                  fill=color, width=rng.choice([1, 1, 2]))


def draw_rocks(draw: ImageDraw.ImageDraw, rng: random.Random, base_y: int,
               light: tuple[int, int, int, int], dark: tuple[int, int, int, int]) -> None:
    for _ in range(150):
        x = rng.randrange(-40, W + 40)
        y = rng.randrange(base_y - 20, min(base_y + 90, H))
        rx = rng.randint(4, 22)
        ry = max(2, int(rx * rng.uniform(0.35, 0.6)))
        draw.ellipse([x, y, x + rx, y + ry], fill=dark)
        draw.ellipse([x, y, x + rx, y + max(2, ry // 2)], fill=light)


def make_ground_tile(base: tuple[int, int, int], dark: tuple[int, int, int],
                     light: tuple[int, int, int], seed: int) -> Image.Image:
    """Seamless ground strip: noise texture with wrap-around sampling."""
    rng = np.random.default_rng(seed)
    n = fbm(TILE_W, TILE_H, 5, 12, seed, gain=0.55)
    n2 = fbm(TILE_W, TILE_H, 4, 48, seed + 31, gain=0.5)
    mix = np.clip(n * 0.7 + n2 * 0.3, 0.0, 1.0)[:, :, None]
    base_arr = np.array(base, dtype=np.float32)[None, None, :]
    dark_arr = np.array(dark, dtype=np.float32)[None, None, :]
    light_arr = np.array(light, dtype=np.float32)[None, None, :]
    rgb = np.where(mix < 0.5,
                   dark_arr + (base_arr - dark_arr) * (mix * 2.0),
                   base_arr + (light_arr - base_arr) * ((mix - 0.5) * 2.0))
    alpha = np.full((TILE_H, TILE_W, 1), 255.0, dtype=np.float32)
    tile = Image.fromarray(np.concatenate([rgb, alpha], axis=2).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(tile)
    # pebbles, wrapped horizontally so the seam is invisible
    for _ in range(260):
        x = rng.integers(0, TILE_W)
        y = rng.integers(0, TILE_H)
        r = rng.integers(2, 9)
        shade = rng.integers(0, 2)
        color = light if shade else dark
        for offset in (-TILE_W, 0, TILE_W):
            draw.ellipse([x + offset, y, x + offset + r, y + r * 0.6], fill=(*color, 120))
    return tile


# --------------------------------------------------------------------------
# stage palettes
# --------------------------------------------------------------------------

STAGES = {
    "chapter1": {
        "sky": ((7, 13, 20), (54, 62, 52)),
        "sun": (1760, 300, (226, 184, 104), 96),
        "fog": (128, 140, 116),
        "far": (26, 38, 38),
        "mid": (18, 28, 26),
        "near": (11, 15, 14),
        "fore": (5, 8, 7),
        "accent": (150, 40, 32),
        "cloud": (150, 160, 150),
        "night": False,
        "theme": "camp",
    },
    "chapter2": {
        "sky": ((6, 12, 22), (62, 68, 66)),
        "sun": (1480, 330, (238, 202, 138), 104),
        "fog": (132, 138, 128),
        "far": (28, 44, 54),
        "mid": (18, 28, 34),
        "near": (12, 17, 19),
        "fore": (5, 8, 10),
        "accent": (152, 42, 32),
        "cloud": (158, 166, 160),
        "night": False,
        "theme": "fortress",
    },
    "c2_hulao": {
        "sky": ((8, 10, 18), (74, 60, 54)),
        "sun": (1180, 300, (244, 186, 116), 92),
        "fog": (140, 128, 112),
        "far": (34, 38, 44),
        "mid": (20, 24, 30),
        "near": (13, 15, 17),
        "fore": (5, 6, 8),
        "accent": (168, 48, 30),
        "cloud": (168, 158, 146),
        "night": False,
        "theme": "gate",
    },
    "c2_luoyang": {
        "sky": ((18, 10, 12), (116, 58, 38)),
        "sun": (900, 420, (248, 132, 48), 118),
        "fog": (150, 92, 62),
        "far": (52, 30, 28),
        "mid": (32, 20, 20),
        "near": (20, 13, 12),
        "fore": (8, 5, 5),
        "accent": (208, 92, 32),
        "cloud": (140, 96, 82),
        "night": False,
        "theme": "burning_city",
    },
    "chapter3": {
        "sky": ((5, 8, 16), (44, 48, 54)),
        "sun": (1980, 240, (206, 212, 198), 74),
        "fog": (108, 118, 124),
        "far": (24, 32, 38),
        "mid": (16, 22, 24),
        "near": (10, 13, 14),
        "fore": (4, 6, 7),
        "accent": (140, 44, 30),
        "cloud": (130, 138, 140),
        "night": True,
        "theme": "granary",
    },
    "chapter4": {
        "sky": ((8, 12, 26), (86, 62, 50)),
        "sun": (700, 380, (248, 148, 66), 112),
        "fog": (128, 110, 96),
        "far": (28, 34, 46),
        "mid": (18, 24, 32),
        "near": (10, 16, 22),
        "fore": (4, 7, 10),
        "accent": (196, 96, 34),
        "cloud": (146, 130, 120),
        "night": False,
        "theme": "river",
    },
    "chapter5": {
        "sky": ((16, 20, 26), (96, 98, 88)),
        "sun": (1720, 280, (232, 216, 168), 84),
        "fog": (150, 152, 140),
        "far": (44, 52, 50),
        "mid": (26, 32, 30),
        "near": (16, 20, 18),
        "fore": (6, 8, 8),
        "accent": (120, 100, 56),
        "cloud": (170, 172, 164),
        "night": False,
        "theme": "mountain_pass",
    },
    "hidden_nazhong": {
        "sky": ((8, 16, 12), (52, 66, 40)),
        "sun": (1200, 300, (176, 196, 112), 62),
        "fog": (108, 130, 84),
        "far": (26, 42, 28),
        "mid": (18, 30, 20),
        "near": (12, 20, 13),
        "fore": (5, 9, 6),
        "accent": (92, 132, 60),
        "cloud": (128, 148, 112),
        "night": False,
        "theme": "jungle",
    },
    "hidden_beimang": {
        "sky": ((10, 8, 18), (64, 54, 70)),
        "sun": (1080, 290, (196, 172, 220), 66),
        "fog": (112, 102, 124),
        "far": (34, 30, 42),
        "mid": (24, 20, 30),
        "near": (16, 13, 20),
        "fore": (6, 5, 9),
        "accent": (124, 96, 156),
        "cloud": (140, 130, 152),
        "night": True,
        "theme": "graveyard",
    },
}


# --------------------------------------------------------------------------
# per-theme mid-ground scenery
# --------------------------------------------------------------------------

def paint_mid_scenery(layer: Image.Image, cfg: dict, seed: int) -> Image.Image:
    draw = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    theme = cfg["theme"]
    base_y = 862
    mid = cfg["mid"]
    dark = tuple(max(0, c - 7) for c in mid)
    light = tuple(min(255, c + 26) for c in mid)
    accent = cfg["accent"]

    if theme == "camp":
        draw_tent(draw, 360, base_y, 320, 210, (*light, 255), (*mid, 255), (*mid, 255))
        draw_tent(draw, 700, base_y, 240, 160, (*mid, 255), (*dark, 255))
        draw_tent(draw, 1580, base_y, 340, 220, (*light, 255), (*mid, 255), (*mid, 255))
        draw_palisade(draw, 1000, 1440, base_y, 148, (*dark, 255), (0, 0, 0, 160))
        draw_banner(draw, 1050, base_y, 280, (*accent, 255), (*dark, 255))
        draw_banner(draw, 1980, base_y, 230, (*accent, 255), (*dark, 255))
        for torch_x in (940, 1500):
            layer = add_glow(layer, (torch_x, base_y - 60), 70, (240, 152, 60), 82)
            draw = ImageDraw.Draw(layer)
            draw.ellipse([torch_x - 8, base_y - 76, torch_x + 8, base_y - 52],
                         fill=(250, 176, 82, 230))
    elif theme in ("fortress", "gate"):
        draw_wall(draw, base_y, (*mid, 255), (*dark, 255))
        draw_banner(draw, 640, base_y, 350, (*accent, 255), (*dark, 255))
        draw_banner(draw, 1420, base_y, 330, (*accent, 255), (*dark, 255))
        for torch_x in (780, 1290):
            layer = add_glow(layer, (torch_x, base_y - 150), 78, (244, 154, 62), 96)
            draw = ImageDraw.Draw(layer)
            draw.ellipse([torch_x - 9, base_y - 166, torch_x + 9, base_y - 138],
                         fill=(252, 180, 84, 235))
        if theme == "gate":
            for ladder_x in (330, 1830):
                draw.line([(ladder_x, base_y + 100), (ladder_x + 220, base_y - 250)],
                          fill=(*light, 255), width=13)
                draw.line([(ladder_x + 48, base_y + 100), (ladder_x + 268, base_y - 250)],
                          fill=(*light, 255), width=13)
                for rung in range(7):
                    t = rung / 6.0
                    x0 = ladder_x + 48.0 * t
                    y0 = base_y + 100.0 - 350.0 * t
                    draw.line([(x0, y0), (x0 + 48, y0)], fill=(*light, 255), width=6)
    elif theme == "burning_city":
        for index, x in enumerate((160, 700, 1300, 1840)):
            height = 300 + index * 34
            roof_y = base_y - height
            draw.rectangle([x, roof_y, x + 290, base_y], fill=(*mid, 255))
            draw.polygon([(x - 54, roof_y + 8), (x + 62, roof_y - 104),
                          (x + 140, roof_y - 36), (x + 222, roof_y - 130),
                          (x + 344, roof_y + 8)], fill=(*dark, 255))
            draw.polygon([(x + 156, roof_y + 4), (x + 206, roof_y + 92),
                          (x + 262, roof_y + 4)], fill=(0, 0, 0, 200))
            for column in range(3):
                wx = x + 36 + column * 80
                draw.rectangle([wx, roof_y + 78, wx + 38, roof_y + 172],
                               fill=(10, 6, 6, 235))
            for flame in range(10):
                fx = x + 22 + flame * 30
                fy = roof_y + rng.randint(6, 140)
                fh = rng.randint(40, 104)
                draw.polygon([(fx - 13, fy + fh), (fx, fy), (fx + 14, fy + fh)],
                             fill=(224, 104 + rng.randint(0, 46), 38, 216))
            layer = add_glow(layer, (x + 140, roof_y + 120), 130, (250, 132, 44), 108)
            draw = ImageDraw.Draw(layer)
            draw.rectangle([x - 46, base_y - 26, x + 336, base_y], fill=(12, 8, 8, 240))
        for smoke_x in (300, 860, 1460, 2040):
            for puff in range(6):
                px = smoke_x + rng.randint(-80, 80)
                py = 190 + puff * 86 + rng.randint(-30, 30)
                radius = 64 + puff * 18
                puff_img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                ImageDraw.Draw(puff_img).ellipse(
                    [px - radius, py - radius, px + radius, py + radius],
                    fill=(58, 42, 40, 52))
                layer = Image.alpha_composite(layer, puff_img.filter(ImageFilter.GaussianBlur(26)))
        draw = ImageDraw.Draw(layer)
    elif theme == "granary":
        for x, height in ((380, 230), (660, 264), (1520, 244), (1810, 216)):
            draw_tent(draw, x, base_y, 270, height, (*light, 255), (*mid, 255))
        for granary_x in (960, 1180):
            draw.rectangle([granary_x, base_y - 180, granary_x + 160, base_y],
                           fill=(*mid, 255))
            draw.polygon([(granary_x - 20, base_y - 180), (granary_x + 80, base_y - 268),
                          (granary_x + 180, base_y - 180)], fill=(*light, 255))
            for slat in range(4):
                draw.line([(granary_x + 10, base_y - 150 + slat * 34),
                           (granary_x + 150, base_y - 150 + slat * 34)],
                          fill=(*dark, 255), width=3)
        draw_banner(draw, 1370, base_y, 320, (*accent, 255), (*dark, 255))
        draw_palisade(draw, 40, 340, base_y, 132, (*dark, 255), (0, 0, 0, 150))
        for torch_x in (600, 1240, 1900):
            layer = add_glow(layer, (torch_x, base_y - 40), 62, (238, 148, 58), 84)
            draw = ImageDraw.Draw(layer)
            draw.ellipse([torch_x - 7, base_y - 54, torch_x + 7, base_y - 32],
                         fill=(248, 172, 78, 230))
    elif theme == "river":
        # distant ships on the water line
        for index, x in enumerate((340, 840, 1440, 2000)):
            width = 300 + (index * 44) % 96
            height = 66 + (index * 19) % 30
            draw.polygon([(x - width // 2, base_y), (x - width // 2 + 38, base_y + height),
                          (x + width // 2 - 30, base_y + height), (x + width // 2, base_y)],
                         fill=(*mid, 255))
            mast_top = base_y - 270 - (index * 26) % 76
            draw.line([(x, base_y), (x, mast_top)], fill=(*dark, 255), width=6)
            draw.polygon([(x + 7, mast_top + 22), (x + 168, mast_top + 78),
                          (x + 7, mast_top + 156)], fill=(*light, 235))
        for torch_x in (680, 1220, 1780):
            layer = add_glow(layer, (torch_x, base_y - 90), 66, (244, 152, 58), 92)
            draw = ImageDraw.Draw(layer)
            draw.ellipse([torch_x - 9, base_y - 106, torch_x + 9, base_y - 78],
                         fill=(250, 176, 82, 232))
    elif theme == "mountain_pass":
        for index in range(11):
            x = 140 + index * 220
            y = base_y - 20 - (index % 3) * 34
            draw.line([(x, y + 30), (x + 168, y + 6)], fill=(74, 62, 40, 255), width=10)
            for post in range(4):
                px = x + post * 46
                draw.line([(px, y + 30), (px, y + 96)], fill=(52, 44, 30, 255), width=6)
            draw.line([(x, y + 30), (x, y + 110)], fill=(40, 34, 24, 255), width=7)
        for pine in range(9):
            px = 90 + pine * 268
            ph = rng.randint(150, 250)
            draw.line([(px, base_y), (px, base_y - ph)], fill=(*dark, 255), width=7)
            for branch in range(4):
                by = base_y - ph * (0.45 + branch * 0.16)
                bw = 46 - branch * 8
                draw.polygon([(px - bw, by + 16), (px, by - 26), (px + bw, by + 16)],
                             fill=(*dark, 255))
    elif theme == "jungle":
        for totem_x in (480, 1240, 1940):
            draw.rectangle([totem_x, base_y - 240, totem_x + 44, base_y],
                           fill=(56, 44, 30, 255))
            draw.ellipse([totem_x - 16, base_y - 288, totem_x + 60, base_y - 216],
                         fill=(96, 58, 36, 255))
            draw.ellipse([totem_x + 2, base_y - 272, totem_x + 16, base_y - 258],
                         fill=(226, 172, 88, 235))
            draw.ellipse([totem_x + 26, base_y - 272, totem_x + 40, base_y - 258],
                         fill=(226, 172, 88, 235))
        for palm in range(8):
            px = 60 + palm * 300
            ph = rng.randint(220, 340)
            draw.line([(px, base_y), (px + rng.randint(-30, 30), base_y - ph)],
                      fill=(*dark, 255), width=9)
            for leaf in range(5):
                angle = -1.2 + leaf * 0.55
                lx = px + math.cos(angle) * 110
                ly = base_y - ph + math.sin(angle) * 54
                draw.polygon([(px, base_y - ph), (lx - 22, ly + 14), (lx + 22, ly + 14)],
                             fill=(*dark, 255))
    elif theme == "graveyard":
        for index in range(15):
            x = 110 + index * 156
            height = rng.randint(56, 136)
            width = rng.randint(44, 96)
            draw.ellipse([x - width, base_y - height, x + width, base_y + 14],
                         fill=(*mid, 255))
            draw.rectangle([x - 7, base_y - height - 96, x + 7, base_y - 6],
                           fill=(*dark, 255))
        for stele in range(6):
            x = 240 + stele * 372
            draw.polygon([(x, base_y), (x + 20, base_y - 196), (x + 84, base_y)],
                         fill=(*light, 255))
            draw.polygon([(x + 22, base_y - 8), (x + 34, base_y - 160),
                          (x + 66, base_y - 8)], fill=(*mid, 255))
        for wisp in range(7):
            wx = 200 + wisp * 320
            layer = add_glow(layer, (wx, base_y - 220), 54, (150, 196, 220), 46)
            draw = ImageDraw.Draw(layer)
        draw = ImageDraw.Draw(layer)
    return layer


def paint_foreground(cfg: dict, seed: int) -> Image.Image:
    """Transparent foreground: only edges, never the centre of the screen."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    fore = cfg["fore"]
    theme = cfg["theme"]

    # corner branches / reeds
    for side in (0, 1):
        for index in range(9):
            base_x = -30 + index * 96 if side == 0 else W + 30 - index * 96
            height = rng.randint(220, 460)
            lean = rng.randint(-40, 40)
            draw.line([(base_x, H + 20), (base_x + lean, H + 20 - height)],
                      fill=(*fore, 255), width=rng.randint(6, 12))
            for twig in range(3):
                t = 0.45 + twig * 0.16
                tx = base_x + lean * t
                ty = H + 20 - height * t
                draw.line([(tx, ty), (tx + rng.randint(30, 78) * (1 if side == 0 else -1),
                                      ty - rng.randint(18, 46))],
                          fill=(*fore, 255), width=4)

    if theme in ("camp", "granary", "fortress", "gate"):
        draw_banner(draw, 120, H + 40, 620, (*cfg["accent"], 210), (*fore, 255))
        draw_banner(draw, W - 120, H + 40, 560, (*cfg["accent"], 200), (*fore, 255))
    if theme == "burning_city":
        for _ in range(90):
            x = rng.randrange(W)
            y = rng.randrange(120, 700)
            r = rng.randint(1, 3)
            draw.ellipse([x, y, x + r, y + r],
                         fill=(250, 150 + rng.randint(0, 70), 60, rng.randint(90, 220)))
    if theme in ("jungle", "graveyard"):
        for _ in range(70):
            x = rng.randrange(W)
            y = rng.randrange(80, 560)
            r = rng.randint(1, 3)
            draw.ellipse([x, y, x + r, y + r],
                         fill=(150, 220, 170, rng.randint(50, 140)))
    if theme == "river":
        for _ in range(40):
            x = rng.randrange(W)
            y = rng.randrange(700, 1000)
            length = rng.randint(60, 200)
            draw.line([(x, y), (x + length, y)], fill=(190, 210, 220, rng.randint(24, 60)),
                      width=2)
    # vignette: darken the very bottom so the HUD reads
    vignette = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vignette)
    for y in range(H - 220, H):
        a = int(120 * (y - (H - 220)) / 220)
        vd.rectangle([0, y, W, y + 1], fill=(*fore, a))
    return Image.alpha_composite(layer, vignette)


def paint_stage(stage: str, cfg: dict) -> dict[str, Image.Image]:
    seed = sum(ord(c) for c in stage) * 7 + 13

    # ---- sky ------------------------------------------------------------
    sky = vertical_gradient(cfg["sky"][0], cfg["sky"][1])
    if cfg["night"]:
        sky = add_stars(sky, seed + 1)
    sky = add_clouds(sky, seed + 2, cfg["cloud"], alpha=86 if not cfg["night"] else 54,
                     y_top=30, y_bottom=560, scale=12)
    sky = add_clouds(sky, seed + 3, cfg["cloud"], alpha=48, y_top=260, y_bottom=760,
                     scale=30)
    sx, sy, scol, sstr = cfg["sun"]
    sky = add_glow(sky, (sx, sy), 340, scol, sstr // 2, falloff=2.6)
    sky = add_glow(sky, (sx, sy), 120, scol, sstr, falloff=1.7)
    sky = paper_grain(sky, seed + 4, 2.2)

    # ---- far ------------------------------------------------------------
    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    profile = ridge_line(W, 806, 300, 5, seed + 11, 1.4)
    far = Image.alpha_composite(far, fill_below(profile, H, (*cfg["far"], 255)))
    profile2 = ridge_line(W, 838, 190, 9, seed + 12, 1.8)
    far = Image.alpha_composite(far, fill_below(profile2, H, (*cfg["far"], 235)))
    far = Image.alpha_composite(far, rim_light(profile, H, cfg["fog"], 2, 92))
    far = apply_haze(far, cfg["fog"], 470, 830, 96)
    far = add_fog_band(far, seed + 13, cfg["fog"], 800, 150, 84)
    far = paper_grain(far, seed + 14, 2.0)

    # ---- mid ------------------------------------------------------------
    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    profile3 = ridge_line(W, 872, 128, 13, seed + 21, 2.1)
    mid = Image.alpha_composite(mid, fill_below(profile3, H, (*cfg["mid"], 255)))
    mid = paint_mid_scenery(mid, cfg, seed + 22)
    mid = add_fog_band(mid, seed + 23, cfg["fog"], 880, 120, 52)
    mid = paper_grain(mid, seed + 24, 2.4)

    # ---- near (ground) --------------------------------------------------
    near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ground_profile = ridge_line(W, GROUND_Y - 6, 16, 26, seed + 31, 2.4)
    near = Image.alpha_composite(near, fill_below(ground_profile, H, (*cfg["near"], 255)))
    near_draw = ImageDraw.Draw(near)
    base = cfg["near"]
    light = tuple(min(255, c + 20) for c in base)
    dark = tuple(max(0, c - 6) for c in base)
    rng = random.Random(seed + 32)
    draw_rocks(near_draw, rng, GROUND_Y + 10, (*light, 110), (*dark, 150))
    draw_grass(near_draw, rng, GROUND_Y + 26, (*light, 130), 520, 46)
    for rut in range(7):
        rx = rng.randrange(W)
        near_draw.line([(rx, GROUND_Y + 40), (rx + rng.randint(300, 700), GROUND_Y + 52)],
                       fill=(*dark, 90), width=rng.randint(3, 7))
    near = paper_grain(near, seed + 33, 2.6)

    # ---- fore -----------------------------------------------------------
    fore = paint_foreground(cfg, seed + 41)
    fore = paper_grain(fore, seed + 42, 1.6)

    tile_base = tuple(min(255, c + 16) for c in cfg["near"])
    tile = make_ground_tile(tile_base, cfg["near"], light, seed + 51)

    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def main(argv: list[str]) -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    targets = argv[1:] or list(STAGES.keys())
    unknown = [t for t in targets if t not in STAGES]
    if unknown:
        print("unknown stage(s):", ", ".join(unknown))
        print("known:", ", ".join(STAGES.keys()))
        return 2
    for stage in targets:
        layers = paint_stage(stage, STAGES[stage])
        for suffix, image in layers.items():
            path = OUT / f"{stage}_{suffix}.png"
            image.save(path, "PNG", optimize=True)
        print(f"painted {stage}: " + ", ".join(sorted(layers.keys())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
