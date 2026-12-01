extends SceneTree
# Core Siege pick storyboard (TODO 373): the three cards, one under the cursor, then the taken one
# flying onto the core. Frames held at fixed moments. Args: <out dir> [card 0-2]
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var pick: int = int(args[1]) if args.size() > 1 else 1
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_siege()
	for i in 120: await process_frame
	var siege = game.siege
	siege.open_pick()
	siege.pick_mouse = siege.pick_card_at(pick)
	for i in 50: await process_frame
	await shot(out + "/0_hover.png")
	# A click on the hovered card.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(-1, -1)
	siege.pick_clock = 1.0
	siege.choose(pick)
	for t in [0.07, 0.25, 0.4, 0.52, 0.62, 0.75, 0.95, 1.15]:
		siege.pick_clock = t
		siege.pick_hit_done = t >= siege.PICK_HIT
		await process_frame
		siege.pick_clock = t
		siege.pick_layer.queue_redraw()
		await shot(out + "/t%03d.png" % int(t * 100))
	print("SIEGE shots done offer=", siege.offer)
	quit()
func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
