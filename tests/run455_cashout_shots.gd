extends SceneTree
# TODO 446 step 2: the cash-out on screen — landing, counting, counted, collected.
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
	load("res://scripts/run/run_card.gd").test_mouse = at
	if game != null and is_instance_valid(game.pointer_frame):
		game.pointer_frame.test_point = at

func find_shop(n: Node):
	if n.get_script() != null and str(n.get_script().resource_path).ends_with("run_shop.gd"):
		return n
	for c in n.get_children():
		var f = find_shop(c)
		if f != null:
			return f
	return null

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.6)
	main.open_expedition()
	await wait(.5)
	game = main.expedition.get_child(0)
	game.seed_value = 11
	game.new_run()
	var r = game.run
	r.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 1}]
	r.modules = ["chain", "focus", "warhead"]
	r.money = 23
	r.choose(0)
	r.fight_won(true, false, 30)
	game.sim.sync_loadout()
	point(Vector2(1500, 880))
	var m: int = r.money
	game.set_phase("cashout")
	await wait(.25)
	await shot("c00_rise")
	await wait(1.1)
	await shot("c01_counting")
	await wait(3.4)
	await shot("c02_counted")
	print("RUN455 counter shows %d before collecting (money %d)" % [int(game.cash_shown), m])
	await shot("c02b_button")
	game.cashout.go_on()
	await wait(.3)
	if is_instance_valid(game.cashout) and game.phase == "cashout":
		game.cashout.go_on()
	await wait(.6)
	await shot("c03_shop")
	await wait(1.5)
	print("RUN455 phase after: %s, counter %s, money %d" % [game.phase, game.cash_text.text, r.money])
	quit()
