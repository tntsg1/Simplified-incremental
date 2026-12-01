extends SceneTree
# Conversion assembly stills (TODO 370). Args: <out dir> <stage> <slot>
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage: int = int(args[1])
	var slot: int = int(args[2])
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.automation = false
	sim.clear_battle()
	sim.paused = true
	for i in 200: await process_frame
	sim.money = 1e30
	sim.convert_body(slot)
	var field = game.field
	var key: int = stage * 16 + slot
	var centre: Vector2 = field.get_global_transform_with_canvas() * sim.body_position(stage, slot)
	for t in [0.15, 0.35, 0.5, 0.6, 0.72, 0.9]:
		field.body_build[key] = (1.0 - t) * field.BODY_BUILD_TIME
		await process_frame
		field.body_build[key] = (1.0 - t) * field.BODY_BUILD_TIME
		field.queue_redraw()
		field.glow.queue_redraw()
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.get_region(Rect2i(int(centre.x) - 130, int(centre.y) - 130, 260, 260)).save_png("%s/c_t%03d.png" % [args[0], int(t * 100)])
	print("CONVERT shots done")
	quit()
