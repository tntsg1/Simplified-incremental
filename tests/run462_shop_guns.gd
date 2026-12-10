extends SceneTree
# TODO 462: the four chapter guns at the supply stop — three on the shelf, one held in the strip.
# Windowed (--position 5000,5000); the save is never touched; no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunCard = preload("res://scripts/run/run_card.gd")

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var pre: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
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
	game.seed_value = 77
	game.new_run()
	var r = game.run
	r.weapons = [{"idx": 0, "level": 2}, {"idx": 9, "level": 2}]
	r.modules = ["warhead", "focus"]
	r.money = 14
	r.roll_shop()
	for i in 3:
		r.shop[i] = {"slot": i, "card": {"type": "weapon", "idx": [2, 5, 6][i]}, "locked": false, "sold": false}
	game.sim.sync_loadout()
	game.set_phase("shop")
	await wait(2.4)
	for c in game.layers["shop"].find_children("*", "", true, false):
		if c is RunCard and str(c.card.type) == "weapon" and int(c.card.idx) == 5 and not c.held:
			RunCard.test_mouse = c.get_global_transform_with_canvas() * (c.size * .5)
	await wait(1.0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + pre + "shop_guns.png")
	print("SHOT shop_guns")
	RunCard.test_mouse = Vector2.INF
	quit()
