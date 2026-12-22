"""Gods and foes. A figure faces +Z, its left hand is at +X."""
import numpy as np

import shapes as S
from human import Figure, axis_angle, between, unit


def smooth(x, a, b):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def skirt(m, fig, role, top=0.60, hem=0.30, flare=1.35, pleats=22, depth=0.010, gap=0.012, wind=0.0):
    rows, cols = 18, pleats * 6
    theta = np.linspace(0, 2 * np.pi, cols, endpoint=False)
    body = fig.rest[fig.base.groups["body"]]
    trunk = fig.weight("pelvis", "spine_01", "spine_02", "thigh_l", "thigh_r", "calf_l", "calf_r")[fig.base.groups["body"]] > 0.6
    pts, ts = [], []
    hips = None
    for i in range(rows):
        t = i / (rows - 1)
        y = top + (hem - top) * t
        near = body[trunk & (np.abs(body[:, 1] - y) < 0.012)]
        rx, rz = np.abs(near[:, 0]).max(), (near[:, 2].max() - near[:, 2].min()) / 2
        cz = (near[:, 2].max() + near[:, 2].min()) / 2
        if hips is not None:
            rx, rz = max(rx, hips[0]), max(rz, hips[1])
            cz = hips[2] * 0.7 + cz * 0.3
        if y < 0.53 and hips is None:
            hips = (rx, rz, cz)
        grow = 1 + (flare - 1) * t ** 1.3
        fold = depth * (0.25 + 1.6 * t) * (np.abs(np.sin(theta * pleats / 2)) * 2 - 1 + 0.35 * np.sin(theta * 5 + 1.3))
        r = np.stack([np.sin(theta) * (rx * grow + gap + fold), np.full(cols, y) - 0.012 * t * np.sin(theta * 3 + 0.5), np.cos(theta) * (rz * grow + gap + fold) + cz], 1)
        pts.append(r)
        ts.append(np.full(cols, t))
    pts = np.array(pts)
    v, f = S.grid(pts, loop_u=True)
    t = np.concatenate(ts)
    leg = smooth(t, 0.12, 0.9) * 0.85
    left = smooth(v[:, 0], -0.10, 0.10)
    v = fig.blend(v, {"pelvis": 1 - leg, "thigh_l": leg * left, "thigh_r": leg * (1 - left)})
    v[:, 0] += wind * t ** 2
    m.add((v, f), role)
    # Belt
    ring = pts[0].copy()
    c = ring.mean(0)
    band = np.array([(ring - c) * k + c + [0, dy, 0] for k, dy in ((1.02, -0.018), (1.10, -0.012), (1.10, 0.012), (1.0, 0.018))])
    bv, bf = S.grid(band, loop_u=True)
    m.add((fig.blend(bv, {"spine_01": 0.5, "pelvis": 0.5}), bf), "gold")


def shell(m, fig, role, low, high, offset, reach=0.125, relax=0, fig_normals=None):
    """A garment or cuirass that follows the body."""
    r = fig.rest
    trunk = fig.weight("pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r")
    keep = (r[:, 1] > low) & (r[:, 1] < high) & (np.abs(r[:, 0]) < reach) & (trunk > 0.25)
    faces = fig.faces(keep)
    v = fig.verts.copy()
    if relax:
        links = np.array([[q[i], q[(i + 1) % len(q)]] for q in faces for i in range(len(q))])
        for _ in range(relax):
            total, count = np.zeros_like(v), np.zeros(len(v))
            for a, b in ((0, 1), (1, 0)):
                np.add.at(total, links[:, a], v[links[:, b]])
                np.add.at(count, links[:, a], 1)
            used = count > 0
            v[used] = v[used] * 0.4 + 0.6 * total[used] / count[used, None]
    v = v + fig.normals(v) * offset
    m.add((v, faces), role, thick=0.006)


def body(m, fig, role, without=()):
    keep = np.ones(len(fig.verts), bool)
    if without:
        keep = fig.weight(*without) < 0.5
    m.add((fig.verts, fig.faces(keep)), role)


def cape(m, fig, role, length=0.62, width=0.15, blow=(0.0, 0.0, -0.16), folds=7, role_hem="gold"):
    l, r = fig.pos["upperarm_l"], fig.pos["upperarm_r"]
    top = (l + r) / 2 + [0, 0.028, 0]
    side = unit(l - r)
    back = unit(np.cross(side, [0, 1, 0]))
    if back[2] > 0:
        back = -back
    rows, cols = 26, 60
    pts = np.zeros((rows, cols, 3))
    for i in range(rows):
        s = i / (rows - 1)
        for j in range(cols):
            u = j / (cols - 1) * 2 - 1
            fold = np.cos(u * folds * np.pi) * 0.017 * (0.3 + s) + np.sin(u * 5 + s * 4) * 0.02 * s
            around = np.array(side) * u * width * (0.8 + 0.55 * s)
            wrap = back * (0.075 - 0.075 * abs(u) ** 2.5 * (1 - s) + fold + 0.03 * s)
            pts[i, j] = top + around + wrap + np.array([0, -length * s + 0.04 * (1 - abs(u)) * (1 - s) * -1, 0]) + np.array(blow) * s ** 1.6
    m.add(S.grid(pts), role, thick=0.006)
    m.add(S.tube(pts[-1] , 0.006, 6), role_hem)
    for p in (l, r):
        m.add(S.ball(p + [0, 0.03, 0.022], 0.018), "gold")


def sash(m, fig, role):
    """Cloth from the left shoulder over the chest to the right hip and up the back."""
    rest = fig.rest[fig.base.groups["body"]]
    normals = fig.normals(fig.rest)[fig.base.groups["body"]]
    way = [(-0.085, 0.60, 1), (-0.045, 0.655, 1), (0.0, 0.70, 1), (0.045, 0.75, 1), (0.08, 0.80, 1), (0.085, 0.80, -1), (0.05, 0.75, -1), (0.0, 0.69, -1), (-0.05, 0.64, -1), (-0.085, 0.60, -1)]
    for k in range(5):
        path = []
        for x, y, side in way:
            d = np.abs(rest[:, 0] - x) + np.abs(rest[:, 1] - (y + (k - 2) * 0.016)) + 9 * ((normals[:, 2] * side) < 0.1)
            i = d.argmin()
            path.append(rest[i] + normals[i] * 0.008)
        path = np.array(path)
        t = np.linspace(0, len(path) - 1, 50)
        path = np.stack([np.interp(t, range(len(path)), path[:, a]) for a in range(3)], 1)
        for _ in range(4):
            path[1:-1] = (path[:-2] + path[1:-1] * 2 + path[2:]) / 4
        v, f = S.tube(path, 0.0125, 8)
        m.add((fig.blend(v, {"spine_03": smooth(v[:, 1], 0.62, 0.72) + 0.01, "spine_01": 1 - smooth(v[:, 1], 0.62, 0.72) + 0.01}), f), role)


def head_point(fig, p):
    return (np.asarray(p, float) - fig.head_pos["head"]) @ fig.rot["head"].T + fig.pos["head"]


def curls(m, fig, role="hair", beard=0, long=False, seed=1):
    """Archaic curls: many small balls fused into one sculpted mass."""
    rng = np.random.default_rng(seed)
    head = fig.rest[fig.base.groups["body"]]
    normals = fig.normals(fig.rest)[fig.base.groups["body"]]
    on_head = fig.weight("head")[fig.base.groups["body"]] > 0.9
    pts, nrm = head[on_head], normals[on_head]
    top, front = pts[:, 1].max(), pts[:, 2].max()
    back = pts[:, 2].min()
    height = 0.125
    rel_y = (pts[:, 1] - (top - height)) / height  # 0 chin, 1 crown
    rel_z = (pts[:, 2] - back) / (front - back)
    scalp = (rel_y > 0.80 - 0.0 * rel_z) & (rel_z < 0.86) | (rel_z < 0.52) & (rel_y > 0.22) & ~((np.abs(pts[:, 0]) > 0.034) & (rel_z > 0.40) & (rel_y < 0.62))
    parts = []

    def put(p, r):
        parts.append(S.ball(head_point(fig, p), r, 8, 6))

    pick = rng.choice(np.flatnonzero(scalp), 230)
    for i in pick:
        put(pts[i] + nrm[i] * rng.uniform(0.001, 0.006), rng.uniform(0.0095, 0.0135))
    if long:
        for i in range(90):
            a = rng.uniform(-1, 1)
            s = rng.uniform(0, 1)
            put([a * 0.045 * (1 - 0.3 * s), top - 0.075 - s * 0.10, back + 0.012 - 0.012 * np.cos(a * 2) - 0.012 * s], rng.uniform(0.010, 0.014))
    if beard:
        chin = (rel_y < 0.30) & (rel_z > 0.42) & (nrm[:, 1] < 0.6)
        lip = (np.abs(pts[:, 0]) < 0.022) & (rel_y > 0.255) & (rel_y < 0.32) & (rel_z > 0.8)
        for i in rng.choice(np.flatnonzero(chin & ~((np.abs(pts[:, 0]) < 0.014) & (rel_y > 0.19))), 130):
            down = beard * rng.uniform(0, 1) * smooth(rel_z[i], 0.5, 0.95)
            put(pts[i] * [1 - 0.35 * down / 0.12, 1, 1] + nrm[i] * 0.004 + [0, -down, 0.006 - down * 0.10], rng.uniform(0.008, 0.012) * (1 - 2.2 * down))
        for i in rng.choice(np.flatnonzero(lip), 24):
            put(pts[i] + nrm[i] * 0.002, 0.006)
    m.add(m.fuse(parts, 0.0042, 3), role)


def eyes(m, fig, role="eye", size=0.0075, out=0.0):
    for side in "lr":
        p = fig.rest[fig.base.joints[f"joint-{side}-eye"]].mean(0) + [0, 0, 0.006 + out]
        m.add(S.ball(head_point(fig, p), size, 10, 8), role)


def helmet(m, fig, role="bronze", crest="crest", lifted=False, across=False):
    """Corinthian helmet with a horsehair crest."""
    c = fig.rest[fig.base.joints["joint-head-2"]].mean(0)
    eye = (fig.rest[fig.base.joints["joint-l-eye"]].mean(0) + fig.rest[fig.base.joints["joint-r-eye"]].mean(0)) / 2
    head = fig.rest[fig.base.groups["body"]][fig.weight("head")[fig.base.groups["body"]] > 0.95]
    top = head[:, 1].max()
    cz = (head[:, 2].max() + head[:, 2].min()) / 2 - 0.004
    rows, cols = 46, 96
    theta = np.linspace(-np.pi, np.pi, cols, endpoint=False)
    pts = np.zeros((rows, cols, 3))
    chin = eye[1] - 0.082
    crown = top + 0.016
    mid = eye[1] + 0.012
    for i in range(rows):
        t = i / (rows - 1)
        y = crown + (chin - crown) * t
        k = np.sqrt(max(0.0, 1 - ((y - mid) / (crown - mid)) ** 2)) if y > mid else 1.0
        jaw = smooth(y, mid - 0.02, chin)
        jaw = smooth((mid - y), 0.02, mid - chin)
        rx = 0.056 * k * (1 - 0.10 * jaw)
        front = 0.071 * k * (1 + 0.10 * jaw)
        rear = 0.070 * k * (1 + 0.16 * jaw)
        rz = np.where(np.cos(theta) > 0, front, rear)
        pts[i] = np.stack([np.sin(theta) * rx, np.full(cols, y), np.cos(theta) * rz + cz], 1)
        ridge = np.exp(-(theta / 0.12) ** 2) * 0.006
        pts[i, :, 2] += ridge
    v, f = S.grid(pts, loop_u=True)
    keep = []
    for q in f:
        a = abs(np.mean([theta[j % cols] for j in q])) if max(q) % cols != 0 else np.pi
        p = v[q].mean(0)
        dy = p[1] - eye[1]
        socket = ((a - 0.47) / 0.30) ** 2 + ((dy + 0.001 - 0.018 * (a - 0.4)) / 0.0125) ** 2 < 1 and p[2] > cz
        slit = a < 0.17 and dy < -0.034 and p[2] > cz
        neck = a > 1.9 and dy < -0.066
        if not (socket or slit or neck):
            keep.append(q)
    lift = np.array([0, 0.03, -0.012]) if lifted else np.zeros(3)
    tilt = axis_angle([1, 0, 0], np.radians(-28 if lifted else 0))
    place = lambda p: head_point(fig, (np.asarray(p) - c) @ tilt.T + c + lift)
    m.add((place(v), keep), role, thick=0.005)
    # Crest: a stem and a comb of hair, front to back or side to side.
    n = 40
    rows_c = []
    for i in range(n):
        a = np.radians(-38 + 205 * i / (n - 1))
        base = np.array([0, np.cos(a) * 0.082 + mid - 0.005, -np.sin(a) * 0.085 + cz])
        if a > np.pi / 2:
            base = np.array([0, mid - 0.005 - (a - np.pi / 2) * 0.10, -0.085 + cz - (a - np.pi / 2) * 0.012])
        out = unit([0, np.cos(a), -np.sin(a)])
        h = 0.062 * np.sin(np.pi * np.clip(i / (n - 1) * 0.86 + 0.14, 0, 1)) ** 0.5 * (1 + 0.10 * (i % 2)) + 0.004
        rows_c.append([base + [w, 0, 0] + out * hh for w, hh in ((-0.008, 0.0), (-0.012, h * 0.6), (-0.004, h), (0.004, h), (0.012, h * 0.6), (0.008, 0.0))])
    cv, cf = S.grid(np.array(rows_c), loop_v=False, loop_u=True)
    if across:
        cv = (cv - [0, 0, cz]) @ axis_angle([0, 1, 0], np.pi / 2).T + [0, 0, cz]
    m.add((place(cv), cf), crest, flat=True)


def shield(m, center, facing, radius=0.19, role="bronze", emblem="gold", sign="star"):
    rot = between([0, 1, 0], facing)
    prof = [(0.001, 0.055), (0.25, 0.052), (0.5, 0.042), (0.72, 0.026), (0.82, 0.012), (0.83, 0.020), (0.98, 0.016), (1.0, 0.004), (0.97, -0.006), (0.8, 0.0), (0.5, 0.025), (0.001, 0.035)]
    v, f = S.lathe([(r * radius, y * radius / 0.19) for r, y in prof], 48, caps=False)
    m.add(S.move((v, f), center, rot), role)
    dome = lambda r: np.interp(r, [0, 0.25, 0.5, 0.72, 0.82], [0.055, 0.052, 0.042, 0.026, 0.012]) * radius / 0.19 + 0.002
    if sign == "star":
        for i in range(8):
            a = i * np.pi / 4
            pts = []
            for r, da in ((0.12, -0.5), (0.70, 0.0), (0.12, 0.5), (0.05, 0.0)):
                pts.append([np.sin(a + da * 0.7) * r * radius, dome(r) + 0.004, np.cos(a + da * 0.7) * r * radius])
            m.add(S.move((np.array(pts), [[0, 1, 2, 3]]), center, rot), emblem, thick=0.006)
    else:
        # Gorgon: face disc, eyes and a wreath of snakes.
        m.add(S.move(S.ball([0, dome(0) , 0], [radius * 0.30, 0.03, radius * 0.30]), center, rot), emblem)
        for x in (-1, 1):
            m.add(S.move(S.ball([x * radius * 0.11, dome(0) + 0.026, -radius * 0.05], radius * 0.05), center, rot), "eye")
        for i in range(11):
            a = i * 2 * np.pi / 11
            path = [[np.sin(a + 0.35 * np.sin(k * 1.3)) * r * radius, dome(r) + 0.006, np.cos(a + 0.35 * np.sin(k * 1.3)) * r * radius] for k, r in enumerate(np.linspace(0.28, 0.70, 7))]
            m.add(S.move(S.tube(path, np.linspace(0.011, 0.005, 7), 6), center, rot), emblem)


def spear(m, hand, direction, length=1.25, back=0.45, role="bronze"):
    d = unit(direction)
    a, b = hand - d * length * back, hand + d * length * (1 - back)
    m.add(S.rod(a, b, 0.0085), "wood")
    m.add(S.move(S.blade(0.14, 0.026, 0.008), b, S.frame(d, [0, 0, 1])), role, flat=True)
    m.add(S.move(S.lathe([(0.013, -0.02), (0.012, 0.03), (0.003, 0.05)], 10), b, S.along(d)), role)


def bolt(m, hand, direction, length=0.62):
    """The thunderbolt: jagged, pointed at both ends."""
    d = unit(direction)
    outline = np.array([(0.0, 0.5), (0.055, 0.16), (0.018, 0.17), (0.085, -0.10), (0.035, -0.08), (0.02, -0.5), (-0.035, -0.02), (0.005, -0.04), (-0.055, 0.20), (-0.018, 0.18)]) * [length * 1.1, length]
    rot = S.frame(d, [1, 0.2, 0])
    left = outline[[0, 1, 2, 7, 8, 9]]
    v, f = S.extrude(outline, 0.022)
    m.add(S.move((v, f), hand, rot), "glow", flat=True)


def wing(m, root, side, span=0.55, lift=35.0, sweep=25.0, role="wing"):
    """Three rows of feathers fanned out from the shoulder blade."""
    out = np.array([side, 0, 0.0])
    bone = lambda t: root + span * np.array([side * (0.62 * t - 0.12 * t * t), 0.55 * np.sin(t * 2.0) , -0.25 * t])
    m.add(S.tube([bone(t) for t in np.linspace(0, 1, 14)], np.linspace(0.026, 0.008, 14), 8), role)
    for row, (count, length, drop) in enumerate(((17, 0.62, 0.0), (15, 0.42, 0.010), (13, 0.25, 0.018))):
        for i in range(count):
            t = 0.05 + 0.95 * i / (count - 1)
            ang = np.radians(np.interp(t, [0, 1], [-80, -4 - row * 6]))
            d = np.array([side * np.cos(ang), np.sin(ang), -0.30])
            size = span * length * np.interp(t, [0, 0.75, 1], [0.62, 1.05, 0.95])
            feather = S.blade(size, 0.034 * (1 - 0.15 * row), 0.005, tip=0.7)
            m.add(S.move(feather, bone(t) + [0, 0, drop], S.frame(d, [0, 0.1, 1])), role)


def _stand(m, before, fig, scale=1.0, lift=0.0):
    m.shift(before, [0, lift - fig.ground() * np.broadcast_to(scale, 3)[1], 0], scale)


def zeus(m, scale=1.0, lift=0.0):
    at = m.mark()
    fig = Figure(muscle=1.0, extra=[("torso/torso-vshape-incr", 0.7), ("torso/torso-muscle-pectoral-incr", 0.6), ("stomach/stomach-tone-incr", 1.0)], aims={
        "upperarm_r": [-0.80, 0.42, -0.35], "lowerarm_r": [-0.10, 1.0, 0.05], "hand_r": [0.1, 0.9, 0.3],
        "upperarm_l": [0.62, 0.05, 0.75], "lowerarm_l": [0.25, 0.12, 1.0], "hand_l": [0.1, 0.05, 1.0],
        "thigh_l": [0.18, -1.0, 0.42], "calf_l": [0.05, -1.0, -0.12], "foot_l": [0.15, -0.5, 0.85],
        "thigh_r": [-0.20, -1.0, -0.22], "calf_r": [-0.10, -1.0, -0.30], "foot_r": [-0.35, -0.55, 0.75],
    }, turns={"spine_01": [([0, 1, 0], -14)], "spine_02": [([0, 1, 0], -12), ([1, 0, 0], -4)], "neck_01": [([0, 1, 0], 22)]}, fists="r")
    body(m, fig, "skin")
    skirt(m, fig, "cloth", hem=0.27, pleats=18, flare=1.45)
    sash(m, fig, "cloth")
    cape(m, fig, "cloth2", length=0.58, blow=(-0.10, 0.04, -0.26))
    curls(m, fig, beard=0.055, seed=3)
    eyes(m, fig)
    bolt(m, fig.grip("r"), [0.12, 0.35, 1.0], 0.75)
    _stand(m, at, fig, scale, lift)


def poseidon(m, scale=1.0, lift=0.0):
    at = m.mark()
    fig = Figure(muscle=0.95, extra=[("torso/torso-vshape-incr", 0.6), ("torso/torso-muscle-pectoral-incr", 0.4), ("stomach/stomach-tone-incr", 1.0)], aims={
        "upperarm_r": [-0.75, 0.10, 0.35], "lowerarm_r": [-0.12, 0.9, 0.45], "hand_r": [0.0, 0.95, 0.4],
        "upperarm_l": [0.75, -0.35, 0.45], "lowerarm_l": [0.35, 0.28, 0.9], "hand_l": [0.2, 0.45, 0.9],
        "thigh_l": [0.16, -1.0, 0.30], "calf_l": [0.03, -1.0, -0.10], "foot_l": [0.2, -0.5, 0.85],
        "thigh_r": [-0.16, -1.0, -0.10], "calf_r": [-0.05, -1.0, -0.18], "foot_r": [-0.3, -0.5, 0.8],
    }, turns={"spine_02": [([0, 1, 0], -10)], "neck_01": [([0, 1, 0], 8)]}, fists="r")
    body(m, fig, "skin")
    skirt(m, fig, "cloth", hem=0.24, pleats=18, flare=1.4)
    cape(m, fig, "cloth2", length=0.60, blow=(0.12, 0.02, -0.16))
    curls(m, fig, beard=0.075, long=True, seed=8)
    eyes(m, fig)
    hand, d = fig.grip("r"), unit([0.02, 1.0, 0.06])
    m.add(S.rod(hand - d * 0.62, hand + d * 0.42, 0.010), "gold")
    tip = hand + d * 0.42
    m.add(S.rod(tip - [0.095, 0, 0], tip + [0.095, 0, 0], 0.011), "gold")
    for x in (-0.095, 0.0, 0.095):
        m.add(S.rod(tip + [x, 0, 0], tip + d * 0.10 + [x, 0, 0], 0.008), "gold")
        m.add(S.move(S.blade(0.14, 0.024, 0.009), tip + d * 0.08 + [x, 0, 0], S.frame(d, [0, 0, 1])), "glow", flat=True)
    _stand(m, at, fig, scale, lift)


def artemis(m, scale=1.0, lift=0.0):
    at = m.mark()
    fig = Figure(female=True, muscle=0.55, aims={
        "clavicle_l": [0.9, 0.1, 0.1],
        "upperarm_l": [0.55, 0.05, 1.0], "lowerarm_l": [0.25, 0.08, 1.0], "hand_l": [0.1, 0.05, 1.0],
        "upperarm_r": [-0.85, 0.12, -0.35], "lowerarm_r": [0.75, 0.12, 0.62], "hand_r": [0.7, 0.05, 0.6],
        "thigh_l": [0.12, -1.0, 0.40], "calf_l": [0.02, -1.0, -0.05], "foot_l": [0.1, -0.5, 0.85],
        "thigh_r": [-0.14, -1.0, -0.25], "calf_r": [-0.05, -1.0, -0.28], "foot_r": [-0.3, -0.5, 0.8],
    }, turns={"spine_01": [([0, 1, 0], -18)], "spine_02": [([0, 1, 0], -18)], "neck_01": [([0, 1, 0], 34)]}, fists="lr", curl=0.85)
    body(m, fig, "skin")
    shell(m, fig, "cloth", 0.56, 0.815, 0.010, 0.10, relax=5)
    skirt(m, fig, "cloth", top=0.615, hem=0.30, pleats=20, flare=1.45)
    cape(m, fig, "cloth2", length=0.40, width=0.12, blow=(-0.05, 0.05, -0.22))
    curls(m, fig, long=True, seed=5)
    eyes(m, fig, size=0.0065)
    hand, pull = fig.grip("l"), fig.grip("r")
    d = unit(hand - pull)
    up = unit(np.cross(d, np.cross([0, 1, 0], d)))
    n = 25
    path = []
    for i in range(n):
        a = -1 + 2 * i / (n - 1)
        path.append(hand + up * a * 0.36 + d * (0.03 * np.cos(a * np.pi * 1.0) - 0.13 * a * a + 0.05 * a ** 6))
    m.add(S.tube(path, 0.011 * (1.15 - np.abs(np.linspace(-1, 1, n)) ** 2 * 0.6), 8), "gold")
    for end in (path[0], path[-1]):
        m.add(S.rod(end, pull, 0.0028, 5), "glow")
    m.add(S.rod(pull, hand + d * 0.12, 0.0055, 6), "glow")
    m.add(S.move(S.blade(0.10, 0.022, 0.008), hand + d * 0.10, S.frame(d, [1, 0, 0])), "glow", flat=True)
    # Quiver
    back = (fig.pos["spine_03"] + [0.0, 0.05, -0.10])
    q = unit([-0.45, 1.0, 0.0])
    m.add(S.move(S.lathe([(0.026, -0.14), (0.034, 0.10), (0.038, 0.11), (0.034, 0.12)], 14), back, S.along(q)), "wood")
    for i in range(6):
        o = np.array([np.sin(i) * 0.018, 0, np.cos(i) * 0.018])
        m.add(S.rod(back + q * 0.10 + o, back + q * 0.19 + o, 0.007, 5), "gold")
    _stand(m, at, fig, scale, lift)


def boreas(m, scale=1.0, lift=0.0):
    at = m.mark()
    fig = Figure(muscle=0.8, extra=[("torso/torso-vshape-incr", 0.5), ("stomach/stomach-tone-incr", 1.0)], aims={
        "upperarm_r": [-0.75, -0.10, 0.55], "lowerarm_r": [-0.25, 0.30, 1.0], "hand_r": [-0.1, 0.5, 0.8],
        "upperarm_l": [0.75, -0.10, 0.55], "lowerarm_l": [0.25, 0.30, 1.0], "hand_l": [0.1, 0.5, 0.8],
        "thigh_l": [0.13, -1.0, 0.34], "calf_l": [0.0, -1.0, -0.20], "foot_l": [0.1, -0.7, 0.7],
        "thigh_r": [-0.13, -1.0, -0.12], "calf_r": [-0.03, -1.0, -0.42], "foot_r": [-0.1, -0.9, 0.5],
    }, turns={"spine_02": [([1, 0, 0], 8)]}, fists="")
    body(m, fig, "skin")
    skirt(m, fig, "cloth", hem=0.25, pleats=18, flare=1.55)
    sash(m, fig, "cloth2")
    curls(m, fig, beard=0.10, long=True, seed=11)
    eyes(m, fig)
    for side, b in ((1, "clavicle_l"), (-1, "clavicle_r")):
        wing(m, fig.pos["spine_03"] + [side * 0.05, 0.05, -0.075], side, 0.74)
    _stand(m, at, fig, scale, lift)


def hephaestus(m, scale=1.0, lift=0.0):
    at = m.mark()
    fig = Figure(muscle=1.0, extra=[("torso/torso-muscle-pectoral-incr", 0.8), ("arms/l-upperarm-muscle-incr", 1.0), ("arms/r-upperarm-muscle-incr", 1.0), ("arms/l-lowerarm-muscle-incr", 1.0), ("arms/r-lowerarm-muscle-incr", 1.0)], aims={
        "upperarm_r": [-0.60, 0.65, 0.10], "lowerarm_r": [0.05, 0.95, -0.25], "hand_r": [0.1, 1.0, 0.1],
        "upperarm_l": [0.50, -0.65, 0.60], "lowerarm_l": [-0.15, -0.35, 0.95], "hand_l": [-0.1, -0.2, 1.0],
        "thigh_l": [0.24, -1.0, 0.45], "calf_l": [0.05, -1.0, -0.10], "foot_l": [0.2, -0.5, 0.85],
        "thigh_r": [-0.24, -1.0, -0.10], "calf_r": [-0.08, -1.0, -0.20], "foot_r": [-0.35, -0.5, 0.8],
    }, turns={"spine_01": [([1, 0, 0], 8)], "spine_02": [([0, 1, 0], -12), ([1, 0, 0], 6)], "neck_01": [([1, 0, 0], 8)]}, fists="lr")
    body(m, fig, "skin")
    shell(m, fig, "cloth2", 0.55, 0.735, 0.012, 0.11, relax=3)
    skirt(m, fig, "cloth2", hem=0.31, pleats=12, flare=1.25, depth=0.006)
    curls(m, fig, "hair", beard=0.085, seed=21)
    eyes(m, fig)
    hand, d = fig.grip("r"), unit([0.20, 0.95, -0.45])
    m.add(S.rod(hand - d * 0.10, hand + d * 0.30, 0.012), "wood")
    head = hand + d * 0.30
    side = unit(np.cross(d, [1, 0, 0]))
    m.add(S.move(S.box((0.085, 0.10, 0.21), 0.014), head, S.frame(d, side)), "bronze", flat=True)
    for k in (-1, 1):
        m.add(S.move(S.box((0.092, 0.107, 0.025), 0.008), head + side * 0.09 * k, S.frame(d, side)), "gold", flat=True)
    hand = fig.grip("l")
    tip = hand + np.array([-0.10, -0.03, 0.22])
    m.add(S.rod(hand - [0.01, -0.02, 0.06], tip, 0.008), "bronze")
    m.add(S.move(S.blade(0.26, 0.026, 0.012), tip, S.frame([-0.4, -0.05, 1], [0, 1, 0])), "glow", flat=True)
    _stand(m, at, fig, scale, lift)


def athena(m, scale=1.0, lift=0.0):
    at = m.mark()
    fig = Figure(female=True, muscle=0.6, aims={
        "upperarm_r": [-0.80, 0.22, 0.10], "lowerarm_r": [-0.20, 1.0, 0.25], "hand_r": [0.0, 1.0, 0.2],
        "upperarm_l": [0.55, -0.55, 0.55], "lowerarm_l": [0.05, 0.28, 0.95], "hand_l": [-0.2, 0.2, 0.95],
        "thigh_l": [0.10, -1.0, 0.22], "calf_l": [0.0, -1.0, -0.12], "foot_l": [0.1, -0.5, 0.85],
        "thigh_r": [-0.11, -1.0, -0.04], "calf_r": [-0.03, -1.0, -0.06], "foot_r": [-0.25, -0.5, 0.8],
    }, fists="lr")
    body(m, fig, "skin")
    shell(m, fig, "bronze", 0.60, 0.82, 0.012, 0.115, relax=2)
    skirt(m, fig, "cloth", top=0.62, hem=0.05, pleats=26, flare=1.30, depth=0.012)
    cape(m, fig, "cloth2", length=0.66, width=0.125, blow=(0.08, 0.04, -0.14))
    curls(m, fig, long=True, seed=9)
    helmet(m, fig, "gold", lifted=True)
    eyes(m, fig, size=0.0065)
    spear(m, fig.grip("r"), [0.03, 1.0, 0.05], 1.25, 0.60, "gold")
    shield(m, fig.grip("l") + [0.02, 0.0, 0.03], [0.12, 0.12, 1.0], 0.21, "gold", "bronze", "gorgon")
    _stand(m, at, fig, scale, lift)


def hoplite(m, pose=0):
    at = m.mark()
    s = [1, -1, 0.45][pose]
    fig = Figure(muscle=0.55, extra=[("torso/torso-vshape-incr", 0.6)], aims={
        "upperarm_r": [-0.60, [-0.2, 0.25, -0.75][pose], [0.1, -0.2, 0.2][pose]], "lowerarm_r": [-0.05, [0.5, 0.8, 0.10][pose], 0.8], "hand_r": [0, 0.3, 1],
        "upperarm_l": [0.50, -0.60, 0.60], "lowerarm_l": [-0.25, 0.35, 0.90], "hand_l": [-0.5, 0.2, 0.8],
        "thigh_l": [0.10, -1.0, 0.45 * s], "calf_l": [0.02, -1.0, -0.12 - 0.40 * (s < 0)], "foot_l": [0.1, -0.5 - 0.4 * (s < 0), 0.85],
        "thigh_r": [-0.10, -1.0, -0.45 * s], "calf_r": [-0.02, -1.0, -0.12 - 0.40 * (s > 0)], "foot_r": [-0.1, -0.5 - 0.4 * (s > 0), 0.85],
    }, turns={"spine_01": [([1, 0, 0], 9)], "spine_02": [([0, 1, 0], -10 * s), ([1, 0, 0], 5)], "neck_01": [([0, 1, 0], 8 * s), ([1, 0, 0], -8)]}, fists="lr")
    body(m, fig, "foe")
    shell(m, fig, "bronze", 0.60, 0.80, 0.013, 0.115, relax=1)
    skirt(m, fig, "foe_cloth", hem=0.36, pleats=16, flare=1.25, depth=0.007)
    # Greaves
    r = fig.rest
    for side in "lr":
        keep = (fig.weight(f"calf_{side}") > 0.6) & (r[:, 1] > 0.075) & (r[:, 1] < 0.285)
        v = fig.verts + fig.normals(fig.verts) * 0.009
        m.add((v, fig.faces(keep)), "bronze", thick=0.004)
    helmet(m, fig, "bronze")
    eyes(m, fig, "foe_eye", 0.010, 0.008)
    if pose != 2:
        spear(m, fig.grip("r"), [0.05, [0.35, 0.05][pose], 1.0], 1.2, 0.42)
    else:
        hand, d = fig.grip("r"), unit([0.0, 0.95, 0.55])
        m.add(S.move(S.blade(0.42, 0.030, 0.008, tip=0.6), hand, S.frame(d, [1, 0, 0])), "bronze", flat=True)
        m.add(S.rod(hand - d * 0.05, hand + d * 0.03, 0.011), "wood")
    if pose != 1:
        cape(m, fig, "crest", length=0.50, width=0.12, blow=(0.03 * s, 0.05, -0.24), role_hem="crest")
    shield(m, fig.grip("l") + [0.0, 0.0, 0.03], [0.18, 0.10, 1.0], 0.20)
    _stand(m, at, fig, np.array([1.12, 1.0, 1.12]))


def fur(m, fig, keep, role, count, length, seed=0, down=0.7):
    rng = np.random.default_rng(seed)
    ids = np.flatnonzero(keep)
    ids = ids[ids <= fig.base.groups["body"].max()]
    n = fig.normals(fig.verts)
    parts = []
    for i in rng.choice(ids, count):
        d = unit(n[i] * (1 - down * 0.6) + np.array([0, -down, 0]) + rng.normal(size=3) * 0.16)
        k = length * rng.uniform(0.6, 1.25)
        p = fig.verts[i] - n[i] * 0.004
        bend = n[i] * k * 0.12
        parts.append(S.tube([p, p + d * k * 0.5 + bend, p + d * k], [k * 0.20, k * 0.15, k * 0.01], 5))
    m.add(m.join(parts), role, flat=False)


def minotaur(m):
    at = m.mark()
    big = [("torso/torso-vshape-incr", 1.0), ("torso/torso-muscle-pectoral-incr", 1.0), ("torso/torso-muscle-dorsi-incr", 1.0), ("stomach/stomach-tone-incr", 1.0)]
    for side in "lr":
        big += [(f"arms/{side}-upperarm-shoulder-muscle-incr", 1.0), (f"arms/{side}-upperarm-muscle-incr", 1.0), (f"arms/{side}-lowerarm-muscle-incr", 1.0), (f"legs/{side}-upperleg-muscle-incr", 1.0)]
    fig = Figure(muscle=1.25, extra=big, aims={
        "clavicle_r": [-1, 0.35, 0.1], "clavicle_l": [1, 0.1, 0.25],
        "upperarm_r": [-0.75, 0.75, -0.10], "lowerarm_r": [0.10, 0.95, -0.30], "hand_r": [0.1, 1.0, 0.0],
        "upperarm_l": [0.85, -0.25, 0.55], "lowerarm_l": [-0.05, 0.10, 1.0], "hand_l": [-0.1, 0.2, 1.0],
        "thigh_l": [0.28, -1.0, 0.62], "calf_l": [0.04, -1.0, -0.28], "foot_l": [0.15, -0.6, 0.8],
        "thigh_r": [-0.26, -1.0, -0.25], "calf_r": [-0.12, -1.0, -0.42], "foot_r": [-0.3, -0.7, 0.7],
    }, turns={"spine_01": [([1, 0, 0], 12)], "spine_02": [([1, 0, 0], 12), ([0, 1, 0], -12)], "spine_03": [([1, 0, 0], 8)]}, fists="lr", curl=0.85)
    body(m, fig, "beast", without=("head",))
    skirt(m, fig, "foe_cloth", hem=0.34, pleats=14, flare=1.3, depth=0.008)
    h = fig.pos["head"] + [0, 0.005, 0.030]
    b = lambda p, r: S.ball(h + np.array(p), r, 16, 12)
    parts = [b([0, 0.045, 0.0], [0.075, 0.070, 0.085]), b([0, 0.035, 0.075], [0.055, 0.052, 0.085]), b([0, 0.008, 0.145], [0.045, 0.036, 0.045]), b([0, -0.018, 0.110], [0.036, 0.024, 0.065]),
             b([0, 0.0, -0.04], [0.085, 0.085, 0.08]), b([0, -0.05, -0.06], [0.10, 0.09, 0.09])]
    for x in (-1, 1):
        parts += [b([x * 0.042, 0.068, 0.062], [0.026, 0.017, 0.034]), b([x * 0.026, 0.018, 0.170], [0.018, 0.017, 0.018]), b([x * 0.05, 0.03, 0.03], [0.03, 0.04, 0.05])]
        ear = S.move(S.ball([0, 0.055, 0], [0.024, 0.058, 0.012], 10, 8), h + [x * 0.070, 0.045, -0.005], S.along([x, -0.18, -0.15]))
        parts.append(ear)
    m.add(m.fuse(parts, 0.0055, 6), "beast")
    for x in (-1, 1):
        path = [h + [x * a, y, z] for a, y, z in ((0.05, 0.088, 0.005), (0.11, 0.105, 0.0), (0.175, 0.110, 0.015), (0.225, 0.145, 0.040), (0.235, 0.205, 0.060), (0.205, 0.262, 0.070))]
        t = np.linspace(0, 5, 26)
        path = np.stack([np.interp(t, range(6), np.array(path)[:, k]) for k in range(3)], 1)
        for _ in range(6):
            path[1:-1] = (path[:-2] + 2 * path[1:-1] + path[2:]) / 4
        ring = 1 + 0.07 * np.sin(np.linspace(0, 60, 26))
        m.add(S.tube(path, np.linspace(0.034, 0.003, 26) * ring, 12), "bone")
        m.add(S.ball(h + [x * 0.046, 0.052, 0.088], [0.0115, 0.009, 0.0115], 10, 8), "foe_eye")
        m.add(S.move(S.lathe([(0.038, -0.012), (0.041, 0.0), (0.038, 0.014)], 16), h + [x * 0.075, 0.095, 0.002], S.along([x, 0.2, 0])), "gold")
    a = np.linspace(0, 2 * np.pi, 21)[:-1]
    ring, rf = S.tube(np.stack([np.sin(a) * 0.022, -np.cos(a) * 0.022 - 0.022, np.zeros(20)], 1), 0.0045, 8)
    m.add((ring + h + [0, 0.004, 0.190], rf), "gold")
    m.add(S.tube([h + [np.sin(t) * 0.022, -0.020 - np.cos(t) * 0.022, 0.188] for t in np.linspace(-0.1, 2 * np.pi, 22)], 0.005, 8), "gold")
    r = fig.rest
    w = fig.weight
    neck = (w("neck_01", "head") + w("spine_03", "clavicle_l", "clavicle_r")) > 0.7
    # Mane on neck and upper back, shaggy lower legs.
    fur(m, fig, neck & (r[:, 1] > 0.79) & (r[:, 1] < 0.90) & (np.abs(r[:, 0]) < 0.12), "fur", 520, 0.085, 1)
    fur(m, fig, neck & (r[:, 1] > 0.70) & (r[:, 2] < -0.02) & (np.abs(r[:, 0]) < 0.07), "fur", 260, 0.075, 2)
    fur(m, fig, (w("calf_l", "calf_r") > 0.6) & (r[:, 1] < 0.27), "fur", 1700, 0.040, 3, 0.7)
    # Pauldron, bracers
    for side in "lr":
        keep = (w(f"lowerarm_{side}") > 0.8)
        keep &= np.linalg.norm(r - fig.head_pos[f"hand_{side}"], axis=1) < 0.125
        m.add((fig.verts + fig.normals(fig.verts) * 0.010, fig.faces(keep)), "bronze", thick=0.006)
    c = fig.pos["upperarm_l"] + [0.018, 0.025, 0.0]
    for k in range(3):
        v, f = S.lathe([(0.001, 0.03), (0.05, 0.022), (0.085, 0.0), (0.10, -0.030), (0.103, -0.034)], 28, caps=False)
        m.add(S.move((v, f), c + np.array([0.035, -0.028, 0.004]) * k, S.along([0.75 + 0.1 * k, 1.0 - 0.28 * k, 0.05]), 1 - 0.06 * k), "bronze", thick=0.006)
    # Labrys
    hand, d = fig.grip("r"), unit([0.32, 0.95, 0.10])
    m.add(S.rod(hand - d * 0.38, hand + d * 0.52, 0.015), "wood")
    head = hand + d * 0.44
    side = unit(np.cross(d, [0.25, 0, 1]))
    for k in (-1, 1):
        rows = []
        for i in range(17):
            u = i / 16 * 2 - 1
            inner = np.array([0.018, u * 0.040])
            outer = np.array([0.20 - 0.055 * u * u, u * 0.185])
            row = []
            for q, th in ((0, 0.018), (0.5, 0.012), (0.88, 0.007), (1.0, 0.0008)):
                p = inner + (outer - inner) * [q, q ** 1.6]
                row.append((p, th))
            rows.append([[p[0], p[1], th] for p, th in row] + [[p[0], p[1], -th] for p, th in row[::-1]])
        v, f = S.grid(np.array(rows), loop_u=True)
        n = np.cross(d, side)
        m.add((head + v[:, :1] * side * k + v[:, 1:2] * d + v[:, 2:] * n, f), "bronze", flat=False)
    m.add(S.move(S.lathe([(0.028, -0.06), (0.034, 0.0), (0.028, 0.06)], 14), head, S.along(d)), "gold")
    _stand(m, at, fig, np.array([1.12, 1.0, 1.12]))
