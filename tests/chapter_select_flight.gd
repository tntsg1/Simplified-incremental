extends SceneTree
# Opening chapter select: the title dives into its core while the journey of scales flies
# from the city out to the current chapter; closing gathers the title back. Saves stay off.
# Usage: -- <out_dir>
var game: Control
var out: String

func _initialize() -> void:
	call_deferred("run")

func at_times(prefix: String, times: Array) -> void:
	var start: int = Time.get_ticks_msec()
	for t in times:
		while Time.get_ticks_msec() - start < int(float(t) * 1000):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%03d.png" % [out, prefix, int(float(t) * 100)])

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.reached = 6
	game.saved = {"stage": 5, "wave": 4}
	game.show_title()
	await at_times("title", [1.2])
	game.open_chapter_select()
	await at_times("open", [0.15, 0.4, 0.7, 1.0, 1.4, 2.0])
	var cs: Control
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd"):
			cs = child
	print("FLIGHT target=", cs.target, " view=%.2f" % cs.view)
	cs.close()
	await at_times("back", [0.1, 0.3, 0.7])
	quit()
