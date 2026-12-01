extends SceneTree
# The celestial row of the Defense Circuit (TODO 348): every layout, the row's trunk picked.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/body_circuit_shots.gd -- <out dir>
var game: Control
func _initialize() -> void:
	call_deferred("run")
func frames(n: int) -> void:
	for i in n: await process_frame
func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	game.start_challenge(2)
	await frames(20)
	var sim = game.sim
	sim.money = 1e30
	sim.bodies[2] |= 1
	game.open_shop()
	await frames(10)
	var t = game.tech_tree
	t.intro = 3.0
	t.panel_t = 1.0
	t.emerge = 1.0
	for lay in ["wafer", "board", "hive"]:
		t.switch_layout(lay)
		await frames(90)
		t.selected = "T:bodies"
		t.shown = "T:bodies"
		await frames(30)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "/circuit_" + lay + ".png")
	t.try_buy("body_power")
	await frames(40)
	print("BODYROW power owned=", t.Data.owned(sim, "body_power"), " body mult=", sim.proto.mult("body"))
	t.selected = "body_rate"
	t.shown = "body_rate"
	await frames(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/circuit_chip.png")
	quit()
