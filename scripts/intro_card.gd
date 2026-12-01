extends Control
# The world card (TODO 349): the first time a campaign begins, three lines on the dark before the
# first wave. Each line rises in turn; any key or click skips the whole card. Copy is the user's.

const ACCENT := Color("ffc94d")
const INK := Color(.93, .93, .9)
const LINE_TIME := 4.2   # seconds each line holds before the next comes up
const FADE := .7

var game: Control
var clock: float = 0.0
var leaving: float = -1.0
var lines: Array[String] = []

func setup(owner_game: Control) -> void:
	game = owner_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	lines = [
		game.words("宇宙正在逐渐走向热寂，所有恒星最终都会熄灭，现有的天体结构也会逐渐瓦解。", "The universe is slowly running down to heat death. Every star will go out in the end, and the structures of the sky will come apart."),
		game.words("天穹防线最初建立在一座城市的楼顶，后来随着防御范围不断扩大，一直延伸到了宇宙膜的边缘。", "Skyguard began on the roof of a single city. As its reach kept growing, it stretched all the way to the edge of the brane."),
		game.words("击落所有来袭的敌人，不断升级防御设施，成为宇宙热寂到来前的最后一道光。", "Shoot down everything that comes, keep upgrading your defenses, and be the last light before the heat death arrives."),
	]

func skip() -> void:
	if leaving < 0.0:
		leaving = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		skip()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		skip()

func _process(delta: float) -> void:
	clock += delta
	if leaving < 0.0 and clock >= LINE_TIME * lines.size() + .6:
		skip()
	if leaving >= 0.0:
		leaving += delta
		if leaving >= FADE:
			game.end_intro_card(self)
			return
	queue_redraw()

func _draw() -> void:
	var out: float = 1.0 - clampf(leaving / FADE, 0.0, 1.0) if leaving >= 0.0 else 1.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .93 * out))
	var font: Font = game.font
	var y: float = size.y * .5 - 70.0
	for i in range(lines.size()):
		var t: float = clampf((clock - i * LINE_TIME) / .9, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - t, 3.0)
		var col: Color = ACCENT if i == lines.size() - 1 else INK
		draw_string(font, Vector2(0, y + (1.0 - e) * 10.0), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Color(col, e * out))
		y += 64.0
	var hint_a: float = clampf((clock - 1.0) / .6, 0.0, 1.0) * out * .55
	draw_string(font, Vector2(0, size.y - 64.0), game.words("任意键跳过", "Any key to skip"), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 72.0, 13, Color(INK, hint_a))
