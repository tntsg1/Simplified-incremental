extends SceneTree
# TODO 421: a real click on the zone map (press + release on a place, no mouse moved) starts the
# jump — within the chapter and across scales. Synthetic events at the place's screen point; the
# user's mouse is never touched. Windowed (--position 5000,5000).
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("ZONE_CLICK ", "ok " if ok else "FAIL ", what)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func click_at(map: Control, p: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = p
	map._gui_input(down)
	await process_frame
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = p
	map._gui_input(up)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.5)
	var sim = game.sim
	sim.stage = 3
	sim.wave = 5
	sim.zone_max = {"3": 4}
	sim.start_wave()
	game.update_hud()
	game.open_zone_map()
	await wait(2.2)
	var map = game.zone_map
	var p: Vector2 = map.cam.unproject_position(map.anchor_world(3, 2))  # wave 3, held
	await click_at(map, p)
	await wait(1.8)
	check(sim.stage == 3 and sim.wave == 3 and not is_instance_valid(game.zone_map), "a click on wave 3 jumps there")
	game.open_zone_map()
	await wait(2.2)
	map = game.zone_map
	map.goal_zoom = 1.0
	await wait(1.8)
	var p2: Vector2 = map.cam.unproject_position(map.anchor_world(1, 6))  # chapter 2, wave 7
	await click_at(map, p2)
	await wait(2.4)
	check(sim.stage == 1 and sim.wave == 7, "a click on chapter 2 wave 7 jumps across scales (stage %d wave %d)" % [sim.stage, sim.wave])
	print("ZONE_CLICK failures=%d" % failures)
	quit()
