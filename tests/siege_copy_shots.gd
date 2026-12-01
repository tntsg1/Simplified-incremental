extends SceneTree
# Stills of Core Siege's words in place: the first hint and the two strings' cards, then the
# end-of-wave pick (twice, for different cards), to see the longer lines fit. Saves stay off.
# Usage: -- out_prefix
var game: Control

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.siege_tips = []
	game.start_siege()
	game.dev_god = true
	var siege = game.siege
	await frames(150)
	await shot(out + "_hint.png")
	for n in range(2):
		game.sim.wave = 3 + n
		siege.open_pick()
		await frames(40)
		await shot(out + "_pick%d.png" % n)
		siege.key(2)
		await frames(60)
	print("SHOTS done")
	quit()
