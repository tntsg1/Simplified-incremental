extends SceneTree
# TODO 509: the expedition's city fight, photographed for its layers: threats low over the skyline (they must
# stand in front of the buildings and the TV tower), the district's name, a hit number, the guns on the ground.
# Run with --fixed-fps 60 so the same frames show the same field. Windowed (--position 5000,5000); the save and
# the profile live in memory; no pointer moves. Args: <out dir> <tag>
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var tag: String = args[1] if args.size() > 1 else "shot"
	DirAccess.make_dir_recursive_absolute(out)
	RunSave.use_memory()
	RunProfile.use_memory({})
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await frames(40)
	main.show_title()
	await frames(20)
	main.open_expedition()
	await frames(6)
	var game = main.expedition.get_child(0)
	game.seed_value = 509
	game.new_run()
	game.run.weapons = [{"idx": 1, "level": 1}]
	game.run.modules = []
	game.sim.sync_loadout()
	await frames(10)
	if is_instance_valid(game.chart):
		game.chart.queue_free()
		game.chart = null
	var round_i: int = int(args[2]) if args.size() > 2 else 0
	if round_i > 0:
		game.run.round_index = round_i
		game.run.rule_rolled_for = round_i
		game.run.open_round()
		game.sim.stage = round_i
		game.sim.sync_loadout()
	game.run.choose(int(game.run.choices()[0]))
	game.play_node()
	game.speed = 1
	game.show_speed()
	var field = game.field
	for k in (10 if round_i == 0 else 2):
		await frames(120)
		var low: int = game.sim.enemies.filter(func(e): return not bool(e.dead) and (field.get_global_transform_with_canvas() * Vector2(e.pos)).y > 440.0).size()
		await RenderingServer.frame_post_draw
		var path: String = "%s/%s_%d.png" % [out, tag, k]
		root.get_texture().get_image().save_png(path)
		var behind: Array = field.get_children().filter(func(c): return c is CanvasItem and c.show_behind_parent).map(func(c): return str(c.name))
		print("SHOT %s  low threats %d  behind-parent order %s" % [path, low, str(behind)])
	quit()
