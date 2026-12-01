extends Control
# The look of a system button on the bottom bar (TODO 423): no box — the words, the key small and
# dim after them, a hairline between buttons, and on hover the words brighten, a gold line opens
# out from the middle beneath them and a soft light rises behind. The button's own boxes are empty.

const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)

var button: Button
var primary: bool = false
var first: bool = false        # the leftmost one draws no divider
var glow_tex: Texture2D
var hover_v: float = 0.0
var press_v: float = 0.0
var force: bool = false       # tests: show the hover look without touching the mouse

func setup(b: Button, is_primary: bool, glow: Texture2D) -> void:
	button = b
	primary = is_primary
	glow_tex = glow
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	b.button_down.connect(func(): press_v = 1.0)

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = button.size  # anchors do not size a child of a Button reliably: follow it
	var hot: bool = (force or button.is_hovered()) and not button.disabled
	hover_v = move_toward(hover_v, 1.0 if hot else 0.0, delta * 7.0)
	press_v = maxf(0.0, press_v - delta * 4.0)
	queue_redraw()

func _draw() -> void:
	var s: Vector2 = size
	var h: float = hover_v * hover_v * (3.0 - 2.0 * hover_v)
	var col: Color = ACCENT if primary else INK
	# A soft pool of light behind the words: always a little for the primary, more on hover.
	var pool: float = (.10 if primary else 0.0) + .22 * h + .3 * press_v
	if pool > 0.0 and glow_tex != null:
		draw_texture_rect(glow_tex, Rect2(Vector2(s.x * .5 - s.x * .7, s.y * .5 - 40.0), Vector2(s.x * 1.4, 80.0)), false, Color(1, .85, .55, pool))
	# The line beneath, opening from the middle.
	var half: float = s.x * .36 * h
	if half > .5:
		draw_line(Vector2(s.x * .5 - half, s.y - 7.0), Vector2(s.x * .5 + half, s.y - 7.0), Color(ACCENT, .9 * h), 1.6, true)
	elif primary:
		draw_line(Vector2(s.x * .5 - 14.0, s.y - 7.0), Vector2(s.x * .5 + 14.0, s.y - 7.0), Color(ACCENT, .45), 1.4, true)
	# The hairline divider on the left, fading at both ends.
	if not first:
		var x: float = -11.0
		for i in range(8):
			var y0: float = s.y * (.18 + i * .08)
			var y1: float = y0 + s.y * .08
			var a: float = .22 * sin(PI * (i + .5) / 8.0)
			draw_line(Vector2(x, y0), Vector2(x, y1), Color(1, 1, 1, a), 1.0)
