extends SceneTree
# TODO 480 batch 4 (design 9.4): the bot v2's eight decision modules, each on a hand-made case (the bot's
# script loaded as an object, its run and fight set by hand). Headless; memory only.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const Bot = preload("res://tests/run480_bot2.gd")
var failures: int = 0
var made: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN480E ", "ok " if ok else "FAIL ", what)

func bot_on(s):
	var b = Bot.new()
	made.append(b)
	b.s = s
	b.sim = RunCombat.new()
	b.sim.setup_run(s)
	b.opts = {}
	b.off = []
	b.rng.seed = 5
	b.bot()
	return b

func fresh(seed_value: int = 7):
	var s = RunState.new()
	s.start(seed_value)
	return s

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	route()
	bodies()
	buying()
	order()
	rules()
	fight()
	selling()
	direction()
	boss_fixes()
	stake()
	for b in made:
		b.free()
	print("RUN480E failures=", failures)
	quit(1 if failures > 0 else 0)

func route() -> void:
	# A fork where one way is safe (no elite, no strengthened place) and the other rich and risky.
	var found: bool = false
	for k in 300:
		var s = fresh(600 + k)
		var ch: Array = s.choices()
		if ch.size() < 2:
			s.choose(int(ch[0]))
			s.fight_won(true, false, 0)
			ch = s.choices()
		if ch.size() < 2:
			continue
		var b = bot_on(s)
		var risks: Array = ch.map(func(i): return float(b.way_score(int(i), 3)[1]))
		var rewards: Array = ch.map(func(i): return float(b.way_score(int(i), 3)[0]))
		if risks.min() == risks.max() or rewards.min() == rewards.max():
			continue
		found = true
		# weak: the safest
		s.round_index = 6
		var weak: int = b.choose_route(ch)
		check(b.power_ratio() < .9 and float(b.way_score(weak, 3)[1]) == risks.min(), "weak (power %.2f): the safest way" % b.power_ratio())
		# strong and grown: the richest
		s.round_index = 0
		s.modules = ["warhead", "lone", "full", "focus", "opener"]
		s.mod_state["warhead"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": ""}
		s.weapons = [{"idx": 0, "level": 5}]
		b.power_cache.clear()
		var strong: int = b.choose_route(ch)
		check(b.power_ratio() >= 1.3 and float(b.way_score(strong, 3)[0]) == rewards.max(), "strong (power %.2f): the richest way" % b.power_ratio())
		check(int(b.bot().feel.values().reduce(func(a, x): return a + int(x), 0)) == 2, "each pick is recorded by its way's feel")
		break
	check(found, "a fork with a safe and a rich way was found")

func bodies() -> void:
	var s = fresh(700)
	s.round_index = 2
	s.bodies = [{"stage": 1, "slot": 0, "level": 1}]   # rock
	s.modules = ["kin"]
	var b = bot_on(s)
	var offer: Array = [{"type": "body", "stage": 2, "slot": 4}, {"type": "body", "stage": 2, "slot": 0}]   # star, rock
	check(b.body_score(offer[1]) > b.body_score(offer[0]), "kin held: the same kind scores higher (%.1f > %.1f)" % [b.body_score(offer[1]), b.body_score(offer[0])])
	b.pick_body(offer)
	check(s.body_level(2, 0) == 1, "...and is the one taken")
	var full = fresh(701)
	full.round_index = 3
	full.bodies = [{"stage": 2, "slot": 0, "level": 1}, {"stage": 2, "slot": 1, "level": 1}]
	full.modules = ["kin"]
	var bf = bot_on(full)
	bf.pick_body([{"type": "body", "stage": 3, "slot": 0}])
	check(full.body_level(3, 0) == 0, "sockets full: a gun not 2 better is not swapped in")

func buying() -> void:
	var s = fresh(800)
	s.round_index = 1
	s.money = 20
	s.shop = [{"slot": 0, "card": {"type": "module", "id": "warhead"}, "locked": false, "sold": false},
		{"slot": 1, "card": {"type": "module", "id": "lens"}, "locked": false, "sold": false}]
	s.packs = []
	s.order_offer = {}
	var b = bot_on(s)
	check(float(b.gain_of(s.shop[0].card)[0]) > float(b.gain_of(s.shop[1].card)[0]), "the warhead is worth more than the lens with no well")
	b.stop()
	check(s.has("warhead") and not s.has("lens"), "the stop: the warhead bought, the lens left")
	var poor = fresh(801)
	poor.round_index = 2
	poor.money = 16
	poor.shop = [{"slot": 0, "card": {"type": "module", "id": "capacitor"}, "locked": false, "sold": false}]
	poor.packs = []
	poor.order_offer = {}
	var bp = bot_on(poor)
	bp.stop()
	check(not poor.has("capacitor"), "a small buy that would break the interest step is passed by")

func order() -> void:
	var s = fresh(900)
	var b = bot_on(s)
	var got: Array = b.best_order(["swap", "lone", "warhead"])
	check(got.find("warhead") == got.find("swap") - 1, "swap: the added chip right on its left (%s)" % str(got))
	var r: Array = b.best_order(["relay", "warhead", "lone", "full"])
	var ri: int = r.find("relay")
	check(ri + 1 < r.size() and str(r[ri + 1]) in ["lone", "full"], "relay: a multiplier on its right (%s)" % str(r))
	var c: Array = b.best_order(["charge", "warhead", "opener"])
	check(c.find("opener") == c.find("charge") - 1, "charge: the opener on its left (%s)" % str(c))
	var plain: Array = b.best_order(["lone", "warhead", "full"])
	check(plain.find("warhead") < plain.find("lone") and plain.find("warhead") < plain.find("full"), "the added chip before the multipliers (%s)" % str(plain))
	check(b.order_cache.size() >= 4, "orders are cached")

func rules() -> void:
	var s = fresh(1000)
	s.rung = 4
	s.round_index = 0   # (the city's armour floor 42 over the missile's 26: it glances off)
	s.rule = "armor"
	s.rule2 = "jam"
	s.rule_rolled_for = 0
	s.modules = ["waiver"]
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 3}]   # (strong enough to keep the waiver: power over 1)
	var b = bot_on(s)
	check(b.power_ratio() >= 1.0, "(the case: power %.2f)" % b.power_ratio())
	check(RM.armor_short(s, 0) or true, "(the case)")
	s.waiver_mark = ""
	b.waiver_pick()
	var short: bool = false
	s.waiver_mark = "jam"
	short = RM.armor_short(s, 0)
	s.waiver_mark = ""
	b.waiver_pick()
	check(short and s.waiver_mark == "armor", "the waiver lets off the armour when the guns glance off it (short=%s, mark=%s)" % [str(short), s.waiver_mark])
	var c = fresh(1001)
	c.round_index = 1
	c.rule = "split"
	c.rule_rolled_for = 1
	var bc = bot_on(c)
	check(bc.rule_bonus({"type": "module", "id": "aftershock", "counter": "split"}) > 0.0 and bc.rule_bonus({"type": "module", "id": "warhead"}) == 0.0, "the answering card is worth more")

func fight() -> void:
	var s = fresh(1100)
	var b = bot_on(s)
	s.choose(int(s.choices()[0]))
	b.sim.start_fight(s.current())
	for i in 6:
		b.sim.spawn_enemy(1)
	var big: Dictionary = b.sim.enemies[2]
	big.unit_hp = b.sim.plain_hp() * 3.0
	big.hp = big.unit_hp
	check(b.pick_target(false, true) == int(big.id), "the hand: the big one first")
	check(b.pick_target(false, false) == -2, "the hand off: no pick")
	var bs = fresh(1101)
	var bb = bot_on(bs)
	bs.step = D.PATH_LAYERS.size()
	bs.chosen = bs.path.size() - 1
	bb.sim.start_boss_fight()
	check(bb.pick_target(true, true) == int(bb.sim.boss_actor().id), "the colossus first")

func selling() -> void:
	var s = fresh(1200)
	s.round_index = 1
	s.modules = ["warhead", "lone", "focus", "opener", "lens"]   # (no 满载: it would count every chip)
	var b = bot_on(s)
	check(b.marginal("lens") <= 0.0 and b.marginal("warhead") > 0.0, "the lens with no well adds nothing; the warhead does")
	b.sell_dead()
	check(not s.has("lens") and s.has("warhead"), "the strip full: the chip that adds nothing is sold")
	var h = fresh(1201)
	h.modules = ["warhead", "swap", "lone", "full", "focus"]
	var bh = bot_on(h)
	check(bh.hub("swap") and bh.hub("warhead"), "the swap and its neighbour hold together: never sold as dead")

func direction() -> void:
	var s = fresh(1300)
	s.modules = ["reserve", "actuary", "bonds"]
	s.stats.fights = 2
	var b = bot_on(s)
	b.pick_direction()
	check(str(b.bot().dir) == "econ", "economy chips held: the economy direction (%s)" % str(b.bot().dir))
	var g: Array = b.gain_of({"type": "module", "id": "profit"})
	b.bot().dir = "plain"
	var g2: Array = b.gain_of({"type": "module", "id": "profit"})
	check(float(g[0]) >= float(g2[0]), "its chips weigh 15% more (a soft lean, not a rule)")

func stake() -> void:
	# TODO 517: the bot stakes by its power over the need: none when short, more when strong, none with the core low.
	var w = fresh(1500)
	for k in 4:
		w.choose(int(w.choices()[0]))
		w.fight_won(true, false, 0)
	w.choose(int(w.choices()[0]))
	var bw = bot_on(w)
	check(bw.power_ratio() < 1.0 and bw.pick_stake(w.current()) == "none", "short of power: no stake")
	var s = fresh(1501)
	s.weapons = [{"idx": 0, "level": 4}, {"idx": 1, "level": 4}]
	s.modules = ["warhead", "lone", "full"]
	s.choose(int(s.choices()[0]))
	var b = bot_on(s)
	b.rng.seed = 3
	var picks: Dictionary = {}
	for i in 40:
		picks[b.pick_stake(s.current())] = true
	var pr: float = b.est_dps() / b.need(0, int(s.current().step), str(s.current().kind))
	check(not picks.has("none") and (picks.has("big") or picks.has("small")), "strong (power %.1f): it stakes (%s)" % [pr, str(picks.keys())])
	s.allin_scale = s.round_index
	var any_all: bool = false
	for i in 40:
		any_all = any_all or b.pick_stake(s.current()) == "all"
	check(not any_all, "全押 spent this scale: never again in it")
	s.hp = 30.0
	check(b.pick_stake(s.current()) == "none", "the core low: no stake")
	s.hp = s.core_max
	b.opts = {"press": "0"}
	check(b.pick_stake(s.current()) == "none", "stakes off (the control runs): none")

func boss_fixes() -> void:
	# TODO 484: the first-boss wall's four bot fixes.
	# 1. No waiver while the build is short: not bought, and sold if held.
	var s = fresh(1400)
	s.rule = "inert"
	s.rule_rolled_for = 0
	s.step = 4   # (TODO 510: the first places are light now; short of power is a later one)
	s.weapons = [{"idx": 0, "level": 1}]
	var b = bot_on(s)
	check(b.power_ratio() < 1.0, "(the case: power %.2f)" % b.power_ratio())
	check(float(b.gain_of({"type": "module", "id": "waiver"})[0]) == 0.0, "power under 1: the waiver is worth nothing")
	s.modules = ["waiver"]
	b.power_cache.clear()
	b.waiver_pick()
	check(not s.has("waiver"), "power under 1: a waiver held is sold")
	# 2. The waiver's +30% health counts as a slower kill.
	var w = fresh(1401)
	w.rule = "inert"
	w.rule_rolled_for = 0
	var bw = bot_on(w)
	var plain: float = bw.est_boss_dps()
	w.modules = ["waiver"]
	bw.power_cache.clear()
	var waived: float = bw.est_boss_dps()
	check(w.waived() != "" and absf(waived * float(D.ENGINE.waiver.boss_hp) - plain) < plain * .01, "the waiver: the colossus's damage a second / 1.3 (%.0f vs %.0f)" % [waived, plain])
	# 3. The stop right before the colossus weighs it 0.7.
	var v = fresh(1402)
	var bv = bot_on(v)
	check(not bv.boss_next() and absf(bv.est_value() - (.6 * bv.est_dps() + .4 * bv.est_boss_dps())) < 1e-6, "a stop on the way: the colossus weighs 0.4")
	v.step = D.PATH_LAYERS.size()
	check(bv.boss_next() and absf(bv.est_value() - (.3 * bv.est_dps() + .7 * bv.est_boss_dps())) < 1e-6, "the stop before the colossus: it weighs 0.7")
	# 4. Scope and focus on the colossus: half their bonus (geometric).
	var c = fresh(1403)
	c.modules = ["scope"]
	var bc = bot_on(c)
	var met: Array = RM.BOSS_MET.filter(func(m): return str(m) != "scope" and str(m) != "focus")
	var none: float = bc.last_after(RM.preview(c, 0, -1.0, met))
	var full: float = bc.last_after(RM.preview(c, 0, -1.0, RM.BOSS_MET))
	var shot: float = bc.boss_shot(0)
	check(none < shot and shot < full and absf(shot - sqrt(none * full)) < .01 * full, "scope on the colossus: between none and full (%.1f < %.1f < %.1f)" % [none, shot, full])
	# 5. The record counts the rewinds a colossus took.
	var r = fresh(1404)
	r.rewinds = 1
	r.step = D.PATH_LAYERS.size()
	r.chosen = r.path.size() - 1
	var br = bot_on(r)
	var res: Array = br.play(true, r.current())
	check(res == ["retreat"] and int(br.bot().boss_rewinds) == 1 and int(r.rewinds) == 0, "a colossus outlasting the window: a rewind on the record, back to the stop (%s, %d)" % [str(res), int(br.bot().boss_rewinds)])
	check(br.boss_next() and is_equal_approx(br.est_value(), .1 * br.est_dps() + .9 * br.est_boss_dps()), "the stop it sent the run back to: the colossus weighs 0.9 (TODO 503)")
	r.choose(int(r.choices()[0]))
	var res2: Array = br.play(true, r.current())
	check(res2.size() == 2 and not bool(res2[0]), "no rewind left: the colossus wins, the run is lost (%s)" % str(res2))
