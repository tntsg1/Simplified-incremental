extends SceneTree
# A quick pass over the physical machines on the test bench: each is worked by hand, as a player
# would, with a screenshot on the way. Saves stay off. Usage: -- [out_prefix for screenshots]
var game: Control
var forge: Node2D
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

func frames(count: int) -> void:
	for i in range(count):
		game.sim.health = 100.0
		await process_frame

func bench(job: String) -> Dictionary:
	for i in range(forge.LAB.size()):
		if str(forge.LAB[i][0]) == job:
			forge.lab_index = i
	forge.lab_stage = 3
	forge.load_lab()
	await frames(3)
	return forge.op()

func grab_at(point: Vector2) -> void:
	forge.press(forge.to_global(point))

func haul(point: Vector2) -> void:
	forge.drag(forge.to_global(point))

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
	game.ui.show()
	AudioServer.set_bus_mute(0, true)
	forge = game.forge
	await frames(5)
	game.dev_open_lab()
	await frames(5)

	# The guillotine: free down to the cable, slow through it, and let go it lifts but keeps the cut.
	var o: Dictionary = await bench("knife")
	var done_at: int = forge.lab_done
	await shot("_m_knife0")
	var shut: Vector2 = forge.knife_hinge(o) + forge.knife_way(o, 1.0) * forge.KNIFE_GRIP
	grab_at(forge.handle_at())
	haul(shut)
	await frames(30)
	check(float(o.k) >= forge.KNIFE_BITE and float(o.k) < .75 and not bool(o.cut), "the blade stops short in the cable")
	await frames(16)
	await shot("_m_knife1")
	var cut_to: float = float(o.deep)
	forge.release()
	await frames(30)
	check(float(o.k) < cut_to - .2 and float(o.deep) == cut_to, "let go it lifts off, and the cut stays cut")
	grab_at(forge.handle_at())
	haul(shut)
	var pressing: int = 0
	while not bool(o.cut) and pressing < 200:
		await frames(1)
		pressing += 1
	print("KNIFE frames to the last strand: %d" % pressing)
	check(bool(o.cut), "pressed on, the cable parts")
	await frames(6)
	await shot("_m_knife2")
	forge.release()
	await frames(34)
	check(forge.lab_done > done_at and float(o.k) >= 1.0, "the blade drops home and the job is done")

	# The hammer: haul it up, let it fall, and how high it fell is how far the wedge goes.
	o = await bench("hammer")
	done_at = forge.lab_done
	await shot("_m_hammer0")
	grab_at(forge.hammer_at(o))
	haul(forge.hammer_pivot(o) + forge.hammer_way(o, .5) * forge.HAMMER_ARM)
	await frames(24)
	forge.release()
	await frames(34)
	var low_blow: float = float(o.k)
	check(low_blow > .02 and low_blow < .2, "a low blow barely moves the wedge (%.2f)" % low_blow)
	var blows: int = 1
	while forge.lab_done == done_at and blows < 8:
		blows += 1
		grab_at(forge.hammer_at(o))
		haul(forge.hammer_pivot(o) + forge.hammer_way(o, forge.HAMMER_TOP) * forge.HAMMER_ARM)
		await frames(50)
		if blows == 2:
			await shot("_m_hammer1")
		forge.release()
		await frames(36)
	print("HAMMER blows: %d" % blows)
	check(forge.lab_done > done_at and blows >= 3, "a few full blows drive it home")

	# The wrench: swing each bolt up in turn.
	o = await bench("wrench")
	done_at = forge.lab_done
	for b in range(forge.BOLT_ORDER.size()):
		grab_at(forge.wrench_end(o))
		var swung: int = 0
		while int(o.bolt) == b and forge.lab_done == done_at and swung < 200:
			var a: float = float(o.swing) + .4
			haul(forge.wrench_bolt(o) + Vector2.from_angle(a) * forge.WRENCH)
			await frames(1)
			swung += 1
			if b == 1 and swung == 30:
				await shot("_m_wrench")
		print("WRENCH bolt %d frames: %d" % [b, swung])
		forge.release()
	await frames(2)
	check(forge.lab_done > done_at, "four bolts at torque finish the job")

	# The timing marks: off the mark the pin rings on the rim; on it, it goes home.
	o = await bench("timing")
	done_at = forge.lab_done
	await shot("_m_timing0")
	grab_at(forge.timing_grip(o))
	haul(Vector2(o.at) + Vector2(o.out) * 100.0)
	await frames(30)
	check(float(o.pin) <= forge.PIN_RIM and forge.lab_done == done_at, "off the mark the pin stops at the rim")
	forge.release()
	await frames(24)
	check(float(o.pin) < .05, "let go, the pin draws back")
	var start: float = float(o.turn)
	grab_at(Vector2(o.at) + Vector2.from_angle(0.0) * 100.0)
	for i in range(14):
		haul(Vector2(o.at) + Vector2.from_angle((i + 1) * .08) * 100.0)
		await frames(1)
	forge.release()
	var at_release: float = float(o.turn)
	await frames(20)
	check(absf(wrapf(float(o.turn) - start, -PI, PI)) > .4, "the hand turns the wheel")
	check(absf(wrapf(float(o.turn) - at_release, -PI, PI)) > .1, "let go and it coasts on")
	o.turn = .05
	o.vel = 0.0
	await frames(2)
	await shot("_m_timing1")
	grab_at(forge.timing_grip(o))
	haul(Vector2(o.at) + Vector2(o.out) * 100.0)
	await frames(40)
	check(forge.lab_done > done_at, "on the mark the pin goes home")
	forge.release()

	# The guarded button: the lid slams if it is not thrown, and the button runs everything up.
	o = await bench("cover")
	done_at = forge.lab_done
	await shot("_m_cover0")
	grab_at(forge.cover_end(o))
	haul(forge.cover_hinge(o) + Vector2(o.out) * -60.0)
	await frames(30)
	check(float(o.lid) > .2 and float(o.lid) < forge.LID_CENTRE, "the lid comes up in the hand")
	forge.release()
	await frames(20)
	check(float(o.lid) == 0.0, "let go short and it slams")
	grab_at(forge.cover_end(o))
	haul(forge.cover_hinge(o) + Vector2(o.out) * 86.0)
	await frames(50)
	check(float(o.lid) >= 1.0 and not forge.held, "past its centre the spring throws it open")
	await shot("_m_cover1")
	grab_at(Vector2(o.at))
	await frames(32)
	check(forge.crank_rate > 5.0, "the button runs the whole machine up")
	await shot("_m_cover2")
	await frames(20)
	check(forge.lab_done > done_at, "held down, it fires")
	forge.release()

	# Clutch and gears, worked straight through at a player's speed.
	o = await bench("gearbox")
	done_at = forge.lab_done
	await shot("_m_gear0")
	grab_at(forge.clutch_at(o))
	haul(Vector2(o.at) + Vector2(0.0, 200.0))
	await frames(30)
	forge.release()
	check(int(o.shift) == 1, "clutch down")
	grab_at(forge.knob_at(o))
	haul(forge.gate_at(o) + Vector2(o.gear))
	await frames(30)
	forge.release()
	check(int(o.shift) == 2, "stick straight into the lit gear")
	await shot("_m_gear1")
	grab_at(forge.clutch_at(o))
	haul(Vector2(o.at) + Vector2(0.0, -300.0))
	await frames(70)
	check(forge.lab_done > done_at, "hauled straight up, the clutch still drives")
	forge.release()

	# The buttons at rest and in the hand.
	o = await bench("button3")
	grab_at(forge.button_at(o, 1))
	await frames(10)
	await shot("_m_button")
	forge.release()
	print("LAB_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
