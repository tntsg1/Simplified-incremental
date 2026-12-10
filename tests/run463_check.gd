extends SceneTree
# TODO 463-② (design/肉鸽跑团模式.md section 14): the carry-over — locked cards never come up,
# each lock opens when its condition is met at a run's end, points bank once, perks are capped and
# act on the run, the profile saves and loads, the result screen shows what was banked. Headless;
# the profile lives in memory (use_memory) and the player's save is never read or written.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN463 ", "ok " if ok else "FAIL ", what)

func run() -> void:
	check(RunProfile.harness(), "under --script: the profile stays in memory")
	RunProfile.ensure()
	check(RunProfile.memory and RunProfile.locked_ids().is_empty(), "a test run with no profile of its own: all open, nothing saved")
	# The locks: four guns, eight chips, half the planetary guns.
	var locks: Array = RunProfile.all_unlocks()
	check(locks.size() == 16 and locks.filter(func(i): return str(i).begins_with("w")).size() == 4 and locks.filter(func(i): return str(i).begins_with("m_")).size() == 8 and locks.filter(func(i): return str(i).begins_with("b")).size() == 4, "16 locks: 4 guns, 8 chips, 4 planetary guns")
	check(D.MODULE_POOL.size() - 8 == 36 and D.WEAPON_POOL.size() - 4 == 4, "a new player's pool: the first four guns, 36 chips (the gambling, engine and TODO 480 chips open from the start), 4 planetary guns")
	check(RunProfile.LOCKS.all(func(l): return str(l.cond) != "" and not str(l.cond).contains("机器人") and not str(l.cond).contains("局过")), "each lock has its one line, and only the condition")
	# Locked cards never come up: the shop, crates, the jump, the tags.
	RunProfile.use_memory({})
	var s = RunState.new()
	s.start(5)
	s.apply_profile(RunProfile.locked_ids(), RunProfile.perks())
	var seen: Dictionary = {}
	for i in 60:
		s.roll_shop()
		for sl in s.shop:
			if not sl.card.is_empty():
				seen[str(sl.card.type) + ":" + str(sl.card.get("idx", sl.card.get("id", "%d:%d" % [int(sl.card.get("stage", 0)), int(sl.card.get("slot", 0))])))] = true
	var leaked: Array = seen.keys().filter(func(k): return k in ["weapon:2", "weapon:5", "weapon:6", "weapon:9"] or (str(k).begins_with("module:") and "m_" + str(k).substr(7) in s.locked))
	check(leaked.is_empty() and seen.size() > 10, "60 shelves: no locked card on any (%d cards seen)" % seen.size())
	check(s.weapon_cards().all(func(c): return not int(c.idx) in [2, 5, 6, 9]) and s.module_cards().all(func(c): return not "m_" + str(c.id) in s.locked), "crates draw from the same open pool")
	s.round_index = 1
	var pick: Array = s.leap_bodies()
	check(pick.size() == 2 and pick.all(func(c): return int(c.slot) != 2), "the jump to Earth orbit: the two open bodies only")
	s.round_index = 2
	pick = s.leap_bodies()
	check(pick.size() == 2 and pick.all(func(c): return int(c.slot) in [0, 2]), "the inner planets: Mercury and Mars only")
	# Conditions: a run that did each thing opens it; banked once.
	RunProfile.use_memory({})
	s = RunState.new()
	s.start(6)
	s.apply_profile(RunProfile.locked_ids(), {})
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 3, "level": 1}]
	for i in 4:
		s.note_win("small")
	s.modules = ["echo"]
	s.note_win("boss")
	s.stats.peak_money = 26
	s.stats.sold = 3
	s.stats.fights = 5
	var got: Dictionary = RunProfile.bank(s)
	var opened: Array = got.unlocks
	check("w2" in opened and "w5" in opened and "m_resonator" in opened and "m_capacitor" in opened and "m_devour" in opened, "the run's deeds open their locks (%s)" % ", ".join(opened))
	check(not "m_actuary" in opened and not "w9" in opened and not "b2:4" in opened, "what it did not do stays locked")
	check(int(got.points) == s.meta_points() and int(RunProfile.data.points) == s.meta_points(), "its points banked (%d)" % int(got.points))
	var again: Dictionary = RunProfile.bank(s)
	check(int(again.points) == 0 and again.unlocks.is_empty(), "banked once only")
	check(not RunProfile.is_locked("w2") and RunProfile.is_locked("w9"), "the profile remembers")
	# Perks: capped, priced by level, acting on the run.
	RunProfile.use_memory({"points": 1000})
	var bought: int = 0
	while RunProfile.buy("cash"):
		bought += 1
	check(bought == 3 and RunProfile.perk("cash") == 3 and RunProfile.price("cash") == -1, "a perk stops at its cap (3)")
	var spent: int = 1000 - int(RunProfile.data.points)
	check(spent == 20 + 35 + 50, "priced by level (20 + 35 + 50)")
	for pd in RunProfile.PERKS:
		while RunProfile.buy(str(pd.id)):
			pass
	var total_cost: int = 0
	for pd in RunProfile.PERKS:
		for c in pd.price:
			total_cost += int(c)
	check(RunProfile.PERKS.size() == 5 and RunProfile.PERKS.all(func(pd): return int(pd.max) >= 2 and int(pd.max) <= 3 and RunProfile.perk(str(pd.id)) == int(pd.max)), "five perks, two or three levels each, all capped")
	print("RUN463 (all perks cost %d points)" % total_cost)
	RunProfile.use_memory({"points": 0})
	check(not RunProfile.buy("core"), "no points: no perk")
	s = RunState.new()
	s.start(7)
	var max_perks: Dictionary = {"cash": 3, "core": 3, "refresh": 2, "slot": 2, "rewind": 2}
	s.apply_profile([], max_perks)
	check(s.money == D.START_MONEY + 3 and is_equal_approx(s.core_max, D.CORE_MAX + 30.0) and is_equal_approx(s.hp, s.core_max) and s.rewinds == D.REWINDS + 2, "the perks at the start: +3 points, core +30, two more rewinds")
	check(s.module_slots() == D.MODULE_SLOTS + 1, "the slot perk at level 2: one more chip slot from the start")
	var s1 = RunState.new()
	s1.start(7)
	s1.apply_profile([], {"slot": 1})
	var city_slots: int = s1.module_slots()
	s1.round_index = 1
	check(city_slots == D.MODULE_SLOTS and s1.module_slots() == D.MODULE_SLOTS + 1, "the slot perk at level 1: from the second scale")
	s.roll_shop()
	var m0: int = s.money
	check(s.refresh_price() == 0 and s.refresh_shop() and s.refresh_shop() and s.money == m0 and s.refresh_price() == s.refresh_cost and s.refresh_cost == D.REFRESH_BASE, "two free refreshes a stop, the price not raised by them")
	# Kept in the run's save, and in the profile's.
	var back = RunState.new()
	back.from_save(s.to_save())
	check(back.perks == s.perks and back.locked == s.locked and back.free_refresh == s.free_refresh, "the run's save keeps its locks and perks")
	RunProfile.use_memory({"points": 12, "perks": {"slot": 2, "cash": 1}, "unlocked": ["w2"]})
	var blob: String = JSON.stringify(RunProfile.data)
	var parsed = JSON.parse_string(blob)
	check(parsed is Dictionary and int(parsed.perks.slot) == 2 and int(parsed.points) == 12 and "w2" in parsed.unlocked, "the profile round-trips as JSON")
	print("RUN463 done, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
