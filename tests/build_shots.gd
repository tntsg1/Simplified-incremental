extends SceneTree
# Rendered check of the build mechanics in a real space wave: fire, ice, current and culls.
# Saves stay off. Never moves the OS pointer.
# Usage (run with --resolution 1600x900 --position 5000,5000): -- <out_dir> [stage]
var game: Control

func _initialize() -> void:
	call_deferred("run")

func wait_real(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		game.sim.health = 100.0
		if game.get("pointer_frame") != null:
			game.pointer_frame.visible = false
		await process_frame

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("BUILD_SHOT ", path)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 3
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
	quit()
