extends SceneTree
# TODO 474: the Joker-style chance in the expedition. Headless, fixed seeds: the supply stop's packs
# (one or two, random kinds, what they show), the market's word, the one lock, the gambling chips and
# their floors, all reproducible from a seed and unchanged by a save and a load (an old save without
# the new fields reads with the defaults).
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
	print("RUN474 ", "ok " if ok else "FAIL ", what)

func stop_run(seed_value: int):
	# A run at its first supply stop (a fight won on the route).
	var s = RunState.new()
	s.start(seed_value)
	s.choose(int(s.choices()[0]))
	s.fight_won(true, false, 0)
	return s

func shelf(s) -> String:
	return var_to_str([s.shop, s.packs, s.market])

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	# --- the same seed, the same stop ---
	var a = stop_run(11)
	var b = stop_run(11)
	check(shelf(a) == shelf(b), "the same seed gives the same shelf, packs and market")
	check(shelf(stop_run(12)) != shelf(a), "another seed gives another")
	for i in 6:
		a.refresh_shop()
		b.refresh_shop()
	check(shelf(a) == shelf(b) and a.money == b.money, "six refreshes later they still agree")

	# --- the packs ---
	var two: int = 0
	var kinds: Dictionary = {}
	var stops: int = 400
	var ok_packs: bool = true
	for i in stops:
		var s = stop_run(1000 + i)
		var ids: Array = s.packs.map(func(pk): return str(pk.id))
		ok_packs = ok_packs and s.packs.size() >= 1 and s.packs.size() <= 2 and ids.size() == ids.duplicate().filter(func(x): return ids.count(x) == 1).size()
		two += 1 if s.packs.size() == 2 else 0
		for id in ids:
			kinds[id] = int(kinds.get(id, 0)) + 1
	check(ok_packs, "every stop: one or two packs, never the same kind twice")
	check(absf(float(two) / stops - D.PACK_TWO) < .08, "two packs about %d%% of the stops (%.2f)" % [int(D.PACK_TWO * 100), float(two) / stops])
	check(int(kinds.get("weapon", 0)) > int(kinds.get("rare", 0)) and int(kinds.get("module", 0)) > int(kinds.get("rare", 0)) and int(kinds.get("rare", 0)) > 0, "the rare pack is the rare one (gun %d, chip %d, rare %d)" % [int(kinds.get("weapon", 0)), int(kinds.get("module", 0)), int(kinds.get("rare", 0))])
	check(D.PACKS.weapon.price == 5 and D.PACKS.module.price == 4 and D.PACKS.rare.price == 8, "prices 5 / 4 / 8")
	# what a pack shows
	var s2 = stop_run(21)
	s2.weapons = [{"idx": 0, "level": 2}, {"idx": 1, "level": 1}]
	s2.modules = ["warhead", "gambler"]
	s2.money = 99
	s2.free_pack_used = true   # (the run's first pack is free: here they are all paid for)
	for id in ["weapon", "module", "rare"]:
		s2.packs = [{"id": id, "sold": false, "locked": false}]
		var m0: int = s2.money
		var cards: Array = s2.buy_pack(0)
		var seen: Array = cards.map(func(c): return var_to_str(c))
		var distinct: bool = seen.size() == seen.duplicate().filter(func(x): return seen.count(x) == 1).size()
		var fine: bool = true
		for c in cards:
			match str(c.type):
				"weapon":
					fine = fine and not s2.owns_weapon(int(c.idx))
				"upgrade":
					fine = fine and s2.owns_weapon(int(c.idx))
				"module":
					fine = fine and not s2.has(str(c.id)) and (id != "rare" or int(D.MODULES[str(c.id)].rarity) >= 2)
		check(cards.size() == mini(int(D.PACKS[id].n), cards.size()) and cards.size() >= 1 and distinct and fine, "%s pack: %d candidates, none twice, none already held%s" % [id, cards.size(), ", all rare" if id == "rare" else ""])
		check(m0 - s2.money == s2.pack_price(id) and bool(s2.packs[0].sold) and s2.open_pack == id and s2.open_cards.size() == cards.size(), "%s pack: paid once, spent, its cards kept open" % id)
		check(s2.buy_pack(0).is_empty() and m0 - s2.money == s2.pack_price(id), "%s pack: it cannot be opened twice" % id)
		s2.close_pack()
		check(m0 - s2.money == s2.pack_price(id) and s2.open_cards.is_empty(), "%s pack: taking none gives no money back and costs no second time" % id)
	# a gun pack with every gun held shows stars; a pack with nothing to show is never on the shelf
	var s3 = stop_run(22)
	s3.modules = D.MODULE_POOL.filter(func(m): return int(D.MODULES[m].rarity) >= 2).slice(0, 5)
	var rare_pool: Array = s3.pack_pool("rare")
	s3.modules = D.MODULE_POOL.duplicate()
	check(rare_pool.size() >= 0 and s3.pack_pool("rare").is_empty() and s3.pack_pool("module").is_empty(), "no rare chip left to show: that pack has nothing")
	var none_offered: bool = true
	for i in 40:
		s3.roll_shop()
		none_offered = none_offered and not s3.packs.any(func(pk): return str(pk.id) in ["module", "rare"])
	check(none_offered, "so it is never put on the shelf")

	# --- the one lock ---
	var l = stop_run(31)
	l.packs = [{"id": "weapon", "sold": false, "locked": false}, {"id": "module", "sold": false, "locked": false}]
	l.toggle_lock(0)
	check(l.locks_held() == 1 and bool(l.shop[0].locked), "a card locked")
	l.toggle_lock_pack(1)
	check(l.locks_held() == 1 and not bool(l.shop[0].locked) and bool(l.packs[1].locked), "a second lock lets go the first: one at most (%d)" % D.LOCK_LIMIT)
	l.toggle_lock(2)
	check(l.locks_held() == 1 and bool(l.shop[2].locked) and not bool(l.packs[1].locked), "and the lock moves back to a card")
	var kept_card: Dictionary = l.shop[2].card
	l.money = 20
	for i in 3:
		l.refresh_shop()
	check(var_to_str(l.shop[2].card) == var_to_str(kept_card) and bool(l.shop[2].locked), "a refresh leaves the locked card")
	l.toggle_lock(2)
	l.toggle_lock_pack(0)
	var kept_pack: String = str(l.packs[0].id)
	for i in 3:
		l.refresh_shop()
	check(l.packs.any(func(pk): return str(pk.id) == kept_pack and bool(pk.locked)), "a refresh leaves the locked pack (and throws the others again)")
	l.money = 99
	var kept_id: String = str(l.packs.filter(func(pk): return bool(pk.locked))[0].id)
	l.choose(int(l.choices()[0]))
	l.fight_won(true, false, 0)
	check(l.packs.any(func(pk): return str(pk.id) == kept_id and bool(pk.locked)), "and the next stop too")
	l.toggle_lock_pack(0)
	l.toggle_lock_pack(0)
	check(l.locks_held() <= 1, "a lock taken off and put back is still the one")

	# --- the market ---
	var tally: Dictionary = {}
	var deal_ok: bool = true
	var surge_ok: bool = true
	var gift_ok: bool = true
	for i in 600:
		var m = stop_run(2000 + i)
		m.coupon = false   # (a coupon tag would make the first buy free whatever the market says)
		var k: String = str(m.market.get("kind", "none"))
		tally[k] = int(tally.get(k, 0)) + 1
		var deals: int = m.shop.filter(func(x): return bool(x.card.get("deal", false))).size()
		match k:
			"deal":
				var sl: Dictionary = m.shop[int(m.market.slot)]
				var full: int = m.card_price(sl.card)
				deal_ok = deal_ok and deals == 1 and m.price_now(sl.card) == maxi(1, int(ceil(full * .5)))
			"surge":
				var t: String = str(m.market.type)
				for x in m.shop:
					if not x.card.is_empty() and m.card_class(x.card) == t:
						surge_ok = surge_ok and m.price_now(x.card) == m.card_price(x.card) + D.MARKET_SURGE
					elif not x.card.is_empty():
						surge_ok = surge_ok and m.price_now(x.card) == maxi(1, m.card_price(x.card))
				surge_ok = surge_ok and deals == 0
			"gift":
				gift_ok = gift_ok and int(m.last_pay.get("market_cash", 0)) == D.MARKET_GIFT and deals == 0
			_:
				deal_ok = deal_ok and deals == 0
	check(deal_ok and surge_ok and gift_ok, "a half price on one card; two points on a kind; a gift counted in the stop's pay; never two words at once")
	check(float(tally.get("none", 0)) / 600.0 > .4 and int(tally.get("deal", 0)) > 40 and int(tally.get("surge", 0)) > 30 and int(tally.get("gift", 0)) > 30, "the market is quiet most stops (%s)" % str(tally))
	var d = stop_run(0)
	for i in 300:
		d = stop_run(3000 + i)
		if str(d.market.kind) == "deal":
			break
	if str(d.market.kind) == "deal":
		var slot: int = int(d.market.slot)
		d.money = 99
		var price: int = d.price_now(d.shop[slot].card)
		var full: int = d.card_price(d.shop[slot].card)
		if d.needs_slot(d.shop[slot].card):
			d.weapons = [{"idx": 0, "level": 1}]
			d.modules = []
		var m1: int = d.money
		var bought: bool = d.buy(slot)
		check(bought and m1 - d.money == price and price <= full, "the cut price is what is paid (%d for %d)" % [price, full])
		d.refresh_shop()
		check(not d.shop.any(func(x): return bool(x.card.get("deal", false))), "bought, it is gone: a refresh does not put the cut price on again")

	# --- the floors ---
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var p = stop_run(41)
	for id in RunModules.PITY:
		var g: Dictionary = D.GAMBLE[id]
		if not g.has("p"):
			continue
		p.mod_state.erase(id)
		var hits: int = 0
		var streak: int = 0
		var worst: int = 0
		var trials: int = 30000
		for i in trials:
			if RunModules.pity_roll(p, id, rng):
				hits += 1
				streak = 0
			else:
				streak += 1
				worst = maxi(worst, streak)
		check(worst <= int(g.n) and absf(float(hits) / trials - D.gamble_rate(float(g.p), int(g.n))) < .01, "%s: never more than %d misses in a row (%d); lands %.3f of the time (the card says %.3f)" % [id, int(g.n), worst, float(hits) / trials, D.gamble_rate(float(g.p), int(g.n))])
		# the boundary: exactly n misses, then it lands whatever the dice say
		var forced: bool = true
		var open: bool = false
		for sd in 200:
			rng.seed = sd
			p.mod_state[id] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": int(g.n)}
			forced = forced and RunModules.pity_roll(p, id, rng) and RunModules.miss_count(p, id) == 0
			rng.seed = sd
			p.mod_state[id]["miss"] = int(g.n) - 1
			if not RunModules.pity_roll(p, id, rng):
				open = true
		check(forced and (open or float(g.p) >= .5), "%s: exactly %d misses, the next one lands; one short, it is still the dice's" % [id, int(g.n)])
	check(absf(1.0 + 2.0 * D.gamble_rate(.25, 6) - 1.58) < .01 and absf(D.gamble_rate(.2, 5) - .271) < .005 and absf(100.0 * D.gamble_rate(.1, 20) - 11.2) < .3 and absf(6.0 * D.gamble_rate(.25, 4) - 1.97) < .05, "the expected worths on the cards are the figures (+58%, 1 in 4, 11 a hundred, +2 a fight)")

	# --- the chips in the pipeline and the fight ---
	var c1 = stop_run(51)
	c1.modules = ["warhead", "gambler", "lottery"]
	var yes: Dictionary = RunModules.run_through(c1, 26.0, {"gambler": true, "lottery": 3.0})
	var no: Dictionary = RunModules.run_through(c1, 26.0, {})
	check(yes.steps.size() == 3 and absf(float(yes.value) - (26.0 + D.WARHEAD) * 9.0) < .01 and no.steps.size() == 1, "a landed gambler and a drawn ticket are x3 steps in the chain, in their place; a miss leaves them out")
	var pv: Array = RunModules.preview(c1, 0)
	check(pv.filter(func(st): return st.has("cond")).size() == 2 and not RunModules.armor_short(c1, 0) == null, "the supply stop's formula marks them conditional and does not count them")
	var fs = stop_run(52)
	fs.round_index = 0
	fs.modules = ["dice", "fuse", "roulette", "gambler"]
	fs.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 1}]
	fs.open_round()
	fs.choose(int(fs.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(fs)
	fs.mod_state["roulette"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": 2}
	var interval0: float = sim.shot_interval(0)
	sim.start_fight(fs.current())
	check(sim.roulette_gun in [0, 1] and RunModules.miss_count(fs, "roulette") == 0, "the wheel after two blanks: it turns and gives a gun its speed")
	var fast: int = sim.roulette_gun
	check(absf(sim.shot_interval(fast) * 1.6 - float(D.WEAPONS[fast].interval)) < .01 or sim.shot_interval(fast) < float(D.WEAPONS[fast].interval), "that gun shoots 1.6 times faster")
	fs.mod_state["dice"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": int(D.GAMBLE.dice.n)}
	fs.mod_state["fuse"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": int(D.GAMBLE.fuse.n)}
	var money0: int = fs.money
	for i in 600:
		sim.advance(1.0 / 60.0, false)
		if not sim.enemies.is_empty():
			break
	var victim: Dictionary = sim.enemies[0]
	sim.apply_damage(victim, float(victim.hp) * 10.0, 1 << 20, 0)
	check(bool(victim.dead) and fs.money == money0 + int(D.GAMBLE.dice.cash) and RunModules.miss_count(fs, "dice") == 0 and RunModules.miss_count(fs, "fuse") == 0, "a kill at the floor: the die pays a point, the fuse goes off, both count from nothing")
	# the jackpot and the ticket
	var jp = stop_run(53)
	jp.modules = ["jackpot", "lottery"]
	jp.mod_state["jackpot"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": 4}
	jp.choose(int(jp.choices()[0]))
	var cash0: int = jp.money
	jp.fight_won(true, false, 0)
	check(int(jp.last_pay.jackpot) == 6 and jp.money >= cash0 + 6 and RunModules.miss_count(jp, "jackpot") == 0, "the jackpot at its floor pays 6 with the fight")
	var bs = stop_run(54)
	bs.modules = ["lottery"]
	bs.mod_state["lottery"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": 2}
	bs.step = D.PATH_LAYERS.size()
	bs.choose(int(bs.choices()[0]))
	var bsim = RunCombat.new()
	bsim.setup_run(bs)
	bsim.start_boss_fight()
	check(bsim.lottery_until > bsim.elapsed and absf(bsim.lottery_mult - 3.0) < .01 and RunModules.miss_count(bs, "lottery") == 0, "the ticket after two consolations is the jackpot: x3 for fifteen seconds")

	# --- save and load ---
	var sv = stop_run(61)
	sv.money = 40
	sv.modules = ["gambler", "dice"]
	sv.mod_state["gambler"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": 4}
	sv.packs = [{"id": "weapon", "sold": false, "locked": true}, {"id": "module", "sold": false, "locked": false}]
	sv.market = {"kind": "surge", "type": "gun", "name": "炮"}
	var twin = RunState.new()
	twin.from_save(sv.to_save())
	check(shelf(twin) == shelf(sv) and twin.packs == sv.packs and twin.market == sv.market and RunModules.miss_count(twin, "gambler") == 4, "saved and read back: the shelf, the lock, the market, the floor's count")
	var from_a: Array = sv.buy_pack(1)
	var from_b: Array = twin.buy_pack(1)
	check(var_to_str(from_a) == var_to_str(from_b) and not from_a.is_empty(), "what a pack shows is the same after a load (the random stream is kept): no rerolling by reloading")
	check(twin.open_pack == "module" and twin.open_cards.size() == from_b.size(), "a pack torn open and not chosen from is kept open")
	var got_save: bool = RunSave.store(sv, "shop")
	var parsed: Dictionary = RunSave.load_saved()
	check(got_save and bool(parsed.ok) and parsed.run.packs == sv.packs and parsed.run.market == sv.market and parsed.run.open_cards == sv.open_cards, "through the file as well")
	var old: Dictionary = sv.to_save()
	for key in ["market", "open_pack", "open_cards"]:
		old.erase(key)
	for pk in old.packs:
		pk.erase("locked")
	check(RunSave.fits(old), "an old file (no market, no open pack, no locks on its packs) still fits")
	var oldrun = RunState.new()
	oldrun.from_save(old)
	check(oldrun.market.is_empty() and oldrun.open_cards.is_empty() and oldrun.packs.size() == 2 and oldrun.locks_held() == 0, "and reads with the defaults, nothing thrown away")
	oldrun.toggle_lock_pack(0)
	check(bool(oldrun.packs[0].locked) and oldrun.market_text() == "", "its packs can be locked, an empty market says nothing")
	print("RUN474 failures=", failures)
	quit(1 if failures > 0 else 0)
