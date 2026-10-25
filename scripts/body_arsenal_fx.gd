extends RefCounted
# Draws the named body weapons of body_arsenal.gd: line art on the field (batched where it
# can be) and light on the additive glow layer. Ink and amber, with ice blue only for crystal.

const Arsenal = preload("res://scripts/body_arsenal.gd")
const INK := Color("ededed")
const GREY := Color("b4b4b4")
const ACCENT := Color("ffc94d")
const BG := Color("141414")
const ICE := Color(.70, .88, 1.0)
const BURSTS: Array[String] = ["crystal_burst", "quasar_jet", "chrono_snap"]
# Kinds drawn as shader light on the shade layer (assets/arsenal_fx.gdshader) instead of lines.
const SHADED: Dictionary = {"loom": 1, "quasar": 2, "infall": 3}
const STACK_CELL := 60.0  # effects of one kind closer than this count as stacked
const STACK_MAX := 2      # stacked effects drawn per cell; the eye cannot count more
static var white: ImageTexture

static func stacked(seen: Dictionary, kind: String, at: Vector2) -> bool:
	# Overlapping copies of one effect add cost, not detail: draw only the first few per cell.
	var key: String = "%s:%d:%d" % [kind, int(floor(at.x / STACK_CELL)), int(floor(at.y / STACK_CELL))]
	var n: int = int(seen.get(key, 0))
	seen[key] = n + 1
	return n >= STACK_MAX

static func shade(f, node: Node2D) -> void:
	var sim = f.sim
	if sim == null or sim.arsenal.is_empty() or bool(f.reduced_effects):
		return
	if white == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		white = ImageTexture.create_from_image(img)
	var seen: Dictionary = {}
	for a in sim.arsenal:
		var kind: String = str(a.kind)
		if not SHADED.has(kind) or stacked(seen, kind, a.pos):
			continue
		var t: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
		var half := Vector2(120, 120)
		var rot: float = 0.0
		match kind:
			"quasar":
				half = Vector2(240, 120)
				rot = float(a.tilt)
			"infall":
				half = Vector2(250, 250)
		node.draw_set_transform(a.pos, rot, Vector2.ONE)
		node.draw_texture_rect(white, Rect2(-half, half * 2.0), false, Color(float(SHADED[kind]) / 255.0, t, fposmod(float(a.seed) * .1, TAU) / TAU, 1.0))
	node.draw_set_transform(Vector2.ZERO)

static func line(f, pts: Array, col: Color) -> void:
	for j in range(pts.size() - 1):
		f.stroke(pts[j], pts[j + 1], col)

static func fading(f, pts: Array, col: Color) -> void:
	# A trail that fades toward its tail (pts[0] is the oldest point).
	var n: int = pts.size()
	for j in range(n - 1):
		f.stroke(pts[j], pts[j + 1], Color(col, col.a * float(j + 1) / n))

static func ellipse(center: Vector2, rx: float, ry: float, rot: float, steps: int, wobble: float = 0.0, phase: float = 0.0) -> Array:
	var pts: Array = []
	var t := Transform2D(rot, center)
	for j in range(steps + 1):
		var a: float = j * TAU / steps
		var w: float = 1.0 + wobble * sin(a * 5.0 + phase)
		pts.append(t * (Vector2(cos(a) * rx, sin(a) * ry) * w))
	return pts

static func draw(f) -> void:
	var sim = f.sim
	if sim == null or sim.arsenal.is_empty():
		return
	var lod: int = int(f.perf_level)
	var seen: Dictionary = {}
	for a in sim.arsenal:
		var kind: String = str(a.kind)
		if SHADED.has(kind) or (a.has("pos") and stacked(seen, kind, a.pos)):
			continue
		match kind:
			"salvo": salvo(f, a, lod)
			"tide": tide(f, a, lod)
			"kessler": kessler(f, a, lod)
			"induction": induction(f, a, lod)
			"flare": flare(f, a, lod)
			"crystal": crystal(f, a)
			"vortex": vortex(f, a, lod)
			"bola": bola(f, a, lod)
			"record": record(f, a, lod)
			"magnify": magnify(f, a)
			"trisolar": trisolar(f, a, lod)
			"hound": hound(f, a)
			"loom": loom(f, a, lod)
			"pulsetrain": pulsetrain(f, a)
			"infall": infall(f, a)
			"darkmine": darkmine(f, a)
			"wall": wall(f, a)
			"quasar": quasar(f, a, lod)
			"chrono": chrono(f, a)
			"ghost": ghost(f, a)
			"goo": goo(f, a)

static func salvo_head(a: Dictionary) -> Array:
	var t: float = clampf((float(a.age) - float(a.delay)) / (float(a.dur) - float(a.delay)), 0.0, 1.0)
	var tt: float = pow(t, 1.35)
	return [tt, Arsenal.bezier(a.from, a.ctrl, a.to, tt)]

static func salvo(f, a: Dictionary, lod: int) -> void:
	if float(a.age) < float(a.delay):
		return
	var head: Array = salvo_head(a)
	var tt: float = head[0]
	var p: Vector2 = head[1]
	var trail: Array = []
	var steps: int = 10 if lod == 0 else 6
	for j in range(steps + 1):
		trail.append(Arsenal.bezier(a.from, a.ctrl, a.to, maxf(0.0, tt - .32 + .32 * j / steps)))
	fading(f, trail, Color(GREY, .55))
	var dir: Vector2 = (p - Arsenal.bezier(a.from, a.ctrl, a.to, maxf(0.0, tt - .02))).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.UP
	f.shape_squash(p, 4.5, 3, dir.angle(), INK, 1.8, .7, dir.angle())
	f.stroke(p - dir * 4.0, p - dir * (10.0 + 6.0 * sin(f.clock * 60.0 + float(a.seed))), Color(ACCENT, .9))

static func tide(f, a: Dictionary, lod: int) -> void:
	# A tidal bulge: nested ellipses pour back toward the Moon's side.
	var k: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
	var open: float = minf(1.0, float(a.age) / .18) * (1.0 - pow(k, 3))
	var steps: int = 36 if lod == 0 else 22
	for ring in range(3):
		var q: float = fmod(float(a.age) * 1.6 + ring / 3.0, 1.0)
		var s: float = (1.0 - q) * open
		line(f, ellipse(a.pos, 135.0 * s, 72.0 * s, float(a.axis), steps, .04, f.clock * 6.0 + ring), Color(INK, .55 * q * open))
	line(f, ellipse(a.pos, 135.0 * open, 72.0 * open, float(a.axis), steps, .02, f.clock * 3.0), Color(ACCENT, .7 * open))

static func kessler(f, a: Dictionary, lod: int) -> void:
	# A ring of tumbling debris; each fragment drags a short streak.
	var life: float = minf(1.0, float(a.age) / .3) * minf(1.0, (float(a.dur) - float(a.age)) / .5)
	var count: int = 30 if lod == 0 else 16
	for j in range(count):
		var speed: float = 2.0 + (j % 3) * .45
		var ang: float = float(a.seed) + j * TAU / count + float(a.age) * speed
		var r: float = float(a.radius) + sin(j * 1.7 + float(a.seed)) * 16.0
		var p: Vector2 = Vector2(a.pos) + Vector2.from_angle(ang) * r
		var back: Vector2 = Vector2(a.pos) + Vector2.from_angle(ang - .22) * r
		f.stroke(back, p, Color(GREY, .35 * life))
		f.shape(p, 2.2 + (j % 4) * .6, 3 + j % 2, f.clock * (4.0 + j % 5), Color(INK, .85 * life))

static func induction(f, a: Dictionary, lod: int) -> void:
	var at: Vector2 = a.pos
	if float(a.age) < .26:
		# The spike drops out of the sky.
		var q: float = float(a.age) / .26
		var tip: Vector2 = at + Vector2(0, -320.0 * (1.0 - q * q))
		f.stroke(tip + Vector2(0, -60), tip, Color(INK, .9), 2.0)
		f.shape(tip, 4.0, 3, PI * .5, ACCENT)
		f.ring(at, 8.0 + 18.0 * (1.0 - q), Color(ACCENT, .4 * q), 1.0)
		return
	var k: float = clampf((float(a.age) - .26) / (float(a.dur) - .26), 0.0, 1.0)
	var fade: float = 1.0 - k
	f.ring(at, 112.0 * (1.0 - pow(1.0 - minf(1.0, k * 4.0), 3)), Color(INK, .8 * fade), 1.4)
	# Magnetic dipole loops round the spike, flickering.
	var loops: int = 3 if lod < 2 else 2
	for side in [-1.0, 1.0]:
		for n in range(loops):
			var reach: float = (46.0 + n * 30.0) * (1.0 + .05 * sin(f.clock * 30.0 + n))
			var pts: Array = []
			for j in range(15):
				var th: float = .12 + (PI - .24) * j / 14.0
				var r: float = reach * sin(th) * sin(th)
				pts.append(at + Vector2(side * r * sin(th), -r * cos(th)))
			line(f, pts, Color(ACCENT if n == 0 else INK, (.75 - n * .18) * fade))
	f.stroke(at + Vector2(0, -26), at + Vector2(0, 8), Color(INK, fade), 2.0)
	# Locked-up threats crackle.
	var shown: int = 0
	for e in f.sim.enemies:
		if shown >= 12:
			break
		if bool(e.dead) or not e.has("ar_t") or Vector2(e.pos).distance_to(at) > 120.0:
			continue
		shown += 1
		var p: Vector2 = e.pos
		var r2: float = float(e.radius) + 4.0
		var s: float = f.clock * 23.0 + float(e.id)
		var p0: Vector2 = p + Vector2.from_angle(s) * r2
		var p1: Vector2 = p + Vector2.from_angle(s + .7) * (r2 + 5.0)
		var p2: Vector2 = p + Vector2.from_angle(s + 1.2) * r2
		f.stroke(p0, p1, Color(INK, .8 * fade))
		f.stroke(p1, p2, Color(ACCENT, .8 * fade))

static func flare(f, a: Dictionary, lod: int) -> void:
	var fly: float = float(a.fly)
	if not bool(a.landed) or float(a.age) < fly:
		var q: float = clampf(float(a.age) / fly, 0.0, 1.0)
		var tt: float = q * q * (3.0 - 2.0 * q)
		var steps: int = 14 if lod == 0 else 8
		# Two plasma strands twist round the prominence's path.
		for strand in [-1.0, 1.0]:
			var pts: Array = []
			for j in range(steps + 1):
				var u: float = maxf(0.0, tt - .45 + .45 * j / steps)
				var p: Vector2 = Arsenal.bezier(a.from, a.ctrl, a.to, u)
				var d: Vector2 = Arsenal.bezier(a.from, a.ctrl, a.to, minf(1.0, u + .02)) - p
				pts.append(p + d.orthogonal().normalized() * strand * 7.0 * sin(u * 22.0 + f.clock * 14.0) * (float(j) / steps))
			fading(f, pts, Color(ACCENT, .85))
		var head: Vector2 = Arsenal.bezier(a.from, a.ctrl, a.to, tt)
		f.shape(head, 7.0, 10, 0.0, Color(1, .95, .8), Color(ACCENT, 1.0), 1.4)
		return
	var k: float = clampf((float(a.age) - fly) / (float(a.dur) - fly), 0.0, 1.0)
	var fade: float = 1.0 - k
	var burst: float = clampf((float(a.age) - fly) / .3, 0.0, 1.0)
	if burst < 1.0:
		f.ring(a.pos, 100.0 * (1.0 - pow(1.0 - burst, 3)), Color(ACCENT, 1.0 - burst), 2.4)
	# A pool of burning plasma licks at the ground.
	line(f, ellipse(a.pos, 80.0, 80.0, f.clock * .5, 28, .12 * fade, f.clock * 9.0), Color(ACCENT, .45 * fade))
	for j in range(6 if lod == 0 else 3):
		var ang: float = j * 1.047 + float(a.seed)
		var base: Vector2 = Vector2(a.pos) + Vector2.from_angle(ang) * (30.0 + 25.0 * sin(j * 2.3))
		var tall: float = (10.0 + 8.0 * sin(f.clock * 11.0 + j * 1.3)) * fade
		f.stroke(base, base + Vector2(sin(f.clock * 7.0 + j) * 4.0, -tall), Color(1, .85, .55, .8 * fade))

static func crystal(f, a: Dictionary) -> void:
	if not bool(a.landed):
		var q: float = clampf(float(a.age) / float(a.fly), 0.0, 1.0)
		var p: Vector2 = Vector2(a.from).lerp(a.to, q)
		f.stroke(Vector2(a.from).lerp(a.to, maxf(0.0, q - .2)), p, Color(ICE, .6))
		f.shape(p, 4.0, 4, f.clock * 9.0, ICE, Color(1, 1, 1, .9), 1.2)
		return
	# Hexagonal spikes grow out of the hull.
	var grown: float = clampf((float(a.age) - float(a.fly)) / (float(a.dur) - float(a.fly)), 0.0, 1.0)
	var at: Vector2 = a.pos
	for j in range(7):
		var ang: float = float(a.seed) + j * TAU / 7.0 + sin(j * 3.1) * .3
		var reach: float = (6.0 + 22.0 * grown) * (.7 + .3 * sin(j * 2.7))
		var dir := Vector2.from_angle(ang)
		var side: Vector2 = dir.orthogonal() * (2.0 + 3.0 * grown)
		var tip: Vector2 = at + dir * reach
		var mid: Vector2 = at + dir * reach * .45
		f.stroke(at, mid + side, Color(ICE, .9))
		f.stroke(mid + side, tip, Color(1, 1, 1, .95))
		f.stroke(tip, mid - side, Color(ICE, .9))
		f.stroke(mid - side, at, Color(ICE, .6))
	if grown > .8 and int(f.clock * 20.0) % 2 == 0:
		f.ring(at, 30.0 * grown, Color(1, 1, 1, .35), 1.0)

static func vortex(f, a: Dictionary, lod: int) -> void:
	# Neptune's dark spot: an oval storm with spiral bands and racing wind streaks.
	var k: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
	var open: float = minf(1.0, float(a.age) / .3) * (1.0 - pow(k, 4))
	var at: Vector2 = a.pos
	var r: float = float(a.radius) * open
	var squash := Vector2(1.3, .78)
	f.shape_squash(at, r * .32, 16, 0.0, Color(0, 0, 0, .55 * open), 1.3, .78, 0.0)
	var arms: int = 3
	var pts_n: int = 16 if lod == 0 else 9
	for arm in range(arms):
		var pts: Array = []
		for j in range(pts_n):
			var q: float = j / float(pts_n - 1)
			pts.append(at + Vector2.from_angle(-f.clock * 6.0 + arm * TAU / arms + q * 3.6) * r * (.18 + q * .85) * squash)
		line(f, pts, Color(INK, .6 * open))
	for j in range(10 if lod == 0 else 5):
		var rr: float = r * (.45 + .1 * (j % 6))
		var ang: float = -f.clock * (4.0 + j % 3) + j * 2.4
		var p0: Vector2 = at + Vector2.from_angle(ang) * rr * squash
		var p1: Vector2 = at + Vector2.from_angle(ang - .5) * rr * squash
		f.stroke(p0, p1, Color(ACCENT if j % 4 == 0 else GREY, .7 * open))

static func bola(f, a: Dictionary, lod: int) -> void:
	var now: float = float(a.age)
	var fade: float = minf(1.0, (float(a.dur) - now) / .15)
	var trail_a: Array = []
	var trail_b: Array = []
	var steps: int = 10 if lod == 0 else 6
	for j in range(steps + 1):
		a.age = maxf(0.0, now - .2 + .2 * j / steps)
		var pair: Array[Vector2] = Arsenal.bola_points(a)
		trail_a.append(pair[0])
		trail_b.append(pair[1])
	a.age = now
	fading(f, trail_a, Color(GREY, .45 * fade))
	fading(f, trail_b, Color(ACCENT, .7 * fade))
	var bodies: Array[Vector2] = Arsenal.bola_points(a)
	f.stroke(bodies[0], bodies[1], Color(INK, .25 * fade))
	f.shape(bodies[0], 9.0, 14, 0.0, Color(INK, fade))
	f.shape(bodies[1], 5.0, 10, 0.0, Color(GREY, fade), Color(ACCENT, fade), 1.2)

static func record(f, a: Dictionary, lod: int) -> void:
	# Voyager's golden record skims out and boomerangs home, spinning.
	var u: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
	var trail: Array = []
	for j in range(9 if lod == 0 else 5):
		trail.append(Arsenal.record_point(a, maxf(0.0, u - .14 + .14 * j / (8.0 if lod == 0 else 4.0))))
	fading(f, trail, Color(ACCENT, .6))
	var p: Vector2 = Arsenal.record_point(a, u)
	var spin: float = f.clock * 18.0
	f.shape_squash(p, 13.0, 18, 0.0, Color(BG, .9), 1.0, .55 + .45 * absf(sin(spin * .3)), float(a.axis))
	for groove in [12.0, 8.5, 5.0]:
		f.ring(p, groove, Color(ACCENT, .75 if groove > 10.0 else .45), 1.0)
	f.stroke(p - Vector2.from_angle(spin) * 11.0, p + Vector2.from_angle(spin) * 11.0, Color(1, 1, 1, .7))
	f.shape(p, 1.6, 6, 0.0, INK)

static func magnify(f, a: Dictionary) -> void:
	# An Einstein ring with lensed arcs; marked threats carry a small focus ring.
	var k: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
	var open: float = minf(1.0, float(a.age) / .25) * (1.0 - pow(k, 5))
	var r: float = float(a.radius) * (.6 + .4 * open)
	f.ring(a.pos, r, Color(INK, .55 * open), 1.0)
	for j in range(4):
		var from: float = f.clock * .6 + j * TAU / 4.0
		f.arc_segments(a.pos, r * .93, from, from + .7, Color(ACCENT, .8 * open))
	f.stroke(Vector2(a.pos) + Vector2(-10, 0), Vector2(a.pos) + Vector2(10, 0), Color(INK, .5 * open))
	f.stroke(Vector2(a.pos) + Vector2(0, -10), Vector2(a.pos) + Vector2(0, 10), Color(INK, .5 * open))
	var shown: int = 0
	for e in f.sim.enemies:
		if shown >= 20:
			break
		if bool(e.dead) or not e.has("amp_t") or Vector2(e.pos).distance_to(a.pos) > r + 20.0:
			continue
		shown += 1
		var rr: float = float(e.radius) + 6.0
		f.arc_segments(e.pos, rr, f.clock * 2.0, f.clock * 2.0 + 1.2, Color(ACCENT, .9 * open))
		f.arc_segments(e.pos, rr, f.clock * 2.0 + PI, f.clock * 2.0 + PI + 1.2, Color(ACCENT, .9 * open))

static func trisolar(f, a: Dictionary, lod: int) -> void:
	var now: float = float(a.age)
	var fade: float = minf(1.0, now / .2) * minf(1.0, (float(a.dur) - now) / .3)
	var steps: int = 14 if lod == 0 else 7
	var trails: Array = [[], [], []]
	for j in range(steps + 1):
		a.age = maxf(0.0, now - .45 + .45 * j / steps)
		var suns: Array[Vector2] = Arsenal.trisolar_points(a)
		for k in range(3):
			trails[k].append(suns[k])
	a.age = now
	for k in range(3):
		fading(f, trails[k], Color(ACCENT if k == int(a.eject) else INK, .8 * fade))
	for p in Arsenal.trisolar_points(a):
		f.shape(p, 7.0, 12, 0.0, Color(1, .95, .82, fade), Color(ACCENT, fade), 1.4)

static func hound_head(a: Dictionary) -> Array:
	var q: float = clampf(float(a.hop_t) / float(a.hop_len), 0.0, 1.0)
	var from: Vector2 = a.hop_from
	var to: Vector2 = a.to
	var lift: Vector2 = (to - from).orthogonal().normalized() * minf(60.0, from.distance_to(to) * .3)
	if lift.y > 0:
		lift = -lift
	var ctrl: Vector2 = from.lerp(to, .5) + lift
	return [q, from, ctrl, to]

static func hound(f, a: Dictionary) -> void:
	# The white dwarf's earlier leaps stay as fading arcs; the current one carries a tail.
	var trail: Array = a.trail
	for j in range(trail.size() - 1):
		var fade: float = float(j + 1) / trail.size()
		f.stroke(trail[j], trail[j + 1], Color(GREY, .25 * fade))
	var hop: Array = hound_head(a)
	var q: float = hop[0]
	var tail: Array = []
	for j in range(9):
		tail.append(Arsenal.bezier(hop[1], hop[2], hop[3], maxf(0.0, q - .45 + .45 * j / 8.0)))
	fading(f, tail, Color(1, 1, 1, .9))
	var head: Vector2 = Arsenal.bezier(hop[1], hop[2], hop[3], q)
	f.shape(head, 4.5, 8, 0.0, Color(1, 1, 1), Color(ACCENT, 1.0), 1.2)

static func loom(f, a: Dictionary, lod: int) -> void:
	# Vega's loom: a triangular weave drops over the spot, then cinches shut.
	var t: float = float(a.age)
	var drop: float = minf(1.0, t / .25)
	var cinch: float = clampf((t - 1.3) / .48, 0.0, 1.0)
	var r: float = float(a.radius) * (.4 + .6 * drop) * (1.0 - .68 * cinch * cinch)
	var fade: float = 1.0 if t < 1.78 else maxf(0.0, 1.0 - (t - 1.78) / .12)
	var spacing: float = 19.0 if lod == 0 else 26.0
	for dir_i in range(3):
		var dir := Vector2.from_angle(dir_i * PI / 3.0 + float(a.seed) * .01)
		var n: Vector2 = dir.orthogonal()
		var off: float = -r
		while off <= r:
			var half: float = sqrt(maxf(0.0, r * r - off * off))
			var c: Vector2 = Vector2(a.pos) + n * off
			var sway: Vector2 = n * sin(f.clock * 4.0 + off * .1 + dir_i) * 2.0 * (1.0 - cinch)
			f.stroke(c - dir * half + sway, c + dir * half - sway, Color(INK if dir_i == 0 else GREY, .5 * fade))
			off += spacing
	f.ring(a.pos, r, Color(ACCENT, .85 * fade), 1.4)

static func pulsetrain(f, a: Dictionary) -> void:
	var dir: Vector2 = a.dir
	var n: Vector2 = dir.orthogonal()
	for p in a.pulses:
		var t: float = float(a.age) - float(p.t0)
		if t < 0.0:
			continue
		var at: Vector2 = p.pos
		if bool(p.alive):
			# A radio wavefront: a short bowed arc, brighter at its crest.
			var pts: Array = []
			for j in range(7):
				var s: float = (j - 3) / 3.0
				pts.append(at + n * s * 14.0 - dir * s * s * 7.0)
			line(f, pts, Color(1, 1, 1, .95))
			f.stroke(at - dir * 18.0 + n * 6.0, at - dir * 4.0 + n * 6.0, Color(ACCENT, .5))
			f.stroke(at - dir * 18.0 - n * 6.0, at - dir * 4.0 - n * 6.0, Color(ACCENT, .5))
		elif p.has("hit_at"):
			var since: float = float(a.age) - float(p.hit_at)
			if since < .22:
				f.ring(at, 6.0 + since * 90.0, Color(ACCENT, 1.0 - since / .22), 1.2)

static func spiral(f, at: Vector2, size: float, rot: float, col: Color) -> void:
	for arm in range(2):
		var prev: Vector2 = at
		for j in range(1, 6):
			var q: float = j / 5.0
			var p: Vector2 = at + Vector2.from_angle(rot + arm * PI + q * 2.6) * size * q
			f.stroke(prev, p, col)
			prev = p

static func infall(f, a: Dictionary) -> void:
	var t: float = clampf(float(a.age) / float(a.fall), 0.0, 1.0)
	if t < 1.0:
		var r: float = 236.0 * (1.0 - t * t)
		for b in a.bits:
			var ang: float = float(b.ang) + t * 1.4
			var at: Vector2 = Vector2(a.pos) + Vector2.from_angle(ang) * r
			var back: Vector2 = Vector2(a.pos) + Vector2.from_angle(ang - .12) * minf(236.0, r + 30.0 * t + 6.0)
			f.stroke(back, at, Color(GREY, .35 + .4 * t))
			spiral(f, at, 7.0, f.clock * 5.0 + float(b.ang), Color(INK, .9))
		f.ring(a.pos, 10.0 + 14.0 * t, Color(ACCENT, .3 + .5 * t), 1.0)
		return
	var k: float = clampf((float(a.age) - float(a.fall)) / (float(a.dur) - float(a.fall)), 0.0, 1.0)
	f.ring(a.pos, 72.0 * (1.0 - pow(1.0 - k, 3)), Color(ACCENT, 1.0 - k), 2.4)
	spiral(f, a.pos, 26.0 * (1.0 - k * .5), f.clock * 3.0, Color(1, 1, 1, 1.0 - k))

static func darkmine(f, a: Dictionary) -> void:
	var at: Vector2 = a.pos
	if float(a.boom) < 0.0:
		# Nearly invisible: a faint lensing shimmer that breathes.
		var armed: float = clampf((float(a.age) - float(a.arm)) / .3, 0.0, 1.0)
		var fade: float = minf(1.0, (float(a.dur) - float(a.age)) / .4)
		var breath: float = .5 + .5 * sin(f.clock * 3.0 + float(a.seed))
		var r: float = 13.0 + 3.0 * breath
		for j in range(3):
			var from: float = f.clock * 1.4 + j * TAU / 3.0
			f.arc_segments(at, r, from, from + .9, Color(INK, (.18 + .2 * breath) * armed * fade))
		f.shape(at, 1.6, 4, 0.0, Color(ACCENT, .5 * armed * fade))
		return
	var k: float = clampf((float(a.age) - float(a.boom)) / .55, 0.0, 1.0)
	var r2: float = 72.0 * (1.0 - pow(1.0 - k, 3))
	# Annihilation: a black hole of light with a white rim.
	f.shape(at, r2 * .8, 20, 0.0, Color(0, 0, 0, .6 * (1.0 - k)))
	f.ring(at, r2, Color(1, 1, 1, 1.0 - k), 2.6)
	f.ring(at, r2 * .55, Color(ACCENT, .8 * (1.0 - k)), 1.2)

static func wall(f, a: Dictionary) -> void:
	# The cosmic web rises: a filament of galaxies strung across the path.
	var rise: float = minf(1.0, float(a.age) / .3)
	var fade: float = minf(1.0, (float(a.dur) - float(a.age)) / .35)
	var n: Vector2 = a.normal
	var across: Vector2 = n.orthogonal()
	var half: float = float(a.half) * rise
	var prev: Vector2 = Vector2.INF
	for j in range(23):
		var s: float = (j - 11) / 11.0
		var jitter: float = sin(j * 2.7 + float(a.seed)) * 7.0 + sin(f.clock * 3.0 + j) * 1.5
		var p: Vector2 = Vector2(a.pos) + n * s * half + across * jitter
		if prev != Vector2.INF:
			f.stroke(prev, p, Color(GREY, .55 * fade))
		f.shape(p, 1.6 + (j % 3) * .7, 6, 0.0, Color(INK if j % 4 else ACCENT, .9 * fade))
		prev = p
	f.stroke(Vector2(a.pos) - n * half + across * 15.0, Vector2(a.pos) + n * half + across * 15.0, Color(INK, .12 * fade))
	f.stroke(Vector2(a.pos) - n * half - across * 15.0, Vector2(a.pos) + n * half - across * 15.0, Color(INK, .12 * fade))

static func quasar(f, a: Dictionary, lod: int) -> void:
	var t: float = float(a.age)
	var at: Vector2 = a.pos
	var axis := Vector2.from_angle(float(a.tilt))
	var open: float = minf(1.0, t / .35)
	var fade: float = 1.0 if t < 1.0 else maxf(0.0, 1.0 - (t - 1.0) / .7)
	var steps: int = 30 if lod == 0 else 18
	# The accretion disc: tilted rings with dashes racing round.
	for ring in range(3):
		var rx: float = float(a.radius) * open * (.45 + ring * .27)
		var pts: Array = ellipse(at, rx, rx * .26, float(a.tilt) + PI * .5, steps)
		line(f, pts, Color(ACCENT if ring == 0 else INK, (.75 - ring * .2) * fade))
		var spin: float = -t * (9.0 - ring * 2.0)
		var dash: Vector2 = Transform2D(float(a.tilt) + PI * .5, at) * Vector2(cos(spin) * rx, sin(spin) * rx * .26)
		f.shape(dash, 2.4, 4, 0.0, Color(1, 1, 1, fade))
	f.shape(at, 5.0 + 3.0 * open, 10, 0.0, Color(1, .96, .85, fade))
	if t < 1.0:
		return
	# Twin relativistic jets with knots racing out of the poles.
	var k: float = clampf((t - 1.0) / .5, 0.0, 1.0)
	var reach: float = 215.0 * (1.0 - pow(1.0 - minf(1.0, k * 3.0), 2))
	var jf: float = 1.0 - k
	for side in [-1.0, 1.0]:
		var tip: Vector2 = at + axis * side * reach
		var w: Vector2 = axis.orthogonal() * 9.0 * jf
		f.stroke(at + w, tip, Color(INK, .8 * jf))
		f.stroke(at - w, tip, Color(INK, .8 * jf))
		f.stroke(at, tip, Color(1, 1, 1, jf), 2.0)
		for knot in range(3):
			var q: float = fmod(k * 2.2 + knot / 3.0, 1.0)
			f.shape(at + axis * side * reach * q, 3.0 * jf + 1.0, 6, 0.0, Color(ACCENT, jf))

static func chrono(f, a: Dictionary) -> void:
	# A clock face: twelve ticks, hands that barely creep, held threats echo behind.
	var t: float = float(a.age)
	var at: Vector2 = a.pos
	var open: float = minf(1.0, t / .25)
	var r: float = float(a.radius) * open
	f.ring(at, r, Color(INK, .5), 1.0)
	for j in range(12):
		var d := Vector2.from_angle(j * TAU / 12.0)
		f.stroke(at + d * r * .86, at + d * r * (.96 if j % 3 else .78), Color(INK if j % 3 else ACCENT, .7))
	var creep: float = t * .15 + (sin(t * 40.0) * .02 if t > 1.9 else 0.0)
	f.stroke(at, at + Vector2.from_angle(-PI * .5 + creep * 6.0) * r * .7, Color(1, 1, 1, .9), 2.0)
	f.stroke(at, at + Vector2.from_angle(-PI * .5 + creep) * r * .45, Color(ACCENT, .9), 2.0)
	var shown: int = 0
	for id in a.inside:
		if shown >= 14:
			break
		var e: Dictionary = f.sim.find_enemy(int(id))
		if e.is_empty():
			continue
		shown += 1
		f.ring(e.pos, float(e.radius) + 5.0, Color(INK, .35), 1.0)
		f.ring(e.pos, float(e.radius) + 9.0 + 3.0 * sin(t * 5.0 + shown), Color(INK, .15), 1.0)

static func ghost(f, a: Dictionary) -> void:
	var t: float = float(a.age)
	var at: Vector2 = a.pos
	if bool(a.failed):
		var q: float = clampf(t / float(a.dur), 0.0, 1.0)
		brackets(f, at, 22.0 + 20.0 * q, Color(ACCENT, 1.0 - q))
		return
	# The hijacked threat: amber lock brackets and a trail of hollow after-images.
	var trail: Array = a.trail
	for j in range(trail.size()):
		var fade: float = float(j + 1) / trail.size()
		f.ring(trail[j], 6.0 + 4.0 * fade, Color(ACCENT, .35 * fade), 1.0)
	var size: float = 20.0 + 3.0 * sin(t * 18.0)
	brackets(f, at, size, Color(ACCENT, .95))
	f.ring(at, size * .55, Color(1, 1, 1, .6), 1.0)

static func brackets(f, at: Vector2, size: float, col: Color) -> void:
	for corner in range(4):
		var cx: float = -1.0 if corner % 2 == 0 else 1.0
		var cy: float = -1.0 if corner < 2 else 1.0
		var c: Vector2 = at + Vector2(cx, cy) * size
		f.stroke(c, c - Vector2(cx * size * .45, 0), col)
		f.stroke(c, c - Vector2(0, cy * size * .45), col)

static func goo(f, a: Dictionary) -> void:
	# Grey nanite swarms crawl over each host; fresh jumps stream between ships.
	var t: float = float(a.age)
	var shown: int = 0
	for id in a.hosts:
		if shown >= 10:
			break
		var since: float = t - float(a.hosts[id])
		if since > 3.0:
			continue
		var e: Dictionary = f.sim.find_enemy(int(id))
		if e.is_empty():
			continue
		shown += 1
		var fade: float = minf(1.0, since / .2) * minf(1.0, (3.0 - since) / .3)
		var r: float = float(e.radius) + 5.0
		for j in range(8):
			var ang: float = j * 2.399 + t * (2.0 + (j % 3)) + float(id)
			var p: Vector2 = Vector2(e.pos) + Vector2.from_angle(ang) * r * (.7 + .3 * sin(t * 9.0 + j))
			f.shape(p, 1.5, 4, ang, Color(GREY if j % 3 else INK, .9 * fade))
	for link in a.links:
		var since2: float = t - float(link.t)
		if since2 > .45:
			continue
		var q: float = since2 / .45
		for j in range(5):
			var s: float = clampf(q * 1.4 - j * .1, 0.0, 1.0)
			f.shape(Vector2(link.a).lerp(link.b, s), 1.8, 4, 0.0, Color(INK, 1.0 - q))

# --- one-shot bursts carried as strikes ---

static func strike(f, st: Dictionary, t: float) -> bool:
	var kind: String = str(st.kind)
	if kind not in BURSTS:
		return Arsenal.handles(kind)
	var a: Vector2 = st.from
	var fade: float = 1.0 - t
	match kind:
		"crystal_burst":
			for j in range(10):
				var d := Vector2.from_angle(int(st.seed) * .1 + j * TAU / 10.0)
				var p: Vector2 = a + d * 92.0 * (1.0 - pow(1.0 - t, 2))
				f.stroke(p - d * 8.0 * fade, p + d * 4.0, Color(ICE, fade))
			f.ring(a, 92.0 * (1.0 - pow(1.0 - t, 3)), Color(1, 1, 1, .7 * fade), 1.4)
		"chrono_snap":
			# Time lets go: the clock collapses inward, then rings out.
			var r: float = 116.0 * (1.0 - t * 1.6) if t < .5 else 116.0 * (t - .5) * 2.4
			f.ring(a, absf(r), Color(1, 1, 1 if t < .5 else .8, fade), 2.0)
			for j in range(12):
				var d := Vector2.from_angle(j * TAU / 12.0 + t * 8.0)
				f.stroke(a + d * absf(r) * .8, a + d * absf(r), Color(ACCENT, fade))
		"quasar_jet":
			pass  # the jets are shader light (arsenal_fx.gdshader)
	return true

# --- additive light ---

static func glow(f, glow: Node2D) -> void:
	var sim = f.sim
	if sim == null or sim.arsenal.is_empty():
		return
	var fx = f.build_fx
	var budget: int = [40, 24, 12][int(f.perf_level)]
	for a in sim.arsenal:
		if budget <= 0:
			return
		budget -= 1
		var t: float = float(a.age)
		match str(a.kind):
			"salvo":
				if t >= float(a.delay):
					fx.flame_at(glow, salvo_head(a)[1], 9.0, Color(ACCENT, .55), 0.0)
			"flare":
				if not bool(a.landed):
					var q: float = clampf(t / float(a.fly), 0.0, 1.0)
					fx.glow_at(glow, Arsenal.bezier(a.from, a.ctrl, a.to, q * q * (3.0 - 2.0 * q)), 26.0, Color(ACCENT, .8))
				else:
					var k: float = clampf((t - float(a.fly)) / (float(a.dur) - float(a.fly)), 0.0, 1.0)
					fx.glow_at(glow, a.pos, 90.0, Color(ACCENT, .3 * (1.0 - k)))
					fx.flame_at(glow, a.pos, 30.0, Color(1, .7, .35, .35 * (1.0 - k)), sin(f.clock * 5.0) * .2)
			"crystal":
				if bool(a.landed):
					fx.glow_at(glow, a.pos, 26.0, Color(ICE, .35))
			"trisolar":
				for p in Arsenal.trisolar_points(a):
					fx.flare_at(glow, p, 26.0, Color(1, .85, .55, .65), f.clock)
			"hound":
				var hop: Array = hound_head(a)
				fx.glow_at(glow, Arsenal.bezier(hop[1], hop[2], hop[3], hop[0]), 16.0, Color(1, 1, 1, .7))
			"record":
				fx.glow_at(glow, Arsenal.record_point(a, clampf(t / float(a.dur), 0.0, 1.0)), 20.0, Color(ACCENT, .55))
			"bola":
				var pair: Array[Vector2] = Arsenal.bola_points(a)
				fx.glow_at(glow, pair[1], 14.0, Color(ACCENT, .5))
			"magnify":
				fx.ring_at(glow, a.pos, float(a.radius), Color(ACCENT, .16))
			"quasar":
				if t >= 1.0 and t < 1.3:
					fx.flare_at(glow, a.pos, 110.0, Color(1, 1, 1, .6 * (1.0 - (t - 1.0) / .3)), float(a.tilt) - PI * .25)
			"darkmine":
				if float(a.boom) >= 0.0:
					var k2: float = clampf((t - float(a.boom)) / .55, 0.0, 1.0)
					fx.ring_at(glow, a.pos, 72.0 * (1.0 - pow(1.0 - k2, 3)), Color(1, 1, 1, .5 * (1.0 - k2)))
			"induction":
				if t >= .26 and t < .5:
					fx.flare_at(glow, a.pos, 70.0, Color(ACCENT, (.5 - t) * 3.0), 0.0)
			"infall":
				if t >= float(a.fall):
					var k3: float = clampf((t - float(a.fall)) / (float(a.dur) - float(a.fall)), 0.0, 1.0)
					fx.flare_at(glow, a.pos, 90.0, Color(1, 1, 1, .8 * (1.0 - k3)), f.clock)
			"ghost":
				if not bool(a.failed):
					fx.glow_at(glow, a.pos, 26.0, Color(ACCENT, .35))
			"pulsetrain":
				for p in a.pulses:
					if bool(p.alive) and t >= float(p.t0):
						fx.glow_at(glow, p.pos, 12.0, Color(1, 1, 1, .45))
