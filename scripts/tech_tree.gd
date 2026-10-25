extends Control
# The Defense Circuit (tech tree) - replaces the upgrade shop. A circuit board: the command
# core on the left drives a bus; eight trunk chips (the numeric upgrades, bought ×1/×10/max)
# each power a row of mechanic chips (protocol cards); reaction chips on the right take power
# from two or three rows. Current visibly flows from the core into every lit chip; buying
# sends a surge down the traces that lights the chip's die. Data: tech_tree_data.gd.

const Data = preload("res://scripts/tech_tree_data.gd")
const Protocol = preload("res://scripts/protocol.gd")
const Catalog = preload("res://scripts/catalog.gd")
const BASE := Vector2(1600, 900)
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const COPPER := Color(0.32, 0.28, 0.22)
const BOARD := Rect2(36, 96, 1072, 772)
const PANEL := Rect2(1132, 96, 432, 772)
const CORE := Rect2(52, 398, 104, 164)
const BUS_X := 182.0
const TRUNK_X := 262.0
const CHIP_X0 := 392.0
const CHIP_DX := 118.0
const ROW_Y0 := 150.0
const ROW_DY := 104.0
const BRIDGE_X := 1062.0
const BRIDGE_Y := {"overload_core": 410.0, "magma_core": 514.0, "thermal_shock": 618.0, "superconductor": 722.0, "catalyst": 806.0}
const PERIPHERALS: Array[String] = ["deploy", "auto", "war_bonds", "bulk_order"]
const PERIPHERAL_Y := {"deploy": 172.0, "auto": 262.0, "war_bonds": 698.0, "bulk_order": 790.0}

var game: Control
var sim: RefCounted
var fx: Control
var buttons: Dictionary = {}
var rects: Dictionary = {}     # id -> Rect2 (base coords)
var paths: Dictionary = {}     # id -> PackedVector2Array from the core to the chip
var segs: Dictionary = {}      # id -> PackedVector2Array of the trace that feeds this chip
var order: Array[String] = []  # draw / boot order
var deco_lines := PackedVector2Array()
var deco_vias := PackedVector2Array()
var deco_marks: Array = []
var glow_tex: GradientTexture2D
var clock: float = 0.0
var intro: float = 0.0
var closing: float = -1.0
var hover: String = ""
var selected: String = "T:damage"
var count: int = 1
var pulses: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var flash: Dictionary = {}     # id -> 1..0 after it powers up
var deny: Dictionary = {}      # id -> seconds of shake
var pending: Dictionary = {}   # id -> surge still on its way
var spawn_clock: float = 0.0
var kick: float = 0.0
var rng := RandomNumberGenerator.new()

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	rng.seed = 5427620
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, .5), Color(1, 1, 1, .12), Color(1, 1, 1, 0)])
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = g
	glow_tex.width = 128
	glow_tex.height = 128
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(.5, .5)
	glow_tex.fill_to = Vector2(1.0, .5)
	layout()
	decorate()
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = add
	add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.draw.connect(draw_fx)
	for pair in [[1, "×1"], [10, "×10"], [1000, game.words("最多", "MAX")]]:
		var n: int = pair[0]
		var b: Button = game.button(str(pair[1]), func(): count = n; game.audio.ui("ui_click"))
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		buttons["count%d" % n] = b
	var buy: Button = game.button(game.words("接通", "POWER UP"), func(): try_buy(selected), true)
	buy.focus_mode = Control.FOCUS_NONE
	add_child(buy)
	buttons.buy = buy
	var back: Button = game.button(game.words("返回战斗  [U]", "Back  [U]"), func(): game.close_modal())
	back.focus_mode = Control.FOCUS_NONE
	add_child(back)
	buttons.back = back
	resized.connect(arrange)
	arrange()
	if not motion():
		intro = 3.0

func motion() -> bool:
	return game.get("ui_motion") != false

# --- geometry ---

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func row_y(r: int) -> float:
	return ROW_Y0 + r * ROW_DY

func layout() -> void:
	rects["core"] = CORE
	for id in PERIPHERALS:
		rects[id] = Rect2(Vector2(104, PERIPHERAL_Y[id]) - Vector2(48, 20), Vector2(96, 40))
		var top: bool = PERIPHERAL_Y[id] < CORE.position.y
		var from := Vector2(104, CORE.position.y if top else CORE.end.y)
		var to := Vector2(104, PERIPHERAL_Y[id] + (20.0 if top else -20.0))
		segs[id] = PackedVector2Array([from, to])
		paths[id] = segs[id]
		order.append(id)
	var core_out := Vector2(CORE.end.x, CORE.get_center().y)
	for r in range(Data.ROWS.size()):
		var row: Dictionary = Data.ROWS[r]
		var y: float = row_y(r)
		var tid: String = "T:" + str(row.trunk)
		rects[tid] = Rect2(Vector2(TRUNK_X, y) - Vector2(62, 27), Vector2(124, 54))
		segs[tid] = PackedVector2Array([core_out, Vector2(BUS_X, core_out.y), Vector2(BUS_X, y), Vector2(TRUNK_X - 62, y)])
		paths[tid] = segs[tid]
		order.append(tid)
		var prev: String = tid
		for s in range(row.chips.size()):
			var id: String = str(row.chips[s][0])
			var x: float = CHIP_X0 + s * CHIP_DX
			rects[id] = Rect2(Vector2(x, y) - Vector2(48, 22), Vector2(96, 44))
			segs[id] = PackedVector2Array([Vector2(rects[prev].end.x, y), Vector2(x - 48, y)])
			var p := PackedVector2Array(paths[prev])
			p.append_array(segs[id])
			paths[id] = p
			order.append(id)
			prev = id
	var lane: float = 1018.0
	for b in Data.BRIDGES:
		var id: String = str(b.id)
		var y2: float = BRIDGE_Y[id]
		rects[id] = Rect2(Vector2(BRIDGE_X, y2) - Vector2(40, 20), Vector2(80, 40))
		# Every parent sends its own trace: down into the channel under its row, along to
		# this bridge's lane, then up or down and in.
		var feed := PackedVector2Array()
		for parent in b.from:
			var pr: Rect2 = rects[str(parent)]
			var channel: float = pr.get_center().y + 38.0
			var tr := PackedVector2Array([Vector2(pr.get_center().x, pr.end.y), Vector2(pr.get_center().x, channel), Vector2(lane, channel), Vector2(lane, y2), Vector2(BRIDGE_X - 40, y2)])
			feed.append_array(tr)
			if not paths.has(id):
				var p2 := PackedVector2Array(paths[str(parent)])
				p2.append_array(tr)
				paths[id] = p2
		segs[id] = feed
		order.append(id)
		lane += 7.0

func decorate() -> void:
	# Dim copper traces, vias and silkscreen marks fill the board so it reads as hardware.
	var cells: Array[Rect2] = []
	for id in rects:
		cells.append(Rect2(rects[id]).grow(14))
	for i in range(70):
		var p := Vector2(rng.randf_range(BOARD.position.x + 20, BOARD.end.x - 20), rng.randf_range(BOARD.position.y + 20, BOARD.end.y - 20))
		var dir: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][rng.randi() % 4]
		var ok: bool = true
		for c in cells:
			if c.has_point(p):
				ok = false
				break
		if not ok:
			continue
		for step in range(rng.randi_range(2, 4)):
			var q: Vector2 = p + dir * rng.randf_range(20, 70)
			q = q.clamp(BOARD.position + Vector2(10, 10), BOARD.end - Vector2(10, 10))
			deco_lines.append(p)
			deco_lines.append(q)
			p = q
			dir = dir.rotated(PI * .5 * (1 if rng.randf() < .5 else -1))
			if rng.randf() < .3:
				dir = (dir + dir.orthogonal()).normalized()
		deco_vias.append(p)
	for i in range(18):
		deco_marks.append([Vector2(rng.randf_range(BOARD.position.x + 30, BOARD.end.x - 60), rng.randf_range(BOARD.position.y + 30, BOARD.end.y - 20)), ["U", "R", "C", "Q", "L"][rng.randi() % 5] + str(rng.randi_range(1, 64))])

func arrange() -> void:
	var s: float = k()
	var x0: float = PANEL.position.x + 24
	for n in [1, 10, 1000]:
		var b: Button = buttons["count%d" % n]
		var i: int = [1, 10, 1000].find(n)
		b.position = at(Vector2(x0 + i * 128, 168))
		b.size = Vector2(116, 34) * s
	buttons.buy.position = at(Vector2(x0, 720))
	buttons.buy.size = Vector2(384, 50) * s
	buttons.back.position = at(Vector2(x0, 786))
	buttons.back.size = Vector2(384, 40) * s

# --- state ---

func trunk_key(id: String) -> String:
	return id.substr(2) if id.begins_with("T:") else ""

func trunk_index(id: String) -> int:
	return Data.upgrade_index(sim, trunk_key(id))

func state(id: String) -> int:
	# 3 lit/owned, 2 can be bought now, 1 visible but blocked, 0 not yet on the board.
	if id == "core":
		return 3
	if id.begins_with("T:"):
		if not Data.trunk_open(sim, trunk_key(id)):
			return 0
		return 3 if int(sim.levels.get(trunk_key(id), 0)) > 0 else 2
	if id == "deploy":
		return 3 if sim.owned[sim.stage] else 2
	if id == "auto":
		return 3 if sim.automation else (2 if sim.automation_available() else 1)
	if Data.owned(sim, id):
		return 3
	var row: int = Data.row_of(id)
	if row >= 0 and not Data.trunk_open(sim, str(Data.ROWS[row].trunk)):
		return 0
	return 2 if Data.blockers(sim, id).is_empty() else 1

func price(id: String) -> float:
	if id.begins_with("T:"):
		return sim.upgrade_cost(trunk_index(id), count_for(id))
	if id == "deploy":
		return float(sim.stage_data().weapon_price)
	if id == "auto":
		return 200.0
	return Data.price(sim, id)

func count_for(id: String) -> int:
	if count < 1000:
		return count
	# "Max": as many levels as the wallet covers right now.
	var n: int = 0
	var i: int = trunk_index(id)
	while n < 1000 and sim.upgrade_cost(i, n + 1) <= sim.money + 0.00001:
		n += 1
	return maxi(1, n)

func title_of(id: String) -> String:
	if id == "core":
		return game.words("指挥核心", "Command Core")
	if id.begins_with("T:"):
		return TranslationServer.translate(sim.catalog.upgrades[trunk_index(id)].title)
	if id == "deploy":
		return TranslationServer.translate("部署") + TranslationServer.translate(sim.catalog.weapons[sim.stage].title)
	if id == "auto":
		return game.words("自动防御", "Automation")
	var card: Dictionary = Protocol.CARDS.get(id, {})
	return game.words(str(card.n[0]), str(card.n[1])) if not card.is_empty() else id

func detail_of(id: String) -> String:
	if id == "core":
		return game.words("所有电路的电源。每条主干是一项可以反复升级的数值；主干升到要求等级后，就能接通它后面的机制芯片。右侧的反应芯片要两条或三条线路同时通电。", "Powers every circuit. Each trunk is a stat you can raise again and again; once a trunk reaches a chip's level, that mechanic chip can be powered. Reaction chips on the right need two or three lines live at once.")
	if id.begins_with("T:"):
		return TranslationServer.translate(sim.catalog.upgrades[trunk_index(id)].description)
	if id == "deploy":
		return TranslationServer.translate(sim.catalog.weapons[sim.stage].role)
	if id == "auto":
		return game.words("导弹自主索敌，不用再点击开火。", "Missiles pick their own targets; no more clicking to fire.")
	var card: Dictionary = Protocol.CARDS.get(id, {})
	return game.words(str(card.d[0]), str(card.d[1])) if not card.is_empty() else ""

# --- input ---

func chip_at(p: Vector2) -> String:
	for id in rects:
		if state(id) > 0 and Rect2(rects[id]).grow(4).has_point(p):
			return id
	return ""

func _gui_input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	if event is InputEventMouseMotion:
		var base: Vector2 = (event.position - (size - BASE * k()) * 0.5) / k()
		hover = chip_at(base)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "":
		if hover == selected and state(hover) >= 2:
			try_buy(hover)
		else:
			selected = hover
			game.audio.ui("ui_click")
		accept_event()

func _input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	for pair in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(pair[0], true):
			step(pair[1])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_accept"):
		try_buy(selected)
		get_viewport().set_input_as_handled()

func step(direction: Vector2) -> void:
	var from: Vector2 = Rect2(rects[selected]).get_center()
	var best: String = ""
	var score: float = INF
	for id in rects:
		if id == selected or state(id) == 0:
			continue
		var d: Vector2 = Rect2(rects[id]).get_center() - from
		var along: float = d.normalized().dot(direction)
		if along < .4:
			continue
		var value: float = d.length() * (1.0 + 2.5 * (1.0 - along))
		if value < score:
			score = value
			best = id
	if best != "":
		selected = best
		game.audio.ui("ui_click")

func try_buy(id: String) -> void:
	if id == "core" or pending.has(id):
		return
	var ok: bool = false
	var surge: float = 1.0
	if id.begins_with("T:"):
		ok = state(id) >= 2 and sim.buy_upgrade(trunk_index(id), count_for(id)) > 0
		surge = .6
	elif id == "deploy":
		ok = state(id) == 2 and sim.buy_weapon()
	elif id == "auto":
		ok = state(id) == 2 and sim.buy_automation()
	else:
		ok = state(id) == 2 and Data.buy(sim, id)
	if not ok:
		deny[id] = .35
		game.play_tone("deny")
		return
	game.play_tone("upgrade")
	launch(id, surge)
	game.update_hud()

func launch(id: String, strength: float) -> void:
	# The surge races from the core along the chip's trace; the chip lights when it lands.
	var path: PackedVector2Array = paths.get(id, PackedVector2Array())
	if path.size() < 2 or not motion():
		ignite(id, strength)
		return
	pending[id] = true
	pulses.append({"path": path, "len": length_of(path), "d": 0.0, "speed": 1500.0, "big": strength, "to": id})

func ignite(id: String, strength: float) -> void:
	pending.erase(id)
	flash[id] = 1.0
	kick = maxf(kick, .5 * strength)
	var c: Vector2 = Rect2(rects[id]).get_center()
	for i in range(int(18 * strength) + 6):
		var a: float = rng.randf() * TAU
		sparks.append({"p": c + Vector2.from_angle(a) * 10.0, "v": Vector2.from_angle(a) * rng.randf_range(80, 320), "life": rng.randf_range(.25, .6), "age": 0.0})

func close() -> void:
	if closing < 0.0:
		closing = 0.0

# --- motion ---

func length_of(path: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	return total

func point_on(path: PackedVector2Array, d: float) -> Vector2:
	var left: float = d
	for i in range(path.size() - 1):
		var l: float = path[i].distance_to(path[i + 1])
		if left <= l:
			return path[i].lerp(path[i + 1], left / maxf(l, .001))
		left -= l
	return path[path.size() - 1]

func _process(delta: float) -> void:
	clock += delta
	intro += delta
	kick = maxf(0.0, kick - delta * 3.0)
	if closing >= 0.0:
		closing += delta
		modulate.a = clampf(1.0 - closing / .25, 0.0, 1.0)
		if closing > .25:
			queue_free()
	for id in flash.keys():
		flash[id] = float(flash[id]) - delta * 1.4
		if float(flash[id]) <= 0.0:
			flash.erase(id)
	for id in deny.keys():
		deny[id] = float(deny[id]) - delta
		if float(deny[id]) <= 0.0:
			deny.erase(id)
	# Idle current: small packets keep flowing from the core into every lit chip.
	spawn_clock -= delta
	if spawn_clock <= 0.0 and intro > 1.4 and motion():
		spawn_clock = .09
		var lit: Array[String] = []
		for id in order:
			if state(id) == 3:
				lit.append(id)
		if not lit.is_empty() and pulses.size() < 40:
			var id2: String = lit[rng.randi() % lit.size()]
			var path: PackedVector2Array = paths[id2]
			pulses.append({"path": path, "len": length_of(path), "d": 0.0, "speed": rng.randf_range(320, 520), "big": 0.0, "to": ""})
	for i in range(pulses.size() - 1, -1, -1):
		var p: Dictionary = pulses[i]
		p.d = float(p.d) + float(p.speed) * delta
		if float(p.d) >= float(p.len):
			if str(p.to) != "":
				ignite(str(p.to), float(p.big))
			pulses.remove_at(i)
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.age = float(s.age) + delta
		s.p = Vector2(s.p) + Vector2(s.v) * delta
		s.v = Vector2(s.v) * (1.0 - delta * 3.0)
		if float(s.age) >= float(s.life):
			sparks.remove_at(i)
	queue_redraw()
	fx.queue_redraw()

# --- drawing ---

func boot(id: String) -> float:
	# 0..1 power-on of a chip during the opening boot sweep, row by row from the core.
	if intro > 3.0:
		return 1.0
	var i: int = order.find(id)
	var delay: float = .15 + (Rect2(rects[id]).get_center().x - 60.0) / 1100.0 * .9 + (Rect2(rects[id]).get_center().y - 100.0) / 800.0 * .25
	return clampf((intro - delay) / .35, 0.0, 1.0) if i >= 0 else 1.0

func _draw() -> void:
	var s: float = k()
	var shake := Vector2(sin(clock * 70.0), cos(clock * 53.0)) * kick * 3.0 * s
	draw_rect(Rect2(Vector2.ZERO, size), Color(.028, .028, .027, clampf(intro / .2, 0.0, 1.0)))
	draw_set_transform(at(Vector2.ZERO) + shake, 0.0, Vector2.ONE * s)
	draw_board()
	draw_traces()
	for id in order:
		draw_chip(id)
	draw_core()
	draw_set_transform(at(Vector2.ZERO), 0.0, Vector2.ONE * s)
	draw_header()
	draw_panel()
	draw_set_transform(Vector2.ZERO)

func draw_board() -> void:
	var a: float = clampf(intro / .4, 0.0, 1.0)
	draw_rect(BOARD, Color(.045, .047, .045, .96 * a))
	draw_rect(BOARD, Color(1, 1, 1, .08 * a), false, 1.0)
	if deco_lines.size() > 1:
		draw_multiline(deco_lines, Color(COPPER, .35 * a), 1.0)
	for v in deco_vias:
		draw_arc(v, 2.6, 0, TAU, 10, Color(COPPER, .6 * a), 1.0)
	for m in deco_marks:
		draw_string(game.font, m[0], str(m[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, .12 * a))
	# Mounting holes in the corners.
	for c in [BOARD.position + Vector2(14, 14), Vector2(BOARD.end.x - 14, BOARD.position.y + 14), Vector2(BOARD.position.x + 14, BOARD.end.y - 14), BOARD.end - Vector2(14, 14)]:
		draw_arc(c, 6.0, 0, TAU, 20, Color(COPPER, .8 * a), 1.4)

func trace_color(id: String) -> Color:
	var st: int = state(id)
	if st == 3:
		return Color(AMBER, .85)
	if st == 2:
		return Color(INK, .35 + .15 * sin(clock * 4.0 + order.find(id)))
	return Color(COPPER, .7)

func draw_traces() -> void:
	for id in order:
		var st: int = state(id)
		if st == 0:
			continue
		var seg: PackedVector2Array = segs[id]
		var b: float = boot(id)
		var col: Color = trace_color(id)
		col.a *= b
		if Data.bridge(id).is_empty():
			draw_polyline(seg, col, 2.0 if st == 3 else 1.4, true)
		else:
			for j in range(0, seg.size(), 5):
				draw_polyline(seg.slice(j, j + 5), col, 1.6 if st == 3 else 1.2, true)
		# Solder pads where the trace meets the chip.
		draw_circle(seg[seg.size() - 1], 3.0, col)

func draw_chip(id: String) -> void:
	var st: int = state(id)
	if st == 0:
		return
	var b: float = boot(id)
	if b <= 0.0:
		return
	var r: Rect2 = rects[id]
	var shake: float = sin(float(deny.get(id, 0.0)) * 60.0) * 4.0 * float(deny.get(id, 0.0)) / .35
	var lift: float = 2.0 if id == hover else 0.0
	r = Rect2(r.position + Vector2(shake, -lift), r.size)
	var fl: float = float(flash.get(id, 0.0))
	var trunk: bool = id.begins_with("T:")
	var body := Color(.075, .075, .072, b)
	var edge: Color = Color(AMBER, .9 * b) if st == 3 else (Color(INK, .7 * b) if st == 2 else Color(1, 1, 1, .18 * b))
	if id == hover:
		edge = edge.lerp(Color.WHITE, .4)
	# Pins along the long edges.
	var pins: int = int(r.size.x / 12.0)
	for j in range(pins):
		var x: float = r.position.x + 8.0 + j * (r.size.x - 16.0) / maxf(1.0, pins - 1)
		var pc: Color = Color(AMBER, .7 * b) if st == 3 else Color(.5, .5, .5, .5 * b)
		draw_line(Vector2(x, r.position.y - 4), Vector2(x, r.position.y), pc, 1.6)
		draw_line(Vector2(x, r.end.y), Vector2(x, r.end.y + 4), pc, 1.6)
	draw_rect(r, body)
	draw_rect(r, edge, false, 1.6 if st >= 2 else 1.0)
	# The die: dark until powered, then warm and alive.
	var die := Rect2(r.position + Vector2(6, 6), Vector2(16, r.size.y - 12))
	draw_rect(die, Color(AMBER, (.25 + .35 * (.5 + .5 * sin(clock * 3.0 + r.position.y))) * b) if st == 3 else Color(1, 1, 1, .06 * b))
	if fl > 0.0:
		draw_rect(r.grow(fl * 6.0), Color(1, .95, .8, fl * .8), false, 2.0)
	var font: Font = game.font
	var name: String = title_of(id)
	var ink: Color = Color(INK, (.95 if st >= 2 else .4) * b)
	var fs: int = 13 if trunk else 11
	var tx: float = die.end.x + 6
	var w: float = r.end.x - tx - 4
	draw_string(font, Vector2(tx, r.position.y + (21 if trunk else 18)), name, HORIZONTAL_ALIGNMENT_LEFT, w, fs, ink)
	if trunk:
		var lv: int = int(sim.levels.get(trunk_key(id), 0))
		draw_string(font, Vector2(tx, r.end.y - 8), "Lv.%d" % lv, HORIZONTAL_ALIGNMENT_LEFT, w, 15, Color(AMBER, .95 * b))
	elif st == 2:
		draw_string(font, Vector2(tx, r.end.y - 7), "$" + Catalog.number(price(id)), HORIZONTAL_ALIGNMENT_LEFT, w, 10, Color(AMBER if sim.money >= price(id) else INK, (.8 if sim.money >= price(id) else .35) * b))
	elif st == 1 and Data.row_of(id) >= 0:
		draw_string(font, Vector2(tx, r.end.y - 7), "Lv.%d" % Data.need_level(id), HORIZONTAL_ALIGNMENT_LEFT, w, 10, Color(1, 1, 1, .3 * b))
	if id == selected:
		var t: float = .5 + .5 * sin(clock * 5.0)
		for corner in range(4):
			var cx: float = r.position.x - 5 if corner % 2 == 0 else r.end.x + 5
			var cy: float = r.position.y - 7 if corner < 2 else r.end.y + 7
			var sx: float = 1.0 if corner % 2 == 0 else -1.0
			var sy: float = 1.0 if corner < 2 else -1.0
			draw_line(Vector2(cx, cy), Vector2(cx + sx * 9, cy), Color(AMBER, .6 + .4 * t), 1.6)
			draw_line(Vector2(cx, cy), Vector2(cx, cy + sy * 9), Color(AMBER, .6 + .4 * t), 1.6)

func draw_core() -> void:
	var r: Rect2 = CORE
	var a: float = clampf(intro / .3, 0.0, 1.0)
	for j in range(8):
		var y: float = r.position.y + 14 + j * (r.size.y - 28) / 7.0
		draw_line(Vector2(r.position.x - 5, y), Vector2(r.position.x, y), Color(AMBER, .7 * a), 1.6)
		draw_line(Vector2(r.end.x, y), Vector2(r.end.x + 5, y), Color(AMBER, .7 * a), 1.6)
	draw_rect(r, Color(.08, .075, .065, a))
	draw_rect(r, Color(AMBER, .9 * a), false, 2.0)
	var die := Rect2(r.get_center() - Vector2(30, 30), Vector2(60, 60))
	draw_rect(die, Color(AMBER, (.35 + .25 * sin(clock * 2.2)) * a))
	for j in range(5):
		var q: float = j / 4.0
		draw_line(die.position + Vector2(6 + q * 48, 6), die.position + Vector2(6 + q * 48, 54), Color(0, 0, 0, .25 * a), 1.0)
	draw_string(game.font, Vector2(r.position.x + 10, r.position.y + 20), game.words("核心", "CORE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, .9 * a))
	draw_string(game.font, Vector2(r.position.x + 10, r.end.y - 10), "SG-%02d" % (sim.stage + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(INK, .5 * a))

func draw_header() -> void:
	var a: float = clampf(intro / .5, 0.0, 1.0)
	draw_string(game.font, Vector2(40, 70), game.words("防线电路", "DEFENSE CIRCUIT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(INK, a))
	draw_string(game.font, Vector2(260, 68), game.words("战斗已暂停 · 主干升级 · 接通机制芯片 · 双线供电点亮反应芯片", "Battle paused · raise trunks · power mechanic chips · feed two lines to light a reaction"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, .45 * a))

func draw_panel() -> void:
	var a: float = clampf((intro - .2) / .4, 0.0, 1.0)
	var font: Font = game.font
	draw_rect(PANEL, Color(.04, .04, .04, .95 * a))
	draw_rect(PANEL, Color(1, 1, 1, .1 * a), false, 1.0)
	var x: float = PANEL.position.x + 24
	draw_string(font, Vector2(x, 140), "$ " + Catalog.number(sim.money), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(INK, a))
	for n in [1, 10, 1000]:
		var bt: Button = buttons["count%d" % n]
		bt.modulate = Color(1, 1, 1, 1) if count == n else Color(1, 1, 1, .55)
	var id: String = hover if hover != "" else selected
	var st: int = state(id)
	var y: float = 248
	var kind: String
	if id == "core":
		kind = game.words("主控芯片", "Command chip")
	elif id.begins_with("T:"):
		kind = game.words("主干芯片 · 可反复升级", "Trunk chip · repeatable")
	elif id in ["deploy", "auto"]:
		kind = game.words("外设", "Peripheral")
	elif not Data.bridge(id).is_empty():
		kind = game.words("反应芯片", "Reaction chip")
	else:
		kind = game.words("机制芯片", "Mechanic chip")
	draw_string(font, Vector2(x, y), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(AMBER, .85 * a))
	draw_string(font, Vector2(x, y + 34), title_of(id), HORIZONTAL_ALIGNMENT_LEFT, 384, 24, Color(INK, a))
	draw_multiline_string(font, Vector2(x, y + 66), detail_of(id), HORIZONTAL_ALIGNMENT_LEFT, 384, 14, 6, Color(1, 1, 1, .72 * a))
	var ly: float = y + 210
	if id.begins_with("T:"):
		var lv: int = int(sim.levels.get(trunk_key(id), 0))
		draw_string(font, Vector2(x, ly), game.words("当前等级 Lv.%d", "Level %d") % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .9 * a))
		ly += 26
		var next: String = ""
		var r: int = -1
		for i in range(Data.ROWS.size()):
			if "T:" + str(Data.ROWS[i].trunk) == id:
				r = i
		if r >= 0:
			for chip in Data.ROWS[r].chips:
				if lv < int(chip[1]):
					next = game.words("Lv.%d 可接通：%s", "Lv.%d powers: %s") % [int(chip[1]), title_of(str(chip[0]))]
					break
		if next != "":
			draw_string(font, Vector2(x, ly), next, HORIZONTAL_ALIGNMENT_LEFT, 384, 13, Color(1, 1, 1, .55 * a))
			ly += 24
		var note: String = game.upgrade_note(trunk_index(id))
		if note != "":
			draw_multiline_string(font, Vector2(x, ly), note, HORIZONTAL_ALIGNMENT_LEFT, 384, 12, 4, Color(AMBER, .7 * a))
	elif id != "core":
		for line in requirement_lines(id):
			draw_string(font, Vector2(x, ly), ("✓  " if line[1] else "✕  ") + str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, 384, 13, Color(AMBER, .85 * a) if line[1] else Color(1, 1, 1, .45 * a))
			ly += 22
	if id != "core" and st != 3 or id.begins_with("T:"):
		var cost: float = price(id)
		var can: bool = (st >= 2) and sim.money + 0.00001 >= cost
		var label: String = ("×%d  " % count_for(id) if id.begins_with("T:") else "") + "$" + Catalog.number(cost)
		draw_string(font, Vector2(x, 700), label, HORIZONTAL_ALIGNMENT_LEFT, 384, 18, Color(AMBER, a) if can else Color(1, 1, 1, .4 * a))
		buttons.buy.disabled = not can
		buttons.buy.visible = true
		buttons.buy.text = game.words("升级", "UPGRADE") if id.begins_with("T:") else game.words("接通", "POWER UP")
	else:
		buttons.buy.visible = false
		if st == 3 and id != "core":
			draw_string(font, Vector2(x, 700), game.words("已通电", "Powered"), HORIZONTAL_ALIGNMENT_LEFT, 384, 16, Color(AMBER, .9 * a))
	for n in [1, 10, 1000]:
		buttons["count%d" % n].visible = id.begins_with("T:")

func visible_texts() -> Array[String]:
	# Every string the board can show right now (tests scan these for untranslated text).
	var out: Array[String] = [game.words("防线电路", "DEFENSE CIRCUIT"), game.words("战斗已暂停 · 主干升级 · 接通机制芯片 · 双线供电点亮反应芯片", "Battle paused · raise trunks · power mechanic chips · feed two lines to light a reaction")]
	for id in rects:
		if state(id) > 0:
			out.append(title_of(id))
	# The panel shows the details of the chip in focus only.
	out.append(detail_of(selected))
	for line in requirement_lines(selected):
		out.append(str(line[0]))
	for b in buttons.values():
		out.append(str(b.text))
	return out

func requirement_lines(id: String) -> Array:
	var out: Array = []
	var r: int = Data.row_of(id)
	if r >= 0:
		var key: String = str(Data.ROWS[r].trunk)
		var tid: String = "T:" + key
		out.append([game.words("%s 达到 Lv.%d", "%s at Lv.%d") % [title_of(tid), Data.need_level(id)], int(sim.levels.get(key, 0)) >= Data.need_level(id)])
		var s2: int = Data.slot_of(id)
		if s2 > 0:
			var prev: String = str(Data.ROWS[r].chips[s2 - 1][0])
			out.append([game.words("接通 %s", "%s powered") % title_of(prev), Data.owned(sim, prev)])
	elif not Data.bridge(id).is_empty():
		for parent in Data.bridge(id).from:
			out.append([game.words("接通 %s", "%s powered") % title_of(str(parent)), Data.owned(sim, str(parent))])
	elif id == "auto" and not sim.automation and not sim.automation_available():
		out.append([game.words("战役推进后开放", "Opens later in the campaign"), false])
	return out

func draw_fx() -> void:
	var s: float = k()
	fx.draw_set_transform(at(Vector2.ZERO), 0.0, Vector2.ONE * s)
	# Lit traces hum; lit dies glow.
	for id in order:
		if state(id) != 3 or boot(id) < 1.0:
			continue
		var r: Rect2 = rects[id]
		var hum: float = .5 + .5 * sin(clock * 3.0 + r.position.y * .05)
		glow_at(Vector2(r.position.x + 14, r.get_center().y), 16.0, Color(AMBER, .25 + .15 * hum))
		var fl: float = float(flash.get(id, 0.0))
		if fl > 0.0:
			glow_at(r.get_center(), 40.0 + 50.0 * (1.0 - fl), Color(1, .9, .7, .9 * fl))
	glow_at(CORE.get_center(), 70.0, Color(AMBER, .3 + .1 * sin(clock * 2.2)))
	# Live traces carry a soft glow of their own.
	for id in order:
		if state(id) == 3 and boot(id) >= 1.0:
			var seg: PackedVector2Array = segs[id]
			if Data.bridge(id).is_empty():
				fx.draw_polyline(seg, Color(AMBER, .1), 7.0, true)
			else:
				for j in range(0, seg.size(), 5):
					fx.draw_polyline(seg.slice(j, j + 5), Color(AMBER, .08), 6.0, true)
	# The route from the core to the chip in focus lights up end to end.
	var focus: String = hover if hover != "" else selected
	if paths.has(focus):
		var route: PackedVector2Array = paths[focus]
		fx.draw_polyline(route, Color(1, .9, .7, .1 + .05 * sin(clock * 6.0)), 5.0, true)
		var run: float = fmod(clock * 700.0, length_of(route) + 200.0)
		for j in range(6):
			glow_at(point_on(route, maxf(0.0, run - j * 14.0)), 7.0 - j, Color(1, .92, .75, .7 - j * .1))
	# A clock edge sweeps the bus.
	var edge_y: float = fmod(clock * 380.0, ROW_DY * 7.0 + 120.0) + ROW_Y0 - 60.0
	glow_at(Vector2(BUS_X, edge_y), 14.0, Color(AMBER, .45))
	# Boot sweep: a front of light runs out along every trace as the board powers on.
	if intro < 2.2 and motion():
		for id in order:
			var b: float = boot(id)
			if b > 0.0 and b < 1.0:
				var path: PackedVector2Array = paths[id]
				glow_at(point_on(path, length_of(path) * b), 10.0, Color(AMBER, .8))
	# Current packets: a bright head with a short fading tail along the trace.
	for p in pulses:
		var path2: PackedVector2Array = p.path
		var big: float = float(p.big)
		var head: Vector2 = point_on(path2, float(p.d))
		for j in range(1, 5):
			var q: Vector2 = point_on(path2, maxf(0.0, float(p.d) - j * (6.0 + big * 10.0)))
			glow_at(q, (3.0 + big * 8.0) * (1.0 - j * .18), Color(AMBER, (.5 + big * .4) * (1.0 - j * .2)))
		glow_at(head, 5.0 + big * 16.0, Color(1, .95, .8, .9 if big > 0.0 else .6))
	for sp in sparks:
		var life: float = 1.0 - float(sp.age) / float(sp.life)
		glow_at(sp.p, 3.0 + 3.0 * life, Color(1, .85, .5, life))
	fx.draw_set_transform(Vector2.ZERO)

func glow_at(p: Vector2, r: float, color: Color) -> void:
	fx.draw_texture_rect(glow_tex, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, color)
