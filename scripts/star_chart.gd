extends Control
# The star chart: permanent upgrades bought with afterglow, drawn as an orbital map around the ember core.
# Eight constellations leave the core on fixed bearings; their stars sit on eight slowly turning orbit
# rings (position = ring "r" and degrees off the bearing "o" in Protocol.NODES). Each ends in a keystone
# and a repeatable supernova. The map is bigger than the screen: a camera magnifies it around the cursor
# (wheel zooms, right click shows the whole chart, a minimap shows where you are).
# Buying a star sends a comet of light from the core along its path, and the star ignites when it lands.
# Glows, comets and sparks draw on an additive layer above the map so overlapping light runs hot.
const Protocol = preload("res://scripts/protocol.gd")
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const BASE := Vector2(1600, 900)
const MAP := Rect2(24, 150, 1072, 736)  # screen area the chart is shown in (base px)
const RINGS: Array[float] = [0.0, 130.0, 225.0, 320.0, 415.0, 510.0, 605.0, 700.0, 790.0]
const NUMERAL: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const BEARING := {"a": -90.0, "e": -45.0, "t": 0.0, "u": 45.0, "d": 90.0, "b": 135.0, "c": 180.0, "f": -135.0, "p": 112.0}
const BRANCHES: Array[String] = ["f", "e", "u", "a", "t", "b", "c", "d"]
const CAM_MIN := 1.0
const CAM_MAX := 3.2
const CAM_DEFAULT := 2.2
static var last_zoom: float = CAM_DEFAULT
const PANEL := Rect2(1112, 96, 428, 690)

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
const STAR_SOUND := {"f": "damage", "e": "econ", "u": "core", "a": "crit", "t": "turrets", "b": "react", "c": "targets", "p": "react", "d": "area"}
const CLOSE_TIME := 0.55  # leaving: the camera pulls back out of the chart while the title eases in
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
var fit: float = 0.4           # world -> base px for the whole chart
var cam_zoom: float = 1.0
var cam_goal: float = CAM_DEFAULT
var anchor := Vector2(-1, -1)  # eased cursor (base px) the camera magnifies around
var key_anchor := Vector2(-1, -1)
var last_mouse := Vector2(-1, -1)
var mouse_override := Vector2(-1, -1)  # tests point here instead of the real cursor
var name_w: Dictionary = {}    # label text -> width at 20 px (labels are measured once)
var placed: Array[Rect2] = []
var state_cache: Dictionary = {}  # id -> state, worked out once per frame
var branch_stars: Dictionary = {}  # constellation -> [stars counted toward completion]
var branch_nova: Dictionary = {}   # constellation -> its supernova  # labels already drawn this frame (later ones that collide are skipped)
var covered: Array = []        # [node, was_visible]: screens under the opaque chart, hidden while it is up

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
		if id == "core":
			continue
		if is_nova(id):
			branch_nova[branch(id)] = id
		else:
			if not branch_stars.has(branch(id)):
				branch_stars[branch(id)] = []
			branch_stars[branch(id)].append(id)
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
	fit = minf(MAP.size.x, MAP.size.y) / (2.0 * (RINGS[RINGS.size() - 1] + 70.0))
	cam_goal = last_zoom
	# The chart is opaque: stop drawing the title screen and the battlefield underneath.
	tree_exiting.connect(reveal_under)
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

func cover_under() -> void:
	# Once the chart has faded fully in over the title, stop drawing what lies beneath.
	for under in [game.get("title_screen"), game.get("field"), game.get("ui")]:
		if under is CanvasItem and is_instance_valid(under):
			covered.append([under, under.visible])
			under.visible = false

func reveal_under() -> void:
	for pair in covered:
		if is_instance_valid(pair[0]):
			pair[0].visible = bool(pair[1])
	covered.clear()

func motion() -> bool:
	return game.get("ui_motion") != false

func arrange() -> void:
	if is_instance_valid(close_button):
		close_button.size = Vector2(170, 40)
		close_button.position = at(Vector2(PANEL.end.x, 808)) - Vector2(170, 0)

# --- geometry ---

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func overview(p: Vector2) -> Vector2:
	# A world point (core at the origin) on the whole-chart view, base px.
	return MAP.get_center() + p * fit

func atm(p: Vector2) -> Vector2:
	# World -> screen through the camera, which magnifies the chart around the anchor.
	return at(anchor + (overview(p) - anchor) * cam_zoom + shift)

func on_screen(p: Vector2, margin: float) -> bool:
	# On screen and not hidden behind the panel (light near it would bleed over the panel).
	if p.x <= -margin or p.y <= -margin or p.x >= size.x + margin or p.y >= size.y + margin:
		return false
	return not Rect2(at(PANEL.position), PANEL.size * k()).grow(-minf(margin, 30.0)).has_point(p)

func text_w(text: String, px: float) -> float:
	if not name_w.has(text):
		name_w[text] = game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	return float(name_w[text]) * px / 20.0

func wk() -> float:
	# World units -> screen px right now (stars, labels and rings scale with the camera).
	return k() * fit * cam_zoom

func branch(id: String) -> String:
	return Protocol.branch_of(id)

func tier(id: String) -> int:
	return int(Protocol.NODES[id].get("r", 0))

func offset_of(id: String) -> float:
	return float(Protocol.NODES[id].get("o", 0))

func is_nova(id: String) -> bool:
	return bool(Protocol.NODES[id].get("nova", false))

func is_key(id: String) -> bool:
	return bool(Protocol.NODES[id].get("key", false))

func bearing(id: String) -> float:
	return 0.0 if id == "core" else float(BEARING[branch(id)]) + offset_of(id)

func polar(angle: float, r: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(angle)) * r

func node_base(id: String) -> Vector2:
	return polar(bearing(id), RINGS[tier(id)])

func edge_point(from: String, to: String, u: float) -> Vector2:
	if from == "core":
		return Vector2.ZERO.lerp(node_base(to), u)
	# Paths bend with the orbit: the bearing eases across while the radius climbs.
	return polar(lerpf(bearing(from), bearing(to), smoothstep(0.0, 1.0, u)), lerpf(RINGS[tier(from)], RINGS[tier(to)], u))

func radius(id: String) -> float:
	if id == "core":
		return 26.0
	return 22.0 if is_key(id) or is_nova(id) else 16.0

# --- state ---

func state(id: String) -> int:
	# 3 owned, 2 affordable now, 1 reachable but short of afterglow, 0 locked behind its path.
	# A supernova is never "owned": it stays open for another level.
	if state_cache.has(id):
		return int(state_cache[id])
	var st: int
	if arriving.has(id):
		st = 2
	elif id in ui.meta.nodes and not is_nova(id):
		st = 3
	elif ui.meta.can_buy(id):
		st = 2
	else:
		st = 1 if ui.meta.reachable(id) else 0
	state_cache[id] = st
	return st

func first_choice() -> String:
	var best: String = "core"
	var cost: int = 1 << 30
	for id in shown_ids:
		if state(id) == 2 and ui.meta.cost(id) < cost:
			best = id
			cost = ui.meta.cost(id)
	return best

func appear(id: String) -> float:
	# Intro: the core ignites, then each ring of stars pops in.
	var start: float = 0.15 if id == "core" else 0.3 + tier(id) * 0.085 + absf(offset_of(id)) * 0.004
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
	if is_instance_valid(game.title_screen):
		game.title_screen.refresh()
	# Leaving is the opening run backwards: the camera pulls back out of the chart (it recedes
	# and fades) while the title, a little close at first, eases back into place underneath.
	reveal_under()
	if is_instance_valid(game.title_screen) and game.title_screen.visible and motion():
		game.title_screen.settle_back(true)
	pivot_offset = size * 0.5
	closing = 0.0

func _input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	# Right click is Esc: back out of the chart (only the wheel zooms).
	var back: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	if back or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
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
	elif event is InputEventMouseButton and event.pressed and MAP.has_point(base_of(event.position)):
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(cam_goal * 1.15)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(cam_goal / 1.15)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func base_of(screen_p: Vector2) -> Vector2:
	return (screen_p - (size - BASE * k()) * 0.5) / k()

func set_zoom(z: float) -> void:
	cam_goal = clampf(z, CAM_MIN, CAM_MAX)
	last_zoom = cam_goal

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
		key_anchor = overview(node_base(best))

func _gui_input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "":
		try_buy(hover)
		accept_event()

func try_buy(id: String) -> void:
	if arriving.has(id) or (id in ui.meta.nodes and not is_nova(id)):
		return
	var cost: int = ui.meta.cost(id)
	state_cache.clear()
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
	state_cache.clear()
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
	# Each constellation lights with its own sound, the same family as the Defense Circuit's.
	game.play_upgrade(STAR_SOUND.get(Protocol.branch_of(id), "core"))
	for child in Protocol.NODES:
		if id in Protocol.NODES[child].req and not child in ui.meta.nodes:
			unlock[child] = -0.18
	var b: String = branch(id)
	if not is_nova(id) and Protocol.branch_complete(ui.meta.nodes, b):
		branch_flash[b] = 1.0
		game.audio.play("milestone", -8)

# --- frame ---

func _process(delta: float) -> void:
	state_cache.clear()
	clock += delta
	intro = minf(intro + delta, 3.0)
	if closing >= 0.0:
		closing += delta
		var out: float = clampf(closing / CLOSE_TIME, 0.0, 1.0) if motion() else 1.0
		var e: float = out * out * (3.0 - 2.0 * out)
		modulate.a = 1.0 - e
		scale = Vector2.ONE * (1.0 - 0.07 * e)
		if out >= 1.0:
			reveal_under()
			queue_free()
			return
	else:
		modulate.a = clampf(intro / 0.3, 0.0, 1.0)
		if covered.is_empty() and intro >= 0.32:
			cover_under()
	# The chart sits behind the curved glass: the camera follows where the cursor points through it.
	var mouse: Vector2 = game.cockpit.glass_map(get_local_mouse_position()) if mouse_override.x < 0.0 else mouse_override
	var target := Vector2.ZERO
	if motion() and size.x > 0.0:
		target = (mouse - size * 0.5) / size * Vector2(-10.0, -7.0)
	# Camera: magnify around the eased cursor; opens on the whole chart, then dollies in.
	var mb: Vector2 = base_of(mouse)
	if mouse.distance_to(last_mouse) > .5:
		key_anchor = Vector2(-1, -1)
		last_mouse = mouse
	var goal_anchor: Vector2 = anchor
	if key_anchor.x >= 0.0:
		goal_anchor = key_anchor
	elif closing < 0.0:
		# Outside the chart (title strip, side panel) the cursor still steers along the nearest
		# edge, so the view never freezes and never jumps when the cursor comes back in.
		goal_anchor = mb.clamp(MAP.position, MAP.end)
	if anchor.x < 0.0:
		anchor = MAP.get_center()
	anchor = anchor.lerp(goal_anchor, 1.0 - exp(-5.0 * delta)) if motion() else goal_anchor
	var opening: float = clampf((intro - 0.35) / 0.9, 0.0, 1.0)
	opening = opening * opening * (3.0 - 2.0 * opening)
	var zoom_to: float = lerpf(CAM_MIN, cam_goal, opening) if motion() else cam_goal
	if closing >= 0.0 and motion():
		# Pulling back out: the chart recedes into the distance.
		zoom_to = CAM_MIN * 0.6
	cam_zoom = lerpf(cam_zoom, zoom_to, 1.0 - exp(-5.0 * delta)) if motion() else zoom_to
	par = par.lerp(target, 1.0 - exp(-delta * 2.5))
	kick *= exp(-delta * 8.0)
	shift = par + Vector2(sin(clock * 53.0), cos(clock * 41.0)) * kick * 5.0
	var found: String = ""
	if intro > 0.5 and closing < 0.0:
		var best: float = INF
		for id in shown_ids:
			var d: float = atm(node_base(id)).distance_to(mouse)
			if d <= maxf(radius(id) * wk() + 10.0 * k(), 9.0 * k()) and d < best:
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
	var m: float = wk()
	draw_orbits(m)
	draw_edges(m)
	for id in shown_ids:
		draw_star(id, m)
	if m > 0.45:
		# Most important labels claim their space first; a label that would land on one
		# already drawn waits until the camera moves closer.
		placed.clear()
		var queue: Array[String] = []
		for want_state in [-1, 2, 3, 1, 0]:
			for id in shown_ids:
				var first: bool = id == shown or id == hover
				if (want_state == -1 and first) or (want_state >= 0 and not first and state(id) == want_state):
					queue.append(id)
		for id in queue:
			draw_name(id, m)
	draw_texture_rect(vignette, Rect2(Vector2(-size.x * 0.1, -size.y * 0.15), Vector2(size.x * 1.2, size.y * 1.3)), false)
	# The header sits on a dark band so a zoomed chart passes under it cleanly.
	var bg := Color(0.027, 0.027, 0.034)
	var band_h: float = at(Vector2(0, 168)).y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, band_h), Vector2(0, band_h)]), PackedColorArray([Color(bg, 0.96), Color(bg, 0.96), Color(bg, 0.0), Color(bg, 0.0)]))
	draw_minimap(s)
	draw_header(s)
	draw_panel(s)

func draw_orbits(s: float) -> void:
	var grow: float = cubic_out((intro - 0.05) / 0.9)
	if grow <= 0.0:
		return
	var c: Vector2 = atm(Vector2.ZERO)
	for i in range(1, RINGS.size()):
		var r: float = RINGS[i] * s * (0.7 + 0.3 * grow)
		draw_arc(c, r, 0.0, TAU, 160, Color(1, 1, 1, 0.075 * grow), 1.0, true)
		# Tick marks turn slowly, alternating direction per ring.
		var count: int = 24 * i + 24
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
		if id == "core" or not Protocol.NODES.has(id) or not Protocol.node_shown(id) or arriving.has(id):
			continue
		var a: float = deg_to_rad(bearing(id))
		var w: float = deg_to_rad(7.0) * (0.6 + 0.4 * breath(a))
		draw_arc(c, RINGS[tier(id)] * s, a - w, a + w, 16, Color(AMBER, 0.32 * grow), 2.0 * s, true)
	# Outer astrolabe band.
	var outer: float = (RINGS[RINGS.size() - 1] + 44.0) * s * (0.8 + 0.2 * grow)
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
	# Drawn in world units under one transform (the camera is a uniform scale and a shift),
	# so no point is converted per frame; widths divide by the scale to stay in pixels.
	var chain_ids: Array[String] = []
	if shown != "":
		chain_ids = chain(shown)
	draw_set_transform(atm(Vector2.ZERO), 0.0, Vector2.ONE * s)
	var px: float = 1.0 / maxf(s, 0.01)
	var dashes := PackedVector2Array()
	var dots := PackedVector2Array()
	var dots_hot := PackedVector2Array()
	var flow: int = int(clock * 8.0)
	for e in edges:
		var u_max: float = clampf((intro - 0.3 - tier(e.b) * 0.085) / 0.35, 0.0, 1.0)
		if u_max <= 0.0:
			continue
		var pts: PackedVector2Array = e.pts
		if not on_screen(atm(pts[0]), 40.0) and not on_screen(atm(pts[pts.size() - 1]), 40.0) and not on_screen(atm(pts[pts.size() / 2]), 40.0):
			continue
		var count: int = maxi(2, int(ceil(u_max * (pts.size() - 1))) + 1)
		var line: PackedVector2Array = pts if count >= pts.size() else pts.slice(0, count)
		var st: int = edge_state(e)
		var on_chain: bool = e.b in chain_ids and e.a in chain_ids
		match st:
			3:
				var bright: float = 0.42 + 0.2 * breath(float(tier(e.b)))
				if branch_flash.has(branch(e.b)):
					bright += float(branch_flash[branch(e.b)]) * 0.5
				draw_polyline(line, Color(1, 1, 1, bright + (0.2 if on_chain else 0.0)), 1.8, true)
			2:
				# Marching amber dashes run toward the star you can buy.
				for i in range(count - 1):
					if (i - flow) % 3 != 0:
						dashes.append(line[i])
						dashes.append(line[i + 1])
			1:
				draw_polyline(line, Color(1, 1, 1, 0.2 if not on_chain else 0.4), px, true)
			_:
				var into: PackedVector2Array = dots_hot if on_chain else dots
				for i in range(0, count - 1, 2):
					into.append(line[i])
					into.append(line[i].lerp(line[i + 1], 0.5))
	if dashes.size() > 1:
		draw_multiline(dashes, Color(AMBER, 0.75), 1.6)
	if dots.size() > 1:
		draw_multiline(dots, Color(1, 1, 1, 0.09), px)
	if dots_hot.size() > 1:
		draw_multiline(dots_hot, Color(1, 1, 1, 0.25), px)
	draw_set_transform(Vector2.ZERO)

func draw_star(id: String, s: float) -> void:
	var a: float = appear(id)
	if a <= 0.0:
		return
	var p: Vector2 = atm(node_base(id))
	if not on_screen(p, 60.0):
		return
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
	if s < 0.6 and not is_nova(id):
		# Far out (whole chart): a plain disc per star is all the eye can read.
		var tone: Color = [Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.5), AMBER, INK][st]
		draw_circle(p, r * (0.55 if st == 0 else 1.0), tone)
		if id == shown and closing < 0.0:
			draw_lock(p, r, s)
		return
	if is_nova(id):
		draw_nova(id, p, r, st, s)
		if id == shown and closing < 0.0:
			draw_lock(p, r, s)
		return
	if is_key(id) and st >= 1:
		# Keystones wear a second, slower crown.
		var turn: float = -clock * 0.4
		for j in range(6):
			var a6: float = turn + TAU * j / 6.0
			draw_arc(p, r + 11.0 * s, a6, a6 + 0.6, 5, Color(AMBER, 0.55 if st == 3 else 0.3), 1.6 * s, true)
	match st:
		3:
			draw_circle(p, r, INK)
			draw_circle(p, r * 0.62, Color("f6e7c1"))
			var spin: float = clock * 0.8 + offset_of(id)
			for j in range(3):
				var a0: float = spin + TAU * j / 3.0
				draw_arc(p, r + 5.0 * s, a0, a0 + 1.5, 8, Color(AMBER, 0.85), 1.5 * s, true)
			icon(b, p, r, Color("1a1610"))
		2:
			var beat: float = 0.5 + 0.5 * sin(clock * 4.0)
			draw_circle(p, r, Color("17140d"))
			draw_arc(p, r, 0.0, TAU, 24, AMBER, 2.2 * s, true)
			var spin2: float = -clock * 1.3
			for j in range(4):
				var a1: float = spin2 + TAU * j / 4.0
				draw_arc(p, r + 6.0 * s, a1, a1 + 0.8, 5, Color(AMBER, 0.55 + 0.3 * beat), 1.3 * s, true)
			# A ripple keeps leaving the star.
			var rip: float = fposmod(clock / 1.6, 1.0)
			draw_arc(p, r + (6.0 + rip * 22.0) * s, 0.0, TAU, 24, Color(AMBER, 0.45 * (1.0 - rip)), 1.2 * s, true)
			icon(b, p, r, AMBER)
		1:
			draw_circle(p, r, Color("141414"))
			draw_arc(p, r, 0.0, TAU, 24, Color(1, 1, 1, 0.42), 1.3 * s, true)
			# How close the bank is to this star.
			var have: float = clampf(shown_glow / maxf(1.0, float(ui.meta.cost(id))), 0.0, 1.0)
			if have > 0.0:
				draw_arc(p, r + 4.0 * s, -PI * 0.5, -PI * 0.5 + TAU * have, 20, Color(AMBER, 0.7), 2.0 * s, true)
			icon(b, p, r, Color(1, 1, 1, 0.55))
		_:
			draw_circle(p, r * 0.5, Color("101010"))
			draw_arc(p, r * 0.5, 0.0, TAU, 12, Color(1, 1, 1, 0.16), 1.0, true)
			draw_circle(p, 1.6 * s, Color(1, 1, 1, 0.3))
	if id == shown and closing < 0.0:
		draw_lock(p, r, s)

func draw_nova(id: String, p: Vector2, r: float, st: int, s: float) -> void:
	# A supernova: an eight-pointed star whose spikes grow with every level lit.
	var lv: int = ui.meta.level(id)
	var heat: float = clampf(lv / 10.0, 0.0, 1.0)
	var spikes := PackedVector2Array()
	var turn: float = clock * 0.2
	for j in range(16):
		var reach: float = r * ((1.35 + 0.5 * heat) if j % 2 == 0 else 0.45)
		spikes.append(p + Vector2.from_angle(turn + PI * j / 8.0) * reach)
	var tone: Color = AMBER if lv > 0 else (AMBER if st == 2 else Color(1, 1, 1, 0.35 if st == 1 else 0.15))
	draw_colored_polygon(spikes, Color(tone, (0.25 + 0.5 * heat) if lv > 0 else 0.12))
	var rim := PackedVector2Array(spikes)
	rim.append(spikes[0])
	draw_polyline(rim, Color(tone, 0.9 if st >= 1 else 0.3), 1.4 * s, true)
	draw_circle(p, r * 0.42, INK if lv > 0 else Color("141414"))
	if lv > 0:
		draw_string(game.font, p + Vector2(-20, 5) * s, str(lv), HORIZONTAL_ALIGNMENT_CENTER, 40.0 * s, int(13 * s), Color("1a1610"))
	if st == 2:
		var rip: float = fposmod(clock / 1.6, 1.0)
		draw_arc(p, r * 1.4 + rip * 26.0 * s, 0.0, TAU, 40, Color(AMBER, 0.45 * (1.0 - rip)), 1.2 * s, true)

func draw_lock(p: Vector2, r: float, s: float) -> void:
	# Lock-on brackets close in on the selected star.
	var close_in: float = cubic_out(sel_anim)
	var rr: float = r + (26.0 - 14.0 * close_in) * s
	var turn: float = clock * 0.9
	for j in range(4):
		var c0: float = turn + TAU * j / 4.0
		draw_arc(p, rr, c0 - 0.28, c0 + 0.28, 10, Color(1, 1, 1, 0.85 * close_in), 1.5 * s, true)

func draw_core(p: Vector2, r: float, s: float) -> void:
	var lit_frac: float = clampf(float(ui.meta.nodes.size()) / float(shown_ids.size()), 0.0, 1.0)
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
		"t":
			draw_rect(Rect2(p + Vector2(-q * 0.7, -q * 0.1), Vector2(q * 1.4, q * 0.9)), color, false, w)
			draw_line(p + Vector2(0, -q * 0.1), p + Vector2(q * 0.75, -q * 0.95), color, w, true)
		"b":
			draw_arc(p, q * 0.6, 0.0, TAU, 20, color, w, true)
			draw_line(p + Vector2(-q * 1.2, q * 0.35), p + Vector2(q * 1.2, -q * 0.35), color, w, true)
		"c":
			draw_rect(Rect2(p - Vector2(q * 0.6, q * 0.6), Vector2(q * 1.2, q * 1.2)), color, false, w)
			for d in [-0.3, 0.3]:
				draw_line(p + Vector2(d * q, -q * 0.6), p + Vector2(d * q, -q * 1.1), color, w)
				draw_line(p + Vector2(d * q, q * 0.6), p + Vector2(d * q, q * 1.1), color, w)
		"d":
			draw_polyline(PackedVector2Array([p + Vector2(-q * 0.8, -q * 0.8), p + Vector2(q * 0.8, -q * 0.8), p + Vector2(q * 0.8, 0), p + Vector2(0, q * 1.0), p + Vector2(-q * 0.8, 0), p + Vector2(-q * 0.8, -q * 0.8)]), color, w, true)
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
	if not on_screen(p, 120.0):
		return
	var r: float = (radius(id) * float(scale_of[id]) + (30.0 if id == "core" else 15.0 + 8.0 * maxf(0.0, float(scale_of[id]) - 1.0) / 0.22)) * s
	var dir_deg: float
	if id == "core":
		dir_deg = 90.0
	elif not parents.has(id):
		dir_deg = bearing(id)
	else:
		dir_deg = bearing(id) + (90.0 if offset_of(id) >= 0.0 else -90.0)
	var dir: Vector2 = Vector2.from_angle(deg_to_rad(dir_deg))
	var size_px: int = int((15 if id == "core" else 14) * s)
	var name: String = ui.t(Protocol.NODES[id].n)
	if is_nova(id) and ui.meta.level(id) > 0:
		name += "  Lv.%d" % ui.meta.level(id)
	var cost_text: String = "✦ %d" % ui.meta.cost(id) if st in [1, 2] else ""
	var nw: float = text_w(name, size_px)
	var cw: float = text_w(cost_text, int(11 * s)) if cost_text != "" else 0.0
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
	var rect := Rect2(box, Vector2(w, h)).grow(2.0)
	if id != shown and id != hover:
		for other in placed:
			if other.intersects(rect):
				return
	placed.append(rect)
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
	draw_string(font, at(Vector2(82, 128)) - Vector2(slide * 1.4, 0), game.words("击毁巨型威胁获取余晖 · 消耗余晖解锁永久强化节点", "Light permanent stars with afterglow · colossal threats pay afterglow"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(1, 1, 1, 0.5 * a))
	draw_line(at(Vector2(82, 146)), at(Vector2(82 + 220 * a, 146)), Color(AMBER, 0.5 * a), 1.0)
	draw_string(font, at(Vector2(MAP.position.x + 8, MAP.end.y + 6)), hint_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(1, 1, 1, 0.32 * a))

func hint_text() -> String:
	return game.words("鼠标移动：浏览星图 · 滚轮：缩放 · 点击节点：激活 · 右键 / Esc：返回", "Move the mouse to explore  ·  wheel zooms  ·  click to light  ·  right-click / Esc goes back")

func draw_minimap(s: float) -> void:
	# Every star as a dot, the camera's view as a box.
	var a: float = cubic_out((intro - 0.4) / 0.6)
	if a <= 0.0:
		return
	var mm := Rect2(at(MAP.end - Vector2(170, 150)), Vector2(150, 136) * s)
	draw_rect(mm, Color(0.02, 0.02, 0.03, 0.75 * a))
	draw_rect(mm, Color(AMBER, 0.3 * a), false, 1.0)
	var scale_m: float = minf(mm.size.x, mm.size.y) * 0.5 / (RINGS[RINGS.size() - 1] + 40.0)
	var c: Vector2 = mm.get_center()
	var by_tone: Array = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for id in shown_ids:
		var st: int = state(id)
		var tone: int = 3 if st == 3 or (is_nova(id) and ui.meta.level(id) > 0) else st
		var dp: Vector2 = c + node_base(id) * scale_m
		by_tone[tone].append(dp - Vector2(1.3 * s, 0))
		by_tone[tone].append(dp + Vector2(1.3 * s, 0))
	var tones: Array[Color] = [Color(1, 1, 1, 0.12 * a), Color(1, 1, 1, 0.3 * a), Color(INK, 0.7 * a), Color(AMBER, a)]
	for i in range(4):
		if by_tone[i].size() > 1:
			draw_multiline(by_tone[i], tones[i], 2.6 * s)
	var seen := Rect2(anchor + (MAP.position - anchor) / cam_zoom, MAP.size / cam_zoom)
	var to_mm: float = scale_m * s / (fit * s)
	var box := Rect2(c + (seen.position - MAP.get_center()) * to_mm, seen.size * to_mm).intersection(mm)
	draw_rect(box, Color(AMBER, 0.8 * a), false, 1.2)

func branch_name(b: String) -> String:
	match b:
		"f": return game.words("火力强化", "FIREPOWER")
		"e": return game.words("经济", "ECONOMY")
		"p": return game.words("协议", "PROTOCOLS")
		"u": return game.words("终极技能", "ULTIMATE")
		"a": return game.words("余晖", "AFTERGLOW")
		"t": return game.words("自动炮台", "TURRETS")
		"b": return game.words("天体", "CELESTIAL")
		"c": return game.words("防线电路", "CIRCUIT")
		"d": return game.words("守御", "BULWARK")
	return "✦"

func draw_panel(s: float) -> void:
	var font: Font = game.font
	var a: float = cubic_out((intro - 0.25) / 0.6)
	if a <= 0.0:
		return
	var box := Rect2(at(PANEL.position) + Vector2((1.0 - a) * 40.0 * s, 0), PANEL.size * s)
	draw_rect(box, Color(0.055, 0.055, 0.065, 0.97 * a))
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
	var bank: String = game.words("当前余晖：%d", "AFTERGLOW  %d") % int(round(shown_glow))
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
		if Protocol.NODES.has(id) and Protocol.node_shown(id) and id != "core" and not arriving.has(id):
			owned += 1
	var total: int = 0
	for id in shown_ids:
		if id != "core" and not is_nova(id):
			total += 1
	draw_string(font, Vector2(x, y + 88.0 * s), game.words("已点亮 %d / %d", "%d / %d lit") % [owned, total], HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.5 * a))
	var gap: float = 3.0 * s
	var frac: float = float(owned) / maxf(1.0, total)
	draw_rect(Rect2(Vector2(x, y + 100.0 * s), Vector2(inner * frac, 4.0 * s)), Color(AMBER, (0.75 + 0.25 * breath()) * a))
	draw_rect(Rect2(Vector2(x + inner * frac, y + 100.0 * s), Vector2(inner * (1.0 - frac), 4.0 * s)), Color(1, 1, 1, 0.1 * a))
	var cuts := PackedVector2Array()
	for i in range(1, total):
		var cx: float = x + inner * i / total
		cuts.append(Vector2(cx, y + 100.0 * s))
		cuts.append(Vector2(cx, y + 104.0 * s))
	draw_multiline(cuts, Color(0.055, 0.055, 0.065), 1.0)
	draw_line(Vector2(x, y + 128.0 * s), Vector2(x + inner, y + 128.0 * s), Color(1, 1, 1, 0.08 * a), 1.0)
	# The selected star eases in whenever the selection changes.
	if shown != "":
		draw_detail(x, y + (1.0 - cubic_out(sel_anim)) * 12.0 * s, inner, cubic_out(sel_anim) * a, s)
	draw_branches(x, box.end.y - 318.0 * s, inner, a, s)
	var record: String = game.words("通关 %d 次 · 末日等级已解锁 %d", "%d victories · doom unlocked to %d") % [ui.meta.victories, ui.meta.doom_unlocked]
	draw_string(font, Vector2(x, box.end.y - 22.0 * s), record, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.38 * a))

func draw_branches(x: float, y: float, inner: float, a: float, s: float) -> void:
	# One row per constellation: glyph, name, a pip per star (keystone included), the
	# supernova's level and the count; a finished constellation glows.
	var font: Font = game.font
	draw_line(Vector2(x, y), Vector2(x + inner, y), Color(1, 1, 1, 0.08 * a), 1.0)
	var row: int = 0
	var list: Array = BRANCHES.duplicate()
	if Protocol.ROGUELITE:
		list.insert(2, "p")
	for b in list:
		var ids: Array = branch_stars.get(b, [])
		var nova: String = str(branch_nova.get(b, ""))
		var lit: int = 0
		for id in ids:
			if id in ui.meta.nodes and not arriving.has(id):
				lit += 1
		var cy: float = y + (26.0 + row * 29.0) * s
		var hot: float = float(branch_flash.get(b, 0.0))
		var full: bool = lit == ids.size()
		var tone: Color = AMBER if lit > 0 else Color(1, 1, 1, 0.4)
		icon(b, Vector2(x + 10.0 * s, cy - 5.0 * s), 11.0 * s, Color(tone, tone.a * a))
		draw_string(font, Vector2(x + 30.0 * s, cy), branch_name(b), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(AMBER if full else Color(1, 1, 1), (0.95 if full else (0.85 if lit > 0 else 0.45)) * a))
		var pip_x: float = x + 92.0 * s
		var step_x: float = minf(14.0, 196.0 / maxf(1.0, ids.size())) * s
		for i in range(ids.size()):
			var p := Vector2(pip_x + i * step_x, cy - 5.0 * s)
			if i < lit:
				draw_circle(p, 3.4 * s * (1.0 + 0.6 * hot), Color(AMBER.lerp(Color.WHITE, hot), a))
			else:
				draw_circle(p, 2.4 * s, Color(1, 1, 1, 0.16 * a))
		var tail: String = "%d/%d" % [lit, ids.size()]
		if nova != "" and ui.meta.level(nova) > 0:
			tail = "✦%d  " % ui.meta.level(nova) + tail
		var cw: float = font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s)).x
		draw_string(font, Vector2(x + inner - cw, cy), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s), Color(AMBER, a) if full else Color(1, 1, 1, 0.45 * a))
		row += 1

func draw_detail(x: float, y: float, inner: float, e: float, s: float) -> void:
	var font: Font = game.font
	var spec: Dictionary = Protocol.NODES[shown]
	var st: int = 3 if shown == "core" else state(shown)
	var tag: String = branch_name(branch(shown)) + ("  ·  " + NUMERAL[tier(shown)] if shown != "core" else "")
	if shown != "core" and is_key(shown):
		tag += "  ·  " + game.words("主星", "KEYSTONE")
	elif shown != "core" and is_nova(shown):
		tag += "  ·  " + game.words("超新星 Lv.%d", "SUPERNOVA Lv.%d") % ui.meta.level(shown)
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
	if shown != "core" and Protocol.BRANCH_BONUS.has(branch(shown)) and (is_key(shown) or is_nova(shown)):
		# The keystone and supernova name the constellation's completion reward.
		var done: bool = Protocol.branch_complete(ui.meta.nodes, branch(shown))
		var bonus: String = ("✓  " if done else "◇  ") + ui.t(Protocol.BRANCH_BONUS[branch(shown)].n)
		draw_string(font, Vector2(x, row - 6.0 * s), bonus, HORIZONTAL_ALIGNMENT_LEFT, inner, int(13 * s), Color(AMBER, 0.85 * e) if done else Color(1, 1, 1, 0.5 * e))
		row += 22.0 * s
	var status: String
	match st:
		3: status = game.words("已点亮", "Lit")
		2: status = game.words("激活星图节点 · 消耗 %d 余晖", "Click to light · %d afterglow") % ui.meta.cost(shown)
		1: status = game.words("需要 %d 余晖", "Needs %d afterglow") % ui.meta.cost(shown)
		_: status = game.words("请先点亮相邻星点", "Light a connected star first")
	var ink: Color = [Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.6), AMBER, Color(INK, 0.9)][st]
	ink.a *= e
	draw_string(font, Vector2(x, row), status, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), ink)
	var bar := Rect2(Vector2(x, row + 14.0 * s), Vector2(inner, 5.0 * s))
	if st in [1, 2]:
		var have: float = clampf(shown_glow / maxf(1.0, float(ui.meta.cost(shown))), 0.0, 1.0)
		draw_rect(bar, Color(1, 1, 1, 0.08 * e))
		draw_rect(Rect2(bar.position, Vector2(inner * have, bar.size.y)), Color(AMBER, (0.55 + 0.35 * (breath() if st == 2 else 0.0)) * e))
	elif st == 3:
		draw_rect(bar, Color(AMBER, 0.25 * e))
	if deny.has(shown):
		var t: float = float(deny[shown])
		draw_rect(Rect2(Vector2(x - 8.0 * s, row - 20.0 * s), Vector2(inner + 16.0 * s, 44.0 * s)), Color(1, 1, 1, 0.3 * maxf(0.0, 1.0 - t * 2.0)), false, 1.0)

# --- additive light layer ---

func draw_fx() -> void:
	var s: float = wk()
	var lit_frac: float = clampf(float(ui.meta.nodes.size()) / float(shown_ids.size()), 0.0, 1.0)
	var core_a: float = appear("core")
	var c: Vector2 = atm(Vector2.ZERO)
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
	var wave: float = pulse * 640.0
	if pulse < 1.4:
		fx.draw_arc(c, wave * s, 0.0, TAU, 120, Color(AMBER, 0.05 * (1.0 - pulse / 1.4)), 2.0 * s, true)
	for e in edges:
		if edge_state(e) != 3 or appear(e.b) < 1.0:
			continue
		var pts: PackedVector2Array = e.pts
		if not on_screen(atm(pts[pts.size() / 2]), 160.0):
			continue
		# Steady current: two motes flow outward along each lit path (close up only).
		for m in range(2 if s >= 0.6 else 0):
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
		if not on_screen(p, 90.0):
			continue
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
	for id in shown_ids:
		# Supernovas burn hotter with each level.
		if is_nova(id) and ui.meta.level(id) > 0 and appear(id) > 0.0:
			glow_at(atm(node_base(id)), (40.0 + 6.0 * minf(10.0, ui.meta.level(id))) * s, Color(AMBER, 0.25))

func glow_at(p: Vector2, r: float, color: Color) -> void:
	fx.draw_texture_rect(glow, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, color)

func sample(pts: PackedVector2Array, u: float) -> Vector2:
	var f: float = clampf(u, 0.0, 1.0) * (pts.size() - 1)
	var i: int = mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)
