extends SceneTree
# TODO 447: the expedition fight on screen — the guns, the module bar, the numbers. Windowed
# (--position 5000,5000). Args: <out dir> [weapons: e.g. 0:3,4:1,1:2] [modules: chain,focus]
var out: String = ""

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.6)
	main.open_expedition()
	await wait(.5)
	var game = main.expedition.get_child(0)
	game.seed_value = 7
	game.new_run()
	var weapons: Array = []
	if args.size() > 1 and args[1] != "":
		for part in args[1].split(","):
			var kv: PackedStringArray = part.split(":")
			weapons.append({"idx": int(kv[0]), "level": int(kv[1])})
		game.run.weapons = weapons
	if args.size() > 2 and args[2] != "":
		game.run.modules = Array(args[2].split(","))
	if args.size() > 4 and args[4] != "":
		game.run.round_index = int(args[4])  # (a later scale: the fight's sky and threats)
	game.sim.sync_loadout()
	if args.size() > 3 and args[3] == "up":
		# Pretend each gun was one level lower at the last fight (shows the level-up pop).
		for w in game.run.weapons:
			game.fx.known_levels[int(w.idx)] = maxi(1, int(w.level) - 1) if int(w.level) > 1 else 0
	game.set_phase("map")
	await wait(2.0)
	var until: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		if is_instance_valid(game.chart) and game.run.chosen < 0:
			game.chart.choose_slot(0)
		await wait(.2)
	await wait(.5)
	await shot("f00")
	await wait(2.5)
	await shot("f01")
	# f02 / f03: taken in the thick of it (numbers up, a kill bursting), as a player sees it.
	for name_key in ["f02", "f03"]:
		var until2: int = Time.get_ticks_msec() + 6000
		await wait(.6)
		while Time.get_ticks_msec() < until2 and not (game.fx.numbers.size() >= 2 and game.fx.bursts.size() >= 1):
			await process_frame
		await shot(name_key)
		if is_instance_valid(game.chips):
			var gp: Array = []
			for w in game.run.weapons:
				gp.append(game.chips.get_global_transform_with_canvas().affine_inverse() * game.field.get_global_transform_with_canvas() * game.sim.weapon_origin(int(w.idx)))
			print("STRIP veil=%.2f guns=%s strip_pos=%s" % [game.chips.veil, str(gp), str(game.chips.global_position)])
	print("FIGHT hp=", game.sim.health, " kills=", game.sim.fight_kills)
	quit()
