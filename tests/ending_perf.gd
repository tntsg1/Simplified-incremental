extends SceneTree
# Frame time through the ending's busiest stretches (the bangs, the crunch, the scales, the meteor)
# with the player clicking fireworks as fast as allowed. Saves stay off.
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	game.audio.set_enabled(false)
	game.play_ending()
	var scene = game.cinema.ending_scene
	for window in [[0.5, 4.0, "bang"], [8.5, 4.5, "crunch"], [13.0, 3.0, "bang2"], [15.5, 4.0, "ch10"], [33.0, 4.0, "ch5"], [50.5, 4.4, "meteor"], [57.5, 3.0, "archive"]]:
		game.cinema.t = float(window[0])
		var frames: Array[float] = []
		var last: int = Time.get_ticks_usec()
		var until: int = Time.get_ticks_msec() + int(float(window[1]) * 1000)
		var n: int = 0
		while Time.get_ticks_msec() < until:
			n += 1
			if n % 8 == 0:
				scene.launch(Vector2(randf() * scene.size.x, randf() * scene.size.y * .6), false)
			await process_frame
			var now: int = Time.get_ticks_usec()
			frames.append((now - last) / 1000.0)
			last = now
		frames.sort()
		print("ENDING_PERF %s p50=%.1fms p95=%.1fms sparks=%d" % [window[2], frames[frames.size() / 2], frames[int(frames.size() * .95)], scene.sparks.size()])
	quit()
