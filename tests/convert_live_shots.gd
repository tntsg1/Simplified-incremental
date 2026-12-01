extends SceneTree
# A conversion in a busy late fight, frames as they really play (TODO 376). Args: <out dir> <stage>
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage: int = int(args[1])
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.automation = true
	for s in range(stage):
		for k in range(sim.BODIES[s].size()):
			sim.bodies[s] |= 1 << k
	for i in 400:
		await process_frame
		sim.health = 100.0
	var field = game.field
	sim.money = 1e300
	var slot: int = -1
	for k in range(sim.BODIES[stage].size()):
		if not sim.body_converted_at(stage, k):
			slot = k
			break
	print("CONV feedback=", field.feedback.size(), " perf=", field.perf_level, " crowd_slow=", field.crowd_slow, " slot=", slot)
	var before: int = field.feedback.filter(func(f): return str(f.kind) == "convert").size()
	sim.convert_body(slot)
	var after: int = field.feedback.filter(func(f): return str(f.kind) == "convert").size()
	print("CONV convert fx added=", after - before, " build=", field.body_build.has(stage * 16 + slot))
	var centre: Vector2 = field.get_global_transform_with_canvas() * sim.body_position(stage, slot)
	for i in range(8):
		for j in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().get_region(Rect2i(int(centre.x) - 160, int(centre.y) - 160, 320, 320)).save_png("%s/f%02d.png" % [args[0], i])
	quit()
