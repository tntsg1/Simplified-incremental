extends SceneTree
# Pointer styles side by side (TODO 339): the original dot, the glowing arrow with the reticle,
# the arrow with the reticle only when it locks on. Blank field, an enemy, a button.
# The real mouse is never moved: the game reads main.test_cursor / pointer_frame.test_point.
# Run windowed off-screen: --path . --position 5000,5000 -s res://tests/cursor_shots.gd -- <out dir>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func aim(at: Vector2) -> void:
	game.test_cursor = at
	game.pointer_frame.test_point = at
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)

func shot(path: String, at: Vector2, half: Vector2) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var r := Rect2i(Vector2i(at - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://build/review/cursor"
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(2)
	game.start_challenge(2)
	var sim = game.sim
	sim.automation = false
	for i in range(60 * 30):
		sim.advance(1.0 / 60.0)
		if sim.enemies.size() >= 8:
			break
	await frames(90)
	sim.paused = true
	var e: Dictionary = {}
	for x in sim.enemies:
		if not bool(x.dead):
			var p: Vector2 = game.cockpit.glass_unmap(game.field.get_global_transform_with_canvas() * Vector2(x.pos))
			if p.x > 300 and p.x < 1400 and p.y > 140 and p.y < 770:
				e = x
				break
	var enemy_at: Vector2 = game.cockpit.glass_unmap(game.field.get_global_transform_with_canvas() * Vector2(e.pos)) if not e.is_empty() else Vector2(800, 450)
	var blank := Vector2(470, 600)
	var pause: Control = game.ui.get_node("Bottom/PauseButton")
	var button_at: Vector2 = game.cockpit.bent_rect(pause.get_global_rect()).get_center()
	for style in [0, 1, 2]:
		game.pointer_frame.style_id = style
		aim(blank)
		await frames(40)
		await shot(out + "/s%d_blank.png" % style, blank + Vector2(8, 10), Vector2(90, 70))
		if style == 1:
			await shot(out + "/full_arrow.png", Vector2(800, 450), Vector2(800, 450))
		aim(enemy_at + Vector2(3, 2))
		await frames(40)
		await shot(out + "/s%d_enemy.png" % style, enemy_at + Vector2(8, 10), Vector2(90, 70))
		aim(button_at + Vector2(10, 4))
		await frames(40)
		await shot(out + "/s%d_button.png" % style, button_at, Vector2(110, 60))
	# The split itself: onto the button and back off it, frame by frame.
	game.pointer_frame.style_id = 2
	var off := button_at + Vector2(-150, -30)
	aim(off)
	await frames(30)
	aim(button_at + Vector2(10, 4))
	var n := 0
	for f in [1, 2, 2, 3, 4, 12]:
		await frames(f)
		await shot(out + "/split_in_%d.png" % n, (off + button_at) * .5 + Vector2(40, 0), Vector2(220, 70))
		n += 1
	aim(off)
	n = 0
	for f in [1, 2, 2, 3, 4, 12]:
		await frames(f)
		await shot(out + "/split_out_%d.png" % n, (off + button_at) * .5 + Vector2(40, 0), Vector2(220, 70))
		n += 1
	print("CURSOR_SHOTS done enemy=", not e.is_empty(), " button=", button_at)
	quit()
