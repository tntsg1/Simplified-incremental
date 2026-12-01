extends SceneTree
# TODO 419/420 on screen: the first-time guide on the map button, the map with its guide ring, the
# dive-in close, and a cross-scale jump back from chapter 4 to chapter 2. Windowed. Args: <out dir>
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
	sim.wave = 5
	sim.zone_max = {"3": 4}
	sim.nodes = {"0": 2, "1": 2, "2": 1}
	sim.start_wave()
	game.update_hud()
	game.layout()
	game.tutorials_on = true
	game.tutorials_seen.erase("zones")
	sim.zone_max["3"] = 5
	sim.zone_opened.emit(3, 6)
	await wait(1.0)
	await shot(out + "/guide_button.png")
	game.open_zone_map()
	await wait(2.4)
	await shot(out + "/guide_map.png")
	game.zone_map.close()
	await wait(.2)
	await shot(out + "/close_a.png")
	await wait(.2)
	await shot(out + "/close_b.png")
	await wait(.6)
	game.open_zone_map()
	await wait(2.0)
	game.zone_travel(1, 5)
	await wait(.5)
	await shot(out + "/scale_jump_charge.png")
	await wait(.5)
	await shot(out + "/scale_jump_burst.png")
	await wait(1.5)
	await shot(out + "/scale_jump_after.png")
	print("ZONE_FLOW stage=", sim.stage, " wave=", sim.wave, " home=", sim.home(), " guide=", is_instance_valid(game.zone_guide), " seen=", "zones" in game.tutorials_seen)
	quit()
