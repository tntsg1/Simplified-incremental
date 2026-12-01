extends SceneTree
# Core Siege's practice room: the locked weapon, the tier, the enemy setting, an enemy core called up, no end.
# Saves stay off.
# Usage: -- [out_prefix]
var game: Control
var siege: Node2D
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

func press(id: String) -> void:
	siege.practice_rows[id].pressed.emit()
	await frames(2)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.start_siege_practice()
	siege = game.siege
	var sim: RefCounted = game.sim
	await frames(200)
	check(siege.practice and is_instance_valid(siege.practice_panel) and siege.practice_panel.visible, "the practice room is up with its controls")
	await press("form:flame")
	await frames(30)
	check(str(siege.cards[0].form) == "flame" and str(siege.cards[1].form) == "flame", "both strings are the locked weapon")
	check(int(siege.cards[0].code[0]) != int(siege.cards[1].code[0]), "the two start different ways")
	await press("tier:3")
	check(siege.tier == 3, "the tier is set straight to full")
	await shot("_0_panel")
	await press("flow:2")
	await frames(300)
	var many: int = sim.enemies.filter(func(e): return not bool(e.dead)).size()
	await press("flow:0")
	await frames(30)
	var none: int = sim.enemies.filter(func(e): return not bool(e.dead) and not e.has("siege_boss")).size()
	check(many > 40 and none == 0, "the enemy setting fills and empties the field (%d, then %d)" % [many, none])
	await press("boss:eye:10")
	await frames(240)
	check(siege.boss.up() and siege.boss.kind == "eye" and siege.boss.final, "the chosen enemy core comes, wave 10's")
	await shot("_1_boss")
	await press("boss_off")
	check(not siege.boss.up(), "and goes again")
	var wave: int = int(sim.wave)
	await press("flow:1")
	await press("god")
	check(not siege.practice_god, "the core can be hurt")
	sim.fail_stage()
	await frames(10)
	check(not siege.picking and siege.ending == "" and not sim.paused and float(sim.health) >= 90.0, "a fallen core stands straight back up (%s %s %s %s)" % [siege.picking, siege.ending, sim.paused, sim.health])
	await frames(600)
	check(int(sim.wave) == wave and not siege.picking, "the wave never moves on, no pick of three (%d -> %d, %s)" % [wave, int(sim.wave), siege.picking])
	await press("leave")
	await frames(10)
	check(not sim.siege and not is_instance_valid(siege.practice_panel), "leaving takes the controls away")
	print("PRACTICE_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
