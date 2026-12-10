extends SceneTree
# TODO 486: the supply packs as line crystals, photographed in the game. The shelf with the three kinds
# (two shots: a stop shows two packs at most), each pack torn open (the frame where it splits), and the
# rare pack's tear up close. Windowed (--position 5000,5000);
# the save and the profile are never touched; no pointer moves. Args: <out dir>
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
	print("RUN486S ", "ok " if ok else "FAIL ", what)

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
	game.seed_value = 19
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 2}, {"idx": 4, "level": 1}]
	game.run.modules = ["warhead", "gambler", "dice"]
	game.sim.sync_loadout()
	await wait(.8)
	game.run.choose(int(game.run.choices()[0]))
	game.on_fight_over(true, false)
	await wait(.8)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	check(await until_phase(game, "shop", 5.0), "the supply stop")
	var r = game.run
	var sn = shop_node(game)
	r.free_pack_used = true
	for shelf in [["weapon", "module"], ["module", "rare"]]:
		r.money = 30
		r.packs = []
		for id in shelf:
			r.packs.append({"id": id, "sold": false, "locked": false})
		sn.rebuild()
		await wait(2.2)
		await shot("a_shelf_%s_%s" % shelf)
	for id in ["weapon", "module", "rare"]:
		r.money = 30
		r.packs = [{"id": id, "sold": false, "locked": false}]
		sn.rebuild()
		await wait(1.6)
		var money0: int = r.money
		sn.open_pack(0, null)
		await wait(1.12)   # (TODO 487: the crystal splits at .95 s of the show)
		await shot("b_tear_%s" % id)
		if id == "rare":
			await wait(.25)
			await shot("c_tear_rare_later")
		await wait(1.6)
		check(r.open_cards.size() > 0 and money0 - r.money == r.pack_price(id), "the %s pack: paid, its cards shown" % id)
		r.close_pack()
		sn.rebuild()
		await wait(.8)
	print("RUN486S fails=%d" % fails)
	quit()
