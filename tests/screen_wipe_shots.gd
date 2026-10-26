extends SceneTree
# Screen changes dissolve instead of cutting: frames from title -> star chart and
# title -> settings mid-wipe, and the cost of the frame that takes the still.
# Saves stay off. Usage: -- <out_dir>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.show_title()
	await wait(2.0)
	var c0: int = Time.get_ticks_usec()
	game.wipe()
	var cap: float = (Time.get_ticks_usec() - c0) / 1000.0
	await wait(0.8)
	c0 = Time.get_ticks_usec()
	game.wipe()
	var cap2: float = (Time.get_ticks_usec() - c0) / 1000.0
	print("WIPE capture first=%.1fms again=%.1fms" % [cap, cap2])
	await wait(0.8)
	var t0: int = Time.get_ticks_usec()
	game.open_star_chart()
	var took: float = (Time.get_ticks_usec() - t0) / 1000.0
	var marks: Array[float] = [0.08, 0.2, 0.33]
	var start: int = Time.get_ticks_msec()
	for m in marks:
		while Time.get_ticks_msec() - start < int(m * 1000):
			await process_frame
		await shot("%s/chart_%02d.png" % [out, int(m * 100)])
	await wait(1.0)
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			child.close()
	await wait(1.0)
	game.title_screen.open_view("settings")
	start = Time.get_ticks_msec()
	for m in [0.15, 0.3]:
		while Time.get_ticks_msec() - start < int(m * 1000):
			await process_frame
		await shot("%s/settings_%02d.png" % [out, int(m * 100)])
	print("WIPE capture+open=%.1fms active=%s" % [took, game.wiping()])
	quit()
