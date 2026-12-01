extends SceneTree
# Circuit purchase stills (TODO 370): a trunk bought in the circuit (surge, chip, "+N"), then the
# field's power-up on the guns after it closes. Args: <out dir>
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(4)
	var sim = game.sim
	sim.money = 1e30
	for i in 60: await process_frame
	game.open_shop()
	for i in 200: await process_frame
	var tree = game.tech_tree
	tree.try_buy("T:damage")
	var n := 0
	for f in [6, 14, 22, 32, 44]:
		while n < f:
			await process_frame
			n += 1
		await shot("%s/panel_%02d.png" % [out, f])
	tree.try_buy("T:turrets")
	for i in 60: await process_frame
	game.close_modal()
	n = 0
	for f in [50, 62, 72, 84, 100]:
		while n < f:
			await process_frame
			n += 1
		await shot("%s/field_%03d.png" % [out, f])
	print("CIRCUIT shots done bought=", tree.bought.keys() if is_instance_valid(tree) else "freed")
	quit()
func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
