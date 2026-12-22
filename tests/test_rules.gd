extends SceneTree
## Checks the rules of the simulation: godot --headless -s tests/test_rules.gd

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("ok   " if ok else "FAIL ", what)


## A run on an empty map in the build phase with plenty of gold.
func fresh() -> Sim:
	var sim := Sim.new(5)
	sim.rocks.clear()
	sim.shrines.clear()
	sim.entry = Vector2i(0, 4)
	sim.goal = Vector2i(16, 4)
	sim._layout_changed()
	sim.phase = Sim.Phase.BUILD
	sim.gold = 5000
	return sim


## Starts a wave without its regular foes.
func fight(sim: Sim) -> void:
	sim.start_wave()
	sim._spawns.clear()
	sim._spawns.append({"type": "satyr", "at": 9999.0})


func foe_at(sim: Sim, type: String, c: Vector2i) -> Sim.Foe:
	var f := sim.spawn(type, c)
	f.pos = Vector2(c)
	return f


func run(sim: Sim, seconds: float) -> void:
	for i in int(seconds * 60):
		sim.step(1.0 / 60.0)


func _initialize() -> void:
	var sim := fresh()
	check(sim.path_length() == 16, "direct way without obstacles")
	for y in 9:
		sim.build("column", Vector2i(5, y))
	check(sim.path_length() == 26, "a wall lengthens the way")
	check(sim.build_problem("column", Vector2i(5, 9)) != "", "the way cannot be closed")
	check(sim.path_cells().size() == sim.path_length() + 1, "drawn path matches its length")

	sim = fresh()
	var t := sim.build("zeus", Vector2i(3, 3))
	var before := sim.gold
	sim.sell(t)
	check(sim.gold == before + 80, "full refund before the wave")
	t = sim.build("zeus", Vector2i(3, 3))
	fight(sim)
	check(not sim.sell(t), "no selling during a wave")

	for case: Array in [["water-lightning", "overload"], ["water-cold", "freeze"], ["water-fire", "steam"]]:
		sim = fresh()
		var tower := sim.build("hephaestus", Vector2i(12, 9))
		fight(sim)
		var f := foe_at(sim, "siren", Vector2i(8, 4))
		f.wet = 3.0
		var seen: Array[String] = []
		sim.event.connect(func(what: StringName, data: Dictionary) -> void:
			if what == &"combo":
				seen.append(data.id))
		sim.hit(f, 10.0, case[0].get_slice("-", 1), tower)
		check(seen == [case[1]], "combination " + case[0])
		if case[1] == "freeze":
			var hp := f.hp
			sim.hit(f, 10.0, "arrow", tower)
			check(is_equal_approx(hp - f.hp, 30.0), "frozen foes shatter for triple damage")
			var p := f.pos
			run(sim, 1.0)
			check(f.pos == p, "frozen foes stand still")

	sim = fresh()
	for y in 10:
		if y != 9:
			sim.build("column", Vector2i(5, y))
	fight(sim)
	var bull := foe_at(sim, "minotaur", Vector2i(2, 4))
	run(sim, 6.0)
	check(not sim.towers.has(Vector2i(5, 4)) and bull.pos.x > 5.0, "the Minotaur breaks through columns")

	sim = fresh()
	t = sim.build("artemis", Vector2i(4, 3))
	fight(sim)
	var medusa := foe_at(sim, "medusa", Vector2i(3, 4))
	medusa.timer = 0.0
	run(sim, 0.1)
	check(t.petrified > 0.0, "Medusa petrifies towers")
	sim.free_tower(t)
	check(t.petrified == 0.0, "a click frees them")

	for burning: bool in [false, true]:
		sim = fresh()
		t = sim.build("hephaestus", Vector2i(12, 9))
		fight(sim)
		var hydra := foe_at(sim, "hydra", Vector2i(2, 4))
		if burning:
			sim.hit(hydra, 1.0, "fire", t)
		hydra.hp = hydra.max_hp * 0.75
		run(sim, 0.1)
		check(sim.foes.size() == (1 if burning else 5), "Hydra brood hatches only without fire (burning: %s)" % burning)

	sim = fresh()
	t = sim.build("artemis", Vector2i(4, 3))
	var plain: float = sim.stats(t).dmg
	sim.build("athena", Vector2i(5, 3))
	check(is_equal_approx(sim.stats(t).dmg, plain * 1.25), "Athena strengthens neighbours")

	sim = fresh()
	t = sim.build("artemis", Vector2i(12, 9))
	check(sim.cost_of("artemis") > Defs.TOWERS.artemis.cost, "the second tower of a god costs more")
	fight(sim)
	var giant := foe_at(sim, "cyclops", Vector2i(4, 4))
	var life := giant.hp
	sim.hit(giant, 10.0, "arrow", t)
	check(is_equal_approx(life - giant.hp, 5.0), "thick hide halves the damage of level 1")
	var promised: float = sim.next_stats(t).dmg
	sim.upgrade(t)
	check(is_equal_approx(sim.stats(t).dmg, promised), "the upgrade keeps its promise")
	life = giant.hp
	sim.hit(giant, 10.0, "arrow", t)
	check(is_equal_approx(life - giant.hp, 10.0), "level 2 cuts through")

	sim = fresh()
	fight(sim)
	var runner := foe_at(sim, "satyr", Vector2i(4, 4))
	run(sim, 2.0)
	var x := runner.pos.x
	sim.favor = 100.0
	sim.cast("flood", runner.pos)
	check(runner.pos.x < x - 1.5 and runner.wet > 0.0, "the flood pushes foes back and soaks them")
	var hope := sim.hope
	run(sim, 30.0)
	check(sim.hope == hope - 1, "a foe at the box costs hope")

	sim = Sim.new(9)
	sim.phase = Sim.Phase.BOON
	sim.wave = 1
	sim._roll_offer()
	sim.open_pandora()
	sim.choose_boon(sim.offer[0])
	check(sim.phase == Sim.Phase.BOON, "Pandora grants a second choice")
	sim.choose_boon(sim.offer[0])
	check(sim.phase == Sim.Phase.BUILD and sim.next_plague != "", "and a plague follows")

	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
