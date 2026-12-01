extends Node2D
# What the core becomes for a caught neutrino. Its shells come apart and stand round it as five loose
# segments of a ring gun; each right key slams one home; the fifth spins the closed ring up and only
# then does the core go off (field_rigs.core_burst). The keys are core_lever.gd's; a wrong one throws
# every segment back out. The field draws the shells going (core_open); this draws the gun.
const COUNT := 5
const INNER := 92.0
const OUTER := 148.0
const SPAN := .5  # half a segment's arc, radians
const TOOTH := 16.0
const COIL := 105.0  # where a segment's light runs
const LOOSE := 30.0  # how far out a segment stands before it is seated...
const LOOSE_TURN := .42  # ...and how far it is turned off its place
const STIFF := 1400.0
const DAMP := 30.0
const OPEN_TIME := .26
const FOLD_TIME := .3
const CHARGE_TIME := .35
const SPENT_TIME := .5
const SQUEEZE := .18  # how much the ring pulls in before it fires
const TOP_SPIN := 15.0
const RATCHET := .2  # the whole ring clocks round this far with each seated segment
const THROWN := 46.0
const RUSH_RATE := 90.0
const RATTLE: Array[float] = [.12, .36, .58, .76, .9]

var rigs: Node2D
var game: Control
var sim: RefCounted
var field: Node2D
var light: Node2D
var phase: String = ""  # open, charge, spent, fold
var clock: float = 0.0
var unfold: float = 0.0
var angle: float = -PI * .3  # a gap stands under the code
var turn_to: float = 0.0
var spin: float = 0.0
var seated: Array[bool] = []
var landed: Array[bool] = []
var seat: Array[float] = []
var seat_v: Array[float] = []
var flash: Array[float] = []
var rattled: int = 0
var rush: Array[Array] = []  # light drawn in: [angle, radius, speed]
var rush_due: float = 0.0
var body := PackedVector2Array()
var edge := PackedVector2Array()
var strip := PackedVector2Array()
var slots: Array[PackedVector2Array] = []

func setup(owner: Node2D) -> void:
	rigs = owner
	game = rigs.game
	sim = rigs.sim
	field = rigs.field
	build_shape()
	for i in range(COUNT):
		seated.append(false)
		landed.append(false)
		seat.append(0.0)
		seat_v.append(0.0)
		flash.append(0.0)
	light = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = add
	light.draw.connect(draw_light)
	add_child(light)
	visible = false

func polar(radius: float, at: float) -> Vector2:
	return Vector2.from_angle(at) * radius

func arc_points(radius: float, from: float, to: float, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(steps + 1):
		out.append(polar(radius, lerpf(from, to, float(k) / steps)))
	return out

func build_shape() -> void:
	# One segment, pointing along +x from the ring's middle.
	body.append(polar(INNER + 8.0, -SPAN))
	body.append(polar(OUTER - 10.0, -SPAN))
	body.append_array(arc_points(OUTER, -SPAN + .06, -.12, 4))
	body.append(polar(OUTER + TOOTH, -.075))
	body.append(polar(OUTER + TOOTH, .075))
	body.append_array(arc_points(OUTER, .12, SPAN - .06, 4))
	body.append(polar(OUTER - 10.0, SPAN))
	body.append(polar(INNER + 8.0, SPAN))
	body.append_array(arc_points(INNER, SPAN - .03, .36, 2))
	body.append(polar(INNER - 12.0, .32))
	body.append(polar(INNER - 12.0, .2))
	body.append_array(arc_points(INNER, .16, -.16, 4))
	body.append(polar(INNER - 12.0, -.2))
	body.append(polar(INNER - 12.0, -.32))
	body.append_array(arc_points(INNER, -.36, -SPAN + .03, 2))
	edge = body.duplicate()
	edge.append(body[0])
	strip = arc_points(COIL, -SPAN + .08, SPAN - .08, 10)
	slots.append(arc_points(COIL + 20.0, -.3, .3, 6))
	slots.append(arc_points(COIL + 28.0, -.3, .3, 6))
	for k in range(5):
		var at: float = lerpf(-.26, .26, k / 4.0)
		slots.append(PackedVector2Array([polar(OUTER - 12.0, at), polar(OUTER - 3.0, at)]))

# --- what the keys do ---

func busy() -> bool:
	return phase == "charge" or phase == "spent"

func open() -> void:
	phase = "open"
	clock = 0.0
	turn_to = 0.0
	for i in range(COUNT):
		seated[i] = false
		landed[i] = false
		seat[i] = 0.0
		seat_v[i] = 0.0
		flash[i] = 0.0
	visible = true
	field.core_pulse = 1.0
	field.trauma = minf(.8, field.trauma + .12)
	game.audio.mech("lever_notch", -2.0, .8)

func press(index: int) -> void:
	# The segment goes at once; it counts where it hits.
	if index < COUNT:
		seated[index] = true

func fumble() -> void:
	for i in range(COUNT):
		if seated[i] or seat[i] > .1:
			seat_v[i] = -11.0
			throw_sparks(i, 8)
		seated[i] = false
		landed[i] = false
	turn_to -= RATCHET * 2.0
	field.trauma = minf(.8, field.trauma + .14)

func fold() -> void:
	for i in range(COUNT):
		seated[i] = false
		landed[i] = false
	phase = "fold"
	clock = 0.0

func fire() -> void:
	for i in range(COUNT):
		seated[i] = true
	phase = "charge"
	clock = 0.0
	rattled = 0
	rush_due = 0.0
	spin = .4

func clear() -> void:
	phase = ""
	unfold = 0.0
	spin = 0.0
	rush = []
	field.core_open = 0.0
	visible = false

func seated_count() -> int:
	return landed.count(true)

# --- each frame ---

func _process(delta: float) -> void:
	if phase == "":
		return
	if sim.mode not in ["wave", "boss"]:
		clear()
		return
	if not rigs.live():
		return
	delta = minf(delta, 1.0 / 30.0)
	clock += delta
	for i in range(COUNT):
		seat_v[i] += ((1.0 if seated[i] else 0.0) - seat[i]) * STIFF * delta
		seat_v[i] *= exp(-DAMP * delta)
		seat[i] += seat_v[i] * delta
		flash[i] = maxf(0.0, flash[i] - delta * 3.2)
		if seated[i] and not landed[i] and seat[i] >= 1.0:
			land(i)
	var step: float = minf(turn_to, delta * 12.0) if turn_to > 0.0 else maxf(turn_to, -delta * 12.0)
	turn_to -= step
	angle += step
	match phase:
		"open":
			unfold = minf(1.0, unfold + delta / OPEN_TIME)
			angle += (.14 + .1 * seated_count()) * delta
		"charge":
			run_charge(delta)
		"spent":
			var t: float = clock / SPENT_TIME
			spin = lerpf(spin, 0.0, minf(1.0, delta * 7.0))
			angle += spin * delta
			unfold = 1.0 - smoothstep(.35, 1.0, t)
			if t >= 1.0:
				field.core_pulse = 1.0
				game.audio.mech("lever_notch", -4.0, .7)
				clear()
				return
		"fold":
			unfold = maxf(0.0, unfold - delta / FOLD_TIME)
			if unfold <= 0.0:
				clear()
				return
	field.core_open = unfold
	for i in range(rush.size() - 1, -1, -1):
		rush[i][1] = float(rush[i][1]) - float(rush[i][2]) * delta
		if float(rush[i][1]) < 30.0:
			rush.remove_at(i)
	queue_redraw()
	light.queue_redraw()

func land(i: int) -> void:
	landed[i] = true
	flash[i] = 1.0
	var n: int = seated_count()
	turn_to += RATCHET
	field.core_pulse = 1.0
	field.trauma = minf(.8, field.trauma + .05 + .035 * n)
	field.punch = maxf(field.punch, .2 + .1 * n)
	field.add_wave(sim.defense_position() + polar(OUTER, face(i)), 10.0, .45)
	game.audio.mech("lever_thunk", -5.0 + n, .95 + .07 * n)
	game.audio.mech("lever_notch", -3.0 + n, 1.0 + .06 * n)
	throw_sparks(i, 10)

func run_charge(delta: float) -> void:
	var t: float = minf(clock / CHARGE_TIME, 1.0)
	spin = lerpf(.4, TOP_SPIN, t * t * t)
	angle += spin * delta
	field.core_pulse = maxf(field.core_pulse, t)
	field.trauma = minf(.4, field.trauma + delta * 1.1)
	while rattled < RATTLE.size() and t >= RATTLE[rattled]:
		game.audio.mech("lever_notch", -3.0 + rattled * 1.2, 1.1 + rattled * .16)
		rattled += 1
	rush_due += delta * RUSH_RATE * (.4 if field.reduced_effects else 1.0)
	while rush_due >= 1.0 and t < .9:
		rush_due -= 1.0
		rush.append([randf() * TAU, randf_range(190.0, 320.0), randf_range(620.0, 1150.0)])
	if t >= 1.0:
		phase = "spent"
		clock = 0.0
		rush = []
		for i in range(COUNT):
			flash[i] = 1.0
			throw_sparks(i, 6)
		rigs.core_burst()

func throw_sparks(i: int, count: int) -> void:
	# Off the two ends of the segment, where it hit its neighbours.
	if field.reduced_effects:
		count = count / 3
	var at: float = face(i)
	var center: Vector2 = sim.defense_position()
	for k in range(count):
		var side: float = 1.0 if k % 2 == 0 else -1.0
		var from: Vector2 = center + polar(randf_range(INNER, OUTER), at + side * SPAN)
		rigs.flying.append([from, polar(randf_range(180.0, 620.0), at + side * randf_range(.9, 1.9)), randf_range(.16, .4)])

func face(i: int) -> float:
	return angle + i * TAU / COUNT + (1.0 - seat[i]) * LOOSE_TURN

func ring_size() -> float:
	var squeeze: float = 0.0
	if phase == "charge":
		var t: float = minf(clock / CHARGE_TIME, 1.0)
		squeeze = SQUEEZE * t * t
	var unfolded: float = 1.0 if phase == "spent" else lerpf(.35, 1.0, ease_out(unfold))
	return unfolded * (1.0 - squeeze)

func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)

func faded() -> float:
	if phase == "spent":
		return 1.0 - smoothstep(.15, 1.0, clock / SPENT_TIME)
	return smoothstep(.15, .7, unfold)

func offset_of(i: int) -> float:
	var out: float = (1.0 - seat[i]) * LOOSE
	if phase == "spent":
		out += THROWN * ease_out(clock / SPENT_TIME)
	return out

func place(target: Node2D, i: int) -> void:
	var at: float = face(i)
	var size_now: float = ring_size()
	target.draw_set_transform(sim.defense_position() + polar(offset_of(i), at), at, Vector2(size_now, size_now))

func _draw() -> void:
	var a: float = faded()
	if a <= 0.0:
		return
	var center: Vector2 = sim.defense_position()
	var size_now: float = ring_size()
	draw_arc(center, (INNER - 24.0) * size_now, -angle * 1.6, -angle * 1.6 + TAU, 48, Color(field.DIM, .7 * a), 1.2, true)
	for k in range(COUNT):
		var tick: float = -angle * 1.6 + k * TAU / COUNT
		draw_line(center + polar((INNER - 30.0) * size_now, tick), center + polar((INNER - 18.0) * size_now, tick), Color(field.GREY, a), 2.0, true)
	for i in range(COUNT):
		var home: float = clampf(seat[i], 0.0, 1.0)
		var line: Color = field.GREY.lerp(field.INK, home)
		place(self, i)
		draw_colored_polygon(body, Color(field.BG, (.72 + .24 * home) * a))
		draw_polyline(edge, Color(line, (.55 + .45 * home) * a), 1.6, true)
		for slot in slots:
			draw_polyline(slot, Color(field.DIM, a), 1.2, true)
		draw_polyline(strip, Color(field.DIM, a), 2.0, true)
		draw_circle(polar(INNER + 30.0, -.38), 2.6, Color(field.GREY, a))
		draw_circle(polar(INNER + 30.0, .38), 2.6, Color(field.GREY, a))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_light() -> void:
	var a: float = faded()
	var center: Vector2 = sim.defense_position()
	var size_now: float = ring_size()
	var t: float = minf(clock / CHARGE_TIME, 1.0) if phase == "charge" else 0.0
	var heat: float = minf(1.0, .1 * seated_count() + t * .8) * a
	if phase == "spent":
		heat = a * a
	if heat > 0.0:
		var glow_r: float = 46.0 + 150.0 * heat
		light.draw_texture_rect(field.GlowTexture, Rect2(center - Vector2.ONE * glow_r, Vector2.ONE * glow_r * 2.0), false, Color(1.0, .94, .78, heat))
	for r in rush:
		var way: Vector2 = polar(1.0, r[0])
		light.draw_line(center + way * float(r[1]), center + way * (float(r[1]) + 34.0), Color(field.ACCENT, .75), 1.8, true)
	if a <= 0.0:
		return
	for i in range(COUNT):
		var at: float = face(i)
		if t > 0.0:
			var from: Vector2 = center + polar((INNER - 12.0) * size_now, at)
			light.draw_line(from, center, Color(1.0, .94, .78, t * .7), 1.0 + t * 3.0, true)
			var trail: float = spin * .035
			light.draw_arc(center, (OUTER + TOOTH * .5) * size_now, at - trail, at, 12, Color(field.ACCENT, t * .5), 6.0, true)
		if landed[i] and landed[(i + 1) % COUNT]:
			# Two seated neighbours bridge the gap between them; the fifth closes the ring.
			var bridge: float = at + TAU / COUNT
			light.draw_arc(center, COIL * size_now, at + SPAN - .08, bridge - SPAN + .08, 6, Color(field.ACCENT, a), 2.4, true)
		place(light, i)
		if flash[i] > 0.0:
			light.draw_colored_polygon(body, Color(field.ACCENT, flash[i] * .55 * a))
			light.draw_polyline(edge, Color(1.0, .96, .86, flash[i] * a), 2.4, true)
		if landed[i]:
			light.draw_polyline(strip, Color(field.ACCENT, a), 2.8, true)
		light.draw_set_transform_matrix(Transform2D.IDENTITY)
