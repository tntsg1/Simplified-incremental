extends Node2D
# One threat's named drawing on its own canvas item. The battlefield moves, squashes and
# turns it every frame; the drawing itself is re-recorded only every few frames when the
# frame governor asks for it, so a crowded field keeps every threat's real art.
# The art draws through fill_circle / arc_line / poly_line / fill_poly / art_line (see the art
# scripts). Here they are turned into triangles and handed over as one triangle array: one
# draw call per threat instead of one per circle, arc and antialiased line.
const MonsterArt = preload("res://scripts/monster_art.gd")
const MonsterArtFine = preload("res://scripts/monster_art_fine.gd")
const MonsterArtV3 = preload("res://scripts/monster_art_v3.gd")
const FEATHER := 0.9  # soft edge on lines and arcs, in canvas units (stands in for antialiasing)

static var native: bool = false  # comparison captures: draw with the plain canvas calls
static var fans: Dictionary = {}
static var arc_units: Dictionary = {}
static var draw_usec: int = 0  # profiling: time spent re-recording art
static var draw_count: int = 0  # segment count -> unit triangle fan (centre, rim, rim) x n

var key: String = ""
var e: Dictionary = {}
var size: float = 1.0
var heading: float = 0.0
var spin: float = 0.0
var alpha: float = 1.0
var flash: float = 0.0
var open: float = 0.0
var clock: float = 0.0  # read by the art as f.clock
var drawn_frame: int = -100
var used_frame: int = -100
var tris := PackedVector2Array()
var cols := PackedColorArray()

static func fan(n: int) -> PackedVector2Array:
	if not fans.has(n):
		var out := PackedVector2Array()
		for i in range(n):
			out.append(Vector2.ZERO)
			out.append(Vector2.from_angle(TAU * i / n))
			out.append(Vector2.from_angle(TAU * (i + 1) / n))
		fans[n] = out
	return fans[n]

func paint(count: int, color: Color) -> void:
	var fill := PackedColorArray()
	fill.resize(count)
	fill.fill(color)
	cols.append_array(fill)

func fill_circle(c: Vector2, r: float, color: Color) -> void:
	if native:
		draw_circle(c, r, color)
		return
	if r <= 0.0 or color.a <= 0.0:
		return
	var n: int = clampi(int(r * .8) + 6, 6, 40)
	var unit: PackedVector2Array = fan(n)
	tris.append_array(Transform2D(Vector2(r, 0), Vector2(0, r), c) * unit)
	paint(unit.size(), color)

func fill_poly(shape, color: Color) -> void:
	var points := PackedVector2Array(shape)
	if native:
		draw_colored_polygon(points, color)
		return
	if points.size() < 3 or color.a <= 0.0:
		return
	var index: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	for i in index:
		tris.append(points[i])
	paint(index.size(), color)

func strip(points: PackedVector2Array, color: Color, width: float) -> void:
	# A polyline as quads, with a feathered fringe either side that fades to nothing:
	# 18 vertices a segment, written in place.
	var segments: int = points.size() - 1
	if segments < 1 or color.a <= 0.0:
		return
	var half: float = maxf(width, 1.0) * .5
	var clear := Color(color, 0.0)
	var v: int = tris.size()
	tris.resize(v + segments * 18)
	cols.resize(v + segments * 18)
	for i in range(segments):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var along: Vector2 = b - a
		var n: Vector2 = Vector2(-along.y, along.x).normalized()
		var inner: Vector2 = n * half
		var outer: Vector2 = n * (half + FEATHER)
		var a0: Vector2 = a - inner
		var a1: Vector2 = a + inner
		var b0: Vector2 = b - inner
		var b1: Vector2 = b + inner
		var ao: Vector2 = a + outer
		var bo: Vector2 = b + outer
		var au: Vector2 = a - outer
		var bu: Vector2 = b - outer
		tris[v] = a0; tris[v + 1] = a1; tris[v + 2] = b1
		tris[v + 3] = a0; tris[v + 4] = b1; tris[v + 5] = b0
		tris[v + 6] = a1; tris[v + 7] = ao; tris[v + 8] = bo
		tris[v + 9] = a1; tris[v + 10] = bo; tris[v + 11] = b1
		tris[v + 12] = a0; tris[v + 13] = b0; tris[v + 14] = bu
		tris[v + 15] = a0; tris[v + 16] = bu; tris[v + 17] = au
		for k in range(6):
			cols[v + k] = color
		cols[v + 6] = color; cols[v + 7] = clear; cols[v + 8] = clear
		cols[v + 9] = color; cols[v + 10] = clear; cols[v + 11] = color
		cols[v + 12] = color; cols[v + 13] = color; cols[v + 14] = clear
		cols[v + 15] = color; cols[v + 16] = clear; cols[v + 17] = clear
		v += 18

func art_line(a: Vector2, b: Vector2, color: Color, width: float = 1.0, _antialiased: bool = false) -> void:
	if native:
		draw_line(a, b, color, width, _antialiased)
		return
	strip(PackedVector2Array([a, b]), color, width)

func stroke(a: Vector2, b: Vector2, color: Color, width: float = 1.5) -> void:
	if native:
		draw_line(a, b, color, width, true)
		return
	strip(PackedVector2Array([a, b]), color, width)

func poly_line(points, color: Color, width: float = 1.0, _antialiased: bool = false) -> void:
	if native:
		draw_polyline(PackedVector2Array(points), color, width, _antialiased)
		return
	strip(PackedVector2Array(points), color, width)

func arc_line(c: Vector2, r: float, from: float, to: float, segments: int, color: Color, width: float = 1.0, _antialiased: bool = false) -> void:
	if native:
		draw_arc(c, r, from, to, segments, color, width, _antialiased)
		return
	if r <= 0.0 or segments < 1:
		return
	# Reuse the unit arc: position, radius and rotation are applied in native array code.
	# Bound the cache because a few animations change the span continuously.
	var span: float=to-from
	var key:=Vector2(span,segments)
	if not arc_units.has(key):
		if arc_units.size()>=256: arc_units.erase(arc_units.keys()[0])
		var unit:=PackedVector2Array()
		unit.resize(segments+1)
		for i in range(segments+1): unit[i]=Vector2.from_angle(span*float(i)/segments)
		arc_units[key]=unit
	var basis:=Transform2D(Vector2.from_angle(from)*r,Vector2.from_angle(from+PI*.5)*r,c)
	var points: PackedVector2Array=basis*arc_units[key]
	strip(points, color, width)

func _draw() -> void:
	if key == "" or e.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	tris.clear()
	cols.clear()
	var _drawn: bool = MonsterArtV3.draw(self, key, e, Vector2.ZERO, size, heading, spin, alpha, flash, open) or MonsterArtFine.draw(self, key, e, Vector2.ZERO, size, heading, spin, alpha, flash, open) or MonsterArt.draw(self, key, e, Vector2.ZERO, size, heading, spin, alpha, flash, open)
	if not tris.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array(), tris, cols)
	draw_usec += Time.get_ticks_usec() - t0
	draw_count += 1
