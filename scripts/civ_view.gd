extends Control
# The civilization network (TODO 399 step 2, redrawn 11-29: "the effects are poor, it has to look
# impressive"). A reactor at the centre burns the network's energy; around it, one ring per scale
# held (city, earth, ...), each with its node drawn as that scale in miniature; arcs of light carry
# energy from every node into the reactor. Only the scales held and the next one show. Opening:
# the reactor ignites, the rings unfold outward one by one, the nodes light, the energy starts to
# flow. Closing: it all draws back into the reactor. Click a node to see it; money expands it.

const Catalog = preload("res://scripts/catalog.gd")
const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)
const DIM := Color(.55, .55, .53)
const CLOSE := .32

var game: Control
var field
var sim
var clock: float = 0.0
var leaving: float = -1.0
var hover: int = -1
var picked: int = -1
var spots: Dictionary = {}     # stage -> node centre
var expand_rect := Rect2()
var expand_t: float = -1.0     # seconds since an expansion (its pulse)
var stars: Array = []
var node_k: float = 1.0   # nodes shrink as the network fills (nine nodes by chapter 10)
# The energy split (TODO 399 step 4): a triangle, one corner per direction; drag the point.
const SPLIT_COLORS: Array[Color] = [Color("ffc94d"), Color(.62, .84, 1.0), Color(.74, .95, .72)]
const TRI_R := 104.0
var dragging: bool = false
var corner_rects: Array = [Rect2(), Rect2(), Rect2()]
var split_t: float = -1.0      # seconds since the split last changed (its little flash)
var last_tiers: Array = [-1, -1, -1]   # 6.4: breakthroughs seen, so a new one flashes
var tier_t: Array = [9.0, 9.0, 9.0]
var module_rects: Dictionary = {}   # autonomy module -> its row (step 5)
var module_t: Dictionary = {}       # module -> seconds since toggled

func setup(g: Control) -> void:
	game = g
	field = g.field
	sim = g.sim
	mouse_filter = Control.MOUSE_FILTER_STOP
	picked = last_node()
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	for i in range(160):
		stars.append([rng.randf(), rng.randf(), rng.randf_range(.6, 1.8), rng.randf()])
	game.audio.ui("ui_open")
	game.audio.sfx("upgrade", -8.0, .6, true)

func last_node() -> int:
	var best: int = -1
	for key in sim.nodes:
		best = maxi(best, int(key))
	return best

func node_name(s: int) -> String:
	var title: String = TranslationServer.translate(str(sim.catalog.stages[s].title))
	return game.words("%s防御网", "%s grid") % title   # (TODO 525: the pair is the catalogue key, the name goes in after)

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	clock += delta
	if split_t >= 0.0:
		split_t += delta
	for key in module_t:
		module_t[key] = float(module_t[key]) + delta
	for i in range(3):
		tier_t[i] = float(tier_t[i]) + delta
	if expand_t >= 0.0:
		expand_t += delta
	if leaving >= 0.0:
		leaving += delta
		if leaving >= CLOSE:
			game.close_civ_view()
			return
	hover = -1
	var m: Vector2 = get_local_mouse_position()
	for s in spots:
		if Vector2(spots[s]).distance_to(m) < 60.0 * node_k:
			hover = int(s)
	queue_redraw()

func close() -> void:
	if leaving < 0.0:
		leaving = 0.0
		game.audio.ui("ui_close")

func tri_centre() -> Vector2:
	return Vector2(size.x - 275.0, size.y * .37)

func tri_corners() -> Array:
	var c: Vector2 = tri_centre()
	return [c + Vector2(0.0, -TRI_R), c + Vector2(-TRI_R * .866, TRI_R * .5), c + Vector2(TRI_R * .866, TRI_R * .5)]

func split_open() -> bool:
	return int(sim.stage) >= Civ.SPLIT_OPEN

func set_split_at(m: Vector2) -> void:
	# Barycentric weights of the mouse in the triangle, clamped inside, in 5% steps.
	var t: Array = tri_corners()
	var a: Vector2 = t[0]
	var v0: Vector2 = Vector2(t[1]) - a
	var v1: Vector2 = Vector2(t[2]) - a
	var v2: Vector2 = m - a
	var den: float = v0.x * v1.y - v1.x * v0.y
	var wb: float = (v2.x * v1.y - v1.x * v2.y) / den
	var wc: float = (v0.x * v2.y - v2.x * v0.y) / den
	var w: Array = [maxf(0.0, 1.0 - wb - wc), maxf(0.0, wb), maxf(0.0, wc)]
	var total: float = float(w[0]) + float(w[1]) + float(w[2])
	var out: Array = []
	for i in range(3):
		out.append(roundf(float(w[i]) / total * 20.0) / 20.0)
	var sum: float = float(out[0]) + float(out[1]) + float(out[2])
	if sum <= 0.0:
		return
	out = [float(out[0]) / sum, float(out[1]) / sum, float(out[2]) / sum]
	if out != sim.energy_split:
		sim.energy_split = out
		split_t = 0.0
		game.audio.sfx("ui_click", -10.0, 1.3, true)

func in_triangle(m: Vector2) -> bool:
	var c: Vector2 = tri_centre()
	return m.distance_to(c) < TRI_R * 1.05

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and dragging:
		set_split_at(event.position)
		accept_event()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		for key in module_rects:
			if Rect2(module_rects[key]).has_point(event.position) and Civ.module_open(sim, key):
				Civ.toggle_module(sim, key)
				module_t[key] = 0.0
				game.audio.ui("ui_click")
				accept_event()
				return
	if event.button_index == MOUSE_BUTTON_LEFT and split_open() and not sim.nodes.is_empty():
		for i in range(3):
			if Rect2(corner_rects[i]).has_point(event.position):
				var one: Array = [0.0, 0.0, 0.0]
				one[i] = 1.0
				sim.energy_split = one
				split_t = 0.0
				game.audio.ui("ui_click")
				accept_event()
				return
		if in_triangle(event.position):
			dragging = true
			set_split_at(event.position)
			accept_event()
			return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		close()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if expand_rect.has_point(event.position) and picked >= 0:
			if Civ.expand(sim, picked):
				expand_t = 0.0
				game.audio.sfx("upgrade", 0.0, 1.0, true)
			else:
				game.audio.ui("ui_deny")
		elif hover >= 0 and Civ.node_level(sim, hover) > 0:
			picked = hover
			game.audio.ui("ui_click")
		elif hover < 0:
			close()
	accept_event()

func wave_r(r_max: float) -> float:
	var q: float = fmod(maxf(clock - 1.0, 0.0), 2.2) / 1.4
	return -1000.0 if q >= 1.0 or clock < 1.0 else 90.0 + (r_max - 30.0) * (1.0 - pow(1.0 - q, 2.0))

static func ease_out(x: float) -> float:
	var k: float = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)

func _draw() -> void:
	var font: Font = game.font
	var w: float = size.x
	var h: float = size.y
	var out: float = ease_out(leaving / CLOSE) if leaving >= 0.0 else 0.0
	var show: float = ease_out(clock / .25) * (1.0 - out)
	draw_rect(Rect2(Vector2.ZERO, size), Color(.006, .006, .008, .995 * show))
	var core := Vector2(w * .5, h * .5)
	# A wide warm bloom behind the whole network, so the dark round it reads as depth.
	draw_texture_rect(field.GlowTexture, Rect2(core - Vector2(w * .42, h * .62), Vector2(w * .84, h * 1.24)), false, Color(1, .8, .45, .07 * show))
	# Deep field: slow stars drifting outward from the reactor.
	for st in stars:
		var ang: float = float(st[0]) * TAU
		var d: float = fmod(float(st[1]) + clock * .012 * float(st[2]), 1.0)
		var p: Vector2 = core + Vector2.from_angle(ang) * d * w * .62
		draw_circle(p, float(st[2]) * .7, Color(1, 1, 1, (.12 + .25 * float(st[3])) * d * show))
	var held: int = last_node()
	var shown: int = mini(held + 1, sim.STAGE_COUNT - 1)  # the held scales and the next one
	var rings: int = shown + 1
	node_k = clampf(4.5 / float(rings), .52, 1.0)
	var r_min: float = 150.0
	var r_max: float = minf(h * .41, w * .3)
	spots.clear()
	# The rings: held ones glow gold, the next one is dashed and breathes.
	for s in range(rings):
		var unfold: float = ease_out((clock - .22 - s * .1) / .35)
		var r_full: float = lerpf(r_min, r_max, float(s + 1) / float(rings)) if rings > 1 else (r_min + r_max) * .5
		var r: float = r_full * unfold * (1.0 - out)
		if r <= 1.0:
			continue
		var lit: bool = Civ.node_level(sim, s) > 0
		if lit:
			var flare: float = maxf(0.0, 1.0 - absf(wave_r(r_max) - r) / 40.0)
			draw_arc(core, r, 0, TAU, 160, Color(ACCENT, (.10 + .25 * flare) * show), 9.0 + 8.0 * flare, true)
			draw_arc(core, r, 0, TAU, 160, Color(ACCENT.lerp(Color.WHITE, .5 * flare), (.45 + .45 * flare) * show), 1.2 + 1.2 * flare, true)
			# A bright highlight sweeping round each held ring.
			var sw: float = clock * (.5 + .12 * s) * (1 if s % 2 == 0 else -1) + s * 2.1
			for j in range(6):
				var f0: float = j / 6.0
				draw_arc(core, r, sw + f0 * 1.05, sw + (f0 + 1.0 / 6.0) * 1.05, 6, Color(1, .92, .7, f0 * .9 * show), 1.4 + 1.6 * f0, true)
			# Ticks round the ring, slowly turning.
			for k in range(48):
				var a: float = k * TAU / 48.0 + clock * .03 * (1 if s % 2 == 0 else -1)
				var tick: float = 7.0 if k % 4 == 0 else 3.0
				draw_line(core + Vector2.from_angle(a) * (r - tick), core + Vector2.from_angle(a) * r, Color(ACCENT, .35 * show), 1.0, true)
		else:
			var br: float = .5 + .5 * sin(clock * 2.4)
			for k in range(72):
				if k % 2 == 0:
					var a0: float = k * TAU / 72.0 + clock * .05
					draw_arc(core, r, a0, a0 + TAU / 72.0, 4, Color(INK, (.18 + .14 * br) * show), 1.2, true)
		var angle: float = -PI * .5 + s * 1.15 + .35
		spots[s] = core + Vector2.from_angle(angle) * r_full * (1.0 - out)
	# Energy: an arc of light from every held node into the reactor, motes running along it.
	for s in range(held + 1):
		if Civ.node_level(sim, s) <= 0 or not spots.has(s):
			continue
		var flow: float = ease_out((clock - .55 - s * .1) / .4)
		if flow <= 0.0:
			continue
		var p0: Vector2 = spots[s]
		var ctrl: Vector2 = core + (p0 - core).rotated(.6) * .55
		var pts := PackedVector2Array()
		for j in range(25):
			var q: float = j / 24.0 * flow
			pts.append(p0.lerp(ctrl, q).lerp(ctrl.lerp(core, q), q))
		draw_polyline(pts, Color(ACCENT, .10 * show), 14.0, true)
		draw_polyline(pts, Color(ACCENT, .22 * show), 5.0, true)
		draw_polyline(pts, Color(1, .9, .62, .8 * show), 1.6, true)
		var rate: float = Civ.effective_node_yield(sim, s)
		var motes: int = 3 + mini(int(rate), 6)
		for j in range(motes):
			var q: float = fmod(clock * .55 + j / float(motes) + s * .13, 1.0) * flow
			var mp: Vector2 = p0.lerp(ctrl, q).lerp(ctrl.lerp(core, q), q)
			var q2: float = maxf(0.0, q - .05)
			var tail: Vector2 = p0.lerp(ctrl, q2).lerp(ctrl.lerp(core, q2), q2)
			draw_line(tail, mp, Color(1, .9, .6, .6 * show), 2.6, true)
			draw_texture_rect(field.GlowTexture, Rect2(mp - Vector2.ONE * 16.0, Vector2.ONE * 32.0), false, Color(1, .88, .55, .7 * show))
			draw_circle(mp, 2.8, Color(1, .98, .9, show))
	# The wave itself: a faint gold front running out across the rings.
	var wr: float = wave_r(r_max)
	if wr > 90.0 and wr < r_max + 60.0:
		var wf: float = 1.0 - wr / (r_max + 60.0)
		draw_arc(core, wr, 0, TAU, 160, Color(1, .9, .6, .35 * wf * show), 2.0, true)
		draw_arc(core, wr - 6.0, 0, TAU, 160, Color(1, .9, .6, .08 * wf * show), 12.0, true)
	draw_reactor(core, font, show, out)
	# Nodes on their rings.
	for s in spots:
		var pop: float = ease_out((clock - .4 - int(s) * .1) / .3)
		if pop > 0.0:
			draw_node(int(s), spots[s], pop * show, font)
	# Title and the picked node's card.
	draw_string(font, Vector2(70, 92), game.words("文明网络", "CIVILIZATION NETWORK"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(INK, .85 * show))
	draw_string(font, Vector2(70, 122), game.words("每打下一个尺度，它就成为替你供能的文明节点", "Every scale you hold becomes a node that powers you"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .45 * show))
	draw_card(font, show * ease_out((clock - .7) / .3))
	if not sim.nodes.is_empty():
		draw_split(font, show * ease_out((clock - .8) / .35))
		draw_modules(font, show * ease_out((clock - .9) / .35))

func draw_reactor(c: Vector2, font: Font, a: float, out: float) -> void:
	# The reactor: an ignition flash on opening, light shafts turning behind it, a hexagonal frame,
	# three segmented rings, and a clean dark heart with the energy in it.
	var ign: float = 1.0 - clampf(clock / .45, 0.0, 1.0)
	var e: float = Civ.energy(sim)
	var beat: float = .5 + .5 * sin(clock * 3.0)
	var wave_hit: float = maxf(0.0, 1.0 - fmod(maxf(clock - 1.0, 0.0), 2.2) / .35) if clock > 1.0 else 0.0
	var r: float = 92.0 * (1.0 - out * .7) * (1.0 + .04 * wave_hit)
	draw_texture_rect(field.GlowTexture, Rect2(c - Vector2.ONE * r * 4.2, Vector2.ONE * r * 8.4), false, Color(1, .78, .4, (.16 + .06 * beat + .12 * wave_hit) * a))
	# Shafts of light, slowly turning.
	for j in range(10):
		var ang: float = clock * .08 + j * TAU / 10.0
		var wid: float = .07 + .03 * sin(clock * 1.3 + j * 2.0)
		var ln: float = r * (2.6 + .5 * sin(clock * .9 + j))
		var shaft := PackedVector2Array([c + Vector2.from_angle(ang - wid) * r * .9, c + Vector2.from_angle(ang) * ln, c + Vector2.from_angle(ang + wid) * r * .9])
		draw_colored_polygon(shaft, Color(1, .85, .5, (.05 + .03 * beat) * a))
	if ign > 0.0:
		draw_texture_rect(field.GlowTexture, Rect2(c - Vector2.ONE * 420.0, Vector2.ONE * 840.0), false, Color(1, .96, .85, .9 * ign))
		draw_arc(c, 40.0 + 500.0 * (1.0 - ign), 0, TAU, 128, Color(1, .95, .8, .8 * ign), 3.0, true)
	# The hexagonal frame outside the rings, turning the other way.
	var hex := PackedVector2Array()
	for j in range(6):
		hex.append(c + Vector2.from_angle(j * TAU / 6.0 + PI / 6.0 - clock * .06) * r * 1.62)
	hex.append(hex[0])
	draw_polyline(hex, Color(ACCENT, .28 * a), 1.2, true)
	for j in range(6):
		draw_circle(hex[j], 2.6, Color(ACCENT, .8 * a))
	draw_circle(c, r, Color(.03, .022, .01, .96 * a))
	for k in range(3):
		var rr: float = r * (1.0 + .14 * k)
		var spin: float = clock * (.5 - .3 * k) * (1 if k % 2 == 0 else -1)
		for j in range(12):
			var a0: float = spin + j * TAU / 12.0
			draw_arc(c, rr, a0, a0 + TAU / 24.0, 6, Color(ACCENT.lerp(Color.WHITE, .3 * wave_hit), (.8 - .2 * k) * a), 2.4 - .5 * k, true)
	draw_arc(c, r, 0, TAU, 96, Color(ACCENT, a), 2.6, true)
	draw_arc(c, r - 7.0, 0, TAU, 96, Color(ACCENT, .25 * a), 1.0, true)
	# Inside: a soft warm core, then the number crisp over it.
	draw_texture_rect(field.GlowTexture, Rect2(c - Vector2.ONE * r * .9, Vector2.ONE * r * 1.8), false, Color(1, .8, .4, (.18 + .1 * beat) * a))
	var shown_e: float = e * ease_out((clock - .35) / .6)
	var num: String = ("%.1f" % shown_e) if shown_e < 10.0 else Catalog.number(shown_e)
	var nw: float = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x
	draw_string_outline(font, c + Vector2(-nw * .5, 12), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, 8, Color(.03, .02, .01, .85 * a))
	draw_string(font, c + Vector2(-nw * .5, 12), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(1, .97, .88, a))
	var unit: String = game.words("能源 / 秒", "energy / s")
	var uw: float = font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, c + Vector2(-uw * .5, 40), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ACCENT, a))
	# Firepower, the thing it all buys: a gold tag under the reactor.
	var lab: String = game.words("火力", "FIREPOWER")
	var mult: String = "×%.2f" % Civ.fire_mult(sim)
	var lw: float = font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var mw: float = font.get_string_size(mult, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var ty: float = r * 1.62 + 44.0
	var tx: float = c.x - (lw + 12.0 + mw) * .5
	draw_texture_rect(field.GlowTexture, Rect2(Vector2(c.x - 110.0, c.y + ty - 50.0), Vector2(220.0, 80.0)), false, Color(1, .85, .5, .14 * a))
	var halo := Color(.01, .008, .005, .9 * a)
	draw_string_outline(font, Vector2(tx, c.y + ty), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 8, halo)
	draw_string_outline(font, Vector2(tx + lw + 12.0, c.y + ty + 2.0), mult, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, halo)
	draw_string(font, Vector2(tx, c.y + ty), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(INK, .7 * a))
	draw_string(font, Vector2(tx + lw + 12.0, c.y + ty + 2.0), mult, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(ACCENT, a))

func draw_node(s: int, p: Vector2, a: float, font: Font) -> void:
	var lv: int = Civ.node_level(sim, s)
	var title: String = TranslationServer.translate(str(sim.catalog.stages[s].title))
	var on: bool = s == picked
	var hot: bool = s == hover
	if lv <= 0:
		# The next scale: a dashed halo, its miniature dimmed, "bring down its colossus".
		var br: float = .5 + .5 * sin(clock * 2.6)
		var rr: float = 38.0 * node_k
		draw_circle(p, rr, Color(.02, .02, .02, .9 * a))
		for j in range(16):
			var a0: float = clock * .4 + j * TAU / 16.0
			draw_arc(p, rr + 2.0 * br, a0, a0 + TAU / 32.0, 4, Color(ACCENT, (.45 + .3 * br) * a), 1.6, true)
		miniature(s, p, 25.0 * node_k, Color(INK, .5 * a))
		var tw: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, p + Vector2(-tw * .5, 64), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, .6 * a))
		var hint: String = game.words("击破本章巨型威胁", "defeat this chapter's colossus")
		var hw: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, p + Vector2(-hw * .5, 84), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT, .65 * a))
		return
	var pulse: float = clampf(1.0 - expand_t / .6, 0.0, 1.0) if expand_t >= 0.0 and on else 0.0
	var r: float = (48.0 + 1.5 * minf(lv, 8.0)) * node_k * (1.0 + .08 * float(hot) + .25 * pulse)
	draw_texture_rect(field.GlowTexture, Rect2(p - Vector2.ONE * r * 2.6, Vector2.ONE * r * 5.2), false, Color(1, .85, .5, (.22 + .2 * float(on) + .5 * pulse) * a))
	draw_circle(p, r, Color(.05, .04, .02, .95 * a))
	draw_arc(p, r, 0, TAU, 64, Color(ACCENT, a), 2.4 if on else 1.8, true)
	if on:
		draw_arc(p, r + 9.0, -clock, -clock + TAU * .7, 40, Color(ACCENT, .6 * a), 1.4, true)
	if pulse > 0.0:
		draw_arc(p, r + 60.0 * (1.0 - pulse), 0, TAU, 64, Color(1, .95, .8, .8 * pulse), 2.5, true)
	draw_texture_rect(field.GlowTexture, Rect2(p - Vector2.ONE * r * .9, Vector2.ONE * r * 1.8), false, Color(1, .8, .4, .2 * a))
	miniature(s, p, r * .7, Color(ACCENT, a))
	# A pip per breakthrough passed; a turning outer ring once it has its ability.
	var passed: int = 0
	for m in Civ.MILESTONES:
		if lv >= int(m):
			passed += 1
	for j in range(passed):
		var pa: float = -PI * .5 + (j - (passed - 1) * .5) * .22
		var pp: Vector2 = p + Vector2.from_angle(pa) * (r + 14.0)
		draw_colored_polygon(PackedVector2Array([pp + Vector2(0, -5), pp + Vector2(4, 0), pp + Vector2(0, 5), pp + Vector2(-4, 0)]), Color(1, .95, .75, a))
	if Civ.has_ability(sim, s):
		for j in range(8):
			var a0: float = -clock * .6 + j * TAU / 8.0
			draw_arc(p, r + 22.0, a0, a0 + TAU / 16.0, 6, Color(ACCENT, .7 * a), 1.6, true)

	# Level motes orbiting.
	var motes: int = mini(lv - 1, 10)
	for j in range(motes):
		var ang: float = clock * .9 + j * TAU / maxf(1.0, float(motes))
		draw_circle(p + Vector2.from_angle(ang) * (r + 6.0), 2.4, Color(ACCENT, .95 * a))
	var tw: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string_outline(font, p + Vector2(-tw * .5, r + 32), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, Color(.01, .008, .005, .9 * a))
	draw_string(font, p + Vector2(-tw * .5, r + 32), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(INK, a))
	var y: String = "Lv.%d · +%s/s" % [lv, Catalog.number(Civ.effective_node_yield(sim, s))]
	var yw: float = font.get_string_size(y, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string_outline(font, p + Vector2(-yw * .5, r + 55), y, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 8, Color(.01, .008, .005, .9 * a))
	draw_string(font, p + Vector2(-yw * .5, r + 55), y, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(ACCENT, a))

func miniature(s: int, c: Vector2, r: float, col: Color) -> void:
	draw_miniature(self, s, c, r, col, clock)

static func draw_miniature(ci: CanvasItem, s: int, c: Vector2, r: float, col: Color, clock: float) -> void:
	# Each scale in miniature, in line: what that chapter was.
	match s:
		0:  # city: a skyline
			var hs: Array = [.5, .9, .6, 1.0, .7, .45, .8]
			for i in range(hs.size()):
				var x: float = c.x - r * .9 + i * r * .27
				var top: float = c.y + r * .55 - float(hs[i]) * r
				ci.draw_rect(Rect2(Vector2(x, top), Vector2(r * .2, float(hs[i]) * r)), Color(col, col.a * .3))
				ci.draw_rect(Rect2(Vector2(x, top), Vector2(r * .2, float(hs[i]) * r)), Color(col, col.a * .9), false, 1.0)
				var rows: int = int(float(hs[i]) * 5.0)
				for wy in range(rows):
					if int(i * 7 + wy * 3 + int(clock * .7)) % 4 != 0:
						ci.draw_rect(Rect2(Vector2(x + r * .06, top + r * .1 + wy * r * .18), Vector2(r * .08, r * .07)), Color(1, .95, .8, col.a))
			ci.draw_line(Vector2(c.x - r, c.y + r * .55), Vector2(c.x + r, c.y + r * .55), col, 1.4, true)
		1:  # earth: a planet and its orbit
			ci.draw_circle(c, r * .42, Color(col, col.a * .25))
			ci.draw_arc(c, r * .42, 0, TAU, 32, col, 1.6, true)
			ci.draw_arc(c, r * .82, -.4, PI * 1.6, 32, Color(col, col.a * .7), 1.0, true)
			ci.draw_circle(c + Vector2.from_angle(clock * .8) * r * .82, 2.5, col)
		2:  # inner solar system: sun and three orbits
			ci.draw_circle(c, r * .22, col)
			for k in range(3):
				var rr: float = r * (.42 + .2 * k)
				ci.draw_arc(c, rr, 0, TAU, 32, Color(col, col.a * .5), 1.0, true)
				ci.draw_circle(c + Vector2.from_angle(clock * (1.2 - .3 * k) + k * 2.0) * rr, 2.0, col)
		3:  # outer: a ringed giant
			ci.draw_circle(c, r * .38, Color(col, col.a * .3))
			ci.draw_arc(c, r * .38, 0, TAU, 32, col, 1.6, true)
			ci.draw_set_transform(c, -.35, Vector2(1.0, .35))
			ci.draw_arc(Vector2.ZERO, r * .8, 0, TAU, 40, col, 2.0, true)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		4:  # oort cloud: a haze of points
			for k in range(22):
				var ang: float = k * 2.399 + clock * .1
				var d: float = r * (.3 + .6 * fmod(k * .618, 1.0))
				ci.draw_circle(c + Vector2.from_angle(ang) * d, 1.4, col)
		5:  # stellar neighbourhood: a cluster of stars
			for k in range(7):
				var p: Vector2 = c + Vector2.from_angle(k * 1.9) * r * (.2 + .55 * fmod(k * .37, 1.0))
				ci.draw_line(p - Vector2(r * .12, 0), p + Vector2(r * .12, 0), col, 1.2, true)
				ci.draw_line(p - Vector2(0, r * .12), p + Vector2(0, r * .12), col, 1.2, true)
		6:  # galaxy: a spiral
			for arm in range(2):
				var pts := PackedVector2Array()
				for k in range(20):
					var q: float = k / 19.0
					pts.append(c + Vector2.from_angle(arm * PI + q * 4.0 + clock * .2) * r * (.1 + .8 * q))
				ci.draw_polyline(pts, col, 1.6, true)
		7:  # supercluster: a web
			var nodes: Array = []
			for k in range(6):
				nodes.append(c + Vector2.from_angle(k * 1.05 + .3) * r * (.35 + .4 * fmod(k * .53, 1.0)))
			for k in range(6):
				ci.draw_line(nodes[k], nodes[(k + 2) % 6], Color(col, col.a * .6), 1.0, true)
				ci.draw_circle(nodes[k], 2.2, col)
		8:  # observable universe: a sphere of lines
			ci.draw_arc(c, r * .8, 0, TAU, 40, col, 1.6, true)
			for k in range(3):
				ci.draw_set_transform(c, 0.0, Vector2(.3 + .35 * k, 1.0))
				ci.draw_arc(Vector2.ZERO, r * .8, 0, TAU, 40, Color(col, col.a * .6), 1.0, true)
				ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		_:  # brane: a standing wave
			var pts := PackedVector2Array()
			for k in range(24):
				var q: float = k / 23.0
				pts.append(c + Vector2((q - .5) * r * 1.7, sin(q * TAU * 1.5 + clock * 2.0) * r * .4))
			ci.draw_polyline(pts, col, 1.8, true)

func draw_card(font: Font, a: float) -> void:
	# The picked node, bottom left; its expansion, bottom right. No box: type, a rule, light.
	expand_rect = Rect2()
	if a <= 0.0:
		return
	var w: float = size.x
	var y: float = size.y - 110.0
	if picked < 0:
		draw_string(font, Vector2(70, y + 20), game.words("击破本章巨型威胁后，这一章会成为网络的第一个节点", "Bring down this chapter's colossus and it becomes the network's first node"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(INK, .7 * a))
		return
	var lv: int = Civ.node_level(sim, picked)
	var top: float = y - 40.0
	draw_string(font, Vector2(70, top), node_name(picked), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(INK, a))
	var support: float = Civ.node_support(sim, picked)
	var production: String = game.words("等级 %d  ·  能源 +%s / 秒", "Level %d  ·  energy +%s / s") % [lv, Catalog.number(Civ.effective_node_yield(sim, picked))]
	if support > 1.0:
		production += game.words("  ·  下一文明支援 +%d%%", "  ·  next civilization support +%d%%") % roundi((support - 1.0) * 100.0)
	draw_string(font, Vector2(70, top + 32), production, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, .7 * a))
	# Only the next breakthrough (design v2 rule 5): the level, what it brings, how far.
	var nm: int = Civ.next_milestone(lv)
	var ab: Dictionary = Civ.ABILITIES.get(picked, {})
	var ly: float = top + 64.0
	if nm > 0:
		var gain_text: String = game.words("能源 ×2", "energy ×2")
		if nm == Civ.ABILITY_LEVEL and not ab.is_empty():
			gain_text += game.words("  ·  解锁：", "  ·  unlocks: ") + game.words(str(ab.n[0]), str(ab.n[1]))
		var lead: String = game.words("下一次突破 · Lv.%d  ", "Next breakthrough · Lv.%d  ") % nm
		var lw: float = font.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2(70, ly), lead, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(ACCENT, a))
		draw_string(font, Vector2(70 + lw, ly), gain_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, .9 * a))
		var togo: int = nm - lv
		draw_string(font, Vector2(70, ly + 24), game.words("还差 %d 级", "%d levels to go") % togo, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .55 * a))
		# A thin bar from the last breakthrough to the next.
		var prev: int = 1
		for m in Civ.MILESTONES:
			if lv >= int(m):
				prev = int(m)
		var q: float = clampf(float(lv - prev) / float(maxi(1, nm - prev)), 0.0, 1.0)
		draw_line(Vector2(150, ly + 19), Vector2(330, ly + 19), Color(INK, .15 * a), 3.0)
		draw_line(Vector2(150, ly + 19), Vector2(150 + 180.0 * q, ly + 19), Color(ACCENT, .9 * a), 3.0)
	if Civ.has_ability(sim, picked) and not ab.is_empty():
		draw_string(font, Vector2(70, ly + (50 if nm > 0 else 0)), game.words("专属能力 · ", "Ability · ") + game.words(str(ab.n[0]), str(ab.n[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(ACCENT, a))
	var cost: float = Civ.node_cost(sim, picked)
	var can: bool = sim.money + 0.00001 >= cost
	var gain: String = game.words("扩建  →  +%s / 秒", "Expand  →  +%s / s") % Catalog.number(Civ.node_yield(picked, lv + 1) * support)
	var gw: float = font.get_string_size(gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var right: float = w - 70.0
	expand_rect = Rect2(Vector2(right - gw - 20.0, y - 34.0), Vector2(gw + 20.0, 76.0))
	var hot: bool = can and expand_rect.has_point(get_local_mouse_position())
	if can:
		draw_texture_rect(field.GlowTexture, Rect2(expand_rect.get_center() - Vector2(gw * .7, 60.0), Vector2(gw * 1.4, 120.0)), false, Color(1, .85, .5, (.18 if hot else .08) * a))
	draw_string(font, Vector2(right - gw, y), gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(ACCENT, a) if can else Color(DIM, a))
	draw_line(Vector2(right - gw, y + 10), Vector2(right, y + 10), Color(ACCENT if can else DIM, (.9 if hot else .5) * a), 2.0)
	var price: String = "$" + Catalog.number(cost) if can else game.words("还差 $%s", "$%s short") % Catalog.number(cost - sim.money)
	var pw: float = font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(right - pw, y + 36), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, (.8 if can else .5) * a))

func draw_split(font: Font, a: float) -> void:
	# Fire / research / autonomy: a triangle washed in the three colours, the point where the energy
	# goes, and at each corner what that share buys. Before chapter 4 it is all firepower, shown dim.
	if a <= 0.0:
		return
	var open: bool = split_open()
	var t: Array = tri_corners()
	var c: Vector2 = tri_centre()
	var sp: Array = Civ.split(sim)
	var k: float = a * (1.0 if open else .45)
	var head: String = game.words("能源分配", "ENERGY SPLIT")
	var hw: float = font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, c + Vector2(-hw * .5, -TRI_R - 96.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(INK, .85 * a))
	draw_texture_rect(field.GlowTexture, Rect2(c - Vector2.ONE * TRI_R * 1.6, Vector2.ONE * TRI_R * 3.2), false, Color(1, .85, .5, .06 * k))
	var cols := PackedColorArray()
	for i in range(3):
		cols.append(Color(SPLIT_COLORS[i], .16 * k))
	draw_polygon(PackedVector2Array(t), cols)
	for i in range(3):
		draw_line(t[i], t[(i + 1) % 3], Color(INK, .35 * k), 1.2, true)
		# Faint lines from each corner to the opposite side's middle.
		draw_line(t[i], (Vector2(t[(i + 1) % 3]) + Vector2(t[(i + 2) % 3])) * .5, Color(INK, .07 * k), 1.0, true)
	var hp: Vector2 = Vector2(t[0]) * float(sp[0]) + Vector2(t[1]) * float(sp[1]) + Vector2(t[2]) * float(sp[2])
	# Beams from the point to each corner, as bright as that share.
	for i in range(3):
		if float(sp[i]) > .001:
			draw_line(hp, t[i], Color(SPLIT_COLORS[i], (.15 + .7 * float(sp[i])) * k), 1.0 + 3.0 * float(sp[i]), true)
			draw_texture_rect(field.GlowTexture, Rect2(Vector2(t[i]) - Vector2.ONE * 30.0, Vector2.ONE * 60.0), false, Color(SPLIT_COLORS[i], .5 * float(sp[i]) * k))
	var flash: float = clampf(1.0 - split_t / .35, 0.0, 1.0) if split_t >= 0.0 else 0.0
	var hot: bool = open and (dragging or in_triangle(get_local_mouse_position()))
	draw_texture_rect(field.GlowTexture, Rect2(hp - Vector2.ONE * 34.0, Vector2.ONE * 68.0), false, Color(1, .95, .8, (.45 + .4 * flash) * k))
	draw_circle(hp, 9.0 + 2.0 * float(hot), Color(.03, .025, .015, k))
	draw_arc(hp, 9.0 + 2.0 * float(hot), 0, TAU, 32, Color(1, .97, .88, k), 2.2, true)
	draw_circle(hp, 3.5, Color(1, .97, .88, k))
	if hot:
		draw_arc(hp, 17.0, clock * 2.0, clock * 2.0 + TAU * .75, 24, Color(1, .97, .88, .5 * k), 1.2, true)
	# Corner labels: name and share, then what it buys.
	var names: Array = [game.words("火力", "Firepower"), game.words("研究", "Research"), game.words("自治", "Autonomy")]
	var gains: Array = [
		"×%.2f" % Civ.fire_mult(sim),
		game.words("+%s 科研/秒", "+%s research/s") % ("%.2f" % Civ.research_rate(sim)),
		game.words("%s 能源 · 模块用 %s", "%s energy · modules use %s") % ["%.1f" % Civ.autonomy(sim), "%.1f" % Civ.modules_drawing(sim)],
	]
	var offs: Array = [Vector2(0.0, -44.0), Vector2(-14.0, 32.0), Vector2(14.0, 32.0)]
	var aligns: Array = [0, 1, 2]  # centre, right, left
	for i in range(3):
		var line1: String = "%s  %d%%" % [names[i], int(roundf(float(sp[i]) * 100.0))]
		var line2: String = str(gains[i])
		var w1: float = font.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var w2: float = font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var at: Vector2 = Vector2(t[i]) + Vector2(offs[i])
		var x1: float = at.x - w1 * .5
		var x2: float = at.x - w2 * .5
		if int(aligns[i]) == 1:
			x1 = at.x - w1 + 30.0
			x2 = at.x - w2 + 30.0
		elif int(aligns[i]) == 2:
			x1 = at.x - 30.0
			x2 = at.x - 30.0
		var y1: float = at.y - (20.0 if i == 0 else 0.0)
		var lit: bool = float(sp[i]) > .001
		draw_string(font, Vector2(x1, y1), line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(SPLIT_COLORS[i] if lit else DIM, k))
		draw_string(font, Vector2(x2, y1 + 20.0), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, (.7 if lit else .4) * k))
		# 6.4: this direction's breakthroughs — four dots, and only the next one's distance.
		var tier: int = Civ.split_tier(sim, i)
		var at_next: float = Civ.next_tier_at(sim, i)
		var line3: String = "◆".repeat(tier) + "◇".repeat(4 - tier) + "  " + (game.words("再 %s 能源突破", "%s energy to break through") % Catalog.number(maxf(0.0, at_next - Civ.sent(sim, i))) if at_next > 0.0 else game.words("突破已满", "all breakthroughs"))
		if i == 2:
			# V3.0.1: autonomy has no breakthroughs — its spare energy speeds the bodies.
			line3 = game.words("剩余 %s → 天体炮射速 +%d%%", "spare %s → bodies fire +%d%%") % [Catalog.number(Civ.autonomy_surplus(sim)), int(roundf((Civ.autonomy_body_rate(sim) - 1.0) * 100.0))]
			tier = 0
		var flash3: float = clampf(1.0 - float(tier_t[i]) / .6, 0.0, 1.0)
		if flash3 > 0.0:
			draw_texture_rect(field.GlowTexture, Rect2(Vector2(x2 - 20.0, y1 + 20.0), Vector2(160.0, 40.0)), false, Color(SPLIT_COLORS[i], .6 * flash3 * k))
		draw_string(font, Vector2(x2, y1 + 38.0), line3, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(SPLIT_COLORS[i].lerp(Color.WHITE, flash3), (.75 if tier > 0 else .5) * k))
		if tier > int(last_tiers[i]) and split_t >= 0.0:
			tier_t[i] = 0.0
			game.audio.sfx("upgrade", -4.0, 1.1 + .1 * tier, true)
		last_tiers[i] = tier
		corner_rects[i] = Rect2(Vector2(minf(x1, x2) - 6.0, y1 - 20.0), Vector2(maxf(w1, w2) + 12.0, 62.0))
	var foot: String = game.words("拖动圆点分配 · 点角上的名字全给它", "Drag the point · click a corner to give it all") if open else game.words("第 4 章开放 · 之前全部进火力", "Opens in chapter 4 · all to firepower until then")
	var fw: float = font.get_string_size(foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, c + Vector2(-fw * .5, TRI_R + 92.0), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK if open else ACCENT, (.5 if open else .75) * a))

func draw_modules(font: Font, a: float) -> void:
	# The autonomy modules under the triangle: the open ones and the next to open, one row each.
	# A dot (filled = on), the name, and what it is doing; click a row to switch it.
	module_rects.clear()
	if a <= 0.0 or sim.siege:
		return
	var c: Vector2 = tri_centre()
	var on: Dictionary = Civ.powered(sim)
	var rows: Array = []
	for key in Civ.MODULE_ORDER:
		if Civ.module_open(sim, key):
			rows.append(key)
		else:
			rows.append(key)  # the next one to open, then stop
			break
	if rows.is_empty():
		return
	var y: float = c.y + TRI_R + 140.0
	var head: String = game.words("自治模块", "AUTONOMY")
	var hw: float = font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, Vector2(c.x - hw * .5, y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(INK, .6 * a))
	var green: Color = SPLIT_COLORS[2]
	var m: Vector2 = get_local_mouse_position()
	var hover_key: String = ""
	var left: float = c.x - 160.0
	var width: float = 320.0
	for i in range(rows.size()):
		var key: String = rows[i]
		var info: Dictionary = Civ.MODULES[key]
		var ry: float = y + 34.0 + i * 32.0
		var open: bool = Civ.module_open(sim, key)
		var off: bool = key in sim.modules_off
		var run: bool = bool(on.get(key, false))
		var rect := Rect2(Vector2(left - 8.0, ry - 22.0), Vector2(width + 16.0, 30.0))
		var hot: bool = open and rect.has_point(m)
		if open:
			module_rects[key] = rect
		if hot:
			hover_key = key
			draw_texture_rect(field.GlowTexture, Rect2(rect.position - Vector2(20, 14), rect.size + Vector2(40, 28)), false, Color(1, .9, .7, .08 * a))
		var pop: float = clampf(1.0 - float(module_t.get(key, 9.0)) / .3, 0.0, 1.0)
		var dot := Vector2(left + 7.0, ry - 6.0)
		var col: Color = green if run else (ACCENT if open and not off else DIM)
		if not open:
			draw_arc(dot, 6.0, 0, TAU, 20, Color(DIM, .6 * a), 1.2, true)
		elif off:
			draw_arc(dot, 6.0, 0, TAU, 20, Color(INK, .5 * a), 1.4, true)
		else:
			if run:
				draw_texture_rect(field.GlowTexture, Rect2(dot - Vector2.ONE * 16.0, Vector2.ONE * 32.0), false, Color(green, (.45 + .2 * sin(clock * 3.0 + i)) * a))
			draw_circle(dot, 6.0 + 3.0 * pop, Color(col, a))
		var mname: String = game.words(str(info.n[0]), str(info.n[1]))
		draw_string(font, Vector2(left + 24.0, ry), mname, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(INK, (1.0 if open and not off else .45) * a))
		var state: String
		var state_col: Color
		if not open:
			state = game.words("第 %d 章解锁", "Opens in ch. %d") % (int(info.open) + 1)
			state_col = Color(DIM, a)
		elif off:
			state = game.words("已关闭", "Off")
			state_col = Color(INK, .45 * a)
		elif run and int(sim.stage) < Civ.SPLIT_OPEN:
			state = game.words("运转 · 第 4 章前免费", "Running · free until ch. 4")
			state_col = Color(green, a)
		elif run:
			state = game.words("运转 · %s 能源", "Running · %s energy") % Catalog.number(Civ.module_need(sim, key))
			state_col = Color(green, a)
		else:
			state = game.words("缺能源 · 需自治 %s", "Needs %s autonomy") % Catalog.number(Civ.module_need(sim, key))
			state_col = Color(1, .62, .4, .9 * a)
		var sw: float = font.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(left + width - sw, ry), state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, state_col)
	# The hovered row's one line of what it does.
	if hover_key != "":
		var d: String = game.words(str(Civ.MODULES[hover_key].d[0]), str(Civ.MODULES[hover_key].d[1]))
		var dw: float = font.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(c.x - dw * .5, y + 34.0 + rows.size() * 32.0 + 6.0), d, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, .6 * a))
