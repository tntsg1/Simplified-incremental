extends SceneTree
# Stills of the duel's screens in motion: the picking of supports, the count, the call to fight, a
# round won, the pause and the result. Saves stay off.
# Usage: -- out_prefix
var game: Control
var duel: Control
var out: String = ""

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name_part: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "_" + name_part + ".png")
	print("SHOT ", name_part)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_duel()
	await frames(10)
	duel = game.duel
	duel.opponent = 2
	duel.open_pick()
	duel.picked[0] = ["strafe", "cluster", "heavy", "precision", "laser", "railgun", "mortar", "blackout"]
	duel.pick_cursor[0] = 4
	await frames(40)
	await shot("pick")
	duel.pick_go = .01
	await frames(3)
	duel.state_t = 2.92
	await frames(2)
	await shot("count")
	duel.state_t = .01
	await frames(8)
	await shot("fight")
	duel.end_round(0)
	await frames(14)
	await shot("gap")
	duel.state = "live"
	duel.paused = true
	await frames(20)
	await shot("pause")
	duel.paused = false
	duel.players[0].wins = 1
	duel.end_round(0)
	duel.state = "over"
	duel.match_winner = 0
	duel.state_t = 0.0
	await frames(100)
	await shot("over")
	quit()
