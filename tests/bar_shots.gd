extends SceneTree
# TODO 423: the bottom bar's system buttons, borderless — plain and with the hover look forced on
# the upgrade button (the mouse is never moved). Windowed. Args: <out dir>
func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	await wait(.5)
	game.sim.stage = 3
	game.sim.start_wave()
	game.update_hud()
	game.layout()
	await wait(1.0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bar_plain.png")
	for c in game.ui.get_node("Bottom/ShopButton").get_children():
		if c.get_script() == preload("res://scripts/bar_key.gd"):
			c.force = true
	await wait(.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/bar_hover.png")
	quit()
