extends SceneTree
# TODO 457 (design/模块重做.md): the module engine — every chip of the first batch, the order a
# shot runs through them, the relay, the devourer, the counts, the save and the retired salvage.
# Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN457 ", "ok " if ok else "FAIL ", what)

func near(a: float, b: float) -> bool:
	return absf(a - b) < .001 * maxf(1.0, absf(b))

func through(s, base: float, ctx: Dictionary = {}) -> float:
	return float(RM.run_through(s, base, ctx).value)

func fresh(seed_value: int = 3):
	var s = RunState.new()
	s.start(seed_value)
	return s

func live_enemy(sim) -> Dictionary:
	for i in 600:
		sim.advance(1.0 / 60.0, false)
		for e in sim.enemies:
			if not bool(e.dead) and not bool(e.boss):
				return e
	return {}

func run() -> void:
	check(D.MODULE_POOL.size() == 44 and not "salvage" in D.MODULE_POOL, "44 modules in the pool (24 + the six that gamble + the four engines + the ten of TODO 480), salvage gone")
	for id in D.MODULE_POOL:
		var m: Dictionary = D.MODULES[id]
		check(m.has("name") and m.has("kind") and m.has("rarity") and m.has("price") and m.has("text"), "%s: name, kind, rarity, price, text" % id)
	var s = fresh()
	var b: float = 26.0
	# Each "+N" / "×N" chip.
	s.modules = ["warhead"]
	check(near(through(s, b), b + D.WARHEAD), "warhead: +10")
	s.modules = ["scope"]
	check(near(through(s, b), b) and near(through(s, b, {"focused": true}), b + D.SCOPE), "scope: +N only on the picked target")
	s.modules = ["opener"]
	check(near(through(s, b, {"opener": true}), b * 4.0) and near(through(s, b), b), "opener: x4 on the first shots only")
	s.modules = ["focus"]
	check(near(through(s, b, {"focus_stacks": 2}), b * D.FOCUS_STEP * D.FOCUS_STEP) and near(through(s, b, {"focus_stacks": 40}), b * D.FOCUS_MAX) and near(through(s, b), b), "focus: xSTEP per hit in a row, at most xMAX")
	s.modules = ["lone"]
	check(near(through(s, b), b * pow(1.6, 2)), "lone: x1.6 for each of two empty gun places")
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 4, "level": 1}, {"idx": 1, "level": 1}]
	check(near(through(s, b), b), "lone: no empty place, no effect")
	s.weapons = [{"idx": 0, "level": 1}]
	s.modules = ["full", "warhead", "bonds", "overclock", "chain"]
	check(near(through(s, b), (b * (1.0 + 5.0 * D.FULL_STEP)) + D.WARHEAD), "full: x(1 + STEP x 5 chips), then +10")
	s.modules = ["lens"]
	check(near(through(s, b, {"gripped": true}), b * D.LENS_MULT) and near(through(s, b), b), "lens: xN on a threat held by a well")
	s.modules = ["actuary"]
	s.money = 34
	check(near(through(s, b), b * (1.0 + 3.0 * D.ACTUARY_STEP)), "actuary: xSTEP for each 10 points held (34 -> x%.2f)" % (1.0 + 3.0 * D.ACTUARY_STEP))
	s.money = 4
	check(near(through(s, b), b), "actuary: under 10 points, nothing")
	# The order is the choice.
	s.modules = ["warhead", "full"]
	var add_first: float = through(s, b)
	s.modules = ["full", "warhead"]
	var mult_first: float = through(s, b)
	var fk: float = 1.0 + 2.0 * D.FULL_STEP
	check(near(add_first, (b + D.WARHEAD) * fk) and near(mult_first, b * fk + D.WARHEAD) and add_first > mult_first, "order: +10 then x%.1f = %.1f, x%.1f then +10 = %.1f" % [fk, add_first, fk, mult_first])
	var steps: Array = RM.run_through(s, b, {}).steps
	check(steps.size() == 2 and str(steps[0].id) == "full" and str(steps[1].op) == "+" and near(float(steps[1].after), mult_first), "steps: one per chip that worked, in order, with the number after it")
	# The relay.
	s.modules = ["relay", "warhead"]
	check(near(through(s, b), b + 2.0 * D.WARHEAD), "relay: copies the chip on its right (+10 twice)")
	s.modules = ["warhead", "relay"]
	check(near(through(s, b), b + D.WARHEAD), "relay: nothing on its right, nothing")
	s.modules = ["relay", "relay", "warhead"]
	check(near(through(s, b), b + 2.0 * D.WARHEAD), "relay: never copies a relay")
	s.modules = ["relay", "opener"]
	check(near(through(s, b, {"opener": true}), b * 16.0) and RM.run_through(s, b, {"opener": true}).steps[0].get("copy", "") == "opener", "relay on a conditional chip: x4 x4 when it holds")
	# Growing chips.
	s = fresh()
	s.modules = ["streak"]
	s.on_fight_end(true)
	s.on_fight_end(true)
	check(near(through(s, b), b * (1.0 + 2.0 * D.STREAK_STEP)) and RM.display(s, "streak").now == RM.mult_text(1.0 + 2.0 * D.STREAK_STEP), "streak: +xSTEP a clean fight (two: %s)" % RM.mult_text(1.0 + 2.0 * D.STREAK_STEP))
	s.on_leak()
	check(near(through(s, b), b) and RM.grow(s, "streak") == 0.0, "streak: a leak clears it")
	s.on_fight_end(true)
	s.on_fight_end(false)
	check(RM.grow(s, "streak") == 0.0, "streak: a fight won with a hit clears it too")
	s.modules = ["bounty"]
	s.on_fight_start()
	var mark: String = str(RM.state(s, "bounty").mark)
	check(mark in ["swarm", "armored"], "bounty: a kind marked at the fight's start (%s)" % mark)
	s.on_kill("nobody")
	s.on_kill(mark)
	check(near(through(s, b), b + D.BOUNTY_STEP) and RM.display(s, "bounty").now == "+%d" % int(D.BOUNTY_STEP), "bounty: +STEP for its marked kind only")
	s.modules = ["scrap", "warhead", "bonds"]
	s.money = 0
	var paid: int = RM.sell_price(s, "warhead") + RM.sell_price(s, "bonds")
	check(s.sell_module(1) and s.sell_module(1), "scrap: two chips sold")
	check(near(through(s, b), b + 2.0 * D.SCRAP_STEP) and s.money == paid, "scrap: +STEP for each chip sold (two); the sales paid half price")
	s.modules = ["capacitor"]
	var cap0: int = RM.sell_price(s, "capacitor")
	s.on_fight_end(true)
	s.on_fight_end(true)
	check(RM.sell_price(s, "capacitor") == cap0 + 2 and s.sell_value({"type": "module", "id": "capacitor"}) == cap0 + 2, "capacitor: its price +1 a fight (%d -> %d)" % [cap0, cap0 + 2])
	# The devourer.
	s = fresh()
	s.modules = ["devour", "warhead", "bonds"]
	check(s.choose(s.choices()[0]), "a fight chosen")
	check(s.modules == ["devour", "bonds"] and near(RM.grow(s, "devour"), 2.0 * 1.0), "devour: eats its right neighbour, gains twice its price (+2)")
	check(near(through(s, b), b + 2.0), "devour: its gain on every shot")
	s.chosen = -1
	s.modules = ["warhead", "devour"]
	s.on_fight_start()
	check(s.modules.size() == 2, "devour: nothing on its right, nothing eaten")
	# Rules.
	s = fresh()
	s.round_index = 1   # (the city pays no interest)
	var cap: int = mini(D.INTEREST_CAP, int(100 / D.INTEREST_STEP))
	s.money = 100
	var plain: int = s.interest()
	s.modules = ["bonds"]
	check(plain == cap and s.interest() == cap + D.BONDS_CAP, "bonds: interest cap +3")
	# Moving chips.
	s.modules = ["a", "b", "c"]
	check(s.move_module(0, 2) and s.modules == ["b", "c", "a"] and not s.move_module(5, 0), "move_module: the strip's order changes")
	# The odds.
	s = fresh(11)
	var tally: Array = [0, 0, 0, 0]
	for i in 3000:
		var pick: Array = s.weighted(s.module_cards())
		tally[int(D.MODULES[str(pick[0].id)].rarity)] += 1
	var wsum: float = 0.0
	for wv in D.RARITY_WEIGHT:
		wsum += float(wv)
	check(absf(tally[0] / 3000.0 - D.RARITY_WEIGHT[0] / wsum) < .05 and absf(tally[1] / 3000.0 - D.RARITY_WEIGHT[1] / wsum) < .05 and absf(tally[2] / 3000.0 - D.RARITY_WEIGHT[2] / wsum) < .03 and tally[3] / 3000.0 < .06, "odds: common %.2f, uncommon %.2f, rare %.2f, legendary %.2f" % [tally[0] / 3000.0, tally[1] / 3000.0, tally[2] / 3000.0, tally[3] / 3000.0])
	# Prices and the readouts.
	check(RM.sell_price(s, "warhead") == 1 and RM.sell_price(s, "relay") == 4, "sell: half the price, at least 1")
	s.modules = ["warhead", "opener", "lone"]
	var pv: Array = RM.preview(s, 0)
	check(str(pv[0].id) == "base" and str(pv[0].op) == "=" and near(float(pv[0].v), 26.0), "preview: the base first")
	check(pv.size() == 4 and bool(pv[2].get("cond", false)) and near(float(pv[3].after), (26.0 + D.WARHEAD) * 2.56), "preview: the opener marked conditional, the rest worked out")
	check(RM.display(s, "opener").progress == [3, 3] and RM.display(s, "lone").now == "×2.56" and RM.display(s, "warhead").now == "", "display: pins for counts, now for the rest")
	# The save, and the salvage taken out.
	s = fresh(4)
	s.modules = ["streak", "warhead"]
	s.on_fight_end(true)
	var saved: Dictionary = s.to_save()
	var back = RunState.new()
	back.from_save(saved)
	check(back.modules == s.modules and near(RM.grow(back, "streak"), D.STREAK_STEP) and back.money == s.money and back.path.size() == s.path.size(), "save: the chips and their state come back")
	saved.modules = ["salvage", "warhead"]
	var money0: int = int(saved.money)
	back = RunState.new()
	back.from_save(saved)
	check(back.modules == ["warhead"] and back.money == money0 + 4, "salvage in an old run: taken out, its price paid back")

	# --- in the fight ---
	s = fresh(9)
	var sim = RunCombat.new()
	sim.setup_run(s)
	var feeds: Array = []
	var progress: Array = []
	var fired: Array = []
	sim.module_feed.connect(func(id, gun, op, v): feeds.append([id, gun, op, v]))
	sim.module_progress.connect(func(id): progress.append(id))
	sim.module_fired.connect(func(id, text, at): fired.append([id, text]))
	s.modules = ["warhead", "opener", "echo"]
	s.on_fight_start()
	sim.start_fight(s.path[0])
	var e: Dictionary = live_enemy(sim)
	check(not e.is_empty(), "a threat to shoot")
	e.hp = 1e9
	e.unit_hp = 1e9
	sim.reset_counts()   # (the guns fired on their own while the threat came in)
	sim.focus_track.clear()
	var shots0: int = sim.shots.size()
	feeds.clear()
	progress.clear()
	sim.fire_weapon(0, e)
	check(sim.shots.size() > shots0 and near(float(sim.shots.back().damage) / (2.0 if bool(sim.shots.back().crit) else 1.0), (26.0 + D.WARHEAD) * 4.0), "a shot carries its number after the chips ((26 + 10) x4)")
	check(feeds.size() == 2 and feeds[0][0] == "warhead" and feeds[0][1] == 0 and feeds[1][0] == "opener" and feeds[1][2] == "×", "module_feed: each chip that changed it, in order, with the gun")
	sim.fire_weapon(0, e)
	sim.fire_weapon(0, e)
	check(int(sim.opener_left[0]) == 0 and int(RM.state(s, "opener").count) == 0 and progress.count("opener") == 3, "opener: three first shots counted down")
	feeds.clear()
	sim.fire_weapon(0, e)
	check(feeds.size() == 1 and feeds[0][0] == "warhead", "opener: the fourth shot plain")
	var before: int = sim.shots.size()
	fired.clear()
	sim.fire_weapon(0, e)   # the fifth: it echoes
	check(sim.shots.size() == before + 2 and fired.any(func(f): return f[0] == "echo") and int(sim.echo_count[0]) == 0, "echo: every 5th shot fires again")
	s.modules = ["warhead", "echo", "resonator"]
	sim.reset_counts()
	before = sim.shots.size()
	for i in 4:
		sim.fire_weapon(0, e)
	check(sim.shots.size() == before + 5, "resonator: the echo on every 4th")
	# Focus counts the gun's hits in a row on one target.
	s.modules = ["focus"]
	sim.focus_track.clear()
	feeds.clear()
	for i in 3:
		sim.fire_weapon(0, e)
	check(feeds.size() == 2 and near(float(feeds[1][3]), minf(D.FOCUS_MAX, D.FOCUS_STEP * D.FOCUS_STEP)), "focus: on the second and third shots in a row")
	# Scope on the picked target.
	s.modules = ["scope"]
	feeds.clear()
	sim.fire_weapon(0, e)
	sim.priority_id = int(e.id)
	sim.fire_weapon(0, e)
	check(feeds.size() == 1 and feeds[0][0] == "scope", "scope: only once it is picked")
	sim.priority_id = -1
	# The shard cannon's shards.
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 4, "level": 1}]
	sim.sync_loadout()
	s.modules = ["warhead"]
	var main_e: Dictionary = live_enemy(sim)
	var side: Dictionary = {}
	for i in 900:
		for o in sim.enemies:
			if o != main_e and not bool(o.dead) and not bool(o.boss):
				side = o
		if not side.is_empty() or bool(main_e.dead):
			break
		sim.advance(1.0 / 60.0, false)
	if not side.is_empty():
		side.pos = Vector2(main_e.pos) + Vector2(4, 4)  # (in the cone, right beside the main target)
		main_e.hp = 1e9
		side.hp = 1e9
	var plain_shards: Array = []
	before = sim.shots.size()
	sim.fire_weapon(4, main_e)
	for sh in sim.shots.slice(before):
		if int(sh.get("shard", -1)) > 0:
			plain_shards.append(float(sh.damage) / (2.0 if bool(sh.crit) else 1.0))
	s.modules = ["warhead", "parallel"]
	var par_shards: Array = []
	before = sim.shots.size()
	sim.fire_weapon(4, main_e)
	for sh in sim.shots.slice(before):
		if int(sh.get("shard", -1)) > 0:
			par_shards.append(float(sh.damage) / (2.0 if bool(sh.crit) else 1.0))
	if plain_shards.is_empty():
		print("RUN457 (no second shard in the cone this time: the parallel check is skipped)")
	else:
		check(near(plain_shards[0], 30.0 * sim.SHARD_SHARE) and near(par_shards[0], 30.0 * sim.SHARD_SHARE + D.WARHEAD), "parallel: the other shards pass the chips only with it (%.1f -> %.1f)" % [plain_shards[0], par_shards[0]])
	# Gravity shells, the lens.
	s.modules = ["gravshot", "lens"]
	var g: Dictionary = live_enemy(sim)
	g.hp = 1e9
	g.unit_hp = 1e9
	sim.apply_damage(g, 1.0, 1, 0)
	check(float(g.get("lens_until", -1.0)) > float(sim.elapsed), "gravshot: a missile's hit holds what is near")
	feeds.clear()
	sim.fire_weapon(0, g)
	check(feeds.any(func(f): return f[0] == "lens"), "lens: x1.5 on a held threat")
	# Kills: chain and aftershock blasts, the bounty.
	s.modules = ["chain", "aftershock", "bounty"]
	RM.state(s, "bounty").mark = "swarm"
	var k: Dictionary = live_enemy(sim)
	k.arch = "swarm"
	k.hp = 5.0
	k.unit_hp = 5.0
	fired.clear()
	var grow0: float = RM.grow(s, "bounty")
	sim.apply_damage(k, 50.0, 1, 0)
	check(fired.any(func(f): return f[0] == "chain") and fired.any(func(f): return f[0] == "aftershock"), "chain and aftershock: a kill blasts")
	check(near(RM.grow(s, "bounty"), grow0 + D.BOUNTY_STEP), "bounty: a marked kill in the fight pays +STEP")
	# The streak and a leak.
	s.modules = ["streak"]
	RM.state(s, "streak").grow = .5
	sim.note_leak({"elite": false, "kind": "rock", "arch": "swarm", "members": 1, "initial_members": 1, "pos": Vector2.ZERO})
	check(RM.grow(s, "streak") == 0.0, "streak: a leak in the fight clears it")
	# Overclock.
	s.modules = ["overclock"]
	check(near(sim.shot_interval(0), float(D.WEAPONS[0].interval) / 1.25), "overclock: +25% fire rate")
	# Dash active skill: shockwave runs through RunModules.pipeline and scales with scale_power.
	s.round_index = 2
	sim.stage = 2
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 2}]
	sim.sync_loadout()
	s.modules = ["dash", "warhead", "full"]
	var d_target: Dictionary = live_enemy(sim)
	d_target.hp = 1e9
	d_target.unit_hp = 1e9
	var d_hp0: float = float(d_target.hp)
	var expected_dash: float = (sim.base_shot(1) + D.WARHEAD) * (1.0 + 3.0 * D.FULL_STEP) * sim.scale_power()
	check(sim.cast_run_skill("dash") and near(d_hp0 - float(d_target.hp), expected_dash), "dash: shockwave passes through RunModules.pipeline and scale_power (%.1f)" % (d_hp0 - float(d_target.hp)))
	s.round_index = 0
	sim.stage = 0
	sim.end_fight(true)
	# The colossus: heavy armour's fixed floor, and a kill's blast reaching it.
	s = fresh(12)
	sim = RunCombat.new()
	sim.setup_run(s)
	s.modules = ["chain"]
	s.rule = "jam"
	s.step = D.PATH_LAYERS.size()
	s.choose(s.path.size() - 1)
	sim.start_boss_fight()
	check(is_equal_approx(sim.armor_floor(), 42.0), "heavy armour in the city: shots under 42 glance off (not 1% of the tougher colossus)")
	var boss: Dictionary = sim.boss_actor()
	var guard: Dictionary = {}
	for i in 900:
		for o in sim.enemies:
			if not bool(o.dead) and not bool(o.boss):
				guard = o
		if not guard.is_empty():
			break
		sim.advance(1.0 / 60.0, false)
	check(not boss.is_empty() and not guard.is_empty(), "a colossus and a guard")
	if not guard.is_empty():
		guard.pos = Vector2(boss.pos) + Vector2(20, 0)
		guard.hp = 10.0
		guard.unit_hp = 10.0
		var hp0: float = float(boss.hp)
		sim.apply_damage(guard, 100.0, 1, 0)
		check(is_equal_approx(hp0 - float(boss.hp), 10.0 * D.CHAIN * D.BOSS_SPLASH), "chain: a guard blown up beside the colossus hurts it by half the blast (%.2f)" % (hp0 - float(boss.hp)))
		guard = {}
		var far: Dictionary = {}
		for o in sim.enemies:
			if not bool(o.dead) and not bool(o.boss):
				far = o
		if not far.is_empty():
			far.pos = Vector2(boss.pos) + Vector2(600, 0)
			far.hp = 10.0
			far.unit_hp = 10.0
			hp0 = float(boss.hp)
			sim.apply_damage(far, 100.0, 1, 0)
			check(is_equal_approx(float(boss.hp), hp0), "chain: a blast out of reach leaves it alone")
	print("RUN457 failures=%d" % failures)
	quit()
