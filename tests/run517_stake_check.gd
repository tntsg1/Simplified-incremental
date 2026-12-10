extends SceneTree
# TODO 517: the stake (押注). The table; the chart's choice (F / Shift+F, kept but 全押, 全押 once a scale); the
# threats under each stake; what a won stake pays (x2 / x2 + a rare pack, two a scale / x3 + the highest rarity's
# three); what a lost one costs with a rewind left (小注 half the points, 大注 a chip or half the points, 全押 the
# run, rewinds or not); a colossus the same; a run kept and read back (an old file's pressure read as no stake);
# the screen: the table on the chart, the stake on the fight's HUD, the 全押 rite skipped by a key, reduced motion.
# Headless, memory only.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunMain = preload("res://scripts/run/run_main.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN517 ", "ok " if ok else "FAIL ", what)

func fresh(seed_value: int = 517):
	var s = RunState.new()
	s.start(seed_value)
	return s

func sim_on(s):
	var sim = RunCombat.new()
	sim.setup_run(s)
	return sim

func to_boss(s) -> void:
	while s.step < D.PATH_LAYERS.size():
		s.choose(int(s.choices()[0]))
		s.fight_won(true, false, 0)
	s.choose(int(s.choices()[0]))

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	table()
	choosing()
	threats()
	wins()
	losses()
	kept()
	await screen()
	print("RUN517 failures=", failures)
	quit(1 if failures > 0 else 0)

func table() -> void:
	check(D.STAKE_ORDER == ["none", "small", "big", "all"], "four stakes: 不押 小注 大注 全押")
	check(is_equal_approx(float(D.STAKES.small.hp), 1.5) and is_equal_approx(float(D.STAKES.big.hp), 2.25) and is_equal_approx(float(D.STAKES.all.hp), 3.4), "health x1.5, x2.25, x3.4")
	check(is_equal_approx(float(D.STAKES.small.count), .2) and is_equal_approx(float(D.STAKES.big.count), .4) and is_equal_approx(float(D.STAKES.all.count), .6), "number +20%, +40%, +60%")
	check(is_equal_approx(float(D.STAKES.small.cash), 1.5) and is_equal_approx(float(D.STAKES.big.cash), 2.0) and is_equal_approx(float(D.STAKES.all.cash), 2.5), "the fight's points x1.5, x2, x2.5 (517 b+c)")

func choosing() -> void:
	var s = fresh(5170)
	check(s.stake_next == "none", "a new run: no stake")
	check(s.step_stake(1) and s.stake_next == "small" and s.step_stake(1) and s.stake_next == "big" and s.step_stake(1) and s.stake_next == "all", "F up: 小注, 大注, 全押")
	check(not s.step_stake(1) and s.stake_next == "all", "no further")
	s.step_stake(-1)
	check(s.stake_next == "big", "Shift+F down")
	s.choose(int(s.choices()[0]))
	s.begin_stake()
	check(s.stake == "big" and s.stake_next == "big", "大注 stays set for the fights ahead")
	s.note_stake(true)
	s.set_stake_next("all")
	s.begin_stake()
	check(s.stake == "all" and s.stake_next == "none" and s.allin_scale == s.round_index, "全押 is for one fight: then back to 不押, spent for the scale")
	check(not s.set_stake_next("all") and not s.allin_open(), "全押 a second time in the scale: refused")
	s.stake_next = "big"
	s.step_stake(1)
	check(s.stake_next == "big", "F past 大注 skips the spent 全押")
	s.round_index += 1
	check(s.allin_open() and s.set_stake_next("all"), "a new scale: 全押 again")

func threats() -> void:
	for id in ["none", "small", "big", "all"]:
		var a = fresh(5171)
		a.choose(int(a.choices()[0]))
		var b = fresh(5171)
		b.choose(int(b.choices()[0]))
		b.set_stake_next(id)
		var sa = sim_on(a)
		var sb = sim_on(b)
		sa.start_fight(a.current())
		sb.start_fight(b.current())
		var k: float = sb.hp_scale() / sa.hp_scale()
		var n: float = float(sb.wave_total) / float(sa.wave_total)
		check(is_equal_approx(k, float(D.STAKES[id].hp)) and absf(n - (1.0 + float(D.STAKES[id].count))) < .06, "%s: health x%.2f, number x%.2f" % [D.STAKES[id].name, k, n])

func won(id: String, seed_value: int, scale: int = 0, at_step: int = 0):
	var s = fresh(seed_value)
	s.round_index = scale
	s.rule_rolled_for = scale
	s.open_round()
	while s.step < at_step:
		s.choose(int(s.choices()[0]))
		s.fight_won(true, false, 0)
	s.close_pack()
	s.choose(int(s.choices()[0]))
	s.stake_next = id
	s.begin_stake()
	s.fight_won(true, false, 24)
	return s

func wins() -> void:
	var plain = won("none", 5172)
	var own: int = int(plain.last_pay.base) + int(plain.last_pay.clean) + int(plain.last_pay.bounty) + int(plain.last_pay.plus) - int(plain.last_pay.converted)
	var sm = won("small", 5172)
	check(int(sm.last_pay.stake_cash) == int(round(own * .5)) and sm.money - plain.money == int(round(own * .5)), "小注 won: the fight's points x1.5 (+%d)" % int(round(own * .5)))
	var bg = won("big", 5172)
	check(int(bg.last_pay.stake_cash) == own and bg.pack_drop == "" and bg.open_cards.is_empty(), "大注 won on a first place: x2, no pack there")
	var al = won("all", 5172)
	check(int(al.last_pay.stake_cash) == int(round(own * 1.5)) and al.open_cards.is_empty() and al.allin_scale == al.round_index, "全押 won on a first place: x2.5 points only, the scale's 全押 spent")
	var plain3 = won("none", 5172, 0, 3)
	var own3: int = int(plain3.last_pay.base) + int(plain3.last_pay.clean) + int(plain3.last_pay.bounty) + int(plain3.last_pay.plus) - int(plain3.last_pay.converted)
	var bg3 = won("big", 5172, 0, 3)
	check(int(bg3.last_pay.stake_cash) == own3 and bg3.pack_drop == "rare" and bg3.pack_free and not bg3.open_cards.is_empty(), "大注 won on a last place: x2 and a rare pack, free")
	var al3 = won("all", 5172, 0, 3)
	var top: int = 0
	for c in al3.open_cards:
		top = maxi(top, int(D.MODULES[str(c.id)].rarity))
	check(int(al3.last_pay.stake_cash) == int(round(own3 * 1.5)) and al3.open_pack == "legend" and top == 3 and al3.open_cards.size() == 3, "全押 won on a last place: x2.5 and the highest rarity's three (rarity %d)" % top)
	var shelf_legend: bool = false
	for k in 200:
		var t = fresh(9000 + k)
		t.roll_shop()
		for pk in t.packs:
			shelf_legend = shelf_legend or str(pk.id) == "legend"
	check(not shelf_legend, "200 shelves: the prize pack never on one")
	# 大注's rare pack: one a scale (in its last places), then its worth in points
	var r = fresh(5173)
	while r.step < D.STAKE_PRIZE_FROM:
		r.choose(int(r.choices()[0]))
		r.fight_won(true, false, 0)
	r.money = 0
	for k in 2:
		r.close_pack()
		r.pack_drop = ""
		r.choose(int(r.choices()[0]))
		r.stake_next = "big"
		r.begin_stake()
		var m0: int = r.money
		r.fight_won(true, false, 0)
		if k == 0:
			check(r.pack_drop == "rare", "大注's first win in the scale's last places: a rare pack")
		else:
			check(bool(r.last_pay.get("rare_full", false)) and r.money - m0 >= D.RARE_CASH, "the second: no pack, %d points instead" % D.RARE_CASH)

func lost(id: String, seed_value: int, rewinds: int = 3, boss: bool = false):
	var s = fresh(seed_value)
	if boss:
		to_boss(s)
	else:
		s.choose(int(s.choices()[0]))
	s.rewinds = rewinds
	s.money = 41
	s.modules = ["warhead", "lone", "focus"]
	s.stake_next = id
	var sim = sim_on(s)
	var got: Dictionary = {"over": [], "lost": [], "back": []}
	sim.fight_over.connect(func(w, c): got.over.append(w))
	sim.staked_lost.connect(func(k, c): got.lost.append([k, c]))
	sim.retreated.connect(func(b, l): got.back.append(l))
	if boss:
		sim.start_boss_fight()
	else:
		sim.start_fight(s.current())
	sim.health = 0.0
	sim.fail_stage()
	return [s, got]

func losses() -> void:
	var n: Array = lost("none", 5174)
	check(n[1].back == [2] and n[1].lost.is_empty() and n[0].money == 41, "不押 lost: a rewind, nothing else (as before)")
	var sm: Array = lost("small", 5175)
	check(sm[1].back == [2] and sm[0].money == 21 and str(sm[1].lost[0][0]) == "small" and int(sm[1].lost[0][1].cash) == 20, "小注 lost: a rewind and half the points (41 -> 21)")
	var bg: Array = lost("big", 5176)
	check(bg[1].back == [2] and bg[0].modules.size() == 2 and str(bg[1].lost[0][1].chip) in ["warhead", "lone", "focus"] and bg[0].money == 41, "大注 lost: a rewind and a chip at random (%s)" % str(bg[1].lost[0][1].chip))
	var s0 = fresh(5177)
	s0.choose(int(s0.choices()[0]))
	s0.modules = []
	s0.money = 30
	s0.stake = "big"
	var c0: Dictionary = s0.stake_loss()
	check(int(c0.cash) == 15 and s0.money == 15, "大注 lost with no chip: half the points")
	var al: Array = lost("all", 5178, 3)
	check(al[1].over == [false] and al[1].back.is_empty() and al[0].rewinds == 3 and bool(al[0].stats.get("allin_lost", false)), "全押 lost: the run is over, three rewinds or not")
	var z: Array = lost("small", 5179, 0)
	check(z[1].over == [false] and z[1].back.is_empty(), "no rewind left: any stake lost ends the run")
	var b: Array = lost("big", 5180, 2, true)
	check(b[1].back == [1] and b[0].chosen == -1 and b[0].modules.size() == 2 and str(b[0].path[int(b[0].choices()[0])].kind) == "boss", "a colossus lost on 大注: back to the stop, a chip lost, the colossus next")
	check(str(b[0].last_pay.get("stake", "")) == "big" and not (b[0].last_pay.get("stake_loss", {}) as Dictionary).is_empty(), "the stop's record says what the stake cost")

func kept() -> void:
	var s = fresh(5181)
	s.stake_next = "big"
	s.allin_scale = 0
	s.rare_scale = {"0": 2}
	var t = RunState.new()
	t.from_save(s.to_save())
	check(t.stake_next == "big" and t.allin_scale == 0 and int(t.rare_scale.get("0", 0)) == 2, "kept: the stake set, 全押 spent, the rare packs given")
	var old: Dictionary = s.to_save()
	old.erase("stake_next")
	old.erase("allin_scale")
	old.erase("rare_scale")
	old["pressure_next"] = 3
	old["pressure"] = 2
	var u = RunState.new()
	u.from_save(old)
	check(u.stake_next == "none" and u.stake == "none" and u.allin_open(), "an old file's pressure: read as no stake")

func screen() -> void:
	RunSave.clear()
	var g = RunMain.new()
	g.test_mode = true
	g.ui_motion = true
	g.seed_value = 5182
	root.add_child(g)
	await process_frame
	check(g.phase == "map" and is_instance_valid(g.stakes), "the chart: the stake table")
	var ev := InputEventKey.new()
	ev.keycode = KEY_F
	ev.pressed = true
	g._unhandled_input(ev)
	check(g.run.stake_next == "small", "F on the chart: 小注")
	g.run.stake_next = "big"
	g._unhandled_input(ev)
	g.stakes._process(1.0 / 60.0)
	check(g.run.stake_next == "all" and g.stakes.rite_t >= 0.0 and g.stakes.rite_t < g.stakes.RITE, "F to 全押: the rite begins")
	var ek := InputEventKey.new()
	ek.keycode = KEY_A
	ek.pressed = true
	g._unhandled_input(ek)
	check(is_equal_approx(g.stakes.rite_t, g.stakes.RITE) and g.run.stake_next == "all", "a key: the rite at its end, 全押 still set")
	var shift := InputEventKey.new()
	shift.keycode = KEY_F
	shift.shift_pressed = true
	shift.pressed = true
	g._unhandled_input(shift)
	check(g.run.stake_next == "big", "Shift+F: back to 大注")
	(g.stakes.find_child("stake_small", true, false) as Button).pressed.emit()
	check(g.run.stake_next == "small", "a click on 小注")
	g.run.choose(int(g.run.choices()[0]))
	g.play_node()
	await process_frame
	check(g.phase == "fight" and is_instance_valid(g.stake_label) and g.stake_label.text.contains("小注"), "the fight: its stake on the HUD (%s)" % (g.stake_label.text if is_instance_valid(g.stake_label) else ""))
	var ef := InputEventKey.new()
	ef.keycode = KEY_F
	ef.pressed = true
	g._unhandled_input(ef)
	check(g.run.stake == "small" and g.run.stake_next == "small", "F in the fight: nothing (no more raising mid-fight)")
	g.queue_free()
	await process_frame
	# reduced motion: the rite stands at its end at once
	RunSave.clear()
	var q = RunMain.new()
	q.test_mode = true
	q.ui_motion = false
	q.seed_value = 5183
	root.add_child(q)
	await process_frame
	q.choose_stake("all")
	q.stakes._process(1.0 / 60.0)
	check(q.stakes.rite_t >= q.stakes.RITE, "reduced motion: 全押 without the rite")
	q.queue_free()
	await process_frame
