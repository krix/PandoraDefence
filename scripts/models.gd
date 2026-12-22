class_name Models
extends RefCounted
## Puts figures and buildings together from the meshes in assets/models.
## The meshes are made by art/build_models.py, their surfaces come from looks.gd.

const PATH := "res://assets/models/%s.res"
const BASE_HEIGHT: Array[float] = [0.0, 0.30, 0.36, 0.44]
const GOD_SIZE: Array[float] = [0.0, 1.20, 1.27, 1.34]
const ACCENTS := {
	"column": Color("ffb347"), "zeus": Color("ffd84a"), "poseidon": Color("2fb4ff"), "artemis": Color("a8ff8a"),
	"boreas": Color("9fe4ff"), "hephaestus": Color("ff6a1a"), "athena": Color("ffb84a"),
}
## Coloured cloaks from level 2 on.
const CLOAKS := {
	"zeus": Color("7a1320"), "poseidon": Color("0f4a72"), "artemis": Color("2a5a34"),
	"boreas": Color("6d93b8"), "hephaestus": Color("8a3a14"), "athena": Color("4a2a6e"),
}

static var _sky: Sky
## Keeps every mesh once loaded, so that no figure has to be unpacked twice.
static var _meshes: Dictionary[String, Mesh] = {}


static func mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		_meshes[id] = load(PATH % id)
	return _meshes[id]


static func put(parent: Node3D, id: String, key := "", changes := {}, sway := 0.0, ghost := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(id)
	node.material_override = Looks.material(node.mesh, key, changes, sway, ghost, ghost)
	if ghost:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Many copies of one model in a single draw call.
static func scatter(parent: Node3D, id: String, places: Array[Transform3D], sway := 0.0) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh(id)
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = Looks.material(multi.mesh, "", {}, sway)
	parent.add_child(node)
	return node


static func sky() -> Sky:
	if _sky == null:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/sky.gdshader")
		mat.set_shader_parameter("noise_tex", Looks.noise_texture())
		_sky = Sky.new()
		_sky.sky_material = mat
		_sky.radiance_size = Sky.RADIANCE_SIZE_128
	return _sky


static func light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var node := OmniLight3D.new()
	node.light_color = color
	node.light_energy = energy
	node.omni_range = reach
	node.omni_attenuation = 1.3
	node.position = at
	parent.add_child(node)
	return node


## The node "turn" faces the target, "figure" inside it plays the strike.
static func tower(type: String, level := 1, spec := "", ghost := false) -> Node3D:
	var root := Node3D.new()
	var accent: Color = ACCENTS[type]
	var lit := {"glow": accent, "eye": accent}
	if type == "column":
		put(root, "column0", type, lit, 0.0, ghost)
		return root
	put(root, "base%d" % level, type, lit, 0.0, ghost)
	if type in ["poseidon", "boreas", "hephaestus"]:
		var dress := put(root, "dress_" + type, type, lit, 0.0, ghost)
		dress.position.y = BASE_HEIGHT[level] - BASE_HEIGHT[1]
	var turn := Node3D.new()
	turn.name = "turn"
	turn.position.y = BASE_HEIGHT[level]
	turn.scale = Vector3.ONE * GOD_SIZE[level]
	turn.rotation.y = 0.35
	root.add_child(turn)
	var changes := lit.duplicate()
	if level >= 2:
		changes["cloth2"] = CLOAKS[type]
	if level >= 3:
		changes["hair"] = "gold"
		changes["wing"] = "gold"
	var figure := put(turn, type, "%s%d" % [type, level], changes, 0.0, ghost)
	figure.name = "figure"
	if spec != "":
		var halo := put(turn, "halo_" + spec, type, lit, 0.0, ghost)
		halo.position = Vector3(0, 0.88, -0.17)
		halo.scale = Vector3.ONE * 0.82
	if level >= 3 and not ghost:
		light(root, Vector3(0, 1.4, 0.7), accent, 0.7, 2.6)
	return root


## Figures look towards -Z and are about one unit tall before scaling.
static func foe(type: String) -> Node3D:
	var root := Node3D.new()
	var body := put(root, type, "foe")
	body.name = "body"
	body.rotation.y = PI
	return root


# --- Scenery -----------------------------------------------------------------

static func rock(variant: int) -> Node3D:
	var root := Node3D.new()
	match variant % 4:
		0:
			put(root, "olive%d" % (variant / 4 % 2), "tree", {}, 0.010).scale = Vector3.ONE * 1.25
		1:
			put(root, "boulders%d" % (variant / 4 % 2))
		2:
			for p: Vector3 in [Vector3(-0.16, 1.0, -0.12), Vector3(0.2, 0.8, 0.14)]:
				var tree := put(root, "cypress", "tree", {}, 0.010)
				tree.position = Vector3(p.x, 0, p.z)
				tree.scale = Vector3.ONE * p.y
		3:
			put(root, "rubble")
	return root


static func shrine(kind: String) -> Node3D:
	var root := Node3D.new()
	var color := Color("2f9dff") if kind == "height" else Color("ff5a1f")
	put(root, "shrine", kind, {"glow": color})
	light(root, Vector3(0, 0.5, 0), color, 0.8, 1.6)
	return root


static func gate() -> Node3D:
	var root := Node3D.new()
	put(root, "gate")
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 2.15)
	var sheet := MeshInstance3D.new()
	sheet.mesh = quad
	sheet.material_override = Fx.glow(Fx.PORTAL, Color("7a3dff"), Color("ffd0ff"), 1.7)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position = Vector3(0, 1.32, 0)
	root.add_child(sheet)
	light(root, Vector3(0, 1.3, 1.1), Color("a040ff"), 2.4, 5.0)
	return root


static func pandora_box() -> Node3D:
	var root := Node3D.new()
	put(root, "pandora")
	for i in 2:
		var ray := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2.6 - 1.2 * i, 6.0)
		ray.mesh = quad
		ray.material_override = Fx.glow(Fx.SHAFT, Color("ffb43c"), Color("fff0c0"), 0.55)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.position = Vector3(0, 3.6, 0.02 * i)
		root.add_child(ray)
	var lamp := light(root, Vector3(0, 1.5, 0.4), Color("ffb450"), 2.0, 5.0)
	lamp.name = "lamp"
	return root
