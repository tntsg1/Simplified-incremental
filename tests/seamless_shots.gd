extends SceneTree
# Seamless screen changes, frame by frame: the camera diving into the defense core as the
# circuit grows out of it and folding back, the pause hologram rising out of the core over
# a drained battle, the title gathering out of its core and flying apart into the battle.
# Saves stay off. Usage: -- <out_dir>
var game: Control
var out: String

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func at_times(prefix: String, times: Array) -> void:
	var start: int = Time.get_ticks_msec()
	for t in times:
		while Time.get_ticks_msec() - start < int(float(t) * 1000):
			game.sim.health = 100.0
			await process_frame
		await shot("%s_%03d" % [prefix, int(float(t) * 100)])

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.show_title()
	await at_times("title", [1.5])
	game.start_game()
	await at_times("start", [0.15, 0.4, 0.8, 1.4])
	var sim = game.sim
	sim.automation = true
	sim.levels.damage = 30
	await at_times("battle", [2.0])
	game.open_shop()
	await at_times("circuit_open", [0.15, 0.3, 0.45, 0.7, 1.2])
	game.close_modal()
	await at_times("circuit_close", [0.12, 0.3, 0.6])
	await at_times("battle2", [0.8])
	game.city_tactics.open_pause_root()
	await at_times("pause", [0.1, 0.25, 0.6])
	game.close_modal()
	await at_times("resume", [0.15, 0.5])
	game.save_and_exit_to_title()
	await at_times("to_title", [0.15, 0.35, 0.9])
	print("SEAMLESS done tree=", game.tech_tree, " dive=", game.dive)
	quit()
