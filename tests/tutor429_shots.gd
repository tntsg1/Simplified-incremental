extends SceneTree
# TODO 429 screenshots: the chapter-1 steps (fire by hand, upgrade), the first breach's farm guide
# with the auto-push switch on the bar, and the zone map's hint and switch. Windowed
# (--position 5000,5000). Args: <out dir>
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
	root.add_child(game)
	for i in 3: await process_frame
	game.tutorials_on = true
	game.tutorials_seen = ["world"]
	game.start_game()
	await wait(4.0)
	await shot(out + "/t1_fire.png")
	game.sim.manual_picks = 1
	game.sim.money = 1.0e6
	await wait(1.2)
	await shot(out + "/t2_upgrade.png")
	game.see_tutorial("upgrade")
	if is_instance_valid(game.tutor.tip):
		game.tutor.tip.queue_free()
	await wait(.3)
	game.tutor.wave_held()
	await wait(.8)
	await shot(out + "/t3_wave.png")
	game.tutor.tip.queue_free()
	var sim = game.sim
	sim.stage = 1
	sim.wave = 4
	sim.zone_max = {"0": 11, "1": 3}
	sim.auto_push = true
	sim.start_wave()
	game.update_hud()
	game.refresh_push_button()
	await wait(1.0)
	await shot(out + "/t4_bar_on.png")
	sim.health = 0.0
	sim.mode = "failed"
	await wait(2.5)
	await shot(out + "/t5_farm.png")
	game.open_zone_map()
	await wait(2.5)
	await shot(out + "/t6_map.png")
	print("TUTOR_SHOTS done")
	quit()
