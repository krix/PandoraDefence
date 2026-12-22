class_name Fx
extends Node3D
## Short-lived effects: bolts, rings, sparks, floating text and camera shake.

const MAX_BURSTS := 70
const MAX_TEXTS := 14

var noise: Texture2D
var font: Font
var shake := 0.0

var _disc_shader: Shader = preload("res://shaders/disc.gdshader")
var _quad := QuadMesh.new()
var _spark := BoxMesh.new()
var _puff := SphereMesh.new()
var _bursts := 0
var _texts := 0
var _ramps: Dictionary[String, Gradient] = {}
var _fade_curve := Curve.new()


func _ready() -> void:
	_quad.size = Vector2.ONE * 2.0
	_spark.size = Vector3.ONE * 0.07
	_puff.radius = 0.14
	_puff.height = 0.28
	_puff.radial_segments = 8
	_puff.rings = 4
	_fade_curve.add_point(Vector2(0, 1))
	_fade_curve.add_point(Vector2(1, 0))
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark.material = spark_mat
	var puff_mat := StandardMaterial3D.new()
	puff_mat.vertex_color_use_as_albedo = true
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.roughness = 1.0
	_puff.material = puff_mat


## A flat disc or ring on the ground. The caller owns it.
func disc(radius: float, color: Color, fill := 0.08, width := 0.04) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = _disc_shader
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("fill", fill)
	mat.set_shader_parameter("width", width)
	mat.set_shader_parameter("noise_tex", noise)
	var node := MeshInstance3D.new()
	node.mesh = _quad
	node.material_override = mat
	node.rotation_degrees.x = -90
	node.scale = Vector3.ONE * maxf(radius, 0.01)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func wave(at: Vector3, radius: float, color: Color, time := 0.45, width := 0.12, power := 1.4) -> void:
	var node := disc(0.1, color, 0.18, width)
	add_child(node)
	node.position = at + Vector3(0, 0.08, 0)
	var mat: ShaderMaterial = node.material_override
	mat.set_shader_parameter("strength", power)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE * radius, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "shader_parameter/strength", 0.0, time).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)


func burst(at: Vector3, color: Color, amount := 12, speed := 3.0, time := 0.5, smoke := false, gravity := -7.0) -> void:
	if _bursts >= MAX_BURSTS:
		return
	_bursts += 1
	var p := CPUParticles3D.new()
	p.mesh = _puff if smoke else _spark
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = time
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _fade_curve
	p.color_ramp = _ramp(color, smoke)
	p.angle_max = 360.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(time + 0.15, false).timeout.connect(func() -> void:
		_bursts -= 1
		p.queue_free())


func _ramp(color: Color, smoke: bool) -> Gradient:
	var key := color.to_html() + str(smoke)
	if not _ramps.has(key):
		var g := Gradient.new()
		var strong := color if smoke else color * 1.8
		strong.a = 0.75 if smoke else 1.0
		g.set_color(0, strong)
		g.set_color(1, Color(color, 0.0) if smoke else Color(0, 0, 0, 0))
		_ramps[key] = g
	return _ramps[key]


## Jagged glowing line; points are world positions.
func bolt(points: PackedVector3Array, color: Color, width := 0.07, jitter := 0.16, time := 0.22) -> void:
	for layer in 2:
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in points.size() - 1:
			var previous := points[i]
			var steps := maxi(3, int(points[i].distance_to(points[i + 1]) * 4.0))
			for k in range(1, steps + 1):
				var p := points[i].lerp(points[i + 1], float(k) / steps)
				if k < steps:
					p += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * jitter
				_segment(mesh, previous, p, width * (1.0 if layer == 0 else 2.6))
				previous = p
		mesh.surface_end()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = color.lerp(Color.WHITE, 0.6) * 2.2 if layer == 0 else color * 0.35
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		var tween := node.create_tween()
		tween.tween_property(mat, "albedo_color", Color.BLACK, time)
		tween.tween_callback(node.queue_free)


func _segment(mesh: ImmediateMesh, a: Vector3, b: Vector3, width: float) -> void:
	# Two crossed ribbons are visible from every camera angle.
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized() * width * 0.5
	for s: Vector3 in [side, dir.cross(side)]:
		for v: Vector3 in [a - s, a + s, b + s, a - s, b + s, b - s]:
			mesh.surface_add_vertex(v)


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
