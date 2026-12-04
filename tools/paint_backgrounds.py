"""Paint the nine stage backdrops as ink-wash (水墨暗金) battlefields.

The engine contract is fixed and must not drift:

    assets/backgrounds/layers/<stage>_{sky,far,mid,near,fore}.png   2400x1080 RGBA
    assets/backgrounds/layers/<stage>_tile.png                     1024x256  RGBA

`test_scene_controller.gd` pins the horizon contact to row 980 of the
2400x1080 plates (`PARALLAX_ART_GROUND_Y`) and pans the plates horizontally
with `PARALLAX_SPAN = 2400`, so:

  * every plate stays exactly 2400x1080 (and the tile 1024x256),
  * the NEAR plate keeps its ground contact on row 980,
  * the SKY plate tiles horizontally without a visible seam, because the
    engine slides it sideways across the whole level.

Everything is generated offline from value noise + Pillow compositing, so a
real painter can still overwrite any single file with the exact same name and
size and the engine picks it up with zero code changes.

Usage:
    python tools/paint_backgrounds.py            # all nine stages
    python tools/paint_backgrounds.py chapter1   # one stage
    python tools/paint_backgrounds.py --stage chapter1 --stage chapter3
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

# The palette is deliberately narrow: desaturated ink greys with a single
# accent per stage. Saturated primaries would break the 水墨暗金 read.
INK = (22, 24, 26)
GOLD = (176, 138, 74)


# --------------------------------------------------------------------------
# compositing painter
# --------------------------------------------------------------------------

class Painter:
    """ImageDraw wrapper that blends every shape over the plate.

    Pillow's `ImageDraw` writes RGBA values *directly* into the target, so a
    semi-transparent fill punches a hole in an opaque plate instead of
    tinting it.  Opaque shapes are still drawn straight onto the image (they
    behave identically and it is far faster); anything translucent is drawn
    on a scratch tile and alpha-composited back, which is what gives soft
    shadows and highlights their proper "over" behaviour.
    """

    def __init__(self, image: Image.Image) -> None:
        self.image = image

    @staticmethod
    def _opaque(color) -> bool:
        return color is None or (len(color) == 4 and color[3] >= 255)

    def _blend(self, bbox, fn) -> None:
        x0 = max(0, int(min(bbox[0], bbox[2])) - 2)
        y0 = max(0, int(min(bbox[1], bbox[3])) - 2)
        x1 = min(self.image.width, int(max(bbox[0], bbox[2])) + 3)
        y1 = min(self.image.height, int(max(bbox[1], bbox[3])) + 3)
        if x1 <= x0 or y1 <= y0:
            return
        scratch = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        fn(ImageDraw.Draw(scratch), -x0, -y0)
        region = self.image.crop((x0, y0, x1, y1))
        self.image.paste(Image.alpha_composite(region, scratch), (x0, y0))

    def polygon(self, points, fill=None, outline=None) -> "Painter":
        if self._opaque(fill) and outline is None:
            ImageDraw.Draw(self.image).polygon(points, fill=fill, outline=outline)
            return self
        xs = [p[0] for p in points]
        ys = [p[1] for p in points]
        self._blend((min(xs), min(ys), max(xs), max(ys)),
                    lambda d, ox, oy: d.polygon([(p[0] + ox, p[1] + oy) for p in points],
                                               fill=fill, outline=outline))
        return self

    def ellipse(self, box, fill=None, outline=None) -> "Painter":
        if self._opaque(fill) and outline is None:
            ImageDraw.Draw(self.image).ellipse(box, fill=fill, outline=outline)
            return self
        self._blend(box, lambda d, ox, oy: d.ellipse(
            [box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
            fill=fill, outline=outline))
        return self

    def rectangle(self, box, fill=None, outline=None) -> "Painter":
        if self._opaque(fill) and outline is None:
            ImageDraw.Draw(self.image).rectangle(box, fill=fill, outline=outline)
            return self
        self._blend(box, lambda d, ox, oy: d.rectangle(
            [box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
            fill=fill, outline=outline))
        return self

    def line(self, points, fill=None, width: int = 1) -> "Painter":
        if self._opaque(fill):
            ImageDraw.Draw(self.image).line(points, fill=fill, width=width)
            return self
        xs = [p[0] for p in points]
        ys = [p[1] for p in points]
        self._blend((min(xs), min(ys), max(xs), max(ys)),
                    lambda d, ox, oy: d.line([(p[0] + ox, p[1] + oy) for p in points],
                                             fill=fill, width=width))
        return self

    def pieslice(self, box, start, end, fill=None, outline=None) -> "Painter":
        if self._opaque(fill) and outline is None:
            ImageDraw.Draw(self.image).pieslice(box, start, end, fill=fill, outline=outline)
            return self
        self._blend(box, lambda d, ox, oy: d.pieslice(
            [box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
            start, end, fill=fill, outline=outline))
        return self

    def arc(self, box, start, end, fill=None, width: int = 1) -> "Painter":
        if self._opaque(fill):
            ImageDraw.Draw(self.image).arc(box, start, end, fill=fill, width=width)
            return self
        self._blend(box, lambda d, ox, oy: d.arc(
            [box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
            start, end, fill=fill, width=width))
        return self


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


def tileable_noise(width: int, height: int, cells: int, seed: int) -> np.ndarray:
    """Value noise that wraps horizontally, so the plate tiles seamlessly.

    The random grid is drawn three times wide and cropped back to one period,
    which makes the left and right edges identical instead of merely similar.
    """
    rng = np.random.default_rng(seed)
    grid_h = max(2, int(cells * height / max(width, 1)))
    wide = rng.random((max(2, grid_h), max(2, cells) * 3)).astype(np.float32)
    img = Image.fromarray((wide * 255).astype(np.uint8), mode="L")
    img = img.resize((width * 3, height), Image.BICUBIC)
    arr = np.asarray(img, dtype=np.float32)[:, :width] / 255.0
    return arr


def tileable_fbm(width: int, height: int, octaves: int, base_cells: int, seed: int,
                 gain: float = 0.5) -> np.ndarray:
    """FBM built from horizontally wrapping noise (seamless plates)."""
    out = np.zeros((height, width), dtype=np.float32)
    amp = 1.0
    total = 0.0
    cells = base_cells
    for octave in range(octaves):
        out += tileable_noise(width, height, cells, seed + octave * 977) * amp
        total += amp
        amp *= gain
        cells *= 2
    return out / max(total, 1e-6)


def ridge_line(width: int, base_y: int, amplitude: int, cells: int, seed: int,
               sharpness: float = 1.6, wrap: bool = True) -> np.ndarray:
    """One silhouette profile in pixel space, ridge-shaped (peaks, not blobs)."""
    if wrap:
        n = tileable_fbm(width, 1, 5, cells, seed, gain=0.55)[0]
    else:
        n = fbm(width, 1, 5, cells, seed, gain=0.55)[0]
    shaped = np.abs(n - 0.5) * 2.0
    shaped = np.power(np.clip(shaped, 0.0, 1.0), sharpness)
    return base_y - shaped * amplitude


def fill_below(points: np.ndarray, height: int,
               color: tuple[int, int, int, int]) -> Image.Image:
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
    """Vertical alpha ramp used for atmospheric haze.

    The haze is ZERO at `top` and reaches full `strength` at `bottom`, so it
    thickens towards the horizon the way real ground fog does.  Ramping the
    other way would put a hard edge along the top of the band.
    """
    ramp = np.zeros((height, width), dtype=np.uint8)
    span = max(bottom - top, 1)
    for y in range(top, min(bottom, height)):
        ramp[y, :] = int(strength * ((y - top) / span))
    return Image.fromarray(ramp, mode="L")


def apply_haze(image: Image.Image, fog: tuple[int, int, int], top: int, bottom: int,
               strength: int) -> Image.Image:
    haze = Image.new("RGBA", image.size, (*fog, 255))
    haze.putalpha(soft_mask(image.width, image.height, top, bottom, strength))
    return Image.alpha_composite(image, haze)


def paper_grain(image: Image.Image, seed: int, amount: float = 4.0) -> Image.Image:
    """Fine tooth so every plate reads as ink laid on paper, not as a gradient."""
    rng = np.random.default_rng(seed)
    arr = np.asarray(image, dtype=np.float32)
    noise = rng.normal(0.0, amount, (image.height, image.width, 1)).astype(np.float32)
    # A second, coarser pass gives the fibre structure of the paper itself.
    coarse = rng.normal(0.0, amount * 0.55, (image.height, image.width, 1)).astype(np.float32)
    arr[:, :, :3] = np.clip(arr[:, :, :3] + noise + coarse, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def darken_below(image: Image.Image, top: int, bottom: int,
                 amount: float) -> Image.Image:
    """Fade a plate toward black as it descends past `top`.

    Distant scenery should recede into shadow near the bottom of the frame,
    otherwise it stays a bright flat field and everything in front of it
    loses its silhouette.
    """
    arr = np.asarray(image, dtype=np.float32).copy()
    span = max(bottom - top, 1)
    for y in range(max(0, top), min(bottom, arr.shape[0])):
        t = (y - top) / span
        arr[y, :, :3] *= (1.0 - amount * t)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def ink_wash(image: Image.Image, seed: int, strength: float = 0.18) -> Image.Image:
    """Bleed the plate slightly so hard vector edges dissolve into wash.

    The image is blurred and composited back over itself with low alpha, which
    is what turns crisp polygons into something that looks brushed.
    """
    blurred = image.filter(ImageFilter.GaussianBlur(2.4))
    arr = np.asarray(image, dtype=np.float32)
    bl = np.asarray(blurred, dtype=np.float32)
    out = arr * (1.0 - strength) + bl * strength
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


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
               scale: int = 14, wrap: bool = True) -> Image.Image:
    """Volumetric-ish clouds: stretched fbm masked by a soft vertical band."""
    if wrap:
        n = tileable_fbm(W, H, 5, scale, seed, gain=0.58)
    else:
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


def add_weather(image: Image.Image, cfg: dict, seed: int) -> Image.Image:
    """Stage-specific sky weather: sand haze, ash fall, rain, embers, miasma."""
    rng = np.random.default_rng(seed)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = Painter(layer)
    weather = cfg.get("weather", "haze")
    count = cfg.get("weather_count", 60)
    if weather == "sand":
        for _ in range(count):
            x = int(rng.integers(0, W))
            y = int(rng.integers(180, 820))
            rx = int(rng.integers(90, 320))
            ry = int(rng.integers(14, 42))
            draw.ellipse([x - rx, y - ry, x + rx, y + ry],
                         fill=(198, 178, 138, int(rng.integers(8, 22))))
    elif weather == "ash":
        for _ in range(count):
            x = int(rng.integers(0, W))
            y = int(rng.integers(0, 760))
            r = int(rng.integers(1, 3))
            draw.ellipse([x, y, x + r, y + r],
                         fill=(70, 60, 56, int(rng.integers(30, 90))))
    elif weather == "rain":
        for _ in range(count * 3):
            x = int(rng.integers(-120, W))
            y = int(rng.integers(0, 820))
            length = int(rng.integers(40, 130))
            draw.line([(x, y), (x - length * 0.24, y + length)],
                      fill=(176, 190, 200, int(rng.integers(14, 42))), width=1)
    elif weather == "ember":
        for _ in range(count):
            x = int(rng.integers(0, W))
            y = int(rng.integers(120, 900))
            r = int(rng.integers(1, 3))
            draw.ellipse([x, y, x + r, y + r],
                         fill=(248, 168, 74, int(rng.integers(50, 170))))
    elif weather == "miasma":
        for _ in range(count):
            x = int(rng.integers(0, W))
            y = int(rng.integers(240, 900))
            rx = int(rng.integers(70, 220))
            ry = int(rng.integers(50, 150))
            draw.ellipse([x - rx, y - ry, x + rx, y + ry],
                         fill=(126, 168, 96, int(rng.integers(6, 16))))
    elif weather == "petal":
        for _ in range(count):
            x = int(rng.integers(0, W))
            y = int(rng.integers(0, 780))
            r = int(rng.integers(2, 5))
            draw.ellipse([x, y, x + r, y + r // 2],
                         fill=(196, 168, 176, int(rng.integers(30, 90))))
    return Image.alpha_composite(image, layer.filter(ImageFilter.GaussianBlur(1.1)))


def add_stars(image: Image.Image, seed: int, count: int = 260) -> Image.Image:
    rng = random.Random(seed)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = Painter(layer)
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
    draw = Painter(fog)
    for _ in range(46):
        x = rng.randrange(-300, W)
        y = y_center + rng.randint(-thickness // 2, thickness // 2)
        rx = rng.randint(320, 760)
        ry = rng.randint(28, 74)
        draw.ellipse([x - rx, y - ry, x + rx, y + ry],
                     fill=(*color, rng.randint(alpha // 3, alpha)))
    fog = fog.filter(ImageFilter.GaussianBlur(38))
    return Image.alpha_composite(image, fog)


def contact_shadow(draw: Painter, x: int, base_y: int, half: int,
                   color: tuple[int, int, int, int]) -> None:
    """Soft elliptical shadow so props sit on the ground instead of floating."""
    draw.ellipse([x - half, base_y - half * 0.18, x + half, base_y + half * 0.26],
                 fill=color)


def draw_tent(draw: Painter, x: int, base_y: int, width: int, height: int,
              cloth: tuple[int, int, int, int], shadow: tuple[int, int, int, int],
              light: tuple[int, int, int, int] | None = None) -> None:
    """A tent with volume: sagging cloth, shaded right face, lit left face.

    The silhouette is a slightly concave ridge rather than a plain triangle,
    which is what stops the row of tents reading as a row of pyramids.
    """
    half = width // 2
    apex = base_y - height
    contact_shadow(draw, x, base_y, int(half * 0.92), (0, 0, 0, 96))
    # Concave cloth profile: wide at the hem, narrowing to a small ridge.
    # `t` runs 0 at the hem to 1 at the ridge, and the exponent > 1 keeps the
    # cloth taut near the peak while letting it sag outward at the ground.
    left = []
    right = []
    steps = 10
    ridge = max(6, half // 7)
    for step in range(steps + 1):
        t = step / steps
        y = base_y - height * t
        spread = ridge + (half - ridge) * ((1.0 - t) ** 1.5)
        left.append((x - spread, y))
        right.append((x + spread, y))
    draw.polygon(left + right[::-1], fill=cloth)
    # Shaded right face, inset from the ridge.
    draw.polygon(right[1:] + [(x + ridge, base_y)], fill=shadow)
    if light is not None:
        # Lit left face.
        draw.polygon(left[1:] + [(x - ridge, base_y)], fill=light)
    # Ridge highlight along the roof edge.
    draw.line(left, fill=(*light[:3], 130) if light else shadow, width=3)
    # Guy ropes and centre pole.
    draw.line([(x, apex), (x, base_y - int(height * 1.16))], fill=shadow, width=4)
    # Door slit.
    draw.polygon([(x - 11, base_y), (x, base_y - int(height * 0.52)), (x + 11, base_y)],
                 fill=shadow)
    # Hem shadow so the cloth meets the dirt.
    draw.rectangle([x - half, base_y - 7, x + half, base_y], fill=(*shadow[:3], 170))


def draw_banner(draw: Painter, x: int, base_y: int, height: int,
                flag: tuple[int, int, int, int], pole: tuple[int, int, int, int]) -> None:
    """A war banner: pole, swallow-tailed cloth, gold trim, finial."""
    draw.line([(x, base_y), (x, base_y - height)], fill=pole, width=5)
    top = base_y - height
    draw.polygon([(x + 2, top + 6), (x + 58, top + 24), (x + 30, top + 42),
                  (x + 58, top + 60), (x + 2, top + 54)], fill=flag)
    # Gold trim along the fly edge.
    draw.line([(x + 2, top + 6), (x + 58, top + 24)], fill=(*GOLD, 190), width=2)
    draw.line([(x + 58, top + 24), (x + 30, top + 42)], fill=(*GOLD, 150), width=2)
    draw.line([(x + 30, top + 42), (x + 58, top + 60)], fill=(*GOLD, 150), width=2)
    draw.line([(x + 2, top + 54), (x + 58, top + 60)], fill=(*GOLD, 120), width=2)
    # Pole finial.
    draw.ellipse([x - 4, base_y - height - 8, x + 4, base_y - height],
                 fill=(*GOLD, 220))
    contact_shadow(draw, x, base_y, 14, (0, 0, 0, 90))


def draw_palisade(draw: Painter, x0: int, x1: int, base_y: int, height: int,
                  wood: tuple[int, int, int, int],
                  dark: tuple[int, int, int, int]) -> None:
    """A stake palisade: individual posts with lit/shadow faces and a rail."""
    step = 24
    rng = random.Random(x0 * 31 + base_y)
    for index, x in enumerate(range(x0, x1, step)):
        jitter = rng.randint(-6, 10)
        top = base_y - height + jitter
        draw.polygon([(x, base_y), (x + 4, top), (x + 15, top + 7), (x + 19, base_y)],
                     fill=wood)
        # Lit left edge of every third post.
        if index % 3 == 0:
            draw.polygon([(x, base_y), (x + 4, top), (x + 7, top + 3), (x + 3, base_y)],
                         fill=(*GOLD, 80))
            draw.line([(x + 8, base_y), (x + 10, top + 8)], fill=dark, width=1)
    # Horizontal rail binding the stakes together.
    draw.rectangle([x0, base_y - height * 0.45, x1, base_y - height * 0.45 + 8], fill=dark)
    draw.rectangle([x0, base_y - height * 0.45, x1, base_y - height * 0.45 + 2],
                   fill=(*GOLD, 70))


def draw_wall(draw: Painter, base_y: int, body: tuple[int, int, int, int],
              edge: tuple[int, int, int, int], gate: bool = True) -> None:
    """A city wall with crenellations, a gatehouse and lit windows."""
    draw.rectangle([180, base_y - 240, 2020, base_y], fill=body)
    # Lit top edge of the wall face.
    draw.rectangle([180, base_y - 244, 2020, base_y - 236], fill=(*edge[:3], 190))
    for x in range(180, 2020, 72):
        draw.rectangle([x, base_y - 268, x + 38, base_y - 234], fill=body)
        draw.rectangle([x, base_y - 272, x + 38, base_y - 266], fill=(*edge[:3], 170))
    draw.rectangle([820, base_y - 430, 1240, base_y], fill=body)
    draw.rectangle([780, base_y - 462, 1280, base_y - 420], fill=edge)
    # Hipped roof over the gatehouse.
    draw.polygon([(770, base_y - 458), (1030, base_y - 520), (1290, base_y - 458)],
                 fill=edge)
    draw.polygon([(1030, base_y - 520), (1290, base_y - 458), (1030, base_y - 458)],
                 fill=(*INK, 200))
    if gate:
        draw.pieslice([990, base_y - 210, 1070, base_y + 60], 180, 360, fill=edge)
        draw.rectangle([985, base_y - 120, 1075, base_y], fill=edge)
        # Gate arch inner shadow.
        draw.pieslice([1000, base_y - 200, 1060, base_y + 40], 180, 360,
                      fill=(0, 0, 0, 140))
    for x in (860, 1120):
        draw.rectangle([x, base_y - 388, x + 96, base_y - 352], fill=edge)
        for window in range(3):
            draw.rectangle([x + 14 + window * 28, base_y - 336,
                            x + 32 + window * 28, base_y - 306],
                           fill=(226, 158, 66, 210))


def draw_grass(draw: Painter, rng: random.Random, base_y: int,
               color: tuple[int, int, int, int], count: int = 420,
               spread: int = 70) -> None:
    for _ in range(count):
        x = rng.randrange(-20, W + 20)
        length = rng.randint(10, spread)
        lean = rng.randint(-16, 16)
        draw.line([(x, base_y + rng.randint(-6, 6)), (x + lean, base_y - length)],
                  fill=color, width=rng.choice([1, 1, 2]))


def draw_rocks(draw: Painter, rng: random.Random, base_y: int,
               light: tuple[int, int, int, int], dark: tuple[int, int, int, int]) -> None:
    for _ in range(150):
        x = rng.randrange(-40, W + 40)
        y = rng.randrange(base_y - 20, min(base_y + 90, H))
        rx = rng.randint(4, 22)
        ry = max(2, int(rx * rng.uniform(0.35, 0.6)))
        draw.ellipse([x, y, x + rx, y + ry], fill=dark)
        draw.ellipse([x, y, x + rx, y + max(2, ry // 2)], fill=light)


def draw_tree(draw: Painter, x: int, base_y: int, height: int,
              trunk: tuple[int, int, int, int], foliage: tuple[int, int, int, int],
              rng: random.Random) -> None:
    """A stylised ink tree: tapered trunk plus overlapping foliage blobs."""
    contact_shadow(draw, x, base_y, height * 0.34, (0, 0, 0, 88))
    trunk_w = max(4, height // 16)
    draw.polygon([(x - trunk_w, base_y), (x - trunk_w // 2, base_y - height),
                  (x + trunk_w // 2, base_y - height), (x + trunk_w, base_y)],
                 fill=trunk)
    canopy_base = base_y - height * 0.52
    blobs = 7
    for index in range(blobs):
        angle = (index / blobs) * math.tau + rng.uniform(-0.2, 0.2)
        radius = height * rng.uniform(0.20, 0.33)
        cx = x + math.cos(angle) * height * 0.26
        cy = canopy_base + math.sin(angle) * height * 0.20
        draw.ellipse([cx - radius, cy - radius * 0.72, cx + radius, cy + radius * 0.72],
                     fill=foliage)
    # A couple of lit highlights on the upper-left of the canopy.
    for index in range(3):
        angle = math.pi * (0.75 + index * 0.16)
        radius = height * rng.uniform(0.09, 0.15)
        cx = x + math.cos(angle) * height * 0.24
        cy = canopy_base + math.sin(angle) * height * 0.17
        draw.ellipse([cx - radius, cy - radius * 0.6, cx + radius, cy + radius * 0.6],
                     fill=(*GOLD, 44))


def draw_watchtower(draw: Painter, x: int, base_y: int, height: int,
                    body: tuple[int, int, int, int], dark: tuple[int, int, int, int]) -> None:
    """A timber watchtower: splayed legs, platform, rail, canopy roof."""
    half = height * 0.22
    platform_y = base_y - height
    contact_shadow(draw, x, base_y, int(half * 1.5), (0, 0, 0, 92))
    for leg in (-1, 1):
        # Splayed legs.
        draw.polygon([(x + leg * half * 0.5, platform_y),
                      (x + leg * half * 0.5 + leg * 6, platform_y),
                      (x + leg * half * 1.25, base_y),
                      (x + leg * half * 1.25 - leg * 12, base_y)], fill=dark)
    # Platform deck.
    draw.rectangle([x - half, platform_y, x + half, platform_y + 12], fill=body)
    draw.rectangle([x - half, platform_y, x + half, platform_y + 3], fill=(*GOLD, 110))
    # Railing.
    for rail in range(5):
        rx = x - half + rail * (half * 2 / 4)
        draw.line([(rx, platform_y), (rx, platform_y - 26)], fill=dark, width=4)
    draw.rectangle([x - half, platform_y - 28, x + half, platform_y - 22], fill=dark)
    # Pyramid roof.
    draw.polygon([(x - half * 1.2, platform_y - 26), (x, platform_y - 26 - height * 0.24),
                  (x + half * 1.2, platform_y - 26)], fill=body)
    draw.polygon([(x, platform_y - 26 - height * 0.24), (x + half * 1.2, platform_y - 26),
                  (x, platform_y - 26)], fill=dark)


def make_ground_tile(base: tuple[int, int, int], dark: tuple[int, int, int],
                     light: tuple[int, int, int], seed: int) -> Image.Image:
    """Seamless ground strip: wrapping noise texture with wrapped debris.

    The engine stretches this with STRETCH_TILE to fill everything below the
    walk line, so the strip is magnified roughly 1.6x vertically. That means
    fine grain disappears and only LARGE-SCALE value contrast survives, so
    this deliberately uses big, high-contrast patches plus scattered stones
    and tufts rather than a fine speckle.
    """
    rng = np.random.default_rng(seed)
    # Two scales: broad patches (read after stretching) + a light grain.
    broad = tileable_fbm(TILE_W, TILE_H, 3, 5, seed, gain=0.6)
    grain = tileable_fbm(TILE_W, TILE_H, 4, 40, seed + 31, gain=0.5)
    mix = np.clip(broad * 0.82 + grain * 0.18, 0.0, 1.0)
    # Widen the histogram so the ground is not a single flat tone.
    mix = np.clip((mix - 0.5) * 1.85 + 0.5, 0.0, 1.0)

    deep = tuple(max(0, c - 20) for c in dark)
    bright = tuple(min(255, c + 30) for c in light)
    deep_arr = np.array(deep, dtype=np.float32)[None, None, :]
    dark_arr = np.array(dark, dtype=np.float32)[None, None, :]
    base_arr = np.array(base, dtype=np.float32)[None, None, :]
    light_arr = np.array(light, dtype=np.float32)[None, None, :]
    bright_arr = np.array(bright, dtype=np.float32)[None, None, :]
    m = mix[:, :, None]
    lo = np.where(m < 0.5, deep_arr + (dark_arr - deep_arr) * (m * 2.0),
                  dark_arr + (base_arr - dark_arr) * ((m - 0.5) * 2.0))
    hi = np.where(m < 0.5, base_arr + (light_arr - base_arr) * (m * 2.0),
                  light_arr + (bright_arr - light_arr) * ((m - 0.5) * 2.0))
    rgb = np.where(m < 0.34, lo, hi)
    alpha = np.full((TILE_H, TILE_W, 1), 255.0, dtype=np.float32)
    tile = Image.fromarray(np.concatenate([rgb, alpha], axis=2).astype(np.uint8), "RGBA")
    draw = Painter(tile)

    # Broad trodden patches: big soft ellipses that survive magnification.
    for _ in range(26):
        x = int(rng.integers(0, TILE_W))
        y = int(rng.integers(0, TILE_H))
        rx = int(rng.integers(70, 190))
        ry = int(rng.integers(20, 60))
        tone = bright if rng.random() < 0.45 else deep
        for offset in (-TILE_W, 0, TILE_W):
            draw.ellipse([x + offset - rx, y - ry, x + offset + rx, y + ry],
                         fill=(*tone, 46))

    # Stones with a lit top and a dark underside, wrapped for a clean seam.
    for _ in range(150):
        x = int(rng.integers(0, TILE_W))
        y = int(rng.integers(0, TILE_H))
        rx = int(rng.integers(7, 22))
        ry = max(3, int(rx * rng.uniform(0.35, 0.6)))
        for offset in (-TILE_W, 0, TILE_W):
            draw.ellipse([x + offset - rx, y - ry, x + offset + rx, y + ry],
                         fill=(*deep, 190))
            draw.ellipse([x + offset - rx, y - ry, x + offset + rx, y],
                         fill=(*bright, 150))

    # Grass tufts along the top edge so the strip meets the NEAR plate.
    for _ in range(190):
        x = int(rng.integers(0, TILE_W))
        y = int(rng.integers(0, 40))
        length = int(rng.integers(6, 22))
        lean = int(rng.integers(-7, 8))
        draw.line([(x, y), (x + lean, y - length)], fill=(*bright, 120), width=1)

    # Cracks and ruts running across the strip.
    for _ in range(9):
        y = int(rng.integers(10, TILE_H - 10))
        x = int(rng.integers(0, TILE_W))
        length = int(rng.integers(120, 340))
        for offset in (-TILE_W, 0, TILE_W):
            draw.line([(x + offset, y), (x + offset + length, y + rng.integers(-6, 7))],
                      fill=(*deep, 120), width=int(rng.integers(2, 5)))

    tile = paper_grain(tile, seed + 7, 3.0)
    return tile


STAGES = {
    "chapter1": {
        "sky": ((62, 58, 46), (196, 178, 132)),
        "sun": (1620, 268, (232, 206, 150), 84),
        "fog": (156, 146, 116),
        "far": (78, 80, 68),
        "mid": (58, 60, 50),
        "near": (46, 44, 36),
        "fore": (14, 13, 11),
        "accent": (150, 42, 32),
        "cloud": (176, 166, 138),
        "night": False,
        "theme": "camp",
        "weather": "sand",
        "weather_count": 90,
        "ground": "dirt",
    },
    "chapter2": {
        "sky": ((30, 40, 58), (122, 136, 150)),
        "sun": (1440, 300, (226, 214, 186), 78),
        "fog": (120, 130, 142),
        "far": (58, 70, 86),
        "mid": (44, 54, 66),
        "near": (30, 37, 45),
        "fore": (8, 10, 14),
        "accent": (148, 44, 34),
        "cloud": (140, 152, 166),
        "night": False,
        "theme": "fortress",
        "weather": "haze",
        "weather_count": 50,
        "ground": "stone",
    },
    "c2_hulao": {
        "sky": ((34, 37, 46), (140, 136, 130)),
        "sun": (1100, 268, (232, 198, 152), 70),
        "fog": (128, 126, 122),
        "far": (66, 68, 76),
        "mid": (48, 50, 58),
        "near": (33, 34, 39),
        "fore": (9, 9, 12),
        "accent": (162, 50, 32),
        "cloud": (158, 158, 158),
        "night": False,
        "theme": "gate",
        "weather": "rain",
        "weather_count": 70,
        "ground": "stone",
    },
    "c2_luoyang": {
        "sky": ((56, 32, 26), (204, 104, 62)),
        "sun": (880, 420, (250, 140, 52), 118),
        "fog": (158, 96, 62),
        "far": (92, 56, 44),
        "mid": (62, 38, 32),
        "near": (43, 29, 25),
        "fore": (12, 7, 6),
        "accent": (206, 92, 34),
        "cloud": (162, 108, 86),
        "night": False,
        "theme": "burning_city",
        "weather": "ember",
        "weather_count": 110,
        "ground": "ash",
    },
    "chapter3": {
        "sky": ((26, 34, 44), (116, 128, 138)),
        "sun": (1960, 236, (206, 214, 204), 66),
        "fog": (122, 134, 140),
        "far": (56, 68, 78),
        "mid": (42, 52, 58),
        "near": (28, 35, 39),
        "fore": (7, 9, 11),
        "accent": (138, 46, 32),
        "cloud": (142, 152, 158),
        "night": True,
        "theme": "granary",
        "weather": "haze",
        "weather_count": 70,
        "ground": "dirt",
    },
    "chapter4": {
        "sky": ((42, 32, 50), (212, 112, 74)),
        "sun": (720, 400, (252, 156, 70), 112),
        "fog": (150, 116, 98),
        "far": (70, 64, 80),
        "mid": (48, 45, 58),
        "near": (30, 29, 38),
        "fore": (8, 7, 11),
        "accent": (200, 98, 36),
        "cloud": (178, 132, 112),
        "night": False,
        "theme": "river",
        "weather": "ember",
        "weather_count": 90,
        "ground": "stone",
    },
    "chapter5": {
        "sky": ((40, 50, 48), (140, 152, 130)),
        "sun": (1700, 260, (232, 222, 176), 80),
        "fog": (128, 140, 122),
        "far": (66, 80, 68),
        "mid": (46, 58, 48),
        "near": (38, 48, 39),
        "fore": (9, 13, 11),
        "accent": (128, 106, 58),
        "cloud": (178, 184, 170),
        "night": False,
        "theme": "mountain_pass",
        "weather": "haze",
        "weather_count": 60,
        "ground": "grass",
    },
    "hidden_nazhong": {
        "sky": ((32, 44, 36), (126, 146, 88)),
        "sun": (1180, 280, (186, 202, 118), 58),
        "fog": (118, 140, 92),
        "far": (58, 78, 50),
        "mid": (44, 58, 42),
        "near": (28, 40, 26),
        "fore": (7, 12, 8),
        "accent": (96, 138, 62),
        "cloud": (140, 162, 120),
        "night": False,
        "theme": "jungle",
        "weather": "miasma",
        "weather_count": 90,
        "ground": "grass",
    },
    "hidden_beimang": {
        "sky": ((22, 18, 32), (92, 82, 106)),
        "sun": (1060, 268, (206, 196, 226), 66),
        "fog": (122, 114, 138),
        "far": (70, 64, 82),
        "mid": (52, 48, 62),
        "near": (35, 32, 42),
        "fore": (9, 8, 13),
        "accent": (128, 100, 158),
        "cloud": (152, 144, 166),
        "night": True,
        "theme": "graveyard",
        "weather": "petal",
        "weather_count": 70,
        "ground": "stone",
    },
}


def paint_mid_scenery(layer: Image.Image, cfg: dict, seed: int) -> Image.Image:
    """Props layer: silhouette mass plus lit/shadow faces so nothing is flat."""
    draw = Painter(layer)
    rng = random.Random(seed)
    theme = cfg["theme"]
    base_y = 862
    mid = cfg["mid"]
    dark = tuple(max(0, c - 9) for c in mid)
    light = tuple(min(255, c + 30) for c in mid)
    accent = cfg["accent"]

    if theme == "camp":
        # Tents scattered at varied depths instead of two identical triangles.
        for x, width, height in ((210, 210, 132), (430, 300, 196), (690, 190, 118),
                                 (1010, 250, 158), (1300, 300, 200), (1610, 220, 142),
                                 (1900, 280, 178), (2180, 200, 126)):
            jitter = rng.randint(-8, 8)
            draw_tent(draw, x, base_y + jitter, width, height,
                      (*light, 255), (*mid, 255), (*dark, 255))
        draw_palisade(draw, 940, 1250, base_y, 148, (*dark, 255), (0, 0, 0, 160))
        draw_banner(draw, 1050, base_y, 280, (*accent, 255), (*dark, 255))
        draw_banner(draw, 1980, base_y, 230, (*accent, 255), (*dark, 255))
        draw_watchtower(draw, 1480, base_y, 260, (*mid, 255), (*dark, 255))
        for torch_x in (880, 1400, 1760):
            layer = add_glow(layer, (torch_x, base_y - 60), 76, (240, 152, 60), 86)
            draw = Painter(layer)
            draw.ellipse([torch_x - 9, base_y - 78, torch_x + 9, base_y - 50],
                         fill=(250, 176, 82, 235))
            draw.line([(torch_x, base_y - 50), (torch_x, base_y)], fill=(*dark, 255), width=5)
    elif theme in ("fortress", "gate"):
        draw_wall(draw, base_y, (*mid, 255), (*dark, 255))
        draw_banner(draw, 640, base_y, 350, (*accent, 255), (*dark, 255))
        draw_banner(draw, 1420, base_y, 330, (*accent, 255), (*dark, 255))
        draw_watchtower(draw, 250, base_y, 280, (*mid, 255), (*dark, 255))
        draw_watchtower(draw, 2150, base_y, 280, (*mid, 255), (*dark, 255))
        for torch_x in (780, 1290):
            layer = add_glow(layer, (torch_x, base_y - 150), 84, (244, 154, 62), 100)
            draw = Painter(layer)
            draw.ellipse([torch_x - 10, base_y - 168, torch_x + 10, base_y - 136],
                         fill=(252, 180, 84, 238))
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
            # Body with a lit left face and a shadowed right face.
            draw.rectangle([x, roof_y, x + 290, base_y], fill=(*mid, 255))
            draw.rectangle([x, roof_y, x + 96, base_y], fill=(*light, 110))
            draw.rectangle([x + 214, roof_y, x + 290, base_y], fill=(*dark, 190))
            draw.polygon([(x - 54, roof_y + 8), (x + 62, roof_y - 104),
                          (x + 140, roof_y - 36), (x + 222, roof_y - 130),
                          (x + 344, roof_y + 8)], fill=(*dark, 255))
            draw.polygon([(x - 54, roof_y + 8), (x + 62, roof_y - 104),
                          (x + 140, roof_y - 36)], fill=(*light, 140))
            draw.polygon([(x + 156, roof_y + 4), (x + 206, roof_y + 92),
                          (x + 262, roof_y + 4)], fill=(0, 0, 0, 220))
            for column in range(3):
                wx = x + 36 + column * 80
                draw.rectangle([wx, roof_y + 78, wx + 38, roof_y + 172],
                               fill=(10, 6, 6, 240))
            for flame in range(10):
                fx = x + 22 + flame * 30
                fy = roof_y + rng.randint(6, 140)
                fh = rng.randint(40, 104)
                draw.polygon([(fx - 13, fy + fh), (fx, fy), (fx + 14, fy + fh)],
                             fill=(224, 104 + rng.randint(0, 46), 38, 216))
            layer = add_glow(layer, (x + 140, roof_y + 120), 130, (250, 132, 44), 112)
            draw = Painter(layer)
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
        draw = Painter(layer)
    elif theme == "granary":
        for x, height in ((300, 190), (520, 236), (780, 208), (1500, 226), (1760, 200)):
            draw_tent(draw, x, base_y, 260, height, (*light, 255), (*mid, 255), (*dark, 255))
        for granary_x in (960, 1180):
            draw.rectangle([granary_x, base_y - 180, granary_x + 160, base_y],
                           fill=(*mid, 255))
            draw.rectangle([granary_x, base_y - 180, granary_x + 52, base_y],
                           fill=(*light, 100))
            draw.polygon([(granary_x - 20, base_y - 180), (granary_x + 80, base_y - 268),
                          (granary_x + 180, base_y - 180)], fill=(*light, 255))
            draw.polygon([(granary_x + 80, base_y - 268), (granary_x + 180, base_y - 180),
                          (granary_x + 80, base_y - 180)], fill=(*dark, 220))
            for slat in range(4):
                draw.line([(granary_x + 10, base_y - 150 + slat * 34),
                           (granary_x + 150, base_y - 150 + slat * 34)],
                          fill=(*dark, 255), width=3)
        draw_banner(draw, 1370, base_y, 320, (*accent, 255), (*dark, 255))
        draw_palisade(draw, 40, 340, base_y, 132, (*dark, 255), (0, 0, 0, 150))
        draw_watchtower(draw, 2160, base_y, 250, (*mid, 255), (*dark, 255))
        for torch_x in (600, 1240, 1900):
            layer = add_glow(layer, (torch_x, base_y - 40), 68, (238, 148, 58), 88)
            draw = Painter(layer)
            draw.ellipse([torch_x - 8, base_y - 56, torch_x + 8, base_y - 32],
                         fill=(248, 172, 78, 232))
    elif theme == "river":
        # Red Cliffs: a burning war fleet. The hulls sit almost on the ridge
        # colour, so they are painted from the darkest ground tone - a plain
        # `mid` hull is invisible against the ridge it overlaps.
        hull = tuple(max(0, c - 27) for c in cfg["near"])
        for index, x in enumerate((300, 820, 1420, 2010)):
            width = 340 + (index * 58) % 110
            depth = 76 + (index * 23) % 34
            water_y = base_y - 24
            draw.polygon([(x - width // 2, water_y - 30),
                          (x - width // 2 + 46, water_y + depth),
                          (x + width // 2 - 40, water_y + depth),
                          (x + width // 2, water_y - 40)],
                         fill=(*hull, 255))
            # Deck line lit by the sunset sitting behind the fleet.
            draw.line([(x - width // 2 + 10, water_y - 30), (x + width // 2 - 10, water_y - 40)],
                      fill=(*GOLD, 200), width=5)
            # Stern castle.
            draw.rectangle([x + width // 2 - 96, water_y - 104, x + width // 2 - 34, water_y - 26],
                           fill=(*hull, 255))
            mast_top = water_y - 300 - (index * 34) % 90
            draw.line([(x, water_y - 26), (x, mast_top)], fill=(*hull, 255), width=8)
            sail = tuple(min(255, c + 58) for c in cfg["cloud"])
            draw.polygon([(x + 8, mast_top + 18), (x + 186, mast_top + 76),
                          (x + 8, mast_top + 168)], fill=(*sail, 228))
            draw.polygon([(x + 8, mast_top + 18), (x + 8, mast_top + 168),
                          (x + 54, mast_top + 122)], fill=(*cfg["cloud"], 150))
            draw.line([(x + 8, mast_top + 18), (x + 186, mast_top + 76)],
                      fill=(*GOLD, 160), width=3)
            # Oar bank under the hull.
            for oar in range(7):
                ox = x - width // 2 + 46 + oar * 34
                draw.line([(ox, water_y + 10), (ox - 18, water_y + depth + 10)],
                          fill=(*hull, 220), width=3)
        # Two ships alight: the whole point of the stage.
        for torch_x in (300, 1420):
            layer = add_glow(layer, (torch_x + 40, base_y - 170), 150, (250, 150, 54), 118)
            draw = Painter(layer)
            for flame in range(7):
                fx = torch_x - 70 + flame * 32
                fh = rng.randint(46, 110)
                draw.polygon([(fx - 13, base_y - 60), (fx, base_y - 60 - fh),
                              (fx + 13, base_y - 60)],
                             fill=(252, 160 + rng.randint(0, 56), 74, 206))
    elif theme == "mountain_pass":
        # Timber galleries cut into the slope.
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
            contact_shadow(draw, px, base_y, 26, (0, 0, 0, 80))
            draw.line([(px, base_y), (px, base_y - ph)], fill=(*dark, 255), width=7)
            for branch in range(4):
                by = base_y - ph * (0.45 + branch * 0.16)
                bw = 46 - branch * 8
                draw.polygon([(px - bw, by + 16), (px, by - 26), (px + bw, by + 16)],
                             fill=(*dark, 255))
                # Lit left flank of each bough.
                draw.polygon([(px - bw, by + 16), (px, by - 26), (px - bw * 0.3, by + 12)],
                             fill=(*light, 90))
    elif theme == "jungle":
        for totem_x in (480, 1240, 1940):
            contact_shadow(draw, totem_x + 22, base_y, 46, (0, 0, 0, 84))
            draw.rectangle([totem_x, base_y - 240, totem_x + 44, base_y],
                           fill=(56, 44, 30, 255))
            draw.rectangle([totem_x, base_y - 240, totem_x + 14, base_y],
                           fill=(84, 68, 46, 255))
            draw.ellipse([totem_x - 16, base_y - 288, totem_x + 60, base_y - 216],
                         fill=(96, 58, 36, 255))
            draw.ellipse([totem_x + 2, base_y - 272, totem_x + 16, base_y - 258],
                         fill=(226, 172, 88, 235))
            draw.ellipse([totem_x + 26, base_y - 272, totem_x + 40, base_y - 258],
                         fill=(226, 172, 88, 235))
        # Broad-leaf palms: the fronds droop away from the crown, which is what
        # separates a palm from a spider.
        for palm in range(8):
            px = 60 + palm * 300
            ph = rng.randint(200, 320)
            lean = rng.randint(-26, 26)
            crown_y = base_y - ph
            contact_shadow(draw, px, base_y, 34, (0, 0, 0, 78))
            # Trunk with a slight lean and a swollen base.
            draw.polygon([(px - 9, base_y), (px + 9, base_y),
                          (px + lean + 4, crown_y), (px + lean - 4, crown_y)],
                         fill=(*dark, 255))
            draw.polygon([(px - 9, base_y), (px - 3, base_y),
                          (px + lean - 2, crown_y), (px + lean - 4, crown_y)],
                         fill=(*light, 60))
            for leaf in range(6):
                angle = math.pi * (0.12 + leaf * 0.152)
                reach = rng.randint(96, 150)
                lx = px + lean + math.cos(angle) * reach
                # The blade tip falls below the crown, giving the droop.
                ly = crown_y + abs(math.sin(angle)) * 34 + rng.randint(0, 26)
                mid_x = (px + lean + lx) * 0.5
                mid_y = crown_y - 26
                draw.polygon([(px + lean, crown_y - 6), (mid_x, mid_y),
                              (lx, ly), (lx - 16, ly + 16), (mid_x - 14, mid_y + 18)],
                             fill=(*dark, 255))
                draw.polygon([(px + lean, crown_y - 6), (mid_x, mid_y),
                              (lx, ly), (lx - 16, ly + 16)],
                             fill=(*light, 55))
        # Bamboo stands: segmented culms with leaf sprays near the top.
        for bamboo in range(11):
            bx = 120 + bamboo * 196 + rng.randint(-40, 40)
            bh = rng.randint(190, 320)
            bx += rng.randint(-14, 14)
            contact_shadow(draw, bx, base_y, 20, (0, 0, 0, 66))
            seg = 6
            for index in range(seg):
                y0 = base_y - bh * index / seg
                y1 = base_y - bh * (index + 1) / seg
                draw.line([(bx, y0), (bx, y1)], fill=(*dark, 255),
                          width=max(3, 8 - index))
                draw.line([(bx - 5, y1), (bx + 5, y1)], fill=(*light, 70), width=2)
            for spray in range(4):
                angle = math.pi * (0.18 + spray * 0.21)
                lx = bx + math.cos(angle) * rng.randint(38, 66)
                ly = base_y - bh + math.sin(angle) * rng.randint(26, 46)
                draw.polygon([(bx, base_y - bh + 8), (lx - 12, ly + 8), (lx + 12, ly + 8)],
                             fill=(*dark, 255))
    elif theme == "graveyard":
        # North Mang graveyard: FEWER, MUCH LARGER stones. At 2400px a 40px
        # slab is a speck, and 1.7x-wide mounds every 156px merge into one
        # continuous strip that reads as a fence, so both are retuned here.
        stone = tuple(max(0, c - 24) for c in cfg["mid"])
        face = tuple(min(255, c + 34) for c in cfg["mid"])
        for index in range(9):
            x = 170 + index * 258 + rng.randint(-24, 24)
            w = rng.randint(98, 142)
            h = rng.randint(200, 320)
            top = base_y - h
            contact_shadow(draw, x, base_y, w, (0, 0, 0, 96))
            # Narrow mound only - wide ones fuse into a bar.
            draw.ellipse([x - w, base_y - 18, x + w, base_y + 12], fill=(*mid, 200))
            # Slab with a rounded head.
            draw.rectangle([x - w // 2, top + w // 2, x + w // 2, base_y + 6],
                           fill=(*stone, 255))
            draw.ellipse([x - w // 2, top, x + w // 2, top + w], fill=(*stone, 255))
            # Lit left plane so the stone has a facing side.
            draw.rectangle([x - w // 2, top + w // 2, x - w // 2 + w // 4, base_y + 6],
                           fill=(*face, 66))
            draw.ellipse([x - w // 2, top, x - w // 4, top + w], fill=(*face, 66))
            # Carved cross on alternating stones.
            if index % 2 == 0:
                cy = top + int(h * 0.40)
                draw.rectangle([x - w // 2 + 12, cy, x + w // 2 - 12, cy + 15],
                               fill=(*face, 92))
                draw.rectangle([x - 7, cy - 46, x + 7, cy + 61], fill=(*face, 92))
        # Bare, wind-bent trees between the stones.
        for tree in range(5):
            tx = 300 + tree * 462
            th = rng.randint(330, 470)
            draw.line([(tx, base_y), (tx + rng.randint(-20, 20), base_y - th)],
                      fill=(*stone, 255), width=17)
            for branch in range(4):
                by = base_y - th * (0.48 + branch * 0.14)
                length = rng.randint(95, 170)
                side = 1 if branch % 2 else -1
                draw.line([(tx, by), (tx + side * length, by - length * 0.62)],
                          fill=(*stone, 240), width=max(4, 13 - branch * 2))
        for wisp in range(7):
            wx = 200 + wisp * 320
            layer = add_glow(layer, (wx, base_y - 220), 58, (150, 196, 220), 50)
            draw = Painter(layer)
        draw = Painter(layer)
    return layer


def paint_ground(cfg: dict, seed: int) -> Image.Image:
    """The NEAR plate: a textured battlefield floor, not a black band.

    The ground contact stays on row 980 (`GROUND_Y`) so the engine can align
    the plate with the physical walk line.
    """
    rng = random.Random(seed)
    base = cfg["near"]
    light = tuple(min(255, c + 26) for c in base)
    dark = tuple(max(0, c - 9) for c in base)
    accent = cfg["accent"]
    kind = cfg.get("ground", "dirt")

    # --- textured surface, generated as noise so it has real grain ----------
    texture = tileable_fbm(W, H, 6, 9, seed, gain=0.55)
    fine = tileable_fbm(W, H, 4, 40, seed + 5, gain=0.5)
    mix = np.clip(texture * 0.66 + fine * 0.34, 0.0, 1.0)
    base_arr = np.array(base, dtype=np.float32)[None, None, :]
    light_arr = np.array(light, dtype=np.float32)[None, None, :]
    dark_arr = np.array(dark, dtype=np.float32)[None, None, :]
    rgb = np.where(mix[:, :, None] < 0.5,
                   dark_arr + (base_arr - dark_arr) * (mix[:, :, None] * 2.0),
                   base_arr + (light_arr - base_arr) * ((mix[:, :, None] - 0.5) * 2.0))

    # Vertical falloff: the floor is brightest just under the horizon (where
    # the light rakes across it) and sinks into shadow toward the camera, so
    # the ground reads as a receding plane instead of a flat slab.
    depth = np.zeros((H, 1), dtype=np.float32)
    for y in range(H):
        if y <= GROUND_Y:
            depth[y, 0] = 0.78
        else:
            t = (y - GROUND_Y) / float(H - GROUND_Y)
            depth[y, 0] = 0.78 + 0.34 * t
    rgb = rgb * depth[:, :, None]
    # A warm rim of light along the horizon line.
    rim = np.zeros((H, 1), dtype=np.float32)
    for y in range(GROUND_Y - 26, GROUND_Y + 26):
        if 0 <= y < H:
            rim[y, 0] = 1.0 - abs(y - GROUND_Y) / 26.0
    rgb = np.clip(rgb + rim[:, :, None] * np.array(cfg["fog"], dtype=np.float32)[None, None, :] * 0.30,
                  0, 255)

    # The plate must be TRANSPARENT above the horizon, otherwise it covers the
    # sky, far and mid plates the engine stacks underneath it. The ground
    # contact sits on row 980; the edge itself is given a slight wobble so it
    # does not read as a ruler-straight line.
    horizon = ridge_line(W, GROUND_Y - 6, 16, 26, seed + 31, 2.4)
    alpha = np.zeros((H, W), dtype=np.float32)
    for x in range(W):
        edge = float(horizon[x])
        for y in range(max(0, int(edge) - 2), H):
            alpha[y, x] = 1.0

    arr = np.concatenate([rgb, (alpha * 255.0)[:, :, None]], axis=2)
    near = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = Painter(near)

    # --- horizon blend: a soft haze band welds ground to the mid layer -----
    blend = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bd = Painter(blend)
    for y in range(GROUND_Y - 150, GROUND_Y + 20):
        t = 1.0 - abs(y - GROUND_Y) / 170.0
        bd.rectangle([0, y, W, y + 1], fill=(*cfg["fog"], int(78 * max(t, 0.0))))
    near = Image.alpha_composite(near, blend.filter(ImageFilter.GaussianBlur(22)))
    draw = Painter(near)

    # --- scattered debris -------------------------------------------------
    if kind == "stone":
        for _ in range(190):
            x = rng.randrange(-40, W + 40)
            y = rng.randrange(GROUND_Y - 10, min(GROUND_Y + 92, H))
            rx = rng.randint(6, 26)
            ry = max(2, int(rx * rng.uniform(0.3, 0.55)))
            draw.ellipse([x, y, x + rx, y + ry], fill=(*dark, 185))
            draw.ellipse([x, y, x + rx, y + max(2, ry // 2)], fill=(*light, 140))
    else:
        draw_rocks(draw, rng, GROUND_Y + 10, (*light, 130), (*dark, 170))
        draw_grass(draw, rng, GROUND_Y + 26, (*light, 150), 520, 46)

    # Wheel ruts / plough lines give the floor a direction.
    for _ in range(9):
        rx = rng.randrange(W)
        draw.line([(rx, GROUND_Y + 34), (rx + rng.randint(320, 760), GROUND_Y + 52)],
                  fill=(*dark, 110), width=rng.randint(3, 8))

    # Scattered accents: broken spears, shields, crates. Sparse and dim so
    # they read as debris rather than as gameplay objects.
    for _ in range(22):
        x = rng.randrange(W)
        y = GROUND_Y + rng.randint(6, 74)
        if rng.random() < 0.45:
            # A broken shaft lying at an angle.
            length = rng.randint(30, 80)
            draw.line([(x, y), (x + length, y + rng.randint(-8, 8))],
                      fill=(*dark, 185), width=rng.randint(2, 4))
        else:
            # A discarded round shield.
            r = rng.randint(9, 18)
            draw.ellipse([x, y - r * 0.4, x + r, y + r * 0.6], fill=(*dark, 170))
            draw.ellipse([x + r * 0.2, y - r * 0.4, x + r * 0.8, y + r * 0.2],
                         fill=(*accent, 90))

    near = paper_grain(near, seed + 9, 2.8)
    return near


def paint_foreground(cfg: dict, seed: int) -> Image.Image:
    """Transparent foreground: mist, embers and edge fronds only.

    This plate is composited over the battle, so it must stay mostly
    transparent and never obscure the action in the middle of the screen.
    """
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = Painter(layer)
    rng = random.Random(seed)
    fore = cfg["fore"]
    theme = cfg["theme"]

    # Out-of-focus reeds along the extreme edges only. Blades are drawn as
    # tapering curves that arc away from the base, which reads as wind-blown
    # grass rather than as a bare stick or a mushroom. The whole plate is
    # blurred at the end, which sells the "close to camera" depth of field.
    leaf = tuple(min(255, c + 16) for c in fore)
    for side in (0, 1):
        direction = 1 if side == 0 else -1
        for index in range(9):
            base_x = -20 + index * 74 if side == 0 else W + 20 - index * 74
            height = rng.randint(170, 380)
            lean = rng.randint(20, 90) * direction
            # A blade is a quadratic arc; sample it and taper the width.
            steps = 12
            points = []
            for step in range(steps + 1):
                t = step / steps
                # Arc: rises then leans over.
                x = base_x + lean * (t ** 1.7)
                y = H + 20 - height * math.sin(t * math.pi * 0.5)
                points.append((x, y))
            for step in range(steps):
                width = max(1, int((1.0 - step / steps) * rng.randint(4, 9)))
                draw.line([points[step], points[step + 1]],
                          fill=(*fore, 205), width=width)
            # A seed head on roughly half the blades.
            if rng.random() < 0.45:
                tip_x, tip_y = points[-1]
                draw.ellipse([tip_x - 4, tip_y - 16, tip_x + 4, tip_y + 4],
                             fill=(*leaf, 185))

    if theme in ("camp", "granary", "fortress", "gate"):
        draw_banner(draw, 120, H + 40, 620, (*cfg["accent"], 190), (*fore, 235))
        draw_banner(draw, W - 120, H + 40, 560, (*cfg["accent"], 180), (*fore, 235))

    # Drifting mist wisps across the lower third: soft, low alpha.
    mist = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = Painter(mist)
    for _ in range(34):
        x = rng.randrange(-400, W)
        y = rng.randrange(560, H)
        rx = rng.randint(260, 620)
        ry = rng.randint(22, 64)
        md.ellipse([x - rx, y - ry, x + rx, y + ry],
                   fill=(*cfg["fog"], rng.randint(10, 26)))
    layer = Image.alpha_composite(layer, mist.filter(ImageFilter.GaussianBlur(34)))
    draw = Painter(layer)

    if theme == "burning_city":
        for _ in range(90):
            x = rng.randrange(W)
            y = rng.randrange(120, 700)
            r = rng.randint(1, 3)
            draw.ellipse([x, y, x + r, y + r],
                         fill=(250, 150 + rng.randint(0, 70), 60, rng.randint(90, 220)))
    elif theme in ("jungle", "graveyard"):
        for _ in range(70):
            x = rng.randrange(W)
            y = rng.randrange(80, 560)
            r = rng.randint(1, 3)
            draw.ellipse([x, y, x + r, y + r],
                         fill=(150, 220, 170, rng.randint(50, 140)))
    elif theme == "river":
        for _ in range(40):
            x = rng.randrange(W)
            y = rng.randrange(700, 1000)
            length = rng.randint(60, 200)
            draw.line([(x, y), (x + length, y)], fill=(190, 210, 220, rng.randint(24, 60)),
                      width=2)
    elif theme == "camp":
        for _ in range(46):
            x = rng.randrange(W)
            y = rng.randrange(420, 900)
            r = rng.randint(1, 3)
            draw.ellipse([x, y, x + r, y + r],
                         fill=(226, 172, 96, rng.randint(30, 90)))

    # Vignette: darken the very bottom so the HUD reads against it.
    vignette = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vd = Painter(vignette)
    for y in range(H - 220, H):
        a = int(120 * (y - (H - 220)) / 220)
        vd.rectangle([0, y, W, y + 1], fill=(*fore, a))
    layer = Image.alpha_composite(layer, vignette)
    # Soften the whole plate: the foreground is the closest thing to camera,
    # so a little blur sells the depth of field against the sharp mid layer.
    return layer.filter(ImageFilter.GaussianBlur(3.2))


def paint_stage(stage: str, cfg: dict) -> dict[str, Image.Image]:
    seed = sum(ord(c) for c in stage) * 7 + 13

    # ---- sky -------------------------------------------------------------
    # Seamless horizontally: the engine pans this plate across the level, so
    # the left and right edges must meet exactly.
    sky = vertical_gradient(cfg["sky"][0], cfg["sky"][1])
    if cfg["night"]:
        sky = add_stars(sky, seed + 1)
    sky = add_clouds(sky, seed + 2, cfg["cloud"], alpha=88 if not cfg["night"] else 56,
                     y_top=30, y_bottom=560, scale=12)
    sky = add_clouds(sky, seed + 3, cfg["cloud"], alpha=50, y_top=260, y_bottom=780,
                     scale=30)
    sky = add_weather(sky, cfg, seed + 6)
    sx, sy, scol, sstr = cfg["sun"]
    sky = add_glow(sky, (sx, sy), 340, scol, sstr // 2, falloff=2.6)
    sky = add_glow(sky, (sx, sy), 120, scol, sstr, falloff=1.7)
    sky = paper_grain(sky, seed + 4, 2.4)

    # ---- far -------------------------------------------------------------
    # Distant mass: three ranges so it never reads as one flat silhouette.
    far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # Three ranges, palest and furthest back, so the plate reads as receding
    # depth rather than one black mass sitting behind the props.
    far_tone = tuple(min(255, c + 42) for c in cfg["far"])
    profile3 = ridge_line(W, 742, 250, 7, seed + 17, 1.2)
    far = Image.alpha_composite(far, fill_below(profile3, H, (*cfg["fog"], 175)))
    profile = ridge_line(W, 790, 300, 5, seed + 11, 1.4)
    far = Image.alpha_composite(far, fill_below(profile, H, (*far_tone, 255)))
    profile2 = ridge_line(W, 830, 190, 9, seed + 12, 1.8)
    far = Image.alpha_composite(far, fill_below(profile2, H, (*cfg["far"], 240)))
    far = Image.alpha_composite(far, rim_light(profile, H, cfg["fog"], 2, 120))
    # Distant ranges sink into shadow toward the bottom of the plate. Without
    # this the far layer stays a bright, flat wash all the way down and the
    # mid props lose their silhouette against it.
    far = darken_below(far, 690, H, 0.52)
    far = apply_haze(far, cfg["fog"], 430, 830, 62)
    far = add_fog_band(far, seed + 13, cfg["fog"], 790, 130, 58)
    far = paper_grain(far, seed + 14, 2.0)

    # ---- mid -------------------------------------------------------------
    mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    profile_mid = ridge_line(W, 872, 128, 13, seed + 21, 2.1)
    mid = Image.alpha_composite(mid, fill_below(profile_mid, H, (*cfg["mid"], 255)))
    mid = paint_mid_scenery(mid, cfg, seed + 22)
    # Soften the prop edges so they read as brushed ink rather than vector.
    mid = ink_wash(mid, seed + 25, 0.22)
    mid = add_fog_band(mid, seed + 23, cfg["fog"], 880, 120, 56)
    mid = paper_grain(mid, seed + 24, 2.4)

    # ---- near (ground) --------------------------------------------------
    near = paint_ground(cfg, seed + 31)

    # ---- fore -----------------------------------------------------------
    fore = paint_foreground(cfg, seed + 41)
    fore = paper_grain(fore, seed + 42, 1.6)

    tile_base = tuple(min(255, c + 18) for c in cfg["near"])
    tile_light = tuple(min(255, c + 40) for c in cfg["near"])
    tile = make_ground_tile(tile_base, cfg["near"], tile_light, seed + 51)

    return {"sky": sky, "far": far, "mid": mid, "near": near, "fore": fore, "tile": tile}


def main(argv: list[str]) -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    targets: list[str] = []
    argv = list(argv[1:])
    while argv:
        token = argv.pop(0)
        if token in ("--stage", "-s"):
            if not argv:
                print("--stage needs a value")
                return 2
            targets.append(argv.pop(0))
        elif token.startswith("--stage="):
            targets.append(token.split("=", 1)[1])
        else:
            targets.append(token)
    if not targets:
        targets = list(STAGES.keys())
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











