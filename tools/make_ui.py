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


def inside(shape, radius):
    """Distance to the rounded edge of a plate, positive inside."""
    h, w = shape
    y, x = np.mgrid[:h, :w].astype(np.float32) + 0.5
    dx = np.minimum(x, w - x)
    dy = np.minimum(y, h - y)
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


# "fill" repeats without seams, "frame" has an empty middle for large plates,
# "edge" is thinner for buttons, and "card" is the whole plate of a tower.

def grid(shape):
    return np.mgrid[: shape[0], : shape[1]].astype(np.float32) + 0.5


def marble_stone(shape, seed, base="cfc4b2"):
    cloud = noise(shape, 60, seed)
    color = mix(rgb(base), rgb("a99c8b"), step(-0.1, 1.0, cloud) * 0.75)
    color = mix(color, rgb("e6dccb"), step(0.0, 1.0, -cloud) * 0.7)
    color = mix(color, rgb("77695d"), veins(shape, 70, seed + 10, 2.2) * 0.26)
    color = mix(color, rgb("8d7c6a"), veins(shape, 34, seed + 20, 1.2) * 0.13)
    return color * (1 + 0.03 * noise(shape, 2, seed + 30))[..., None]


def fill():
    save("fill", marble_stone((1024, 1024), 1), np.ones((1024, 1024)))


def frame(name, shape, width, niche=None):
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


FRAME, CARD, NICHE = (160, 160), (280, 216), (26, 24, 190, 182)
PLATES = [
    (fill,),
    (frame, "frame", FRAME, 10),
    (frame, "edge", FRAME, 6),
    (frame, "card", CARD, 7, NICHE),
]


def make(job):
    job[0](*job[1:])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with Pool() as pool:
        pool.map(make, PLATES, chunksize=1)
