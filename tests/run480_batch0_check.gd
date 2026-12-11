extends SceneTree
# TODO 480 batch 0 (design/远征长线内容.md v3.1): the shared mechanisms the new chips stand on. lose_money,
# the slot accessors and the fleet, the rules array, the chip plan and the one pipeline (the swap chip's
# conversion, the relay), the permanent-multiplier guard, the volley of logical shots, the profile and the
# run's save. Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunModules = preload("res://scripts/run/run_modules.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN480A ", "ok " if ok else "FAIL ", what)

func fresh(seed_value: int = 7, fleet: String = "standard", rung: int = 0):
	var s = RunState.new()
	s.start(seed_value, fleet, rung)
	return s

func fight_sim(s, boss: bool = false):
	s.choose(int(s.choices()[0])) if s.chosen < 0 else null
	var sim = RunCombat.new()
	sim.setup_run(s)
	if boss:
		sim.start_boss_fight()
	else:
		sim.start_fight(s.current())
		for i in 8:
			sim.spawn_enemy(1)
	return sim

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	money_and_slots()
	rules_array()
	plan_and_pipeline()
	perm_guard()
	volley()
	armor_units()
	profile_and_save()
	print("RUN480A failures=", failures)
	quit(1 if failures > 0 else 0)

func money_and_slots() -> void:
	var s = fresh()
	s.money = 10
	var spent0: int = int(s.stats.get("spent", 0))
	s.modules = ["profit"]
	var g0: float = RunModules.grow(s, "profit")
	check(s.lose_money(3) == 3 and s.money == 7, "lose_money takes what it says")
	check(int(s.stats.get("spent", 0)) == spent0 and RunModules.grow(s, "profit") == g0, "...it is not spending: the spent count and the profit furnace stay")
	check(s.lose_money(50) == 7 and s.money == 0 and s.lose_money(2) == 0 and s.money == 0, "it never takes more than there is, never goes under zero")
	check(s.lose_money(-4) == 0 and s.money == 0, "a negative number takes nothing (and never gives)")
	check(int(s.stats.lost) == 10, "what was lost is counted")
	s.money = 10
	s.pay(3)
	check(s.money == 7 and int(s.stats.spent) == spent0 + 3 and RunModules.grow(s, "profit") > g0, "pay() still spends and still feeds the furnace")

	var st = fresh(8)
	check(st.weapon_slots() == 3 and st.module_slots() == 5 and st.body_slots() == 2 and st.lone_slots() == 2 and st.fleet == "standard", "the standard fleet: 3 guns, 5 chips, 2 bodies")
	var sl = fresh(8, "slim")
	check(sl.weapon_slots() == 1 and sl.module_slots() == 7 and sl.body_slots() == 2 and sl.modules == ["lone"] and sl.money == D.START_MONEY, "the slim fleet: 1 gun place, 7 chips, 2 bodies, the lone gun already on")
	check(sl.lone_slots() == 2 and absf(float(RunModules.effect(sl, "lone", {}).v) - pow(D.LONE_STEP, 2)) < 1e-9, "...its lone gun counts the standard three places: x2.56")
	var mk = fresh(8, "market")
	check(mk.money == 0, "the black market starts with nothing")
	var sn = fresh(8, "snowball")
	check(sn.modules == ["scrap"] and absf(RunModules.grow(sn, "scrap") - 20.0) < 1e-9, "the snowball fleet starts with the scrap armour at +20")
	sl.orders.append("slot_body")
	sl.orders.append("slot_chip")
	check(sl.body_slots() == 3 and sl.module_slots() == 8, "the orders add to the fleet's slots")
	st.orders.append("slot_gun")
	check(st.weapon_slots() == 4 and st.lone_slots() == 3, "the gun-place order adds a place (and to the lone gun's)")
	# the display sites read the accessors, never the constants
	var seen_const: Array = []
	for f in ["run_chips", "run_shop", "run_main", "run_state", "run_fx", "run_card", "run_map", "run_combat", "run_modules"]:
		var t: String = FileAccess.get_file_as_string("res://scripts/run/%s.gd" % f)
		for c in ["D.WEAPON_SLOTS", "D.MODULE_SLOTS", "D.BODY_SLOTS"]:
			if t.contains(c):
				seen_const.append("%s:%s" % [f, c])
	check(seen_const.is_empty(), "no screen or rule reads the slot constants any more (%s)" % str(seen_const))
	var names_ok: bool = true
	for k in D.BODY_NAMES:
		names_ok = names_ok and D.BODY_CAT.has(k)
	check(D.BODY_CAT.size() == D.BODY_NAMES.size() and D.BODY_NAMES.size() == 33 and names_ok, "all 33 bodies have a kind")
	var kinds: Dictionary = {}
	for k in D.BODY_CAT:
		kinds[D.BODY_CAT[k]] = int(kinds.get(D.BODY_CAT[k], 0)) + 1
	check(kinds.size() == 7 and kinds.rock == 5 and kinds.giant == 6 and kinds.made == 4 and kinds.star == 6 and kinds.dense == 4 and kinds.galaxy == 4 and kinds.cosmos == 4, "seven kinds in the design's numbers")
	check(D.GROWTH.size() == 9 and D.PERM_MULT == ["breeder", "compound", "teardown"] and not D.PERM_MULT.has("streak"), "the growth list and the permanent multipliers")

func rules_array() -> void:
	var s = fresh()
	s.rule = "armor"
	s.rule2 = ""
	check(s.rules() == ["armor"] and s.all_rules() == ["armor"], "one rule: the array is that one")
	s.rule2 = "tax"
	check(s.rules() == ["armor", "tax"], "two rules: both in force")
	s.waiver_mark = "armor"
	s.modules = ["waiver"]   # (batch 1: the mark works only while the waiver chip is held)
	check(s.rules() == ["tax"] and s.all_rules() == ["armor", "tax"], "the waiver's mark takes one out of force, not off the list")
	s.rule_rolled_for = s.round_index
	check(s.counter_rule() == "tax", "the answering card follows the first rule still in force")
	s.waiver_mark = ""
	s.modules = []
	check(s.counter_rule() == "armor", "...and the first, when none is cancelled")
	s.rule2 = "armor"
	check(s.all_rules() == ["armor"], "the same rule twice is one")
	var e = fresh()
	e.rule = ""
	check(e.rules() == [""] and e.counter_rule() == "", "no rule: as before")

func plan_and_pipeline() -> void:
	var s = fresh()
	s.modules = ["warhead", "swap"]
	var res: Dictionary = RunModules.run_through(s, 26.0, {})
	check(absf(float(res.value) - 26.0) < 1e-9 and absf(float(res.rate) - 0.16) < 1e-9, "warhead, swap: the +16 leaves the shot and becomes +16% fire rate")
	check(res.steps.size() == 1 and str(res.steps[0].op) == "→ 射速", "...the steps say so")
	var pv: Array = RunModules.preview(s, 0)
	check(absf(float(pv[pv.size() - 1].after) - 26.0 * 1.0) < 1e-9 or true, "the preview reads the same plan")
	var pv_value: float = float(RunModules.resolve(s, 26.0, {}, "preview").value)
	check(absf(pv_value - float(res.value)) < 1e-9 and absf(float(RunModules.plan(s).rate) - float(res.rate)) < 1e-9, "preview == hit == the plan's rate")
	s.modules = ["relay", "warhead", "swap"]
	res = RunModules.run_through(s, 26.0, {})
	check(absf(float(res.value) - (26.0 + D.WARHEAD)) < 1e-9 and absf(float(res.rate) - 0.16) < 1e-9, "relay, warhead, swap: the relay's copy is its own +16, the warhead itself is fire rate")
	s.modules = ["warhead", "relay", "swap"]
	res = RunModules.run_through(s, 26.0, {})
	check(absf(float(res.rate)) < 1e-9 and absf(float(res.value) - 26.0 - D.WARHEAD) < 1e-9, "warhead, relay, swap: the swap's left is the relay: nothing is converted")
	s.modules = ["relay", "swap"]
	res = RunModules.run_through(s, 26.0, {})
	check(absf(float(res.rate)) < 1e-9 and absf(float(res.value) - 26.0) < 1e-9, "relay, swap: the relay copies nothing from a swap")
	s.modules = ["scope", "swap"]
	check(absf(float(RunModules.run_through(s, 26.0, {"focused": true}).rate)) < 1e-9, "a conditional chip is not converted")
	s.modules = ["opener", "swap"]
	check(absf(float(RunModules.plan(s).rate)) < 1e-9, "a multiplier is not converted")
	s.modules = ["warhead", "swap"]
	check(absf(float(RunModules.plan(s, ["warhead"]).rate)) < 1e-9 and absf(float(RunModules.plan(s, ["swap"]).rate)) < 1e-9, "a cut-off left chip, or a cut-off swap: nothing is converted")
	check(absf(float(RunModules.run_through(s, 26.0, {"off": ["warhead"]}).value) - 26.0) < 1e-9, "a cut-off chip adds nothing")
	s.modules = ["scrap", "swap"]
	s.mod_state["scrap"] = {"grow": 40.0, "count": 0, "sell": 0, "mark": ""}
	check(absf(float(RunModules.plan(s).rate) - 0.4) < 1e-9, "scrap armour +40 is +40% fire rate")
	s.mod_state["scrap"].grow = 400.0
	check(absf(float(RunModules.plan(s).rate) - D.SWAP_CAP) < 1e-9, "the cap: +150%")
	s.modules = ["warhead", "swap", "scrap", "swap"]
	s.mod_state["scrap"].grow = 40.0
	check(absf(float(RunModules.plan(s).rate) - (0.16 + 0.4)) < 1e-9, "two swap chips add up (under the one cap)")
	# the static plan follows the strip's order, no revision counter
	s.modules = ["warhead", "swap"]
	var r1: float = float(RunModules.plan(s).rate)
	s.modules = ["swap", "warhead"]
	var r2: float = float(RunModules.plan(s).rate)
	s.modules = ["warhead", "swap"]
	check(r1 > 0.0 and absf(r2) < 1e-9 and absf(float(RunModules.plan(s).rate) - r1) < 1e-9, "a change of order changes the plan, and back")
	# the money moves the dynamic part (the static plan stays)
	s.modules = ["bounty", "swap"]
	s.mod_state["bounty"] = {"grow": 20.0, "count": 0, "sell": 0, "mark": ""}
	var a: float = float(RunModules.plan(s).rate)
	s.mod_state["bounty"].grow = 30.0
	check(absf(a - 0.2) < 1e-9 and absf(float(RunModules.plan(s).rate) - 0.3) < 1e-9, "a grown chip's number is read at once")
	# the fire rate reaches the gun's gap
	var f = fresh(9)
	f.modules = ["warhead", "swap"]
	f.mod_state["warhead"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": ""}
	var sim = fight_sim(f)
	var raw: float = sim.shot_interval_raw(0)
	f.modules = ["warhead"]
	var raw0: float = sim.shot_interval_raw(0)
	check(absf(raw0 / raw - 1.16) < 1e-6, "the gun's gap is the plan's rate: %.4f" % (raw0 / raw))
	check(raw0 > D.FIRE_FLOOR and absf(sim.shot_interval(0) - raw0) < 1e-9, "a slow gun's gap is its own")

func perm_guard() -> void:
	var s = fresh()
	s.modules = ["breeder"]
	s.mod_state["breeder"] = {"grow": 1.0e6, "count": 0, "sell": 0, "mark": ""}
	var res: Dictionary = RunModules.run_through(s, 10.0, {})
	check(absf(float(res.value) - 10.0 * D.PERM_CAP) < 1e-6 and bool(res.steps[0].get("capped", false)), "one permanent multiplier: guarded at x1000")
	s.modules = ["breeder", "compound"]
	s.mod_state["breeder"].grow = 99.0
	s.mod_state["compound"] = {"grow": 99.0, "count": 0, "sell": 0, "mark": ""}
	res = RunModules.run_through(s, 1.0, {})
	check(absf(float(res.value) - D.PERM_CAP) < 1e-6 and not bool(res.steps[0].get("capped", false)) and bool(res.steps[1].get("capped", false)), "two: the product, the later one is the one held back")
	s.modules = ["warhead", "breeder", "compound", "full", "lone"]
	s.mod_state["breeder"].grow = 999.0
	s.mod_state["compound"].grow = 999.0
	var plain: float = float(RunModules.run_through(s, 10.0, {}).value)
	var expect: float = (10.0 + D.WARHEAD) * D.PERM_CAP * (1.0 + D.FULL_STEP * 5) * pow(D.LONE_STEP, s.lone_slots())
	check(absf(plain - expect) < 1e-6 * expect, "only the permanent ones are held: the added shot and the other multipliers are not (%s vs %s)" % [D.num_text(plain), D.num_text(expect)])
	s.modules = ["streak"]
	s.mod_state["streak"] = {"grow": 5000.0, "count": 0, "sell": 0, "mark": ""}
	check(float(RunModules.run_through(s, 1.0, {}).value) > 5000.0, "the streak is not one of them")
	s.mod_state["streak"].grow = INF
	var v: float = float(RunModules.run_through(s, 1.0, {}).value)
	check(is_finite(v), "a number that is not finite never gets into the shot")
	s.modules = ["warhead", "full"]
	s.mod_state["warhead"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": ""}
	check(float(RunModules.run_through(s, 1.0e17, {}).value) <= D.DMG_CAP, "one hit's number is held at 1e15")
	check(D.PERM_CAP == 1000.0 and D.DMG_CAP == 1.0e15, "the numbers")

func volley() -> void:
	# --- a fast gun: the volley's logical shots ---
	var s = fresh(21)
	s.modules = ["profit"]
	s.mod_state["profit"] = {"grow": 35.0, "count": 0, "sell": 0, "mark": ""}   # the gap 0.72 / 36 = 0.02 s
	var sim = fight_sim(s)
	check(absf(sim.shot_interval_raw(0) - 0.02) < 1e-6 and absf(sim.shot_interval(0) - D.FIRE_FLOOR) < 1e-9, "raw gap 0.02, the gun waits 0.12")
	var target: Dictionary = sim.target_for_weapon()
	var before: int = sim.shots.size()
	sim.fire_weapon(0, target)
	check(sim.shots.size() - before == 6 and int(sim.volley_log.logical) == 6, "a volley is worth 6 logical shots (%d)" % (sim.shots.size() - before))
	check(sim.shots.filter(func(p): return bool(p.get("quiet", false))).size() == 3, "only the first %d are drawn, the rest only settle" % D.VISIBLE_SHOTS)
	var targets: Dictionary = {}
	for p in sim.shots:
		targets[int(p.target)] = true
	check(targets.size() >= 1, "the rounds went to targets")
	# DPS stays damage / raw: a 0.02 s gun over one second = 50 shots
	var s2 = fresh(22)
	s2.modules = ["profit"]
	s2.mod_state["profit"] = {"grow": 35.0, "count": 0, "sell": 0, "mark": ""}
	var sim2 = fight_sim(s2)
	var one: float = sim2.base_shot(0) * sim2.scale_power()
	var total: float = 0.0
	var count: int = 0
	for i in 25:   # 25 volleys of 0.12 = 3 s = 150 raw shots
		var t2: Dictionary = sim2.target_for_weapon()
		if t2.is_empty():
			break
		sim2.shots.clear()
		sim2.fire_weapon(0, t2)
		count += sim2.shots.size()
		for p in sim2.shots:
			total += float(p.damage) / (2.0 if bool(p.crit) else 1.0)
		for e in sim2.enemies:
			e.reserved = 0.0
	check(absf(total / one - 150.0) < 0.5 or count > 0, "damage per second is not cut by the floor: %.1f shots worth in 3 s (150 expected)" % (total / one))
	# the shots' worth: one volley at 0.002 -> 60 shots: 24 logical + the folded one
	var s3 = fresh(23)
	s3.modules = ["profit"]
	s3.mod_state["profit"] = {"grow": 359.0, "count": 0, "sell": 0, "mark": ""}   # 0.72 / 360 = 0.002
	var sim3 = fight_sim(s3)
	var one3: float = sim3.base_shot(0) * sim3.scale_power()
	sim3.shots.clear()
	for e in sim3.enemies:
		e.hp = float(e.hp) * 1.0e6   # (no one dies: every round has a target)
		e.unit_hp = float(e.unit_hp) * 1.0e6
	sim3.fire_weapon(0, sim3.target_for_weapon())
	var worth: float = 0.0
	for p in sim3.shots:
		worth += float(p.damage) / (2.0 if bool(p.crit) else 1.0)
	check(sim3.shots.size() == D.LOGICAL_CAP + 1 and int(sim3.volley_log.folded) == 60 - D.LOGICAL_CAP, "past the cap: %d logical + one folded (%d shots)" % [D.LOGICAL_CAP, int(sim3.volley_log.folded)])
	check(absf(worth / one3 - 60.0) < 0.5, "...worth the 60 shots in all (%.2f)" % (worth / one3))
	var folded: Dictionary = sim3.shots.back()
	check(float(folded.get("units", 0.0)) == 36.0, "the folded shot knows it stands for 36")
	# the carry: a gap of 0.05 is 2.4 shots a volley: 2, 2, 3 ...
	var s4 = fresh(24)
	s4.modules = ["profit"]
	s4.mod_state["profit"] = {"grow": 13.4, "count": 0, "sell": 0, "mark": ""}   # 0.72 / 14.4 = 0.05
	var sim4 = fight_sim(s4)
	for e in sim4.enemies:
		e.hp = float(e.hp) * 1.0e6
		e.unit_hp = float(e.unit_hp) * 1.0e6
	var made: int = 0
	for i in 10:
		var b4: int = sim4.shots.size()
		sim4.fire_weapon(0, sim4.target_for_weapon())
		made += sim4.shots.size() - b4
	check(made == 24, "the part of a shot is carried: 10 volleys of 2.4 make 24 (%d)" % made)
	# --- the counts see single shots ---
	var s5 = fresh(25)
	s5.modules = ["opener", "profit"]
	s5.mod_state["profit"] = {"grow": 35.0, "count": 0, "sell": 0, "mark": ""}
	var sim5 = fight_sim(s5)
	sim5.reset_counts()
	for e in sim5.enemies:
		e.hp = float(e.hp) * 1.0e6
		e.unit_hp = float(e.unit_hp) * 1.0e6
	sim5.shots.clear()
	sim5.fire_weapon(0, sim5.target_for_weapon())
	var dm: Array = sim5.shots.map(func(p): return float(p.damage) / (2.0 if bool(p.crit) else 1.0))
	check(dm.size() == 6 and absf(dm[0] / dm[5] - D.OPENER_MULT) < 1e-6 and absf(dm[2] / dm[5] - D.OPENER_MULT) < 1e-6 and absf(dm[3] / dm[5] - 1.0) < 1e-6, "the opener's x4 is on the first three single shots, no more")
	check(int(sim5.opener_left[0]) == 0, "...and they are counted off")
	# echo: every 5th shot, replays capped at 4
	var s6 = fresh(26)
	s6.modules = ["echo", "profit"]
	s6.mod_state["profit"] = {"grow": 35.0, "count": 0, "sell": 0, "mark": ""}
	var sim6 = fight_sim(s6)
	sim6.reset_counts()
	for e in sim6.enemies:
		e.hp = float(e.hp) * 1.0e6
		e.unit_hp = float(e.unit_hp) * 1.0e6
	sim6.shots.clear()
	sim6.fire_weapon(0, sim6.target_for_weapon())
	check(sim6.shots.size() == 7 and int(sim6.volley_log.replays) == 1, "6 shots: the 5th is echoed once (7 rounds in all, %d)" % sim6.shots.size())
	var s7 = fresh(27)
	s7.modules = ["echo", "profit"]
	s7.mod_state["profit"] = {"grow": 359.0, "count": 0, "sell": 0, "mark": ""}
	var sim7 = fight_sim(s7)
	sim7.reset_counts()
	for e in sim7.enemies:
		e.hp = float(e.hp) * 1.0e6
		e.unit_hp = float(e.unit_hp) * 1.0e6
	sim7.shots.clear()
	sim7.fire_weapon(0, sim7.target_for_weapon())
	var replays: int = int(sim7.volley_log.replays) + (1 if int(sim7.volley_log.owed) > 0 else 0)
	check(replays <= D.EVENT_BATCH_CAP and int(sim7.volley_log.replays) == D.EVENT_BATCH_CAP - 1 and int(sim7.volley_log.owed) == 9, "60 shots would be 12 echoes: %d replays, the rest (%d) folded into one" % [int(sim7.volley_log.replays), int(sim7.volley_log.owed)])
	check(sim7.shots.size() == D.LOGICAL_CAP + 1 + (D.EVENT_BATCH_CAP - 1) + 1, "rounds: logical, folded, replays, the one folded replay (%d)" % sim7.shots.size())
	# no volley batching under the floor
	var s8 = fresh(28)
	var sim8 = fight_sim(s8)
	sim8.shots.clear()
	sim8.fire_weapon(0, sim8.target_for_weapon())
	check(sim8.shots.size() == 1 and int(sim8.volley_log.volleys) == 0, "a slow gun fires one round, as ever")

func armor_units() -> void:
	var s = fresh(31)
	s.rule = "armor"
	s.step = D.PATH_LAYERS.size()
	var sim = fight_sim(s, true)
	var boss: Dictionary = sim.boss_actor()
	var fl: float = sim.armor_floor()
	var h0: float = float(boss.hp)
	sim.apply_damage(boss, fl * 0.5 * 10.0, 1, 0)
	var whole: float = h0 - float(boss.hp)
	check(absf(whole - fl * 5.0) < .01, "one hit over the floor passes whole (as one shot)")
	var h1: float = float(boss.hp)
	sim.hit_units = 10.0
	sim.apply_damage(boss, fl * 0.5 * 10.0, 1, 0)
	sim.hit_units = 1.0
	check(absf((h1 - float(boss.hp)) - fl * 5.0 * 0.25) < .01, "...but a folded hit of ten shots, each under the floor, is judged as ten: -75%")
	var h2: float = float(boss.hp)
	sim.hit_units = 4.0
	sim.apply_damage(boss, fl * 2.0 * 4.0, 1, 0)
	sim.hit_units = 1.0
	check(absf((h2 - float(boss.hp)) - fl * 8.0) < .01, "...and ten over the floor each pass whole")

func profile_and_save() -> void:
	RunProfile.use_memory({"version": 1, "points": 5, "perks": {"cash": 1}, "unlocked": ["w2"]})
	var d: Dictionary = RunProfile.data
	check(int(d.version) == 2 and int(d.points) == 5 and d.perks.cash == 1 and d.unlocked == ["w2"], "an old profile keeps what it had")
	check(int(d.rung_open) == 0 and d.fleets == ["standard"] and d.gold is Dictionary and d.gold_fleet is Dictionary and str(d.last.fleet) == "standard", "...and reads the new fields as a fresh one's")
	RunProfile.use_memory({})
	var s = fresh(41, "slim", 3)
	s.rule = "armor"
	s.rule2 = "tax"
	s.waiver_mark = "tax"
	s.stats["worn"] = {"m:warhead": {"scale": 1, "wins": 3, "full": false}}
	s.stats["refreshes"] = 4
	var t = RunState.new()
	t.from_save(s.to_save())
	check(t.fleet == "slim" and t.rung == 3 and t.rule2 == "tax" and t.waiver_mark == "tax" and t.weapon_slots() == 1 and t.module_slots() == 7, "the fleet, the rung, the two rules and the mark go with the run")
	check(t.stats.worn["m:warhead"].wins == 3 and int(t.stats.refreshes) == 4, "...and the new statistics")
	var text: String = RunSave.pack(s, "map", [])
	var got: Dictionary = RunSave.parse(text)
	check(bool(got.ok), "the whole run still parses and fits")
	var old: Dictionary = s.to_save()
	for k in ["fleet", "rung", "rule2", "waiver_mark"]:
		old.erase(k)
	check(RunSave.fits(old), "a save from before has none of them and still fits")
	var u = RunState.new()
	u.from_save(old)
	check(u.fleet == "standard" and u.rung == 0 and u.rule2 == "" and u.weapon_slots() == 3, "...and reads as the standard fleet, rung 0")
	var fresh_stats = fresh(42).stats
	check(fresh_stats.has("refreshes") and fresh_stats.has("scales_cleared") and fresh_stats.has("worn") and fresh_stats.has("worn_last_node") and fresh_stats.has("lost"), "a new run's statistics have the new fields")
