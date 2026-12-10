extends SceneTree
# TODO 466: a run kept between sittings (run_save.gd). Headless; the file's text lives in memory
# (use_memory) — the player's save is never opened. Every stop kept and read back field by field,
# the same shelves after a load (the random state goes with it), a fight never kept, a bad file
# discarded with a line and no crash, a finished run never kept.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN466 ", "ok " if ok else "FAIL ", what)

func same(a, b) -> bool:
	return var_to_str(a) == var_to_str(b)

func diff(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for k in a:
		if not same(a[k], b.get(k)):
			out.append(k)
	for k in b:
		if not a.has(k):
			out.append(k)
	return out

func play_fight(s) -> void:
	# One fight of the route, won (the route chooses its first open place).
	var ch: Array = s.choices()
	s.choose(int(ch[0]))
	s.fight_won(true, false, 24)

func run() -> void:
	check(RunSave.harness() and RunSave.in_memory(), "under --script: the file lives in memory")
	RunSave.use_memory()
	RunProfile.use_memory({})
	check(not RunSave.exists() and not bool(RunSave.parse("").ok), "no file: nothing to continue")
	# A run walked through its stops; at each the save is read back and compared.
	var s = RunState.new()
	s.start(77)
	s.apply_profile(RunProfile.locked_ids(), {"cash": 1, "refresh": 1})
	s.weapons.append({"idx": 3, "level": 2})
	s.modules = ["warhead", "focus", "streak"]
	RunModulesState(s)
	check(RunSave.store(s, "map"), "the chart is a stop RunSave can keep (the opening chart is held back by run_main.autosave, TODO 469: see run466_save_shots)")
	var got: Dictionary = RunSave.parse(RunSave.read_text())
	check(bool(got.ok) and got.place == "map", "and read back")
	var back = RunState.new()
	back.from_save(got.run)
	var d: Array = diff(s.to_save(), back.to_save())
	check(d.is_empty(), "the whole run comes back field by field %s" % str(d))
	# Fights won, stops reached.
	for i in 3:
		play_fight(s)
		s.stats.damage[0] = float(s.stats.damage.get(0, 0.0)) + 130.0 * (i + 1)
		s.stats.best_by[3] = 90.0 + i
		check(RunSave.store(s, "shop"), "the supply stop after fight %d is kept" % (i + 1))
		got = RunSave.parse(RunSave.read_text())
		back = RunState.new()
		back.from_save(got.run)
		d = diff(s.to_save(), back.to_save())
		check(bool(got.ok) and got.place == "shop" and d.is_empty(), "…and comes back whole (shop of %d cards, %d points) %s" % [s.shop.size(), s.money, str(d)])
	check(back.stats.damage.keys().all(func(k): return k is int) and back.stats.best_by.keys().all(func(k): return k is int), "the statistics keep their int keys")
	check(back.refresh_cost == s.refresh_cost and back.free_refresh == s.free_refresh and back.dismantled == s.dismantled and back.perks == s.perks and back.locked == s.locked, "refresh price and free refreshes, dismantling, perks and locks kept")
	# The same shelves after a load: the random state is in the file, no new roll to fish for.
	var orig_roll = RunState.new()
	orig_roll.from_save(s.to_save())
	orig_roll.roll_shop()
	var back_roll = RunState.new()
	back_roll.from_save(got.run)
	back_roll.roll_shop()
	check(same(orig_roll.shop, back_roll.shop), "after a load the next shelves are the ones the run would have had")
	# A refresh at the stop, kept: the new shelf is the one that is there after the load.
	s.money = 30
	var before: Array = s.shop.duplicate(true)
	check(s.refresh_shop(), "a refresh at the stop")
	RunSave.store(s, "shop")
	back = RunState.new()
	back.from_save(RunSave.parse(RunSave.read_text()).run)
	check(same(s.shop, back.shop) and not same(s.shop, before) and back.money == s.money, "…is the shelf that stands after a load, and its price paid")
	# The pick after a jump.
	var s2 = RunState.new()
	s2.start(78)
	s2.round_index = 1
	var pick: Array = s2.leap_bodies()
	check(RunSave.store(s2, "pick", pick), "the planetary gun pick is kept")
	var g2: Dictionary = RunSave.parse(RunSave.read_text())
	check(bool(g2.ok) and g2.place == "pick" and same(g2.pick, pick) and g2.pick.size() == 3, "with the three cards that were on offer")
	# Between the scales: the colossus down, the stop before the engine.
	var s3 = RunState.new()
	s3.start(79)
	while not s3.round_over():
		play_fight(s3)
		if s3.step == D.PATH_LAYERS.size():
			s3.choose(s3.path.size() - 1)
			s3.fight_won(true, false, 10)
	check(s3.round_index == 1 and s3.round_over(), "(the first colossus down)")
	check(RunSave.store(s3, "shop"), "the stop between two scales is kept")
	var g3: Dictionary = RunSave.parse(RunSave.read_text())
	var b3 = RunState.new()
	b3.from_save(g3.run)
	check(bool(g3.ok) and b3.round_over() and b3.round_index == 1 and diff(s3.to_save(), b3.to_save()).is_empty(), "…as the stop between two scales (the route not yet opened)")
	var summary: Dictionary = RunSave.summary(g3)
	check(summary.scale == "地球轨道" and int(summary.money) == s3.money, "the entry's line: %s · 第 %d/%d 关 · ✦%d" % [summary.scale, int(summary.stop), int(summary.of), int(summary.money)])
	# A run that is over is never kept; a fight is not a place.
	var dead = RunState.new()
	dead.start(80)
	dead.over = true
	RunSave.use_memory()
	check(not RunSave.store(dead, "map") and not RunSave.exists(), "a finished run is never kept")
	var live = RunState.new()
	live.start(81)
	check(not RunSave.store(live, "fight") and not RunSave.exists(), "a fight is not a place that is kept")
	check(RunSave.store(live, "map") and RunSave.exists(), "(a stop is)")
	RunSave.clear()
	check(not RunSave.exists(), "cleared at the end of a run")
	# Bad files: nothing loads, nothing crashes, a line says why.
	var good: String = RunSave.pack(live, "map", [])
	var parsed = JSON.parse_string(good)
	var bad_texts: Array = [
		["not json at all {{{", "garbage"],
		["[1, 2, 3]", "not an object"],
		[JSON.stringify({"version": 99, "place": "map", "data": parsed.data}), "another version"],
		[JSON.stringify({"version": 1, "place": "map"}), "no data"],
		[JSON.stringify({"version": 1, "data": "this is not a var"}), "data not a run"],
		[JSON.stringify({"version": 1, "data": var_to_str({"run": {"round_index": 9}, "place": "map", "pick": []})}), "a scale that is not there"],
		[JSON.stringify({"version": 1, "data": var_to_str({"run": {"money": "lots"}, "place": "map", "pick": []})}), "a field of the wrong kind"],
		[JSON.stringify({"version": 1, "data": var_to_str({"run": {"weapons": []}, "place": "map", "pick": []})}), "no guns"],
		[JSON.stringify({"version": 1, "data": var_to_str({"run": live.to_save(), "place": "nowhere", "pick": []})}), "a place that is not one"],
	]
	for bt in bad_texts:
		RunSave.use_memory(str(bt[0]))
		var res: Dictionary = RunSave.load_saved()
		check(not bool(res.ok) and RunSave.notice != "" and not RunSave.exists(), "a bad file (%s): discarded with a line, not loaded" % bt[1])
	RunSave.use_memory(good)
	var okk: Dictionary = RunSave.load_saved()
	check(bool(okk.ok) and RunSave.notice == "", "(a good one loads, no line)")
	# Banking once: a finished run was never in the file, so a load cannot give its points twice.
	RunProfile.use_memory({})
	var fin = RunState.new()
	fin.start(82)
	fin.stats.fights = 6
	fin.over = true
	var pts: int = int(RunProfile.bank(fin).points)
	var again: Dictionary = RunProfile.bank(fin)
	RunSave.use_memory()
	check(pts > 0 and int(again.points) == 0 and not RunSave.store(fin, "map") and not RunSave.exists(), "points banked once; the run that earned them cannot be loaded back")
	print("RUN466 done, failures: %d" % failures)
	quit(1 if failures > 0 else 0)

func RunModulesState(s) -> void:
	for id in s.modules:
		s.mod_state[id] = {"grow": 0.4, "count": 2, "sell": 1, "mark": "swarm"}
