extends SceneTree
# Star chart camera at the edges: with the cursor above the chart (title strip) the view still
# pans left and right, and coming back in from the top-right (over the side panel) never jumps.
# The cursor is simulated (mouse_override), never moved. Saves stay off.
var game: Control
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("EDGE_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.show_title()
	for i in range(30):
		await process_frame
	game.open_star_chart()
	var c: Control
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			c = child
	c.mouse_override = c.at(c.MAP.get_center())
	for i in range(120):
		await process_frame
	# Along the title strip, above the chart: the view follows left and right.
	c.mouse_override = c.at(Vector2(300, 90))
	for i in range(90):
		await process_frame
	var left: float = c.anchor.x
	for i in range(60):
		c.mouse_override = c.at(Vector2(lerpf(300, 900, i / 59.0), 90))
		await process_frame
	for i in range(60):
		await process_frame
	check(c.anchor.x - left > 450.0, "above the chart the view still pans sideways (%.0f px)" % (c.anchor.x - left))
	# Top-right over the panel, then down and back into the chart: no sudden leap.
	c.mouse_override = c.at(Vector2(1450, 90))
	for i in range(120):
		await process_frame
	var biggest: float = 0.0
	var last: Vector2 = c.anchor
	for i in range(40):
		c.mouse_override = c.at(Vector2(lerpf(1450, 1000, i / 39.0), lerpf(90, 400, i / 39.0)))
		await process_frame
		biggest = maxf(biggest, c.anchor.distance_to(last))
		last = c.anchor
	check(biggest < 25.0, "coming back from the top-right never jumps (largest step %.1f px)" % biggest)
	print("STAR_EDGE checks=", checks, " failures=", failures)
	quit(failures)
