extends SceneTree
# The civilization network on screen (TODO 399 step 2): the energy ring on the field, the network
# view, and the chapter-end draw-in at two moments. Windowed (--position 5000,5000).
# Args: <out dir>
func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(3)
	var sim = game.sim
	sim.nodes = {"0": 3, "1": 2, "2": 1}
	sim.money = 1e15
	sim.energy_split = [.6, .3, .1]
	await wait(2.5)
	await shot(out + "/civ_ring.png")
	game.open_civ_view()
	await wait(.3)
	await shot(out + "/civ_view_open.png")
	await wait(1.2)
	await shot(out + "/civ_view.png")
	game.close_civ_view()
	await wait(.5)
	game.civ_hud.play_join(2, game.field.get_global_transform_with_canvas() * sim.defense_position())
	await wait(.6)
	await shot(out + "/civ_join_a.png")
	await wait(.35)
	await shot(out + "/civ_join_b.png")
	await wait(.25)
	await shot(out + "/civ_join_c.png")
	await wait(.5)
	await shot(out + "/civ_join_d.png")
	print("CIV_SHOTS done energy=", Civ.energy(sim))
	quit()
