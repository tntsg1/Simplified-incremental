extends SceneTree
# TODO 457: the supply stop — dragging a module chip along the strip, the new order, a gun's formula on hover.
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

func btn(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(ev)

func drag_to(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(ev)
	load("res://scripts/run/run_card.gd").test_mouse = at

func chip_of(shop, id: String):
	for c in shop.owned_chips():
		if str(c.card.type) == "module" and str(c.card.id) == id:
			return c
	return null

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var RunCard = load("res://scripts/run/run_card.gd")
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
	r.modules = ["warhead", "focus", "relay", "scrap"]
	r.money = 23
	r.last_pay = {"base": 4, "clean": 1, "interest": 3, "kind": "big", "zone": 2, "crashed": false, "tag": "cash"}
	r.roll_shop()
	game.sim.sync_loadout()
	point(Vector2(1500, 300))
	game.set_phase("shop")
	await wait(3.2)
	var shop = find_shop(game)
	var fails: int = 0
	# 1. hover the first gun: the whole formula.
	var gun = shop.owned_chips().filter(func(c): return str(c.card.type) == "weapon")[0]
	var gat: Vector2 = gun.get_global_rect().position + Vector2(14, 8)  # (the pointer at its corner, clear of its words)
	for i in 8:
		point(gat + Vector2(i, 0))
		await process_frame
	await wait(.7)
	var t0: String = gun.popup_text()
	print("FORMULA before: ", t0.split("\n")[3] if t0.split("\n").size() > 3 else t0)
	await shot("c04_formula_before")
	# 2. a module chip dragged two sockets right (press, move, hold).
	point(Vector2(1500, 300))
	await wait(.3)
	var chip = chip_of(shop, "warhead")
	var cat: Vector2 = chip.get_global_rect().get_center()
	point(cat)
	await wait(.3)
	btn(cat, true)
	await process_frame
	for i in 24:
		drag_to(cat + Vector2(i * 14.0, -i * .5))
		await process_frame
	await wait(.35)
	print("RUN457 drag: dragging=", chip.dragging, " to=", shop.drag_to)
	if not chip.dragging or shop.drag_to != 2:
		fails += 1
	await shot("c01_drag")
	var before: Array = r.modules.duplicate()
	btn(cat + Vector2(23 * 14.0, -11.0), false)
	await wait(.12)
	await shot("c02_drop")
	await wait(.8)
	print("RUN457 order: ", before, " -> ", r.modules)
	if r.modules != ["focus", "relay", "warhead", "scrap"]:
		fails += 1
	shop = find_shop(game)
	await shot("c03_after")
	# 3. the formula again, after the move.
	point(Vector2(1500, 300))
	await wait(.3)
	gun = shop.owned_chips().filter(func(c): return str(c.card.type) == "weapon")[0]
	gat = gun.get_global_rect().position + Vector2(14, 8)
	for i in 8:
		point(gat + Vector2(i, 0))
		await process_frame
	await wait(.7)
	var t1: String = gun.popup_text()
	print("FORMULA after: ", t1.split("\n")[3] if t1.split("\n").size() > 3 else t1)
	await shot("c05_formula_after")
	# 4. a module chip's words (rarity and the like).
	point(Vector2(1500, 300))
	await wait(.3)
	var mchip = chip_of(shop, "scrap")
	point(mchip.get_global_rect().position + Vector2(14, 8))
	await wait(.7)
	await shot("c06_module_words")
	print("RUN457 fails: ", fails)
	quit()
