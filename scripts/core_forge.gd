extends Node2D
# Levelling the core up. When a colossus falls the camera closes on the core and keeps going: the
# core's heart is an engine, a radial engine with real pistons on a real crank. Round it stand the
# controls that start it, each a different job for the hand, more of them with every scale, every
# scale in its own order. They are one machine: a control is locked until the one before it has
# run its linkage across and pulled the pin, belts carry each one's work into the engine, and the
# throttle comes last. Every lever and throttle works toward the engine. Then the camera pulls back
# out, the shells open, and they lock home one at a time with a new one among them; only then does
# the jump begin (main.gd engage_jump). Nobody at the controls: after a wait each job runs itself,
# and E runs the current one. Guidance is drawn, never written: arrows on the machine (draw_marks). Real time throughout; the sim just waits in mode "gate" (campaign.gd).
const LateGame = preload("res://scripts/late_game.gd")
const Art = preload("res://scripts/lever_art.gd")
const BLAST := .9  # the colossus's death gets the screen first
const DIVE := 2.6
const OUT := 1.8
const MORPH := 3.2
const SPIN_UP := 1.8
const MUSIC_INSIDE := .35  # the fight's music, heard through the wall of the core
const STEP_WAIT := 3.5
const OPEN := 1800.0  # the hexagon the machine lives in, as the shader draws it
const FIT := .78
const ORBIT := Vector2(690.0, 410.0)  # the square main the controls stand on
const STROKE := 130.0
const SLOW_RUN := 210.0  # the speed of light's lever, lying along the keycap
const ROPE_SLACK := 440.0  # the starter rope hangs slack up to this far out; it has no end
const ROPE_DRIVE := .008  # how much flywheel speed a unit of rope pulled out gives, pulled slowly
const CATCH := 34.0  # flywheel speed at which the engine catches: a blur, four good pulls in
const DRUM_R := 99.0
const BUTTON_R := 44.0
const BUTTON_TRAVEL := .3  # seconds of holding to push a button home
const GATE := Vector2(-85.0, -235.0)  # the shift gate, from the gearbox's place on the main
const SHIFT_X := 74.0  # the H gate: columns at +-this
const SHIFT_Y := 84.0  # gears at +-this along a column
const PLUG_SPAN := 240.0
const HAMMER_ARM := 200.0
const HAMMER_TOP := 1.35  # how far the head can be hauled up, radians
const HAMMER_G := 22.0
const WEDGE_RUN := 70.0
const BOLT_RING := 108.0
const BOLT_ORDER := [0, 2, 1, 3]  # corner to opposite corner
const WRENCH := 170.0
const TORQUE_TURN := 3.2  # radians of handle to bring a bolt up
const TIMING_R := 84.0
const TIMING_GAP := .09  # how far off the mark the pin will still go in
const PIN_RIM := .847  # where the pin meets the rim
const LID_CENTRE := .72
const SEAT_AT := .82
const KNIFE_OPEN := 1.05  # how far the blade stands open, radians
const KNIFE_GRIP := 380.0
const KNIFE_BITE := .55  # how far closed the blade first meets the cable
const KNIFE_HOME := .95  # this far down counts as all the way
const KNIFE_STRANDS := 5.0
const KNIFE_WHIP := .55  # seconds the cut ends whip about before the job is done
const KEY_AT := 190.0  # the launch key, from the red button
const KEY_ARM := 90.0
const KEY_TURN := PI * .5
const SHUTTER_RUN := 168.0  # how far the key draws the shutter off the button
const SEAL_SPAN := 230.0  # half the foil's length
const SEAL_WIDE := 26.0
const SEAL_GONE := .35  # seconds the torn strip takes to fly off
const FOIL := Color(.44, .46, .52)  # the tube's glow does the rest
const LIGHT_FROM := 299792.0  # km/s, as the ultimate's own readout starts
const LIGHT_TO := 16.7
const BLEED_GAP := 170.0  # between the three chambers
const BLEED_AT := 70.0  # the chambers, down from the middle
const BLEED_RISE := 150.0  # how far a plug comes up before it lets go
const BLEED_FOLLOW := 16.0  # a plug stays with the hand; it only drags at its ratchet teeth
const BLEED_CREEP := .75  # held still, the hand's weight still brings it, slower
const BLEED_NOTCHES := 7
const BLEED_BLOW := .6  # seconds all three blow before it goes
const STEAM_PUFFS := 7
const TANK := Rect2(-330.0, -190.0, 190.0, 380.0)  # the pump's oil tank, from the middle
const RAM_RUN := 170.0  # how far the pump's ram goes down
const SLIDE_X := 236.0  # the one-way slider, on the right
const SLIDE_RUN := 190.0
const SLIDE_DISC := Vector2(-110.0, 20.0)
const SLIDE_GAIN := 3.0  # speed a full stroke down gives the disc at rest
const SLIDE_BUILD := 6.0  # the faster it runs, the more each stroke gives
const SLIDE_TOP := 16.0
const SLIDE_HEAVY := 2.4  # strokes a second downward, against the gear: the handle lags the hand
const SLIDE_LIGHT := 5.0  # and this once the disc is running with it
const SLIDE_FREE := 16.0  # upward nothing holds it
const SLIDE_TEETH := 9
const SLING_PULL := 240.0  # how far the catapult's cradle draws back
const SLING_READY := .6  # let go past here and it flies
const SLING_FLY := .24  # seconds it takes to leave
const SLING_REACH := 3400.0  # far enough to be off any screen by the time it is done
const SLING_NOTCHES := 6
const TANK_FLOOR := .07  # what is left in the bottom of it
const BUBBLES := 7
const COORD_AT := Vector2(-70.0, 10.0)  # the plot's middle, from the machine's
const COORD_SPAN := 5.0  # the plot runs this far either way of the origin
const COORD_CELL := 34.0  # a unit of the plot
const COORD_X := Vector2(-70.0, 232.0)  # the X slider, under the plot and marked off to its scale
const COORD_Y := Vector2(200.0, 10.0)  # the Y slider, beside it
const COORD_PUSH := 14.0  # units a second, every second: a beat to get going, then all that weight
const COORD_TOP := 17.0
const COORD_BRAKE := 150.0  # and then it stops dead
const COORD_RING := 19.0  # the mark's ring on the plot
const COORD_LOCK := .08  # seconds it stands on the mark before the launcher goes
const COORD_TRAIL := 26
const ROPE_YANK := 400.0  # a pull this fast is heard
const ROPE_OUT := 180.0  # let go from this far out, the rope is heard winding back
const HAUL := {"lever": 1.05, "wheel": .8, "throttle": 1.0, "slow": 1.2, "cord": 1.2, "plug": 1.0, "pin": 1.6, "seal": 1.7}
const NOTCHES := {"lever": 5, "wheel": 8, "throttle": 5, "slow": 5, "cord": 4, "plug": 1, "pin": 1, "seal": 9}
# The developer's test bench: every job one at a time, on any scale's engine. The last eleven are
# prototypes not yet in WORK.
const LAB: Array[Array] = [
	["cord", "手动飞轮（物理）"], ["gearbox", "离合换挡（物理）"],
	["hammer", "重锤（物理）"], ["wrench", "扭力扳手（物理）"], ["timing", "对正时记号（物理）"], ["cover", "保险盖红钮（物理）"],
	["button2", "双联按钮"], ["button3", "三联按钮"], ["plug", "电缆"], ["knife", "铡刀（物理）"],
	["lever", "操作拉杆"], ["wheel", "操作手轮"], ["throttle", "推动闸杆"],
	["pump", "原型：手压油泵"], ["pin", "原型：拔保险销"], ["vent", "原型：放气阀"], ["flywheel", "原型：飞轮甩动"],
	["clutch", "原型：离合对齐"], ["keys", "原型：双钥匙"], ["ignite", "原型：点火时序"], ["bleed", "原型：放气闸"], ["coord", "原型：坐标对准"], ["slide", "原型：单向滑条"], ["sling", "原型：弹射器"],
]
# Every scale's order of work. Latches come in twos and threes: all of them or nothing moves.
const WORK: Array = [
	["button2", "lever", "throttle"],
	["plug", "wheel", "throttle"],
	["button2", "cord", "lever", "throttle"],
	["plug", "knife", "wheel", "throttle"],
	["cord", "button3", "lever", "wheel", "throttle"],
	["plug", "knife", "cord", "wheel", "throttle"],
	["button2", "plug", "lever", "cord", "wheel", "throttle"],
	["knife", "button3", "plug", "wheel", "cord", "lever", "throttle"],
	["button3", "plug", "knife", "cord", "lever", "wheel", "throttle"],
]
const CYLINDERS: Array[int] = [3, 4, 5, 5, 6, 7, 7, 8, 9]
const RIG_AREA := Rect2(-640.0, -640.0, 1280.0, 1280.0)  # the quad one control needs out on the field
const RIG_GRIP := 1.7  # a handle is small out there: it takes this much more slack to catch
const RIG_CATCH := 150.0  # out on the field the wheel has to come up to this: two or three hard hauls
const COUGH_TOP := 40.0  # past this speed the compression strokes run together into the gears
const THROW := 44.0  # the crank's throw
const REACH := 188.0  # crank centre to cylinder centre
const BARREL := 105.0

var game: Control
var sim: RefCounted
var field: Node2D
var quad: Node2D
var mat: ShaderMaterial
var lever_quad: Node2D
var lever_mat: ShaderMaterial
var gate_quad: Node2D
var gate_mat: ShaderMaterial
var ops: Array[Dictionary] = []
var step: int = -1
var cylinders: int = 3
var flip: float = 1.0
var phase: String = ""  # "", blast, dive, work, spin, out, morph
var clock: float = 0.0
var step_clock: float = 0.0
var want: float = 0.0
var held: bool = false
var auto: bool = false
var idle_run: bool = false  # nobody came for the first job: no more waiting
var seat: float = 0.0
var wheel_from: float = 0.0
var plug_at := Vector2.ZERO
var grab_at := Vector2.ZERO  # where the hand took hold of a stick
var flash: float = 0.0
var heat: float = 0.0
var kick: float = 0.0
var power: float = 0.0
var power_goal: float = 0.0
var crank: float = 0.0
var crank_rate: float = 0.0
var rush: float = 0.0  # flywheel speed carried into the crank
var pushing: int = -1  # the button in the hand
var belts: float = 0.0
var view: float = 0.0  # 0 at the core's heart .. 1 inside the engine
var focus := Vector2.ZERO
var shake: float = 0.0
var mouse := Vector2(-9999.0, -9999.0)
var gear_amount: float = 0.0
var spin_amount: float = 0.0  # a flywheel running free, heard on its own loop
var jet_amount: float = 0.0  # the bleed's steam, heard on its own loop
var landed: int = 0
var marks: Node2D
var grip: String = ""  # which handle of a two-handled job is in the hand
var dial_at := Vector2.ZERO
var dial_band := Vector2.ZERO
var lab: bool = false
var lab_index: int = 0
var lab_stage: int = 0
var lab_done: int = 0
var pa := PackedVector4Array()
var pb := PackedVector4Array()
var rig: bool = false  # one control alone on the battlefield (field_rigs.gd): no engine, no camera
var rig_left: float = 0.0  # the share of its window it has left
var rig_fade: float = 1.0
var rig_guide: bool = true
var rig_area: Rect2 = RIG_AREA

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	field = game.field
	visible = false
	mat = ShaderMaterial.new()
	mat.shader = preload("res://assets/core_machine.gdshader")
	mat.set_shader_parameter("open", OPEN)
	mat.set_shader_parameter("bare", 1.0 if rig else 0.0)
	quad = surface(mat, Rect2(-2100.0, -2100.0, 4200.0, 4200.0))
	if rig:
		for link in quad.draw.get_connections():
			quad.draw.disconnect(link.callable)
		quad.draw.connect(func(): quad.draw_rect(rig_area, Color.WHITE))
	lever_mat = ShaderMaterial.new()
	lever_mat.shader = preload("res://assets/lever.gdshader")
	lever_quad = surface(lever_mat, Art.BOUNDS)
	gate_mat = ShaderMaterial.new()
	gate_mat.shader = preload("res://assets/machine_fx.gdshader")
	gate_mat.set_shader_parameter("mode", 3)
	gate_quad = surface(gate_mat, Rect2(-240.0, -300.0, 480.0, 600.0))
	marks = Node2D.new()
	marks.draw.connect(draw_marks)
	add_child(marks)

func surface(material_in: ShaderMaterial, area: Rect2) -> Node2D:
	var node := Node2D.new()
	node.material = material_in
	node.draw.connect(func(): node.draw_rect(area, Color.WHITE))
	add_child(node)
	return node

func active() -> bool:
	return phase != ""

func op() -> Dictionary:
	return ops[step] if step >= 0 and step < ops.size() else {}

func kind() -> String:
	return str(op().get("type", ""))

# --- building a machine ---

func on_main(a: float) -> Vector2:
	# The point on the square main at angle a (angles measured with the main scaled to a square).
	var way := Vector2(cos(a), sin(a))
	return ORBIT * way / maxf(absf(way.x), absf(way.y))

func build(stage: int, only: String = "") -> void:
	ops.clear()
	cylinders = CYLINDERS[clampi(stage, 0, CYLINDERS.size() - 1)]
	flip = 1.0 if stage % 2 == 0 else -1.0
	var work_list: Array = [only] if only != "" else WORK[clampi(stage, 0, WORK.size() - 1)]
	var count: int = work_list.size()
	var start: float = 0.0 if only != "" else -2.4 + stage * .83
	for i in range(count):
		var a: float = start + flip * TAU * i / count
		var at: Vector2 = Vector2.ZERO if rig else on_main(a)
		var out: Vector2 = Vector2.RIGHT if rig else at.normalized()
		var type: String = str(work_list[i])
		var buttons: int = 0
		if type.begins_with("button"):
			buttons = int(type.substr(6))
			type = "button"
		elif type == "keys":
			buttons = 2
		ops.append({"type": type, "at": at, "out": out, "along": out.orthogonal(), "k": 0.0, "done": false, "buttons": buttons, "push": [0.0, 0.0, 0.0], "wanted": [false, false, false], "angle": a,
			"stroke": 0.0, "armed": true, "stroke_want": 0.0, "turn": 0.0, "vel": 0.0, "ring": 1.0,
			"hand": at, "hand_v": Vector2.ZERO, "rope": 0.0, "taut": false, "yanked": false, "drawn": false, "way": 1.0, "gone": [0.0, 0.0, 0.0], "trail": [], "head_v": Vector2.ZERO,
			"cut": false, "deep": 0.0, "whip": 0.0, "spark": 0.0, "lift": 0.0, "lift_v": 0.0, "fell": 0.0, "bolt": 0, "torque": 0.0, "swing": -PI * .5, "click": 0.0, "pin": 0.0, "lid": 0.0,
			"clutch": 0.0, "clutch_want": 0.0, "shift": 0, "knob": Vector2.ZERO, "knob_want": Vector2.ZERO,
			"gear": Vector2(-SHIFT_X if randf() < .5 else SHIFT_X, -SHIFT_Y if randf() < .5 else SHIFT_Y), "ground": 0.0})
	for o in ops:
		if str(o.type) == "lever":
			lever_quad.position = Vector2(o.at) + Vector2(o.out) * 70.0
			lever_quad.rotation = (-Vector2(o.at)).angle() - PI * .5
			lever_quad.scale = Vector2(.74 * flip, .74)
		elif str(o.type) == "timing":
			o.turn = randf_range(1.6, 2.8) * (1.0 if randf() < .5 else -1.0)
		elif str(o.type) == "throttle":
			gate_quad.position = Vector2(o.at) - Vector2(o.out) * 70.0
			gate_quad.rotation = (-Vector2(o.at)).angle() + PI * .5
			gate_quad.scale = Vector2.ONE * (STROKE / 186.0)
		elif str(o.type) == "slow":
			# Lying flat: it starts on the left and is thrown over to the right.
			gate_quad.position = Vector2(o.at)
			gate_quad.rotation = PI * .5
			gate_quad.scale = Vector2.ONE * (SLOW_RUN / 186.0)
		elif str(o.type) == "plug":
			o.home = Vector2(o.at) - Vector2(o.along) * PLUG_SPAN * .5
		elif str(o.type) == "coord":
			# The mark to reach, whole numbers on the plot, always well out from the origin.
			var way_x: float = -1.0 if randf() < .5 else 1.0
			var way_y: float = -1.0 if randf() < .5 else 1.0
			o.home = Vector2(way_x * randi_range(2, 4), way_y * randi_range(2, 4))
			o.hand = Vector2.ZERO
	lever_quad.visible = false
	gate_quad.visible = false

# --- the sequence ---

func begin() -> void:
	build(int(sim.stage))
	crank = 0.0
	rush = 0.0
	pushing = -1
	belts = 0.0
	power = 0.0
	power_goal = 0.0
	flash = 0.0
	held = false
	auto = false
	idle_run = false
	seat = 0.0
	view = 0.0
	step = -1
	go("blast")

func go(next: String) -> void:
	phase = next
	clock = 0.0
	match next:
		"dive":
			game.dive_to(1.0, DIVE)
			game.hide_hud(true)
			visible = true
			focus = Vector2.ZERO
			game.audio.mech("lever_pop", 0.0, .7)
			game.audio.music_bed_to(MUSIC_INSIDE, DIVE)
		"spin":
			game.audio.mech("lever_thunk", 3.0)
			game.audio.mech("lever_slam", -2.0)
		"out":
			field.visible = true
			game.dive_to(0.0, OUT)
			game.audio.music_bed_to(0.0, OUT + MORPH)  # out to silence: the jump's music rises from it
		"morph":
			visible = false
			landed = 0
			game.hide_hud(false)
			game.audio.mech("lever_pop", 0.0, .6)

func next_job() -> void:
	step += 1
	step_clock = 0.0
	held = false
	seat = 0.0
	want = 0.0
	auto = idle_run
	if step >= ops.size():
		if lab:
			phase = "lab_done"
			clock = 0.0
			lab_done += 1
			power_goal = .7
			return
		go("spin")
		return
	phase = "work"
	if kind() == "plug":
		plug_at = op().home
	if kind() == "cord":
		op().hand = rope_rest(op())
		op().rope = op().hand.distance_to(rope_exit(op()))

# --- the developer's test bench ---

func open_lab() -> void:
	lab = true
	lab_stage = clampi(int(sim.stage), 0, CYLINDERS.size() - 1)
	lab_done = 0
	sim.paused = true
	field.visible = false
	game.hide_hud(true)
	visible = true
	view = 1.0
	load_lab()

func load_lab() -> void:
	build(lab_stage, str(LAB[lab_index][0]))
	step = -1
	power = .1
	power_goal = .1
	flash = 0.0
	idle_run = false
	focus = Vector2.ZERO
	next_job()

func close_lab() -> void:
	lab = false
	phase = ""
	visible = false
	held = false
	field.visible = true
	power = 0.0
	sim.paused = false
	game.audio.engine(0.0, 1.0)
	game.hide_hud(false)

func lab_key(keycode: int) -> bool:
	match keycode:
		KEY_LEFT, KEY_A:
			lab_index = wrapi(lab_index - 1, 0, LAB.size())
			load_lab()
		KEY_RIGHT, KEY_D:
			lab_index = wrapi(lab_index + 1, 0, LAB.size())
			load_lab()
		KEY_UP, KEY_W:
			lab_stage = wrapi(lab_stage + 1, 0, CYLINDERS.size())
			load_lab()
		KEY_DOWN, KEY_S:
			lab_stage = wrapi(lab_stage - 1, 0, CYLINDERS.size())
			load_lab()
		KEY_E:
			hand_it_over()
		KEY_R:
			load_lab()
		KEY_ESCAPE:
			close_lab()
		_:
			return false
	return true

func run_lab(delta: float) -> void:
	clock += delta
	gear_amount = 0.0
	spin_amount = 0.0
	jet_amount = 0.0
	if phase == "work":
		step_clock += delta
		work(delta)
	elif phase == "lab_done":
		gear_amount = .8
		shake = maxf(shake, .2)
		if clock >= 1.5:
			load_lab()
	power = move_toward(power, power_goal, delta * 1.2)
	turn_engine(delta, .5)
	game.audio.engine(power, .55 + .75 * power)
	camera(delta)
	present()

func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.2)
	kick = maxf(0.0, kick - delta * 7.0)
	shake = maxf(0.0, shake - delta * 2.4)
	if rig:
		run_rig(delta)
		return
	if lab:
		run_lab(delta)
		return
	if sim.gate_wait and phase == "":
		begin()
	if phase == "":
		gear_amount = 0.0
		spin_amount = 0.0
		jet_amount = 0.0
		return
	if not sim.gate_wait:
		finish()
		return
	if game.menu != "" or sim.paused:
		return
	clock += delta
	gear_amount = 0.0
	spin_amount = 0.0
	jet_amount = 0.0
	match phase:
		"blast":
			if clock >= BLAST:
				go("dive")
		"dive":
			view = smooth(clock / DIVE)
			if clock >= DIVE:
				view = 1.0
				field.visible = false
				next_job()
		"work":
			step_clock += delta
			work(delta)
		"spin":
			power = minf(1.0, clock / SPIN_UP)
			shake = maxf(shake, power * .5)
			if clock >= SPIN_UP:
				go("out")
		"out":
			view = smooth(1.0 - clock / OUT)
			if clock >= OUT:
				go("morph")
		"morph":
			run_morph()
			if phase == "":
				return
	if phase == "work" or phase == "dive":
		power = move_toward(power, power_goal, delta * .6)
	turn_engine(delta, .5 * minf(1.0, power * 8.0))
	var running: float = power
	if phase == "morph":
		running = power * (1.0 - clampf(clock / (MORPH * .7), 0.0, 1.0))
	game.audio.engine(running, .55 + .75 * power)
	camera(delta)
	present()

func start_rig(type: String) -> void:
	build(0, type)
	view = 1.0
	step = -1
	next_job()

func run_rig(delta: float) -> void:
	if game.menu != "" or sim.paused:
		return
	clock += delta
	gear_amount = 0.0
	spin_amount = 0.0
	jet_amount = 0.0
	if phase == "work":
		step_clock += delta
		work(delta)
	elif kind() == "cord":
		run_rope(delta)  # started: it holds its speed, and the rope winds back in
	elif kind() == "seal":
		op().whip = float(op().whip) + delta
	elif kind() == "bleed":
		bleed_age(op(), delta)
	elif kind() == "pump":
		pump_oil(op(), delta)
	elif kind() == "sling":
		op().whip = float(op().whip) + delta
	elif kind() == "coord":
		coord_settle(op(), delta)
	elif kind() == "slide":
		op().turn = float(op().turn) + float(op().vel) * delta
		spin_amount = 1.0  # it runs on until the launcher has gone
	present()

func turn_engine(delta: float, idle: float) -> void:
	# Everything on the crank runs with the flywheel, and runs down after it.
	rush = move_toward(rush, 0.0, delta * 9.0)
	crank_rate = idle + power * 15.0 + rush * .8
	crank += delta * crank_rate
	belts += delta * (.3 + power * 6.0 + rush * .5)

func run_morph() -> void:
	var k: float = clampf(clock / MORPH, 0.0, 1.0)
	field.core_morph = k
	# The shells lock home one at a time, each with its own weight.
	var total: int = maxi(1, field.core_shells)
	var now: int = clampi(floori((k - field.MORPH_CLOSE) / field.MORPH_RUN * total), 0, total)
	while landed < now:
		landed += 1
		var last: bool = landed == total
		field.add_wave(sim.defense_position(), 46.0 if last else 18.0, 1.4 if last else .6)
		field.core_pulse = 1.0
		field.trauma = minf(.8, field.trauma + (.5 if last else .16))
		field.punch = maxf(field.punch, 1.0 if last else .35)
		if last:
			game.audio.mech("lever_thunk", 3.0)
			game.audio.mech("lever_slam", -2.0)
		else:
			game.audio.mech("lever_notch", 2.0, .8)
			game.audio.mech("code_key", 0.0, .6)
	if k >= 1.0:
		game.engage_jump()
		finish()

func smooth(t: float) -> float:
	var k: float = clampf(t, 0.0, 1.0)
	return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)

func finish() -> void:
	phase = ""
	visible = false
	field.visible = true
	field.core_morph = 0.0
	power = 0.0
	game.audio.engine(0.0, 1.0)
	game.hide_hud(false)

func camera(delta: float) -> void:
	# One unbroken move: from the core's heart on the battlefield, out to the whole engine.
	var goal := Vector2.ZERO
	if phase == "work" and not op().is_empty():
		goal = Vector2(op().at) * .32
	focus = focus.lerp(goal, 1.0 - exp(-delta * 2.6))
	var fit: float = minf(game.size.x / 1600.0, game.size.y / 900.0) * FIT
	var heart: float = 9.0 * field.global_scale.x / OPEN
	var s: float = exp(lerpf(log(maxf(heart, .0005)), log(fit), view))
	var quake := Vector2(sin(clock * 47.0), cos(clock * 53.0)) * shake * 7.0
	scale = Vector2.ONE * s
	position = game.field_core_screen().lerp(game.size * .5, view) - focus * s * view + quake

# --- the jobs ---

func work(delta: float) -> void:
	# Only a hand on it stops the clock, so the sequence can never hang waiting for anyone.
	if held:
		step_clock = 0.0
	elif not lab and not rig and not auto and seat <= 0.0 and step_clock >= STEP_WAIT:
		auto = true
		idle_run = true
	match kind():
		"cord": run_rope(delta)
		"gearbox": run_gearbox(delta)
		"button": run_buttons(delta)
		"knife": run_knife(delta)
		"hammer": run_hammer(delta)
		"wrench": run_wrench(delta)
		"timing": run_timing(delta)
		"cover", "launch": run_cover(delta)
		"plug": run_plug(delta)
		"pump": run_pump(delta)
		"vent": run_vent(delta)
		"flywheel": run_flywheel(delta)
		"bleed": run_bleed(delta)
		"coord": run_coord(delta)
		"slide": run_slide(delta)
		"sling": run_sling(delta)
		"clutch": run_clutch(delta)
		"keys": run_keys(delta)
		"ignite": run_ignite(delta)
		_: run_haul(delta)

# Heavy buttons: each is held down through its travel until it locks in, and let go early it springs
# back up. Every one drives a plunger against the locking bar, and the bar only draws back once all
# of them are in.

func run_buttons(delta: float) -> void:
	var o: Dictionary = op()
	var count: int = int(o.buttons)
	var all_in: bool = true
	for j in range(count):
		if bool(o.wanted[j]):
			continue
		all_in = false
		if (held and pushing == j) or (auto and j == buttons_in(o)):
			o.push[j] = minf(1.0, float(o.push[j]) + delta / BUTTON_TRAVEL)
			gear_amount = 1.0
			if float(o.push[j]) >= 1.0:
				o.wanted[j] = true
				if pushing == j:
					held = false
					pushing = -1
				clunk()
				game.audio.mech("lever_thunk", -2.0, .9 + j * .08)
		else:
			o.push[j] = maxf(0.0, float(o.push[j]) - delta * 7.0)
	if all_in:
		o.k = minf(1.0, float(o.k) + delta * 3.5)
		gear_amount = 1.0
		if float(o.k) >= 1.0:
			job_done()

# The hand-pulled flywheel. No rail and no end to the rope: the grip goes wherever the hand
# takes it. Rope paid out spins the flywheel, faster pulls harder;
# compression strokes fight it back, so a weak pull dies on the hump, and it takes a few good
# pulls to catch. Let go and the rope winds itself back in.

func fit_rope(hand: Vector2) -> void:
	# Out on the field the quad grows to keep the grip on it, however far the rope is pulled.
	var area: Rect2 = RIG_AREA.merge(Rect2(hand - Vector2.ONE * 100.0, Vector2.ONE * 200.0))
	if area != rig_area:
		rig_area = area
		quad.queue_redraw()

func rope_exit(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(o.along) * DRUM_R

func rope_rest(o: Dictionary) -> Vector2:
	return rope_exit(o) + Vector2(o.along) * 54.0

func run_rope(delta: float) -> void:
	var o: Dictionary = op()
	var exit: Vector2 = rope_exit(o)
	var hand: Vector2 = o.hand
	var velocity: Vector2 = o.hand_v
	if held:
		# The grip is in the hand: it goes exactly where the hand goes.
		var followed: Vector2 = hand.lerp(mouse, 1.0 - exp(-delta * 45.0))
		velocity = (followed - hand) / maxf(delta, .001)
		hand = followed
	else:
		velocity += ((rope_rest(o) - hand) * 46.0 - velocity * 13.0) * delta
		hand += velocity * delta
	var length: float = hand.distance_to(exit)
	o.taut = length >= ROPE_SLACK
	if rig:
		fit_rope(hand)
	var paid: float = length - float(o.rope)
	var speed: float = paid / maxf(delta, .001)
	if held and speed >= ROPE_YANK and not bool(o.yanked):
		o.yanked = true
		game.audio.mech("cord_pull", -3.0 + minf(4.0, speed / 500.0))
	elif not held or speed < ROPE_YANK * .3:
		o.yanked = false
	if held and length >= ROPE_OUT:
		o.drawn = true
	elif not held and bool(o.drawn):
		o.drawn = false
		game.audio.mech("cord_return", -2.0)
	o.rope = length
	o.hand = hand
	o.hand_v = velocity
	var top: float = RIG_CATCH if rig else CATCH
	var spin: float = top if bool(o.done) else float(o.vel)
	if held and paid > 0.0:
		# A fast pull bites harder than a slow one.
		spin += paid * ROPE_DRIVE * (1.0 + minf(2.5, speed / 600.0))
	if auto:
		spin += delta * 26.0
	# Compression: two humps a turn, and a slow wheel feels them far more than a fast one.
	var hump: float = sin(float(o.turn) * 2.0)
	hump = hump * hump
	spin = maxf(0.0, spin - (1.6 + hump * lerpf(9.0, 1.0, clampf(spin / 10.0, 0.0, 1.0))) * delta)
	var before: float = float(o.turn)
	o.turn = before + spin * delta
	o.vel = spin
	rush = maxf(rush, spin)
	if floori(before / PI) != floori(float(o.turn) / PI) and spin > 2.0 and spin < COUGH_TOP and not bool(o.done):
		# A cough on each compression, firmer the nearer it is to catching.
		kick = 1.0
		shake = maxf(shake, spin / top * .4)
		game.audio.mech("fly_cough", -6.0 + spin * .16, .85 + spin * .008)
	o.k = clampf(spin / top, 0.0, 1.0)
	spin_amount = float(o.k)
	power_goal = maxf(power_goal, float(o.k) * .4)
	if spin >= top and not bool(o.done):
		o.k = 1.0
		job_done()

# The guillotine. A heavy blade on a hinge, always hung above the control so it comes down the screen,
# with a steel cable clamped across its bed. It swings freely until the edge meets the cable; then
# it goes slowly, stick and slip, strand by strand, and let go it lifts off but the cut strands stay
# cut. The last strand goes with a crack: the ends whip away, and the blade drops the rest of the
# way with nothing to hold it.

func knife_hinge(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(0.0, -170.0)

func knife_side(o: Dictionary) -> Vector2:
	return Vector2(1.0 if float(o.at.x) >= 0.0 else -1.0, 0.0)

func knife_way(o: Dictionary, k: float) -> Vector2:
	var a: float = (1.0 - k) * KNIFE_OPEN
	return Vector2.DOWN * cos(a) + knife_side(o) * sin(a)

func knife_contact(o: Dictionary, k: float) -> Vector2:
	# Where the blade's edge crosses the cable.
	var a: float = (1.0 - k) * KNIFE_OPEN
	return Vector2(o.at) + knife_side(o) * (170.0 * tan(a) - 26.0 / cos(a))

func run_knife(delta: float) -> void:
	var o: Dictionary = op()
	var k: float = o.k
	if bool(o.cut):
		k = minf(1.0, k + delta * 9.0)
		if k >= 1.0 and not bool(o.taut):
			o.taut = true
			clunk()
			shake = 1.0
			game.audio.mech("lever_thunk", 3.0, .75)
		o.k = k
		o.whip = minf(1.0, float(o.whip) + delta / KNIFE_WHIP)
		if float(o.whip) >= 1.0:
			job_done()
		return
	var deep: float = maxf(float(o.deep), KNIFE_BITE)
	if held or auto:
		var rate: float = 1.5
		if k >= deep:
			# In the cable: it gives a strand at a time.
			var cut_so_far: float = (deep - KNIFE_BITE) / (1.0 - KNIFE_BITE)
			rate = .6 * (.3 + .7 * absf(cos(cut_so_far * PI * KNIFE_STRANDS)))
			shake = maxf(shake, .12 + cut_so_far * .25)
			gear_amount = 1.0
		k = move_toward(k, 1.0 if auto else want, delta * rate)
		if k > deep:
			var before: float = (deep - KNIFE_BITE) / (1.0 - KNIFE_BITE)
			var after: float = (k - KNIFE_BITE) / (1.0 - KNIFE_BITE)
			if floori(before * KNIFE_STRANDS) != floori(after * KNIFE_STRANDS):
				kick = 1.0
				shake = maxf(shake, .35 + after * .35)
				o.spark = 1.0
				game.audio.mech("lever_notch", -3.0 + after * 6.0, 1.2 - after * .4)
			deep = k
	else:
		k = move_toward(k, 0.0, delta * .9)
	o.spark = maxf(0.0, float(o.spark) - delta * 5.0)
	o.deep = deep
	o.k = k
	if deep >= 1.0 or (k >= KNIFE_BITE and k >= 1.0):
		o.cut = true
		o.k = KNIFE_BITE
		o.deep = 1.0
		o.spark = 1.0
		held = false
		flash = maxf(flash, .55)
		shake = 1.0
		kick = 1.0
		game.audio.mech("knife_snap", 4.0)
		game.audio.mech("lever_slip", 0.0, .7)

# The wedge hammer. Haul the head up, slower the higher it goes, and let go: it falls under its own
# weight, and the higher it fell the further the wedge goes in. A few full blows drive it home.

func hammer_pivot(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(o.along) * HAMMER_ARM + Vector2(o.out) * 64.0

func hammer_way(o: Dictionary, a: float) -> Vector2:
	return -Vector2(o.along) * cos(a) + Vector2(o.out) * sin(a)

func hammer_at(o: Dictionary) -> Vector2:
	return hammer_pivot(o) + hammer_way(o, float(o.lift)) * HAMMER_ARM

func run_hammer(delta: float) -> void:
	var o: Dictionary = op()
	var lift: float = o.lift
	var rest: float = -float(o.k) * WEDGE_RUN / HAMMER_ARM
	if auto and bool(o.armed) and lift >= HAMMER_TOP - .02:
		o.armed = false
	if held or (auto and bool(o.armed)):
		var goal: float = want if held else HAMMER_TOP
		var before: float = lift
		lift = move_toward(lift, goal, delta * lerpf(3.4, .9, clampf(lift / HAMMER_TOP, 0.0, 1.0)))
		gear_amount = absf(lift - before) / maxf(delta, .001) / 2.0
		o.lift_v = 0.0
	else:
		var v: float = float(o.lift_v) + delta * HAMMER_G
		lift -= v * delta
		o.lift_v = v
		if lift <= rest:
			lift = rest
			o.lift_v = -v * .16
			if v < 1.5:
				o.lift_v = 0.0
				o.armed = true
			else:
				# The blow: what it fell from is what goes into the wedge.
				o.fell = v * v / (2.0 * HAMMER_G * HAMMER_TOP)
				o.k = minf(1.0, float(o.k) + float(o.fell) * .36)
				var hard: float = clampf(v / 7.7, 0.0, 1.0)
				kick = 1.0
				shake = maxf(shake, .4 + hard * .6)
				flash = maxf(flash, hard * .35)
				game.audio.mech("hammer_blow", 3.0 * hard)
				game.audio.mech("lever_notch", 2.0 * hard, .6)
				if float(o.k) >= 1.0:
					o.lift = lift
					job_done()
					return
	o.lift = lift

# The torque wrench. On each bolt in turn, corner to opposite corner, swing the handle clockwise:
# it goes heavier as the bolt comes up, swinging back only clicks over the ratchet, and at torque
# it lets go with a crack and the next bolt wants it.

func bolt_at(o: Dictionary, j: int) -> Vector2:
	return Vector2(o.at) + Vector2.from_angle(PI * .25 + j * PI * .5) * BOLT_RING

func wrench_bolt(o: Dictionary) -> Vector2:
	return bolt_at(o, int(BOLT_ORDER[mini(int(o.bolt), BOLT_ORDER.size() - 1)]))

func wrench_end(o: Dictionary) -> Vector2:
	return wrench_bolt(o) + Vector2.from_angle(float(o.swing)) * WRENCH

func run_wrench(delta: float) -> void:
	var o: Dictionary = op()
	var torque: float = o.torque
	var goal: float = 0.0
	if auto:
		goal = 1.0
	elif held and mouse.distance_to(wrench_bolt(o)) > 30.0:
		goal = wrapf((mouse - wrench_bolt(o)).angle() - float(o.swing), -PI, PI)
	var moved: float = clampf(goal, -delta * 9.0, delta * lerpf(6.0, 1.2, torque * torque))
	o.swing = float(o.swing) + moved
	if moved > 0.0:
		var before: float = torque
		torque += moved / TORQUE_TURN
		gear_amount = minf(1.0, moved / maxf(delta, .001) / 3.0)
		if floori(before * 6.0) != floori(torque * 6.0):
			kick = 1.0
			shake = maxf(shake, .12 + torque * .25)
			game.audio.mech("lever_notch", -6.0 + torque * 6.0, .8 - torque * .2)
	elif moved < 0.0:
		o.click = float(o.click) - moved
		if float(o.click) >= .32:
			o.click = 0.0
			game.audio.mech("code_key", -9.0, 1.3)
	if torque >= 1.0:
		torque = 0.0
		o.bolt = int(o.bolt) + 1
		held = false
		clunk()
		shake = .7
		game.audio.mech("code_key", 3.0, .6)
		game.audio.mech("lever_thunk", -3.0, 1.1)
	o.torque = torque
	o.k = (float(o.bolt) + torque) / BOLT_ORDER.size()
	if int(o.bolt) >= BOLT_ORDER.size():
		job_done()

# The timing marks. A heavy flywheel with a hole in its rim: fling it and it coasts, so it takes a
# nudge back to bring the hole round to the pin. Then the pin goes home; off the mark it only rings
# on the rim. A flywheel with the pin through it is timed, and a little off, the chamfer pulls it in.

func timing_hole(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2.from_angle(Vector2(o.out).angle() + float(o.turn)) * TIMING_R

func timing_pin(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(o.out) * lerpf(300.0, TIMING_R, float(o.pin))

func timing_grip(o: Dictionary) -> Vector2:
	return timing_pin(o) + Vector2(o.out) * 96.0

func run_timing(delta: float) -> void:
	var o: Dictionary = op()
	var gap: float = wrapf(float(o.turn), -PI, PI)
	var spin: float = o.vel
	var pin: float = o.pin
	var aligned: bool = absf(gap) <= TIMING_GAP
	if pin > PIN_RIM:
		# In the hole: the wheel goes nowhere.
		spin = 0.0
		o.turn = gap * maxf(0.0, 1.0 - delta * 10.0)
	elif auto:
		spin = -gap * 6.0
	elif held and grip == "wheel":
		var a: float = (mouse - Vector2(o.at)).angle()
		var rate: float = wrapf(a - wheel_from, -PI, PI) / maxf(delta, .001)
		wheel_from = a
		spin += (rate - spin) * (1.0 - exp(-delta * 9.0))
		gear_amount = minf(1.0, absf(spin) / 6.0)
	spin -= signf(spin) * minf(absf(spin), delta * (.5 + absf(spin) * .45))
	if pin <= PIN_RIM:
		var after: float = wrapf(float(o.turn) + spin * delta, -PI, PI)
		if signf(after) != signf(gap) and absf(gap) < 1.0:
			# The detent ball drops past the mark.
			game.audio.mech("code_key", -7.0, 1.1)
		o.turn = after
	o.vel = spin
	var goal: float = 1.0 if auto and aligned else 0.0
	var moving: bool = auto
	if held and grip == "pin":
		goal = want
		moving = true
	if moving:
		pin = move_toward(pin, goal, delta * 2.6)
		if not aligned and pin >= PIN_RIM:
			pin = PIN_RIM
			if not bool(o.taut):
				o.taut = true
				shake = maxf(shake, .5)
				kick = 1.0
				game.audio.mech("lever_slip", 2.0, 1.2)
	else:
		if pin <= PIN_RIM:
			pin = move_toward(pin, 0.0, delta * 2.4)
		o.taut = false
	o.pin = pin
	o.k = pin
	if pin >= 1.0:
		clunk()
		game.audio.mech("lever_thunk", 0.0, .85)
		job_done()

# The guarded button. The lid is sprung shut: haul it past its centre and the spring throws it open,
# let go short of that and it slams. Then the red button under it, held down, runs the whole machine
# up with it, and all the way down it fires.

func cover_hinge(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(o.out) * 84.0

func cover_end(o: Dictionary) -> Vector2:
	return cover_hinge(o) + Vector2(o.out) * lerpf(-170.0, 86.0, float(o.lid))

func gate_run() -> float:
	return SLOW_RUN if kind() == "slow" else STROKE

func key_at(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(o.out) * KEY_AT

func key_way(o: Dictionary) -> Vector2:
	return Vector2.from_angle(-PI * .5 + float(o.lid) * KEY_TURN)

func key_grip(o: Dictionary) -> Vector2:
	return key_at(o) + key_way(o) * KEY_ARM

func run_cover(delta: float) -> void:
	var o: Dictionary = op()
	var lid: float = o.lid
	if lid < 1.0:
		if auto or held:
			lid = move_toward(lid, 1.0 if auto else want, delta * 2.2)
			if lid >= LID_CENTRE:
				lid = 1.0
				held = false
				clunk()
				game.audio.mech("lever_thunk", -3.0, 1.2)
		elif lid > 0.0:
			lid = move_toward(lid, 0.0, delta * 7.0)
			if lid <= 0.0:
				clunk()
				game.audio.mech("lever_slip", -3.0, 1.1)
		o.lid = lid
		return
	var k: float = move_toward(float(o.k), 1.0 if auto or held else 0.0, delta * (1.5 if auto or held else 5.0))
	o.k = k
	rush = maxf(rush, k * k * 34.0)
	power_goal = maxf(power_goal, k * .5)
	shake = maxf(shake, k * .55)
	gear_amount = k
	if k >= 1.0:
		flash = 1.0
		game.audio.mech("lever_thunk", 4.0, .66)
		job_done()

# Clutch and gears. Clutch down first, and it stays down on its ratchet. Then the stick through an
# H gate into the lit gear: try it with the clutch up, or in the wrong gear, and the gears grind and
# throw it out. Then bring the clutch back up: through the bite the pedal goes heavy and comes only
# as fast as the engine takes the load, and let go of it in there and it stalls and kicks back down.

func clutch_at(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(-210.0, lerpf(-130.0, 110.0, float(o.clutch)))

func gate_at(o: Dictionary) -> Vector2:
	return Vector2(o.at) + GATE

func knob_at(o: Dictionary) -> Vector2:
	return gate_at(o) + Vector2(o.knob)

func in_gate(p: Vector2) -> Vector2:
	# The nearest point of the H.
	var across := Vector2(clampf(p.x, -SHIFT_X, SHIFT_X), 0.0)
	var column := Vector2(SHIFT_X if p.x >= 0.0 else -SHIFT_X, clampf(p.y, -SHIFT_Y, SHIFT_Y))
	return across if p.distance_squared_to(across) <= p.distance_squared_to(column) else column

func run_gearbox(delta: float) -> void:
	var o: Dictionary = op()
	var clutch: float = o.clutch
	var state: int = o.shift
	if auto:
		match state:
			0: o.clutch_want = 1.0
			1: o.knob_want = o.gear
			2: o.clutch_want = 0.0
	var holding: bool = auto or (held and grip == "clutch")
	var before: float = clutch
	if state == 0:
		clutch = move_toward(clutch, float(o.clutch_want) if holding else 0.0, delta * (2.6 if holding else 3.5))
		if clutch >= .94:
			clutch = 1.0
			o.shift = 1
			clunk()
			game.audio.mech("lever_thunk", -2.0, .8)
	elif state == 2:
		var biting: bool = clutch > .3 and clutch < .75
		if holding:
			clutch = move_toward(clutch, float(o.clutch_want), delta * (.9 if biting or auto else 4.0))
		elif biting:
			# Let go in the bite: it stalls and kicks back to the floor.
			clutch = 1.0
			biting = false
			clunk()
			shake = 1.0
			game.audio.mech("lever_slip", 2.0, .7)
		elif clutch <= .3:
			clutch = move_toward(clutch, 0.0, delta * 3.0)
		if biting:
			shake = maxf(shake, .35)
			gear_amount = 1.0
			game.audio.engine(.4, .5)
		if clutch <= .02:
			o.clutch = 0.0
			o.k = 1.0
			job_done()
			return
	o.clutch = clutch
	# The stick: heavy, dragged through the gate.
	if state != 2 and (auto or (held and grip == "shift")):
		var knob: Vector2 = o.knob
		var goal: Vector2 = in_gate(Vector2(o.knob_want))
		var moved: Vector2 = knob.move_toward(goal, delta * (420.0 if auto else 1100.0))
		o.knob = in_gate(moved)
		var at_end: bool = absf(float(o.knob.y)) >= SHIFT_Y - 8.0
		if at_end:
			if state == 0 or Vector2(o.knob).distance_to(o.gear) >= 12.0:
				# No clutch, or the wrong gear: they grind and spit it out.
				o.knob = Vector2(o.knob.x, 0.0)
				held = false
				clunk()
				shake = 1.0
				game.audio.mech("lever_slip", 3.0, 1.2)
				game.audio.mech("code_key", 3.0, .6)
			elif state == 1:
				o.knob = o.gear
				o.shift = 2
				o.clutch_want = 1.0
				held = false
				clunk()
				game.audio.mech("lever_thunk", 0.0)
	o.k = clampf((float(o.shift) + (1.0 - clutch if int(o.shift) == 2 else 0.0)) / 3.0, 0.0, .99)

func clunk() -> void:
	kick = 1.0
	shake = maxf(shake, .3)
	game.audio.mech("lever_notch", 0.0)

func run_pump(delta: float) -> void:
	# Up and down: every full stroke drives the pressure up a notch, and each is a little heavier.
	var o: Dictionary = op()
	var before: float = float(o.stroke)
	var heavy: float = lerpf(3.6, 1.1, before)  # the oil pushes back harder the further it is driven
	if auto:
		# The machine works its own handle, at a steady beat.
		o.stroke = pingpong(step_clock * 2.0, 1.0)
	elif held:
		o.stroke = move_toward(before, float(o.stroke_want), delta * heavy)
	gear_amount = absf(float(o.stroke) - before) / maxf(delta, .001) * .4
	if float(o.stroke) > before:
		if bool(o.armed) and not bool(o.yanked):
			o.yanked = true
			game.audio.mech("oil_squirt", -3.0, .8)
		# The oil spits through the valve all the way down, harder as the ram bears on it.
		if floori(before * 5.0) != floori(float(o.stroke) * 5.0):
			game.audio.mech("oil_squirt", -6.0 + float(o.stroke) * 6.0, .9 + float(o.stroke) * .3)
	elif float(o.stroke) < .1:
		o.yanked = false
	o.spark = maxf(float(o.spark), minf(.7, (float(o.stroke) - before) / maxf(delta, .001)))
	shake = maxf(shake, float(o.stroke) * float(o.stroke) * .25 if held and float(o.stroke) > before else 0.0)
	pump_oil(o, delta)
	if float(o.stroke) < .1:
		o.armed = true
	if float(o.stroke) > .9 and bool(o.armed):
		o.armed = false
		o.k = float(o.k) + (.5 if rig else .25)
		# The ram bottoms out and the whole charge goes through the pipe at once.
		o.spark = 1.0
		kick = 1.0
		shake = 1.0
		flash = maxf(flash, .5)
		game.audio.mech("oil_gush", 5.0)
		game.audio.mech("lever_thunk", 3.0, .55)
		if rig:
			field.punch = maxf(field.punch, .35)
			field.trauma = minf(.8, field.trauma + .25)
		if float(o.k) >= .99:
			o.k = 1.0
			job_done()

func pump_oil(o: Dictionary, delta: float) -> void:
	# The oil comes up the tank with the stroke itself, and heaves as it comes.
	var rise: float = float(o.stroke) * (.5 if rig else .25) if bool(o.armed) else 0.0
	o.deep = move_toward(float(o.deep), minf(1.0, float(o.k) + rise), delta * 3.2)
	o.spark = maxf(0.0, float(o.spark) - delta * 1.6)

func run_vent(delta: float) -> void:
	# Hold it open: pressure bleeds away. Let go with the needle in the band.
	var o: Dictionary = op()
	if held or auto:
		o.k = minf(1.0, float(o.k) + delta * .62)
		gear_amount = .35
		if auto and float(o.k) >= .8:
			job_done()
		elif float(o.k) >= 1.0:
			held = false
			o.k = 0.0
			game.audio.mech("lever_slip", -4.0)

func run_flywheel(delta: float) -> void:
	# Fling it round: it keeps what you gave it, and loses it slowly.
	var o: Dictionary = op()
	if auto:
		o.vel = float(o.vel) + delta * 22.0
	o.turn = float(o.turn) + float(o.vel) * float(o.way) * delta
	o.vel = maxf(0.0, float(o.vel) - delta * 2.6)
	o.k = clampf(float(o.vel) / 16.0, 0.0, 1.0)
	spin_amount = float(o.k)
	if float(o.k) >= 1.0:
		job_done()

# The bleed: three chambers under pressure, a plug in each, and the hand draws them one at a time.
# A plug comes up stiff over its ratchet, heavier all the way, and the pawl keeps what was won; at
# the top it lets go, the chamber blows, and with all three open the whole thing roars.

func bleed_at(o: Dictionary, j: int) -> Vector2:
	return Vector2(o.at) + Vector2(o.out) * (j - 1) * BLEED_GAP - Vector2(o.along) * BLEED_AT

func bleed_tip(o: Dictionary, j: int) -> Vector2:
	# Straining, it trembles: the nearer it is to going, the harder.
	var drawn: float = float(o.push[j])
	return bleed_at(o, j) + Vector2(o.along) * (40.0 + drawn * BLEED_RISE) + Vector2(o.out) * sin(clock * 70.0) * drawn * drawn * 6.0

func bleed_under(point: Vector2) -> int:
	var o: Dictionary = op()
	var best: int = -1
	var near: float = 120.0
	for j in range(3):
		var off: float = point.distance_to(bleed_tip(o, j))
		if not bool(o.wanted[j]) and off < near:
			near = off
			best = j
	return best

func bleed_age(o: Dictionary, delta: float) -> void:
	var open: float = 0.0
	for j in range(3):
		if bool(o.wanted[j]):
			o.gone[j] = float(o.gone[j]) + delta
			open += 1.0
		else:
			open += float(o.push[j]) * .15  # it hisses round a plug on its way out
	jet_amount = open / 3.0

func run_bleed(delta: float) -> void:
	var o: Dictionary = op()
	bleed_age(o, delta)
	var out: int = 0
	for j in range(3):
		out += 1 if bool(o.wanted[j]) else 0
	if out >= 3:
		o.k = minf(1.0, float(o.k) + delta / BLEED_BLOW)
		if float(o.k) >= 1.0:
			job_done()
		return
	var j: int = pushing if held else (o.wanted.find(false) if auto else -1)
	if j < 0:
		return
	var before: float = o.push[j]
	var to_notch: float = absf(before * BLEED_NOTCHES - roundf(before * BLEED_NOTCHES))
	var bite: float = lerpf(.55, 1.0, smoothstep(0.0, .12, to_notch))
	var drawn: float = before
	if want > before and not auto:
		drawn = move_toward(before, want, BLEED_FOLLOW * bite * delta)  # the hand leads, right on it
	else:
		drawn = minf(1.0, before + BLEED_CREEP * delta)
	o.push[j] = drawn
	if floori(before * BLEED_NOTCHES) != floori(drawn * BLEED_NOTCHES):
		kick = 1.0
		shake = maxf(shake, .2 + drawn * .4)
		game.audio.mech("lever_notch", -5.0 + drawn * 5.0, 1.0 - drawn * .2)
	if drawn >= 1.0:
		o.wanted[j] = true
		held = false
		pushing = -1
		kick = 1.0
		shake = 1.0
		flash = maxf(flash, .45)
		game.audio.mech("bleed_pop", 2.0)
		game.audio.mech("lever_thunk", -2.0, 1.3)

# The plot: laid like a heavy gun. Two sliders set where it is to go, a whole number on each, and the
# point goes there by itself: slow to start, heavy once it is moving, and stopped dead on the number
# by the brakes. Set on the mark and stopped, it locks.

func coord_point(o: Dictionary, at: Vector2) -> Vector2:
	return Vector2(o.at) + COORD_AT + at * COORD_CELL

func coord_foot(o: Dictionary, axis: int) -> Vector2:
	return Vector2(o.at) + (COORD_X if axis == 0 else COORD_Y)

func coord_head(o: Dictionary, axis: int) -> Vector2:
	var way: Vector2 = Vector2.RIGHT if axis == 0 else Vector2.DOWN
	return coord_foot(o, axis) + way * float(o.knob_want[axis]) * COORD_CELL

func coord_set(o: Dictionary, axis: int) -> bool:
	# This slider is on the mark's number.
	return float(o.knob[axis]) == float(o.home[axis])

func coord_settle(o: Dictionary, delta: float) -> void:
	# A slider's heavy head lands on its detent with a bounce, and the stop's shock dies away.
	var pull: Vector2 = (Vector2(o.knob) - Vector2(o.knob_want)) * 520.0 - Vector2(o.head_v) * 24.0
	o.head_v = Vector2(o.head_v) + pull * delta
	o.knob_want = Vector2(o.knob_want) + Vector2(o.head_v) * delta
	o.spark = maxf(0.0, float(o.spark) - delta * 3.0)
	o.whip = float(o.whip) + delta

func run_coord(delta: float) -> void:
	var o: Dictionary = op()
	coord_settle(o, delta)
	if auto and Vector2(o.knob) != Vector2(o.home):
		o.knob = o.home  # E sets both sliders to the mark itself, or the lock below never sees them on the number
	var aim: Vector2 = o.home if auto else o.knob
	var at: Vector2 = o.hand
	var speed: Vector2 = o.hand_v
	if bool(o.cut):
		o.k = minf(1.0, float(o.k) + delta / COORD_LOCK)
		if float(o.k) >= 1.0:
			job_done()
		return
	var left: float = at.distance_to(aim)
	var pace: float = speed.length()
	if pace > 0.0 or left > 0.0:
		var braking: bool = left <= pace * pace / (2.0 * COORD_BRAKE) + .01
		if braking:
			pace = maxf(0.0, pace - COORD_BRAKE * delta)
			speed = speed.normalized() * pace
		else:
			speed = speed.move_toward((aim - at).normalized() * COORD_TOP, COORD_PUSH * delta)
		var was: Vector2 = at
		at += speed * delta
		if floori(was.x) != floori(at.x) or floori(was.y) != floori(at.y):
			game.audio.mech("code_key", -10.0, .9)  # the counters roll over
		if braking and (pace <= 0.0 or at.distance_to(aim) <= .02):
			# On the number, all that weight stopped at once.
			o.lid = 0.0
			o.gear = speed
			at = aim
			speed = Vector2.ZERO
			o.spark = 1.0
			o.whip = 0.0
			kick = 1.0
			shake = 1.0
			flash = maxf(flash, .35)
			game.audio.mech("lever_thunk", 3.0, .7)
			game.audio.mech("lever_slip", 2.0, .8)
	var trail: Array = o.trail
	trail.append(at)
	if trail.size() > COORD_TRAIL:
		trail.pop_front()
	o.hand = at
	o.hand_v = speed
	spin_amount = speed.length() / COORD_TOP
	if coord_set(o, 0) and coord_set(o, 1) and speed == Vector2.ZERO and at == Vector2(o.home):
		o.cut = true
		held = false
		clunk()

# The one-way slider: hauled down it drives the disc, heavy, tooth by tooth; it comes back up free
# over a ratchet with nothing on it at all. The faster the disc runs, the lighter the stroke and the
# more it gives, so it runs away.

func run_slide(delta: float) -> void:
	var o: Dictionary = op()
	var before: float = o.stroke
	var goal: float = float(o.stroke_want) if held else 0.0
	if auto:
		goal = pingpong(step_clock * 3.0, 1.0)
	var vel: float = o.vel
	var load: float = lerpf(SLIDE_HEAVY, SLIDE_LIGHT, clampf(vel / SLIDE_TOP, 0.0, 1.0))
	var stroke: float = move_toward(before, goal, delta * (load if goal > before else SLIDE_FREE))
	var moved: float = stroke - before
	if moved > 0.0 and (held or auto):
		vel += moved * SLIDE_GAIN * (1.0 + vel / SLIDE_BUILD)
		if floori(before * SLIDE_TEETH) != floori(stroke * SLIDE_TEETH):
			kick = 1.0
			shake = maxf(shake, .25)
			game.audio.mech("lever_notch", -4.0, .85 + vel * .025)
		if not bool(o.yanked):
			o.yanked = true
			game.audio.mech("cord_pull", -2.0 + vel * .2, .9 + vel * .03)
	elif moved <= 0.0:
		o.yanked = false
		if floori(before * 6.0) != floori(stroke * 6.0):
			game.audio.mech("code_key", -9.0, 1.2)
	vel = maxf(0.0, vel - delta * 1.2)
	o.stroke = stroke
	o.vel = vel
	o.turn = float(o.turn) + vel * delta
	o.k = clampf(vel / SLIDE_TOP, 0.0, 1.0)
	spin_amount = float(o.k)
	shake = maxf(shake, float(o.k) * float(o.k) * .3)
	if float(o.k) >= 1.0:
		job_done()

# The catapult: the droplet on its cradle, drawn back against two bands that get heavier all the way.
# Let go well drawn and it is gone, straight out of the machine.

func run_sling(delta: float) -> void:
	var o: Dictionary = op()
	var k: float = o.k
	if bool(o.cut):
		o.whip = float(o.whip) + delta
		o.k = maxf(0.0, k - delta * 14.0)
		if float(o.whip) >= SLING_FLY:
			job_done()
		return
	if auto:
		want = 1.0
	if held or auto:
		var before: float = k
		k = move_toward(k, want, delta * lerpf(3.4, 1.2, k))
		if floori(before * SLING_NOTCHES) != floori(k * SLING_NOTCHES) and k > before:
			kick = 1.0
			shake = maxf(shake, k * .4)
			game.audio.mech("lever_notch", -5.0 + k * 5.0, .8 + k * .3)
		gear_amount = absf(k - before) / maxf(delta, .001) * .4
		o.k = k
		if auto and k >= 1.0:
			loose()
	else:
		o.k = maxf(0.0, k - delta * 6.0)

func loose() -> void:
	var o: Dictionary = op()
	o.hand = sling_seat(o)
	o.cut = true
	held = false
	flash = maxf(flash, .8)
	shake = 1.0
	kick = 1.0
	game.audio.mech("sling_whip", 4.0)
	game.audio.mech("lever_slip", 2.0, .7)

func run_clutch(delta: float) -> void:
	# Hold it in and the slow gear runs up. Let go when the two turn together.
	var o: Dictionary = op()
	o.turn = float(o.turn) + delta * 7.0
	o.vel = float(o.vel) + delta * 7.0 * float(o.k)
	if held or auto:
		o.k = minf(1.5, float(o.k) + delta * .8)
		if auto and float(o.k) >= 1.0:
			job_done()
	else:
		o.k = maxf(0.0, float(o.k) - delta * .5)
	gear_amount = minf(1.0, float(o.k))

func run_keys(delta: float) -> void:
	# Both keys at once: a key turned on its own springs slowly back.
	var o: Dictionary = op()
	var both: bool = true
	for j in range(2):
		if auto:
			o.push[j] = 1.0
		o.push[j] = maxf(0.0, float(o.push[j]) - delta * .66)
		o.wanted[j] = float(o.push[j]) > 0.0
		both = both and bool(o.wanted[j])
	if both:
		o.k = 1.0
		job_done()

func run_ignite(delta: float) -> void:
	# Three strikes, each timed to the ring closing on the plug.
	var o: Dictionary = op()
	o.ring = float(o.ring) - delta * .9
	if float(o.ring) <= 0.0:
		o.ring = 1.0
		if auto:
			strike(o)

func strike(o: Dictionary) -> void:
	o.ring = 1.0
	o.k = float(o.k) + (1.0 if rig else 1.0 / 3.0)
	power_goal = minf(.7, power_goal + .15)
	clunk()
	game.audio.mech("code_key", 2.0, .8)
	if float(o.k) >= .99:
		o.k = 1.0
		job_done()

func run_plug(delta: float) -> void:
	var o: Dictionary = op()
	var socket: Vector2 = Vector2(o.at) + Vector2(o.along) * PLUG_SPAN * .5
	var goal: Vector2 = plug_at
	if held:
		goal = mouse
	elif auto:
		goal = socket
	else:
		goal = o.home
	var before: Vector2 = plug_at
	plug_at = plug_at.move_toward(goal, delta * (900.0 if auto else 1500.0) * (1.0 if auto or held else .4))
	gear_amount = minf(1.0, before.distance_to(plug_at) / maxf(delta, .001) / 1200.0)
	o.k = clampf(1.0 - plug_at.distance_to(socket) / PLUG_SPAN, 0.0, 1.0)
	if plug_at.distance_to(socket) <= 48.0:
		plug_at = socket
		o.k = 1.0
		game.audio.mech("plug_in", 3.0)
		job_done()

func run_haul(delta: float) -> void:
	var o: Dictionary = op()
	var type: String = kind()
	var k: float = float(o.k)
	if held and k >= SEAT_AT:
		held = false
		seat = .8
	var torn: bool = type == "seal"  # what is torn stays torn
	var notches: int = int(NOTCHES[type])
	var before: float = k
	if seat > 0.0 or auto:
		seat = maxf(seat, .9) + delta * (3.5 if auto else 8.0)
		k = minf(1.0, k + seat * delta)
	else:
		var goal: float = want if held else (k if torn else 0.0)
		var to_notch: float = absf(k * notches - roundf(k * notches))
		var drag_on: float = lerpf(.3, 1.0, smoothstep(0.0, .18, to_notch)) if held else 1.0
		var back: float = 0.0 if torn else (3.0 if type == "cord" else 1.4)
		k = clampf(k + clampf((goal - k) * 10.0, -back, float(HAUL[type])) * drag_on * delta, 0.0, 1.0)
	o.k = k
	gear_amount = minf(1.0, absf(k - before) / maxf(delta, .001))
	if floori(before * notches) != floori(k * notches) and k < 1.0:
		kick = 1.0
		if type == "seal":
			game.audio.mech("seal_tear", 2.0, randf_range(.9, 1.15))
		elif type == "slow":
			game.audio.mech("lever_notch", -1.0, 1.25 - k * .6)  # light running out of it
		else:
			game.audio.mech("lever_notch", -2.0 if k > before else -8.0)
		shake = maxf(shake, .2)
	if k >= 1.0:
		job_done()

func job_done() -> void:
	flash = 1.0
	shake = 1.0
	op().done = true
	game.audio.mech("lever_thunk", 1.0)
	power_goal = .07 * (step + 1)
	if rig:
		held = false
		phase = "rig_done"
		return
	next_job()

func handle_at(index: int = -1) -> Vector2:
	var o: Dictionary = op() if index < 0 else ops[index]
	if o.is_empty():
		return Vector2(-99999.0, 0.0)
	var k: float = float(o.k)
	match str(o.type):
		"lever":
			return lever_quad.position + (Art.at(k) * lever_quad.scale).rotated(lever_quad.rotation)
		"wheel":
			return Vector2(o.at) + Vector2.from_angle(-PI * .5 + k * TAU) * 72.0
		"throttle", "slow":
			var run: float = SLOW_RUN if str(o.type) == "slow" else STROKE
			return gate_quad.position + Vector2(0.0, lerpf(run, -run, k)).rotated(gate_quad.rotation)
		"seal":
			return Vector2(o.at) + Vector2(o.out) * lerpf(-SEAL_SPAN, SEAL_SPAN, k)
		"launch":
			return key_grip(o) if float(o.lid) < 1.0 else Vector2(o.at)
		"cord":
			return o.hand
		"hammer":
			return hammer_at(o)
		"wrench":
			return wrench_end(o)
		"timing":
			return timing_grip(o) if absf(wrapf(float(o.turn), -PI, PI)) <= TIMING_GAP else timing_hole(o)
		"cover":
			return cover_end(o) if float(o.lid) < 1.0 else Vector2(o.at)
		"gearbox":
			return clutch_at(o) if int(o.shift) != 1 else knob_at(o)
		"knife":
			return knife_hinge(o) + knife_way(o, k) * KNIFE_GRIP
		"plug":
			return plug_at
		"button":
			for j in range(int(o.buttons)):
				if not bool(o.wanted[j]):
					return button_at(o, j)
		"keys":
			for j in range(int(o.buttons)):
				if not bool(o.wanted[j]):
					return key_tip(o, j)
		"pump":
			return Vector2(o.at) + Vector2(o.along) * lerpf(RAM_RUN, 0.0, float(o.stroke))
		"pin":
			return Vector2(o.at) + Vector2(o.along) * (64.0 + k * 150.0)
		"clutch":
			return Vector2(o.at) - Vector2(o.out) * 120.0
		"bleed":
			for j in range(3):
				if not bool(o.wanted[j]):
					return bleed_tip(o, j)
		"coord":
			return coord_head(o, 1 if grip == "y" else 0)
		"slide":
			return Vector2(o.at) + Vector2(SLIDE_X, lerpf(-SLIDE_RUN, SLIDE_RUN, float(o.stroke)))
		"sling":
			return sling_seat(o) + Vector2(o.out) * 44.0
	return Vector2(o.at)

func sling_seat(o: Dictionary) -> Vector2:
	return Vector2(o.at) + Vector2(o.out) * lerpf(-60.0, SLING_PULL - 60.0, float(o.k))

func button_at(o: Dictionary, j: int) -> Vector2:
	return Vector2(o.at) + Vector2(o.along) * (j - (int(o.buttons) - 1) * .5) * 124.0

func key_tip(o: Dictionary, j: int) -> Vector2:
	var closed: Vector2 = -Vector2(o.out)
	return button_at(o, j) + closed.rotated(float(o.push[j]) * 2.0) * 76.0

func over_handle(point: Vector2) -> bool:
	match kind():
		"wheel":
			return point.distance_to(op().at) <= 130.0
		"throttle", "slow":
			var q: Vector2 = (point - gate_quad.position).rotated(-gate_quad.rotation) - Vector2(0.0, lerpf(gate_run(), -gate_run(), float(op().k)))
			return absf(q.x) <= 80.0 * grip_slack() and absf(q.y) <= 40.0 * grip_slack()
		"launch":
			if float(op().lid) < 1.0:
				return point.distance_to(key_at(op())) <= 130.0
		"button":
			return button_under(point) >= 0
		"keys":
			for j in range(int(op().buttons)):
				if not bool(op().wanted[j]) and point.distance_to(key_tip(op(), j)) <= 56.0:
					return true
			return false
		"flywheel":
			return point.distance_to(op().at) <= 130.0 * grip_slack()
		"bleed":
			return bleed_under(point) >= 0
		"coord":
			return minf(point.distance_to(coord_head(op(), 0)), point.distance_to(coord_head(op(), 1))) <= 110.0
		"slide", "sling":
			return point.distance_to(op().at) <= 420.0  # it answers from anywhere on the panel
		"gearbox":
			return point.distance_to(clutch_at(op())) <= 66.0 or point.distance_to(knob_at(op())) <= 66.0
		"hammer":
			return point.distance_to(hammer_at(op())) <= 90.0 * grip_slack()
		"wrench":
			return point.distance_to(wrench_end(op())) <= 66.0 or point.distance_to(wrench_bolt(op())) <= 56.0
		"timing":
			return point.distance_to(op().at) <= 130.0 or point.distance_to(timing_grip(op())) <= 66.0
	return point.distance_to(handle_at()) <= 66.0 * grip_slack()

func grip_slack() -> float:
	return RIG_GRIP if rig else 1.0

func button_under(point: Vector2) -> int:
	for j in range(int(op().buttons)):
		if not bool(op().wanted[j]) and point.distance_to(button_at(op(), j)) <= BUTTON_R + 12.0:
			return j
	return -1

func press(screen: Vector2) -> void:
	var point: Vector2 = to_local(screen)
	mouse = point
	if phase != "work" or auto or seat > 0.0:
		return
	if kind() == "button":
		pushing = button_under(point)
		held = pushing >= 0
		if held:
			game.audio.mech("code_key", 2.0, .7)
		return
	if kind() == "bleed":
		pushing = bleed_under(point)
		held = pushing >= 0
		if held:
			want = float(op().push[pushing])
			wheel_from = want
			grab_at = point
			game.audio.mech("code_key", 2.0, .7)
		return
	if kind() == "keys":
		for j in range(2):
			if point.distance_to(key_tip(op(), j)) <= 56.0:
				op().push[j] = 1.0
				clunk()
		return
	if kind() == "ignite":
		if over_handle(point):
			if absf(float(op().ring) - .22) <= .13:
				strike(op())
			else:
				game.audio.mech("lever_slip", -8.0)
		return
	if kind() == "hammer" and float(op().lift_v) > .5 and float(op().lift) > .25:
		return  # falling: nothing stops it now
	if over_handle(point):
		held = true
		if rig:
			game.audio.mech("latch_click", -2.0)
		want = float(op().k)
		wheel_from = (point - Vector2(op().at)).angle()
		if kind() == "hammer":
			want = float(op().lift)
		elif kind() == "cover":
			want = float(op().lid)
		elif kind() == "launch":
			want = float(op().lid)
			wheel_from = (point - key_at(op())).angle()
		elif kind() == "timing":
			grip = "pin" if point.distance_to(timing_grip(op())) <= 66.0 else "wheel"
			want = float(op().pin)
		elif kind() == "coord":
			grip = "x" if point.distance_to(coord_head(op(), 0)) <= point.distance_to(coord_head(op(), 1)) else "y"
		elif kind() == "sling":
			grab_at = point
			want = float(op().k)
		if kind() == "gearbox":
			var o: Dictionary = op()
			grip = "clutch" if point.distance_to(clutch_at(o)) <= point.distance_to(knob_at(o)) else "shift"
			o.clutch_want = o.clutch
			o.knob_want = o.knob

func drag(screen: Vector2) -> void:
	if phase == "":
		return
	var point: Vector2 = to_local(screen)
	mouse = point
	if not held:
		return
	var o: Dictionary = op()
	match kind():
		"lever":
			want = Art.travel(((point - lever_quad.position).rotated(-lever_quad.rotation)) / lever_quad.scale)
		"wheel":
			var a: float = (point - Vector2(o.at)).angle()
			want = clampf(want + wrapf(a - wheel_from, -PI, PI) / TAU, 0.0, 1.0)
			wheel_from = a
		"throttle", "slow":
			var y: float = (point - gate_quad.position).rotated(-gate_quad.rotation).y
			want = clampf((gate_run() - y) / (gate_run() * 2.0), 0.0, 1.0)
		"seal":
			want = clampf(((point - Vector2(o.at)).dot(o.out) + SEAL_SPAN) / (SEAL_SPAN * 2.0), 0.0, 1.0)
		"launch":
			var a: float = (point - key_at(o)).angle()
			want = clampf(want + wrapf(a - wheel_from, -PI, PI) / KEY_TURN, 0.0, 1.0)
			wheel_from = a
		"gearbox":
			if grip == "clutch":
				o.clutch_want = clampf((point.y - Vector2(o.at).y + 130.0) / 240.0, 0.0, 1.0)
			else:
				o.knob_want = point - gate_at(o)
		"hammer":
			var from_pivot: Vector2 = point - hammer_pivot(o)
			want = clampf(atan2(from_pivot.dot(o.out), from_pivot.dot(-Vector2(o.along))), 0.0, HAMMER_TOP)
		"cover":
			want = clampf(((point - cover_hinge(o)).dot(o.out) + 170.0) / 256.0, 0.0, 1.0)
		"timing":
			if grip == "pin":
				want = clampf((396.0 - (point - Vector2(o.at)).dot(o.out)) / (300.0 - TIMING_R), 0.0, 1.0)
		"coord":
			var axis: int = 0 if grip == "x" else 1
			var chosen: Vector2 = o.knob
			var number: float = clampf(roundf(((point - Vector2(o.at) - COORD_AT) / COORD_CELL)[axis]), -COORD_SPAN, COORD_SPAN) + 0.0
			if number != chosen[axis]:
				chosen[axis] = number
				o.knob = chosen
				# Each number is a heavy detent, and the right one drops home harder.
				kick = 1.0
				shake = maxf(shake, .35)
				game.audio.mech("lever_notch", 1.0, 1.0 + number * .03)
				if coord_set(o, axis):
					flash = maxf(flash, .25)
					game.audio.mech("lever_thunk", 1.0, 1.15)
		"bleed":
			want = clampf(wheel_from + (point - grab_at).dot(o.along) / BLEED_RISE, 0.0, 1.0)
		"slide":
			o.stroke_want = clampf((point.y - Vector2(o.at).y + SLIDE_RUN) / (SLIDE_RUN * 2.0), 0.0, 1.0)
		"sling":
			want = clampf((point - grab_at).dot(o.out) / SLING_PULL, 0.0, 1.0)
		"pump":
			o.stroke_want = clampf(1.0 - (point - Vector2(o.at)).dot(o.along) / RAM_RUN, 0.0, 1.0)
		"pin":
			want = clampf(((point - Vector2(o.at)).dot(o.along) - 64.0) / 150.0, 0.0, 1.0)
		"flywheel":
			var a: float = (point - Vector2(o.at)).angle()
			var moved: float = wrapf(a - wheel_from, -PI, PI)
			wheel_from = a
			o.turn = float(o.turn) + moved
			if float(o.vel) < 1.0 and moved != 0.0:
				o.way = signf(moved)  # it runs the way it was flung, either way round
			o.vel = clampf(float(o.vel) + moved * float(o.way) * (3.0 if rig else 1.6), 0.0, 20.0)
		"knife":
			var from_hinge: Vector2 = point - knife_hinge(o)
			want = clampf(1.0 - atan2(from_hinge.dot(knife_side(o)), from_hinge.y) / KNIFE_OPEN, 0.0, 1.0)
			if want >= KNIFE_HOME:
				want = 1.0  # the hand is at the bottom: it goes the rest of the way

func release() -> void:
	if held:
		held = false
		var k: float = float(op().get("k", 0.0))
		if kind() == "vent" and k >= .68 and k <= .9:
			job_done()
		elif kind() == "clutch" and k >= .84 and k <= 1.16:
			job_done()
		elif kind() == "sling" and k >= SLING_READY:
			loose()
		elif not kind() in ["plug", "flywheel", "pump", "button", "hammer", "wrench", "timing", "cover", "launch", "seal", "bleed", "cord", "coord", "slide", "sling"]:
			game.audio.mech("lever_slip", -6.0)

func hand_it_over() -> void:
	# E: the machine does this job itself.
	if phase == "work" and seat <= 0.0:
		held = false
		auto = true
		step_clock = 0.0

func hovering() -> bool:
	return phase == "work" and (held or over_handle(mouse))

func hover_point() -> Vector2:
	return to_global(handle_at())

# --- what it looks like ---

func put(a: Vector4, b: Vector4) -> void:
	if pa.size() < 96:
		pa.append(a)
		pb.append(b)

func circle(kind_id: int, at: Vector2, r: float, teeth: float, turn: float, lit: float, depth: float, speed: float = 0.0) -> void:
	# Teeth too fast for the frame rate blur out (sent in the fraction of the tooth count), or they
	# strobe and look stopped.
	var blur: float = clampf((absf(speed) * teeth / TAU - 14.0) / 16.0, 0.0, .98)
	put(Vector4(at.x, at.y, r, teeth + blur), Vector4(turn, kind_id, lit, depth))

func rod(from: Vector2, to: Vector2, width: float, lit: float, depth: float) -> void:
	put(Vector4(from.x, from.y, to.x, to.y), Vector4(width, 6, lit, depth))

func block(from: Vector2, to: Vector2, half_width: float, lit: float, depth: float) -> void:
	put(Vector4(from.x, from.y, to.x, to.y), Vector4(half_width, 9, lit, depth))

func belt(from: Vector2, to: Vector2, run: float, lit: float, depth: float) -> void:
	put(Vector4(from.x, from.y, to.x, to.y), Vector4(run, 7, lit, depth))

func strut(from: Vector2, to: Vector2) -> void:
	put(Vector4(from.x, from.y, to.x, to.y), Vector4(0.0, 8, 0.0, .6))

func engine() -> void:
	# The heart: a radial engine. Every piston is on the one crank, and the crank is what you start.
	circle(3, Vector2.ZERO, 356.0, 96.0, -crank * .04, 0.0, .6)
	circle(1, Vector2.ZERO, 330.0, 96.0, crank * .1, 0.0, .8, crank_rate * .1)
	if cylinders >= 7:
		circle(2, Vector2.ZERO, 300.0, float(cylinders) + 8.0, -crank * .3, 0.0, .7)
	var pin: Vector2 = Vector2.from_angle(crank) * THROW
	# Rods first, so they run up inside the open throats of the cylinders laid over them.
	for i in range(cylinders):
		var a: float = TAU * i / cylinders - PI * .5
		var way: Vector2 = Vector2.from_angle(a)
		var ride: float = sin(crank - a + PI * .5) * THROW
		rod(pin, way * (REACH + ride), 11.0, 0.0, 1.0)
	for i in range(cylinders):
		var a: float = TAU * i / cylinders - PI * .5
		var way: Vector2 = Vector2.from_angle(a)
		put(Vector4(way.x * REACH, way.y * REACH, BARREL, a), Vector4(crank - a + PI * .5, 4, 0.0, 1.0))
	circle(0, Vector2.ZERO, 8.0 * 9.0, 8.0, crank, 0.0, 1.0, crank_rate)
	circle(5, pin, 26.0, 0.0, crank, minf(1.0, power * 4.0), 1.0)

func links() -> void:
	# Every control sits on a strut out of the engine's frame, drives it by a pair of belts, and
	# waits on a locking pin off the ring main until the job before it has run.
	for i in range(ops.size()):
		var o: Dictionary = ops[i]
		var at: Vector2 = o.at
		var ran: bool = bool(o.done)
		strut(Vector2(o.out) * 330.0, on_main(float(o.angle)))

func drives() -> void:
	for i in range(ops.size()):
		var o: Dictionary = ops[i]
		var ran: bool = bool(o.done) or (str(o.type) == "cord" and float(o.vel) > 0.0)
		var out: Vector2 = o.out
		var side: Vector2 = o.along
		var pulley: Vector2 = Vector2(o.at) - out * 196.0
		var inner: Vector2 = out * 300.0
		var run: float = belts * (1.0 if ran else 0.0)
		var lit: float = .7 if ran else 0.0
		belt(pulley + side * 50.0, inner + side * 42.0, run, lit, .9)
		belt(inner - side * 42.0, pulley - side * 50.0, run, lit, .9)
		circle(0, pulley, 6.0 * 9.0, 6.0, (crank if ran else 0.0) * 1.8, .3 if ran else 0.0, 1.0, crank_rate * 1.8 if ran else 0.0)
		circle(0, inner, 5.0 * 9.0, 5.0, -(crank if ran else 0.0) * 2.2, .3 if ran else 0.0, 1.0, crank_rate * 2.2 if ran else 0.0)
		if i > 0:
			# The locking pin: shot across the control until the job before has drawn it back.
			var was_free: bool = bool(ops[i - 1].done)
			rod(Vector2(o.at), Vector2(o.at) - out * (58.0 if was_free else 132.0), 9.0, 1.0 if was_free else 0.0, 1.0)

func controls() -> void:
	for i in range(ops.size()):
		var o: Dictionary = ops[i]
		var on: bool = i == step and phase == "work"
		var glow: float = (.55 + .45 * heat) if on else (.0 if not bool(o.done) else .5)
		var depth: float = 1.0 if on or bool(o.done) else .55
		var at: Vector2 = o.at
		var k: float = float(o.k)
		match str(o.type):
			"wheel":
				circle(0, at, 12.0 * 9.0, 12.0, k * TAU + (crank * .2 if bool(o.done) else 0.0), glow, depth)
				circle(5, handle_at(i), 26.0, 0.0, k * TAU, glow, 1.0)
			"cord":
				var handle: Vector2 = o.hand
				var exit: Vector2 = rope_exit(o)
				circle(0, at, 11.0 * 9.0, 11.0, float(o.turn), glow, depth, float(o.vel))
				circle(3, exit, 18.0, 8.0, 0.0, 0.0, 1.0)
				# Slack rope hangs; taut rope runs dead straight.
				var slack: float = clampf(1.0 - float(o.rope) / ROPE_SLACK, 0.0, 1.0)
				var last: Vector2 = exit
				for s in range(1, 9):
					var u: float = s / 8.0
					var p: Vector2 = exit.lerp(handle, u) + Vector2(0.0, sin(u * PI) * 70.0 * slack)
					rod(last, p, -3.5, 1.0 if bool(o.taut) else 0.0, 1.0)
					last = p
				circle(5, handle, 30.0, 0.0, 0.0, glow, 1.0)
				gauge(at - Vector2(o.out) * 165.0, k, Vector2(.85, 1.0), on, depth)
			"gearbox":
				var stage_now: int = o.shift
				# The clutch: a pedal arm, and the two plates it holds apart.
				var pedal: Vector2 = clutch_at(o)
				var post: Vector2 = at + Vector2(-210.0, -160.0)
				rod(post, pedal, 11.0, glow if stage_now != 1 else 0.0, depth)
				circle(5, pedal, 28.0, 0.0, 0.0, glow if stage_now != 1 else 0.0, 1.0)
				var plate: float = float(o.clutch) * 26.0
				circle(0, at + Vector2(-96.0 - plate, 150.0), 6.0 * 9.0, 6.0, crank, 0.0, depth)
				circle(0, at + Vector2(-96.0 + 108.0 + plate, 150.0), 6.0 * 9.0, 6.0, crank * (1.0 - float(o.clutch)) * (1.0 if stage_now == 2 else 0.0), 0.0, depth)
				# The H gate on its own plate, clear of the belts, with a rod down to the gears it shifts.
				var gate: Vector2 = gate_at(o)
				var pivot: Vector2 = gate + Vector2(0.0, 132.0)
				circle(3, gate, 132.0, 12.0, 0.0, 0.0, depth)
				rod(pivot, at + Vector2(12.0 + plate, 150.0), 8.0, 0.0, depth)
				rod(gate + Vector2(-SHIFT_X, -SHIFT_Y), gate + Vector2(-SHIFT_X, SHIFT_Y), -15.0, 0.0, 1.0)
				rod(gate + Vector2(SHIFT_X, -SHIFT_Y), gate + Vector2(SHIFT_X, SHIFT_Y), -15.0, 0.0, 1.0)
				rod(gate + Vector2(-SHIFT_X, 0.0), gate + Vector2(SHIFT_X, 0.0), -15.0, 0.0, 1.0)
				circle(3, gate + Vector2(o.gear), 24.0, 12.0, 0.0, 1.0 if stage_now == 1 else 0.0, 1.0)
				rod(pivot, knob_at(o), 8.0, glow if stage_now == 1 else 0.0, 1.0)
				circle(5, knob_at(o), 28.0, 0.0, 0.0, glow if stage_now == 1 else 0.0, 1.0)
			"hammer":
				var head: Vector2 = hammer_at(o)
				var pivot: Vector2 = hammer_pivot(o)
				var swing_way: Vector2 = hammer_way(o, float(o.lift)).orthogonal()
				var wedge: Vector2 = at - Vector2(o.out) * k * WEDGE_RUN
				var side: Vector2 = Vector2(o.along) * 30.0
				rod(at + side, at + side - Vector2(o.out) * 128.0, 9.0, 0.0, depth)
				rod(at - side, at - side - Vector2(o.out) * 128.0, 9.0, 0.0, depth)
				block(wedge, wedge - Vector2(o.out) * 120.0, 24.0, 1.0 if bool(o.done) else 0.0, depth)
				circle(3, pivot, 42.0, 12.0, 0.0, 0.0, depth)
				rod(pivot, head, 20.0, glow * .5, depth)
				block(head - swing_way * 62.0, head + swing_way * 62.0, 46.0, 0.0, 1.0)
				circle(5, head, 28.0, 0.0, 0.0, glow, 1.0)
			"wrench":
				block(at - Vector2(o.out) * 130.0, at + Vector2(o.out) * 130.0, 130.0, 0.0, depth)
				for j in range(BOLT_ORDER.size()):
					var which: int = BOLT_ORDER.find(j)
					var tight: bool = which < int(o.bolt)
					var turning: float = float(o.swing) if which == int(o.bolt) else 0.0
					circle(0, bolt_at(o, j), 30.0, 6.0, turning, 1.0 if tight else 0.0, 1.0)
				if int(o.bolt) < BOLT_ORDER.size():
					var bolt: Vector2 = wrench_bolt(o)
					var end: Vector2 = wrench_end(o)
					rod(bolt, end, 15.0, glow * .6, 1.0)
					circle(5, bolt, 20.0, 0.0, float(o.swing), glow, 1.0)
					circle(5, end, 28.0, 0.0, 0.0, glow, 1.0)
				gauge(at + Vector2(o.along) * 226.0, float(o.torque), Vector2(.88, 1.0), on, depth)
			"timing":
				var lined: bool = absf(wrapf(float(o.turn), -PI, PI)) <= TIMING_GAP
				circle(0, at, 13.0 * 9.0, 13.0, float(o.turn), glow * .5, depth, float(o.vel))
				circle(3, timing_hole(o), 24.0, 8.0, 0.0, 1.0 if lined else .35, 1.0)
				circle(3, at + Vector2(o.out) * 196.0, 36.0, 12.0, 0.0, 0.0, depth)
				rod(timing_pin(o), timing_grip(o), 20.0, 1.0 if lined else 0.0, 1.0)
				circle(5, timing_grip(o), 28.0, 0.0, 0.0, glow, 1.0)
			"cover":
				var hinge: Vector2 = cover_hinge(o)
				var end: Vector2 = cover_end(o)
				circle(3, at, 74.0, 12.0, 0.0, 0.0, depth)
				circle(5, at, lerpf(48.0, 36.0, k), 1.0, 0.0, 0.0, .3 + k * .7 if float(o.lid) >= 1.0 else 0.0, 1.0)
				rod(hinge - Vector2(o.along) * 66.0, hinge + Vector2(o.along) * 66.0, 18.0, 0.0, depth)
				if hinge.distance_to(end) > 8.0:
					block(hinge, end, 62.0, 0.0, 1.0)
				circle(5, end, 26.0, 0.0, 0.0, glow if float(o.lid) < 1.0 else 0.0, 1.0)
			"launch":
				# The key turns a crank, and the crank draws the steel shutter off the button.
				var lid: float = o.lid
				var key: Vector2 = key_at(o)
				var way: Vector2 = key_way(o)
				var shutter: Vector2 = at + Vector2(o.along) * lid * SHUTTER_RUN
				circle(3, at, 74.0, 12.0, 0.0, 0.0, depth)
				circle(5, at, lerpf(48.0, 36.0, k), 1.0, 0.0, 0.0, .3 + k * .7 if lid >= 1.0 else 0.0, 1.0)
				rod(at - Vector2(o.out) * 92.0, at - Vector2(o.out) * 92.0 + Vector2(o.along) * (SHUTTER_RUN + 40.0), -6.0, 0.0, depth)
				rod(at + Vector2(o.out) * 92.0, at + Vector2(o.out) * 92.0 + Vector2(o.along) * (SHUTTER_RUN + 40.0), -6.0, 0.0, depth)
				block(shutter - Vector2(o.out) * 88.0, shutter + Vector2(o.out) * 88.0, 62.0, 0.0, 1.0)
				circle(3, key, 66.0, 12.0, lid * KEY_TURN, 0.0, depth)
				rod(key + way * 40.0, shutter + Vector2(o.out) * 88.0, -8.0, glow if lid < 1.0 else 0.0, 1.0)
				rod(key - way * KEY_ARM, key + way * KEY_ARM, 20.0, glow if lid < 1.0 else 0.0, 1.0)
				circle(5, key, 30.0, 0.0, 0.0, glow if lid < 1.0 else 0.0, 1.0)
			"seal":
				# The foil itself is drawn over this (rig_art).
				var run: Vector2 = Vector2(o.out) * (SEAL_SPAN + 28.0)
				block(at - run, at + run, 54.0, 0.0, depth)
				circle(3, at - run, 16.0, 6.0, 0.0, 0.0, 1.0)
				circle(3, at + run, 16.0, 6.0, 0.0, 0.0, 1.0)
			"knife":
				var hinge: Vector2 = knife_hinge(o)
				var side: Vector2 = knife_side(o)
				var way: Vector2 = knife_way(o, k)
				var lead: Vector2 = -way.orthogonal() * side.x
				var left: Vector2 = at - side * 130.0
				var right: Vector2 = at + side * 64.0
				var strain: float = clampf((float(o.deep) - KNIFE_BITE) / (1.0 - KNIFE_BITE), 0.0, 1.0)
				# The bed the blade closes against, then the cable across it.
				block(hinge - side * 52.0 + Vector2.DOWN * 24.0, hinge - side * 52.0 + Vector2.DOWN * 330.0, 20.0, 0.0, depth)
				if bool(o.cut):
					cable_stub(right, -side, 90.0, float(o.whip), -side.x, depth)
					cable_stub(left, side, 104.0, float(o.whip), side.x, depth)
				else:
					rod(left, right, -12.0, strain * .7 if on else 0.0, depth)
				circle(3, left, 30.0, 8.0, 0.0, 0.0, depth)
				circle(3, right, 30.0, 8.0, 0.0, 0.0, depth)
				block(hinge + way * 26.0, hinge + way * 300.0, 26.0, 0.0, 1.0)
				rod(hinge + way * 40.0 + lead * 24.0, hinge + way * 296.0 + lead * 24.0, -2.5, 1.0 if on else 0.0, 1.0)
				rod(hinge + way * 300.0, hinge + way * KNIFE_GRIP, 12.0, glow * .5, 1.0)
				circle(3, hinge, 44.0, 12.0, 0.0, 0.0, 1.0)
				circle(5, hinge + way * KNIFE_GRIP, 30.0, 0.0, 0.0, glow, 1.0)
			"plug":
				var anchor: Vector2 = at - Vector2(o.along) * (PLUG_SPAN * .5 + 90.0)
				var socket: Vector2 = at + Vector2(o.along) * PLUG_SPAN * .5
				var tip: Vector2 = plug_at if i == step or bool(o.done) else Vector2(o.home)
				if bool(o.done):
					tip = socket
				var last: Vector2 = anchor
				for s in range(1, 7):
					var u: float = s / 6.0
					var p: Vector2 = anchor.lerp(tip, u) + Vector2(0.0, sin(u * PI) * 46.0)
					rod(last, p, -7.0, glow, depth)
					last = p
				circle(0, anchor, 3.0 * 9.0, 6.0, 0.0, 0.0, depth)
				circle(3, socket, 40.0, 12.0, 0.0, 1.0 if on else 0.0, depth)
				circle(5, tip, 26.0, 0.0, 0.0, glow, 1.0)
			"pump":
				var grip: Vector2 = handle_at(i)
				var foot: Vector2 = at - Vector2(o.along) * 190.0
				var mouth: Vector2 = at - Vector2(o.along) * 30.0
				var inlet: Vector2 = at + Vector2(TANK.end.x, 160.0)
				var bar: Vector2 = Vector2(o.out) * 84.0
				rod(Vector2(mouth.x, inlet.y), inlet, 30.0, float(o.spark), depth)
				circle(3, inlet, 34.0, 12.0, 0.0, 0.0, depth)
				rod(grip, foot, 26.0, glow * .4, 1.0)
				block(foot, mouth, 58.0, 0.0, depth)
				circle(3, mouth, 40.0, 12.0, 0.0, 0.0, depth)
				block(grip - bar, grip + bar, 20.0, 0.0, 1.0)
				circle(5, grip, 32.0, 0.0, 0.0, glow, 1.0)
			"pin":
				var grip: Vector2 = handle_at(i)
				circle(3, at, 46.0, 12.0, 0.0, 1.0 if bool(o.done) else 0.0, depth)
				rod(at - Vector2(o.along) * 40.0, grip, 8.0, glow, depth)
				circle(5, grip, 26.0, 0.0, 0.0, glow, 1.0)
			"vent":
				circle(0, at, 7.0 * 9.0, 5.0, k * 9.0, glow, depth)
				circle(5, at, 26.0, 0.0, k * 9.0, glow, 1.0)
				gauge(at - Vector2(o.out) * 130.0, 1.0 - k, Vector2(.1, .32), on, depth)
			"flywheel":
				circle(0, at, 13.0 * 9.0, 13.0, float(o.turn), glow, depth, float(o.vel))
				circle(5, at + Vector2.from_angle(float(o.turn)) * 74.0, 26.0, 0.0, 0.0, glow, 1.0)
				gauge(at - Vector2(o.out) * 170.0, k, Vector2(.85, 1.0), on, depth)
			"bleed":
				var run_x: Vector2 = Vector2(o.out) * (BLEED_GAP + 96.0)
				var manifold: Vector2 = at - Vector2(o.along) * (BLEED_AT + 84.0)
				block(manifold - run_x, manifold + run_x, 22.0, 0.0, depth)
				for j in range(3):
					var pot: Vector2 = bleed_at(o, j)
					block(pot, pot - Vector2(o.along) * 84.0, 56.0, 0.0, depth)
					circle(3, pot, 66.0, 12.0, 0.0, 1.0 if bool(o.wanted[j]) else 0.0, depth)
					if not bool(o.wanted[j]):
						var tip: Vector2 = bleed_tip(o, j)
						var drawn: float = o.push[j]
						var bar: Vector2 = Vector2(o.out) * 54.0
						rod(pot, tip, 20.0, drawn, 1.0)
						block(tip - bar, tip + bar, 14.0, 0.0, 1.0)
						circle(5, tip, 30.0, 0.0, 0.0, glow if j == pushing or not held else 0.0, 1.0)
			"coord":
				# The chart itself is drawn over this (rig_art); here are the sliders.
				for axis in [0, 1]:
					var foot: Vector2 = coord_foot(o, axis)
					var head: Vector2 = coord_head(o, axis)
					var slot: Vector2 = (Vector2.RIGHT if axis == 0 else Vector2.DOWN) * (COORD_SPAN * COORD_CELL + 20.0)
					var across: Vector2 = (Vector2.DOWN if axis == 0 else Vector2.RIGHT) * 46.0
					var lit: float = 1.0 if coord_set(o, axis) else 0.0
					rod(foot - slot, foot + slot, -15.0, lit, 1.0)
					block(head - across, head + across, 25.0, lit * .5, 1.0)
					circle(5, head, 30.0, 0.0, 0.0, glow, 1.0)
			"slide":
				var disc: Vector2 = at + SLIDE_DISC
				var rail: Vector2 = Vector2(0.0, SLIDE_RUN + 30.0)
				var grip: Vector2 = handle_at(i)
				var bar: Vector2 = Vector2(o.out) * 62.0
				circle(0, disc, 16.0 * 9.0, 16.0, float(o.turn), glow, depth, float(o.vel))
				circle(3, disc, 44.0, 12.0, 0.0, 0.0, 1.0)
				circle(5, disc + Vector2.from_angle(float(o.turn)) * 98.0, 22.0, 0.0, 0.0, glow, 1.0)
				rod(at + Vector2(SLIDE_X, 0.0) - rail, at + Vector2(SLIDE_X, 0.0) + rail, -15.0, 0.0, 1.0)
				block(grip - bar, grip + bar, 22.0, 0.0, 1.0)
				circle(5, grip, 30.0, 0.0, 0.0, glow, 1.0)
			"sling":
				var seat: Vector2 = sling_seat(o)
				var fork: Vector2 = at - Vector2(o.out) * 200.0
				var prong: Vector2 = Vector2(o.along) * 118.0
				var run_way: Vector2 = Vector2(o.out) * 250.0
				rod(at - run_way, at + run_way, -13.0, 0.0, depth)
				circle(3, fork + prong, 32.0, 12.0, 0.0, 0.0, depth)
				circle(3, fork - prong, 32.0, 12.0, 0.0, 0.0, depth)
				rod(fork + prong, seat + Vector2(o.along) * 40.0, -7.0, k, 1.0)
				rod(fork - prong, seat - Vector2(o.along) * 40.0, -7.0, k, 1.0)
				block(seat - Vector2(o.along) * 48.0, seat + Vector2(o.along) * 48.0, 15.0, 0.0, 1.0)
				rod(seat, handle_at(i), 14.0, glow * .5, 1.0)
				circle(5, handle_at(i), 30.0, 0.0, 0.0, glow, 1.0)
			"clutch":
				var left: Vector2 = at - Vector2(o.along) * 88.0
				var right: Vector2 = at + Vector2(o.along) * 88.0
				circle(0, left, 9.0 * 9.0, 9.0, float(o.turn), glow, depth)
				circle(0, right, 9.0 * 9.0, 9.0, -float(o.vel), glow, depth)
				rod(handle_at(i), at, 10.0, glow, depth)
				circle(5, handle_at(i), 28.0, 0.0, 0.0, glow, 1.0)
				gauge(at + Vector2(o.out) * 120.0, k / 1.5, Vector2(.56, .77), on, depth)
			"keys":
				for j in range(2):
					var pin: Vector2 = button_at(o, j)
					var tip: Vector2 = pin - Vector2(o.out).rotated(float(o.push[j]) * 1.5) * 60.0
					circle(3, pin, 36.0, 12.0, 0.0, 1.0 if bool(o.wanted[j]) else 0.0, depth)
					rod(pin, tip, 9.0, 1.0 if bool(o.wanted[j]) else 0.0, depth)
					circle(5, key_tip(o, j), 26.0, 0.0, 0.0, glow, 1.0)
			"ignite":
				circle(0, at, 6.0 * 9.0, 8.0, 0.0, glow, depth)
				circle(5, at, 28.0, 0.0, 0.0, glow, 1.0)
			"button":
				var free: float = float(o.k)
				var bar_at: Vector2 = at - Vector2(o.out) * (104.0 + free * 40.0)
				var half: float = (int(o.buttons) - 1) * 56.0 + 66.0
				rod(bar_at - Vector2(o.along) * half, bar_at + Vector2(o.along) * half, 18.0, free, depth)
				for j in range(int(o.buttons)):
					var cap: Vector2 = button_at(o, j)
					var travel: float = float(o.push[j])
					var locked: bool = bool(o.wanted[j])
					var lamp: float = 1.0 if locked else (lerpf(.3 + .4 * heat, 1.0, travel) if on else 0.0)
					rod(cap, cap - Vector2(o.out) * (48.0 + travel * 26.0), 12.0, 1.0 if locked else 0.0, depth)
					circle(3, cap, BUTTON_R + 16.0, 12.0, 0.0, 0.0, depth)
					circle(5, cap, lerpf(BUTTON_R, BUTTON_R * .78, travel), 0.0, 0.0, lamp, 1.0)

func cable_stub(from: Vector2, way: Vector2, length: float, t: float, droop: float, depth: float) -> void:
	# A cut end: it lashes about, then hangs.
	var fade: float = exp(-t * 5.0)
	var bend: float = (1.0 - fade) * 1.1 * droop + fade * sin(t * 20.0) * 1.3
	var last: Vector2 = from
	var heading: Vector2 = way
	for s in range(3):
		heading = heading.rotated(bend * .5)
		var p: Vector2 = last + heading * length / 3.0
		rod(last, p, -12.0, 0.0, depth)
		last = p

func gauge(at: Vector2, k: float, band: Vector2, on: bool, depth: float) -> void:
	# A pressure dial: a collar, its needle, and marks at the band to hit (drawn in draw_marks).
	circle(3, at, 62.0, 12.0, 0.0, 0.0, depth)
	var d: Vector2 = Vector2.from_angle(lerpf(PI * .75, PI * 2.25, clampf(k, 0.0, 1.0)))
	rod(at, at + d * 50.0, -3.0, 1.0 if on else 0.0, 1.0)
	if on:
		dial_at = at
		dial_band = band

func present() -> void:
	heat = move_toward(heat, 1.0 if hovering() else 0.0, .15)
	var now: float = Time.get_ticks_msec() * .001
	pa.clear()
	pb.clear()
	if not rig:
		links()
		engine()
		drives()
	controls()
	mat.set_shader_parameter("a", pa)
	mat.set_shader_parameter("b", pb)
	mat.set_shader_parameter("count", pa.size())
	mat.set_shader_parameter("time", now)
	mat.set_shader_parameter("power", power)
	mat.set_shader_parameter("flash", flash)
	# The work done so far runs round the ring main from the first control to the latest.
	var finished: int = 0
	for o in ops:
		finished += 1 if bool(o.done) else 0
	var first_angle: float = float(ops[0].angle) if not ops.is_empty() else 0.0
	mat.set_shader_parameter("rail", ORBIT)
	mat.set_shader_parameter("rail_lit", Vector3(first_angle / TAU, flip, (float(finished) - .001) / maxf(1.0, float(ops.size())) if finished > 0 else 0.0))
	var place: Vector2 = op().get("at", Vector2.ZERO)
	mat.set_shader_parameter("guide", Vector3(place.x, place.y, 108.0))
	mat.set_shader_parameter("guide_on", 0.0)
	var left: float = maxf(0.0, 1.0 - step_clock / STEP_WAIT)
	for i in range(ops.size()):
		var o: Dictionary = ops[i]
		var on: bool = i == step and phase == "work"
		var k: float = 1.0 if bool(o.done) else float(o.k)
		if str(o.type) == "lever":
			lever_quad.visible = view > .4
			lever_mat.set_shader_parameter("time", now)
			lever_mat.set_shader_parameter("pull", k)
			lever_mat.set_shader_parameter("energy", k)
			lever_mat.set_shader_parameter("reveal", 1.0)
			lever_mat.set_shader_parameter("heat", heat if on else 0.0)
			lever_mat.set_shader_parameter("flash", 0.0)
			lever_mat.set_shader_parameter("kick", kick if on else 0.0)
			lever_mat.set_shader_parameter("guide", 1.0 if on else 0.0)
			lever_mat.set_shader_parameter("wait", left if on and k <= 0.0 else 0.0)
		elif str(o.type) in ["throttle", "slow"]:
			gate_quad.visible = view > .4
			gate_mat.set_shader_parameter("time", now)
			gate_mat.set_shader_parameter("pull", k)
			gate_mat.set_shader_parameter("show", rig_fade)
			gate_mat.set_shader_parameter("heat", heat if on else 0.0)
			gate_mat.set_shader_parameter("flash", flash if phase == "spin" else 0.0)
			gate_mat.set_shader_parameter("left", left if on and k <= 0.0 else 0.0)
	marks.queue_redraw()

# --- the marks: wordless guidance, drawn on the machine over everything ---

func rig_art() -> void:
	# What the shader's parts cannot draw: the foil, and the speed of light falling.
	var o: Dictionary = op()
	var k: float = float(o.k)
	match kind():
		"seal":
			var from: Vector2 = Vector2(o.at) - Vector2(o.out) * SEAL_SPAN
			var to: Vector2 = Vector2(o.at) + Vector2(o.out) * SEAL_SPAN
			var tear: Vector2 = from.lerp(to, k)
			var across: Vector2 = Vector2(o.along) * SEAL_WIDE
			# Under the foil, one dimension: it runs out as far as the tear.
			marks.draw_line(from, tear, Color(field.ACCENT, .3), 16.0, true)
			marks.draw_line(from, tear, Color(1.0, .95, .82), 4.0, true)
			if k < 1.0:
				marks.draw_colored_polygon(PackedVector2Array([tear + across, to + across, to - across, tear - across]), FOIL)
				marks.draw_line(tear + across, to + across, Color(.8, .82, .88, .8), 2.0, true)
				for i in range(1, int(NOTCHES.seal)):
					var at_hole: float = float(i) / int(NOTCHES.seal)
					if at_hole > k:
						var hole: Vector2 = from.lerp(to, at_hole)
						marks.draw_line(hole + across * .72, hole - across * .72, Color(.06, .07, .09, .85), 3.0, true)
			# The torn end, peeled back from the tear; the last of it flies off.
			var gone: float = clampf(float(o.whip) / SEAL_GONE, 0.0, 1.0)
			var tip: Vector2 = tear - Vector2(o.out) * (46.0 + tear.distance_to(from) * .55) + Vector2(o.along) * (30.0 + k * 26.0 + gone * 220.0)
			var flap := Color(FOIL.lerp(Color.WHITE, .22), 1.0 - gone)
			marks.draw_colored_polygon(PackedVector2Array([tear + across, tear - across, tip - across * .7, tip + across * .7]), flap)
		"slow":
			if phase != "work":
				return  # from here the ultimate's own readout carries the number
			var speed: float = exp(lerpf(log(LIGHT_FROM), log(LIGHT_TO), k))
			var text: String = "c = %s km/s" % (("%.1f" % speed) if speed < 100.0 else str(int(speed)))
			marks.draw_string(field.font, Vector2(o.at) + Vector2(-SLOW_RUN, -104.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(field.ACCENT, .95))
		"button":
			# The prime launcher supplies three random digits; other machines keep their labels.
			for j in range(int(o.buttons)):
				marks.draw_set_transform(button_at(o, j), -rotation, Vector2.ONE)
				var lit: bool = bool(o.wanted[j]) or float(o.push[j]) > .3 or (phase == "work" and heat > .3)
				marks.draw_string(field.font, Vector2(-13.0, 16.0), str(o.get("prime_labels", [2, 3, 5])[j]), HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(.05, .05, .07) if lit else Color(field.INK, .95))
			marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"ignite":
			if phase == "work" and not rig_guide:
				ignite_ring(o)
		"vent", "flywheel":
			if phase == "work" and not rig_guide:
				dial_mark()  # the arrows stop coming; the band to hit does not
		"pump":
			oil_tank(o)
		"coord":
			coord_chart(o)
		"sling":
			sling_art(o)
		"slide":
			# Rewriting the constant: the number itself falls as the disc runs up.
			marks.draw_string(field.font, Vector2(o.at) + Vector2(-300.0, -196.0), "π = %.8f" % lerpf(PI, 3.0, float(o.k)), HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(field.ACCENT, .95))
		"bleed":
			for j in range(3):
				if bool(o.wanted[j]):
					blown_plug(o, j)
					# Each chamber beats at its own harmonic.
					var force: float = minf(1.0, float(o.gone[j]) * 5.0) * (.72 + .28 * sin(clock * TAU * 1.5 * (j + 1)))
					steam(bleed_at(o, j), Vector2(o.along), force, j)

func oil_jet(o: Dictionary, box: Rect2, surface: float, surge: float) -> void:
	# The charge coming through: a thick jet right across the tank, and the oil thrown up where it lands.
	if surge < .05:
		return
	var inlet := Vector2(box.end.x, Vector2(o.at).y + 160.0)
	var reach: float = box.size.x * minf(1.0, surge * 1.5)
	var arc := PackedVector2Array()
	for i in range(11):
		var u: float = i / 10.0
		arc.append(inlet + Vector2(-reach * u, -sin(u * PI) * 70.0 * surge + sin(u * 20.0 + clock * 50.0) * 3.0))
	marks.draw_polyline(arc, Color(field.ACCENT.r, field.ACCENT.g * .85, field.ACCENT.b * .6, .95), 8.0 + 26.0 * surge, true)
	marks.draw_polyline(arc, Color(1.0, .96, .8, .9 * surge), 3.0 + 8.0 * surge, true)
	for i in range(9):
		var t: float = fposmod(clock * 3.0 + i * .31, 1.0)
		var side: float = fposmod(i * .618, 1.0)
		var spot := Vector2(lerpf(box.position.x + 14.0, box.end.x - 14.0, side), maxf(box.position.y + 10.0, surface - sin(t * PI) * 120.0 * surge))
		marks.draw_circle(spot, 4.0 + 9.0 * surge * (1.0 - t), Color(field.ACCENT.lerp(Color.WHITE, .3), .9 * surge))

func sling_art(o: Dictionary) -> void:
	# The droplet: flawless, nose to the target, and it shakes as the draw comes up.
	var start: Vector2 = sling_seat(o) if not bool(o.cut) else Vector2(o.hand)
	var way: Vector2 = -Vector2(o.out)
	var at: Vector2 = start
	if bool(o.cut):
		var t: float = float(o.whip) / SLING_FLY
		var trace: float = clampf(1.0 - maxf(0.0, t - 1.0), 0.0, 1.0)  # gone, it leaves its track a moment
		at = start + way * SLING_REACH * minf(1.0, t * t)
		marks.draw_line(start, at, Color(field.ACCENT, .85 * trace), 26.0, true)
		marks.draw_line(start, at, Color(1.0, 1.0, 1.0, .95 * trace), 8.0, true)
		if t < 1.0:
			marks.draw_arc(start, 40.0 + 300.0 * t, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, .7 * (1.0 - t)), 6.0, true)
		else:
			return
	else:
		at += Vector2(sin(clock * 80.0), cos(clock * 67.0)) * float(o.k) * float(o.k) * 4.0
	var hull := PackedVector2Array()
	for i in range(32):
		var a: float = TAU * i / 32.0
		var tail: float = maxf(0.0, cos(a))
		hull.append(at + way * cos(a) * (46.0 + tail * 58.0) + way.orthogonal() * sin(a) * 42.0 * (1.0 - tail * .72))
	marks.draw_colored_polygon(hull, Color(.3, .33, .4))
	marks.draw_circle(at - way * 10.0, 26.0, Color(.46, .5, .58, .9))
	marks.draw_circle(at - way * 16.0 + way.orthogonal() * 12.0, 8.0, Color(.8, .84, .92, .95))
	if float(o.k) >= SLING_READY and not bool(o.cut):
		marks.draw_arc(at, 96.0, 0.0, TAU, 40, Color(field.ACCENT, .6 + .3 * sin(clock * 16.0)), 5.0, true)

func coord_chart(o: Dictionary) -> void:
	var middle: Vector2 = Vector2(o.at) + COORD_AT
	var half: float = COORD_SPAN * COORD_CELL
	var box := Rect2(middle - Vector2.ONE * half, Vector2.ONE * half * 2.0)
	var goal: Vector2 = coord_point(o, o.home)
	var at: Vector2 = coord_point(o, o.hand)
	var locked: bool = bool(o.cut)
	marks.draw_rect(box, Color(.03, .035, .05, .9))
	for i in range(-4, 5):
		var line: float = i * COORD_CELL
		var ink := Color(field.INK, .1 if i != 0 else .55)
		marks.draw_line(middle + Vector2(line, -half), middle + Vector2(line, half), ink, 3.0 if i == 0 else 2.0)
		marks.draw_line(middle + Vector2(-half, line), middle + Vector2(half, line), ink, 3.0 if i == 0 else 2.0)
	marks.draw_rect(box, Color(.72, .75, .8, .75), false, 4.0, true)
	# Where it has to go, where it has been, and where it is.
	marks.draw_arc(goal, COORD_RING, 0.0, TAU, 40, field.ACCENT, 5.0, true)
	marks.draw_line(goal - Vector2(34.0, 0.0), goal + Vector2(34.0, 0.0), Color(field.ACCENT, .7), 3.0)
	marks.draw_line(goal - Vector2(0.0, 34.0), goal + Vector2(0.0, 34.0), Color(field.ACCENT, .7), 3.0)
	var path := PackedVector2Array()
	for p in o.trail:
		path.append(coord_point(o, p))
	if path.size() >= 2:
		marks.draw_polyline(path, Color(1.0, 1.0, 1.0, .35), 4.0, true)
	# Where the sliders have sent it, a thin ring until it arrives.
	var sent: Vector2 = coord_point(o, o.knob)
	if sent.distance_to(at) > 2.0:
		marks.draw_arc(sent, 16.0, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, .6), 3.0, true)
	# The sliders' numbers: a mark for each detent, and the one set, on the head itself.
	for axis in [0, 1]:
		var foot: Vector2 = coord_foot(o, axis)
		var run_way: Vector2 = Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var side: Vector2 = run_way.orthogonal() * 22.0
		for i in range(-5, 6):
			var tick: Vector2 = foot + run_way * i * COORD_CELL
			marks.draw_line(tick - side, tick + side, Color(field.INK, .45), 3.0)
		var shown: String = str(int(o.knob[axis]))
		var head: Vector2 = coord_head(o, axis) + Vector2(-float(shown.length()) * 9.0, 13.0)
		marks.draw_string_outline(field.font, head, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 8, Color(0.0, 0.0, 0.0, .9))
		marks.draw_string(field.font, head, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.WHITE)
	# Stopped dead: it rocks on its brakes, and the shock leaves it.
	var stopped: float = o.spark
	if stopped > 0.0:
		var heading: Vector2 = Vector2(o.gear).normalized()
		at += heading * sin(float(o.whip) * 38.0) * exp(-float(o.whip) * 8.0) * 15.0
		marks.draw_arc(at, 22.0 + (1.0 - stopped) * 90.0, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, stopped), 5.0, true)
		for i in [-1, 1]:
			var skid: Vector2 = heading.orthogonal() * i * 11.0
			marks.draw_line(at + skid, at + skid - heading * 74.0 * stopped, Color(field.ACCENT, stopped), 6.0, true)
	marks.draw_circle(at, 22.0, Color(1.0, 1.0, 1.0, .18))
	marks.draw_circle(at, 11.0, field.ACCENT.lerp(Color.WHITE, .7) if not locked else field.ACCENT)
	# Each axis's number on the chart's edge, beside the lever that sets it.
	var edge: Vector2 = box.end
	marks.draw_line(Vector2(goal.x, edge.y - 16.0), Vector2(goal.x, edge.y + 10.0), field.ACCENT, 6.0)
	marks.draw_line(Vector2(edge.x - 16.0, goal.y), Vector2(edge.x + 10.0, goal.y), field.ACCENT, 6.0)
	marks.draw_line(Vector2(at.x, edge.y - 12.0), Vector2(at.x, edge.y + 6.0), Color.WHITE, 4.0)
	marks.draw_line(Vector2(edge.x - 12.0, at.y), Vector2(edge.x + 6.0, at.y), Color.WHITE, 4.0)
	# The coordinates, in numbers: the mark's, and the point's as it runs.
	var top: Vector2 = box.position + Vector2(0.0, -16.0)
	marks.draw_string(field.font, top, "(%d, %d)" % [int(float(o.home.x)), int(-float(o.home.y))], HORIZONTAL_ALIGNMENT_LEFT, -1, 38, field.ACCENT)
	marks.draw_string(field.font, top + Vector2(190.0, 0.0), "(%.1f, %.1f)" % [snappedf(float(o.hand.x), .1) + 0.0, snappedf(-float(o.hand.y), .1) + 0.0], HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(field.INK, .9))

func oil_tank(o: Dictionary) -> void:
	var surge: float = o.spark
	# Driven in this hard, the whole tank jumps and its walls swell.
	var jolt: Vector2 = Vector2(sin(clock * 90.0), cos(clock * 73.0)) * surge * surge * 9.0
	var box := Rect2(TANK.position + Vector2(o.at) + jolt, TANK.size).grow(surge * surge * 8.0)
	var level: float = lerpf(TANK_FLOOR, 1.0, float(o.deep))
	var surface: float = box.end.y - box.size.y * level
	var top := PackedVector2Array()
	for i in range(17):
		var u: float = i / 16.0
		top.append(Vector2(lerpf(box.position.x, box.end.x, u), maxf(box.position.y, surface + sin(u * 9.0 + clock * 7.0) * (3.0 + 12.0 * surge))))
	var oil := PackedVector2Array(top)
	oil.append(box.end)
	oil.append(Vector2(box.position.x, box.end.y))
	marks.draw_rect(box, Color(.03, .035, .05, .9))
	marks.draw_colored_polygon(oil, Color(field.ACCENT.r, field.ACCENT.g * .72, field.ACCENT.b * .4, .92))
	marks.draw_polyline(top, field.ACCENT.lerp(Color.WHITE, .55), 5.0, true)
	oil_jet(o, box, surface, surge)
	# Bubbles run up through it while it is being driven.
	for i in range(BUBBLES):
		var t: float = fposmod(clock * 1.4 + float(i) / BUBBLES, 1.0)
		var at: Vector2 = Vector2(box.position.x + box.size.x * (.14 + .72 * fposmod(i * .618, 1.0)), lerpf(box.end.y - 16.0, surface + 16.0, t))
		if at.y > surface + 10.0:
			marks.draw_circle(at, 5.0 + 5.0 * fposmod(i * .37, 1.0), Color(1.0, .93, .7, (.16 + .6 * surge) * (1.0 - t * .6)))
	# The glass, its half mark, and the shine down one side.
	var half: float = box.end.y - box.size.y * lerpf(TANK_FLOOR, 1.0, .5)
	marks.draw_line(Vector2(box.position.x, half), Vector2(box.position.x + 48.0, half), Color(field.INK, .75), 4.0, true)
	marks.draw_line(box.position + Vector2(26.0, 18.0), Vector2(box.position.x + 26.0, box.end.y - 18.0), Color(1.0, 1.0, 1.0, .16), 10.0, true)
	marks.draw_rect(box, Color(.72, .75, .8, .9), false, 5.0, true)
	if float(o.deep) >= 1.0:
		marks.draw_rect(box.grow(10.0), Color(field.ACCENT, .4 + .3 * sin(clock * 14.0)), false, 6.0, true)

func blown_plug(o: Dictionary, j: int) -> void:
	# It leaves on the jet, and is gone before it comes down.
	var t: float = float(o.gone[j]) / .6
	if t >= 1.0:
		return
	var seat: Vector2 = bleed_at(o, j) + Vector2(o.along) * (40.0 + BLEED_RISE)
	var at: Vector2 = seat + Vector2(o.along) * (420.0 * t - 240.0 * t * t) + Vector2(o.out) * (j - 1.0 + .4) * 130.0 * t
	var ink := Color(.72, .75, .8, 1.0 - t * t)
	marks.draw_line(at, at - Vector2(o.along).rotated(t * 5.0) * 60.0, ink, 12.0, true)
	marks.draw_circle(at, 22.0, ink)

func steam(from: Vector2, way: Vector2, force: float, seed_at: int) -> void:
	for i in range(STEAM_PUFFS):
		var t: float = fposmod(clock * 2.6 + float(i) / STEAM_PUFFS + seed_at * .37, 1.0)
		var at: Vector2 = from + way * (24.0 + t * 330.0 * force) + way.orthogonal() * sin(t * 9.0 + i * 2.1) * t * 42.0
		marks.draw_circle(at, lerpf(9.0, 44.0, t), Color(.92, .95, 1.0, (1.0 - t) * (1.0 - t) * .5 * force))
	marks.draw_line(from, from + way * 150.0 * force, Color(1.0, 1.0, 1.0, .7 * force), 7.0, true)

func ignite_ring(o: Dictionary) -> void:
	marks.draw_arc(Vector2(o.at), 60.0 * .9 + float(o.ring) * 170.0, 0, TAU, 64, field.ACCENT, 4.0, true)
	marks.draw_arc(Vector2(o.at), 60.0 * .9 + .22 * 170.0, 0, TAU, 64, Color(field.INK, .5), 2.0, true)

func draw_marks() -> void:
	if (rig or kind() in ["bleed", "coord", "sling", "slide"]) and not op().is_empty():
		rig_art()
	if phase != "work" or view < 1.0 or op().is_empty():
		return
	var o: Dictionary = op()
	var k: float = float(o.k)
	var at: Vector2 = o.at
	var hand: Vector2 = handle_at()
	if rig:
		# Out on the field its time runs out round the handle.
		marks.draw_arc(hand, 84.0, -PI * .5, -PI * .5 + TAU * rig_left, 48, Color(field.ACCENT, .75), 7.0, true)
		if not rig_guide:
			return
	match kind():
		"button":
			for j in range(int(o.buttons)):
				if bool(o.wanted[j]):
					continue
				if held and pushing == j:
					# How far down it has gone: keep holding.
					marks.draw_arc(button_at(o, j), BUTTON_R + 24.0, -PI * .5, -PI * .5 + TAU * float(o.push[j]), 40, field.ACCENT, 6.0, true)
				elif not held:
					press_arrow(button_at(o, j), Vector2(o.out))
			pips(at + Vector2(o.out) * 92.0, Vector2(o.along), int(o.buttons), buttons_in(o))
		"lever":
			var path := PackedVector2Array()
			for i in range(25):
				var t: float = lerpf(k, 1.0, i / 24.0)
				path.append(lever_quad.position + (Art.at(t, Art.RADIUS + 58.0) * lever_quad.scale).rotated(lever_quad.rotation))
			flow(path, 20.0)
			goal_ring(lever_quad.position + (Art.at(1.0) * lever_quad.scale).rotated(lever_quad.rotation))
		"wheel":
			# A big arc round the rim, showing which way and how far.
			var path := PackedVector2Array()
			var from: float = -PI * .5 + k * TAU
			var left: float = (1.0 - k) * TAU * .96
			for i in range(49):
				path.append(at + Vector2.from_angle(from + left * i / 48.0) * 158.0)
			flow(path, 24.0)
		"cord":
			if not held:
				# Only a hint of which way: the rope itself sets no path.
				var away: Vector2 = Vector2(o.along)
				flow(line_path(hand + away * 40.0, hand + away * 190.0), 22.0)
			dial_mark()
		"gearbox":
			var pedal: Vector2 = clutch_at(o)
			var side := Vector2(-72.0, 0.0)
			match int(o.shift):
				0: flow(line_path(pedal + side, at + Vector2(-210.0, 110.0) + side), 20.0)
				1:
					var knob: Vector2 = knob_at(o)
					var gate: Vector2 = gate_at(o)
					var goal: Vector2 = gate + Vector2(o.gear)
					var path: PackedVector2Array = line_path(knob, gate + Vector2(float(o.gear.x), 0.0))
					path.append_array(line_path(gate + Vector2(float(o.gear.x), 0.0), goal))
					flow(path, 18.0)
					goal_ring(goal)
				2: flow(line_path(pedal + side, at + Vector2(-210.0, -130.0) + side), 14.0)
		"hammer":
			if not held and float(o.lift_v) == 0.0:
				var path := PackedVector2Array()
				for i in range(21):
					path.append(hammer_pivot(o) + hammer_way(o, lerpf(float(o.lift), HAMMER_TOP, i / 20.0)) * (HAMMER_ARM + 74.0))
				flow(path, 22.0)
				goal_ring(hammer_pivot(o) + hammer_way(o, HAMMER_TOP) * HAMMER_ARM)
		"wrench":
			var bolt: Vector2 = wrench_bolt(o)
			var path := PackedVector2Array()
			for i in range(25):
				path.append(bolt + Vector2.from_angle(float(o.swing) + 1.7 * i / 24.0) * (WRENCH + 46.0))
			flow(path, 20.0)
			if not held:
				goal_ring(bolt)
			dial_mark()
		"timing":
			var gap: float = wrapf(float(o.turn), -PI, PI)
			var base: float = Vector2(o.out).angle()
			chevron(at + Vector2(o.out) * 142.0, -Vector2(o.out), 15.0, field.ACCENT)
			if absf(gap) > TIMING_GAP:
				var path := PackedVector2Array()
				for i in range(25):
					path.append(at + Vector2.from_angle(base + gap * (1.0 - i / 24.0)) * 158.0)
				flow(path, 22.0)
				goal_ring(at + Vector2(o.out) * TIMING_R)
			else:
				var side: Vector2 = Vector2(o.along) * 58.0
				flow(line_path(timing_grip(o) + side, at + Vector2(o.out) * 120.0 + side), 20.0)
				flow(line_path(timing_grip(o) - side, at + Vector2(o.out) * 120.0 - side), 20.0)
		"cover":
			if float(o.lid) < 1.0:
				var side: Vector2 = Vector2(o.along) * 92.0
				var stop: Vector2 = cover_hinge(o) + Vector2(o.out) * 86.0
				flow(line_path(hand + side, stop + side), 20.0)
				flow(line_path(hand - side, stop - side), 20.0)
				goal_ring(stop)
			elif held:
				marks.draw_arc(at, 92.0, -PI * .5, -PI * .5 + TAU * k, 48, field.ACCENT, 6.0, true)
			else:
				press_arrow(at, Vector2(o.out))
		"launch":
			if float(o.lid) < 1.0:
				var path := PackedVector2Array()
				var from: float = -PI * .5 + float(o.lid) * KEY_TURN
				for i in range(17):
					path.append(key_at(o) + Vector2.from_angle(lerpf(from, KEY_TURN - PI * .5, i / 16.0)) * (KEY_ARM + 46.0))
				flow(path, 20.0)
				goal_ring(key_at(o) + Vector2.from_angle(KEY_TURN - PI * .5) * KEY_ARM)
			elif held:
				marks.draw_arc(at, 92.0, -PI * .5, -PI * .5 + TAU * k, 48, field.ACCENT, 6.0, true)
			else:
				press_arrow(at, Vector2(o.out))
		"seal":
			var side: Vector2 = Vector2(o.along) * 92.0
			var stop: Vector2 = at + Vector2(o.out) * SEAL_SPAN
			flow(line_path(hand + side, stop + side), 20.0)
			flow(line_path(hand - side, stop - side), 20.0)
			goal_ring(stop)
		"knife":
			if bool(o.cut):
				pass
			elif not held or k < KNIFE_BITE:
				var path := PackedVector2Array()
				for i in range(21):
					path.append(knife_hinge(o) + knife_way(o, lerpf(k, 1.0, i / 20.0)) * (KNIFE_GRIP + 64.0))
				flow(path, 22.0)
				goal_ring(knife_hinge(o) + knife_way(o, 1.0) * KNIFE_GRIP)
			if float(o.spark) > 0.0:
				var from: Vector2 = knife_contact(o, k)
				for i in range(8):
					var way: Vector2 = Vector2.from_angle(i * 2.4 + float(o.deep) * 40.0)
					marks.draw_line(from + way * 12.0, from + way * (20.0 + 70.0 * float(o.spark)), Color(field.ACCENT, float(o.spark)), 3.0, true)
		"plug":
			var socket: Vector2 = at + Vector2(o.along) * PLUG_SPAN * .5
			var bow: Vector2 = -Vector2(o.out) * 60.0
			var path := PackedVector2Array()
			for i in range(21):
				var u: float = i / 20.0
				path.append(hand.lerp(socket, u) + bow * sin(u * PI))
			flow(path, 20.0)
			goal_ring(socket)
		"throttle", "slow":
			var way: Vector2 = Vector2(0.0, -1.0).rotated(gate_quad.rotation)
			var side: Vector2 = way.orthogonal() * 62.0
			var stop: Vector2 = gate_quad.position + way * gate_run()
			flow(line_path(hand + side, stop + side), 20.0)
			flow(line_path(hand - side, stop - side), 20.0)
			goal_ring(stop)
		"pump":
			var side: Vector2 = -Vector2(o.out) * 120.0
			var end: Vector2 = at + Vector2(o.along) * (0.0 if bool(o.armed) else RAM_RUN)
			flow(line_path(hand + side, end + side), 20.0)
		"pin":
			flow(line_path(hand - Vector2(o.out) * 52.0, at + Vector2(o.along) * 214.0 - Vector2(o.out) * 52.0), 20.0)
			goal_ring(at + Vector2(o.along) * 214.0)
		"vent":
			if not held:
				press_arrow(at, Vector2(o.out))
			dial_mark()
		"flywheel":
			var path := PackedVector2Array()
			var from: float = float(o.turn)
			for i in range(37):
				path.append(at + Vector2.from_angle(from + TAU * .9 * i / 36.0) * 158.0)
			flow(path, 24.0)
			dial_mark()
		"bleed":
			for j in range(3):
				if not bool(o.wanted[j]) and not (held and j == pushing):
					var tip: Vector2 = bleed_tip(o, j)
					flow(line_path(tip + Vector2(o.along) * 44.0, tip + Vector2(o.along) * 150.0), 20.0)
		"coord":
			if not bool(o.cut):
				var from: Vector2 = coord_point(o, o.hand)
				var goal: Vector2 = coord_point(o, o.home)
				flow(line_path(from, goal), 16.0)
		"slide":
			var side: Vector2 = -Vector2(o.out) * 110.0
			var bottom: Vector2 = at + Vector2(SLIDE_X, SLIDE_RUN)
			flow(line_path(Vector2(bottom.x, hand.y) + side, bottom + side), 20.0)
		"sling":
			var side: Vector2 = Vector2(o.along) * 92.0
			var stop: Vector2 = at + Vector2(o.out) * (SLING_PULL - 16.0)
			if not bool(o.cut):
				flow(line_path(hand + side, stop + side), 20.0)
				flow(line_path(hand - side, stop - side), 20.0)
				goal_ring(stop)
		"clutch":
			if not held:
				press_arrow(hand, Vector2(o.out))
			dial_mark()
		"keys":
			for j in range(2):
				if not bool(o.wanted[j]):
					press_arrow(key_tip(o, j), Vector2(o.out))
		"ignite":
			ignite_ring(o)
			if not rig:
				pips(at + Vector2(o.out) * 110.0, Vector2(o.along) * .4, 3, roundi(k * 3.0))
	if lab:
		lab_label()
		return
	if rig:
		return
	key_cap(hand + Vector2(66.0, 66.0))

func dial_mark() -> void:
	# The band the needle has to reach.
	var a0: float = lerpf(PI * .75, PI * 2.25, dial_band.x)
	var a1: float = lerpf(PI * .75, PI * 2.25, dial_band.y)
	marks.draw_arc(dial_at, 62.0, a0, a1, 24, field.ACCENT, 8.0, true)

func lab_label() -> void:
	var at: Vector2 = to_local(Vector2(70.0, 96.0))
	var s: float = 1.0 / scale.x
	var name_text: String = str(LAB[lab_index][1])
	marks.draw_string(field.font, at, "%d / %d  %s" % [lab_index + 1, LAB.size(), name_text], HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * s), field.ACCENT)
	marks.draw_string(field.font, at + Vector2(0.0, 40.0 * s), "← → 切换选项 ↑ ↓ 切换第 %d 章发动机 E 自动操作 R 重新开始 Esc 退出" % (lab_stage + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * s), Color(field.INK, .85))

func buttons_in(o: Dictionary) -> int:
	var n: int = 0
	for j in range(int(o.buttons)):
		n += 1 if bool(o.wanted[j]) else 0
	return n

func line_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in range(13):
		path.append(from.lerp(to, i / 12.0))
	return path

func chevron(at: Vector2, way: Vector2, size_px: float, color: Color) -> void:
	var side: Vector2 = way.orthogonal() * size_px
	var tip: Vector2 = at + way * size_px
	var back: Vector2 = way * size_px * .62
	marks.draw_colored_polygon(PackedVector2Array([tip, at + side, at + side - back, tip - back * 1.0, at - side - back, at - side]), color)

func flow(path: PackedVector2Array, size_px: float) -> void:
	# Heavy chevrons running along a path, brightening toward where it ends.
	var total: float = 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	if total < 30.0:
		return
	var gap: float = 66.0
	var shift: float = fposmod(Time.get_ticks_msec() * .001 * 92.0, gap)
	var walked: float = 0.0
	var next: float = shift
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var span: float = a.distance_to(b)
		while next <= walked + span and span > 0.0:
			var at: Vector2 = a.lerp(b, (next - walked) / span)
			var u: float = next / total
			var fade: float = minf(1.0, next / 30.0) * minf(1.0, (total - next) / 30.0)
			var way: Vector2 = (b - a) / span
			chevron(at, way, size_px * 1.35, Color(field.ACCENT, .13 * fade))
			chevron(at, way, size_px, Color(field.ACCENT, (.42 + .58 * u) * fade))
			next += gap
		walked += span

func goal_ring(at: Vector2) -> void:
	# Where it has to end up: a target that keeps calling.
	var t: float = fposmod(Time.get_ticks_msec() * .001, 1.1) / 1.1
	marks.draw_arc(at, 34.0 + t * 44.0, 0, TAU, 56, Color(field.ACCENT, (1.0 - t) * .75), 3.0, true)
	marks.draw_arc(at, 34.0, 0, TAU, 48, Color(field.ACCENT, .9), 3.0, true)
	for i in range(4):
		var d: Vector2 = Vector2.from_angle(i * PI * .5 + PI * .25)
		marks.draw_line(at + d * 40.0, at + d * 54.0, Color(field.ACCENT, .9), 3.0, true)

func press_arrow(at: Vector2, from_side: Vector2) -> void:
	# Press here: an arrow beating down onto the spot, and the ripple of the press.
	var t: float = fposmod(Time.get_ticks_msec() * .001, .9) / .9
	var beat: float = 1.0 - pow(1.0 - minf(t * 1.6, 1.0), 2.0)
	var base: Vector2 = at + from_side * (92.0 - beat * 34.0)
	chevron(base, -from_side, 28.0, Color(field.ACCENT, .13))
	chevron(base, -from_side, 21.0, field.ACCENT)
	chevron(base + from_side * 26.0, -from_side, 15.0, Color(field.ACCENT, .5))
	if t > .55:
		var k: float = (t - .55) / .45
		marks.draw_arc(at, 30.0 + k * 34.0, 0, TAU, 40, Color(field.ACCENT, (1.0 - k) * .8), 3.0, true)

func pips(at: Vector2, along: Vector2, count: int, done_count: int) -> void:
	for i in range(count):
		var p: Vector2 = at + along * (i - (count - 1) * .5) * 112.0
		marks.draw_circle(p, 8.0, field.ACCENT if i < done_count else Color(field.INK, .28))
		marks.draw_arc(p, 8.0, 0, TAU, 20, Color(field.INK, .8), 1.5, true)

func key_cap(at: Vector2) -> void:
	# The key that hands the job to the machine: a keycap, no words.
	var box := Rect2(at - Vector2(22.0, 22.0), Vector2(44.0, 44.0))
	marks.draw_rect(box, Color(field.BG, .82))
	marks.draw_rect(box, Color(field.INK, .7), false, 2.0, true)
	var w: float = field.font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	marks.draw_string(field.font, at + Vector2(-w * .5, 10.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(field.INK, .85))
