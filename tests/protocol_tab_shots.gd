extends SceneTree
# TODO 438: the main protocol as a page of the upgrades. Windowed (--position 5000,5000). Args: <out dir>
func _initialize() -> void:
	call_deferred("run")
func wait(s: float) -> void:
	var u: int = Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < u:
		await process_frame
func shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(p)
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
	sim.wave = 2
	sim.zone_max = {"3": 2}
	sim.research = 30.0
	sim.start_wave()
	await wait(.8)
	game.open_shop()
	await wait(2.5)
	await shot(out + "/tab_circuit.png")
	var ev := InputEventKey.new()
	ev.keycode = KEY_2
	ev.pressed = true
	root.push_input(ev)
	await wait(1.2)
	await shot(out + "/tab_protocol.png")
	print("TAB page=", game.tech_tree.page if is_instance_valid(game.tech_tree) else "none", " protocol=", sim.protocol)
	game.close_modal()
	await wait(1.0)
	game.open_doctrine_view()
	await wait(2.5)
	await shot(out + "/tab_from_hud.png")
	print("TAB2 page=", game.tech_tree.page if is_instance_valid(game.tech_tree) else "none", " menu=", game.menu)
	quit()
