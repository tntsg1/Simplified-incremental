extends SceneTree
# TODO 465: between two scales the core's engine is started by hand — the campaign's own machine
# (core_forge.gd, hosted by run_forge_host.gd) — after the supply stop's 出发 and before the jump.
# The order: colossus → cash-out → jump → free pick → stop → engine → warp → the new scale's first
# fight. The machine runs itself if left (E runs the current job), and the jump's skip key skips it.
# Windowed (--position 5000,5000); the save and the profile are never touched; no pointer moves.
# Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const Forge = preload("res://scripts/core_forge.gd")
var out: String = ""
var fails: int = 0

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RUN465 ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func win_boss(game) -> void:
	game.run.step = D.PATH_LAYERS.size()
	game.run.chosen = game.run.path.size() - 1
	game.on_fight_over(true, false)

func to_shop(game, trail: Array) -> void:
	await wait(.8)
	trail.append(game.phase)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	await until_phase(game, "leap", 5.0)
	trail.append(game.phase)
	await wait(.3)
	game.sim.skip_leap()
	await until_phase(game, "pick", 3.0)
	trail.append(game.phase)
	game.take_body(game.pick_cards[0])
	await wait(.6)
	trail.append(game.phase)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.6)
	main.open_expedition()
	await wait(.5)
	var game = main.expedition.get_child(0)
	game.seed_value = 17
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.sim.sync_loadout()
	await wait(.8)
	# The city colossus down: cash-out, jump, pick, stop, then the engine.
	var trail: Array = []
	win_boss(game)
	await to_shop(game, trail)
	game.leave_shop()
	trail.append(game.phase)
	check(trail == ["cashout", "leap", "pick", "shop", "forge"], "the order: cash-out → jump → pick → stop → engine (%s)" % " → ".join(trail))
	var host = game.forge_host()
	check(host != null and host.forge is Forge, "the campaign's own machine (core_forge.gd), hosted")
	check(int(game.sim.stage) == 1, "the field keeps standing in the new scale behind the machine")
	await wait(4.2)
	var types: Array = host.forge.ops.map(func(o): return str(o.type))
	check(host.forge.phase == "work" and types == ["button", "lever", "throttle"] and host.forge.cylinders == 3, "out to Earth orbit: the campaign's work for leaving the city (%s, %d cylinders)" % [", ".join(types), host.forge.cylinders])
	await wait(.6)
	await shot("f01_engine_city_to_orbit")
	# Left alone it runs itself (E hands each job over at once).
	var t0: int = Time.get_ticks_msec()
	while game.phase == "forge" and Time.get_ticks_msec() - t0 < 40000:
		if is_instance_valid(host) and host.forge.phase == "work":
			host.forge.hand_it_over()
		await wait(.25)
	check(game.phase in ["launch", "fight"] and game.run.round_index == 1, "the engine runs: on to the jump (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0))
	check(await until_phase(game, "fight", 5.0) and int(game.sim.stage) == 1 and not game.sim.gate_wait, "the warp lands in Earth orbit's first fight")
	# The inner planets: the jump's skip key skips the machine.
	game.sim.end_fight(true)
	await wait(.3)
	trail.clear()
	win_boss(game)
	await to_shop(game, trail)
	game.leave_shop()
	check(game.phase == "forge", "leaving the second stop: the engine again")
	await wait(3.8)
	host = game.forge_host()
	var types2: Array = host.forge.ops.map(func(o): return str(o.type))
	check(types2 == ["plug", "wheel", "throttle"], "out to the inner planets: the campaign's work for leaving Earth (%s)" % ", ".join(types2))
	await shot("f02_engine_orbit_to_inner")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	await wait(.3)
	var c0: float = float(host.forge.clock)
	await wait(.5)
	check(game.phase == "pause" and is_equal_approx(float(host.forge.clock), c0), "Esc: the pause holds the machine")
	var esc2 := InputEventKey.new()
	esc2.keycode = KEY_ESCAPE
	esc2.pressed = true
	root.push_input(esc2)
	await wait(.3)
	check(game.phase == "forge", "Esc again: back at the machine")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	root.push_input(ev)
	await wait(.2)
	check(game.phase in ["launch", "fight"], "Enter (the jump's skip key) skips the engine")
	check(await until_phase(game, "fight", 5.0) and game.run.round_index == 2 and int(game.sim.stage) == 2, "and the warp lands in the inner planets' first fight")
	print("RUN465 fails=%d" % fails)
	quit()
