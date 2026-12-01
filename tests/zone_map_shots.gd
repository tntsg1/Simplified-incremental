extends SceneTree
# TODO 417: the zone map on screen — a campaign at chapter 4 wave 6 with chapters 1-3 behind it, the
# map opened (and mid-opening), a jump back to wave 3 through it. Windowed (--position 5000,5000).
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
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.5)
	var sim = game.sim
	sim.stage = 3
	sim.wave = 6
	sim.zone_max = {"3": 5}
	sim.nodes = {"0": 2, "1": 2, "2": 1}
	sim.start_wave()
	game.update_hud()
	await wait(1.0)
	game.open_zone_map()
	await wait(.35)
	await shot(out + "/zone_map_open.png")
	await wait(.5)
	await shot(out + "/zone_map_boot.png")
	await wait(2.0)
	await shot(out + "/zone_map.png")
	# Across scales: halfway out to the Oort cloud, then in to the inner system and Earth.
	for z in [3.5, 4.0, 2.0, 1.0, 0.0]:
		game.zone_map.goal_zoom = z
		await wait(1.6 if z != 3.5 else .45)
		await shot(out + "/zone_scale_%s.png" % str(z).replace(".", "_"))
	game.zone_map.goal_zoom = 3.0
	await wait(1.6)
	game.zone_travel(3, 3)
	await wait(.25)
	await shot(out + "/warp_charge.png")
	await wait(.25)
	await shot(out + "/warp_jump.png")
	await wait(.3)
	await shot(out + "/warp_burst.png")
	await wait(1.0)
	await shot(out + "/zone_after.png")
	print("ZONE_SHOTS map=", is_instance_valid(game.zone_map), " wave=", sim.wave, " mode=", sim.mode)
	quit()
