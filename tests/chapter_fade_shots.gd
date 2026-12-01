extends SceneTree
# TODO 435: the skies cross-fade through a chapter transition (no pop at the end). Frames across the
# transition from chapter 5 to 6. Windowed (--position 5000,5000). Args: <out dir>
func _initialize() -> void:
	call_deferred("run")
func wait(s: float) -> void:
	var u: int = Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < u:
		await process_frame
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.5)
	var sim = game.sim
	sim.stage = 4
	sim.wave = 10
	sim.zone_max = {"4": 10}
	sim.start_boss()
	await wait(.6)
	sim.gate_wait = false
	sim.finish_boss()
	var n: int = 0
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 9000 and n < 12:
		await wait(.7)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/cf_%02d.png" % [out, n])
		n += 1
	print("FADE_SHOTS mode=", sim.mode, " stage=", sim.stage)
	quit()
