extends SceneTree
# Long late-game run with the real frame loop: where do slow frames go? Logs, per frame,
# frame time, sim steps, sim ms, field draw ms and the rest; summarises the slow ones.
# Saves stay off. Usage: -- <stage> <seconds>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage: int = int(args[0]) if args.size() > 0 else 8
	var seconds: float = float(args[1]) if args.size() > 1 else 40.0
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.meta.apply({})
	game.start_game(0)
	game.audio.set_enabled(false)
	var sim = game.sim
	sim.stage = stage
	sim.wave = int(args[2]) if args.size() > 2 and args[2].is_valid_int() else 6
	sim.automation = true
	for i in range(stage + 1):
		sim.owned[i] = true
		sim.bodies[i] = (1 << sim.BODIES[i].size()) - 1
	sim.levels.damage = 10 + stage * 22
	sim.levels.reload = 10 + stage * 13
	sim.levels.crit = 5 + stage * 3
	sim.levels.area = stage * 5
	sim.levels.pierce = maxi(0, stage - 2) * 4
	sim.levels.targets = maxi(0, stage - 3) * 3
	sim.levels.turrets = mini(48, 6 + stage * 5)
	sim.money = 1e30
	if OS.get_environment("SG_CHIPS") == "all":
		# Every Defense Circuit chip lit: burns, chills, freezes, shocks and their reactions all on the field.
		var Data = preload("res://scripts/tech_tree_data.gd")
		for row in Data.ROWS:
			for pair in row.chips:
				Data.buy(sim, str(pair[0]))
		for bridge in Data.BRIDGES:
			Data.buy(sim, str(bridge.id))
	sim.start_wave()
	game.close_modal()
	for i in range(120):
		await process_frame
	sim.profiling = true
	preload("res://scripts/art_canvas.gd").draw_usec = 0
	preload("res://scripts/art_canvas.gd").draw_count = 0
	var hide_nodes: PackedStringArray = OS.get_environment("SG_HIDE_NODES").split(",", false)
	if OS.get_environment("SG_LIST_NODES") == "1":
		var names: Array = []
		for child in game.field.get_children():
			names.append("%s:%s" % [child.name, child.get_class()])
		print("FPS nodes: ", names)
	if OS.get_environment("SG_HIDE_FIELD") == "1":
		game.field.visible = false
	var hit_handlers: Array = []
	for sig_name in ["hit", "destroyed", "status_fx", "members_removed", "pierced"]:
		var handler: Callable=func(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null): sim.sim_profile["~sig_" + sig_name] = int(sim.sim_profile.get("~sig_" + sig_name, 0)) + 1000
		hit_handlers.append([sig_name,handler])
		sim.connect(sig_name,handler)
	sim.sim_profile.clear()
	var vp: RID = root.get_viewport_rid()
	var keys_total: Dictionary = {}
	var render_cpu: float = 0.0
	var render_gpu: float = 0.0
	var idle_total: float = 0.0
	var rows: Array = []
	var last: int = Time.get_ticks_usec()
	var prev: Dictionary = game.field.profile.duplicate()
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	var sim_time: float = 0.0
	var real_time: float = 0.0
	while Time.get_ticks_msec() < until:
		sim.health = 100.0
		for prop in hide_nodes:
			var node = game.field.get(prop)
			if node is CanvasItem:
				node.visible = false
		var e0: float = sim.elapsed
		await process_frame
		var now: int = Time.get_ticks_usec()
		var prof: Dictionary = game.field.profile
		var d := func(k): return (float(prof.get(k, 0)) - float(prev.get(k, 0))) / 1000.0
		var frame: float = (now - last) / 1000.0
		rows.append([frame, game.sim_steps_this_frame, d.call("sim"), d.call("field_total"), d.call("main_process"), sim.enemies.size(), game.field.perf_level])
		sim_time += sim.elapsed - e0
		real_time += frame / 1000.0
		for k in prof:
			keys_total[k] = float(keys_total.get(k, 0.0)) + float(prof[k]) - float(prev.get(k, 0))
		idle_total += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		prev = prof.duplicate()
		last = now
		if sim.mode not in ["wave", "intermission", "boss"]:
			sim.mode = "wave"
			sim.start_wave()
	if args.size() > 3:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[3])
	var frames: Array = []
	for r in rows:
		frames.append(r[0])
	frames.sort()
	var slow: Array = rows.filter(func(r): return r[0] > 25.0)
	var avg := func(list: Array, i: int) -> float:
		var t := 0.0
		for r in list: t += float(r[i])
		return t / maxf(1.0, list.size())
	print("FPS stage=%d frames=%d p50=%.1f p90=%.1f p99=%.1f max=%.1f  game_speed=%.2f" % [stage, frames.size(), frames[frames.size() / 2], frames[int(frames.size() * .9)], frames[int(frames.size() * .99)], frames.back(), sim_time / maxf(.001, real_time)])
	print("FPS all  : steps=%.2f sim=%.1f field=%.1f main=%.1f enemies=%.0f perf=%.2f" % [avg.call(rows, 1), avg.call(rows, 2), avg.call(rows, 3), avg.call(rows, 4), avg.call(rows, 5), avg.call(rows, 6)])
	print("FPS slow : n=%d steps=%.2f sim=%.1f field=%.1f main=%.1f enemies=%.0f perf=%.2f" % [slow.size(), avg.call(slow, 1), avg.call(slow, 2), avg.call(slow, 3), avg.call(slow, 4), avg.call(slow, 5), avg.call(slow, 6)])
	var parts: Array[String] = []
	for k in keys_total:
		var v: float = float(keys_total[k]) / 1000.0 / rows.size()
		if v > .3:
			parts.append("%s=%.1f" % [k, v])
	print("FPS keys : ", " ".join(parts))
	var sim_parts: Array[String] = []
	for k in sim.sim_profile:
		var v2: float = float(sim.sim_profile[k]) / 1000.0 / rows.size()
		if v2 > .1:
			sim_parts.append("%s=%.2f" % [k, v2])
	print("FPS sim  : ", " ".join(sim_parts))
	print("FPS pop  : shots=%d particles=%d feedback=%d strikes_queued=%d" % [sim.shots.size(), game.field.build_fx.particles.size(), game.field.feedback.size(), sim.pending_strikes.size()])
	var AC = preload("res://scripts/art_canvas.gd")
	print("FPS art  : ms/frame=%.2f redraws/frame=%.1f" % [AC.draw_usec / 1000.0 / rows.size(), float(AC.draw_count) / rows.size()])
	print("FPS draw_calls=%.0f" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for pair in hit_handlers: sim.disconnect(pair[0],pair[1])
	hit_handlers.clear()
	game.queue_free()
	await process_frame
	await process_frame
	quit()
