extends SceneTree
# TODO 503: a colossus fight lost with a rewind left does not start again as it was: the rewind is spent and
# the run goes back to the stop before it (a new shelf, the core as it was before the fight), the colossus
# fought again from the chart; with none left the run is lost. A route fight's rewind is as before; a pressed
# colossus still collapses (its own way back). Kept and read back at that stop. And the two small ones beside
# it: a free dropped pack shows no line about money; the chart's pressure stands out.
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
	print("RUN503 ", "ok " if ok else "FAIL ", what)

func to_boss(s) -> void:
	while s.step < D.PATH_LAYERS.size():
		s.choose(int(s.choices()[0]))
		s.fight_won(true, false, 0)
	s.choose(int(s.choices()[0]))

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	retreat()
	others()
	await screen()
	print("RUN503 failures=", failures)
	quit(1 if failures > 0 else 0)

func retreat() -> void:
	var s = RunState.new()
	s.start(503)
	to_boss(s)
	s.rewinds = 2
	s.hp = 70.0
	var shelf0: String = var_to_str(s.shop)
	var sim = RunCombat.new()
	sim.setup_run(s)
	var back: Array = []
	var lost: Array = []
	var rewound: Array = []
	sim.boss_retreated.connect(func(l): back.append(l))
	sim.fight_over.connect(func(w, c): lost.append(w))
	sim.rewound.connect(func(l): rewound.append(l))
	sim.start_boss_fight()
	for i in 120:
		sim.advance(1.0 / 60.0, false)
	sim.health = 31.0   # (hurt in the fight)
	sim.boss_remaining = 0.0
	sim.boss_penalty = 1.0e6
	sim.advance(1.0 / 60.0, false)
	check(back == [1] and lost.is_empty() and rewound.is_empty(), "the colossus wins: a rewind spent, back to the stop (no fight again as it was)")
	check(s.rewinds == 1 and not s.over and sim.mode == "run_idle", "one rewind left, the run goes on")
	check(is_equal_approx(s.hp, 70.0), "the core as it was before the fight (time ran back)")
	check(s.chosen == -1 and s.choices().size() == 1 and str(s.path[int(s.choices()[0])].kind) == "boss", "the colossus is the next fight again, chosen on the chart")
	check(var_to_str(s.shop) != shelf0 and bool(s.last_pay.get("boss_retreat", false)) and int(s.stats.boss_retreats) == 1, "a new shelf at the stop; the record says why")
	# kept at that stop and read back
	check(RunSave.store(s, "shop"), "(kept at the stop)")
	var got: Dictionary = RunSave.load_saved()
	var t = RunState.new()
	t.from_save(got.run)
	check(bool(got.ok) and str(got.place) == "shop" and t.rewinds == 1 and t.chosen == -1 and str(t.path[int(t.choices()[0])].kind) == "boss" and bool(t.last_pay.boss_retreat), "read back: the stop after the colossus, a rewind left, the colossus next")
	# again, and again: the last rewind, then the end
	s.choose(int(s.choices()[0]))
	sim.start_boss_fight()
	sim.fail_stage()
	check(back == [1, 0] and s.rewinds == 0 and s.chosen == -1, "the last rewind: back to the stop once more")
	s.choose(int(s.choices()[0]))
	sim.start_boss_fight()
	sim.fail_stage()
	check(lost == [false], "no rewind left: the colossus wins, the run is lost")

func others() -> void:
	# a route fight (TODO 507): the same way back to the stop, its fork open again on the chart
	var w = RunState.new()
	w.start(504)
	w.choose(int(w.choices()[0]))
	w.fight_won(true, false, 0)
	var fork: Array = w.choices()
	w.choose(int(fork[0]))
	w.hp = 66.0
	var step0: int = w.step
	var sw = RunCombat.new()
	sw.setup_run(w)
	var rew: Array = []
	var back2: Array = []
	sw.rewound.connect(func(l): rew.append(l))
	sw.retreated.connect(func(b, l): back2.append([b, l]))
	sw.start_fight(w.current())
	sw.health = 0.0
	sw.fail_stage()
	check(rew.is_empty() and back2 == [[false, D.REWINDS - 1]] and sw.mode == "run_idle", "a route fight lost: a rewind spent, back to the stop (TODO 507)")
	check(w.chosen == -1 and w.step == step0 and w.choices() == fork and is_equal_approx(w.hp, 66.0), "the fork open again, the core as before the fight")
	check(bool(w.last_pay.get("fight_retreat", false)) and int(w.stats.get("fight_retreats", 0)) == 1, "the record says why")
	# a staked colossus (TODO 517: 大注): back to the stop the same way, a rewind spent and a chip lost
	var p = RunState.new()
	p.start(505)
	to_boss(p)
	p.modules = ["warhead", "lone"]
	p.set_stake_next("big")
	var sp = RunCombat.new()
	sp.setup_run(p)
	var bk: Array = []
	sp.boss_retreated.connect(func(l): bk.append(l))
	sp.start_boss_fight()
	sp.fail_stage()
	check(bk.size() == 1 and p.rewinds == D.REWINDS - 1 and p.chosen == -1 and p.modules.size() == 1, "a colossus lost on 大注: back to the stop, a rewind spent, a chip lost")
	# a free pack: no line about money (won at the colossus: a stake's pack is only there and in a scale's last places)
	var f = RunState.new()
	f.start(506)
	to_boss(f)
	f.stake = "big"
	f.fight_won(true, false, 0)
	check(f.pack_free and not f.open_cards.is_empty(), "the dropped pack is free")
	var g = RunState.new()
	g.from_save(f.to_save())
	check(g.pack_free, "kept as free")
	f.close_pack()
	check(not f.pack_free, "closed: no longer")

func screen() -> void:
	var s = RunState.new()
	RunSave.clear()
	var g = RunMain.new()
	g.test_mode = true
	g.seed_value = 507
	root.add_child(g)
	await process_frame
	check(is_instance_valid(g.stakes), "the chart: the stake table is on it (TODO 517, it took the pressure line's place)")
	# a colossus lost with a rewind: the stop, its line says so
	to_boss(g.run)
	g.run.stats.fights = 7
	g.play_node()
	await process_frame
	g.sim.fail_stage()
	await process_frame
	check(g.phase == "shop" and g.run.rewinds == D.REWINDS - 1, "on screen: the colossus wins, back at the stop")
	var said: bool = false
	for l in g.layers.shop.find_children("*", "Label", true, false):
		if l.text.contains("时间回溯") and l.text.contains("再战"):
			said = true
	check(said, "the stop's line: 时间回溯 · 调整后再战 Boss")
	# a free pack at the stop: no line about money
	g.run.choose(int(g.run.choices()[0]))
	g.run.stake = "big"
	g.run.stats.fights = 7
	g.run.fight_won(true, false, 0)
	g.set_phase("shop")
	await process_frame
	var money_line: bool = false
	for l in g.layers.shop.find_children("*", "Label", true, false):
		if l.text.contains("钱不退") and l.is_visible_in_tree():
			money_line = true
	check(g.run.round_index == 1 and not money_line, "the free pack's page: no line about money")
	g.queue_free()
	await process_frame
