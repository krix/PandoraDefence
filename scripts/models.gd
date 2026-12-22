class_name Models
extends RefCounted
## Placeholder figures and buildings assembled from simple shapes.
## Nodes named "spin", "bob", "turn", "leg*" and "wing*" are animated by the view.

const MARBLE := Color("a89f8d")
const GOLD := Color("d9a441")
const DARK := Color("3a3540")

static var _materials: Dictionary[String, StandardMaterial3D] = {}


static func material(color: Color, glow := 0.0, metal := 0.0, rough := 0.65) -> StandardMaterial3D:
	var key := "%s/%.2f/%.2f/%.2f" % [color.to_html(), glow, metal, rough]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metal
		m.roughness = rough
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.4
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow * 0.55
		_materials[key] = m
	return _materials[key]


static func sky() -> Sky:
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("4a6fae")
	mat.sky_horizon_color = Color("ffcf9a")
	mat.ground_horizon_color = Color("a8764f")
	mat.ground_bottom_color = Color("2a2430")
	var s := Sky.new()
	s.sky_material = mat
	return s


static func gold() -> StandardMaterial3D:
	return material(GOLD, 0.0, 0.85, 0.32)


static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation_degrees = rot
	node.scale = size
	parent.add_child(node)
	return node


static func group(parent: Node3D, node_name: String, pos := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = pos
	parent.add_child(node)
	return node


static func box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func cylinder(top: float, bottom: float, height: float, sides := 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return m


static func ball(radius: float, segments := 14) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = segments / 2
	return m


static func ring(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 8
	return m


static func _column(parent: Node3D, height: float, radius := 0.2) -> void:
	var stone := material(MARBLE)
	add(parent, box(radius * 3.0, 0.1, radius * 3.0), stone, Vector3(0, 0.05, 0))
	add(parent, cylinder(radius * 0.85, radius, height, 10), stone, Vector3(0, 0.1 + height / 2, 0))
	add(parent, cylinder(radius * 1.3, radius * 0.9, 0.09, 10), stone, Vector3(0, 0.14 + height, 0))


static func _pedestal(parent: Node3D, level: int, color: Color) -> void:
	add(parent, cylinder(0.42, 0.46, 0.14, 8), material(MARBLE.darkened(0.12)), Vector3(0, 0.07, 0))
	add(parent, cylinder(0.34, 0.38, 0.12, 8), material(MARBLE), Vector3(0, 0.2, 0))
	if level >= 2:
		add(parent, ring(0.36, 0.42), gold(), Vector3(0, 0.15, 0))
	if level >= 3:
		add(parent, ring(0.40, 0.45), material(color, 2.0), Vector3(0, 0.03, 0))
		for i in 4:
			var a := i * PI / 2 + PI / 4
			add(parent, cylinder(0.0, 0.05, 0.22, 4), gold(), Vector3(cos(a) * 0.36, 0.3, sin(a) * 0.36))


static func tower(type: String, level := 1, spec := "") -> Node3D:
	var root := Node3D.new()
	var color: Color = Defs.TOWERS[type].color
	if type == "column":
		_column(root, 0.62, 0.21)
		add(root, box(0.56, 0.08, 0.56), material(MARBLE), Vector3(0, 0.82, 0))
		return root
	_pedestal(root, level, color)
	var body := group(root, "body", Vector3(0, 0.26, 0))
	body.scale = Vector3.ONE * (1.0 + 0.12 * (level - 1))
	var shine := material(color, 1.6 + 0.6 * level)
	match type:
		"artemis":
			_column(body, 0.35, 0.13)
			var turn := group(body, "turn", Vector3(0, 0.72, 0))
			# The bow is a chain of short limbs along an arc.
			for i in 9:
				var a := deg_to_rad(-72.0 + i * 18.0)
				add(turn, box(0.045, 0.045, 0.115), material(Color("e4e9f2"), 0.0, 0.8, 0.3), Vector3(sin(a) * 0.34, 0, -cos(a) * 0.34 + 0.14), Vector3(0, 90.0 - rad_to_deg(a), 0))
			add(turn, box(0.65, 0.012, 0.012), shine, Vector3(0, 0, 0.04))
			add(turn, box(0.025, 0.025, 0.5), gold(), Vector3(0, 0, -0.08))
			add(turn, cylinder(0.0, 0.05, 0.13, 4), shine, Vector3(0, 0, -0.38), Vector3(-90, 0, 0))
			if spec != "":
				add(turn, ring(0.1, 0.14), shine, Vector3(0, 0.14, 0.05), Vector3(90, 0, 0))
		"poseidon":
			add(body, cylinder(0.34, 0.2, 0.2, 12), material(MARBLE), Vector3(0, 0.1, 0))
			add(body, cylinder(0.3, 0.3, 0.04, 16), material(color, 0.9, 0.0, 0.1), Vector3(0, 0.19, 0))
			var trident := group(body, "bob", Vector3(0, 0.5, 0))
			add(trident, cylinder(0.022, 0.022, 0.6, 6), gold())
			add(trident, box(0.26, 0.03, 0.03), gold(), Vector3(0, 0.22, 0))
			for x in [-0.12, 0.0, 0.12]:
				add(trident, cylinder(0.0, 0.03, 0.22, 5), shine, Vector3(x, 0.34, 0))
		"zeus":
			_column(body, 0.42, 0.15)
			var spin := group(body, "spin", Vector3(0, 0.86, 0))
			# Two offset slabs read as a thunderbolt from every side.
			add(spin, box(0.09, 0.3, 0.05), shine, Vector3(0.05, 0.11, 0), Vector3(0, 0, -24))
			add(spin, box(0.09, 0.3, 0.05), shine, Vector3(-0.05, -0.11, 0), Vector3(0, 0, -24))
			add(spin, box(0.2, 0.06, 0.05), shine)
			add(spin, ring(0.25, 0.28), gold(), Vector3.ZERO, Vector3(75, 0, 0))
			if level >= 3:
				add(spin, ring(0.3, 0.32), shine, Vector3.ZERO, Vector3(75, 60, 0))
		"boreas":
			var ice := material(color, 0.9, 0.1, 0.12)
			add(body, cylinder(0.0, 0.16, 0.65, 5), ice, Vector3(0, 0.33, 0))
			for i in 4:
				var a := i * TAU / 4 + 0.4
				add(body, cylinder(0.0, 0.085, 0.36, 5), ice, Vector3(cos(a) * 0.19, 0.14, sin(a) * 0.19), Vector3(sin(a) * 25, 0, -cos(a) * 25))
			var spin := group(body, "spin", Vector3(0, 0.55, 0))
			for i in 3:
				var a := i * TAU / 3
				add(spin, cylinder(0.0, 0.05, 0.18, 4), shine, Vector3(cos(a) * 0.3, 0, sin(a) * 0.3))
		"hephaestus":
			add(body, cylinder(0.28, 0.33, 0.3, 8), material(DARK, 0.0, 0.3, 0.5), Vector3(0, 0.15, 0))
			for i in 4:
				var a := i * TAU / 4
				add(body, box(0.1, 0.12, 0.1), shine, Vector3(cos(a) * 0.28, 0.12, sin(a) * 0.28))
			var turn := group(body, "turn", Vector3(0, 0.36, 0))
			var barrels := [0.0] if spec != "b" else [-0.11, 0.11]
			for x: float in barrels:
				add(turn, cylinder(0.15, 0.17, 0.42, 10), material(Color("6b4630"), 0.0, 0.7, 0.4), Vector3(x, 0.12, -0.06), Vector3(-32, 0, 0))
				add(turn, cylinder(0.115, 0.115, 0.02, 10), shine, Vector3(x, 0.302, -0.174), Vector3(-32, 0, 0))
		"athena":
			_column(body, 0.2, 0.14)
			var bob := group(body, "bob", Vector3(0, 0.62, 0))
			add(bob, cylinder(0.26, 0.26, 0.05, 20), gold(), Vector3.ZERO, Vector3(62, 0, 0))
			add(bob, ring(0.15, 0.19), shine, Vector3(0, 0.02, 0.03), Vector3(62, 0, 0))
			add(bob, ball(0.07), shine, Vector3(0, 0.03, 0.04))
			add(bob, cylinder(0.018, 0.018, 0.85, 6), material(Color("7a5230")), Vector3(0.24, 0.05, -0.04), Vector3(0, 0, -8))
			add(bob, cylinder(0.0, 0.05, 0.18, 4), gold(), Vector3(0.3, 0.55, -0.04), Vector3(0, 0, -8))
	return root


static func _legs(parent: Node3D, mat: Material, spread: float, height: float, thick := 0.07) -> void:
	for i in 2:
		var leg := group(parent, "leg%d" % i, Vector3((i * 2 - 1) * spread, height, 0))
		add(leg, cylinder(thick, thick * 0.75, height, 6), mat, Vector3(0, -height / 2, 0))


static func _eyes(parent: Node3D, pos: Vector3, color := Color("ffdf70"), gap := 0.07, radius := 0.028) -> void:
	for x in [-gap, gap]:
		add(parent, ball(radius, 6), material(color, 3.0), pos + Vector3(x, 0, 0))


## Figures look towards -Z and are about one unit tall before scaling.
static func foe(type: String) -> Node3D:
	var root := Node3D.new()
	var color: Color = Defs.FOES[type].color
	var skin := material(color)
	var dark := material(color.darkened(0.45))
	var bone := material(Color("e8dfc8"))
	var bronze := material(Color("b07a3a"), 0.0, 0.8, 0.35)
	var body := group(root, "body")
	match type:
		"satyr":
			_legs(body, dark, 0.09, 0.3)
			add(body, ball(0.2), skin, Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(0.9, 1.1, 0.75))
			add(body, ball(0.15), material(color.lightened(0.2)), Vector3(0, 0.77, -0.03))
			for x in [-1, 1]:
				add(body, cylinder(0.0, 0.045, 0.2, 5), bone, Vector3(x * 0.1, 0.93, -0.02), Vector3(20, 0, x * -28))
			add(body, cylinder(0.0, 0.07, 0.14, 5), dark, Vector3(0, 0.64, -0.13), Vector3(160, 0, 0))
			_eyes(body, Vector3(0, 0.79, -0.16))
		"ant":
			for z in [0.24, 0.0, -0.24]:
				add(body, ball(0.17 if z != 0.0 else 0.12, 8), skin, Vector3(0, 0.26, z))
			for i in 6:
				var side := 1.0 if i % 2 == 0 else -1.0
				var leg := group(body, "leg%d" % i, Vector3(side * 0.1, 0.24, (i / 2 - 1) * 0.16))
				add(leg, cylinder(0.02, 0.015, 0.34, 4), dark, Vector3(side * 0.12, -0.07, 0), Vector3(0, 0, side * 58))
			_eyes(body, Vector3(0, 0.33, -0.37), Color("ff8a5a"), 0.08)
		"hoplite":
			_legs(body, bone, 0.09, 0.32, 0.05)
			add(body, cylinder(0.19, 0.13, 0.34, 8), bronze, Vector3(0, 0.5, 0))
			add(body, ball(0.14), bone, Vector3(0, 0.79, 0))
			add(body, ball(0.16), bronze, Vector3(0, 0.83, 0.02), Vector3.ZERO, Vector3(1, 0.95, 1))
			add(body, box(0.05, 0.16, 0.34), material(Color("a8322a")), Vector3(0, 1.0, 0.04))
			add(body, cylinder(0.24, 0.24, 0.05, 16), bronze, Vector3(-0.12, 0.5, -0.22), Vector3(90, 0, 0))
			add(body, ring(0.15, 0.19), material(Color("a8322a")), Vector3(-0.12, 0.5, -0.25), Vector3(90, 0, 0))
			add(body, cylinder(0.015, 0.015, 1.1, 5), dark, Vector3(0.25, 0.6, -0.05))
			_eyes(body, Vector3(0, 0.79, -0.14), Color("7dffea"), 0.055)
		"harpy":
			add(body, ball(0.17), skin, Vector3(0, 0.45, 0), Vector3(30, 0, 0), Vector3(0.85, 0.9, 1.3))
			add(body, ball(0.12), material(Color("d9b59a")), Vector3(0, 0.62, -0.2))
			add(body, ball(0.13, 8), dark, Vector3(0, 0.67, -0.16))
			for i in 2:
				var side := i * 2.0 - 1.0
				var wing := group(body, "wing%d" % i, Vector3(side * 0.12, 0.5, 0))
				add(wing, box(0.4, 0.03, 0.26), skin, Vector3(side * 0.2, 0, 0))
				add(wing, box(0.3, 0.025, 0.18), dark, Vector3(side * 0.5, 0.0, 0.06), Vector3(0, side * -18, 0))
			add(body, box(0.2, 0.02, 0.25), dark, Vector3(0, 0.38, 0.3), Vector3(-15, 0, 0))
			_eyes(body, Vector3(0, 0.63, -0.31), Color("ff7be0"), 0.05)
		"centaur":
			add(body, ball(0.22), skin, Vector3(0, 0.45, 0.12), Vector3.ZERO, Vector3(0.85, 0.85, 1.6))
			for i in 4:
				var leg := group(body, "leg%d" % i, Vector3(0.12 * (1 if i % 2 == 0 else -1), 0.42, -0.1 if i < 2 else 0.36))
				add(leg, cylinder(0.055, 0.035, 0.42, 6), dark, Vector3(0, -0.21, 0))
			add(body, cylinder(0.15, 0.13, 0.36, 8), material(Color("c99a78")), Vector3(0, 0.76, -0.14))
			add(body, ball(0.13), material(Color("c99a78")), Vector3(0, 1.04, -0.15))
			add(body, ball(0.14, 8), dark, Vector3(0, 1.08, -0.11))
			add(body, box(0.05, 0.05, 0.34), dark, Vector3(0, 0.5, 0.58), Vector3(40, 0, 0))
			add(body, cylinder(0.018, 0.018, 0.95, 5), bronze, Vector3(0.2, 0.75, -0.3), Vector3(75, 0, 0))
			_eyes(body, Vector3(0, 1.04, -0.27), Color("ffb65a"), 0.05)
		"siren":
			add(body, cylinder(0.12, 0.26, 0.5, 10), skin, Vector3(0, 0.28, 0))
			add(body, ball(0.15), material(Color("b8e8dc")), Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(0.9, 1.1, 0.75))
			add(body, ball(0.13), material(Color("b8e8dc")), Vector3(0, 0.88, -0.02))
			add(body, ball(0.16, 10), material(Color("d95f8f")), Vector3(0, 0.9, 0.05), Vector3.ZERO, Vector3(1, 1.15, 0.9))
			var spin := group(body, "spin", Vector3(0, 0.75, 0))
			for i in 3:
				var a := i * TAU / 3
				add(spin, ball(0.05, 8), material(Color("ff9ecb"), 2.5), Vector3(cos(a) * 0.42, 0, sin(a) * 0.42))
			_eyes(body, Vector3(0, 0.89, -0.14), Color("e0fff8"), 0.05)
		"cyclops":
			_legs(body, dark, 0.14, 0.3, 0.12)
			add(body, ball(0.3), skin, Vector3(0, 0.52, 0), Vector3.ZERO, Vector3(1, 0.95, 0.8))
			add(body, ball(0.19), skin, Vector3(0, 0.88, -0.05))
			add(body, ball(0.09, 10), material(Color("fff2b0"), 1.8), Vector3(0, 0.91, -0.2))
			add(body, ball(0.04, 8), material(Color("40100a")), Vector3(0, 0.91, -0.285))
			for x in [-1, 1]:
				add(body, cylinder(0.08, 0.1, 0.42, 7), skin, Vector3(x * 0.33, 0.46, -0.05), Vector3(15, 0, x * 14))
			add(body, cylinder(0.12, 0.05, 0.7, 7), material(Color("5d4028")), Vector3(0.4, 0.5, -0.3), Vector3(-60, 0, 0))
		"snake":
			_serpent(body, Vector3.ZERO, 1.0, skin, Color("ffe14d"))
		"minotaur":
			_legs(body, dark, 0.15, 0.3, 0.1)
			add(body, ball(0.32), skin, Vector3(0, 0.58, 0.02), Vector3.ZERO, Vector3(1.05, 1, 0.8))
			add(body, ball(0.18), dark, Vector3(0, 0.88, -0.2))
			add(body, ball(0.1), material(Color("c98a6a")), Vector3(0, 0.82, -0.36), Vector3.ZERO, Vector3(1, 0.8, 0.9))
			add(body, ring(0.03, 0.05), gold(), Vector3(0, 0.76, -0.44), Vector3(90, 0, 0))
			for x in [-1, 1]:
				add(body, cylinder(0.035, 0.06, 0.24, 6), bone, Vector3(x * 0.24, 0.98, -0.18), Vector3(0, 0, x * -70))
				add(body, cylinder(0.0, 0.035, 0.2, 6), bone, Vector3(x * 0.36, 1.1, -0.2), Vector3(-10, 0, x * -8))
				add(body, cylinder(0.1, 0.08, 0.4, 7), skin, Vector3(x * 0.37, 0.52, -0.05), Vector3(15, 0, x * 16))
			add(body, cylinder(0.02, 0.02, 0.95, 6), dark, Vector3(0.45, 0.55, -0.2))
			for x in [-1, 1]:
				add(body, cylinder(0.02, 0.16, 0.18, 3), bronze, Vector3(0.45 + x * 0.12, 0.95, -0.2), Vector3(0, 0, x * -90))
			_eyes(body, Vector3(0, 0.93, -0.35), Color("ff4a2a"), 0.08, 0.035)
		"medusa":
			for i in 7:
				var a := i * 0.75
				add(body, ball(0.2 - i * 0.02, 10), skin, Vector3(sin(a) * 0.16, 0.14, 0.05 + i * 0.13))
			add(body, cylinder(0.13, 0.18, 0.35, 10), skin, Vector3(0, 0.34, 0))
			add(body, cylinder(0.17, 0.12, 0.3, 8), gold(), Vector3(0, 0.6, 0))
			add(body, ball(0.15), material(Color("a8d8a0")), Vector3(0, 0.88, -0.03))
			var spin := group(body, "sway", Vector3(0, 0.95, 0.02))
			for i in 9:
				var a := i * TAU / 9
				add(spin, cylinder(0.02, 0.035, 0.26, 5), skin, Vector3(cos(a) * 0.15, 0.08, sin(a) * 0.12), Vector3(sin(a) * 55, 0, -cos(a) * 55))
				add(spin, ball(0.035, 6), material(Color("c7ff70"), 0.8), Vector3(cos(a) * 0.26, 0.15, sin(a) * 0.22))
			_eyes(body, Vector3(0, 0.9, -0.165), Color("d4ff4a"), 0.06, 0.04)
		"hydra":
			add(body, ball(0.34), skin, Vector3(0, 0.3, 0.15), Vector3.ZERO, Vector3(1, 0.75, 1.3))
			add(body, cylinder(0.0, 0.15, 0.55, 8), skin, Vector3(0, 0.2, 0.7), Vector3(80, 0, 0))
			for i in 5:
				var side := (i - 2) * 0.17
				var neck := group(body, "head%d" % i, Vector3(side, 0.35, -0.12 + absf(side) * 0.3))
				neck.rotation_degrees = Vector3(0, -side * 90, -side * 95)
				_serpent_neck(neck, skin, 1.0 - absf(side) * 0.5)
	return root


static func _serpent(parent: Node3D, at: Vector3, size: float, skin: Material, eye: Color) -> void:
	for i in 6:
		add(parent, ball((0.14 - i * 0.017) * size, 8), skin, at + Vector3(sin(i * 1.1) * 0.09, 0.12, i * 0.14 - 0.1) * size)
	add(parent, ball(0.13 * size, 8), skin, at + Vector3(0, 0.25, -0.25) * size, Vector3.ZERO, Vector3(0.9, 0.75, 1.2))
	_eyes(parent, at + Vector3(0, 0.3, -0.36) * size, eye, 0.06)


static func _serpent_neck(parent: Node3D, skin: Material, size: float) -> void:
	for i in 6:
		add(parent, ball((0.11 - i * 0.008) * size, 8), skin, Vector3(0, i * 0.11, -sin(i * 0.5) * 0.1) * size)
	add(parent, ball(0.11 * size, 8), skin, Vector3(0, 0.66, -0.2) * size, Vector3.ZERO, Vector3(0.9, 0.75, 1.35))
	_eyes(parent, Vector3(0, 0.71, -0.29) * size, Color("ff6a3a"), 0.05, 0.03)


# --- Scenery -----------------------------------------------------------------

static func rock(variant: int) -> Node3D:
	var root := Node3D.new()
	var leaf := material(Color("5d7a3a"))
	match variant % 4:
		0: # olive tree
			add(root, cylinder(0.06, 0.1, 0.5, 6), material(Color("6b4d33")), Vector3(0, 0.25, 0), Vector3(0, 0, 7))
			for p: Vector3 in [Vector3(0, 0.75, 0), Vector3(0.22, 0.62, 0.08), Vector3(-0.2, 0.64, -0.08), Vector3(0.02, 0.62, 0.2)]:
				add(root, ball(0.23, 8), leaf, p, Vector3.ZERO, Vector3(1, 0.8, 1))
		1: # boulders
			var stone := material(Color("7c766c"), 0.0, 0.0, 0.9)
			add(root, ball(0.36, 6), stone, Vector3(-0.05, 0.16, 0), Vector3(10, 30, 0), Vector3(1, 0.8, 0.9))
			add(root, ball(0.2, 5), stone, Vector3(0.26, 0.1, 0.2), Vector3(0, 60, 20))
		2: # cypresses
			for p: Vector3 in [Vector3(-0.14, 0, -0.08), Vector3(0.18, 0, 0.12)]:
				add(root, cylinder(0.0, 0.16, 1.15, 7), material(Color("355a35")), p + Vector3(0, 0.66, 0))
				add(root, cylinder(0.04, 0.05, 0.14, 5), material(Color("6b4d33")), p + Vector3(0, 0.07, 0))
		3: # ruin
			var stone := material(MARBLE.darkened(0.2))
			add(root, cylinder(0.17, 0.2, 0.42, 9), stone, Vector3(-0.18, 0.21, -0.1), Vector3(4, 0, 5))
			add(root, cylinder(0.16, 0.16, 0.5, 9), stone, Vector3(0.15, 0.16, 0.16), Vector3(0, 35, 90))
	return root


static func shrine(kind: String) -> Node3D:
	var root := Node3D.new()
	var color := Color("2f9dff") if kind == "height" else Color("ff5a1f")
	add(root, cylinder(0.48, 0.5, 0.06, 24), material(MARBLE.darkened(0.25)), Vector3(0, 0.03, 0))
	add(root, ring(0.4, 0.46), material(color, 1.8), Vector3(0, 0.06, 0))
	return root


static func gate() -> Node3D:
	var root := Node3D.new()
	for z in [-0.75, 0.75]:
		var side := group(root, "side", Vector3(0, 0, z))
		add(side, box(0.45, 1.7, 0.4), material(DARK), Vector3(0, 0.85, 0))
		add(side, cylinder(0.0, 0.2, 0.5, 4), material(DARK), Vector3(0, 1.95, 0))
		add(side, ball(0.09, 8), material(Color("b06bff"), 4.0), Vector3(0.25, 1.35, 0))
	add(root, box(0.5, 0.3, 2.0), material(DARK), Vector3(0, 1.7, 0))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/portal.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.7)
	add(root, quad, mat, Vector3(0.05, 0.85, 0), Vector3(0, 90, 0))
	var light := OmniLight3D.new()
	light.light_color = Color("9a4dff")
	light.light_energy = 1.4
	light.omni_range = 4.0
	light.position = Vector3(0.7, 1.0, 0)
	root.add_child(light)
	return root


static func pandora_box() -> Node3D:
	var root := Node3D.new()
	add(root, box(1.5, 0.12, 1.5), material(MARBLE), Vector3(0, 0.06, 0))
	add(root, box(1.1, 0.12, 1.1), material(MARBLE), Vector3(0, 0.18, 0))
	for x in [-0.6, 0.6]:
		for z in [-0.6, 0.6]:
			var post := group(root, "post", Vector3(x, 0.1, z))
			_column(post, 0.4, 0.08)
			add(post, ball(0.09, 8), material(Color("ffc857"), 3.0), Vector3(0, 0.66, 0))
	var body := group(root, "bob", Vector3(0, 0.5, 0))
	add(body, box(0.6, 0.36, 0.42), material(Color("6b2f45"), 0.0, 0.2, 0.4))
	for x in [-0.26, 0.0, 0.26]:
		add(body, box(0.05, 0.39, 0.45), gold(), Vector3(x, 0, 0))
	add(body, box(0.64, 0.05, 0.46), material(Color("ffd98a"), 4.0), Vector3(0, 0.2, 0))
	add(body, box(0.62, 0.14, 0.44), material(Color("6b2f45"), 0.0, 0.2, 0.4), Vector3(0, 0.33, 0.05), Vector3(14, 0, 0))
	add(body, box(0.66, 0.05, 0.48), gold(), Vector3(0, 0.29, 0.04), Vector3(14, 0, 0))
	var light := OmniLight3D.new()
	light.light_color = Color("ffc26b")
	light.light_energy = 1.1
	light.omni_range = 4.5
	light.position = Vector3(0, 1.3, 0)
	root.add_child(light)
	return root
