extends SceneTree
# Between waves a left click on the report starts the next wave (TODO 375); a click outside it
# does not. Saves off. Run in a window: --position 5000,5000
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("CLICK ", "ok   " if ok else "FAIL ", what)
func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e)
		await process_frame
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(4)
	var sim = game.sim
	for i in 60: await process_frame
	sim.clear_battle()
	sim.mode = "intermission"
	sim.mode_time = 0.0
	game.pending_report = {"stage": sim.stage, "wave": 3, "time": 20.0, "kills": 10, "damage": {"turret": 1.0}, "kinds": {"direct": 1.0}, "series": PackedFloat64Array()}
	for i in 5: await process_frame
	var card = game.wave_report
	check(card != null and card.break_mode, "the break's report is up")
	var band: Rect2 = card.get_global_rect()
	var inside: Vector2 = card.get_global_transform() * card.band_rect().get_center()
	await click(inside)
	check(sim.mode == "intermission", "a click before the band has opened does nothing")
	for i in 120: await process_frame
	await click(card.get_global_transform() * Vector2(30, 30))
	check(sim.mode == "intermission", "a click outside the band leaves the break alone")
	await click(inside)
	for i in 3: await process_frame
	check(sim.mode == "wave", "a left click on the band starts the next wave")
	print("CLICK failures=", fails)
	quit()
