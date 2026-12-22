"""Walking foes. Every function takes the phase t of a loop that runs from 0 to 1."""
import numpy as np

import figures as G
import shapes as S
from figures import gait
from human import Figure, unit

TAU = 2 * np.pi


def wave(t, shift=0.0):
    return np.sin(TAU * (t + shift))


def bone(m, a, b, r, role="bone"):
    """A long bone with thick ends."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    s = np.array([0, 0.04, 0.12, 0.25, 0.5, 0.75, 0.88, 0.96, 1.0])
    k = np.array([0.6, 1.5, 1.45, 0.85, 0.7, 0.85, 1.4, 1.5, 0.6])
    m.add(S.tube(a + (b - a) * s[:, None], r * k, 8), role)


def hoplite(m, t):
    at = m.mark()
    s = wave(t)
    fig = Figure(muscle=0.4, extra=[("torso/torso-vshape-incr", 0.6)], aims={
        "upperarm_r": [-0.60, -0.15, 0.10 + 0.25 * s], "lowerarm_r": [-0.05, 0.45, 0.8], "hand_r": [0, 0.3, 1],
        "upperarm_l": [0.50, -0.60, 0.60 - 0.1 * s], "lowerarm_l": [-0.25, 0.35, 0.90], "hand_l": [-0.5, 0.2, 0.8],
        **gait(t, 0.45, 0.75),
    }, turns={"spine_01": [([1, 0, 0], 8)], "spine_02": [([0, 1, 0], -9 * s), ([1, 0, 0], 4)], "neck_01": [([0, 1, 0], 7 * s), ([1, 0, 0], -8)]}, fists="lr")
    p, q = fig.pos, lambda b: fig.pos[b] + fig.rot[b] @ (fig.tail_pos[b] - fig.head_pos[b])
    for side in "lr":
        bone(m, p[f"upperarm_{side}"], p[f"lowerarm_{side}"], 0.016)
        bone(m, p[f"lowerarm_{side}"], p[f"hand_{side}"], 0.013)
        bone(m, p[f"thigh_{side}"], p[f"calf_{side}"], 0.021)
        bone(m, p[f"calf_{side}"], p[f"foot_{side}"], 0.017)
        bone(m, p[f"foot_{side}"], q(f"ball_{side}"), 0.016)
        for f in ("index", "middle", "ring", "pinky", "thumb"):
            m.add(S.tube([p[f"hand_{side}"], p[f"{f}_01_{side}"], p[f"{f}_02_{side}"], p[f"{f}_03_{side}"], q(f"{f}_03_{side}")], 0.0075, 6), "bone")
        c = np.linspace(0.30, 0.85, 7)
        greave = p[f"calf_{side}"] + (p[f"foot_{side}"] - p[f"calf_{side}"]) * c[:, None]
        m.add(S.tube(greave, 0.030 + 0.008 * np.sin(c * 3), 12), "bronze")
    m.add(S.tube([p["spine_03"], p["neck_01"], p["head"], p["head"] + [0, 0.05, 0]], 0.022, 8), "bone")
    G.body(m, fig, "bone", without=[b for b in fig.base.bones if b != "head"])
    G.shell(m, fig, "bronze", 0.60, 0.815, 0.013, 0.115, relax=1)
    G.skirt(m, fig, "foe_cloth", hem=0.36, pleats=14, flare=1.25, depth=0.008)
    G.helmet(m, fig, "bronze")
    G.eyes(m, fig, "foe_eye", 0.012, 0.008)
    G.spear(m, fig.grip("r"), [0.05, 0.40 + 0.06 * s, 1.0], 1.15, 0.45)
    G.cape(m, fig, "crest", length=0.50, width=0.12, blow=(0.03 * s, 0.05, -0.20), role_hem="crest", t=t)
    G.shield(m, fig.grip("l") + [0.0, 0.0, 0.03], [0.18, 0.10, 1.0], 0.20)
    G._stand(m, at, fig, np.array([1.12, 1.0, 1.12]))


def hooves(m, fig, role="dark"):
    for side in "lr":
        a = fig.pos[f"foot_{side}"]
        m.add(S.move(S.lathe([(0.028, 0.03), (0.034, 0.0), (0.046, -0.050), (0.044, -0.060)], 12), a, scale=[1, 1, 1.25]), role)


def satyr(m, t):
    at = m.mark()
    s = wave(t)
    fig = Figure(muscle=0.7, extra=[("torso/torso-vshape-incr", 0.4), ("stomach/stomach-tone-incr", 0.6)], aims={
        "upperarm_r": [-0.55, 0.15, -0.30 + 0.35 * s], "lowerarm_r": [-0.10, 0.95, 0.40], "hand_r": [0, 0.9, 0.5],
        "upperarm_l": [0.50, -0.75, 0.25 - 0.5 * s], "lowerarm_l": [0.10, -0.15, 0.95], "hand_l": [0, 0.1, 1],
        **gait(t, 0.60, 1.0, 0.13),
    }, turns={"spine_01": [([1, 0, 0], 14)], "spine_02": [([0, 1, 0], -12 * s), ([1, 0, 0], 8)], "neck_01": [([1, 0, 0], -16), ([0, 1, 0], 8 * s)]}, fists="lr")
    G.body(m, fig, "satyr", without=("foot_l", "foot_r", "ball_l", "ball_r"))
    r, w = fig.rest, fig.weight
    legs = w("thigh_l", "thigh_r", "calf_l", "calf_r") > 0.55
    G.fur(m, fig, legs & (r[:, 1] > 0.10), "fur", 620, 0.050, 3, 0.8)
    G.fur(m, fig, (w("pelvis") > 0.4), "fur", 130, 0.055, 4, 0.9)
    hooves(m, fig)
    G.curls(m, fig, "fur", beard=0.07, seed=4)
    G.eyes(m, fig, "foe_eye", 0.010, 0.003)
    for x in (-1, 1):
        path = [[x * (0.030 + 0.030 * np.sin(k * 2.2)), 0.985 + 0.060 * np.sin(k * 1.5) - 0.03 * k ** 3, 0.035 - 0.085 * k ** 1.4] for k in np.linspace(0, 1.25, 14)]
        m.add(S.tube(G.head_point(fig, path), np.linspace(0.017, 0.002, 14), 8), "bone")
        ear = S.move(S.ball([0, 0.03, 0], [0.012, 0.034, 0.007], 8, 6), [x * 0.050, 0.925, 0.0], S.along([x, 0.35, -0.2]))
        m.add((G.head_point(fig, ear[0]), ear[1]), "satyr")
    hand, d = fig.grip("r"), unit([-0.15, 1.0, 0.25])
    m.add(S.tube([hand - d * 0.10, hand + d * 0.10, hand + d * 0.26, hand + d * 0.38, hand + d * 0.40], [0.013, 0.018, 0.034, 0.044, 0.015], 10), "wood")
    for i in range(7):
        a = i * 2.4
        o = unit(np.cross(d, [np.sin(a), 0.1, np.cos(a)]))
        m.add(S.rod(hand + d * (0.24 + 0.02 * i), hand + d * (0.25 + 0.02 * i) + o * 0.062, 0.007, 5), "bronze")
    G._stand(m, at, fig, np.array([1.12, 1.0, 1.12]))


def cyclops(m, t):
    at = m.mark()
    s = wave(t)
    arms = []
    for side in "lr":
        arms += [(f"arms/{side}-upperarm-muscle-incr", 1.0), (f"arms/{side}-lowerarm-muscle-incr", 1.0), (f"arms/{side}-upperarm-shoulder-muscle-incr", 0.8)]
    fig = Figure(muscle=1.2, extra=[("torso/torso-muscle-pectoral-incr", 1.0), ("torso/torso-muscle-dorsi-incr", 1.0)] + arms, aims={
        "upperarm_r": [-0.60, 0.30, -0.25 + 0.25 * s], "lowerarm_r": [-0.05, 0.95, -0.15], "hand_r": [0, 0.9, 0.1],
        "upperarm_l": [0.65, -0.70, 0.20 - 0.45 * s], "lowerarm_l": [0.05, -0.55, 0.75], "hand_l": [0, -0.3, 1],
        **gait(t, 0.42, 0.65, 0.22),
    }, turns={"spine_01": [([1, 0, 0], 12)], "spine_02": [([0, 1, 0], -9 * s), ([1, 0, 0], 12)], "neck_01": [([1, 0, 0], -14)]}, fists="lr")
    G.body(m, fig, "cyclops")
    G.skirt(m, fig, "foe_cloth", hem=0.35, pleats=10, flare=1.3, depth=0.008)
    # One eye: the brow closes the old sockets.
    eye = fig.rest[fig.base.joints["joint-l-eye"]].mean(0) * [0, 1, 1]
    skin = [S.ball(eye + [x * 0.022, 0.004, -0.004], [0.022, 0.018, 0.016], 12, 8) for x in (-1, 1)] + [S.ball(eye + [0, 0.018, -0.006], [0.030, 0.032, 0.022], 12, 8)]
    v, f = m.fuse(skin, 0.004, 3)
    m.add((G.head_point(fig, v), f), "cyclops")
    for offset, size, role in (((0, 0.014, 0.012), 0.0195, "eyeball"), ((0, 0.013, 0.0245), 0.0105, "foe_eye"), ((0, 0.0125, 0.0325), 0.0048, "black")):
        m.add(S.ball(G.head_point(fig, eye + offset), size, 14, 10), role)
    lid, lf = S.tube([eye + [np.sin(a) * 0.024, 0.016 + np.cos(a) * 0.019, 0.013] for a in np.linspace(-1.5, 1.5, 9)], 0.0065, 6)
    m.add((G.head_point(fig, lid), lf), "cyclops")
    horn, hf = S.tube([[0, 0.985, 0.045], [0, 1.02, 0.058], [0, 1.045, 0.085]], [0.017, 0.011, 0.002], 8)
    m.add((G.head_point(fig, horn), hf), "bone")
    hand, d = fig.grip("r"), unit([-0.10, 1.0, -0.15])
    m.add(S.tube([hand - d * 0.16, hand, hand + d * 0.20, hand + d * 0.42, hand + d * 0.56, hand + d * 0.60], [0.020, 0.024, 0.040, 0.070, 0.078, 0.03], 12), "wood")
    for h in (0.30, 0.48):
        m.add(S.move(S.lathe([(0.070 + 0.06 * (h - 0.3), -0.022), (0.078 + 0.06 * (h - 0.3), 0), (0.070 + 0.06 * (h - 0.3), 0.022)], 16), hand + d * h, S.along(d)), "bronze")
    for side in "lr":
        keep = (fig.weight(f"lowerarm_{side}") > 0.8) & (np.linalg.norm(fig.rest - fig.head_pos[f"hand_{side}"], axis=1) < 0.11)
        m.add((fig.verts + fig.normals(fig.verts) * 0.009, fig.faces(keep)), "bronze", thick=0.005)
    G._stand(m, at, fig, np.array([1.28, 1.0, 1.28]))


def siren(m, t):
    at = m.mark()
    s = wave(t)
    fig = Figure(female=True, muscle=0.4, aims={
        "upperarm_r": [-0.75, 0.05 + 0.15 * s, 0.45], "lowerarm_r": [0.10, 0.55, 0.75], "hand_r": [0.3, 0.5, 0.8],
        "upperarm_l": [0.50, -0.55, 0.55], "lowerarm_l": [-0.15, 0.55, 0.85], "hand_l": [0, 0.8, 0.5],
        "thigh_l": [0.03, -1, 0.05], "calf_l": [0.0, -1, -0.05], "thigh_r": [-0.03, -1, 0.05], "calf_r": [0.0, -1, -0.05], "foot_l": [0, -1, 0.3], "foot_r": [0, -1, 0.3],
    }, turns={"spine_01": [([0, 0, 1], 5 * s)], "spine_02": [([0, 1, 0], 8 * s)], "neck_01": [([0, 0, 1], -6 * s)]}, fists="l", curl=0.7)
    G.body(m, fig, "siren")
    G.shell(m, fig, "siren_cloth", 0.56, 0.80, 0.011, 0.10, relax=5)
    G.skirt(m, fig, "siren_cloth", top=0.62, hem=0.03, pleats=20, flare=1.15, depth=0.012, wind=0.05 * s)
    G.curls(m, fig, "siren_hair", long=True, seed=12)
    for k in range(9):
        a = (k - 4) * 0.36
        path = [[np.sin(a) * (0.045 + 0.05 * u) + 0.015 * np.sin(u * 5 + TAU * t + k), 0.93 - 0.42 * u, -0.045 - np.cos(a) * 0.05 - 0.07 * u] for u in np.linspace(0, 1, 9)]
        m.add(S.tube(G.head_point(fig, path), np.linspace(0.017, 0.004, 9), 6), "siren_hair")
    G.eyes(m, fig, "foe_eye", 0.008)
    # Lyre
    c = fig.grip("l") + [0.0, 0.09, 0.02]
    for x in (-1, 1):
        m.add(S.tube([c + [x * a, b, 0] for a, b in ((0.02, -0.10), (0.075, -0.04), (0.070, 0.05), (0.045, 0.11), (0.075, 0.16))], [0.013, 0.012, 0.010, 0.008, 0.005], 8), "gold")
    m.add(S.rod(c + [-0.062, 0.12, 0], c + [0.062, 0.12, 0], 0.007), "gold")
    m.add(S.ball(c + [0, -0.10, 0], [0.045, 0.035, 0.022], 12, 8), "gold")
    for x in (-0.024, -0.008, 0.008, 0.024):
        m.add(S.rod(c + [x, -0.08, 0], c + [x, 0.12, 0], 0.0022, 4), "foe_eye")
    # She rides on a swell.
    a = np.linspace(0, TAU, 48, endpoint=False)
    rows = [np.stack([np.sin(a) * r * (1 + 0.10 * np.sin(a * 5 + TAU * t)), y + 0.018 * np.sin(a * 5 + TAU * t) * r * 6, np.cos(a) * r * (1 + 0.10 * np.sin(a * 5 + TAU * t))], 1) for r, y in ((0.30, 0.0), (0.24, 0.055), (0.17, 0.065), (0.12, 0.11), (0.10, 0.12))]
    G._stand(m, at, fig, np.array([1.12, 1.0, 1.12]), 0.07)
    m.add(S.grid(np.array(rows), loop_u=True), "water")


def harpy(m, t):
    at = m.mark()
    s = wave(t)
    fig = Figure(female=True, muscle=0.5, aims={
        "clavicle_l": [1, 0.1, -0.1], "clavicle_r": [-1, 0.1, -0.1],
        "upperarm_r": [-0.55, -0.55, 0.55], "lowerarm_r": [0.10, -0.25, 1.0], "hand_r": [0, -0.7, 0.8],
        "upperarm_l": [0.55, -0.55, 0.55], "lowerarm_l": [-0.10, -0.25, 1.0], "hand_l": [0, -0.7, 0.8],
        "thigh_l": [0.14, -0.9, -0.15 - 0.08 * s], "calf_l": [0.02, -0.55, -0.85], "foot_l": [0.05, -0.9, 0.35],
        "thigh_r": [-0.14, -0.9, -0.15 - 0.08 * s], "calf_r": [-0.02, -0.55, -0.85], "foot_r": [-0.05, -0.9, 0.35],
    }, turns={"spine_01": [([1, 0, 0], 28)], "spine_02": [([1, 0, 0], 10)], "neck_01": [([1, 0, 0], -40)]}, fists="")
    G.body(m, fig, "harpy", without=("foot_l", "foot_r", "ball_l", "ball_r"))
    G.shell(m, fig, "feather", 0.50, 0.80, 0.012, 0.12, relax=2)
    r, w = fig.rest, fig.weight
    G.fur(m, fig, (w("thigh_l", "thigh_r", "pelvis") > 0.6) & (r[:, 1] > 0.30), "feather", 300, 0.075, 2, 0.9)
    G.fur(m, fig, (r[:, 1] > 0.72) & (r[:, 1] < 0.83) & (np.abs(r[:, 0]) < 0.10), "feather", 130, 0.07, 5, 0.8)
    for side in "lr":
        a = fig.pos[f"foot_{side}"]
        for x, z in ((-0.6, 1), (0, 1.2), (0.6, 1), (0, -0.9)):
            m.add(S.tube([a, a + [x * 0.05, -0.02, z * 0.055], a + [x * 0.07, -0.065, z * 0.080]], [0.013, 0.011, 0.001], 6), "gold")
    G.curls(m, fig, "fur", long=True, seed=7)
    for k in range(7):
        a = (k - 3) * 0.3
        f = S.move(S.blade(0.17, 0.018, 0.004, 0.6), [np.sin(a) * 0.03, 0.965, -0.02], S.frame([np.sin(a) * 0.7, 1, -0.9], [0, 1, 0.8]))
        m.add((G.head_point(fig, f[0]), f[1]), "feather")
    G.eyes(m, fig, "foe_eye", 0.010, 0.002)
    root = fig.pos["spine_03"] + [0, 0.03, -0.06]
    first = m.mark()
    for side in (1, -1):
        mark = m.mark()
        G.wing(m, np.zeros(3), side, 0.95, role="feather")
        beat = S.euler(-18, 0, side * (-14 + 38 * s))
        for part in m.parts[mark:]:
            tip = np.clip(np.abs(part["v"][:, :1]) / 0.55, 0, 1)
            late = S.euler(-18, 0, side * (-14 + 38 * wave(t, -0.10)))
            part["v"] = part["v"] @ beat.T * (1 - tip) + part["v"] @ late.T * tip + root + [side * 0.045, 0, 0]
    for k in range(5):
        a = (k - 2) * 0.22
        m.add(S.move(S.blade(0.34, 0.035, 0.004, 0.7), fig.pos["pelvis"] + [0, 0.02, -0.05], S.frame([np.sin(a), -0.25 + 0.1 * s, -1], [0, 1, 0])), "feather")
    m.shift(at, [0, -0.35 - 0.05 * s, 0], np.array([1.1, 1.0, 1.1]))


def horse_leg(m, hip, phase, hind, role):
    swing, up = np.sin(phase), max(0.0, np.cos(phase))
    fold = -1 if hind else 1
    knee = hip + np.array([0, -0.21, 0.13 * swing + 0.05 * up + 0.03 * fold])
    hock = knee + np.array([0, -0.20 + 0.10 * up, 0.12 * swing - 0.17 * up - 0.05 * fold * (1 - up)])
    foot = hock + np.array([0, -0.065, 0.02 - 0.05 * up])
    path = np.array([hip + [0, 0.06, 0], hip, (hip + knee) / 2, knee, (knee + hock) / 2, hock, foot])
    m.add(S.tube(path, [0.07, 0.075, 0.052, 0.033, 0.024, 0.027, 0.024], 10), role)
    m.add(S.move(S.lathe([(0.026, 0.012), (0.034, -0.030), (0.034, -0.036)], 12), foot), "dark")


def centaur(m, t):
    at = m.mark()
    s = wave(t)
    bob = 0.018 * np.sin(2 * TAU * t)
    fig = Figure(muscle=0.95, extra=[("torso/torso-vshape-incr", 0.8), ("torso/torso-muscle-pectoral-incr", 0.6), ("stomach/stomach-tone-incr", 1.0)], aims={
        "upperarm_r": [-0.60, -0.20, 0.25], "lowerarm_r": [0.05, 0.10, 1.0], "hand_r": [0, 0.1, 1],
        "upperarm_l": [0.55, -0.45, 0.60], "lowerarm_l": [-0.20, 0.30, 0.95], "hand_l": [-0.4, 0.2, 0.9],
    }, turns={"pelvis": [([1, 0, 0], 8 + 3 * np.sin(2 * TAU * t))], "spine_02": [([0, 1, 0], -6 * s)], "neck_01": [([1, 0, 0], -10)]}, fists="lr")
    keep = fig.weight("thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r") < 0.4
    keep &= fig.rest[:, 1] > 0.50
    lift = np.array([0, 0.10 + bob, 0.20])
    mark = m.mark()
    m.add((fig.verts, fig.faces(keep)), "satyr")
    G.curls(m, fig, "fur", beard=0.06, long=True, seed=15)
    G.eyes(m, fig, "foe_eye", 0.009, 0.002)
    G.shield(m, fig.grip("l") + [0, 0, 0.03], [0.25, 0.10, 1.0], 0.15)
    G.spear(m, fig.grip("r"), [0.02, 0.10, 1.0], 1.15, 0.40)
    # Bronze belt over the seam of man and horse
    G.shell(m, fig, "bronze", 0.565, 0.62, 0.016, 0.12)
    m.shift(mark, lift)
    b = lambda p, r: S.ball(p, r, 18, 12)
    barrel = [b([0, 0.52, -0.22], [0.125, 0.135, 0.27]), b([0, 0.55, -0.44], [0.135, 0.145, 0.15]), b([0, 0.56, 0.02], [0.120, 0.150, 0.14]), b([0, 0.63, 0.10], [0.095, 0.11, 0.085])]
    v, f = m.fuse(barrel, 0.016, 8)
    m.add((v + [0, bob, 0], f), "horse")
    for x in (-1, 1):
        horse_leg(m, np.array([x * 0.075, 0.47 + bob, 0.05]), TAU * t + (0 if x > 0 else np.pi), False, "horse")
        horse_leg(m, np.array([x * 0.085, 0.49 + bob, -0.44]), TAU * t + (np.pi if x > 0 else 0) + 0.5, True, "horse")
    rng = np.random.default_rng(2)
    for k in range(26):
        o = rng.normal(size=3) * [0.018, 0.014, 0.01]
        path = [np.array([0, 0.64 + bob, -0.57]) + o + np.array([0.06 * wave(t, -0.3 * u) * u, 0.05 * np.sin(u * 3) - 0.36 * u ** 1.6, -0.24 * u + 0.05 * u * u]) + o * 2.5 * u for u in np.linspace(0, 1, 7)]
        m.add(S.tube(path, [0.010, 0.013, 0.013, 0.012, 0.010, 0.007, 0.001], 5), "fur")


def ant(m, t):
    s = 2 * TAU * t
    lift = 0.02 * np.sin(2 * s)
    for z, y, r in ((0.27, 0.30, (0.11, 0.10, 0.12)), (0.05, 0.29, (0.095, 0.085, 0.14)), (-0.13, 0.28, (0.04, 0.04, 0.06)), (-0.36, 0.33, (0.15, 0.14, 0.21))):
        m.add(S.ball([0, y + lift, z], r, 16, 11), "ant")
    for k in range(4):
        z = -0.25 - 0.075 * k
        r = 0.152 * np.sqrt(max(0.05, 1 - ((z + 0.36) / 0.215) ** 2))
        m.add(S.move(S.lathe([(r, -0.012), (r * 1.035, 0), (r, 0.012)], 18), [0, 0.33 + lift, z], S.euler(90)), "bronze")
    m.add(S.move(S.ball([0, 0, 0], [0.10, 0.05, 0.12], 14, 8), [0, 0.345 + lift, 0.05]), "bronze")
    for i in range(6):
        side = 1 if i % 2 == 0 else -1
        z = 0.13 - 0.10 * (i // 2)
        phase = s + (0 if (i // 2 + i) % 2 == 0 else np.pi)
        reach = np.array([side * 0.33, 0.0, (1 - i // 2) * 0.24 + 0.075 * np.sin(phase)])
        foot = np.array([0, 0.06 * max(0, np.cos(phase)), z]) + reach
        hip = np.array([side * 0.07, 0.27 + lift, z])
        knee = (hip + foot) / 2 + [side * 0.02, 0.22, 0]
        m.add(S.tube([hip, (hip + knee) / 2 + [0, 0.02, 0], knee, (knee + foot) / 2, foot], [0.022, 0.026, 0.016, 0.014, 0.004], 7), "ant")
    for x in (-1, 1):
        m.add(S.tube([[x * 0.035, 0.27 + lift, 0.36], [x * 0.085, 0.25 + lift, 0.43], [x * 0.05, 0.24 + lift, 0.51], [x * 0.005 + x * 0.02 * np.sin(s), 0.24 + lift, 0.53]], [0.022, 0.020, 0.013, 0.002], 6), "bone")
        m.add(S.tube([[x * 0.04, 0.38 + lift, 0.33], [x * 0.10, 0.50 + lift, 0.40], [x * 0.15, 0.47 + lift + 0.02 * np.sin(s + x), 0.56]], [0.010, 0.009, 0.004], 5), "ant")
        m.add(S.ball([x * 0.070, 0.345 + lift, 0.335], [0.030, 0.030, 0.034], 9, 7), "foe_eye")


def scales(path, radius):
    return radius * (1 + 0.06 * np.sin(np.arange(len(path)) * 2.1))


def serpent_head(m, at, direction, size, role, jaw=0.35, horns=False, tag=0):
    """Rigid head at the end of a neck; direction is where it looks."""
    b = lambda p, r: S.ball(p, r, 14, 10)
    top = [b([0, 0.02, 0], [0.10, 0.085, 0.12]), b([0, 0.012, 0.13], [0.070, 0.050, 0.12]), b([0, 0.0, 0.22], [0.050, 0.036, 0.05])]
    for x in (-1, 1):
        top += [b([x * 0.055, 0.065, 0.055], [0.030, 0.024, 0.050]), b([x * 0.025, 0.030, 0.25], [0.017, 0.015, 0.018])]
    low = [b([0, 0, 0.09], [0.066, 0.030, 0.12]), b([0, 0, 0.19], [0.042, 0.022, 0.055])]
    rot = S.frame(np.cross(direction, np.cross([0, 1, 0], direction)), direction)
    place = lambda s: S.move((s[0] * size, s[1]), at, rot)
    v, f = m.fuse(top, 0.013, 4)
    m.add(place((v, f)), role, tag=tag)
    v, f = m.fuse(low, 0.013, 3)
    m.add(place(S.move((v, f), [0, -0.035, -0.02], S.euler(np.degrees(jaw)))), role, tag=tag)
    m.add(place(S.move(S.ball([0, 0, 0], [0.05, 0.02, 0.12], 10, 6), [0, -0.018, 0.09], S.euler(np.degrees(jaw) * 0.6))), "throat", tag=tag)
    for x in (-1, 1):
        m.add(place(b([x * 0.075, 0.052, 0.085], [0.017, 0.016, 0.022])), "foe_eye", tag=tag)
        for k, z in enumerate((0.25, 0.20, 0.15)):
            m.add(place(S.tube([[x * (0.030 + 0.007 * k), -0.005, z], [x * (0.032 + 0.007 * k), -0.055 + 0.012 * k, z + 0.008]], [0.009, 0.001], 5)), "bone", tag=tag)
        if horns:
            m.add(place(S.tube([[x * 0.055, 0.075, -0.02], [x * 0.095, 0.120, -0.09], [x * 0.105, 0.150, -0.19]], [0.022, 0.015, 0.001], 7)), "bone", tag=tag)
    for k in range(4):
        m.add(place(S.tube([[0, 0.085 - 0.004 * k, 0.05 - 0.045 * k], [0, 0.135 - 0.004 * k, 0.00 - 0.055 * k]], [0.018, 0.001], 5)), "fin", tag=tag)


def neck(m, path, radius, role, tag=0):
    path = np.asarray(path)
    m.add(S.tube(path, radius, 14), role, tag=tag)
    back = np.cross(np.gradient(path, axis=0), [1, 0, 0])
    for i in range(2, len(path) - 1, 2):
        d = unit(back[i]) * (1 if back[i][1] > -0.2 or True else -1)
        d = d if d @ np.array([0, 1, -0.8]) > 0 else -d
        k = radius[i]
        m.add(S.tube([path[i] + d * k * 0.75, path[i] + d * k * 1.75 + [0, 0, -k * 0.5]], [k * 0.38, k * 0.02], 5), "fin", tag=tag)


def snake(m, t):
    n = 34
    u = np.linspace(0, 1, n)
    path = np.stack([0.15 * np.sin(TAU * (1.6 * u + t)) * np.clip(u * 2.2 + 0.25, 0, 1), 0.075 + 0.30 * np.clip(1 - u * 3.6, 0, 1) ** 1.5, 0.30 - 0.98 * u], 1)
    r = np.interp(u, [0, 0.06, 0.3, 0.7, 1], [0.055, 0.060, 0.080, 0.060, 0.004])
    neck(m, path, scales(path, r), "hydra")
    serpent_head(m, path[0] + [0, 0.02, 0.03], unit(np.array([0.25 * np.cos(TAU * t), -0.10, 1.0])), 0.85, "hydra", 0.30 + 0.15 * wave(t))


def medusa(m, t):
    s = wave(t)
    n = 60
    u = np.linspace(0, 1, n)
    path = np.stack([0.24 * np.sin(TAU * (1.35 * u + t)) * np.clip(u * 3, 0, 1) ** 1.2, 0.095 + 0.42 * np.clip(1 - u * 5.0, 0, 1) ** 1.3, 0.02 - 1.15 * u + 0.10 * np.sin(np.clip(u * 5, 0, 1) * np.pi)], 1)
    r = np.interp(u, [0, 0.12, 0.3, 0.65, 1], [0.098, 0.115, 0.115, 0.080, 0.004])
    neck(m, path, scales(path, r), "medusa_tail")
    at = m.mark()
    fig = Figure(female=True, muscle=0.75, aims={
        "upperarm_r": [-0.80, 0.25 + 0.12 * s, 0.30], "lowerarm_r": [-0.05, 0.75, 0.70], "hand_r": [0.1, 0.5, 0.9],
        "upperarm_l": [0.80, -0.20 - 0.12 * s, 0.45], "lowerarm_l": [0.05, 0.45, 0.90], "hand_l": [-0.1, 0.4, 0.9],
    }, turns={"spine_01": [([0, 0, 1], 6 * s), ([1, 0, 0], 5)], "spine_02": [([0, 1, 0], 10 * s)], "neck_01": [([0, 0, 1], -5 * s)]}, fists="")
    keep = (fig.weight("thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r") < 0.4) & (fig.rest[:, 1] > 0.50)
    m.add((fig.verts, fig.faces(keep)), "medusa")
    G.shell(m, fig, "gold", 0.60, 0.815, 0.013, 0.105, relax=2)
    G.skirt(m, fig, "foe_cloth", top=0.61, hem=0.43, pleats=16, flare=1.30, depth=0.010)
    G.eyes(m, fig, "gaze", 0.0115, 0.003)
    rng = np.random.default_rng(6)
    for k in range(22):
        a, b = rng.uniform(0, TAU), rng.uniform(0.15, 1.15)
        base = np.array([0.045 * np.sin(a) * np.sin(b), 0.945 + 0.045 * np.cos(b), 0.0 + 0.060 * np.cos(a) * np.sin(b) - 0.012])
        if base[2] > 0.030 and base[1] < 0.965:
            base[2] *= -1
        out = unit(base - [0, 0.92, -0.005])
        side = unit(np.cross(out, rng.normal(size=3)))
        long = rng.uniform(0.12, 0.19)
        path = [base + out * long * q + side * 0.026 * np.sin(q * 5 + TAU * t + k * 1.7) * q + np.array([0, -0.05 * q * q, 0]) for q in np.linspace(0, 1, 9)]
        path = G.head_point(fig, path)
        m.add(S.tube(path, [0.014, 0.013, 0.012, 0.011, 0.010, 0.010, 0.012, 0.014, 0.004], 7), "medusa_tail")
        m.add(S.ball(path[-2] + [0, 0.008, 0], 0.0045, 5, 4), "gaze")
    for side in "lr":
        keep = (fig.weight(f"lowerarm_{side}") > 0.8) & (np.linalg.norm(fig.rest - fig.head_pos[f"hand_{side}"], axis=1) < 0.10)
        m.add((fig.verts + fig.normals(fig.verts) * 0.007, fig.faces(keep)), "gold", thick=0.004)
    m.shift(at, [0, 0.02, 0.0], np.array([1.15, 1.0, 1.15]))


HYDRA_NECKS = 10


def hydra(m, t):
    b = lambda p, r: S.ball(p, r, 18, 12)
    breath = 1 + 0.02 * wave(t)
    trunk = [b([0, 0.30, -0.02], [0.25, 0.22, 0.32]), b([0, 0.34, 0.20], [0.24, 0.20, 0.17]), b([0, 0.27, -0.28], [0.19, 0.18, 0.20])]
    v, f = m.fuse(trunk, 0.030, 8)
    m.add((v * [breath, 1, 1], f), "hydra")
    n = 40
    u = np.linspace(0, 1, n)
    tail = np.stack([0.20 * np.sin(TAU * (1.0 * u + t)) * u, 0.24 * (1 - u) ** 1.6 + 0.045, -0.30 - 0.95 * u], 1)
    neck(m, tail, scales(tail, np.interp(u, [0, 0.3, 1], [0.17, 0.11, 0.004])), "hydra")
    for i, (x, z) in enumerate(((1, 0.20), (-1, 0.20), (1, -0.24), (-1, -0.24))):
        a = TAU * t + (0 if i in (0, 3) else np.pi)
        step, up = np.sin(a), max(0, np.cos(a))
        hip = np.array([x * 0.17, 0.27, z])
        foot = np.array([x * 0.30, 0.035 + 0.06 * up, z + 0.03 + 0.10 * step])
        knee = (hip + foot) / 2 + [x * 0.085, 0.07, -0.02]
        m.add(S.tube([hip, (hip + knee) / 2 + [0, 0.02, 0], knee, (knee + foot) / 2, foot], [0.085, 0.082, 0.060, 0.045, 0.050], 10), "hydra")
        for k in (-1, 0, 1):
            m.add(S.tube([foot, foot + [k * 0.035, -0.005, 0.055], foot + [k * 0.05, -0.028, 0.095]], [0.030, 0.022, 0.002], 6), "bone")
    # The first five necks are always there; the others grow when heads fall.
    fan = [0.0, -0.62, 0.62, -1.15, 1.15, -0.30, 0.30, -0.90, 0.90, 0.02]
    for i in range(HYDRA_NECKS):
        a = fan[i]
        high = [0.92, 0.80, 0.80, 0.58, 0.58, 0.62, 0.62, 0.95, 0.95, 1.12][i]
        reach = [0.34, 0.32, 0.32, 0.34, 0.34, 0.52, 0.52, 0.16, 0.16, 0.10][i]
        root = np.array([np.sin(a) * 0.13, 0.40, 0.20 + np.cos(a) * 0.05 - 0.07 * (i > 6)])
        q = np.linspace(0, 1, 20)
        sway = wave(t, i * 0.37)
        nod = wave(t, i * 0.37 + 0.25)
        side = np.sin(a) * reach * 1.25
        path = np.stack([root[0] + side * q ** 0.8 + 0.06 * sway * q, root[1] + (high - 0.40) * (1.12 * np.sin(q * 1.75)) + 0.03 * nod * q, root[2] + reach * (0.9 * q ** 2.2 + 0.35 * np.sin(q * np.pi) * -1 + 0.25 * q)], 1)
        neck(m, path, scales(path, np.interp(q, [0, 0.25, 1], [0.095, 0.070, 0.052])), "hydra", tag=i + 1)
        look = unit(np.array([np.sin(a) * 0.55 + 0.12 * sway, -0.22 + 0.10 * nod, 1.0]))
        serpent_head(m, path[-1] + look * 0.02, look, 0.86 if i < 5 else 0.74, "hydra", 0.38 + 0.16 * nod, True, tag=i + 1)


ALL = {"satyr": satyr, "ant": ant, "hoplite": hoplite, "harpy": harpy, "centaur": centaur, "siren": siren, "cyclops": cyclops, "snake": snake, "minotaur": G.minotaur, "medusa": medusa, "hydra": hydra}
