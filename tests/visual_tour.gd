extends SceneTree
## Plays the real game with the bot's building rules and saves screenshots.
## godot -s tests/visual_tour.gd -- <output folder> [seed] [last wave] [graphics level]
## Drives the clock itself, so it also works on machines without a GPU.

const Bot := preload("res://tests/balance_bot.gd")

var out := "/tmp/tour"
var game: Node3D
var bot: Object


func _initialize() -> void:
	_run.call_deferred()


func _shot(shot_name: String) -> void:
	# Effects and messages from the skipped time would cover the picture.
	for node in game.fx.get_children() + game.ui._toasts.get_children():
		node.queue_free()
	for i in 9 if game.sim.phase == Sim.Phase.WAVE else 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, shot_name], 0.9)
	print("shot ", shot_name)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var run_seed := int(args[1]) if args.size() > 1 else 1
	var last := int(args[2]) if args.size() > 2 else 3
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.stage.automatic = false
	game.stage.quality = int(args[3]) if args.size() > 3 else 2
	game.stage.apply_quality()
	await _shot("00_title")
	game.ui.show_help()
	await _shot("01_help")
	game.start_run()
	game._new_sim(run_seed)
	game.ui.enter_game()
	await _shot("02_boon")
	await play(last)
	quit()


func play(last: int) -> void:
	bot = Bot.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var sim: Sim = game.sim
	var plan := 0
	while sim.wave < last or sim.phase == Sim.Phase.WAVE:
		if sim.phase == Sim.Phase.BOON:
			sim.choose_boon(sim.offer[0])
		elif sim.phase == Sim.Phase.BUILD:
			if sim.wave == 0:
				bot._place(sim, "artemis")
				bot._place(sim, "zeus")
				plan = 2
			if last > 10:
				sim.gold += 250 # The tour should reach the late waves.
			plan = bot._spend(sim, "maze", rng, plan)
			sim.start_wave()
			if sim.wave == last:
				await _shot("10_wave%d_start" % sim.wave)
		elif sim.phase == Sim.Phase.WAVE:
			if sim.wave < last:
				sim.step(1.0 / 30.0)
			else:
				for k in 5:
					for i in 90:
						if sim.phase == Sim.Phase.WAVE:
							sim.step(1.0 / 30.0)
					await _shot("11_wave%d_%d" % [sim.wave, k])
				return
		else:
			await _shot("90_end")
			return
	return
