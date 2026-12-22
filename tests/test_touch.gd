extends "res://tests/test_input.gd"
## Plays the opening with fingers, the way a tablet does.
## xvfb-run godot --rendering-driver opengl3 --windowed --resolution 1280x800 --audio-driver Dummy -s tests/test_touch.gd -- [screenshot folder]


## `at` is in interface units; the window counts in real pixels.
func finger(at: Vector2, pressed: bool, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = root.get_final_transform() * at
	e.index = index
	e.pressed = pressed
	Input.parse_input_event(e)
	await frames()


func drag(from: Vector2, to: Vector2, index := 0) -> void:
	for i in 4:
		var e := InputEventScreenDrag.new()
		e.position = root.get_final_transform() * from.lerp(to, (i + 1) / 4.0)
		e.index = index
		Input.parse_input_event(e)
		await frames(1)
	await frames()


func tap(at: Vector2) -> void:
	await finger(at, true)
	await finger(at, false)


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
	root.scaling_3d_scale = 0.4 if out == "" else 1.0
	game.use_touch()
	await frames(20)
	await shot("title")
	await tap(center(button("So wird gespielt")))
	await frames(20)
	await shot("help")
	check(game._on_back() and button("Neuer Lauf") != null, "back closes the help")
	check(not game._on_back(), "back on the title may leave the game")
	await frames(10)
	await tap(center(button("Neuer Lauf")))
	var sim: Sim = game.sim
	check(not game.in_menu and sim.phase == Sim.Phase.BOON, "the title starts a run")
	await frames(20)
	await shot("boon")
	await tap(center(game.ui._boon_row.get_child(0)))
	check(sim.phase == Sim.Phase.BUILD and sim.boons.size() == 1, "a tap takes the boon")
	await frames(30)
	sim.gold = 1000
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(Defs.GRID_W - 1, 0), Vector2i(0, Defs.GRID_H - 1), Vector2i(Defs.GRID_W - 1, Defs.GRID_H - 1)]:
		check(root.get_visible_rect().has_point(cell_pos(corner)), "corner %s is on the screen" % corner)
	var path := sim.path_cells()
	var spot := path[5]
	var card := center(game.ui._cards["zeus"])
	await tap(card)
	check(game.build_type == "zeus" and game._ghost == null, "a card picks a tower, no preview without a finger")
	await finger(cell_pos(path[7]), true)
	check(game._ghost != null and not sim.towers.has(path[7]), "a finger on the board shows the preview")
	await shot("ghost")
	await drag(cell_pos(path[7]), card)
	await finger(card, false)
	check(sim.towers.is_empty(), "lifting it over the bar builds nothing")
	await finger(cell_pos(path[7]), true)
	await drag(cell_pos(path[7]), cell_pos(spot))
	await finger(cell_pos(spot), false)
	check(sim.towers.has(spot) and sim.towers.size() == 1, "it is built where the finger is lifted")
	await finger(card, true)
	await drag(card, cell_pos(path[9]))
	check(game._ghost != null, "a card can be dragged onto the board")
	await finger(cell_pos(path[9]), false)
	check(sim.towers.has(path[9]) and game.build_type == "", "and is built there")
	await finger(card, true)
	await drag(card, cell_pos(path[11]))
	await drag(cell_pos(path[11]), card)
	await finger(card, false)
	check(sim.towers.size() == 2, "dragging it back builds nothing")
	await tap(center(game.ui._cancel))
	check(game.build_type == "", "the cancel button works")
	await tap(game._camera.unproject_position(game.to_world(Vector2(spot), 1.1)))
	check(game.selected == sim.towers[spot], "a tap on the head of a statue selects it")
	await tap(center(game.ui._upgrades[0].button))
	check(sim.towers[spot].level == 2, "a tap upgrades")
	await frames(20)
	await shot("selected")
	var a := Vector2(600, 450)
	var b := Vector2(800, 450)
	var zoom: float = game._camera_zoom
	await finger(a, true)
	await finger(b, true, 1)
	await drag(b, Vector2(1100, 450), 1)
	await finger(a, false)
	await finger(Vector2(1100, 450), false, 1)
	await frames(30)
	check(game._camera_zoom < zoom * 0.7, "two fingers zoom in")
	check(game.selected != null, "zooming keeps the selection")
	await shot("zoomed")
	game.select(null)
	var under: Vector2 = game._camera_pan + game._ground_under(a) * game._camera_zoom
	await finger(a, true)
	await drag(a, b)
	await finger(b, false)
	await frames(30)
	check(under.distance_to(game._camera_pan + game._ground_under(b) * game._camera_zoom) < 0.05, "one finger moves the board exactly")
	check(sim.towers.size() == 2 and game.selected == null, "moving neither builds nor selects")
	game._drag_camera(a, a, 0.1)
	await frames(30)
	check(game._camera_pan.length() < 0.01, "zooming out centres the board")
	await tap(center(game.ui._start))
	check(sim.phase == Sim.Phase.WAVE, "a tap starts the wave")
	sim.favor = 100.0
	await frames(3)
	await shot("wave")
	await tap(center(game.ui._spells["bolt"]))
	await finger(cell_pos(path[1]), true)
	check(sim.favor > 90.0 and game._ghost_ring.visible, "a finger shows where the spell will hit")
	await shot("spell")
	await finger(cell_pos(path[1]), false)
	check(sim.favor < 75.0 and game.spell == "", "lifting it casts")
	sim.spawn("medusa")
	sim.towers[spot].petrified = 5.0
	await tap(cell_pos(spot))
	check(sim.towers[spot].petrified == 0.0, "a tap frees a petrified tower")
	game.cancel()
	game._on_hide()
	check(game.paused, "hiding the app pauses")
	game.toggle_pause()
	game._on_back()
	await frames(20)
	check(game.ui.modal_open() and game.paused, "back opens the menu")
	await shot("menu")
	game._on_back()
	check(not game.ui.modal_open() and not game.paused, "back closes the menu")
	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
