extends SceneTree
# Clarity (TODO 382): the same crowded late-game frame drawn as it is and with the tide on,
# side by side. Args: <out png> [stage=7] [wave=9] [seconds into the wave=28]
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 7
	var wave: int = int(args[2]) if args.size() > 2 else 9
	var into: float = float(args[3]) if args.size() > 3 else 28.0
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.automation = true
	game.field.clarity = false
	for i in 30: await process_frame
	sim.wave = wave
	sim.start_wave()
	Engine.time_scale = 4.0
	while sim.wave_elapsed < into and sim.mode == "wave":
		await process_frame
		sim.health = 100.0
	Engine.time_scale = 1.0
	for i in 20:
		await process_frame
		sim.health = 100.0
	sim.paused = true
	print("CLARITY enemies=", sim.enemies.size(), " shots=", sim.shots.size(), " wave_elapsed=", sim.wave_elapsed)
	var shots: Array[Image] = []
	for on in [false, true]:
		game.field.clarity = on
		if on:
			# The numbers already up were let through by the plain rules: thin them as clarity would.
			var kept: Array = []
			for n in game.field.numbers:
				var ok: bool = kept.size() < 3
				for k in kept:
					if Vector2(k.pos).distance_to(Vector2(n.pos)) < 90.0:
						ok = false
				if ok or Color(n.color) == game.field.INK:
					kept.append(n)
			game.field.numbers.assign(kept)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		shots.append(root.get_texture().get_image())
	var w: int = shots[0].get_width()
	var h: int = shots[0].get_height()
	var both := Image.create(w * 2 + 16, h, false, shots[0].get_format())
	both.fill(Color.BLACK)
	both.blit_rect(shots[0], Rect2i(0, 0, w, h), Vector2i(0, 0))
	both.blit_rect(shots[1], Rect2i(0, 0, w, h), Vector2i(w + 16, 0))
	both.resize(both.get_width() * 2 / 3, both.get_height() * 2 / 3, Image.INTERPOLATE_LANCZOS)
	both.save_png(out)
	shots[0].save_png(out.get_basename() + "_before.png")
	shots[1].save_png(out.get_basename() + "_after.png")
	quit()
