extends SceneTree
# TODO 462 (first batch): the starting points, the streak's cap, the heavy-armour line at the
# supply stop, breaking up a gun. Headless.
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
	print("RUN462 ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var s = RunState.new()
	s.start(3)
	check(D.START_MONEY == 6 and s.money == 6, "a run starts with 6 points")
	# The streak: +0.2 a clean fight, no more than x2.4.
	s.modules = ["streak"]
	for i in 12:
		s.on_fight_end(true)
	check(is_equal_approx(RM.grow(s, "streak"), D.STREAK_MAX) and RM.display(s, "streak").now == "×2.4", "streak: tops out at x2.4 (%s)" % RM.display(s, "streak").now)
	check(str(D.MODULES.streak.text).contains("2.4"), "streak: the card says its cap")
	s.on_fight_end(false)
	check(RM.grow(s, "streak") == 0.0, "streak: still lost on a hit")
	# Heavy armour: the line shows only when this scale's colossus carries it.
	s = RunState.new()
	s.start(4)
	s.rule = "jam"
	check(not RM.armor_short(s, 0), "no heavy armour ahead: no line")
	s.rule = "armor"
	s.modules = []
	check(RM.armor_short(s, 0), "missile 26 against the city's 42: short")
	check(not RM.armor_short(s, 1), "orbital rod 120: through")
	s.modules = ["overclock"]
	check(RM.armor_short(s, 0), "missile + a chip that adds no damage: still short")
	s.modules = ["warhead", "scope"]
	check(not RM.armor_short(s, 0), "+ scope (the boss picked): 53, through")
	s.modules = ["lens"]
	check(RM.armor_short(s, 0), "the lens is not counted against the boss")
	s.modules = ["warhead", "focus"]
	check(not RM.armor_short(s, 0), "the focus runs full on the boss: 38 x1.3 through")
	# The same steps as the formula on the card (RunModules.preview), the scale's power included.
	s.round_index = 1
	s.modules = []
	var steps: Array = RM.preview(s, 0, -1.0, RM.BOSS_MET)
	check(RM.armor_short(s, 0) == (float(steps.back().after) < float(D.ARMOR_FLOOR[1])) and steps.back().id == "scale", "Earth orbit: judged on the formula's own last number, power and all")
	s.round_index = 0
	s.step = D.PATH_LAYERS.size() + 1
	check(s.round_over() and not RM.armor_short(s, 0), "the stop after the colossus: the next rule is unknown, no line")
	# A planetary gun: its own hit as the fight hands it to the chips.
	s = RunState.new()
	s.start(5)
	s.round_index = 1
	s.open_round()
	s.rule = "armor"
	s.apply_card({"type": "body", "stage": 1, "slot": 0})
	var sim = RunCombat.new()
	sim.setup_run(s)
	var hb: float = sim.body_hit_base(1, 0)
	var bsteps: Array = RM.preview(s, RunCombat.body_gun(1, 0), hb, RM.BOSS_MET)
	check(hb > 0.0 and RM.armor_short(s, RunCombat.body_gun(1, 0), hb) == (float(bsteps.back().after) < float(D.ARMOR_FLOOR[1])), "a planetary gun is judged on its own hit (%.0f before the chips)" % hb)
	# Breaking up a gun on offer with every gun slot full: once a stop, for its sale price.
	s = RunState.new()
	s.start(6)
	s.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 1}]
	while s.weapons.size() < s.weapon_slots():
		s.weapons.append({"idx": 3, "level": 1})
	s.shop = [{"slot": 0, "card": {"type": "weapon", "idx": 4}, "locked": false, "sold": false},
		{"slot": 1, "card": {"type": "module", "id": "warhead"}, "locked": false, "sold": false},
		{"slot": 2, "card": {"type": "weapon", "idx": 4}, "locked": false, "sold": false}]
	s.money = 0
	var v: int = s.sell_value({"type": "weapon", "idx": 4})
	check(v == int(s.card_price({"type": "weapon", "idx": 4}) / 2) and v > 0, "a gun on offer breaks up for half its price (%d)" % v)
	check(not s.can_dismantle(1), "a chip on offer cannot be broken up")
	check(s.dismantle(0) and s.money == v and bool(s.shop[0].sold), "broken up: its points, its place empty")
	check(not s.can_dismantle(2) and not s.dismantle(2), "only one a stop")
	s.roll_shop()
	check(not s.dismantled, "the next stop: one again")
	s.weapons = [{"idx": 0, "level": 1}]
	s.shop[0] = {"slot": 0, "card": {"type": "weapon", "idx": 4}, "locked": false, "sold": false}
	check(not s.can_dismantle(0), "a free gun slot: buy it, no breaking up")
	var back = RunState.new()
	s.dismantled = true
	back.from_save(s.to_save())
	check(back.dismantled, "kept in the save")
	# Replacing a gun breaks the old one up for its sale price.
	s = RunState.new()
	s.start(7)
	s.weapons = [{"idx": 0, "level": 2}]
	while s.weapons.size() < s.weapon_slots():
		s.weapons.append({"idx": 1 if s.weapons.size() == 1 else 3, "level": 1})
	var old_val: int = s.weapon_sell_value(0)
	var m0: int = s.money
	check(s.apply_card({"type": "weapon", "idx": 4}, 0) and s.money == m0 + old_val and not s.owns_weapon(0), "replaced: the old gun pays its sale price (%d)" % old_val)
	print("RUN462 done, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
