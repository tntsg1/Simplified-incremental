extends SceneTree
# TODO 459: between two scales. A scale's colossus down -> the cash-out -> the classic scale jump
# (battlefield.gd mode "transition") -> the supply stop -> the core's engine starts (zone_warp.gd)
# -> straight into the next scale's first fight, no chart. City -> Earth orbit with key frames;
# Earth orbit -> inner solar system with the jump skipped by Enter. Windowed (--position 5000,5000);
# the save is never touched; no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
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
	print("RUN459 ", "ok " if ok else "FAIL ", what)

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up := InputEventKey.new()
	up.keycode = code
	up.pressed = false
	root.push_input(up)

func win_boss(game) -> void:
	# The scale's colossus is the chosen place, and it falls.
	var r = game.run
	r.step = D.PATH_LAYERS.size()
	r.chosen = r.path.size() - 1
	game.on_fight_over(true, false)
	if game.phase == "receipt" and is_instance_valid(game.receipt):
		game.receipt.finish()   # (TODO 500: the chain receipt plays first after a fight with shots in it)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func collect(game) -> void:
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.5)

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
	game.seed_value = 7
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.run.modules = ["warhead", "opener", "echo", "full", "streak"]
	game.sim.sync_loadout()
	await wait(1.0)
	# --- city -> Earth orbit, every step shown ---
	win_boss(game)
	check(game.phase == "cashout" and game.run.round_index == 1, "the city colossus down: the cash-out first")
	await wait(1.0)
	await collect(game)
	check(await until_phase(game, "leap", 6.0), "collected: the scale jump plays (not the shop)")
	check(game.sim.mode == "transition" and int(game.sim.stage) == 0, "the jump runs from the city (sim stage 0, mode transition)")
	for k in [["leap_1", .5], ["leap_2", 3.6], ["leap_3", 5.8]]:
		while float(game.sim.mode_time) < float(k[1]) and game.phase == "leap":
			await process_frame
		await shot(str(k[0]))
	check(await until_phase(game, "pick", 4.0), "the jump over: first the free planetary gun (TODO 461)")
	game.take_body(game.pick_cards[0])
	check(game.phase == "shop", "then the supply stop between the scales")
	check(int(game.sim.stage) == 1 and game.sim.mode == "run_idle", "the field stands in Earth orbit behind the stop")
	await wait(1.6)
	await shot("shop_between")
	game.leave_shop()
	check(game.phase == "forge", "leaving the stop: the engine is started by hand first (TODO 465)")
	game.forge_host().skip()
	await process_frame
	check(game.phase == "launch", "then the jump (no chart)")
	await wait(.32)
	await shot("launch_1")
	await wait(.3)
	await shot("launch_2")
	check(await until_phase(game, "fight", 3.0), "the jump lands in a fight")
	await wait(.35)
	await shot("launch_3")
	check(game.run.round_index == 1 and int(game.run.current().get("step", -1)) == 0 and int(game.sim.stage) == 1 and game.sim.mode == "wave", "it is Earth orbit's first place (route step 0)")
	check(not is_instance_valid(game.chart), "no chart on the way")
	await wait(1.5)
	await shot("first_fight_orbit")
	# --- Earth orbit -> inner solar system, the jump skipped ---
	game.sim.end_fight(true)
	await wait(.3)
	win_boss(game)
	check(game.phase == "cashout" and game.run.round_index == 2, "Earth orbit's colossus down: the cash-out")
	await wait(1.0)
	await collect(game)
	check(await until_phase(game, "leap", 6.0) and int(game.sim.stage) == 1, "the jump from Earth orbit")
	await wait(1.0)
	key(KEY_ENTER)
	check(await until_phase(game, "pick", 1.5), "Enter skips the jump")
	game.set_phase("shop")
	check(int(game.sim.stage) == 2, "the field stands in the inner solar system")
	await wait(.8)
	game.leave_shop()
	if game.forge_host() != null:
		game.forge_host().skip()   # (the engine: covered by run465)
	check(await until_phase(game, "fight", 4.0) and game.run.round_index == 2 and int(game.run.current().get("step", -1)) == 0 and int(game.sim.stage) == 2, "straight into the inner solar system's first fight")
	await wait(1.2)
	await shot("first_fight_inner")
	print("RUN459 fails=%d" % fails)
	quit()
