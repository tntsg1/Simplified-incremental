extends SceneTree
# Review sheet for the tide bursts (TODO 382): a crowded late frame, two chained bursts and one
# whole-group burst set off on real clumps, frozen at six moments; crops in a row plus one full frame.
# Windowed (--position 5000,5000). Args: <out png>
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(7)
	var sim = game.sim
	var field = game.field
	sim.automation = true
	for i in 30: await process_frame
	sim.wave = 9
	sim.start_wave()
	Engine.time_scale = 4.0
	while sim.wave_elapsed < 24.0:
		await process_frame
		sim.health = 100.0
	Engine.time_scale = 1.0
	sim.paused = true
	await process_frame
	field.tbursts.clear()
	# Three clumps of the tide well apart, near the middle of the screen.
	var picks: Array[Vector2] = []
	for e in sim.enemies:
		if field.tide_member(e) and Vector2(e.pos).distance_to(Vector2(500, 325)) < 260.0:
			var p: Vector2 = e.pos
			if picks.all(func(q): return q.distance_to(p) > 70.0):
				picks.append(p)
		if picks.size() >= 3:
			break
	field.chain_n = 0
	field.tide_crumb(picks[0], false)
	field.tide_crumb(picks[1], false)
	field.tide_burst(picks[2], 0, 50000, true)
	var xf: Transform2D = field.get_global_transform_with_canvas()
	var center: Vector2 = xf * picks[2]
	var moments: Array[float] = [0.0, .06, .14, .26, .42, .62]
	var crops: Array[Image] = []
	var full: Image
	for m in moments:
		for fx in field.tbursts:
			fx.age = m * float(fx.dur) - (field.TIDE_CHAIN_STEP if fx.has("from") else 0.0)
		for i in 2: await process_frame
		for fx in field.tbursts:
			fx.age = m * float(fx.dur) - (field.TIDE_CHAIN_STEP if fx.has("from") else 0.0)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		if is_equal_approx(m, .14):
			full = img.duplicate()
		var c := Vector2i(clampi(int(center.x) - 210, 0, img.get_width() - 420), clampi(int(center.y) - 210, 0, img.get_height() - 420))
		crops.append(img.get_region(Rect2i(c, Vector2i(420, 420))))
	var sheet := Image.create(420 * 6 + 50, 420 + 20 + 560, false, crops[0].get_format())
	sheet.fill(Color.BLACK)
	for i in crops.size():
		sheet.blit_rect(crops[i], Rect2i(0, 0, 420, 420), Vector2i(i * 430, 0))
	full.resize(996, 560, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(full, Rect2i(0, 0, 996, 560), Vector2i(0, 440))
	sheet.save_png(out)
	print("SHEET picks=", picks, " saved")
	quit()
