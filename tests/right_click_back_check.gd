extends SceneTree
# Right click is Esc on the star chart and the Defense Circuit: the chart closes; in the
# circuit a close-up is left first, then the circuit closes. The wheel still zooms.
# Clicks are pushed into the window (the system cursor is never moved). Saves stay off.
var game: Control
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("RCLICK_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func press(button: int, at: Vector2) -> void:
	for down in [true, false]:
		var c := InputEventMouseButton.new()
		c.button_index = button
		c.pressed = down
		c.position = at
		c.global_position = at
		root.push_input(c)
		await process_frame

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func chart() -> Control:
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			return child
	return null

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.show_title()
	await frames(30)
	# Star chart: the wheel zooms, right click goes back.
	game.open_star_chart()
	await frames(60)
	var c: Control = chart()
	var z0: float = float(c.cam_goal)
	await press(MOUSE_BUTTON_WHEEL_UP, c.at(c.MAP.get_center()))
	check(float(c.cam_goal) > z0, "the wheel still zooms the chart")
	# Behind the glass, pointing where a star shows picks that star (one far from the centre).
	await frames(40)
	var best: String = ""
	var far: float = 0.0
	for id in c.shown_ids:
		var sp: Vector2 = c.atm(c.node_base(id))
		if Rect2(Vector2(80, 80), c.size - Vector2(560, 160)).has_point(sp) and sp.distance_to(c.size * .5) > far:
			far = sp.distance_to(c.size * .5)
			best = id
	if best != "":
		for i in range(4):
			var seen: Vector2 = game.cockpit.glass_unmap(c.atm(c.node_base(best)))
			var motion := InputEventMouseMotion.new()
			motion.position = seen
			motion.global_position = seen
			root.push_input(motion)
			c.mouse_override = game.cockpit.glass_map(seen)
			await frames(6)
		check(c.hover == best, "pointing where an edge star shows picks it (%s, hover=%s, %.0f px out)" % [best, c.hover, far])
		c.mouse_override = Vector2(-1, -1)
	await press(MOUSE_BUTTON_RIGHT, c.at(c.MAP.get_center()))
	await frames(30)
	check(chart() == null or float(chart().closing) >= 0.0, "right click closes the star chart")
	# Defense Circuit from a battle: close-up, then right click twice.
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	await frames(40)
	game.open_shop()
	await frames(120)
	var tree: Control = game.tech_tree
	tree.close_up("w_dmg" if tree.rects.has("w_dmg") else str(tree.rects.keys()[0]))
	await frames(10)
	check(str(tree.close_id) != "", "a chip close-up is open")
	await press(MOUSE_BUTTON_RIGHT, Vector2(600, 450))
	await frames(5)
	check(str(tree.close_id) == "" and game.menu == "shop", "the first right click leaves the close-up only")
	await press(MOUSE_BUTTON_RIGHT, Vector2(600, 450))
	await frames(10)
	check(game.menu == "", "the second right click goes back to the battle (menu=%s)" % game.menu)
	print("RCLICK checks=", checks, " failures=", failures)
	quit(failures)
