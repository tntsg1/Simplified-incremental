extends Control
# The zone map's first-time guide on the battlefield (TODO 420): when the first new zone opens, a
# breathing ring and an arrow on the "Zone map" button, and two lines above it. It goes when the map
# opens (the map carries the guide on: the next zone ringed) and for good after the first jump.

const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)

var game: Control
var t: float = 0.0

func setup(g: Control) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	t += delta
	visible = is_instance_valid(game.map_button) and game.map_button.visible and game.menu == "" and not is_instance_valid(game.zone_map)
	queue_redraw()

func _draw() -> void:
	var b: Control = game.map_button
	var r: Rect2 = Rect2(b.global_position - global_position, b.size)
	var c: Vector2 = r.get_center()
	var a: float = clampf(t / .4, 0.0, 1.0)
	var br: float = .5 + .5 * sin(t * 3.4)
	# The ring round the button, breathing, and a second ring running out.
	draw_texture_rect(game.field.GlowTexture, Rect2(c - Vector2(r.size.x, 60.0), Vector2(r.size.x * 2.0, 120.0)), false, Color(1, .88, .55, (.18 + .14 * br) * a))
	var q: float = fmod(t * .9, 1.0)
	draw_arc(c, r.size.x * .62 + 4.0 * br, 0, TAU, 64, Color(ACCENT, .85 * a), 2.0, true)
	draw_arc(c, r.size.x * (.62 + .5 * q), 0, TAU, 64, Color(ACCENT, .6 * (1.0 - q) * a), 1.5, true)
	# An arrow above, bobbing, and the words.
	var tip: Vector2 = c + Vector2(0, -r.size.y * .5 - 18.0 - 8.0 * br)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, -16), tip + Vector2(12, -16)]), Color(ACCENT, a))
	var font: Font = game.font
	var l1: String = game.words("新区域已开放", "A new zone is open")
	var l2: String = game.words("这一波会继续循环 · 打开区域地图选下一个区域 [M]", "This wave keeps running · open the zone map to pick the next [M]")
	var w1: float = font.get_string_size(l1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var w2: float = font.get_string_size(l2, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var x1: float = clampf(c.x - w1 * .5, 20.0, size.x - w1 - 20.0)
	var x2: float = clampf(c.x - w2 * .5, 20.0, size.x - w2 - 20.0)
	var y: float = tip.y - 78.0
	for pair in [[l1, x1, y - 24.0, 22, ACCENT], [l2, x2, y, 15, INK]]:
		draw_string_outline(font, Vector2(pair[1], pair[2]), pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, pair[3], 8, Color(0, 0, 0, .85 * a))
		draw_string(font, Vector2(pair[1], pair[2]), pair[0], HORIZONTAL_ALIGNMENT_LEFT, -1, pair[3], Color(pair[4], a))
