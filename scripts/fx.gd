class_name Fx
extends Node3D
## Short-lived effects: lightning, water, fire, smoke, light sheets, floating text and camera shake.

const MAX_BURSTS := 80
const MAX_TEXTS := 14
const MAX_RIBBONS := 150
## Modes of glow.gdshader.
const RIBBON := 0
const BALL := 1
const PORTAL := 2
const SHAFT := 3
const RING := 4
const STAR := 5

static var _glows: Dictionary[String, ShaderMaterial] = {}

var font: Font
var shake := 0.0
var camera: Camera3D

var _disc_shader: Shader = preload("res://shaders/disc.gdshader")
var _quad := QuadMesh.new()
var _spark := QuadMesh.new()
var _puff := QuadMesh.new()
var _flame := QuadMesh.new()
var _water: ArrayMesh
var _water_material := ShaderMaterial.new()
var _soot := StandardMaterial3D.new()
var _bursts := 0
var _texts := 0
var _ribbons := 0
var _ramps: Dictionary[String, Gradient] = {}
var _shrink := Curve.new()
var _swell := Curve.new()
var _flicker := Curve.new()


## Shared additive material; its strength is the instance parameter "fade".
static func glow(mode: int, color: Color, core := Color.WHITE, power := 1.0, billboard := false) -> ShaderMaterial:
	var key := "%d/%s/%s/%.2f/%s" % [mode, color.to_html(), core.to_html(), power, billboard]
	if not _glows.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/glow.gdshader")
		m.set_shader_parameter("noise_tex", Looks.noise_texture())
		m.set_shader_parameter("mode", mode)
		m.set_shader_parameter("color", color)
		m.set_shader_parameter("core", core)
		m.set_shader_parameter("power", power)
		m.set_shader_parameter("billboard", billboard)
		_glows[key] = m
	return _glows[key]


## One glowing square lying on the ground. The caller owns it.
static func new_sheet(mode: int, color: Color, core := Color.WHITE, power := 1.0) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = glow(mode, color, core, power)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.rotation.x = -PI / 2
	return node


func _ready() -> void:
	_quad.size = Vector2.ONE * 2.0
	_spark.size = Vector2.ONE * 0.12
	_spark.material = _particle_material(_soft_dot(), true)
	_puff.size = Vector2.ONE * 0.75
	_puff.material = _particle_material(_cloud(), false)
	_soot.albedo_texture = _cloud()
	_soot.albedo_color = Color(0.03, 0.02, 0.015, 0.9)
	_soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_soot.roughness = 1.0
	_soot.render_priority = -1
	_flame.size = Vector2.ONE * 0.62
	_flame.material = _particle_material(_cloud(true), true)
	_shrink.add_point(Vector2(0, 1))
	_shrink.add_point(Vector2(1, 0))
	_swell.add_point(Vector2(0, 0.35))
	_swell.add_point(Vector2(0.4, 0.85))
	_swell.add_point(Vector2(1, 1))
	_flicker.add_point(Vector2(0, 0.55))
	_flicker.add_point(Vector2(0.25, 1))
	_flicker.add_point(Vector2(1, 0.15))
	_water = _make_water_ring()
	_water_material.shader = preload("res://shaders/wave.gdshader")
	_water_material.set_shader_parameter("noise_tex", Looks.noise_texture())


func _particle_material(texture: Texture2D, bright: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = texture
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.disable_fog = bright
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if bright:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	else:
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.35
	return m


func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.75))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.98, 0.5)
	return t


## Torn round cloud for smoke, or thin licking strands for flames.
func _cloud(strands := false) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var image := Image.create_empty(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := smoothstep(0.0, 0.55, (1.0 - r) * 1.25 + (n - 0.5) * 1.1 - 0.12) * smoothstep(1.0, 0.8, r)
			var light := 0.72 + n * 0.4
			if strands:
				var fold := 1.0 - absf(noise.get_noise_2d(x * 1.3 + 300.0, y * 0.8)) * 3.2
				a = smoothstep(1.0, 0.15, r) * smoothstep(0.1, 1.0, fold)
				light = 0.5 + 0.6 * a
			image.set_pixel(x, y, Color(light, light, light, clampf(a, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Breaking wave bent into a ring of radius 1.
func _make_water_ring() -> ArrayMesh:
	var profile: Array[Vector2] = [Vector2(0.62, 0), Vector2(0.74, 0.08), Vector2(0.84, 0.22), Vector2(0.92, 0.34), Vector2(0.985, 0.36), Vector2(1.02, 0.28), Vector2(1.0, 0.18), Vector2(1.02, 0.08), Vector2(1.06, 0)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 65:
		var a := TAU * i / 64.0
		for k in profile.size():
			tool.set_uv(Vector2(i / 64.0, float(k) / (profile.size() - 1)))
			tool.add_vertex(Vector3(cos(a) * profile[k].x, profile[k].y, sin(a) * profile[k].x))
	var n := profile.size()
	for i in 64:
		for k in n - 1:
			var at := i * n + k
			for j: int in [at, at + 1, at + n, at + 1, at + n + 1, at + n]:
				tool.add_index(j)
	tool.generate_normals()
	return tool.commit()


# --- Light sheets --------------------------------------------------------------

## A flat disc or ring on the ground. The caller owns it.
func disc(radius: float, color: Color, fill := 0.08, width := 0.04) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = _disc_shader
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("fill", fill)
	mat.set_shader_parameter("width", width)
	mat.set_shader_parameter("noise_tex", Looks.noise_texture())
	var node := _plain(_quad, mat)
	node.rotation_degrees.x = -90
	node.scale = Vector3.ONE * maxf(radius, 0.01)
	return node


## Burnt ground. The caller owns it.
func scorch(radius: float) -> MeshInstance3D:
	var node := _plain(_quad, _soot)
	node.rotation = Vector3(-PI / 2, randf() * TAU, 0)
	node.scale = Vector3.ONE * radius
	return node


func _plain(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _fade_out(node: MeshInstance3D, power: float, time: float) -> Tween:
	node.set_instance_shader_parameter("fade", power)
	var tween := node.create_tween().set_parallel()
	tween.tween_method(func(v: float) -> void: node.set_instance_shader_parameter("fade", v), power, 0.0, time).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)
	return tween


func wave(at: Vector3, radius: float, color: Color, time := 0.45, _width := 0.12, power := 1.2) -> void:
	var node := _plain(_quad, glow(RING, color, color.lerp(Color.WHITE, 0.6)))
	add_child(node)
	node.position = at + Vector3(0, 0.08, 0)
	node.rotation_degrees.x = -90
	node.scale = Vector3.ONE * 0.1
	_fade_out(node, power, time)
	node.create_tween().tween_property(node, "scale", Vector3.ONE * radius, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Star of light at the point of impact.
func star(at: Vector3, size: float, color: Color, time := 0.2, power := 1.2) -> void:
	var node := _plain(_quad, glow(STAR, color, Color.WHITE, 1.0, true))
	add_child(node)
	node.position = at
	node.scale = Vector3.ONE * size
	_fade_out(node, power, time)


## Ring of water that rolls outwards and breaks.
func tide(at: Vector3, radius: float, time := 0.7, height := 1.0) -> void:
	var node := _plain(_water, _water_material)
	add_child(node)
	node.position = at
	node.rotation.y = randf() * TAU
	node.scale = Vector3(0.25, height, 0.25)
	_fade_out(node, 1.0, time)
	node.create_tween().tween_property(node, "scale", Vector3(radius, height * 0.8, radius), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


# --- Particles -----------------------------------------------------------------

func burst(at: Vector3, color: Color, amount := 12, speed := 3.0, time := 0.5, smoke := false, gravity := -7.0) -> void:
	if _bursts >= MAX_BURSTS:
		return
	_bursts += 1
	var p := CPUParticles3D.new()
	p.mesh = _puff if smoke else _spark
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = time * (1.8 if smoke else 1.0)
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = speed if smoke else 0.0
	p.damping_max = speed * 1.5 if smoke else 0.0
	p.gravity = Vector3(0, gravity, 0) if not smoke else Vector3(0, 0.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _swell if smoke else _shrink
	p.color_ramp = _ramp(color, smoke)
	p.angle_max = 360.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = at
	p.emitting = true
	p.tree_exited.connect(func() -> void: _bursts -= 1)
	var clock := p.create_tween()
	clock.tween_interval(p.lifetime + 0.15)
	clock.tween_callback(p.queue_free)


func _ramp(color: Color, smoke: bool) -> Gradient:
	var key := color.to_html() + str(smoke)
	if not _ramps.has(key):
		var g := Gradient.new()
		var strong := color if smoke else Color(color.r * color.r * 3.5, color.g * color.g * 3.5, color.b * color.b * 3.5)
		strong.a = 0.55 if smoke else 1.0
		g.set_color(0, strong)
		g.set_color(1, Color(color, 0.0))
		_ramps[key] = g
	return _ramps[key]


## Burning flames that last as long as the node. The caller owns it.
func fire(size := 1.0, amount := 14, spread := 0.12) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _flame
	p.amount = amount
	p.lifetime = 0.65
	p.randomness = 0.4
	p.preprocess = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.7 * size
	p.initial_velocity_max = 1.5 * size
	p.gravity = Vector3(0, 0.8, 0)
	p.angle_max = 360.0
	p.angular_velocity_min = -120.0
	p.angular_velocity_max = 120.0
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 0.95 * size
	p.scale_amount_curve = _flicker
	if not _ramps.has("fire"):
		var g := Gradient.new()
		g.set_color(0, Color(3.2, 1.7, 0.45, 0.8))
		g.set_color(1, Color(0.5, 0.05, 0.0, 0.0))
		g.add_point(0.35, Color(2.8, 0.75, 0.08, 0.8))
		g.add_point(0.7, Color(1.4, 0.22, 0.01, 0.5))
		_ramps["fire"] = g
	p.color_ramp = _ramps["fire"]
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Slowly drifting sparks for places of power. The caller owns it.
func motes(color: Color, amount: int, reach: Vector3, rise := 0.35) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _spark
	p.amount = amount
	p.lifetime = 3.5
	p.preprocess = 3.5
	p.randomness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = reach
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = rise * 0.4
	p.initial_velocity_max = rise * 1.4
	p.gravity = Vector3(0.04, 0.05, 0)
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.38
	p.scale_amount_curve = _flicker
	p.color_ramp = _ramp(color, false)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


# --- Ribbons ---------------------------------------------------------------------

## Glowing band along the points, turned to the camera.
func ribbon(points: PackedVector3Array, width: float, color: Color, core: Color, power := 1.5, time := 0.25) -> void:
	if _ribbons >= MAX_RIBBONS:
		return
	_ribbons += 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var last := points.size() - 1
	for i in points.size():
		var ahead := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		var side := ahead.cross((camera.position - points[i]).normalized()).normalized()
		var t := float(i) / last
		var w := width * minf(1.0, sin(t * PI) * 1.6 + 0.3)
		for s: float in [0.0, 1.0]:
			tool.set_uv(Vector2(t, s))
			tool.add_vertex(points[i] + side * (s * 2.0 - 1.0) * w)
	var node := _plain(tool.commit(), glow(RIBBON, color, core))
	add_child(node)
	node.tree_exited.connect(func() -> void: _ribbons -= 1)
	_fade_out(node, power, time)


## Jagged lightning through all points, with side branches.
func bolt(points: PackedVector3Array, color: Color, width := 0.07, jitter := 0.12, time := 0.28, forks := 2) -> void:
	for i in points.size() - 1:
		var way := PackedVector3Array([points[i], points[i + 1]])
		# Midpoint displacement gives jagged, self-similar bolts.
		var size := points[i].distance_to(points[i + 1]) * jitter
		for round_index in 5:
			var next := PackedVector3Array()
			for k in way.size() - 1:
				next.append(way[k])
				next.append((way[k] + way[k + 1]) / 2 + Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * size)
			next.append(way[-1])
			way = next
			size *= 0.52
		ribbon(way, width * 6.0, color * Color(1, 1, 1) * 0.32, Color.BLACK, 0.9, time)
		ribbon(way, width, color, Color("fffbe8"), 2.6, time)
		for k in forks:
			var start := way[randi_range(6, 26)]
			var goal := start + (points[i + 1] - points[i]).normalized() * randf_range(0.3, 0.9) + Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.3), randf_range(-0.6, 0.6))
			bolt(PackedVector3Array([start, goal]), color, width * 0.45, 0.16, time * 0.8, 0)


## Curling breath of wind.
func gust(from: Vector3, to: Vector3, color: Color, strands := 3) -> void:
	for i in strands:
		var way := PackedVector3Array()
		var turn := randf() * TAU
		for k in 20:
			var t := k / 19.0
			var r := 0.05 + 0.24 * t
			way.append(from.lerp(to, t * 1.12) + Vector3(cos(t * 6.0 + turn) * r, sin(t * 6.0 + turn) * r * 0.7, sin(t * 5.0 + turn) * r))
		ribbon(way, 0.05, color, Color(color.lerp(Color.WHITE, 0.6)) * 0.5, 0.75, 0.4)


func flash(at: Vector3, color: Color, energy := 4.0, time := 0.25, reach := 4.0) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	light.position = at
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, time)
	tween.tween_callback(light.queue_free)


func text(at: Vector3, content: String, color: Color, size := 56, time := 0.9) -> void:
	# Large texts announce bosses and always show.
	if _texts >= MAX_TEXTS and size < 60:
		return
	_texts += 1
	var label := Label3D.new()
	label.text = content
	label.font = font
	label.font_size = size
	label.pixel_size = 0.006
	label.outline_size = 14
	label.modulate = color
	label.outline_modulate = Color(0.02, 0.02, 0.06, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 5
	label.outline_render_priority = 4
	add_child(label)
	label.position = at
	label.scale = Vector3.ONE * 0.4
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", at.y + 0.8, time)
	tween.tween_property(label, "modulate:a", 0.0, time * 0.4).set_delay(time * 0.6)
	tween.tween_property(label, "outline_modulate:a", 0.0, time * 0.4).set_delay(time * 0.6)
	tween.chain().tween_callback(func() -> void:
		_texts -= 1
		label.queue_free())


func add_shake(amount: float) -> void:
	shake = minf(1.0, shake + amount)
