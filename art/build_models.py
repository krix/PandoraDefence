"""Builds all figures and scenery of the game.

    pip install bpy==5.3.1 numpy
    MPFB2_DATA=<folder with 3dobjs, targets, rigs> python art/build_models.py /tmp/raw [name ...]
    godot --headless -s art/pack_models.gd -- /tmp/raw

The body data comes from MakeHuman (CC0); the PyPI package `anny` ships it in anny/data/mpfb2.
Vertex colour: R baked occlusion, G edge wear (0.5 is flat), B role / 63, A tag / 15 (hydra necks).
Animated models store the movement of every vertex per frame, so the game plays them on the GPU.
"""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402  (has to come before bmesh)
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import figures  # noqa: E402
import foes  # noqa: E402
import scenery  # noqa: E402

# Order matters: the shader looks colours up by index (scripts/looks.gd).
ROLES = ["marble", "tile", "skin", "cloth", "cloth2", "hair", "wing", "gold", "bronze", "wood", "bone", "dark", "rock", "leaf", "cypress", "grass",
         "lacquer", "black", "ice", "water", "glow", "eye", "foe_eye", "portal", "hope", "lava", "foe_cloth", "crest", "beast", "fur", "satyr", "cyclops",
         "eyeball", "siren", "siren_cloth", "siren_hair", "harpy", "feather", "horse", "ant", "hydra", "fin", "throat", "medusa", "medusa_tail", "gaze"]

STATIC = {
    **{n: getattr(scenery, n) for n in ("gate", "pandora", "cypress", "grass", "ruin", "lavaball", "dress_poseidon", "dress_boreas", "dress_hephaestus", "anvil", "halo_a", "halo_b", "shrine", "rubble")},
    **{f"base{i}": (lambda m, i=i: scenery.base(m, i)) for i in (1, 2, 3)},
    **{f"column{i}": (lambda m, i=i: scenery.column(m, i)) for i in range(2)},
    **{f"olive{i}": (lambda m, i=i: scenery.olive(m, i)) for i in range(2)},
    **{f"boulders{i}": (lambda m, i=i: scenery.boulders(m, i)) for i in range(2)},
    **{f"rock{i}": (lambda m, i=i: scenery.rock(m, i)) for i in range(3)},
    **{f"tile{i}": (lambda m, i=i: scenery.tile(m, i)) for i in range(6)},
}
# name: triangles to keep, frames
FOES = {"satyr": (13000, 16), "ant": (3200, 12), "hoplite": (13000, 16), "harpy": (13000, 16), "centaur": (15000, 16), "siren": (14000, 16), "cyclops": (17000, 16),
        "snake": (5000, 16), "minotaur": (36000, 20), "medusa": (38000, 20), "hydra": (60000, 24)}
# Strike of the gods: slow wind-up is left out, the blow comes at once and eases back.
BLOW = [0.0, 0.55, 1.0, 1.0, 0.92, 0.78, 0.60, 0.42, 0.26, 0.13, 0.04, 0.0]
GODS = {g: 30000 for g in ("zeus", "poseidon", "artemis", "boreas", "hephaestus", "athena")}


class Model:
    fused = {}

    def __init__(self):
        self.parts = []
        self.calls = 0

    def mark(self):
        return len(self.parts)

    def shift(self, since, offset, scale=1.0):
        for p in self.parts[since:]:
            p["v"] = p["v"] * scale + np.asarray(offset)
            if p["puff"]:
                c, s, mid = p["puff"]
                p["puff"] = (np.asarray(c) * scale + np.asarray(offset), s * scale, mid)

    def add(self, shape, role, flat=False, thick=0.0, puff=None, tag=0):
        v, f = shape
        used = sorted({i for q in f for i in q})
        remap = {o: n for n, o in enumerate(used)}
        v = np.asarray(v, float)[used]
        f = [[remap[i] for i in q] for q in f]
        if thick:
            v, f = thicken(v, f, thick)
        self.parts.append({"v": v, "f": f, "role": role, "flat": flat, "puff": puff, "tag": tag})

    @staticmethod
    def join(shapes):
        v, f, n = [], [], 0
        for sv, sf in shapes:
            v.append(np.asarray(sv, float))
            f += [[i + n for i in q] for q in sf]
            n += len(sv)
        return np.concatenate(v), f

    def fuse(self, shapes, voxel, relax=2):
        """Melts overlapping shapes into one skin. Call it with rigid shapes only: later frames reuse the first result."""
        self.calls += 1
        if self.calls not in Model.fused:
            obj = to_object("fuse", *self.join(shapes))
            remesh = obj.modifiers.new("r", "REMESH")
            remesh.mode = "VOXEL"
            remesh.voxel_size = voxel
            if relax:
                s = obj.modifiers.new("s", "SMOOTH")
                s.iterations = relax
                s.factor = 0.5
            Model.fused[self.calls] = evaluated(obj)
            bpy.data.objects.remove(obj)
        v, f = Model.fused[self.calls]
        return v.copy(), f

    @staticmethod
    def sphere(levels):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=levels, radius=1.0)
        obj = bpy.context.object
        v = np.array([x.co[:] for x in obj.data.vertices])
        f = [list(p.vertices) for p in obj.data.polygons]
        bpy.data.objects.remove(obj)
        return v, f


def triangles(f):
    return np.array([[q[0], q[i], q[i + 1]] for q in f for i in range(1, len(q) - 1)])


def vertex_normals(v, tri):
    n = np.zeros_like(v)
    a, b, c = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
    fn = np.cross(b - a, c - a)
    for i in range(3):
        np.add.at(n, tri[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def thicken(v, f, thick):
    n = vertex_normals(v, triangles(f)) * thick / 2
    k = len(v)
    edges = {}
    for q in f:
        for i in range(len(q)):
            edges[(q[i], q[(i + 1) % len(q)])] = True
    rim = [[b, a, a + k, b + k] for a, b in edges if (b, a) not in edges]
    return np.concatenate([v + n, v - n]), f + [[i + k for i in q[::-1]] for q in f] + rim


def to_object(name, v, f):
    # Y up here, Z up in Blender.
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in v], [], f)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def evaluated(obj):
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = obj.evaluated_get(deps).to_mesh()
    v = np.array([x.co[:] for x in mesh.vertices])
    f = [list(p.vertices) for p in mesh.polygons]
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), f


def wear(v, tri):
    n = vertex_normals(v, tri)
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    d = v[e[:, 1]] - v[e[:, 0]]
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    total, count = np.zeros(len(v)), np.zeros(len(v))
    np.add.at(total, e[:, 0], (d * n[e[:, 0]]).sum(1))
    np.add.at(total, e[:, 1], (-d * n[e[:, 1]]).sum(1))
    np.add.at(count, e.ravel(), 1)
    return np.clip(0.5 - total / np.maximum(count, 1) * 0.9, 0, 1)


def prepare(part, ratio):
    """Fixes the winding, thins the mesh out and splits hard edges.

    Returns triangles plus, for each new vertex, three source vertices and their weights,
    so that every other frame can be carried over to the same triangles.
    """
    v = part["v"]
    obj = to_object("p", v, part["f"])
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    if not part["puff"]:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    source = np.array([p.vertices[:] for p in obj.data.polygons])
    part["wear"] = wear(v, source)
    if ratio < 0.98 and len(source) > 60 and not part["puff"]:
        deci = obj.modifiers.new("d", "DECIMATE")
        deci.ratio = max(ratio, 40 / len(source))
        deps = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(deps))
        bm.free()
        bm = bmesh.new()
        bm.from_mesh(mesh)
    if not part["puff"]:
        limit = np.radians(28 if part["flat"] else 62)
        hard = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > limit]
        bmesh.ops.split_edges(bm, edges=hard)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    new = np.array([(x.co[0], x.co[2], -x.co[1]) for x in bm.verts])
    tri = np.array([[x.index for x in f.verts] for f in bm.faces])
    bm.free()
    bpy.data.objects.remove(obj)
    # Where does every new vertex sit on the old surface?
    tree = BVHTree.FromPolygons([tuple(x) for x in v], [tuple(int(i) for i in t) for t in source])
    ids, weights = np.zeros((len(new), 3), int), np.zeros((len(new), 3))
    for i, p in enumerate(new):
        k = tree.find_nearest(tuple(p))[2]
        a, b, c = v[source[k]]
        e1, e2, d = b - a, c - a, p - a
        g11, g12, g22, r1, r2 = e1 @ e1, e1 @ e2, e2 @ e2, e1 @ d, e2 @ d
        det = g11 * g22 - g12 * g12
        s, t = ((g22 * r1 - g12 * r2) / det, (g11 * r2 - g12 * r1) / det) if det > 1e-18 else (0.0, 0.0)
        w = np.clip([1 - s - t, s, t], 0, 1)
        ids[i], weights[i] = source[k], w / w.sum()
    return tri, ids, weights


def occlusion(v, n, tri, reach, rays=40):
    """Baked ambient occlusion through Cycles."""
    obj = to_object("ao", v, tri.tolist())
    mesh = obj.data
    mesh.shade_smooth()
    mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    mesh.color_attributes.active_color_index = 0
    obj.data.materials.append(bpy.data.materials.new("m"))
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = rays
    if scene.world is None:
        scene.world = bpy.data.worlds.new("w")
    scene.world.light_settings.distance = reach
    scene.render.bake.target = "VERTEX_COLORS"
    for o in bpy.data.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.bake(type="AO")
    data = np.empty(len(v) * 4)
    mesh.color_attributes[0].data.foreach_get("color", data)
    bpy.data.objects.remove(obj)
    return data.reshape(-1, 4)[:, 0]


def build(name, folder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    Model.fused = {}
    goal, frames = 10 ** 9, []
    if name in FOES:
        goal, count = FOES[name]
        for i in range(count):
            frames.append(Model())
            foes.ALL[name](frames[-1], i / count)
    elif name in GODS:
        goal = GODS[name]
        for k in BLOW:
            frames.append(Model())
            getattr(figures, name)(frames[-1], k)
    else:
        frames.append(Model())
        STATIC[name](frames[-1])
    first = frames[0].parts
    total = sum(len(triangles(p["f"])) for p in first)
    tri, vert, norm, color, offset = [], [[] for _ in frames], [], [], 0
    for i, part in enumerate(first):
        t, ids, w = prepare(part, goal / total)
        for k, frame in enumerate(frames):
            vert[k].append((frame.parts[i]["v"][ids] * w[:, :, None]).sum(1))
        role = np.full(len(ids), ROLES.index(part["role"]) / 63)
        color.append(np.stack([role * 0, (part["wear"][ids] * w).sum(1), role, role * 0 + part["tag"] / 15], 1))
        tri.append(t + offset)
        part["start"] = offset
        offset += len(ids)
    tri = np.concatenate(tri)
    vert = [np.concatenate(v) for v in vert]
    color = np.concatenate(color)
    norms = [vertex_normals(v, tri) for v in vert]
    for part in first:
        at, size = part["start"], len(part["v"])
        if part["puff"]:
            # Leaves are lit like a soft round crown.
            c, spread, _ = part["puff"]
            v = vert[0][at:at + size]
            near = np.array([np.linalg.norm(c - x, axis=1).argmin() for x in v])
            whole = v - np.mean(c, axis=0)
            n = (v - c[near]) / spread + 0.8 * whole / np.abs(whole).max()
            norms[0][at:at + size] = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
    color[:, 0] = occlusion(vert[0], norms[0], tri, 1.5 if name in ("gate", "ruin") else 0.45)
    head = json.dumps({"vertices": len(vert[0]), "triangles": len(tri), "frames": len(frames)}).encode()
    with open(os.path.join(folder, name + ".raw"), "wb") as out:
        out.write(struct.pack("<I", len(head)) + head)
        out.write(tri[:, ::-1].astype("<i4").tobytes())  # Godot winds clockwise
        out.write(color.astype("<f4").tobytes())
        for v, n in zip(vert, norms):
            out.write(v.astype("<f4").tobytes() + n.astype("<f4").tobytes())
    print(f"{name}: {len(tri)} triangles (from {total}), {len(vert[0])} vertices, {len(frames)} frames", flush=True)


if __name__ == "__main__":
    target = os.path.abspath(sys.argv[1])
    os.makedirs(target, exist_ok=True)
    for model_name in sys.argv[2:] or [*STATIC, *FOES, *GODS]:
        build(model_name, target)
