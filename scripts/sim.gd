class_name Sim
extends RefCounted
## The complete game rules without any graphics or input.
## The view listens to `event`; tests run this class on its own.

signal event(what: StringName, data: Dictionary)

enum Phase { BOON, BUILD, WAVE, WON, LOST }

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT]
const UNREACHABLE := 1 << 20


class Foe:
	var id := 0
	var type := ""
	var def: Dictionary
	var hp := 1.0
	var max_hp := 1.0
	var speed := 1.0
	var pos := Vector2.ZERO
	## Ground foes always walk on the segment from `cell` to `next`.
	var cell := Vector2i.ZERO
	var next := Vector2i.ZERO
	var trail: Array[Vector2i] = []
	var fly := false
	var boss := false
	var wet := 0.0
	var slow := 0.0
	var slow_t := 0.0
	var frozen := 0.0
	var freeze_immune := 0.0
	var shattered := false
	var stun := 0.0
	var burn := 0.0
	var burn_dps := 0.0
	var burn_tower: Tower
	var brittle := false
	var charm := 0.0
	var charm_rolled := false
	var timer := 0.0
	var heads := 0
	var dead := false


class Tower:
	var id := 0
	var type := ""
	var def: Dictionary
	var cell := Vector2i.ZERO
	var level := 1
	var spec := ""
	var cooldown := 0.0
	var petrified := 0.0
	var invested := 0
	var built_wave := 0
	var shots := 0
	var kills := 0
	var damage_done := 0.0


class Shot:
	var id := 0
	var kind := ""
	var pos := Vector2.ZERO
	var from := Vector2.ZERO
	var goal := Vector2.ZERO
	var target: Foe
	var tower: Tower
	var damage := 0.0
	var age := 0.0
	var duration := 0.0
	var dead := false


class Pool:
	var id := 0
	var pos := Vector2.ZERO
	var radius := 1.0
	var dps := 0.0
	var time := 0.0
	var tick := 0.0
	var tower: Tower


var rng := RandomNumberGenerator.new()
var phase := Phase.BOON
var wave := 0
var gold := Defs.START_GOLD
var hope := Defs.START_HOPE
var favor := 20.0
var time_slow := 0.0
var wave_time := 0.0
var endless := false
var hp_growth := Defs.HP_GROWTH

var entry := Vector2i.ZERO
var goal := Vector2i.ZERO
var rocks: Dictionary[Vector2i, bool] = {}
var shrines: Dictionary[Vector2i, String] = {}
var towers: Dictionary[Vector2i, Tower] = {}
var foes: Array[Foe] = []
var shots: Array[Shot] = []
var pools: Array[Pool] = []

var boons: Dictionary[String, int] = {}
var offer: Array[String] = []
var offered_plague := ""
var next_plague := ""
var plague := ""
var pandora_open := false

var kills := 0
var combos := 0
var total_damage := 0.0

var _field := PackedInt32Array()
var _smash_field := PackedInt32Array()
var _spawns: Array[Dictionary] = []
var _next_id := 1
var _stats: Dictionary[int, Dictionary] = {}


func _init(run_seed: int = 0) -> void:
	if run_seed == 0:
		rng.randomize()
	else:
		rng.seed = run_seed
	_generate_map()
	_roll_offer()


# --- Map and paths -----------------------------------------------------------

func _generate_map() -> void:
	while true:
		rocks.clear()
		shrines.clear()
		entry = Vector2i(0, rng.randi_range(2, Defs.GRID_H - 3))
		goal = Vector2i(Defs.GRID_W - 1, rng.randi_range(2, Defs.GRID_H - 3))
		for i in rng.randi_range(11, 15):
			var c := Vector2i(rng.randi_range(1, Defs.GRID_W - 2), rng.randi_range(0, Defs.GRID_H - 1))
			rocks[c] = true
		_update_fields()
		var length := path_length()
		if length < UNREACHABLE and length <= 26:
			break
	var types := ["height", "altar", "height", "altar"]
	while not types.is_empty():
		var c := Vector2i(rng.randi_range(3, Defs.GRID_W - 4), rng.randi_range(1, Defs.GRID_H - 2))
		if not rocks.has(c) and not shrines.has(c):
			shrines[c] = types.pop_back()


func in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < Defs.GRID_W and c.y < Defs.GRID_H


func _idx(c: Vector2i) -> int:
	return c.y * Defs.GRID_W + c.x


## Distance to the goal for every cell. `extra` is treated as blocked, and
## `through_columns` gives the Minotaur his own way.
func _compute_field(extra := Vector2i(-1, -1), through_columns := false) -> PackedInt32Array:
	var field := PackedInt32Array()
	field.resize(Defs.GRID_W * Defs.GRID_H)
	field.fill(UNREACHABLE)
	field[_idx(goal)] = 0
	var queue: Array[Vector2i] = [goal]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in DIRS:
			var n := c + d
			if not in_grid(n) or n == extra or rocks.has(n) or field[_idx(n)] != UNREACHABLE:
				continue
			if towers.has(n) and not (through_columns and towers[n].type == "column"):
				continue
			field[_idx(n)] = field[_idx(c)] + 1
			queue.append(n)
	return field


func _update_fields() -> void:
	_field = _compute_field()
	_smash_field = _compute_field(Vector2i(-1, -1), true)


func path_length() -> int:
	return _field[_idx(entry)]


func path_cells(extra := Vector2i(-1, -1)) -> Array[Vector2i]:
	var field := _field if extra.x < 0 else _compute_field(extra)
	var out: Array[Vector2i] = []
	if field[_idx(entry)] >= UNREACHABLE:
		return out
	var c := entry
	var previous := entry - Vector2i.RIGHT
	out.append(c)
	while c != goal:
		var n := _best_step(c, previous, field)
		previous = c
		c = n
		out.append(c)
	return out


## Best neighbour towards the goal; keeps the current direction on a tie.
func _best_step(c: Vector2i, previous: Vector2i, field: PackedInt32Array) -> Vector2i:
	var best := c
	var best_dist := field[_idx(c)]
	var straight := c + (c - previous)
	if in_grid(straight) and field[_idx(straight)] < best_dist:
		return straight
	for d in DIRS:
		var n := c + d
		if in_grid(n) and field[_idx(n)] < best_dist:
			best_dist = field[_idx(n)]
			best = n
	return best


# --- Building ----------------------------------------------------------------

func cost_of(type: String) -> int:
	if type == "column" and boons.has("free_columns"):
		return 0
	var cost: int = Defs.TOWERS[type].cost
	if type == "column":
		return cost
	var same := 0
	for t: Tower in towers.values():
		if t.type == type:
			same += 1
	return roundi(cost * (1.0 + Defs.COST_GROWTH * same) / 5.0) * 5


## Empty string when allowed, otherwise the reason for the player.
func build_problem(type: String, c: Vector2i) -> String:
	if phase != Phase.BUILD and phase != Phase.WAVE:
		return "Gerade nicht möglich"
	if not in_grid(c) or rocks.has(c) or towers.has(c):
		return "Hier ist kein Platz"
	if c == entry or c == goal:
		return "Tor und Büchse müssen frei bleiben"
	if gold < cost_of(type):
		return "Nicht genug Gold"
	for f in foes:
		if not f.fly and (f.cell == c or f.next == c):
			return "Ein Gegner steht im Weg"
	var field := _compute_field(c)
	if field[_idx(entry)] >= UNREACHABLE:
		return "Der Weg darf nicht ganz versperrt sein"
	for f in foes:
		if not f.fly and f.type != "minotaur" and field[_idx(f.next)] >= UNREACHABLE:
			return "Du würdest Gegner einsperren"
	return ""


func build(type: String, c: Vector2i) -> Tower:
	if build_problem(type, c) != "":
		return null
	var t := Tower.new()
	t.id = _take_id()
	t.type = type
	t.def = Defs.TOWERS[type]
	t.cell = c
	t.invested = cost_of(type)
	t.built_wave = wave if phase == Phase.WAVE else wave + 1
	gold -= t.invested
	towers[c] = t
	_layout_changed()
	event.emit(&"built", {"tower": t})
	return t


func upgrade_cost(t: Tower) -> int:
	if t.type == "column" or t.level >= 3:
		return 0
	return roundi(Defs.TOWERS[t.type].cost * Defs.LEVEL_COST[t.level] / 5.0) * 5


func upgrade(t: Tower, spec := "") -> bool:
	var cost := upgrade_cost(t)
	if cost == 0 or gold < cost or (t.level == 2 and spec == ""):
		return false
	gold -= cost
	t.invested += cost
	t.level += 1
	if t.level == 3:
		t.spec = spec
	_stats.clear()
	event.emit(&"upgraded", {"tower": t})
	return true


func sell_value(t: Tower) -> int:
	# Full refund until the wave starts, so trying things out is free.
	if phase == Phase.BUILD and t.built_wave == wave + 1:
		return t.invested
	return int(t.invested * Defs.SELL_FACTOR)


func can_sell() -> bool:
	return phase == Phase.BUILD


func sell(t: Tower) -> bool:
	if not can_sell() or not towers.has(t.cell):
		return false
	gold += sell_value(t)
	towers.erase(t.cell)
	_layout_changed()
	event.emit(&"sold", {"tower": t})
	return true


func _layout_changed() -> void:
	_update_fields()
	_stats.clear()
	event.emit(&"path", {})


func neighbours(t: Tower, reach := 1) -> Array[Tower]:
	var out: Array[Tower] = []
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var c := t.cell + Vector2i(x, y)
			if c != t.cell and towers.has(c) and towers[c].type != "column":
				out.append(towers[c])
	return out


## Final values of a tower, including neighbours, shrines and boons.
func stats(t: Tower) -> Dictionary:
	if _stats.has(t.id):
		return _stats[t.id]
	var s := {"dmg": 0.0, "range": 0.0, "cd": 1.0, "crit": 0.0, "chain": 0, "aegis": false, "aura": 0.0}
	if t.def.has("dmg"):
		var dmg: float = t.def.dmg * Defs.LEVEL_DMG[t.level - 1]
		var reach: float = t.def.range + 0.2 * (t.level - 1)
		var haste := 1.0
		var bonus := 1.0 + 0.10 * boon("war")
		for n in neighbours(t, 2):
			if n.type != "athena" or n.petrified > 0.0:
				continue
			var d := (n.cell - t.cell).abs()
			if maxi(d.x, d.y) > (2 if n.spec == "a" else 1):
				continue
			bonus += (0.25 + 0.10 * (n.level - 1) + 0.15 * boon("aura"))
			haste += 0.10 * n.level
			s.aura += 1.0
			if n.spec == "b":
				s.aegis = true
				reach += 0.5
		var near := neighbours(t).size()
		if boon("phalanx") and near >= 3:
			haste += 0.25
		if boon("lonely") and near == 0:
			bonus += 0.45
		if boon("maze"):
			bonus += 0.01 * maxi(0, path_length() - 20)
		match shrines.get(t.cell, ""):
			"height": reach *= 1.25
			"altar": bonus += 0.30
		match t.type:
			"zeus":
				bonus += 0.30 * boon("zeus_dmg")
				s.chain = t.def.chain + 2 * boon("zeus_chain") + (3 if t.spec == "a" else 0)
				if t.spec == "b":
					dmg *= 3.0
					s.chain = 0
			"poseidon":
				reach *= 1.0 + 0.20 * boon("water_wide")
			"artemis":
				haste += 0.25 * boon("arrow_speed")
				s.crit = 0.15 * boon("arrow_crit") + (0.30 if t.spec == "b" else 0.0)
		if plague == "fog":
			reach *= 0.82
		s.dmg = dmg * bonus
		s.range = reach
		s.cd = t.def.cd / haste
	_stats[t.id] = s
	return s


## Values the tower would have after the next upgrade.
func next_stats(t: Tower, spec := "") -> Dictionary:
	var level := t.level
	t.level += 1
	t.spec = spec
	_stats.erase(t.id)
	var s := stats(t)
	t.level = level
	t.spec = ""
	_stats.erase(t.id)
	return s


# --- Boons and Pandora's box -------------------------------------------------

func boon(id: String) -> int:
	return boons.get(id, 0)


func _roll_offer() -> void:
	offer.clear()
	var owned := {}
	for t: Tower in towers.values():
		owned[t.type] = true
	var pool: Dictionary[String, float] = {}
	for id: String in Defs.BOONS:
		var b: Dictionary = Defs.BOONS[id]
		if boon(id) >= b.max or (id == "hope" and hope > Defs.START_HOPE - 3):
			continue
		var weight: float = Defs.RARITY[b.rarity].weight
		if b.tower != "":
			weight *= 2.2 if owned.has(b.tower) else (0.35 if wave > 0 else 1.0)
		if b.rarity == 3:
			weight *= 1.0 + wave * 0.12
		pool[id] = weight
	while offer.size() < 3 and not pool.is_empty():
		var total := 0.0
		for w: float in pool.values():
			total += w
		var roll := rng.randf() * total
		for id: String in pool:
			roll -= pool[id]
			if roll <= 0.0:
				offer.append(id)
				pool.erase(id)
				break
	if not pandora_open:
		var names := Defs.PLAGUES.keys()
		offered_plague = names[rng.randi() % names.size()] if wave > 0 else ""


func choose_boon(id: String) -> bool:
	if phase != Phase.BOON or not offer.has(id):
		return false
	boons[id] = boon(id) + 1
	match id:
		"gold_now": gold += 90
		"hope": hope = mini(hope + 5, Defs.START_HOPE)
	_stats.clear()
	event.emit(&"boon", {"id": id})
	if pandora_open:
		pandora_open = false
		_roll_offer()
		offered_plague = ""
		event.emit(&"offer", {})
	else:
		phase = Phase.BUILD
		event.emit(&"phase", {})
	return true


## Open the box: a second boon now, a plague in the next wave.
func open_pandora() -> bool:
	if phase != Phase.BOON or offered_plague == "" or pandora_open:
		return false
	next_plague = offered_plague
	pandora_open = true
	event.emit(&"pandora", {"plague": next_plague})
	return true


# --- Waves -------------------------------------------------------------------

func upcoming() -> Array:
	return Defs.wave_entries(wave + 1)


func hp_scale(w: int) -> float:
	# Gentle opening, steeper finish.
	return pow(hp_growth, w - 1) * (1.0 + 0.0022 * (w - 1) * (w - 1)) * (1.0 if w <= Defs.FINAL_WAVE else pow(1.06, w - Defs.FINAL_WAVE))


func start_wave() -> bool:
	if phase != Phase.BUILD:
		return false
	wave += 1
	plague = next_plague
	next_plague = ""
	wave_time = 0.0
	phase = Phase.WAVE
	_spawns.clear()
	_stats.clear()
	var entries := Defs.wave_entries(wave)
	if plague == "wings":
		entries.append(["harpy", 5 + wave / 2, 0.7, 3.0])
	for e: Array in entries:
		var count: int = e[1]
		if plague == "swarm" and not Defs.FOES[e[0]].has("boss"):
			count = ceili(count * 1.4)
		for i in count:
			_spawns.append({"type": e[0], "at": e[3] + i * e[2]})
	_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	event.emit(&"phase", {})
	event.emit(&"wave", {})
	return true


func remaining() -> int:
	return _spawns.size() + foes.size()


func continue_endless() -> void:
	if phase == Phase.WON:
		endless = true
		_to_boon_phase()


func _to_boon_phase() -> void:
	phase = Phase.BOON
	pandora_open = false
	_roll_offer()
	event.emit(&"phase", {})


func _finish_wave() -> void:
	plague = ""
	_stats.clear()
	pools.clear()
	shots.clear()
	var reward := 24 + 4 * wave
	if boon("interest"):
		reward += mini(int(gold * 0.12), 40)
	gold += reward
	for t: Tower in towers.values():
		t.petrified = 0.0
	event.emit(&"cleared", {"gold": reward})
	if wave == Defs.FINAL_WAVE and not endless:
		phase = Phase.WON
		event.emit(&"phase", {})
	else:
		_to_boon_phase()


func spawn(type: String, at := Vector2i(-1, -1)) -> Foe:
	var f := Foe.new()
	f.id = _take_id()
	f.type = type
	f.def = Defs.FOES[type]
	f.max_hp = f.def.hp * hp_scale(wave) * (1.35 if plague == "wrath" else 1.0)
	f.hp = f.max_hp
	f.speed = f.def.speed * (1.25 if plague == "haste" else 1.0)
	f.fly = f.def.has("fly")
	f.boss = f.def.has("boss")
	f.cell = entry if at.x < 0 else at
	f.next = f.cell
	f.pos = Vector2(f.cell)
	f.timer = 4.0
	if at.x < 0:
		f.pos.x -= 1.0
	if f.fly:
		f.pos.y += rng.randf_range(-0.8, 0.8)
	foes.append(f)
	event.emit(&"spawned", {"foe": f})
	return f


# --- Simulation step ---------------------------------------------------------

func step(dt: float) -> void:
	if phase != Phase.WAVE:
		return
	wave_time += dt
	time_slow = maxf(0.0, time_slow - dt)
	while not _spawns.is_empty() and _spawns[0].at <= wave_time:
		spawn(_spawns.pop_front().type)
	for f: Foe in foes.duplicate():
		if not f.dead:
			_step_foe(f, dt)
		if phase != Phase.WAVE:
			return
	for t: Tower in towers.values():
		_step_tower(t, dt)
	for s in shots:
		_step_shot(s, dt)
	for p in pools:
		_step_pool(p, dt)
	shots = shots.filter(func(s: Shot) -> bool: return not s.dead)
	pools = pools.filter(func(p: Pool) -> bool: return p.time > 0.0)
	foes = foes.filter(func(f: Foe) -> bool: return not f.dead)
	if _spawns.is_empty() and foes.is_empty():
		_finish_wave()


func _step_foe(f: Foe, dt: float) -> void:
	f.wet = maxf(0.0, f.wet - dt)
	f.slow_t = maxf(0.0, f.slow_t - dt)
	f.stun = maxf(0.0, f.stun - dt)
	f.charm = maxf(0.0, f.charm - dt)
	f.freeze_immune = maxf(0.0, f.freeze_immune - dt)
	if f.frozen > 0.0:
		f.frozen = maxf(0.0, f.frozen - dt)
		if f.frozen == 0.0:
			f.freeze_immune = 3.5 if f.boss else 2.0
	if f.burn > 0.0:
		f.burn = maxf(0.0, f.burn - dt)
		_damage(f, f.burn_dps * dt, f.burn_tower)
		if f.dead:
			return
	match f.type:
		"medusa": _step_medusa(f, dt)
		"hydra": _step_hydra(f, dt)
	if f.frozen > 0.0 or f.stun > 0.0:
		return
	var speed := f.speed
	if f.slow_t > 0.0:
		speed *= 1.0 - f.slow * (0.5 if f.def.has("heavy") else 1.0)
	if time_slow > 0.0:
		speed *= 0.4
	if f.charm > 0.0:
		_retreat(f, speed * dt)
	else:
		_advance(f, speed * dt)


func _advance(f: Foe, distance: float) -> void:
	if f.fly:
		f.pos = f.pos.move_toward(Vector2(goal), distance)
		f.cell = Vector2i(f.pos.round())
		if f.pos.distance_to(Vector2(goal)) < 0.05:
			_leak(f)
		return
	while distance > 0.0:
		var gap := f.pos.distance_to(Vector2(f.next))
		if gap > distance:
			f.pos = f.pos.move_toward(Vector2(f.next), distance)
			return
		f.pos = Vector2(f.next)
		distance -= gap
		if f.next == goal:
			_leak(f)
			return
		var step_to := _best_step(f.next, f.cell, _smash_field if f.type == "minotaur" else _field)
		if step_to == f.next:
			return
		if f.next != f.cell:
			f.trail.append(f.cell)
		f.cell = f.next
		f.next = step_to
		if towers.has(step_to):
			_smash(step_to)


func _retreat(f: Foe, distance: float) -> void:
	if f.fly:
		f.pos = f.pos.move_toward(Vector2(entry), distance)
		return
	while distance > 0.0:
		var gap := f.pos.distance_to(Vector2(f.cell))
		if gap > distance:
			f.pos = f.pos.move_toward(Vector2(f.cell), distance)
			return
		f.pos = Vector2(f.cell)
		distance -= gap
		if f.trail.is_empty() or towers.has(f.trail.back()):
			f.next = f.cell
			return
		f.next = f.cell
		f.cell = f.trail.pop_back()


func _smash(c: Vector2i) -> void:
	var t := towers[c]
	towers.erase(c)
	_layout_changed()
	event.emit(&"smashed", {"tower": t})


func _leak(f: Foe) -> void:
	f.dead = true
	hope = maxi(0, hope - int(f.def.hope))
	event.emit(&"leaked", {"foe": f})
	if hope <= 0:
		phase = Phase.LOST
		event.emit(&"phase", {})


func _step_medusa(f: Foe, dt: float) -> void:
	if f.frozen > 0.0:
		return
	f.timer -= dt
	if f.timer > 0.0:
		return
	f.timer = 6.0
	var candidates: Array[Tower] = []
	for t: Tower in towers.values():
		if t.type != "column" and t.petrified <= 0.0 and Vector2(t.cell).distance_to(f.pos) < 3.6 and not stats(t).aegis:
			candidates.append(t)
	candidates.sort_custom(func(a: Tower, b: Tower) -> bool: return a.invested > b.invested)
	for t in candidates.slice(0, 3):
		t.petrified = 7.0
		event.emit(&"petrified", {"tower": t, "foe": f})
	_stats.clear()


func free_tower(t: Tower) -> void:
	if t.petrified > 0.0:
		t.petrified = 0.0
		_stats.clear()
		event.emit(&"freed", {"tower": t})


func _step_hydra(f: Foe, dt: float) -> void:
	if f.burn <= 0.0:
		f.hp = minf(f.max_hp, f.hp + f.max_hp * 0.008 * dt)
	# A head falls at every lost fifth of life. Without fire, brood hatches from it.
	var lost := int((1.0 - f.hp / f.max_hp) * 5.0)
	if lost > f.heads:
		f.heads = lost
		var burned := f.burn > 0.0
		event.emit(&"head", {"foe": f, "burned": burned})
		if not burned:
			for i in 4:
				var s := spawn("snake", f.cell)
				s.trail = f.trail.duplicate()
				s.pos = f.pos
				s.next = f.next
				s.stun = 0.25 * i


# --- Towers ------------------------------------------------------------------

func _step_tower(t: Tower, dt: float) -> void:
	if t.petrified > 0.0:
		t.petrified = maxf(0.0, t.petrified - dt)
		if t.petrified == 0.0:
			_stats.clear()
			event.emit(&"freed", {"tower": t})
		return
	if not t.def.has("dmg"):
		return
	var s := stats(t)
	var rate := 1.0
	if boon("victory") and wave_time < 12.0:
		rate += 0.4
	if not s.aegis:
		for f in foes:
			if f.type == "siren" and f.frozen <= 0.0 and f.pos.distance_to(Vector2(t.cell)) < 2.2:
				rate *= 0.5
				break
	t.cooldown -= dt * rate
	if t.cooldown > 0.0:
		return
	var targets := _targets(t, s)
	if targets.is_empty():
		t.cooldown = 0.0
		return
	t.cooldown += s.cd
	t.shots += 1
	match t.type:
		"artemis":
			_shoot_arrow(t, targets[0], s)
			if boon("arrow_double") and targets.size() > 1:
				_shoot_arrow(t, targets[1], s)
		"poseidon": _pulse(t, targets, s)
		"zeus": _lightning(t, targets[0], s)
		"boreas":
			var hit_list := targets if t.spec == "a" else targets.slice(0, 1)
			event.emit(&"wind", {"tower": t, "targets": hit_list})
			for f: Foe in hit_list:
				_apply_slow(f, 0.35, 1.5)
				hit(f, s.dmg, "cold", t)
		"hephaestus":
			_shoot_lava(t, targets[0], s)
			if t.spec == "b":
				_shoot_lava(t, targets[mini(1, targets.size() - 1)], s)


func _distance_left(f: Foe) -> float:
	if f.fly:
		return f.pos.distance_to(Vector2(goal))
	return _field[_idx(f.next)] + f.pos.distance_to(Vector2(f.next))


## Foes in range, most urgent first.
func _targets(t: Tower, s: Dictionary) -> Array[Foe]:
	var out: Array[Foe] = []
	var keys: Dictionary[int, float] = {}
	var origin := Vector2(t.cell)
	for f in foes:
		if f.dead or f.pos.x < -0.5 or f.pos.distance_to(origin) > s.range or (f.fly and t.type == "hephaestus"):
			continue
		var key := _distance_left(f)
		match t.type:
			"artemis":
				if t.spec == "b":
					key = -f.hp
				elif f.frozen > 0.0 and not f.shattered:
					key -= 100.0
			"zeus":
				if f.wet > 0.0:
					key -= 100.0
			"boreas":
				# Prefer whoever can be frozen, then whoever is not slowed yet.
				if f.frozen > 0.0:
					key += 200.0
				elif f.wet > 0.0 and f.freeze_immune <= 0.0:
					key -= 200.0
				elif f.slow_t <= 0.4:
					key -= 100.0
		keys[f.id] = key
		out.append(f)
	out.sort_custom(func(a: Foe, b: Foe) -> bool: return keys[a.id] < keys[b.id])
	return out


func _shoot_arrow(t: Tower, f: Foe, s: Dictionary) -> void:
	var shot := Shot.new()
	shot.id = _take_id()
	shot.kind = "arrow"
	shot.from = Vector2(t.cell)
	shot.pos = shot.from
	shot.target = f
	shot.goal = f.pos
	shot.tower = t
	shot.damage = s.dmg * (3.0 if rng.randf() < s.crit else 1.0)
	shots.append(shot)
	event.emit(&"shot", {"shot": shot})


func _shoot_lava(t: Tower, f: Foe, s: Dictionary) -> void:
	var shot := Shot.new()
	shot.id = _take_id()
	shot.kind = "lava"
	shot.from = Vector2(t.cell)
	shot.pos = shot.from
	shot.duration = 0.75
	# Aim where the target will be.
	var lead := 0.0 if f.frozen > 0.0 or f.stun > 0.0 else f.speed * shot.duration * 0.8
	shot.goal = f.pos + (Vector2(f.next) - f.pos).limit_length(lead)
	if t.spec == "b" and t.shots % 2 == 0:
		shot.goal += Vector2.from_angle(rng.randf() * TAU) * 0.4
	shot.tower = t
	shot.damage = s.dmg
	shots.append(shot)
	event.emit(&"shot", {"shot": shot})


func _step_shot(s: Shot, dt: float) -> void:
	s.age += dt
	if s.kind == "lava":
		s.pos = s.from.lerp(s.goal, minf(1.0, s.age / s.duration))
		if s.age >= s.duration:
			s.dead = true
			_lava_impact(s)
		return
	if s.target.dead:
		s.dead = true
		return
	s.goal = s.target.pos
	s.pos = s.pos.move_toward(s.goal, 13.0 * dt)
	if s.pos.distance_to(s.goal) < 0.1:
		s.dead = true
		if s.tower.spec == "a":
			var dir := (s.goal - s.from).normalized()
			var end: Vector2 = s.from + dir * (float(stats(s.tower).range) + 1.0)
			event.emit(&"pierce", {"from": s.from, "to": end})
			for f: Foe in foes.duplicate():
				if not f.dead and f != s.target and Geometry2D.get_closest_point_to_segment(f.pos, s.from, end).distance_to(f.pos) < 0.45:
					hit(f, s.damage, "arrow", s.tower)
		hit(s.target, s.damage, "arrow", s.tower)


func _lava_impact(s: Shot) -> void:
	event.emit(&"impact", {"pos": s.goal, "radius": s.tower.def.splash})
	for f in _near(s.goal, s.tower.def.splash):
		if not f.fly:
			hit(f, s.damage, "fire", s.tower)
	var p := Pool.new()
	p.id = _take_id()
	p.pos = s.goal
	p.radius = 1.1 if s.tower.spec == "a" else 0.75
	p.time = 3.0 * (2.0 if s.tower.spec == "a" else 1.0) * (1.0 + 0.6 * boon("fire_long"))
	p.dps = s.damage * 0.35 * (1.0 + 0.3 * boon("fire_long"))
	p.tower = s.tower
	pools.append(p)
	event.emit(&"pool", {"pool": p})


func _step_pool(p: Pool, dt: float) -> void:
	p.time -= dt
	p.tick -= dt
	if p.tick > 0.0:
		return
	p.tick += 0.25
	for f in _near(p.pos, p.radius):
		if not f.fly:
			hit(f, p.dps * 0.25, "fire", p.tower)


func _pulse(t: Tower, targets: Array[Foe], s: Dictionary) -> void:
	event.emit(&"pulse", {"tower": t, "radius": s.range})
	var push := t.spec == "b" and t.shots % 4 == 0
	for f in targets:
		_apply_slow(f, 0.45 if t.spec == "a" else 0.15, 1.8)
		f.wet = maxf(f.wet, 3.0 + 2.0 * boon("water_wide"))
		if push and f.frozen <= 0.0:
			_retreat(f, 0.5 if f.boss else 1.6)
		hit(f, s.dmg, "water", t)


func _lightning(t: Tower, first: Foe, s: Dictionary) -> void:
	var chain: Array[Foe] = [first]
	while chain.size() <= s.chain:
		var last: Foe = chain.back()
		var best: Foe = null
		var best_dist := 1.9
		for f in foes:
			if f.dead or chain.has(f):
				continue
			var d := f.pos.distance_to(last.pos) * (0.7 if f.wet > 0.0 else 1.0)
			if d < best_dist:
				best_dist = d
				best = f
		if best == null:
			break
		chain.append(best)
	event.emit(&"lightning", {"tower": t, "targets": chain})
	var dmg: float = s.dmg
	for f in chain:
		if t.spec == "b":
			f.stun = maxf(f.stun, 0.2 if f.boss else 0.5)
		hit(f, dmg, "lightning", t)
		if t.spec != "a":
			dmg *= 0.78


func _near(p: Vector2, radius: float) -> Array[Foe]:
	return foes.filter(func(f: Foe) -> bool: return not f.dead and f.pos.distance_to(p) <= radius)


func _apply_slow(f: Foe, amount: float, time: float) -> void:
	if f.slow_t <= 0.0 or amount >= f.slow:
		f.slow = amount
		f.slow_t = maxf(f.slow_t, time)


# --- Damage and combinations -------------------------------------------------

func hit(f: Foe, amount: float, kind: String, t: Tower) -> void:
	if f.dead:
		return
	var armored: bool = f.def.has("armor")
	match kind:
		"arrow":
			if f.fly:
				amount *= 1.5
			if armored:
				amount *= 0.5
			if f.frozen > 0.0 and not f.shattered:
				f.shattered = true
				amount *= 3.0
				_combo(f, "shatter", 1.0)
		"lightning":
			if armored:
				amount *= 1.4
			if f.wet > 0.0:
				amount *= 3.0 if boon("overload") else 2.0
				_combo(f, "overload", 0.35)
		"cold":
			if armored:
				amount *= 0.5
			if f.wet > 0.0 and f.frozen <= 0.0 and f.freeze_immune <= 0.0:
				f.wet = 0.0
				f.shattered = false
				f.frozen = (1.5 + 0.8 * boon("freeze")) * (0.45 if f.boss else 1.0)
				f.brittle = t != null and t.spec == "b"
				_combo(f, "freeze", 1.0)
		"fire":
			f.frozen = 0.0
			if f.wet > 0.0:
				f.wet = 0.0
				_steam(f, t)
				if f.dead:
					return
			else:
				f.burn_tower = t
				f.burn_dps = maxf(f.burn_dps if f.burn > 0.0 else 0.0, stats(t).dmg * 0.15)
				f.burn = 2.5
	_damage(f, amount, t)


func _steam(f: Foe, t: Tower) -> void:
	var strong := boon("steam") > 0
	var radius := 1.6 if strong else 1.1
	var dmg: float = stats(t).dmg * (1.4 if strong else 0.7)
	_combo(f, "steam", 1.0)
	event.emit(&"steam", {"pos": f.pos, "radius": radius})
	for other in _near(f.pos, radius):
		_damage(other, dmg, t)


func _combo(f: Foe, id: String, gain: float) -> void:
	combos += 1
	add_favor(gain)
	event.emit(&"combo", {"foe": f, "id": id})


func _damage(f: Foe, amount: float, t: Tower) -> void:
	if f.dead:
		return
	if t != null and t.level == 1 and f.def.has("hide"):
		amount *= Defs.HIDE_FACTOR
	if f.frozen > 0.0 and f.brittle:
		amount *= 1.5
	if f.wet > 0.0 and boon("water_dmg"):
		amount *= 1.15
	var dealt := minf(amount, f.hp)
	f.hp -= amount
	total_damage += dealt
	if t != null:
		t.damage_done += dealt
	if boon("execute") and f.hp < f.max_hp * (0.04 if f.boss else 0.12):
		f.hp = 0.0
	if f.hp <= 0.0:
		_kill(f, t)
	elif boon("charm") and not f.charm_rolled and f.hp < f.max_hp * 0.5:
		f.charm_rolled = true
		if not f.boss and rng.randf() < 0.3:
			f.charm = 2.5
			event.emit(&"charmed", {"foe": f})


func _kill(f: Foe, t: Tower) -> void:
	f.dead = true
	kills += 1
	if t != null:
		t.kills += 1
	add_favor(0.3 + 0.7 * boon("souls"))
	var coins := 0 if plague == "greed" else int(f.def.gold)
	if f.burn > 0.0 and t != null and t.spec == "b" and t.type == "hephaestus":
		coins += 2
	gold += coins
	event.emit(&"killed", {"foe": f, "gold": coins})
	if boon("shatter") and f.frozen > 0.0:
		event.emit(&"burst", {"pos": f.pos, "radius": 1.3})
		for other in _near(f.pos, 1.3):
			_damage(other, 15.0 + f.max_hp * 0.2, t)


func add_favor(amount: float) -> void:
	favor = minf(Defs.MAX_FAVOR, favor + amount)


# --- Spells ------------------------------------------------------------------

func spell_cost(id: String) -> int:
	return roundi(Defs.SPELLS[id].cost * (0.67 if boon("cheap_spells") else 1.0))


func cast(id: String, at: Vector2) -> bool:
	if phase != Phase.WAVE or favor < spell_cost(id):
		return false
	favor -= spell_cost(id)
	event.emit(&"cast", {"id": id, "pos": at})
	var radius: float = Defs.SPELLS[id].radius
	match id:
		"bolt":
			for f in _near(at, radius):
				f.stun = maxf(f.stun, 0.6)
				hit(f, 55.0 * pow(1.13, wave - 1), "lightning", null)
		"flood":
			for f in _near(at, radius):
				f.wet = maxf(f.wet, 5.0)
				_retreat(f, 0.8 if f.boss else 2.0)
		"time":
			time_slow = 5.0
	return true


func _take_id() -> int:
	_next_id += 1
	return _next_id
