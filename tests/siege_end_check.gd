extends SceneTree
# Core Siege's ends: the title tile (locked, then open), the core falling with a revive on offer, the
# result and the best run kept, the clear paying afterglow, and going again. Saves stay off: the
# afterglow and the records change only in memory.
# Usage: -- [out_prefix]
var game: Control
var siege: Node2D
var sim: RefCounted
var out: String = ""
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

func shot(name: String) -> void:
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + name + ".png")

func run() -> void:
	out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	var meta = game.protocol_ui.meta
	meta.reached = 0
	meta.victories = 0
	meta.siege_wave = 0
	meta.siege_time = 0.0
	game.show_title()
	await frames(30)
	check(game.title_screen.find_child("MenuSiege", true, false) == null and game.title_screen.has_method("press_core") and not game.siege_open(), "the title's core is Core Siege's door (no menu row), locked before chapter 2")
	await shot("_title_locked")
	meta.reached = 2
	meta.siege_wave = 7
	game.title_screen.refresh()
	await frames(20)
	check(game.siege_open(), "past chapter 2 it opens")
	await shot("_title_open")
	game.title_screen.press_core()
	siege = game.siege
	sim = game.sim
	await frames(90)
	check(siege.on and game.menu == "", "pressing the core starts the run")
	# The core falls: the revive is offered and bought.
	meta.afterglow = 10
	sim.fail_stage()
	await frames(30)
	check(siege.ending == "fallen" and sim.paused, "a fallen core stops the run and offers the revive")
	await shot("_fallen")
	siege.key(2)
	await frames(10)
	check(siege.ending == "" and not sim.paused and is_equal_approx(float(sim.health), 50.0) and int(meta.afterglow) == 4, "six afterglow buys the core back at half")
	await frames(30)
	sim.fail_stage()
	await frames(30)
	siege.key(2)
	await frames(5)
	check(siege.ending == "fallen", "only one revive a run")
	siege.key(3)
	await frames(30)
	check(siege.ending == "result" and siege.end_lines.size() == 7, "the result shows the run's numbers")
	await shot("_result_lost")
	siege.key(2)
	await frames(60)
	check(siege.on and siege.ending == "" and not sim.paused, "going again starts a fresh run")
	# The clear: wave 10's enemy core gone and the field empty.
	var glow: int = int(meta.afterglow)
	sim.wave = 10
	siege.seen_wave = 10
	siege.boss.spawned[10] = true
	siege.boss.spawned[5] = true
	sim.spawn_left = 0
	for e in sim.enemies:
		e.dead = true
	await frames(10)
	check(siege.ending == "result" and siege.won and int(meta.afterglow) > glow and int(meta.siege_wave) == 11 and float(meta.siege_time) > 0.0, "the clear pays afterglow and keeps the best run")
	await frames(20)
	await shot("_result_won")
	siege.key(3)
	await frames(30)
	check(not sim.siege and game.menu == "title", "back to the title")
	print("END_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
