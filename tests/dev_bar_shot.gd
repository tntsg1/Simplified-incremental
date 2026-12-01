extends SceneTree
# The developer bar: every button on screen, wrapping upwards when the row is full. Saves stay off.
# Usage: -- out.png
func _init() -> void:
	call_deferred("run")

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game: Control = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.dev_mode = true
	game.dev_bar.visible = true
	game.start_siege()
	for i in range(120):
		await process_frame
	var bar: Control = game.dev_bar
	var last: Control = bar.get_child(bar.get_child_count() - 1)
	print("BAR pos=%s size=%s screen=%s last_end=%s" % [bar.position, bar.size, game.size, last.global_position + last.size])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
