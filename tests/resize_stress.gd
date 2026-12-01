extends SceneTree
# Fullscreen-crash hunt (TODO 344): resize the window through screen-sized resolutions and
# borderless on/off while a wave runs, as a fullscreen toggle does, without covering the screen.
# Saves off. Run off-screen: --path . --position 5000,5000 -s res://tests/resize_stress.gd
var game: Control

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	var sizes: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1600, 900), Vector2i(3840, 2160), Vector2i(1366, 768), Vector2i(2560, 1080)]
	# Title screen first, then a wave in a late chapter.
	for i in range(6):
		DisplayServer.window_set_size(sizes[i % sizes.size()])
		await frames(3)
		print("RESIZE title ", i, " ", DisplayServer.window_get_size())
	game.start_challenge(8)
	await frames(30)
	for i in range(30):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, i % 2 == 0)
		DisplayServer.window_set_size(sizes[i % sizes.size()])
		await frames(1 + i % 4)
		print("RESIZE wave ", i, " ", DisplayServer.window_get_size())
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await frames(10)
	print("RESIZE done")
	quit()
