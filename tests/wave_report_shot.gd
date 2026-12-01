extends SceneTree
# Wave report chart still (TODO 371): a late-chapter field behind a 40 s wave with every kind of
# damage in it (sample numbers), once plain and once with the cursor resting on the curve.
# Args: <plain.png> <hover.png>
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(8)
	var sim = game.sim
	sim.automation = true
	for i in 200: await process_frame
	var series := PackedFloat64Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for s in range(41):
		var swell: float = sin(s / 40.0 * PI) * .8 + .3 + rng.randf() * .25
		var row := [round(swell * 900.0 + rng.randf() * 120.0), swell * 4.2e12]
		var mix := [.38, .16 + .1 * sin(s * .3), .12, .09 + .06 * cos(s * .2), .11, .08 * (1.0 if s > 12 else .2), .06 if s > 25 else 0.0]
		var t := 0.0
		for v in mix: t += v
		for v in mix: row.append(row[1] * v / t)
		series.append_array(PackedFloat64Array(row))
	var report := {"stage": sim.stage, "wave": 6, "time": 40.6, "kills": 31250, "damage": {"turret": 3.0, "body": 4.0, "w5": 1.2, "w8": .8}, "kinds": {"direct": 1.0}, "series": series}
	sim.mode = "intermission"
	sim.clear_battle()
	sim.mode_time = 2.0
	sim.paused = true
	game.pending_report = report
	for i in 90: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	game.wave_report.hover_at = Vector2(700, 380)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	print("SHOT done ", game.wave_report.bucket, " points=", game.wave_report.b_kills.size())
	quit()
