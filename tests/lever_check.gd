extends SceneTree
# The core overload's lever: drag and code both fire it, it is heavy, it stands somewhere safe and
# random with its curve to the core, it retracts unused; plus the core knock and the last blow.
# Input reaches main.gd directly; the real cursor and keyboard stay untouched.
# Saves stay off. Usage: -- [out_prefix for screenshots]
const LateGame = preload("res://scripts/late_game.gd")
const Art = preload("res://scripts/lever_art.gd")
var game: Control
var lever: Node2D
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", what)

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func setup(stage: int, boss: bool = false) -> RefCounted:
	var sim = game.sim
	sim.clear_battle()
	sim.stage = stage
	sim.wave = 4
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= stage
	sim.levels.damage = 40
	if boss:
		sim.start_boss()
	else:
		sim.mode = "wave"
		sim.spawn_left = 100000
	game.close_modal()
	game.field.reset_growth()
	sim.special_clock = 999.0
	if not "rig_on_lever" in sim.proto.held:
		sim.proto.held.append("rig_on_lever")
		sim.proto.cache.clear()
	sim.overload_charge = 0.0
	sim.overload_cd = 0.0
	sim.overload_t = 0.0
	sim.lever_wait = 0.0
	lever.pull = 0.0
	lever.seating = false
	lever.grabbed = false
	return sim

func hold(sim: RefCounted, frames: int) -> void:
	for i in range(frames):
		sim.health = 100.0
		sim.special_clock = 999.0
		sim.skill_clock = 99.0
		await process_frame

func screen(point: Vector2) -> Vector2:
	return game.field.to_global(point)

func press(point: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = screen(point)
	game._unhandled_input(e)

func move(point: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = screen(point)
	game._input(e)

func release() -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = Vector2.ZERO
	game._input(e)
	game._unhandled_input(e)

func tap(keycode: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.pressed = true
	if lever.code_open():
		game._input(e)
	else:
		game._unhandled_input(e)

func arrow(direction: int) -> Key:
	return [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT][direction]

func charged(sim: RefCounted) -> void:
	sim.overload_charge = 1.0
	await hold(sim, 70)

func work(sim: RefCounted) -> void:
	# The hand follows the arc, whichever way this lever faces.
	press(lever.knob_at())
	var frames: int = 0
	while float(sim.overload_t) <= 0.0 and frames < 420:
		move(lever.from_rig(Art.at(minf(1.0, lever.pull + .2))))
		await hold(sim, 1)
		frames += 1
	release()

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.auto_ops = 0  # TODO 379 made machines/levers go off by themselves by default; this checks the unaided hand
	game.ui.show()
	lever = game.lever
	AudioServer.set_bus_mute(0, true)
	check(not game.sim.execute_on, "scripted runs never wait for the last blow by themselves")

	var sim = setup(0)
	check(not LateGame.overload_open(sim), "chapter 1 has no overload")
	sim = setup(1)
	check(LateGame.overload_open(sim), "chapter 2 opens the overload")
	await hold(sim, 150)
	check(float(sim.overload_charge) < 1.0 and not lever.rig.visible, "nothing stands on the field while it charges")
	check(not lever.is_inside_tree() or lever.z_index == 0, "it stays under the tube glass")

	# Random but safe: the whole lever stays on screen, clear of the core, and it moves about.
	var lo: Vector2 = (Vector2(50.0, 110.0) - game.field_origin) / game.field_zoom
	var hi: Vector2 = (Vector2(game.size.x - 50.0, game.size.y - 95.0) - game.field_origin) / game.field_zoom
	var safe: bool = true
	var flips: int = 0
	var left: int = 0
	lever.pick_spot()  # the very first placement has no earlier one to keep away from
	var was: Vector2 = lever.spot
	for i in range(120):
		lever.pick_spot()
		for t in [0.0, .25, .5, .75, 1.0]:
			var p: Vector2 = lever.from_rig(Art.at(t))
			if p.x < lo.x or p.x > hi.x or p.y < lo.y or p.y > hi.y or p.distance_to(sim.defense_position()) < 200.0:
				safe = false
				print("UNSAFE ", p, " at ", lever.spot, " box ", lo, " ", hi)
		if lever.spot.distance_to(was) < 120.0:
			safe = false
			print("TOO CLOSE ", lever.spot, " ", was)
		was = lever.spot
		left += 1 if lever.spot.x < sim.defense_position().x else 0
		flips += 1 if lever.flip > 0.0 else 0
	check(safe, "the lever always stands clear and somewhere new")
	check(left > 20 and left < 100, "it comes up on both sides of the screen (%d of 120 left)" % left)
	check(flips > 20 and flips < 100, "its handle starts from either end (%d of 120)" % flips)

	# By hand, from either end.
	for side in [1.0, -1.0]:
		sim = setup(1)
		await hold(sim, 10)
		await charged(sim)
		check(lever.up and lever.reveal > .9, "charged, the lever comes up")
		lever.flip = side
		await hold(sim, 2)
		if out != "":
			await shot(out + "_b_lever_%d.png" % int(side))
		await work(sim)
		check(float(sim.overload_t) > 0.0, "hauled home from side %d, the overload fires" % int(side))
		await hold(sim, 3)
		if out != "" and side > 0.0:
			await shot(out + "_d_lock.png")
		sim.overload_t = LateGame.OVERLOAD_TIME * .5
		await hold(sim, 2)
		check(absf(lever.pull - float(sim.overload_t) / LateGame.OVERLOAD_TIME) < .05, "the handle falls back with the charge (%.2f)" % lever.pull)
		await hold(sim, 24)
		if out != "" and side > 0.0:
			await shot(out + "_d_running.png")
		sim.overload_t = 0.0
		await hold(sim, 4)
		check(lever.implode < 1.0, "when it ends the power closes back into the core")
		if out != "" and side > 0.0:
			await hold(sim, 22)
			await shot(out + "_d_end.png")

	# Left alone it retracts; nobody is punished.
	sim = setup(1)
	await hold(sim, 10)
	await charged(sim)
	game.audio.enabled = true
	game.audio.last_variant.erase("lever_slip")
	sim.lever_wait = LateGame.LEVER_WINDOW - .05
	await hold(sim, 30)
	check(float(sim.overload_charge) >= 1.0 and float(sim.overload_t) <= 0.0 and float(sim.overload_cd) > 9.0 and not LateGame.overload_ready(sim), "left alone it retracts, keeps its charge and waits 10 s (%.1f)" % float(sim.overload_cd))
	LateGame.update(sim, 9.0)
	check(not LateGame.overload_ready(sim), "still away at 9 s")
	LateGame.update(sim, 1.5)
	check(LateGame.overload_ready(sim), "and back after 10 s")
	check(game.audio.last_variant.has("lever_slip"), "it makes a sound going away unused")

	# Spent, it goes away with a sound too.
	sim = setup(1)
	await hold(sim, 10)
	await charged(sim)
	game.audio.last_variant.erase("lever_slip")
	await work(sim)
	await hold(sim, 4)
	game.audio.last_variant.erase("lever_slip")
	sim.overload_t = 0.05
	await hold(sim, 12)
	check(not lever.up and game.audio.last_variant.has("lever_slip"), "it makes a sound going away spent")

	# A hand on it stops the clock, and it is heavy.
	sim = setup(1)
	await hold(sim, 10)
	await charged(sim)
	press(lever.knob_at())
	check(lever.grabbed, "the grip takes the hand")
	sim.lever_wait = LateGame.LEVER_WINDOW - .05
	move(lever.from_rig(Art.at(1.0)))
	await hold(sim, 6)
	check(lever.pull < .4, "the machine lags well behind the cursor (%.2f)" % lever.pull)
	await hold(sim, 14)
	if out != "":
		await shot(out + "_c_haul.png")
	check(float(sim.overload_charge) >= 1.0 and float(sim.overload_cd) <= 0.0, "the window never closes under a hand")
	release()
	await hold(sim, 90)
	check(lever.pull < .05 and float(sim.overload_t) <= 0.0, "let go early, it slides back")

	# E and the five-key code ratchet the machine on.
	sim = setup(6)
	await hold(sim, 10)
	await charged(sim)
	tap(KEY_E)
	check(lever.code_open() and lever.code.size() == 5, "E opens a five-key code")
	check(float(sim.overload_t) <= 0.0, "E alone fires nothing")
	game.press_overload()
	tap(KEY_E)
	check(float(sim.overload_t) <= 0.0 and lever.code_open(), "E again never skips the code")
	var right: Array[int] = lever.code.duplicate()
	tap(arrow(right[0]))
	tap(arrow(right[1]))
	check(lever.code_at == 2, "right keys advance")
	await hold(sim, 20)
	check(lever.pull > .3, "each right key ratchets the machine on")
	if out != "":
		await shot(out + "_e_code.png")
	tap(arrow((right[2] + 1) % 4))
	check(lever.code_at == 0 and lever.code_open(), "a wrong key starts the code over")
	tap(KEY_ESCAPE)
	check(not lever.code_open() and game.menu == "", "Esc cancels the code, not the game")
	tap(KEY_E)
	right = lever.code.duplicate()
	for k in right:
		tap(arrow(k))
	var frames: int = 0
	while float(sim.overload_t) <= 0.0 and frames < 120:
		await hold(sim, 1)
		frames += 1
	check(float(sim.overload_t) > 0.0, "the whole code fires the overload")
	check(lever.key_of(KEY_W) == 0 and lever.key_of(KEY_D) == 3, "WASD enters the code too")

	# Developer mode brings the lever out on demand, even mid-cooldown.
	sim = setup(1)
	await hold(sim, 10)
	sim.overload_cd = 20.0
	game.dev_pop_lever()
	await hold(sim, 70)
	check(lever.up and LateGame.overload_ready(sim), "the developer button pops the lever")
	sim = setup(0)
	game.dev_pop_lever()
	check(float(sim.overload_charge) == 0.0, "the developer button leaves chapter 1 alone")

	# The core knock.
	sim = setup(1)
	await hold(sim, 180)
	var near: Dictionary = {}
	for e in sim.enemies:
		if not bool(e.dead) and not bool(e.boss):
			near = e
			break
	check(not near.is_empty(), "a threat is on the field to knock")
	move(sim.defense_position())
	await hold(sim, 3)
	if out != "":
		await shot(out + "_g_hover.png")
	if not near.is_empty() and not bool(near.dead):
		near.pos = sim.defense_position() + Vector2(60.0, 0.0)
		near.age = 5.0
		near.erase("pushed")
	press(sim.defense_position())
	var pushed: bool = near.is_empty() or float(near.age) < 5.0
	await hold(sim, 7)
	if out != "":
		await shot(out + "_g_knock.png")
	check(float(sim.knock_cd) > 0.0, "clicking the core knocks")
	check(pushed, "the knock pushes a close threat back")
	var cd: float = float(sim.knock_cd)
	press(sim.defense_position())
	check(float(sim.knock_cd) <= cd, "the knock waits for its cooldown")
	release()

	# The last blow: a click, then the timeout.
	sim = setup(1, true)
	sim.execute_on = true
	await hold(sim, 260)
	var boss: Dictionary = sim.boss_actor()
	sim.apply_damage(boss, float(boss.hp) * 2.0, 1, 0)
	check(not bool(boss.dead) and float(sim.execute_t) > 0.0, "the colossus holds at its last sliver")
	await hold(sim, 10)
	if out != "":
		await shot(out + "_f_blow.png")
	check(sim.mode == "boss", "the fight waits")
	press(Vector2(100.0, 100.0))
	await hold(sim, 10)
	check(bool(boss.dead) or sim.mode != "boss", "a click lands it")
	sim = setup(1, true)
	sim.execute_on = true
	await hold(sim, 120)
	boss = sim.boss_actor()
	sim.apply_damage(boss, float(boss.hp) * 2.0, 1, 0)
	sim.execute_t = .05
	await hold(sim, 30)
	check(bool(boss.dead) or sim.mode != "boss", "unclicked it lands by itself")
	sim.execute_on = false

	# Into the core: every job by hand, by E, and with nobody at the controls.
	var forge: Node2D = game.forge
	var seen_jobs: Dictionary = {}
	var orders: Dictionary = {}
	for stage in range(9):
		forge.build(stage)
		var names: Array = []
		for o in forge.ops:
			seen_jobs[str(o.type)] = true
			names.append(str(o.type))
		orders[",".join(names)] = true
		var fits: bool = true
		for o in forge.ops:
			fits = fits and absf(Vector2(o.at).x) < 1000.0 and absf(Vector2(o.at).y) < 560.0
		check(fits, "chapter %d's controls stand in view (%d jobs)" % [stage + 1, forge.ops.size()])
	check(seen_jobs.size() == 7, "seven different jobs for the hand (%d)" % seen_jobs.size())
	check(orders.size() == 9, "every scale has its own order of work")
	forge.build(0)
	var first: int = forge.ops.size()
	forge.build(8)
	check(forge.ops.size() > first + 2, "the work grows (%d to %d jobs)" % [first, forge.ops.size()])
	# Stage 8 has every kind of job: do each one by hand.
	sim = setup(8, true)
	sim.gate_on = true
	await hold(sim, 60)
	sim.finish_boss()
	check(sim.mode == "gate" and sim.gate_wait, "the jump waits for the core")
	check(str(sim.snapshot().mode) == "transition", "saved here, a reload goes straight to the jump")
	var hauling: int = 0
	while forge.phase != "work" and hauling < 300:
		await hold(sim, 1)
		hauling += 1
		if hauling == 90 and out != "":
			await shot(out + "_i_dive.png")
	check(forge.phase == "work" and forge.view >= 1.0, "the camera has gone all the way into the engine")
	await hold(sim, 30)
	var shots_taken: Dictionary = {}
	while forge.phase == "work" and hauling < 3000:
		var job: String = forge.kind()
		var index: int = forge.step
		if job == "button":
			var count: int = int(forge.op().buttons)
			forge.press(forge.to_global(forge.button_at(forge.op(), 0)))
			await hold(sim, 6)
			forge.release()
			await hold(sim, 12)
			check(float(forge.op().push[0]) == 0.0, "let go early and a button springs back up")
			forge.press(forge.to_global(forge.button_at(forge.op(), 0)))
			await hold(sim, 22)
			check(bool(forge.op().wanted[0]) and forge.step == index, "one button alone frees nothing")
			if out != "":
				await shot(out + "_j_button.png")
			for j in range(1, count):
				forge.press(forge.to_global(forge.button_at(forge.op(), j)))
				await hold(sim, 22)
			await hold(sim, 24)
		else:
			forge.press(forge.hover_point())
			check(forge.held, "%s takes the hand" % job)
			var a: float = -PI * .5
			var job_frames: int = 0
			while forge.step == index and job_frames < 500:
				var o: Dictionary = forge.op()
				var k: float = minf(1.0, float(o.k) + .25)
				match job:
					"lever": forge.drag(forge.to_global(forge.lever_quad.position + (Art.at(k) * forge.lever_quad.scale).rotated(forge.lever_quad.rotation)))
					"wheel":
						a += .1
						forge.drag(forge.to_global(Vector2(o.at) + Vector2.from_angle(a) * 70.0))
					"throttle": forge.drag(forge.to_global(forge.gate_quad.position + Vector2(0.0, -forge.STROKE).rotated(forge.gate_quad.rotation)))
					"cord":
						# Pull hard, let the rope wind back, pull again: nothing guides the hand.
						if job_frames % 70 == 0:
							forge.release()
						elif job_frames % 70 == 40:
							forge.press(forge.hover_point())
						if job_frames % 70 >= 40:
							forge.drag(forge.to_global(forge.rope_exit(o) + Vector2(0.4, 0.9).normalized() * 500.0))
					"knife": forge.drag(forge.to_global(forge.knife_hinge(o) + forge.knife_way(o, 1.0) * forge.KNIFE_GRIP))
					"plug": forge.drag(forge.to_global(Vector2(o.at) + Vector2(o.along) * forge.PLUG_SPAN * .5))
				await hold(sim, 1)
				job_frames += 1
				if job_frames == 20 and out != "" and not shots_taken.has(job):
					shots_taken[job] = true
					await shot(out + "_j_%s.png" % job)
			forge.release()
		check(forge.step == index + 1 or forge.phase != "work", "%s done by hand opens the next job" % job)
		await hold(sim, 4)
	check(forge.phase == "spin", "the last job starts the engine")
	await hold(sim, 70)
	if out != "":
		await shot(out + "_i_spin.png")
	check(game.audio.engine_player != null and game.audio.engine_player.playing, "the engine can be heard running")
	check(float(game.audio.engine_player.pitch_scale) > .8, "it revs up with the machine")
	hauling = 0
	while forge.phase != "out" and hauling < 300:
		await hold(sim, 1)
		hauling += 1
	await hold(sim, 60)
	if out != "":
		await shot(out + "_i_out.png")
	hauling = 0
	while forge.phase != "morph" and hauling < 400:
		await hold(sim, 1)
		hauling += 1
	check(forge.phase == "morph" and not forge.visible, "the camera comes back out")
	await hold(sim, 75)
	if out != "":
		await shot(out + "_i_morph.png")
	await hold(sim, 50)
	if out != "":
		await shot(out + "_i_morph2.png")
	hauling = 0
	while sim.gate_wait and hauling < 300:
		await hold(sim, 1)
		hauling += 1
	check(not sim.gate_wait and forge.phase == "", "the core grows and the jump begins")
	sim.mode_time = sim.transition_length + 1.0
	await hold(sim, 30)
	sim = setup(2, true)
	await hold(sim, 60)
	sim.finish_boss()
	await hold(sim, 240)
	for key_press in range(forge.ops.size()):
		tap(KEY_E)
		hauling = 0
		var was_step: int = forge.step
		while forge.step == was_step and hauling < 200:
			await hold(sim, 1)
			hauling += 1
	check(forge.phase == "spin", "E runs each job")
	hauling = 0
	while sim.gate_wait and hauling < 700:
		await hold(sim, 1)
		hauling += 1
	check(not sim.gate_wait, "and the jump follows")
	sim.mode_time = sim.transition_length + 1.0
	await hold(sim, 30)
	sim = setup(3, true)
	await hold(sim, 60)
	sim.finish_boss()
	hauling = 0
	while sim.gate_wait and hauling < 1800:
		await hold(sim, 1)
		hauling += 1
	check(not sim.gate_wait, "left alone it all runs by itself (%.1f s)" % (hauling / 60.0))
	check(hauling < 18 * 60, "without dragging on")  # 17.3 s measured: blast .9 + dive 2.6 + jobs ~7 + spin 1.8 + out 1.8 + morph 3.2
	sim.mode_time = sim.transition_length + 1.0
	await hold(sim, 30)
	sim.gate_on = false

	# The rope: it goes where the hand goes, a weak pull dies, hard pulls catch.
	sim = setup(4)
	await hold(sim, 10)
	game.dev_open_lab()
	forge.lab_index = 0
	forge.load_lab()
	await hold(sim, 4)
	var job_op: Dictionary = forge.op()
	check(forge.kind() == "cord", "the rope is first on the bench")
	var away: Vector2 = forge.rope_exit(job_op) + Vector2(-260.0, 300.0)
	forge.press(forge.hover_point())
	forge.drag(forge.to_global(away))
	await hold(sim, 6)
	check(Vector2(job_op.hand).distance_to(away) < 12.0, "the grip stays in the hand, anywhere it goes")
	await hold(sim, 34)
	if out != "":
		await shot(out + "_l_rope.png")
	forge.release()
	await hold(sim, 150)
	check(Vector2(job_op.hand).distance_to(forge.rope_rest(job_op)) < 30.0, "let go and the rope winds back")
	check(float(job_op.vel) < forge.CATCH, "one pull does not start it")
	check(forge.crank_rate > 2.0, "the crank turns with the flywheel")
	var pulls: int = 0
	var fastest: float = float(job_op.vel)
	while forge.phase == "work" and forge.lab_done == 0 and pulls < 12:
		fastest = maxf(fastest, float(job_op.vel))
		pulls += 1
		forge.press(forge.hover_point())
		for frame in range(10):
			forge.drag(forge.to_global(forge.rope_rest(job_op) + Vector2(0.0, 44.0 * (frame + 1))))
			await hold(sim, 1)
		check(float(job_op.vel) >= fastest or forge.lab_done > 0, "pull after pull it goes faster")
		forge.release()
		await hold(sim, 30)
	print("ROPE pulls to catch: %d" % pulls)
	check(forge.lab_done > 0 and pulls >= 3 and pulls <= 7, "a few hard pulls start it")
	forge.lab_index = 0
	forge.load_lab()
	await hold(sim, 4)
	# Clutch, gears, bite.
	forge.lab_index = 1
	forge.load_lab()
	await hold(sim, 4)
	var box: Dictionary = forge.op()
	check(forge.kind() == "gearbox", "the gearbox is next")
	forge.press(forge.to_global(forge.knob_at(box)))
	forge.drag(forge.to_global(forge.gate_at(box) + Vector2(box.gear)))
	await hold(sim, 50)
	check(int(box.shift) == 0 and absf(float(box.knob.y)) < 10.0, "no clutch: the gears throw the stick out")
	forge.release()
	forge.press(forge.to_global(forge.clutch_at(box)))
	forge.drag(forge.to_global(Vector2(box.at) + Vector2(0.0, 200.0)))
	await hold(sim, 40)
	check(int(box.shift) == 1, "clutch down and held")
	forge.release()
	forge.press(forge.to_global(forge.knob_at(box)))
	var wrong := Vector2(box.gear) * Vector2(1.0, -1.0)
	forge.drag(forge.to_global(forge.gate_at(box) + wrong))
	await hold(sim, 24)
	check(int(box.shift) == 1 and absf(float(box.knob.y)) < 10.0, "the wrong gear throws the stick out too")
	forge.press(forge.to_global(forge.knob_at(box)))
	forge.drag(forge.to_global(forge.gate_at(box) + Vector2(box.gear)))
	await hold(sim, 24)
	check(int(box.shift) == 2, "in gear")
	if out != "":
		await shot(out + "_l_gear.png")
	forge.release()
	forge.press(forge.to_global(forge.clutch_at(box)))
	forge.drag(forge.to_global(Vector2(box.at) + Vector2(0.0, -300.0)))
	await hold(sim, 20)
	check(float(box.clutch) > .3 and float(box.clutch) < .75, "the bite holds the pedal back, however hard the hand hauls")
	forge.release()
	await hold(sim, 3)
	check(float(box.clutch) >= .9 and not bool(box.done), "let go in the bite and it stalls")
	forge.press(forge.to_global(forge.clutch_at(box)))
	forge.drag(forge.to_global(Vector2(box.at) + Vector2(0.0, -300.0)))
	var done_at: int = forge.lab_done
	for frame in range(120):
		await hold(sim, 1)
		if forge.lab_done > done_at:
			break
	check(forge.lab_done > done_at, "held all the way up, even hauled hard, it drives")
	forge.release()
	var leave := InputEventKey.new()
	leave.keycode = KEY_ESCAPE
	leave.pressed = true
	game._input(leave)
	await hold(sim, 6)

	# The developer's test bench: every job loads, runs by E, and resets; leaving restores the fight.
	sim = setup(3)
	await hold(sim, 10)
	game.dev_open_lab()
	check(forge.lab and forge.phase == "work", "the test bench opens")
	if out != "":
		await hold(sim, 30)
		await shot(out + "_k_lab.png")
	for i in range(forge.LAB.size()):
		forge.lab_index = i
		forge.load_lab()
		var name_job: String = str(forge.LAB[i][0])
		var done_before: int = forge.lab_done
		await hold(sim, 8)
		if out != "" and i >= 9:
			await shot(out + "_k_%s.png" % name_job)
		forge.hand_it_over()
		var waiting: int = 0
		while forge.lab_done == done_before and waiting < 400:
			await hold(sim, 1)
			waiting += 1
		check(forge.lab_done > done_before, "%s runs on the bench" % name_job)
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	game._input(e)
	check(not forge.lab and not sim.paused and game.menu == "" and game.field.visible, "leaving the bench restores the fight")
	await hold(sim, 10)

	# The Defense Circuit has its own music; closing it hands back the fight's.
	sim = setup(1)
	await hold(sim, 10)
	var fight: String = game.audio.music_cue(sim)
	game.open_shop()
	await hold(sim, 20)
	check(game.audio.music_cue(sim) == "music/upgrade", "the upgrade screen plays its own music")
	check(game.audio.get_stream("music/upgrade") != null, "that music is in the game")
	game.close_modal()
	await hold(sim, 10)
	check(game.audio.music_cue(sim) == fight, "closing it hands back the fight's music")
	print("LEVER_RESULT checks=", checks, " failures=", failures)
	quit(1 if failures > 0 else 0)
