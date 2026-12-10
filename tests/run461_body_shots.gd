extends SceneTree
# TODO 461: the planetary guns on screen — the jump's free pick of three, the planetary sockets in
# the supply stop and the fight strip, a planetary gun firing the classic way, and one carried into
# the next scale. Windowed (--position 5000,5000); the save is never touched; no pointer moves.
# Args: <out dir>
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
	print("RUN461 ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func win_boss(game) -> void:
	game.run.step = D.PATH_LAYERS.size()
	game.run.chosen = game.run.path.size() - 1
	game.on_fight_over(true, false)

func to_pick(game) -> void:
	await wait(.8)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	await until_phase(game, "leap", 5.0)
	await wait(.3)
	game.sim.skip_leap()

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
	game.seed_value = 13
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.run.modules = ["warhead", "opener", "echo", "full", "streak"]
	game.run.money = 30
	game.sim.sync_loadout()
	await wait(.8)
	win_boss(game)
	await to_pick(game)
	check(await until_phase(game, "pick", 3.0), "after the jump: the free pick (not the stop)")
	check(game.pick_cards.size() == 3, "three of Earth's orbits' bodies")
	await wait(1.2)
	await shot("b01_pick_orbit")
	game.take_body(game.pick_cards[0])
	check(game.phase == "shop" and game.run.bodies.size() == 1, "taken: into a planetary socket, then the stop")
	await wait(2.0)
	await shot("b02_shop_orbit")
	game.leave_shop()
	if game.forge_host() != null:
		game.forge_host().skip()   # (the engine between the scales: covered by run465)
	check(await until_phase(game, "fight", 4.0), "into Earth orbit's first fight")
	var fired: Array = []
	game.sim.body_fired.connect(func(bs, k, _a, _b, _c): fired.append(bs))
	await wait(4.0)
	await shot("b03_fight_orbit")
	check(fired.has(1), "the planetary gun fires in the fight")
	# On to the inner planets with a second one, the first carried along.
	for k in [1, 0, 2]:
		if game.run.body_level(1, k) == 0:
			game.run.apply_card({"type": "body", "stage": 1, "slot": k})   # (a second socket's worth: one not held)
			break
	game.sim.end_fight(true)
	await wait(.3)
	win_boss(game)
	await to_pick(game)
	check(await until_phase(game, "pick", 3.0) and game.pick_cards.size() == 3 and int(game.pick_cards[0].stage) == 2, "the inner planets' jump: three of five")
	await wait(1.0)
	game.take_body(game.pick_cards[0])
	check(game.phase == "pick", "both sockets taken: which goes?")
	await wait(.8)
	await shot("b04_replace")
	game.run.apply_card(game.pick_cards[0], 1)
	game.sim.sync_loadout()
	game.set_phase("shop")
	await wait(1.6)
	await shot("b05_shop_inner")
	game.leave_shop()
	if game.forge_host() != null:
		game.forge_host().skip()
	check(await until_phase(game, "fight", 4.0), "into the inner planets' first fight")
	fired.clear()
	await wait(4.5)
	await shot("b06_fight_inner")
	check(fired.has(1) and fired.has(2), "the carried Earth gun and the new one both fire")
	print("RUN461 fails=%d" % fails)
	quit()
