"""Posed human figures from the MakeHuman base mesh (CC0), without any add-on.

Coordinates here are Y up, facing +Z, and a standing person is about 1.0 tall.
"""
import gzip
import json
import os

import numpy as np

DATA = os.environ.get("MPFB2_DATA", "")


def _groups(raw):
    return {k: np.concatenate([np.arange(a, b + 1) for a, b in v]) for k, v in raw.items()}


class Base:
    _cache = None

    def __init__(self):
        verts, faces, names, current = [], [], [], ""
        joints = {}
        for line in open(f"{DATA}/3dobjs/base.obj"):
            part = line.split()
            if not part:
                continue
            if part[0] == "v":
                verts.append([float(x) for x in part[1:4]])
            elif part[0] == "g":
                current = part[1]
            elif part[0] == "f":
                idx = [int(p.split("/")[0]) - 1 for p in part[1:]]
                if current.startswith("joint-"):
                    joints.setdefault(current, set()).update(idx)
                faces.append(idx)
                names.append(current)
        self.verts = np.array(verts)
        self.body_faces = [f for f, n in zip(faces, names) if n == "body"]
        self.joints = {k: sorted(v) for k, v in joints.items()}
        self.groups = _groups(json.load(open(f"{DATA}/mesh_metadata/basemesh_vertex_groups.json")))
        self.rig = json.load(open(f"{DATA}/rigs/standard/rig.game_engine.json"))
        weights = json.load(open(f"{DATA}/rigs/standard/weights.game_engine.json"))["weights"]
        self.bones = []
        todo = [b for b in self.rig if b != "Root"]
        while todo:
            for b in list(todo):
                parent = self.rig[b]["parent"]
                if parent in self.bones or parent in ("Root", ""):
                    self.bones.append(b)
                    todo.remove(b)
        self.index = {b: i for i, b in enumerate(self.bones)}
        w = np.zeros((len(verts), len(self.bones)))
        for b, entries in weights.items():
            if b in self.index:
                for v, x in entries:
                    w[int(v), self.index[b]] = x
        total = w.sum(1, keepdims=True)
        self.weights = np.where(total > 0, w / np.maximum(total, 1e-9), 0)

    @classmethod
    def get(cls):
        cls._cache = cls._cache or cls()
        return cls._cache

    def target(self, verts, path, amount):
        for line in gzip.open(f"{DATA}/targets/{path}.target.gz", "rt"):
            p = line.split()
            if len(p) == 4 and p[0][0] != "#":
                verts[int(p[0])] += amount * np.array([float(x) for x in p[1:]])


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def axis_angle(axis, angle):
    x, y, z = unit(axis)
    c, s = np.cos(angle), np.sin(angle)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * k + (1 - c) * k @ k


def between(a, b):
    a, b = unit(a), unit(b)
    axis = np.cross(a, b)
    if np.linalg.norm(axis) < 1e-6:
        return np.eye(3) if a @ b > 0 else axis_angle([0, 1, 0.01], np.pi)
    return axis_angle(axis, np.arctan2(np.linalg.norm(axis), a @ b))


class Figure:
    _shapes = {}

    """aims: bone -> world direction. turns: bone -> list of (axis, degrees). fists: hands to close."""

    def __init__(self, female=False, muscle=1.0, extra=(), aims=None, turns=None, fists="lr", curl=1.0, blow=None, verts=None):
        base = Base.get()
        self.base = base
        key = (female, muscle, tuple(extra))
        if key not in Figure._shapes:
            Figure._shapes[key] = self._shape(*key)
        v = Figure._shapes[key]
        self.rest = v
        self.head_pos, self.tail_pos = {}, {}
        for b in base.bones:
            spec = base.rig[b]
            for end, store in (("head", self.head_pos), ("tail", self.tail_pos)):
                store[b] = v[base.joints[spec[end]["cube_name"]]].mean(0)
        aims, turns = dict(aims or {}), dict(turns or {})
        if blow:
            k, goal, twists = blow
            for b, d in goal.items():
                aims[b] = unit(aims[b]) * (1 - k) + unit(d) * k
            for b, deg in twists.items():
                turns[b] = turns.get(b, []) + [([0, 1, 0], deg * k)]
        self._pose(aims, turns, fists, curl)

    @staticmethod
    def _shape(female, muscle, extra):
        base = Base.get()
        v = base.verts.copy()
        sex = "female" if female else "male"
        base.target(v, f"macrodetails/caucasian-{sex}-young", 1.0)
        base.target(v, f"macrodetails/universal-{sex}-young-maxmuscle-averageweight", muscle)
        base.target(v, f"macrodetails/universal-{sex}-young-averagemuscle-averageweight", 1 - muscle)
        base.target(v, f"macrodetails/proportions/{sex}-young-maxmuscle-averageweight-idealproportions", 0.8)
        for path, amount in extra:
            base.target(v, path, amount)
        body = base.groups["body"]
        low, high = v[body, 1].min(), v[body, 1].max()
        v[:, 1] -= low
        v /= high - low
        return v

    def _pose(self, aims, turns, fists, curl):
        base = self.base
        self.rot, self.pos = {}, {}
        for b in base.bones:
            parent = base.rig[b]["parent"]
            if parent in self.rot:
                r = self.rot[parent]
                p = self.pos[parent] + r @ (self.head_pos[b] - self.head_pos[parent])
            else:
                r, p = np.eye(3), self.head_pos[b].copy()
            rest_dir = self.tail_pos[b] - self.head_pos[b]
            for axis, deg in turns.get(b, []):
                r = axis_angle(axis, np.radians(deg)) @ r
            if b in aims:
                r = between(r @ rest_dir, aims[b]) @ r
            side = b[-1]
            finger = b.split("_")[0]
            if side in fists and finger in ("index", "middle", "ring", "pinky"):
                across = self.head_pos[f"pinky_01_{side}"] - self.head_pos[f"index_01_{side}"]
                hinge = unit(across) * (1 if side == "l" else -1)
                joint = int(b.split("_")[1])
                bend = {1: 62, 2: 85, 3: 55}[joint] * curl
                # The hinge sign that brings the finger towards the thumb is the closing one.
                thumb = self.tail_pos[f"thumb_03_{side}"] - self.head_pos[f"index_01_{side}"]
                test = axis_angle(hinge, 0.5) @ rest_dir
                if test @ thumb < axis_angle(-hinge, 0.5) @ rest_dir @ thumb:
                    hinge = -hinge
                r = r @ axis_angle(hinge, np.radians(bend))
            self.rot[b], self.pos[b] = r, p
        mats = np.stack([self.rot[b] for b in base.bones])
        offs = np.stack([self.pos[b] - self.rot[b] @ self.head_pos[b] for b in base.bones])
        self._mats, self._offs = mats, offs
        self.verts = self.skin(self.rest, base.weights)

    def skin(self, points, weights):
        moved = np.einsum("bij,vj->vbi", self._mats, points) + self._offs[None]
        return np.einsum("vb,vbi->vi", weights, moved)

    def blend(self, points, spec):
        """Skins own geometry. spec: bone -> weight per point."""
        w = np.zeros((len(points), len(self.base.bones)))
        for b, x in spec.items():
            w[:, self.base.index[b]] = x
        return self.skin(np.asarray(points), w / w.sum(1, keepdims=True))

    def ground(self):
        """Lowest point of the feet, so that figures can stand on the floor."""
        return self.verts[self.base.groups["body"], 1].min()

    def grip(self, side):
        """Middle of the closed hand."""
        k = [f"{f}_{i}_{side}" for f in ("index", "middle", "ring", "pinky") for i in ("01", "02", "03")]
        return np.mean([self.pos[b] for b in k], axis=0)

    def weight(self, *bones):
        return self.base.weights[:, [self.base.index[b] for b in bones]].sum(1)

    def faces(self, keep=None):
        f = self.base.body_faces
        return f if keep is None else [q for q in f if all(keep[i] for i in q)]

    def normals(self, verts):
        n = np.zeros_like(verts)
        f = np.array([q if len(q) == 4 else [*q, q[-1]] for q in self.base.body_faces])
        a, b, c, d = (verts[f[:, i]] for i in range(4))
        fn = np.cross(c - a, d - b)
        for i in range(4):
            np.add.at(n, f[:, i], fn)
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
