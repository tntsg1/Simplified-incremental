extends Control
# Expedition (TODO 502): the way back into a kept run, animated. The kept run's scale behind, its sky pushing in
# slowly (the battlefield of that scale, dimmed, under a drift of stars coming towards the eye); the card rising
# from below (ease-out-expo), its lines one after another, the points and the core counting up from 0; the
# fleet's flagship (run_fleet_3d.gd, read only) swinging slowly at its side; the two buttons fading and rising in
# turn. Leaving is a jump: the stars stretch into streaks, the card goes, a white flash, and the next screen
# comes out of the white. Any key or click skips the opening; with reduced motion it all simply stands there.
# Its words are made in run_main.gd build_entry (the copy files keep their keys); this only moves them.
const F3 = preload("res://scripts/run/run_fleet_3d.gd")
const INK := Color("ededed")
const GOLD := Color("ffc94d")
const RED := Color("ff7f72")
const VW := 1600.0
const VH := 900.0
const CARD := Rect2(560, 238, 480, 330)
const INTRO := 1.85            # the opening, start to end
const LEAVE := .55             # the jump out, to the white

var game = null
var motion: bool = true
var t: float = 0.0
var done: bool = false         # the opening has played (or been skipped)
var leaving: float = -1.0
var on_left: Callable
var card: Control
var card_fill: Color = Color(.06, .06, .06, .82)
var title: Label
var lines: Array = []          # Labels inside the card, in the order they come in
var buttons: Array = []        # the two buttons
var hint: Label
var counter: Callable           # (money, hp) -> the points-and-core line
var money: int = 0
var hp: int = 0
var count_label: Label
var ship_view: TextureRect = null
var vp: SubViewport = null
var ship: Node3D = null
var ship_ph: float = 0.0
var stars: Array = []          # {a, r, s, b}: angle, distance from the middle (0..1), size, brightness
var sky_t: float = 0.0          # the sky's own clock (frame time: the same in a film as live)
var shake: float = 0.0
var warn: float = 0.0
var catcher: Control = null    # takes a click during the opening (it skips, never presses a button)
var rest: Dictionary = {}      # node -> its resting position

func setup(g, fleet: String, use_motion: bool) -> void:
	game = g
	motion = use_motion
	size = Vector2(VW, VH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 502
	for i in 240:
		stars.append({"a": rng.randf() * TAU, "r": rng.randf(), "s": rng.randf_range(.6, 2.0), "b": rng.randf_range(.25, .9)})
	card = Control.new()
	card.position = CARD.position
	card.size = CARD.size
	card.pivot_offset = CARD.size * .5
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func():
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(14)
		sb.bg_color = card_fill.lerp(Color(.32, .05, .03, .9), clampf(warn, 0.0, 1.0) * .6)
		card.draw_style_box(sb, Rect2(Vector2.ZERO, card.size))
		card.draw_rect(Rect2(Vector2(card.size.x * .2, 0), Vector2(card.size.x * .6, 2.0)), Color(GOLD, .7)))
	add_child(card)
	if F3.live_ok() and fleet != "":
		# the flagship, live in a view of its own (run_fleet_3d's stage and ship, never changed here)
		vp = F3.stage(Vector2i(380, 250), 22.0)
		add_child(vp)
		ship = F3.build(fleet)
		vp.add_child(ship)
		ship_ph = F3.stage_phase(fleet)
		ship_view = TextureRect.new()
		ship_view.texture = vp.get_texture()
		ship_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ship_view.stretch_mode = TextureRect.STRETCH_SCALE
		ship_view.position = Vector2(150, 300)
		ship_view.size = Vector2(380, 250)
		ship_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(ship_view)
	if motion:
		catcher = Control.new()
		catcher.size = Vector2(VW, VH)
		catcher.position = Vector2.ZERO
		catcher.mouse_filter = Control.MOUSE_FILTER_STOP
		var cc: Control = catcher
		catcher.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed:
				cc.accept_event()
				skip())
		add_child(catcher)

func set_parts(title_label: Label, card_lines: Array, card_buttons: Array, hint_label: Label, count_line: Label, count_fn: Callable, money_now: int, hp_now: int) -> void:
	title = title_label
	lines = card_lines
	buttons = card_buttons
	hint = hint_label
	count_label = count_line
	counter = count_fn
	money = money_now
	hp = hp_now
	for n in [title, hint] + lines + buttons:
		if n != null:
			rest[n] = n.position
	for b in buttons:
		b.mouse_entered.connect(func(): lift(b, true))
		b.mouse_exited.connect(func(): lift(b, false))
	if catcher != null:
		move_child(catcher, -1)
	if not motion:
		finish_intro()
	else:
		apply(0.0)

static func expo(u: float) -> float:
	# ease-out-expo
	u = clampf(u, 0.0, 1.0)
	return 1.0 if u >= 1.0 else 1.0 - pow(2.0, -10.0 * u)

static func back(u: float) -> float:
	# a small overshoot as it settles
	u = clampf(u, 0.0, 1.0)
	var c: float = 1.4
	return 1.0 + (c + 1.0) * pow(u - 1.0, 3.0) + c * pow(u - 1.0, 2.0)

static func span(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)

func apply(x: float) -> void:
	# Everything where it stands at moment x of the opening.
	var c: float = expo(span(x, .12, 1.0))
	card.position = CARD.position + Vector2(0, 150.0 * (1.0 - c))
	card.modulate.a = span(x, .12, .5)
	if title != null:
		var ut: float = expo(span(x, 0.0, .7))
		title.modulate.a = ut
		title.position = rest[title] + Vector2(0, -18.0 * (1.0 - ut))
	for i in lines.size():
		var u: float = expo(span(x, .42 + .13 * i, .9 + .13 * i))
		lines[i].modulate.a = u
		lines[i].position = rest[lines[i]] + Vector2(0, 14.0 * (1.0 - u))
	var k: float = 1.0 - pow(1.0 - span(x, .62, 1.5), 3.0)
	if count_label != null and counter.is_valid():
		count_label.text = counter.call(int(round(money * k)), int(round(hp * k)))
	for i in buttons.size():
		var ub: float = span(x, .95 + .14 * i, 1.45 + .14 * i)
		buttons[i].modulate.a = ub
		buttons[i].position = rest[buttons[i]] + Vector2(0, 22.0 * (1.0 - back(ub)))
	if hint != null:
		hint.modulate.a = span(x, 1.4, 1.85)
	if ship_view != null:
		var us: float = expo(span(x, .3, 1.2))
		ship_view.modulate.a = us
		ship_view.position = Vector2(150 - 70.0 * (1.0 - us), 300)

func finish_intro() -> void:
	t = INTRO
	done = true
	apply(INTRO)
	if is_instance_valid(catcher):
		catcher.queue_free()
		catcher = null

func skip() -> void:
	if not done:
		finish_intro()

func lift(b: Control, up: bool) -> void:
	# a hovered button floats a little (its light is the button's own)
	if not done or leaving >= 0.0 or not rest.has(b):
		return
	if not motion:
		return
	var tw: Tween = b.create_tween()
	tw.tween_property(b, "position", rest[b] + Vector2(0, -4.0 if up else 0.0), .16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func alarm() -> void:
	# The new run's first click: the card shudders and warms to red (the words under it say why).
	shake = 1.0
	warn = 1.0
	card.queue_redraw()

func leave(then: Callable) -> void:
	# The jump: the stars stretch, the card goes, white; then the next screen (out of the white, run_main).
	if leaving >= 0.0:
		return
	finish_intro()
	on_left = then
	if not motion:
		then.call()
		return
	leaving = 0.0
	for b in buttons:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if motion:
		sky_t += delta
	if not done:
		t += delta
		apply(t)
		if t >= INTRO:
			finish_intro()
	if ship != null:
		ship_ph += delta * F3.SWAY
		F3.pose(ship, ship_ph, .5, 1.0)
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 2.6)
		card.position = CARD.position + Vector2(sin(shake * 40.0) * 10.0 * shake, 0)
	if warn > 0.0:
		warn = maxf(.35, warn - delta * 1.2)   # (it stays a little warm while the warning stands)
		card.queue_redraw()
	if leaving >= 0.0:
		leaving += delta
		var u: float = span(leaving, 0.0, LEAVE)
		card.scale = Vector2.ONE * (1.0 + .08 * u)
		card.modulate.a = 1.0 - u
		if title != null:
			title.modulate.a = 1.0 - u
		if hint != null:
			hint.modulate.a = 1.0 - u
		if ship_view != null:
			ship_view.modulate.a = 1.0 - u
			ship_view.position.x -= delta * 400.0 * u
		if leaving >= LEAVE and on_left.is_valid():
			var cb: Callable = on_left
			on_left = Callable()
			cb.call()
			return
	queue_redraw()

func _draw() -> void:
	# The sky pushing in: stars drifting out from the middle, a little faster with time; in the jump, streaks.
	var mid := Vector2(VW * .5, VH * .44)
	var jump: float = span(leaving, 0.0, LEAVE) if leaving >= 0.0 else 0.0
	for s in stars:
		var r: float = fmod(float(s.r) + sky_t * .018 * (.4 + float(s.r)) + jump * jump * 1.2 * (.3 + float(s.r)), 1.0)
		var dir := Vector2.from_angle(float(s.a))
		var p: Vector2 = mid + dir * r * 980.0
		var a: float = float(s.b) * clampf(r * 3.0, 0.0, 1.0)
		if leaving >= 0.0:
			var len: float = 4.0 + 160.0 * span(leaving, 0.0, LEAVE) * r
			draw_line(p - dir * len, p, Color(INK, a), float(s.s), true)
		else:
			draw_circle(p, float(s.s) * (.6 + r), Color(INK, a * .8))
	if leaving >= 0.0:
		var w: float = span(leaving, LEAVE * .45, LEAVE)
		draw_rect(Rect2(Vector2(-2000, -2000), Vector2(VW + 4000, VH + 4000)), Color(1, 1, 1, w))
