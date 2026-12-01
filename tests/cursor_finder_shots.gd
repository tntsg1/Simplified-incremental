extends SceneTree
# Cursor finder samples (TODO 359): same paused moment with the finder off and on, the arrow over
# the brightest part of the field, and mid-shake. The real mouse is never moved.
# Run windowed off-screen: --path . --position 5000,5000 -s res://tests/cursor_finder_shots.gd -- <out dir>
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
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://build/review/finder"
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
	var spots: Array[Vector2] = [Vector2(1010, 330), Vector2(805, 470)]
	for k in range(spots.size()):
		aim(spots[k])
		await frames(30)
		for on in [false, true]:
			game.cursor_finder.modulate.a = 1.0 if on else 0.0
			await frames(2)
			await shot(out + "/%d_%s_full.png" % [k, "on" if on else "off"], Vector2(800, 450), Vector2(800, 450))
			await shot(out + "/%d_%s_zoom.png" % [k, "on" if on else "off"], spots[k] + Vector2(8, 10), Vector2(80, 60))
			if on:
				await shot(out + "/%d_top.png" % k, Vector2(spots[k].x, 40), Vector2(300, 40))
				await shot(out + "/%d_left.png" % k, Vector2(40, spots[k].y), Vector2(40, 260))
	game.cursor_finder.modulate.a = 1.0
	var centre := Vector2(620, 560)
	for i in range(14):
		aim(centre + Vector2(70 if i % 2 == 0 else -70, 0))
		await frames(4)
	aim(centre)
	await frames(3)
	await shot(out + "/2_shake_full.png", Vector2(800, 450), Vector2(800, 450))
	await shot(out + "/2_shake_zoom.png", centre, Vector2(170, 150))
	await shot(out + "/2_shake_top.png", Vector2(centre.x, 40), Vector2(300, 40))
	# The red wake: a smooth curving sweep (moderate), then a fast swipe, captured mid-motion.
	await frames(90)
	for speed in [0, 1]:
		var n: int = 26 if speed == 0 else 12
		var last := Vector2.ZERO
		for i in range(n):
			var t: float = float(i) / float(n - 1)
			last = Vector2(380, 380) + Vector2(t * (360.0 if speed == 0 else 520.0), sin(t * PI) * -120.0)
			aim(last)
			await frames(1)
		await shot(out + "/3_wake_%s.png" % ("sweep" if speed == 0 else "fast"), last + Vector2(-150, 0), Vector2(260, 130))
		await frames(40)
	await shot(out + "/3_wake_stopped.png", Vector2(750, 380), Vector2(200, 100))
	print("FINDER_SHOTS find=%.2f" % game.cursor_finder.find)
	quit()
