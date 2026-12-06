extends SceneTree
# TODO 399 step 2, the ways in: the circuit's "Network >" button opens the network view (after the
# circuit folds away), the field's energy ring opens it, a colossus down in a replayed chapter
# still plays the draw-in, and the two panel buttons no longer overlap. Windowed (--position 5000,5000).
# Args: <out dir>
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("CIV_ENTRY ", "ok " if ok else "FAIL ", what)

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
	game.start_game(0)
	var city = game.sim
	var first: Dictionary = game.civ_hud.pick_goal()
	check(str(first.get("name", "")).contains("双联装"), "the first city goal points to Twin Mount")
	city.proto.held.append("twin_mount")
	city.levels.damage = 2
	var next: Dictionary = game.civ_hud.pick_goal()
	check(str(next.get("requirement", "")).contains("Lv.4") and str(next.get("name", "")).contains("高爆弹头"), "the next city goal explains the High-Explosive trunk requirement")
	game.start_challenge(7)
	var sim = game.sim
	await wait(1.5)
	check(game.civ_hud.has_ring(), "a replayed chapter 8 shows the energy ring (seven nodes)")
	check(not game.civ_hud.goal.is_empty() and str(game.civ_hud.goal.name) != "", "the next goal names one thing to save for (6.3)")
	game.open_shop()
	await wait(1.6)
	var tree = game.tech_tree
	var net: Button = tree.buttons.net
	var auto: Button = tree.buttons.auto
	check(net.visible, "the circuit shows the network button")
	check(not Rect2(net.global_position, net.size).intersects(Rect2(auto.global_position, auto.size)), "it does not overlap the auto-trunks button")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/civ_entry_panel.png")
	net.pressed.emit()
	await wait(1.4)
	check(is_instance_valid(game.civ_view), "pressing it folds the circuit and opens the network")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/civ_entry_view_early.png")
	game.close_civ_view()
	await wait(.6)
	check(not is_instance_valid(game.civ_view) and not sim.paused, "closing it gives the fight back")
	game.open_civ_view()
	await wait(.3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/civ_entry_view_opening.png")
	# The energy split (step 4): drag the point to the research corner, then the middle.
	await wait(1.0)
	var v = game.civ_view
	var t: Array = v.tri_corners()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = t[1]
	v._gui_input(press)
	check(absf(float(Civ.split(sim)[1]) - 1.0) < .001, "dragging to the research corner sends it all to research")
	var fire_all: float = Civ.fire_mult(sim)
	var motion := InputEventMouseMotion.new()
	motion.position = v.tri_centre()
	v._gui_input(motion)
	var sp: Array = Civ.split(sim)
	check(absf(float(sp[0]) - float(sp[2])) < .06 and float(sp[1]) > .25, "the middle splits it about evenly")
	check(Civ.research_rate(sim) > 0.0 and Civ.fire_mult(sim) > fire_all, "the split moves research and firepower")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = v.tri_centre()
	v._gui_input(up)
	press.position = Rect2(v.corner_rects[0]).get_center()
	v._gui_input(press)
	check(absf(float(Civ.split(sim)[0]) - 1.0) < .001 and is_instance_valid(game.civ_view), "clicking the firepower label gives it all, and the view stays open")
	game.close_civ_view()
	await wait(.4)
	Civ.chapter_cleared(sim)
	await wait(.2)
	check(game.civ_hud.join_t >= 0.0, "a colossus down in a replayed chapter plays the draw-in")
	check(Civ.node_level(sim, 7) == 0, "... but the replay keeps no node")
	print("CIV_ENTRY failures=%d" % failures)
	quit()
