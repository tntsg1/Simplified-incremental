extends SceneTree
# Last Light Protocol mechanics without any UI: drafts, card effects, star chart,
# doom levels, afterglow, chain reactions, Last Light and save round-trips.
const Combat = preload("res://scripts/combat.gd")
const Protocol = preload("res://scripts/protocol.gd")
const Meta = preload("res://scripts/meta_store.gd")
var failed: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + description)

func fresh(nodes: Array = [], doom: int = 0):
	var c = Combat.new()
	c.roguelite = true
	c.proto.reset(nodes, doom)
	return c

func run() -> void:
	# Plain run: no draft at the start; the city drafts when wave 4 begins, once per chapter.
	var c = fresh()
	var drafts: Array = []
	c.draft_ready.connect(func(reason): drafts.append(reason))
	c.start_new()
	check(drafts.is_empty(), "no opening draft without the star node")
	var base_damage: float = c.damage_multiplier()
	c.wave = 3
	c.Campaign.next_wave(c)
	check(drafts == ["wave"] and c.proto.offer.size() == 3, "city wave 4 offers three cards")
	var offered: Array = c.proto.offer.duplicate()
	var unique := {}
	for id in offered:
		unique[id] = true
	check(unique.size() == 3, "offered cards are distinct")
	for id in offered:
		check(str(Protocol.CARDS[id].get("lock", "")) == "", "legendary cards stay locked without the node")
	c.retry()
	c.wave = 3
	c.Campaign.next_wave(c)
	check(drafts.size() == 1, "retrying a wave never deals another draft")

	# Card effects fold into the formulas.
	c.proto.offer.assign(["high_explosive", "quick_load", "bulk_order"])
	check(c.take_card("high_explosive"), "take an offered card")
	check(is_equal_approx(c.damage_multiplier(), base_damage * 1.2 * (1.0 + Protocol.RESONANCE)), "High Explosive: damage x1.2, plus one card of resonance")
	check(not c.take_card("quick_load"), "offer closes after a pick")
	var interval: float = c.shot_interval(0)
	c.proto.offer.assign(["quick_load"])
	c.take_card("quick_load")
	check(c.shot_interval(0) <= interval, "Quick Load never slows fire")
	var cost: float = c.upgrade_cost(0)
	c.proto.offer.assign(["bulk_order"])
	c.take_card("bulk_order")
	check(is_equal_approx(c.upgrade_cost(0), cost * 0.88), "Bulk Order: upgrades -12%")
	c.proto.offer.assign(["high_explosive"])
	c.take_card("high_explosive")
	check(is_equal_approx(c.damage_multiplier(), base_damage * 1.44 * (1.0 + Protocol.RESONANCE * c.proto.held.size())), "copies stack multiplicatively, resonance grows with every card")
	var crit: float = c.crit_chance()
	c.proto.offer.assign(["calibration"])
	c.take_card("calibration")
	check(is_equal_approx(c.crit_chance(), crit + 0.08), "Sight Calibration: +8% crit")
	var money: float = c.money
	c.wave_total = 100
	c.proto.offer.assign(["windfall"])
	c.take_card("windfall")
	check(c.money > money, "Windfall pays at once")

	# Save round-trip keeps cards, drafts and doom. Folded chips (ladder, TODO 381) belong to their trunk
	# now and are dropped on load, so they leave the held list before the snapshot.
	c.proto.held.assign(c.proto.held.filter(func(id): return not Protocol.folded(id)))
	c.proto.cache.clear()
	var data: Dictionary = c.snapshot()
	var restored = Combat.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(data))), "save with protocol restores")
	check(restored.proto.held == c.proto.held and restored.proto.drafted == c.proto.drafted, "cards and draft history survive a save")
	check(is_equal_approx(restored.damage_multiplier(), c.damage_multiplier()), "restored damage matches")
	var old_save: Dictionary = data.duplicate(true)
	old_save.erase("protocol")
	var older = Combat.new()
	check(older.restore(old_save) and older.proto.held.is_empty() and older.proto.doom == 0, "older saves load with an empty protocol")

	# Star chart head starts and the opening draft.
	var d = fresh(["core", "e_cash", "f_dmg1", "f_dmg2", "f_start", "p_reroll", "p_legend", "p_open", "u_charge", "u_warm"])
	var opened: Array = []
	d.draft_ready.connect(func(reason): opened.append(reason))
	d.start_new()
	check(is_equal_approx(d.money, 120.0) and int(d.levels.damage) == 5, "Seed Funds and Primed Warheads")
	check(is_equal_approx(d.ult_charge, 0.3), "Afterheat starts with charge")
	check(opened == ["open"], "Opening Protocol drafts at the start")
	check(d.proto.rerolls_left == 1 and d.proto.reroll(d.rng) and d.proto.rerolls_left == 0, "one reroll per chapter")
	var legendary_seen: bool = false
	for i in range(200):
		d.proto.draw(d.rng)
		for id in d.proto.offer:
			if int(Protocol.CARDS[id].r) == 2:
				legendary_seen = true
	check(legendary_seen, "Legendary Protocols open the legendary pool")
	var four = fresh(["core", "p_reroll", "p_legend", "p_four"])
	four.start_new()
	four.proto.draw(four.rng)
	check(four.proto.offer.size() == 4, "Fourth Option offers four cards")

	# Doom: tougher threats, never richer for it.
	var easy = fresh()
	easy.start_new()
	var hard = fresh([], 10)
	hard.start_new()
	check(is_equal_approx(hard.hp_scale(), easy.hp_scale() * 2.3), "doom 10 threats have +130% HP")
	check(is_equal_approx(hard.boss_max_hp(), easy.boss_max_hp() * 2.3 * 2.1), "doom 10 colossal threats stack both HP rules")
	check(hard.member_reward() < easy.member_reward(), "doom HP does not raise income")
	check(hard.proto.afterglow_for_boss(9) > easy.proto.afterglow_for_boss(9), "doom raises afterglow")
	var narrow = fresh([], 6)
	narrow.start_new()
	narrow.stage = 1
	narrow.wave = 2
	narrow.Campaign.next_wave(narrow)
	check(is_equal_approx(narrow.proto.mult("speed"), 1.15), "doom 6 makes threats faster")

	# Afterglow on boss kills and victory; next chapter drafts after the jump.
	var b = fresh()
	var glow: Array = []
	var later: Array = []
	b.afterglow_gained.connect(func(amount, reason): glow.append([amount, reason]))
	b.draft_ready.connect(func(reason): later.append(reason))
	b.start_new()
	b.start_boss()
	b.finish_boss()
	check(glow.size() == 1 and int(glow[0][0]) == 2 and glow[0][1] == "boss", "city boss pays 2 afterglow")
	b.mode_time = 99.0
	b.advance(0.016)
	check(b.stage == 1 and later.has("boss"), "a draft follows each scale jump")
	b.stage = 9
	b.start_boss()
	b.finish_boss()
	check(b.mode == "victory" and glow.back()[1] == "victory" and int(glow.back()[0]) == 20, "victory pays 20 afterglow")

	# Chain reactions: kills detonate and hit neighbours, within a frame budget.
	var r = fresh()
	r.start_new()
	r.proto.held.assign(["supernova"])
	r.proto.nodes.append("p_legend")
	r.proto.cache.clear()
	for i in range(6):
		r.spawn_enemy(1)
		r.enemies[i].pos = Vector2(400 + i * 20, 300)
	var killed_before: int = r.kills
	r.apply_damage(r.enemies[0], 1e12, 1, 0)
	check(r.pending_strikes.size() == 1, "Supernova queues a detonation")
	r.resolve_strikes()
	check(r.kills > killed_before + 1, "the detonation destroys neighbours")

	# Last Light: once per chapter.
	var p = fresh(["core", "p_reroll", "p_legend"])
	p.start_new()
	p.proto.held.assign(["last_light"])
	p.proto.cache.clear()
	p.health = 0.0
	p.fail_stage()
	check(p.mode == "wave" and is_equal_approx(p.health, 50.0), "Last Light stops the first breach")
	p.health = 0.0
	p.fail_stage()
	check(p.mode == "failed", "a second breach in the chapter goes through")

	# Space chapters: forks before waves 3, 6 and 9; the chosen route shapes the wave and pays a draft after it.
	var f = fresh(["core", "p_reroll", "p_legend"])
	var forks: Array = []
	var route_drafts: Array = []
	f.fork_ready.connect(func(): forks.append(f.wave))
	f.draft_ready.connect(func(reason): route_drafts.append(reason))
	f.start_new()
	f.stage = 1
	f.wave = 2
	f.Campaign.next_wave(f)
	check(forks == [3] and f.proto.fork.size() == 3, "wave 3 of a space chapter opens a three-way fork")
	var routes := {}
	for id in f.proto.fork:
		routes[id] = true
	check(routes.size() == 3, "fork routes are distinct")
	f.proto.fork.assign(["anomaly", "vault", "twin"])
	var hp_before: float = f.hp_scale()
	check(not f.choose_route("elite"), "a route not on offer is refused")
	check(f.choose_route("anomaly") and f.proto.fork.is_empty(), "choosing a route closes the fork")
	check(is_equal_approx(f.hp_scale(), hp_before * 1.6), "Anomaly: +60% threat HP this wave")
	check(f.proto.mult("speed") > 1.0, "Anomaly: threats move faster")
	var saved_route: Dictionary = JSON.parse_string(JSON.stringify(f.snapshot()))
	var reloaded = Combat.new()
	reloaded.roguelite = true
	check(reloaded.restore(saved_route) and reloaded.proto.route == "anomaly" and is_equal_approx(reloaded.hp_scale(), f.hp_scale()), "route and wave effect survive a save")
	f.Campaign.next_wave(f)
	check(route_drafts == ["route3"] and f.proto.offer.size() == 4, "Anomaly pays a four-card draft when its wave ends")
	check(f.proto.offer.any(func(id): return int(Protocol.CARDS[id].r) == 2), "Anomaly reward holds a legendary")
	check(f.proto.wave_effect != "anomaly", "the route's effect ends with its wave")
	var t = fresh()
	t.start_new()
	t.stage = 2
	t.proto.draw(t.rng, "twin")
	var first: String = t.proto.offer[0]
	var second: String = t.proto.offer[1]
	check(t.proto.offer.size() == 4 and t.proto.picks_left == 2, "Twin Stars offers four and takes two")
	check(t.take_card(first) and t.proto.offer.size() == 3 and t.take_card(second) and t.proto.offer.is_empty(), "both Twin Stars picks land, then the offer closes")
	t.proto.draw(t.rng, "rare")
	check(t.proto.offer.all(func(id): return int(Protocol.CARDS[id].r) > 0), "Elite Hunt reward has no commons")
	var supply = fresh()
	supply.start_new()
	supply.stage = 1
	var rerolls: int = supply.proto.rerolls_left
	supply.draft("route6", "supply")
	check(supply.proto.rerolls_left == rerolls + 1, "Supply Depot adds a reroll")
	# Events roll only on non-fork waves of space chapters, and end with their wave.
	var e = fresh()
	e.start_new()
	e.stage = 3
	var events := {}
	for i in range(200):
		e.proto.drafted.clear()
		e.wave = 4
		e.wave_began()
		if e.proto.wave_effect != "":
			events[e.proto.wave_effect] = true
	check(events.size() >= 4, "several different events come up")
	e.proto.clear_wave()
	var plain_reward: float = e.member_reward()
	e.proto.set_wave("gold_rush", Protocol.EVENTS.gold_rush.fx)
	check(is_equal_approx(e.member_reward(), plain_reward * 2.0), "Gold Rush doubles income")
	e.start_boss()
	check(e.proto.wave_effect == "", "wave effects never reach the boss")
	e.proto.set_wave("elite_raid", Protocol.EVENTS.elite_raid.fx)
	check(e.elite_period() == 4, "Elite Raid brings elites every fourth threat")
	e.proto.clear_wave()
	check(e.elite_period() == 9, "elites return to every ninth threat")
	# Builds: copies count toward a build; three, six and nine copies change its mechanic.
	var g = fresh()
	g.start_new()
	g.proto.held.assign(["ignite", "fuel", "napalm"])
	g.proto.cache.clear()
	check(g.proto.tag_count("burn") == 3 and g.proto.tier_of("burn") == 1 and int(g.proto.fx("spread")) == 1, "three burn cards make fire spread")
	g.proto.held.assign(["calibration", "calibration", "calibration"])
	g.proto.cache.clear()
	check(not "calibration" in g.proto.pool(), "an evolved card leaves the pool")
	check(g.proto.tag_count("cull") == 4 and g.proto.tier_of("cull") == 1, "an evolved card counts one extra copy")
	check(is_equal_approx(g.proto.fx("crit"), 0.08 * 4), "evolution adds a fourth copy of the effect")
	# Support cards wait for their key card; crossovers need both builds.
	var gate = fresh()
	gate.start_new()
	check(not "fuel" in gate.proto.pool() and "ignite" in gate.proto.pool(), "burn support waits for Ignite")
	gate.proto.held.assign(["ignite"])
	check("fuel" in gate.proto.pool() and not "magma_core" in gate.proto.pool(), "Ignite opens burn support, not the crossover")
	gate.proto.held.assign(["ignite", "timed_fuse"])
	check("magma_core" in gate.proto.pool(), "Ignite + Timed Fuse open Magma Core")
	# Drafts lean toward the build you run.
	var bias = fresh()
	bias.start_new()
	bias.proto.held.assign(["ignite", "ignite", "fuel"])
	bias.proto.cache.clear()
	var burn_seen: int = 0
	var frost_seen: int = 0
	for i in range(300):
		bias.proto.draw(bias.rng)
		for id in bias.proto.offer:
			if str(Protocol.CARDS[id].t) == "burn":
				burn_seen += 1
			elif str(Protocol.CARDS[id].t) == "frost":
				frost_seen += 1
	check(burn_seen > frost_seen * 2, "drafts lean toward the build you hold")
	var per_tag := {}
	for id in Protocol.CARDS:
		var tag: String = str(Protocol.CARDS[id].t)
		check(tag == "" or Protocol.TAGS.has(tag), "card build is known: " + id)
		per_tag[tag] = int(per_tag.get(tag, 0)) + 1
		for need in Protocol.CARDS[id].get("needs", []) + Protocol.CARDS[id].get("needs_all", []):
			check(Protocol.CARDS.has(need), "prerequisite exists: " + id + " -> " + str(need))
	for tag in Protocol.TAG_ORDER:
		check(int(per_tag.get(tag, 0)) >= 5, "build has at least five cards: " + tag)

	# Mechanics on real threats.
	var m2 = fresh()
	m2.start_new()
	m2.stage = 2
	for i in range(6):
		m2.spawn_enemy(1)
		var foe: Dictionary = m2.enemies[i]
		foe.pos = Vector2(400 + i * 30, 300)
		foe.unit_hp = 1e6
		foe.hp = 1e6
		foe.members = 1
		foe.elite = false
	var target: Dictionary = m2.enemies[0]
	m2.proto.held.assign(["ignite"])
	m2.proto.cache.clear()
	m2.apply_damage(target, 1000.0, 1, 0)
	check(target.has("burn_t") and is_equal_approx(float(target.burn_dps), 150.0), "Ignite: a hit burns 45% of itself over 3 s")
	var before_burn: float = float(target.hp)
	for i in range(11):
		m2.tick_status(target, 0.3)
	check(absf((before_burn - float(target.hp)) - 450.0) < 50.0 and not target.has("burn_t"), "the burn deals its damage, then goes out")
	m2.proto.held.assign(["chill_wave"])
	m2.proto.cache.clear()
	var cold: Dictionary = m2.enemies[1]
	m2.apply_damage(cold, 10.0, 1, 0)
	check(m2.enemy_rate(cold) < 1.0 and m2.enemy_rate(cold) > 0.0, "Cold Front slows")
	for i in range(4):
		m2.apply_damage(cold, 10.0, 1, 0)
	check(float(cold.get("frozen_t", 0.0)) > 0.0 and is_equal_approx(m2.enemy_rate(cold), m2.PACE_FLOOR), "five chill stacks freeze a threat down to the pace floor")
	for i in range(20):
		m2.tick_status(cold, 0.1)
	m2.apply_damage(cold, 10.0, 1, 0)
	check(float(cold.get("chill", 0.0)) == 0.0, "a thawed threat cannot be re-chilled at once")
	m2.proto.held.assign(["cull_line"])
	m2.proto.cache.clear()
	var weak: Dictionary = m2.enemies[2]
	weak.unit_hp = 100.0
	weak.hp = 100.0
	m2.apply_damage(weak, 92.0, 1, 0)
	check(bool(weak.dead), "Cull Line finishes a threat left below 10%")
	m2.proto.held.assign(["conductor", "conductor", "conductor", "conductor", "conductor"])
	m2.proto.cache.clear()
	m2.pending_strikes.clear()
	for i in range(40):
		m2.apply_damage(m2.enemies[3], 100.0, 1, 0)
	check(m2.pending_strikes.any(func(st): return str(st.kind) == "arc" and int(st.hops) >= 2), "Conductor throws hopping arcs")
	var zapped: Array = []
	m2.status_fx.connect(func(kind, _a, _b): zapped.append(kind))
	m2.resolve_strikes()
	check(zapped.count("zap") >= 2, "arcs hop from threat to threat")
	# Burning deaths spread fire; frozen deaths shatter.
	m2.proto.held.assign(["ignite", "wildfire"])
	m2.proto.cache.clear()
	var torch: Dictionary = m2.enemies[3]
	torch.unit_hp = 50.0
	torch.hp = 50.0
	m2.apply_damage(torch, 10.0, 1, 0)
	m2.pending_strikes.clear()
	m2.apply_damage(torch, 1e9, 1, 0)
	check(m2.pending_strikes.any(func(st): return str(st.kind) == "spread"), "a burning death queues spreading fire")
	m2.resolve_strikes()
	check(m2.enemies.any(func(o): return not bool(o.dead) and o.has("burn_t") and int(o.id) != int(torch.id)), "the fire takes on a neighbour")
	m2.proto.held.assign(["chill_wave", "shatter"])
	m2.proto.cache.clear()
	var ice: Dictionary = m2.enemies[4]
	m2.freeze(ice, 2.0)
	m2.pending_strikes.clear()
	m2.apply_damage(ice, 1e9, 1, 0)
	check(m2.pending_strikes.any(func(st): return str(st.kind) == "shatter"), "a frozen death shatters")
	m2.proto.held.assign(["thunderstorm"])
	m2.proto.cache.clear()
	var hp_total: float = 0.0
	for o in m2.enemies:
		if not bool(o.dead):
			hp_total += float(o.hp)
	m2.storm_clock = 0.0
	m2.update_storm(0.1)
	var hp_after: float = 0.0
	for o in m2.enemies:
		if not bool(o.dead):
			hp_after += float(o.hp)
	check(hp_after < hp_total, "Thunderstorm strikes threats")

	# Elemental reactions: a second element on a threat reacts and spends both.
	var rx = fresh()
	rx.start_new()
	rx.stage = 2
	for i in range(5):
		rx.spawn_enemy(1)
		var rx_foe: Dictionary = rx.enemies[i]
		rx_foe.pos = Vector2(500 + i * 25, 300)
		rx_foe.unit_hp = 1e7
		rx_foe.hp = 1e7
		rx_foe.members = 1
		rx_foe.elite = false
		rx_foe.age = 5.0
	var rx_seen: Array = []
	rx.status_fx.connect(func(kind, _a, _b): rx_seen.append(kind))
	rx.proto.held.assign(["ignite"])
	rx.proto.cache.clear()
	var rx_hot: Dictionary = rx.enemies[0]
	rx.apply_damage(rx_hot, 1000.0, 1, 0)
	rx.proto.held.assign(["chill_wave"])
	rx.proto.cache.clear()
	var hot_before: float = float(rx_hot.hp)
	rx.apply_damage(rx_hot, 1000.0, 1, 0)
	check(rx_seen.has("react_vaporize") and not rx_hot.has("burn_t") and not rx_hot.has("chill"), "fire then rx_ice vaporizes and spends both")
	check(hot_before - float(rx_hot.hp) > 1000.0 * 3.0, "Vaporize hits far harder than the plain hit")
	rx.apply_damage(rx_hot, 10.0, 1, 0)
	check(rx_seen.count("react_vaporize") == 1, "a threat cannot react again straight away")
	# Fire + volt: overload knocks the area back.
	var rx_spark: Dictionary = rx.enemies[1]
	rx.proto.held.assign(["ignite"])
	rx.proto.cache.clear()
	rx.apply_damage(rx_spark, 500.0, 1, 0)
	var age_before: float = float(rx.enemies[2].age)
	rx.pending_strikes.clear()
	rx.pending_strikes.append({"kind": "arc", "from": Vector2(rx_spark.pos) + Vector2(0, 4), "id": -1, "amount": 500.0, "weapon": 0, "hops": 1})
	rx.resolve_strikes()
	check(rx_seen.has("react_overload"), "an arc into a burning threat overloads")
	check(float(rx.enemies[2].age) < age_before, "Overload knocks neighbours back")
	# Ice + volt: superconduct makes the area brittle.
	var rx_cold: Dictionary = rx.enemies[3]
	rx_cold.volt_t = 3.0
	rx_cold.erase("react_cd")
	rx.proto.held.assign(["chill_wave"])
	rx.proto.cache.clear()
	rx.apply_damage(rx_cold, 100.0, 1, 0)
	check(rx_seen.has("react_superconduct") and float(rx_cold.get("brittle_t", 0.0)) > 0.0, "rx_ice into a charged threat superconducts")
	check(rx.status_amp(rx_cold) >= 1.4, "brittle threats take 40% more")
	# Explosions react with frozen threats.
	var rx_ice: Dictionary = rx.enemies[4]
	rx_ice.chill = 2.0
	rx_ice.chill_t = 2.0
	var before_blast: float = float(rx_ice.hp)
	rx.pending_strikes.clear()
	rx.pending_strikes.append({"kind": "burst", "from": Vector2(rx_ice.pos) + Vector2(5, 0), "id": -1, "amount": 1000.0, "weapon": 0})
	rx.proto.held.assign([])
	rx.proto.cache.clear()
	rx.resolve_strikes()
	check(rx_seen.has("react_fracture") and before_blast - float(rx_ice.hp) >= 2000.0 * 0.99, "a blast fractures chilled threats for double")
	# Bosses carry rx_ice marks for reactions without freezing.
	var boss_run = fresh()
	boss_run.start_new()
	boss_run.start_boss()
	var rx_boss: Dictionary = boss_run.enemies[0]
	boss_run.proto.held.assign(["chill_wave"])
	boss_run.proto.cache.clear()
	for i in range(8):
		boss_run.apply_damage(rx_boss, 1.0, 1, 0)
	check(float(rx_boss.get("chill", 0.0)) > 0.0 and float(rx_boss.get("frozen_t", 0.0)) <= 0.0, "a rx_boss takes rx_ice marks but never freezes")
	var react_names := {}
	for id in Protocol.REACTIONS:
		react_names[id] = Protocol.REACTIONS[id].n
	check(react_names.size() == 6, "six reactions are defined")

	# Speed clear: an emptied field rushes the wave in and pays for the time saved.
	var fast = fresh()
	fast.start_new()
	fast.stage = 2
	fast.wave = 3
	fast.Campaign.start_wave(fast)
	fast.proto.fork.clear()
	var money_before: float = fast.money
	fast.wave_elapsed = fast.wave_seconds() * 0.4
	fast.pay_speed_clear()
	check(fast.money > money_before, "finishing a wave early pays a speed-clear bonus")
	money_before = fast.money
	fast.wave_elapsed = fast.wave_seconds() * 0.95
	fast.pay_speed_clear()
	check(is_equal_approx(fast.money, money_before), "a wave finished on time pays nothing extra")
	# Builds keep working on colossal threats.
	var cb = fresh()
	cb.start_new()
	cb.stage = 1
	cb.start_boss()
	var colossal: Dictionary = cb.boss_actor()
	cb.proto.held.assign(["chill_wave"])
	cb.proto.cache.clear()
	for i in range(5):
		cb.apply_damage(colossal, 1.0, 1, 0)
	var remaining_before: float = cb.boss_remaining
	var penalty_before: float = cb.boss_penalty
	cb.advance(0.5)
	check(cb.boss_penalty < penalty_before, "ice marks slow the colossal threat's countdown")
	cb.proto.held.assign(["chill_wave", "shatter"])
	cb.proto.cache.clear()
	colossal.erase("react_cd")
	var boss_hp: float = float(colossal.hp)
	colossal.chill = 4.0
	cb.apply_damage(colossal, 100.0, 1, 0)
	check(boss_hp - float(colossal.hp) > 400.0, "Ice Spikes crack a fully marked colossal threat")
	cb.proto.held.assign(["ignite"])
	cb.proto.cache.clear()
	for i in range(8):
		cb.apply_damage(colossal, 10.0, 1, 0)
	check(int(colossal.get("burn_s", 0)) == 6, "colossal threats hold six burn stacks")
	# Failure review: the breach is attributed to what leaked.
	var lk = fresh()
	lk.start_new()
	lk.stage = 2
	lk.spawn_enemy(1)
	var leaker: Dictionary = lk.enemies[0]
	leaker.elite = true
	lk.note_leak(leaker)
	lk.spawn_enemy(1)
	var small: Dictionary = lk.enemies[1]
	small.elite = false
	small.arch = "dart"
	lk.note_leak(small)
	check(str(lk.leak_report().kind) == "elite", "the review names what did the most damage")

	# Shop: one core upgrade far ahead of the rest costs more; builds read the shop's stats.
	var shop = fresh()
	shop.start_new()
	shop.stage = 3
	shop.levels.damage = 60
	shop.levels.reload = 20
	shop.levels.crit = 20
	shop.levels.area = 20
	shop.levels.pierce = 20
	shop.levels.targets = 20
	var growth_rate: float = float(shop.catalog.upgrades[0].cost_growth)
	var plain: float = float(shop.catalog.upgrades[0].base_cost) * pow(growth_rate, 60)
	check(shop.Growth.stack_excess(shop, 0) == 20 and shop.upgrade_cost(0) > plain * 1.9, "warheads 40 levels ahead cost more")
	shop.levels.damage = 35
	check(shop.Growth.stack_excess(shop, 0) == 0, "a modest lead is free")
	shop.proto.held.assign(["conductor"])
	shop.proto.cache.clear()
	shop.levels.crit = 50
	shop.levels.targets = 25
	check(is_equal_approx(shop.crit_arc_bonus(), 0.1) and shop.target_hops() == 2, "crit raises arc chance, targets add hops")

	# Build skills: opened by key cards, cast by hand, each on its own cooldown.
	var sk = fresh()
	sk.start_new()
	sk.stage = 2
	sk.wave = 4
	sk.mode = "wave"
	check(sk.skills_open().is_empty() and not sk.cast_skill("burn"), "no skills before a key card")
	sk.proto.held.assign(["ignite", "chill_wave", "conductor", "timed_fuse", "cull_line"])
	sk.proto.cache.clear()
	check(sk.skills_open() == ["burn", "frost", "shock", "blast", "cull"], "each key card opens its skill")
	for i in range(5):
		sk.spawn_enemy(1)
		var foe2: Dictionary = sk.enemies[i]
		foe2.pos = Vector2(500 + i * 20, 300)
		foe2.unit_hp = 1e7
		foe2.hp = 1e7
		foe2.members = 1
		foe2.elite = false
	var torch2: Dictionary = sk.enemies[0]
	sk.apply_damage(torch2, 3000.0, 1, 0)
	var before_inferno: float = float(torch2.hp)
	check(sk.cast_skill("burn") and float(torch2.hp) < before_inferno, "Inferno erupts the burns at once")
	check(not sk.cast_skill("burn") and float(sk.skill_cd.burn) > 0.0, "a skill waits for its cooldown")
	check(sk.cast_skill("frost", Vector2(540, 300)) and sk.frost_field_slow(sk.enemies[2]) < 1.0, "Frost Field slows what stands in it")
	check(sk.cast_skill("blast") and sk.hair_trigger > 0.0, "Hair Trigger primes every kill")
	var marked: Dictionary = sk.enemies[3]
	marked.unit_hp = 100.0
	marked.hp = 100.0
	check(sk.cast_skill("cull", Vector2(marked.pos)) and marked.has("mark_t"), "Death Mark lands on the clicked threat")
	sk.apply_damage(marked, 50.0, 1, 0)
	check(bool(marked.dead), "a marked threat culls at 30%")
	var hp_storm: float = float(sk.enemies[4].hp)
	sk.cast_skill("shock", Vector2(sk.enemies[4].pos))
	for i in range(140):
		sk.update_skills(1.0 / 60.0)
	check(float(sk.enemies[4].hp) < hp_storm, "Call Lightning strikes the chosen spot")
	# The breakdown names who dealt the damage.
	check(sk.breakdown.has("skill") and sk.breakdown.has("w0"), "damage is credited to skills and weapons")
	var top: Array = sk.breakdown_top(3)
	check(top.size() >= 1 and float(top[0][1]) > 0.0 and float(top[0][1]) <= 1.0, "the breakdown reports shares")

	# With the roguelite layer off (the shipped default), waves never stop for cards or routes.
	var plain_run = Combat.new()
	var stops: Array = []
	plain_run.draft_ready.connect(func(reason): stops.append(reason))
	plain_run.fork_ready.connect(func(): stops.append("fork"))
	plain_run.start_new()
	plain_run.wave = 3
	plain_run.Campaign.next_wave(plain_run)
	plain_run.stage = 1
	plain_run.wave = 2
	plain_run.Campaign.next_wave(plain_run)
	check(Protocol.ROGUELITE or (stops.is_empty() and plain_run.skills_open().is_empty()), "with the layer off there are no drafts, forks or skills")

	# Meta file: buying needs the path and the afterglow; nothing is written when disabled.
	var m = Meta.new()
	m.apply({})
	m.path = "user://protocol_check_meta.json"
	check(not m.can_buy("f_dmg2"), "nodes need their prerequisites")
	m.gain(10)
	check(m.buy("f_dmg1") and m.afterglow == 4, "buying spends afterglow")
	check(not m.buy("f_dmg1"), "a node is bought once")
	check(not m.save(false) and not FileAccess.file_exists(m.path), "disabled store never writes the meta file")
	m.record_victory(0)
	check(m.doom_unlocked == 1 and m.victories == 1, "a victory unlocks the next doom level")
	var applied = Meta.new()
	applied.apply(m.payload())
	check(applied.nodes == m.nodes and applied.afterglow == m.afterglow, "meta payload round-trips")

	print("PROTOCOL_CHECK %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)
