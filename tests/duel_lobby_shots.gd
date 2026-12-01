extends SceneTree
# Stills of the duel's lobby under the mouse (pushed events only; the real cursor is never moved) and
# of the left's staged gate mid-throw. Saves stay off.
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

func point(at_field: Vector2) -> void:
	var at: Vector2 = duel.get_global_transform() * (duel.stage.position + at_field * duel.stage.scale.x)
	at *= Vector2(root.size) / root.get_visible_rect().size
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.reached = 3
	game.start_duel()
	await frames(10)
	duel = game.duel
	duel.opponent = 2
	point(Vector2(380, 600))
	await frames(40)
	await shot("lobby_left")
	point(Vector2(800, 600))
	await frames(30)
	await shot("lobby_start")
	point(Vector2(1240, 610))
	await frames(40)
	await shot("lobby_right")
	duel.opponent = 0
	duel.start_match()
	duel.state = "live"
	var left: Dictionary = duel.players[0]
	left.cards = ["heavy", "turret"]
	duel.key(0, duel.UP)
	await frames(12)
	duel.key(0, duel.RIGHT)
	await frames(4)
	await shot("gate_mid")
	await frames(3)
	await shot("gate_slam")
	quit()
