extends SceneTree
# Defense Circuit clicks: a near miss still picks the chip, a double-click buys it, a stray
# click in a close-up keeps the shot, right click leaves it. Saves stay off.
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("CLICK_FAIL ", message)

func click(tree, at: Vector2, double: bool = false, button: int = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.double_click = double
	ev.position = at
	tree._gui_input(ev)

func wait(frames: int) -> void:
	for i in range(frames):
		await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = 4
	for i in range(5):
		sim.owned[i] = true
	sim.levels.damage = 12
	sim.money = 1e15
	sim.start_wave()
	game.close_modal()
	await wait(30)
	game.open_shop()
	var tree = game.tech_tree
	await wait(120)
	tree.mouse_override = tree.at(Vector2(200, 200))
	var id := "T:reload"
	var r: Rect2 = tree.rects[id]
	# Just past the right edge of the chip, on screen.
	var edge: Vector2 = tree.project(Vector2(r.end.x, r.get_center().y)) + Vector2(8, 0)
	click(tree, edge)
	check(tree.selected == id, "a click 8 px off the chip still picks it (got %s)" % tree.selected)
	check(tree.close_id == id, "picking a chip cuts to its close-up")
	await wait(50)
	var lv: int = int(sim.levels.reload)
	var at: Vector2 = tree.project(tree.node_center(id))
	click(tree, at + Vector2(60, 40), true)
	check(int(sim.levels.reload) == lv + 1, "a double-click buys the picked chip even off target")
	var empty := Vector2(-1, -1)
	for y in range(120, 860, 20):
		for x in range(50, 1100, 20):
			var sp: Vector2 = tree.at(Vector2(x, y))
			if tree.chip_at(tree.unproject(sp)) == "":
				empty = sp
				break
		if empty.x >= 0.0:
			break
	check(empty.x >= 0.0, "found empty board to click")
	click(tree, empty)
	check(tree.close_id == id, "a stray click on empty board keeps the close-up")
	click(tree, at, false, MOUSE_BUTTON_RIGHT)
	check(tree.close_id == "", "right click leaves the close-up")
	print("TREE_CLICK checks=", checks, " failures=", failures)
	quit(failures)
