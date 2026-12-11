extends SceneTree
# TODO 480 batch 1 (design/远征长线内容.md v3.1, 9.1): the seven chips (teardown, reserve, convert, depot,
# pledge, swap, waiver at rung 0), the standard / slim / market fleets and their unlocks, the 出征准备 page,
# and the hand's two bonuses. Headless; the save and the profile live in memory.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunModules = preload("res://scripts/run/run_modules.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN480B ", "ok " if ok else "FAIL ", what)

func fresh(seed_value: int = 7, fleet: String = "standard", rung: int = 0):
	var s = RunState.new()
	s.start(seed_value, fleet, rung)
	return s

func fight_sim(s, boss: bool = false, n: int = 8):
	if s.chosen < 0:
		s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	if boss:
		sim.start_boss_fight()
	else:
		sim.start_fight(s.current())
		for i in n:
			sim.spawn_enemy(1)
	return sim

func near(a: float, b: float, eps: float = 1e-6) -> bool:
	return absf(a - b) <= eps * maxf(1.0, absf(b))

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	teardown()
	reserve()
	convert_chip()
	depot()
	swap()
	waiver()
	pledge()
	fleets()
	hand()
	await prep_page()
	print("RUN480B failures=", failures)
	quit(1 if failures > 0 else 0)

# --- ① the teardown: true compound, seven times ---

func full_gun_stop(s) -> int:
	# A supply stop with a gun on offer and every gun place full: the shelf place of that gun.
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 4, "level": 1}, {"idx": 1, "level": 1}]
	s.shop = [{"slot": 0, "card": {"type": "weapon", "idx": 3}, "locked": false, "sold": false}]
	s.dismantled = false
	return 0

func teardown() -> void:
	var s = fresh()
	s.modules = ["teardown"]
	var want: Array = [1.0, 1.06, 1.06 * 1.06, pow(1.06, 3)]
	for k in 3:
		var slot: int = full_gun_stop(s)
		check(s.dismantle(slot), "teardown %d: the gun is broken up" % (k + 1))
		check(not s.can_dismantle(slot) and not s.dismantle(slot), "...once a stop")
	check(near(1.0 + RunModules.grow(s, "teardown"), pow(1.06, 3), 1e-9), "three = x%.4f (x1.191)" % (1.0 + RunModules.grow(s, "teardown")))
	check(int(s.mod_state.teardown.count) == 3 and RunModules.display(s, "teardown").now == "×1.19 · 3/7", "the face: %s" % RunModules.display(s, "teardown").now)
	for k in 4:
		full_gun_stop(s)
		s.dismantle(0)
	check(near(1.0 + RunModules.grow(s, "teardown"), pow(1.06, 7), 1e-9) and absf(pow(1.06, 7) - 1.5036) < 1e-3, "seven = x%.4f" % (1.0 + RunModules.grow(s, "teardown")))
	var m0: int = s.money
	full_gun_stop(s)
	check(s.dismantle(0) and s.money > m0 and near(1.0 + RunModules.grow(s, "teardown"), pow(1.06, 7), 1e-9) and int(s.mod_state.teardown.count) == 7, "the eighth still pays, grows no more")
	var one = fresh()
	one.modules = ["teardown"]
	full_gun_stop(one)
	one.dismantle(0)
	check(near(float(RunModules.run_through(one, 100.0, {}).value), 106.0, 1e-9), "one = x1.06 on the shot")
	var not_full = fresh()
	not_full.modules = ["teardown"]
	not_full.shop = [{"slot": 0, "card": {"type": "weapon", "idx": 3}, "locked": false, "sold": false}]
	check(not not_full.can_dismantle(0), "gun places not full: no breaking up (as before)")
	var twin = RunState.new()
	twin.from_save(s.to_save())
	check(near(RunModules.grow(twin, "teardown"), RunModules.grow(s, "teardown"), 1e-12) and int(twin.mod_state.teardown.count) == 7, "its count and growth are in the save")
	check("teardown" in D.PERM_MULT, "it is one of the guarded growth multipliers")

# --- ① the reserve engine ---

func reserve() -> void:
	var s = fresh()
	s.modules = ["reserve"]
	for pair in [[25, .2], [60, .6], [80, .6], [9, 0.0]]:
		s.money = int(pair[0])
		check(near(RunModules.reserve_rate(s), float(pair[1])) and near(RunModules.fire_rate(s), 1.0 + float(pair[1])), "%d points: fire rate +%d%%" % [int(pair[0]), int(100 * float(pair[1]))])
	s.modules = ["reserve", "profit"]
	s.money = 47
	var spent0: int = int(s.stats.get("spent", 0))
	var g0: float = RunModules.grow(s, "profit")
	s.on_fight_start()
	check(s.money == 43 and s.last_tithe == 4, "a fight begins: 10%% of 47 taken, rounded down (%d left)" % s.money)
	check(int(s.stats.get("spent", 0)) == spent0 and RunModules.grow(s, "profit") == g0 and int(s.stats.get("lost", 0)) >= 4, "taken, not spent: the profit furnace does not grow")
	# with the swap chip: the two rates multiply
	var w = fresh()
	w.modules = ["reserve", "warhead", "swap"]
	w.money = 30
	check(near(RunModules.fire_rate(w), 1.3 * 1.16), "with the swap chip: (1 + 30%%) x (1 + 16%%) = %.3f" % RunModules.fire_rate(w))
	var sim = fight_sim(w)   # (the fight's start takes its 10%: the rate is read as it stands now)
	var t0: float = float(D.WEAPONS[0].interval)
	check(near(sim.shot_interval_raw(0), t0 / RunModules.fire_rate(w), 1e-6) and RunModules.fire_rate(w) > 1.16, "the gun's gap reads the same rate")
	# the cap applies to the reserve alone
	w.money = 200
	check(near(RunModules.fire_rate(w), 1.6 * 1.16), "the reserve's own cap (+60%%), then the swap's")

# --- ① the convert chip ---

func convert_chip() -> void:
	var s = fresh()
	s.modules = ["convert"]
	s.round_index = 1
	check(RunModules.convert_points(s, 3) == 3 and near(RunModules.grow(s, "convert"), 18.0), "in the quota: all three points turned (+18)")
	check(RunModules.convert_points(s, 1) == 1 and near(RunModules.convert_gain_now(s), 24.0), "24 of 30 this scale")
	check(RunModules.convert_points(s, 3) == 1 and near(RunModules.convert_gain_now(s), 30.0) and near(RunModules.grow(s, "convert"), 30.0), "the fight that crosses it: one turned, two paid")
	check(RunModules.convert_points(s, 3) == 0, "quota full: paid as ever")
	check(RunModules.display(s, "convert").now == "本尺度 30/30 · 累计 +30", "the face: %s" % RunModules.display(s, "convert").now)
	s.round_index = 2
	check(near(RunModules.convert_gain_now(s), 0.0) and RunModules.convert_points(s, 2) == 2 and near(RunModules.grow(s, "convert"), 42.0), "a new scale: the quota starts again, the total does not")
	check(near(float(RunModules.run_through(s, 10.0, {}).value), 52.0), "it is +42 on the shot")
	check("convert" in RunModules.ADDITIVE and D.GROWTH.get("convert", "") == "add", "an added chip: the swap chip can turn it, the snowball grows it")
	# the cash-out: the bounty split
	var c = fresh(11)
	c.modules = ["convert"]
	c.choose(int(c.choices()[0]))
	var m0: int = c.money
	c.fight_won(false, false, 3 * D.KILL_STEP + 4)   # 3 bounty points (TODO 505: KILL_STEP 12 -> 24)
	var lp: Dictionary = c.last_pay
	check(int(lp.bounty) == 3 and int(lp.converted) == 3 and c.money - m0 == int(lp.base) + int(lp.interest) + int(lp.get("tag_cash", 0)), "the cash-out: the three bounty points turned, not paid (%d)" % (c.money - m0))
	var twin = RunState.new()
	twin.from_save(c.to_save())
	check(near(RunModules.grow(twin, "convert"), RunModules.grow(c, "convert")) and int(twin.mod_state.convert.scale_idx) == int(c.mod_state.convert.scale_idx), "the quota and the total are in the save")

# --- ② the depot: the price shown is the price paid ---

func depot() -> void:
	for nb in 4:
		var s = fresh(30 + nb)
		s.modules = ["depot"]
		s.bodies = []
		for k in nb:
			s.bodies.append({"stage": 1, "slot": k, "level": 1})
		s.money = 99
		s.free_refresh = 0
		s.refresh_cost = 4
		var ok: bool = true
		for r in 3:
			var shown: int = s.refresh_price()
			var m0: int = s.money
			s.refresh_shop()
			ok = ok and (m0 - s.money == shown) and shown == maxi(1, 4 + r - nb)
		check(ok, "%d planetary guns: the price shown is the price paid, refresh after refresh" % nb)
		check(s.refresh_cost == 7, "...the base still rises by 1 a refresh")
	var f = fresh(40)
	f.modules = ["depot"]
	f.bodies = [{"stage": 1, "slot": 0, "level": 1}]
	f.money = 20
	f.free_refresh = 1
	check(f.refresh_price() == 0 and f.refresh_shop() and f.money == 20, "a free refresh first")
	var lo = fresh(41)
	lo.modules = ["depot"]
	lo.bodies = [{"stage": 1, "slot": 0, "level": 1}, {"stage": 1, "slot": 1, "level": 1}]
	lo.orders = ["reroll"]
	lo.refresh_cost = 1
	lo.free_refresh = 0
	check(lo.refresh_price() == 1, "never under 1 (the reroll order too)")
	var none = fresh(42)
	none.bodies = [{"stage": 1, "slot": 0, "level": 1}]
	none.refresh_cost = 3
	none.free_refresh = 0
	check(none.refresh_price() == 3, "no depot chip: no cut")

# --- ③ the swap chip ---

func swap() -> void:
	var s = fresh()
	s.modules = ["warhead", "swap"]
	var res: Dictionary = RunModules.run_through(s, 26.0, {})
	check(near(float(res.value), 26.0) and near(RunModules.fire_rate(s), 1.16), "warhead + swap: the shot loses its 16, the fire rate gains 16%")
	check(res.steps.size() == 1 and bool(res.steps[0].get("to_rate", false)), "the formula shows it turned")
	var pv: Array = RunModules.preview(s, 0)
	var ft: String = RunCard.formula_text(pv)
	check(ft.contains("射速 +16%") and ft.contains("→ 射速"), "the card's formula says it: %s" % ft.split("\n")[0])
	var sim = fight_sim(s)
	check(near(float(D.WEAPONS[0].interval) / sim.shot_interval_raw(0), RunModules.fire_rate(s), 1e-6), "the preview's rate == the gun's gap ratio")
	var r = fresh()
	r.modules = ["relay", "warhead", "swap"]
	check(near(float(RunModules.run_through(r, 26.0, {}).value), 42.0) and near(RunModules.fire_rate(r), 1.16), "relay, warhead, swap: the copy still +16, the warhead turned")
	var bad = fresh()
	bad.modules = ["warhead", "relay", "swap"]
	check(near(RunModules.fire_rate(bad), 1.0) and RunModules.display(bad, "swap").now == "左侧需安装加法芯片", "warhead, relay, swap: nothing turned")
	var cond = fresh()
	cond.modules = ["scope", "swap"]
	check(near(RunModules.fire_rate(cond), 1.0), "a conditional chip is not turned")
	var off = fresh()
	off.modules = ["warhead", "swap"]
	check(near(RunModules.fire_rate(off, ["warhead"]), 1.0) and near(float(RunModules.run_through(off, 26.0, {"off": ["warhead"]}).value), 26.0), "its left neighbour cut off: nothing turned")
	var big = fresh()
	big.modules = ["scrap", "swap"]
	big.mod_state["scrap"] = {"grow": 400.0, "count": 0, "sell": 0, "mark": ""}
	check(near(RunModules.fire_rate(big), 1.0 + D.SWAP_CAP), "+150% at most")
	var twin = RunState.new()
	twin.from_save(s.to_save())
	check(near(RunModules.fire_rate(twin), 1.16), "the order (and so the turn) is in the save")

# --- ③ the waiver at rung 0 ---

func waiver() -> void:
	var s = fresh()
	s.rule = "armor"
	s.rule_rolled_for = s.round_index
	var hp0: float = s.boss_mult()
	s.modules = ["waiver"]
	check(s.rules() == [""] and s.all_rules() == ["armor"] and s.waived() == "armor", "rung 0: its one rule cancelled")
	check(near(s.boss_mult(), hp0 * 1.3), "the colossus +30% health")
	check(s.counter_rule() == "", "no answering card for a cancelled rule")
	s.modules = []
	check(near(s.boss_mult(), hp0) and s.rules() == ["armor"], "not held: as ever")
	var none = fresh()
	none.rule = ""
	none.modules = ["waiver"]
	var b0: float = none.boss_mult()
	none.modules = []
	check(near(none.boss_mult(), b0), "no rule to cancel: no price")
	# rung 4 (two rules): the mark picks which; the switch itself comes with batch 3
	var t = fresh(5, "standard", 4)
	t.rule = "armor"
	t.rule2 = "tax"
	t.modules = ["waiver"]
	check(t.rules() == ["tax"], "two rules, no mark: the first cancelled")
	t.waiver_mark = "tax"
	check(t.rules() == ["armor"], "...the second when marked")
	var sim = fight_sim(s, true)
	var plain_hp: float = sim.boss_max_hp()
	s.modules = ["waiver"]
	var sim2 = fight_sim(s, true)
	check(near(sim2.boss_max_hp(), plain_hp * 1.3, 1e-6), "the fight's colossus: x1.3")

# --- ③ the pledge ---

func leak(sim, e: Dictionary) -> void:
	e.age = float(e.lifetime)
	sim.advance_step(1.0 / 60.0)

func pledge() -> void:
	var s = fresh(50)
	s.modules = ["pledge", "profit"]
	s.money = 20
	var sim = fight_sim(s, false, 6)
	var hp0: float = sim.health
	var spent0: int = int(s.stats.get("spent", 0))
	var g0: float = RunModules.grow(s, "profit")
	var e: Dictionary = sim.enemies[0]
	var whole: float = float(e.unit_hp) * float(e.initial_members)
	var others: Array = sim.enemies.filter(func(o): return o != e)
	var before: Array = others.map(func(o): return float(o.hp))
	leak(sim, e)
	check(s.money == 17, "a pledged leak: money -3 (not +3): %d" % s.money)
	check(near(sim.health, hp0), "...the core untouched")
	check(int(s.stats.get("spent", 0)) == spent0 and RunModules.grow(s, "profit") == g0, "...not spending: the profit furnace stays")
	sim.advance_step(1.0 / 60.0)
	var hit_ok: bool = true
	for k in others.size():
		var o: Dictionary = others[k]
		if not bool(o.dead):
			hit_ok = hit_ok and near(float(before[k]) - float(o.hp), whole * .25, 1e-3)
	check(hit_ok and others.size() > 0, "the counter-blow: every other threat takes 25%% of the leaked one's health (%.1f)" % (whole * .25))
	var e2: Dictionary = sim.enemies.filter(func(o): return not bool(o.dead))[0]
	sim.health = hp0
	leak(sim, e2)
	check(s.money == 17 and sim.health < hp0, "in its 1 s cooldown: the leak hurts as ever")
	check(sim.breach_damage(e2) > 0.0 and int(s.mod_state.pledge.count) == 1, "judged once: the same leak never pledges later")
	# money short: the rest off the core
	var p = fresh(51)
	p.modules = ["pledge"]
	p.money = 1
	var sp = fight_sim(p, false, 3)
	var h1: float = sp.health
	leak(sp, sp.enemies[0])
	check(p.money == 0 and near(h1 - sp.health, 2.0), "one point in hand: it is taken, the two short come off the core")
	# eight a fight
	var q = fresh(52)
	q.modules = ["pledge"]
	q.money = 99
	var sq = fight_sim(q, false, 12)
	for o in sq.enemies:
		o.unit_hp = 100.0
		o.hp = 1.0e9   # (the counter-blows never fell them: each leak needs its own threat)
	var n: int = 0
	for k in 12:
		var alive: Array = sq.enemies.filter(func(o): return not bool(o.dead))
		if alive.is_empty():
			break
		sq.pledge_ready = 0.0
		leak(sq, alive[0])
		n = int(q.mod_state.pledge.count)
	check(n == 8 and q.money == 99 - 24, "eight a fight (%d), then leaks hurt again" % n)
	q.on_fight_start()
	check(int(q.mod_state.pledge.count) == 0, "a new fight: the count starts again")
	# the colossus takes 2% at most
	var b = fresh(53)
	b.modules = ["pledge"]
	var sb = fight_sim(b, true)
	var boss: Dictionary = sb.boss_actor()
	var bh: float = float(boss.hp)
	sb.pledge_blow(sb.boss_max_hp())
	check(bh - float(boss.hp) <= .02 * sb.boss_max_hp() + 1e-6 and bh - float(boss.hp) > 0.0, "the colossus: 2%% of its health at most (%.4f)" % ((bh - float(boss.hp)) / sb.boss_max_hp()))

# --- the fleets ---

func fleets() -> void:
	var s = fresh(60, "slim")
	check(s.weapon_slots() == 1 and s.module_slots() == 7 and s.body_slots() == 2, "slim: 1 gun place, 7 chip slots, 2 planetary")
	check(s.modules == ["lone"] and s.money == D.START_MONEY, "slim: the lone gun fitted, 6 points")
	check(near(float(RunModules.effect(s, "lone", {}).v), 2.56), "the lone gun counts three places: x2.56")
	var offered: Dictionary = {}
	for k in 60:
		s.rng.seed = 900 + k
		s.round_index = k % 8
		s.rule_rolled_for = s.round_index
		s.open_round()
		if not s.order_offer.is_empty():
			offered[str(s.order_offer.id)] = true
	check(not offered.has("slot_gun") and offered.has("slot_chip"), "slim: no gun place order on offer (%s)" % str(offered.keys()))
	s.modules = ["lone", "warhead", "scope", "opener", "focus", "full", "chain"]
	check(s.needs_slot({"type": "module", "id": "echo"}), "seven chips: the eighth asks for a slot")
	var m = fresh(61, "market")
	check(m.money == 0 and m.free_refresh == 2, "market: 0 points, two free refreshes")
	m.money = 5
	m.refresh_shop()
	m.refresh_shop()
	check(m.money == 5 and m.free_refresh == 0, "...free")
	m.roll_shop()
	check(m.free_refresh == 2, "...two again at the next stop")
	for id in D.PACKS:
		check(m.pack_price(str(id)) == maxi(1, int(int(D.PACKS[id].price) / 2)), "market: the %s pack at half price (%d)" % [str(id), m.pack_price(str(id))])
	var st = fresh(62)
	check(st.weapon_slots() == 3 and st.module_slots() == 5 and st.money == D.START_MONEY and st.modules.is_empty(), "standard: as it always was")
	# the unlocks
	var r = fresh(63)
	r.stats.bosses_with = [{"round": 0, "weapons": [0], "modules": [], "bodies": 0}]
	check(RunProfile.fleet_met("slim", r), "slim opens: the city's colossus felled with one gun")
	r.stats.bosses_with = [{"round": 0, "weapons": [0, 4], "modules": [], "bodies": 0}]
	check(not RunProfile.fleet_met("slim", r), "...not with two")
	r.stats.refreshes = 8
	r.stats.scales_cleared = 1
	check(RunProfile.fleet_met("market", r), "market opens: 8 refreshes and a scale cleared")
	r.stats.refreshes = 7
	check(not RunProfile.fleet_met("market", r), "...not with 7")
	var c = fresh(64)
	c.money = 30
	c.free_refresh = 1
	c.refresh_shop()
	c.refresh_shop()
	check(int(c.stats.refreshes) == 2, "every refresh is counted, free or paid")
	RunProfile.use_memory({})
	var b = fresh(65)
	b.stats.bosses_with = [{"round": 0, "weapons": [0], "modules": [], "bodies": 0}]
	b.over = true
	var got: Dictionary = RunProfile.bank(b)
	check(got.fleets == ["slim"] and "slim" in RunProfile.fleets_open(), "banked: the slim fleet opens for good")
	check(not "celestial" in RunProfile.fleets_open(), "the celestial and snowball fleets wait for batch 2")
	var twin = RunState.new()
	twin.from_save(fresh(66, "market").to_save())
	check(twin.fleet == "market" and twin.pack_price("module") == maxi(1, int(int(D.PACKS.module.price) / 2)), "the fleet is in the save")
	RunProfile.use_memory({})

# --- the hand's two bonuses ---

func hand() -> void:
	var s = fresh(70)
	var sim = fight_sim(s, false, 10)
	var plain: float = sim.plain_hp()
	var e: Dictionary = sim.enemies[0]
	e.unit_hp = plain * 3.0
	e.hp = e.unit_hp
	e.initial_members = 1
	e.members = 1
	e.arch = "swarm"
	sim.priority_id = int(e.id)
	var m0: int = s.money
	sim.apply_damage(e, e.hp * 10.0, 1, 0)
	check(bool(e.dead) and s.money == m0 + 1 and sim.hand_cash == 1, "a picked big one shot down: +1 point")
	var e2: Dictionary = sim.enemies.filter(func(o): return not bool(o.dead))[0]
	e2.unit_hp = plain * 3.0
	e2.hp = e2.unit_hp
	sim.priority_id = int(e2.id)
	sim.apply_damage(e2, e2.hp * 10.0, 1, 0)
	check(s.money == m0 + 1, "within 5 s: no second point")
	var small: Dictionary = sim.enemies.filter(func(o): return not bool(o.dead))[0]
	small.unit_hp = plain * 2.0
	small.hp = small.unit_hp
	small.initial_members = 1
	sim.priority_id = int(small.id)
	sim.hand_cash_ready = 0.0
	sim.apply_damage(small, small.hp * 10.0, 1, 0)
	check(s.money == m0 + 1, "under 2.5x a plain one: nothing")
	var unpicked: Dictionary = sim.enemies.filter(func(o): return not bool(o.dead))[0]
	unpicked.unit_hp = plain * 3.0
	unpicked.hp = unpicked.unit_hp
	sim.priority_id = -1
	sim.apply_damage(unpicked, unpicked.hp * 10.0, 1, 0)
	check(s.money == m0 + 1, "not picked: nothing")
	# four a fight
	for k in 6:
		var alive: Array = sim.enemies.filter(func(o): return not bool(o.dead))
		if alive.is_empty():
			sim.spawn_enemy(1)
			alive = sim.enemies.filter(func(o): return not bool(o.dead))
		var t: Dictionary = alive[0]
		t.unit_hp = plain * 3.0
		t.hp = t.unit_hp
		t.initial_members = 1
		sim.priority_id = int(t.id)
		sim.hand_cash_ready = 0.0
		sim.apply_damage(t, t.hp * 10.0, 1, 0)
	check(sim.hand_cash == 4 and s.money == m0 + 4, "four points a fight at most (%d)" % sim.hand_cash)
	# the crack
	var s2 = fresh(71)
	var c = fight_sim(s2, false, 6)
	var a: Dictionary = c.enemies[0]
	a.arch = "armored"
	var close: Dictionary = c.enemies[1]
	var far: Dictionary = c.enemies[2]
	close.pos = Vector2(a.pos) + Vector2(40, 0)
	far.pos = Vector2(a.pos) + Vector2(400, 0)
	c.priority_id = int(a.id)
	c.apply_damage(a, a.hp * 100.0, 1, 0)
	check(float(close.get("crack_until", -1.0)) > c.elapsed and float(far.get("crack_until", -1.0)) < c.elapsed, "a picked armoured one shot down: the ones within 90 cracked, not the far")
	check(near(float(close.crack_until) - c.elapsed, 4.0, 1e-6), "...for 4 s")
	close.hp = 1.0e9
	close.unit_hp = 1.0e9
	var h0: float = float(close.hp)
	c.apply_damage(close, 100.0, 1, 0)
	check(near(h0 - float(close.hp), 125.0, 1e-6), "a cracked one takes +25%")
	check(int(s2.stats.get("hand_cracks", 0)) == 1, "counted for the run")
	var boss_run = fresh(72)
	var bs = fight_sim(boss_run, true)
	var boss: Dictionary = bs.boss_actor()
	bs.priority_id = int(boss.id)
	var mb: int = boss_run.money
	bs.hand_check(boss)
	check(boss_run.money == mb and not bs.hand_big(boss), "the colossus is never the hand's big one")

# --- the 出征准备 page ---

func prep_page() -> void:
	RunProfile.use_memory({})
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
	check(game.phase == "map" and game.run.fleet == "standard", "only the standard fleet open: straight to the chart, no page")
	main.close_expedition()
	for i in 10:
		await process_frame
	RunProfile.use_memory({"fleets": ["standard", "slim"]})
	main.show_title()
	for i in 10:
		await process_frame
	main.open_expedition()
	for i in 10:
		await process_frame
	game = main.expedition.get_child(0)
	check(game.phase == "prep", "two fleets open: the 出征准备 page first (%s)" % game.phase)
	game.prep_fleet = "slim"
	game.depart()
	for i in 5:
		await process_frame
	check(game.phase == "map" and game.run.fleet == "slim" and game.run.weapon_slots() == 1, "出发: the run sets out with the slim fleet")
	check(str(RunProfile.data.last.fleet) == "slim", "the choice is remembered")
	main.close_expedition()
	for i in 5:
		await process_frame
	main.queue_free()
	RunProfile.use_memory({})
