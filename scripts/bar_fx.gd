extends Control
# The bottom bar as a live hologram panel (under the bar's buttons; action_dock.gd draws on top):
# - it tilts a few degrees towards the cursor (the near end swells, the far end recedes) and its
#   layers slide apart for depth: plate one way, buttons and keycaps the other;
# - an amber light rides its top edge under the cursor and lights the fine grid inside;
# - the cursor drags a short trail and the grid ripples behind it like water;
# - a press sends a wave of light along the bar's rims, lighting each button it passes;
# - the system buttons lean towards a nearby cursor (magnet).
# Everything eases; with interface motion off only the static plate and light remain.

const ACCENT := Color("ffc94d")
const INK := Color("ededed")
const GRID := 14.0
const TILT := 0.07        # edge height change at full tilt
const SQUEEZE := 7.0      # px the receding end draws in
const PARALLAX := 6.0     # px the layers slide apart
const SPOT_REACH := 150.0
const WAVE_SPEED := 1150.0
const WAVE_LIFE := 1.3
const TRAIL_LIFE := .55
const MAGNET_REACH := 110.0
const MAGNET_PULL := 5.0

var game: Control
var dock: Control
var bar: Control          # the "Bottom" panel (its own style is cleared; this layer paints it)
var bar_rect := Rect2()   # where the bar sits at rest (local px)
var magnets: Array[Control] = []
var clock: float = 0.0
var tilt: float = 0.0     # -1 (leaning left) .. 1 (leaning right)
var near: float = 0.0     # 1 with the cursor over or just above the bar
var spot_x: float = 0.0
var spot: float = 0.0
var waves: Array[Vector2] = []      # (origin x, age)
var trail: Array[Vector3] = []      # (x, y, age)
var last_mouse := Vector2(-1, -1)
var shift: float = 0.0    # the plate's parallax offset this frame
var front: Control        # the layer over the buttons that draw_front paints

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func moving() -> bool:
	return game == null or bool(game.ui_motion)

func ripple(x: float) -> void:
	# A wave of light along both rims from x.
	if waves.size() < 6:
		waves.append(Vector2(x, 0.0))

func lean() -> float:
	# How far the keycaps slide (the opposite way to the plate) for depth.
	return -shift * 1.2

func _process(delta: float) -> void:
	if game == null or bar == null:
		return
	visible = bar.visible and game.ui.visible
	if not visible:
		return
	clock += delta
	var m: Vector2 = dock.pointer() if dock != null else get_local_mouse_position()
	var inside: bool = get_viewport_rect().has_point(get_global_mouse_position()) or dock.mouse_override.x >= 0.0
	var want_near: float = 1.0 if inside and m.y > bar_rect.position.y - 140.0 and m.y < bar_rect.end.y + 30.0 else 0.0
	near = lerpf(near, want_near, 1.0 - exp(-(7.0 if want_near > near else 3.0) * delta))
	var lean_goal: float = clampf((m.x - bar_rect.get_center().x) / (bar_rect.size.x * .5), -1.0, 1.0) * want_near if moving() else 0.0
	tilt = lerpf(tilt, lean_goal, 1.0 - exp(-5.0 * delta))
	spot_x = lerpf(spot_x, clampf(m.x, bar_rect.position.x, bar_rect.end.x), 1.0 - exp(-18.0 * delta)) if spot > .01 else clampf(m.x, bar_rect.position.x, bar_rect.end.x)
	spot = lerpf(spot, want_near, 1.0 - exp(-(10.0 if want_near > spot else 2.5) * delta))
	# Layers slide apart: the plate (and the buttons on it) away from the cursor's side.
	shift = -tilt * PARALLAX
	bar.position.x = bar_rect.position.x + shift
	# Waves run out along the rims.
	for i in range(waves.size() - 1, -1, -1):
		waves[i].y += delta
		if waves[i].y > WAVE_LIFE:
			waves.remove_at(i)
	# The cursor's trail over the bar.
	for i in range(trail.size() - 1, -1, -1):
		trail[i].z += delta
		if trail[i].z > TRAIL_LIFE:
			trail.remove_at(i)
	if moving() and bar_rect.grow(30.0).has_point(m) and m.distance_to(last_mouse) > 3.0:
		trail.append(Vector3(m.x, m.y, 0.0))
		if trail.size() > 14:
			trail.remove_at(0)
	last_mouse = m
	# Magnet and wave light on the system buttons.
	for b in magnets:
		if not is_instance_valid(b) or not b.visible:
			continue
		var base: Vector2 = b.get_meta("base_pos", b.position)
		var centre: Vector2 = bar.position + base + b.size * .5
		var pull := Vector2.ZERO
		if moving():
			var d: Vector2 = m - centre
			var reach: float = MAGNET_REACH + b.size.x * .5
			if d.length() < reach:
				pull = d.normalized() * MAGNET_PULL * (1.0 - d.length() / reach) * minf(1.0, d.length() / 20.0)
		var now: Vector2 = b.get_meta("pull", Vector2.ZERO)
		now = now.lerp(pull, 1.0 - exp(-12.0 * delta))
		b.set_meta("pull", now)
		b.position = base + now
		var lit: float = wave_light(centre.x)
		b.self_modulate = Color(1.0 + .6 * lit, 1.0 + .5 * lit, 1.0 + .25 * lit)
	queue_redraw()
	if front != null:
		front.queue_redraw()

func wave_light(x: float) -> float:
	# How brightly a passing wave lights something at x (0..1).
	var best: float = 0.0
	for w in waves:
		var run: float = w.y * WAVE_SPEED
		var fade: float = 1.0 - w.y / WAVE_LIFE
		for dir in [-1.0, 1.0]:
			var d: float = absf(w.x + dir * run - x)
			best = maxf(best, exp(-pow(d / 40.0, 2.0)) * fade)
	return best

func corners() -> PackedVector2Array:
	# The plate as a perspective quad: the end nearest the cursor stands taller.
	var r := Rect2(bar_rect.position + Vector2(shift, 0.0), bar_rect.size)
	var hl: float = r.size.y * (1.0 - TILT * tilt)
	var hr: float = r.size.y * (1.0 + TILT * tilt)
	var cy: float = r.get_center().y
	var sl: float = maxf(0.0, tilt) * SQUEEZE
	var sr: float = maxf(0.0, -tilt) * SQUEEZE
	return PackedVector2Array([Vector2(r.position.x + sl, cy - hl * .5), Vector2(r.end.x - sr, cy - hr * .5), Vector2(r.end.x - sr, cy + hr * .5), Vector2(r.position.x + sl, cy + hl * .5)])

func quad(q: PackedVector2Array, u: float, v: float) -> Vector2:
	return q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v)

func _draw() -> void:
	if bar_rect.size.x <= 0.0:
		return
	var o: float = float(dock.open) if dock != null else 1.0
	var q: PackedVector2Array = corners()
	# Plate: darker below, the near end a touch lighter, fading back when tucked.
	var a: float = lerpf(.35, .97, o)
	var lit_l: float = .02 * maxf(0.0, -tilt)
	var lit_r: float = .02 * maxf(0.0, tilt)
	draw_polygon(q, PackedColorArray([Color(.095 + lit_l, .095 + lit_l, .095 + lit_l, a), Color(.095 + lit_r, .095 + lit_r, .095 + lit_r, a), Color(.07, .07, .07, a), Color(.07, .07, .07, a)]))
	# The fine grid: one dot column every GRID px; the spot lights it, the trail ripples it.
	var cols: int = int(bar_rect.size.x / GRID)
	var rows: int = int(bar_rect.size.y / GRID)
	var segs := PackedVector2Array()
	var cols_c := PackedColorArray()
	for i in range(1, cols):
		var u: float = float(i) / cols
		var x: float = lerpf(q[0].x, q[1].x, u)
		var light: float = spot * exp(-pow((x - spot_x) / SPOT_REACH, 2.0))
		var lift: float = 0.0
		for t in trail:
			var d: float = absf(x - t.x)
			if d < 160.0:
				lift += 3.5 * exp(-t.z * 5.0) * exp(-d / 60.0) * sin(d * .1 - t.z * 16.0)
		light = minf(1.0, light + absf(lift) * .08 + wave_light(x) * .6)
		var col := Color(ACCENT.lerp(INK, .4), (.05 + .4 * light) * lerpf(.4, 1.0, o))
		for j in range(1, rows):
			var p: Vector2 = quad(q, u, float(j) / rows) + Vector2(0.0, lift)
			segs.append(p)
			segs.append(p + Vector2(0.0, 1.6))
			cols_c.append(col)
	if not segs.is_empty():
		draw_multiline_colors(segs, cols_c, 1.6)
	var rim := Color(.2, .2, .2, lerpf(.4, 1.0, o))
	draw_polyline(PackedVector2Array([q[0], q[1], q[2], q[3], q[0]]), rim, 1.2, true)

func draw_front(ci: CanvasItem) -> void:
	# Above the bar's buttons and keycaps (a layer main.gd adds over the dock): the cursor's light on
	# the top edge, passing waves on both rims and the cursor's trail.
	if bar_rect.size.x <= 0.0 or not visible:
		return
	var q: PackedVector2Array = corners()
	if spot > .01:
		var steps: int = 24
		var reach: float = SPOT_REACH * 1.4
		var prev := Vector2.ZERO
		for k in range(steps + 1):
			var x: float = spot_x - reach + 2.0 * reach * k / steps
			var u: float = clampf((x - q[0].x) / maxf(1.0, q[1].x - q[0].x), 0.0, 1.0)
			var p: Vector2 = q[0].lerp(q[1], u)
			if k > 0:
				var f: float = exp(-pow((x - spot_x) / (reach * .45), 2.0)) * spot
				ci.draw_line(prev, p, Color(ACCENT, .9 * f), 2.0, true)
				ci.draw_line(prev + Vector2(0, 1), p + Vector2(0, 1), Color(ACCENT, .25 * f), 5.0, true)
			prev = p
	for w in waves:
		var run: float = w.y * WAVE_SPEED
		var fade: float = 1.0 - w.y / WAVE_LIFE
		for dir in [-1.0, 1.0]:
			var head: float = w.x + dir * run
			for edge in [[q[0], q[1]], [q[3], q[2]]]:
				var span: float = maxf(1.0, edge[1].x - edge[0].x)
				var u0: float = clampf((head - dir * 70.0 - edge[0].x) / span, 0.0, 1.0)
				var u1: float = clampf((head - edge[0].x) / span, 0.0, 1.0)
				if absf(u1 - u0) > .0005:
					ci.draw_line(edge[0].lerp(edge[1], u0), edge[0].lerp(edge[1], u1), Color(ACCENT.lerp(Color.WHITE, .4), .85 * fade), 2.0, true)
	# The cursor's trail.
	if trail.size() >= 2:
		var pts := PackedVector2Array()
		var cs := PackedColorArray()
		for t in trail:
			pts.append(Vector2(t.x, t.y))
			cs.append(Color(ACCENT, .45 * (1.0 - t.z / TRAIL_LIFE)))
		ci.draw_polyline_colors(pts, cs, 1.6, true)
