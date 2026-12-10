extends SceneTree
# TODO 462: one of the four chapter guns in a fight — on its city roof, then round the core out in
# Earth orbit. Windowed (--position 5000,5000); the save is never touched; no pointer moves.
# Args: <out dir> <gun index> [file prefix]
const D = preload("res://scripts/run/run_data.gd")
var out: String = ""
var fails: int = 0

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

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RUN462S ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	var gun: int = int(args[1])
	var pre: String = args[2] if args.size() > 2 else ""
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
	game.seed_value = 30 + gun
	game.new_run()
	var r = game.run
	r.weapons = [{"idx": 0, "level": 2}, {"idx": gun, "level": 3}, {"idx": 1, "level": 1}]
	r.modules = ["warhead", "focus", "full"]
	game.sim.sync_loadout()
	var fired: Array = []
	game.sim.fired.connect(func(i, _a, _b, _c): if i == gun: fired.append(i))
	var first: Array = r.choices()
	r.choose(int(first[0]))
	game.play_node()
	await wait(6.5 if gun != 5 else 5.2)
	await shot(pre + "%d_city" % gun)
	check(game.phase == "fight" and fired.size() >= 1, "%s fires on its city roof" % D.WEAPONS[gun].name)
	game.sim.end_fight(true)
	await wait(.3)
	r.round_index = 1
	r.open_round()
	first = r.choices()
	r.choose(int(first[0]))
	game.sim.sync_loadout()
	fired.clear()
	game.set_phase("fight")
	game.play_node()
	await wait(6.0 if gun != 5 else 5.2)
	await shot(pre + "%d_space" % gun)
	check(int(game.sim.stage) == 1 and fired.size() >= 1, "%s fires out in Earth orbit" % D.WEAPONS[gun].name)
	print("RUN462S fails=%d" % fails)
	quit()
