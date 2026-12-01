extends SceneTree
# Overclock (core lever / flywheel speeding every gun): the old rattling loop is gone from the
# campaign, a switch sounds as the boost comes on and power-down as it runs out, each shot gets a
# short sizzle, and the barrels, tracers and muzzle flashes run hot. Saves stay off.
# Usage: -- [out_prefix]
var game: Control
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + what)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func heard(key: String) -> bool:
	for player in game.audio.voices + game.audio.priority_voices:
		if player.playing and player.get_meta("key", "") == key:
			return true
	return false

func watch(key: String, n: int) -> bool:
	for i in range(n):
		await process_frame
		if heard(key):
			return true
	return false

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(30)
	var sim = game.sim
	sim.paused = false
	sim.mode = "wave"
	sim.automation = true
	sim.levels.turrets = 6
	await frames(120)
	check(game.audio.rapid_player == null or not game.audio.rapid_player.playing, "no rattle at the usual rate")
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "_normal.png")
	sim.overload_t = 5.0
	check(await watch("overclock_on", 20), "the switch sounds as the boost comes on")
	check(await watch("overclock_tail", 90), "shots carry the sizzle while overclocked")
	check(game.audio.rapid_player == null or not game.audio.rapid_player.playing, "and the old rattle stays silent")
	check(game.audio.hot_pitch() > 1.05, "the guns sound higher")
	await frames(30)
	check(game.field.overheat > .9, "the barrels have heated up")
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + "_hot.png")
	sim.overload_t = 0.0
	check(await watch("overclock_off", 20), "power falls away as the boost runs out")
	sim.paused = true
	await frames(10)
	sim.paused = false
	check(not await watch("overclock_on", 20), "a pause is no new boost")
	print("OVERCLOCK_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
