extends SceneTree
# TODO 480 batch 4 (design 10.2, 9.4): the guards under load. The growth product held at x1000, one hit held
# at 1e15 and never not-a-number, a fire rate far past the floor (volleys), the pledge's counter-blows with
# the kill blasts chaining: nothing breaks, nothing hangs, a sim step stays within its budget. Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const STEP_BUDGET_MS := 33.0     # one sim step (1/60 s) of a full field: two frames' time at most
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN480F ", "ok " if ok else "FAIL ", what)

func fresh(seed_value: int = 7, rung: int = 0):
	var s = RunState.new()
	s.start(seed_value, "standard", rung)
	return s

func finite_field(sim) -> bool:
	for e in sim.enemies:
		if not is_finite(float(e.hp)) or not is_finite(float(e.get("unit_hp", 0.0))):
			return false
	return is_finite(float(sim.health))

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	guards()
	await volleys()
	await counter_chain()
	print("RUN480F failures=", failures)
	quit(1 if failures > 0 else 0)

func guards() -> void:
	var s = fresh(1)
	s.modules = ["breeder", "compound", "teardown", "relay", "breeder"]
	s.modules = ["breeder", "relay", "compound", "teardown", "lone"]
	for id in ["breeder", "compound", "teardown"]:
		s.mod_state[id] = {"grow": 1.0e9, "count": 7, "sell": 0, "mark": ""}
	var res: Dictionary = RM.run_through(s, 1.0, {})
	var perm: float = 1.0
	for st in res.steps:
		if str(st.id) in D.PERM_MULT or str(st.get("copy", "")) in D.PERM_MULT:
			perm *= float(st.v)
	check(perm <= D.PERM_CAP * 1.0000001 and res.steps.any(func(st): return bool(st.get("capped", false))), "three growth chips at a billion each (and the relay's copy): their product held at x1000 (x%.0f)" % perm)
	var lone: float = 0.0
	for st in res.steps:
		if str(st.id) == "lone":
			lone = float(st.v)
	check(lone > 1.0, "...a multiplier that is not growth is not held")
	var big = fresh(2)
	big.modules = ["scrap", "lone", "full", "focus", "opener"]
	big.mod_state["scrap"] = {"grow": 1.0e300, "count": 0, "sell": 0, "mark": ""}
	var r2: Dictionary = RM.run_through(big, 1.0e300, {"opener": true, "focus_stacks": 9})
	check(is_finite(float(r2.value)) and float(r2.value) <= D.DMG_CAP, "a hit of 1e300 through the chips: held at 1e15, a number (%s)" % str(r2.value))
	var inf_run = fresh(3)
	inf_run.modules = ["scrap"]
	inf_run.mod_state["scrap"] = {"grow": INF, "count": 0, "sell": 0, "mark": ""}
	var r3: Dictionary = RM.run_through(inf_run, 10.0, {})
	check(is_finite(float(r3.value)), "a store of inf: the step is skipped, the shot stays a number (%s)" % str(r3.value))

func step_ms(sim, frames: int) -> Array:
	# [mean ms, slowest ms] of `frames` sim steps.
	var total: float = 0.0
	var worst: float = 0.0
	for i in frames:
		var t0: int = Time.get_ticks_usec()
		sim.advance(1.0 / 60.0, false)
		var dt: float = float(Time.get_ticks_usec() - t0) / 1000.0
		total += dt
		worst = maxf(worst, dt)
	return [total / frames, worst]

func volleys() -> void:
	var s = fresh(10)
	s.round_index = 5
	s.weapons = [{"idx": 0, "level": 5}, {"idx": 4, "level": 5}, {"idx": 1, "level": 5}]
	s.modules = ["profit", "echo", "breeder", "warhead", "swap"]
	s.mod_state["profit"] = {"grow": 1.0e4, "count": 0, "sell": 0, "mark": ""}
	s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_fight(s.current())
	for i in D.FIELD_CAP:
		sim.spawn_enemy(3)
	for e in sim.enemies:
		e.hp = 1.0e14
		e.unit_hp = 1.0e14
	check(absf(sim.volley_size(0) - D.FIRE_FLOOR / 0.002) < 1e-6, "the fire rate ten thousand times over: a volley is worth %.0f shots (the raw gap's own 0.002 s guard)" % sim.volley_size(0))
	var ms: Array = step_ms(sim, 180)
	check(float(ms[0]) < STEP_BUDGET_MS, "3 s of a full field firing volleys: a step %.2f ms on average (budget %.0f)" % [float(ms[0]), STEP_BUDGET_MS])
	check(sim.shots.size() <= D.FIELD_CAP * D.LOGICAL_CAP * 3 and sim.effects.size() <= D.EFFECT_CAP + 10, "rounds in flight and effects stay bounded (%d / %d)" % [sim.shots.size(), sim.effects.size()])
	check(finite_field(sim), "every threat's health a number")
	check(int(sim.volley_log.folded) > 0 and int(sim.volley_log.replays) <= int(sim.volley_log.volleys) * (D.EVENT_BATCH_CAP - 1) + int(sim.volley_log.volleys), "past 24 shots the rest fold into one; echo replays at most 4 a volley (%s)" % str(sim.volley_log))
	await process_frame

func counter_chain() -> void:
	var s = fresh(20)
	s.round_index = 3
	s.modules = ["pledge", "chain", "aftershock", "fuse", "overflow"]
	s.money = 999
	s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_fight(s.current())
	for i in D.FIELD_CAP:
		sim.spawn_enemy(4)
	var leaks: int = 0
	var worst: float = 0.0
	for k in 40:
		var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead))
		if alive.is_empty():
			for i in 10:
				sim.spawn_enemy(4)
			alive = sim.enemies.filter(func(e): return not bool(e.dead))
		sim.pledge_ready = 0.0
		alive[0].age = float(alive[0].lifetime)
		var ms: Array = step_ms(sim, 4)
		worst = maxf(worst, float(ms[1]))
		leaks += 1
	check(int(s.stats.get("pledged", 0)) == int(D.ENGINE.pledge.max), "forty leaks: the pledge goes off its 8 and no more (%d)" % int(s.stats.get("pledged", 0)))
	check(sim.pledge_depth == 0 and sim.pending_strikes.size() <= 64, "the counter-blows' kills chain within the strike queue (%d waiting), no recursion left open" % sim.pending_strikes.size())
	check(worst < STEP_BUDGET_MS * 3.0, "the slowest step with the blows and the blasts: %.2f ms" % worst)
	check(finite_field(sim) and float(sim.health) >= 0.0, "every number still a number")
	# the colossus under the blows: 2% at most each
	var b = fresh(21)
	b.modules = ["pledge"]
	b.step = D.PATH_LAYERS.size()
	b.chosen = b.path.size() - 1
	var sb = RunCombat.new()
	sb.setup_run(b)
	sb.start_boss_fight()
	var boss: Dictionary = sb.boss_actor()
	var h0: float = float(boss.hp)
	for k in 8:
		sb.pledge_blow(1.0e15)
	check(h0 - float(boss.hp) <= .02 * 8 * sb.boss_max_hp() + 1.0 and is_finite(float(boss.hp)), "eight blows of 1e15 on the colossus: 2%% each at most (%.1f%%)" % (100.0 * (h0 - float(boss.hp)) / sb.boss_max_hp()))
	await process_frame
