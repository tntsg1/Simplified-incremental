extends SceneTree
# TODO 480 batch 3 (design/远征长线内容.md v3.1, 9.3): the difficulty rungs (interest, two traits on an elite,
# the strengthened places, the colossus's second rule), the waiver's pick at rung 4, the gold marks (a whole
# scale worn, still worn at the end), the profile's rung and marks, old files read. Headless; memory only.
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
	print("RUN480D ", "ok " if ok else "FAIL ", what)

func fresh(seed_value: int = 7, fleet: String = "standard", rung: int = 0):
	var s = RunState.new()
	s.start(seed_value, fleet, rung)
	return s

func near(a: float, b: float, eps: float = 1e-6) -> bool:
	return absf(a - b) <= eps * maxf(1.0, absf(b))

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	rung_one_two()
	strengthened()
	strengthened_fight()
	two_rules()
	gold()
	profile_bank()
	old_files()
	await prep_rung()
	print("RUN480D failures=", failures)
	quit(1 if failures > 0 else 0)

# --- rungs 1 and 2 ---

func rung_one_two() -> void:
	var a = fresh(1, "standard", 0)
	var b = fresh(1, "standard", 1)
	for s in [a, b]:
		s.round_index = 1
		s.money = 40
	check(a.interest() == 3 and b.interest() == 2, "rung 1: the interest cap one less (3 -> 2)")
	a.modules = ["bonds"]
	b.modules = ["bonds"]
	check(a.interest() == 6 and b.interest() == 5, "...with the war bonds 6 -> 5")
	var ok: bool = true
	var seen: int = 0
	for k in 40:
		var s = fresh(10 + k, "standard", 2)
		for nd in s.path:
			if str(nd.kind) == "big":
				seen += 1
				ok = ok and nd.has("trait2") and [str(nd.trait), str(nd.trait2)].has("rain") and [str(nd.trait), str(nd.trait2)].has("iron")
			elif nd.has("trait2"):
				ok = false
	check(ok and seen > 0, "rung 2: every elite fight carries both traits (%d elites), the rest one" % seen)
	var plain = fresh(10, "standard", 1)
	check(not plain.path.any(func(nd): return nd.has("trait2")), "rung 1: no second trait")

# --- rung 3: the strengthened places ---

func walks(s) -> Array:
	# Every way from the first place to the colossus, as lists of path indices.
	var out: Array = []
	var go := func(self_fn: Callable, at: int, trail: Array) -> void:
		var here: Array = trail + [at]
		if str(s.path[at].kind) == "boss":
			out.append(here)
			return
		for j in s.path[at].next:
			self_fn.call(self_fn, int(j), here)
	go.call(go, 0, [])
	return out

func strengthened() -> void:
	var shapes: Dictionary = {}
	var every_way: bool = true
	var meet_ok: bool = true
	var risky_two: bool = true
	var steady_one: bool = true
	var ends_ok: bool = true
	var gap_ok: bool = true
	var totals_ok: bool = true
	var n: int = 0
	for k in 1200:
		if n >= 600:
			break
		var s = fresh(1000 + k, "standard", 3)
		var widths: Array = []
		for li in D.PATH_LAYERS.size():
			widths.append(s.path.filter(func(nd): return int(nd.step) == li).size())
		var key: String = str(widths)
		if int(shapes.get(key, 0)) >= 200:
			continue
		shapes[key] = int(shapes.get(key, 0)) + 1
		n += 1
		var plus: Array = []
		for i in s.path.size():
			if bool(s.path[i].get("elite_plus", false)):
				plus.append(i)
		for wy in walks(s):
			if not wy.any(func(i): return i in plus):
				every_way = false
		var meet: int = -1
		for i in s.path.size():
			if int(s.path[i].step) == 4:
				meet = i
		meet_ok = meet_ok and meet in plus and str(s.path[meet].kind) != "big"
		var on_risky: int = plus.filter(func(i): return str(s.path[i].feel) in ["risky", "shared"]).size()
		var on_steady: int = plus.filter(func(i): return str(s.path[i].feel) in ["steady", "shared"]).size()
		risky_two = risky_two and on_risky == 2
		steady_one = steady_one and on_steady == 1
		ends_ok = ends_ok and not plus.any(func(i): return int(s.path[i].step) >= D.PATH_LAYERS.size() - 1 or str(s.path[i].kind) == "boss")
		totals_ok = totals_ok and plus.size() >= 2 and plus.size() <= 3
		var wr: int = 0
		var ws: int = 0
		for i in s.path.size():
			var nd: Dictionary = s.path[i]
			if int(nd.step) >= D.PATH_LAYERS.size() - 1 or str(nd.kind) == "boss":
				continue
			var w: int = (1 if str(nd.kind) == "big" else 0) + (1 if str(nd.tag) != "" else 0)
			if str(nd.feel) == "risky":
				wr += w
			elif str(nd.feel) == "steady":
				ws += w
		gap_ok = gap_ok and wr - ws >= 2
	check(shapes.size() == 3 and n == 600, "three route shapes, 200 each (%s)" % str(shapes))
	check(every_way, "every way from the first place to the colossus passes a strengthened place")
	check(meet_ok, "4.1 is always strengthened, and never an elite")
	check(risky_two, "the risky way: exactly 2")
	check(steady_one, "the steady way: only 4.1")
	check(ends_ok, "never the last elite (5.1) or the colossus")
	check(totals_ok, "2-3 a scale")
	check(gap_ok, "the risky way still weighs 2 more than the steady one")
	var low = fresh(1000, "standard", 2)
	check(not low.path.any(func(nd): return nd.has("elite_plus")), "rung 2: none")

func strengthened_fight() -> void:
	var s = fresh(1500, "standard", 3)
	var i: int = -1
	for k in s.path.size():
		if bool(s.path[k].get("elite_plus", false)):
			i = k
			break
	var nd: Dictionary = s.path[i]
	var sim = RunCombat.new()
	sim.setup_run(s)
	var plain: Dictionary = nd.duplicate()
	plain.erase("elite_plus")
	sim.blind = plain
	var hp0: float = sim.hp_scale()
	var n0: int = sim.wave_size()
	sim.blind = nd
	check(near(sim.hp_scale(), hp0 * 1.25), "a strengthened place: health +25%")
	check(sim.wave_size() == int(round(float(n0) * 1.2)) or absi(sim.wave_size() - int(round(n0 * 1.2))) <= 1, "...number +20%% (%d -> %d)" % [n0, sim.wave_size()])
	# it pays 2 more
	var p = fresh(1500, "standard", 3)
	var q = fresh(1500, "standard", 3)
	p.chosen = i
	q.chosen = i
	q.path[i].erase("elite_plus")
	p.step = int(p.path[i].step)
	q.step = int(q.path[i].step)
	p.fight_won(false, false, 0)
	q.fight_won(false, false, 0)
	check(int(p.last_pay.plus) == 2 and int(q.last_pay.get("plus", 0)) == 0 and p.money - q.money >= 2, "winning it pays 2 more")

# --- rung 4: two rules ---

func two_rules() -> void:
	var ok: bool = true
	var pairs: Dictionary = {}
	for k in 400:
		var s = fresh(2000 + k, "standard", 4)
		s.roll_rule()
		ok = ok and s.rule2 != "" and s.rule2 != s.rule and not D.rules_clash(s.rule, s.rule2)
		pairs[[s.rule, s.rule2].hash()] = true
	check(ok, "rung 4: a second rule, never the first again, never one of the clashing pairs")
	check(D.RULE_CLASH.size() == 6 and pairs.size() > 20, "six pairs left out (%d drawn pairs seen)" % pairs.size())
	var low = fresh(2000, "standard", 3)
	low.roll_rule()
	check(low.rule2 == "", "rung 3: one rule")
	var t = fresh(2500, "standard", 4)
	t.rule = "split"
	t.rule2 = "jam"
	t.rule_rolled_for = t.round_index
	check(t.rules() == ["split", "jam"] and t.counter_rule() == "split", "both in force; the shelf answers the first")
	t.modules = ["waiver"]
	check(t.rules() == ["jam"] and t.counter_rule() == "jam", "the waiver, no pick: the first cancelled; the shelf follows the second")
	t.waiver_mark = "jam"
	check(t.rules() == ["split"] and t.counter_rule() == "split", "...the second picked: the first stays, and the shelf answers it")
	var base_hp: float = fresh(2500, "standard", 4).boss_mult()
	check(near(t.boss_mult(), base_hp * 1.3), "either way the colossus +30%")
	t.roll_rule()
	check(t.waiver_mark == "", "a new scale's rules: the pick starts again")

# --- the gold marks ---

func play_scale(s, worn_from: int = 0, drop_at: int = -1) -> void:
	# Win the scale's seven fights; a chip "lone" fitted from fight number worn_from, dropped before drop_at.
	for f in 7:
		if f == worn_from and not "lone" in s.modules:
			s.modules.append("lone")
		if f == drop_at:
			s.modules.erase("lone")
		var ch: Array = s.choices()
		if ch.is_empty():
			s.step = D.PATH_LAYERS.size()
			s.chosen = s.path.size() - 1
		else:
			s.choose(int(ch[0]))
		s.fight_won(true, false, 0)

func gold() -> void:
	var s = fresh(3000)
	play_scale(s)
	check(s.round_index == 1, "a whole scale (seven fights) played")
	check(bool(s.stats.worn["m:lone"].full) and bool(s.stats.worn["g:0"].full), "worn through all seven: whole")
	check("m:lone" in s.gold_earned(), "...and still worn: it earns its mark")
	var miss = fresh(3001)
	play_scale(miss, 1)
	check(not bool(miss.stats.worn["m:lone"].get("full", false)), "six of seven (fitted after the first): not whole")
	var last = fresh(3002)
	play_scale(last, 6)
	check(not bool(last.stats.worn["m:lone"].get("full", false)), "only the last fight: not whole")
	var gap = fresh(3003)
	play_scale(gap, 0, 3)
	gap.modules.append("lone")
	check(not bool(gap.stats.worn.get("m:lone", {}).get("full", false)), "dropped for a fight and fitted again: counted again from there")
	var sold = fresh(3004)
	play_scale(sold)
	sold.modules.erase("lone")
	check(not "m:lone" in sold.gold_earned() and "g:0" in sold.gold_earned(), "whole once, sold before the end: no mark")
	var again = fresh(3005)
	again.chosen = 0
	again.step = 0
	again.fight_won(true, false, 0)
	var w1: int = int(again.stats.worn["g:0"].wins)
	again.stats.fights = int(again.stats.fights) - 1
	again.chosen = 0
	again.note_gear_win()
	check(int(again.stats.worn["g:0"].wins) == w1, "the same place counted once (worn_last_node)")
	var later = fresh(3006)
	play_scale(later)
	later.modules.erase("lone")
	play_scale(later)
	later.modules.append("lone")
	check("m:lone" in later.gold_earned(), "whole in the first scale, sold, bought back later: still marked (a whole scale is kept)")
	var twin = RunState.new()
	twin.from_save(s.to_save())
	check(bool(twin.stats.worn["m:lone"].full), "the record is in the save")
	check(D.WEAPON_POOL.size() + D.MODULE_POOL.size() + 33 == 85, "85 entries: 8 guns, %d chips, 33 planetary guns" % D.MODULE_POOL.size())

func profile_bank() -> void:
	RunProfile.use_memory({})
	var s = fresh(4000, "slim", 2)
	play_scale(s)
	s.won = true
	s.over = true
	var pts0: int = s.meta_points()
	var t = fresh(4000, "slim", 0)
	t.stats = s.stats.duplicate(true)
	t.round_index = s.round_index
	t.won = true
	check(pts0 == int(t.meta_points() * 1.2), "points of a run won at rung 2: x1.2 (%d vs %d)" % [pts0, t.meta_points()])
	var got: Dictionary = RunProfile.bank(s)
	check(RunProfile.rung_open() == 3 and int(got.rung) == 3, "won at rung 2: rung 3 opens")
	check(RunProfile.gold_of("m", "lone") == 2 and RunProfile.gold_of("m", "lone", "slim") == 2 and RunProfile.gold_of("m", "lone", "market") == -1, "the mark: overall and the fleet's own, both rung 2")
	check("m:lone" in got.gold, "the result names what rose")
	var lower = fresh(4001, "market", 0)
	play_scale(lower)
	lower.won = true
	RunProfile.bank(lower)
	check(RunProfile.gold_of("m", "lone") == 2 and RunProfile.gold_of("m", "lone", "market") == 0 and RunProfile.rung_open() == 3, "a lower rung later: the best stays, the other fleet gets its own, the open rung stays")
	var lost = fresh(4002, "standard", 3)
	play_scale(lost)
	lost.won = false
	var g3: Dictionary = RunProfile.bank(lost)
	check(Array(g3.gold).is_empty() and RunProfile.rung_open() == 3, "a run lost: no marks, no rung")
	RunProfile.use_memory({})

# --- old files ---

func old_files() -> void:
	RunProfile.use_memory({"version": 1, "points": 12, "unlocked": ["w2"], "perks": {"cash": 1}})
	check(RunProfile.rung_open() == 0 and RunProfile.fleets_open() == ["standard"] and RunProfile.gold_of("g", "0") == -1 and int(RunProfile.data.points) == 12, "a version 1 profile: read, the new fields empty")
	var s = fresh(5000)
	var d: Dictionary = s.to_save()
	for k in ["fleet", "rung", "rule2", "waiver_mark"]:
		d.erase(k)
	for nd in d.path:
		nd.erase("elite_plus")
		nd.erase("trait2")
	d.stats.erase("worn")
	d.stats.erase("worn_last_node")
	check(RunSave.fits(d), "a run kept before batch 3 still fits")
	var old = RunState.new()
	old.from_save(d)
	check(old.fleet == "standard" and old.rung == 0 and old.rules().size() >= 1, "read as the standard fleet at rung 0")
	play_scale(old)
	check(old.round_index == 1 and old.stats.has("worn"), "...and it plays on through a scale")
	RunProfile.use_memory({})

# --- the page's difficulty row ---

func prep_rung() -> void:
	RunProfile.use_memory({"rung_open": 2})
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	for i in 30:
		await process_frame
	main.show_title()
	for i in 10:
		await process_frame
	main.open_expedition()
	for i in 10:
		await process_frame
	var game = main.expedition.get_child(0)
	check(game.phase == "prep", "a rung open: the page first, though one fleet")
	game.prep_rung = 2
	game.depart()
	for i in 5:
		await process_frame
	check(game.run.rung == 2 and int(RunProfile.data.last.rung) == 2, "出发 at rung 2")
	main.close_expedition()
	for i in 5:
		await process_frame
	main.queue_free()
	RunProfile.use_memory({})
