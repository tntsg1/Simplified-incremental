extends SceneTree
# TODO 518: the stake's shows when its fight is over (run_stake_show.gd), on the main screen. A won stake: the show
# first (the pot and what it pays counted home on the counter), then the receipt / cash-out without its 押注 line; a
# key skips it. 大注 lost: the show (its chip's place on the strip goes dark), then the way back to the stop waits for
# it. 全押 lost: the show, then the run's end page. Reduced motion: a short still. Headless, memory only.
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunMain = preload("res://scripts/run/run_main.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN518 ", "ok " if ok else "FAIL ", what)

func into_fight(g, stake: String) -> void:
	var r = g.run
	r.money = 46
	r.modules = ["warhead", "lone", "focus", "full"]
	r.rewinds = D.REWINDS
	r.allin_scale = -1
	g.sim.sync_loadout()
	r.set_stake_next(stake)
	if r.chosen < 0:
		r.choose(int(r.choices()[0]))
	g.play_node()
	await process_frame

func play_out(g, limit: int = 120) -> void:
	# The show's clock driven by hand (0.1 s a step) until it hands on.
	var n: int = 0
	while is_instance_valid(g.stake_show) and not g.stake_show.finished and n < limit:
		g.stake_show._process(.1)
		n += 1
	await process_frame

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({"points": 0})
	RunSave.clear()
	var g = RunMain.new()
	g.test_mode = true
	g.ui_motion = true
	g.seed_value = 5181
	root.add_child(g)
	await process_frame
	var r = g.run
	for k in 3:
		r.choose(int(r.choices()[0]))
		r.fight_won(true, false, 0)
	g.test_mode = false   # (the shows are for the real screen; audio stays off)
	# 1. 小注 won: the show, then on; the cash-out leaves its 押注 line out
	await into_fight(g, "small")
	var cash0: int = int(r.money)
	g.sim.fight_kills = 30
	g.sim.end_fight(true)
	check(g.phase == "fight" and is_instance_valid(g.stake_show) and g.stake_show.mode == "win", "小注 won: the show plays on the fight's screen")
	check(bool(r.last_pay.get("stake_shown", false)), "its 押注 line marked as paid by the show")
	check(int(g.cash_shown) == cash0, "the counter starts where it stood (%d / %d)" % [int(g.cash_shown), cash0])
	var pot: int = int(g.stake_show.info.pot)
	var bonus: int = int(g.stake_show.info.bonus)
	check(pot == 23 and bonus > 0, "the pot and what it pays (pot %d, bonus %d)" % [pot, bonus])
	await play_out(g)
	check(g.phase in ["receipt", "cashout"], "then the receipt / cash-out (%s)" % g.phase)
	g.set_phase("cashout")
	await process_frame
	var labels: Array = g.cashout.lines.map(func(l): return str(l.label))
	check(not labels.any(func(s): return s.begins_with("押注赢了")), "the cash-out without the 押注 line (%s)" % ", ".join(labels))
	check(int(g.cashout.start_cash) == cash0 + pot + bonus, "the cash-out counts on from where the show left the counter (%d / %d)" % [int(g.cashout.start_cash), cash0 + pot + bonus])
	# 2. a key skips the show
	await into_fight(g, "big")
	g.sim.fight_kills = 30
	g.sim.end_fight(true)
	var show = g.stake_show
	check(is_instance_valid(show) and show.mode == "win" and show.tokens.size() == 1, "大注 won: its chip-card on the table")
	var ek := InputEventKey.new()
	ek.keycode = KEY_A
	ek.pressed = true
	show._input(ek)
	show._process(.4)
	await process_frame
	check(not is_instance_valid(show) or show.finished, "a key: straight to the end and on")
	check(g.phase in ["receipt", "cashout"], "then the receipt / cash-out (%s)" % g.phase)
	# 3. 大注 lost: its chip's place goes dark; the way back waits for the show
	g.set_phase("map")
	await into_fight(g, "big")
	var chip: String = str(r.stake_chip)
	g.sim.fail_stage()
	check(is_instance_valid(g.stake_show) and g.stake_show.mode == "loss" and str(g.stake_show.info.chip) == chip, "大注 lost: the show, the chip it takes (%s)" % chip)
	g.stake_show.set_process(false)   # (held where it is: the test drives its clock)
	for i in 16:
		g.stake_show._process(.1)
	var card = g.chips.cards.get(chip) if is_instance_valid(g.chips) else null
	check(card != null and g.stake_show.faded.has(chip), "its place on the strip going dark")
	await create_timer(2.0).timeout
	check(g.phase == "fight", "the way back waits for the show")
	await play_out(g)
	await process_frame
	check(g.phase == "shop", "then back to the stop (%s)" % g.phase)
	# 4. reduced motion: a short still
	g.ui_motion = false
	await into_fight(g, "small")
	g.sim.fail_stage()
	check(is_instance_valid(g.stake_show) and is_equal_approx(g.stake_show.end_t, 1.3), "reduced motion: a still of how it ends")
	await play_out(g)
	await create_timer(.2).timeout
	await process_frame
	check(g.phase == "shop", "then back to the stop (%s)" % g.phase)
	g.ui_motion = true
	# 5. 全押 lost: the show, then the run's end page
	await into_fight(g, "all")
	g.sim.fail_stage()
	check(is_instance_valid(g.stake_show) and g.stake_show.mode == "allin" and g.stake_show.tokens.size() == 4, "全押 lost: everything on the table")
	check(g.phase == "fight", "not yet the end page")
	await play_out(g)
	check(g.phase == "result" and r.over and not r.won, "then the run's end (%s)" % g.phase)
	g.queue_free()
	await process_frame
	print("RUN518 failures=", failures)
	quit()
