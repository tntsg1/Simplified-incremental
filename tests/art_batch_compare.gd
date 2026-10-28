extends SceneTree
# The threat art drawn as one triangle array per canvas against the plain canvas calls, same
# run, same frozen frame, zoomed crops. Saves stay off. Usage: -- <stage> <out_prefix>
const ArtCanvas = preload("res://scripts/art_canvas.gd")
var game: Control

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(path: String) -> void:
	for id in game.field.art_canvases:
		game.field.art_canvases[id].drawn_frame = -100
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage: int = int(args[0])
	var out: String = args[1]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	game.audio.set_enabled(false)
	var sim = game.sim
	sim.stage = stage
	sim.wave = 5
	sim.automation = true
	for i in range(stage + 1):
		sim.owned[i] = true
	sim.levels.damage = 1
	sim.start_wave()
	game.close_modal()
	await frames(240)
	sim.paused = true
	game.field.reduced_effects = true
	await frames(10)
	ArtCanvas.native = true
	await shot(out + "_native.png")
	ArtCanvas.native = false
	await shot(out + "_batched.png")
	print("ART_COMPARE canvases=", game.field.art_canvases.size())
	var xf: Transform2D = game.field.get_global_transform_with_canvas()
	for id in game.field.art_canvases:
		var c: Node2D = game.field.art_canvases[id]
		if c.visible:
			var at: Vector2 = c.get_global_transform_with_canvas().origin
			print("ART_AT %d %d %d %s" % [int(at.x), int(at.y), int(c.size * xf.get_scale().x), c.key])
	quit()
