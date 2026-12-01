extends SceneTree
# The tide breaking (TODO 382): shard bursts chained per frame, big clears (stopped time, flash,
# a heavy blow) and the last-of-the-wave clear, on a crowded late wave. Windowed (--position 5000,5000).
# Args: <out dir> [stage=7] [wave=9]
var failures: int = 0
var clears: Array = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("TIDE ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1]) if args.size() > 1 else 7
	var wave: int = int(args[2]) if args.size() > 2 else 9
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	var field = game.field
	sim.automation = true
	field.cleared.connect(func(final: bool): clears.append([final, Time.get_ticks_msec() * Engine.time_scale / 1000.0, sim.enemies.size(), field.hitstop_request > 0.0 and field.clear_flash > 0.1]))
	var dn := [0, 0]
	sim.destroyed.connect(func(_p, _i, _m, b, _k): if not b: dn[0] += 1)
	sim.members_removed.connect(func(_p, _i, _m, _k): dn[1] += 1)
	for i in 30: await process_frame
	sim.wave = wave
	sim.start_wave()
	Engine.time_scale = 3.0
	var most: int = 0
	var chained: int = 0
	var jump: float = 0.0
	var prev_at: Dictionary = {}
	var prev_pos: Dictionary = {}
	var own: float = 0.0
	var stopped: bool = false
	var flashed: bool = false
	var snapped: bool = false
	var frames: int = 0
	while sim.mode == "wave" and frames < 60 * 100:
		await process_frame
		frames += 1
		sim.health = 100.0
		var bursts: int = 0
		for fx in field.tbursts:
			bursts += 1
			if bool(fx.get("crumb", false)):
				chained += 1
		# Clumps must glide, not jump: the most any clump kept from the last frame moved.
		for cell in field.tide_at:
			if prev_at.has(cell):
				jump = maxf(jump, Vector2(field.tide_at[cell]).distance_to(Vector2(prev_at[cell])))
		prev_at = field.tide_at.duplicate()
		for e in sim.enemies:
			if not bool(e.dead) and prev_pos.has(int(e.id)) and field.tide_member(e):
				own = maxf(own, Vector2(e.pos).distance_to(Vector2(prev_pos[int(e.id)])))
		prev_pos.clear()
		for e in sim.enemies:
			prev_pos[int(e.id)] = e.pos
		most = maxi(most, bursts)
		stopped = stopped or game.hitstop > 0.0
		flashed = flashed or field.clear_flash > 0.05
		if not snapped and bursts >= 10 and sim.wave_elapsed > 8.0:
			snapped = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out + "/tide_burst.png")
	Engine.time_scale = 1.0
	print("TIDE destroyed=", dn[0], " member_hits=", dn[1], " elapsed=", sim.wave_elapsed, " frames=", frames, " mode=", sim.mode)
	print("TIDE most bursts at once=", most, " clears=", clears)
	var first_wave_clears: int = clears.size()
	check(most >= 6, "kills in the tide burst into shards (%d at once at most)" % most)
	check(chained > 0, "hits on the tide crumble white")
	check(jump <= own * 1.5 + 2.0, "clumps glide, never jump (%.1f px a frame at most; the threats themselves move up to %.1f)" % [jump, own])
	check(clears.any(func(c): return not bool(c[0])), "a big clear fires")
	check(clears.all(func(c): return bool(c[3])), "every big clear stops time and flashes")
	check(clears.any(func(c): return bool(c[0])), "the last of the crowded wave fires its own clear")
	var reach_rec: float = field.reach_now
	check(reach_rec < INF and reach_rec > 0.0, "the tide line marks how close the wave came (%.0f px)" % reach_rec)
	sim.skip_break()
	var t2: int = 0
	while t2 < 60 * 12:
		await process_frame
		t2 += 1
		sim.health = 100.0
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/tide_line.png")
	check(is_equal_approx(field.reach_prev, reach_rec), "the next wave keeps the last one's line to beat")
	var gaps_ok: bool = true
	clears = clears.slice(0, first_wave_clears)
	var last_t: float = -99.0
	for c in clears:
		if not bool(c[0]):
			gaps_ok = gaps_ok and float(c[1]) - last_t >= 7.0
			last_t = float(c[1])
	check(gaps_ok, "big clears stay apart")
	print("TIDE checks=%d failures=%d" % [9, failures])
	quit()
