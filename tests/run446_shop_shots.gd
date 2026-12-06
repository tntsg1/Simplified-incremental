extends SceneTree
# TODO 446: the supply stop on screen — settled, a card under the pointer, a crate opened.
# Windowed (--position 5000,5000); the pointer is fed through push_input. Args: <out dir>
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
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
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
	r.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 1}]
	r.modules = ["chain", "focus", "warhead"]
	r.money = 23
	r.last_pay = {"base": 4, "clean": 1, "interest": 3, "kind": "big", "zone": 2, "crashed": false, "tag": "cash"}
	r.roll_shop()
	game.sim.sync_loadout()
	point(Vector2(1500, 880))
	game.set_phase("shop")
	var f0: int = Engine.get_process_frames()
	await wait(.16)
	await shot("s00_rise")
	await wait(.2)
	await shot("s00_landed")
	await wait(2.8)
	await shot("s01_shop")
	var shop = find_shop(game)
	# Hover the first offer.
	var first = null
	for c in shop.panel.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_card.gd"):
			first = c
			break
	if first != null:
		var at: Vector2 = first.get_global_rect().get_center() + Vector2(20, 30)
		for i in 10:
			point(at + Vector2(i, 0))
			await process_frame
		await wait(.6)
		await shot("s02_hover")
		shop.select(first)
		await wait(.5)
		await shot("s05_selected")
		var m0: int = r.money
		first.actions[0].cb.call()
		await wait(.22)
		await shot("s06_buying")
		await wait(.9)
		print("RUN451 bought: money %d -> %d" % [m0, r.money])
		shop = find_shop(game)
		# An upgrade flies into its gun's chip and merges.
		var lv0: int = r.weapon_level(int(r.weapons[0].idx))
		r.shop[1].card = {"type": "upgrade", "idx": int(r.weapons[0].idx)}
		r.shop[1].sold = false
		r.money = 30
		shop.rebuild()
		await wait(.3)
		for c in shop.panel.get_children():
			if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_card.gd") and str(c.card.type) == "upgrade":
				c.actions[0].cb.call()
				break
		await wait(.3)
		await shot("s07_upgrade")
		await wait(1.2)
		print("RUN452 upgrade: level %d -> %d" % [lv0, r.weapon_level(int(r.weapons[0].idx))])
		shop = find_shop(game)
	point(Vector2(1500, 880))
	shop.open_pack(1, null)
	await wait(.8)
	# A pointer over the middle choice.
	var mid = null
	var k: int = 0
	for c in shop.overlay.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_card.gd"):
			k += 1
			if k == 2:
				mid = c
	if mid != null:
		point(mid.get_global_rect().get_center() + Vector2(30, 60))
	await wait(.7)
	await shot("s03_crate")
	point(Vector2(1500, 880))
	# Short of money: what can't be bought steps back.
	shop.close_overlay()
	r.money = 3
	shop.rebuild()
	await wait(.8)
	await shot("s04_poor")
	quit()
