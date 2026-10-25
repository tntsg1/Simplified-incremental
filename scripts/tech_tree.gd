extends Control
# The Defense Circuit (tech tree) - replaces the upgrade shop. A circuit board: the command
# core on the left drives a bus; seven trunk chips (the numeric upgrades, bought ×1/×10/max)
# each power a row of mechanic chips (protocol cards); reaction chips on the right take power
# from two or three rows. Traces are chamfered like a real PCB; current flows along every
# live trace as moving light; chips are glass panels whose dies ripple when powered. Buying
# sends a surge down the trace that bursts into the chip, then charges the next trace.
# Everything eases: hover lift, panel cross-fade, counting wallet, staggered boot.
# Data: tech_tree_data.gd.

const Data = preload("res://scripts/tech_tree_data.gd")
const Protocol = preload("res://scripts/protocol.gd")
const Catalog = preload("res://scripts/catalog.gd")
const BASE := Vector2(1600, 900)
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const COPPER := Color(0.30, 0.27, 0.22)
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
const CHAMFER := 9.0       # 45-degree cut at every trace corner
const DASH_GAP := 24.0     # spacing of the light packets flowing along live traces
const SWEEP_EVERY := 5.5   # seconds between holographic sweeps across the board

var game: Control
var sim: RefCounted
var fx: Control
var buttons: Dictionary = {}
var rects: Dictionary = {}     # id -> Rect2 (base coords)
var paths: Dictionary = {}     # id -> PackedVector2Array from the core to the chip
var segs: Dictionary = {}      # id -> Array of PackedVector2Array: the traces that feed this chip
var seg_len: Dictionary = {}   # id -> Array of float (length of each feeding trace)
var order: Array[String] = []  # draw / boot order
var deco_lines := PackedVector2Array()
var deco_vias := PackedVector2Array()
var deco_marks: Array = []
var glow_tex: GradientTexture2D
var styles: Dictionary = {}
var clock: float = 0.0
var intro: float = 0.0
var closing: float = -1.0
var hover: String = ""
var selected: String = "T:damage"
var count: int = 1
var pulses: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var shocks: Array[Dictionary] = []
var flash: Dictionary = {}     # id -> 1..0 after it powers up
var deny: Dictionary = {}      # id -> seconds of shake
var pending: Dictionary = {}   # id -> surge still on its way
var lift: Dictionary = {}      # id -> eased hover 0..1
var charge: Dictionary = {}    # id -> 0..1 as a newly reachable trace fills with standby light
var bump: Dictionary = {}      # trunk id -> 1..0 level-number pop
var shown: String = "T:damage" # chip the panel describes (cross-fades to the focus)
var panel_t: float = 0.0
var wallet: float = -1.0       # displayed money, counts toward the real figure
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
	styles = {
		"dim": box(Color(.055, .055, .055, .9), Color(1, 1, 1, .1), 0, Color(0, 0, 0, 0), 6),
		"open": box(Color(.085, .085, .08, .94), Color(INK, .5), 6, Color(1, 1, 1, .05), 6),
		"lit": box(Color(.12, .1, .065, .96), Color(AMBER, .85), 12, Color(AMBER, .2), 6),
		"core": box(Color(.13, .11, .07, 1.0), Color(AMBER, .95), 22, Color(AMBER, .28), 12),
		"board": box(Color(.04, .043, .041, .97), Color(1, 1, 1, .07), 0, Color(0, 0, 0, 0), 14),
		"panel": box(Color(.035, .035, .035, .96), Color(1, 1, 1, .09), 0, Color(0, 0, 0, 0), 14),
	}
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
	var buy: Button = game.button(game.words("接通", "POWER UP"), func(): try_buy(shown), true)
	buy.focus_mode = Control.FOCUS_NONE
	add_child(buy)
	buttons.buy = buy
	var back: Button = game.button(game.words("返回战斗  [U]", "Back  [U]"), func(): game.close_modal())
	back.focus_mode = Control.FOCUS_NONE
	add_child(back)
	buttons.back = back
	resized.connect(arrange)
	arrange()
	wallet = sim.money
	if not motion():
		intro = 3.0
		panel_t = 1.0

static func box(bg: Color, border: Color, shadow: int, shadow_color: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_size = shadow
	s.shadow_color = shadow_color
	s.anti_aliasing = true
	return s

func motion() -> bool:
	return game.get("ui_motion") != false

# --- geometry ---

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func row_y(r: int) -> float:
	return ROW_Y0 + r * ROW_DY

static func chamfer(pts: PackedVector2Array) -> PackedVector2Array:
	# Cut every corner at 45 degrees, the way PCB traces are routed.
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i - 1]
		var p: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var c: float = minf(CHAMFER, minf(a.distance_to(p), p.distance_to(b)) * .45)
		if c < 1.0 or absf((p - a).normalized().cross((b - p).normalized())) < .01:
			out.append(p)
			continue
		out.append(p + (a - p).normalized() * c)
		out.append(p + (b - p).normalized() * c)
	out.append(pts[pts.size() - 1])
	return out

func feed(id: String, traces: Array) -> void:
	var cut: Array = []
	var lens: Array = []
	for t in traces:
		var c: PackedVector2Array = chamfer(t)
		cut.append(c)
		lens.append(length_of(c))
	segs[id] = cut
	seg_len[id] = lens

func layout() -> void:
	rects["core"] = CORE
	for id in PERIPHERALS:
		rects[id] = Rect2(Vector2(104, PERIPHERAL_Y[id]) - Vector2(48, 20), Vector2(96, 40))
		var top: bool = PERIPHERAL_Y[id] < CORE.position.y
		var from := Vector2(104, CORE.position.y if top else CORE.end.y)
		var to := Vector2(104, PERIPHERAL_Y[id] + (20.0 if top else -20.0))
		feed(id, [PackedVector2Array([from, to])])
		paths[id] = segs[id][0]
		order.append(id)
	var core_out := Vector2(CORE.end.x, CORE.get_center().y)
	for r in range(Data.ROWS.size()):
		var row: Dictionary = Data.ROWS[r]
		var y: float = row_y(r)
		var tid: String = "T:" + str(row.trunk)
		rects[tid] = Rect2(Vector2(TRUNK_X, y) - Vector2(62, 27), Vector2(124, 54))
		feed(tid, [PackedVector2Array([core_out, Vector2(BUS_X, core_out.y), Vector2(BUS_X, y), Vector2(TRUNK_X - 62, y)])])
		paths[tid] = segs[tid][0]
		order.append(tid)
		var prev: String = tid
		for s in range(row.chips.size()):
			var id: String = str(row.chips[s][0])
			var x: float = CHIP_X0 + s * CHIP_DX
			rects[id] = Rect2(Vector2(x, y) - Vector2(48, 22), Vector2(96, 44))
			feed(id, [PackedVector2Array([Vector2(rects[prev].end.x, y), Vector2(x - 48, y)])])
			var p := PackedVector2Array(paths[prev])
			p.append_array(segs[id][0])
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
		var traces: Array = []
		for parent in b.from:
			var pr: Rect2 = rects[str(parent)]
			var channel: float = pr.get_center().y + 38.0
			traces.append(PackedVector2Array([Vector2(pr.get_center().x, pr.end.y), Vector2(pr.get_center().x, channel), Vector2(lane, channel), Vector2(lane, y2), Vector2(BRIDGE_X - 40, y2)]))
		feed(id, traces)
		var p2 := PackedVector2Array(paths[str(b.from[0])])
		p2.append_array(segs[id][0])
		paths[id] = p2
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

func trunk_row(id: String) -> int:
	for i in range(Data.ROWS.size()):
		if "T:" + str(Data.ROWS[i].trunk) == id:
			return i
	return -1

func trunk_progress(id: String) -> Array:
	# [fraction toward the next chip's level, that level, chip id] for a trunk's panel bar.
	var r: int = trunk_row(id)
	var lv: int = int(sim.levels.get(trunk_key(id), 0))
	if r < 0:
		return [1.0, lv, ""]
	var prev: int = 0
	for chip in Data.ROWS[r].chips:
		var need: int = int(chip[1])
		if lv < need:
			return [clampf(float(lv - prev) / maxf(1.0, need - prev), 0.0, 1.0), need, str(chip[0])]
		prev = need
	return [1.0, lv, ""]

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
		hover = ""
		game.audio.ui("ui_click")

func try_buy(id: String) -> void:
	if id == "core" or pending.has(id):
		return
	var reachable: Dictionary = {}
	for other in order:
		reachable[other] = state(other) >= 2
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
	if id.begins_with("T:"):
		bump[id] = 1.0
	# Chips that just became reachable fill their traces with standby light.
	for other in order:
		if not bool(reachable[other]) and state(other) >= 2:
			charge[other] = 0.0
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
	shocks.append({"p": c, "age": 0.0, "big": strength})
	for i in range(int(18 * strength) + 6):
		var a: float = rng.randf() * TAU
		sparks.append({"p": c + Vector2.from_angle(a) * 10.0, "v": Vector2.from_angle(a) * rng.randf_range(80, 320), "life": rng.randf_range(.25, .6), "age": 0.0})

func close() -> void:
	if closing < 0.0:
		closing = 0.0

# --- motion ---

static func length_of(path: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(path.size() - 1):
		total += path[i].distance_to(path[i + 1])
	return total

static func point_on(path: PackedVector2Array, d: float) -> Vector2:
	var left: float = d
	for i in range(path.size() - 1):
		var l: float = path[i].distance_to(path[i + 1])
		if left <= l:
			return path[i].lerp(path[i + 1], left / maxf(l, .001))
		left -= l
	return path[path.size() - 1]

static func part_of(path: PackedVector2Array, from_d: float, to_d: float) -> PackedVector2Array:
	# The stretch of a polyline between two distances along it.
	var out := PackedVector2Array([point_on(path, from_d)])
	var walked: float = 0.0
	for i in range(path.size() - 1):
		var l: float = path[i].distance_to(path[i + 1])
		if walked + l > from_d and walked + l < to_d:
			out.append(path[i + 1])
		walked += l
	out.append(point_on(path, to_d))
	return out

func ease_to(value: float, goal: float, rate: float, delta: float) -> float:
	return lerpf(value, goal, 1.0 - exp(-rate * delta))

func _process(delta: float) -> void:
	clock += delta
	intro += delta
	kick = maxf(0.0, kick - delta * 3.0)
	if closing >= 0.0:
		closing += delta
		modulate.a = clampf(1.0 - closing / .25, 0.0, 1.0)
		if closing > .25:
			queue_free()
	for dict in [flash, bump]:
		for id in dict.keys():
			dict[id] = float(dict[id]) - delta * 1.4
			if float(dict[id]) <= 0.0:
				dict.erase(id)
	for id in deny.keys():
		deny[id] = float(deny[id]) - delta
		if float(deny[id]) <= 0.0:
			deny.erase(id)
	for id in charge.keys():
		charge[id] = float(charge[id]) + delta * 1.8
		if float(charge[id]) >= 1.0:
			charge.erase(id)
	for id in order:
		var goal: float = 1.0 if id == hover or id == selected else 0.0
		lift[id] = ease_to(float(lift.get(id, 0.0)), goal * (1.0 if id == hover else .55), 14.0, delta)
	lift["core"] = ease_to(float(lift.get("core", 0.0)), 1.0 if hover == "core" else 0.0, 14.0, delta)
	# The panel fades out, swaps to the chip in focus, then fades and slides back in.
	var focus: String = hover if hover != "" else selected
	if focus != shown:
		panel_t = maxf(0.0, panel_t - delta * 12.0)
		if panel_t <= 0.0:
			shown = focus
	else:
		panel_t = minf(1.0, panel_t + delta * (6.0 if intro > .4 else 0.0))
	# The wallet counts toward the real figure (in log space: it spans many orders).
	var real: float = maxf(0.0, sim.money)
	wallet = real if not motion() or wallet < 0.0 else exp(ease_to(log(wallet + 1.0), log(real + 1.0), 10.0, delta)) - 1.0
	# Idle current: small packets keep flowing from the core into every lit chip.
	spawn_clock -= delta
	if spawn_clock <= 0.0 and intro > 1.4 and motion():
		spawn_clock = .11
		var lit: Array[String] = []
		for id in order:
			if state(id) == 3:
				lit.append(id)
		if not lit.is_empty() and pulses.size() < 36:
			var id2: String = lit[rng.randi() % lit.size()]
			var path: PackedVector2Array = paths[id2]
			pulses.append({"path": path, "len": length_of(path), "d": 0.0, "speed": rng.randf_range(300, 480), "big": 0.0, "to": ""})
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
	for i in range(shocks.size() - 1, -1, -1):
		shocks[i].age = float(shocks[i].age) + delta
		if float(shocks[i].age) > .7:
			shocks.remove_at(i)
	queue_redraw()
	fx.queue_redraw()

# --- drawing ---

func boot(id: String) -> float:
	# 0..1 power-on of a chip during the opening sweep, spreading out from the core.
	if intro > 3.0:
		return 1.0
	var c: Vector2 = Rect2(rects[id]).get_center()
	var delay: float = .2 + (c.x - 60.0) / 1100.0 * .9 + (c.y - 100.0) / 800.0 * .2
	var t: float = clampf((intro - delay) / .45, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func chip_rect(id: String) -> Rect2:
	# The chip's rect with its hover lift, boot rise and deny shake applied.
	var r: Rect2 = rects[id]
	var l: float = float(lift.get(id, 0.0))
	var b: float = boot(id)
	var grow: Vector2 = r.size * (.06 * l - .08 * (1.0 - b))
	var shake: float = sin(float(deny.get(id, 0.0)) * 60.0) * 4.0 * float(deny.get(id, 0.0)) / .35
	return Rect2(r.position - grow * .5 + Vector2(shake, -3.0 * l + 6.0 * (1.0 - b)), r.size + grow)

func _draw() -> void:
	var s: float = k()
	var shake := Vector2(sin(clock * 70.0), cos(clock * 53.0)) * kick * 3.0 * s
	draw_rect(Rect2(Vector2.ZERO, size), Color(.026, .026, .025, clampf(intro / .2, 0.0, 1.0)))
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
	draw_style_box(styles.board, BOARD)
	if deco_lines.size() > 1:
		draw_multiline(deco_lines, Color(COPPER, .3 * a), 1.0)
	for v in deco_vias:
		draw_arc(v, 2.4, 0, TAU, 12, Color(COPPER, .55 * a), 1.0, true)
	for m in deco_marks:
		draw_string(game.font, m[0], str(m[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, .1 * a))
	for c in [BOARD.position + Vector2(16, 16), Vector2(BOARD.end.x - 16, BOARD.position.y + 16), Vector2(BOARD.position.x + 16, BOARD.end.y - 16), BOARD.end - Vector2(16, 16)]:
		draw_arc(c, 6.0, 0, TAU, 24, Color(COPPER, .8 * a), 1.2, true)

func draw_traces() -> void:
	for id in order:
		var st: int = state(id)
		if st == 0:
			continue
		var b: float = boot(id)
		if b <= 0.0:
			continue
		var fill: float = float(charge.get(id, 1.0))
		var lens: Array = seg_len[id]
		var i: int = 0
		for seg in segs[id]:
			var drawn: PackedVector2Array = seg if b >= 1.0 and fill >= 1.0 else part_of(seg, 0.0, float(lens[i]) * minf(b, fill))
			if st == 3:
				draw_polyline(drawn, Color(AMBER, .7 * b), 2.0, true)
			elif st == 2:
				draw_polyline(drawn, Color(INK, (.28 + .1 * sin(clock * 2.0 + i)) * b), 1.5, true)
			else:
				draw_polyline(drawn, Color(COPPER, .75 * b), 1.3, true)
			i += 1
		# A solder pad where the trace lands on the chip.
		var last: PackedVector2Array = segs[id][0]
		draw_circle(last[last.size() - 1], 2.6, Color(AMBER, .8 * b) if st == 3 else Color(COPPER, .9 * b))

func draw_chip(id: String) -> void:
	var st: int = state(id)
	if st == 0:
		return
	var b: float = boot(id)
	if b <= 0.0:
		return
	var r: Rect2 = chip_rect(id)
	var trunk: bool = id.begins_with("T:")
	var style: StyleBoxFlat = styles.lit if st == 3 else (styles.open if st == 2 else styles.dim)
	draw_style_box(style, r)
	if id == selected or float(lift.get(id, 0.0)) > .05:
		var l: float = float(lift.get(id, 0.0))
		rounded_outline(r.grow(3.0), 8.0, Color(AMBER if st == 3 else INK, .35 * l + (.25 if id == selected else 0.0)))
	# The die: a little grid of cells that ripple when powered.
	var die := Rect2(r.position + Vector2(7, 7), Vector2(16, r.size.y - 14))
	if st == 3:
		for cy in range(4 if trunk else 3):
			for cx in range(2):
				var wave: float = .5 + .5 * sin(clock * 4.0 - (cy + cx * 2) * .8 + r.position.y * .03)
				var cell := Rect2(die.position + Vector2(cx * 8.0, cy * (die.size.y / (4.0 if trunk else 3.0))), Vector2(6.0, die.size.y / (4.0 if trunk else 3.0) - 2.0))
				draw_rect(cell, Color(AMBER, (.25 + .6 * wave) * b))
	else:
		draw_rect(die, Color(1, 1, 1, (.07 if st == 2 else .035) * b))
	var font: Font = game.font
	var ink: Color = Color(INK, (.95 if st >= 2 else .38) * b)
	var tx: float = die.end.x + 7
	var w: float = r.end.x - tx - 5
	draw_string(font, Vector2(tx, r.position.y + (22 if trunk else 19)), title_of(id), HORIZONTAL_ALIGNMENT_LEFT, w, 13 if trunk else 11, ink)
	if trunk:
		var pop: float = float(bump.get(id, 0.0))
		var lv: int = int(sim.levels.get(trunk_key(id), 0))
		draw_string(font, Vector2(tx, r.end.y - 9), "Lv.%d" % lv, HORIZONTAL_ALIGNMENT_LEFT, w, int(15 + 5 * pop), Color(AMBER.lerp(Color.WHITE, pop * .6), .95 * b))
	elif st == 2:
		var can: bool = sim.money >= price(id)
		draw_string(font, Vector2(tx, r.end.y - 8), "$" + Catalog.number(price(id)), HORIZONTAL_ALIGNMENT_LEFT, w, 10, Color(AMBER if can else INK, (.85 if can else .35) * b))
	elif st == 1 and Data.row_of(id) >= 0:
		draw_string(font, Vector2(tx, r.end.y - 8), "Lv.%d" % Data.need_level(id), HORIZONTAL_ALIGNMENT_LEFT, w, 10, Color(1, 1, 1, .28 * b))
	if b < 1.0:
		draw_rect(r.grow(14.0), Color(.04, .043, .041, 1.0 - b))

func rounded_outline(r: Rect2, radius: float, color: Color) -> void:
	# A rounded-rectangle outline that matches the chips' glass corners.
	var pts := PackedVector2Array()
	var corners: Array = [[r.end - Vector2(radius, radius), 0.0], [Vector2(r.position.x + radius, r.end.y - radius), PI * .5], [r.position + Vector2(radius, radius), PI], [Vector2(r.end.x - radius, r.position.y + radius), PI * 1.5]]
	for c in corners:
		for j in range(5):
			pts.append(Vector2(c[0]) + Vector2.from_angle(float(c[1]) + PI * .5 * j / 4.0) * radius)
	pts.append(pts[0])
	draw_polyline(pts, color, 1.2, true)

func draw_core() -> void:
	var r: Rect2 = CORE
	var a: float = clampf(intro / .3, 0.0, 1.0)
	draw_style_box(styles.core, r)
	var die := Rect2(r.get_center() - Vector2(30, 30), Vector2(60, 60))
	for cy in range(5):
		for cx in range(5):
			var d: float = Vector2(cx - 2, cy - 2).length()
			var wave: float = .5 + .5 * sin(clock * 3.0 - d * 1.2)
			draw_rect(Rect2(die.position + Vector2(cx * 12.0 + 1, cy * 12.0 + 1), Vector2(10, 10)), Color(AMBER, (.18 + .55 * wave) * a))
	draw_string(game.font, Vector2(r.position.x + 12, r.position.y + 22), game.words("核心", "CORE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, .9 * a))
	draw_string(game.font, Vector2(r.position.x + 12, r.end.y - 12), "SG-%02d" % (sim.stage + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(INK, .5 * a))

func draw_header() -> void:
	var a: float = clampf(intro / .5, 0.0, 1.0)
	var title: String = game.words("防线电路", "DEFENSE CIRCUIT")
	var shown_chars: int = title.length() if intro > 1.0 or not motion() else int(title.length() * clampf(intro / .6, 0.0, 1.0)) + 1
	draw_string(game.font, Vector2(40, 72), title.left(shown_chars), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(INK, a))
	draw_string(game.font, Vector2(262, 70), game.words("战斗已暂停 · 主干升级 · 接通机制芯片 · 双线供电点亮反应芯片", "Battle paused · raise trunks · power mechanic chips · feed two lines to light a reaction"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, .42 * clampf((intro - .5) / .5, 0.0, 1.0)))

func draw_panel() -> void:
	var slide_in: float = 1.0 - clampf((intro - .15) / .5, 0.0, 1.0)
	slide_in = slide_in * slide_in
	var a: float = 1.0 - slide_in
	var font: Font = game.font
	var origin := Vector2(PANEL.position.x + slide_in * 60.0, PANEL.position.y)
	draw_style_box(styles.panel, Rect2(origin, PANEL.size))
	var x: float = origin.x + 24
	draw_string(font, Vector2(x, 140), "$ " + Catalog.number(wallet), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(INK, a))
	for n in [1, 10, 1000]:
		var bt: Button = buttons["count%d" % n]
		bt.modulate = Color(1, 1, 1, a if count == n else .5 * a)
	# Detail block: cross-fades and slides when the focus moves to another chip.
	var id: String = shown
	var st: int = state(id)
	var p: float = panel_t * panel_t * (3.0 - 2.0 * panel_t)
	var pa: float = a * p
	var dx: float = (1.0 - p) * 16.0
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
	draw_string(font, Vector2(x + dx, y), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(AMBER, .85 * pa))
	draw_string(font, Vector2(x + dx, y + 34), title_of(id), HORIZONTAL_ALIGNMENT_LEFT, 384, 24, Color(INK, pa))
	draw_line(Vector2(x + dx, y + 48), Vector2(x + dx + 384 * p, y + 48), Color(AMBER, .35 * pa), 1.0)
	draw_multiline_string(font, Vector2(x + dx, y + 74), detail_of(id), HORIZONTAL_ALIGNMENT_LEFT, 384, 14, 6, Color(1, 1, 1, .72 * pa))
	var ly: float = y + 214
	if id.begins_with("T:"):
		var lv: int = int(sim.levels.get(trunk_key(id), 0))
		draw_string(font, Vector2(x + dx, ly), game.words("当前等级 Lv.%d", "Level %d") % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .9 * pa))
		var prog: Array = trunk_progress(id)
		if str(prog[2]) != "":
			ly += 18
			var bar := Rect2(Vector2(x + dx, ly), Vector2(384, 4))
			draw_rect(bar, Color(1, 1, 1, .08 * pa))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(prog[0]) * p, bar.size.y)), Color(AMBER, .85 * pa))
			ly += 24
			draw_string(font, Vector2(x + dx, ly), game.words("Lv.%d 可接通：%s", "Lv.%d powers: %s") % [int(prog[1]), title_of(str(prog[2]))], HORIZONTAL_ALIGNMENT_LEFT, 384, 13, Color(1, 1, 1, .55 * pa))
		ly += 26
		var note: String = game.upgrade_note(trunk_index(id))
		if note != "":
			draw_multiline_string(font, Vector2(x + dx, ly), note, HORIZONTAL_ALIGNMENT_LEFT, 384, 12, 4, Color(AMBER, .7 * pa))
	elif id != "core":
		for line in requirement_lines(id):
			draw_string(font, Vector2(x + dx, ly), ("✓  " if line[1] else "✕  ") + str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, 384, 13, Color(AMBER, .85 * pa) if line[1] else Color(1, 1, 1, .45 * pa))
			ly += 22
	if id != "core" and st != 3 or id.begins_with("T:"):
		var cost: float = price(id)
		var can: bool = (st >= 2) and sim.money + 0.00001 >= cost
		var label: String = ("×%d  " % count_for(id) if id.begins_with("T:") else "") + "$" + Catalog.number(cost)
		draw_string(font, Vector2(x + dx, 700), label, HORIZONTAL_ALIGNMENT_LEFT, 384, 18, Color(AMBER, pa) if can else Color(1, 1, 1, .4 * pa))
		buttons.buy.disabled = not can
		buttons.buy.visible = true
		buttons.buy.modulate.a = a
		buttons.buy.text = game.words("升级", "UPGRADE") if id.begins_with("T:") else game.words("接通", "POWER UP")
	else:
		buttons.buy.visible = false
		if st == 3 and id != "core":
			draw_string(font, Vector2(x + dx, 700), game.words("已通电", "Powered"), HORIZONTAL_ALIGNMENT_LEFT, 384, 16, Color(AMBER, .9 * pa))
	for n in [1, 10, 1000]:
		buttons["count%d" % n].visible = id.begins_with("T:")
	buttons.back.modulate.a = a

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

# --- additive light ---

func draw_fx() -> void:
	var s: float = k()
	fx.draw_set_transform(at(Vector2.ZERO), 0.0, Vector2.ONE * s)
	var flow: float = fmod(clock * 70.0, DASH_GAP)
	var dashes := PackedVector2Array()  # every flowing packet, drawn in one call
	for id in order:
		var st: int = state(id)
		var b: float = boot(id)
		if st == 0 or b <= 0.0:
			continue
		var lens: Array = seg_len[id]
		var i: int = 0
		for seg in segs[id]:
			var total: float = float(lens[i]) * minf(b, float(charge.get(id, 1.0)))
			if st == 3:
				# A live trace: a soft sheath and packets of light flowing toward the chip.
				fx.draw_polyline(seg if total >= float(lens[i]) else part_of(seg, 0.0, total), Color(AMBER, .09), 7.0, true)
				var d: float = flow
				while d < total:
					dashes.append(point_on(seg, d))
					dashes.append(point_on(seg, minf(total, d + 9.0)))
					d += DASH_GAP
			elif charge.has(id):
				glow_at(point_on(seg, total), 9.0, Color(1, 1, 1, .7))
			i += 1
	if dashes.size() > 1:
		fx.draw_multiline(dashes, Color(1, .88, .6, .55), 2.4)
	# Lit dies glow; fresh ones bloom.
	for id in order:
		if state(id) != 3 or boot(id) < 1.0:
			continue
		var r: Rect2 = chip_rect(id)
		var hum: float = .5 + .5 * sin(clock * 3.0 + r.position.y * .05)
		glow_at(Vector2(r.position.x + 15, r.get_center().y), 18.0, Color(AMBER, .18 + .12 * hum))
		var fl: float = float(flash.get(id, 0.0))
		if fl > 0.0:
			glow_at(r.get_center(), 40.0 + 60.0 * (1.0 - fl), Color(1, .9, .7, .9 * fl))
	glow_at(CORE.get_center(), 80.0, Color(AMBER, .28 + .1 * sin(clock * 2.2)))
	# The route from the core to the chip in focus lights up end to end.
	var focus: String = hover if hover != "" else selected
	if paths.has(focus):
		var route: PackedVector2Array = paths[focus]
		var rl: float = length_of(route)
		fx.draw_polyline(route, Color(1, .9, .7, .07 + .04 * sin(clock * 5.0)), 5.0, true)
		var run: float = fmod(clock * 640.0, rl + 240.0)
		for j in range(8):
			glow_at(point_on(route, clampf(run - j * 12.0, 0.0, rl)), 8.0 - j * .8, Color(1, .92, .75, .7 - j * .08))
	# A holographic sweep: a slanted band of light crosses the board every few seconds.
	var sweep: float = fmod(clock, SWEEP_EVERY) / 1.4
	if sweep < 1.0 and intro > 1.2:
		var bx: float = lerpf(BOARD.position.x - 200.0, BOARD.end.x + 200.0, sweep)
		var slant: float = 160.0
		var band := PackedVector2Array([Vector2(bx - 70, BOARD.position.y), Vector2(bx + 20, BOARD.position.y), Vector2(bx + 20 - slant, BOARD.end.y), Vector2(bx - 70 - slant, BOARD.end.y)])
		var edge := Color(1, 1, 1, 0.0)
		var mid := Color(1, .95, .85, .05 * sin(sweep * PI))
		fx.draw_polygon(band, PackedColorArray([edge, mid, mid, edge]))
	# Boot sweep: a front of light runs out along every trace as the board powers on.
	if intro < 2.4 and motion():
		for id in order:
			var b2: float = boot(id)
			if b2 > 0.0 and b2 < 1.0:
				var seg2: PackedVector2Array = segs[id][0]
				glow_at(point_on(seg2, float(seg_len[id][0]) * b2), 10.0, Color(AMBER, .8))
	# Current packets: a bright head with a short fading tail along the trace.
	for p in pulses:
		var path2: PackedVector2Array = p.path
		var big: float = float(p.big)
		var head: Vector2 = point_on(path2, float(p.d))
		for j in range(1, 6):
			var q: Vector2 = point_on(path2, maxf(0.0, float(p.d) - j * (5.0 + big * 10.0)))
			glow_at(q, (3.0 + big * 8.0) * (1.0 - j * .15), Color(AMBER, (.45 + big * .4) * (1.0 - j * .17)))
		glow_at(head, 5.0 + big * 18.0, Color(1, .95, .8, .9 if big > 0.0 else .55))
	for sh in shocks:
		var q2: float = float(sh.age) / .7
		var rad: float = 14.0 + (60.0 + 40.0 * float(sh.big)) * (1.0 - pow(1.0 - q2, 3.0))
		fx.draw_arc(sh.p, rad, 0, TAU, 48, Color(1, .9, .7, (1.0 - q2) * .35), 1.0 + 1.5 * (1.0 - q2), true)
		glow_at(sh.p, rad * .9, Color(1, .85, .55, (1.0 - q2) * (1.0 - q2) * .35))
	for sp in sparks:
		var life: float = 1.0 - float(sp.age) / float(sp.life)
		glow_at(sp.p, 3.0 + 3.0 * life, Color(1, .85, .5, life))
	fx.draw_set_transform(Vector2.ZERO)

func glow_at(p: Vector2, r: float, color: Color) -> void:
	fx.draw_texture_rect(glow_tex, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, color)
