extends Control
# One step of the new-player guide (TODO 429), in the zone guide's look: no box — a breathing gold
# ring round the thing to touch (a button, or a point on the field), a bobbing arrow, two lines
# above it. It never pauses the fight. It goes when its step is done (done_fn), on a timeout, or
# when another screen takes over; the step is then marked seen.

const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)

var game: Control
var key: String = ""
var target: Control = null        # a button to ring
var point_fn: Callable            # or a screen point to ring (returns Vector2; INF when there is none)
var done_fn: Callable             # true once the player has done it
var timeout: float = 0.0          # seconds before it gives up (0 = never)
var lines: Array = ["", ""]
var t: float = 0.0
var leaving: float = -1.0

func setup(g: Control, step_key: String, l1: String, l2: String) -> void:
	game = g
	key = step_key
	lines = [l1, l2]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func finish() -> void:
	if leaving < 0.0:
		leaving = 0.0
		game.see_tutorial(key)

func anchor_rect() -> Rect2:
	if is_instance_valid(target):
		if not target.is_visible_in_tree():
			return Rect2(Vector2.INF, Vector2.ZERO)
		return Rect2(target.global_position - global_position, target.size)
	if point_fn.is_valid():
		var p: Vector2 = point_fn.call()
		if p.x == INF:
			return Rect2(Vector2.INF, Vector2.ZERO)
		return Rect2(p - Vector2(26, 26) - global_position, Vector2(52, 52))
	return Rect2(Vector2.INF, Vector2.ZERO)

func _process(delta: float) -> void:
	size = get_viewport_rect().size  # the parent may have no size of its own
	t += delta
	if leaving >= 0.0:
		leaving += delta
		if leaving > .3:
			queue_free()
	elif (done_fn.is_valid() and done_fn.call()) or (timeout > 0.0 and t > timeout):
		finish()
	visible = game.menu == "" and not is_instance_valid(game.zone_map)
	queue_redraw()

func _draw() -> void:
	var r: Rect2 = anchor_rect()
	if r.position.x == INF:
		return
	var c: Vector2 = r.get_center()
	var a: float = clampf(t / .4, 0.0, 1.0) * (1.0 - clampf(leaving / .3, 0.0, 1.0) if leaving >= 0.0 else 1.0)
	var br: float = .5 + .5 * sin(t * 3.4)
	var rad: float = maxf(r.size.x, r.size.y) * .62
	draw_texture_rect(game.field.GlowTexture, Rect2(c - Vector2(rad * 1.6, rad * 1.1), Vector2(rad * 3.2, rad * 2.2)), false, Color(1, .88, .55, (.16 + .12 * br) * a))
	var q: float = fmod(t * .9, 1.0)
	draw_arc(c, rad + 4.0 * br, 0, TAU, 64, Color(ACCENT, .85 * a), 2.0, true)
	draw_arc(c, rad * (1.0 + .6 * q), 0, TAU, 64, Color(ACCENT, .6 * (1.0 - q) * a), 1.5, true)
	# The arrow and the words sit above the ring, or below it when the ring is near the top.
	var up: bool = c.y > size.y * .35
	var sgn: float = -1.0 if up else 1.0
	var tip: Vector2 = c + Vector2(0, sgn * (rad + 14.0 + 8.0 * br))
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, sgn * 16), tip + Vector2(12, sgn * 16)]), Color(ACCENT, a))
	var font: Font = game.font
	var w1: float = font.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var w2: float = font.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var x1: float = clampf(c.x - w1 * .5, 20.0, size.x - w1 - 20.0)
	var x2: float = clampf(c.x - w2 * .5, 20.0, size.x - w2 - 20.0)
	var y: float = tip.y - 40.0 if up else tip.y + 66.0
	for pair in [[lines[0], x1, y - 24.0, 22, ACCENT], [lines[1], x2, y, 15, INK]]:
		if str(pair[0]) == "":
			continue
		draw_string_outline(font, Vector2(pair[1], pair[2]), pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, pair[3], 8, Color(0, 0, 0, .85 * a))
		draw_string(font, Vector2(pair[1], pair[2]), pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, pair[3], Color(pair[4], a))
