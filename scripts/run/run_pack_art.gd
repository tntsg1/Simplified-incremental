extends RefCounted
# Expedition (TODO 486, user's pick: direction C "晶核"): the supply packs drawn as line crystals,
# in the guns' and planetary guns' language — white lines, gold kept for one mark. One rule for the
# three: a gold girdle where the crystal will split, what it holds stencilled below it. Told apart by
# outline: the gun pack a quartz prism pointed at both ends, the chip pack a broad faceted wafer,
# the rare pack a brilliant cut with a gold crown. Opened, all three split at the girdle and the
# light comes out of the gap.
# Drawn on the shelf's pack chip (run_card.gd), the pack's card art (run_fx.gd) and the tear
# (run_shop.gd draw_tear).

const GLOW = preload("res://assets/glow.svg")
const INK := Color("ededed")
const GOLD := Color("ffc94d")
const FILL := Color(.03, .03, .032, .96)

# outline, facets above the girdle, facets below it, the girdle's height, the mark's height
const SHAPES := {
	"weapon": {"outer": [[0, -1.04], [.5, -.6], [.5, .6], [0, 1.04], [-.5, .6], [-.5, -.6]],
		"upper": [[[-.5, -.6], [-.18, -.6], [0, -1.04], [.18, -.6], [.5, -.6]], [[-.18, -.6], [-.18, -.2]], [[.18, -.6], [.18, -.2]]],
		"lower": [[[-.18, -.2], [-.18, .6], [0, 1.04], [.18, .6], [.18, -.2]], [[-.5, .6], [-.18, .6]], [[.5, .6], [.18, .6]]],
		"waist": -.2, "mark": .3, "mark_r": .3},
	"module": {"outer": [[-.96, -.12], [-.56, -.62], [.56, -.62], [.96, -.12], [.56, .66], [-.56, .66]],
		"upper": [[[-.56, -.62], [-.3, -.12], [.3, -.12], [.56, -.62]], [[0, -.62], [-.3, -.12]], [[0, -.62], [.3, -.12]], [[-.56, -.62], [-.66, -.12]], [[.56, -.62], [.66, -.12]], [[-.28, -.62], [-.48, -.12]], [[.28, -.62], [.48, -.12]]],
		"lower": [[[-.3, -.12], [-.22, .66]], [[.3, -.12], [.22, .66]], [[-.66, -.12], [-.4, .66]], [[.66, -.12], [.4, .66]], [[-.96, -.12], [-.66, .28], [-.4, .66]], [[.96, -.12], [.66, .28], [.4, .66]]],
		"waist": -.12, "mark": .27, "mark_r": .22},
	"rare": {"outer": [[-.92, -.36], [-.5, -.9], [.5, -.9], [.92, -.36], [0, 1.04]],
		"upper": [[[-.5, -.9], [-.22, -.36], [0, -.9], [.22, -.36], [.5, -.9]], [[-.5, -.9], [-.92, -.36]], [[-.5, -.9], [-.62, -.36]], [[.5, -.9], [.62, -.36]], [[-.22, -.36], [-.36, -.62], [-.5, -.9]], [[.22, -.36], [.36, -.62], [.5, -.9]]],
		"lower": [[[-.6, -.36], [0, 1.04], [.6, -.36]], [[-.92, -.36], [-.3, .3], [0, 1.04]], [[.92, -.36], [.3, .3], [0, 1.04]], [[-.22, -.36], [0, 1.04], [.22, -.36]]],
		"waist": -.36, "mark": .14, "mark_r": .22},
}

static func reach(id: String) -> float:
	# How far the crystal reaches sideways, in r (to fit it in a well of a given width).
	var m: float = 0.0
	for p in SHAPES[kind_of(id)].outer:
		m = maxf(m, absf(float(p[0])))
	return m

static func kind_of(id: String) -> String:
	return id.trim_prefix("pack_") if SHAPES.has(id.trim_prefix("pack_")) else "weapon"

static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, open: float = 0.0, big: bool = false, a: float = 1.0, fill: Color = FILL) -> void:
	# id: "weapon" / "module" / "rare" (or "pack_…"). r: half the crystal's height. open 0..1: how far
	# it has split (0 sealed). big: the tear's size (the rare pack's glints show there only). a: fade.
	var kind: String = kind_of(id)
	var sh: Dictionary = SHAPES[kind]
	var rare: bool = kind == "rare"
	var w: float = clampf(r * .058, 1.6, 2.6)   # (the line of the guns and bodies: it does not swell with the size)
	var waist: float = float(sh.waist)
	var outer: Array = sh.outer
	var span: float = half_width(outer, waist)
	var lift: Array = {"weapon": [.62, 0.0], "module": [.36, -.3], "rare": [.5, .1]}[kind]
	var up := Vector2(0, -float(lift[0]) * open) * r
	var dn := Vector2(0, .1 * open) * r
	var tilt: float = float(lift[1]) * open
	var fine: bool = big   # (the cut's fine work — bevel, beads, engraving, all the facets — at the tear's size only)
	var fl := Color(fill, fill.a * a)
	if rare:
		glow(ci, c + Vector2(0, r * .1), r * 1.0, Color(GOLD, (.04 + .04 * open) * a))
	# the lower half: its facets, its outline, the mark
	var bp := pts(c, r, clip_half(outer, waist, false), 0.0, dn)
	ci.draw_colored_polygon(bp, fl)
	if fine:
		cut_glass(ci, bp, rare, a, w)
	for i in sh.lower.size():
		ci.draw_polyline(pts(c, r, sh.lower[i], 0.0, dn), Color(INK, (.3 if fine else (.5 if i == 0 else .32)) * a), w * .7, true)
	ring(ci, bp, Color(INK, a), w * 1.15)
	var mc: Vector2 = c + Vector2(0, float(sh.mark)) * r + dn
	var e: float = r * float(sh.mark_r)
	var ew: float = clampf(e * .13, 1.5, 4.0)   # (the mark's line grows with the mark, as tech_tree's glyphs do)
	mark(ci, kind, mc, e, a, ew)
	# the upper half (the cap / the crown)
	var tp := pts(c, r, clip_half(outer, waist, true), tilt, up)
	ci.draw_colored_polygon(tp, fl)
	if fine:
		cut_glass(ci, tp, rare, a, w)
	for i in sh.upper.size():
		ci.draw_polyline(pts(c, r, sh.upper[i], tilt, up), Color(INK, (.4 if fine else (.55 if i == 0 else .34)) * a), w * .75, true)
	ring(ci, tp, Color(INK, .95 * a), w * 1.15)
	if rare:
		# the crown: its table edge in gold
		var tl: Vector2 = c + Vector2(-.5, -.9).rotated(tilt) * r + up
		var tr: Vector2 = c + Vector2(.5, -.9).rotated(tilt) * r + up
		ci.draw_line(tl, tr, Color(GOLD, a), w * 1.6, true)
	if fine:
		studs(ci, tp, Color(INK, .85 * a), w)
		studs(ci, bp, Color(INK, .7 * a), w)
	# the light catches the upper left: a bright stroke along that edge, a spark on the top point
	var top_i: int = 0
	for i in tp.size():
		if tp[i].y < tp[top_i].y:
			top_i = i
	var left_i: int = (top_i - 1 + tp.size()) % tp.size()
	var p0: Vector2 = tp[top_i]
	var p1: Vector2 = tp[left_i]
	if p1.x > p0.x:
		p1 = tp[(top_i + 1) % tp.size()]
	ci.draw_line(p0.lerp(p1, .12), p0.lerp(p1, .7), Color(1, 1, 1, .9 * a), w * 1.5, true)
	glint(ci, p0, r * (.1 if big else .13), Color(1, 1, 1, .8 * a), maxf(1.0, w * .6))
	if rare and big and open > 0.0:
		# the crown flashes once as it comes off
		var fl2: float = sin(clampf(open, 0.0, 1.0) * PI)
		var ta: Vector2 = c + Vector2(-.5, -.9).rotated(tilt) * r + up
		var tb: Vector2 = c + Vector2(.5, -.9).rotated(tilt) * r + up
		glow(ci, (ta + tb) * .5, r * .6, Color(1, .95, .8, .35 * fl2 * a))
		ci.draw_line(ta, tb, Color(1, 1, 1, .8 * fl2 * a), w * 1.2, true)
	if rare and big:
		# two glints set on the crown's corners (they ride the crown as it lifts)
		for sd in [-1.0, 1.0]:
			var at: Vector2 = c + (Vector2(sd * .92, -.36)).rotated(tilt) * r + up
			glint(ci, at, r * .11, Color(GOLD, .9 * a), maxf(1.1, w * .7))
	# the girdle: gold; opened, the light comes out of the gap
	var gy: Vector2 = c + Vector2(0, waist) * r + dn
	if open > 0.0:
		rays(ci, gy, r * span * 2.0, open, r, a)
	if not fine:
		ci.draw_line(gy + Vector2(-span * r, 0), gy + Vector2(span * r, 0), Color(GOLD, .95 * a), w * 1.1, true)
		return
	var hoop := PackedVector2Array()
	for i in 41:
		var th: float = TAU * i / 40.0
		hoop.append(gy + Vector2(cos(th) * span * r, sin(th) * span * r * .1))
	ci.draw_polyline(hoop, Color(GOLD, .95 * a), w * 1.1, true)
	# the girdle's engraving: a row of fine ticks, a gold bead at each end
	var n: int = 7 if span * r > 40.0 else 5
	for k in n:
		var x: float = -span * r * .8 + span * r * 1.6 * float(k) / float(n - 1)
		ci.draw_line(gy + Vector2(x, -w * 1.3), gy + Vector2(x, w * 1.3), Color(.03, .03, .03, .7 * a), maxf(1.0, w * .55), true)
	for sd in [-1.0, 1.0]:
		ci.draw_circle(gy + Vector2(sd * span * r, 0), w * 1.1, Color(INK, .9 * a))

static func mark(ci: CanvasItem, kind: String, at: Vector2, e: float, a: float, w: float) -> void:
	# What the pack holds: the gun cards' own mark (tech_tree "turrets"), a chip with its pins, a star.
	var col := Color(INK, .95 * a)
	match kind:
		"weapon":
			ci.draw_rect(Rect2(at + Vector2(-e * .7, e * .2), Vector2(e * 1.4, e * .55)), col, false, w)
			ci.draw_arc(at + Vector2(0, e * .2), e * .45, PI, TAU, 12, col, w, true)
			ci.draw_line(at + Vector2(0, e * .05), at + Vector2(e * .8, -e * .75), col, w * 1.4, true)
		"module":
			var q: float = e * .5
			ring(ci, PackedVector2Array([at + Vector2(-q, -q), at + Vector2(q, -q), at + Vector2(q, q), at + Vector2(-q, q)]), col, w)
			for k in 2:
				var f: float = -q * .4 + k * q * .8
				for s in [-1.0, 1.0]:
					ci.draw_line(at + Vector2(s * q, f), at + Vector2(s * (q + e * .32), f), col, w * .85, true)
					ci.draw_line(at + Vector2(f, s * q), at + Vector2(f, s * (q + e * .32)), col, w * .85, true)
			ci.draw_circle(at, maxf(1.5, e * .17), Color(GOLD, a))
		_:
			star(ci, at, e, e * .42, Color(GOLD, a), w)
			ci.draw_circle(at, maxf(1.4, e * .17), Color(1, .97, .85, a))

# --- helpers ---

static func cut_glass(ci: CanvasItem, p: PackedVector2Array, rare: bool, a: float, w: float) -> void:
	# The crystal's thickness: its left part catches a little light, an inner edge runs inside the
	# outline (a bevel), so the line reads as cut glass rather than a flat shape.
	var cen := Vector2.ZERO
	for q in p:
		cen += q
	cen /= float(p.size())
	var lit := PackedVector2Array()
	for q in p:
		lit.append(Vector2(minf(q.x, cen.x), q.y))
	ci.draw_colored_polygon(lit, Color(1, .95, .8, .05 * a) if rare else Color(1, 1, 1, .045 * a))
	var inner := PackedVector2Array()
	for q in p:
		inner.append(cen + (q - cen) * .8)
	ring(ci, inner, Color(INK, .18 * a), maxf(1.0, w * .6))

static func studs(ci: CanvasItem, p: PackedVector2Array, col: Color, w: float) -> void:
	# a small bead on each corner of the cut
	for q in p:
		ci.draw_circle(q, maxf(1.1, w * .75), col)

static func pts(c: Vector2, r: float, a: Array, ang: float = 0.0, off := Vector2.ZERO) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in a:
		o.append(c + Vector2(p[0], p[1]).rotated(ang) * r + off)
	return o

static func ring(ci: CanvasItem, p: PackedVector2Array, col: Color, w: float) -> void:
	var q := p.duplicate()
	q.append(p[0])
	ci.draw_polyline(q, col, w, true)

static func glow(ci: CanvasItem, at: Vector2, rad: float, col: Color) -> void:
	ci.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * rad, Vector2.ONE * rad * 2.0), false, col)

static func star(ci: CanvasItem, at: Vector2, ro: float, ri: float, col: Color, w: float) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(at + Vector2.from_angle(-PI * .5 + i * PI / 5.0) * (ro if i % 2 == 0 else ri))
	ring(ci, p, col, w)

static func glint(ci: CanvasItem, at: Vector2, s: float, col: Color, w: float) -> void:
	ci.draw_line(at + Vector2(0, -s), at + Vector2(0, s), col, w, true)
	ci.draw_line(at + Vector2(-s * .6, 0), at + Vector2(s * .6, 0), col, w, true)

static func rays(ci: CanvasItem, at: Vector2, width: float, open: float, r: float, a: float) -> void:
	glow(ci, at, width * .7, Color(1, .85, .5, .24 * open * a))
	for k in 7:
		var ang: float = -PI * .5 + (float(k) - 3.0) * .2
		var d: float = r * (.35 + .55 * open)
		var q0: Vector2 = at + Vector2((float(k) - 3.0) * width * .12, 0)
		ci.draw_line(q0, q0 + Vector2.from_angle(ang) * d, Color(GOLD, .55 * (1.0 - open * .3) * a), maxf(1.0, r * .012), true)

static func half_width(outer: Array, y: float) -> float:
	var best: float = 0.0
	for i in outer.size():
		var p: Array = outer[i]
		var q: Array = outer[(i + 1) % outer.size()]
		if (p[1] - y) * (q[1] - y) <= 0.0 and p[1] != q[1]:
			best = maxf(best, absf(lerpf(p[0], q[0], (y - p[1]) / (q[1] - p[1]))))
	return best

static func clip_half(outer: Array, y: float, upper: bool) -> Array:
	# The outline cut at y: the part above (upper) or below it.
	var o: Array = []
	for i in outer.size():
		var p: Array = outer[i]
		var q: Array = outer[(i + 1) % outer.size()]
		var pin: bool = (p[1] <= y) if upper else (p[1] >= y)
		var qin: bool = (q[1] <= y) if upper else (q[1] >= y)
		if pin:
			o.append(p)
		if pin != qin and p[1] != q[1]:
			o.append([lerpf(p[0], q[0], (y - p[1]) / (q[1] - p[1])), y])
	return o
