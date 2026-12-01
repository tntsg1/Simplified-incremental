extends SceneTree
# Wave report entrance (TODO 375): frames of the line, the unfold and the content coming up.
# Args: <out dir>
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(6)
	var sim = game.sim
	sim.automation = true
	for i in 400: await process_frame
	var series := PackedFloat64Array()
	for s in range(20):
		var sw: float = sin(s / 19.0 * PI) * .8 + .3
		series.append_array(PackedFloat64Array([round(sw * 900.0), sw * 4e12, sw * 2e12, sw * .8e12, 0, sw * .5e12, 0, sw * .7e12, 0]))
	sim.clear_battle()
	sim.mode = "intermission"
	sim.mode_time = 0.0
	game.pending_report = {"stage": sim.stage, "wave": 2, "time": 20.0, "kills": 9000, "damage": {"turret": 3.0, "body": 4.0}, "kinds": {"direct": 1.0}, "series": series}
	await process_frame
	var card = game.wave_report
	for t in [0.75, 0.86, 0.98, 1.1, 1.25, 1.45, 1.9]:
		card.clock = t
		await process_frame
		card.clock = t
		card.queue_redraw()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/in_%03d.png" % [out, int(t * 100)])
	print("INTRO shots done")
	quit()
