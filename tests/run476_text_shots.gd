extends SceneTree
# TODO 476: the longer words on screen — offers with long notes, planetary guns with long names in the
# strip, a long chip text on hover, a boss fight's HUD. Windowed (--position 5000,5000); the pointer is fed
# through push_input; no save is touched. Args: <out dir>
var out: String = ""
var game = null

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func point(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	root.push_input(ev)
	load("res://scripts/run/run_card.gd").test_mouse = at
	if game != null and is_instance_valid(game.pointer_frame):
		game.pointer_frame.test_point = at

func find_shop(n: Node):
	if n.get_script() != null and str(n.get_script().resource_path).ends_with("run_shop.gd"):
		return n
	for c in n.get_children():
		var f = find_shop(c)
		if f != null:
			return f
	return null

func chip_of(shop, id: String):
	for c in shop.owned_chips():
		if str(c.card.type) == "module" and str(c.card.id) == id:
			return c
	return null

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
	game = main.expedition.get_child(0)
	game.seed_value = 11
	game.new_run()
	var r = game.run
	r.round_index = 2
	r.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 1}]
	r.modules = ["chain", "aftershock", "lens", "devour", "dash"]
	r.bodies = [{"stage": 8, "slot": 4, "level": 1}, {"stage": 4, "slot": 0, "level": 1}]
	r.money = 40
	r.last_pay = {"base": 4, "clean": 1, "interest": 3, "kind": "big", "zone": 2, "crashed": false, "tag": "cash"}
	r.roll_shop()
	# the offers: the guns with the longest notes, and a long chip
	var offers: Array = [{"type": "weapon", "idx": 6}, {"type": "weapon", "idx": 5}, {"type": "weapon", "idx": 9}, {"type": "module", "id": "chain"}]
	for i in mini(offers.size(), r.shop.size()):
		r.shop[i].card = offers[i]
		r.shop[i].sold = false
	game.sim.sync_loadout()
	point(Vector2(1500, 300))
	game.set_phase("shop")
	await wait(3.2)
	await shot("t01_offers")
	var shop = find_shop(game)
	# a long chip text on hover (the strip's first chip)
	var chip = chip_of(shop, "chain")
	if chip != null:
		var at: Vector2 = chip.get_global_rect().get_center()
		for i in 8:
			point(at + Vector2(i, 0))
			await process_frame
		await wait(.7)
		await shot("t02_chip_hover")
	point(Vector2(1500, 300))
	await wait(.3)
	# a long-named planetary gun: hover its chip
	for c in shop.owned_chips():
		if str(c.card.type) == "body" and int(c.card.stage) == 8:
			var at2: Vector2 = c.get_global_rect().get_center()
			for i in 8:
				point(at2 + Vector2(i, 0))
				await process_frame
			await wait(.7)
			await shot("t03_body_hover")
	point(Vector2(1500, 300))
	await wait(.3)
	await shot("t04_strip_long_names")
	quit()
