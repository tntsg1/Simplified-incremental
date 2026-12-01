extends SceneTree
# The break between waves (TODO 353): a wave ends when its last threat falls, then a quiet spell
# with the report as its screen. The break holds nothing, U still opens the circuit, Space starts
# the next wave now, and on its own the next wave comes after BREAK_TIME.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/wave_break_check.gd -- [shot.png]
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("BREAK_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func until_break(sim) -> bool:
	for i in range(60 * 240):
		sim.health = 100.0  # the break is under test here, not the defense
		sim.advance(1.0 / 60.0)
		if sim.mode == "intermission":
			return true
	return false

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	game.start_challenge(1)
	await frames(10)
	var sim = game.sim
	sim.automation = true
	sim.money = 1e12
	var wave0: int = int(sim.wave)
	check(await until_break(sim), "a wave ends in a break")
	check(sim.enemies.is_empty(), "the break starts on a clear field")
	await frames(5)
	var card = game.wave_report
	check(is_instance_valid(card) and card.break_mode, "the report is the break's screen")
	check(game.menu == "" and not sim.paused, "the break holds nothing")
	var t0: float = sim.mode_time
	await frames(30)
	check(sim.mode_time > t0 and sim.mode == "intermission", "the break counts down")
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0])
	game.open_shop()
	await frames(10)
	check(game.menu == "shop" and not card.visible, "U opens the circuit over the break, the card steps aside")
	var held: float = sim.mode_time
	await frames(30)
	check(is_equal_approx(sim.mode_time, held), "the break waits while the circuit is open")
	game.close_modal()
	await frames(40)
	check(card.visible and sim.mode == "intermission", "the card comes back after the circuit")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await frames(10)
	check(sim.mode == "wave" and int(sim.wave) == wave0 + 1, "Space starts the next wave now")
	# TODO 385: a second Space while the report folds away (the wave just began) calls nothing.
	var again := InputEventKey.new()
	again.keycode = KEY_SPACE
	again.pressed = true
	root.push_input(again)
	await frames(5)
	check(not sim.called_early and sim.spawn_left > 0, "a Space as the wave begins does not call it")
	await frames(90)
	check(not is_instance_valid(game.wave_report), "the card leaves with the break")
	# Left alone, the next break runs out by itself.
	check(await until_break(sim), "the next wave ends in a break too")
	await frames(5)
	for i in range(int(sim.BREAK_TIME * 60.0) + 30):
		sim.advance(1.0 / 60.0)
	check(sim.mode == "wave" and int(sim.wave) == wave0 + 2, "the break runs out by itself")
	print("BREAK checks=", checks, " failures=", failures)
	quit()
