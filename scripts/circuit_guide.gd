extends Control
# The circuit guide (TODO 349): the first time the Defense Circuit opens, three steps. Everything
# but the step's subject steps back into the dark (no frame round it, a soft lift instead), one
# line says what it is, and a click goes on. Esc or right click leaves the guide. Copy is the user's.

const ACCENT := Color("ffc94d")
const INK := Color(.93, .93, .9)

var tree: Control
var game: Control
var step: int = 0
var clock: float = 0.0
var steps: Array = []

func setup(owner_tree: Control) -> void:
	tree = owner_tree
	game = tree.game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	steps = [
		game.words("这里是防线的电路，每个芯片都有不同的强化效果，接通以后就能生效。", "This is the defense circuit. Each chip has its own upgrade, and it takes effect once powered."),
		game.words("点击芯片可以查看具体效果。经费足够时点击「接通」就能完成升级，也可以使用 ×1、×10 或「最多」一次提升多个等级。", "Click a chip to see exactly what it does. When you have the funds, press Power Up to buy it; ×1, ×10 and MAX raise several levels at once."),
		game.words("进入电路界面后，战斗会自动暂停。按 U 可以随时返回战场。", "The battle pauses automatically while you are in the circuit. Press U at any time to return to the field."),
	]

func focus() -> Rect2:
	# The step's subject on screen, in this control's pixels.
	match step:
		0:
			var c: Vector2 = tree.project(tree.core_c)
			var r: float = 210.0 * tree.k()
			return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
		1:
			var top: Vector2 = tree.at(tree.PANEL.position)
			var low: Vector2 = tree.at(tree.PANEL.end)
			return Rect2(top, low - top)
		_:
			var back: Button = tree.buttons.back
			return back.get_global_rect().grow(10.0)

func next() -> void:
	if step + 1 >= steps.size():
		tree.end_guide()
		return
	step += 1
	clock = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			tree.end_guide()
		else:
			next()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if event.keycode == KEY_ESCAPE:
		tree.end_guide()
	else:
		next()

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	var a: float = clampf(clock / .25, 0.0, 1.0)
	var f: Rect2 = focus()
	var dark := Color(0, 0, 0, .66 * a)
	# The dark everywhere but the subject.
	draw_rect(Rect2(0, 0, size.x, f.position.y), dark)
	draw_rect(Rect2(0, f.end.y, size.x, size.y - f.end.y), dark)
	draw_rect(Rect2(0, f.position.y, f.position.x, f.size.y), dark)
	draw_rect(Rect2(f.end.x, f.position.y, size.x - f.end.x, f.size.y), dark)
	# A soft amber lift at the subject's edge, breathing; no hard frame.
	var breath: float = .5 + .5 * sin(clock * 3.0)
	for i in range(6):
		draw_rect(f.grow(2.0 + i * 3.0), Color(ACCENT, (.05 + .04 * breath) * (1.0 - i / 6.0) * a), false, 3.0)
	# The words in a dark band beside the subject.
	var font: Font = game.font
	var text: String = steps[step]
	var width: float = minf(560.0, size.x - 80.0)
	var band := Rect2(Vector2(0, 0), Vector2(width + 48.0, 104.0))
	band.position.x = clampf(f.get_center().x - band.size.x * .5, 24.0, size.x - band.size.x - 24.0)
	band.position.y = f.end.y + 18.0 if f.end.y + 18.0 + band.size.y < size.y - 20.0 else f.position.y - band.size.y - 18.0
	if step == 1:
		# The panel fills the right: its words go to its left.
		band.position = Vector2(f.position.x - band.size.x - 24.0, f.get_center().y - band.size.y * .5)
	draw_rect(band, Color(.02, .02, .02, .9 * a))
	draw_string(font, band.position + Vector2(24, 30), "%d / %d" % [step + 1, steps.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ACCENT, .8 * a))
	draw_multiline_string(font, band.position + Vector2(24, 56), text, HORIZONTAL_ALIGNMENT_LEFT, width, 15, -1, Color(INK, a))
	draw_string(font, band.position + Vector2(24, band.size.y - 10), game.words("点击继续 · Esc 跳过", "Click to go on · Esc skips"), HORIZONTAL_ALIGNMENT_RIGHT, width, 11, Color(INK, .45 * a))
