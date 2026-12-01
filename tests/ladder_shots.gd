extends SceneTree
# The ladder view of the Defense Circuit (TODO 388): chapter 2 in progress, Twin Mount and Deadly
# Crits bought (their combo lit), the rest open or ahead. Windowed (--position 5000,5000).
# Args: <out png> [stage=1] [zoomed: 0/1]
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 1
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	for i in 20: await process_frame
	sim.money = 1e14
	sim.research = 1e6
	for key in ["damage", "reload", "crit", "turrets"]:
		sim.levels[key] = maxi(int(sim.levels.get(key, 0)), 12)
	game.open_shop()
	for i in 10: await process_frame
	var tree = game.tech_tree
	tree.switch_layout("ladder")
	for id in ["twin_mount", "deadly_crit"]:
		tree.try_buy(id)
	sim.money = 3.2e9
	sim.research = 9.0
	tree.mouse_override = tree.project(Vector2(tree.ladder_x, lerpf(float(tree.rung_y[2]), float(tree.rung_y[3]), .6)))
	if args.size() > 2 and args[2] == "1":
		tree.mouse_override = tree.project(tree.node_center("deadly_crit"))
	if args.size() > 2 and args[2] == "2":
		tree.close_up("deadly_crit")
	tree.selected = "arc_chain"
	tree.shown = "arc_chain"
	for i in 200: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("LADDER_SHOT held=", sim.proto.held, " layout=", tree.layout_name)
	quit()
