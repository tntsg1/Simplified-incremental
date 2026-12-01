extends SceneTree
# TODO 424: frames of the map entry (pinch in + bloom), the jump (lens bend in, white, burst out)
# and a cross-scale jump. Windowed. Args: <out dir>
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
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.5)
	var sim = game.sim
	sim.stage = 2
	sim.wave = 6
	sim.zone_max = {"2": 8}
	sim.nodes = {"0": 2, "1": 2}
	sim.start_wave()
	game.update_hud()
	await wait(1.0)
	game.open_zone_map()
	await wait(.2)
	await shot(out + "/w_in_pinch.png")
	await wait(.3)
	await shot(out + "/w_in_bloom.png")
	await wait(1.8)
	game.zone_travel(2, 2)
	await wait(.4)
	await shot(out + "/w_charge.png")
	await wait(.32)
	await shot(out + "/w_white.png")
	await wait(.25)
	await shot(out + "/w_burst.png")
	await wait(1.2)
	await shot(out + "/w_after.png")
	game.open_zone_map()
	await wait(2.2)
	game.zone_travel(1, 4)
	await wait(.7)
	await shot(out + "/w_scale_charge.png")
	await wait(.6)
	await shot(out + "/w_scale_burst.png")
	await wait(1.4)
	await shot(out + "/w_scale_after.png")
	quit()
