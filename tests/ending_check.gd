extends SceneTree
# The ending (ending_scene.gd): the final boss's fall starts it, the per-chapter record is
# kept, frames from each part of the cycle (branes, bang, the wide universe, the crunch, the
# point, the second bang, colossi breaking, threats streaming past, the meteor, the cut),
# skip goes to the Honor Archive, its buttons work, presentation never writes the campaign.
# Saves stay off. Usage: -- <out_dir>
var game: Control
var out: String
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
		print("ENDING_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/ending_%s.png" % [out, name])

func play_from(t0: float, seconds: float) -> void:
	# Drive the ending's clock by hand so frames land on the same moments every run.
	game.cinema.t = t0
	var frames: int = int(seconds * 60.0)
	for i in range(frames):
		game.cinema.t += 1.0 / 60.0
		await process_frame

func run() -> void:
	out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://proofs"
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	game.audio.set_enabled(false)
	var sim = game.sim
	# The per-chapter record.
	sim.mark_chapter()
	sim.elapsed += 300.0
	sim.kills += 1200
	sim.weapon_damage[0] += 5e6
	sim.chapter_mark["boss_at"] = sim.elapsed - 40.0
	sim.log_chapter()
	var entry: Dictionary = sim.chapter_log.back() if not sim.chapter_log.is_empty() else {}
	check(not entry.is_empty() and is_equal_approx(float(entry.seconds), 300.0) and int(entry.kills) == 1200 and int(entry.weapon) == 0 and is_equal_approx(float(entry.boss_seconds), 40.0), "a cleared chapter logs its time, kills, weapon and boss fight")
	var round_trip = preload("res://scripts/combat.gd").new()
	round_trip.restore(JSON.parse_string(JSON.stringify(sim.snapshot())))
	check(round_trip.chapter_log.size() == sim.chapter_log.size(), "the chapter record survives a save")
	# Fill in a plausible record for every chapter, then win the last one for real.
	sim.chapter_log.clear()
	for k in range(10):
		sim.chapter_log.append({"stage": k, "seconds": 300.0 + k * 90.0, "kills": 1500 * (k + 1), "retries": 1 if k == 7 else 0, "weapon": k, "damage": pow(10.0, 6 + k * 3), "boss_seconds": 30.0 + k * 4.0})
	sim.chapter_log.remove_at(2)  # one chapter fought before records began
	sim.elapsed = 4710.0
	sim.kills = 2864193
	sim.attempts = 1
	sim.stage = sim.LAST_STAGE
	sim.wave = 10
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = true
	sim.levels.damage = 400
	sim.start_boss()
	sim.enemies[0].hp = 1.0
	sim.mark_chapter()
	game.cine_mode = "boss"
	for i in range(900):
		sim.advance(1.0 / 60.0)
		if sim.mode == "victory":
			break
	check(sim.mode == "victory", "combat damage defeats the final boss")
	game._process(.016)
	check(game.cinema.ending_active(), "the final boss's defeat starts the ending")
	check(game.menu == "", "the victory result waits for the ending")
	game.cinema.set_process(false)
	var before := JSON.stringify(sim.snapshot())
	var scene = game.cinema.ending_scene
	await play_from(0.0, 0.9)
	await shot("01_branes")
	await play_from(1.0, 0.45)
	await shot("02_bang")
	await play_from(1.5, 4.8)
	await shot("03_universe_wide")
	await play_from(8.0, 3.0)
	await shot("04_crunch")
	await play_from(11.8, 1.0)
	await shot("05_point")
	await play_from(12.9, .6)
	await shot("06_bang_again")
	await play_from(scene.JOURNEY_AT, 1.1)
	await shot("07_ch10_colossus")
	await play_from(scene.JOURNEY_AT + 1.2, .5)
	await shot("08_ch10_breaks")
	scene.launch(scene.size * Vector2(.3, .3), false)
	scene.launch(scene.size * Vector2(.75, .25), false)
	await play_from(scene.JOURNEY_AT + 5 * scene.STOP, 1.3)
	await shot("09_ch5_threats")
	await play_from(scene.JOURNEY_AT + 7 * scene.STOP + 1.5, .8)
	await shot("10_ch3_unrecorded")
	await play_from(scene.METEOR_AT, 3.6)
	await shot("11_meteor")
	await play_from(scene.CUT_AT, 1.6)
	await shot("12_cut")
	check(scene.struck.has("bang") and scene.struck.has("bang2") and scene.struck.has(0), "both bangs and the first colossus went off: %s" % str(scene.struck.keys()))
	check(before == JSON.stringify(sim.snapshot()), "the ending never writes the campaign")
	# Skip: straight to the archive; it holds, with its buttons.
	game.cinema.t = 20.0
	game.cinema.skip_ending()
	check(float(game.cinema.t) >= scene.ARCHIVE_AT, "skip jumps to the Honor Archive")
	await play_from(float(game.cinema.t), 2.5)
	await shot("10_archive")
	check(scene.buttons.size() == 4 and scene.buttons[0].text == game.words("开启下一轮", "Start next run"), "the archive offers the next run alongside its other choices")
	game._process(.016)
	check(game.cinema.ending_active() and game.menu == "", "the archive holds until the player chooses")
	game.ending_action("replay")
	check(game.cinema.ending_active() and float(game.cinema.t) < 1.0, "replay starts the ending again")
	game.ending_action("menu")
	await process_frame
	check(not game.cinema.ending_active() and game.menu == "title" and not game.ending_skip.visible, "main menu leaves the ending cleanly")
	# A finished campaign loaded later offers the result without forcing the film.
	var save: Dictionary = JSON.parse_string(before)
	game.saved = save
	game.continue_game()
	game._process(.016)
	check(not game.cinema.ending_active() and game.menu == "result", "continuing a finished campaign shows the victory result")
	print("ENDING_CHECK failures=", failures)
	quit(failures)
