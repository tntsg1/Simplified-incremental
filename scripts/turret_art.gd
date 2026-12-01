extends RefCounted
class_name TurretArt
# The turret as the run has built it (炮台换代, design/实力成长草案.md §4): two layers.
#   Mk (1-5), from the trunks' total level: the mount's outline, the rings and the barrel grow.
#   Parts, from the big upgrades bought: each one a piece you can see at a glance.
# Black, white and the gold accent; no frames. Drawn top-down, `aim` the barrel's direction.

const BG := Color("141414")
const PLATE := Color("1d1d1d")
const INK := Color("ededed")
const GREY := Color("b4b4b4")
const DIM := Color("6a6a6a")
const GOLD := Color("ffc94d")
const FUSE := Color("ff5a3c")
const ARC := Color("cfe6ff")
const LOD_R := 26.0  # below this radius: battle size, the fine detail drops out

# The parts, by the big upgrade that adds them.
const PARTS := ["twin_mount", "hi_ex", "deadly_crit", "arc_chain", "detonation"]

static func mk_of(total_level: int) -> int:
	# Trunk levels summed (damage + reload + crit + turrets ...): Mk I to Mk V.
	if total_level >= 400:
		return 5
	if total_level >= 160:
		return 4
	if total_level >= 60:
		return 3
	if total_level >= 20:
		return 2
	return 1

static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, edge: Color, w: float) -> void:
	if fill.a > 0.0:
		ci.draw_colored_polygon(pts, fill)
	if edge.a > 0.0:
		var closed := pts.duplicate()
		closed.append(pts[0])
		ci.draw_polyline(closed, edge, w, true)

static func box(c: Vector2, u: Vector2, v: Vector2, back: float, front: float, half: float) -> PackedVector2Array:
	# A rectangle along u from -back to +front, half-width `half` across v.
	return PackedVector2Array([c - u * back - v * half, c + u * front - v * half, c + u * front + v * half, c - u * back + v * half])

static func ngon(c: Vector2, r: float, n: int, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		pts.append(c + Vector2.from_angle(rot + i * TAU / n) * r)
	return pts

static func draw(ci: CanvasItem, p: Vector2, r: float, aim: float, mk: int, parts: Array, t: float = 0.0, heat: float = 0.0, fire: float = 0.0) -> void:
	# r: the mount's radius. fire: 0..1 just after a shot (the muzzle flashes, the barrel kicks).
	# Below LOD_R only the silhouette, the barrels and the parts' shapes carry, in thicker strokes.
	var u := Vector2.from_angle(aim)
	var v := u.orthogonal()
	var small: bool = r < LOD_R
	var w: float = maxf(2.0, r * .095) if small else maxf(1.0, r * .045)
	var edge: float = w * 1.5  # the outer silhouette
	var fine: float = maxf(1.0, w * .55)
	var grow: float = 1.0 + .06 * (mk - 1)
	var big: float = 1.35 if small else 1.0  # parts come up larger at battle size
	# --- Mount: its outline changes with every Mk ---------------------------------------------
	var mount_r: float = r * (1.0 + .06 * (mk - 1))
	if mk >= 3:
		# Outriggers on the diagonals (Mk III), stabiliser legs (IV), broad wings (V).
		var leg: float = [0.0, 0.0, 0.0, .42, .62, .78][mk]
		var half: float = [0.0, 0.0, 0.0, .16, .16, .3][mk]
		# Mk III braces only the back (the recoil side); IV and V stand on all four.
		var dirs: Array = [u.rotated(PI * .75), u.rotated(-PI * .75)] if mk == 3 else [u.rotated(PI * .25), u.rotated(PI * .75), u.rotated(-PI * .75), u.rotated(-PI * .25)]
		for d0 in dirs:
			var d: Vector2 = d0
			var o := d.orthogonal()
			var foot: Vector2 = p + d * mount_r * (1.0 + leg)
			var pts := PackedVector2Array([p + d * mount_r * .7 + o * mount_r * half * 1.6, foot + o * mount_r * half, foot - o * mount_r * half, p + d * mount_r * .7 - o * mount_r * half * 1.6])
			poly(ci, pts, PLATE, Color(GREY, .95), edge)
			if mk >= 5 and not small:
				ci.draw_line(p + d * mount_r * 1.2 + o * mount_r * half * .9, p + d * mount_r * 1.2 - o * mount_r * half * .9, Color(GREY, .6), fine, true)
			if mk >= 4:
				ci.draw_line(foot + o * mount_r * half, foot - o * mount_r * half, GOLD, w * 1.6, true)
	poly(ci, ngon(p, mount_r, 8, PI / 8.0), PLATE, Color(GREY, .95), edge)
	if mk >= 2 and not small:
		for i in range(8):
			ci.draw_circle(p + Vector2.from_angle(i * TAU / 8.0) * mount_r * .84, r * .04, Color(DIM, 1.0))
	# Gold rings: one broken ring (II), one whole (III), two (IV), two with a lit band (V).
	var ring_r: float = mount_r * 1.16
	if mk == 2:
		for i in range(4):
			var a0: float = i * TAU / 4.0 + .2
			ci.draw_arc(p, ring_r, a0, a0 + TAU / 4.0 - .4, 12, Color(GOLD, .9), w, true)
	elif mk >= 3:
		if mk >= 5:
			var b: float = .5 + .5 * sin(t * 2.2)
			ci.draw_arc(p, ring_r + r * .08, 0, TAU, 48, Color(GOLD, .16 + .08 * b), r * .16, true)
		ci.draw_arc(p, ring_r, 0, TAU, 48, Color(GOLD, .95), w * (1.7 if mk >= 5 else 1.3), true)
		if mk >= 4:
			ci.draw_arc(p, ring_r + r * .16, 0, TAU, 48, Color(GOLD, .95), w * 1.2, true)
	# --- Side charges (Detonation): two pods off the flanks, bold stripes ----------------------
	var body_l: float = r * .72 * grow
	var body_w: float = r * .55 * grow
	if "detonation" in parts:
		for side in [-1.0, 1.0]:
			var sq: float = r * .27 * big
			var pc: Vector2 = p - u * mount_r * .55 + v * side * (mount_r * 1.1 + sq * .4)
			poly(ci, box(pc, u, v, sq, sq, sq), Color(GOLD, .95), BG, w)
			for k in range(3):
				var x: float = (k - 1) * sq * .62
				ci.draw_line(pc + u * (x - sq * .45) - v * sq * .95, pc + u * (x + sq * .45) + v * sq * .95, BG, w * (1.4 if small else 1.8), true)
			poly(ci, box(pc, u, v, sq, sq, sq), Color(0, 0, 0, 0), INK, edge * .8)
	# --- Drum magazine (High-Explosive Warheads): out past the mount, a fuse light ---------------
	if "hi_ex" in parts:
		var dr: float = r * .36 * big
		var dc: Vector2 = p + u * body_l * .75 + v * (mount_r * .95 + dr * .6)
		ci.draw_circle(dc, dr, BG)
		ci.draw_arc(dc, dr, 0, TAU, 20, Color(INK, .95), w, true)
		if not small:
			for k in range(6):
				ci.draw_circle(dc + Vector2.from_angle(k * TAU / 6.0 + t * .6) * r * .22, r * .06, Color(GREY, .9))
		var blink: float = 1.0 if fmod(t, 1.0) < .55 else .35
		ci.draw_circle(dc, maxf(1.5, r * .08), Color(FUSE, blink))
	# --- Barrels: longer with every Mk ---------------------------------------------------------
	var kick: float = fire * r * .18
	var twin: bool = "twin_mount" in parts
	var bl: float = r * (1.0 + .25 * (mk - 1)) - kick
	var bw: float = r * (.14 + .015 * mk) * (1.35 if mk >= 5 else 1.0) * (1.15 if small else 1.0)
	var offsets: Array = [-.27, .27] if twin else [0.0]
	for o in offsets:
		var root: Vector2 = p + v * float(o) * r * grow + u * body_l * .4
		var hot: Color = INK.lerp(Color(1, .42, .24), .85 * heat)
		poly(ci, box(root, u, v, 0.0, bl, bw), BG, hot, edge)
		if mk >= 5:
			ci.draw_line(root + u * r * .12, root + u * (bl * .75), Color(GOLD, .95), fine * 1.2, true)
		var tip: Vector2 = root + u * bl
		if "hi_ex" in parts:
			# A fat warhead seated in the muzzle.
			var hc: Vector2 = tip + u * r * .1
			ci.draw_circle(hc, bw * .85, FUSE)
			ci.draw_arc(hc, bw * .85, 0, TAU, 16, INK, w, true)
		elif mk >= 3:
			poly(ci, box(tip, u, v, r * .14, r * .06, bw * 1.6), BG, Color(INK, .95), w)
		if fire > 0.0:
			ci.draw_circle(tip + u * r * .22, r * (.07 + .1 * fire), Color(1, 1, 1, .95 * fire))
			for k in range(3):
				var a: float = (k - 1) * .5
				ci.draw_line(tip + u.rotated(a) * r * .14, tip + u.rotated(a) * r * (.3 + .25 * fire), Color(GOLD, .9 * fire), w, true)
	# --- Arc coils (Chain Arc): three bold rings round the barrel roots, a spark now and then ------
	if "arc_chain" in parts:
		var span: float = (.27 * 2.0) * r * grow + bw * 2.0 if twin else bw * 2.0
		var ring: float = maxf(1.5, r * .045 * big)
		for k in range(4):
			var cc: Vector2 = p + u * (body_l * .4 + r * (.3 + k * .13))
			poly(ci, box(cc, u, v, ring * 1.8, ring * 1.8, span * .5 + r * .14), Color(ARC, .2), Color(0, 0, 0, 0), 0)
			poly(ci, box(cc, u, v, ring, ring, span * .5 + r * .1), ARC, Color(0, 0, 0, 0), 0)
		# Two sparks always crackle ahead of the muzzle.
		var mz: Vector2 = p + u * (body_l * .4 + bl + r * .15)
		for side in [-1.0, 1.0]:
			var pts := PackedVector2Array([mz + v * side * span * .3])
			var dir: Vector2 = (u + v * side * .55).normalized()
			for k in range(3):
				var jit: float = (1.0 if (k + int(t * 12.0)) % 2 == 0 else -1.0) * r * .1
				pts.append(pts[0] + dir * r * (.24 if small else .17) * (k + 1) + dir.orthogonal() * jit)
			ci.draw_polyline(pts, ARC, w * 1.3, true)
	# --- Body: an armoured head, chamfered nose, angled cheeks ---------------------------------
	var shape := [[.62, .42], [.3, 1.0], [-.62, 1.0], [-.82, .55], [-.82, -.55], [-.62, -1.0], [.3, -1.0], [.62, -.42]]
	var body := PackedVector2Array()
	for q in shape:
		body.append(p + u * body_l * float(q[0]) + v * body_w * float(q[1]))
	poly(ci, body, PLATE, INK, edge)
	if not small:
		var roof := PackedVector2Array()
		for q in shape:
			roof.append(p + u * body_l * float(q[0]) * .7 + v * body_w * float(q[1]) * .62)
		poly(ci, roof, BG, Color(GREY, .35), fine)
	if mk >= 2:
		# The gold spine: every Mk past the first has one.
		ci.draw_line(p - u * body_l * .2, p + u * body_l * .45, GOLD, w * (1.6 if small else 1.3), true)
	# Mk count: one gold bar per Mk across the back of the hull.
	if mk >= 4 and not small:
		for side in [-1.0, 1.0]:
			ci.draw_line(p - u * body_l * .35 + v * side * body_w * .55, p + u * body_l * .2 + v * side * body_w * .55, Color(GOLD, .7), fine, true)
	# --- Optic (Deadly Crits): a big lens out on the shoulder, its laser bright ahead ----------
	if "deadly_crit" in parts:
		# A scope tube along the barrel's flank, out past the hull, a red lens and its laser.
		var side_off: float = (.27 * r * grow + bw * 2.0 + r * .12) if twin else bw * 2.6
		var s0: Vector2 = p - v * (side_off + r * .1) + u * body_l * .1
		var s1: Vector2 = s0 + u * r * (.9 + .12 * mk)
		var tube: float = r * .13
		poly(ci, box(s0, u, v, 0.0, s1.distance_to(s0), tube), PLATE, INK, edge * .8)
		poly(ci, box(s0 + u * r * .1, u, v, r * .06, r * .06, tube * 1.5), BG, INK, w)
		var reach: float = minf(r * 6.0, 160.0)
		var lw: float = maxf(2.0, w * 1.1)
		for k in range(6):
			ci.draw_line(s1 + u * reach * k / 6.0, s1 + u * reach * (k + 1) / 6.0, Color(FUSE, .75 * (1.0 - k / 6.0)), lw, true)
		ci.draw_circle(s1, maxf(6.0, tube * 2.0), Color(FUSE, .25))
		ci.draw_circle(s1, maxf(3.0, tube * 1.1), FUSE)
