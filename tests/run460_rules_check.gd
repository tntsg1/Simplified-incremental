extends SceneTree
# TODO 460 (design/远征难度.md): the threat curve and the colossus's eight rules. Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN460 ", "ok " if ok else "FAIL ", what)

func boss_fight(rule: String, modules: Array = []):
	var s = RunState.new()
	s.start(31)
	s.modules = modules
	var sim = RunCombat.new()
	sim.setup_run(s)
	s.rule = rule
	s.step = D.PATH_LAYERS.size()
	s.choose(s.path.size() - 1)
	sim.start_boss_fight()
	return [s, sim]

func a_threat(sim) -> Dictionary:
	for i in 900:
		for o in sim.enemies:
			if not bool(o.dead) and not bool(o.boss):
				return o
		sim.advance(1.0 / 60.0, false)
	return {}

func run() -> void:
	# --- the curve ---
	var s = RunState.new()
	s.start(5)
	var p0: Dictionary = {"kind": "small", "step": 0}
	var p3: Dictionary = {"kind": "small", "step": 3}
	var e3: Dictionary = {"kind": "big", "step": 3}
	check(is_equal_approx(s.enemy_mult(p3), s.enemy_mult(p0) * pow(s.step_growth(), 3)), "each route step multiplies the threats by STEP_GROWTH")
	check(is_equal_approx(s.enemy_mult(e3), s.enemy_mult(p3) * 1.5), "an elite fight x1.5")
	check(is_equal_approx(s.boss_mult(), pow(s.step_growth(), D.BOSS_STEP) * 2.0 * float(D.BOSS_ROUND[0])), "the colossus: one step past the route, x2")
	var m0: float = s.enemy_mult(p0)
	s.round_index = 1
	check(is_equal_approx(s.enemy_mult(p0), m0 * float(D.ROUND_HP[1])), "a big jump between scales (x%.1f)" % float(D.ROUND_HP[1]))
	check(D.RULE_POOL.size() == 8 and D.RULE_POOL.all(func(r): return D.RULES.has(r) and D.RULES[r].has("counters")), "eight boss rules, each with what it counters")
	# --- armour (fixed floor) ---
	var f: Array = boss_fight("armor")
	var sim = f[1]
	var boss: Dictionary = sim.boss_actor()
	var hp0: float = float(boss.hp)
	sim.apply_damage(boss, sim.armor_floor() * .5, 1, 0)
	check(is_equal_approx(hp0 - float(boss.hp), sim.armor_floor() * .5 * .25), "heavy armour: a round under the floor does a quarter of its damage (TODO 477)")
	sim.apply_damage(boss, sim.armor_floor() * 2.0, 1, 0)
	check(float(boss.hp) < hp0, "heavy armour: one over it gets through")
	# --- split ---
	f = boss_fight("split")
	sim = f[1]
	boss = sim.boss_actor()
	sim.spawn_escorts(2, true)
	var g: Dictionary = {}
	for o in sim.enemies:
		if str(o.kind) == "escort" and not bool(o.dead):
			g = o
	hp0 = float(boss.hp)
	sim.apply_damage(boss, 1000.0, 1, 1)
	check(sim.escorts_alive() > 0 and is_equal_approx(hp0 - float(boss.hp), 300.0), "split shield: with a guard alive it takes 30%")
	# Meteor rain fragments have kind="escort" with rain=true: must NOT count as split-shield escorts.
	for o in sim.enemies:
		if str(o.kind) == "escort":
			o.dead = true
	# (the colossus's move in its active phase, as the city's meteor rain spawns them; then back to no move)
	var keep: Dictionary = sim.skill
	sim.skill = {"kind": "meteor_rain", "phase": "active"}
	sim.spawn_escorts(3, false)
	sim.skill = keep
	hp0 = float(boss.hp)
	sim.apply_damage(boss, 1000.0, 1, 1)
	check(sim.escorts_alive() == 0 and is_equal_approx(hp0 - float(boss.hp), 1000.0), "split shield: meteor rain fragments do not grant 70% damage reduction")
	# --- jam ---
	f = boss_fight("jam")
	check(is_equal_approx(f[1].skill_cd_scale(), .5), "signal jam: skills cool at half speed")
	# --- short ---
	f = boss_fight("short", ["warhead", "full", "dash"])
	s = f[0]
	sim = f[1]
	for i in int((D.SHORT_EVERY + .2) * 60):
		sim.tick_rules(1.0 / 60.0)
	var warned: Array = sim.short_warn.keys()
	check(warned.size() == 1 and str(warned[0]) in ["warhead", "full"], "short circuit: a module chip (never an active one) flickers first (%s)" % str(warned))
	for i in int((D.SHORT_WARN + .1) * 60):
		sim.tick_rules(1.0 / 60.0)
	var cut: String = str(sim.short_off.keys()[0]) if not sim.short_off.is_empty() else ""
	check(cut != "" and not sim.live(cut), "short circuit: then it is cut off")
	var e: Dictionary = a_threat(sim)
	var steps: Array = RM.pipeline(sim, 0, e, 26.0, {}).steps
	check(not steps.any(func(st): return str(st.id) == cut), "a cut chip is left out of the shot's sum")
	for i in int((D.SHORT_TIME + .1) * 60):
		sim.tick_rules(1.0 / 60.0)
	check(sim.live(cut), "short circuit: power back after %d s" % int(D.SHORT_TIME))
	# --- brace ---
	f = boss_fight("brace")
	sim = f[1]
	boss = sim.boss_actor()
	hp0 = float(boss.hp)
	for i in D.BRACE_SHOTS:
		sim.apply_damage(boss, 500.0, 1, 0)
	check(is_equal_approx(float(boss.hp), hp0), "bracing armour: a gun's first %d rounds do nothing" % D.BRACE_SHOTS)
	sim.apply_damage(boss, 500.0, 1, 0)
	check(float(boss.hp) < hp0, "bracing armour: the next one gets through")
	hp0 = float(boss.hp)
	sim.apply_damage(boss, 500.0, 1, 1)
	check(is_equal_approx(float(boss.hp), hp0), "bracing armour: counted per gun")
	sim.elapsed += D.BRACE_EVERY
	hp0 = float(boss.hp)
	sim.apply_damage(boss, 500.0, 1, 0)
	check(is_equal_approx(float(boss.hp), hp0), "bracing armour: again in the next window")
	# --- inert ---
	f = boss_fight("inert", ["chain"])
	sim = f[1]
	boss = sim.boss_actor()
	var fired: Array = []
	sim.module_fired.connect(func(id, _t, _a): fired.append(id))
	var near: Dictionary = a_threat(sim)
	near.pos = Vector2(boss.pos) + Vector2(30, 0)
	near.hp = 5.0
	near.unit_hp = 5.0
	sim.apply_damage(near, 50.0, 1, 0)
	check(not "chain" in fired, "inert wreckage: a kill beside the colossus sets nothing off")
	var far: Dictionary = a_threat(sim)
	far.pos = Vector2(boss.pos) + Vector2(900, 0)
	far.hp = 5.0
	far.unit_hp = 5.0
	sim.apply_damage(far, 50.0, 1, 0)
	check("chain" in fired, "inert wreckage: one far from it still blasts")
	# --- phase ---
	f = boss_fight("phase", ["focus"])
	sim = f[1]
	boss = sim.boss_actor()
	sim.priority_id = int(boss.id)
	sim.focus_track[0] = [int(boss.id), 6]
	for i in int((D.PHASE_EVERY + .1) * 60):
		sim.tick_rules(1.0 / 60.0)
	check(sim.focus_track.is_empty() and sim.priority_id == -1, "phase drift: the run of hits and the pick on it are lost")
	# --- tax ---
	f = boss_fight("tax")
	s = f[0]
	sim = f[1]
	s.money = 9
	sim.note_leak({"elite": false, "kind": "rock", "arch": "swarm", "members": 1, "initial_members": 1, "pos": Vector2.ZERO})
	check(s.money == 9 - D.TAX, "golden maw: a leak takes %d points" % D.TAX)
	s.money = 1
	sim.note_leak({"elite": false, "kind": "rock", "arch": "swarm", "members": 1, "initial_members": 1, "pos": Vector2.ZERO})
	check(s.money == 0, "golden maw: never below zero")
	print("RUN460 failures=%d" % failures)
	quit()
