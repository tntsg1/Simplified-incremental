extends SceneTree
# Rendered check of the Last Light Protocol screens: draft, star chart, doom picker, result.
# Saves stay off (store disabled, blank meta). Never moves the OS pointer.
# Usage (run with --resolution 1600x900 --position 5000,5000): -- <out_dir> [language]
var game: Control
var out := ""

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		if game.get("pointer_frame") != null:
			game.pointer_frame.visible = false
		await process_frame

func shot(name: String) -> void:
	await frames(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("PROTOCOL_SHOT ", name)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	if args.size() > 1:
		game.apply_language(args[1])
	var ui = game.protocol_ui
	ui.ensure_meta()
	ui.meta.apply({"afterglow": 46, "nodes": ["core", "f_dmg1", "f_crit", "e_cash", "p_reroll", "p_legend", "u_charge"], "doom_unlocked": 3, "victories": 2})
	game.show_title()
	await frames(120)
	await shot("title")
	game.open_star_chart()
	await frames(60)
	await shot("star_chart")
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			child.queue_free()
	game.start_game()
	await frames(40)
	await shot("doom_picker")
	game.start_game(2)
	await frames(30)
	game.sim.proto.held.assign(["high_explosive", "high_explosive", "wide_fuse", "arc", "calibration", "interest"])
	game.sim.proto.offer.assign(["supernova", "glass_cannon", "high_explosive"])
	game.sim.proto.picks_left = 1
	game.sim.proto.rerolls_left = 1
	game.sim.proto.cache.clear()
	ui.open_draft("boss")
	await frames(40)
	await shot("draft")
	ui.pick("high_explosive")
	await frames(30)
	game.sim.stage = 3
	game.sim.wave = 6
	game.sim.proto.fork.assign(["anomaly", "vault", "twin"])
	ui.open_fork()
	await frames(40)
	await shot("fork")
	ui.choose_route("anomaly")
	game.sim.paused = true
	await frames(30)
	await shot("hud")
	game.sim.paused = false
	game.sim.proto.held.assign(["conductor", "ignite", "timed_fuse", "chill_wave"])
	game.sim.proto.cache.clear()
	for key in ["damage", "reload", "crit", "area", "pierce", "targets"]:
		game.sim.levels[key] = 20
	game.sim.levels.damage = 70
	game.sim.levels.crit = 40
	game.sim.levels.targets = 25
	game.sim.money = 1e30
	game.open_shop()
	await frames(40)
	await shot("shop")
	game.close_modal()
	game.sim.stage = 9
	game.sim.mode = "victory"
	ui.run_glow = 151
	game.show_result()
	await frames(40)
	await shot("result")
	quit()
