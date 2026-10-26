extends SceneTree
# The eight-constellation chart: the camera at its default zoom over the core, out at the
# rim over a keystone and supernova, and the whole chart. Saves stay off. The cursor is
# simulated (mouse_override), never moved. Usage: -- <out_dir>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	var ui = game.protocol_ui
	ui.ensure_meta()
	var lit: Array = ["core"]
	for id in preload("res://scripts/protocol.gd").NODES:
		var spec: Dictionary = preload("res://scripts/protocol.gd").NODES[id]
		if int(spec.get("r", 9)) <= 4 and not str(id).begins_with("p_") or str(id).begins_with("t_") and not bool(spec.get("nova", false)):
			lit.append(id)
	ui.meta.apply({"afterglow": 380, "nodes": lit, "novas": {"t_nova": 3}, "doom_unlocked": 3, "victories": 4})
	game.show_title()
	for i in range(30):
		await process_frame
	game.open_star_chart()
	var c: Control
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			c = child
	c.mouse_override = c.at(c.MAP.get_center())
	for i in range(150):
		await process_frame
	await shot(out + "/default.png")
	c.mouse_override = c.at(c.MAP.get_center() + Vector2(430, 40))
	for i in range(100):
		await process_frame
	await shot(out + "/rim.png")
	c.cam_goal = c.CAM_MIN
	for i in range(90):
		await process_frame
	await shot(out + "/whole.png")
	for z in [c.CAM_MIN, c.CAM_DEFAULT, c.CAM_MAX]:
		c.cam_goal = z
		for i in range(60):
			await process_frame
		var ft: Array[float] = []
		var t0: int = Time.get_ticks_usec()
		for i in range(90):
			await process_frame
			var t1: int = Time.get_ticks_usec()
			ft.append((t1 - t0) / 1000.0)
			t0 = t1
		ft.sort()
		print("CHART_ZOOM %.1f p50=%.1fms p95=%.1fms" % [z, ft[45], ft[85]])


	var frames: Array[float] = []
	c.cam_goal = c.CAM_MAX
	var last: int = Time.get_ticks_usec()
	for i in range(120):
		await process_frame
		var now: int = Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	frames.sort()
	print("CHART_BIG lit=%d total=%d p50=%.1fms p95=%.1fms" % [ui.meta.nodes.size(), c.shown_ids.size(), frames[60], frames[114]])
	c.cam_goal = c.CAM_DEFAULT
	quit()
