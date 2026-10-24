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
	c.proto.reset(nodes, doom)
	return c

func run() -> void:
	# Plain run: no draft at the start, a draft at wave 5, one per chapter.
	var c = fresh()
	var drafts: Array = []
	c.draft_ready.connect(func(reason): drafts.append(reason))
	c.start_new()
	check(drafts.is_empty(), "no opening draft without the star node")
	var base_damage: float = c.damage_multiplier()
	c.wave = 4
	c.Campaign.next_wave(c)
	check(drafts == ["wave"] and c.proto.offer.size() == 3, "wave 5 offers three cards")
	var offered: Array = c.proto.offer.duplicate()
	var unique := {}
	for id in offered:
		unique[id] = true
	check(unique.size() == 3, "offered cards are distinct")
	for id in offered:
		check(str(Protocol.CARDS[id].get("lock", "")) == "", "legendary cards stay locked without the node")
	c.retry()
	c.wave = 4
	c.Campaign.next_wave(c)
	check(drafts.size() == 1, "retrying a wave never deals another draft")

	# Card effects fold into the formulas.
	c.proto.offer.assign(["high_explosive", "quick_load", "bulk_order"])
	check(c.take_card("high_explosive"), "take an offered card")
	check(is_equal_approx(c.damage_multiplier(), base_damage * 1.2), "High Explosive: damage x1.2")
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
	check(is_equal_approx(c.damage_multiplier(), base_damage * 1.44), "copies stack multiplicatively")
	var crit: float = c.crit_chance()
	c.proto.offer.assign(["calibration"])
	c.take_card("calibration")
	check(is_equal_approx(c.crit_chance(), crit + 0.08), "Sight Calibration: +8% crit")
	var money: float = c.money
	c.wave_total = 100
	c.proto.offer.assign(["windfall"])
	c.take_card("windfall")
	check(c.money > money, "Windfall pays at once")

	# Save round-trip keeps cards, drafts and doom.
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
	var no_mid = fresh([], 6)
	var mid_drafts: Array = []
	no_mid.draft_ready.connect(func(reason): mid_drafts.append(reason))
	no_mid.start_new()
	no_mid.wave = 4
	no_mid.Campaign.next_wave(no_mid)
	check(mid_drafts.is_empty(), "doom 6 removes the wave 5 draft")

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
