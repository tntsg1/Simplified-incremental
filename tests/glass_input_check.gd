extends SceneTree
# Through the curved battle glass, a click lands on what it is seen over: a threat near the
# screen edge gets focused, and the pause button in the bent bottom-right corner opens pause.
# Clicks are pushed as events into the window (the system cursor is never moved). Saves off.
var game: Control
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("GLASS_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	await process_frame
	for down in [true, false]:
		var c := InputEventMouseButton.new()
		c.button_index = MOUSE_BUTTON_LEFT
		c.pressed = down
		c.position = at
		c.global_position = at
		root.push_input(c)
		await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	var sim = game.sim
	sim.stage = 4
	sim.wave = 3
	sim.mode = "wave"
	sim.spawn_left = 0
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= 4
	game.close_modal()
	game.layout()
	for i in range(30):
		await process_frame
	check(game.cockpit.glass.visible, "the battle is behind the glass")
	# A threat parked near the right edge, where the glass bends most.
	sim.spawn_enemy(1)
	var e: Dictionary = sim.enemies.back()
	var screen_target: Vector2 = Vector2(game.size.x - 130.0, game.size.y * .5 - 60.0)
	var field_at: Vector2 = game.field.to_local(screen_target)
	e.start = field_at
	e.end = field_at
	e.pos = field_at
	e.age = 0.0
	e.lifetime = 999.0
	sim.paused = true
	await process_frame
	var seen: Vector2 = game.cockpit.glass_unmap(game.field.get_global_transform_with_canvas() * Vector2(e.pos))
	check(seen.distance_to(screen_target) > 4.0, "the glass visibly moves an edge threat (%.1f px)" % seen.distance_to(screen_target))
	sim.priority_id = -1
	await click(seen)
	check(sim.priority_id == int(e.id), "clicking where the threat shows focuses it")
	sim.paused = false
	# The pause button, bent into the corner.
	var pause: Control = game.ui.get_node("Bottom/PauseButton")
	var shown: Rect2 = game.cockpit.bent_rect(pause.get_global_rect())
	await click(shown.get_center())
	for i in range(10):
		await process_frame
	check(game.menu != "" and is_instance_valid(game.modal), "clicking where the pause button shows opens pause (menu=%s)" % game.menu)
	print("GLASS_INPUT checks=", checks, " failures=", failures)
	quit(failures)
