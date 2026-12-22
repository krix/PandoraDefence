extends SceneTree
## Plays the opening with real mouse and key events.
## xvfb-run godot --audio-driver Dummy -s tests/test_input.gd -- [screenshot folder]

var game: Node3D
var failures := 0
var out := ""


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("%5.1fs " % (Time.get_ticks_msec() / 1000.0), "ok   " if ok else "FAIL ", what)


func _initialize() -> void:
	_run.call_deferred()


func frames(n := 2) -> void:
	for i in n:
		await process_frame


func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.warp_mouse(at)
	root.push_input(e, true)
	await frames()


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await move(at)
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = button
		e.pressed = pressed
		root.push_input(e, true)
		await frames(1)
	await frames()


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = pressed
		root.push_input(e, true)
	await frames()


func center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


## The camera drifts with the mouse, so aim until it has settled.
func aim(c: Vector2i) -> void:
	for i in 25:
		await move(cell_pos(c))
		if game.hover == c and i > 4:
			return
	print("aim missed: wanted ", c, " got ", game.hover, " mouse ", root.get_mouse_position(), " expected ", cell_pos(c))


func click_cell(c: Vector2i, button := MOUSE_BUTTON_LEFT) -> void:
	await aim(c)
	await click(cell_pos(c), button)


func cell_pos(c: Vector2i) -> Vector2:
	return game._camera.unproject_position(game.to_world(Vector2(c)))


func shot(id: String) -> void:
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, id], 0.9)


func button(content: String) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(content):
			return b
	return null


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.stage.automatic = false
	game.stage.quality = 0
	game.stage.apply_quality()
	# Input does not need pretty pixels; this keeps the test quick without a GPU.
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.scaling_3d_scale = 0.4
	await frames(3)
	await click(center(button("Neuer Lauf")))
	var sim: Sim = game.sim
	check(not game.in_menu and sim.phase == Sim.Phase.BOON, "the title starts a run")
	await click(center(game.ui._boon_row.get_child(0)))
	check(sim.phase == Sim.Phase.BUILD and sim.boons.size() == 1, "a click takes the boon")
	await frames(10)
	sim.gold = 1000
	var path := sim.path_cells()
	var spot := path[5]
	await click(center(game.ui._cards["zeus"]))
	check(game.build_type == "zeus", "a card picks a tower")
	await aim(spot)
	await frames(4)
	check(game.hover == spot, "the mouse finds the right cell")
	await shot("ghost")
	await click_cell(spot)
	check(sim.towers.has(spot), "a click builds")
	await click_cell(spot)
	check(game.selected == sim.towers[spot], "a click selects")
	await key(KEY_U)
	check(sim.towers[spot].level == 2, "U upgrades")
	await frames(20)
	await shot("selected")
	var spec: Button = game.ui._selection_box.find_children("*", "Button", true, false)[1]
	await click(center(spec))
	check(sim.towers[spot].spec == "b", "the second blessing can be chosen")
	await key(KEY_ESCAPE)
	check(game.selected == null, "Esc deselects")
	await key(KEY_1)
	await click_cell(path[9])
	check(sim.towers.has(path[9]) and game.build_type == "column", "columns are built in rows")
	await click_cell(path[9], MOUSE_BUTTON_RIGHT)
	check(game.build_type == "", "right click cancels")
	await click_cell(path[9])
	await key(KEY_X)
	check(not sim.towers.has(path[9]), "X sells")
	await key(KEY_SPACE)
	check(sim.phase == Sim.Phase.WAVE, "Space starts the wave")
	await frames(10)
	await key(KEY_SPACE)
	var at := sim.wave_time
	await frames(10)
	check(game.paused and sim.wave_time - at < 0.01, "Space pauses")
	await key(KEY_SPACE)
	sim.favor = 100.0
	sim.spawn("medusa")
	sim.towers[spot].petrified = 5.0
	await click_cell(spot)
	check(sim.towers[spot].petrified == 0.0, "a click frees a petrified tower")
	await key(KEY_Q)
	await click_cell(path[1])
	check(sim.favor < 75.0, "a spell is cast")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(game.ui.modal_open() and game.paused, "Esc opens the menu")
	await frames(10)
	await shot("menu")
	await key(KEY_ESCAPE)
	check(not game.ui.modal_open() and not game.paused, "Esc closes the menu")
	sim.phase = Sim.Phase.WON
	game._on_phase()
	await frames(20)
	await shot("won")
	await click(center(button("Endlos")))
	check(sim.endless and sim.phase == Sim.Phase.BOON, "endless mode continues")
	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
