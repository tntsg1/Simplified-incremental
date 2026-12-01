extends SceneTree
# The machines on the battlefield: each comes up, is worked by hand as a player would, and does what
# it should; two at most stand at once; missed, it keeps its charge and comes back after 10 s.
# Saves stay off. Usage: -- [out_prefix for screenshots]
const Machines = preload("res://scripts/machines.gd")
var game: Control
var rigs: Node2D
var out: String = ""
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", what)

func shot(name_part: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + name_part + ".png")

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
	var Data = preload("res://scripts/tech_tree_data.gd")
	for id in sim.proto.held.duplicate():
		if str(id).begins_with("rig_"):
			sim.proto.held.erase(id)
	for key in Data.RIG_STAGE:
		if stage >= int(Data.RIG_STAGE[key]):
			sim.proto.held.append("rig_on_" + str(key))
	sim.proto.cache.clear()
	sim.neutrino_clock = 9999.0
	sim.neutrino_up = false
	sim.overload_charge = 0.0
	sim.overload_cd = 30.0
	sim.machine_cd = {}
	sim.machine_used = {}
	sim.machine_charge = {"cord": 0.0, "hammer": 0.0, "knife": 0.0, "cover": 0.0}
	for type in Machines.TYPES:
		sim.machine_cd[type] = 999.0
	await frames(sim, 2)
	return sim

func frames(sim: RefCounted, count: int) -> void:
	for i in range(count):
		sim.health = 100.0
		sim.special_clock = 999.0
		sim.skill_clock = 99.0
		await process_frame

func bring(sim: RefCounted, type: String) -> Dictionary:
	sim.machine_cd[type] = 0.0
	sim.machine_charge[type] = 1.0
	await frames(sim, 26)
	return rigs.entry_of(type)

func global_of(rig: Node2D, point: Vector2) -> Vector2:
	return rig.to_global(point)

func grab(rig: Node2D, point: Vector2) -> void:
	rigs.press(global_of(rig, point))

func haul(rig: Node2D, point: Vector2) -> void:
	rigs.drag(global_of(rig, point))

func open_launcher(kind: String) -> Dictionary:
	var sim: RefCounted = await setup(8)
	await frames(sim, 170)
	sim.ult_override = kind
	sim.ult_charge = 1.0
	game.ask_ultimate(Vector2.INF)
	var u: Dictionary = rigs.up[rigs.up.size() - 1]
	await frames(sim, 26)
	check(float(u.size) >= rigs.ARM_BIG * .99, kind + " has flown out to its full size")
	check(Rect2(Vector2.ZERO, game.size).encloses(Rect2(Vector2(u.spot) - rigs.ARM_PANEL * .5, rigs.ARM_PANEL)), kind + " stands on the screen")
	check(u.rig.pa.size() >= (0 if kind == "lightspeed" else 3), kind + " has its parts drawn (%d)" % u.rig.pa.size())
	return u

func goes(u: Dictionary, kind: String, what: String) -> void:
	var sim: RefCounted = game.sim
	var waited: int = 0
	while str(u.phase) == "work" and waited < 120:
		await frames(sim, 1)
		waited += 1
	rigs.release()
	check(str(sim.ult.get("kind", "")) == kind, what)
	await frames(sim, 8)
	await shot("_" + kind + "_gone")
	await frames(sim, 60)
	sim.ult = {}
	sim.ult_override = ""

func music_bridge() -> void:
	# Out of the core the music goes down to nothing and the jump's rises from there, with no step.
	var sim: RefCounted = await setup(2)
	var audio: Node = game.audio
	await frames(sim, 90)
	sim.mode = "gate"
	audio.music_bed_to(.35, .5)
	await frames(sim, 40)
	check(absf(float(audio.music_bed) - .35) < .02, "inside the core the fight's music is down")
	audio.music_bed_to(0.0, .3)
	await frames(sim, 30)
	check(float(audio.music_bed) <= .01, "and out to silence as the core changes")
	var was: int = audio.active_music
	sim.mode = "transition"
	sim.mode_time = 0.0
	await frames(sim, 30)
	check(str(audio.current_music_key) == "music/scale_jump", "the jump's music has started")
	var rising: float = audio.music_gains[audio.active_music]
	check(rising > .1 and rising < .6, "and rises slowly (%.2f)" % rising)
	check(float(audio.music_gains[was]) <= .01, "with no jump of the old music on the way")
	check(float(audio.music_bed) == 1.0, "the bed lets go")
	sim.mode = "wave"
	await frames(sim, 30)
	var coming: float = audio.music_gains[audio.active_music]
	check(str(audio.current_music_key) != "music/scale_jump" and coming > .1 and coming < .5, "the new chapter comes up through the tail (%.2f)" % coming)
	# The guns at the double are heard at the double.
	var tempo: float = float(audio.fire_tempo)
	sim.overload_t = 3.0
	await frames(sim, 30)
	check(float(audio.fire_tempo) >= tempo * 2.0, "the overload doubles the guns' tempo (%.1f)" % audio.fire_tempo)
	check((audio.rapid_player == null or not audio.rapid_player.playing) and audio.hot_pitch() > 1.05, "and the guns run hot: higher, with no rattle under them")
	sim.overload_t = 0.0
	await frames(sim, 60)
	check(float(audio.rapid_level) < .2, "and it dies away with it")

func launchers() -> void:
	await music_bridge()
	# Every ultimate its own way off, each worked by hand as a player would.
	var u: Dictionary = await open_launcher("nuke")
	var sim: RefCounted = game.sim
	var rig: Node2D = u.rig
	var o: Dictionary = rig.ops[0]
	check(str(u.type) == "launch", "the nuke comes up with its key")
	await shot("_nuke0")
	grab(rig, Vector2(o.at))
	check(not rig.held, "the shutter keeps the button from the hand")
	grab(rig, rig.key_grip(o))
	check(rig.held, "the key takes the hand")
	haul(rig, rig.key_at(o) + Vector2.from_angle(-PI * .5 + .4) * 90.0)
	await frames(sim, 12)
	rigs.release()
	await frames(sim, 30)
	check(float(o.lid) <= 0.0, "let go half way, the key springs back")
	grab(rig, rig.key_grip(o))
	for i in range(1, 11):
		haul(rig, rig.key_at(o) + Vector2.from_angle(-PI * .5 + i * .16) * 90.0)
		await frames(sim, 2)
		if i == 5:
			await shot("_nuke1")
	await frames(sim, 24)
	rigs.release()
	check(float(o.lid) >= 1.0 and sim.ult.is_empty(), "the key turned, nothing has gone yet")
	await frames(sim, 6)
	await shot("_nuke2")
	grab(rig, Vector2(o.at))
	await frames(sim, 2)
	rigs.release()
	await goes(u, "nuke", "the button then fires the nuke")

	u = await open_launcher("foil")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "seal", "the foil comes up sealed")
	await shot("_foil0")
	grab(rig, rig.handle_at())
	check(rig.held, "the tab takes the hand")
	haul(rig, Vector2(o.at))
	await frames(sim, 20)
	rigs.release()
	var torn: float = float(o.k)
	await shot("_foil1")
	await frames(sim, 20)
	check(torn > .2 and float(o.k) == torn and sim.ult.is_empty(), "let go, what is torn stays torn (%.2f)" % torn)
	grab(rig, rig.handle_at())
	haul(rig, Vector2(o.at) + Vector2(o.out) * 300.0)
	await goes(u, "foil", "torn right through, the foil goes")

	u = await open_launcher("lightspeed")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "slow", "the speed of light comes up on its lever")
	await shot("_slow0")
	grab(rig, rig.handle_at())
	check(rig.held, "the handle takes the hand")
	check(rig.handle_at().x < -100.0, "the lever starts on the left")
	haul(rig, rig.gate_quad.position)
	await frames(sim, 26)
	await shot("_slow1")
	rigs.release()
	await frames(sim, 40)
	check(float(o.k) <= 0.01 and sim.ult.is_empty(), "let go early, it climbs back")
	grab(rig, rig.handle_at())
	haul(rig, Vector2(o.at) + Vector2(300.0, 0.0))
	await goes(u, "lightspeed", "thrown all the way to the right, light slows")

	u = await open_launcher("photoid")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "plug", "the photoid comes up on its cable")
	await shot("_photoid0")
	grab(rig, rig.handle_at())
	check(rig.held, "the plug takes the hand")
	haul(rig, Vector2(o.at))
	await frames(sim, 6)
	await shot("_photoid1")
	haul(rig, Vector2(o.at) + Vector2(o.along) * rig.PLUG_SPAN * .5)
	await goes(u, "photoid", "plugged in, it goes")

	u = await open_launcher("droplet")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "sling", "the droplet comes up on its catapult")
	await shot("_droplet0")
	var cradle: Vector2 = rig.handle_at()
	grab(rig, cradle)
	check(rig.held, "the cradle takes the hand")
	haul(rig, cradle + Vector2(o.out) * 60.0)
	await frames(sim, 20)
	rigs.release()
	await frames(sim, 30)
	check(float(o.k) <= 0.0 and sim.ult.is_empty(), "let go short, it comes back and nothing goes")
	cradle = rig.handle_at()
	grab(rig, cradle)
	haul(rig, cradle + Vector2(o.out) * 300.0)
	await frames(sim, 50)
	await shot("_droplet1")
	check(float(o.k) >= rig.SLING_READY and sim.ult.is_empty(), "drawn back, it waits for the hand")
	rigs.release()
	await frames(sim, 5)
	await shot("_droplet2")
	check(rig.position.x - rig.SLING_REACH * rig.scale.x < 0.0, "it flies clean off the screen")
	await goes(u, "droplet", "let go, the droplet flies")

	u = await open_launcher("fourier")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "bleed", "fourier comes up on its three chambers")
	await shot("_fourier0")
	grab(rig, Vector2(o.at) + Vector2(0.0, 300.0))
	check(not rig.held, "off the plugs it takes no hold")
	var plug_tip: Vector2 = rig.bleed_tip(o, 0)
	grab(rig, plug_tip)
	check(rig.held and rig.pushing == 0, "a plug takes the hand")
	haul(rig, plug_tip + Vector2(o.along) * 110.0)
	await frames(sim, 22)
	rigs.release()
	var drawn_to: float = float(o.push[0])
	await frames(sim, 20)
	check(drawn_to > .2 and drawn_to < 1.0 and float(o.push[0]) == drawn_to, "let go half way, the pawl keeps what was won (%.2f)" % drawn_to)
	await shot("_fourier1")
	var pops: int = int(game.audio.played.get("bleed_pop", 0))
	for j in range(3):
		var tip_now: Vector2 = rig.bleed_tip(o, j)
		grab(rig, tip_now)
		check(rig.pushing == j, "plug %d takes the hand" % j)
		if j == 2:
			# Held still, the hand's weight brings it too.
			var wait: int = 0
			while not bool(o.wanted[j]) and wait < 120:
				await frames(sim, 1)
				wait += 1
			check(bool(o.wanted[j]), "held without moving, it still comes (%d frames)" % wait)
		else:
			haul(rig, tip_now + Vector2(o.along) * 300.0)
			var wait: int = 0
			while not bool(o.wanted[j]) and wait < 120:
				await frames(sim, 1)
				wait += 1
			check(bool(o.wanted[j]) and not rig.held, "drawn to the top, it blows out and leaves the hand")
		rigs.release()
		if j == 1:
			await frames(sim, 8)
			await shot("_fourier2")
			check(rig.jet_amount > .5, "the steam is heard (%.2f)" % rig.jet_amount)
	check(int(game.audio.played.get("bleed_pop", 0)) - pops == 3, "each plug goes with its blast")
	await goes(u, "fourier", "all three out, it goes")

	u = await open_launcher("prime")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "button3", "the prime strike comes up on three buttons")
	await shot("_prime0")
	for j in range(3):
		grab(rig, rig.button_at(o, j))
		await frames(sim, 22)
		rigs.release()
		if j == 1:
			await shot("_prime1")
	await goes(u, "prime", "all three home, it goes")

	u = await open_launcher("mandelbrot")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "pump", "the fractal comes up on its pump")
	await shot("_mandelbrot0")
	grab(rig, rig.handle_at())
	haul(rig, Vector2(o.at) - Vector2(o.along) * 40.0)
	await frames(sim, 30)
	await shot("_mandelbrot1")
	await frames(sim, 12)
	check(float(o.k) > .4 and sim.ult.is_empty(), "one stroke is not enough")
	check(float(o.deep) > .35 and float(o.deep) <= .6, "and the tank has come up half way (%.2f)" % float(o.deep))
	haul(rig, Vector2(o.at) + Vector2(o.along) * 200.0)
	await frames(sim, 34)
	haul(rig, Vector2(o.at) - Vector2(o.along) * 40.0)
	await goes(u, "mandelbrot", "two strokes, it goes")

	u = await open_launcher("pi")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "slide", "pi comes up on its one-way slider")
	await shot("_pi0")
	grab(rig, Vector2(o.at))
	check(rig.held, "held anywhere on it")
	var bottom: Vector2 = Vector2(o.at) + Vector2(0.0, rig.SLIDE_RUN)
	var top: Vector2 = Vector2(o.at) - Vector2(0.0, rig.SLIDE_RUN)
	haul(rig, top)
	await frames(sim, 12)
	var at_rest: float = float(o.vel)
	check(at_rest <= .01, "up gives it nothing")
	haul(rig, bottom)
	await frames(sim, 16)
	var first: float = float(o.vel)
	check(first > 1.5, "down drives it (%.1f)" % first)
	await shot("_pi1")
	var lagged: float = float(o.stroke)
	check(lagged < .75, "going down it lags the hand (%.2f)" % lagged)
	haul(rig, top)
	await frames(sim, 8)
	check(float(o.stroke) <= .02, "going up nothing holds it")
	var coasted: float = float(o.vel)
	haul(rig, bottom)
	await frames(sim, 16)
	check(float(o.vel) - coasted > first, "and the next stroke gives it more than the first (%.1f)" % (float(o.vel) - coasted))
	for i in range(12):
		if str(u.phase) != "work":
			break
		haul(rig, top)
		await frames(sim, 8)
		haul(rig, bottom)
		await frames(sim, 18)
	await goes(u, "pi", "run up, it goes")

	u = await open_launcher("strings")
	sim = game.sim
	rig = u.rig
	o = rig.ops[0]
	check(str(u.type) == "coord", "the strings come up on the chart")
	await shot("_strings0")
	var under: Dictionary = await bring(sim, "hammer")
	under.rig.global_position = rig.global_position
	under.left = 99.0
	var slider: Vector2 = rig.coord_head(o, 0)
	grab(rig, slider)
	check(rig.held and not under.rig.held, "a machine under the panel does not take the launcher's hand")
	under.rig.release()
	rigs.drop(under)
	sim.machine_up.erase("hammer")
	check(rig.grip == "x", "the slider under the chart is X")
	var mark: Vector2 = Vector2(o.home)
	var wrong: float = -mark.x
	haul(rig, slider + Vector2.RIGHT * (wrong + .3) * rig.COORD_CELL)
	check(float(o.knob.x) == wrong, "it sets a whole number")
	rigs.release()
	await frames(sim, 12)
	var early: float = Vector2(o.hand_v).length()
	check(early > .2 and early < 4.5, "it takes a beat to get going (%.1f)" % early)
	await frames(sim, 4)
	await shot("_strings1")
	var last: float = 0.0
	var steps: int = 0
	while Vector2(o.hand_v).length() > 0.0 or Vector2(o.hand) == Vector2.ZERO:
		last = maxf(last, Vector2(o.hand_v).length())
		await frames(sim, 1)
		steps += 1
		if steps > 300:
			break
	check(Vector2(o.hand) == Vector2(wrong, 0.0) and last > 5.0, "at speed right up to the number, then stopped dead (%.1f, %d frames)" % [last, steps])
	await frames(sim, 3)
	await shot("_strings2")
	check(sim.ult.is_empty() and not bool(o.cut), "off the mark nothing goes")
	for axis in [0, 1]:
		var head: Vector2 = rig.coord_head(o, axis)
		grab(rig, head)
		check(rig.held and rig.grip == ("x" if axis == 0 else "y"), "each slider takes the hand in turn")
		haul(rig, Vector2(o.at) + rig.COORD_AT + mark * rig.COORD_CELL)
		rigs.release()
	steps = 0
	while not bool(o.cut) and steps < 300:
		await frames(sim, 1)
		steps += 1
	check(bool(o.cut) and Vector2(o.hand) == mark, "set on the mark, it drives there and locks by itself (%d frames)" % steps)
	await goes(u, "strings", "locked on, it goes")

func run() -> void:
	out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.auto_ops = 0  # TODO 379 made machines go off by themselves by default; this checks the hand-worked and missed paths
	game.ui.show()
	AudioServer.set_bus_mute(0, true)
	game.audio.enabled = true  # the director switches itself off when headless; the checks below read its state (bus 0 stays muted)
	rigs = game.rigs
	await process_frame
	if OS.get_cmdline_user_args().has("launch"):  # only the ultimates' launchers
		await launchers()
		print("RIG_RESULT checks=%d failures=%d" % [checks, failures])
		quit(1 if failures > 0 else 0)
		return

	# Not open yet before its chapter; two at a time, and the third waits.
	var sim: RefCounted = await setup(1)
	sim.machine_charge.cord = 1.0
	sim.machine_cd.cord = 0.0
	await frames(sim, 3)
	check(sim.machine_up.is_empty(), "before its chapter it does not come up")
	sim = await setup(8)
	sim.proto.held.erase("rig_on_cord")
	sim.proto.cache.clear()
	sim.machine_charge.cord = 1.0
	sim.machine_cd.cord = 0.0
	await frames(sim, 3)
	check(sim.machine_up.is_empty() and game.dock.tile_of("rig_cord").is_empty(), "without its chip it does not appear")
	sim.money = 1e300
	check(preload("res://scripts/tech_tree_data.gd").buy(sim, "rig_on_cord"), "the chip can be bought")
	await frames(sim, 3)
	check("cord" in sim.machine_up and not game.dock.tile_of("rig_cord").is_empty(), "bought, it comes out")
	sim.machine_charge.cord = 0.0
	sim.machine_cd.cord = 999.0
	Machines.reset(sim)
	await frames(sim, 2)
	sim = await setup(1)
	sim.proto.held.erase("rig_on_lever")
	sim.proto.cache.clear()
	sim.overload_cd = 0.0
	sim.overload_charge = .99
	await frames(sim, 30)
	check(float(sim.overload_charge) < 1.0 and not game.overload_button.visible, "the lever waits for its chip too")
	sim = await setup(8)
	for type in ["cord", "hammer", "knife"]:
		sim.machine_cd[type] = 0.0
		sim.machine_charge[type] = 1.0
	await frames(sim, 30)
	check(sim.machine_up.size() == 2 and rigs.up.size() == 2, "two at most (%d)" % sim.machine_up.size())
	await frames(sim, 170)
	await shot("_two")
	for type in Machines.TYPES:
		sim.machine_charge[type] = 0.0
	Machines.reset(sim)
	await frames(sim, 2)
	check(rigs.up.is_empty(), "a reset clears the field")

	# The flywheel: a few good pulls, then it holds by the core.
	sim = await setup(8)
	var u: Dictionary = await bring(sim, "cord")
	var rig: Node2D = u.rig
	await shot("_cord0")
	var hard_o: Dictionary = rig.ops[0]
	grab(rig, rig.handle_at())
	var flick: Vector2 = Vector2(hard_o.hand)
	for i in range(20):
		flick += Vector2(hard_o.along) * 15.0 / rig.global_scale.x
		haul(rig, flick)
		await frames(sim, 1)
	check(str(u.phase) == "work" and float(hard_o.k) < .6, "a casual pull is not enough (%.2f)" % float(hard_o.k))
	rigs.release()
	await frames(sim, 30)
	hard_o.vel = 0.0
	grab(rig, rig.handle_at())
	var per_frame: float = 1400.0 / 20.0 / rig.global_scale.x
	var hauls: int = 0
	while str(u.phase) == "work" and hauls < 6:
		hauls += 1
		var swipe: Vector2 = Vector2(hard_o.hand)
		for i in range(20):
			swipe += Vector2(hard_o.along) * per_frame
			haul(rig, swipe)
			await frames(sim, 1)
			if str(u.phase) != "work":
				break
		rigs.release()
		await frames(sim, 40)
		if str(u.phase) == "work":
			grab(rig, rig.handle_at())
	print("HARD HAULS: %d" % hauls)
	check(str(u.phase) == "hold" and hauls >= 2 and hauls <= 3, "two or three hard hauls start it (%d)" % hauls)
	rigs.release()
	sim.fly_t = .05
	await frames(sim, 34)
	check(rigs.entry_of("cord").is_empty(), "then spent, it goes")
	u = await bring(sim, "cord")
	rig = u.rig
	var far_o: Dictionary = rig.ops[0]
	grab(rig, rig.handle_at())
	var far_point: Vector2 = rig.rope_exit(far_o) + Vector2(far_o.along) * 500.0
	haul(rig, far_point)
	await frames(sim, 12)
	check(Vector2(far_o.hand).distance_to(far_point) < 30.0, "the rope has no end: the grip goes where the hand goes")
	check(rig.rig_area.has_point(Vector2(far_o.hand)), "and it stays on the quad")
	await shot("_cord_far")
	rigs.release()
	await frames(sim, 40)
	check(Vector2(far_o.hand).distance_to(rig.rope_rest(far_o)) < 80.0, "let go, it winds back in")
	var pulls: int = 0
	while str(u.phase) == "work" and pulls < 10:
		pulls += 1
		var o: Dictionary = rig.ops[0]
		grab(rig, rig.handle_at())
		var from: Vector2 = o.hand
		for i in range(14):
			haul(rig, from + Vector2(o.along) * 100.0 * (i + 1))
			await frames(sim, 1)
		rigs.release()
		await frames(sim, 12)
	print("CORD pulls: %d" % pulls)
	check(str(u.phase) == "hold" and float(sim.fly_t) > 0.0, "the flywheel catches and holds")
	check(absf(sim.LateGame.fire_rate(sim) - 1.5) < .01, "fire rate +50%")
	check(not "cord" in sim.machine_up, "held by the core it takes no place on the field")
	await frames(sim, 40)
	await shot("_cord1")
	var turning: float = float(rig.ops[0].turn)
	await frames(sim, 6)
	check(float(rig.ops[0].turn) > turning, "it keeps turning")
	sim.fly_t = .05
	await frames(sim, 34)
	check(rigs.entry_of("cord").is_empty(), "spent, it goes")

	# The hammer: three full blows, and only the last one does anything.
	sim = await setup(8)
	u = await bring(sim, "hammer")
	rig = u.rig
	await shot("_hammer0")
	var blows: int = 0
	while str(u.phase) == "work" and blows < 6:
		blows += 1
		check(float(sim.quake_t) <= 0.0, "no shock before the last blow")
		var o: Dictionary = rig.ops[0]
		grab(rig, rig.hammer_at(o))
		haul(rig, rig.hammer_pivot(o) + rig.hammer_way(o, rig.HAMMER_TOP) * rig.HAMMER_ARM)
		await frames(sim, 54)
		rigs.release()
		await frames(sim, 34)
	print("HAMMER blows: %d, quake %.2f" % [blows, sim.quake_t])
	check(blows == 3, "three full blows drive it home (%d)" % blows)
	check(float(sim.quake_t) > 1.0, "the last blow pins the field")
	await frames(sim, 24)
	await shot("_hammer_pin")
	await frames(sim, 130)
	check(rigs.pinned.is_empty(), "the pin lets go")

	# The guillotine: its line takes what is on it.
	sim = await setup(8)
	await frames(sim, 90)
	u = await bring(sim, "knife")
	rig = u.rig
	await shot("_knife0")
	var before: int = sim.kills
	var shut: Vector2 = rig.knife_hinge(rig.ops[0]) + rig.knife_way(rig.ops[0], 1.0) * rig.KNIFE_GRIP
	grab(rig, rig.handle_at())
	haul(rig, shut)
	var pressing: int = 0
	while not bool(u.struck) and pressing < 220:
		await frames(sim, 1)
		pressing += 1
	print("KNIFE frames: %d, kills %d, held %s k %.2f deep %.2f cut %s want %.2f" % [pressing, sim.kills - before, rig.held, float(rig.ops[0].k), float(rig.ops[0].deep), rig.ops[0].cut, rig.want])
	check(bool(u.struck), "the blade comes home and strikes")
	var left_on_line: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and Machines.on_line(e, rig.position, Vector2.DOWN.rotated(rig.rotation), Machines.SLASH_HALF * .5):
			left_on_line += 1
	check(left_on_line == 0, "nothing is left on the crack (%d)" % left_on_line)
	await frames(sim, 8)
	await shot("_knife1")
	rigs.release()
	await frames(sim, 90)
	check(rigs.entry_of("knife").is_empty(), "then it goes")

	# The red button: Q brings it up, and only working it fires the ultimate.
	sim = await setup(8)
	await frames(sim, 170)
	sim.ult_charge = 1.0
	game.ask_ultimate(Vector2.INF)
	check(rigs.armed() and sim.ult.is_empty(), "Q brings up the button and fires nothing")
	await frames(sim, 26)
	await shot("_arm")
	game.ask_ultimate(Vector2.INF)
	await frames(sim, 3)
	check(not rigs.armed() and float(sim.ult_charge) >= 1.0, "Q again puts it away, the charge untouched")
	await frames(sim, 30)
	game.ask_ultimate(Vector2.INF)
	await frames(sim, 3)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	game._unhandled_input(right)
	check(not rigs.armed(), "right click puts it away")
	await frames(sim, 30)
	game.ask_ultimate(Vector2.INF)
	await frames(sim, 3)
	rigs.up[rigs.up.size() - 1].left = .05
	await frames(sim, 6)
	check(not rigs.armed() and float(sim.ult_charge) >= 1.0 and sim.ult.is_empty(), "left alone it goes, the charge untouched")
	await frames(sim, 30)
	game.ask_ultimate(Vector2.INF)
	u = rigs.up[rigs.up.size() - 1]
	rig = u.rig
	await frames(sim, 26)
	var o2: Dictionary = rig.ops[0]
	var keycap: Rect2 = game.dock.tile_of("ult").rect
	check(Vector2(u.spot).x > game.size.x * .5 and Vector2(u.spot).y < game.size.y * .5, "the launcher's panel stands in the top right corner")
	await shot("_arm_tile")
	check(rigs.arm_out() > .99 and rigs.arm_rect(keycap).size == rigs.ARM_PANEL, "the keycap has become the panel")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = rig.to_global(Vector2(o2.at))
	game._input(click)
	check(rig.held, "a click on the panel takes the wheel")
	rigs.release()
	game.fire_ultimate_from_hud()
	await frames(sim, 7)
	await shot("_arm_back")
	check(rigs.arm_out() > 0.0 and rigs.arm_out() < 1.0, "a click on its empty place sends it home")
	await frames(sim, 23)
	check(rigs.up.is_empty() and rigs.arm_out() == 0.0, "and the keycap is back on the dock")
	await launchers()

	# The crack takes 5% of a colossus, however strong the defense.
	sim = await setup(8, true)
	await frames(sim, 30)
	var crack_boss: Dictionary = sim.boss_actor()
	crack_boss.hp = sim.boss_max_hp()
	Machines.slash(sim, Vector2(crack_boss.pos), Vector2.DOWN)
	var taken: float = 1.0 - float(crack_boss.hp) / sim.boss_max_hp()
	check(absf(taken - .05) < .002, "a colossus loses 5%% (%.3f)" % taken)

	# Pinned, a colossus's countdown waits, in a chapter with no weak points too.
	sim = await setup(4, true)
	await frames(sim, 20)
	Machines.quake(sim, 1.0)
	var penalty: float = float(sim.boss_penalty)
	await frames(sim, 30)
	check(float(sim.boss_penalty) < penalty and float(sim.boss_stun) > 0.0, "the countdown waits while it is pinned")
	await frames(sim, 40)
	check(float(sim.boss_stun) <= 0.0, "and the pin wears off")

	# Developer mode lifts the chapter, never the chip: what has not been bought stays away.
	sim = await setup(1)
	for id in sim.proto.held.duplicate():
		if str(id).begins_with("rig_"):
			sim.proto.held.erase(id)
	sim.proto.cache.clear()
	game.toggle_dev_mode(false)
	for type in Machines.TYPES:
		sim.machine_cd[type] = 0.0
		sim.machine_charge[type] = 1.0
	sim.neutrino_clock = 0.0
	await frames(sim, 30)
	check(sim.machine_up.is_empty() and rigs.up.is_empty(), "developer mode brings out nothing unbought")
	check(not bool(sim.neutrino_up) and float(sim.overload_charge) <= 0.0, "nor the core's event, nor the lever")
	for type in Machines.TYPES:
		check(game.dock.tile_of("rig_" + type).is_empty(), "and the dock has no " + type)
	sim.proto.held.append("rig_on_knife")
	sim.proto.cache.clear()
	await frames(sim, 30)
	check("knife" in sim.machine_up and not game.dock.tile_of("rig_knife").is_empty(), "bought, it comes up ahead of its chapter")
	game.dev_pop_lever()
	check(sim.LateGame.overload_ready(sim), "the developer's button still brings out the unbought lever")
	sim.overload_charge = 0.0
	await frames(sim, 3)
	game.toggle_dev_mode(false)
	await frames(sim, 3)
	check(game.dock.tile_of("rig_knife").is_empty() or "knife" in sim.machine_up, "out of developer mode the chapter counts again")

	# The developer button brings each one up in turn, in any chapter.
	sim = await setup(1)
	game.dev_rig_next = 0
	for type in Machines.TYPES:
		game.dev_pop_rig()
		check(type in sim.machine_up, "the button brings up " + type)
	await frames(sim, 3)
	check(rigs.up.size() == Machines.TYPES.size(), "and they stand on the field")
	for type in Machines.TYPES:
		Machines.missed(sim, type)
	await frames(sim, 2)

	# The dock shows each machine, and what it is doing.
	sim = await setup(8)
	await frames(sim, 3)
	var dock: Control = game.dock
	for type in Machines.TYPES:
		check(not dock.tile_of("rig_" + type).is_empty(), "the dock has a keycap for " + type)
	sim.machine_cd.cord = 12.0
	await frames(sim, 2)
	check(float(dock.state(dock.tile_of("rig_cord")).cool) > 10.0, "it shows the cooldown")
	sim.machine_cd.hammer = 0.0
	sim.machine_charge.hammer = .4
	await frames(sim, 2)
	check(absf(float(dock.state(dock.tile_of("rig_hammer")).k) - .4) < .05, "it shows the charge")
	sim.machine_charge.hammer = 0.0
	sim.machine_cd.hammer = 999.0
	sim.machine_cd.knife = 0.0
	sim.machine_charge.knife = 1.0
	await frames(sim, 3)
	check(bool(dock.state(dock.tile_of("rig_knife")).ready), "it lights when the machine is up")
	sim.fly_t = 6.0
	await frames(sim, 2)
	var spinning: Dictionary = dock.state(dock.tile_of("rig_cord"))
	check(bool(spinning.active) and absf(float(spinning.k) - .6) < .05, "it shows the time left on an effect")
	await frames(sim, 30)
	dock.mouse_override = Rect2(dock.tile_of("rig_knife").rect).get_center()
	await frames(sim, 24)
	await shot("_dock")
	dock.mouse_override = Vector2(-1, -1)
	Machines.missed(sim, "knife")
	sim.machine_cd.knife = 999.0
	sim.fly_t = 0.0
	await frames(sim, 2)

	# The machines' row of the Defense Circuit.
	var Data = preload("res://scripts/tech_tree_data.gd")
	sim = await setup(1)
	sim.money = 1e300
	check(not Data.blockers(sim, "rig_cd_lever").has("chapter"), "the lever's chips are open with the lever")
	check(not Data.buy(sim, "rig_up_knife"), "a machine's chips wait for its chapter")
	sim = await setup(8)
	sim.money = 1e300
	for id in ["rig_cd_cord", "rig_up_cord", "rig_up_lever", "rig_cd_lever", "rig_up_hammer", "rig_up_knife"]:
		check(Data.buy(sim, id), "bought " + id)
	check(absf(Machines.every(sim, "cord") - 30.0) < .01, "the flywheel comes round in 30 s")
	sim.fly_t = 2.0
	check(absf(Machines.fire_rate(sim) - 1.75) < .01, "fire rate +75%")
	sim.fly_t = 0.0
	check(absf(sim.LateGame.overload_time(sim) - 7.0) < .01, "the overload lasts 7 s")
	check(absf(Machines.stun_for(sim, 1.0) - 3.5) < .01, "the hammer pins up to 3.5 s")
	check(Data.blockers(sim, "rig_cd_knife").is_empty(), "with the machine bought its other chips open")
	sim.proto.held.erase("rig_on_knife")
	sim.proto.cache.clear()
	check(not Data.blockers(sim, "rig_cd_knife").is_empty(), "without it they wait")
	sim.proto.held.append("rig_on_knife")
	sim.proto.cache.clear()
	for layout in ["wafer", "board", "hive"]:
		preload("res://scripts/tech_tree.gd").last_layout = layout
		game.open_shop()
		await frames(sim, 210)
		await shot("_tree_" + layout)
		game.close_modal()
		await frames(sim, 3)
	for id in sim.proto.held.duplicate():
		if str(id).begins_with("rig_"):
			sim.proto.held.erase(id)
	sim.proto.cache.clear()

	# The lever: pulled home, it runs the machine up, and falls back louder.
	sim = await setup(8)
	sim.overload_cd = 0.0
	sim.overload_charge = 1.0
	await frames(sim, 30)
	game.lever_locked()
	await frames(sim, 60)
	check(game.lever.humming, "the engine runs through the overload")
	var audio: Node = game.audio
	var effects_was: float = audio.effects_level
	audio.effects_level = 1.0
	await frames(sim, 2)
	var gears_full: float = audio.gear_player.volume_db
	var engine_full: float = audio.engine_player.volume_db
	audio.effects_level = .1
	await frames(sim, 2)
	check(absf(gears_full - audio.gear_player.volume_db - 20.0) < 3.0, "the gears follow the effects slider")
	check(absf(engine_full - audio.engine_player.volume_db - 20.0) < 3.0, "the engine follows it too")
	audio.effects_level = effects_was
	sim.overload_t = .15
	await frames(sim, 30)
	check(not game.lever.humming and float(sim.overload_t) <= 0.0, "and stops when it is spent")

	# The core catches a neutrino at a moment of its own: the code comes up, and got right it bursts.
	sim = await setup(8)
	await frames(sim, 170)
	var lever: Node2D = game.lever
	sim.neutrino_clock = .01
	await frames(sim, 3)
	check(bool(sim.neutrino_up) and lever.code_open() and lever.neutrino, "the core catches one and the code comes up")
	check(float(sim.neutrino_clock) >= Machines.NEUTRINO_MIN - .1, "the next is a good while off")
	var cannon: Node2D = rigs.cannon
	await frames(sim, 20)
	check(game.field.core_open >= 1.0 and cannon.phase == "open", "the core opens into its ring gun")
	await shot("_neutrino")
	var wrong: int = (int(lever.code[0]) + 1) % 4
	lever.key(wrong)
	check(lever.code_at == 0 and lever.code_open(), "a wrong key starts it over")
	for i in range(3):
		lever.key(int(lever.code[i]))
	await frames(sim, 12)
	check(cannon.seated_count() == 3, "each right key seats a segment (%d)" % cannon.seated_count())
	await shot("_seated")
	lever.key((int(lever.code[3]) + 1) % 4)
	check(cannon.seated_count() == 0 and lever.code_at == 0, "a wrong key throws them all back out")
	await frames(sim, 20)
	var near: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and not bool(e.boss) and not e.has("special") and Vector2(e.pos).distance_to(sim.defense_position()) < Machines.BURST_RADIUS * .8:
			near += 1
	print("NEUTRINO near %d" % near)
	for i in range(5):
		lever.key(int(lever.code[i]))
	check(not lever.code_open() and not bool(sim.neutrino_up), "got right, the code goes")
	check(cannon.phase == "charge", "and the ring spins up first")
	var near_now: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and not bool(e.boss) and not e.has("special") and Vector2(e.pos).distance_to(sim.defense_position()) < Machines.BURST_RADIUS * .8:
			near_now += 1
	check(near_now >= near or near == 0, "nothing goes off before it has charged")
	await frames(sim, 12)
	await shot("_charge")
	while cannon.phase == "charge":
		await frames(sim, 1)
	var left_near: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and not bool(e.boss) and not e.has("special") and Vector2(e.pos).distance_to(sim.defense_position()) < Machines.BURST_RADIUS * .8:
			left_near += 1
	check(left_near == 0, "and the small threats round the core are gone (%d of %d left)" % [left_near, near])
	await frames(sim, 12)
	await shot("_burst")
	await frames(sim, 26)
	check(cannon.phase == "" and game.field.core_open == 0.0, "fired, the core closes up")
	sim.neutrino_clock = .01
	await frames(sim, 3)
	lever.code_idle = 99.0
	await frames(sim, 2)
	check(not lever.code_open() and not bool(sim.neutrino_up), "left alone it goes, no harm done")
	sim.neutrino_clock = 9999.0
	await frames(sim, 26)
	check(cannon.phase == "" and game.field.core_open == 0.0, "and the core closes up again")
	sim.neutrino_up = true
	await frames(sim, 2)
	for i in range(5):
		lever.key(int(lever.code[i]))
	sim.mode = "idle"
	await frames(sim, 2)
	check(cannon.phase == "" and game.field.core_open == 0.0, "the fight ending mid-charge leaves nothing standing")

	# The developer's button brings it up at once, in any chapter, the first included.
	sim = await setup(0)
	await frames(sim, 170)
	game.dev_pop_neutrino()
	await frames(sim, 20)
	check(lever.code_open() and lever.neutrino and game.field.core_open >= 1.0, "the developer's button opens the core in chapter 1")
	await shot("_neutrino_ch1")
	for i in range(5):
		lever.key(int(lever.code[i]))
	while rigs.cannon.phase == "charge":
		await frames(sim, 1)
	check(rigs.cannon.phase == "spent", "and it fires there too")
	await frames(sim, 34)
	check(rigs.cannon.phase == "", "and closes up")

	# Missed, it charges again with no cooldown.
	sim = await setup(8)
	u = await bring(sim, "knife")
	u.left = .05
	await frames(sim, 5)
	check(not "knife" in sim.machine_up and absf(float(sim.machine_cd.get("knife", 0.0)) - Machines.MISS_WAIT) < .5 and float(sim.machine_charge.get("knife", 0.0)) >= 1.0, "missed, it keeps its charge and waits 10 s")
	Machines.update(sim, 9.0)
	check(not "knife" in sim.machine_up, "still away at 9 s")
	Machines.update(sim, 1.5)
	Machines.update(sim, .1)
	check("knife" in sim.machine_up, "and up again after 10 s")
	print("RIG_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
