extends SceneTree
# The nuke's launch (TODO 379): siren and red edges while armed, silo doors, lift-off, impact.
# Args: <out dir> [stage]  (stage 0 is the nuke's own chapter; other stages override the ultimate)
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	print("NUKE ", "ok " if ok else "FAIL ", what)
	if not ok:
		failures += 1

func save_frame(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.save_png("%s/%s.png" % [out, name])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 0
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.ult_override = "nuke"
	sim.automation = true
	for i in 240:
		await process_frame
		sim.health = 100.0
	for i in 900:
		if sim.mode == "wave" and sim.wave_elapsed > 3.0 and sim.enemies.size() > 4:
			break
		if sim.mode == "intermission":
			sim.skip_break()
		await process_frame
		sim.health = 100.0
	sim.ult_charge = 1.0
	print("NUKE state mode=", sim.mode, " menu=", game.menu, " ready=", sim.ultimate_ready(), " paused=", sim.paused, " ult=", sim.ult)
	var point: Vector2 = sim.defense_position() + Vector2(260, -120)
	game.ask_ultimate(point)
	check(game.rigs.armed(), "the launcher opens")
	check(is_instance_valid(game.siren_voice) and game.siren_voice.playing, "the siren goes up with it")
	for i in 50:
		await process_frame
		sim.health = 100.0
	check(game.field.nuke_alert > .5, "the field's edges pulse red while armed")
	await save_frame(out, "n0_armed")
	game.rigs.disarm()
	game.fire_ultimate_at(point)
	check(not sim.ult.is_empty() and str(sim.ult.kind) == "nuke", "the warhead is away")
	var marks: Array[float] = [.12, .24, .4, .8, 1.3, 1.56, 1.75, 2.1, 2.8]
	var n: int = 1
	while not sim.ult.is_empty() and not marks.is_empty():
		await process_frame
		sim.health = 100.0
		if float(sim.ult.age) >= marks[0]:
			marks.pop_front()
			await save_frame(out, "n%d_%.2f" % [n, float(sim.ult.age)])
			n += 1
	for i in 120:
		await process_frame
	check(game.field.nuke_alert < .2, "the red fades once it has landed")
	print("NUKE failures=", failures)
	quit()
