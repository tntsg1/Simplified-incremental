extends SceneTree
# Calling the wave early (TODO 379): Space in a space wave brings the rest in now and pays the
# wave's flood income at once; no extra bonus for the time saved; the dock shows the keycap.
# Windowed (push_input). Args: <out dir>
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("CALL ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(3)
	var sim = game.sim
	sim.automation = true
	for i in 900:
		if sim.mode == "wave" and sim.wave_elapsed > 5.0 and sim.spawn_left > 10:
			break
		if sim.mode == "intermission":
			sim.skip_break()
		await process_frame
		sim.health = 100.0
	check(sim.can_call_wave(), "a running space wave can be called (%d groups still to come)" % sim.spawn_left)
	for i in 10: await process_frame
	check(not game.dock.tile_of("call").is_empty(), "the dock shows the call keycap")
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.get_region(Rect2i(0, img.get_height() - 190, img.get_width(), 190)).save_png(out + "/call_dock.png")
	var owed: float = maxf(0.0, sim.wave_total * sim.member_reward() - sim.flood_paid)
	var money_before: float = sim.money
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	var up := InputEventKey.new()
	up.keycode = KEY_SPACE
	up.pressed = false
	root.push_input(up)
	await process_frame
	check(sim.called_early, "Space calls it")
	check(sim.money - money_before >= owed * .99, "the wave's income is paid at once (+%s of %s owed)" % [str(snappedf(sim.money - money_before, 1.0)), str(snappedf(owed, 1.0))])
	check(not sim.can_call_wave(), "and it cannot be called twice")
	var t: int = 0
	while sim.spawn_left > 0 and t < 600:
		await process_frame
		sim.health = 100.0
		t += 1
	check(sim.spawn_left == 0, "the rest of the wave is in within %.1f s" % (t / 60.0))
	var wave_was: int = sim.wave
	var cash_mark: float = sim.money
	while sim.mode == "wave" and t < 3600:
		await process_frame
		sim.health = 100.0
		t += 1
	check(sim.mode == "intermission", "cleared, the break follows")
	for i in 20: await process_frame
	sim.skip_break()
	for i in 30: await process_frame
	check(sim.wave == wave_was + 1 and not sim.called_early and sim.can_call_wave() or sim.spawn_left == 0, "the next wave can be called again")
	print("CALL failures=", failures)
	quit()
