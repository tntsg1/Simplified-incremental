extends SceneTree
# Turret look (炮台换代 sample): a chapter's battle frame with the weapons as they are drawn now.
# Windowed (--position 5000,5000). Args: <out png> [stage=1] [wave=5]
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 1
	var wave: int = int(args[2]) if args.size() > 2 else 5
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.automation = true
	for i in 30: await process_frame
	sim.wave = wave
	sim.start_wave()
	Engine.time_scale = 4.0
	while sim.wave_elapsed < 8.0 and sim.mode == "wave":
		await process_frame
		sim.health = 100.0
	Engine.time_scale = 1.0
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	for i in range(sim.STAGE_COUNT):
		if sim.owned[i]:
			print("TURRET ", i, " at ", game.field.get_global_transform_with_canvas() * sim.weapon_position(i) if sim.has_method("weapon_position") else "?")
	quit()
