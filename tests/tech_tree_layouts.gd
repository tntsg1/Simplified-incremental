extends SceneTree
# The Defense Circuit's three layouts: idle and hover captures plus frame time for each.
# The cursor is simulated (mouse_override), never moved. Usage: -- <out_dir>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func wait(seconds: float) -> Array[float]:
	var frames: Array[float] = []
	var last: int = Time.get_ticks_usec()
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame
		var now: int = Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	return frames

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "build/tech_layouts"
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = 6
	for i in range(7):
		sim.owned[i] = true
	sim.automation = true
	for key in ["damage", "reload", "crit", "area", "pierce", "targets", "turrets"]:
		sim.levels[key] = 24
	sim.money = 1e30
	sim.start_wave()
	game.close_modal()
	await wait(.6)
	game.open_shop()
	var tree = game.tech_tree
	for id in ["ignite", "fuel", "chill_wave", "deep_freeze", "calibration", "killing_edge", "conductor", "wide_fuse", "timed_fuse", "high_explosive", "armor_piercer", "quick_load", "turret_mesh", "thermal_shock", "magma_core"]:
		tree.try_buy(id)
	sim.money = 3e12
	for lay in tree.LAYOUTS:
		tree.switch_layout(lay)
		tree.mouse_override = Vector2(-1, -1)
		await wait(2.2)
		await shot("%s/%s_idle.png" % [out, lay])
		tree.view.get_texture().get_image().save_png("%s/%s_canvas.png" % [out, lay])
		var target: Vector2 = tree.project(tree.node_center("conductor"))
		tree.mouse_override = target
		var frames: Array[float] = await wait(1.6)
		await shot("%s/%s_hover.png" % [out, lay])
		# Survey: the cursor sweeps to the far corner, then the whole board, then full zoom.
		tree.mouse_override = tree.at(Vector2(1000, 800))
		await wait(1.2)
		await shot("%s/%s_corner.png" % [out, lay])
		tree.cam_goal = tree.CAM_MIN
		await wait(1.0)
		await shot("%s/%s_whole.png" % [out, lay])
		tree.cam_goal = tree.CAM_MAX
		tree.mouse_override = target
		var zf: Array[float] = await wait(1.4)
		await shot("%s/%s_zoom.png" % [out, lay])
		zf.sort()
		print("ZOOM %s p50=%.1fms p95=%.1fms view=%s" % [lay, zf[zf.size() / 2], zf[int(zf.size() * .95)], tree.view.size])
		tree.cam_goal = tree.CAM_DEFAULT
		tree.selected = "conductor"
		tree.close_up("conductor")
		var cf: Array[float] = await wait(1.6)
		await shot("%s/%s_closeup.png" % [out, lay])
		cf.sort()
		print("CLOSE %s p50=%.1fms p95=%.1fms view=%s" % [lay, cf[cf.size() / 2], cf[int(cf.size() * .95)], tree.view.size])
		tree.release_close()
		await wait(.8)
		frames.sort()
		print("LAYOUT %s hover=%s p50=%.1fms p95=%.1fms canvas=%s zoom=%.2f" % [lay, tree.hover, frames[frames.size() / 2], frames[int(frames.size() * .95)], tree.canvas, tree.zoom])
	quit()
