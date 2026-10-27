extends SceneTree
# A scale jump (boss down -> next chapter), frame by frame: where do slow frames land, and
# does the field's scale move without leaps? Saves stay off; the cursor is never moved.
# Usage: -- <stage>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage: int = int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	var starts: Array = game.chapter_starts()
	var sim = game.sim
	game.close_modal()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	sim.challenge = -1
	sim.restore(starts[stage])
	game.menu = ""
	game.ui.show()
	game.field.reset_growth()
	sim.paused = false
	sim.automation = true
	sim.start_boss()
	for i in range(120):
		sim.health = 100.0
		await process_frame
	var boss: Dictionary = sim.boss_actor()
	boss.hp = 1.0
	var rows: Array = []
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	var seen_transition: bool = false
	var moves: Array = []
	var shots: Dictionary = {}
	var out: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	for i in range(60 * 10):
		sim.health = 100.0
		await process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		last = now
		if sim.mode == "transition":
			seen_transition = true
		rows.append([(now - t0) / 1e6, ms, sim.mode, float(sim.mode_time)])
		if sim.mode == "transition":
			moves.append([float(sim.mode_time), game.field.transition_out])
			for mark in [0.05, 1.5, 3.0, 4.2, 5.4, 6.9]:
				if not shots.has(mark) and float(sim.mode_time) >= mark and out != "":
					shots[mark] = true
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("%s_%.1f.png" % [out, mark])
		if seen_transition and sim.mode == "wave" and float(sim.mode_time) > 1.5:
			break
	# Continuity: the old scale starts where it stands and never leaps between frames.
	if not moves.is_empty():
		var first: Transform2D = moves[0][1]
		print("HITCH first frame: origin=%s scale=%.3f (identity is origin (0,0), scale 1)" % [str(first.origin), first.get_scale().x])
		var leap: float = 0.0
		for i in range(1, moves.size()):
			leap = maxf(leap, Transform2D(moves[i][1]).origin.distance_to(Transform2D(moves[i - 1][1]).origin))
		print("HITCH largest origin step between frames: %.1f px" % leap)
	var slow: Array = rows.filter(func(r): return float(r[1]) > 30.0)
	print("HITCH frames=%d slow(>30ms)=%d" % [rows.size(), slow.size()])
	for r in slow.slice(0, 20):
		print("HITCH  t=%.2fs  %.1f ms  mode=%s mode_time=%.2f" % r)
	var ms_sorted: Array = rows.map(func(r): return float(r[1]))
	ms_sorted.sort()
	print("HITCH p50=%.1f p90=%.1f max=%.1f" % [ms_sorted[ms_sorted.size() / 2], ms_sorted[int(ms_sorted.size() * .9)], ms_sorted[ms_sorted.size() - 1]])
	quit()
