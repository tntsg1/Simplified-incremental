extends SceneTree
# TODO 478: the engine chips (growth that never stops), the numbers' words, the star chart's real
# branches, the early economy, the fight's speed. Headless.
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
	print("RUN478 ", "ok " if ok else "FAIL ", what)

func stop_run(seed_value: int):
	var s = RunState.new()
	s.start(seed_value)
	s.choose(int(s.choices()[0]))
	s.fight_won(true, false, 0)
	return s

func fight(s, sim_out: Array):
	s.choose(int(s.choices()[0])) if s.chosen < 0 else null
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_fight(s.current())
	for i in 8:
		sim.spawn_enemy(1)   # (no time passes: no round is in the air, no hit reserved)
	sim_out.append(sim)
	return sim

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	engine_chips()
	numbers()
	routes()
	economy()
	speed_setting()
	print("RUN478 failures=", failures)
	quit(1 if failures > 0 else 0)

func engine_chips() -> void:
	# --- what they are ---
	for id in ["breeder", "profit", "compound", "overflow"]:
		check(D.MODULE_POOL.has(id) and D.MODULES[id].rarity >= 2 and D.MODULES[id].name.length() <= 5, "%s: in the pool, rare or legendary, a short name" % id)
	check(D.MODULES.compound.rarity == 3 and D.MODULES.overflow.rarity == 3 and D.RARITY_WEIGHT.size() == 4, "two legendaries, and the odds know a fourth rarity")
	var s0 = stop_run(5)
	var rare_ids: Array = s0.pack_pool("rare").map(func(c): return str(c.id))
	check("breeder" in rare_ids and "compound" in rare_ids, "the rare pack can show them")
	check(s0.weighted(s0.module_cards()).size() == s0.module_cards().size(), "the shelf's odds take them in without a slip")

	# --- the breeding furnace: every kill, for good ---
	var s = stop_run(11)
	s.modules = ["warhead", "breeder"]
	s.choose(int(s.choices()[0]))
	var sims: Array = []
	var sim = fight(s, sims)
	var victims: Array = sim.enemies.filter(func(e): return not bool(e.dead)).slice(0, 3)
	for v in victims:
		sim.apply_damage(v, float(v.hp) * 1000.0, 1 << 20, 0)
	var gb: float = RunModules.grow(s, "breeder")
	check(absf(gb - float(D.ENGINE.breeder.step) * victims.size()) < 1e-9 and victims.size() == 3, "three kills: +%.3f (%d victims)" % [gb, victims.size()])
	var res: Dictionary = RunModules.run_through(s, 26.0, {})
	check(res.steps.size() == 2 and absf(float(res.value) - (26.0 + D.WARHEAD) * (1.0 + gb)) < 1e-6, "it is a x(1 + growth) step in the chain, after the + chip")
	var twin = RunState.new()
	twin.from_save(s.to_save())
	check(absf(RunModules.grow(twin, "breeder") - gb) < 1e-9, "its growth is in the save")
	check(RunModules.display(s, "breeder").now == RunModules.mult_text(1.0 + gb), "the chip shows its multiplier")
	s.mod_state["breeder"].grow = 1.0e6
	# TODO 484 C=1: lasting growth (breeder x compound x teardown) is held at PERM_CAP; the text still reads in full.
	var held: Dictionary = RunModules.run_through(s, 1.0, {})
	check(absf(float(held.value) - (1.0 + D.WARHEAD) * D.PERM_CAP) < 1e-6 and RunModules.mult_text(1.0e6).begins_with("×"), "a million-fold growth is held at x%d (lasting growth cap)" % int(D.PERM_CAP))
	s.mod_state["breeder"].grow = gb

	# --- the profit furnace: every point spent ---
	var p = stop_run(12)
	p.modules = ["profit"]
	p.money = 40
	var g0: float = RunModules.grow(p, "profit")
	var c1: int = p.refresh_cost
	p.refresh_shop()
	var shown: Array = p.shop.filter(func(x): return not x.card.is_empty() and not bool(x.sold))
	var spent_card: int = 0
	p.hp = 40.0
	if p.buy_repair():
		spent_card = p.repair_price()
	var spent: int = c1 + spent_card
	check(absf(RunModules.grow(p, "profit") - float(D.ENGINE.profit.step) * spent) < 1e-9 and spent_card > 0, "every point spent adds 1%%: %d points (refresh %d, card %d), +%d%%" % [spent, c1, spent_card, int(round(RunModules.grow(p, "profit") * 100.0))])
	var ps = RunCombat.new()
	ps.setup_run(p)
	var base_iv: float = float(D.WEAPONS[0].interval)
	check(absf(ps.shot_interval(0) * (1.0 + RunModules.grow(p, "profit")) - base_iv) < .001, "the guns shoot that much faster (the interval divides by 1 + growth)")
	var q = stop_run(13)
	q.money = 40
	q.buy_repair()
	check(not q.has("profit") and RunModules.grow(q, "profit") == 0.0, "without the chip nothing is counted")

	# --- the compound charge: every fight won, x1.03 ---
	var c = stop_run(14)
	c.stats.fights = 20
	c.money = 99
	c.modules = []
	c.apply_card({"type": "module", "id": "compound"})
	var picked: float = RunModules.grow(c, "compound")
	check(absf(picked - (pow(float(D.ENGINE.compound.rate), 10.0) - 1.0)) < 1e-9, "picked up with 20 fights won: credited with half (x%.3f)" % (1.0 + picked))
	c.choose(int(c.choices()[0]))
	c.fight_won(true, false, 0)
	check(absf((1.0 + RunModules.grow(c, "compound")) - (1.0 + picked) * float(D.ENGINE.compound.rate)) < 1e-9, "and each fight won after: x1.03 on top")
	var c2 = stop_run(15)
	c2.modules = ["compound"]
	var m0: float = 1.0 + RunModules.grow(c2, "compound")
	for i in 5:
		c2.choose(int(c2.choices()[0]))
		c2.fight_won(true, false, 0)
	check(absf((1.0 + RunModules.grow(c2, "compound")) - m0 * pow(float(D.ENGINE.compound.rate), 5.0)) < 1e-9, "five fights: x1.03 five times, compounding")
	check(D.ENGINE.compound.back_fill == .5 and D.ENGINE.compound.rate == 1.03, "the two constants that are still to be settled live in D.ENGINE only")

	# --- the overflow ---
	var o = stop_run(16)
	o.modules = ["overflow"]
	o.choose(int(o.choices()[0]))
	var osims: Array = []
	var os = fight(o, osims)
	var line: Array = os.enemies.filter(func(e): return not bool(e.dead)).slice(0, 6)
	check(line.size() == 6, "a line of six threats to try it on")
	for i in line.size():
		line[i].pos = Vector2(300.0 + 40.0 * i, 200.0)
		line[i].members = 1
		line[i].initial_members = 1
		line[i].unit_hp = 10.0
		line[i].hp = 10.0
		line[i]["shield"] = 0.0
	os.apply_damage(line[0], 1000.0, 1, 0)
	var dead: Array = line.map(func(e): return bool(e.dead))
	check(dead == [true, true, true, true, true, false], "the first kill hands its spare on: four jumps, the fifth after the first dies, the sixth stands (%s)" % str(dead))
	var o2 = stop_run(17)
	o2.choose(int(o2.choices()[0]))
	var os2 = fight(o2, [])
	var line2: Array = os2.enemies.filter(func(e): return not bool(e.dead)).slice(0, 3)
	for i in line2.size():
		line2[i].pos = Vector2(300.0 + 40.0 * i, 200.0)
		line2[i].members = 1
		line2[i].initial_members = 1
		line2[i].unit_hp = 10.0
		line2[i].hp = 10.0
		line2[i]["shield"] = 0.0
	os2.apply_damage(line2[0], 1000.0, 1, 0)
	check(bool(line2[0].dead) and not bool(line2[1].dead), "without the chip only the one is shot down")
	# a hit that does not overkill passes nothing
	var o3 = stop_run(18)
	o3.modules = ["overflow"]
	o3.choose(int(o3.choices()[0]))
	var os3 = fight(o3, [])
	var l3: Array = os3.enemies.filter(func(e): return not bool(e.dead)).slice(0, 2)
	for i in l3.size():
		l3[i].pos = Vector2(300.0 + 40.0 * i, 200.0)
		l3[i].members = 1
		l3[i].initial_members = 1
		l3[i].unit_hp = 10.0
		l3[i].hp = 10.0
		l3[i]["shield"] = 0.0
	os3.apply_damage(l3[0], 10.0, 1, 0)
	check(bool(l3[0].dead) and is_equal_approx(float(l3[1].hp), 10.0), "a hit that is just enough passes nothing on")

func numbers() -> void:
	D.force_zh = 1
	check(D.num_text(9999.0) == "9999" and D.num_text(12345.0) == "1.2 万" and D.num_text(1.5e8) == "1.5 亿" and D.num_text(2.0e12) == "2 兆" and D.num_text(3.0e8) == "3 亿", "Chinese: 万, 亿, 兆")
	check(D.num_text(1.0e17).contains("×10^"), "past the 兆 it is scientific")
	D.force_zh = 0
	check(D.num_text(999.0) == "999" and D.num_text(12345.0) == "12.35K" and D.num_text(1.5e8) == "150.00M" and D.num_text(2.0e12) == "2.00T", "the other languages: K, M, B, T as the classic writes them")
	D.force_zh = -1
	check(RunModules.mult_text(2.5) == "×2.5" and RunModules.mult_text(12000.0).begins_with("×"), "a multiplier reads short too")

func all_routes(s) -> Array:
	var out: Array = []
	var walk := func(self_fn: Callable, at: int, trail: Array) -> void:
		var here: Array = trail + [at]
		if str(s.path[at].kind) == "boss":
			out.append(here)
			return
		for j in s.next_of(at):
			self_fn.call(self_fn, int(j), here)
	walk.call(walk, 0, [])
	return out

func route_weight(s, route: Array) -> int:
	var w: int = 0
	for g in route:
		if str(s.path[g].kind) == "boss" or int(s.path[g].step) >= D.PATH_LAYERS.size() - 1:
			continue
		w += (1 if str(s.path[g].kind) == "big" else 0) + (1 if str(s.path[g].tag) != "" else 0)
	return w

func route_elites(s, route: Array) -> int:
	var w: int = 0
	for g in route:
		if str(s.path[g].kind) == "big" and int(s.path[g].step) < D.PATH_LAYERS.size() - 1:
			w += 1
	return w

func routes() -> void:
	var shapes: Dictionary = {}
	var shape_ok: bool = true
	var reach_ok: bool = true
	var planar_ok: bool = true
	var anchors_ok: bool = true
	var crossings: Dictionary = {}
	var char_ok: bool = true
	var gap_ok: bool = true
	var steady_clean: bool = true
	var kinds_ok: bool = true
	var tries: int = 300
	for i in tries:
		var s = RunState.new()
		s.start(7000 + i)
		s.round_index = i % 10
		s.open_round()
		var widths: Array = []
		for li in D.PATH_LAYERS.size():
			widths.append(s.path.filter(func(n): return int(n.step) == li).size())
		shapes[str(widths)] = int(shapes.get(str(widths), 0)) + 1
		shape_ok = shape_ok and D.ROUTES.any(func(rt): return rt.widths == widths) and s.path.size() == 11
		# every place reached from the first, every place leads to the colossus, edges only to the next step
		var seen: Dictionary = {0: true}
		var front: Array = [0]
		while not front.is_empty():
			var at: int = front.pop_back()
			for j in s.next_of(at):
				if int(s.path[int(j)].step) != int(s.path[at].step) + 1:
					reach_ok = false
				if not seen.has(int(j)):
					seen[int(j)] = true
					front.append(int(j))
		reach_ok = reach_ok and seen.size() == 11
		for g in 10:
			reach_ok = reach_ok and not s.next_of(g).is_empty()
		# neighbours only, never crossing in order
		for a in 10:
			for b in range(a + 1, 10):
				if int(s.path[a].step) == int(s.path[b].step):
					for ja in s.next_of(a):
						for jb in s.next_of(b):
							if int(ja) > int(jb):
								planar_ok = false
		# the ten places of the chart, each once, the first at its heart
		var zones: Array = s.path.slice(0, 10).map(func(n): return int(n.zone))
		var sorted_zones: Array = zones.duplicate()
		sorted_zones.sort()
		anchors_ok = anchors_ok and sorted_zones == range(10) and int(s.path[10].zone) == D.ZONES
		var x: int = s.route_crossings()
		crossings[x] = int(crossings.get(x, 0)) + 1
		# the routes' characters
		var rs: Array = all_routes(s)
		var weights: Array = rs.map(func(r): return route_weight(s, r))
		var lo: int = weights.min()
		var hi: int = weights.max()
		gap_ok = gap_ok and hi - lo >= 2
		var calm: Array = rs.filter(func(r): return route_weight(s, r) == lo)
		var rich: Array = rs.filter(func(r): return route_weight(s, r) == hi)
		steady_clean = steady_clean and calm.any(func(r): return route_elites(s, r) == 0)
		char_ok = char_ok and rich.any(func(r): return route_elites(s, r) >= 1)
		kinds_ok = kinds_ok and str(s.path[9].kind) == "big" and str(s.path[0].kind) == "small"
	check(shapes.size() == D.ROUTES.size() and shape_ok, "%d routes drawn: all three shapes come up (%s), ten places and the colossus" % [tries, str(shapes)])
	check(reach_ok, "every place can be reached from the first, every one leads on, only to the next step")
	check(planar_ok, "the lines only join neighbours: in order, they never cross")
	check(anchors_ok, "the ten places of the chart used once each, the colossus on its own")
	var worst: int = 0
	var few: int = 0
	for k in crossings:
		worst = maxi(worst, int(k))
		if int(k) <= 1:
			few += int(crossings[k])
	check(worst <= 2 and float(few) / tries >= .97, "on the chart the lines cross once at most in %d%% of the routes, twice at the worst (%s)" % [int(100.0 * few / tries), str(crossings)])
	check(gap_ok and steady_clean and char_ok and kinds_ok, "a steady way (no elites) and a rich one (elites, rewards) in every scale: two or more apart")
	# --- the walk ---
	var walk_ok: bool = true
	var fights_ok: bool = true
	var missed_ok: bool = true
	for i in 60:
		var s = RunState.new()
		s.start(8000 + i)
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var fights: int = 0
		var prev: int = -1
		while not s.round_over():
			var ch: Array = s.choices()
			if ch.is_empty():
				walk_ok = false
				break
			if prev >= 0:
				walk_ok = walk_ok and ch == s.next_of(prev).filter(func(j): return str(s.path[j].state) == "upcoming")
			var pick: int = int(ch[rng.randi() % ch.size()])
			s.choose(pick)
			s.fight_won(true, false, 0)
			prev = pick
			fights += 1
			if fights > 9:
				break
		fights_ok = fights_ok and fights == 7
		missed_ok = missed_ok and s.path.filter(func(n): return str(n.state) == "done").size() == 7 and s.path.filter(func(n): return str(n.state) == "upcoming").is_empty()
	check(walk_ok, "after a place held, only the places it leads on to are open")
	check(fights_ok and missed_ok, "every walk to the colossus is seven fights; the places passed by are marked, none left open")
	# --- how far it can be seen ---
	var v = RunState.new()
	v.start(9)
	var seen: Dictionary = v.seen_ahead()
	var depths: Array = seen.values()
	check(seen.has(0) and depths.max() == D.SEE_AHEAD - 1 and not seen.has(10), "at the start: the first place and the next two steps (%d places seen of %d)" % [seen.size(), v.path.size()])
	v.choose(0)
	check(v.seen_ahead().keys().all(func(g): return int(v.path[g].step) >= 1 and int(v.path[g].step) <= 3), "standing at the first place: the next three steps")
	# --- an old file's route ---
	var old = RunState.new()
	old.start(21)
	for n in old.path:
		n.erase("next")
		n.erase("feel")
	check(old.choices() == [0] and old.next_of(0).size() == old.path.filter(func(n): return int(n.step) == 1).size(), "an old route (no lines written): as it was, every place of the next step")
	old.choose(0)
	old.fight_won(true, false, 0)
	var after: Array = old.choices()
	var all_next: Array = old.path.filter(func(n): return int(n.step) == 1 and str(n.state) == "upcoming")
	check(after.size() == all_next.size() and after.size() >= 2, "and the second step opens whole, nothing passed by early")
	var old_dict: Dictionary = old.to_save()
	check(RunSave.fits(old_dict), "an old file still fits")
	var again = RunState.new()
	again.from_save(old_dict)
	var finished: bool = true
	var guard: int = 0
	while not again.round_over() and guard < 12:
		var ch2: Array = again.choices()
		if ch2.is_empty():
			finished = false
			break
		again.choose(int(ch2[0]))
		again.fight_won(true, false, 0)
		guard += 1
	check(finished and again.round_over(), "an old route plays out to its colossus without a fault")
	# a scale after it is drawn the new way
	check(again.round_index == 1 and again.path.size() == 11, "(the next scale opens when the run goes on)")
	again.open_round()
	check(again.path.all(func(n): return n.has("next")), "and a scale opened now has its lines")

func economy() -> void:
	# --- the city pays no interest ---
	var c = RunState.new()
	c.start(3)
	c.money = 30
	check(c.interest() == 0, "the city: no interest however much is held")
	c.choose(int(c.choices()[0]))
	var m0: int = c.money
	c.fight_won(true, false, 0)
	check(int(c.last_pay.interest) == 0 and int(c.last_pay.scale) == 0, "its fight pays none (the pay says which scale it was)")
	c.round_index = 1
	c.money = 30
	check(c.interest() == mini(D.INTEREST_CAP, 30 / D.INTEREST_STEP), "from the second scale: as it was")
	# --- the first pack is free, once ---
	var p = RunState.new()
	p.start(4)
	p.choose(int(p.choices()[0]))
	p.fight_won(true, false, 0)
	p.money = 10
	var pid: String = str(p.packs[0].id)
	check(not p.free_pack_used and p.pack_cost(pid) == 0, "a new run: the first pack costs nothing")
	var money_before: int = p.money
	var shown: Array = p.buy_pack(0)
	check(not shown.is_empty() and p.money == money_before and p.free_pack_used, "opened: no point paid")
	p.close_pack()
	check(p.pack_cost(pid) == p.pack_price(pid) and p.pack_cost(pid) > 0, "the next one costs as usual")
	p.packs = [{"id": "module", "sold": false, "locked": false}]
	p.coupon = true
	check(p.pack_cost("module") == 0, "a coupon still makes the next free")
	p.buy_pack(0)
	check(not p.coupon and p.free_pack_used, "and is spent")
	p.close_pack()
	var q = RunState.new()
	q.start(4)
	q.free_pack_used = true
	q.packs = [{"id": "weapon", "sold": false, "locked": false}]
	q.coupon = true
	q.money = 0
	q.buy_pack(0)
	var r2 = RunState.new()
	r2.start(5)
	r2.packs = [{"id": "weapon", "sold": false, "locked": false}]
	r2.coupon = true
	r2.money = 0
	r2.buy_pack(0)
	check(r2.coupon and r2.free_pack_used and not q.coupon, "the free first pack does not use up a coupon")
	var twin = RunState.new()
	twin.from_save(p.to_save())
	check(twin.free_pack_used, "it is kept in the save")
	var old: Dictionary = p.to_save()
	old.erase("free_pack_used")
	check(RunSave.fits(old), "an old file without it still fits")
	var again = RunState.new()
	again.start(6)
	check(not again.free_pack_used, "a new run starts with its free pack")

func speed_setting() -> void:
	RunProfile.use_memory({})
	check(int(RunProfile.setting("speed", 1)) == 1 and RunProfile.memory, "the speed setting: 1 by default, a test never reads or writes the player's file")
	RunProfile.set_setting("speed", 3)
	check(int(RunProfile.setting("speed", 1)) == 3, "kept with the profile once chosen")
	RunProfile.data.erase("settings")
	check(int(RunProfile.setting("speed", 1)) == 1, "an old profile without settings reads the default")
	RunProfile.use_memory({"points": 40})
	check(int(RunProfile.data.points) == 40 and not RunProfile.data.has("settings"), "(the points are apart from the settings)")
