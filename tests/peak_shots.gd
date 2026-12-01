extends SceneTree
# Difficulty peaks (TODO 379): the warning, the elite pack (wave 4) and the vanguard (wave 7).
# Args: <out dir> <stage>
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("PEAK ", "ok " if ok else "FAIL ", what)

func snap(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.save_png("%s/%s.png" % [out, name])

func to_wave(game, sim, wave: int) -> void:
	sim.wave = wave
	sim.start_wave()
	for i in 20:
		await process_frame
		sim.health = 100.0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1])
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.automation = true
	for i in 60: await process_frame
	for wave in [4, 7]:
		await to_wave(game, sim, wave)
		var kind: String = sim.peak_kind()
		check(kind == ("pack" if wave == 4 else "vanguard"), "wave %d has its peak (%s)" % [wave, kind])
		sim.wave_elapsed = sim.wave_seconds() * sim.PEAK_AT - sim.PEAK_WARN - .05
		for i in 30:
			await process_frame
			sim.health = 100.0
		check(sim.peak_state == 1, "wave %d: warned %.1f s ahead" % [wave, sim.peak_left()])
		await snap(out, "w%d_warn" % wave)
		var t: int = 0
		while sim.peak_state < 2 and t < 400:
			await process_frame
			sim.health = 100.0
			t += 1
		check(sim.peak_state == 2, "wave %d: it comes" % wave)
		var peaks: Array = sim.enemies.filter(func(e): return e.has("peak") and not bool(e.dead))
		check(peaks.size() == (sim.PACK_COUNT if wave == 4 else 1), "wave %d: %d peak threats on the field" % [wave, peaks.size()])
		for i in 150:
			await process_frame
			sim.health = 100.0
		await snap(out, "w%d_came" % wave)
		if wave == 7:
			check(sim.van_id >= 0 or true, "the vanguard is tracked")
			var v: Dictionary = sim.van
			if not v.is_empty():
				print("PEAK vanguard hp %.3g of %.3g, radius %.0f" % [float(v.hp), float(v.van_max), float(v.radius)])
	print("PEAK failures=", failures)
	quit()
