extends SceneTree
# TODO 477: the growth points' formula, the softened boss rules, the stop's answering card. Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN477 ", "ok " if ok else "FAIL ", what)

func stop_run(seed_value: int, rule: String = ""):
	var s = RunState.new()
	s.start(seed_value)
	if rule != "":
		s.rule = rule
	s.choose(int(s.choices()[0]))
	s.fight_won(true, false, 0)
	return s

func boss_fight(rule: String):
	var s = RunState.new()
	s.start(91)
	s.rule = rule
	s.step = D.PATH_LAYERS.size()
	s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_boss_fight()
	sim.skill_clock = 1.0e6
	return [s, sim]

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	# --- the points ---
	var p = RunState.new()
	p.start(1)
	p.stats.fights = 6
	check(p.meta_points() == 24, "dead in the city after six fights: 24 points (a first run still buys the first 20-point card)")
	p.round_index = 3
	p.stats.fights = 26
	check(p.meta_points() == 20 + 18 + 20, "three scales and 26 fights: %d" % p.meta_points())
	p.round_index = 10
	p.stats.fights = 70
	p.won = true
	check(p.meta_points() == 20 + 60 + 56 + 20, "the whole expedition: %d" % p.meta_points())
	var full: int = 0
	for pd in RunProfile.PERKS:
		for lv in pd.price:
			full += int(lv)
	check(full == 470 and ceil(470.0 / 63.0) == 8, "all five perks cost %d; a build-wise run's 63 points is about 7 runs" % full)

	# --- the softened rules ---
	var f: Array = boss_fight("armor")
	var sim = f[1]
	var boss: Dictionary = sim.boss_actor()
	var h0: float = float(boss.hp)
	sim.apply_damage(boss, sim.armor_floor() * .5, 1, 0)
	var light: float = h0 - float(boss.hp)
	check(absf(light - sim.armor_floor() * .5 * .25) < .001, "heavy armour: under the floor, 25% of the hit gets through (-75%)")
	var h1: float = float(boss.hp)
	sim.apply_damage(boss, sim.armor_floor() * 2.0, 1, 0)
	check(absf((h1 - float(boss.hp)) - sim.armor_floor() * 2.0) < .01, "at or over the floor: the whole hit")
	check(D.rule_text("armor", 4).contains("降低 75%") and not D.rule_text("armor", 4).contains("无效"), "its words say -75%")   # (the user's wording since TODO 525)
	check(D.SHORT_TIME == 3.0 and str(D.RULES.short.text).contains("3 秒"), "the short circuit: 3 seconds, and its words say so")
	var f2: Array = boss_fight("short")
	var s2 = f2[0]
	var sim2 = f2[1]
	s2.modules = ["warhead", "scope", "full"]
	sim2.short_off["scope"] = D.SHORT_TIME
	sim2.tick_rules(0.0)
	for i in int((D.SHORT_TIME + .1) * 60):
		sim2.short_off["scope"] = float(sim2.short_off.get("scope", 0.0)) - 1.0 / 60.0
		if float(sim2.short_off["scope"]) <= 0.0:
			sim2.short_off.erase("scope")
	check(sim2.live("scope"), "power is back after 3 seconds")
	check(D.INERT_REACH == 140.0, "inert wreckage reaches 140")
	var f3: Array = boss_fight("inert")
	var sim3 = f3[1]
	var b3: Dictionary = sim3.boss_actor()
	check(sim3.inert_at(Vector2(b3.pos) + Vector2(float(b3.radius) + 120.0, 0)) and not sim3.inert_at(Vector2(b3.pos) + Vector2(float(b3.radius) + 200.0, 0)), "a kill 120 from the colossus's edge is inert; one 200 away is not")

	# --- the answering card ---
	var rules_ok: bool = true
	for r in D.RULE_POOL:
		var spec: Dictionary = D.COUNTERS[r]
		rules_ok = rules_ok and spec.has("weapons") and spec.has("modules") and spec.has("bodies")
		for w in spec.weapons:
			rules_ok = rules_ok and D.WEAPONS.has(int(w))
		for m in spec.modules:
			rules_ok = rules_ok and (D.MODULES.has(str(m)) or str(m) == "overflow")
		rules_ok = rules_ok and (spec.weapons.size() + spec.modules.size() > 0 or str(spec.bodies) != "")
	check(rules_ok and D.COUNTERS.size() == D.RULE_POOL.size(), "every rule has its answers: guns, chips, planetary guns (all real)")
	var per_rule: Dictionary = {}
	for r in D.RULE_POOL:
		var good: bool = true
		var stops: int = 0
		for i in 30:
			var s = stop_run(500 + i, str(r))
			s.round_index = 2   # (a scale with planetary guns on offer)
			s.rule = str(r)
			s.rule_rolled_for = 2
			s.roll_shop()
			var marked: Array = s.shop.filter(func(x): return str(x.card.get("counter", "")) == str(r))
			var pool_keys: Array = s.counter_pool(str(r)).map(func(c): return s.card_key(c))
			good = good and marked.size() == 1 and s.card_key(marked[0].card) in pool_keys
			stops += 1
		per_rule[r] = good
	check(per_rule.values().all(func(v): return bool(v)), "every stop, every rule: exactly one card on the shelf answers it, and it is one of its answers (%s)" % str(per_rule))
	var rs = stop_run(77, "armor")
	check(rs.shop.filter(func(x): return str(x.card.get("counter", "")) == "armor").size() == 1, "a first stop has it too")
	rs.money = 99
	var count_all: bool = true
	for i in 40:
		rs.refresh_shop()
		count_all = count_all and rs.shop.filter(func(x): return str(x.card.get("counter", "")) == "armor").size() == 1
	check(count_all, "forty refreshes later: always one")
	var ci: int = 0
	for i in rs.shop.size():
		if str(rs.shop[i].card.get("counter", "")) == "armor":
			ci = i
	rs.toggle_lock(ci)
	var kept_key: String = rs.card_key(rs.shop[ci].card)
	for i in 8:
		rs.refresh_shop()
	check(rs.card_key(rs.shop[ci].card) == kept_key and rs.shop.filter(func(x): return str(x.card.get("counter", "")) == "armor").size() == 1, "locked, it stays through the refreshes, and is still the one")
	# nothing to answer with
	var none = stop_run(78, "jam")
	none.modules = D.COUNTERS.jam.modules.duplicate()
	none.roll_shop()
	check(none.shop.filter(func(x): return str(x.card.get("counter", "")) != "").is_empty(), "all its answers already held: the place holds an ordinary card")
	# bodies: a rule that asks for planetary guns of a kind
	var bd = stop_run(79, "armor")
	bd.round_index = 5
	bd.rule_rolled_for = 5
	var heavy_only: bool = true
	for c in bd.counter_pool("armor"):
		if str(c.type) == "body":
			var attack: String = str(RunState.Classic.BODIES[int(c.stage)][int(c.slot)].attack)
			heavy_only = heavy_only and int(RunState.Classic.ATTACK_EVERY.get(attack, 1)) >= 3
	check(heavy_only, "heavy armour's planetary guns are the heavy-beat ones")

	# --- the stop before the next scale knows its rule ---
	var b = RunState.new()
	b.start(33)
	b.step = D.PATH_LAYERS.size()
	b.choose(int(b.choices()[0]))
	var old_rule: String = b.rule
	b.fight_won(true, false, 0)
	check(b.round_index == 1 and b.round_over() and b.rule_rolled_for == 1 and b.rule != "", "the colossus falls: the next scale's rule is drawn at once (%s)" % b.rule)
	check(b.counter_rule() == b.rule and b.shop.filter(func(x): return str(x.card.get("counter", "")) == b.rule).size() <= 1, "so the stop between answers it")
	var keep: String = b.rule
	b.open_round()
	check(b.rule == keep, "and the scale that opens keeps it (not drawn again)")
	var oldrun = RunState.new()
	oldrun.from_save(b.to_save())
	oldrun.rule_rolled_for = -1
	oldrun.step = D.PATH_LAYERS.size() + 1
	check(oldrun.counter_rule() == "", "an old file at that stop (no word of when the rule was drawn): nothing to answer yet")
	oldrun.step = 3
	check(oldrun.counter_rule() == oldrun.rule, "an old file mid-scale: its rule as ever")
	print("RUN477 failures=", failures)
	quit(1 if failures > 0 else 0)
