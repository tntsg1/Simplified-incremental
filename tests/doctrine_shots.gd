extends SceneTree
# The main protocol on screen (TODO 399 step 3): it opens by itself in a replayed chapter 2 — two
# moments of the opening, then settled — a pick (its flare), the settled view with the next
# specialisation, mid-close (the mark flying to its label) and the field after.
# Windowed (--position 5000,5000). Args: <out dir>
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
	game.protocol_prompt = true
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(1)
	var guard: int = 0
	while not is_instance_valid(game.doctrine_view) and guard < 600:
		await process_frame
		guard += 1
	print("DOCTRINE opened by itself: ", is_instance_valid(game.doctrine_view))
	await wait(.22)
	await shot(out + "/doctrine_open_a.png")
	await wait(.25)
	await shot(out + "/doctrine_open_b.png")
	await wait(.8)
	await shot(out + "/doctrine_first.png")
	await wait(.5)
	await shot(out + "/doctrine_first_b.png")
	await wait(.5)
	await shot(out + "/doctrine_first_c.png")
	var sim = game.sim
	var view = game.doctrine_view
	view.take(1)
	await wait(.3)
	await shot(out + "/doctrine_take.png")
	await wait(.4)
	await shot(out + "/doctrine_land.png")
	await wait(1.4)
	sim.research = 30.0
	game.open_doctrine_view()
	await wait(1.0)
	await shot(out + "/doctrine_chosen.png")
	game.doctrine_view.close()
	await wait(.8)
	await shot(out + "/doctrine_hud.png")
	print("DOCTRINE protocol=", sim.protocol, " specs=", sim.specs)
	quit()
