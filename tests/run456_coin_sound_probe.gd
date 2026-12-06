extends SceneTree
# TODO 456: every point counted in the pay-out rings a coin (bright bus), every landing clicks.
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
	out = ""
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
	main.audio.enabled = true
	main.audio.effects_level = maxf(main.audio.effects_level, .8)
	game.set_phase("cashout")
	await wait(.25)
	
	await wait(1.1)
	
	await wait(3.4)
	
	var a = main.audio
	print("RUN456 muffled=%s coin_bus=%s played coin=%d click=%d jackpot=%d total=%d enabled=%s" % [a.muffled, a.lane("coin", -1.0), int(a.played.get("coin", 0)), int(a.played.get("latch_click", 0)), int(a.played.get("coin_jackpot", 0)), int(game.cashout.total), a.enabled])
	print("RUN455 counter shows %d before collecting (money %d)" % [int(game.cash_shown), m])
	
	game.cashout.go_on()
	await wait(.3)
	if is_instance_valid(game.cashout) and game.phase == "cashout":
		game.cashout.go_on()
	await wait(.6)
	
	await wait(1.5)
	print("RUN455 phase after: %s, counter %s, money %d" % [game.phase, game.cash_text.text, r.money])
	quit()
