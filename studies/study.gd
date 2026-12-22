extends Node3D
## One staged battle, drawn in three art styles: "ink", "marble" or "vase".
## Models, layout and camera are identical; only materials, light and effects change.

const MODELS := "res://assets/models/%s.glb"
const ACCENTS := {
	"zeus": Color("ffd84a"), "poseidon": Color("2fb4ff"), "artemis": Color("b8ff9a"),
	"boreas": Color("9fe4ff"), "hephaestus": Color("ff6a1a"), "athena": Color("ffb84a"),
}
## type, cell, god looks at cell
const TOWERS: Array[Array] = [
	["poseidon", Vector2(4, 6), Vector2(3, 9)],
	["boreas", Vector2(4, 3), Vector2(6, 6)],
	["zeus", Vector2(8, 3), Vector2(6, 5.0)],
	["hephaestus", Vector2(8, 6), Vector2(6.4, 8)],
	["artemis", Vector2(12, 6), Vector2(9.4, 7.6)],
	["athena", Vector2(12, 3), Vector2(10, 4.6)],
]
const COLUMNS: Array[Vector3] = [ # x, y, variant
	Vector3(4, 0, 0), Vector3(4, 1, 0), Vector3(4, 2, 1), Vector3(4, 4, 0), Vector3(4, 5, 0),
	Vector3(8, 4, 1), Vector3(8, 5, 0), Vector3(8, 7, 0), Vector3(8, 8, 2), Vector3(8, 9, 0),
	Vector3(12, 0, 0), Vector3(12, 1, 1), Vector3(12, 2, 0), Vector3(12, 4, 0), Vector3(12, 5, 2),
]
## model, cell, looks towards, state
const FOES: Array[Array] = [
	["minotaur", Vector2(6.0, 5.4), Vector2(7.2, 7.4), "shock"],
	["hoplite0", Vector2(0.7, 6.0), Vector2(1.5, 8.2), ""],
	["hoplite1", Vector2(1.7, 7.4), Vector2(3.6, 9.4), ""],
	["hoplite2", Vector2(2.3, 8.7), Vector2(4.6, 9.4), "wet"],
	["hoplite0", Vector2(3.9, 8.6), Vector2(6.0, 9.2), "wet"],
	["hoplite1", Vector2(5.4, 8.1), Vector2(7.0, 8.8), "burn"],
	["hoplite2", Vector2(6.9, 6.9), Vector2(7.6, 8.6), "burn"],
	["hoplite0", Vector2(5.3, 2.5), Vector2(6.0, 4.2), "frozen"],
	["hoplite2", Vector2(6.7, 1.6), Vector2(7.6, 2.6), "frozen"],
	["hoplite1", Vector2(9.9, 4.9), Vector2(10.8, 7.2), ""],
	["hoplite0", Vector2(10.5, 6.9), Vector2(11.3, 9.0), ""],
]
const SCENERY: Array[Array] = [ # model, cell, size
	["olive0", Vector2(1.6, 1.4), 1.9], ["olive1", Vector2(14.6, 8.1), 2.0], ["cypress", Vector2(2.9, 0.1), 1.35],
	["cypress", Vector2(14.2, -0.2), 1.45], ["cypress", Vector2(15.2, 0.3), 1.2], ["olive1", Vector2(10.0, 0.2), 1.6],
	["cypress", Vector2(-0.6, 8.9), 1.1], ["rock1", Vector2(15.6, 9.0), 1.0], ["rock2", Vector2(0.1, 2.2), 0.8],
	["column2", Vector2(14.4, 6.2), 1.0],
]
const PATH: Array[Vector2] = [Vector2(-0.6, 5), Vector2(0.9, 5.4), Vector2(2, 7.4), Vector2(3.4, 8.6), Vector2(5.0, 8.5), Vector2(6, 7.2), Vector2(6, 2.4), Vector2(7.0, 1.1), Vector2(9.0, 1.1), Vector2(10, 2.4), Vector2(10, 7.0), Vector2(11, 8.4), Vector2(12.9, 8.3), Vector2(14, 7.0), Vector2(14.1, 5.4), Vector2(14.8, 4.6)]
const GATE := Vector2(-1.1, 4.2)
const BOX := Vector2(15.6, 3.9)

var style := "marble"
var closeup := false

var _noise := ImageTexture.new()
var _materials: Dictionary[String, Material] = {}
var _camera := Camera3D.new()
var _rng := RandomNumberGenerator.new()


func at(cell: Vector2, height := 0.0) -> Vector3:
	return Vector3(cell.x - 8.0, height, cell.y - 4.5)


func _ready() -> void:
	_rng.seed = 7
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var image := noise.get_seamless_image(512, 512)
	image.generate_mipmaps()
	_noise = ImageTexture.create_from_image(image)
	_camera.fov = 31.0
	add_child(_camera)
	if closeup:
		_camera.fov = 29.0
		_camera.look_at_from_position(at(Vector2(4.2, 17.2), 7.4), at(Vector2(6.7, 5.0), 1.15))
	else:
		_camera.look_at_from_position(Vector3(-0.1, 15.4, 18.6), Vector3(-0.25, 0.0, -0.55))
	call("_light_" + style)
	_ground()
	for t in TOWERS:
		var node := _put(t[0], t[1], 1.0, t[2], ACCENTS[t[0]])
		_glow_light(node.position + Vector3(0, 1.3, 0.5), ACCENTS[t[0]], 0.6, 2.4)
	for c in COLUMNS:
		_put("column%d" % int(c.z), Vector2(c.x, c.y), 1.0, Vector2(c.x + 1, c.y) if int(c.y) % 2 else Vector2(c.x, c.y + 1), Color("ffb347"))
		if int(c.z) == 1:
			_fire(at(Vector2(c.x, c.y), 1.42), 0.55)
	for s in SCENERY:
		_put(s[0], s[1], s[2], s[1] + Vector2.from_angle(_rng.randf() * TAU))
	for f in FOES:
		_foe(f)
	_gate()
	_box()
	_path()
	_battle()
	_embers()
	if style != "marble":
		_lines()


# --- Materials -----------------------------------------------------------------

func _shader(file: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://studies/%s.gdshader" % file)
	m.set_shader_parameter("noise_tex", _noise)
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


func _material(role: String, accent: Color) -> Material:
	var key := role + accent.to_html()
	if not _materials.has(key):
		_materials[key] = call("_role_" + style, role, accent)
	return _materials[key]


func _role_ink(role: String, accent: Color) -> Material:
	var c := {
		"marble": "a79fc4", "tile": "3a3560", "skin": "d9b48f", "cloth": "e8dcc4", "hair": "e9e2d0", "gold": "f0a22a", "bronze": "c06a2a",
		"wood": "6a3448", "foe": "2c6a5c", "foe_cloth": "8a1f4a", "crest": "e0244e", "beast": "a3303a", "fur": "3a1530", "bone": "ead9b0",
		"dark": "3c2d5e", "rock": "3d3566", "leaf": "1f9a86", "cypress": "14695f", "grass": "2aa88a", "ice": "8fdcff", "wing": "cfe6ff",
		"lacquer": "b01f3c", "water": "1f9ae0", "black": "0a0510",
	}
	var lit := {"glow": 2.2, "eye": 3.0, "foe_eye": 4.0, "portal": 2.6, "hope": 2.6, "lava": 2.4}
	if lit.has(role):
		var color: Color = {"foe_eye": Color("3dffb0"), "portal": Color("e02bff"), "hope": Color("ffc04a"), "lava": Color("ff5a14")}.get(role, accent)
		return _shader("ink", {"color": color, "glow": lit[role], "rim_color": color, "shade": color.darkened(0.6)})
	var base := accent.darkened(0.35) if role == "cloth2" else Color(c.get(role, "8f86a8"))
	var foe := role in ["foe", "foe_cloth", "crest", "beast", "fur", "dark"]
	var m := _shader("ink", {"color": base, "shade": Color("1a0b33") if not foe else Color("22062b"), "rim_color": Color("ff3f8e") if foe else Color("ffb45a"),
			"shine": 1.0 if role in ["gold", "bronze", "ice", "lacquer", "water"] else 0.0, "tile_look": 1.0 if role == "tile" else 0.0,
			"glow": 0.35 if role in ["ice", "water"] else 0.0})
	if not role in ["tile", "leaf", "cypress", "grass", "rock", "fur"]:
		m.next_pass = _shader("hull", {"color": Color("0d0418"), "width": 0.021})
	return m


func _role_marble(role: String, accent: Color) -> Material:
	var lit := {"glow": 3.5, "eye": 5.0, "foe_eye": 9.0, "portal": 4.0, "hope": 5.0, "lava": 2.2}
	if lit.has(role):
		var color: Color = {"foe_eye": Color("ff3a12"), "portal": Color("8f3dff"), "hope": Color("ffb648"), "lava": Color("ff4a0c")}.get(role, accent)
		return _shader("stone", {"color": color, "color2": color.darkened(0.4), "glow": lit[role], "bump": 0.0, "detail": 2.0})
	if role in ["ice", "water"]:
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.45, 0.78, 0.95, 0.78) if role == "ice" else Color(0.03, 0.24, 0.36, 0.86)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.06
		glass.metallic_specular = 0.8
		glass.rim_enabled = true
		glass.rim = 0.8
		glass.emission_enabled = true
		glass.emission = Color("1d6f9a") if role == "ice" else Color("0a4a78")
		glass.emission_energy_multiplier = 0.55
		return glass
	var statue := {"color": Color("d9d0c0"), "color2": Color("9a9186"), "veins": 0.55, "rough": 0.34, "bump": 0.05, "detail": 1.4, "wet": 0.4}
	var table := {
		"skin": statue, "hair": statue, "cloth": statue, "wing": statue, "cloth2": statue,
		"marble": {"color": Color("b9ae9c"), "color2": Color("7d766c"), "veins": 0.5, "rough": 0.45, "bump": 0.22, "moss": 0.45, "wet": 0.5},
		"tile": {"color": Color("77746e"), "color2": Color("4b4a4a"), "veins": 0.25, "rough": 0.42, "bump": 0.28, "moss": 0.6, "wet": 1.0, "tile_look": 1.0},
		"gold": {"color": Color("ffb13d"), "color2": Color("c97a1c"), "metal": 1.0, "rough": 0.24, "bump": 0.05, "dirt": Color("2a1605")},
		"bronze": {"color": Color("c67a3a"), "color2": Color("7a4420"), "metal": 1.0, "rough": 0.32, "bump": 0.12, "patina": 0.6, "detail": 2.0, "dirt": Color("150c06")},
		"wood": {"color": Color("4a3020"), "color2": Color("24160e"), "rough": 0.75, "bump": 0.4, "detail": 2.0},
		"foe": {"color": Color("23262c"), "color2": Color("0c0d11"), "rough": 0.42, "bump": 0.3, "detail": 3.0, "wet": 0.6},
		"foe_cloth": {"color": Color("4a0d10"), "color2": Color("22060a"), "rough": 0.8, "bump": 0.2, "detail": 3.0},
		"crest": {"color": Color("9a1414"), "color2": Color("4a0808"), "rough": 0.7, "bump": 0.4, "detail": 3.0},
		"beast": {"color": Color("4d2a20"), "color2": Color("26120d"), "rough": 0.42, "bump": 0.30, "detail": 3.0, "wet": 0.5},
		"fur": {"color": Color("2a1812"), "color2": Color("120a07"), "rough": 0.6, "bump": 0.3, "detail": 3.0},
		"bone": {"color": Color("cbb994"), "color2": Color("7a6444"), "rough": 0.38, "bump": 0.2, "detail": 2.5},
		"dark": {"color": Color("2b2a31"), "color2": Color("131218"), "rough": 0.4, "bump": 0.5, "moss": 0.3, "wet": 0.8},
		"rock": {"color": Color("5a5248"), "color2": Color("2f2b27"), "rough": 0.6, "bump": 0.7, "moss": 0.9, "wet": 0.7},
		"leaf": {"color": Color("5c6e3c"), "color2": Color("2f4020"), "rough": 0.55, "bump": 0.0},
		"cypress": {"color": Color("24402a"), "color2": Color("112016"), "rough": 0.7, "bump": 0.0},
		"grass": {"color": Color("56682c"), "color2": Color("2c3a16"), "rough": 0.7, "bump": 0.0},
		"lacquer": {"color": Color("5c0c18"), "color2": Color("300509"), "rough": 0.14, "bump": 0.02},
		"black": {"color": Color.BLACK, "color2": Color.BLACK},
	}
	return _shader("stone", table.get(role, table.marble))


func _role_vase(role: String, accent: Color) -> Material:
	var clay := Color("b95a2c")
	var glaze := Color("17100f")
	var white := Color("eee0c0")
	var red := Color("8e1f1c")
	var gold := Color("f2b134")
	var table := {
		"marble": [white, 0.35, 1.0], "tile": [clay, 0.35, 0.0], "skin": [white, 0.3, 1.0], "cloth": [Color("f7ecd2"), 0.2, 1.0], "hair": [glaze, 0.7, 0.0],
		"cloth2": [red, 0.3, 0.6], "gold": [gold, 1.0, 0.0], "bronze": [Color("b5762a"), 0.8, 0.0], "wood": [glaze, 0.7, 0.0], "foe": [glaze, 0.9, 0.0],
		"foe_cloth": [red, 0.4, 0.0], "crest": [Color("b3231e"), 0.4, 0.0], "beast": [glaze, 0.9, 0.0], "fur": [Color("3a1512"), 0.6, 0.0], "bone": [white, 0.4, 0.4],
		"dark": [glaze, 0.9, 0.0], "rock": [Color("2a1814"), 0.12, 0.0], "leaf": [glaze, 0.0, 0.0], "cypress": [glaze, 0.0, 0.0], "grass": [glaze, 0.0, 0.0],
		"ice": [Color("dfeef0"), 0.8, 0.5], "wing": [white, 0.3, 1.0], "lacquer": [red, 0.9, 0.0], "water": [Color("2f5f86"), 0.8, 0.0], "black": [glaze, 0.2, 0.0],
	}
	var lit := {"glow": 0.7, "eye": 0.2, "foe_eye": 1.6, "portal": 0.9, "hope": 1.3, "lava": 1.0}
	if lit.has(role):
		var color: Color = {"eye": glaze, "foe_eye": Color("fff0d0"), "portal": Color("e0452a"), "lava": Color("f0641e")}.get(role, gold)
		return _shader("vase", {"color": color, "glow": lit[role], "sheen": 0.6})
	if not table.has(role):
		role = "marble"
	var row: Array = table[role]
	var foe := role in ["foe", "beast", "crest", "foe_cloth", "fur", "bone"]
	var m := _shader("vase", {"color": row[0], "sheen": row[1], "hatch": row[2], "hatch_color": Color("7a3a1c"), "floor_look": 1.0 if role == "tile" else 0.0})
	if not role in ["tile", "leaf", "cypress", "grass", "fur", "rock"]:
		m.next_pass = _shader("hull", {"color": white if foe and role != "bone" else Color("120a08"), "width": 0.011 if foe else 0.013})
	return m


# --- Building blocks -------------------------------------------------------------

func _model(type: String, accent := Color.WHITE) -> Node3D:
	var root: Node3D = (load(MODELS % type) as PackedScene).instantiate()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, _material(mesh.mesh.surface_get_material(i).resource_name, accent))
	return root


func _put(type: String, cell: Vector2, size := 1.0, look := Vector2.INF, accent := Color.WHITE) -> Node3D:
	var node := _model(type, accent)
	add_child(node)
	node.position = at(cell)
	node.scale = Vector3.ONE * size
	if look != Vector2.INF:
		node.rotation.y = atan2(look.x - cell.x, look.y - cell.y)
	return node


func _scatter(type: String, places: Array[Transform3D]) -> void:
	var scene := _model(type)
	var source: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: Mesh = source.mesh.duplicate()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, source.get_surface_override_material(i))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	add_child(node)
	scene.free()


func _ground() -> void:
	var tiles: Array[Array] = []
	for i in 6:
		var list: Array[Transform3D] = []
		tiles.append(list)
	var tufts: Array[Transform3D] = []
	for x in range(-1, 18):
		for y in range(-1, 11):
			var border := x < 0 or y < 0 or x > 16 or y > 9
			if border and style != "vase" and _rng.randf() < 0.42:
				for k in 3:
					tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.0, 1.9)), at(Vector2(x + _rng.randf_range(-0.4, 0.4), y + _rng.randf_range(-0.4, 0.4)), -0.05)))
				continue
			var tilt := Basis(Vector3.UP, _rng.randi_range(0, 3) * PI / 2)
			if style != "vase":
				tilt = Basis.from_euler(Vector3(_rng.randf_range(-0.012, 0.012), 0, _rng.randf_range(-0.012, 0.012))) * tilt
			tiles[_rng.randi_range(0, 5)].append(Transform3D(tilt, at(Vector2(x, y), 0.0 if style == "vase" else _rng.randf_range(-0.025, 0.008))))
			if _rng.randf() < 0.13:
				var c := Vector2(x, y) + Vector2(0.48 * [-1, 1].pick_random(), _rng.randf_range(-0.4, 0.4))
				tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.2)), at(c, -0.02)))
	for i in 6:
		_scatter("tile%d" % i, tiles[i])
	if style != "vase":
		_scatter("grass", tufts)
	var soil := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(19.0, 1.0, 12.0)
	soil.mesh = box
	soil.position = Vector3(0, -0.56, 0)
	soil.material_override = _solid(Color("2b1f45") if style == "ink" else Color("1b1a12") if style == "marble" else Color("1a100e"))
	add_child(soil)
	# Cliffs around the island, islets further out.
	var stones: Array[Array] = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	for i in 190:
		var along := _rng.randf_range(-1, 1)
		var flat := _rng.randf() < 0.6
		var side := 1.0 if _rng.randf() < 0.55 else -1.0
		var p := Vector3(along * 9.7, 0, side * 6.25) if flat else Vector3(side * 9.75, 0, along * 6.2)
		var s := _rng.randf_range(0.9, 1.9)
		p.y = -0.08 - s * 0.38
		var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
		stones[i % 3].append(Transform3D(turn.scaled(Vector3(s, s * 1.15, s)), p))
	for i in 26:
		var a := _rng.randf() * TAU
		var p := Vector3(cos(a) * _rng.randf_range(12.5, 20), -1.35, sin(a) * _rng.randf_range(8.5, 16) - 2.0)
		var s := _rng.randf_range(0.6, 2.6)
		stones[i % 3].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), p))
	for i in 3:
		_scatter("rock%d" % i, stones[i])
	# A ruined temple on its own rock behind the battlefield.
	var ruin := _put("ruin", Vector2(6.3, -7.1), 1.0)
	ruin.position.y = -0.4
	ruin.rotation.y = 0.16
	for p: Array in [[Vector3(-2, -1.7, -11.6), 8.5], [Vector3(0.6, -1.9, -11.2), 8.0]]:
		var base := _put("rock0", Vector2.ZERO, p[1])
		base.position = p[0]
		base.scale.y *= 0.36
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 90)
	plane.subdivide_width = 300
	plane.subdivide_depth = 220
	sea.mesh = plane
	sea.position = Vector3(0, -1.25, -8)
	if style == "marble":
		sea.material_override = _shader("sea_storm", {})
	elif style == "ink":
		sea.material_override = _shader("sea_drawn", {"deep": Color("0b0626"), "shallow": Color("15406e"), "line": Color("58f0d8")})
	else:
		sea.material_override = _shader("sea_drawn", {"vase": 1.0, "deep": Color("140c0b"), "line": Color("c9652f")})
	add_child(sea)


func _solid(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	return m


func _foe(f: Array) -> void:
	var big: bool = f[0] == "minotaur"
	var node := _put(f[0], f[1], 2.75 if big else 1.32, f[2])
	var state: String = f[3]
	var middle := node.position + Vector3(0, 0.75, 0)
	if state == "frozen":
		# Ice grows up around the victim.
		for i in 9:
			var a := i * 2.4
			var r := 0.30 + 0.10 * (i % 3)
			var ice := MeshInstance3D.new()
			var shard := CylinderMesh.new()
			shard.top_radius = 0.0
			shard.bottom_radius = 0.13 + 0.03 * (i % 2)
			shard.height = 1.05 - 0.2 * (i % 4)
			shard.radial_segments = 5
			shard.rings = 1
			ice.mesh = shard
			ice.material_override = _colorless("ice")
			ice.position = node.position + Vector3(cos(a) * r, shard.height * 0.42, sin(a) * r)
			ice.rotation = Vector3(sin(a) * 0.35, a, -cos(a) * 0.35)
			add_child(ice)
		_sheet(4, node.position + Vector3(0, 0.05, 0), 1.0, Color("6fd0ff"), Color("e0f8ff"), 0.8)
		_glow_light(middle, Color("7fd8ff"), 1.6, 2.2)
	elif state == "burn":
		for i in 4:
			_fire(node.position + Vector3(_rng.randf_range(-0.22, 0.22), 0.25 + i * 0.22, _rng.randf_range(-0.05, 0.25)), _rng.randf_range(0.36, 0.55), i == 2)
	elif state == "wet":
		_sheet(4, node.position + Vector3(0, 0.05, 0), 0.75, Color("2a8cff"), Color("bfe8ff"), 0.7)


## Material of a role for simple meshes, which carry no baked vertex colours.
func _colorless(role: String) -> Material:
	var key := "plain_" + role
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.85, 1.0, 0.62) if style != "vase" else Color("dfeef0")
		if style != "vase":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.emission_enabled = true
		m.emission = Color("4ab4e8")
		m.emission_energy_multiplier = 0.45 if style != "vase" else 0.0
		m.rim_enabled = true
		m.rim = 1.0
		_materials[key] = m
	return _materials[key]


# --- Effects ---------------------------------------------------------------------

func _hard() -> float:
	return 0.0 if style == "marble" else 1.0


func _strength() -> float:
	return {"ink": 0.72, "marble": 1.2, "vase": 0.62}[style]


func _tint(color: Color) -> Color:
	# The vase only knows gold, white and red.
	if style != "vase":
		return color
	return Color("ffb43a") if color.r > color.b else Color("f4e6c8")


func _sheet(mode: int, where: Vector3, size: float, color: Color, core: Color, power := 1.0, billboard := false) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = _shader("glow", {"mode": mode, "color": _tint(color), "core": _tint(core), "power": power * _strength(), "billboard": billboard, "hard": _hard()})
	node.position = where
	node.scale = Vector3.ONE * size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not billboard:
		node.rotation.x = -PI / 2
	add_child(node)
	return node


func _glow_light(where: Vector3, color: Color, energy: float, reach: float, shadow := false) -> void:
	if style == "vase":
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy * (0.8 if style == "marble" else 0.75)
	light.omni_range = reach
	light.omni_attenuation = 1.3
	light.shadow_enabled = shadow
	light.light_volumetric_fog_energy = 1.5
	light.position = where
	add_child(light)


## A ribbon that faces the camera.
func _ribbon(points: PackedVector3Array, width: float, color: Color, core: Color, power := 1.0, taper := true, crisp := true) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var ahead := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := ahead.cross((_camera.position - points[i]).normalized()).normalized()
		var t := float(i) / (points.size() - 1)
		var w := width * (minf(1.0, sin(t * PI) * 1.6 + 0.25) if taper else 1.0)
		for s: float in [0.0, 1.0]:
			tool.set_uv(Vector2(t, s))
			tool.add_vertex(points[i] + side * (s * 2.0 - 1.0) * w)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = _shader("glow", {"mode": 0, "color": _tint(color), "core": _tint(core), "power": power * _strength(), "hard": _hard() if crisp else 0.0})
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _lightning(from: Vector3, to: Vector3, width: float, forks := 3, jitter := 0.13) -> void:
	var points := PackedVector3Array([from, to])
	# Midpoint displacement gives jagged, self-similar bolts.
	var size := from.distance_to(to) * jitter
	for round_index in 5 if style != "vase" else 3:
		var next := PackedVector3Array()
		for i in points.size() - 1:
			next.append(points[i])
			next.append((points[i] + points[i + 1]) / 2 + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * size)
		next.append(points[-1])
		points = next
		size *= 0.52
	var color := Color("ffcf4a") if style == "ink" else Color("6f9dff")
	_ribbon(points, width * 6.0, color * Color(1, 1, 1, 0.30), Color(color, 0.0), 0.7, false, false)
	_ribbon(points, width, color, Color("fffbe8"), 2.4)
	for i in forks:
		var start := points[_rng.randi_range(points.size() / 5, points.size() - 4)]
		var way := (to - from).normalized() * _rng.randf_range(0.3, 0.8) + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.5, 0.3), _rng.randf_range(-0.6, 0.6))
		_lightning(start, start + way, width * 0.45, 0, 0.18)


func _fire(where: Vector3, size: float, light := true) -> void:
	for i in 3:
		var points := PackedVector3Array()
		var lean := _rng.randf_range(-0.25, 0.25)
		for k in 9:
			var t := k / 8.0
			points.append(where + Vector3(sin(t * 5.0 + i * 2.1) * 0.10 * t + lean * t * 0.5 + (i - 1) * 0.10 * (1.0 - t), t * 0.9, 0.02 * i) * size)
		_ribbon(points, size * 0.20, Color("ff6a14"), Color("ffd98a"), 1.3)
	_sheet(1, where + Vector3(0, 0.25 * size, 0), size * 0.95, Color("ff6a1e"), Color("ffb050"), 0.55 * (1.0 - 0.75 * _hard()), true)
	if light:
		_glow_light(where + Vector3(0, 0.35, 0.1), Color("ff8a3a"), 1.6, 3.2)


func _gate() -> void:
	var node := _put("gate", GATE, 1.05, GATE + Vector2(1.0, 0.95))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 2.15)
	var sheet := MeshInstance3D.new()
	sheet.mesh = quad
	var color := Color("a637ff") if style == "ink" else Color("7a3dff")
	if style == "vase":
		color = Color("ff5a2a")
	sheet.material_override = _shader("glow", {"mode": 2, "color": color, "core": Color("ffd0ff") if style != "vase" else Color("ffe0a0"), "power": 1.5 * _strength(), "hard": _hard()})
	sheet.position = Vector3(0, 1.32, 0)
	node.add_child(sheet)
	_glow_light(node.position + Vector3(0.9, 1.3, 0.9), Color("a040ff"), 3.0, 5.0, true)


func _box() -> void:
	var node := _put("pandora", BOX, 1.15, BOX + Vector2(-0.75, 1.0), Color("ffb347"))
	var shaft := QuadMesh.new()
	shaft.size = Vector2(2.6, 6.0)
	for i in 2:
		var ray := MeshInstance3D.new()
		ray.mesh = shaft
		ray.material_override = _shader("glow", {"mode": 3, "color": Color("ffb43c"), "core": Color("fff0c0"), "power": 0.55 * _strength(), "hard": _hard()})
		ray.position = node.position + Vector3(0, 3.95, 0.02 * i)
		ray.scale = Vector3(1.0 - 0.45 * i, 1.0, 1.0)
		add_child(ray)
	_glow_light(node.position + Vector3(0, 1.7, 0.4), Color("ffb450"), 2.6, 5.0, true)
	for x in [-0.72, 0.72]:
		for z in [-0.6, 0.6]:
			_fire(node.to_global(Vector3(x, 0.55, z)), 0.42, false)


func _path() -> void:
	var curve := Curve3D.new()
	for i in PATH.size():
		var before := PATH[maxi(i - 1, 0)]
		var after := PATH[mini(i + 1, PATH.size() - 1)]
		var pull := (after - before) * 0.17
		curve.add_point(at(PATH[i], 0.045), Vector3(-pull.x, 0, -pull.y), Vector3(pull.x, 0, pull.y))
	var color: Color = {"ink": Color("ff5a7a"), "marble": Color("ff9a3a"), "vase": Color("2a1410")}[style]
	var length := curve.get_baked_length()
	var step := 0.56
	for i in int(length / step):
		var a := curve.sample_baked(i * step)
		var b := curve.sample_baked(i * step + 0.1)
		var d := (b - a).normalized()
		var s := d.cross(Vector3.UP)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			var tip := a + d * 0.17
			var wing := a + s * side * 0.19 - d * 0.03
			for v: Vector3 in [tip, wing, wing - d * 0.10, tip, wing - d * 0.10, tip - d * 0.10]:
				tool.set_normal(Vector3.UP)
				tool.add_vertex(v)
		var node := MeshInstance3D.new()
		node.mesh = tool.commit()
		var m := StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color * (1.0 if style == "vase" else 0.62)
		if style != "vase":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _battle() -> void:
	# Zeus: from the bolt into the Minotaur, then on to two foes behind him.
	# Back light, so that the boss stands out.
	_glow_light(at(Vector2(5.6, 4.0), 3.2), Color("9fd0ff") if style == "marble" else Color("ff6a9a"), 5.0, 3.6)
	var hand := at(Vector2(8, 3), 2.02) + Vector3(-0.35, 0, 0.0)
	var chest := at(Vector2(6.0, 5.4), 1.75) + Vector3(0.15, 0, 0.1)
	_lightning(hand, chest, 0.055, 5)
	_lightning(chest, at(Vector2(6.9, 6.9), 0.9), 0.032, 2)
	_lightning(chest, at(Vector2(5.4, 8.1), 0.9), 0.028, 2)
	_lightning(hand + Vector3(1.6, 8.5, -4.0), hand + Vector3(0, 0.1, 0), 0.06, 7, 0.075)
	_sheet(5, chest + Vector3(0.1, 0.1, 0.55), 0.6, Color("7fb0ff") if style == "marble" else Color("ffcf4a"), Color("ffffff"), 1.1, true)
	_sheet(5, hand, 0.75, Color("9fc0ff") if style == "marble" else Color("ffd84a"), Color("ffffff"), 1.2, true)
	_sheet(4, at(Vector2(6.0, 5.4), 0.06), 1.6, Color("6f9dff") if style == "marble" else Color("ffb82e"), Color("fff6d8"), 1.0)
	_glow_light(chest + Vector3(0.2, 1.0, 1.1), Color("a8c4ff") if style == "marble" else Color("ffd45a"), 1.5, 5.0, true)
	# Poseidon: a tide rolling over the path.
	for i in 3:
		_sheet(4, at(Vector2(3.1, 8.4), 0.05 + 0.02 * i), 2.3 - 0.62 * i, Color("1f86ff"), Color("c8f0ff"), 0.85)
	_glow_light(at(Vector2(3.1, 8.4), 1.0), Color("3a9cff"), 2.6, 3.4)
	_drops(at(Vector2(3.1, 8.4), 0.2), 90, 1.9, Color("7fd0ff"), 0.035)
	# Hephaestus: two lava bombs on their arcs.
	for shot: Array in [[Vector2(6.9, 7.8), 0.66], [Vector2(10.6, 5.6), 0.55]]:
		var from := at(Vector2(8, 6), 1.7)
		var to := at(shot[0], 0.2)
		var trail := PackedVector3Array()
		for k in 18:
			var t: float = shot[1] * k / 17.0
			trail.append(from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.5, 0))
		_ribbon(trail, 0.16, Color("ff5a10"), Color("ffd080"), 1.1)
		var ball := _model("lavaball")
		add_child(ball)
		ball.position = trail[-1]
		_sheet(1, trail[-1], 0.6, Color("ff5a10"), Color("ffc060"), 0.8 * (1.0 - 0.6 * _hard()), true)
		_glow_light(trail[-1], Color("ff6a1a"), 1.0, 2.8)
	_sheet(4, at(Vector2(5.5, 8.2), 0.07), 0.95, Color("ff4a0a"), Color("ffc070"), 0.9)
	_drops(at(Vector2(5.6, 8.1), 0.3), 60, 1.0, Color("ffa040"), 0.03)
	# Boreas: a cold breath along the lane.
	for i in 5:
		var way := PackedVector3Array()
		for k in 24:
			var t := k / 23.0
			way.append(at(Vector2(4.5, 3.1).lerp(Vector2(7.0, 1.7 + 0.24 * i), t), 1.25 - 0.45 * t) + Vector3(0, sin(t * 7.0 + i) * 0.16, cos(t * 7.0 + i * 1.3) * 0.26))
		_ribbon(way, 0.05 + 0.02 * (i % 3), Color("7fdcff") * Color(1, 1, 1, 0.55), Color(0.9, 1.0, 1.0, 0.4), 0.8)
	_drops(at(Vector2(6.0, 2.1), 0.8), 90, 1.5, Color("d8f6ff"), 0.028)
	# Artemis: a volley in flight.
	for i in 4:
		var from := at(Vector2(12, 6), 1.55) + Vector3(-0.3, 0, 0.1 * i)
		var to := at(Vector2(10.5, 6.9), 0.9) + Vector3(0.1 * i, 0.12 * i, -0.45 * i)
		var a := from.lerp(to, 0.20 + 0.18 * i)
		_ribbon(PackedVector3Array([a, a.lerp(to, 0.25), a.lerp(to, 0.5)]), 0.045, Color("9dff8a"), Color("f0ffe0"), 1.5)
	_sheet(5, at(Vector2(10.5, 6.9), 1.0), 0.55, Color("a8ff8a"), Color("ffffff"), 1.0, true)
	# Athena: her blessing links the neighbours.
	_sheet(4, at(Vector2(12, 3), 0.06), 1.5, Color("ffb43c"), Color("ffe8b0"), 0.75)


## Loose sparks, drops and snow.
func _drops(where: Vector3, amount: int, reach: float, color: Color, size: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	quad.material = _shader("glow", {"mode": 1, "color": _tint(color), "core": Color.WHITE, "power": 1.6 * _strength(), "hard": 0.0})
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = amount
	var face := _camera.global_transform.basis
	for i in amount:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * reach
		var p := where + Vector3(cos(a) * r, _rng.randf() ** 2.0 * reach * 0.8, sin(a) * r * 0.8)
		multi.set_instance_transform(i, Transform3D(face.scaled(Vector3.ONE * size * _rng.randf_range(0.5, 1.8)), p))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _embers() -> void:
	_drops(at(BOX, 1.2), 90, 1.7, Color("ffc860"), 0.035)
	_drops(at(GATE + Vector2(1.0, 0.8), 0.4), 90, 1.8, Color("c070ff"), 0.035)
	_drops(at(Vector2(6.0, 5.4), 0.5), 120, 2.2, Color("ffd060") if style != "marble" else Color("a8c8ff"), 0.03)
	if style != "vase":
		_drops(Vector3(0, 0.5, 0), 70, 8.0, Color("ff9a5a") if style == "marble" else Color("ff5a9a"), 0.026)


func _lines() -> void:
	var quad := QuadMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.extra_cull_margin = 16384
	node.sorting_offset = -1000
	var m := _shader("lines", {})
	if style == "ink":
		m.set_shader_parameter("line", Color("0d0418"))
		m.set_shader_parameter("line_on_dark", Color("0d0418"))
	else:
		m.set_shader_parameter("line", Color("1a0d0a"))
		m.set_shader_parameter("line_on_dark", Color("e08a4a"))
		m.set_shader_parameter("width", 1.3)
	m.render_priority = -100
	node.material_override = m
	add_child(node)


# --- Light and atmosphere ----------------------------------------------------------

func _environment(env: Environment) -> void:
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)


func _sun(rotation_deg: Vector3, color: Color, energy: float, shadow := true) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = rotation_deg
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = shadow
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)
	return sun


func _light_ink() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b0626")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6a4fd0")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("3b1a6e")
	env.fog_depth_begin = 25.0
	env.fog_depth_end = 60.0
	env.fog_density = 0.8
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.18
	_environment(env)
	_sun(Vector3(-44, -52, 0), Color("ffd0a0"), 1.55).shadow_blur = 0.25
	_sun(Vector3(-25, 150, 0), Color("2fe0d0"), 0.55, false)


func _light_marble() -> void:
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://studies/sky_storm.gdshader")
	mat.set_shader_parameter("noise_tex", _noise)
	sky.sky_material = mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.4
	env.ssil_enabled = true
	env.ssil_intensity = 1.2
	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color("a8b4c8")
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_length = 50.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.22
	env.adjustment_saturation = 1.22
	_environment(env)
	# A gap in the clouds: low evening sun from the left.
	var sun := _sun(Vector3(-27, -62, 0), Color("ffb274"), 2.3)
	sun.shadow_blur = 1.0
	sun.light_volumetric_fog_energy = 1.6
	_sun(Vector3(-50, 130, 0), Color("7fa0e0"), 0.55, false).light_specular = 0.0
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 27.0 if not closeup else 17.0
	lens.dof_blur_far_transition = 12.0
	lens.dof_blur_amount = 0.06
	_camera.attributes = lens


func _light_vase() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("140c0b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe6cc")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_hdr_threshold = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.08
	_environment(env)
	_sun(Vector3(-48, -48, 0), Color("fff0dc"), 0.80).shadow_blur = 0.2
