extends Node2D
# The core overload's lever. Charged, a big crescent lever comes up in a random place with its curve
# facing the core, and is hauled along it by mouse, or by E and a five-key code that ratchets it
# on. All this runs in real time, so game speed never lightens it. Fight state lives on the sim
# (late_game.gd); the lever is drawn by assets/lever.gdshader; this file is the hand. It stays in
# the field's own layer so the tube glass and its filter pass over it like everything else.
const LateGame = preload("res://scripts/late_game.gd")
const Art = preload("res://scripts/lever_art.gd")
const SEAT_AT := .82  # past this the lever goes home by itself
const HAUL_SPEED := 1.05  # travel per second under the hand
const GRAB := 56.0
const CODE_IDLE := 6.0
const CODE_GAP := 46.0
const CORE_CLEAR := 300.0  # how far from the core it may stand
const CODE_OVER_CORE := 232.0  # where the core's own code stands
const ARROWS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]

var game: Control
var sim: RefCounted
var field: Node2D
var rig: Node2D
var plate: Node2D
var sparks: Node2D
var mat: ShaderMaterial
var flying: Array[Array] = []  # sparks: [position, velocity, life]
var knock_fx: Node2D
var blow_fx: Node2D
var code_fx: Node2D
var knock_ripple: float = 1.0
var blow_ripple: float = 1.0
var blow_at: Vector2 = Vector2.ZERO
var code_press: float = 0.0
var haul_speed: float = 0.0
var implode: float = 1.0
var was_running: bool = false
var humming: bool = false
var spot: Vector2 = Vector2(860.0, 300.0)
var flip: float = 1.0  # which end the handle starts from
var up: bool = false
var reveal: float = 0.0
var pull: float = 0.0  # travel, 0..1
var want: float = 0.0
var grabbed: bool = false
var seating: bool = false
var seat_speed: float = 0.0
var code: Array[int] = []
var code_at: int = 0
var code_idle: float = 0.0
var code_shake: float = 0.0
var neutrino: bool = false  # the code on screen is the core's event, not the lever's
var kick: float = 0.0
var recoil: float = 0.0
var flash: float = 0.0
var heat: float = 0.0
var hover: String = ""
var mouse: Vector2 = Vector2(-9999.0, -9999.0)
var was_ready: bool = false
var spot_set: bool = false

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	field = game.field
	mat = ShaderMaterial.new()
	mat.shader = preload("res://assets/lever.gdshader")
	rig = Node2D.new()
	add_child(rig)
	plate = Node2D.new()
	plate.material = mat
	plate.draw.connect(func(): plate.draw_rect(Art.BOUNDS, Color.WHITE))
	rig.add_child(plate)
	sparks = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = add
	sparks.draw.connect(draw_sparks)
	add_child(sparks)
	knock_fx = effect(0, Rect2(-560.0, -560.0, 1120.0, 1120.0))
	blow_fx = effect(1, Rect2(-420.0, -420.0, 840.0, 840.0))
	code_fx = effect(2, Rect2(-150.0, -60.0, 300.0, 120.0))

func effect(mode: int, area: Rect2) -> Node2D:
	# One quad of assets/machine_fx.gdshader, behind this node's upright labels.
	var quad := Node2D.new()
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = preload("res://assets/machine_fx.gdshader")
	shader_mat.set_shader_parameter("mode", mode)
	quad.material = shader_mat
	quad.show_behind_parent = true
	quad.visible = false
	quad.draw.connect(func(): quad.draw_rect(area, Color.WHITE))
	add_child(quad)
	return quad

func core() -> Vector2:
	return sim.defense_position()

func turn() -> float:
	# The curve always faces the core, as if it orbited it.
	return (core() - spot).angle() - PI * .5

func to_rig(point: Vector2) -> Vector2:
	return (point - spot).rotated(-turn()) * Vector2(flip, 1.0)

func from_rig(point: Vector2) -> Vector2:
	return spot + (point * Vector2(flip, 1.0)).rotated(turn())

func knob_at() -> Vector2:
	return from_rig(Art.at(pull))

func code_open() -> bool:
	return not code.is_empty()

func live() -> bool:
	return game.menu == "" and not sim.paused and sim.mode in ["wave", "boss"] and LateGame.overload_open(sim) and sim.execute_t <= 0.0

# --- where it stands ---

func pick_spot() -> void:
	# Every time somewhere new: anywhere clear of the HUD, the dock, the screen's curved edge and the core.
	var half: float = Art.REACH
	var lo: Vector2 = (Vector2(60.0, 124.0) - game.field_origin) / game.field_zoom + Vector2(half, half * .8)
	var hi: Vector2 = (Vector2(game.size.x - 60.0, game.size.y - 104.0) - game.field_origin) / game.field_zoom - Vector2(half, half * .8)
	var best: Vector2 = spot
	var far: float = -INF
	for i in range(48):
		var p := Vector2(randf_range(lo.x, hi.x), randf_range(lo.y, maxf(lo.y, hi.y)))
		var clear: float = p.distance_to(core()) - CORE_CLEAR
		var apart: float = p.distance_to(spot) - 200.0 if spot_set else 0.0
		var score: float = minf(clear, apart)
		if score > far:
			far = score
			best = p
		if score >= 0.0:
			break
	spot = best
	spot_set = true
	flip = 1.0 if randf() < .5 else -1.0

# --- each frame ---

func _process(delta: float) -> void:
	kick = maxf(0.0, kick - delta * 7.0)
	recoil = maxf(0.0, recoil - delta * 3.5)
	code_shake = maxf(0.0, code_shake - delta * 4.0)
	var now_live: bool = live()
	if game.rigs.live() and bool(sim.neutrino_up) and not code_open() and not game.rigs.cannon.busy():
		open_neutrino()
	if code_open():
		code_idle += delta
		if code_idle >= CODE_IDLE:
			if neutrino and int(sim.auto_ops) >= 1:
				# Left alone, the core catches it anyway, at the auto share.
				game.rigs.burst_power = sim.AUTO_POWER
				close_code(true)
				game.rigs.cannon.fire()
			else:
				close_code()
	var ready: bool = now_live and LateGame.overload_ready(sim)
	var running: bool = now_live and float(sim.overload_t) > 0.0
	if not ready and not seating:
		let_go()
	if ready and not was_ready and not (up and reveal > .5):
		popped()  # (a lever that rested out through the break just stays where it stood)
	was_ready = ready
	haul_speed = 0.0 if not ready else haul_speed
	if running:
		# The handle falls back with the charge, a notch at a time, each harder than the last.
		var before: float = pull
		pull = float(sim.overload_t) / LateGame.overload_time(sim)
		if floori(before * Art.NOTCHES) != floori(pull * Art.NOTCHES):
			fall_notch(1.0 - pull)
		sim.lever_busy = false
	elif ready:
		sim.lever_busy = grabbed or seating or (code_open() and not neutrino)
		LateGame.tick_lever(sim, delta)
		haul(delta)
	else:
		sim.lever_busy = false
		seating = false
		pull = move_toward(pull, 0.0, delta * 2.0)
	flash = maxf(0.0, flash - delta * 2.4)
	knock_ripple = minf(1.0, knock_ripple + delta * 1.9)
	implode = minf(1.0, implode + delta * 1.25)
	blow_ripple = minf(1.0, blow_ripple + delta * 1.5)
	code_press = maxf(0.0, code_press - delta * 4.0)
	heat = move_toward(heat, 1.0 if hover == "knob" or grabbed else 0.0, delta * 7.0)
	fly(delta)
	# Between waves (TODO 375) a charged lever stays out behind the report instead of sliding back
	# into the hull; it only takes a hand again once the next wave is on.
	var resting: bool = game.menu == "" and sim.mode == "intermission" and LateGame.overload_open(sim) and LateGame.lever_open(sim) and float(sim.overload_charge) >= 1.0 and float(sim.overload_t) <= 0.0 and float(sim.overload_cd) <= 0.0
	stage_rig(delta, ready or running or resting)
	update_hover()
	stage_effects(running)
	queue_redraw()

func fall_notch(spent: float) -> void:
	# The machine is running now: every notch back lands louder and lower, and shakes more.
	kick = 1.0
	recoil = maxf(recoil, .4 + .6 * spent)
	burst(knob_at(), 8 + int(spent * 16.0), 300.0 + spent * 240.0)
	field.trauma = minf(.8, field.trauma + .05 + .12 * spent)
	game.audio.mech("lever_notch", lerpf(0.0, 6.0, spent), lerpf(1.0, .72, spent))
	game.audio.mech("lever_thunk", lerpf(-8.0, 3.0, spent), lerpf(1.1, .8, spent))

func stage_effects(running: bool) -> void:
	var now: float = Time.get_ticks_msec() * .001
	if was_running and not running and live():
		# The overload is spent: its power falls back into the core, and the core takes it.
		implode = 0.0
		game.audio.mech("lever_slam", 5.0, .72)
		game.audio.mech("lever_thunk", 4.0, .7)
		field.core_pulse = 1.0
		field.add_wave(core(), 34.0, 1.2)
		field.trauma = minf(.8, field.trauma + .4)
		field.punch = maxf(field.punch, .8)
	was_running = running
	var knock_mat: ShaderMaterial = knock_fx.material
	knock_fx.visible = hover == "core" or knock_ripple < 1.0 or implode < 1.0
	if knock_fx.visible:
		knock_fx.position = core()
		knock_mat.set_shader_parameter("time", now)
		knock_mat.set_shader_parameter("hover", 1.0 if hover == "core" else 0.0)
		knock_mat.set_shader_parameter("cool", float(sim.knock_cd) / LateGame.KNOCK_COOLDOWN)
		knock_mat.set_shader_parameter("ripple", knock_ripple)
		knock_mat.set_shader_parameter("implode", implode)
		knock_mat.set_shader_parameter("reach", LateGame.KNOCK_RADIUS)
	var blow_mat: ShaderMaterial = blow_fx.material
	var aiming: bool = sim.execute_t > 0.0 and not sim.boss_actor().is_empty()
	blow_fx.visible = aiming or blow_ripple < 1.0
	if blow_fx.visible:
		if aiming:
			blow_at = sim.boss_actor().pos
			blow_mat.set_shader_parameter("size", float(sim.boss_actor().radius))
		blow_fx.position = blow_at
		blow_mat.set_shader_parameter("time", now)
		blow_mat.set_shader_parameter("left", float(sim.execute_t) / LateGame.EXECUTE_WAIT if aiming else 0.0)
		blow_mat.set_shader_parameter("ripple", blow_ripple)
		blow_mat.set_shader_parameter("reach", 400.0)
	var code_mat: ShaderMaterial = code_fx.material
	code_fx.visible = code_open()
	if code_fx.visible:
		var ways := PackedVector2Array()
		for way in code:
			ways.append(ARROWS[way])
		code_fx.position = code_spot()
		code_mat.set_shader_parameter("time", now)
		code_mat.set_shader_parameter("ways", ways)
		code_mat.set_shader_parameter("done", code_at)
		code_mat.set_shader_parameter("press", code_press)
		code_mat.set_shader_parameter("wrong", code_shake)
		code_mat.set_shader_parameter("gap", CODE_GAP)
	# The gears turn with the handle, and through the overload they climb as it falls back; the
	# engine in the core runs up with them, and so it does for a flywheel kept turning.
	var gears: float = minf(1.0, maxf(maxf(haul_speed, HAUL_SPEED * game.forge.gear_amount), HAUL_SPEED * game.rigs.gear_amount()) / HAUL_SPEED)
	var spent: float = 1.0 - float(sim.overload_t) / LateGame.overload_time(sim) if running else 0.0
	if running:
		gears = maxf(gears, lerpf(.6, 1.0, spent))
	game.audio.gears(gears, .82 + .36 * gears)
	var spun: float = maxf(game.forge.spin_amount, game.rigs.spin_amount())
	game.audio.flywheel(spun, .7 + .75 * spun)
	game.audio.jet(maxf(game.forge.jet_amount, game.rigs.jet_amount()))
	var hum: float = maxf(lerpf(.3, .9, spent) if running else 0.0, game.rigs.hum())
	if hum > 0.0:
		game.audio.engine(hum, .7 + .55 * hum, game.audio.ENGINE_BATTLE)
		humming = true
	elif humming:
		humming = false
		game.audio.engine(0.0, 1.0)

func knocked() -> void:
	knock_ripple = 0.0
	burst(core(), 20, 460.0)

func last_blow(at: Vector2) -> void:
	blow_at = at
	blow_ripple = 0.0
	burst(at, 70, 760.0)

func stage_rig(delta: float, gun: bool) -> void:
	if up and not gun and live():
		# Unused or spent, it goes back into the hull with its weight: never in silence.
		game.audio.mech("lever_slip", 0.0)
		game.audio.mech("lever_notch", -5.0, .8)
	up = gun
	reveal = move_toward(reveal, 1.0 if gun else 0.0, delta * (2.4 if gun else 2.2))
	rig.visible = reveal > 0.0
	if not rig.visible:
		return
	var running: bool = float(sim.overload_t) > 0.0
	rig.position = spot + Vector2(sin(recoil * 40.0) * recoil * 5.0, recoil * recoil * 12.0)
	rig.rotation = turn()
	rig.scale = Vector2(flip, 1.0)
	mat.set_shader_parameter("time", Time.get_ticks_msec() * .001)
	mat.set_shader_parameter("pull", pull)
	mat.set_shader_parameter("energy", float(sim.overload_t) / LateGame.overload_time(sim) if running else pull)
	mat.set_shader_parameter("reveal", reveal)
	mat.set_shader_parameter("heat", heat)
	mat.set_shader_parameter("flash", flash)
	mat.set_shader_parameter("kick", kick)
	mat.set_shader_parameter("guide", 0.0 if running or (code_open() and not neutrino) else 1.0)
	mat.set_shader_parameter("wait", 1.0 - float(sim.lever_wait) / LateGame.LEVER_WINDOW if was_ready and not running else 0.0)

func popped() -> void:
	pull = 0.0
	seating = false
	pick_spot()
	reveal = 0.0
	game.audio.mech("lever_pop", 0.0)

func let_go() -> void:
	grabbed = false
	if code_open() and not neutrino:
		close_code()

# --- the haul ---

func haul(delta: float) -> void:
	if grabbed and pull >= SEAT_AT:
		grabbed = false
		seating = true
		seat_speed = .8
	if seating:
		# Its own weight takes it home, faster and faster.
		seat_speed += 10.0 * delta
		pull = minf(1.0, pull + seat_speed * delta)
		haul_speed = seat_speed
		if pull >= 1.0:
			seating = false
			recoil = 1.0
			flash = 1.0
			burst(knob_at(), 34, 420.0)
			field.add_wave(knob_at(), 34.0, 1.1)
			game.lever_locked()
		return
	var goal: float = 0.0
	var top: float = 1.5
	if grabbed:
		goal = want
		top = HAUL_SPEED
	elif code_open() and not neutrino:
		goal = float(code_at) / LateGame.CODE_LENGTH
		top = 2.6
	var to_notch: float = absf(pull * Art.NOTCHES - roundf(pull * Art.NOTCHES))
	var drag: float = lerpf(.3, 1.0, smoothstep(0.0, .18, to_notch)) if grabbed else 1.0
	var before: float = pull
	pull = clampf(pull + clampf((goal - pull) * 10.0, -top, top) * drag * delta, 0.0, 1.0)
	haul_speed = absf(pull - before) / maxf(delta, .001)
	if floori(before * Art.NOTCHES) != floori(pull * Art.NOTCHES):
		notch(pull > before)

func notch(forward: bool) -> void:
	kick = 1.0
	if forward:
		burst(knob_at(), 7, 240.0)
	game.audio.mech("lever_notch", -2.0 if forward else -8.0, 1.0 if forward else 1.2)
	if forward:
		field.trauma = minf(.4, field.trauma + .05)

func press(point: Vector2) -> bool:
	mouse = point
	if live() and LateGame.overload_ready(sim) and up and reveal > .6 and not seating and point.distance_to(knob_at()) <= GRAB:
		if code_open() and not neutrino:
			close_code()
		grabbed = true
		want = pull
		return true
	return false

func drag_to(point: Vector2) -> void:
	mouse = point
	if grabbed:
		want = Art.travel(to_rig(point))

func release() -> void:
	if grabbed:
		grabbed = false
		if pull > .02:
			game.audio.mech("lever_slip", -6.0)

# --- the five-key code ---

func open_code() -> bool:
	if not live() or not LateGame.overload_ready(sim) or seating or code_open():
		return false
	grabbed = false
	code = LateGame.new_code()
	code_at = 0
	code_idle = 0.0
	game.audio.mech("code_key", -4.0, .8)
	return true

func open_neutrino() -> void:
	# The core's own event, in the same five keys, whatever the lever is doing.
	neutrino = true
	code = LateGame.new_code()
	code_at = 0
	code_idle = 0.0
	game.rigs.cannon.open()
	game.audio.mech("code_key", 0.0, .7)

func code_spot() -> Vector2:
	return core() + Vector2(0.0, -CODE_OVER_CORE) if neutrino else spot + (core() - spot).normalized() * 245.0

func close_code(caught: bool = false) -> void:
	code = []
	code_at = 0
	if neutrino:
		neutrino = false
		sim.neutrino_up = false
		if not caught:
			game.rigs.cannon.fold()

func key(direction: int) -> void:
	# 0 up, 1 down, 2 left, 3 right.
	if (seating and not neutrino) or not code_open():
		return
	code_idle = 0.0
	if direction == code[code_at]:
		code_at += 1
		code_press = 1.0
		burst(code_spot() if neutrino else knob_at(), 5, 200.0)
		game.audio.mech("code_key", -3.0, 1.0 + code_at * .05)
		if neutrino:
			game.rigs.cannon.press(code_at - 1)
		if code_at >= LateGame.CODE_LENGTH:
			var caught: bool = neutrino
			close_code(caught)
			if caught:
				game.rigs.cannon.fire()
			else:
				seating = true
				seat_speed = 1.5
	else:
		code_at = 0
		code_shake = 1.0
		code_press = 0.0
		if neutrino:
			game.rigs.cannon.fumble()
		game.audio.mech("code_wrong", 0.0)   # (TODO 521: its own recording; was lever_slip + the menu's deny)

func key_of(keycode: int) -> int:
	match keycode:
		KEY_UP, KEY_W: return 0
		KEY_DOWN, KEY_S: return 1
		KEY_LEFT, KEY_A: return 2
		KEY_RIGHT, KEY_D: return 3
	return -1

# --- the eye ---

func update_hover() -> void:
	hover = ""
	if grabbed or (up and was_ready and reveal > .6 and mouse.distance_to(knob_at()) <= GRAB):
		hover = "knob"
	elif live() and mouse.distance_to(core()) <= LateGame.KNOCK_TOUCH:
		hover = "core"

func hover_point() -> Vector2:
	return knob_at() if hover == "knob" else core()

func hover_radius() -> float:
	return Art.KNOB + 8.0 if hover == "knob" else LateGame.KNOCK_TOUCH

func burst(at: Vector2, count: int, speed: float) -> void:
	# Hot metal off the rack.
	if field.reduced_effects:
		count = count / 3
	for i in range(count):
		var d: Vector2 = Vector2.from_angle(randf() * TAU)
		flying.append([at + d * Art.KNOB * .8, d * speed * randf_range(.35, 1.0), randf_range(.18, .42)])

func fly(delta: float) -> void:
	for i in range(flying.size() - 1, -1, -1):
		var s: Array = flying[i]
		s[0] += s[1] * delta
		s[1] *= 1.0 - 5.0 * delta
		s[2] -= delta
		if float(s[2]) <= 0.0:
			flying.remove_at(i)
	sparks.queue_redraw()

func draw_sparks() -> void:
	for s in flying:
		var a: float = clampf(float(s[2]) / .2, 0.0, 1.0)
		sparks.draw_line(s[0], s[0] - Vector2(s[1]) * .035, Color(1.0, .78, .36, a), 1.6, true)

func _draw() -> void:
	if sim.execute_t > 0.0:
		draw_execute()
		return
	if hover == "core":
		draw_knock()
	if neutrino:
		draw_neutrino()
	if up and was_ready and float(sim.overload_t) <= 0.0 and reveal > .6:
		draw_lever_notes()

func draw_lever_notes() -> void:
	# Upright whatever way the lever faces: the hint, the code.
	var inward: Vector2 = (core() - spot).normalized()
	if code_open() and not neutrino:
		draw_code(code_spot())
	elif not grabbed and not code_open():
		key_cap(knob_at() + inward * 76.0, "E")

func draw_neutrino() -> void:
	var at: Vector2 = code_spot()
	var title: String = game.words("捕获奇异中微子", "STRANGE NEUTRINO CAUGHT")
	var w: float = field.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(field.font, at + Vector2(-w * .5, -46.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, field.ACCENT)
	draw_code(at)

func draw_code(center: Vector2) -> void:
	var half: float = CODE_GAP * (LateGame.CODE_LENGTH - 1) * .5
	key_cap(center + Vector2(half + 58.0, 0.0), "Esc")

func key_cap(at: Vector2, letter: String) -> void:
	# Keys are shown as keycaps, not spelled out.
	var w: float = field.font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var half: Vector2 = Vector2(maxf(14.0, w * .5 + 7.0), 14.0)
	var box := Rect2(at - half, half * 2.0)
	draw_rect(box, Color(field.BG, .82))
	draw_rect(box, Color(field.INK, .7), false, 1.5, true)
	draw_string(field.font, at + Vector2(-w * .5, 6.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(field.INK, .85))

func draw_knock() -> void:
	mouse_icon(core() + Vector2(92.0, -6.0), .8)

func mouse_icon(at: Vector2, size_k: float) -> void:
	# A mouse with its left button lit: click here, in any language.
	var beat: float = .55 + .45 * sin(Time.get_ticks_msec() * .009)
	var half := Vector2(17.0, 25.0) * size_k
	var shell := PackedVector2Array()
	for i in range(33):
		var a: float = TAU * i / 32.0
		shell.append(at + Vector2(cos(a) * half.x, sin(a) * half.y))
	draw_colored_polygon(shell, Color(field.BG, .9))
	var button := PackedVector2Array([at])
	for i in range(17):
		var a: float = -PI + PI * .5 * i / 16.0
		button.append(at + Vector2(cos(a) * half.x * .9, sin(a) * half.y * .9))
	draw_colored_polygon(button, Color(field.ACCENT, beat))
	draw_polyline(shell, field.INK, 2.0, true)
	draw_line(at + Vector2(0.0, -half.y), at + Vector2(0.0, 0.0), field.INK, 1.5, true)
	draw_line(at + Vector2(-half.x, 0.0), at + Vector2(half.x, 0.0), Color(field.INK, .7), 1.5, true)

func draw_execute() -> void:
	var boss: Dictionary = sim.boss_actor()
	if boss.is_empty():
		return
	var at: Vector2 = boss.pos
	mouse_icon(at, 1.5)
