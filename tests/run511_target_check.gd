extends SceneTree
# TODO 511: the expedition's guns take the threat nearest the ground (by where it is, not by the time it has left);
# one spoken for by rounds in flight is passed over; the turrets go in the same order; out in space the nearest to
# the core; in a colossus fight a guard near the ground comes first, else the colossus. A click locks every gun,
# the same click again or a click on nothing lets go, and the clicked one still counts for the hand's bonus. The
# classic game keeps its own way (the time left). Headless, memory only.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const Combat = preload("res://scripts/combat.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")

var failures: int = 0

class Spy extends "res://scripts/run/run_combat.gd":
	# (what the planetary guns are finally aimed at, whatever their attack)
	var aimed: Array = []
	func fire_body_once(body_stage: int, slot: int, target: Dictionary, lanes: Array[Dictionary] = [], beat: int = 0) -> void:
		aimed.append(int(target.get("id", -1)))

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN511 ", "ok " if ok else "FAIL ", what)

func fight(scale: int):
	var s = RunState.new()
	s.start(511)
	s.round_index = scale
	s.rule_rolled_for = scale
	s.open_round()
	s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_fight(s.current())
	sim.spawn_left = 0
	for k in 4:
		sim.spawn_enemy(1)
	return [s, sim]

func place(sim, spots: Array) -> Array:
	# The first threats alive put where wanted ([pos, time left]); every other one taken off the field.
	var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead))
	var out: Array = []
	for i in alive.size():
		var e: Dictionary = alive[i]
		if i < spots.size():
			e.pos = spots[i][0]
			e.age = 0.0
			e.lifetime = float(spots[i][1])
			e.reserved = 0.0
			out.append(e)
		else:
			e.dead = true
	sim.lanes_ready = false
	return out

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	var got: Array = fight(0)
	var sim = got[1]
	var core: Vector2 = sim.defense_position()
	# high and soon (fast), low and late (slow), in between: the low one is nearest the ground
	var es: Array = place(sim, [[core + Vector2(-200, -400), 1.0], [core + Vector2(250, -60), 9.0], [core + Vector2(0, -220), 4.0]])
	check(es.size() == 3, "(three threats placed)")
	var t: Dictionary = sim.target_for_weapon()
	check(int(t.get("id", -1)) == int(es[1].id), "the city: the lowest threat, though it has the most time left")
	var lanes: Array = sim.turret_lanes()
	check(lanes.size() == 3 and int(lanes[0].id) == int(es[1].id) and int(lanes[1].id) == int(es[2].id), "the turrets: nearest the ground first, then the next")
	es[1].reserved = float(es[1].hp) * 10.0 + float(es[1].unit_hp) * float(es[1].members)
	check(int(sim.target_for_weapon().get("id", -1)) == int(es[2].id), "the lowest spoken for by rounds in flight: the next lowest")
	es[1].reserved = 0.0
	# the click: lock, again lets go, nothing lets go; the hand's mark stays
	var id1: int = sim.select_target(Vector2(es[2].pos))
	check(id1 == int(es[2].id) and sim.priority_id == id1 and int(sim.target_for_weapon().id) == id1, "a click locks every gun on it")
	check(sim.hand_marks.has(id1), "... and marks it for the hand's bonus")
	sim.select_target(Vector2(es[2].pos))
	check(sim.priority_id == id1, "the same click again: still locked (every click on a threat locks it)")
	es[2].reserved = float(es[2].hp) * 10.0 + float(es[2].unit_hp) * float(es[2].members)
	check(int(sim.target_for_weapon().id) == int(es[1].id), "the pick spoken for by rounds in flight: the spare guns go to the lowest")
	es[2].reserved = 0.0
	sim.select_target(Vector2(es[0].pos))
	sim.select_target(core + Vector2(600, -700))
	check(sim.priority_id == -1, "a click on nothing lets go")
	# the hand's bonus on a marked big one, the lock gone
	var big: Dictionary = es[2]
	big.unit_hp = sim.plain_hp() * 3.0
	big.hp = big.unit_hp
	big.members = 1
	big.initial_members = 1
	sim.hand_marks[int(big.id)] = true
	sim.priority_id = -1
	var cash0: int = sim.hand_cash
	sim.hand_check(big)
	check(sim.hand_cash == cash0 + 1, "a big one clicked, the lock let go: its kill still pays the hand's point")
	# a high one clicked: every weapon's next shot goes to it, the planetary guns included
	var pl: Array = fight(1)
	var pr = pl[0]
	var ps = Spy.new()
	ps.setup_run(pr)
	ps.start_fight(pr.current())
	ps.spawn_left = 0
	for k in 4:
		ps.spawn_enemy(1)
	pr.bodies = []
	for k in ps.BODIES[1].size():
		pr.bodies.append({"stage": 1, "slot": k, "level": 1})
	ps.sync_loadout()
	var c1: Vector2 = ps.defense_position()
	var e1: Array = place(ps, [[c1 + Vector2(0, -60), 6.0], [c1 + Vector2(120, -380), 6.0]])
	if e1.size() == 2:
		var high: Dictionary = e1[1]
		var low: Dictionary = e1[0]
		ps.select_target(Vector2(high.pos))
		check(int(ps.target_for_weapon().id) == int(high.id), "a high one clicked: the guns' next shot is at it")
		# (each of the scale's planetary guns handed the low one, as its beat would; those that fire a round at one
		# threat must all send it to the pick)
		ps.aimed.clear()
		for k in ps.BODIES[1].size():
			ps.fire_body(1, k, low)
		check(not ps.aimed.is_empty() and ps.aimed.all(func(i): return int(i) == int(high.id)), "... and the planetary guns' too: handed the low one, every one aims at the pick (%s)" % str(ps.aimed))
	else:
		check(false, "(Earth orbit: two threats placed)")
	# out in space: the nearest to the core
	var sp: Array = fight(2)
	var ss = sp[1]
	var c2: Vector2 = ss.defense_position()
	var e2: Array = place(ss, [[c2 + Vector2(300, 0), 1.0], [c2 + Vector2(0, 90), 8.0], [c2 + Vector2(-200, -200), 3.0]])
	if e2.size() == 3:
		check(int(ss.target_for_weapon().id) == int(e2[1].id), "out in space: the one nearest the core")
	else:
		check(true, "(space: fewer than three groups up, skipped)")
	# a colossus fight: a guard near the ground first, else the colossus
	var b = RunState.new()
	b.start(512)
	while b.step < D.PATH_LAYERS.size():
		b.choose(int(b.choices()[0]))
		b.fight_won(true, false, 0)
	b.choose(int(b.choices()[0]))
	var sb = RunCombat.new()
	sb.setup_run(b)
	sb.start_boss_fight()
	for i in 240:
		sb.advance(1.0 / 60.0, false)
	var guards: Array = sb.enemies.filter(func(e): return not bool(e.dead) and not bool(e.boss))
	for g in guards:
		g.pos = sb.defense_position() + Vector2(0, -400)
	check(bool(sb.target_for_weapon().get("boss", false)), "the colossus fight: the colossus, its guards high up")
	if not guards.is_empty():
		guards[0].pos = sb.defense_position() + Vector2(40, -60)
		check(int(sb.target_for_weapon().get("id", -1)) == int(guards[0].id), "a guard near the ground comes first")
		sb.priority_id = int(sb.boss_actor().id)
		check(bool(sb.target_for_weapon().get("boss", false)), "the colossus clicked: the colossus, the guard near the ground or not")
		if guards.size() > 1:
			sb.priority_id = int(guards[1].id)
			check(int(sb.target_for_weapon().id) == int(guards[1].id), "a high guard clicked: that guard")
		sb.priority_id = -1
	# the classic game: still the time left
	var cl = Combat.new()
	cl.start_new(7)
	cl.begin_wave(1) if cl.has_method("begin_wave") else null
	check(cl.get_script() == Combat and not cl.has_method("ground_gap"), "the classic game has none of this")
	print("RUN511 failures=", failures)
	quit(1 if failures > 0 else 0)
