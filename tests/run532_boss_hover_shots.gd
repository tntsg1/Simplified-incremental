extends SceneTree
# TODO 532: the colossus's rules as the player reads them. Two shots:
# - the star chart's boss place under the pointer, its rules spelled out;
# - the supply depot's line about the colossus's second rule.
# The run holds heavy armour and the short circuit, so both bracketed notes the user asked out would show.
# Windowed (--position 5000,5000), 1920x1080, a temporary APPDATA; no real save is touched.
# Args: <out dir> <tag> [language]
var out: String = ""
var tag: String = ""

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + "/" + tag + "_" + name_key + ".png")
	print("SHOT ", tag, "_", name_key)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	tag = args[1] if args.size() > 1 else "shot"
	var lang: String = args[2] if args.size() > 2 else "zh"
	DirAccess.make_dir_recursive_absolute(out)
	var prefs := ConfigFile.new()
	prefs.load("user://skyguard_preferences.cfg")
	prefs.set_value("ui", "language", lang)
	prefs.save("user://skyguard_preferences.cfg")
	load("res://scripts/run/run_save.gd").use_memory()
	load("res://scripts/run/run_profile.gd").use_memory({"fleets": ["standard", "slim", "market", "celestial"], "last": {"fleet": "slim", "rung": 0}})
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.4)
	main.open_expedition()
	await wait(1.5)
	var game = main.expedition.get_child(0)
	game.seed_value = 11
	game.new_run()
	var r = game.run
	r.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 1}]
	r.modules = ["chain", "focus", "warhead"]
	r.money = 23
	r.rule = "armor"
	r.rule2 = "short"
	game.sim.sync_loadout()
	game.set_phase("map")
	await wait(2.5)
	var boss_zone: int = -1
	for nd in r.path:
		if str(nd.kind) == "boss":
			boss_zone = int(nd.zone)
	# The pointer over the colossus's place (run_map.gd's test_mouse: the chart's own coordinates).
	game.chart.test_mouse = game.chart.screen_of(boss_zone)
	await wait(1.0)
	await shot("map_boss_hover")
	game.chart.test_mouse = Vector2.INF
	r.roll_shop()
	game.set_phase("shop")
	await wait(3.2)
	await shot("shop_boss_rules")
	print("RUN532_SHOTS done (boss zone %d, rules %s)" % [boss_zone, str(r.all_rules())])
	quit(0)
