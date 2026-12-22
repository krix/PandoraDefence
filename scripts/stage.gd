class_name Stage
extends Node3D
## Everything around the battle: island, sea, ruin, storm, light and the graphics levels.

const LEVELS: Array[String] = ["Niedrig", "Mittel", "Hoch"]
const SETTINGS_PATH := "user://settings.cfg"

var camera: Camera3D
var fx: Fx
var grid_material := ShaderMaterial.new()
var quality := 2
## False once the player has chosen a level.
var automatic := true

var _env := Environment.new()
var _sun := DirectionalLight3D.new()
var _storm := DirectionalLight3D.new()
var _lens := CameraAttributesPractical.new()
var _rng := RandomNumberGenerator.new()
var _next_strike := 4.0
var _measured := 0.0
var _frames := 0


func _ready() -> void:
	_rng.seed = 7
	_light()
	_floor()
	_cliffs()
	_background()
	add_child(fx.motes(Color(1.0, 0.55, 0.28), 60, Vector3(9, 0.6, 5.5)))
	var file := ConfigFile.new()
	if file.load(SETTINGS_PATH) == OK:
		quality = clampi(file.get_value("graphics", "quality", 2), 0, 2)
		automatic = file.get_value("graphics", "automatic", true)
	apply_quality()


func choose_quality(level: int, by_player := true) -> void:
	quality = level
	automatic = automatic and not by_player
	var file := ConfigFile.new()
	file.load(SETTINGS_PATH)
	file.set_value("graphics", "quality", quality)
	file.set_value("graphics", "automatic", automatic)
	file.save(SETTINGS_PATH)
	apply_quality()


func apply_quality() -> void:
	var view := get_viewport()
	_env.ssao_enabled = quality >= 1
	_env.ssil_enabled = quality >= 2
	_env.ssr_enabled = quality >= 2
	_env.volumetric_fog_enabled = quality >= 1
	_lens.dof_blur_far_enabled = quality >= 2
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 0.7 if quality == 0 else 1.0
	view.mesh_lod_threshold = [4.0, 2.0, 1.0][quality]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][quality])


## Steps down on slow computers. Called while the title is showing.
func measure(delta: float) -> void:
	if not automatic or quality == 0:
		return
	_measured += delta
	# The first second goes to loading shaders.
	if _measured > 1.0:
		_frames += 1
	if _measured > 3.0:
		var rate := _frames / (_measured - 1.0)
		_measured = 0.0
		_frames = 0
		if rate < 50.0:
			choose_quality(quality - 1, false)
		else:
			automatic = false


func _process(delta: float) -> void:
	_next_strike -= delta
	_storm.light_energy = maxf(0.0, _storm.light_energy - delta * 5.0)
	if _next_strike < 0.0:
		_next_strike = randf_range(7.0, 18.0)
		strike(Vector3(randf_range(-14, 14), -1.0, randf_range(-24, -15)))


## Lightning over the sea.
func strike(at: Vector3, energy := 0.9) -> void:
	fx.bolt(PackedVector3Array([at + Vector3(randf_range(-3, 3), 14, -2), at]), Color("6f9dff"), 0.09, 0.07, 0.45, 5)
	_storm.light_energy = energy


func _light() -> void:
	_env.background_mode = Environment.BG_SKY
	_env.sky = Models.sky()
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.5
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.05
	_env.glow_enabled = true
	_env.glow_intensity = 0.75
	_env.glow_bloom = 0.03
	_env.glow_hdr_threshold = 1.1
	_env.ssao_radius = 0.9
	_env.ssao_intensity = 2.4
	_env.ssil_intensity = 1.2
	_env.ssr_max_steps = 48
	_env.volumetric_fog_density = 0.006
	_env.volumetric_fog_albedo = Color("a8b4c8")
	_env.volumetric_fog_ambient_inject = 0.25
	_env.volumetric_fog_length = 50.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.2
	_env.adjustment_saturation = 1.2
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Very old graphics cards: no light from the sky, so a plain one has to do.
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color("8090b0")
		_env.ambient_light_energy = 1.0
		_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		_env.adjustment_enabled = false
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)
	# A gap in the clouds: low evening sun from the left.
	_sun.rotation_degrees = Vector3(-30, -62, 0)
	_sun.light_color = Color("ffc08c")
	_sun.light_energy = 2.1
	_sun.light_volumetric_fog_energy = 1.4
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 42.0
	add_child(_sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-50, 130, 0)
	fill.light_color = Color("7fa0e0")
	fill.light_energy = 0.6
	fill.light_specular = 0.0
	add_child(fill)
	_storm.rotation_degrees = Vector3(-35, 175, 0)
	_storm.light_color = Color("a8c4ff")
	_storm.light_energy = 0.0
	add_child(_storm)
	_lens.dof_blur_far_distance = 27.0
	_lens.dof_blur_far_transition = 12.0
	_lens.dof_blur_amount = 0.06
	camera.attributes = _lens


func _at(x: float, y: float, height := 0.0) -> Vector3:
	return Vector3(x - (Defs.GRID_W - 1) * 0.5, height, y - (Defs.GRID_H - 1) * 0.5)


func _spun(size: float) -> Basis:
	return Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size)


func _floor() -> void:
	var tiles: Array[Array] = []
	for i in 6:
		var list: Array[Transform3D] = []
		tiles.append(list)
	var tufts: Array[Transform3D] = []
	for x in range(-1, Defs.GRID_W + 1):
		for y in range(-1, Defs.GRID_H + 1):
			var border := x < 0 or y < 0 or x >= Defs.GRID_W or y >= Defs.GRID_H
			if border and _rng.randf() < 0.24:
				for k in 3:
					tufts.append(Transform3D(_spun(_rng.randf_range(1.0, 1.9)), _at(x + _rng.randf_range(-0.4, 0.4), y + _rng.randf_range(-0.4, 0.4), -0.05)))
				continue
			var tilt := Basis.from_euler(Vector3(_rng.randf_range(-0.012, 0.012), 0, _rng.randf_range(-0.012, 0.012))) * Basis(Vector3.UP, _rng.randi_range(0, 3) * PI / 2)
			tiles[_rng.randi_range(0, 5)].append(Transform3D(tilt, _at(x, y, _rng.randf_range(-0.025, 0.008))))
			if _rng.randf() < 0.13:
				tufts.append(Transform3D(_spun(_rng.randf_range(0.6, 1.0)), _at(x + 0.48 * [-1, 1][_rng.randi() % 2], y + _rng.randf_range(-0.4, 0.4), -0.02)))
	for i in 6:
		Models.scatter(self, "tile%d" % i, tiles[i])
	Models.scatter(self, "grass", tufts, 0.03)
	var soil := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(Defs.GRID_W + 2.0, 1.0, Defs.GRID_H + 2.0)
	soil.mesh = box
	soil.position = Vector3(0, -0.56, 0)
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("14170c")
	earth.roughness = 0.95
	soil.material_override = earth
	add_child(soil)
	grid_material.shader = load("res://shaders/grid.gdshader")
	var lines := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(Defs.GRID_W, Defs.GRID_H)
	lines.mesh = plane
	lines.material_override = grid_material
	lines.position.y = 0.06
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)


func _cliffs() -> void:
	var stones: Array[Array] = []
	for i in 3:
		var list: Array[Transform3D] = []
		stones.append(list)
	for i in 190:
		var along := _rng.randf_range(-1, 1)
		var side := 1.0 if _rng.randf() < 0.55 else -1.0
		var p := Vector3(along * 9.7, 0, side * 6.25) if _rng.randf() < 0.6 else Vector3(side * 9.75, 0, along * 6.2)
		var s := _rng.randf_range(0.9, 1.9)
		p.y = -0.08 - s * 0.38
		var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
		stones[i % 3].append(Transform3D(turn.scaled(Vector3(s, s * 1.15, s)), p))
	for i in 26:
		var a := _rng.randf() * TAU
		var s := _rng.randf_range(0.6, 2.6)
		var p := Vector3(cos(a) * _rng.randf_range(12.5, 20), -1.35, sin(a) * _rng.randf_range(8.5, 16) - 2.0)
		stones[i % 3].append(Transform3D(_spun(1.0).scaled(Vector3(s, s * 0.8, s)), p))
	for i in 3:
		Models.scatter(self, "rock%d" % i, stones[i])


func _background() -> void:
	# A drowned temple behind the battlefield.
	var ruin := Models.put(self, "ruin")
	ruin.position = Vector3(-3.2, -2.6, -9.2)
	ruin.rotation = Vector3(0.05, 0.22, 0.06)
	for p: Array in [[Vector3(-8.7, 0, -5.4), 1.3], [Vector3(8.6, 0, -5.5), 1.45], [Vector3(-9.0, 0, 5.3), 1.0]]:
		var tree := Models.put(self, "cypress", "tree", {}, 0.010)
		tree.position = p[0]
		tree.scale = Vector3.ONE * p[1]
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 90)
	plane.subdivide_width = 300
	plane.subdivide_depth = 220
	sea.mesh = plane
	sea.position = Vector3(0, -1.25, -8)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/sea.gdshader")
	water.set_shader_parameter("noise_tex", Looks.noise_texture())
	sea.material_override = water
	add_child(sea)
