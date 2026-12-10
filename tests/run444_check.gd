extends SceneTree
# TODO 444 expedition: rules of the run (run_state.gd), the fight's changes (run_combat.gd) and the
# screen opened from the title. Headless; the main scene for the last part.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN444 ", "ok " if ok else "FAIL ", what)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func play(sim, seconds: float = 300.0) -> Dictionary:
	var result := {}
	var cb := func(won: bool, crashed: bool): result.merge({"won": won, "crashed": crashed})
	sim.fight_over.connect(cb)
	var t: float = 0.0
	while result.is_empty() and t < seconds:
		sim.advance(1.0 / 60.0, false)
		t += 1.0 / 60.0
	sim.fight_over.disconnect(cb)
	result["t"] = t
	return result

func run() -> void:
	# --- the run's rules (the Balatro way: plain, elite, boss) ---
	var r = RunState.new()
	r.start(11)
	check(r.weapons.size() == 1 and int(r.weapons[0].idx) == 0 and r.money == D.START_MONEY and r.hp == D.CORE_MAX, "a new run: one missile battery, starting points, a full core")
	# The route (TODO 445): one place, four forks of two, one, then the colossus.
	check(r.path.size() == 11 and str(r.path[10].kind) == "boss" and int(r.path[10].zone) == D.ZONES, "a scale's route: ten places and the colossus")
	var places: Array = r.path.slice(0, 10).map(func(x): return int(x.zone))
	places.sort()
	check(places == range(10), "the route uses all ten places of the scale, each once")
	var counts: Array = []
	for st in D.PATH_LAYERS.size() + 1:
		counts.append(r.path.filter(func(x): return int(x.step) == st).size())
	check(D.ROUTES.any(func(rt): return rt.widths + [1] == counts), "steps: one of the three route shapes, then the colossus (TODO 478)")
	check(r.choices().size() == 1 and r.chosen == -1, "at the start one place is open")
	check(r.rules().size() == 1, "the colossus has one rule, known from the start")
	check(not r.choose(1) and r.choose(0) and r.current() == r.path[0], "only an open place can be chosen")
	r.fight_won(false)
	check(r.step == 1 and r.chosen == -1 and r.choices().size() == r.next_of(0).size() and r.choices().size() >= 2, "the first place held: the places it leads on to open (TODO 478)")
	var fork: Array = r.choices()
	r.choose(int(fork[1]))
	var tag0: String = str(r.path[int(fork[1])].tag)
	var cash0: int = r.money
	r.fight_won(false)
	check(str(r.path[int(fork[0])].state) == "missed" and str(r.path[int(fork[1])].state) == "done", "the other place of the fork is passed by")
	check(r.last_pay.get("tag", "") == tag0, "winning a place gives its bonus (%s)" % (tag0 if tag0 != "" else "none"))
	var elites: int = r.path.filter(func(x): return str(x.kind) == "big").size()
	check(elites >= 1 and str(r.path[9].kind) == "big", "some places are elite fights; the last before the colossus always")
	check(r.path.filter(func(x): return str(x.kind) == "big").all(func(x): return str(x.tag) != ""), "an elite fight always carries a bonus")
	var e_node: Dictionary = r.path[9]
	check(r.enemy_mult(e_node) > r.enemy_mult(r.path[0]), "later and elite places are harder")
	r.apply_tag("coupon")
	r.roll_shop()
	check(r.coupon and r.price_now(r.shop[0].card) == 0, "the coupon: the next shop's first buy is free")
	r.money = 0
	check(r.buy(0) and not r.coupon, "buying with the coupon uses it up")
	# Pay after a fight: base, clean bonus, interest; then the shop.
	r.start(11)
	r.path[0].tag = ""
	r.money = 10
	r.choose(0)
	r.fight_won(true)
	var base: int = D.BLINDS.small.cash
	check(r.money == 10 + base + D.CLEAN_CASH and r.step == 1, "a clean plain fight in the city: its pay, the clean bonus, no interest (TODO 478)")
	check(r.shop.size() == D.SHOP_ITEMS and r.packs.size() >= 1 and r.packs.size() <= 2 and not r.repaired, "every fight won opens a supply stop: the cards, one or two packs (TODO 474), a repair")
	check(not r.order_offer.is_empty(), "each scale puts a standing order on offer")
	r.money = 50
	r.packs = [{"id": "module", "sold": false, "locked": false}, {"id": "weapon", "sold": false, "locked": false}]
	var opened: Array = r.buy_pack(0)
	check(opened.size() == D.PACKS.module.n and opened.all(func(c): return str(c.type) == "module") and bool(r.packs[0].sold), "a chip pack opens on its chips (TODO 474)")
	r.close_pack()
	var oid: String = str(r.order_offer.id)
	check(r.buy_order() and oid in r.orders and bool(r.order_offer.sold), "buying the standing order keeps it for the run")
	r.orders = ["slot_gun", "slot_chip", "discount"]
	check(r.weapon_slots() == D.WEAPON_SLOTS + 1 and r.module_slots() == D.MODULE_SLOTS + 1, "the slot orders add a gun place and a module slot")
	r.coupon = false
	check(r.price_now({"type": "repair"}) == D.REPAIR_PRICE - 1, "the discount order: one off")
	r.orders = []
	r.money = 80
	check(r.interest() == 0, "the city pays no interest (TODO 478)")
	r.round_index = 1
	check(r.interest() == D.INTEREST_CAP, "interest stops at the cap")
	r.modules = ["bonds"]
	check(r.interest() == D.INTEREST_CAP_BONDS, "war bonds raise the cap")
	r.round_index = 0
	r.modules = []
	# Slots: a full gun rack asks which to replace.
	r.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 1}, {"idx": 4, "level": 1}]
	var card := {"type": "weapon", "idx": 3}
	check(r.needs_slot(card) and not r.apply_card(card), "three guns: a fourth needs a slot to replace")
	check(r.apply_card(card, 1) and r.owns_weapon(3) and not r.owns_weapon(1), "replacing a gun")
	check(r.apply_card({"type": "upgrade", "idx": 3}) and r.weapon_level(3) == 2, "an upgrade raises the level")
	r.money = 30
	r.roll_shop()
	r.money = 30   # (the market may have given a few points)
	r.toggle_lock(0)
	var kept: Dictionary = r.shop[0].card.duplicate()
	var cost: int = r.refresh_cost
	check(r.refresh_shop() and r.money == 30 - cost and r.refresh_cost == cost + 1, "a refresh costs and gets dearer")
	check(r.shop[0].card.hash() == kept.hash(), "a locked slot survives the refresh")
	r.hp = 40.0
	var before_money: int = r.money
	check(r.buy_repair() and r.money == before_money - D.REPAIR_PRICE and r.hp == 40.0 + D.REPAIR_AMOUNT and not r.buy_repair(), "a repair, once per supply stop")
	r.weapons = [{"idx": 0, "level": 1}]
	check(not r.sell_weapon(0), "the last gun cannot be sold")
	# The boss ends the scale; the last one ends the run.
	r.round_index = 0
	r.step = D.PATH_LAYERS.size()
	check(r.choose(10), "the colossus opens after the last place")
	r.fight_won(false)
	check(r.round_index == 1 and not r.over and r.round_over(), "the colossus down: the next scale after this shop")
	r.open_round()
	check(r.step == 0 and str(r.path[0].state) == "upcoming" and r.choices().size() == 1, "a new scale: a new route")
	r.round_index = D.ROUNDS - 1
	r.step = D.PATH_LAYERS.size()
	r.choose(10)
	r.fight_won(false)
	check(r.over and r.won, "the last round's boss ends the run, won")

	# --- the fight ---
	var s = RunState.new()
	s.start(5)
	var sim = RunCombat.new()
	sim.setup_run(s)
	check(sim.mode == "run_idle" and sim.owned[0] and not sim.owned[1], "the fight idles until a zone is chosen; the loadout is the run's")
	var base_dmg: float = sim.shot_damage(0)
	s.modules = ["lone"]
	# (TODO 457: the chips work on the shot as it is fired, run_modules.gd: one gun of three places, two empty)
	var lone_v: float = float(load("res://scripts/run/run_modules.gd").pipeline(sim, 0, {}, base_dmg, {}).value)
	check(is_equal_approx(lone_v, base_dmg * pow(D.LONE_STEP, s.weapon_slots() - s.weapons.size())), "lone gun: x1.6 for each empty gun place")
	s.modules = ["overclock"]
	check(is_equal_approx(sim.shot_interval(0), float(D.WEAPONS[0].interval) / 1.25), "overclock: +25% fire rate")
	s.modules = []
	# A hard fight with the starting gun: the core takes hits and keeps them. (TODO 510 made the early scales' first
	# places light enough for the starting gun alone, so the hard fight is the fifth scale's first place.)
	s.round_index = 4
	sim.start_fight(s.path[0])
	check(sim.mode == "wave" and sim.health == s.hp, "a fight starts with the run's core")
	var res: Dictionary = play(sim)
	check(not res.is_empty() and sim.mode == "run_idle", "the fight ends by itself (%.0f s)" % float(res.t))
	check(s.hp < D.CORE_MAX, "threats that got through stay off the core (%.0f left)" % s.hp)
	# Dash: nothing that gets through hurts.
	s.hp = 100.0
	s.modules = ["dash"]
	sim.start_fight(s.path[1])
	sim.dash_t = 99.0
	var leak := {"elite": false, "kind": "rock", "arch": "swarm", "members": 1, "initial_members": 1}
	check(sim.breach_damage(leak) == 0.0, "quantum dash: leaks do no harm")
	sim.dash_t = 0.0
	check(sim.breach_damage(leak) == D.LEAK.swarm, "a plain leak costs its share")
	check(sim.cast_run_skill("dash") and float(sim.run_cd.dash) == D.SKILL_COOLDOWN.dash and not sim.cast_run_skill("dash"), "a skill casts once, then cools down")
	sim.end_fight(true)
	# Boss rules.
	s.round_index = 0
	s.step = D.PATH_LAYERS.size()
	s.choose(10)
	s.rule = "armor"
	s.hp = 100.0
	sim.start_boss_fight()
	var boss: Dictionary = sim.boss_actor()
	check(not boss.is_empty() and is_equal_approx(float(boss.hp), D.BOSS_HP * s.boss_mult()), "the boss has the run's health")
	var hp0: float = float(boss.hp)
	# (TODO 457: the floor is fixed per scale, D.ARMOR_FLOOR, not a share of the colossus's health)
	sim.apply_damage(boss, sim.armor_floor() * .5, 1, 0)
	check(is_equal_approx(hp0 - float(boss.hp), sim.armor_floor() * .5 * .25), "heavy armour: a light round does a quarter of its damage (TODO 477)")
	sim.apply_damage(boss, sim.armor_floor() * 2.0, 1, 1)
	check(float(boss.hp) < hp0, "heavy armour: a heavy round gets through")
	s.rule = "jam"
	check(is_equal_approx(sim.skill_cd_scale(), .5), "signal jam: skills cool at half speed")
	s.rule = "split"
	sim.split_spawning = true
	sim.spawn_escorts(3, false)
	sim.split_spawning = false
	var hp1: float = float(boss.hp)
	sim.apply_damage(boss, 100.0, 1, 1)
	check(absf((hp1 - float(boss.hp)) - 30.0) < 1.0, "split shield: guards up, the boss takes 30%")
	# The countdown (TODO 454): the colossus reaching the core loses the fight; while the run has
	# rewinds, one is spent and (TODO 503) the run goes back to the stop before the colossus, to fight it again
	# from the chart; with none left the run ends.
	s.rewinds = 1
	sim.fail_stage()
	check(sim.mode == "run_idle" and s.rewinds == 0 and s.chosen == -1, "a lost boss fight takes a rewind and goes back to the stop")
	s.choose(int(s.choices()[0]))
	sim.start_boss_fight()
	check(sim.mode == "boss" and not sim.boss_actor().is_empty(), "from the stop, the colossus again")
	var lost := {}
	var cb2 := func(won: bool, crashed: bool): lost.merge({"won": won})
	sim.fight_over.connect(cb2)
	sim.fail_stage()
	sim.fight_over.disconnect(cb2)
	check(lost.has("won") and not bool(lost.won), "no rewinds left: the fight is lost (the run ends)")

	# --- the classic fight is untouched ---
	var classic = Combat.new()
	classic.start_new(9)
	check(classic.shot_damage(0) == 50.0 * classic.damage_multiplier() * classic.launcher_count() * classic.salvo_packets(0), "the classic gun's numbers are the classic ones")

	# --- the screen, from the title ---
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	for i in 5:
		await process_frame
	main.show_title()
	await process_frame
	check(main.title_screen.new_button.name == "Menu01", "the expedition is the title's first entry")
	main.open_expedition()
	for i in 5:
		await process_frame
	var game = main.expedition.get_child(0)
	check(is_instance_valid(game) and game.phase == "map" and not main.is_processing() and not main.cockpit.is_processing_input(), "the expedition opens over the title; the title rests")
	check(is_instance_valid(game.chart) and game.chart.get_parent() == game, "the screen opens on the zone chart")
	var until1: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until1 and game.chart.clock < .6:
		await process_frame
	game.chart.choose_slot(0)
	check(game.run.chosen == 0 and game.chart.leaving >= 0.0, "picking the open place: the chart dives into it")
	var until: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		await process_frame
	check(game.phase == "fight" and game.sim.mode == "wave" and not is_instance_valid(game.chart), "the dive lands in its fight")
	game.sim.end_fight(true)
	await process_frame
	check(game.phase == "cashout" and game.run.step == 1, "a fight won: the cash-out first")
	game.cashout.go_on()
	game.cashout.go_on()
	var until3: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until3 and game.phase != "shop":
		game.cashout.go_on() if is_instance_valid(game.cashout) else null
		await process_frame
	check(game.phase == "shop", "collecting the cash-out opens the shop")
	game.leave_shop()
	check(game.phase == "map" and is_instance_valid(game.chart) and game.run.choices().size() in [2, 3], "leaving the shop: back to the chart, a fork of two or three")
	var until2: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until2 and game.chart.clock < .6:
		await process_frame  # (headless, the chart's first frames are slow)
	var picks: Array = game.run.choices()
	game.chart.choose_slot(1)
	# (Headless the chart has no size, so left/right on screen is not testable here; the shots are.)
	check(game.run.chosen in picks, "key 2: one of the fork's two places")
	game.sim.stage = 0
	game.run.round_index = 1
	game.sim.start_fight(game.run.current())
	check(game.sim.stage == 1 and game.sim.mode == "wave", "the second scale fights in Earth's orbit (the classic chapter 2)")
	for i in 120:
		game.sim.advance(1.0 / 60.0, false)
	check(game.sim.enemies.size() > 0 or game.sim.spawn_left < game.sim.wave_size(), "Earth's orbit spawns its own threats (shot down already, or on the field)")
	game.run.round_index = 0
	main.close_expedition()
	await process_frame
	check(not is_instance_valid(main.expedition) and main.is_processing() and main.cockpit.is_processing_input() and main.menu == "title", "closing returns to the title")
	print("RUN444 failures=", failures)
	quit()
