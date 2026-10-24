extends Control
# The star chart: permanent upgrades bought with afterglow, drawn as a constellation.
# Lit stars are owned, a pulsing amber ring marks what you can afford now.
const Protocol = preload("res://scripts/protocol.gd")
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const BASE := Vector2(1600, 900)

var game: Control
var ui  # protocol_ui.gd
var hover: String = ""
var clock: float = 0.0
var lit: Dictionary = {}  # node id -> seconds since it was bought (for the light-up burst)
var dust: Array[Vector3] = []
var close_button: Button

func setup(owner_game: Control, protocol_ui) -> void:
	game = owner_game
	ui = protocol_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = 5427620
	for i in range(160):
		dust.append(Vector3(rng.randf() * BASE.x, rng.randf() * BASE.y, rng.randf()))
	close_button = game.button(game.words("返回  [Esc]", "Back  [Esc]"), close)
	add_child(close_button)
	resized.connect(arrange)
	arrange()

func arrange() -> void:
	if is_instance_valid(close_button):
		close_button.size = Vector2(170, 40)
		close_button.position = Vector2(size.x - 200, size.y - 70)

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func offset() -> Vector2:
	return (size - BASE * k()) * 0.5

func at(p: Vector2) -> Vector2:
	return offset() + p * k()

func close() -> void:
	game.audio.ui("ui_close")
	queue_free()
	if is_instance_valid(game.title_screen):
		game.title_screen.refresh()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func _process(delta: float) -> void:
	clock += delta
	for id in lit.keys():
		lit[id] = float(lit[id]) + delta
		if float(lit[id]) > 2.0:
			lit.erase(id)
	var mouse: Vector2 = get_local_mouse_position()
	var found: String = ""
	for id in Protocol.NODES:
		if at(Protocol.NODES[id].p).distance_to(mouse) <= radius(id) + 10.0 * k():
			found = id
	hover = found
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "":
		if ui.meta.buy(hover):
			ui.persist()
			lit[hover] = 0.0
			game.play_tone("upgrade")
		elif not hover in ui.meta.nodes:
			game.play_tone("deny")
		accept_event()

func radius(id: String) -> float:
	return (26.0 if id == "core" else 17.0) * k()

func state(id: String) -> int:
	# 3 owned, 2 affordable now, 1 reachable but short of afterglow, 0 locked behind its path.
	if id in ui.meta.nodes:
		return 3
	if ui.meta.can_buy(id):
		return 2
	return 1 if ui.meta.reachable(id) else 0

func _draw() -> void:
	var s: float = k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.035, 0.04))
	for d in dust:
		var twinkle: float = 0.25 + 0.25 * sin(clock * (0.6 + d.z) + d.z * 20.0)
		draw_circle(at(Vector2(d.x, d.y)), (0.6 + d.z) * s, Color(1, 1, 1, twinkle * 0.5))
	var font: Font = game.font
	draw_string(font, at(Vector2(80, 92)), game.words("星图", "STAR CHART"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(44 * s), INK)
	draw_string(font, at(Vector2(82, 128)), game.words("用余晖点亮永久节点 · 击败巨型威胁获得余晖", "Light permanent stars with afterglow · colossal threats pay afterglow"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(1, 1, 1, 0.5))
	var balance: String = game.words("余晖  %d", "AFTERGLOW  %d") % ui.meta.afterglow
	var bw: float = font.get_string_size(balance, HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * s)).x
	draw_string(font, at(Vector2(1520, 92)) - Vector2(bw, 0), balance, HORIZONTAL_ALIGNMENT_LEFT, -1, int(30 * s), AMBER)
	var record: String = game.words("通关 %d 次 · 末日等级已解锁 %d", "%d victories · doom unlocked to %d") % [ui.meta.victories, ui.meta.doom_unlocked]
	var rw: float = font.get_string_size(record, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s)).x
	draw_string(font, at(Vector2(1520, 124)) - Vector2(rw, 0), record, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color(1, 1, 1, 0.5))
	# Branch labels.
	for entry in [[Vector2(470, 300), game.words("火力", "FIREPOWER")], [Vector2(1130, 300), game.words("经济", "ECONOMY")], [Vector2(470, 610), game.words("协议", "PROTOCOLS")], [Vector2(1130, 610), game.words("大招", "ULTIMATE")]]:
		var text: String = entry[1]
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x
		draw_string(font, at(entry[0]) - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s), Color(1, 1, 1, 0.22))
	# Edges first, under the stars.
	for id in Protocol.NODES:
		for need in Protocol.NODES[id].req:
			var a: Vector2 = at(Protocol.NODES[need].p)
			var b: Vector2 = at(Protocol.NODES[id].p)
			var st: int = state(id)
			var col: Color = Color(1, 1, 1, 0.75) if st == 3 else (Color(AMBER, 0.55) if st == 2 else Color(1, 1, 1, 0.16 if st == 1 else 0.06))
			draw_line(a, b, col, (2.2 if st == 3 else 1.2) * s, true)
			if st == 2:
				# A spark runs along the open path toward what you can buy.
				var f: float = fposmod(clock * 0.6 + float(id.hash() % 100) / 100.0, 1.0)
				draw_circle(a.lerp(b, f), 2.2 * s, Color(AMBER, 0.9))
	for id in Protocol.NODES:
		var p: Vector2 = at(Protocol.NODES[id].p)
		var r: float = radius(id)
		var st: int = state(id)
		if lit.has(id):
			var t: float = float(lit[id])
			draw_arc(p, r + t * 90.0 * s, 0, TAU, 48, Color(AMBER, maxf(0.0, 1.0 - t * 0.7)), 2.0 * s, true)
			draw_circle(p, r * (1.0 + maxf(0.0, 0.6 - t)), Color(1, 1, 1, maxf(0.0, 0.5 - t * 0.4)))
		match st:
			3:
				draw_circle(p, r * 1.9, Color(AMBER, 0.08 + 0.04 * sin(clock * 2.0 + p.x)))
				draw_circle(p, r, INK)
				draw_arc(p, r + 4.0 * s, 0, TAU, 40, Color(AMBER, 0.85), 1.6 * s, true)
			2:
				var pulse: float = 0.5 + 0.5 * sin(clock * 4.0)
				draw_circle(p, r, Color("1c1c1c"))
				draw_arc(p, r, 0, TAU, 40, AMBER, 2.2 * s, true)
				draw_arc(p, r + (4.0 + pulse * 6.0) * s, 0, TAU, 40, Color(AMBER, 0.6 - pulse * 0.45), 1.4 * s, true)
			1:
				draw_circle(p, r, Color("161616"))
				draw_arc(p, r, 0, TAU, 40, Color(1, 1, 1, 0.55), 1.4 * s, true)
			_:
				draw_circle(p, r * 0.7, Color("121212"))
				draw_arc(p, r * 0.7, 0, TAU, 32, Color(1, 1, 1, 0.18), 1.0 * s, true)
		if id == hover:
			draw_arc(p, r + 9.0 * s, 0, TAU, 48, Color(1, 1, 1, 0.8), 1.2 * s, true)
		var name: String = ui.t(Protocol.NODES[id].n)
		var nw: float = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x
		draw_string(font, p + Vector2(-nw * 0.5, r + 20.0 * s), name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.85 if st >= 1 else 0.3))
	if hover != "":
		draw_tooltip(hover)

func draw_tooltip(id: String) -> void:
	var s: float = k()
	var font: Font = game.font
	var spec: Dictionary = Protocol.NODES[id]
	var st: int = state(id)
	var lines: Array = [[ui.t(spec.n), 20, INK], [ui.t(spec.d), 15, Color(1, 1, 1, 0.75)]]
	var status: String
	match st:
		3: status = game.words("已点亮", "Lit")
		2: status = game.words("点击点亮 · %d 余晖", "Click to light · %d afterglow") % int(spec.c)
		1: status = game.words("需要 %d 余晖", "Needs %d afterglow") % int(spec.c)
		_: status = game.words("先点亮相连的星", "Light a connected star first")
	lines.append([status, 14, AMBER if st == 2 else Color(1, 1, 1, 0.5)])
	var width: float = 0.0
	for line in lines:
		width = maxf(width, font.get_string_size(str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(int(line[1]) * s)).x)
	var pad: float = 14.0 * s
	var height: float = pad * 2.0 + 30.0 * s * lines.size()
	var anchor: Vector2 = at(spec.p) + Vector2(30, -height * 0.5) * Vector2(s, 1)
	var box := Rect2(anchor, Vector2(width + pad * 2.0, height))
	if box.end.x > size.x - 10.0:
		box.position.x = at(spec.p).x - 30.0 * s - box.size.x
	box.position.y = clampf(box.position.y, 10.0, size.y - box.size.y - 10.0)
	draw_rect(box, Color(0.07, 0.07, 0.07, 0.96))
	draw_rect(box, Color(AMBER, 0.6) if st == 2 else Color(1, 1, 1, 0.25), false, 1.0)
	var y: float = box.position.y + pad + 20.0 * s
	for line in lines:
		draw_string(font, Vector2(box.position.x + pad, y), str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(int(line[1]) * s), line[2])
		y += 30.0 * s
