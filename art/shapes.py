"""Small geometry kit: every function returns (vertices, faces)."""
import numpy as np

from human import axis_angle, between, unit


def grid(points, loop_u=False, loop_v=False):
    """points: [rows, columns, 3]."""
    r, c, _ = points.shape
    faces = []
    for i in range(r if loop_v else r - 1):
        for j in range(c if loop_u else c - 1):
            a, b = i * c + j, i * c + (j + 1) % c
            k = (i + 1) % r * c
            faces.append([a, b, k + (j + 1) % c, k + j])
    return points.reshape(-1, 3), faces


def lathe(profile, sides=32, shape=None, caps=True):
    """profile: list of (radius, y). shape(theta, row) scales the radius."""
    t = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    rows = []
    for i, (r, y) in enumerate(profile):
        k = r * (shape(t, i) if shape else 1.0)
        rows.append(np.stack([np.sin(t) * k, np.full(sides, y), np.cos(t) * k], 1))
    v, f = grid(np.array(rows), loop_u=True)
    if caps:
        f = f + [list(range(sides))[::-1], [len(v) - sides + i for i in range(sides)]]
    return v, f


def tube(path, radius, sides=10, caps=True):
    path = np.asarray(path, float)
    radius = np.broadcast_to(radius, len(path))
    tangents = np.gradient(path, axis=0)
    normal = np.cross(tangents[0], [0.31, 0.2, 0.93])
    rows = []
    t = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    for p, d, r in zip(path, tangents, radius):
        d = unit(d)
        normal = unit(normal - d * (normal @ d))
        other = np.cross(d, normal)
        rows.append(p + r * (np.cos(t)[:, None] * normal + np.sin(t)[:, None] * other))
    v, f = grid(np.array(rows), loop_u=True)
    if caps:
        f = f + [list(range(sides))[::-1], [len(v) - sides + i for i in range(sides)]]
    return v, f


def rod(a, b, radius, sides=10):
    a, b = np.asarray(a, float), np.asarray(b, float)
    return tube([a, a + (b - a) * 0.5, b], radius, sides)


def ball(center, radius, sides=12, rings=8):
    y = np.linspace(-np.pi / 2 + 0.05, np.pi / 2 - 0.05, rings)
    v, f = lathe([(np.cos(a), np.sin(a)) for a in y], sides)
    return v * np.asarray(radius) + np.asarray(center), f


def box(size, bevel=0.0):
    x, y, z = (s / 2 for s in size)
    b = min(bevel, x * 0.9, y * 0.9, z * 0.9)
    if b <= 0:
        v = np.array([[i, j, k] for i in (-x, x) for j in (-y, y) for k in (-z, z)])
        return v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
    ring = lambda ix, iz: [(-ix, -iz), (ix, -iz), (ix, iz), (-ix, iz)]
    rows = []
    for inset, h in ((b, -y), (0, -y + b), (0, y - b), (b, y)):
        c = b
        pts = []
        for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            cx, cz = sx * (x - inset), sz * (z - inset)
            along_x = (cx - sx * c, h, cz)
            along_z = (cx, h, cz - sz * c)
            pts += [along_z, along_x] if sx * sz > 0 else [along_x, along_z]
        rows.append(pts)
    rows = np.array(rows, float)
    # Order corners counter-clockwise by angle.
    for i in range(4):
        a = np.arctan2(rows[i, :, 2], rows[i, :, 0])
        rows[i] = rows[i][np.argsort(-a)]
    v, f = grid(rows, loop_u=True)
    return v, f + [list(range(8))[::-1], list(range(24, 32))]


def move(shape, pos=(0, 0, 0), rot=None, scale=1.0):
    v, f = shape
    v = v * np.asarray(scale)
    if rot is not None:
        v = v @ np.asarray(rot).T
    return v + np.asarray(pos), f


def euler(x=0, y=0, z=0):
    r = np.radians
    return axis_angle([0, 1, 0], r(y)) @ axis_angle([1, 0, 0], r(x)) @ axis_angle([0, 0, 1], r(z))


def along(direction, up=(0, 1, 0)):
    """Rotation that brings +Y onto the direction."""
    return between(up, direction)


def frame(y_dir, z_hint):
    """Rotation with +Y along y_dir and +Z as close as possible to z_hint."""
    y = unit(y_dir)
    x = unit(np.cross(y, z_hint))
    return np.stack([x, y, np.cross(x, y)], 1)


def extrude(outline, depth):
    """A flat outline (x, y) with thickness; faces are fans, so keep it star-shaped or split it."""
    o = np.asarray(outline, float)
    n = len(o)
    v = np.concatenate([np.c_[o, np.full(n, -depth / 2)], np.c_[o, np.full(n, depth / 2)]])
    f = [list(range(n))[::-1], list(range(n, 2 * n))]
    return v, f + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]


def blade(length, width, thick, tip=0.35):
    """Leaf-shaped blade along +Y, sharp at the edges."""
    n = 12
    rows = []
    for i in range(n):
        t = i / (n - 1)
        w = width * np.interp(t, [0, 0.12, tip, 1], [0.25, 0.7, 1.0, 0.02])
        d = thick * np.interp(t, [0, 0.8, 1], [1, 0.7, 0.05])
        rows.append([[w, t * length, 0], [0, t * length, d], [-w, t * length, 0], [0, t * length, -d]])
    v, f = grid(np.array(rows, float), loop_u=True)
    return v, f + [[3, 2, 1, 0], [len(v) - 4 + i for i in range(4)]]


def noise3(p, seed=0, octaves=4):
    """Cheap smooth pseudo-noise from rotated sine waves, in about -1..1."""
    rng = np.random.default_rng(seed)
    out, amp, total = np.zeros(len(p)), 1.0, 0.0
    for o in range(octaves):
        for _ in range(3):
            k = unit(rng.normal(size=3)) * (2.1 ** o) * rng.uniform(2, 3)
            m = unit(rng.normal(size=3)) * (2.1 ** o) * rng.uniform(1.5, 2.5)
            out += amp * np.sin(p @ k + rng.uniform(0, 6) + 1.3 * np.sin(p @ m)) / 3
        total += amp
        amp *= 0.5
    return out / total
