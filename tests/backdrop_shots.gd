extends SceneTree
# TODO 424: every zone's own sky. Shoots each zone of the chapters given. Windowed. Args: <out dir> <stages, comma>
func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.4)
	var sim = game.sim
	for s_txt in args[1].split(","):
		var s: int = int(s_txt)
		sim.stage = s
		for w in range(1, 12):
			sim.wave = mini(w, 10)
			sim.zone_max = {str(s): 10}
			if w == 11:
				sim.start_boss()
			else:
				sim.start_wave()
			sim.paused = true
			game.update_hud()
			await wait(2.0 if w == 1 else .35)  # the first wave of a chapter opens with a core bloom
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/bd_%d_%02d.png" % [out, s, w])
	quit()
