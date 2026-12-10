extends SceneTree
# TODO 480 batch 2 (design/远征长线内容.md v3.1, 9.2): the planetary guns' kinds, the same-kind pick at the
# jump, the old planetary gun on the shelf, the third socket; the lineage, kin and charge chips; the
# celestial and snowball fleets (A=1: the snowball's bump breaks the teardown's and the convert chip's own
# caps, x2.19 and +478). Headless; the save and the profile live in memory.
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
	print("RUN480C ", "ok " if ok else "FAIL ", what)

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

func body(st: int, sl: int) -> Dictionary:
	return {"stage": st, "slot": sl, "level": 1}

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	kinds()
	same_kind()
	old_goods()
	third_socket()
	lineage()
	kin()
	charge()
	celestial()
	snowball()
	unlocks()
	print("RUN480C failures=", failures)
	quit(1 if failures > 0 else 0)

# --- the kinds ---

func kinds() -> void:
	var all: Array = []
	for s in range(1, D.BODY_PICK.size()):
		for k in D.BODY_PICK[s]:
			all.append("%d:%d" % [s, int(k)])
	check(all.size() == 33 and all.all(func(key): return D.BODY_CAT.has(key)), "33 planetary guns, every one has a kind")
	var count: Dictionary = {}
	for key in all:
		count[D.BODY_CAT[key]] = int(count.get(D.BODY_CAT[key], 0)) + 1
	check(count == {"rock": 5, "giant": 6, "made": 4, "star": 6, "dense": 4, "galaxy": 4, "cosmos": 4}, "seven kinds: 5 / 6 / 4 / 6 / 4 / 4 / 4 (%s)" % str(count))

# --- the jump's three: one of a kind held ---

func same_kind() -> void:
	var ok: bool = true
	var tried: int = 0
	for k in 60:
		var s = fresh(100 + k)
		s.bodies = [body(1, 1)]   # a made one (the space station)
		s.round_index = 4          # outer planets 2, made 2
		s.rng.seed = 500 + k
		var pick: Array = s.leap_bodies()
		tried += 1
		ok = ok and pick.size() == 3 and pick.any(func(c): return RunModules.body_kind(int(c.stage), int(c.slot)) == "made")
	check(ok, "a made gun held: every one of %d picks at the scale with made ones offers one" % tried)
	var s2 = fresh(9)
	s2.bodies = [body(1, 1)]
	s2.round_index = 5   # all stars: none of the kind held
	var p2: Array = s2.leap_bodies()
	check(p2.size() == 3 and not p2.any(func(c): return RunModules.body_kind(int(c.stage), int(c.slot)) == "made"), "a scale with none of the kind: no guarantee, three as drawn")
	var s3 = fresh(10)
	s3.round_index = 1
	check(s3.leap_bodies().size() == 3, "the first jump (nothing held): as before")

# --- the old planetary gun on the shelf ---

func old_goods() -> void:
	var s = fresh(77)
	s.round_index = 3
	s.bodies = [body(1, 0)]
	var hits: int = 0
	var ok: bool = true
	for k in 1000:
		s.roll_shop()
		for x in s.shop:
			if bool(x.card.get("old", false)):
				hits += 1
				ok = ok and int(x.card.stage) >= 1 and int(x.card.stage) <= 3 and s.body_level(int(x.card.stage), int(x.card.slot)) == 0
				ok = ok and s.card_price(x.card) == int(D.BODY_PRICE[3])
	check(hits >= 90 and hits <= 150, "1000 stops: an old planetary gun at %d (about 12%%)" % hits)
	check(ok, "...from scale 1 to this one, never one held, at this scale's price")
	var city = fresh(78)
	var n0: int = 0
	for k in 300:
		city.roll_shop()
		n0 += city.shop.filter(func(x): return bool(x.card.get("old", false))).size()
	check(n0 == 0, "never in the city")
	var full = fresh(79)
	full.round_index = 3
	full.bodies = [body(1, 0), body(2, 0)]
	full.money = 99
	var card: Dictionary = {"type": "body", "stage": 1, "slot": 1, "old": true}
	full.shop = [{"slot": 0, "card": card, "locked": false, "sold": false}]
	check(full.needs_slot(card) and full.still_valid(card) and not full.buy(0) and full.buy(0, 0), "sockets full: it asks which to replace, then takes its place")
	check(full.body_level(1, 1) == 1 and full.bodies.size() == 2, "...the old one bought, the replaced one gone")

# --- the third socket ---

func third_socket() -> void:
	var seen: Dictionary = {}
	var city_body: bool = false
	for k in 400:
		var s = fresh(200 + k)
		s.round_index = k % 6
		s.rule_rolled_for = s.round_index
		s.open_round()
		if not s.order_offer.is_empty():
			var id: String = str(s.order_offer.id)
			seen[id] = int(seen.get(id, 0)) + 1
			if id == "slot_body" and s.round_index == 0:
				city_body = true
	check(seen.has("slot_body") and not city_body, "the socket order is on offer past the city (%d times), never in it" % int(seen.get("slot_body", 0)))
	check(int(seen.get("slot_body", 0)) < int(seen.get("slot_gun", 0)), "...rarer than the gun place (%d < %d)" % [int(seen.get("slot_body", 0)), int(seen.get("slot_gun", 0))])
	var b = fresh(300)
	b.round_index = 2
	b.money = 50
	b.order_offer = {"id": "slot_body", "sold": false}
	check(b.buy_order() and b.body_slots() == 3 and b.money == 38, "bought (12): three sockets")
	var again: bool = false
	for k in 50:
		b.rng.seed = 900 + k
		b.open_round()
		again = again or str(b.order_offer.get("id", "")) == "slot_body"
	check(not again, "once a run: not on offer again")
	b.bodies = [body(1, 0), body(2, 0)]
	check(not b.needs_slot({"type": "body", "stage": 2, "slot": 1}), "two held of three: the third goes in free")
	var twin = RunState.new()
	twin.from_save(b.to_save())
	check(twin.body_slots() == 3, "the third socket is in the save")

# --- the lineage chip ---

func lineage_with(kinds_bodies: Array, mods: Array = ["lineage"]):
	var s = fresh(400)
	s.modules = mods
	s.bodies = kinds_bodies
	return s

func lineage() -> void:
	var rock = lineage_with([body(1, 0)])
	check(near(float(RunModules.run_through(rock, 10.0, {}).value), 30.0), "rock: +20 a shot")
	var star = lineage_with([body(5, 0)])
	check(near(float(RunModules.run_through(star, 10.0, {}).value), 12.5), "star: x1.25")
	var dense = lineage_with([body(6, 1)])
	check(near(float(RunModules.run_through(dense, 10.0, {}).value), 10.0) and near(float(RunModules.run_through(dense, 10.0, {"boss": true}).value), 12.5), "dense: x1.25 on the colossus only")
	var cosmos = lineage_with([body(8, 0)])
	check(near(float(RunModules.run_through(cosmos, 10.0, {"lineage_first": true}).value), 20.0) and near(float(RunModules.run_through(cosmos, 10.0, {}).value), 10.0), "cosmos: x2 on a gun's first shots")
	var giant = lineage_with([body(3, 0)])
	check(near(RunModules.fire_rate(giant), 1.2), "outer planets: fire rate +20%")
	var made = lineage_with([body(1, 1)], ["lineage", "dash"])
	var sim = fight_sim(made)
	sim.cast_run_skill("dash")
	check(near(float(sim.run_cd.dash), float(D.SKILL_COOLDOWN.dash) * .75), "made: the active skills' cooldown -25%")
	var gal = lineage_with([body(6, 3)])
	var sg = fight_sim(gal)
	var plain = fight_sim(fresh(401))
	check(near(sg.blast_area_bonus() - plain.blast_area_bonus(), .3), "galaxy: a kill's blast +30% further")
	var two = lineage_with([body(1, 0), body(2, 0)])
	check(near(float(RunModules.run_through(two, 10.0, {}).value), 30.0), "two of a kind count once")
	var three = lineage_with([body(1, 0), body(5, 0), body(8, 0)])
	three.orders = ["slot_body"]
	check(near(float(RunModules.run_through(three, 10.0, {"lineage_first": true}).value), 75.0), "three sockets, three kinds: (10 + 20) x1.25 x2 = 75")
	var a = lineage_with([body(1, 0)], ["full", "lineage"])
	var b = lineage_with([body(1, 0)], ["lineage", "full"])
	check(not near(float(RunModules.run_through(a, 10.0, {}).value), float(RunModules.run_through(b, 10.0, {}).value)), "the rock's +20 before or after a multiplier: not the same (the strip's order)")
	var pv: Array = RunModules.preview(three, 0)
	check(pv.any(func(st): return str(st.id) == "lineage" and bool(st.get("cond", false))), "the card's formula marks the cosmos step as a condition")
	check(RunModules.display(three, "lineage").now == "3 类", "the face: the kinds held")
	var none = lineage_with([])
	check(near(float(RunModules.run_through(none, 10.0, {}).value), 10.0) and near(RunModules.fire_rate(none), 1.0), "no planetary gun: nothing")

# --- the kin chip ---

func kin() -> void:
	var cases: Array = [[[], 1.0], [[body(1, 0)], 1.0], [[body(1, 0), body(1, 1)], 1.15], [[body(1, 0), body(2, 0)], 1.6]]
	for c in cases:
		var s = fresh(500)
		s.modules = ["kin"]
		s.bodies = c[0]
		check(near(float(RunModules.run_through(s, 10.0, {}).value), 10.0 * float(c[1])), "%d held (%s): x%.2f" % [c[0].size(), str(RunModules.body_kinds(s)), float(c[1])])
	var t = fresh(501)
	t.modules = ["kin"]
	t.orders = ["slot_body"]
	t.bodies = [body(1, 0), body(2, 0), body(2, 1)]
	check(near(RunModules.kin_mult(t), 2.2), "three of a kind (three sockets): x2.2")
	t.bodies = [body(1, 0), body(2, 0), body(3, 0)]
	check(near(RunModules.kin_mult(t), 1.6), "two of a kind and one other: x1.6")

# --- the charge chip ---

func charge() -> void:
	# left of it the opener: back towards 3
	var s = fresh(600)
	s.modules = ["opener", "charge"]
	s.bodies = [body(1, 0)]
	var sim = fight_sim(s)
	for g in sim.opener_left:
		sim.opener_left[g] = 0
	sim.charge_on_body()
	sim.charge_on_body()
	check(sim.opener_left.values().all(func(v): return int(v) == 2), "left of it the opener: two attacks, two first shots back")
	sim.charge_on_body()
	sim.charge_on_body()   # (four in this second)
	sim.charge_on_body()   # (a fifth: over the rate)
	check(sim.opener_left.values().all(func(v): return int(v) == 3), "...never past 3")
	check(sim.charge_times.size() == 4, "at most 4 a second")
	sim.elapsed += 1.1
	sim.charge_on_body()
	check(sim.charge_times.size() == 1, "...the next second counts again")
	# the echo: up to its mark, no further
	var e = fresh(601)
	e.modules = ["echo", "charge"]
	var se = fight_sim(e)
	for k in 9:
		se.elapsed += .3
		se.charge_on_body()
	var mark: int = RunModules.echo_every(e)
	check(se.echo_count.values().all(func(v): return int(v) == mark), "left of it the echo: up to its mark (%d), not past" % mark)
	# its own stacks
	var f = fresh(602)
	f.modules = ["warhead", "charge"]
	var sf = fight_sim(f)
	for k in 6:
		sf.elapsed += .3
		sf.charge_on_body()
	check(int(f.mod_state.charge.stacks) == 4, "nothing to count on its left: its own stacks, 4 at most")
	var tgt: Dictionary = sf.target_for_weapon()
	sf.fire_one(0, tgt)
	check(int(f.mod_state.charge.stacks) == 3 and near(float(sf.shot_mult.get(0, 0.0)) * sf.base_shot(0), (sf.base_shot(0) + D.WARHEAD) * 1.15, 1e-6), "the next shot x1.15, a stack spent")
	f.on_fight_start()
	check(int(f.mod_state.charge.stacks) == 0, "a new fight: the stacks gone")
	f.modules = ["charge", "opener"]
	check(str(RunModules.plan(f).get("charge_left", "")) == "", "moved: its left is what it feeds")
	check(RunModules.display(s, "charge").now == "→ 首发", "the face says what it feeds")

# --- the celestial fleet ---

func celestial() -> void:
	var s = fresh(700, "celestial")
	check(s.bodies.size() == 1 and int(s.bodies[0].stage) == 1 and int(s.bodies[0].slot) in D.body_slots(1), "one of the first scale's planetary guns from the start (%s)" % str(s.bodies))
	check(s.money == D.START_MONEY, "6 points, no extra")
	var up: Dictionary = {"type": "upgrade", "idx": 0}
	var st = fresh(700)
	check(s.card_price(up) == 2 * st.card_price(up), "the guns' upgrades cost twice")
	var sim = fight_sim(s, false, 0)
	check(sim.body_reach() == 1, "in the city its gun is within reach")
	var t: float = 0.0
	while t < 10.0 and not sim.support_told:
		sim.advance_step(1.0 / 60.0)
		t += 1.0 / 60.0
	check(sim.support_told, "the city's first fight: it fires within 10 s (%.1f s)" % t)
	var plain = fight_sim(fresh(701), false, 0)
	check(plain.body_reach() == 0, "the other fleets: as before")
	var twin = RunState.new()
	twin.from_save(s.to_save())
	check(twin.fleet == "celestial" and twin.bodies.size() == 1, "in the save")

# --- the snowball fleet ---

func snowball() -> void:
	var s = fresh(800, "snowball")
	check(s.modules == ["scrap"] and near(RunModules.grow(s, "scrap"), 20.0), "the scrap armour fitted, +20")
	var st = fresh(800)
	var card: Dictionary = {"type": "module", "id": "breeder"}
	check(near(s.card_weight(card), 2.0 * st.card_weight(card)) and near(s.card_weight({"type": "module", "id": "warhead"}), st.card_weight({"type": "module", "id": "warhead"})), "growth chips twice as likely, the others not")
	var b: Dictionary = {"kind": "small", "step": 0}
	check(near(s.enemy_mult(b), 1.3 * st.enemy_mult(b)), "its first fights' threats +30%")
	s.stats.fights = 3
	check(near(s.enemy_mult(b), st.enemy_mult(b)), "...not from the fourth")
	s.modules = ["scrap", "breeder", "streak", "teardown", "convert", "profit", "warhead"]
	s.mod_state["breeder"] = {"grow": .5, "count": 0, "sell": 0, "mark": ""}
	s.mod_state["streak"] = {"grow": 1.36, "count": 0, "sell": 0, "mark": ""}
	s.mod_state["teardown"] = {"grow": .2, "count": 3, "sell": 0, "mark": ""}
	s.mod_state["convert"] = {"grow": 30.0, "count": 0, "sell": 0, "mark": "", "scale_idx": 0, "scale_gain": 30.0}
	s.mod_state["profit"] = {"grow": .4, "count": 0, "sell": 0, "mark": ""}
	var n: int = s.on_scale_cleared()
	check(n == 6, "a scale cleared: six growth chips bumped (%d)" % n)
	check(near(RunModules.grow(s, "scrap"), 22.0) and near(RunModules.grow(s, "convert"), 33.0), "added: x1.1 (+20 -> +22, +30 -> +33)")
	check(near(RunModules.grow(s, "breeder"), .55) and near(RunModules.grow(s, "teardown"), .22), "a multiplier's bonus part x1.1 (x1.5 -> x1.55)")
	check(near(RunModules.grow(s, "streak"), D.STREAK_MAX), "the streak keeps its top")
	check(near(RunModules.grow(s, "profit"), .44), "the fire rate x1.1")
	check(int(s.mod_state.teardown.count) == 3 and near(float(s.mod_state.convert.scale_gain), 30.0), "the teardown's count and the convert chip's quota stay")
	s.modules.erase("profit")
	s.on_scale_cleared()
	check(near(RunModules.grow(s, "profit"), .44), "a chip sold is bumped no more")
	# A=1: the caps of the chips themselves are passed
	var t = fresh(801, "snowball")
	t.modules = ["teardown"]
	t.mod_state["teardown"] = {"grow": pow(1.06, 7) - 1.0, "count": 7, "sell": 0, "mark": ""}
	for k in 9:
		t.on_scale_cleared()
	check(absf((1.0 + RunModules.grow(t, "teardown")) - 2.19) < .01, "the teardown full (x1.5036), nine scales cleared: x%.3f (x2.19)" % (1.0 + RunModules.grow(t, "teardown")))
	var c = fresh(802, "snowball")
	c.modules = ["convert"]
	for sc in 10:
		c.round_index = sc
		RunModules.convert_points(c, 3)
		RunModules.convert_points(c, 3)
		if sc < 9:
			c.on_scale_cleared()
	check(absf(RunModules.grow(c, "convert") - 478.0) < 1.0, "the convert chip, 30 a scale, ten scales: +%.0f (+478)" % RunModules.grow(c, "convert"))
	var other = fresh(803)
	other.modules = ["scrap"]
	other.mod_state["scrap"] = {"grow": 20.0, "count": 0, "sell": 0, "mark": ""}
	check(other.on_scale_cleared() == 0 and near(RunModules.grow(other, "scrap"), 20.0), "other fleets: no bump")
	# the cash-out says it
	var w = fresh(804, "snowball")
	w.step = D.PATH_LAYERS.size()
	w.chosen = w.path.size() - 1
	w.fight_won(true, false, 0)
	check(int(w.last_pay.get("snowball", 0)) == 1, "the colossus felled: the cash-out counts the chips bumped")

# --- the unlocks ---

func unlocks() -> void:
	var r = fresh(900)
	r.stats.bosses_with = [{"round": 1, "weapons": [0], "modules": [], "bodies": 1}]
	check(RunProfile.fleet_met("celestial", r), "celestial opens: Earth orbit's colossus felled with a planetary gun")
	r.stats.bosses_with = [{"round": 1, "weapons": [0], "modules": [], "bodies": 0}]
	check(not RunProfile.fleet_met("celestial", r), "...not without")
	var g = fresh(901)
	g.modules = ["scrap", "breeder", "streak"]
	g.choose(int(g.choices()[0]))
	g.fight_won(true, false, 0)
	g.stats.scales_cleared = 1
	check(int(g.stats.grow_max) == 3 and RunProfile.fleet_met("snowball", g), "snowball opens: three growth chips at once and a scale cleared")
	RunProfile.use_memory({"fleets": ["standard", "slim", "market", "celestial", "snowball"]})
	check(RunProfile.fleets_open().size() == 5, "all five can be picked")
	RunProfile.use_memory({})
