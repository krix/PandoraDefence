extends Node3D
## Draws the simulation, handles input and connects both with the interface.

const STEP := 1.0 / 60.0
const FOE_SCALE := 1.25
const SPEEDS: Array[float] = [1.0, 2.0, 3.0]
const SAVE_PATH := "user://records.cfg"
const ZOOM_IN := 0.45
## A finger that travels less than this has tapped, in interface units.
const TAP_SLOP := 22.0
const NOWHERE := Vector2(-1, -1)
const COMBO_TEXT := {
	"overload": ["ÜBERLADEN", Color("ffe27a"), "Nass + Blitz: Überladung verdoppelt den Schaden."],
	"freeze": ["GEFROREN", Color("bfe9ff"), "Nass + Kälte: Der Gegner gefriert und steht still."],
	"steam": ["DAMPF", Color("ffd0b0"), "Nass + Feuer: Eine Dampfexplosion trifft alle in der Nähe."],
	"shatter": ["ZERSPLITTERT", Color("e8f6ff"), "Gefroren + Pfeil: Dreifacher Schaden."],
}

var sim: Sim
var ui: GameUi
var fx := Fx.new()
var stage := Stage.new()
var sfx := Sfx.new()
var in_menu := true
var paused := false
var speed_index := 0
var build_type := ""
var spell := ""
var selected: Sim.Tower
var hover := Vector2i(-1, -1)
var best_wave := 0
var wins := 0
## True on tablets and phones, and as soon as a finger touches the screen.
var touch := false

var _accumulator := 0.0
var _slow_motion := 0.0
var _camera := Camera3D.new()
var _camera_zoom := 1.0
## Where the camera looks, relative to the middle of the board.
var _camera_pan := Vector2.ZERO
var _camera_target := Vector3.ZERO
var _camera_offset := Vector3.ZERO
## Fingers on the board: index -> position.
var _fingers: Dictionary[int, Vector2] = {}
var _finger_from := NOWHERE
var _finger_moved := false
## Where a finger shows a building or a spell, else NOWHERE.
var _aim_at := NOWHERE
var _world := Node3D.new()
var _grid_glow := 0.0
var _path_node := MeshInstance3D.new()
var _path_material := ShaderMaterial.new()
var _ghost: Node3D
var _ghost_type := ""
var _ghost_ring: MeshInstance3D
var _select_ring: MeshInstance3D
var _preview_cell := Vector2i(-2, -2)
var _foe_views: Dictionary[int, Dictionary] = {}
var _tower_views: Dictionary[int, Node3D] = {}
var _shot_views: Dictionary[int, Node3D] = {}
var _pool_views: Dictionary[int, Node3D] = {}
var _seen_combos: Dictionary[String, bool] = {}
var _combo_text_at := 0.0
var _sky_bolt_at := 0.0
var _arrow_mesh: PrismMesh
var _health_material := ShaderMaterial.new()
var _box: Node3D
var _time := 0.0


func _ready() -> void:
	_load_records()
	add_child(sfx)
	_camera.fov = 32.0
	add_child(_camera)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--schrift="):
			UiStyle.use(arg.trim_prefix("--schrift="))
	if UiStyle.style_name == "":
		UiStyle.use("marble")
	fx.font = UiStyle.title
	fx.camera = _camera
	add_child(fx)
	stage.camera = _camera
	stage.fx = fx
	add_child(stage)
	add_child(_world)
	_select_ring = fx.disc(1.0, Color("ffd98a"), 0.05, 0.03)
	_ghost_ring = fx.disc(1.0, Color("9fe8ff"), 0.08, 0.03)
	for ring: MeshInstance3D in [_select_ring, _ghost_ring]:
		ring.visible = false
		add_child(ring)
	_path_material.shader = load("res://shaders/path.gdshader")
	_path_node.material_override = _path_material
	_path_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_path_node)
	_health_material.shader = load("res://shaders/health.gdshader")
	_health_material.render_priority = 3
	ui = GameUi.new()
	ui.game = self
	add_child(ui)
	_new_sim()
	if Web.is_tablet():
		use_touch()
	Web.listen(_on_back, _on_hide)
	ui.show_title()
	_warm_up()


## Larger interface, no hints about mouse and keys.
func use_touch() -> void:
	if touch:
		return
	touch = true
	get_window().content_scale_factor = 1.25
	ui.use_touch()


## Loads all figures and shows every kind of surface once under the floor.
## Otherwise a browser stops for a moment when something appears for the first time.
func _warm_up() -> void:
	if not OS.has_feature("web"):
		return
	var stand := Node3D.new()
	stand.position.y = -0.6
	stand.scale = Vector3.ONE * 0.3
	add_child(stand)
	stand.add_child(Models.tower("poseidon", 1, "", true))
	stand.add_child(fx.fire())
	stand.add_child(fx.scorch(0.5))
	stand.add_child(fx.disc(0.5, Color.WHITE))
	var below := Vector3(0, -0.6, 0)
	fx.burst(below, Color.WHITE, 2, 0.1, 0.2, true)
	fx.tide(below, 0.3, 0.3, 0.2)
	fx.star(below, 0.1, Color.WHITE)
	fx.text(below, "0", Color.TRANSPARENT, 34, 0.2)
	for type: String in Defs.FOES:
		await get_tree().process_frame
		var figure := Models.foe(type)
		stand.add_child(figure)
		var body: MeshInstance3D = figure.get_node("body")
		if type == "satyr":
			body.material_override = Looks.material(body.mesh, "gone", {}, 0.0, true)
	for type: String in Defs.TOWERS:
		for level in [1, 2, 3]:
			await get_tree().process_frame
			stand.add_child(Models.tower(type, level, "" if level < 3 or type == "column" else "a"))
	await get_tree().process_frame
	stand.queue_free()


# --- World setup -------------------------------------------------------------

func _new_sim(run_seed := 0) -> void:
	sim = Sim.new(run_seed)
	sim.event.connect(_on_event)
	selected = null
	build_type = ""
	spell = ""
	paused = false
	_camera_zoom = 1.0
	_camera_pan = Vector2.ZERO
	_slow_motion = 0.0
	_accumulator = 0.0
	for child in _world.get_children():
		child.queue_free()
	_foe_views.clear()
	_tower_views.clear()
	_shot_views.clear()
	_pool_views.clear()
	for c: Vector2i in sim.rocks:
		var rock := Models.rock(hash(c))
		rock.position = to_world(Vector2(c))
		rock.rotation.y = hash(c * 7) % 628 / 100.0
		_world.add_child(rock)
	for c: Vector2i in sim.shrines:
		var shrine := Models.shrine(sim.shrines[c])
		shrine.position = to_world(Vector2(c))
		_world.add_child(shrine)
	var gate := Models.gate()
	gate.position = to_world(Vector2(sim.entry) - Vector2(1.05, 0.1))
	# Turned halfway to the camera, so that the portal is visible.
	gate.rotation.y = 0.85
	_world.add_child(gate)
	_box = Models.pandora_box()
	_box.position = to_world(Vector2(sim.goal))
	_box.rotation.y = -0.5
	_box.add_child(fx.motes(Color("ffc860"), 26, Vector3(0.7, 0.5, 0.6), 0.6))
	gate.add_child(fx.motes(Color("b060ff"), 26, Vector3(0.8, 0.8, 0.5)))
	for x: float in [-0.72, 0.72]:
		for z: float in [-0.6, 0.6]:
			var torch := fx.fire(0.42, 8, 0.03)
			torch.position = Vector3(x, 0.5, z)
			_box.add_child(torch)
	_world.add_child(_box)
	_draw_path()


func start_run() -> void:
	in_menu = false
	if sim.wave > 0 or not sim.boons.is_empty():
		_new_sim()
	ui.enter_game()


func to_menu() -> void:
	in_menu = true
	_new_sim()
	ui.show_title()


func to_world(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x - (Defs.GRID_W - 1) * 0.5, height, p.y - (Defs.GRID_H - 1) * 0.5)


func _mouse_grid() -> Vector2:
	if touch and _aim_at == NOWHERE:
		return Vector2(-100, -100)
	var mouse := _aim_at if touch else get_viewport().get_mouse_position()
	var from := _camera.project_ray_origin(mouse)
	var dir := _camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return Vector2(-100, -100)
	var p: Vector3 = hit
	return Vector2(p.x + (Defs.GRID_W - 1) * 0.5, p.z + (Defs.GRID_H - 1) * 0.5)


# --- Frame loop --------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_slow_motion = maxf(0.0, _slow_motion - delta)
	var rate := SPEEDS[speed_index] * (0.25 if _slow_motion > 0.0 else 1.0)
	Engine.time_scale = 0.0001 if paused else rate
	if not paused and not in_menu:
		# `delta` is already scaled by the engine.
		_accumulator = minf(_accumulator + delta, 0.2)
		while _accumulator >= STEP:
			_accumulator -= STEP
			sim.step(STEP)
	_update_hover()
	_sync_foes(delta)
	_sync_towers(delta)
	_sync_shots()
	_update_camera(delta)
	_box.get_node("lamp").light_energy = 2.0 + sin(_time * 7.0) * 0.2 + sin(_time * 11.3) * 0.15
	if in_menu:
		stage.measure(delta)
	elif not paused:
		stage.adapt()
	ui.update_hud()


func _update_camera(delta: float) -> void:
	fx.shake = maxf(0.0, fx.shake - delta * 1.8)
	var sway := Vector2.ZERO
	if in_menu:
		sway = Vector2(sin(_time * 0.15) * 3.0, cos(_time * 0.12) * 1.0)
	elif not touch:
		var view := get_viewport().get_visible_rect().size
		sway = (get_viewport().get_mouse_position() / view - Vector2(0.5, 0.5)).clampf(-0.5, 0.5) * 0.5
	var target := Vector3(sway.x * 0.5 + _camera_pan.x, 0, 0.75 + _camera_pan.y)
	var offset := (_camera_arm() + Vector3(sway.x, 0, sway.y)) * _camera_zoom * (1.0 if not in_menu else 0.9)
	# Game time may run fast, slow or not at all; fingers want an answer at once.
	var follow := 1.0 - exp(-delta / maxf(Engine.time_scale, 0.0001) * 18.0) if touch and not in_menu else 1.0 - exp(-delta * 5.0)
	if _camera_offset == Vector3.ZERO:
		follow = 1.0
	_camera_target = _camera_target.lerp(target, follow)
	_camera_offset = _camera_offset.lerp(offset, follow)
	_camera.position = _camera_target + _camera_offset
	_camera.look_at(_camera_target)
	var s := fx.shake * fx.shake * 0.35
	_camera.h_offset = randf_range(-s, s)
	_camera.v_offset = randf_range(-s, s)


## From the target to the camera. Screens narrower than 16:9 need more distance to show the whole board.
func _camera_arm() -> Vector3:
	var view := get_viewport().get_visible_rect().size
	return Vector3(0, 17.2, 14.6) * maxf(1.0, 16.0 / 9.0 / (view.x / view.y))


## Point on the ground under a place on the screen, seen from the target at zoom 1.
func _ground_under(at: Vector2) -> Vector2:
	var arm := _camera_arm()
	var ray := _camera.project_ray_normal(at)
	if ray.y > -0.01:
		return Vector2.ZERO
	var p := arm + ray * (arm.y / -ray.y)
	return Vector2(p.x, p.z)


## Moves and zooms so that the ground stays under the fingers.
func _drag_camera(from: Vector2, to: Vector2, pinch := 1.0) -> void:
	var zoom := clampf(_camera_zoom / pinch, ZOOM_IN, 1.0)
	var pan := _camera_pan + _ground_under(from) * _camera_zoom - _ground_under(to) * zoom
	# At full view there is nothing to move, close up every corner can be reached.
	var room := Vector2(Defs.GRID_W, Defs.GRID_H) * 0.5 * clampf((1.0 - zoom) * 1.6, 0.0, 1.0)
	_camera_zoom = zoom
	_camera_pan = pan.clamp(-room, room)


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child in node.find_children("*", "MeshInstance3D", true, false):
		out.append(child)
	return out


## Slides a value of a figure towards its goal and tells the shader only when it moves.
func _blend(view: Dictionary, id: String, goal: float, speed: float) -> float:
	view[id] = move_toward(view[id], goal, speed)
	return view[id]


func _show_state(view: Dictionary, f: Sim.Foe, delta: float) -> void:
	var body: MeshInstance3D = view.body
	var frozen := f.frozen > 0.0
	var state := Vector4(
		_blend(view, "wet", 1.0 if f.wet > 0.0 and not frozen else 0.0, delta * 5.0),
		_blend(view, "ice", 1.0 if frozen else 0.45 if f.slow_t > 0.0 and f.slow >= 0.3 else 0.0, delta * 5.0),
		_blend(view, "burn", 1.0 if f.burn > 0.0 else 0.0, delta * 4.0),
		_blend(view, "stone", 1.0 if f.stun > 0.0 and not frozen else 0.0, delta * 6.0) * 0.35)
	if state != view.state:
		view.state = state
		body.set_instance_shader_parameter("state", state)
	body.set_instance_shader_parameter("charm", _blend(view, "charm", 1.0 if f.charm > 0.0 else 0.0, delta * 4.0))
	if f.hp < view.hp - f.max_hp * 0.01:
		view.hit = 1.0
	view.hp = f.hp
	body.set_instance_shader_parameter("hit", _blend(view, "hit", 0.0, delta * 6.0))
	view.shards.visible = frozen
	if f.burn > 0.0 and view.flames == null:
		view.flames = fx.fire(0.8, 12, 0.2)
		view.flames.position.y = 0.45
		view.node.add_child(view.flames)
	if view.flames != null:
		view.flames.emitting = f.burn > 0.0


func _sync_foes(delta: float) -> void:
	for f in sim.foes:
		if not _foe_views.has(f.id):
			_add_foe_view(f)
		var view := _foe_views[f.id]
		var node: Node3D = view.node
		var height := 0.95 + sin(_time * 3.0 + f.id) * 0.1 if f.fly else 0.0
		var goal := to_world(f.pos, height)
		var moved := goal - node.position
		node.position = node.position.lerp(goal, 1.0 - exp(-delta * 18.0))
		moved.y = 0
		if moved.length() > 0.004 and f.charm <= 0.0:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-moved.x, -moved.z), 1.0 - exp(-delta * 9.0))
		# The steps follow the distance covered, so feet do not slide.
		var size: float = f.def.size * FOE_SCALE
		var steps: float = f.pos.distance_to(view.last) / (0.95 * size)
		view.last = f.pos
		if f.frozen <= 0.0 and f.stun <= 0.0:
			steps = maxf(steps, delta * (1.7 if f.fly else 0.12))
		view.walk = fposmod(view.walk + minf(steps, 0.2), 1.0)
		view.body.set_instance_shader_parameter("phase", view.walk)
		if f.type == "hydra":
			view.body.set_instance_shader_parameter("necks", 5.0 + f.heads)
		_show_state(view, f, delta)
		var bar: MeshInstance3D = view.bar
		bar.visible = f.hp < f.max_hp and not f.boss
		bar.set_instance_shader_parameter("ratio", clampf(f.hp / f.max_hp, 0.0, 1.0))
		if f.wet > 0.0 and randf() < delta * 2.0:
			fx.burst(node.position + Vector3(0, 0.4, 0), Color("4fb8ff"), 3, 0.8, 0.4)
	var alive := {}
	for f in sim.foes:
		alive[f.id] = true
	for id: int in _foe_views.keys():
		if not alive.has(id):
			_let_go(_foe_views[id])
			_foe_views.erase(id)


## The defeated burn away; those who reached the box just vanish.
func _let_go(view: Dictionary) -> void:
	var node: Node3D = view.node
	var body: MeshInstance3D = view.body
	if view.hp > 0.0 and not view.get("slain", false):
		node.queue_free()
		return
	view.bar.hide()
	view.shards.hide()
	if view.flames != null:
		view.flames.emitting = false
	body.material_override = Looks.material(body.mesh, "gone", {}, 0.0, true)
	var tween := node.create_tween()
	tween.tween_method(func(v: float) -> void: body.set_instance_shader_parameter("gone", v), 0.0, 1.0, 0.7)
	tween.tween_callback(node.queue_free)


func _add_foe_view(f: Sim.Foe) -> void:
	var node := Models.foe(f.type)
	var size: float = f.def.size * FOE_SCALE
	node.scale = Vector3.ONE * size
	node.position = to_world(f.pos, 0.95 if f.fly else 0.0)
	node.rotation.y = -PI / 2
	_world.add_child(node)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.1)
	var bar := MeshInstance3D.new()
	bar.mesh = quad
	bar.material_override = _health_material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(bar)
	bar.position.y = 1.3
	var shards := Models.put(node, "dress_boreas", "shards")
	shards.scale = Vector3(1.0, 1.9, 1.0)
	shards.visible = false
	_foe_views[f.id] = {"node": node, "bar": bar, "body": node.get_node("body"), "shards": shards, "flames": null, "walk": randf(), "last": f.pos,
			"wet": 0.0, "ice": 0.0, "burn": 0.0, "stone": 0.0, "charm": 0.0, "hit": 0.0, "hp": f.hp, "state": Vector4.ZERO}


func _sync_towers(delta: float) -> void:
	for t: Sim.Tower in sim.towers.values():
		if not _tower_views.has(t.id):
			continue
		var node := _tower_views[t.id]
		var cost := sim.upgrade_cost(t)
		var arrow: Node3D = node.get_node_or_null("arrow")
		if arrow != null:
			arrow.visible = cost > 0 and sim.gold >= cost and not in_menu
			arrow.position.y = 0.42 + sin(_time * 3.0) * 0.04
		if t.petrified > 0.0 or not node.has_node("turn"):
			continue
		var turn: Node3D = node.get_node("turn")
		if node.has_meta("aim"):
			turn.rotation.y = lerp_angle(turn.rotation.y, node.get_meta("aim"), 1.0 - exp(-delta * 12.0))
		var blow: float = node.get_meta("blow", 1.0)
		if blow < 1.0:
			blow = minf(1.0, blow + delta * 1.7)
			node.set_meta("blow", blow)
			turn.get_node("figure").set_instance_shader_parameter("phase", fposmod(blow, 1.0))


## Turns the statue to its target and lets it strike.
func _aim(t: Sim.Tower, at: Vector2) -> void:
	if not _tower_views.has(t.id):
		return
	var d := at - Vector2(t.cell)
	var node := _tower_views[t.id]
	if d.length() > 0.1:
		node.set_meta("aim", atan2(d.x, d.y))
	# Quick towers finish most of the movement before the next one starts.
	if node.get_meta("blow", 1.0) > 0.7:
		node.set_meta("blow", 0.0)


## Where a statue holds its weapon, in world space.
func _hand(t: Sim.Tower) -> Vector3:
	var side := Vector3.ZERO
	if _tower_views.has(t.id) and _tower_views[t.id].has_node("turn"):
		side = Basis(Vector3.UP, _tower_views[t.id].get_node("turn").rotation.y) * Vector3(-0.22, 0, 0.12)
	return to_world(Vector2(t.cell), Models.BASE_HEIGHT[t.level] + 1.05 * Models.GOD_SIZE[t.level]) + side


func _sync_shots() -> void:
	var alive := {}
	for s in sim.shots:
		alive[s.id] = true
		if not _shot_views.has(s.id):
			continue
		var node := _shot_views[s.id]
		var goal := to_world(s.pos, 0.6)
		if s.kind == "lava":
			var k := clampf(s.age / s.duration, 0.0, 1.0)
			goal.y = lerpf(0.8, 0.1, k) + sin(k * PI) * 1.9
		else:
			var target_height := 1.4 if s.target.fly else 0.45
			var total := maxf(0.1, s.from.distance_to(s.goal))
			goal.y = lerpf(1.0, target_height, clampf(s.pos.distance_to(s.from) / total, 0.0, 1.0))
		if goal.distance_to(node.position) > 0.01:
			node.look_at_from_position(goal, goal + (goal - node.position), Vector3.UP if absf((goal - node.position).normalized().y) < 0.98 else Vector3.RIGHT)
	for id: int in _shot_views.keys():
		if not alive.has(id):
			_shot_views[id].queue_free()
			_shot_views.erase(id)
	var burning := {}
	for p in sim.pools:
		burning[p.id] = true
		if _pool_views.has(p.id):
			_pool_views[p.id].get_node("glow").material_override.set_shader_parameter("strength", clampf(p.time * 1.5, 0.0, 1.5))
	for id: int in _pool_views.keys():
		if not burning.has(id):
			_pool_views[id].queue_free()
			_pool_views.erase(id)


func _draw_path(extra := Vector2i(-1, -1)) -> void:
	var cells := sim.path_cells(extra)
	_path_material.set_shader_parameter("color", Color("ffb347") if extra.x < 0 else Color("7fe3ff"))
	if cells.size() < 2:
		_path_node.mesh = null
		return
	# Round the corners by cutting them with a short curve.
	var points: Array[Vector2] = [Vector2(cells[0]) - Vector2(0.9, 0)]
	for i in cells.size():
		var c := Vector2(cells[i])
		if i == 0 or i == cells.size() - 1:
			points.append(c)
			continue
		var a := Vector2(cells[i - 1])
		var b := Vector2(cells[i + 1])
		if (c - a).is_equal_approx(b - c):
			points.append(c)
		else:
			for k in 6:
				var w := k / 5.0
				points.append(c.lerp(a, 0.45).lerp(c, w).lerp(c.lerp(b, 0.45), w))
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var along := 0.0
	for i in points.size():
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 1, points.size() - 1)]
		if i > 0:
			along += points[i].distance_to(before)
		var side := (after - before).normalized().orthogonal() * 0.3
		mesh.surface_set_uv(Vector2(along, 0))
		mesh.surface_add_vertex(to_world(points[i] + side, 0.09))
		mesh.surface_set_uv(Vector2(along, 1))
		mesh.surface_add_vertex(to_world(points[i] - side, 0.09))
	mesh.surface_end()
	_path_node.mesh = mesh


# --- Input -------------------------------------------------------------------

func _update_hover() -> void:
	var g := _mouse_grid()
	hover = Vector2i(g.round())
	var over_ui := ui.covers(_aim_at) if touch else ui.mouse_over_panel()
	var building := build_type != "" and not over_ui and sim.in_grid(hover) and not in_menu
	_grid_glow = move_toward(_grid_glow, 1.0 if build_type != "" else 0.0, 0.08)
	stage.grid_material.set_shader_parameter("grid_glow", _grid_glow)
	var problem := ""
	if building:
		if _ghost_type != build_type:
			_clear_ghost()
			_ghost = Models.tower(build_type, 1, "", true)
			_ghost_type = build_type
			add_child(_ghost)
		problem = sim.build_problem(build_type, hover)
		_ghost.position = to_world(Vector2(hover))
		if hover != _preview_cell:
			_preview_cell = hover
			var fits := problem == "" or problem == "Nicht genug Gold"
			_draw_path(hover if fits else Vector2i(-1, -1))
		_ghost_ring.visible = Defs.TOWERS[build_type].has("range") or build_type == "athena"
		var reach: float = Defs.TOWERS[build_type].get("range", 1.45)
		if sim.shrines.get(hover, "") == "height" and build_type != "athena":
			reach *= 1.25
		_ghost_ring.position = to_world(Vector2(hover), 0.12)
		_ghost_ring.scale = Vector3.ONE * reach
		_ghost_ring.material_override.set_shader_parameter("color", Color("9fe8ff") if problem == "" else Color("ff5a4d"))
	elif spell != "" and not over_ui and Defs.SPELLS[spell].radius > 0.0:
		_clear_ghost()
		_ghost_ring.visible = true
		_ghost_ring.position = to_world(g, 0.12)
		_ghost_ring.scale = Vector3.ONE * float(Defs.SPELLS[spell].radius)
		_ghost_ring.material_override.set_shader_parameter("color", Defs.SPELLS[spell].color)
	else:
		_clear_ghost()
		_ghost_ring.visible = false
	if touch and _aim_at != NOWHERE and over_ui:
		_ghost_ring.visible = false
	ui.show_build_hint(problem, sim.path_cells(hover).size() - sim.path_cells().size() if building and problem == "" else 0, building)
	_select_ring.visible = selected != null
	if selected != null:
		if sim.towers.get(selected.cell) != selected:
			select(null)
		else:
			_select_ring.position = to_world(Vector2(selected.cell), 0.12)
			var reach: float = sim.stats(selected).range
			_select_ring.scale = Vector3.ONE * (reach if reach > 0.0 else (2.5 if selected.spec == "a" else 1.45) if selected.type == "athena" else 0.6)


func _clear_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
		_ghost_type = ""
		_preview_cell = Vector2i(-2, -2)
		_draw_path()


## Fingers that started on the board stay with it, wherever they go.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		use_touch()
		if not event.pressed and _fingers.has(event.index):
			_lift_finger(event)
			get_viewport().set_input_as_handled()
		elif not event.pressed and ui.carried != "":
			_drop_card(event)
	elif event is InputEventScreenDrag:
		if _fingers.has(event.index):
			_move_finger(event)
			get_viewport().set_input_as_handled()
		elif ui.carried != "" and event.index == 0:
			_carry_card(event)


func _put_finger(event: InputEventScreenTouch) -> void:
	_fingers[event.index] = event.position
	if _fingers.size() == 1:
		_finger_from = event.position
		_finger_moved = false
		if build_type != "" or spell != "":
			_aim_at = event.position
	else:
		# A second finger means moving the camera, not building.
		_finger_moved = true
		_aim_at = NOWHERE


func _move_finger(event: InputEventScreenDrag) -> void:
	var before := _fingers[event.index]
	if _fingers.size() == 1:
		if event.position.distance_to(_finger_from) > TAP_SLOP:
			_finger_moved = true
		if _aim_at != NOWHERE:
			_aim_at = event.position
		elif _finger_moved:
			_drag_camera(before, event.position)
	elif _fingers.size() == 2:
		for index in _fingers:
			if index != event.index:
				var other := _fingers[index]
				var pinch := event.position.distance_to(other) / maxf(before.distance_to(other), 1.0)
				_drag_camera((before + other) / 2, (event.position + other) / 2, pinch)
	_fingers[event.index] = event.position


func _lift_finger(event: InputEventScreenTouch) -> void:
	_fingers.erase(event.index)
	if not _fingers.is_empty() or in_menu or ui.modal_open() or event.canceled:
		_aim_at = NOWHERE
		return
	if _aim_at != NOWHERE:
		_aim_at = event.position
		_release_aim()
	elif not _finger_moved:
		_tap(event.position)


## Builds or casts where the finger was lifted. Lifting it over the interface calls it off.
func _release_aim() -> void:
	if not ui.covers(_aim_at):
		hover = Vector2i(_mouse_grid().round())
		_on_click(false)
	_aim_at = NOWHERE


## Cards can also be dragged onto the board.
func _carry_card(event: InputEventScreenDrag) -> void:
	if _aim_at == NOWHERE and not ui.covers(event.position):
		if build_type != ui.carried:
			pick_build(ui.carried)
	if _aim_at != NOWHERE or not ui.covers(event.position):
		_aim_at = event.position


func _drop_card(event: InputEventScreenTouch) -> void:
	ui.carried = ""
	if _aim_at == NOWHERE:
		return
	_aim_at = event.position
	_release_aim()
	build_type = ""


## Statues are taller than their cell, so a tap counts for the figure it hits.
func _tap(at: Vector2) -> void:
	var found: Sim.Tower
	var nearest := 46.0
	for t: Sim.Tower in sim.towers.values():
		var foot := _camera.unproject_position(to_world(Vector2(t.cell), 0.1))
		var head := _camera.unproject_position(to_world(Vector2(t.cell), 1.2))
		var gap := Geometry2D.get_closest_point_to_segment(at, foot, head).distance_to(at) * _camera_zoom
		if gap < nearest:
			nearest = gap
			found = t
	if found != null and found.petrified > 0.0:
		sim.free_tower(found)
	select(found)


## The back gesture of the tablet does what Esc does. False lets the browser leave the game.
func _on_back() -> bool:
	if in_menu:
		return ui.can_close() and ui.close_modal()
	if not ui.modal_open() and (build_type != "" or spell != "" or selected != null):
		cancel()
	elif sim.phase == Sim.Phase.BUILD or sim.phase == Sim.Phase.WAVE:
		ui.toggle_menu()
	return true


## Nobody should lose hope while the tablet shows another app.
func _on_hide() -> void:
	_fingers.clear()
	_aim_at = NOWHERE
	if sim.phase == Sim.Phase.WAVE and not in_menu:
		paused = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not in_menu and not ui.modal_open():
			_put_finger(event)
		return
	# Every touch also arrives as a mouse click, which only the interface needs.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event)
	elif event is InputEventMouseButton and event.pressed and not in_menu and not ui.modal_open():
		match event.button_index:
			MOUSE_BUTTON_LEFT: _on_click(event.shift_pressed)
			MOUSE_BUTTON_RIGHT: cancel()
			MOUSE_BUTTON_WHEEL_UP: _camera_zoom = maxf(ZOOM_IN if touch else 0.6, _camera_zoom - 0.06)
			MOUSE_BUTTON_WHEEL_DOWN: _camera_zoom = minf(1.15, _camera_zoom + 0.06)


func _on_key(event: InputEventKey) -> void:
	if event.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if in_menu:
		return
	if event.keycode == KEY_ESCAPE:
		if ui.close_modal():
			return
		if build_type != "" or spell != "" or selected != null:
			cancel()
		else:
			ui.toggle_menu()
		return
	if ui.modal_open():
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_7:
		pick_build(Defs.TOWER_ORDER[event.keycode - KEY_1])
		return
	match event.keycode:
		KEY_Q: pick_spell("bolt")
		KEY_W: pick_spell("flood")
		KEY_E: pick_spell("time")
		KEY_SPACE:
			if sim.phase == Sim.Phase.BUILD:
				start_wave()
			else:
				toggle_pause()
		KEY_TAB: cycle_speed()
		KEY_X, KEY_DELETE: sell_selected()
		KEY_U:
			if selected != null and selected.level == 1:
				upgrade_selected("")


func _on_click(keep: bool) -> void:
	if spell != "":
		if sim.cast(spell, _mouse_grid()):
			spell = ""
		return
	if build_type != "":
		var problem := sim.build_problem(build_type, hover)
		if problem != "":
			if sim.towers.has(hover):
				build_type = ""
				select(sim.towers[hover])
				return
			ui.toast(problem, true)
			sfx.play("deny")
			return
		sim.build(build_type, hover)
		# Columns are placed in rows, everything else one at a time.
		if not (keep or build_type == "column") or sim.gold < sim.cost_of(build_type):
			build_type = ""
		_preview_cell = Vector2i(-2, -2)
		return
	var t: Sim.Tower = sim.towers.get(hover)
	if t != null and t.petrified > 0.0:
		sim.free_tower(t)
	select(t)


func cancel() -> void:
	build_type = ""
	spell = ""
	select(null)


func select(t: Sim.Tower) -> void:
	selected = t
	ui.rebuild_selection()


func pick_build(type: String) -> void:
	spell = ""
	select(null)
	build_type = "" if build_type == type else type
	sfx.play("click")


func pick_spell(id: String) -> void:
	build_type = ""
	if sim.phase != Sim.Phase.WAVE:
		ui.toast("Zauber wirken nur während einer Welle", true)
		return
	if sim.favor < sim.spell_cost(id):
		ui.toast("Zu wenig Gunst. Kombinationen und besiegte Gegner füllen sie auf.", true)
		sfx.play("deny")
		return
	if Defs.SPELLS[id].radius <= 0.0:
		sim.cast(id, Vector2.ZERO)
		return
	spell = "" if spell == id else id


func start_wave() -> void:
	if sim.start_wave():
		paused = false


func toggle_pause() -> void:
	if sim.phase == Sim.Phase.WAVE:
		paused = not paused


func cycle_speed() -> void:
	speed_index = (speed_index + 1) % SPEEDS.size()


func upgrade_selected(spec: String) -> void:
	if selected == null:
		return
	if sim.gold < sim.upgrade_cost(selected):
		ui.toast("Nicht genug Gold", true)
		sfx.play("deny")
	else:
		sim.upgrade(selected, spec)
		ui.rebuild_selection()


func sell_selected() -> void:
	if selected == null:
		return
	if not sim.can_sell():
		ui.toast("Verkaufen geht nur zwischen den Wellen", true)
	elif sim.sell(selected):
		select(null)


# --- Reactions to the simulation ---------------------------------------------

## Golden arrow in front of towers the player can afford to upgrade.
func _upgrade_arrow() -> MeshInstance3D:
	if _arrow_mesh == null:
		_arrow_mesh = PrismMesh.new()
		_arrow_mesh.size = Vector3(0.24, 0.2, 0.05)
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color(1.6, 1.05, 0.25)
		_arrow_mesh.material = gold
	var arrow := MeshInstance3D.new()
	arrow.name = "arrow"
	arrow.mesh = _arrow_mesh
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow.position = Vector3(0.36, 0.42, 0.42)
	arrow.rotation.x = -0.75
	arrow.visible = false
	return arrow


func _refresh_tower(t: Sim.Tower) -> void:
	if _tower_views.has(t.id):
		_tower_views[t.id].queue_free()
	var node := Models.tower(t.type, t.level, t.spec)
	node.position = to_world(Vector2(t.cell))
	if _tower_views.has(t.id) and node.has_node("turn"):
		node.get_node("turn").rotation.y = _tower_views[t.id].get_node("turn").rotation.y
	if t.type != "column" and t.level < 3:
		node.add_child(_upgrade_arrow())
	if t.type == "athena":
		var aura := Fx.new_sheet(Fx.RING, Color("ffb43c"), Color("ffe8b0"), 0.45)
		aura.scale = Vector3.ONE * (2.5 if t.spec == "a" else 1.45)
		aura.position.y = 0.07
		node.add_child(aura)
	_world.add_child(node)
	_tower_views[t.id] = node
	node.scale = Vector3(1.15, 0.2, 1.15)
	node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _foe_pos(f: Sim.Foe, height := 0.45) -> Vector3:
	return to_world(f.pos, height * f.def.size * FOE_SCALE + (0.95 if f.fly else 0.0))


func _on_event(what: StringName, data: Dictionary) -> void:
	match what:
		&"built":
			_refresh_tower(data.tower)
			fx.burst(to_world(Vector2(data.tower.cell), 0.1), Color("b8ab94"), 10, 1.8, 0.5, true, -1.0)
			sfx.play("build")
		&"upgraded":
			var t: Sim.Tower = data.tower
			_refresh_tower(t)
			var at := to_world(Vector2(t.cell), 0.3)
			fx.wave(at, 1.0, t.def.color, 0.6)
			fx.burst(at, t.def.color, 24, 4.0, 0.8)
			fx.flash(at + Vector3.UP, t.def.color)
			sfx.play("upgrade")
		&"sold", &"smashed":
			var t: Sim.Tower = data.tower
			if _tower_views.has(t.id):
				_tower_views[t.id].queue_free()
				_tower_views.erase(t.id)
			var at := to_world(Vector2(t.cell), 0.3)
			fx.burst(at, Color("b8ab94"), 18, 3.5, 0.7, true, -3.0)
			if what == &"smashed":
				fx.add_shake(0.45)
				sfx.play("explosion", -2.0)
			else:
				sfx.play("sell")
		&"path":
			_preview_cell = Vector2i(-2, -2)
			_draw_path()
		&"spawned":
			var f: Sim.Foe = data.foe
			if f.boss:
				fx.add_shake(0.8)
				sfx.play("roar")
				ui.banner(f.def.name.to_upper(), f.def.trait.trim_prefix("Boss: "), Color("ff6a4a"))
		&"wave":
			sfx.play("horn")
			ui.banner("WELLE %d" % sim.wave, "" if sim.plague == "" else "Plage: " + Defs.PLAGUES[sim.plague].name, Color("ffd98a"))
		&"shot": _on_shot(data.shot)
		&"impact":
			var at := to_world(data.pos, 0.1)
			fx.burst(at, Color("ff7a2a"), 26, 5.0, 0.7)
			fx.burst(at + Vector3.UP * 0.3, Color(2.2, 0.75, 0.15), 6, 1.6, 0.22, true)
			fx.burst(at + Vector3.UP * 0.3, Color("2a2523"), 8, 1.8, 0.8, true)
			fx.wave(at, data.radius * 1.2, Color("ff6a1d"), 0.4)
			fx.flash(at + Vector3.UP * 0.5, Color("ff8a3d"), 4.0)
			fx.add_shake(0.08)
			sfx.play("explosion", -8.0)
		&"pool":
			var p: Sim.Pool = data.pool
			var fire := Node3D.new()
			fire.position = to_world(p.pos)
			var disc := fx.disc(p.radius * 1.15, Color("ff5a14"))
			disc.name = "glow"
			disc.material_override.set_shader_parameter("flames", 1.0)
			disc.position.y = 0.07 + p.id % 7 * 0.004
			fire.add_child(disc)
			var soot := fx.scorch(p.radius * 1.5)
			soot.position.y = 0.06 + p.id % 7 * 0.001
			fire.add_child(soot)
			for i in 3:
				var flames := fx.fire(0.62, 7, p.radius * 0.28)
				flames.position = Vector3(cos(i * 2.1), 0.0, sin(i * 2.1)) * p.radius * 0.5 + Vector3(0, 0.12, 0)
				fire.add_child(flames)
			_world.add_child(fire)
			_pool_views[p.id] = fire
		&"pulse":
			var at := to_world(Vector2(data.tower.cell), 0.1)
			fx.tide(at, data.radius, 0.75, 0.9)
			fx.wave(at, data.radius, Color("1f7fff"), 0.65, 0.1, 0.22)
			fx.burst(at + Vector3.UP * 0.4, Color("6fc8ff"), 14, 3.4, 0.55)
			_aim(data.tower, Vector2(data.tower.cell))
			sfx.play("water", -6.0)
		&"lightning":
			var t: Sim.Tower = data.tower
			_aim(t, data.targets[0].pos)
			var points := PackedVector3Array([_hand(t)])
			for f: Sim.Foe in data.targets:
				points.append(_foe_pos(f))
				fx.burst(_foe_pos(f), Color("a8c8ff"), 6, 2.8, 0.3)
			var strong := t.spec == "b"
			fx.bolt(points, Color("6f9dff"), 0.10 if strong else 0.062)
			if (strong or t.level >= 3) and _time - _sky_bolt_at > 0.5:
				_sky_bolt_at = _time
				fx.bolt(PackedVector3Array([points[0] + Vector3(0.8, 8, -3), points[0]]), Color("6f9dff"), 0.035, 0.08, 0.2, 1)
			fx.star(points[0], 0.55, Color("8fb4ff"))
			fx.star(points[1], 0.7 if strong else 0.5, Color("8fb4ff"))
			fx.flash(points[1], Color("a8c4ff"), 2.2, 0.2, 3.2)
			sfx.play("zap", -7.0)
		&"wind":
			var from := _hand(data.tower)
			if not data.targets.is_empty():
				_aim(data.tower, data.targets[0].pos)
			for f: Sim.Foe in data.targets:
				fx.gust(from, _foe_pos(f), Color("7fdcff"), 3 if data.targets.size() < 4 else 1)
				fx.burst(_foe_pos(f), Color("bfe9ff"), 4, 1.2, 0.4, false, -1.0)
			sfx.play("wind", -12.0)
		&"pierce":
			fx.ribbon(PackedVector3Array([to_world(data.from, 0.9), to_world(data.to, 0.5)]), 0.07, Color("9dff8a"), Color("f0ffe0"), 1.4)
		&"steam":
			var at := to_world(data.pos, 0.3)
			fx.burst(at, Color("dfe6ea"), 12, 2.6, 0.9, true)
			fx.wave(at, data.radius, Color("ffe0cc"), 0.4)
			sfx.play("steam", -6.0)
		&"burst":
			var at := to_world(data.pos, 0.3)
			fx.burst(at, Color("bfe9ff"), 26, 5.0, 0.6)
			fx.wave(at, data.radius, Color("bfe9ff"), 0.35)
		&"combo": _on_combo(data.foe, data.id)
		&"killed": _on_killed(data.foe, data.gold)
		&"leaked":
			fx.add_shake(0.5)
			fx.burst(to_world(Vector2(sim.goal), 0.7), Color("b06bff"), 24, 4.0, 0.8)
			ui.hurt()
			sfx.play("leak")
		&"head":
			var at := _foe_pos(data.foe, 0.8)
			fx.add_shake(0.35)
			fx.burst(at, Color("ff7a2a") if data.burned else Color("57d977"), 26, 4.5, 0.8)
			fx.text(at + Vector3.UP, "AUSGEBRANNT" if data.burned else "KÖPFE WACHSEN NACH", Color("ffa25a") if data.burned else Color("8dff9f"), 64, 1.4)
		&"petrified":
			var t: Sim.Tower = data.tower
			fx.ribbon(PackedVector3Array([_foe_pos(data.foe, 0.95), to_world(Vector2(t.cell), 1.1)]), 0.16, Color("a8ff3a"), Color("f4ffd0"), 1.8, 0.6)
			fx.text(to_world(Vector2(t.cell), 1.4), "Tippe mich frei!" if touch else "Klick mich frei!", Color("d9ffb0"), 48, 1.8)
			_petrify(t, true)
			sfx.play("petrify")
		&"freed":
			var t: Sim.Tower = data.tower
			_petrify(t, false)
			fx.burst(to_world(Vector2(t.cell), 0.6), Color("a8a49a"), 16, 3.0, 0.6, true, -4.0)
			sfx.play("shatter", -4.0)
		&"charmed":
			fx.text(_foe_pos(data.foe, 1.4), "VERLIEBT", Color("ff9ecb"), 44)
			fx.burst(_foe_pos(data.foe), Color("ff7ab8"), 10, 2.0, 0.7, false, 1.0)
		&"cast": _on_cast(data.id, data.pos)
		&"cleared":
			ui.toast("Welle überstanden: +%d Gold" % data.gold)
			for t: Sim.Tower in sim.towers.values():
				_petrify(t, false)
			_save_records()
		&"boon":
			sfx.play("boon")
		&"pandora":
			sfx.play("pandora")
			fx.add_shake(0.4)
			ui.rebuild_boons()
		&"offer":
			ui.rebuild_boons()
		&"phase": _on_phase()


func _on_phase() -> void:
	match sim.phase:
		Sim.Phase.WON:
			sfx.play("win", 0.0, 0.0)
			_save_records(true)
		Sim.Phase.LOST:
			sfx.play("lose", 0.0, 0.0)
			fx.add_shake(1.0)
			_save_records()
		Sim.Phase.BOON:
			build_type = ""
			spell = ""
			select(null)
	ui.on_phase()


func _on_shot(s: Sim.Shot) -> void:
	_aim(s.tower, s.goal)
	var node := Node3D.new()
	if s.kind == "arrow":
		var line := Fx.new_sheet(Fx.RIBBON, Color("9dff8a"), Color("f0ffe0"), 2.0)
		line.rotation = Vector3(-PI / 2, 0, PI / 2)
		line.scale = Vector3(0.45, 0.035, 1.0)
		node.add_child(line)
		sfx.play("arrow", -10.0)
	else:
		Models.put(node, "lavaball")
		var tail := fx.fire(0.75, 16, 0.06)
		tail.preprocess = 0.0
		node.add_child(tail)
		Models.light(node, Vector3.ZERO, Color("ff6a1a"), 1.4, 2.6)
		sfx.play("lava_shot", -8.0)
	node.position = _hand(s.tower)
	_world.add_child(node)
	_shot_views[s.id] = node


func _on_combo(f: Sim.Foe, id: String) -> void:
	var info: Array = COMBO_TEXT[id]
	if not _seen_combos.has(id):
		_seen_combos[id] = true
		ui.toast(info[2])
	if id == "freeze":
		sfx.play("freeze", -6.0)
		fx.burst(_foe_pos(f), Color("bfe9ff"), 14, 2.5, 0.5)
	elif id == "shatter":
		sfx.play("shatter", -5.0)
		fx.burst(_foe_pos(f), Color("e8f6ff"), 16, 4.0, 0.5)
	# Lightning storms would otherwise cover the board with words.
	if _time - _combo_text_at > (0.5 if id == "overload" else 0.2):
		_combo_text_at = _time
		fx.text(_foe_pos(f, 1.3), info[0], info[1], 40)


func _on_killed(f: Sim.Foe, coins: int) -> void:
	var at := _foe_pos(f)
	if _foe_views.has(f.id):
		_foe_views[f.id].slain = true
	fx.burst(at, Color("ff8a3a"), 10 if not f.boss else 60, 3.2 if not f.boss else 7.0, 0.6 if not f.boss else 1.3)
	fx.burst(at, Color("2c2630"), 4, 1.0, 0.6, true)
	if coins > 0:
		fx.text(at + Vector3(0.2, 0.4, 0), "+%d" % coins, Color("ffd34d"), 34 if not f.boss else 80, 0.7)
	sfx.play("kill", -8.0)
	if f.boss:
		_slow_motion = 0.25
		fx.add_shake(1.0)
		fx.wave(at, 5.0, Color("ffd98a"), 1.0, 0.1, 2.0)
		fx.flash(at + Vector3.UP, Color("ffd98a"), 9.0, 0.8, 9.0)
		sfx.play("explosion", 2.0)
		sfx.play("upgrade")
		ui.banner("%s BESIEGT" % f.def.name.to_upper(), "", Color("ffe08a"))


func _on_cast(id: String, pos: Vector2) -> void:
	var at := to_world(pos, 0.1)
	match id:
		"bolt":
			fx.bolt(PackedVector3Array([at + Vector3(1.0, 10, -3), at]), Color("6f9dff"), 0.17, 0.08, 0.55, 6)
			fx.bolt(PackedVector3Array([at + Vector3(-1.8, 10, -2), at]), Color("6f9dff"), 0.07, 0.1, 0.4, 3)
			fx.star(at + Vector3.UP * 0.3, 2.2, Color("8fb4ff"), 0.4, 1.6)
			fx.wave(at, 1.7, Color("6f9dff"), 0.6, 0.2, 2.0)
			fx.burst(at, Color("b8d0ff"), 40, 6.5, 0.8)
			fx.burst(at, Color("4a4a52"), 10, 2.5, 1.0, true)
			fx.flash(at + Vector3.UP * 1.5, Color("c0d4ff"), 14.0, 0.45, 9.0)
			fx.add_shake(0.55)
			sfx.play("zap", 4.0)
			sfx.play("explosion")
		"flood":
			for i in 3:
				fx.tide(at, 2.4 - i * 0.6, 0.8 + i * 0.2, 2.2 - i * 0.4)
			fx.wave(at, 2.3, Color("1f86ff"), 0.9, 0.2, 1.2)
			fx.burst(at + Vector3.UP * 0.2, Color("7fd0ff"), 50, 6.0, 0.9)
			fx.burst(at + Vector3.UP * 0.2, Color("b8d4e4"), 10, 2.6, 0.8, true)
			fx.add_shake(0.3)
			sfx.play("water", 5.0)
		"time":
			fx.wave(to_world(Vector2(8, 4.5), 0.1), 11.0, Color("e7c48a"), 1.4, 0.06, 1.6)
			sfx.play("pandora", -4.0)


func _petrify(t: Sim.Tower, on: bool) -> void:
	if _tower_views.has(t.id):
		for m in _meshes(_tower_views[t.id]):
			m.set_instance_shader_parameter("state", Vector4(0, 0, 0, 1.0 if on else 0.0))


# --- Records -----------------------------------------------------------------

func _load_records() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		best_wave = file.get_value("records", "best_wave", 0)
		wins = file.get_value("records", "wins", 0)


func _save_records(won := false) -> void:
	var reached := sim.wave - (1 if sim.phase == Sim.Phase.LOST else 0)
	best_wave = maxi(best_wave, reached)
	if won:
		wins += 1
	var file := ConfigFile.new()
	file.set_value("records", "best_wave", best_wave)
	file.set_value("records", "wins", wins)
	file.save(SAVE_PATH)
