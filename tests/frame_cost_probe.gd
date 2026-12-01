extends SceneTree
# Late-chapter frame cost (TODO 369). Args: <stage> [profile] [notop] [x2] [parts,comma,separated]
# profile: per-section field/sim timing. Otherwise: skip each part in alternating windows, see the frame shrink.
# notop: a real fight instead of the benchmark's 120 threats; x2: battle speed 2.
func _initialize() -> void:
	call_deferred("run")
var g
func top_up() -> void:
	# The benchmark's steady fight: 120 threats on the field, the core never falls.
	var sim = g.sim
	if "notop" in OS.get_cmdline_user_args():
		sim.health = 100.0
		return
	sim.mode = "wave"
	sim.health = 100
	sim.spawn_clock = 1000
	sim.spawn_left = 1
	while sim.enemies.size() < 120:
		sim.spawn_enemy(maxi(1, int(sim.stage_data().count_multiplier) / 16))
		var actor: Dictionary = sim.enemies.back()
		actor.age = float(actor.lifetime) * (.1 + float(int(actor.id) % 12) * .04)
func frame_ms(n: int) -> float:
	var last := Time.get_ticks_usec()
	var total := 0.0
	for i in n:
		await process_frame
		top_up()
		var now := Time.get_ticks_usec()
		total += (now - last) / 1000.0
		last = now
	return total / n
func calls(n: int) -> float:
	var c := 0.0
	for i in n:
		await process_frame
		c += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	return c / n
func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	root.add_child(game)
	g = game
	if "x2" in OS.get_cmdline_user_args(): game.game_speed = 2
	for i in 3: await process_frame
	game.start_challenge(int(OS.get_cmdline_user_args()[0]))
	var sim = game.sim
	sim.automation = true
	sim.money = 1e300
	for s in range(sim.stage + 1 if not "nobodies" in OS.get_cmdline_user_args() else 0):
		for k in range(sim.BODIES[s].size()):
			sim.bodies[s] |= 1 << k
	for i in 240:
		await process_frame
		top_up()
	var field = game.field
	if "profile" in OS.get_cmdline_user_args():
		var f0: Dictionary = field.profile.duplicate()
		field.ArtCanvas.draw_usec = 0
		field.ArtCanvas.draw_count = 0
		sim.sim_profile.clear()
		sim.profiling = true
		var ms: float = await frame_ms(300)
		var parts: Array = []
		for key in field.profile:
			var d: float = (float(field.profile[key]) - float(f0.get(key, 0.0))) / 300 / 1000.0
			if d > .03: parts.append("%s=%.2f" % [key, d])
		print("PROF frame=%.1f FIELD " % ms, " ".join(parts))
		var sp: Array = []
		for key in sim.sim_profile:
			var d2: float = float(sim.sim_profile[key]) / 300 / 1000.0
			if d2 > .1: sp.append("%s=%.2f" % [key, d2])
		print("PROF SIM ", " ".join(sp))
		print("PROF artcanvas redraw=%.2fms per frame (%d redraws/frame)" % [float(field.ArtCanvas.draw_usec) / 300 / 1000.0, field.ArtCanvas.draw_count / 300])
		quit()
		return
	for part in (OS.get_cmdline_user_args()[1].split(",") if OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] != "profile" else ["scene", "weapons", "bodies", "enemies", "bullets", "rounds", "kinetics", "shells", "strikes", "feedback", "numbers", "glow", "sim"]):
		# Alternate short windows so both sides see the same fight.
		var on_ms := 0.0
		var off_ms := 0.0
		var on_calls := 0.0
		var off_calls := 0.0
		for rep in 10:
			on_ms += await frame_ms(12)
			on_calls += await calls(1)
			set_part(game, part, true)
			off_ms += await frame_ms(12)
			off_calls += await calls(1)
			set_part(game, part, false)
			sim.health = 100.0
		print("SKIP %-9s frame=%.1f saves %.1fms  calls %d -> %d  enemies=%d" % [part, on_ms / 10, (on_ms - off_ms) / 10, int(on_calls / 10), int(off_calls / 10), sim.enemies.size()])
	quit()
func set_part(game, part: String, off: bool) -> void:
	var field = game.field
	if part == "glow": field.glow.visible = not off
	elif part == "sim": game.sim.paused = off
	else: field.skip = PackedStringArray([part] if off else [])
