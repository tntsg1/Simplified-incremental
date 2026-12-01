extends SceneTree
# The wave report between waves (TODO 348): it holds the fight, names the guns and damage types,
# goes on by itself after a few seconds or at once on a key, and stays out of Core Siege.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/wave_report_check.gd -- [shot.png]
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("WR_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func fight(seconds: float) -> void:
	var sim = game.sim
	sim.automation = true
	for i in range(int(seconds * 60.0)):
		sim.advance(1.0 / 60.0)

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	game.start_challenge(5)
	await frames(10)
	var sim = game.sim
	await fight(12.0)
	check(not sim.wave_damage.is_empty(), "damage is counted per wave")
	var total := 0.0
	for k in sim.wave_kinds:
		total += float(sim.wave_kinds[k])
	var by_source := 0.0
	for k in sim.wave_damage:
		by_source += float(sim.wave_damage[k])
	check(absf(total - by_source) <= by_source * 1e-6 + 1.0, "damage by type adds up to damage by source")
	print("WR sources=", sim.wave_damage.keys(), " kinds=", sim.wave_kinds.keys())
	# The wave closes: the card comes up and the fight holds.
	var wave_before: int = int(sim.wave)
	Campaign_close(sim)
	await frames(3)
	check(is_instance_valid(game.wave_report), "the report comes up when a wave closes")
	check(game.menu == "wave_report" and sim.paused, "the fight holds under the report")
	check(sim.wave_damage.is_empty(), "the next wave counts from zero")
	var card = game.wave_report
	check(card != null and card.sources.size() > 0 and card.kinds.size() > 0, "it lists sources and damage types")
	if card != null:
		print("WR card sources=", card.sources, " kinds=", card.kinds)
	await frames(30)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0])
	# It goes on by itself.
	var waited := 0
	while is_instance_valid(game.wave_report) and waited < 400:
		await process_frame
		waited += 1
	check(not is_instance_valid(game.wave_report) and game.menu == "" and not sim.paused, "it goes on by itself")
	# A key goes on at once.
	Campaign_close(sim)
	await frames(3)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await frames(45)  # the band folds back over FOLD (TODO 375)
	check(not is_instance_valid(game.wave_report) and not sim.paused, "a key goes on at once")
	# Switched off: no card, no hold.
	game.wave_reports = false
	Campaign_close(sim)
	await frames(3)
	check(not is_instance_valid(game.wave_report) and not sim.paused, "switched off, waves run straight on")
	print("WR checks=", checks, " failures=", failures, " wave_before=", wave_before)
	quit()

func Campaign_close(sim) -> void:
	sim.wave_closed.emit(sim.close_wave_report())
