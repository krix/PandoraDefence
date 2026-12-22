#!/usr/bin/env python3
"""Makes the plates behind the interface in assets/ui. Needs numpy, scipy and Pillow.

Every plate is a small height map lit from the upper left, at twice the size of
the interface so that it stays sharp on large screens. Usage: tools/make_ui.py
"""
import os
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui")
LIGHT = np.array([-0.45, -0.65, 0.62], np.float32)
LIGHT /= np.linalg.norm(LIGHT)
HALF = LIGHT + np.array([0, 0, 1], np.float32)
HALF /= np.linalg.norm(HALF)


def noise(shape, scale, seed):
    """Cloud noise from -1 to 1 without seams."""
    rng = np.random.default_rng(seed)
    total = np.zeros(shape, np.float32)
    weight = 1.0
    while scale >= 1:
        layer = gaussian_filter(rng.standard_normal(shape).astype(np.float32), scale, mode="wrap")
        total += weight * layer / layer.std()
        weight *= 0.5
        scale /= 2
    return np.clip(total / total.std() / 2.5, -1, 1)


def veins(shape, scale, seed, width):
    """Thin winding lines, 1 on the line."""
    n = noise(shape, scale, seed)
    y, x = np.mgrid[: shape[0], : shape[1]].astype(np.float32)
    n = map_coordinates(n, [y + 26 * noise(shape, scale / 2, seed + 1), x + 26 * noise(shape, scale / 2, seed + 2)], order=1, mode="wrap")
    gy, gx = np.gradient(n)
    distance = np.abs(n) / (np.hypot(gx, gy) + 2e-3)
    return np.exp(-(distance / width) ** 2)


def inside(shape, radius, inset=0.0, notch=False):
    """Distance to the edge of a plate, positive inside. A notch cuts the corners inwards."""
    h, w = shape
    y, x = np.mgrid[:h, :w].astype(np.float32) + 0.5
    dx = np.minimum(x, w - x) - inset
    dy = np.minimum(y, h - y) - inset
    if notch:
        return np.minimum(np.minimum(dx, dy), np.hypot(dx, dy) - radius)
    qx, qy = np.maximum(radius - dx, 0), np.maximum(radius - dy, 0)
    return np.where((qx > 0) & (qy > 0), radius - np.hypot(qx, qy), np.minimum(dx, dy))


def step(a, b, x):
    """Smooth change from 0 at a to 1 at b."""
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, np.float32)
    return a * (1 - t[..., None]) + b * t[..., None]


def rgb(code):
    return np.array([int(code[i : i + 2], 16) for i in (0, 2, 4)], np.float32) / 255


def lit(height, color, shine, gloss=24.0, ambient=0.55):
    gy, gx = np.gradient(height)
    n = np.dstack([-gx, -gy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    diffuse = np.clip(n @ LIGHT, 0, 1) / LIGHT[2]
    glint = np.clip(n @ HALF, 0, 1) ** gloss
    flat = HALF[2] ** gloss
    return color * (ambient + (1 - ambient) * diffuse)[..., None] + shine * np.clip(glint - flat, 0, 1)[..., None]


def save(name, color, alpha):
    pixels = np.dstack([np.clip(color, 0, 1), np.clip(alpha, 0, 1)])
    Image.fromarray((pixels * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def ring(d, start, width):
    """Rounded bead that runs along the edge, 0 to 1."""
    t = np.clip((d - start) / width, 0, 1)
    return np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))


# Each material has a "fill" that repeats without seams, a "frame" with an empty
# middle for large plates, a thinner "edge" for buttons, and the "card" of a tower.

def grid(shape):
    return np.mgrid[: shape[0], : shape[1]].astype(np.float32) + 0.5


def marble_stone(shape, seed, base="cfc4b2"):
    cloud = noise(shape, 60, seed)
    color = mix(rgb(base), rgb("a99c8b"), step(-0.1, 1.0, cloud) * 0.75)
    color = mix(color, rgb("e6dccb"), step(0.0, 1.0, -cloud) * 0.7)
    color = mix(color, rgb("77695d"), veins(shape, 70, seed + 10, 2.2) * 0.26)
    color = mix(color, rgb("8d7c6a"), veins(shape, 34, seed + 20, 1.2) * 0.13)
    return color * (1 + 0.03 * noise(shape, 2, seed + 30))[..., None]


def marble_fill():
    save("marble_fill", marble_stone((1024, 1024), 1), np.ones((1024, 1024)))


def marble_frame(name, shape, width, niche=None):
    d = inside(shape, 10)
    color = marble_stone(shape, 3, "ddd3c2")
    metal = ring(d, 8, width)
    height = 7 * step(0, 8, d) + 6 * metal - 3 * ring(d, 9 + width, 5)
    color = mix(color, rgb("9a6a35") * (1 + 0.16 * noise(shape, 5, 50))[..., None], step(0.05, 0.3, metal))
    alpha = step(0, 1.5, d)
    if niche:
        # A dark alcove, in which the pale statue stands out.
        x0, y0, x1, y1 = niche
        y, x = grid(shape)
        r = (x1 - x0) / 2
        dome = r - np.hypot(x - (x0 + x1) / 2, np.minimum(y - (y0 + r * 0.55), 0) * 1.8)
        hole = np.minimum(dome, y1 - y)
        height = height - 9 * step(-2, 5, hole)
        color = mix(color, mix(rgb("1c2233"), rgb("47424a"), (y - y0) / (y1 - y0)), step(0, 3, hole))
        save(name, lit(height, color, rgb("fff0d0") * 0.35), alpha)
        return
    shade = lit(height, color, rgb("fff0d0") * 0.35)
    # Behind the metal only a soft shadow lies on the stone.
    end = 8 + width
    solid = 1 - step(end, end + 1.5, d)
    shadow = 0.42 * np.exp(-np.clip(d - end, 0, None) / 9)
    save(name, mix(rgb("2a1c10") * np.ones(shape + (3,), np.float32), shade, solid), alpha * np.maximum(solid, shadow * step(64, 40, d)))


def bronze_metal(shape, seed, base, light):
    color = mix(rgb(base), rgb(light), step(-0.6, 1.2, noise(shape, 40, seed)) * 0.6)
    color = mix(color, rgb("3f7a68"), step(0.35, 1.0, noise(shape, 26, seed + 1)) * 0.3)
    return color


def bronze_fill(name, seed, base, light):
    shape = (1024, 1024)
    height = 0.55 * noise(shape, 12, seed + 2)
    save(name, lit(np.pad(height, 1, mode="wrap"), np.pad(bronze_metal(shape, seed, base, light), ((1, 1), (1, 1), (0, 0)), mode="wrap"), rgb("ffe2a0") * 0.9, 18)[1:-1, 1:-1], np.ones(shape))


def bronze_frame(name, shape, rim, rivets=False, niche=None):
    d = inside(shape, 16, 0, True)
    gold = rgb("c48a3c") * (1 + 0.12 * noise(shape, 6, 4))[..., None]
    bead = ring(d, 1, rim - 4)
    height = 9 * bead
    color = mix(np.ones(shape + (3,), np.float32) * rgb("120b06"), gold, step(0.1, 0.4, bead))
    solid = 1 - step(rim - 3, rim - 1, d)
    groove = ring(d, rim + 3, 4)
    alpha = np.maximum(solid, np.maximum(groove * 0.75, 0.5 * np.exp(-np.clip(d - rim, 0, None) / 10) * step(64, 40, d)))
    if rivets:
        h, w = shape
        y, x = grid(shape)
        for cx, cy in [(38, 38), (w - 38, 38), (38, h - 38), (w - 38, h - 38)]:
            r = np.hypot(x - cx, y - cy) / 8
            dome = np.sqrt(np.clip(1 - r * r, 0, 1))
            height = height + 8 * dome
            color = mix(color, gold, step(0, 0.3, dome))
            alpha = np.maximum(alpha, np.maximum(step(0, 0.3, dome), np.exp(-((r - 1.1) / 0.25) ** 2) * 0.7))
    if niche:
        x0, y0, x1, y1 = niche
        y, x = grid(shape)
        hole = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(y - y0, y1 - y))
        color = mix(bronze_metal(shape, 13, "3b2614", "6f4820"), color, np.maximum(solid, groove * 0.75))
        height = height - 7 * step(-2, 4, hole)
        color = mix(color, mix(rgb("0d1420"), rgb("33425a"), (y - y0) / (y1 - y0)), step(0, 3, hole))
        alpha = np.ones(shape)
    save(name, lit(height, color, rgb("ffe2a0") * 0.9, 18), alpha * step(0, 1.5, d))


def slate(shape, seed):
    # Split slate: flat steps with sharp edges.
    n = noise(shape, 30, seed)
    layers = np.floor(n * 5) + step(0.75, 1.0, n * 5 - np.floor(n * 5))
    height = 0.7 * layers + 0.12 * noise(shape, 4, seed + 1)
    return lit(height, mix(rgb("0b0e17"), rgb("1c2438"), step(-0.8, 1.0, n)), rgb("9fc4ff") * 0.35, 14)


def storm_fill():
    shape = (1024, 1024)
    line = veins(shape, 60, 65, 1.4) * step(0.1, 0.75, noise(shape, 70, 73))
    glow = np.clip(gaussian_filter(line, 9, mode="wrap") * 3.2, 0, 1)
    shade = slate(shape, 21) + glow[..., None] * rgb("3f9be0") * 0.4
    save("storm_fill", mix(shade, rgb("a9dcff"), line * 0.6), np.ones(shape))


def storm_frame(name, shape, glow, strength=1.0, niche=None):
    # The outer 12 pixels hold the glow around the edge.
    d = inside(shape, 14, 12, True)
    glow = rgb(glow)
    edge = np.exp(-((d - 1.5) / 1.6) ** 2) * strength
    outer = np.exp(-np.abs(d) / 5.5) * 0.5 * strength
    body = step(-0.5, 1.0, d)
    shade = slate(shape, 23) if niche else np.ones(shape + (3,), np.float32) * rgb("0d111c")
    if niche:
        x0, y0, x1, y1 = niche
        y, x = grid(shape)
        spot = np.exp(-(((x - (x0 + x1) / 2) / (x1 - x0) * 2.2) ** 2 + ((y - (y0 + y1) / 2) / (y1 - y0) * 2.2) ** 2))
        shade = shade + spot[..., None] * rgb("3a6ca8") * 0.55
    shade = mix(shade + outer[..., None] * glow * 0.6, glow * 1.05, np.clip(edge, 0, 1) * 0.9)
    alpha = body if niche else body * (1 - step(12, 40, d))
    save(name, mix(glow * np.ones(shape + (3,), np.float32), shade, body), np.maximum(alpha, outer * (d < 0)))


FRAME, CARD, NICHE = (160, 160), (280, 216), (26, 24, 190, 182)
PLATES = [
    (marble_fill,),
    (marble_frame, "marble_frame", FRAME, 10),
    (marble_frame, "marble_edge", FRAME, 6),
    (marble_frame, "marble_card", CARD, 7, NICHE),
    (bronze_fill, "bronze_fill", 11, "2b1c11", "553717"),
    (bronze_fill, "bronze_warm", 12, "5a2a12", "9a5520"),
    (bronze_frame, "bronze_frame", FRAME, 18, True),
    (bronze_frame, "bronze_edge", FRAME, 13),
    (bronze_frame, "bronze_card", CARD, 13, False, (24, 24, 192, 180)),
    (storm_fill,),
    (storm_frame, "storm_frame", FRAME, "5fc4ff"),
    (storm_frame, "storm_edge", FRAME, "5fc4ff", 0.7),
    (storm_frame, "storm_gold", FRAME, "ffb648", 1.2),
    (storm_frame, "storm_card", CARD, "5fc4ff", 0.7, NICHE),
]


def make(job):
    job[0](*job[1:])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with Pool() as pool:
        pool.map(make, PLATES, chunksize=1)
