extends SceneTree
# The circuit's close-up: how big a chip comes up when clicked, and right click stepping back
# (a little way out of the close-up first, then out of the circuit). Real mouse events are pushed into the window; the pointer
# itself is never moved. Saves stay off.
# Usage: -- [out_prefix]
var game: Control
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + what)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func press(button: int, at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e)
		await frames(2)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(30)
	game.sim.money = 1e6
	game.open_shop()
	await frames(120)
	var tree = game.tech_tree
	check(is_instance_valid(tree), "the circuit is open")
	for lay in tree.LAYOUTS:
		tree.switch_layout(lay)
		await frames(60)
		print("FIT %s zoom=%.3f pan_gear=%.2f" % [lay, tree.zoom, tree.pan_gear()])
		# The cursor pans no faster past the chips than before the board grew: pointing at the board's
		# right edge, the camera's anchor travels only the old fit's share of the way.
		var centre: Vector2 = tree.BOARD.get_center()
		var edge := Vector2(tree.BOARD.end.x - 2.0, centre.y)
		tree.mouse_override = tree.at(edge) if tree.has_method("at") else edge
		await frames(90)
		var travel: float = (tree.anchor.x - centre.x) / (edge.x - centre.x)
		var old_share: float = minf(1.0, tree.zoom / float(tree.PAN_FIT[lay]))
		print("PAN %s travel=%.2f expected=%.2f" % [lay, travel, old_share])
		check(absf(travel - old_share) < .05, "%s pans at its old speed" % lay)
		tree.mouse_override = Vector2(-1, -1)
	tree.switch_layout("wafer")
	await frames(60)
	var id: String = "T:damage"
	tree.selected = id
	tree.close_up(id)
	await frames(120)
	print("CLOSEUP view_k=%.3f cam_zoom=%.2f chip_px=%.1f" % [tree.view_k, tree.cam_zoom, tree.rects[id].size.x * tree.view_k if tree.rects.has(id) else -1.0])
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "_closeup.png")
	check(tree.close_id == id, "a click brings the chip up close")
	# 1080p window: a chip about 260 px wide, as it was before the machines' branch widened the board.
	check(tree.rects[id].size.x * tree.view_k > 240.0, "the close-up is as large as it used to be")
	var middle: Vector2 = root.get_visible_rect().size * .5
	await press(MOUSE_BUTTON_RIGHT, middle)
	await frames(90)
	print("BACK cam_goal=%.2f view_k=%.3f" % [tree.cam_goal, tree.view_k])
	check(is_instance_valid(tree) and tree.close_id == "" and game.menu != "" and tree.cam_goal > tree.CAM_MIN + 1.0 and tree.view_k > 1.2, "the first right click only pulls back a little from the close-up")
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "_back.png")
	await press(MOUSE_BUTTON_RIGHT, middle)
	await frames(60)
	check(game.menu == "", "the second right click leaves the circuit")
	# Esc does the same: close-up, whole board, out.
	game.open_shop()
	await frames(120)
	tree = game.tech_tree
	tree.close_up(id)
	await frames(60)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	await frames(30)
	check(is_instance_valid(tree) and tree.close_id == "" and game.menu != "" and tree.cam_goal > tree.CAM_MIN + 1.0, "Esc also pulls back a little first")
	print("CIRCUIT_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
