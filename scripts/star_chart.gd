extends Control
# The star chart: permanent upgrades bought with afterglow, drawn as an orbital map around the ember core.
# Five branches leave the core on fixed bearings; their stars sit on three slowly turning orbit rings.
# Buying a star sends a comet of light from the core along its path, and the star ignites when it lands.
# Glows, comets and sparks draw on an additive layer above the map so overlapping light runs hot.
const Protocol = preload("res://scripts/protocol.gd")
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const BASE := Vector2(1600, 900)
const CENTER := Vector2(580, 515)
const RINGS: Array[float] = [0.0, 132.0, 242.0, 348.0]
const NUMERAL: Array[String] = ["", "I", "II", "III"]
const BEARING := {"f": -162.0, "e": -18.0, "a": -90.0, "u": 54.0, "p": 126.0}
# id -> [orbit ring, degrees off the branch bearing]
const LAYOUT := {
	"core": [0, 0.0],
	"f_dmg1": [1, 0.0], "f_crit": [2, -14.0], "f_dmg2": [2, 14.0], "f_start": [3, 6.0], "f_dmg3": [3, 22.0],
	"e_cash": [1, 0.0], "e_auto": [2, 14.0], "e_eco": [2, -14.0], "e_turret": [3, -6.0], "e_cost": [3, -22.0],
	"p_reroll": [1, 0.0], "p_rare": [2, -14.0], "p_legend": [2, 14.0], "p_open": [3, 6.0], "p_four": [3, 22.0],
	"u_charge": [1, 0.0], "u_warm": [2, 14.0], "u_time": [2, -14.0], "u_charge2": [3, -14.0],
	"a_glow1": [2, 0.0], "a_glow2": [3, 0.0],
}
# Screen direction (degrees) for a star's name where the default would sit on a path.
# Stars with nothing beyond them put their name on the outward side.
const LABEL_DIR := {
	"core": 90.0, "f_dmg1": 90.0, "e_cash": 90.0, "p_reroll": 200.0, "u_charge": -20.0, "a_glow1": 0.0, "a_glow2": 0.0,
	"f_dmg2": 0.0, "e_eco": 180.0, "p_legend": 180.0, "u_time": 0.0,
}
const PANEL := Rect2(1112, 150, 428, 606)

var game: Control
var ui  # protocol_ui.gd
var fx: Control
var close_button: Button
var glow: GradientTexture2D
var vignette: GradientTexture2D
var stars: Array[Vector4] = []  # x, y, depth layer, phase
var edges: Array[Dictionary] = []  # {a, b, pts}
var edge_of: Dictionary = {}
var shown_ids: Array[String] = []  # nodes on the chart (the protocol branch hides with the roguelite layer)
var parents: Dictionary = {}  # ids that some other star requires
var clock: float = 0.0
var intro: float = 0.0
var closing: float = -1.0
var hover: String = ""
var selected: String = "core"
var shown: String = ""
var sel_anim: float = 1.0
var par: Vector2 = Vector2.ZERO
var shift: Vector2 = Vector2.ZERO
var kick: float = 0.0
var core_flash: float = 0.0
var screen_flash: float = 0.0
var pulse: float = 0.0
var shown_glow: float = 0.0
var scale_of: Dictionary = {}
var flash: Dictionary = {}  # id -> 1..0 after it ignites
var unlock: Dictionary = {}  # id -> seconds (negative = waiting) of the "now reachable" ripple
var deny: Dictionary = {}  # id -> seconds of the shake
var arriving: Dictionary = {}  # bought, comet still in flight
var branch_flash: Dictionary = {}
var comets: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var shocks: Array[Dictionary] = []
var floaters: Array[Dictionary] = []

func setup(owner_game: Control, protocol_ui) -> void:
	game = owner_game
	ui = protocol_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	glow = radial(PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)]), PackedFloat32Array([0.0, 0.18, 0.5, 1.0]))
	vignette = radial(PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.75)]), PackedFloat32Array([0.0, 0.55, 1.0]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5427620
	for i in range(240):
		stars.append(Vector4(rng.randf() * BASE.x, rng.randf() * BASE.y, float(i % 3), rng.randf() * TAU))
	for id in Protocol.NODES:
		if Protocol.node_shown(id):
			shown_ids.append(id)
	for id in shown_ids:
		scale_of[id] = 1.0
		for need in Protocol.NODES[id].req:
			var pts := PackedVector2Array()
			for i in range(25):
				pts.append(edge_point(need, id, i / 24.0))
			edge_of[need + ">" + id] = edges.size()
			parents[need] = true
			edges.append({"a": need, "b": id, "pts": pts})
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = add
	add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.draw.connect(draw_fx)
	close_button = game.button(game.words("返回  [Esc]", "Back  [Esc]"), close)
	close_button.focus_mode = Control.FOCUS_NONE
	add_child(close_button)
	resized.connect(arrange)
	arrange()
	shown_glow = float(ui.meta.afterglow)
	selected = first_choice()
	if not motion():
		intro = 3.0

static func radial(colors: PackedColorArray, stops: PackedFloat32Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = stops
	g.colors = colors
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

func motion() -> bool:
	return game.get("ui_motion") != false

func arrange() -> void:
	if is_instance_valid(close_button):
		close_button.size = Vector2(170, 40)
		close_button.position = at(Vector2(PANEL.end.x, 790)) - Vector2(170, 0)

# --- geometry ---

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func atm(p: Vector2) -> Vector2:
	return at(p + shift)

func branch(id: String) -> String:
	return "" if id == "core" else id.substr(0, 1)

func tier(id: String) -> int:
	return int(LAYOUT[id][0])

func bearing(id: String) -> float:
	return 0.0 if id == "core" else float(BEARING[branch(id)]) + float(LAYOUT[id][1])

func polar(angle: float, r: float) -> Vector2:
	return CENTER + Vector2.from_angle(deg_to_rad(angle)) * r

func node_base(id: String) -> Vector2:
	return polar(bearing(id), RINGS[tier(id)])

func edge_point(from: String, to: String, u: float) -> Vector2:
	if from == "core":
		return CENTER.lerp(node_base(to), u)
	# Paths bend with the orbit: the bearing eases across while the radius climbs.
	return polar(lerpf(bearing(from), bearing(to), smoothstep(0.0, 1.0, u)), lerpf(RINGS[tier(from)], RINGS[tier(to)], u))

func radius(id: String) -> float:
	return 26.0 if id == "core" else 16.0

# --- state ---

func state(id: String) -> int:
	# 3 owned, 2 affordable now, 1 reachable but short of afterglow, 0 locked behind its path.
	if arriving.has(id):
		return 2
	if id in ui.meta.nodes:
		return 3
	if ui.meta.can_buy(id):
		return 2
	return 1 if ui.meta.reachable(id) else 0

func first_choice() -> String:
	var best: String = "core"
	var cost: int = 1 << 30
	for id in shown_ids:
		if state(id) == 2 and int(Protocol.NODES[id].c) < cost:
			best = id
			cost = int(Protocol.NODES[id].c)
	return best

func appear(id: String) -> float:
	# Intro: the core ignites, then each ring of stars pops in.
	var start: float = 0.15 if id == "core" else 0.32 + tier(id) * 0.13 + absf(float(LAYOUT[id][1])) * 0.004
	return clampf((intro - start) / 0.4, 0.0, 1.0)

static func back_out(t: float) -> float:
	var c: float = 1.9
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)

static func cubic_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func breath(phase: float = 0.0) -> float:
	return 0.5 + 0.5 * sin(clock * TAU / 4.2 + phase)

# --- input ---

func close() -> void:
	if closing >= 0.0:
		return
	game.audio.ui("ui_close")
	closing = 0.0
	if is_instance_valid(game.title_screen):
		game.title_screen.refresh()

func _input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
		return
	for pair in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(pair[0], true):
			step(pair[1])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_accept"):
		try_buy(selected)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func step(direction: Vector2) -> void:
	# Move the selection to the nearest star that lies roughly that way.
	var from: Vector2 = node_base(selected)
	var best: String = ""
	var score: float = INF
	for id in shown_ids:
		var d: Vector2 = node_base(id) - from
		if id == selected or d.length() < 1.0:
			continue
		var along: float = d.normalized().dot(direction)
		if along < 0.35:
			continue
		var value: float = d.length() * (1.0 + 2.5 * (1.0 - along))
		if value < score:
			score = value
			best = id
	if best != "":
		selected = best
		hover = ""
		game.audio.ui("ui_click")

func _gui_input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "":
		try_buy(hover)
		accept_event()

func try_buy(id: String) -> void:
	if arriving.has(id) or id in ui.meta.nodes:
		return
	var cost: int = int(Protocol.NODES[id].c)
	if ui.meta.buy(id):
		ui.persist()
		arriving[id] = true
		launch(id)
		floaters.append({"text": "−%d" % cost, "t": 0.0})
		core_flash = 1.0
		game.audio.ui("ui_open")
	else:
		deny[id] = 0.0
		game.play_tone("deny")

func chain(id: String) -> Array[String]:
	var path: Array[String] = [id]
	while path[0] != "core":
		path.push_front(str(Protocol.NODES[path[0]].req[0]))
	return path

func launch(id: String) -> void:
	var path: Array[String] = chain(id)
	var pts := PackedVector2Array()
	for i in range(path.size() - 1):
		var e: PackedVector2Array = edges[edge_of[path[i] + ">" + path[i + 1]]].pts
		pts.append_array(e if pts.is_empty() else e.slice(1))
	var lengths := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		lengths.append(lengths[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total: float = lengths[lengths.size() - 1]
	comets.append({"id": id, "pts": pts, "len": lengths, "t": 0.0, "dur": (0.22 + total / 1300.0) if motion() else 0.0})

func comet_point(c: Dictionary, u: float) -> Vector2:
	var lengths: PackedFloat32Array = c.len
	var pts: PackedVector2Array = c.pts
	var want: float = clampf(u, 0.0, 1.0) * lengths[lengths.size() - 1]
	for i in range(1, lengths.size()):
		if lengths[i] >= want:
			var span: float = maxf(lengths[i] - lengths[i - 1], 0.001)
			return pts[i - 1].lerp(pts[i], (want - lengths[i - 1]) / span)
	return pts[pts.size() - 1]

func ignite(id: String) -> void:
	arriving.erase(id)
	flash[id] = 1.0
	var p: Vector2 = node_base(id)
	shocks.append({"p": p, "t": 0.0, "r": 150.0, "w": 2.4})
	shocks.append({"p": p, "t": -0.08, "r": 80.0, "w": 1.4})
	if motion():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id) + int(clock * 1000.0)
		for i in range(34):
			var dir: Vector2 = Vector2.from_angle(rng.randf() * TAU)
			var life: float = rng.randf_range(0.45, 1.0)
			sparks.append({"p": p + dir * 8.0, "v": dir * rng.randf_range(140.0, 460.0), "t": 0.0, "life": life, "hot": rng.randf() < 0.35})
		kick = 1.0
		screen_flash = 1.0
	game.play_tone("upgrade")
	for child in Protocol.NODES:
		if id in Protocol.NODES[child].req and not child in ui.meta.nodes:
			unlock[child] = -0.18
	var b: String = branch(id)
	var whole: bool = true
	for other in Protocol.NODES:
		if branch(other) == b and not other in ui.meta.nodes:
			whole = false
	if whole:
		branch_flash[b] = 1.0
		game.audio.play("milestone", -8)

# --- frame ---

func _process(delta: float) -> void:
	clock += delta
	intro = minf(intro + delta, 3.0)
	if closing >= 0.0:
		closing += delta
		modulate.a = 1.0 - clampf(closing / 0.22, 0.0, 1.0)
		if closing >= 0.22:
			queue_free()
			return
	else:
		modulate.a = clampf(intro / 0.25, 0.0, 1.0)
	var mouse: Vector2 = get_local_mouse_position()
	var target := Vector2.ZERO
	if motion() and size.x > 0.0:
		target = (mouse - size * 0.5) / size * Vector2(-18.0, -12.0)
	par = par.lerp(target, 1.0 - exp(-delta * 2.5))
	kick *= exp(-delta * 8.0)
	shift = par + Vector2(sin(clock * 53.0), cos(clock * 41.0)) * kick * 5.0
	var found: String = ""
	if intro > 0.5 and closing < 0.0:
		var best: float = INF
		for id in shown_ids:
			var d: float = atm(node_base(id)).distance_to(mouse)
			if d <= (radius(id) + 16.0) * k() and d < best:
				best = d
				found = id
	if found != hover:
		hover = found
		if hover != "":
			selected = hover
	var now: String = hover if hover != "" else selected
	if now != shown:
		shown = now
		sel_anim = 0.0
	sel_anim = minf(sel_anim + delta * 4.5, 1.0)
	for id in scale_of:
		var want: float = 1.22 if id == shown else 1.0
		scale_of[id] = lerpf(float(scale_of[id]), want, 1.0 - exp(-delta * 14.0))
	var landed: Array[String] = []
	for c in comets:
		c.t = float(c.t) + delta
		if float(c.t) >= float(c.dur):
			landed.append(str(c.id))
	comets.assign(comets.filter(func(c): return float(c.t) < float(c.dur)))
	for id in landed:
		ignite(id)
	for s in sparks:
		s.t = float(s.t) + delta
		s.p = Vector2(s.p) + Vector2(s.v) * delta
		s.v = Vector2(s.v) * exp(-delta * 3.4)
	sparks.assign(sparks.filter(func(s): return float(s.t) < float(s.life)))
	for s in shocks:
		s.t = float(s.t) + delta
	shocks.assign(shocks.filter(func(s): return float(s.t) <= 0.9))
	for f in floaters:
		f.t = float(f.t) + delta
	floaters.assign(floaters.filter(func(f): return float(f.t) <= 1.4))
	for table in [flash, branch_flash]:
		for id in table.keys():
			table[id] = float(table[id]) - delta * 1.4
			if float(table[id]) <= 0.0:
				table.erase(id)
	for table in [unlock, deny]:
		for id in table.keys():
			table[id] = float(table[id]) + delta
			if float(table[id]) > 0.9:
				table.erase(id)
	core_flash = maxf(0.0, core_flash - delta * 2.5)
	screen_flash = maxf(0.0, screen_flash - delta * 3.0)
	pulse += delta
	if pulse > 4.2:
		pulse = 0.0
	var goal: float = float(ui.meta.afterglow)
	shown_glow = move_toward(shown_glow, goal, maxf(4.0, absf(goal - shown_glow) * 5.0) * delta)
	queue_redraw()
	fx.queue_redraw()

# --- base layer ---

func _draw() -> void:
	var s: float = k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.027, 0.027, 0.034))
	# Nebula haze, breathing slowly.
	for n in [[Vector2(470, 380), 520.0, Color(AMBER, 0.035)], [Vector2(760, 640), 430.0, Color(1, 1, 1, 0.025)], [Vector2(1250, 260), 480.0, Color(AMBER, 0.02)]]:
		var r: float = float(n[1]) * (1.0 + 0.05 * breath(n[0].x))
		var c: Vector2 = at(Vector2(n[0]) + par * 0.4)
		draw_texture_rect(glow, Rect2(c - Vector2(r, r) * s, Vector2(r, r) * 2.0 * s), false, n[2])
	for st in stars:
		var depth: float = st.z + 1.0
		var p: Vector2 = at(Vector2(st.x, st.y) + par * depth * 0.6)
		var twinkle: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(clock * (0.5 + depth * 0.4) + st.w))
		draw_circle(p, (0.45 + 0.4 * depth) * s, Color(1, 1, 1, twinkle * (0.12 + 0.12 * depth)))
	draw_orbits(s)
	draw_edges(s)
	for id in shown_ids:
		draw_star(id, s)
	for id in shown_ids:
		draw_name(id, s)
	draw_texture_rect(vignette, Rect2(Vector2(-size.x * 0.1, -size.y * 0.15), Vector2(size.x * 1.2, size.y * 1.3)), false)
	draw_header(s)
	draw_panel(s)

func draw_orbits(s: float) -> void:
	var grow: float = cubic_out((intro - 0.05) / 0.9)
	if grow <= 0.0:
		return
	var c: Vector2 = atm(CENTER)
	for i in range(1, 4):
		var r: float = RINGS[i] * s * (0.7 + 0.3 * grow)
		draw_arc(c, r, 0.0, TAU, 160, Color(1, 1, 1, 0.075 * grow), 1.0, true)
		# Tick marks turn slowly, alternating direction per ring.
		var count: int = [0, 48, 72, 96][i]
		var turn: float = clock * (0.035 if i % 2 == 1 else -0.025)
		var ticks := PackedVector2Array()
		for j in range(count):
			var a: float = turn + TAU * j / count
			var long: bool = j % 6 == 0
			var d: Vector2 = Vector2.from_angle(a)
			ticks.append(c + d * (r - (5.0 if long else 2.0) * s))
			ticks.append(c + d * (r + (5.0 if long else 2.0) * s))
		draw_multiline(ticks, Color(1, 1, 1, 0.11 * grow), 1.0)
		draw_string(game.font, c + Vector2.from_angle(deg_to_rad(-126.0)) * r + Vector2(-6, 4) * s, NUMERAL[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(1, 1, 1, 0.22 * grow))
	# Owned stars light their stretch of the ring.
	for id in ui.meta.nodes:
		if id == "core" or not LAYOUT.has(id) or arriving.has(id):
			continue
		var a: float = deg_to_rad(bearing(id))
		var w: float = deg_to_rad(7.0) * (0.6 + 0.4 * breath(a))
		draw_arc(c, RINGS[tier(id)] * s, a - w, a + w, 16, Color(AMBER, 0.32 * grow), 2.0 * s, true)
	# Outer astrolabe band.
	var outer: float = (RINGS[3] + 44.0) * s * (0.8 + 0.2 * grow)
	draw_arc(c, outer, 0.0, TAU, 180, Color(1, 1, 1, 0.05 * grow), 1.0, true)
	var band := PackedVector2Array()
	var spin: float = -clock * 0.012
	for j in range(120):
		var a2: float = spin + TAU * j / 120.0
		var len: float = 9.0 if j % 10 == 0 else 3.5
		var d2: Vector2 = Vector2.from_angle(a2)
		band.append(c + d2 * outer)
		band.append(c + d2 * (outer - len * s))
	draw_multiline(band, Color(1, 1, 1, 0.09 * grow), 1.0)
	for j in range(4):
		var a3: float = -spin * 2.0 + TAU * j / 4.0
		draw_arc(c, outer + 7.0 * s, a3, a3 + 0.5, 24, Color(AMBER, 0.22 * grow), 1.4 * s, true)

func edge_state(e: Dictionary) -> int:
	var b: int = state(e.b)
	if b == 3:
		return 3
	if state(e.a) == 3:
		return b
	return 0

func draw_edges(s: float) -> void:
	var chain_ids: Array[String] = []
	if shown != "":
		chain_ids = chain(shown)
	for e in edges:
		var u_max: float = clampf((intro - 0.3 - tier(e.b) * 0.13) / 0.35, 0.0, 1.0)
		if u_max <= 0.0:
			continue
		var pts: PackedVector2Array = e.pts
		var count: int = maxi(2, int(ceil(u_max * (pts.size() - 1))) + 1)
		var line := PackedVector2Array()
		for i in range(count):
			line.append(atm(pts[i]))
		var st: int = edge_state(e)
		var on_chain: bool = e.b in chain_ids and e.a in chain_ids
		match st:
			3:
				var bright: float = 0.42 + 0.2 * breath(float(tier(e.b)))
				if branch_flash.has(branch(e.b)):
					bright += float(branch_flash[branch(e.b)]) * 0.5
				draw_polyline(line, Color(1, 1, 1, bright + (0.2 if on_chain else 0.0)), 1.8 * s, true)
			2:
				# Marching amber dashes run toward the star you can buy.
				var flow: int = int(clock * 8.0)
				var dashes := PackedVector2Array()
				for i in range(count - 1):
					if (i - flow) % 3 != 0:
						dashes.append(line[i])
						dashes.append(line[i + 1])
				draw_multiline(dashes, Color(AMBER, 0.75), 1.6 * s)
			1:
				draw_polyline(line, Color(1, 1, 1, 0.2 if not on_chain else 0.4), 1.0, true)
			_:
				var dots := PackedVector2Array()
				for i in range(0, count - 1, 2):
					dots.append(line[i])
					dots.append(line[i].lerp(line[i + 1], 0.5))
				draw_multiline(dots, Color(1, 1, 1, 0.09 if not on_chain else 0.25), 1.0)

func draw_star(id: String, s: float) -> void:
	var a: float = appear(id)
	if a <= 0.0:
		return
	var p: Vector2 = atm(node_base(id))
	if deny.has(id):
		var t: float = float(deny[id])
		p.x += sin(t * 70.0) * 5.0 * s * maxf(0.0, 1.0 - t / 0.4)
	var st: int = state(id)
	var bump: float = 0.0
	if unlock.has(id) and float(unlock[id]) > 0.0:
		bump = sin(clampf(float(unlock[id]) / 0.35, 0.0, 1.0) * PI) * 0.3
	if flash.has(id):
		bump += float(flash[id]) * 0.35
	var r: float = radius(id) * s * back_out(a) * float(scale_of[id]) * (1.0 + bump)
	if id == "core":
		draw_core(p, r, s)
		return
	var b: String = branch(id)
	match st:
		3:
			draw_circle(p, r, INK)
			draw_circle(p, r * 0.62, Color("f6e7c1"))
			var spin: float = clock * 0.8 + float(LAYOUT[id][1])
			for j in range(3):
				var a0: float = spin + TAU * j / 3.0
				draw_arc(p, r + 5.0 * s, a0, a0 + 1.5, 16, Color(AMBER, 0.85), 1.5 * s, true)
			icon(b, p, r, Color("1a1610"))
		2:
			var beat: float = 0.5 + 0.5 * sin(clock * 4.0)
			draw_circle(p, r, Color("17140d"))
			draw_arc(p, r, 0.0, TAU, 40, AMBER, 2.2 * s, true)
			var spin2: float = -clock * 1.3
			for j in range(8):
				var a1: float = spin2 + TAU * j / 8.0
				draw_arc(p, r + 6.0 * s, a1, a1 + 0.42, 6, Color(AMBER, 0.55 + 0.3 * beat), 1.3 * s, true)
			# A ripple keeps leaving the star.
			var rip: float = fposmod(clock / 1.6, 1.0)
			draw_arc(p, r + (6.0 + rip * 22.0) * s, 0.0, TAU, 40, Color(AMBER, 0.45 * (1.0 - rip)), 1.2 * s, true)
			icon(b, p, r, AMBER)
		1:
			draw_circle(p, r, Color("141414"))
			draw_arc(p, r, 0.0, TAU, 40, Color(1, 1, 1, 0.42), 1.3 * s, true)
			# How close the bank is to this star.
			var have: float = clampf(shown_glow / maxf(1.0, float(Protocol.NODES[id].c)), 0.0, 1.0)
			if have > 0.0:
				draw_arc(p, r + 4.0 * s, -PI * 0.5, -PI * 0.5 + TAU * have, 40, Color(AMBER, 0.7), 2.0 * s, true)
			icon(b, p, r, Color(1, 1, 1, 0.55))
		_:
			draw_circle(p, r * 0.5, Color("101010"))
			draw_arc(p, r * 0.5, 0.0, TAU, 24, Color(1, 1, 1, 0.16), 1.0, true)
			draw_circle(p, 1.6 * s, Color(1, 1, 1, 0.3))
	if id == shown and closing < 0.0:
		draw_lock(p, r, s)

func draw_lock(p: Vector2, r: float, s: float) -> void:
	# Lock-on brackets close in on the selected star.
	var close_in: float = cubic_out(sel_anim)
	var rr: float = r + (26.0 - 14.0 * close_in) * s
	var turn: float = clock * 0.9
	for j in range(4):
		var c0: float = turn + TAU * j / 4.0
		draw_arc(p, rr, c0 - 0.28, c0 + 0.28, 10, Color(1, 1, 1, 0.85 * close_in), 1.5 * s, true)

func draw_core(p: Vector2, r: float, s: float) -> void:
	var lit_frac: float = float(ui.meta.nodes.size()) / float(shown_ids.size())
	var spin: float = clock * 0.5
	for j in range(24):
		var a0: float = spin + TAU * j / 24.0
		draw_arc(p, r + 16.0 * s, a0, a0 + TAU / 24.0 * 0.55, 4, Color(AMBER, 0.45), 1.2 * s, true)
	for j in range(3):
		var a1: float = -spin * 1.6 + TAU * j / 3.0
		draw_arc(p, r + 25.0 * s, a1, a1 + 1.1, 24, Color(1, 1, 1, 0.35 + 0.25 * lit_frac), 1.4 * s, true)
	draw_circle(p, r, INK)
	draw_circle(p, r * (0.55 + 0.08 * breath()), AMBER.lerp(Color.WHITE, 0.35))
	if shown == "core" and closing < 0.0:
		draw_lock(p, r + 12.0 * s, s)

func icon(b: String, p: Vector2, r: float, color: Color) -> void:
	var q: float = r * 0.42
	var w: float = maxf(1.2, r * 0.09)
	match b:
		"f":
			draw_arc(p, q * 0.8, 0.0, TAU, 20, color, w, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(p + d * q * 0.45, p + d * q * 1.25, color, w, true)
		"e":
			draw_polyline(PackedVector2Array([p + Vector2(0, -q), p + Vector2(q, 0), p + Vector2(0, q), p + Vector2(-q, 0), p + Vector2(0, -q)]), color, w, true)
			draw_circle(p, q * 0.25, color)
		"p":
			draw_rect(Rect2(p + Vector2(-q * 0.85, -q * 1.05), Vector2(q * 1.2, q * 1.6)), color, false, w)
			draw_rect(Rect2(p + Vector2(-q * 0.35, -q * 0.55), Vector2(q * 1.2, q * 1.6)), color, false, w)
		"u":
			draw_polyline(PackedVector2Array([p + Vector2(q * 0.3, -q * 1.1), p + Vector2(-q * 0.45, q * 0.1), p + Vector2(q * 0.4, q * 0.1), p + Vector2(-q * 0.3, q * 1.1)]), color, w, true)
		"a":
			var star := PackedVector2Array()
			for j in range(8):
				var reach: float = q * (1.2 if j % 2 == 0 else 0.38)
				star.append(p + Vector2.from_angle(-PI * 0.5 + PI * j / 4.0) * reach)
			draw_colored_polygon(star, color)

func draw_name(id: String, s: float) -> void:
	var a: float = appear(id)
	if a <= 0.0:
		return
	var st: int = state(id)
	var font: Font = game.font
	var p: Vector2 = atm(node_base(id))
	var r: float = (radius(id) * float(scale_of[id]) + (30.0 if id == "core" else 15.0 + 8.0 * maxf(0.0, float(scale_of[id]) - 1.0) / 0.22)) * s
	var dir_deg: float
	if LABEL_DIR.has(id):
		dir_deg = float(LABEL_DIR[id])
	elif tier(id) == 3 or not parents.has(id):
		dir_deg = bearing(id)
	else:
		dir_deg = bearing(id) + (90.0 if float(LAYOUT[id][1]) >= 0.0 else -90.0)
	var dir: Vector2 = Vector2.from_angle(deg_to_rad(dir_deg))
	var size_px: int = int((15 if id == "core" else 14) * s)
	var name: String = ui.t(Protocol.NODES[id].n)
	var cost_text: String = "✦ %d" % int(Protocol.NODES[id].c) if st in [1, 2] else ""
	var nw: float = font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var cw: float = font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s)).x
	var w: float = maxf(nw, cw)
	var h: float = 16.0 * s * (2.0 if cost_text != "" else 1.0)
	var anchor: Vector2 = p + dir * r
	var box := Vector2(anchor.x - w * 0.5, anchor.y - h * 0.5)
	if dir.x > 0.4:
		box.x = anchor.x
	elif dir.x < -0.4:
		box.x = anchor.x - w
	if dir.y > 0.4:
		box.y = anchor.y
	elif dir.y < -0.4:
		box.y = anchor.y - h
	var ink: Color = [Color(1, 1, 1, 0.26), Color(1, 1, 1, 0.66), Color(AMBER, 0.95), Color(INK, 0.92)][st]
	if id == shown:
		ink.a = 1.0
	ink.a *= a
	var align: float = 0.5 if absf(dir.x) <= 0.4 else (0.0 if dir.x > 0.0 else 1.0)
	draw_string(font, Vector2(box.x + (w - nw) * align, box.y + 12.0 * s), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, ink)
	if cost_text != "":
		draw_string(font, Vector2(box.x + (w - cw) * align, box.y + 28.0 * s), cost_text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(AMBER, 0.75 * a) if st == 2 else Color(1, 1, 1, 0.38 * a))

func draw_header(s: float) -> void:
	var font: Font = game.font
	var a: float = cubic_out(intro / 0.6)
	var slide: float = (1.0 - a) * 18.0 * s
	draw_string(font, at(Vector2(80, 92)) - Vector2(slide, 0), game.words("星图", "STAR CHART"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(44 * s), Color(INK, a))
	draw_string(font, at(Vector2(82, 128)) - Vector2(slide * 1.4, 0), game.words("用余晖点亮永久节点 · 击败巨型威胁获得余晖", "Light permanent stars with afterglow · colossal threats pay afterglow"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(1, 1, 1, 0.5 * a))
	draw_line(at(Vector2(82, 146)), at(Vector2(82 + 220 * a, 146)), Color(AMBER, 0.5 * a), 1.0)

func branch_name(b: String) -> String:
	match b:
		"f": return game.words("火力", "FIREPOWER")
		"e": return game.words("经济", "ECONOMY")
		"p": return game.words("协议", "PROTOCOLS")
		"u": return game.words("大招", "ULTIMATE")
		"a": return game.words("余晖", "AFTERGLOW")
	return "✦"

func draw_panel(s: float) -> void:
	var font: Font = game.font
	var a: float = cubic_out((intro - 0.25) / 0.6)
	if a <= 0.0:
		return
	var box := Rect2(at(PANEL.position) + Vector2((1.0 - a) * 40.0 * s, 0), PANEL.size * s)
	draw_rect(box, Color(0.055, 0.055, 0.065, 0.88 * a))
	draw_rect(box, Color(1, 1, 1, 0.08 * a), false, 1.0)
	var c: float = 16.0 * s
	for corner in [[box.position, Vector2(1, 1)], [Vector2(box.end.x, box.position.y), Vector2(-1, 1)], [Vector2(box.position.x, box.end.y), Vector2(1, -1)], [box.end, Vector2(-1, -1)]]:
		var o: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		draw_polyline(PackedVector2Array([o + Vector2(0, d.y * c), o, o + Vector2(d.x * c, 0)]), Color(AMBER, 0.7 * a), 1.6 * s)
	var x: float = box.position.x + 22.0 * s
	var inner: float = box.size.x - 44.0 * s
	var y: float = box.position.y
	# Bank, counting down as afterglow is spent.
	var bank: String = game.words("余晖  %d", "AFTERGLOW  %d") % int(round(shown_glow))
	var bank_px: int = int(32 * s)
	while bank_px > 18 and font.get_string_size(bank, HORIZONTAL_ALIGNMENT_LEFT, -1, bank_px).x > inner - 60.0 * s:
		bank_px -= 1
	draw_string(font, Vector2(x, y + 56.0 * s), bank, HORIZONTAL_ALIGNMENT_LEFT, -1, bank_px, Color(AMBER, a))
	var bank_w: float = font.get_string_size(bank, HORIZONTAL_ALIGNMENT_LEFT, -1, bank_px).x
	for f in floaters:
		var t: float = float(f.t)
		draw_string(font, Vector2(x + bank_w + 14.0 * s, y + (56.0 - t * 34.0) * s), str(f.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * s), Color(AMBER, a * clampf(1.4 - t, 0.0, 1.0)))
	var owned: int = 0
	for id in ui.meta.nodes:
		if Protocol.NODES.has(id) and not arriving.has(id):
			owned += 1
	var total: int = shown_ids.size()
	draw_string(font, Vector2(x, y + 88.0 * s), game.words("已点亮 %d / %d", "%d / %d lit") % [owned, total], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.5 * a))
	var gap: float = 3.0 * s
	var seg: float = (inner - gap * (total - 1)) / total
	for i in range(total):
		var rect := Rect2(Vector2(x + i * (seg + gap), y + 100.0 * s), Vector2(seg, 4.0 * s))
		draw_rect(rect, Color(AMBER, (0.65 + 0.35 * breath(i * 0.3)) * a) if i < owned else Color(1, 1, 1, 0.1 * a))
	draw_line(Vector2(x, y + 128.0 * s), Vector2(x + inner, y + 128.0 * s), Color(1, 1, 1, 0.08 * a), 1.0)
	# The selected star eases in whenever the selection changes.
	if shown != "":
		draw_detail(x, y + (1.0 - cubic_out(sel_anim)) * 12.0 * s, inner, cubic_out(sel_anim) * a, s)
	draw_branches(x, box.end.y - 230.0 * s, inner, a, s)
	var record: String = game.words("通关 %d 次 · 末日等级已解锁 %d", "%d victories · doom unlocked to %d") % [ui.meta.victories, ui.meta.doom_unlocked]
	draw_string(font, Vector2(x, box.end.y - 22.0 * s), record, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.38 * a))

func draw_branches(x: float, y: float, inner: float, a: float, s: float) -> void:
	# One row per branch: its glyph, name and a pip for every star, filling as they are lit.
	var font: Font = game.font
	draw_line(Vector2(x, y), Vector2(x + inner, y), Color(1, 1, 1, 0.08 * a), 1.0)
	var row: int = 0
	for b in (["f", "e", "p", "u", "a"] if Protocol.ROGUELITE else ["f", "e", "u", "a"]):
		var ids: Array[String] = []
		for id in LAYOUT:
			if branch(id) == b:
				ids.append(id)
		var lit: int = 0
		for id in ids:
			if id in ui.meta.nodes and not arriving.has(id):
				lit += 1
		var cy: float = y + (30.0 + row * 34.0) * s
		var hot: float = float(branch_flash.get(b, 0.0))
		var full: bool = lit == ids.size()
		var tone: Color = AMBER if lit > 0 else Color(1, 1, 1, 0.4)
		icon(b, Vector2(x + 10.0 * s, cy - 5.0 * s), 11.0 * s, Color(tone, tone.a * a))
		draw_string(font, Vector2(x + 30.0 * s, cy), branch_name(b), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, (0.85 if lit > 0 else 0.45) * a))
		var pip_x: float = x + inner - 46.0 * s - ids.size() * 16.0 * s
		for i in range(ids.size()):
			var p := Vector2(pip_x + i * 16.0 * s, cy - 5.0 * s)
			if i < lit:
				draw_circle(p, 4.0 * s * (1.0 + 0.6 * hot), Color(AMBER.lerp(Color.WHITE, hot), a))
			else:
				draw_arc(p, 4.0 * s, 0.0, TAU, 16, Color(1, 1, 1, 0.25 * a), 1.0, true)
		var count: String = "%d/%d" % [lit, ids.size()]
		var cw: float = font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s)).x
		draw_string(font, Vector2(x + inner - cw, cy), count, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(AMBER, a) if full else Color(1, 1, 1, 0.45 * a))
		row += 1

func draw_detail(x: float, y: float, inner: float, e: float, s: float) -> void:
	var font: Font = game.font
	var spec: Dictionary = Protocol.NODES[shown]
	var st: int = 3 if shown == "core" else state(shown)
	var tag: String = branch_name(branch(shown)) + ("  ·  " + NUMERAL[tier(shown)] if shown != "core" else "")
	draw_string(font, Vector2(x, y + 164.0 * s), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s), Color(AMBER, 0.8 * e))
	var title: String = ui.t(spec.n)
	var title_px: int = int(30 * s)
	while title_px > 16 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x > inner:
		title_px -= 1
	draw_string(font, Vector2(x, y + 204.0 * s), title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px, Color(INK, e))
	var text: String = ui.t(spec.d)
	draw_multiline_string(font, Vector2(x, y + 240.0 * s), text, HORIZONTAL_ALIGNMENT_LEFT, inner, int(17 * s), 4, Color(1, 1, 1, 0.78 * e))
	var text_h: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner, int(17 * s), 4).y
	var row: float = y + 240.0 * s + text_h + 26.0 * s
	var status: String
	match st:
		3: status = game.words("已点亮", "Lit")
		2: status = game.words("点击点亮 · %d 余晖", "Click to light · %d afterglow") % int(spec.c)
		1: status = game.words("需要 %d 余晖", "Needs %d afterglow") % int(spec.c)
		_: status = game.words("先点亮相连的星", "Light a connected star first")
	var ink: Color = [Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.6), AMBER, Color(INK, 0.9)][st]
	ink.a *= e
	draw_string(font, Vector2(x, row), status, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), ink)
	var bar := Rect2(Vector2(x, row + 14.0 * s), Vector2(inner, 5.0 * s))
	if st in [1, 2]:
		var have: float = clampf(shown_glow / maxf(1.0, float(spec.c)), 0.0, 1.0)
		draw_rect(bar, Color(1, 1, 1, 0.08 * e))
		draw_rect(Rect2(bar.position, Vector2(inner * have, bar.size.y)), Color(AMBER, (0.55 + 0.35 * (breath() if st == 2 else 0.0)) * e))
	elif st == 3:
		draw_rect(bar, Color(AMBER, 0.25 * e))
	if deny.has(shown):
		var t: float = float(deny[shown])
		draw_rect(Rect2(Vector2(x - 8.0 * s, row - 20.0 * s), Vector2(inner + 16.0 * s, 44.0 * s)), Color(1, 1, 1, 0.3 * maxf(0.0, 1.0 - t * 2.0)), false, 1.0)

# --- additive light layer ---

func draw_fx() -> void:
	var s: float = k()
	var lit_frac: float = float(ui.meta.nodes.size()) / float(shown_ids.size())
	var core_a: float = appear("core")
	var c: Vector2 = atm(CENTER)
	if core_a > 0.0:
		# The core: a breathing sun whose halo grows as the chart fills.
		glow_at(c, (110.0 + 26.0 * breath() + 90.0 * lit_frac) * s * core_a, Color(AMBER, 0.16 + 0.08 * lit_frac))
		glow_at(c, 54.0 * s * core_a, Color(1, 0.9, 0.7, 0.5))
		glow_at(c, (70.0 + 160.0 * core_flash) * s, Color(AMBER, 0.6 * core_flash))
		var rays := PackedVector2Array()
		for i in range(40):
			var a: float = clock * 0.06 + TAU * i / 40.0
			var reach: float = (10.0 + 14.0 * (0.5 + 0.5 * sin(clock * 1.3 + i * 1.7))) * s
			var d: Vector2 = Vector2.from_angle(a)
			rays.append(c + d * 30.0 * s)
			rays.append(c + d * (30.0 * s + reach * core_a))
		fx.draw_multiline(rays, Color(AMBER, 0.32), 1.0)
	# The heartbeat: every few seconds a wave leaves the core and runs out along every lit path.
	var wave: float = pulse * 330.0
	if pulse < 1.4:
		fx.draw_arc(c, wave * s, 0.0, TAU, 120, Color(AMBER, 0.05 * (1.0 - pulse / 1.4)), 2.0 * s, true)
	for e in edges:
		if edge_state(e) != 3 or appear(e.b) < 1.0:
			continue
		var pts: PackedVector2Array = e.pts
		# Steady current: two motes flow outward along each lit path.
		for m in range(2):
			var u: float = fposmod(clock * 0.45 + m * 0.5 + float(hash(e.b) % 97) / 97.0, 1.0)
			glow_at(atm(sample(pts, u)), 9.0 * s, Color(AMBER, 0.55 * sin(u * PI)))
		var r0: float = RINGS[tier(e.a)]
		var r1: float = RINGS[tier(e.b)]
		if wave >= r0 and wave <= r1:
			var q: Vector2 = atm(sample(pts, (wave - r0) / maxf(1.0, r1 - r0)))
			glow_at(q, 22.0 * s, Color(AMBER, 0.55))
			glow_at(q, 7.0 * s, Color(1, 1, 1, 0.8))
	for id in shown_ids:
		var a2: float = appear(id)
		if a2 <= 0.0 or id == "core":
			continue
		var p: Vector2 = atm(node_base(id))
		var st: int = state(id)
		if st == 3:
			var near: float = maxf(0.0, 1.0 - absf(wave - RINGS[tier(id)]) / 50.0)
			glow_at(p, (46.0 + 10.0 * breath(RINGS[tier(id)] * 0.02) + 30.0 * near) * s * a2, Color(AMBER, 0.2 + 0.25 * near))
		elif st == 2:
			glow_at(p, (40.0 + 12.0 * sin(clock * 4.0)) * s * a2, Color(AMBER, 0.13))
		if id == shown and st >= 1:
			glow_at(p, 60.0 * s, Color(1, 1, 1, 0.06))
		if flash.has(id):
			var f: float = float(flash[id])
			glow_at(p, (60.0 + 140.0 * (1.0 - f)) * s, Color(AMBER, 0.7 * f))
			glow_at(p, 34.0 * s * (0.6 + f), Color(1, 1, 1, f))
		if unlock.has(id) and float(unlock[id]) > 0.0:
			var t: float = float(unlock[id])
			fx.draw_arc(p, (16.0 + t * 46.0) * s, 0.0, TAU, 40, Color(AMBER, 0.7 * maxf(0.0, 1.0 - t / 0.8)), 1.6 * s, true)
	for sh in shocks:
		var t2: float = float(sh.t)
		if t2 < 0.0:
			continue
		var grow: float = cubic_out(t2 / 0.9)
		fx.draw_arc(atm(sh.p), float(sh.r) * grow * s, 0.0, TAU, 64, Color(AMBER, 0.75 * (1.0 - grow)), float(sh.w) * s * (1.0 - grow * 0.5), true)
	for co in comets:
		var u3: float = float(co.t) / maxf(0.001, float(co.dur))
		var ease: float = u3 * u3 * (3.0 - 2.0 * u3)
		for j in range(14, 0, -1):
			var back: float = ease - j * 0.018
			if back <= 0.0:
				continue
			var fade: float = 1.0 - j / 15.0
			glow_at(atm(comet_point(co, back)), (6.0 + 10.0 * fade) * s, Color(AMBER, 0.35 * fade))
		var head: Vector2 = atm(comet_point(co, ease))
		glow_at(head, 34.0 * s, Color(AMBER, 0.8))
		glow_at(head, 12.0 * s, Color(1, 1, 1, 1))
	for sp in sparks:
		var life: float = 1.0 - float(sp.t) / float(sp.life)
		var pos: Vector2 = atm(sp.p)
		var tail: Vector2 = Vector2(sp.v) * 0.045 * s
		fx.draw_line(pos, pos - tail, Color(1, 0.95, 0.8, life) if bool(sp.hot) else Color(AMBER, life), 1.6 * s, true)
	if screen_flash > 0.0:
		fx.draw_rect(Rect2(Vector2.ZERO, size), Color(AMBER, 0.05 * screen_flash))

func glow_at(p: Vector2, r: float, color: Color) -> void:
	fx.draw_texture_rect(glow, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, color)

func sample(pts: PackedVector2Array, u: float) -> Vector2:
	var f: float = clampf(u, 0.0, 1.0) * (pts.size() - 1)
	var i: int = mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)
