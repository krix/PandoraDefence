"""Renders the app icon: Pandora's box, a thunderbolt breaking out of it, storm behind.

    pip install bpy==5.3.1 numpy pillow
    python art/icon.py /tmp/icon.png [size] [samples]
    python tools/make_icons.py /tmp/icon.png

The picture fills the whole square. Everything important lies inside the middle circle of 80 %,
because Android cuts its own shape out of it.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

W, D, H = 1.06, 0.66, 0.92  # half width, half depth, height of the box
OPEN = math.radians(66)


def material(name, color, metallic=0.0, rough=0.4, coat=0.0, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.08
    if glow:
        p.inputs["Emission Color"].default_value = (*color, 1)
        p.inputs["Emission Strength"].default_value = glow
    return m


def noise(m, scale, detail, stops, coords="Object", distortion=0.0):
    """Noise texture through a colour ramp; returns the ramp node."""
    t = m.node_tree
    c = t.nodes.new("ShaderNodeTexCoord")
    n = t.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    n.inputs["Distortion"].default_value = distortion
    r = t.nodes.new("ShaderNodeValToRGB")
    while len(r.color_ramp.elements) < len(stops):
        r.color_ramp.elements.new(0.5)
    for e, (at, color) in zip(r.color_ramp.elements, stops):
        e.position = at
        e.color = (*color, 1)
    t.links.new(c.outputs[coords], n.inputs["Vector"])
    t.links.new(n.outputs[0], r.inputs[0])
    return r


def bump(m, ramp, strength, distance=0.02):
    t = m.node_tree
    b = t.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = distance
    t.links.new(ramp.outputs[0], b.inputs["Height"])
    t.links.new(b.outputs[0], t.nodes["Principled BSDF"].inputs["Normal"])


def materials():
    gold = material("gold", (1.0, 0.52, 0.14), 1.0, 0.24)
    r = noise(gold, 7, 8, [(0.35, (0.17,) * 3), (0.7, (0.32,) * 3)])
    gold.node_tree.links.new(r.outputs[0], gold.node_tree.nodes["Principled BSDF"].inputs["Roughness"])
    bump(gold, r, 0.12)
    lacquer = material("lacquer", (0.30, 0.008, 0.012), 0.0, 0.34, 1.0)
    r = noise(lacquer, 3, 6, [(0.3, (0.16, 0.003, 0.008)), (0.7, (0.42, 0.014, 0.014))])
    lacquer.node_tree.links.new(r.outputs[0], lacquer.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    marble = material("marble", (0.7, 0.68, 0.64), 0.0, 0.3)
    r = noise(marble, 0.8, 7, [(0.40, (0.74, 0.71, 0.66)), (0.475, (0.62, 0.59, 0.55)), (0.50, (0.36, 0.34, 0.34)), (0.525, (0.64, 0.61, 0.57)), (0.62, (0.80, 0.77, 0.72))],
              distortion=0.7)
    marble.node_tree.links.new(r.outputs[0], marble.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    return {"gold": gold, "lacquer": lacquer, "marble": marble,
            "inside": material("inside", (0.80, 0.36, 0.07), 1.0, 0.36),
            "dark": material("dark", (0.018, 0.012, 0.016), 0.0, 0.3, 0.6),
            "hope": material("hope", (1.0, 0.46, 0.07), glow=1.5),
            "bolt": material("bolt", (1.0, 0.42, 0.03), 0.0, 0.25, glow=1.0),
            "core": material("core", (1.0, 0.80, 0.38), glow=1.35)}


def mesh(name, v, f, mat, bevel=0.0, smooth=False, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in v], [], f)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(mat)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 4
        b.limit_method = "ANGLE"
        b.harden_normals = True
    if smooth or bevel:
        me.shade_smooth()
    if parent:
        o.parent = parent
    return o


def box(center, size, mat, bevel=0.02, parent=None):
    v = [[c + s * k / 2 for c, s, k in zip(center, size, (i, j, l))] for i in (-1, 1) for j in (-1, 1) for l in (-1, 1)]
    return mesh("box", v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], mat, bevel, parent=parent)


def ball(center, radius, mat, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=radius, location=center)
    o = bpy.context.object
    o.data.shade_smooth()
    o.data.materials.append(mat)
    o.parent = parent
    return o


def prism(outline, depth, mat, place, bevel=0.0):
    """A flat outline (x, z) with thickness, facing the viewer. Any simple shape works."""
    n = len(outline)
    v = [(x, y, z) for y in (-depth / 2, depth / 2) for x, z in outline]
    f = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)]
    o = mesh("prism", v, f, mat, bevel)
    o.location = place
    return o


def wire(points, radius, mat, parent=None, radii=None):
    c = bpy.data.curves.new("wire", "CURVE")
    c.dimensions = "3D"
    c.bevel_depth = radius
    c.bevel_resolution = 5
    s = c.splines.new("POLY")
    s.points.add(len(points) - 1)
    for i, p in enumerate(points):
        s.points[i].co = (*p, 1)
        s.points[i].radius = radii[i] if radii else 1
    c.materials.append(mat)
    o = bpy.data.objects.new("wire", c)
    bpy.context.collection.objects.link(o)
    o.parent = parent
    return o


def meander(x0, x1, z, size, count, y, mat):
    """Greek key along the front."""
    step = (x1 - x0) / count
    t = size * 0.17
    unit = [(0, 0), (0, 1), (0.78, 1), (0.78, 0.33), (0.40, 0.33), (0.40, 0.62)]
    for i in range(count):
        p = [(x0 + (i + a * 0.98) * step, z + b * size) for a, b in unit]
        for (ax, az), (bx, bz) in zip(p, p[1:]):
            box(((ax + bx) / 2, y, (az + bz) / 2), (abs(bx - ax) + t, 0.035, abs(bz - az) + t), mat, 0.006)
    box(((x0 + x1) / 2, y, z), (x1 - x0 + t, 0.035, t), mat, 0.006)


def chest(m):
    gold, red = m["gold"], m["lacquer"]
    t = 0.09
    for y in (-D + t / 2, D - t / 2):
        box((0, y, H / 2), (2 * W, t, H), red)
    for x in (-W + t / 2, W - t / 2):
        box((x, 0, H / 2), (t, 2 * D, H), red)
    box((0, 0, 0.05), (2 * W, 2 * D, 0.1), red)
    box((0, 0, H - 0.17), (2 * W - 0.18, 2 * D - 0.18, 0.02), m["hope"], 0)
    # Rims: open frames, so the light can get out.
    for z, h, out in ((0.06, 0.15, 0.07), (H - 0.03, 0.11, 0.06)):
        for s in (-1, 1):
            box((0, s * (D + out / 2 - 0.05), z), (2 * W + 2 * out, 0.10 + out, h), gold, 0.025)
            box((s * (W + out / 2 - 0.05), 0, z), (0.10 + out, 2 * D + 2 * out, h), gold, 0.025)
    for x in (-W, W):
        for y in (-D, D):
            box((x, y, H / 2), (0.17, 0.17, H), gold, 0.03)
            ball((x, y, -0.05), 0.13, gold)
    # Front: dark band with the Greek key, medallion in the middle.
    box((0, -D - 0.005, 0.235), (2 * W - 0.17, 0.03, 0.22), m["dark"], 0.004)
    meander(-W + 0.12, W - 0.12, 0.16, 0.15, 12, -D - 0.025, gold)
    box((0, -D - 0.01, 0.365), (2 * W - 0.17, 0.05, 0.04), gold, 0.012)
    for i in range(6):
        y = -D + 0.22 + i * (2 * D - 0.44) / 5
        ball((W + 0.01, y, 0.235), 0.045, gold)
    at = Vector((0, -D - 0.03, 0.585))
    for r, y, mat in ((0.27, 0.0, gold), (0.225, -0.03, m["dark"])):
        bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=r, depth=0.07, location=at + Vector((0, y, 0)), rotation=(math.pi / 2, 0, 0))
        o = bpy.context.object
        o.data.materials.append(mat)
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = 0.018, 4, "ANGLE"
        o.data.shade_smooth()
        b.harden_normals = True
    star = []
    for i in range(24):
        a, r = i * math.pi / 12, 0.205 if i % 2 == 0 else 0.10
        star.append((math.sin(a) * r, math.cos(a) * r))
    prism(star, 0.05, gold, at + Vector((0, -0.07, 0)), 0.01)
    ball(at + Vector((0, -0.085, 0)), 0.075, m["hope"])
    for x in (-0.62, 0.62):
        box((x, -D - 0.012, 0.63), (0.10, 0.05, 0.5), gold, 0.015)
        for z in (0.47, 0.78):
            ball((x, -D - 0.035, z), 0.032, gold)


def lid(m):
    hinge = bpy.data.objects.new("hinge", None)
    bpy.context.collection.objects.link(hinge)
    hinge.location = (0, D, H + 0.03)
    hinge.rotation_euler = (-OPEN, 0, 0)
    rise = 0.52
    angles = np.linspace(0, math.pi, 49)

    def arch(x, k=1.0):
        return [(x, -D - math.cos(a) * D * k, math.sin(a) * rise * k) for a in angles]

    n = len(angles)
    for mat, k in ((m["lacquer"], 1.0), (m["inside"], 0.93)):
        v = arch(-W, k) + arch(W, k)
        mesh("vault", v, [[i, i + 1, i + 1 + n, i + n] for i in range(n - 1)], mat, smooth=True, parent=hinge)
    for x in (-W, W):
        v = arch(x - 0.03) + arch(x + 0.03)
        f = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, i + 1, i + 1 + n, i + n] for i in range(n - 1)]
        mesh("end", v, f, m["lacquer"], parent=hinge)
        wire(arch(x, 1.02), 0.075, m["gold"], hinge)
        wire(arch(x * 0.955, 0.80), 0.022, m["gold"], hinge)
    for x in (-0.62, 0, 0.62):
        wire(arch(x, 1.02), 0.05, m["gold"], hinge)
        wire(arch(x, 0.92), 0.035, m["gold"], hinge)
    box((0, -2 * D, 0), (2 * W + 0.15, 0.13, 0.12), m["gold"], 0.03, hinge)
    box((0, 0, 0), (2 * W + 0.15, 0.13, 0.12), m["gold"], 0.03, hinge)
    for s in (-1, 1):
        box((s * W, -D, 0), (0.15, 2 * D, 0.12), m["gold"], 0.03, hinge)


BOLT = [(0.16, 2.62), (-0.56, 1.44), (-0.10, 1.50), (-0.36, 0.66), (0.62, 1.82), (0.14, 1.75), (0.66, 2.62)]


def inset(outline, by):
    """Moves every edge of a clockwise or counter-clockwise outline inwards."""
    p = np.array(outline, float)
    d = np.roll(p, -1, 0) - p
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    area = np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
    n = np.stack([-d[:, 1], d[:, 0]], 1) * np.sign(area)
    out = []
    for i in range(len(p)):
        a, b = n[i - 1], n[i]
        out.append(p[i] + np.linalg.solve(np.array([a, b]), [by, by]))
    return out


def plinth(m):
    box((0, 0.1, -0.36), (3.3, 2.5, 0.40), m["marble"], 0.05)
    box((0, 0.1, -0.80), (4.6, 3.6, 0.5), m["marble"], 0.06)


def storm():
    """A wall of clouds, lit from the box and by the evening behind."""
    m = bpy.data.materials.new("storm")
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    ramp = noise(m, 0.42, 9, [(0.34, (0.002, 0.004, 0.016)), (0.50, (0.008, 0.020, 0.062)), (0.62, (0.030, 0.065, 0.15)), (0.78, (0.13, 0.20, 0.34))], distortion=0.25)
    coords = t.nodes.new("ShaderNodeTexCoord")
    far = t.nodes.new("ShaderNodeVectorMath")
    far.operation = "DISTANCE"
    far.inputs[1].default_value = (1.75, 6, 1.1)
    halo = t.nodes.new("ShaderNodeMapRange")
    halo.interpolation_type = "SMOOTHERSTEP"
    for i, x in enumerate((0.0, 5.0, 0.75, 0.0), 1):
        halo.inputs[i].default_value = x
    warm = t.nodes.new("ShaderNodeMix")
    warm.data_type, warm.blend_type = "RGBA", "ADD"
    warm.inputs[7].default_value = (0.62, 0.20, 0.05, 1)
    emit, out = t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeOutputMaterial")
    emit.inputs[1].default_value = 0.9
    t.links.new(coords.outputs["Object"], far.inputs[0])
    t.links.new(far.outputs["Value"], halo.inputs[0])
    t.links.new(halo.outputs[0], warm.inputs[0])
    t.links.new(ramp.outputs[0], warm.inputs[6])
    t.links.new(warm.outputs[2], emit.inputs[0])
    t.links.new(emit.outputs[0], out.inputs[0])
    mesh("storm", [(-14, 6, -9), (14, 6, -9), (14, 6, 13), (-14, 6, 13)], [[0, 1, 2, 3]], m)


def flash(a, b, seed, width, mat, branches=2):
    """A jagged line of lightning."""
    rng = np.random.default_rng(seed)
    p = [np.array(a, float), np.array(b, float)]
    size = np.linalg.norm(p[1] - p[0]) * 0.13
    for _ in range(5):
        q = [p[0]]
        for u, v in zip(p, p[1:]):
            q += [(u + v) / 2 + rng.normal(size=3) * size * (1, 0.2, 1), v]
        p, size = q, size * 0.52
    wire([tuple(x) for x in p], width, mat, radii=list(np.linspace(1, 0.35, len(p))))
    for k in range(branches):
        i = int(rng.integers(6, 22))
        end = p[i] + (np.array(b) - a) * 0.35 + rng.normal(size=3) * (0.8, 0.1, 0.3)
        flash(p[i], end, seed * 7 + k, width * 0.55, mat, 0)


def light(kind, at, target, energy, color, size=1.0):
    d = bpy.data.lights.new("light", kind)
    d.energy, d.color = energy, color
    if kind == "AREA":
        d.size = size
    elif kind == "POINT":
        d.shadow_soft_size = size
    o = bpy.data.objects.new("light", d)
    bpy.context.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    m = materials()
    chest(m)
    lid(m)
    plinth(m)
    storm()
    prism(BOLT, 0.20, m["bolt"], (0, -0.12, 0), 0.05)
    prism([tuple(p) for p in inset(BOLT, 0.075)], 0.04, m["core"], (0, -0.225, 0))
    arc = material("arc", (0.36, 0.66, 1.0), glow=2.2)
    for a, b, seed in (((-0.42, -0.1, 1.45), (-1.5, -0.6, 1.95), 3), ((0.45, -0.1, 1.6), (1.55, -0.5, 1.75), 8)):
        flash(a, b, seed, 0.014, arc, 1)
    far = material("far", (0.45, 0.68, 1.0), glow=1.6)
    flash((-1.9, 5.5, 5.5), (-1.2, 5.5, 0.0), 5, 0.035, far)
    flash((4.2, 5.5, 5.5), (4.5, 5.5, 0.2), 12, 0.03, far)
    light("AREA", (-4.0, -4.5, 4.5), (0, 0, 0.5), 430, (1.0, 0.74, 0.48), 2.2)  # evening sun
    light("AREA", (4.5, -1.5, 2.5), (0, 0, 0.5), 300, (0.35, 0.58, 1.0), 1.5)  # storm
    light("AREA", (0, -6, 0.8), (0, 0, 0.5), 60, (0.8, 0.85, 1.0), 4)
    light("POINT", (0, -0.35, 1.35), (0, 0, 0), 16, (1.0, 0.55, 0.16), 0.25)
    s = bpy.context.scene
    s.world = bpy.data.worlds.new("w")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.08, 0.16, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    cam.location = (-2.1, -7.4, 3.0)
    cam.rotation_euler = (Vector((0.03, 0, 1.12)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 61
    s.camera = cam
    return s


def finish(source, target):
    """Bloom, contrast and a dark edge."""
    from PIL import Image, ImageFilter
    im = Image.open(source).convert("RGB")
    n = im.width
    a = np.asarray(im, np.float32) / 255
    hot = np.clip((a.max(2, keepdims=True) - 0.80) / 0.20, 0, 1) * a
    small = Image.fromarray((hot * 255).astype(np.uint8)).resize((n // 4, n // 4), Image.BOX)
    for radius, k in ((0.006, 0.22), (0.022, 0.24), (0.07, 0.30)):
        glow = small.filter(ImageFilter.GaussianBlur(radius * n / 4)).resize((n, n), Image.BICUBIC)
        a = 1 - (1 - a) * (1 - np.asarray(glow, np.float32) / 255 * k)
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    a *= (1 - 0.75 * np.clip(np.hypot(x, y) - 0.36, 0, 1) ** 1.2)[..., None]
    a = np.clip(a + (a - a * a) * (a - 0.5) * 0.5, 0, 1)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(target)


if __name__ == "__main__":
    path = os.path.abspath(sys.argv[1])
    s = scene()
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = int(sys.argv[3]) if len(sys.argv) > 3 else 96
    s.cycles.use_denoising = True
    s.cycles.sample_clamp_indirect = 6
    s.render.resolution_x = s.render.resolution_y = int(sys.argv[2]) if len(sys.argv) > 2 else 1120
    s.view_settings.view_transform = "Khronos PBR Neutral"
    s.render.filepath = path + ".raw.png"
    bpy.ops.render.render(write_still=True)
    finish(s.render.filepath, path)
    os.remove(s.render.filepath)
