extends SceneTree
# Rendered check of the build mechanics in a real space wave: fire, ice, current and culls.
# Saves stay off. Never moves the OS pointer.
# Usage (run with --resolution 1600x900 --position 5000,5000): -- <out_dir> [stage]
var game: Control

class PlainFx extends "res://scripts/build_fx.gd":
	func draw_marks(_e: Dictionary, _p: Vector2, _r: float) -> void: pass
	func draw_glow(_g: Node2D) -> void: pass
	func draw_event(_fx: Dictionary, _t: float, _f: float) -> void: pass
	func advance(_d: float) -> void: pass

func _initialize() -> void:
	call_deferred("run")

func wait_real(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	var frames: int = 0
	var started: int = Time.get_ticks_msec()
	game.field.profile.clear()
	var sim_us: int = 0
	while Time.get_ticks_msec() < until:
		game.sim.health = 100.0
		if game.get("pointer_frame") != null:
			game.pointer_frame.visible = false
		await process_frame
		frames += 1
	var keys: Array = game.field.profile.keys()
	var parts: Array[String] = []
	for key in keys:
		parts.append("%s=%.2fms" % [key, float(game.field.profile[key]) / 1000.0 / maxf(1, frames)])
	print("BUILD_FPS %.1f particles %d  %s" % [frames * 1000.0 / maxf(1.0, Time.get_ticks_msec() - started), game.field.build_fx.particles.size(), " ".join(parts)])

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("BUILD_SHOT ", path)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 3
	var plain: bool = args.size() > 2 and args[2] == "plain"
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = stage
	sim.wave = 6
	sim.automation = true
	for i in range(stage + 1):
		sim.owned[i] = true
	sim.levels.damage = 10 + stage * 22
	sim.levels.reload = 10 + stage * 13
	sim.levels.crit = 5 + stage * 3
	sim.levels.turrets = mini(48, 6 + stage * 5)
	sim.money = 1e30
	sim.Campaign.start_wave(sim)
	if plain:
		# Baseline: the same fights with the build visuals switched off.
		game.field.build_fx = PlainFx.new(game.field)
	sim.proto.fork.clear()
	var builds: Dictionary = {
		"burn": ["ignite", "fuel", "napalm", "wildfire", "searing", "ignite"],
		"frost": ["chill_wave", "deep_freeze", "brittle", "shatter", "permafrost", "chill_wave"],
		"shock": ["conductor", "relay", "high_voltage", "static_field", "conductor", "thunderstorm"],
		"mixed": ["ignite", "chill_wave", "conductor", "cull_line", "thermal_shock", "superconductor"],
	}
	for name in builds:
		sim.proto.held.assign(builds[name])
		sim.proto.cache.clear()
		game.close_modal()
		sim.paused = false
		await wait_real(5.0)
		await shot("%s/%s.png" % [out, name])
	# Close-up of every strike and reaction, fired at fixed spots on a paused field.
	sim.paused = true
	sim.enemies.clear()
	var spots: Array = [["react_vaporize", Vector2(220, 200)], ["react_overload", Vector2(500, 200)], ["react_superconduct", Vector2(780, 200)], ["react_flashfire", Vector2(220, 440)], ["react_fracture", Vector2(500, 440)], ["react_pulse", Vector2(780, 440)]]
	for frame_t in [0.12, 0.3]:
		game.field.feedback.clear()
		game.field.build_fx.particles.clear()
		for pair in spots:
			sim.status_fx.emit(pair[0], pair[1], pair[1])
		sim.status_fx.emit("bolt", Vector2(380, 0), Vector2(360, 330))
		sim.status_fx.emit("zap", Vector2(600, 330), Vector2(720, 320))
		sim.status_fx.emit("shatter", Vector2(900, 330), Vector2(900, 330))
		sim.status_fx.emit("cull", Vector2(120, 330), Vector2(120, 330))
		var until: int = Time.get_ticks_msec() + int(frame_t * 1000)
		while Time.get_ticks_msec() < until:
			await process_frame
		await shot("%s/reactions_%d.png" % [out, int(frame_t * 100)])
	quit()
