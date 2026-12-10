extends SceneTree
# TODO 489: frame rate in real time (no movie): the supply stop with packs on its shelf (3 s), then each
# pack opened (its live 3D crystal) through to its cards. Prints the mean fps, the slowest frame and the
# share of frames over 1/60 s, per phase. Windowed (--position 5000,5000), the pointer never moved. Windowed (--position 5000,5000);
# the save and the profile are never touched; no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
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
	print("RUN489P ", "ok " if ok else "FAIL ", what)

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

func frames(n: int) -> void:
	for i in n:
		await process_frame

func measure(label: String, seconds: float) -> void:
	var times: Array = []
	var last: int = Time.get_ticks_usec()
	var end: int = last + int(seconds * 1000000.0)
	while Time.get_ticks_usec() < end:
		await process_frame
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
	var total: float = 0.0
	var worst: float = 0.0
	var slow: int = 0
	for ms in times:
		total += ms
		worst = maxf(worst, ms)
		if ms > 17.5:
			slow += 1
	print("RUN489P %s: %d frames, mean %.1f fps (%.2f ms), slowest %.1f ms, over 17.5 ms: %d (%.1f%%)" % [label, times.size(), 1000.0 * times.size() / total, total / times.size(), worst, slow, 100.0 * slow / maxf(1, times.size())])

func run() -> void:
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
	game.seed_value = 19
	game.new_run()
	game.sim.sync_loadout()
	await wait(.8)
	game.run.choose(int(game.run.choices()[0]))
	game.on_fight_over(true, false)
	await wait(.8)
	for i in 6:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	check(await until_phase(game, "shop", 5.0), "the supply stop")
	var r = game.run
	var sn = shop_node(game)
	r.free_pack_used = true
	print("RUN489P vsync mode %d, screen refresh %.0f Hz, renderer %s" % [DisplayServer.window_get_vsync_mode(), DisplayServer.screen_get_refresh_rate(), RenderingServer.get_current_rendering_method()])
	for id in ["weapon", "module", "rare"]:
		r.money = 30
		r.packs = [{"id": id, "sold": false, "locked": false}, {"id": "rare" if id != "rare" else "module", "sold": false, "locked": false}]
		sn.rebuild()
		await wait(1.5)
		await measure("shop (%s + %s on the shelf)" % [id, str(r.packs[1].id)], 3.0)
		sn.open_pack(0, null)
		await measure("opening %s (to its cards)" % id, 2.5)
		r.close_pack()
		sn.rebuild()
		await wait(.6)
	print("RUN489P fails=%d" % fails)
	quit()
