"""Builds the figures and scenery of the art studies as .glb files.

    pip install bpy==5.3.1 numpy
    MPFB2_DATA=<folder with 3dobjs, targets, rigs> python art/build_models.py assets/models [name ...]

The body data comes from MakeHuman (CC0); the PyPI package `anny` ships it in anny/data/mpfb2.
Vertex colour R holds baked ambient occlusion, G holds edge wear (0.5 is flat).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
import numpy as np  # noqa: E402

import figures  # noqa: E402
import scenery  # noqa: E402

MODELS = {
    **{n: getattr(scenery, n) for n in ("zeus", "poseidon", "artemis", "boreas", "hephaestus", "athena", "gate", "pandora", "cypress", "grass", "ruin", "lavaball")},
    **{f"hoplite{i}": (lambda m, i=i: figures.hoplite(m, i)) for i in range(3)},
    "minotaur": figures.minotaur,
    **{f"column{i}": (lambda m, i=i: scenery.column(m, i)) for i in range(3)},
    **{f"olive{i}": (lambda m, i=i: scenery.olive(m, i)) for i in range(2)},
    **{f"rock{i}": (lambda m, i=i: scenery.rock(m, i)) for i in range(3)},
    **{f"tile{i}": (lambda m, i=i: scenery.tile(m, i)) for i in range(6)},
}


class Model:
    def __init__(self):
        self.parts = []

    def mark(self):
        return len(self.parts)

    def shift(self, since, offset, scale=1.0):
        for p in self.parts[since:]:
            p["v"] = p["v"] * scale + np.asarray(offset)
            if p["puff"]:
                c, s, mid = p["puff"]
                p["puff"] = (np.asarray(c) * scale + np.asarray(offset), s * scale, mid)

    def add(self, shape, role, flat=False, thick=0.0, puff=None):
        v, f = shape
        used = sorted({i for q in f for i in q})
        remap = {o: n for n, o in enumerate(used)}
        self.parts.append({"v": np.asarray(v, float)[used], "f": [[remap[i] for i in q] for q in f], "role": role, "flat": flat, "thick": thick, "puff": puff})

    @staticmethod
    def join(shapes):
        v, f, n = [], [], 0
        for sv, sf in shapes:
            v.append(np.asarray(sv, float))
            f += [[i + n for i in q] for q in sf]
            n += len(sv)
        return np.concatenate(v), f

    def fuse(self, shapes, voxel, relax=2):
        """Melts overlapping shapes into one skin."""
        obj = to_object("fuse", *self.join(shapes))
        remesh = obj.modifiers.new("r", "REMESH")
        remesh.mode = "VOXEL"
        remesh.voxel_size = voxel
        if relax:
            s = obj.modifiers.new("s", "SMOOTH")
            s.iterations = relax
            s.factor = 0.5
        out = evaluated(obj)
        bpy.data.objects.remove(obj)
        return out

    @staticmethod
    def sphere(levels):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=levels, radius=1.0)
        obj = bpy.context.object
        v = np.array([x.co[:] for x in obj.data.vertices])
        f = [list(p.vertices) for p in obj.data.polygons]
        bpy.data.objects.remove(obj)
        return v, f


def to_object(name, v, f):
    # Y up here, Z up in Blender.
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in v], [], f)
    mesh.validate()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def evaluated(obj):
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = obj.evaluated_get(deps).to_mesh()
    v = np.array([x.co[:] for x in mesh.vertices])
    f = [list(p.vertices) for p in mesh.polygons]
    return np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), f


def curvature(v, edges, normals):
    d = v[edges[:, 1]] - v[edges[:, 0]]
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    total, count = np.zeros(len(v)), np.zeros(len(v))
    np.add.at(total, edges[:, 0], (d * normals[edges[:, 0]]).sum(1))
    np.add.at(total, edges[:, 1], (-d * normals[edges[:, 1]]).sum(1))
    np.add.at(count, edges.ravel(), 1)
    return np.clip(0.5 - total / np.maximum(count, 1) * 0.9, 0, 1)


def build(name, folder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = Model()
    MODELS[name](model)
    objects = []
    for p in model.parts:
        obj = to_object(p["role"], p["v"], p["f"])
        mat = bpy.data.materials.get(p["role"]) or bpy.data.materials.new(p["role"])
        obj.data.materials.append(mat)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        if not p["puff"]:
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.mesh.normals_make_consistent(inside=False)
            bpy.ops.object.mode_set(mode="OBJECT")
        if p["thick"]:
            solid = obj.modifiers.new("t", "SOLIDIFY")
            solid.thickness = p["thick"]
            solid.offset = 0.0
            bpy.ops.object.modifier_apply(modifier="t")
        obj.data.polygons.foreach_set("use_smooth", [True] * len(obj.data.polygons))
        obj.data.set_sharp_from_angle(angle=np.radians(28 if p["flat"] else 62))
        if p["puff"]:
            # Leaves are lit like a soft round crown.
            c, spread, _ = p["puff"]
            v = p["v"]
            near = np.array([np.linalg.norm(c - x, axis=1).argmin() for x in v])
            whole = v - np.mean(c, axis=0)
            n = (v - c[near]) / spread + 0.8 * whole / np.abs(whole).max()
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
            obj.data.normals_split_custom_set_from_vertices([(x, -z, y) for x, y, z in n])
        objects.append(obj)
        obj.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = obj.data.name = name
    mesh = obj.data

    v = np.array([x.co[:] for x in mesh.vertices])
    normals = np.array([x.normal[:] for x in mesh.vertices])
    edges = np.array([e.vertices[:] for e in mesh.edges])
    wear = curvature(v, edges, normals)

    mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    mesh.color_attributes.active_color_index = 0
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.world = bpy.data.worlds.new("w")
    scene.world.light_settings.distance = 0.6 if name not in ("gate", "ruin") else 1.5
    scene.render.bake.target = "VERTEX_COLORS"
    bpy.ops.object.bake(type="AO")
    data = np.empty(len(v) * 4)
    mesh.color_attributes[0].data.foreach_get("color", data)
    data = data.reshape(-1, 4)
    data[:, 1] = wear
    data[:, 2] = 0.0
    data[:, 3] = 1.0
    mesh.color_attributes[0].data.foreach_set("color", data.ravel())
    path = os.path.join(folder, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_animations=False, export_texcoords=False)
    tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
    print(f"{name}: {tris} triangles, {os.path.getsize(path) // 1024} KB", flush=True)


if __name__ == "__main__":
    target = os.path.abspath(sys.argv[1])
    os.makedirs(target, exist_ok=True)
    for model_name in sys.argv[2:] or MODELS:
        build(model_name, target)
