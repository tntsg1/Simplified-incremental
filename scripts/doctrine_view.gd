extends Control
# The main protocol (TODO 399 step 3, design/尺度跃迁重构.md §4), in the game's own pick language —
# the Core Siege upgrade pick (core_siege.gd draw_pick, TODO 373): a heading over the core, three
# cards left / up / right with their arrow keys, a plain ink mark, the name, a grey line and the core
# big upgrade in gold. Arrow keys or a click take one: the other two shatter, the taken one flares,
# flies onto the core and lands (white flash, rings, sparks). Pared down (user 11-29): nothing else
# on the cards; once a protocol is held only the NEXT specialisation shows, one line under them.

const Catalog = preload("res://scripts/catalog.gd")
const Protocol = preload("res://scripts/protocol.gd")
const SIDE := 430.0     # card spacing, as the siege pick
const FLY := .14        # the taken card flares this long ...
const HIT := .58        # ... and lands on the core at this time
const LEN := 1.25       # the whole take
const FADE := .25       # opening / closing fade

var game: Control
var field
var sim
var clock: float = 0.0
var leaving: float = -1.0
var hover: int = -1
var hover_t: Array = [0.0, 0.0, 0.0]
var chosen: int = -1        # the card being taken
var take_t: float = 0.0
var first: bool = false
var buy_rects: Array = []   # [Rect2, spec id] per branch line
var bought_id: String = ""
var bought_t: float = -1.0
var embedded: bool = false   # TODO 438: a page inside the upgrades, not its own window

func setup(g: Control) -> void:
	game = g
	field = g.field
	sim = g.sim
	first = sim.protocol == ""
	mouse_filter = Control.MOUSE_FILTER_STOP
	game.audio.ui("ui_open")

func middle() -> Vector2:
	if embedded:
		return get_viewport_rect().size * .5 + Vector2(0, 20)
	return game.field_core_screen()

func card_at(k: int) -> Vector2:
	return middle() + Vector2((k - 1) * SIDE, 40.0)

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	clock += delta
	hover = -1
	if chosen < 0 and leaving < 0.0:
		var m: Vector2 = get_local_mouse_position()
		for k in range(3):
			if Rect2(card_at(k) + Vector2(-SIDE * .45, -190.0), Vector2(SIDE * .9, 380.0)).has_point(m):
				hover = k
	for k in range(3):
		hover_t[k] = move_toward(float(hover_t[k]), 1.0 if k == hover else 0.0, delta * 6.0)
	if bought_t >= 0.0:
		bought_t += delta
	if chosen >= 0:
		take_t += delta
		if take_t >= LEN and first and not embedded:
			leaving = maxf(leaving, 0.0)
		elif take_t >= LEN:
			first = false
			chosen = -1  # reopened from the panel: stay, the new one now held
	if leaving >= 0.0:
		leaving += delta
		if leaving >= FADE:
			game.close_doctrine_view()
			return
	queue_redraw()

func close() -> void:
	if sim.protocol == "" or chosen >= 0:
		return  # the first time, one must be taken
	if leaving < 0.0:
		leaving = 0.0

func take(k: int) -> void:
	if chosen >= 0 or leaving >= 0.0 or clock < .3:
		return
	var key: String = Civ.PROTOCOL_ORDER[k]
	if key == sim.protocol:
		return
	if not Civ.choose(sim, key):
		game.audio.ui("ui_deny")
		return
	chosen = k
	take_t = 0.0
	game.audio.ui("ui_click")
	get_tree().create_timer(HIT).timeout.connect(func(): game.audio.sfx("kill_big", 0.0, 1.0, true))

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT, KEY_A:
			take(0)
		KEY_UP, KEY_W:
			take(1)
		KEY_RIGHT, KEY_D:
			take(2)
		KEY_ESCAPE:
			if embedded:
				return  # the upgrades handle Esc
			close()
		_:
			return
	get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if embedded:
				game.tech_tree.show_page("circuit")
			else:
				close()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var row: Array = []
			for r in buy_rects:
				if Rect2(r[0]).has_point(event.position):
					row = r
			if not row.is_empty():
				if Civ.buy_spec(sim, str(row[1])):
					bought_t = 0.0
					bought_id = Civ.spec_branch(str(row[1]))
					game.audio.sfx("upgrade", 0.0, 1.0, true)
				else:
					game.audio.ui("ui_deny")
			elif hover >= 0:
				take(hover)
			elif sim.protocol != "" and chosen < 0 and not embedded:
				close()
		accept_event()

func next_spec() -> String:
	# The first branch's next stage that can be bought now ("" when none).
	for id in Civ.specs_of(sim.protocol):
		if Civ.spec_ready(sim, id):
			return id
	return ""

func centred(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var width: float = field.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(field.font, at - Vector2(width * .5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	var mid: Vector2 = middle()
	var t: float = take_t
	var show: float = smoothstep(0.0, FADE, clock) * (1.0 - smoothstep(0.0, FADE, leaving if leaving >= 0.0 else 0.0))
	# The veil, as the siege pick: it opens once the card is on its way, so the core it lands on shows.
	var veil: float = .97 * show
	if chosen >= 0:
		veil = .97 * show * (1.0 - smoothstep(FLY, HIT, t) * .55) * (1.0 - smoothstep(HIT + .2, LEN, t) * (1.0 if first else .0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(field.BG, veil))
	var head_a: float = show if chosen < 0 else show * (1.0 - smoothstep(0.0, .15, t))
	var head: String = game.words("第 %d 章 · 选一个主协议", "Chapter %d · choose a main protocol") % (sim.stage + 1) if first else game.words("主协议", "Main protocol")
	centred(head, mid + Vector2(0.0, -290.0), 30, Color(field.INK, head_a))
	if first:
		centred(game.words("方向键或鼠标点击选择 · 核心大升级科研价 −30%", "Arrow keys or click · core big upgrade −30% research"), mid + Vector2(0.0, -255.0), 15, Color(field.DIM, head_a))
	for k in range(3):
		var at: Vector2 = card_at(k)
		# Opening: the cards rise in one after another.
		var rise: float = smoothstep(0.0, 1.0, clampf((clock - .08 - k * .06) / .3, 0.0, 1.0))
		if chosen < 0:
			var lift: float = float(hover_t[k])
			var calm: float = 1.0 - .3 * (1.0 - lift) * (1.0 if hover >= 0 else 0.0)
			draw_card(k, at + Vector2(0.0, -12.0 * lift + 24.0 * (1.0 - rise)), show * calm * rise, lift)
		elif k != chosen:
			draw_shatter(k, at, t)
		else:
			draw_flight(k, at, t, mid)
	if chosen >= 0 and t >= HIT:
		draw_landing(chosen, mid, t - HIT)
	if chosen < 0:
		draw_strip(mid + Vector2(0.0, 268.0), show)

func draw_card(k: int, at: Vector2, alpha: float, lift: float) -> void:
	# The key that takes it, then its mark, its name, its line and its core big upgrade.
	var key: String = Civ.PROTOCOL_ORDER[k]
	var info: Dictionary = Civ.PROTOCOLS[key]
	var held: bool = sim.protocol == key
	var way: Vector2 = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT][k]
	if lift > 0.0 or held:
		draw_texture_rect(field.GlowTexture, Rect2(at + Vector2(-170.0, -210.0), Vector2(340.0, 340.0)), false, Color(1.0, .92, .7, (.16 * lift + (.08 if held else 0.0)) * alpha))
	if not held:
		key_glyph(at + Vector2(0.0, -190.0), way, Color(field.ACCENT.lerp(Color.WHITE, .35 * lift), alpha))
	else:
		centred(game.words("当前", "HELD"), at + Vector2(0.0, -182.0), 16, Color(field.ACCENT, alpha))
	# The vignette, larger, on a soft pool of light; the hovered / held one brightest.
	var vc: Vector2 = at + Vector2(0.0, -72.0)
	var bright: float = maxf(lift, .6 if held else 0.0)
	draw_texture_rect(field.GlowTexture, Rect2(vc - Vector2(230.0, 140.0), Vector2(460.0, 280.0)), false, Color(1.0, .88, .62, (.09 + .12 * bright) * alpha))
	draw_set_transform(vc, 0.0, Vector2.ONE * (1.3 + .08 * lift))
	vignette(key, Vector2.ZERO, alpha, maxf(lift, .6 if held else 0.0))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var code: String = "PROTOCOL %02d  ·  %s" % [k + 1, str(info.n[1]).to_upper()]
	centred(code, at + Vector2(0.0, 26.0), 13, Color(field.INK, .55 * alpha))
	var title: String = game.words(str(info.n[0]), str(info.n[1]))
	centred(title, at + Vector2(0.0, 58.0), 26, Color(field.ACCENT if held else field.INK, alpha))
	var line: String = game.words(str(info.d[0]), str(info.d[1]))
	draw_multiline_string(field.font, at + Vector2(-(SIDE - 70.0) * .5, 96.0), line, HORIZONTAL_ALIGNMENT_CENTER, SIDE - 70.0, 18, 2, Color(field.INK, .72 * alpha))
	var card: Dictionary = Protocol.CARDS.get(str(info.core), {})
	var core_name: String = game.words(str(card.n[0]), str(card.n[1])) if not card.is_empty() else str(info.core)
	var core_col: Color = Color(field.ACCENT, alpha) if (held or lift > .5) else Color(field.DIM, alpha)
	centred(game.words("核心 · %s", "Core · %s") % core_name, at + Vector2(0.0, 134.0), 16, core_col)
	if lift > 0.0:
		# Under the hovered card, a hairline that says it is the one a click takes.
		var w: float = 90.0 * lift
		draw_line(at + Vector2(-w, 168.0), at + Vector2(w, 168.0), Color(field.ACCENT, .8 * lift * alpha), 1.5, true)

func draw_strip(at: Vector2, alpha: float) -> void:
	# The held protocol's three branches (6.2): one line each, only its next stage — the name, what
	# it does and its price, or the chapter it opens in. No full tree here (design v2 rule 5).
	buy_rects = []
	if sim.protocol == "":
		return
	var a: float = alpha * smoothstep(.25, .5, clock)
	var f = field.font
	var m: Vector2 = get_local_mouse_position()
	var branches: Array = Civ.BRANCHES[sim.protocol]
	# One column layout for all three lines: widest text sets where the price column starts.
	var max_tw: float = 0.0
	var max_bw: float = 0.0
	for k2 in range(branches.size()):
		var id2: String = Civ.next_in_branch(sim, str(branches[k2][0]))
		if id2 != "":
			var sp2: Dictionary = Civ.SPECS[id2]
			max_tw = maxf(max_tw, f.get_string_size(game.words(str(sp2.n[0]), str(sp2.n[1])) + "  " + game.words(str(sp2.d[0]), str(sp2.d[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		max_bw = maxf(max_bw, 130.0)
	var x: float = at.x - (150.0 + max_tw + 40.0 + max_bw) * .5
	for k in range(branches.size()):
		var br: String = str(branches[k][0])
		var y: float = at.y + k * 34.0
		var have: int = 0
		for s in range(1, 5):
			if ("%s_%s_%d" % [sim.protocol, br, s]) in sim.specs:
				have += 1
		var label: String = game.words(str(branches[k][1][0]), str(branches[k][1][1]))
		var dots: String = "●".repeat(have) + "○".repeat(4 - have)
		var id: String = Civ.next_in_branch(sim, br)
		var text: String
		var tail: String = ""
		var can: bool = false
		if id == "":
			text = game.words("已完成", "complete")
		else:
			var spec: Dictionary = Civ.SPECS[id]
			text = game.words(str(spec.n[0]), str(spec.n[1])) + "  " + game.words(str(spec.d[0]), str(spec.d[1]))
			if not Civ.spec_open(sim, id):
				tail = game.words("第 %d 章开放", "opens in ch. %d") % (int(Civ.SPEC_OPEN[Civ.spec_stage(id) - 1]) + 1)
			else:
				can = sim.research + 0.00001 >= Civ.spec_cost(id)
				tail = game.words("购买 · 科研 %s", "Buy · %s research") % Catalog.number(Civ.spec_cost(id))
		var lw: float = 150.0
		var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var bw: float = f.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(f, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(field.INK, a))
		draw_string(f, Vector2(x + 52.0, y), dots, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(field.ACCENT, a))
		draw_string(f, Vector2(x + lw, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(field.GREY if id != "" else field.ACCENT, a))
		if tail == "":
			continue
		var px: float = x + lw + max_tw + 40.0
		var rect := Rect2(Vector2(px - 10.0, y - 22.0), Vector2(bw + 20.0, 32.0))
		var open: bool = id != "" and Civ.spec_open(sim, id)
		if open:
			buy_rects.append([rect, id])
		var hot: bool = can and rect.has_point(m)
		var pop: float = clampf(1.0 - bought_t / .5, 0.0, 1.0) if bought_t >= 0.0 and bought_id == br else 0.0
		if pop > 0.0:
			draw_texture_rect(field.GlowTexture, Rect2(rect.get_center() - Vector2.ONE * 70.0, Vector2.ONE * 140.0), false, Color(1.0, .92, .7, .5 * pop * a))
		draw_string(f, Vector2(px, y), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(field.ACCENT if can else field.DIM, a))
		if hot:
			draw_line(Vector2(px, y + 7.0), Vector2(px + bw, y + 7.0), Color(field.ACCENT, .8 * a), 1.5, true)

func draw_shatter(k: int, at: Vector2, t: float) -> void:
	# The cards not taken break into shards that fly apart and go out.
	var q: float = clampf(t / .5, 0.0, 1.0)
	if q >= 1.0:
		return
	var fade: float = 1.0 - q
	if t < .06:
		draw_card(k, at, 1.0 - t / .06, 0.0)
	var out: float = 1.0 - pow(1.0 - q, 2.0)
	for j in range(16):
		var a: float = j * 2.399 + k * 1.3
		var d: Vector2 = Vector2.from_angle(a)
		var origin: Vector2 = at + Vector2(sin(j * 3.7) * 120.0, cos(j * 2.3) * 140.0 - 20.0)
		var p: Vector2 = origin + d * out * (90.0 + 60.0 * (j % 4)) + Vector2(0.0, 160.0 * q * q)
		var s: float = 6.0 + 5.0 * (j % 3)
		var spin: float = a + q * (6.0 + j % 5)
		draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(spin) * s, p + Vector2.from_angle(spin + 2.3) * s * .6, p + Vector2.from_angle(spin - 2.1) * s * .8]), Color(field.INK if j % 3 else field.GREY, .8 * fade))

func draw_flight(k: int, at: Vector2, t: float, mid: Vector2) -> void:
	var key: String = Civ.PROTOCOL_ORDER[k]
	if t < FLY:
		# It flares where it is first.
		var f: float = t / FLY
		draw_texture_rect(field.GlowTexture, Rect2(at + Vector2(-180.0, -220.0), Vector2(360.0, 360.0)), false, Color(1.0, .92, .7, .5 * (1.0 - f)))
		draw_card(k, at + Vector2(0.0, -12.0 - 10.0 * f), 1.0, 1.0)
		return
	if t >= HIT:
		return
	# Then along an arc onto the core, shrinking, a white trail behind it.
	var u: float = (t - FLY) / (HIT - FLY)
	var e: float = u * u * (3.0 - 2.0 * u)
	var from: Vector2 = at + Vector2(0.0, -40.0)
	var top: Vector2 = (from + mid) * .5 + Vector2(0.0, -180.0)
	var pos: Vector2 = from.lerp(top, e).lerp(top.lerp(mid, e), e)
	for j in range(8):
		var back: float = maxf(0.0, e - j * .035)
		var tp: Vector2 = from.lerp(top, back).lerp(top.lerp(mid, back), back)
		draw_circle(tp, 7.0 * (1.0 - j / 8.0), Color(1, 1, 1, .5 * (1.0 - j / 8.0)))
	draw_texture_rect(field.GlowTexture, Rect2(pos - Vector2.ONE * 90.0, Vector2.ONE * 180.0), false, Color(1.0, .92, .7, .45))
	draw_set_transform(pos, e * TAU, Vector2.ONE * lerpf(1.5, .75, e))
	glyph(self, key, Vector2.ZERO, Color(field.INK, 1.0))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_landing(k: int, mid: Vector2, v: float) -> void:
	# On the core: a white flash, the mark slammed home with a little overshoot, two rings and
	# sparks running out across the field.
	var left: float = LEN - HIT
	var fade: float = 1.0 - clampf(v / left, 0.0, 1.0)
	if v < .25:
		var f: float = 1.0 - v / .25
		draw_texture_rect(field.GlowTexture, Rect2(mid - Vector2.ONE * 260.0, Vector2.ONE * 520.0), false, Color(1, 1, 1, .85 * f))
		draw_circle(mid, 70.0 + 60.0 * (1.0 - f), Color(1, 1, 1, .35 * f * f))
	var slam: float = .75 * (1.0 + .45 * exp(-v * 10.0) * cos(v * 26.0))
	draw_set_transform(mid, 0.0, Vector2.ONE * slam)
	glyph(self, Civ.PROTOCOL_ORDER[k], Vector2.ZERO, Color(field.ACCENT, fade))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for j in range(2):
		var q: float = clampf((v - j * .08) / .6, 0.0, 1.0)
		if q > 0.0 and q < 1.0:
			var out: float = 1.0 - pow(1.0 - q, 3.0)
			draw_arc(mid, 60.0 + (j * 120.0 + 260.0) * out, 0.0, TAU, 96, Color(field.ACCENT if j == 0 else field.INK, .9 * (1.0 - q)), 3.0 * (1.0 - q) + .8, true)
	var s: float = clampf(v / .45, 0.0, 1.0)
	if s < 1.0:
		for j in range(18):
			var d: Vector2 = Vector2.from_angle(j * TAU / 18.0 + .2)
			var a0: float = 70.0 + 300.0 * (1.0 - pow(1.0 - s, 2.0))
			draw_line(mid + d * a0, mid + d * (a0 + 60.0 * (1.0 - s)), Color(1, 1, 1, 1.0 - s), 2.0, true)

func key_glyph(at: Vector2, way: Vector2, color: Color) -> void:
	var side: Vector2 = way.orthogonal()
	var arrow := PackedVector2Array([at + way * 22.0, at + side * 18.0, at + side * 7.0, at + side * 7.0 - way * 20.0, at - side * 7.0 - way * 20.0, at - side * 7.0, at - side * 18.0])
	draw_colored_polygon(arrow, color)

static func glyph(ci: CanvasItem, key: String, at: Vector2, color: Color) -> void:
	# A plain mark for each protocol, drawn like the siege pick's perk marks (about 100 px across).
	match key:
		"volley":
			# Three rounds side by side, heading up and right.
			for k in range(3):
				var o: Vector2 = Vector2(-14.0, 14.0) * (k - 1)
				ci.draw_line(at + o + Vector2(-30.0, 22.0), at + o + Vector2(14.0, -18.0), color, 2.0, true)
				var tip: Vector2 = at + o + Vector2(24.0, -27.0)
				ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-16.0, 4.0), tip + Vector2(-4.0, 16.0)]), color)
		"arc":
			ci.draw_polyline(PackedVector2Array([at + Vector2(-40.0, 4.0), at + Vector2(-18.0, -22.0), at + Vector2(-2.0, 12.0), at + Vector2(16.0, -24.0), at + Vector2(40.0, 2.0)]), color, 4.0, true)
			ci.draw_circle(at + Vector2(-40.0, 4.0), 5.0, color)
			ci.draw_circle(at + Vector2(40.0, 2.0), 5.0, color)
		"blast":
			ci.draw_arc(at, 22.0, 0.0, TAU, 40, color, 2.0, true)
			for k in range(8):
				var way: Vector2 = Vector2.from_angle(k * PI * .25 + PI / 8.0)
				ci.draw_line(at + way * 30.0, at + way * 46.0, color, 2.0, true)
			ci.draw_circle(at, 7.0, color)

# --- Vignettes: each protocol played out in miniature, in the battlefield's own drawing ---------
func glow(p: Vector2, r: float, col: Color) -> void:
	draw_texture_rect(field.GlowTexture, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, col)

func foe(p: Vector2, r: float, sides: int, rot: float, a: float, hit: float) -> void:
	# A threat as the field draws it: dark fill, ink edge; a hit turns it white-hot and lights it.
	if a <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in range(sides):
		pts.append(p + Vector2.from_angle(rot + i * TAU / sides) * r)
	if hit > 0.0:
		glow(p, r * 3.2, Color(1, .9, .65, .55 * hit * a))
	draw_colored_polygon(pts, Color(field.BG.lerp(Color.WHITE, .55 * hit), .95 * a))
	pts.append(pts[0])
	draw_polyline(pts, Color(field.INK.lerp(Color.WHITE, hit), (.9 + .1 * hit) * a), 1.7 + 1.2 * hit, true)

func burst(p: Vector2, q: float, r: float, a: float, tint: Color = Color(1, .85, .5)) -> void:
	# A kill: a flash, a ring out, a white core, shards flung and spinning.
	if q <= 0.0 or q >= 1.0:
		return
	var e: float = 1.0 - pow(1.0 - q, 3.0)
	var f: float = 1.0 - q
	glow(p, r * (3.0 + 2.0 * e), Color(tint, .8 * f * f * a))
	draw_arc(p, r * (.4 + 1.8 * e), 0, TAU, 32, Color(tint.lerp(Color.WHITE, .3), f * a), 2.4 * f + .6, true)
	draw_circle(p, r * .6 * f, Color(1, 1, 1, f * a))
	for j in range(7):
		var d := Vector2.from_angle(j * TAU / 7.0 + p.x * .013 + p.y * .007)
		var s0: Vector2 = p + d * r * (.5 + 2.2 * e)
		var spin: float = j + q * 7.0
		var s: float = r * .28 * f
		if s < .8:
			continue
		draw_colored_polygon(PackedVector2Array([s0 + Vector2.from_angle(spin) * s, s0 + Vector2.from_angle(spin + 2.2) * s * .6, s0 + Vector2.from_angle(spin - 2.0) * s * .7]), Color(field.INK.lerp(tint, .4), f * a))

func bolt(p0: Vector2, p1: Vector2, f: float, a: float, sd: int) -> void:
	# A jagged, flickering bolt with a branch, wide blue glow under a white core.
	var n: Vector2 = (p1 - p0).orthogonal().normalized()
	var pts := PackedVector2Array([p0])
	for j in range(1, 7):
		pts.append(p0.lerp(p1, j / 7.0) + n * sin(clock * 55.0 + j * 2.3 + sd * 1.7) * 7.0)
	pts.append(p1)
	draw_polyline(pts, Color(.45, .7, 1.0, .25 * f * a), 12.0, true)
	draw_polyline(pts, Color(.62, .84, 1.0, .6 * f * a), 4.5, true)
	draw_polyline(pts, Color(.95, .98, 1.0, f * a), 1.8, true)
	var m: Vector2 = pts[3]
	var tip: Vector2 = m + (n * (1.0 if sd % 2 == 0 else -1.0) * 18.0 + (p1 - p0).normalized() * 10.0)
	draw_polyline(PackedVector2Array([m, m.lerp(tip, .5) + n * 3.0, tip]), Color(.8, .92, 1.0, .7 * f * a), 1.2, true)

func floor_grid(c: Vector2, k: float) -> void:
	# The field's dot grid, fading out in an ellipse so each vignette sits in its own pool.
	for gx in range(-7, 8):
		for gy in range(-4, 5):
			var p := Vector2(gx * 20.0, gy * 20.0)
			var d: float = Vector2(p.x / 150.0, p.y / 85.0).length()
			if d < 1.0:
				draw_rect(Rect2(c + p, Vector2(1.6, 1.6)), Color(1, .95, .85, .1 * (1.0 - d) * k))

func vignette(key: String, c: Vector2, a: float, lift: float) -> void:
	# About 260 x 150 around c (before the card's scale). Loops every 2.4 s; a hovered one plays faster.
	var t: float = fmod(clock * (1.0 + .4 * lift) + {"volley": 0.0, "arc": .8, "blast": 1.6}[key], 2.4)
	var k: float = a * (.9 + .1 * lift)
	floor_grid(c, k)
	match key:
		"volley":
			var gun := c + Vector2(-84, 30)
			var home := c + Vector2(66, -14)
			# A fresh heavy target slides in from the right before each salvo.
			var slide: float = clampf((t - 1.85) / .5, 0.0, 1.0)
			var target: Vector2 = home
			var shots: Array = [.08, .24, .40, .56, .72]
			var hit: float = 0.0
			var hp: int = shots.size()
			for s in range(shots.size()):
				if t >= float(shots[s]) + .22:
					hp -= 1
					hit = maxf(hit, clampf(1.0 - (t - float(shots[s]) - .22) / .2, 0.0, 1.0))
			var shake: Vector2 = Vector2(sin(clock * 90.0), cos(clock * 77.0)) * 3.0 * hit
			var aim: float = (home - gun).angle()
			var fire: float = 0.0
			for s in range(shots.size()):
				var t0: float = float(shots[s])
				if t >= t0:
					fire = maxf(fire, clampf(1.0 - (t - t0) / .1, 0.0, 1.0))
			# Muzzle light, then the turret itself (the battlefield's own Mk IV twin mount).
			var muzzle: Vector2 = gun + Vector2.from_angle(aim) * 30.0
			glow(muzzle, 40.0, Color(1, .85, .5, .7 * fire * k))
			glow(gun, 70.0, Color(1, .85, .5, .12 * k))
			TurretArt.draw(self, gun, 19.0, aim, 4, ["twin_mount"], clock, 0.0, fire)
			# Shells: bright streaks with a hot head, from alternate barrels.
			for s in range(shots.size()):
				var t0: float = float(shots[s])
				var q: float = (t - t0) / .22
				if q > 0.0 and q < 1.0:
					var side: Vector2 = Vector2.from_angle(aim).orthogonal() * (5.0 if s % 2 == 0 else -5.0)
					var from: Vector2 = muzzle + side
					var to: Vector2 = home + side * .4
					var p: Vector2 = from.lerp(to, q)
					var dir: Vector2 = (to - from).normalized()
					draw_line(p - dir * 46.0, p, Color(field.ACCENT, .35 * k), 6.0, true)
					draw_line(p - dir * 30.0, p, Color(1, .95, .8, .9 * k), 2.2, true)
					glow(p, 14.0, Color(1, .9, .6, .8 * k))
				var h: float = (t - t0 - .22) / .35
				if h > 0.0 and h < 1.0 and s < shots.size() - 1:
					burst(home + Vector2(randf_seed(s) * 16.0 - 8.0, randf_seed(s + 7) * 16.0 - 8.0), h, 8.0, k)
			var down: float = clampf((t - .96) / .12, 0.0, 1.0)
			if down < 1.0:
				foe(target + shake, 27.0, 6, .3, k, hit)
				# Its armour: six plates round it, one knocked off per hit; cracks as it fails.
				for j in range(6):
					if j < hp + 1:
						var a0: float = .3 + j * TAU / 6.0 + .12
						draw_arc(target + shake, 34.0, a0, a0 + TAU / 6.0 - .24, 6, Color(field.ACCENT, .85 * k), 2.4, true)
				if hp <= 3:
					draw_polyline(PackedVector2Array([target + shake + Vector2(-14, -16), target + shake + Vector2(3, 0), target + shake + Vector2(-3, 18)]), Color(1, 1, 1, .8 * k), 1.6, true)
				if hp <= 1:
					draw_polyline(PackedVector2Array([target + shake + Vector2(3, 0), target + shake + Vector2(16, -8)]), Color(1, 1, 1, .8 * k), 1.6, true)
			# The kill: a big flash, a shock ring, a shower of shards.
			var boom: float = (t - .96) / .8
			if boom > 0.0 and boom < 1.0:
				glow(home, 120.0 * (1.0 - boom * .5), Color(1, .9, .7, .7 * pow(1.0 - boom, 2.0) * k))
			burst(home, boom, 22.0, k)
			if slide > 0.0:
				var from_x: Vector2 = home + Vector2(70.0 * (1.0 - slide), 0.0)
				foe(from_x, 27.0, 6, .3, k * slide, 0.0)
				for j in range(6):
					var a0: float = .3 + j * TAU / 6.0 + .12
					draw_arc(from_x, 34.0, a0, a0 + TAU / 6.0 - .24, 6, Color(field.ACCENT, .85 * k * slide), 2.4, true)
		"arc":
			var foes: Array = [Vector2(-80, 30), Vector2(-46, -26), Vector2(-6, 26), Vector2(32, -30), Vector2(66, 22), Vector2(104, -24), Vector2(126, 30)]
			var src: Vector2 = c + Vector2(-128, 48)
			var t0: float = .22
			var hop: float = .13
			# The emitter: a coil that charges, then fires.
			var charge: float = clampf(t / t0, 0.0, 1.0)
			var spend: float = clampf(1.0 - (t - t0) / .3, 0.0, 1.0) if t > t0 else 1.0
			glow(src, 26.0 + 30.0 * charge, Color(.62, .84, 1.0, (.25 + .55 * charge * spend) * k))
			draw_circle(src, 7.0, Color(field.BG, k))
			draw_arc(src, 7.0, 0, TAU, 20, Color(.8, .92, 1.0, k), 1.8, true)
			for j in range(3):
				var a0: float = clock * 4.0 + j * TAU / 3.0
				draw_arc(src, 12.0, a0, a0 + .9, 8, Color(.7, .88, 1.0, (.4 + .5 * charge) * k), 1.4, true)
			var back: float = clampf((t - 1.8) / .45, 0.0, 1.0)
			for i in range(foes.size()):
				var p: Vector2 = c + Vector2(foes[i])
				var since: float = t - (t0 + i * hop)
				var bob: Vector2 = Vector2(0.0, sin(clock * 2.0 + i) * 2.0)
				if since < .2:
					foe(p + bob, 11.0, 3, PI * .5 + i, k, clampf(1.0 - absf(since) / .12, 0.0, 1.0) if since > -.05 else 0.0)
				elif back > 0.0:
					foe(p + bob + Vector2(30.0 * (1.0 - back), 0.0), 11.0, 3, PI * .5 + i, k * back, 0.0)
				burst(p, (since - .15) / .5, 10.0, k, Color(.7, .88, 1.0))
			# The bolt jumps threat to threat; each jump flickers, then leaves a fading trace.
			for i in range(foes.size()):
				var p0: Vector2 = src if i == 0 else c + Vector2(foes[i - 1])
				var p1: Vector2 = c + Vector2(foes[i])
				var age: float = t - (t0 + i * hop)
				if age >= 0.0 and age < .45:
					bolt(p0, p1, 1.0 - age / .45, k, i)
					if age < .12:
						glow(p1, 34.0, Color(.85, .95, 1.0, (1.0 - age / .12) * k))
		"blast":
			var foes: Array = [Vector2(-6, 2), Vector2(-50, -24), Vector2(34, -28), Vector2(-46, 30), Vector2(46, 24), Vector2(-96, 2), Vector2(92, -4), Vector2(2, 38), Vector2(-4, -40)]
			var orange := Color(1, .62, .28)
			# The trigger: one shell comes in and the first one goes.
			var t_in: float = clampf(t / .3, 0.0, 1.0)
			if t < .3:
				var from: Vector2 = c + Vector2(-140, 70)
				var to: Vector2 = c + Vector2(foes[0])
				var p: Vector2 = from.lerp(to, t_in)
				var dir: Vector2 = (to - from).normalized()
				draw_line(p - dir * 34.0, p, Color(field.ACCENT, .4 * k), 5.0, true)
				draw_line(p - dir * 20.0, p, Color(1, .95, .8, k), 2.0, true)
				glow(p, 12.0, Color(1, .9, .6, .8 * k))
			var back: float = clampf((t - 1.0) / .9, 0.0, 1.0)
			for i in range(foes.size()):
				var rel: Vector2 = Vector2(foes[i])
				var p: Vector2 = c + rel
				var when: float = .3 + rel.distance_to(Vector2(foes[0])) / 100.0 * .38
				var since: float = t - when
				if since < 0.0:
					var warn: float = clampf(1.0 - (-since) / .12, 0.0, 1.0)
					foe(p, 12.0, 4, .7 + i, k, warn * .6)
				else:
					if back > 0.0:
						# The next group drifts in from outside while the last one burns out.
						foe(c + rel * (1.0 + .5 * (1.0 - back)), 12.0, 4, .7 + i, k * back, 0.0)
					var q: float = since / .6
					if q < 1.0:
						var e: float = 1.0 - pow(1.0 - q, 2.0)
						glow(p, 24.0 + 26.0 * e, Color(orange, .7 * (1.0 - q) * k))
						draw_arc(p, 8.0 + 30.0 * e, 0, TAU, 36, Color(1, .8, .5, .8 * (1.0 - q) * k), 2.8 * (1.0 - q) + .6, true)
					burst(p, q, 12.0, k, orange)
			# Embers drifting up from where they were.
			if t > .5 and t < 1.9:
				var em: float = (t - .5) / 1.4
				for j in range(14):
					var base: Vector2 = c + Vector2(foes[j % foes.size()]) + Vector2(sin(j * 3.1) * 10.0, 0.0)
					var ep: Vector2 = base + Vector2(sin(j + clock * 2.0) * 6.0, -50.0 * em * (.6 + .4 * fmod(j * .37, 1.0)))
					draw_circle(ep, 1.6, Color(1, .75, .4, .8 * (1.0 - em) * k))

func randf_seed(n: int) -> float:
	return fmod(absf(sin(n * 12.9898) * 43758.5453), 1.0)
