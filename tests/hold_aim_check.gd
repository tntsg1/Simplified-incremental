extends SceneTree
# Held fire follows the cursor (TODO 337, a playtester's ask): with the left button held, the
# enemy under the cursor becomes the target — after a kill no release is needed — and a press on
# bare field locks on once dragged onto an enemy. Off enemies the last target stays.
# Run windowed off-screen (push_input needs a real window): --position 5000,5000 --resolution 1920x1080
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("HOLD_FAIL ", message)

func live(sim) -> Array:
	var out: Array = []
	for e in sim.enemies:
		if not bool(e.dead) and not bool(e.get("boss", false)):
			out.append(e)
	return out

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.start_challenge(1)
	var sim = game.sim
	sim.automation = false
	for i in range(60 * 40):
		sim.advance(1.0 / 60.0)
		if live(sim).size() >= 4:
			break
	var foes: Array = live(sim)
	check(foes.size() >= 3, "enough enemies on the field to test (%d)" % foes.size())
	if foes.size() < 3:
		print("HOLD checks=", checks, " failures=", failures)
		quit()
		return
	for i in range(20):
		await process_frame
	game.set_process(false)  # the cursor point is set by hand below; nothing moves meanwhile
	sim.paused = false
	game.menu = ""
	# A press on bare field (far from every enemy): no target yet, but the button now steers.
	var bare := Vector2(-4000, -4000)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = game.field.get_global_transform_with_canvas() * bare
	Input.parse_input_event(press)
	await process_frame
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "the test press is held")
	game.aim_drag = true  # a press that missed the field entirely still counts as bare field here
	sim.manual_held = false
	sim.priority_id = -1
	var a: Dictionary = foes[0]
	var b: Dictionary = foes[1]
	var c: Dictionary = foes[2]
	sim.city_aim_point = a.pos
	game.steer_held_aim(false)
	check(sim.priority_id == int(a.id) and sim.manual_held, "dragged from bare field onto an enemy, it locks on")
	sim.city_aim_point = b.pos
	game.steer_held_aim(false)
	check(sim.priority_id == int(b.id), "held over another enemy, the target follows the cursor")
	sim.city_aim_point = bare
	game.steer_held_aim(false)
	check(sim.priority_id == int(b.id) and sim.manual_held, "off enemies, the last target stays")
	b.dead = true
	sim.city_aim_point = c.pos
	game.steer_held_aim(false)
	check(sim.priority_id == int(c.id) and sim.manual_held, "after a kill, still holding, the next enemy under the cursor is locked")
	sim.automation = true
	sim.city_aim_point = a.pos
	game.steer_held_aim(false)
	check(sim.priority_id == int(c.id), "with auto attack on, the held button does not steer")
	sim.automation = false
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = press.position
	Input.parse_input_event(release)
	await process_frame
	game.steer_held_aim(false)
	check(not game.aim_drag and not sim.manual_held, "releasing the button ends held fire")
	sim.city_aim_point = a.pos
	game.steer_held_aim(false)
	check(sim.priority_id == int(c.id), "released, passing over an enemy changes nothing")
	print("HOLD checks=", checks, " failures=", failures)
	quit()
