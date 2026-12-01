extends SceneTree
# The one-time guides (TODO 349): the world card on a first campaign and the circuit's three steps
# on its first opening. Each shows once, holds the fight, and goes on a key or click.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/tutorial_check.gd -- [shot dir]
var game: Control
var checks := 0
var failures := 0
var out := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("TUT_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)

func shot(name: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")

func card() -> Node:
	for c in game.get_children():
		if c.get_script() == preload("res://scripts/intro_card.gd") and not c.is_queued_for_deletion():
			return c
	return null

func run() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	root.add_child(game)
	await frames(3)
	check(not game.tutorials_on, "tests run with the guides off unless asked")
	game.tutorials_on = true
	game.tutorials_seen = []
	game.saved = {}
	game.start_game(0)
	await frames(5)
	check(card() != null and game.menu == "intro" and game.sim.paused, "the world card comes up and the fight waits")
	await frames(200)
	await shot("tut_world")
	key(KEY_SPACE)
	await frames(60)
	check(card() == null and game.menu == "" and not game.sim.paused, "a key skips the card and the fight goes on")
	check("world" in game.tutorials_seen, "the card is remembered")
	game.start_game(0)
	await frames(5)
	check(card() == null, "the second campaign opens without it")
	# The circuit guide.
	game.open_shop()
	await frames(120)
	var t = game.tech_tree
	check(is_instance_valid(t.guide), "the circuit guide comes up on the first opening")
	await shot("tut_circuit_1")
	key(KEY_SPACE)
	await frames(30)
	check(is_instance_valid(t.guide) and t.guide.step == 1, "a key goes to step two")
	await shot("tut_circuit_2")
	key(KEY_SPACE)
	await frames(30)
	await shot("tut_circuit_3")
	key(KEY_SPACE)
	await frames(10)
	check(not is_instance_valid(t.guide) and "circuit" in game.tutorials_seen, "three steps and it is done, remembered")
	check(game.menu == "shop", "the circuit stays open after the guide")
	game.close_modal()
	await frames(40)
	game.open_shop()
	await frames(120)
	check(not is_instance_valid(game.tech_tree.guide), "the next opening has no guide")
	print("TUT checks=", checks, " failures=", failures)
	quit()
