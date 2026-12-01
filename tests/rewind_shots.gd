extends SceneTree
# Breach rewind (TODO 379): a busy fight breaks, the core winds the wave back. Checks the order of
# things and saves frames through it. Args: <out dir> <stage>
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	print("REWIND ", "ok " if ok else "FAIL ", what)
	if not ok:
		failures += 1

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
	for i in 360:
		await process_frame
		sim.health = 100.0
	var crowd: int = sim.enemies.size()
	var cracks_before: int = sim.chapter_cracks()
	sim.health = 0.0
	sim.fail_stage()
	check(sim.rewinding(), "the rewind starts on a breach (%d threats on the field)" % crowd)
	check(sim.shots.is_empty(), "everything in flight is gone")
	var frame: int = 0
	var shot_at: Array[float] = [.05, .35, .8, 1.3, 1.62, 1.75]
	var result_early: bool = false
	while sim.rewinding():
		await process_frame
		if game.menu == "result" and sim.rewinding():
			result_early = true
		if not shot_at.is_empty() and sim.rewind_t >= shot_at[0]:
			shot_at.pop_front()
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			img.save_png("%s/r%02d.png" % [out, frame])
			frame += 1
	check(not result_early, "the result card waits for the rewind")
	check(sim.enemies.is_empty(), "the field is empty once time is back")
	check(is_equal_approx(sim.health, 100.0), "the defense is full again")
	check(sim.fail_health() <= 0.0, "the review still reads the breach (health as it broke)")
	check(sim.chapter_cracks() == cracks_before + 1, "one more crack in the core (%d)" % sim.chapter_cracks())
	for i in 30:
		await process_frame
	check(game.menu == "result", "then the result card comes up")
	await RenderingServer.frame_post_draw
	var last: Image = root.get_texture().get_image()
	last.resize(last.get_width() / 2, last.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	last.save_png("%s/r%02d.png" % [out, frame])
	var centre: Vector2 = game.field.get_global_transform_with_canvas() * sim.defense_position()
	game.close_modal()
	sim.retry()
	for i in 20:
		await process_frame
	check(sim.mode == "wave" and sim.rewind_t < 0.0, "retry starts the wave again")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(int(centre.x) - 110, int(centre.y) - 110, 220, 220)).save_png("%s/core_crack.png" % out)
	print("REWIND failures=", failures)
	quit()
