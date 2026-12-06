extends SceneTree
# TODO 445: the expedition's route on the zone chart — screenshots, opened from the real title.
# Windowed (--position 5000,5000); the pointer is fed through push_input. Args: <out dir>
var out: String = ""
var game = null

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

func point(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	root.push_input(ev)
	if game != null and is_instance_valid(game.pointer_frame):
		game.pointer_frame.test_point = at
	if game != null and is_instance_valid(game.chart):
		game.chart.test_mouse = at

func win_now() -> void:
	# Land the dive, then win the fight at once.
	var until: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		await process_frame
	game.sim.end_fight(true)
	await wait(.3)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.5)
	main.show_title()
	await wait(1.0)
	main.open_expedition()
	await wait(.5)
	game = main.expedition.get_child(0)
	game.seed_value = 7
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 2}, {"idx": 1, "level": 1}]
	game.run.modules = ["focus", "dash"]
	game.sim.sync_loadout()
	game.set_phase("map")
	point(Vector2(800, 700))
	await wait(2.6)
	await shot("m01_start")
	# Two places held, then the third step's fork.
	for k in 2:
		game.chart.choose_slot(0)
		await win_now()
		if k == 0:
			await wait(.8)
			await shot("m07_shop")
		game.leave_shop()
		await wait(.8)
	await wait(2.0)
	var c: Array = game.chart.ordered_choices()
	var sp: Vector2 = game.chart.screen_of(int(game.run.path[int(c[0])].zone))
	for i in 12:
		point(sp + Vector2(4 - i * .3, 10 - i * .6))
		await process_frame
	await wait(.8)
	await shot("m02_fork_hover")
	point(Vector2(800, 760))
	# On to the colossus, then the jump to Earth's orbit.
	while game.run.step <= 5:
		game.chart.choose_slot(0)
		await win_now()
		if game.phase == "shop":
			game.leave_shop()
			await wait(.8)
	await wait(1.6)
	await shot("m03_before_boss")
	await wait(.2)
	print("SHOTS phase=", game.phase, " step=", game.run.step, " round=", game.run.round_index)
	game.chart.choose_slot(0)
	await win_now()
	game.leave_shop()
	await wait(.9)
	await shot("m04_jump")
	await wait(2.4)
	await shot("m05_orbit")
	game.chart.choose_slot(0)
	var until: int = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		await process_frame
	await wait(5.0)
	await shot("m06_orbit_fight")
	game.sim.end_fight(true)
	await wait(.3)
	while game.run.round_index < 2 and not game.run.over:
		if game.phase == "shop":
			game.leave_shop()
			await wait(.8)
		game.chart.choose_slot(0)
		await win_now()
	game.leave_shop()
	await wait(3.0)
	await shot("m08_inner")
	quit()
