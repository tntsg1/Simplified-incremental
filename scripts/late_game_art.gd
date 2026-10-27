extends RefCounted
# Drawing for chapters 7-10's hand-skill layer (late_game.gd): the four new threats in their
# own hostile red, the bastion's dome, jam links, runner warning lines, colossus weak points
# and the core overload. `f` is the battlefield (its shape helpers batch where they can).

const HOSTILE := Color("ff5a48")
const HOSTILE_HOT := Color("ffb0a0")

static func threat(f: Node2D, e: Dictionary, p: Vector2, radius: float, flash: float) -> void:
	var kind: String = str(e.special)
	var clock: float = float(f.clock)
	var appear: float = clampf(float(e.age) / .45, 0.0, 1.0) if kind != "runner" else 1.0
	var body: Color = HOSTILE.lerp(Color.WHITE, flash * .7)
	body.a *= appear
	var edge := Color(HOSTILE_HOT, appear)
	var r: float = radius * (1.0 + flash * .08)
	var heading: float = (Vector2(e.end) - Vector2(e.start)).angle()
	match kind:
		"jammer":
			# A spinning diamond with four antenna spokes that crackle while it jams.
			var spin: float = clock * 1.6 + int(e.seed)
			f.shape(p, r * .72, 4, spin, Color(f.BG, appear), edge, 1.5)
			f.shape(p, r * .34, 4, spin, body)
			var live: bool = f.sim.jammed.values().has(int(e.id))
			for j in range(4):
				var a: float = -spin * .7 + j * TAU / 4.0
				var tip: Vector2 = p + Vector2.from_angle(a) * r * (1.35 + (.12 * sin(clock * 22.0 + j) if live else 0.0))
				f.stroke(p + Vector2.from_angle(a) * r * .72, tip, Color(edge, .9 * appear))
				f.bcircle(tip, 2.0, Color(HOSTILE_HOT, appear))
			if live:
				var k: float = fposmod(clock * 2.2, 1.0)
				f.ring(p, r * (1.2 + k * 1.4), Color(HOSTILE, (1.0 - k) * .7 * appear), 1.2)
		"bastion":
			# A broad hexagonal carrier with a glowing emitter at its heart.
			var plates: PackedVector2Array = f.ngon(6, r, heading + PI / 6.0, p)
			f.bpoly(plates, Color(f.SHADE, appear))
			plates.append(plates[0])
			f.bline(plates, edge, 1.4)
			f.shape(p, r * .55, 6, heading, Color(body, .55 * appear))
			var down: bool = bool(e.get("shield_down", false))
			f.bcircle(p, r * .22 * (1.0 + .15 * sin(clock * 5.0)), Color(f.INK if not down else f.DIM, appear))
		"runner":
			# A narrow arrowhead; while it waits, its engines charge white-hot.
			var dir := Vector2.from_angle(heading)
			var nrm: Vector2 = dir.orthogonal()
			var warn: float = float(e.get("warn_t", 0.0))
			var charge: float = 1.0 - clampf(warn / 1.5, 0.0, 1.0) if warn > 0.0 else 1.0
			var tip: Vector2 = p + dir * r * 1.8
			var dart := PackedVector2Array([tip, p - dir * r * .9 + nrm * r * .8, p - dir * r * .35, p - dir * r * .9 - nrm * r * .8])
			f.bpoly(dart, body)
			dart.append(dart[0])
			f.bline(dart, edge, 1.3)
			f.bcircle(p - dir * r * .55, r * .25 * (.6 + charge * .6), Color(Color.WHITE, (.4 + .6 * charge) * appear))
			if warn <= 0.0:
				f.stroke(p - dir * r * .5, p - dir * r * 6.0, Color(HOSTILE, .55))
		"rift":
			# A torn seam in space: jagged lips around a dark core, edges swirling.
			var open: float = clampf(float(e.age) / 1.2, 0.08, 1.0)
			var lips := PackedVector2Array()
			var n: int = 18
			for j in range(n):
				var a: float = j * TAU / n
				var jag: float = 1.0 + .18 * sin(a * 5.0 + clock * 3.0 + int(e.seed))
				lips.append(p + Vector2(cos(a) * r * .55, sin(a) * r * 1.25) * jag * open)
			f.bpoly(lips, Color(0.02, 0.0, 0.03, appear))
			lips.append(lips[0])
			f.bline(lips, Color(HOSTILE_HOT, appear), 1.6)
			for j in range(3):
				var a0: float = clock * (1.2 + j * .4) + j * 2.1
				f.arc_segments(p, r * (1.45 + j * .3) * open, a0, a0 + 1.4, Color(HOSTILE, (.5 - j * .12) * appear))
			var spawn: float = clampf(1.0 - float(e.get("rift_t", 1.0)) / .35, 0.0, 1.0)
			if spawn > 0.0:
				f.ring(p, r * (.6 + spawn), Color(Color.WHITE, spawn * .6), 1.2)
	# These threats are tough: a slim health bar keeps their progress readable.
	var hp_max: float = float(e.unit_hp)
	if hp_max > 0.0 and float(e.hp) < hp_max:
		var w: float = maxf(26.0, radius * 2.0)
		var at: Vector2 = p + Vector2(-w * .5, radius * 1.6 + 6.0)
		f.stroke(at, at + Vector2(w, 0), Color(f.DARK, .9 * appear), 3.0)
		f.stroke(at, at + Vector2(w * clampf(float(e.hp) / hp_max, 0.0, 1.0), 0), Color(HOSTILE_HOT, appear), 3.0)

static func overlay(f: Node2D) -> void:
	# Drawn above threats and rounds, unbatched.
	var sim = f.sim
	if int(sim.stage) < 2 or not sim.mode in ["wave", "boss"]:  # chapters 3-6 preview the threats
		return
	var clock: float = float(f.clock)
	for e in sim.enemies:
		if bool(e.dead) or not e.has("special"):
			continue
		match str(e.special):
			"bastion":
				dome(f, e, clock)
			"runner":
				var warn: float = float(e.get("warn_t", 0.0))
				if warn > 0.0:
					# The dash lane: a blinking red line to the core, filling as the charge builds.
					var a: Vector2 = e.start
					var b: Vector2 = e.end
					var k: float = 1.0 - clampf(warn / 1.5, 0.0, 1.0)
					var blink: float = .45 + .55 * float(int(clock * (6.0 + k * 10.0)) % 2)
					dashed(f, a, b, Color(HOSTILE, .35 * blink), 14.0, 1.4)
					f.draw_line(a, a.lerp(b, k), Color(HOSTILE_HOT, .75 * blink), 2.2, true)
					var head: Vector2 = b
					var dir: Vector2 = (b - a).normalized()
					f.draw_line(head, head - dir.rotated(.5) * 16.0, Color(HOSTILE_HOT, .8 * blink), 2.0, true)
					f.draw_line(head, head - dir.rotated(-.5) * 16.0, Color(HOSTILE_HOT, .8 * blink), 2.0, true)
	for i in sim.jammed:
		var jam: Dictionary = sim.find_enemy(int(sim.jammed[i]))
		if jam.is_empty():
			continue
		jam_link(f, Vector2(jam.pos), sim.weapon_origin(int(i)), clock)
	weak_points(f, clock)
	overload_aura(f, clock)

static func dome(f: Node2D, e: Dictionary, clock: float) -> void:
	var p: Vector2 = e.pos
	var R: float = 150.0
	var grow: float = clampf((float(e.age) - float(e.lifetime) * .2) / 1.2, 0.0, 1.0)
	if bool(e.get("shield_down", false)) or float(f.sim.overload_t) > 0.0:
		# Burst: a few broken arcs drifting outwards.
		for j in range(6):
			var a0: float = j * TAU / 6.0 + clock * .2
			f.draw_arc(p, R * 1.04, a0, a0 + .45, 10, Color(f.DIM, .45), 1.2, true)
		return
	f.draw_circle(p, R * grow, Color(HOSTILE, .06 * grow))
	f.draw_arc(p, R * grow, 0, TAU, 72, Color(HOSTILE_HOT, .55 * grow), 1.6, true)
	# A slow hexagonal lattice sweeps across the dome.
	for j in range(6):
		var a: float = clock * .25 + j * TAU / 6.0
		f.draw_line(p + Vector2.from_angle(a) * R * .3 * grow, p + Vector2.from_angle(a) * R * grow, Color(HOSTILE, .12 * grow), 1.0, true)
	var sweep: float = clock * 1.1
	f.draw_arc(p, R * grow * .985, sweep, sweep + .9, 16, Color(Color.WHITE, .35 * grow), 2.0, true)

static func jam_link(f: Node2D, from: Vector2, to: Vector2, clock: float) -> void:
	# A crackling zigzag from the jammer to the gun it silences, and a red cross on the gun.
	var pts := PackedVector2Array()
	var n: int = 12
	var nrm: Vector2 = (to - from).normalized().orthogonal()
	for j in range(n + 1):
		var u: float = float(j) / n
		var wob: float = 0.0 if j == 0 or j == n else sin(u * 37.0 + clock * 30.0) * 7.0
		pts.append(from.lerp(to, u) + nrm * wob)
	f.draw_polyline(pts, Color(HOSTILE, .55), 1.4, true)
	var s: float = 11.0
	var c := Color(HOSTILE_HOT, .65 + .35 * sin(clock * 9.0))
	f.draw_line(to + Vector2(-s, -s), to + Vector2(s, s), c, 2.4, true)
	f.draw_line(to + Vector2(-s, s), to + Vector2(s, -s), c, 2.4, true)
	f.draw_arc(to, s * 1.7, 0, TAU, 24, Color(HOSTILE, .5), 1.2, true)

static func weak_points(f: Node2D, clock: float) -> void:
	var sim = f.sim
	var boss: Dictionary = sim.boss_actor()
	if boss.is_empty():
		return
	if float(sim.boss_stun) > 0.0:
		# Stunned: static crawls over the colossus.
		var r: float = float(boss.radius)
		for j in range(5):
			var a: float = clock * 7.0 + j * 1.9
			var q: Vector2 = Vector2(boss.pos) + Vector2.from_angle(a) * r * (.6 + .5 * fposmod(a * .37, 1.0))
			f.draw_line(q, q + Vector2.from_angle(a * 2.3) * 18.0, Color(f.ACCENT, .8), 1.6, true)
		f.draw_arc(boss.pos, r * 1.25, 0, TAU, 64, Color(f.ACCENT, .4 + .3 * sin(clock * 20.0)), 2.0, true)
	if sim.weak.is_empty():
		return
	var left: float = clampf(float(sim.weak.t) / 3.0, 0.0, 1.0)
	var LateGame = sim.LateGame
	for wp in LateGame.weak_points(sim):
		var q: Vector2 = wp[0]
		if bool(wp[1]):
			f.draw_arc(q, 9.0, 0, TAU, 16, Color(f.DIM, .6), 1.2, true)
			continue
		var pulse: float = .5 + .5 * sin(clock * 12.0)
		var near: bool = f.hover.distance_to(q) < LateGame.WEAK_PICK
		var s: float = 14.0 + pulse * 3.0 + (4.0 if near else 0.0)
		# A turning four-bracket reticle says "click here" against the colossus' own art.
		f.draw_circle(q, s * 2.1, Color(f.BG, .55))
		for j in range(4):
			var a0: float = clock * 2.4 + j * PI * .5
			f.draw_arc(q, s * 1.9, a0, a0 + .7, 8, Color(Color.WHITE, .9), 2.2, true)
		var diamond := PackedVector2Array([q + Vector2(0, -s), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0)])
		f.draw_colored_polygon(diamond, Color(f.ACCENT, .35 + .3 * pulse))
		diamond.append(diamond[0])
		f.draw_polyline(diamond, Color(Color.WHITE, .9), 1.6, true)
		f.draw_circle(q, 3.0, Color.WHITE)
		# The window closing: an arc that empties as the point fades.
		f.draw_arc(q, s + 7.0, -PI * .5, -PI * .5 + TAU * left, 24, Color(f.ACCENT, .85), 2.0, true)

static func overload_aura(f: Node2D, clock: float) -> void:
	var sim = f.sim
	var t: float = float(sim.overload_t)
	if t <= 0.0:
		return
	var core: Vector2 = sim.defense_position()
	var k: float = fposmod(clock * 2.0, 1.0)
	f.draw_arc(core, 60.0 + k * 140.0, 0, TAU, 64, Color(f.ACCENT, (1.0 - k) * .45), 2.0, true)
	f.draw_arc(core, 52.0, -PI * .5, -PI * .5 + TAU * t / 5.0, 48, Color(f.ACCENT, .9), 3.0, true)
	for i in range(sim.STAGE_COUNT):
		if sim.owned[i]:
			var o: Vector2 = sim.weapon_origin(i)
			f.draw_arc(o, 16.0 + 3.0 * sin(clock * 18.0 + i), 0, TAU, 20, Color(f.ACCENT, .55), 1.4, true)

static func dashed(f: Node2D, a: Vector2, b: Vector2, color: Color, dash: float, width: float) -> void:
	var length: float = a.distance_to(b)
	if length <= 0.0:
		return
	var dir: Vector2 = (b - a) / length
	var d: float = 0.0
	while d < length:
		f.draw_line(a + dir * d, a + dir * minf(length, d + dash * .6), color, width, true)
		d += dash
