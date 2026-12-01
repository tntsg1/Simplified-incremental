extends SceneTree
# TODO 430: frames of the auto-push glide (Earth scale, wave 3 → 4). Windowed (--position 5000,5000).
# Args: <out dir>
func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.5)
	var sim = game.sim
	sim.stage = int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 1
	sim.wave = 3
	sim.zone_max = {str(sim.stage): 3}
	sim.auto_push = true
	sim.start_wave()
	game.update_hud()
	await wait(1.0)
	sim.clear_battle()
	sim.mode = "intermission"
	sim.mode_time = sim.BREAK_TIME - 1.0
	await shot(out + "/g00.png")
	for i in range(18):
		await wait(.09)
		await shot(out + "/g%02d.png" % (i + 1))
	await wait(.5)
	await shot(out + "/g16.png")
	# The kick flash, caught on purpose: wait for the next glide to be just past its charge.
	sim.clear_battle()
	sim.mode = "intermission"
	sim.mode_time = sim.BREAK_TIME - 1.0
	var glide: Node = null
	for i in 400:
		await process_frame
		for ch in game.get_children():
			if ch.get_script() == preload("res://scripts/push_glide.gd"):
				glide = ch
		if glide != null and glide.t >= glide.LEN * glide.CHARGE + .04:
			break
	await shot(out + "/g_kick.png")
	print("GLIDE_SHOTS wave=", sim.wave)
	quit()
