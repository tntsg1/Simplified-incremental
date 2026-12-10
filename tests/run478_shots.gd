extends SceneTree
# TODO 478, photographed: the three route shapes on the chart (the next three steps showing their kinds),
# the city's shop (no interest, the first pack free), the engine chips on the shelf and grown on the
# strip, a fight with big numbers in Chinese, the fight's speed (1x/2x/3x, Tab). Windowed (--position
# 5000,5000); the save and the profile are never touched; no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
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
	print("RUN478S ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func shop_node(game):
	for c in game.layers["shop"].get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_shop.gd"):
			return c
	return null

func key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)

func show_map(game, scale_i: int) -> void:
	game.run.round_index = scale_i
	game.run.step = 0
	game.run.chosen = -1
	game.sim.stage = scale_i
	game.sim.sync_loadout()
	if is_instance_valid(game.chart):
		game.chart.queue_free()
		game.chart = null
	game.set_phase("map")

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	RunSave.use_memory()
	RunProfile.use_memory({})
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
	game.seed_value = 41
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.run.money = 30
	game.sim.sync_loadout()
	await wait(.6)
	# --- the three shapes of route ---
	var shapes_done: Array = []
	var seed_at: int = 1
	for want in D.ROUTES:
		var found: bool = false
		for tries in 300:
			game.run.rng.seed = seed_at
			seed_at += 1
			game.run.round_index = 3
			game.run.rule_rolled_for = 3
			game.run.open_round()
			var widths: Array = []
			for li in D.PATH_LAYERS.size():
				widths.append(game.run.path.filter(func(n): return int(n.step) == li).size())
			if widths == want.widths and game.run.route_crossings() == 0:
				found = true
				break
		check(found, "a route of shape %s with no crossing" % str(want.widths))
		if is_instance_valid(game.chart):
			game.chart.queue_free()
			game.chart = null
		game.sim.stage = 3
		game.set_phase("map")
		await wait(3.2)
		await shot("map_shape_%s" % "".join(want.widths.map(func(w): return str(w))))
		shapes_done.append(str(want.widths))
	# a walk: the first two places held, the way on drawn, the next three steps showing their kinds
	var r = game.run
	r.choose(int(r.choices()[0]))
	r.fight_won(true, false, 0)
	var pick: int = int(r.choices()[0])
	r.choose(pick)
	r.fight_won(true, false, 0)
	if is_instance_valid(game.chart):
		game.chart.queue_free()
		game.chart = null
	game.set_phase("map")
	await wait(3.2)
	check(r.choices() == r.next_of(pick).filter(func(j): return str(r.path[j].state) == "upcoming"), "two places held: only the places the second leads on to are open")
	await shot("map_midway")
	# --- the city's shop: no interest, the first pack free ---
	game.run.round_index = 0
	game.run.free_pack_used = false
	game.run.open_round()
	game.run.choose(int(game.run.choices()[0]))
	game.on_fight_over(true, false)
	await wait(.8)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	check(await until_phase(game, "shop", 5.0), "the city's stop")
	await wait(2.0)
	await shot("shop_city_free_pack")
	# --- the engine chips: on the shelf, and grown on the strip ---
	var rr = game.run
	rr.shop[0].card = {"type": "module", "id": "breeder"}
	rr.shop[0].sold = false
	rr.shop[1].card = {"type": "module", "id": "compound"}
	rr.shop[1].sold = false
	rr.shop[2].card = {"type": "module", "id": "overflow"}
	rr.shop[2].sold = false
	shop_node(game).rebuild()
	await wait(2.0)
	await shot("engine_chips_on_shelf")
	rr.modules = ["warhead", "breeder", "profit", "compound", "overflow"]
	rr.mod_state["breeder"] = {"grow": 3.45, "count": 0, "sell": 0, "mark": ""}
	rr.mod_state["profit"] = {"grow": 1.27, "count": 0, "sell": 0, "mark": ""}
	rr.mod_state["compound"] = {"grow": 7.9, "count": 0, "sell": 0, "mark": ""}
	game.sim.sync_loadout()
	shop_node(game).rebuild()
	await wait(2.0)
	await shot("engine_chips_grown")
	# --- a fight: big numbers, the speed ---
	game.leave_shop()
	await wait(.8)
	game.run.round_index = 8
	game.run.open_round()
	game.sim.stage = 8
	game.sim.sync_loadout()
	if is_instance_valid(game.chart):
		game.chart.queue_free()
		game.chart = null
	game.run.step = D.PATH_LAYERS.size()
	game.run.chosen = game.run.path.size() - 1
	game.play_node()
	await wait(2.0)
	check(game.speed == 1, "a fight starts at the speed the profile says (1)")
	await shot("fight_speed_1")
	var t0: float = float(game.sim.elapsed)
	key(KEY_TAB)
	await wait(.3)
	check(game.speed == 2 and int(RunProfile.setting("speed", 1)) == 2, "Tab: x2, kept in the profile (in memory under a test)")
	var t1: float = float(game.sim.elapsed)
	await wait(2.0)
	var gain2: float = float(game.sim.elapsed) - t1
	key(KEY_TAB)
	await wait(.3)
	check(game.speed == 3, "Tab again: x3")
	var t2: float = float(game.sim.elapsed)
	await wait(2.0)
	var gain3: float = float(game.sim.elapsed) - t2
	check(gain3 > gain2 * 1.2 and gain2 > 2.6, "the sim's clock runs faster: x2 gave %.1f s in 2 s, x3 gave %.1f s" % [gain2, gain3])
	await shot("fight_speed_3_big_numbers")
	key(KEY_TAB)
	await wait(.3)
	check(game.speed == 1, "and round to x1 again")
	print("RUN478S fails=%d" % fails)
	quit()
