extends SceneTree
# TODO 461: the planetary guns — the classic bodies as guns of their own sockets. Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN461 ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var s = RunState.new()
	s.start(8)
	check(s.leap_bodies().is_empty() and s.body_cards().is_empty(), "the city has no planetary guns")
	s.round_index = 1
	var pick: Array = s.leap_bodies()
	check(pick.size() == 3 and pick.all(func(c): return str(c.type) == "body" and int(c.stage) == 1), "Earth orbit's jump: its three bodies to pick from")
	s.round_index = 2
	pick = s.leap_bodies()
	check(pick.size() == 3 and pick.all(func(c): return int(c.stage) == 2), "the inner planets: three of their five")
	s.round_index = 1
	check(s.apply_card({"type": "body", "stage": 1, "slot": 0}) and s.body_level(1, 0) == 1, "picked: the Moon stands in a planetary socket at level 1")
	check(s.weapons.size() == 1 and s.weapon_slots() == D.WEAPON_SLOTS, "it takes no gun slot")
	check(s.apply_card({"type": "body_up", "stage": 1, "slot": 0, "level": 1}) and s.body_level(1, 0) == 2, "a star more: level 2")
	check(s.card_price({"type": "body", "stage": 1, "slot": 1}) == D.BODY_PRICE[1] and s.card_price({"type": "body_up", "stage": 1, "slot": 0}) == D.upgrade_price(2), "bodies and their stars have prices")
	s.apply_card({"type": "body", "stage": 1, "slot": 1})
	check(s.needs_slot({"type": "body", "stage": 1, "slot": 2}) and not s.apply_card({"type": "body", "stage": 1, "slot": 2}), "two sockets: a third needs one given up")
	check(s.apply_card({"type": "body", "stage": 1, "slot": 2}, 1) and s.body_level(1, 1) == 0 and s.body_level(1, 2) == 1, "replacing one")
	check(s.body_cards().all(func(c): return str(c.type) == "body_up"), "full: only stars on offer")
	var back = RunState.new()
	back.from_save(s.to_save())
	check(back.bodies == s.bodies, "kept in the save")
	# --- in the fight ---
	s = RunState.new()
	s.start(9)
	s.round_index = 1
	s.open_round()
	s.modules = ["warhead"]
	s.apply_card({"type": "body", "stage": 1, "slot": 0})
	var sim = RunCombat.new()
	sim.setup_run(s)
	check(sim.body_converted_at(1, 0) and sim.star_of(1, 0) == 0, "the fight holds it as the classic converted Moon")
	var fed: Array = []
	sim.module_feed.connect(func(id, gun, op, v): if gun == RunCombat.body_gun(1, 0): fed.append(id))
	var fired: Array = []
	sim.body_fired.connect(func(bs, k, _a, _b, _c): fired.append([bs, k]))
	sim.start_fight(s.path[0])
	for i in 60 * 12:
		sim.advance(1.0 / 60.0, false)
	check(fired.any(func(f): return int(f[0]) == 1 and int(f[1]) == 0), "it fires its own attack (tide)")
	check("warhead" in fed, "its hit runs through the chips (the strip hears it as its own gun)")
	# Carried into the next scale.
	sim.end_fight(true)
	s.round_index = 2
	sim.sync_loadout()
	sim.stage = 2
	check(sim.body_converted_at(1, 0) and sim.body_position_at(1, 0, 2) != sim.scene_body_position(1, 0), "in the inner planets it rides the inherited orbit")
	print("RUN461 failures=%d" % failures)
	quit()
