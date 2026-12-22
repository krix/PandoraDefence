"""Buildings, plants and ground pieces. One unit is one field of the game grid."""
import numpy as np

import shapes as S
from human import unit


def _flutes(depth=0.09, count=16):
    return lambda t, i: 1 - depth * np.abs(np.sin(t * count / 2)) ** 0.7


def _chip(v, seed, amount=0.02, size=6.0):
    return v + S.noise3(v * size, seed)[:, None] * amount * np.array([1, 0.4, 1])


def _shaft(m, r0, r1, height, y0, role="marble", seed=0, broken=False, sides=96):
    rows = 20
    prof = []
    for i in range(rows):
        t = i / (rows - 1)
        prof.append((r0 + (r1 - r0) * t ** 1.25, y0 + height * t))
    v, f = S.lathe(prof, sides, _flutes())
    if broken:
        top = v[:, 1] > y0 + height * 0.62
        cut = S.noise3(np.c_[v[:, 0] * 9, np.zeros(len(v)), v[:, 2] * 9], seed) * 0.5 + v[:, 0] * 1.2
        v[:, 1] = np.where(top, np.minimum(v[:, 1], y0 + height * (0.80 + 0.22 * cut)), v[:, 1])
    m.add((_chip(v, seed, 0.004, 14), f), role)


def column(m, variant=0):
    m.add(S.move(S.box((0.66, 0.09, 0.66), 0.018), (0, 0.045, 0)), "marble", flat=True)
    m.add(S.lathe([(0.29, 0.09), (0.31, 0.11), (0.31, 0.135), (0.27, 0.16), (0.255, 0.165), (0.275, 0.185), (0.27, 0.205), (0.24, 0.215)], 48), "marble")
    _shaft(m, 0.225, 0.185, 0.80 if variant != 2 else 0.62, 0.21, seed=variant, broken=variant == 2)
    if variant != 2:
        y = 1.01
        m.add(S.lathe([(0.185, y), (0.20, y + 0.012), (0.19, y + 0.026), (0.205, y + 0.04), (0.265, y + 0.085), (0.275, y + 0.10)], 48), "marble")
        m.add(S.move(S.box((0.60, 0.085, 0.60), 0.014), (0, y + 0.142, 0)), "marble", flat=True)
        if variant == 1:
            m.add(S.lathe([(0.10, y + 0.185), (0.07, y + 0.21), (0.06, y + 0.24), (0.17, y + 0.30), (0.20, y + 0.335), (0.185, y + 0.335), (0.15, y + 0.31)], 28), "bronze")
            m.add(S.ball((0, y + 0.32, 0), (0.155, 0.03, 0.155), 16, 8), "glow")
        else:
            for x in (-1, 1):
                m.add(S.move(S.lathe([(0.055, -0.27), (0.06, 0.0), (0.055, 0.27)], 16), (x * 0.24, y + 0.065, 0), S.euler(90)), "marble")


def base(m, level):
    """Pedestal of a tower; it grows and gets richer with every level."""
    h = BASE_HEIGHT[level]
    m.add(S.lathe([(0.45, 0.0), (0.46, 0.02), (0.46, 0.06), (0.445, 0.075)], 56), "marble")
    m.add(S.lathe([(0.40, 0.075), (0.41, 0.09), (0.41, 0.12), (0.39, 0.135), (0.355, 0.15)], 56), "marble")
    m.add(S.lathe([(0.335, y) for y in (0.140, 0.156, 0.175, h * 0.55, h - 0.11, h - 0.09, h - 0.07)], 80, _flutes(0.05, 20)), "marble")
    m.add(S.lathe([(0.34, h - 0.085), (0.37, h - 0.07), (0.37, h - 0.05), (0.385, h - 0.035), (0.385, h), (0.355, h + 0.004)], 56), "marble")
    ring = lambda r, y, k, role: m.add(S.tube([[np.sin(a) * r, y, np.cos(a) * r] for a in np.linspace(0, 2 * np.pi, 56)], k, 7), role)
    ring(0.375, h - 0.043, 0.012, "gold" if level > 1 else "bronze")
    if level >= 2:
        ring(0.435, 0.082, 0.014, "glow")
        # Laurel wreath around the drum
        for i in range(28):
            a = i * 2 * np.pi / 28
            for y in (-1, 1):
                d = [np.cos(a) * 0.8, y * 0.5, -np.sin(a) * 0.8]
                m.add(S.move(S.blade(0.085, 0.020, 0.006), [np.sin(a) * 0.345, h * 0.5 + 0.045, np.cos(a) * 0.345], S.frame(d, [np.sin(a), 0, np.cos(a)])), "gold")
    if level >= 3:
        ring(0.475, 0.022, 0.016, "gold")
        for i in range(4):
            a = i * np.pi / 2 + np.pi / 4
            p = np.array([np.sin(a) * 0.44, 0.07, np.cos(a) * 0.44])
            m.add(S.move(S.lathe([(0.035, 0), (0.022, 0.03), (0.016, 0.20), (0.022, 0.23), (0.060, 0.28), (0.064, 0.30), (0.052, 0.295)], 14), p), "gold")
            m.add(S.move(S.lathe([(0.045, 0.285), (0.032, 0.33), (0.004, 0.41)], 9), p), "glow")


BASE_HEIGHT = {1: 0.30, 2: 0.36, 3: 0.44}


def dress_poseidon(m):
    n = 96
    rows = []
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    for r, y in ((0.40, 0.30), (0.47, 0.31), (0.53, 0.28), (0.56, 0.21), (0.55, 0.15)):
        crest = 0.035 * np.maximum(0, np.sin(a * 9 + r * 14)) ** 2
        rows.append(np.stack([np.sin(a) * (r + crest), np.full(n, y) + crest * 1.6, np.cos(a) * (r + crest)], 1))
    m.add(S.grid(np.array(rows), loop_u=True), "water", thick=0.012)
    for i in range(7):
        t = i * 2 * np.pi / 7
        path = [[np.sin(t + s * 0.9) * (0.47 + 0.10 * np.sin(s * 3)), 0.28 + 0.34 * s - 0.24 * s ** 3, np.cos(t + s * 0.9) * (0.47 + 0.10 * np.sin(s * 3))] for s in np.linspace(0, 1.15, 12)]
        m.add(S.tube(path, np.linspace(0.05, 0.004, 12), 7), "water")


def dress_boreas(m):
    rng = np.random.default_rng(4)
    for i in range(30):
        a = i * 2.399
        r, k = rng.uniform(0.38, 0.48), rng.uniform(0.12, 0.34)
        v, f = S.lathe([(0.20 * k, 0), (0.24 * k, 0.55 * k), (0.004, k)], 6)
        m.add(S.move((v, f), (np.sin(a) * r, rng.uniform(0.0, 0.24), np.cos(a) * r), S.along([np.sin(a) * 0.45, 1, np.cos(a) * 0.45])), "ice", flat=True)


def dress_hephaestus(m):
    rng = np.random.default_rng(3)
    for i in range(16):
        a = i * 2 * np.pi / 16 + rng.uniform(-0.1, 0.1)
        path = [[np.sin(a + 0.06 * np.sin(k * 2.0)) * r, h, np.cos(a + 0.06 * np.sin(k * 2.0)) * r] for k, (r, h) in enumerate(((0.35, 0.305), (0.392, 0.29), (0.395, 0.24), (0.36, 0.20), (0.40, 0.14), (0.465, 0.05), (0.52, 0.01)))]
        m.add(S.tube(path[: rng.integers(5, 8)], rng.uniform(0.014, 0.026), 6), "lava")


def anvil(m):
    v, f = S.lathe([(0.11, 0.0), (0.10, 0.06), (0.065, 0.10), (0.06, 0.20), (0.08, 0.24)], 18)
    m.add((v, f), "dark")
    m.add(S.move(S.box((0.27, 0.09, 0.15), 0.016), [0, 0.285, 0]), "dark", flat=True)
    m.add(S.move(S.lathe([(0.065, 0), (0.045, 0.10), (0.008, 0.18)], 12), [0.13, 0.30, 0], S.euler(0, 0, -90)), "dark")


def halo_a(m):
    """Sunburst behind the statue."""
    for i in range(16):
        a = np.pi * 2 * i / 16
        k = 0.24 if i % 2 else 0.15
        m.add(S.move(S.blade(k, 0.018, 0.006), [np.sin(a) * 0.30, np.cos(a) * 0.30, 0], S.frame([np.sin(a), np.cos(a), 0], [0, 0, 1])), "gold")
    m.add(S.tube([[np.sin(a) * 0.29, np.cos(a) * 0.29, 0] for a in np.linspace(0, 2 * np.pi, 56)], 0.013, 7), "glow")


def halo_b(m):
    """Double ring with stars behind the statue."""
    for r, k, role in ((0.36, 0.012, "gold"), (0.30, 0.009, "glow")):
        m.add(S.tube([[np.sin(a) * r, np.cos(a) * r, 0] for a in np.linspace(0, 2 * np.pi, 56)], k, 7), role)
    for i in range(8):
        a = np.pi * 2 * i / 8
        for q in range(4):
            b = a + q * np.pi / 2
            m.add(S.move(S.blade(0.075, 0.016, 0.006), [np.sin(a) * 0.36, np.cos(a) * 0.36, 0], S.frame([np.sin(b), np.cos(b), 0], [0, 0, 1])), "glow")


def shrine(m):
    m.add(S.lathe([(0.47, 0.0), (0.48, 0.02), (0.47, 0.045), (0.44, 0.055)], 48), "marble")
    for r in (0.41, 0.24):
        m.add(S.tube([[np.sin(a) * r, 0.056, np.cos(a) * r] for a in np.linspace(0, 2 * np.pi, 48)], 0.014, 6), "glow")
    for i in range(8):
        a = i * np.pi / 4
        m.add(S.move(S.blade(0.14, 0.022, 0.008), [np.sin(a) * 0.25, 0.056, np.cos(a) * 0.25], S.frame([np.sin(a), 0, np.cos(a)], [0, 1, 0])), "glow")


def boulders(m, variant=0):
    rng = np.random.default_rng(60 + variant)
    for p, s in (((-0.08, 0.12, 0.0), 0.72), ((0.27, 0.06, 0.20), 0.42), ((0.18, 0.05, -0.26), 0.36)):
        mark = m.mark()
        rock(m, variant)
        for part in m.parts[mark:]:
            part["v"] = part["v"] @ S.euler(rng.uniform(-20, 20), rng.uniform(0, 360), 0).T
        m.shift(mark, p, s)


def rubble(m):
    """Fallen column drums."""
    for p, r, h, rot in (((-0.18, 0.0, -0.12), 0.20, 0.44, (3, 0, 5)), ((0.16, 0.17, 0.18), 0.17, 0.50, (0, 35, 90))):
        mark = m.mark()
        _shaft(m, r, r * 0.95, h, 0.0 if rot[2] < 45 else -h / 2, seed=int(r * 100), broken=rot[2] < 45, sides=64)
        for part in m.parts[mark:]:
            part["v"] = part["v"] @ S.euler(*rot).T
        m.shift(mark, p)
    m.add(S.move(S.box((0.34, 0.07, 0.34), 0.012), (0.24, 0.05, -0.24), S.euler(10, 25, 0)), "marble", flat=True)


def gate(m):
    """Gate to the underworld. Foes leave towards +Z."""
    for x in (-1, 1):
        m.add(S.move(S.box((0.78, 0.18, 0.78), 0.03), (x * 1.05, 0.09, 0)), "dark", flat=True)
        for k, h in enumerate(np.arange(0.18, 2.3, 0.30)):
            w = 0.62 - 0.012 * k
            m.add(S.move(S.box((w, 0.285, w), 0.035), (x * 1.05 + 0.01 * np.sin(k * 5), h + 0.145, 0.012 * np.cos(k * 3)), S.euler(0, 2.5 * np.sin(k * 7 + x))), "dark", flat=True)
        for k in range(3):
            v, f = S.tube([[x * (1.05 + 0.10 * np.sin(q * 5 + k)), 0.25 + 1.95 * q, 0.325 + 0.02 * np.sin(q * 9)] for q in np.linspace(0, 1, 24)], 0.012, 6)
            m.add((v + [0.13 * (k - 1), 0, 0], f), "portal")
        m.add(S.move(S.lathe([(0.10, 0), (0.07, 0.03), (0.06, 0.08), (0.20, 0.16), (0.25, 0.22), (0.23, 0.22), (0.18, 0.18)], 24), (x * 1.05, 2.88, 0)), "bronze")
        m.add(S.ball((x * 1.05, 3.08, 0), (0.19, 0.05, 0.19)), "portal")
        # Horns of the lintel
        path = [(x * a, y, 0.02) for a, y in ((0.9, 2.75), (1.35, 2.85), (1.72, 3.12), (1.86, 3.55), (1.80, 3.9))]
        t = np.linspace(0, 4, 20)
        path = np.stack([np.interp(t, range(5), np.array(path)[:, k]) for k in range(3)], 1)
        for _ in range(4):
            path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
        m.add(S.tube(path, np.linspace(0.16, 0.01, 20), 14), "bone")
    m.add(S.move(S.box((3.0, 0.34, 0.74), 0.05), (0, 2.50, 0)), "dark", flat=True)
    m.add(S.move(S.box((2.6, 0.16, 0.62), 0.03), (0, 2.76, 0)), "dark", flat=True)
    # Skull on the lintel
    c = np.array([0, 2.62, 0.42])
    parts = [S.ball(c + [0, 0.05, -0.02], (0.21, 0.20, 0.20), 18, 14), S.ball(c + [0, -0.12, 0.05], (0.13, 0.12, 0.12), 14, 10)]
    m.add(m.fuse(parts, 0.018, 4), "bone")
    for x in (-1, 1):
        m.add(S.ball(c + [x * 0.082, 0.01, 0.155], (0.055, 0.050, 0.04)), "portal")
        m.add(S.ball(c + [x * 0.02, -0.09, 0.165], (0.014, 0.03, 0.02)), "black")
    for i in range(7):
        m.add(S.move(S.box((0.026, 0.055, 0.03), 0.006), c + [(i - 3) * 0.032, -0.205, 0.135 - abs(i - 3) * 0.008]), "bone")
    for k in range(3):
        m.add(S.move(S.box((3.2 - 0.3 * k, 0.09, 1.6 - 0.35 * k), 0.02), (0, 0.045 + 0.085 * k, -0.05)), "dark", flat=True)


def pandora(m):
    """Pandora's box on a stepped altar, lid ajar."""
    for k in range(3):
        m.add(S.move(S.box((1.75 - 0.32 * k, 0.13, 1.55 - 0.32 * k), 0.02), (0, 0.065 + 0.125 * k, 0)), "marble", flat=True)
    y = 0.39
    m.add(S.move(S.box((0.80, 0.40, 0.52), 0.03), (0, y + 0.24, 0)), "lacquer", flat=True)
    for x in (-0.36, -0.12, 0.12, 0.36):
        m.add(S.move(S.box((0.05, 0.43, 0.56), 0.01), (x, y + 0.24, 0)), "gold", flat=True)
    for h in (0.05, 0.425):
        m.add(S.move(S.box((0.86, 0.05, 0.58), 0.012), (0, y + h, 0)), "gold", flat=True)
    m.add(S.move(S.box((0.74, 0.03, 0.46)), (0, y + 0.45, 0)), "hope", flat=True)
    for x in (-0.38, 0.38):
        for z in (-0.24, 0.24):
            m.add(S.move(S.ball((0, 0, 0), (0.05, 0.055, 0.05)), (x, y + 0.02, z)), "gold")
    # Lid: a barrel vault, opened backwards.
    a = np.linspace(0, np.pi, 17)
    rows = [np.stack([np.full(17, x), np.sin(a) * 0.19, np.cos(a) * 0.27], 1) for x in (-0.41, 0.41)]
    v, f = S.grid(np.array(rows))
    f += [list(range(17)), list(range(17, 34))[::-1], [0, 17, 33, 16]]
    rot, hinge = S.euler(-38), np.array([0, y + 0.45, -0.27])
    place = lambda s: S.move(S.move(s, (0, 0, 0.27)), hinge, rot)
    m.add(place((v, f)), "lacquer")
    for x in (-0.36, -0.12, 0.12, 0.36):
        path = [[x, np.sin(t) * 0.20, np.cos(t) * 0.28] for t in np.linspace(0, np.pi, 17)]
        m.add(place(S.tube(path, 0.026, 6)), "gold")
    m.add(place(S.tube([[-0.42, 0, 0.275], [0, 0, 0.275], [0.42, 0, 0.275]], 0.022, 8)), "gold")
    m.add(S.move(S.ball((0, 0, 0), (0.075, 0.075, 0.03)), (0, y + 0.30, 0.285)), "gold")
    m.add(S.ball((0, y + 0.30, 0.31), 0.03), "glow")
    for x in (-0.72, 0.72):
        for z in (-0.60, 0.60):
            m.add(S.move(S.lathe([(0.075, 0), (0.05, 0.05), (0.035, 0.30), (0.05, 0.34), (0.12, 0.42), (0.13, 0.45), (0.11, 0.44)], 20), (x, 0.10, z)), "bronze")
            m.add(S.ball((x, 0.545, z), (0.095, 0.03, 0.095)), "glow")


def _branch(parts, tips, p, d, r, length, level, rng):
    path = [p]
    for i in range(6):
        d = unit(d + rng.normal(size=3) * 0.22 + [0, 0.10, 0])
        path.append(path[-1] + d * length / 6)
    parts.append(S.tube(path, np.linspace(r, r * 0.55, 7), 8))
    if level == 0:
        tips.append(path[-1])
        tips.append(path[-3])
        return
    for i in range(3):
        side = unit(np.cross(d, rng.normal(size=3)))
        _branch(parts, tips, path[-1], unit(d * 0.7 + side * 0.8), r * 0.55, length * 0.68, level - 1, rng)


def _leaves(m, centers, role, count, size, spread, rng, narrow=0.36):
    v, f = [], []
    c = np.asarray(centers)
    mid = c.mean(0)
    for i in range(count):
        o = unit(rng.normal(size=3)) * spread * rng.uniform(0.35, 1) ** 0.5 * [1, 0.72, 1]
        p = c[rng.integers(len(c))] + o
        d = unit(rng.normal(size=3) + [0, 0.5, 0] + unit(o) * 0.8)
        n = unit(np.cross(d, rng.normal(size=3)))
        k = size * rng.uniform(0.7, 1.3)
        b = len(v)
        v += [p, p + d * k * 0.5 + n * k * narrow, p + d * k, p + d * k * 0.5 - n * k * narrow]
        f.append([b, b + 1, b + 2, b + 3])
    m.add((np.array(v), f), role, puff=(c, spread, mid))


def olive(m, variant=0):
    rng = np.random.default_rng(5 + variant)
    parts, tips = [], []
    for k in range(3):
        a = k * 2.1
        path = [[np.sin(a + t * 2.4) * 0.05 * (1.2 - 0.4 * t), t * 0.42, np.cos(a + t * 2.4) * 0.05 * (1.2 - 0.4 * t)] for t in np.linspace(0, 1, 12)]
        parts.append(S.tube(path, np.linspace(0.075, 0.05, 12), 10))
        foot = [[np.sin(a) * 0.03, 0.08, np.cos(a) * 0.03], [np.sin(a) * 0.12, 0.03, np.cos(a) * 0.12], [np.sin(a) * 0.2, -0.02, np.cos(a) * 0.2]]
        parts.append(S.tube(foot, [0.05, 0.035, 0.01], 8))
        _branch(parts, tips, np.array([np.sin(a + 2.4) * 0.03, 0.40, np.cos(a + 2.4) * 0.03]), unit([np.sin(a + 2.4) * 0.8, 0.8, np.cos(a + 2.4) * 0.8]), 0.045, 0.30, 1, rng)
    m.add(m.fuse(parts, 0.012, 2), "wood")
    _leaves(m, tips, "leaf", 2000, 0.095, 0.21, rng)


def cypress(m):
    rng = np.random.default_rng(9)
    m.add(S.tube([[0, 0, 0], [0.01, 0.3, 0], [0, 1.5, 0]], [0.05, 0.04, 0.01], 8), "wood")
    centers = [[0.03 * np.sin(t * 40), 0.22 + 1.75 * t, 0.03 * np.cos(t * 40)] for t in np.linspace(0, 1, 40)]
    v, f = [], []
    for i in range(1500):
        t = rng.uniform(0, 1)
        r = 0.21 * np.sin(np.pi * min(1, t * 0.86 + 0.14)) ** 0.75 * rng.uniform(0.75, 1.05)
        a = rng.uniform(0, 2 * np.pi)
        p = np.array([np.sin(a) * r, 0.14 + 1.85 * t, np.cos(a) * r])
        d = unit([np.sin(a) * 0.35, 1, np.cos(a) * 0.35] + rng.normal(size=3) * 0.12)
        n = unit(np.cross(d, [np.sin(a), 0, np.cos(a)]))
        k = rng.uniform(0.12, 0.20)
        b = len(v)
        v += [p, p + d * k * 0.45 + n * k * 0.24, p + d * k, p + d * k * 0.45 - n * k * 0.24]
        f.append([b, b + 1, b + 2, b + 3])
    m.add((np.array(v), f), "cypress", puff=(np.array([[0, y, 0] for y in np.linspace(0.2, 1.9, 9)]), 0.2, None))


def rock(m, variant=0):
    rng = np.random.default_rng(40 + variant)
    v, f = m.sphere(4)
    for _ in range(26):
        n = unit(rng.normal(size=3))
        d = rng.uniform(0.62, 0.92)
        over = np.maximum(v @ n - d, 0)
        v = v - over[:, None] * n * 0.94
    v = v * [1.0, 0.85, 0.9]
    v += unit_rows(v) * (S.noise3(v * 2.2, variant)[:, None] * 0.06 + S.noise3(v * 9, variant + 9)[:, None] * 0.012)
    # Horizontal strata, as in sea cliffs.
    v[:, [0, 2]] *= 1 + 0.035 * np.sin(v[:, 1:2] * 17 + S.noise3(v * 1.5, 3)[:, None] * 3)
    m.add((v * 0.5, f), "rock")


def unit_rows(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)


def tile(m, variant=0):
    rng = np.random.default_rng(70 + variant)
    n = 26
    a = np.linspace(-0.49, 0.49, n)
    x, z = np.meshgrid(a, a, indexing="ij")
    edge = np.minimum(0.49 - np.abs(x), 0.49 - np.abs(z))
    wear = S.noise3(np.stack([x.ravel() * 5, np.zeros(n * n), z.ravel() * 5], 1), variant).reshape(n, n)
    y = -0.022 * np.clip(1 - edge / (0.030 + 0.03 * np.maximum(wear, 0)), 0, 1) ** 1.5 + 0.004 * wear
    if variant % 3 == 1:
        # A crack across the slab
        d = np.abs(x * 0.6 + z + 0.12 * np.sin(x * 9 + variant) - 0.05)
        y -= 0.02 * np.clip(1 - d / 0.022, 0, 1)
    if variant % 3 == 2:
        corner = np.clip((x + z - 0.66 + 0.14 * wear) / 0.05, 0, 1)
        y -= 0.05 * corner
    pts = np.stack([x, y, z], 2)
    v, f = S.grid(pts)
    b = len(v)
    rim = [i * n for i in range(n)] + [(n - 1) * n + j for j in range(1, n)] + [i * n + n - 1 for i in range(n - 2, -1, -1)] + [j for j in range(n - 2, 0, -1)]
    low = v[rim] - [0, 0.12, 0]
    v = np.concatenate([v, low])
    k = len(rim)
    f += [[rim[i], rim[(i + 1) % k], b + (i + 1) % k, b + i] for i in range(k)]
    m.add((v, f), "tile")


def grass(m):
    rng = np.random.default_rng(12)
    v, f = [], []
    for i in range(46):
        a, r = rng.uniform(0, 2 * np.pi), 0.13 * np.sqrt(rng.uniform())
        p = np.array([np.sin(a) * r, 0, np.cos(a) * r])
        lean = np.array([np.sin(a), 0, np.cos(a)]) * rng.uniform(0.02, 0.08) + rng.normal(size=3) * [0.02, 0, 0.02]
        h = rng.uniform(0.08, 0.19)
        s = unit(np.cross([0, 1, 0], lean + 1e-3)) * 0.009
        b = len(v)
        v += [p - s, p + s, p + lean * 0.4 + [0, h * 0.6, 0] + s * 0.7, p + lean * 0.4 + [0, h * 0.6, 0] - s * 0.7, p + lean + [0, h, 0]]
        f += [[b, b + 1, b + 2, b + 3], [b + 3, b + 2, b + 4]]
    m.add((np.array(v), f), "grass")


def ruin(m):
    """Half-fallen temple front for the background."""
    for k in range(3):
        m.add(S.move(S.box((6.4 - 0.5 * k, 0.22, 3.4 - 0.5 * k), 0.03), (0, 0.11 + 0.21 * k, 0)), "marble", flat=True)
    y = 0.64
    for i in range(5):
        x = -2.2 + 1.1 * i
        for z in (-0.95, 0.95):
            high = 2.3 if (i < 3 or z < 0 and i < 4) else [1.0, 0.6, 1.5][(i + (z > 0)) % 3]
            mark = m.mark()
            _shaft(m, 0.24, 0.195, high, 0.08, seed=i, broken=high < 2)
            m.add(S.move(S.box((0.58, 0.09, 0.58), 0.015), (0, 0.045, 0)), "marble", flat=True)
            if high > 2:
                m.add(S.lathe([(0.20, 2.37), (0.215, 2.40), (0.29, 2.48), (0.30, 2.50)], 40), "marble")
                m.add(S.move(S.box((0.64, 0.10, 0.64), 0.015), (0, 2.55, 0)), "marble", flat=True)
            m.shift(mark, [x, y, z])
    m.add(S.move(S.box((2.95, 0.34, 0.60), 0.03), (-1.12, y + 2.77, 0.95)), "marble", flat=True)
    m.add(S.move(S.box((3.95, 0.34, 0.60), 0.03), (-0.60, y + 2.77, -0.95)), "marble", flat=True)
    m.add(S.move(S.box((0.60, 0.34, 2.4), 0.03), (-2.3, y + 2.77, 0)), "marble", flat=True)
    tri = np.array([(-2.75, 0), (0.35, 0), (0.30, 0.80), (0.0, 0.92)])
    v, f = S.extrude(tri, 0.42)
    m.add(S.move((v, f), (0, y + 2.95, 0.95)), "marble", flat=True)


def lavaball(m):
    v, f = m.sphere(4)
    v = v * (1 + 0.16 * S.noise3(v * 3, 2)[:, None])
    m.add((v * 0.2, f), "lava")
