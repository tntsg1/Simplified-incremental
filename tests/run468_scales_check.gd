extends SceneTree
# TODO 468: the expedition's ten scales. Headless: the ten-entry tables agree, every scale starts a
# plain fight and a colossus fight on its own sky and roster, the campaign's peak waves, late threats
# and weak points stay out, only a meteor rain makes rain, every picked planetary gun fires and hurts,
# the colossus's move hook works, and a run kept at any scale reads back the same.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN468 ", "ok " if ok else "FAIL ", what)

func fresh(scale_i: int, seed_value: int = 77):
	var s = RunState.new()
	s.start(seed_value)
	s.round_index = scale_i
	s.open_round()
	return s

func boss_node(s) -> void:
	s.step = D.PATH_LAYERS.size()
	var ch: Array = s.choices()
	s.choose(int(ch[0]))

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	# --- the tables ---
	var n: int = D.ROUNDS
	check(n == 10, "ten scales")
	var tables: Dictionary = {"ROUND_HP": D.ROUND_HP, "SCALE_POWER": D.SCALE_POWER, "COUNT_SCALE": D.COUNT_SCALE, "STEP_GROWTH": D.STEP_GROWTH, "BOSS_ROUND": D.BOSS_ROUND, "ARMOR_FLOOR": D.ARMOR_FLOOR, "SCALE_NAMES": D.SCALE_NAMES, "BODY_HIT": D.BODY_HIT, "BODY_PRICE": D.BODY_PRICE, "BODY_PICK": D.BODY_PICK, "CHART": D.CHART}
	for name in tables:
		check(tables[name].size() == n, "%s has an entry for each of the ten scales" % name)
	check(D.BOSS_WINDOW == 75.0, "the colossus window is the same 75 s everywhere")
	var up: bool = true
	var boss_hp: Array = []
	for i in n:
		var s = fresh(i)
		boss_hp.append(s.boss_mult())
		if i > 0:
			up = up and float(D.ROUND_HP[i]) > float(D.ROUND_HP[i - 1]) and float(D.SCALE_POWER[i]) > float(D.SCALE_POWER[i - 1]) and float(D.ARMOR_FLOOR[i]) > float(D.ARMOR_FLOOR[i - 1]) and float(boss_hp[i]) > float(boss_hp[i - 1])
	check(up, "difficulty climbs scale on scale: threat base, gun power, armour floor, colossus")
	var rel_up: bool = true
	for i in range(1, n):
		rel_up = rel_up and float(D.ROUND_HP[i]) / float(D.SCALE_POWER[i]) >= float(D.ROUND_HP[i - 1]) / float(D.SCALE_POWER[i - 1]) - .001
	check(rel_up, "threats outgrow the guns' scale power a little each scale (relative toughness never falls)")
	check(D.ROUND_HP.slice(0, 3) == [1.0, 8.0, 48.0] and D.SCALE_POWER.slice(0, 3) == [1.0, 4.0, 13.0] and D.STEP_GROWTH.slice(0, 3) == [1.22, 1.40, 1.45] and D.COUNT_SCALE.slice(0, 3) == [1.0, 1.6, 1.8], "the first three scales keep the tuned numbers")
	check(D.rule_text("armor", 3).contains(D.num_text(float(D.ARMOR_FLOOR[3]))) and not D.rule_text("armor", 9).contains("378"), "the heavy armour's words come from the table, per scale")
	check(D.num_text(42.0, 1) == "42" and D.num_text(30000.0, 1) == "3 万" and D.num_text(272000.0, 1) == "27.2 万" and D.num_text(1.2e8, 1) == "1.2 亿" and D.num_text(3.4e12, 1) == "3.4 兆" and D.num_text(42.0, 0) == "42" and D.num_text(30000.0, 0) == "30.00K", "big numbers read short, by the language (万 亿 兆 / K M B T)")
	var names_ok: bool = true
	for i in n:
		names_ok = names_ok and str(D.SCALE_NAMES[i]) != ""
	check(names_ok, "every scale is named")
	var bodies_total: int = 0
	var pick_ok: bool = true
	for i in range(1, n):
		bodies_total += D.body_slots(i).size()
		for k in D.body_slots(i):
			pick_ok = pick_ok and D.BODY_NAMES.has("%d:%d" % [i, int(k)]) and D.BODY_TEXT.has("%d:%d" % [i, int(k)]) and int(k) < Combat.BODIES[i].size()
	check(pick_ok, "every picked planetary gun has its classic body, its name and its words")
	check(bodies_total >= 27 and bodies_total <= 36 and D.body_slots(0).is_empty(), "27 to 36 planetary guns across scales 1-9 (%d)" % bodies_total)

	# --- each scale in a fight ---
	for i in n:
		var s = fresh(i)
		var sim = RunCombat.new()
		sim.setup_run(s)
		var special: int = 0
		var peak_seen: bool = false
		s.choose(int(s.choices()[0]))
		sim.start_fight(s.current())
		check(sim.stage == i and sim.stage_data().title != "", "scale %d: the fight stands on the classic chapter of that index" % i)
		for f in 60 * 14:
			sim.advance(1.0 / 60.0, false)
			if sim.peak_kind() != "" or sim.peak_state != 0:
				peak_seen = true
			for e in sim.enemies:
				if e.has("special"):
					special += 1
		check(not peak_seen and special == 0, "scale %d: no peak wave and no late threat (%d specials)" % [i, special])
		check(sim.enemies.size() + sim.spawn_left > 0 or sim.mode != "wave", "scale %d: threats come" % i)
		check(sim.weak.is_empty(), "scale %d: no colossus weak points" % i)

	# --- the colossus: its own sky, the rain mark only on a meteor rain ---
	for i in n:
		var s = fresh(i)
		var sim = RunCombat.new()
		sim.setup_run(s)
		boss_node(s)
		sim.start_boss_fight()
		var boss: Dictionary = sim.boss_actor()
		check(not boss.is_empty() and str(boss.kind) == str(sim.catalog.stages[i].boss_kind), "scale %d: the colossus is the classic chapter's (%s)" % [i, str(boss.get("kind", ""))])
		check(is_equal_approx(sim.boss_max_hp(), D.BOSS_HP * s.boss_mult()), "scale %d: its health is the expedition's" % i)
		var moves: Dictionary = {}
		var bad_rain: int = 0
		var rain_n: int = 0
		var vans: int = 0
		for f in 60 * 40:
			sim.advance(1.0 / 60.0, false)
			if not sim.skill.is_empty():
				moves[str(sim.skill.kind)] = true
			for e in sim.enemies:
				if e.has("rain"):
					rain_n += 1
					if not moves.has("meteor_rain"):
						bad_rain += 1
				if e.has("vanguard"):
					vans += 1
		check(bad_rain == 0, "scale %d: only a meteor rain marks rain (moves: %s, rain seen %d)" % [i, ",".join(moves.keys()), rain_n])
		check(not moves.is_empty() and vans == 0, "scale %d: the colossus makes its move" % i)
		if moves.has("summon") or moves.has("corona"):
			check(rain_n == 0, "scale %d: the summoned fleet and the corona's guards are no rain" % i)

	# --- the colossus's move hook ---
	var s0 = fresh(4)
	var simm = RunCombat.new()
	simm.setup_run(s0)
	boss_node(s0)
	simm.start_boss_fight()
	check(simm.pick_boss_skill() == str(D.BOSS_MOVES[4][0]), "a scale with an entry: its own first move (the Oort cloud's coma shield)")
	var moves_ok: bool = true
	for sc in D.BOSS_MOVES:
		moves_ok = moves_ok and int(sc) >= 0 and int(sc) < n
		for k in D.BOSS_MOVES[sc]:
			moves_ok = moves_ok and Combat.SKILL_WINDUP.has(k) and Combat.SKILL_ACTIVE.has(k) and Combat.SKILL_NAMES.has(k)
	check(moves_ok, "every move a scale lists is known to the skill tables (name, wind-up, active)")

	# --- every picked planetary gun fires and hurts ---
	for i in range(1, n):
		for k in D.body_slots(i):
			var s = fresh(i, 100 + i * 10 + int(k))
			s.apply_card({"type": "body", "stage": i, "slot": int(k)})
			s.modules = []
			var sim = RunCombat.new()
			sim.setup_run(s)
			var counts: Dictionary = {"fired": 0, "hit": 0.0}
			sim.body_fired.connect(func(bs, kk, _a, _b, _c):
				if int(bs) == i and int(kk) == int(k):
					counts.fired = int(counts.fired) + 1)
			sim.run_hit.connect(func(_at, amount, _m, w, _killed):
				if int(w) == i:
					counts.hit = float(counts.hit) + float(amount))
			s.choose(int(s.choices()[0]))
			sim.start_fight(s.current())
			for f in 60 * 16:
				sim.advance(1.0 / 60.0, false)
			check(int(counts.fired) > 0 and (float(counts.hit) > 0.0 or float(sim.fight_damage.get(i, 0.0)) > 0.0), "%d:%d %s fires (%d beats) and hurts (%.0f)" % [i, int(k), str(D.BODY_NAMES.get("%d:%d" % [i, int(k)], "?")), int(counts.fired), float(counts.hit)])

	# --- a kept run, at each scale ---
	for i in n:
		var s = fresh(i, 300 + i)
		s.money = 11 + i
		s.modules = ["warhead", "focus"]
		for card in s.leap_bodies().slice(0, 1):
			s.apply_card(card)
		s.roll_shop()
		check(RunSave.store(s, "shop"), "scale %d: the supply stop is kept" % i)
		var got: Dictionary = RunSave.load_saved()
		check(bool(got.get("ok", false)) and int(got.run.round_index) == i and got.place == "shop" and got.run.modules == s.modules and got.run.money == s.money and got.run.bodies == s.bodies and got.run.shop == s.shop, "scale %d: read back the same (shelves, chips, bodies, money)" % i)
	# the last scale won: the run is over, nothing kept
	var done = fresh(9, 5)
	done.step = D.PATH_LAYERS.size()
	done.choose(int(done.choices()[0]))
	done.fight_won(true, false, 0)
	check(done.over and done.won and int(done.round_index) == D.ROUNDS, "the tenth colossus down: the expedition is won")
	check(not RunSave.store(done, "shop"), "a finished run is not kept")
	print("RUN468 failures=", failures)
	quit(1 if failures > 0 else 0)
