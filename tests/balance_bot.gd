extends SceneTree
## Plays whole runs without graphics to check the balance.
## godot --headless -s tests/balance_bot.gd -- <strategy> <first seed> <runs> [growth of foe life]
## Strategies: maze (plans the path and combines towers), casual (only fills
## good spots), wide (like maze, but never upgrades), mono (one tower type).

const STEP := 1.0 / 30.0
const PLAN := ["artemis", "zeus", "poseidon", "zeus", "boreas", "hephaestus", "athena", "artemis", "poseidon", "zeus", "hephaestus", "boreas"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var strategy := args[0] if args.size() > 0 else "maze"
	var first := int(args[1]) if args.size() > 1 else 1
	var runs := int(args[2]) if args.size() > 2 else 5
	var growth := float(args[3]) if args.size() > 3 else Defs.HP_GROWTH
	for i in runs:
		print(play(strategy, first + i, growth))
	quit()


func play(strategy: String, run_seed: int, growth: float) -> String:
	var sim := Sim.new(run_seed)
	sim.hp_growth = growth
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var log_hope := ""
	var game_time := 0.0
	var plan_at := 0
	while sim.phase != Sim.Phase.WON and sim.phase != Sim.Phase.LOST:
		match sim.phase:
			Sim.Phase.BOON:
				if strategy in ["maze", "wide"] and sim.hope > 12 and rng.randf() < 0.4:
					sim.open_pandora()
				var pick := sim.offer[rng.randi() % sim.offer.size()]
				if strategy in ["maze", "wide"]:
					for id in sim.offer:
						if Defs.BOONS[id].rarity > Defs.BOONS[pick].rarity:
							pick = id
				sim.choose_boon(pick)
			Sim.Phase.BUILD:
				if strategy in ["maze", "wide"] and sim.wave == 0:
					_place(sim, PLAN[0])
					_place(sim, PLAN[1])
					plan_at = 2
				plan_at = _spend(sim, strategy, rng, plan_at)
				sim.start_wave()
			Sim.Phase.WAVE:
				sim.step(STEP)
				game_time += STEP
				if strategy != "mono" and sim.foes.size() > 3 and sim.favor >= 45.0:
					sim.cast("bolt", sim.foes[0].pos)
				if fmod(game_time, 5.0) < STEP and strategy != "mono":
					plan_at = _spend(sim, strategy, rng, plan_at)
		if sim.phase == Sim.Phase.BOON or sim.phase == Sim.Phase.LOST:
			log_hope += "%d " % sim.hope
	var types := {}
	for t: Sim.Tower in sim.towers.values():
		types[t.type] = types.get(t.type, 0) + 1
	return "%s seed %d: %s wave %d hope %d gold %d path %d combos %d time %ds | %s | %s" % [
		strategy, run_seed, "WON " if sim.phase == Sim.Phase.WON else "lost", sim.wave, sim.hope, sim.gold,
		sim.path_length(), sim.combos, game_time, log_hope, types]


func _spend(sim: Sim, strategy: String, rng: RandomNumberGenerator, plan_at: int) -> int:
	if strategy in ["maze", "wide"] and sim.phase == Sim.Phase.BUILD:
		for i in 4 + sim.wave:
			if sim.gold < (40 if sim.wave == 0 else 20) or not _best_column(sim):
				break
	for guard in 20:
		var upgrades: Array[Sim.Tower] = []
		for t: Sim.Tower in sim.towers.values():
			if sim.upgrade_cost(t) > 0:
				upgrades.append(t)
		upgrades.sort_custom(func(a: Sim.Tower, b: Sim.Tower) -> bool: return a.damage_done > b.damage_done)
		var towers := sim.towers.values().filter(func(t: Sim.Tower) -> bool: return t.type != "column").size()
		if not strategy in ["mono", "wide"] and towers >= 5 and not upgrades.is_empty() and rng.randf() < 0.6:
			if not sim.upgrade(upgrades[0], "a" if rng.randf() < 0.5 else "b"):
				break
			continue
		var type: String = PLAN[plan_at % PLAN.size()]
		if strategy == "mono":
			type = "artemis"
		elif strategy == "casual":
			type = PLAN[(plan_at * 5 + 2) % PLAN.size()]
		if sim.gold < sim.cost_of(type) or not _place(sim, type):
			break
		plan_at += 1
	return plan_at


## Builds walls with alternating gaps, the way a player would.
func _best_column(sim: Sim) -> bool:
	for i in [1, 2, 0, 3]:
		var x: int = 4 + i * 3
		for k in Defs.GRID_H - 1:
			var c := Vector2i(x, k if i % 2 == 0 else Defs.GRID_H - 1 - k)
			if not sim.rocks.has(c) and not sim.towers.has(c) and sim.build_problem("column", c) == "":
				return sim.build("column", c) != null
	return false


func _place(sim: Sim, type: String) -> bool:
	var path := sim.path_cells()
	var reach: float = Defs.TOWERS[type].get("range", 1.5)
	var best := Vector2i(-1, -1)
	var best_score := -1.0
	for y in Defs.GRID_H:
		for x in Defs.GRID_W:
			var c := Vector2i(x, y)
			if sim.rocks.has(c) or sim.towers.has(c):
				continue
			var score := 0.0
			if type == "athena":
				for d in 9:
					var n := c + Vector2i(d % 3 - 1, d / 3 - 1)
					if sim.towers.has(n) and sim.towers[n].type != "column":
						score += 1.0
			else:
				for p in path:
					if Vector2(p).distance_to(Vector2(c)) <= reach:
						score += 1.0
				for t: Sim.Tower in sim.towers.values():
					if t.type != "column" and t.type != type and Vector2(t.cell).distance_to(Vector2(c)) < 2.5:
						score += 0.7
			if sim.shrines.has(c):
				score *= 1.15
			if score > best_score and not (path.has(c) and type == "athena") and sim.build_problem(type, c) == "":
				best_score = score
				best = c
	return best.x >= 0 and sim.build(type, best) != null
