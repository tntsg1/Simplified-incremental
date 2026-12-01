extends Control
# The Defense Circuit (tech tree) - replaces the upgrade shop. A command core powers seven
# trunk chips (the numeric upgrades, bought ×1/×10/max); each trunk powers a run of mechanic
# chips (protocol cards); reaction chips take power from two or three runs.
# Three layouts share the data, the panel and the purchase flow (Tab or the header tabs):
#   wafer - a round silicon wafer, one sector per trunk, reactions between sectors;
#   board - a motherboard in perspective, chips as raised blocks on curving copper rails;
#   hive  - hexagonal cells, adjacency is the connection, cells turn toward the cursor.
# The board is drawn flat into a viewport and shown as a plane tilted in 3D
# (assets/tech_tilt.gdshader); the cursor tilts it, bulges it like a lens and lights it
# like a probe lamp. Buying sends a surge from the core that bursts into the chip.
# Data: tech_tree_data.gd.

const Data = preload("res://scripts/tech_tree_data.gd")
const CircuitGuide = preload("res://scripts/circuit_guide.gd")
const Protocol = preload("res://scripts/protocol.gd")
const Catalog = preload("res://scripts/catalog.gd")
const DoctrineView = preload("res://scripts/doctrine_view.gd")

# TODO 438: the upgrades have two pages — the Defense Circuit and the Main Protocol — switched by the
# two titles at the top (or keys 1 / 2). No more separate protocol window.
class TabStrip extends Control:
	var tree: Control
	var rects: Array = []
	var hover: String = ""
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func labels() -> Array:
		var g = tree.game
		return [["circuit", g.words("防线电路", "DEFENSE CIRCUIT"), "1"], ["protocol", g.words("主协议", "MAIN PROTOCOL"), "2"]]
	func _process(_d: float) -> void:
		position = Vector2(36, 34)
		size = Vector2(560, 56)
		hover = ""
		var m: Vector2 = get_local_mouse_position()
		for r in rects:
			if Rect2(r[0]).has_point(m):
				hover = str(r[1])
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "":
			tree.show_page(hover)
			accept_event()
	func _draw() -> void:
		var font: Font = tree.game.font
		var a: float = clampf(tree.intro / .5, 0.0, 1.0) * tree.chrome_a if tree.page == "circuit" else 1.0
		rects.clear()
		var x: float = 4.0
		for l in labels():
			var on: bool = tree.page == str(l[0])
			var fs: int = 34 if on else 22
			var w: float = font.get_string_size(str(l[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var y: float = 38.0
			var col: Color = Color("eeeeea") if on else Color(1, 1, 1, .45 + (.35 if hover == str(l[0]) else 0.0))
			draw_string(font, Vector2(x, y), str(l[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, col.a * a))
			draw_string(font, Vector2(x + w + 6.0, y), "[" + str(l[2]) + "]", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, .35 * a))
			if on:
				draw_line(Vector2(x, y + 9.0), Vector2(x + w, y + 9.0), Color("ffc94d", .85 * a), 1.6, true)
			rects.append([Rect2(x - 4.0, 0.0, w + 34.0, 52.0), str(l[0])])
			x += w + 54.0
const TILT_SHADER = preload("res://assets/tech_tilt.gdshader")
const BASE := Vector2(1600, 900)
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const COPPER := Color(0.30, 0.27, 0.22)
const BOARD := Rect2(36, 96, 1072, 772)
const PANEL := Rect2(1132, 96, 432, 772)
const LAYOUTS: Array[String] = ["ladder", "wafer", "board", "hive"]
const LAYOUT_NAMES := {"ladder": ["阶梯", "Ladder"], "wafer": ["晶圆", "Wafer"], "board": ["立体主板", "Board"], "hive": ["蜂窝阵列", "Hive"]}
# Per layout: plane pitch (radians), camera distance, cursor tilt range, lens and lamp.
const VIEW := {
	"ladder": {"pitch": .14, "dist": 2600.0, "tilt": Vector2(.06, .05), "lens": .2, "light": .7},
	"wafer": {"pitch": .58, "dist": 1900.0, "tilt": Vector2(.13, .09), "lens": .8, "light": 1.0},
	"board": {"pitch": .62, "dist": 1500.0, "tilt": Vector2(.17, .07), "lens": 0.0, "light": .6},
	"hive": {"pitch": .16, "dist": 2400.0, "tilt": Vector2(.08, .06), "lens": .3, "light": .75},
}
# Sector order around the wafer and the board, clockwise from the top: the four trunks that
# feed reactions (area, pierce, targets, crit) sit together.
const SECTORS: Array[String] = ["damage", "reload", "turrets", "area", "pierce", "targets", "crit", Data.MACHINES, Data.BODIES]
const PERIPHERALS: Array[String] = ["deploy", "auto", "war_bonds", "bulk_order"]
const HEX_R := 47.0
const HEX_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
# Each branch of the circuit wears its own glyph and tint, so a chip says what it is for.
const BRANCH_TINT := {"damage": Color("ff9d4d"), "reload": Color("6fd3ff"), "crit": Color("b99bff"), "area": Color("ff6f5a"), "pierce": Color("ffc94d"), "targets": Color("9fe8ff"), "turrets": Color("9be07a"), "react": Color("f2f2f2"), "deploy": Color("ffc94d"), "auto": Color("ffc94d"), "econ": Color("e8d27a"), "core": Color("ffc94d"), "machines": Color("e8b48a"), "bodies": Color("8fd0ff")}
const CHAMFER := 9.0
const PICK_SLACK := 14.0  # screen px around a chip that still pick it
const DASH_GAP := 24.0
const CAM_MIN := 1.0
const CAM_MAX := 2.4
const CAM_DEFAULT := 1.7   # the camera always looks through a zoom, centred on the cursor
const RED := Color("ff5a4a")
const CLOSE_ZOOM := 3.1    # clicking a chip cuts to a centred close-up at least this close
# The close-up's size on screen (board units -> screen px), whatever the board's fit: a branch added
# to the circuit makes the whole board fit smaller, and the chip in close-up must not shrink with it.
const CLOSE_SCALE := 2.55
const BACK_SCALE := .6     # right click out of a close-up: this much of the close-up's zoom
# Each layout's whole-board fit before the machines' branch: the cursor pans the camera at the speed
# it had then (measured with the branch taken out).
const PAN_FIT := {"ladder": .55, "wafer": .819, "board": .668, "hive": .780}
static var last_layout: String = "ladder"  # TODO 388: the ladder is the default view
static var last_zoom: float = CAM_DEFAULT
static var board_font: Font
static var board_font_source: Font
# Finished layouts by name: laying out the board costs ~60 ms and never depends on the run (TODO 346).
static var layout_cache: Dictionary = {}
var guide: Control  # the one-time three-step guide (TODO 349)
var guide_wait: float = -1.0  # seconds until it comes up, once the board has opened
const CACHED := ["rects", "paths", "segs", "seg_len", "sector_of", "chain_of", "cells", "cell_ids", "order", "core_c", "core_r", "reach", "hive_bg", "deco_lines", "deco_vias", "deco_marks", "canvas", "rung_y", "ladder_x"]

var game: Control
var sim: RefCounted
var layout_name: String = "wafer"
var view: SubViewport
var cv: Node2D                 # the board canvas inside the viewport
var gl: Node2D                 # additive light over it
var screen: TextureRect        # the viewport shown as a tilted plane
var overlay: Control           # flat screen-space light (board holograms)
var tilt_mat: ShaderMaterial
var canvas := Vector2(1000, 1000)
var q: float = 1.0             # viewport pixels per canvas unit
var zoom: float = 1.0
var offset := Vector2.ZERO
var rot := Basis.IDENTITY
var tilt := Vector2.ZERO       # eased cursor tilt, -1..1
var mouse_c := Vector2(-9999, -9999)  # cursor on the canvas
var lamp := Vector2(-9999, -9999)     # eased lamp position
var lamp_a: float = 0.0
var cam_zoom: float = 1.0      # eased camera zoom (1 = the whole board)
var cam_goal: float = CAM_DEFAULT
var anchor := Vector2(-1, -1)  # eased cursor (base px): the camera magnifies around it
var key_anchor := Vector2(-1, -1)  # arrow keys park the camera here until the mouse moves
var cam_shift := Vector2.ZERO
var view_k: float = 1.0        # display zoom this frame (fit x opening x camera)
var res_zoom: float = 0.0      # camera zoom the viewport resolution is sized for
var close_id: String = ""      # chip in close-up ("" = surveying with the cursor)
var close_u: float = 0.0       # eased 0..1 into the close-up
var close_t: float = 0.0       # seconds in the current close-up
var close_shift := Vector2.ZERO
var punch: float = 0.0         # a purchase in close-up kicks the camera in a touch
var track: String = ""         # chip the tracking HUD is locked on
var track_t: float = 9.0       # seconds since that lock
var shown_t: float = 0.0       # seconds the dossier has shown its chip (decrypt, typewriter)
var map_dots: Array = []       # minimap: [id, overview position]
var fit_box := Rect2()         # the whole board at rest, base px
var last_mouse := Vector2(-1, -1)
var mouse_override := Vector2(-1, -1)  # tests point here instead of the real cursor
var buttons: Dictionary = {}
var rects: Dictionary = {}     # id -> Rect2 on the canvas
var paths: Dictionary = {}     # id -> PackedVector2Array from the core to the chip
var segs: Dictionary = {}      # id -> Array of PackedVector2Array: the traces that feed this chip
var seg_len: Dictionary = {}
var order: Array[String] = []
var core_c := Vector2.ZERO
var core_r: float = 60.0
var reach: float = 500.0       # farthest chip from the core (boot timing)
var sector_of: Dictionary = {} # trunk key -> angle
var chain_of: Dictionary = {}  # trunk key -> [trunk id, chip ids...]
var cells: Dictionary = {}     # hive: id -> Vector2i
var cell_ids: Dictionary = {}  # hive: Vector2i -> id
var hive_bg := PackedVector2Array()
var deco_lines := PackedVector2Array()
var deco_vias := PackedVector2Array()
var deco_marks: Array = []
var glow_tex: GradientTexture2D
var styles: Dictionary = {}
var cfont: Font  # board text: a distance-field copy of the game font, crisp at any camera zoom
var panel_box: StyleBoxFlat = box(Color(.035, .035, .035, .96), Color(1, 1, 1, .09), 0, Color(0, 0, 0, 0), 14)
var clock: float = 0.0
var intro: float = 0.0
var closing: float = -1.0
var hover: String = ""
var selected: String = "T:damage"
var count: int = 1
var pulses: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var shocks: Array[Dictionary] = []
# TODO 370: what was bought this visit (the field plays a power-up on the guns when the circuit
# closes) and the "+N levels" that rise off a trunk chip as it lights.
var bought: Dictionary = {}
var floaters: Array[Dictionary] = []
var ripples: Array[Dictionary] = []
var flips: Dictionary = {}     # hive: id -> clock when its cell starts turning over
var flash: Dictionary = {}
var deny: Dictionary = {}
var pending: Dictionary = {}
var lift: Dictionary = {}
var charge: Dictionary = {}
var bump: Dictionary = {}
var shown: String = "T:damage"
var panel_t: float = 0.0
var wallet: float = -1.0
var spawn_clock: float = 0.0
var kick: float = 0.0
var rng := RandomNumberGenerator.new()
var emerge: float = 1.0        # 0..1 the board growing out of the battlefield's core (below 0: waiting)
var emerge_pt := Vector2(-1, -1)  # the core on screen the board grows from and folds back into
var retreating: bool = false
var chrome_a: float = 1.0      # header and panel opacity while the board grows or folds

var page: String = "circuit"   # TODO 438: "circuit" or "protocol"
var doctrine: Control = null
var tabs: Control = null

func raise_tabs() -> void:
	if is_instance_valid(tabs) and tabs.get_parent() == self:
		move_child(tabs, get_child_count() - 1)

func show_page(p: String) -> void:
	if p == page or (p == "protocol" and not Civ.protocol_open(sim)):
		return
	page = p
	if p == "protocol" and is_instance_valid(guide):
		# The circuit guide is about the circuit: put it off until the player comes back to that page.
		guide.queue_free()
		guide = null
		guide_wait = .4
	if p == "protocol":
		doctrine = DoctrineView.new()
		doctrine.embedded = true
		add_child(doctrine)
		doctrine.setup(game)
	elif is_instance_valid(doctrine):
		doctrine.queue_free()
		doctrine = null
	raise_tabs()
	game.audio.ui("ui_click")
	queue_redraw()

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	if Civ.protocol_open(sim):
		tabs = TabStrip.new()
		tabs.tree = self
		tabs.z_index = 10
		add_child(tabs)
		call_deferred("raise_tabs")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	# One distance-field copy for every opening: a fresh copy re-rasterises every glyph (TODO 346).
	if board_font == null or board_font_source != game.font:
		board_font_source = game.font
		board_font = game.font.duplicate()
		board_font.set("multichannel_signed_distance_field", true)
	cfont = board_font
	view = SubViewport.new()
	view.transparent_bg = true
	view.disable_3d = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(view)
	cv = Node2D.new()
	view.add_child(cv)
	cv.draw.connect(draw_canvas)
	gl = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gl.material = add
	view.add_child(gl)
	gl.draw.connect(draw_fx)
	screen = TextureRect.new()
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.texture = view.get_texture()
	tilt_mat = ShaderMaterial.new()
	tilt_mat.shader = TILT_SHADER
	screen.material = tilt_mat
	add_child(screen)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(draw_overlay)
	for pair in [[1, "×1"], [10, "×10"], [1000, game.words("最多", "MAX")]]:
		var n: int = pair[0]
		var b: Button = game.button(str(pair[1]), func(): count = n; game.audio.ui("ui_click"))
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		buttons["count%d" % n] = b
	for lay in LAYOUTS:
		var words: Array = LAYOUT_NAMES[lay]
		var tab: Button = game.button(game.words(str(words[0]), str(words[1])), func(): switch_layout(lay))
		tab.focus_mode = Control.FOCUS_NONE
		tab.visible = false  # TODO 440: the layout switch is gone from view (user 11-29)
		add_child(tab)
		buttons["layout_" + lay] = tab
	# TODO 388: the trunks can buy their own levels (the big upgrades are always bought by hand).
	var auto: Button = game.button(auto_label(), func():
		game.auto_trunks = not game.auto_trunks
		buttons.auto.text = auto_label()
		game.persist_preferences()
		game.audio.ui("ui_click"))
	auto.focus_mode = Control.FOCUS_NONE
	add_child(auto)
	buttons.auto = auto
	# TODO 399: the civilization network opens from here too (the circuit folds away first).
	var net: Button = game.button(game.words("文明网络 >", "Network >"), func():
		game.close_modal()
		game.get_tree().create_timer(.7).timeout.connect(game.open_civ_view))
	net.focus_mode = Control.FOCUS_NONE
	add_child(net)
	buttons.net = net
	var doc: Button = game.button(game.words("主协议 >", "Protocol >"), func():
		game.close_modal()
		game.get_tree().create_timer(.7).timeout.connect(game.open_doctrine_view))
	doc.focus_mode = Control.FOCUS_NONE
	add_child(doc)
	buttons.doc = doc
	var buy: Button = game.button(game.words("接通", "POWER UP"), func(): try_buy(shown), true)
	buy.focus_mode = Control.FOCUS_NONE
	add_child(buy)
	buttons.buy = buy
	var back: Button = game.button(game.words("返回战斗  [U]", "Back  [U]"), func(): game.close_modal())
	back.focus_mode = Control.FOCUS_NONE
	add_child(back)
	buttons.back = back
	build(last_layout if last_layout in LAYOUTS else "ladder")
	resized.connect(arrange)
	arrange()
	wallet = sim.money
	if game.tutorials_on and not "circuit" in game.tutorials_seen:
		guide_wait = 1.3
	if not motion():
		intro = 3.0
		panel_t = 1.0


func auto_label() -> String:
	return game.words("自动升级（先子节点后主干）：开", "Auto upgrade (chips first): on") if game.auto_trunks else game.words("自动升级（先子节点后主干）：关", "Auto upgrade (chips first): off")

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

# --- layouts ---

func switch_layout(lay: String) -> void:
	if lay == layout_name or not lay in LAYOUTS:
		return
	game.audio.ui("ui_click")
	cam_zoom = 1.0
	close_id = ""
	close_u = 0.0
	build(lay)
	arrange()
	intro = minf(intro, .35) if motion() else 3.0

func build(lay: String) -> void:
	layout_name = lay
	last_layout = lay
	for dict in [rects, paths, segs, seg_len, sector_of, chain_of, cells, cell_ids, lift, flash, charge, flips]:
		dict.clear()
	order.clear()
	pulses.clear()
	sparks.clear()
	shocks.clear()
	ripples.clear()
	hive_bg = PackedVector2Array()
	deco_lines = PackedVector2Array()
	deco_vias = PackedVector2Array()
	deco_marks = []
	rng.seed = 5427620
	var radius: int = 3 if lay == "wafer" else (7 if lay == "board" else 0)
	styles = {
		"dim": box(Color(.055, .055, .055, .92), Color(1, 1, 1, .1), 0, Color(0, 0, 0, 0), radius),
		"open": box(Color(.085, .085, .08, .95), Color(INK, .5), 0, Color(0, 0, 0, 0), radius),
		"lit": box(Color(.12, .1, .065, .97), Color(AMBER, .85), 0, Color(0, 0, 0, 0), radius),
	}
	if lay == "ladder":
		cam_goal = 1.4  # the ladder reads at this magnification; what is below comes up under the cursor
	if layout_cache.has(lay):
		var saved: Dictionary = layout_cache[lay]
		for key in CACHED:
			var v: Variant = saved[key]
			if key == "order":
				order.assign(v)
			else:
				set(key, v.duplicate(true) if (v is Dictionary or v is Array) else v)
		fit()
		return
	match lay:
		"wafer":
			layout_polar(Vector2(1.0, 1.0), 122.0, 178.0, Vector2(104, 46), Vector2(78, 40), 21.0, 0.0, Vector2(78, 26))
		"board":
			layout_polar(Vector2(1.3, .95), 150.0, 212.0, Vector2(118, 54), Vector2(94, 46), 25.0, .38, Vector2(96, 32))
		"hive":
			layout_hive()
		"ladder":
			layout_ladder()
	reach = 1.0
	for id in order:
		reach = maxf(reach, Rect2(rects[id]).get_center().distance_to(core_c))
	decorate()
	var snapshot: Dictionary = {}
	for key in CACHED:
		var v: Variant = get(key)
		snapshot[key] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	layout_cache[lay] = snapshot
	fit()

func node_center(id: String) -> Vector2:
	return Rect2(rects[id]).get_center()

func place(id: String, c: Vector2, s: Vector2) -> void:
	rects[id] = Rect2(c - s * .5, s)

func ellipse(a: float, r: float, aspect: Vector2) -> Vector2:
	return Vector2(cos(a) * aspect.x, sin(a) * aspect.y) * r

func chain_step(dir: Vector2, s: Vector2, lane: float) -> float:
	# The smallest radial step at which zig-zagging chips (alternate sides of the spoke by
	# `lane`) clear both their neighbour and the next chip on their own side.
	var perp: Vector2 = dir.orthogonal()
	var step: float = 24.0
	while step < 400.0:
		var a := Rect2(-s * .5, s).grow(6)
		var b := Rect2(dir * step + perp * lane * 2.0 - s * .5, s)
		var c := Rect2(dir * step * 2.0 - s * .5, s)
		if not a.intersects(b) and not a.intersects(c):
			return step
		step += 2.0
	return step

func layout_polar(aspect: Vector2, r_trunk: float, r_first: float, trunk_size: Vector2, chip_size: Vector2, lane: float, twist: float, pad_size: Vector2) -> void:
	# Wafer and board: one spoke per trunk around the core; chips zig-zag outward along it
	# (alternate sides by `lane`, spaced just far enough to clear each other).
	core_c = Vector2.ZERO
	core_r = 62.0 if layout_name == "wafer" else 80.0
	place("core", core_c, Vector2(core_r, core_r) * 2.0 if layout_name == "wafer" else Vector2(176, 116))
	var n: int = SECTORS.size()
	var spoke_end: Dictionary = {}
	for i in range(n):
		var key: String = SECTORS[i]
		var row: Dictionary = {}
		for r in Data.ROWS:
			if str(r.trunk) == key:
				row = r
		var a: float = -PI * .5 + i * TAU / n
		sector_of[key] = a
		var tid: String = "T:" + key
		place(tid, ellipse(a, r_trunk, aspect), trunk_size)
		order.append(tid)
		var chain: Array[String] = [tid]
		var dir: Vector2 = ellipse(a, 1.0, aspect).normalized()
		# Each spoke picks the zig-zag width that packs its chips tightest.
		var step: float = INF
		var side_w: float = 0.0
		for w2 in range(0, int(lane * 2.0) + 1, 2):
			var st2: float = chain_step(dir, chip_size, float(w2)) + w2 * .15
			if st2 < step:
				step = st2
				side_w = float(w2)
		step -= side_w * .15
		var first: float = ellipse(a, r_first, aspect).length()
		var c := Vector2.ZERO
		for s in range(row.chips.size()):
			var id: String = str(row.chips[s][0])
			var bend: Vector2 = ellipse(a + twist * float(s) / 5.0, 1.0, aspect).normalized()
			var side: float = side_w * (1.0 if s % 2 == 0 else -1.0)
			c = bend * (first + s * step) + bend.orthogonal() * side
			place(id, c, chip_size)
			order.append(id)
			chain.append(id)
		spoke_end[key] = c.length() + step * 1.4
		chain_of[key] = chain
	# Peripherals ring the core between spokes, opposite the reaction cluster.
	var slots: Array = [6, 0, 1, 2]
	for j in range(PERIPHERALS.size()):
		var a2: float = -PI * .5 + (int(slots[j]) + .5) * TAU / n
		place(PERIPHERALS[j], ellipse(a2, r_trunk * .78, aspect), pad_size)
		order.append(PERIPHERALS[j])
	# Reactions sit on the seam between the sectors that feed them.
	var spots := {"magma_core": ["area", "pierce", .62], "thermal_shock": ["pierce", "targets", .55], "catalyst": ["pierce", "targets", .86], "superconductor": ["targets", "crit", .62], "overload_core": ["targets", "", 0.0]}
	var reach_r: float = 0.0
	for key in spoke_end:
		reach_r = maxf(reach_r, float(spoke_end[key]))
	for b in Data.BRIDGES:
		var spot: Array = spots[str(b.id)]
		var a3: float = float(sector_of[spot[0]])
		var rr: float
		if str(spot[1]) == "":
			rr = float(spoke_end[spot[0]])
		else:
			a3 = lerp_angle(a3, float(sector_of[spot[1]]), .5)
			rr = reach_r * float(spot[2])
		place(str(b.id), ellipse(a3, 1.0, aspect).normalized() * rr, chip_size * Vector2(1.06, 1.0))
		order.append(str(b.id))
	relax()
	shift_to_canvas(50.0)
	# Traces: smooth runs down each spoke; reactions curve in from each parent.
	for key in chain_of:
		var chain2: Array = chain_of[key]
		var pts: Array[Vector2] = [core_c]
		for id in chain2:
			pts.append(node_center(str(id)))
		var prev: String = "core"
		for i in range(chain2.size()):
			var id2: String = str(chain2[i])
			var p0: Vector2 = pts[i - 1] if i > 0 else core_c - (pts[1] - core_c)
			var p3: Vector2 = pts[i + 2] if i + 2 < pts.size() else pts[i + 1] * 2.0 - pts[i]
			var trace: PackedVector2Array = trim(catmull(p0, pts[i], pts[i + 1], p3, 14), prev, id2)
			feed(id2, [trace], false)
			var p := PackedVector2Array(paths.get(prev, PackedVector2Array()))
			p.append_array(trace)
			paths[id2] = p
			prev = id2
	for id in PERIPHERALS:
		var trace2: PackedVector2Array = trim(PackedVector2Array([core_c, node_center(id)]), "core", id)
		feed(id, [trace2], false)
		paths[id] = trace2
	for b in Data.BRIDGES:
		var bc: Vector2 = node_center(str(b.id))
		var traces: Array = []
		for parent in Data.shown_parents(b):
			var pc2: Vector2 = node_center(str(parent))
			var mid: Vector2 = (pc2 + bc) * .5
			var bulge: Vector2 = core_c + (mid - core_c).normalized() * (mid.distance_to(core_c) + 26.0)
			traces.append(trim(quad_curve(pc2, bulge, bc, 18), str(parent), str(b.id)))
		feed(str(b.id), traces, false)
		var p3b := PackedVector2Array(paths[str(Data.shown_parents(b)[0])])
		p3b.append_array(traces[0])
		paths[str(b.id)] = p3b

func relax() -> void:
	# Push overlapping chips apart (the core stays put) until the board reads cleanly.
	var ids: Array = rects.keys()
	for it in range(60):
		var moved: bool = false
		for i in range(ids.size()):
			for j in range(i + 1, ids.size()):
				var a: String = ids[i]
				var b: String = ids[j]
				var ra: Rect2 = Rect2(rects[a]).grow(5)
				var rb: Rect2 = Rect2(rects[b]).grow(5)
				if not ra.intersects(rb):
					continue
				var ox: float = minf(ra.end.x, rb.end.x) - maxf(ra.position.x, rb.position.x)
				var oy: float = minf(ra.end.y, rb.end.y) - maxf(ra.position.y, rb.position.y)
				var d: Vector2 = rb.get_center() - ra.get_center()
				var push: Vector2 = Vector2(signf(d.x) if d.x != 0.0 else 1.0, 0.0) * ox if ox < oy else Vector2(0.0, signf(d.y) if d.y != 0.0 else 1.0) * oy
				var wa: float = 0.0 if a == "core" else (.5 if b != "core" else 1.0)
				var wb: float = 0.0 if b == "core" else (.5 if a != "core" else 1.0)
				rects[a] = Rect2(rects[a].position - push * wa * .55, rects[a].size)
				rects[b] = Rect2(rects[b].position + push * wb * .55, rects[b].size)
				moved = true
		if not moved:
			break

func shift_to_canvas(margin: float) -> void:
	var box2: Rect2 = Rect2(rects["core"])
	for id in rects:
		box2 = box2.merge(rects[id])
	if layout_name == "wafer":
		# A round wafer: square canvas around the core, radius to the farthest corner.
		var far: float = 0.0
		for id in rects:
			var r: Rect2 = rects[id]
			for corner in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
				far = maxf(far, corner.distance_to(core_c))
		core_r = 64.0
		box2 = Rect2(core_c - Vector2.ONE * (far + 34.0), Vector2.ONE * (far + 34.0) * 2.0)
		margin = 8.0
	var shift: Vector2 = -box2.position + Vector2.ONE * margin
	for id in rects:
		rects[id] = Rect2(rects[id].position + shift, rects[id].size)
	core_c += shift
	canvas = box2.size + Vector2.ONE * margin * 2.0

# --- the ladder (TODO 388) ---
# The default view: one spine up from the core with a step per chapter; on each step the chapter's
# two big upgrades, left and right. Combos sit outside the steps they join, fed by a trace from
# each. The numeric trunks stand in a column on the right with what is left of their old chips;
# machines, bodies, economy and reactions on the left. Chapters still to come show as locked steps.
const RUNG := 176.0
const RUNG_LOCKED := 58.0
const BIG_SIZE := Vector2(430, 138)
const BIG_X := 270.0
const COMBO_SIZE := Vector2(300, 108)
const COMBO_X := 680.0
const BELOW_X := 150.0     # under the core: the trunk column starts here (mirrored: the left one ends)
const SMALL := Vector2(76, 32)
const SMALL_STEP := Vector2(82, 38)
const LADDER_COMBO_SPOT := {"combo_twin": [-1, 1.5], "combo_storm": [-1, 2.75], "combo_blast": [1, 2.0]}
var rung_y: Dictionary = {}   # chapter (1..10) -> y of its step
var ladder_x: float = 0.0     # the spine's x on the canvas

func ladder_side(id: String) -> int:
	# Which side of the spine a big upgrade stands on: the first of its chapter left, the second right.
	var ch: int = int(Protocol.CARDS[id].get("ch", 1))
	var mates: Array = Data.BIG.filter(func(b): return int(Protocol.CARDS[b].get("ch", 1)) == ch)
	return -1 if mates.find(id) == 0 else 1

func ladder_built() -> int:
	var built: int = 0
	for big in Data.BIG:
		built = maxi(built, int(Protocol.CARDS[big].get("ch", 1)))
	return built

func layout_ladder() -> void:
	core_c = Vector2.ZERO
	core_r = 58.0
	place("core", core_c, Vector2(core_r, core_r) * 2.0)
	rung_y.clear()
	var y: float = -core_r - 70.0
	var built: int = ladder_built()
	for ch in range(1, 11):
		rung_y[ch] = y
		if ch <= built:
			y -= RUNG if ch < built else RUNG_LOCKED + 40.0
	# The big upgrades, fed off the spine at their step.
	for big in Data.BIG:
		var ch2: int = int(Protocol.CARDS[big].get("ch", 1))
		var side: int = ladder_side(big)
		var c := Vector2(BIG_X * side, float(rung_y[ch2]))
		place(big, c, BIG_SIZE)
		order.append(big)
		var spine_pt := Vector2(18.0 * side, c.y)
		var trace := PackedVector2Array([spine_pt, Vector2(c.x - BIG_SIZE.x * .5 * side, c.y)])
		feed(big, [trace], false)
		paths[big] = PackedVector2Array([core_c, Vector2(0.0, c.y), trace[1]])
	# Combos outside the steps they join.
	for cmb in Data.COMBOS:
		var id: String = str(cmb.id)
		var spot: Array = LADDER_COMBO_SPOT.get(id, [1, 2.0])
		var side2: int = int(spot[0])
		var lo: int = int(floor(float(spot[1])))
		var cy: float = lerpf(float(rung_y[lo]), float(rung_y[mini(lo + 1, 10)]), float(spot[1]) - lo)
		var cc := Vector2(COMBO_X * side2, cy)
		place(id, cc, COMBO_SIZE)
		order.append(id)
		var traces: Array = []
		var inner := Vector2(cc.x - COMBO_SIZE.x * .5 * side2, cc.y)
		for parent in cmb.from:
			var pr: Rect2 = rects[str(parent)]
			var pside: int = ladder_side(str(parent))
			var pts := PackedVector2Array()
			if pside == side2:
				# Same side: out from the parent's outer end, then along to the combo.
				var start := Vector2(pr.end.x if pside > 0 else pr.position.x, pr.get_center().y)
				var mid_x: float = lerpf(start.x, inner.x, .5)
				pts = PackedVector2Array([start, Vector2(mid_x, start.y), Vector2(mid_x, inner.y), inner])
			else:
				# Across the spine: up from the parent's top, over between the steps, then in.
				var start2 := Vector2(pr.get_center().x + 40.0 * side2, pr.position.y)
				var gap_y: float = pr.position.y - 14.0
				pts = PackedVector2Array([start2, Vector2(start2.x, gap_y), Vector2(inner.x + 30.0 * side2, gap_y), Vector2(inner.x + 30.0 * side2, inner.y - COMBO_SIZE.y * .5)])
			traces.append(pts)
		feed(id, traces)
		var via: PackedVector2Array = PackedVector2Array(paths[str(cmb.from[0])])
		via.append_array(traces[0])
		paths[id] = via
	# Below the core, right: the trunks off a bus down from the core, each with what is left of its old
	# chips. Below, left: machines, celestial bodies, economy and reactions. (Below rather than beside:
	# the ladder keeps the whole width, so its cards come up large.)
	var bus_x: float = BELOW_X - 30.0
	var bus_y: float = core_r + 30.0
	var ty: float = core_r + 64.0
	for key in ["damage", "reload", "crit", "area", "pierce", "targets", "turrets"]:
		var row: Dictionary = {}
		for r in Data.ROWS:
			if str(r.trunk) == key:
				row = r
		var rest: Array = row.chips.filter(func(ch3): return not str(ch3[0]) in Data.BIG)
		var lines: int = maxi(1, int(ceil(rest.size() / 2.0)))
		var block: float = maxf(56.0, lines * SMALL_STEP.y)
		var tid: String = "T:" + key
		var tc := Vector2(BELOW_X + 85.0, ty + block * .5)
		place(tid, tc, Vector2(170, 52))
		order.append(tid)
		var tr := PackedVector2Array([core_c + Vector2(0, core_r), Vector2(0.0, bus_y), Vector2(bus_x, bus_y), Vector2(bus_x, tc.y), Vector2(BELOW_X, tc.y)])
		feed(tid, [tr])
		paths[tid] = tr
		for i in range(rest.size()):
			var cid: String = str(rest[i][0])
			var sc := Vector2(BELOW_X + 192.0 + SMALL.x * .5 + (i % 2) * SMALL_STEP.x, ty + SMALL_STEP.y * .5 + (i / 2) * SMALL_STEP.y)
			place(cid, sc, SMALL)
			order.append(cid)
			var seg := PackedVector2Array([Vector2(BELOW_X + 170.0, tc.y), Vector2(BELOW_X + 180.0, tc.y), Vector2(BELOW_X + 180.0, sc.y), Vector2(sc.x - SMALL.x * .5, sc.y)]) if i % 2 == 0 else PackedVector2Array([Vector2(sc.x - SMALL.x * .5 - (SMALL_STEP.x - SMALL.x), sc.y), Vector2(sc.x - SMALL.x * .5, sc.y)])
			feed(cid, [seg])
			var cp := PackedVector2Array(paths[tid])
			cp.append(sc)
			paths[cid] = cp
		ty += block + 18.0
	# Left: machines, celestial bodies, economy and reactions, each block off a bus on that side.
	var groups: Array = []
	for r in Data.ROWS:
		if str(r.trunk) in [Data.MACHINES, Data.BODIES]:
			groups.append(["T:" + str(r.trunk), r.chips.map(func(ch4): return str(ch4[0])).filter(func(cid): return not cid in Data.BIG)])
	groups.append(["", PERIPHERALS.duplicate()])
	groups.append(["", Data.BRIDGES.map(func(b2): return str(b2.id))])
	var ly: float = core_r + 64.0
	for g in groups:
		var lead: String = str(g[0])
		var ids: Array = g[1]
		var lines2: int = maxi(1, int(ceil(ids.size() / 2.0)))
		var block2: float = maxf(56.0, lines2 * SMALL_STEP.y)
		var anchor_y: float = ly + block2 * .5
		var x_from: float = -BELOW_X
		if lead != "":
			place(lead, Vector2(-BELOW_X - 85.0, anchor_y), Vector2(170, 52))
			order.append(lead)
			var lt := PackedVector2Array([core_c + Vector2(0, core_r), Vector2(0.0, bus_y), Vector2(-bus_x, bus_y), Vector2(-bus_x, anchor_y), Vector2(-BELOW_X, anchor_y)])
			feed(lead, [lt])
			paths[lead] = lt
			x_from = -BELOW_X - 170.0
		for i in range(ids.size()):
			var cid2: String = str(ids[i])
			var sc2 := Vector2(x_from - 22.0 - SMALL.x * .5 - (i % 2) * SMALL_STEP.x, ly + SMALL_STEP.y * .5 + (i / 2) * SMALL_STEP.y)
			place(cid2, sc2, SMALL)
			order.append(cid2)
			var seg2: PackedVector2Array
			if i % 2 == 0:
				seg2 = PackedVector2Array([Vector2(x_from, anchor_y), Vector2(x_from - 10.0, anchor_y), Vector2(x_from - 10.0, sc2.y), Vector2(sc2.x + SMALL.x * .5, sc2.y)])
				if lead == "":
					seg2 = PackedVector2Array([core_c + Vector2(0, core_r), Vector2(0.0, bus_y), Vector2(-bus_x, bus_y), Vector2(-bus_x, sc2.y), Vector2(sc2.x + SMALL.x * .5, sc2.y)])
			else:
				seg2 = PackedVector2Array([Vector2(sc2.x + SMALL.x * .5 + (SMALL_STEP.x - SMALL.x), sc2.y), Vector2(sc2.x + SMALL.x * .5, sc2.y)])
			feed(cid2, [seg2])
			var cp2 := PackedVector2Array(paths.get(lead, PackedVector2Array([core_c])))
			cp2.append(sc2)
			paths[cid2] = cp2
		ly += block2 + 18.0
	# Onto the canvas; the traces, paths and steps move with the chips.
	var before: Vector2 = Rect2(rects["core"]).get_center()
	shift_to_canvas(60.0)
	var moved: Vector2 = Rect2(rects["core"]).get_center() - before
	for id2 in segs:
		var arr: Array = segs[id2]
		for i in range(arr.size()):
			var poly: PackedVector2Array = arr[i]
			for j in range(poly.size()):
				poly[j] += moved
			arr[i] = poly
	for id3 in paths:
		var pp: PackedVector2Array = paths[id3]
		for j in range(pp.size()):
			pp[j] += moved
		paths[id3] = pp
	for ch5 in rung_y.keys():
		rung_y[ch5] = float(rung_y[ch5]) + moved.y
	ladder_x = moved.x
	core_c = Rect2(rects["core"]).get_center()

func draw_ladder() -> void:
	var a: float = board_alpha()
	cv.draw_rect(Rect2(Vector2.ZERO, canvas), Color(.03, .032, .034, .9 * a))
	var dots := PackedVector2Array()
	var yy: float = 20.0
	while yy < canvas.y:
		var xx: float = 20.0
		while xx < canvas.x:
			dots.append(Vector2(xx, yy))
			dots.append(Vector2(xx + 1.4, yy))
			xx += 40.0
		yy += 40.0
	cv.draw_multiline(dots, Color(1, 1, 1, .05 * a), 1.4)
	# The spine: copper all the way up, amber as far as the highest step with something powered.
	var top_y: float = float(rung_y[10]) + 18.0
	cv.draw_line(Vector2(ladder_x, core_c.y - core_r), Vector2(ladder_x, top_y), Color(COPPER, .85 * a), 3.0, true)
	var lit_y: float = core_c.y - core_r
	for big in Data.BIG:
		if state(big) == 3:
			lit_y = minf(lit_y, float(rung_y[int(Protocol.CARDS[big].get("ch", 1))]))
	if lit_y < core_c.y - core_r:
		cv.draw_line(Vector2(ladder_x, core_c.y - core_r), Vector2(ladder_x, lit_y), Color(AMBER, .85 * a), 3.0, true)
	var built: int = ladder_built()
	for ch in range(1, built + 2):
		var ry: float = float(rung_y[mini(ch, 10)])
		var reached: bool = sim.stage + 1 >= ch
		var node := Vector2(ladder_x, ry)
		if ch > built:
			# Every chapter still to come, folded into one step.
			cv.draw_circle(node, 25.0, Color(.06, .06, .06, a))
			cv.draw_arc(node, 25.0, 0, TAU, 48, Color(INK, .35 * a), 1.6, true)
			cv.draw_string(cfont, node + Vector2(-25, 8), "…", HORIZONTAL_ALIGNMENT_CENTER, 50, 22, Color(INK, .5 * a))
			cv.draw_string(cfont, node + Vector2(40, 9), (game.words("第 %d–10 章 · 到时再开放", "Chapters %d-10 · later") % ch), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(INK, .55 * a))
			continue
		if ch == sim.stage + 1:
			# You are here: a quiet ring breathes round the step.
			var breathe: float = .5 + .5 * sin(clock * 3.0)
			cv.draw_arc(node, 32.0 + 3.0 * breathe, 0, TAU, 48, Color(AMBER, (.35 + .25 * breathe) * a), 2.0, true)
		cv.draw_circle(node, 25.0, Color(.06, .06, .06, a))
		cv.draw_arc(node, 25.0, 0, TAU, 48, Color(AMBER if reached else INK, (.9 if reached else .3) * a), 2.0, true)
		cv.draw_string(cfont, node + Vector2(-25, 9), str(ch), HORIZONTAL_ALIGNMENT_CENTER, 50, 24, Color(AMBER if reached else INK, (.95 if reached else .4) * a))
	cv.draw_string(cfont, Vector2(ladder_x - 240, float(rung_y[10]) - 56), game.words("大升级 · 每章两个", "BIG UPGRADES · TWO A CHAPTER"), HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color(AMBER, .75 * a))

	draw_traces()
	for id in order:
		if not (id in Data.BIG or not Data.combo(id).is_empty()):
			draw_chip(id)
	# What is below the core steps back while the cursor is on the ladder: the big upgrades lead.
	var below: float = core_c.y + core_r + 24.0
	if mouse_c.y < below:
		cv.draw_rect(Rect2(Vector2(0, below), Vector2(canvas.x, canvas.y - below)), Color(.02, .02, .02, .5 * a))
	cv.draw_string(cfont, Vector2(ladder_x + BELOW_X, below + 30.0), game.words("数值主干", "TRUNKS"), HORIZONTAL_ALIGNMENT_LEFT, 600, 20, Color(AMBER, .6 * a))
	cv.draw_string(cfont, Vector2(ladder_x - BELOW_X - 600, below + 30.0), game.words("机关 · 天体 · 经济 · 反应", "MACHINES · BODIES · ECONOMY · REACTIONS"), HORIZONTAL_ALIGNMENT_RIGHT, 600, 20, Color(AMBER, .6 * a))
	for id in order:
		if id in Data.BIG or not Data.combo(id).is_empty():
			draw_big(id)
	draw_core_round()

func ladder_pick() -> String:
	# The one upgrade the ladder recommends next: the cheapest that can be powered now (one you
	# can afford first). Only it pulses; any other ready card keeps a still gold edge.
	var best: String = ""
	var best_cost: float = INF
	var best_can: bool = false
	for big in Data.BIG:
		if state(big) != 2:
			continue
		var cost: float = price(big)
		var can: bool = Data.wallet(sim, big) >= cost
		if (can and not best_can) or (can == best_can and cost < best_cost):
			best = big
			best_cost = cost
			best_can = can
	return best

func draw_big(id: String) -> void:
	# A big upgrade (or a combo): name, what it does (up to two lines), and where it stands, the
	# price large in the corner. Drawn even before its chapter (dimmed), so the steps ahead show.
	var st: int = state(id)
	var b: float = boot(id) if st > 0 else board_alpha()
	if b <= 0.0:
		return
	var combo: bool = not Data.combo(id).is_empty()
	var r: Rect2 = chip_rect(id) if st > 0 else Rect2(rects[id])
	var lit: bool = st == 3
	var can_buy: bool = st == 2 and not combo
	var pick: bool = can_buy and id == ladder_pick()
	var pad: float = 18.0
	if combo and lit:
		# A combo earned: solid gold, dark ink.
		cv.draw_style_box(box(Color(AMBER, .92 * b), Color(AMBER, b), 0, Color(0, 0, 0, 0), 8), r)
	elif combo:
		# A combo still to come: a dashed outline (it is earned, not bought).
		cv.draw_rect(r, Color(.05, .05, .05, .92 * b))
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		for i in range(4):
			var a0: Vector2 = pts[i]
			var a1: Vector2 = pts[i + 1]
			var n: int = int(a0.distance_to(a1) / 12.0)
			for j in range(n):
				if j % 2 == 0:
					cv.draw_line(a0.lerp(a1, float(j) / n), a0.lerp(a1, float(j + 1) / n), Color(INK, .55 * b), 1.6)
	else:
		var fill: Color = Color(.09, .075, .045, .97 * b) if lit else (Color(.1, .095, .08, .97 * b) if can_buy else Color(.05, .05, .05, .92 * b))
		var edge: Color = Color(AMBER, .5 * b) if lit else (Color(AMBER, .95 * b) if can_buy else Color(1, 1, 1, .2 * b))
		cv.draw_style_box(box(fill, edge, 0, Color(0, 0, 0, 0), 8), r)
		if pick:
			var pulse: float = .5 + .5 * sin(clock * 4.0)
			cv.draw_rect(r.grow(5.0 + 3.0 * pulse), Color(AMBER, (.25 + .35 * pulse) * b), false, 2.0)
	var l: float = float(lift.get(id, 0.0))
	if id == selected or l > .05:
		cv.draw_rect(r.grow(4.0), Color(AMBER, .45 * l + (.85 if id == selected else 0.0)), false, 2.4)
	if lit and not combo:
		cv.draw_rect(Rect2(r.position + Vector2(5, 10), Vector2(5, r.size.y - 20)), Color(AMBER, (.65 + .3 * sin(clock * 3.0)) * b))
	var dark := Color(.07, .05, .02, b)
	var title_col: Color = dark if combo and lit else (Color(AMBER, .82 * b) if lit else Color(INK, (1.0 if can_buy else .7) * b))
	var title_size: int = 24 if combo else 32
	cv.draw_string(cfont, Vector2(r.position.x + pad, r.position.y + title_size + 6.0), title_of(id), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - pad * 2 - (104.0 if can_buy else 0.0), title_size, title_col)
	var card: Dictionary = Protocol.CARDS.get(id, {})
	var line: String = game.words(str(card.d[0]), str(card.d[1])) if not card.is_empty() else ""
	if combo:
		line = " + ".join(Data.combo(id).from.map(func(p): return title_of(str(p))))
	else:
		line = line.split(" · ")[0]
	var body_size: int = 18 if combo else 21
	var body_col: Color = Color(dark, .85 * b) if combo and lit else Color(INK, (.86 if can_buy or lit else .58) * b)
	cv.draw_multiline_string(cfont, Vector2(r.position.x + pad, r.position.y + title_size + 14.0 + body_size), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - pad * 2, body_size, 2, body_col)
	# Foot: where it stands; the price large on the right when it can be bought.
	var foot: String = ""
	var foot_col: Color = Color(INK, .6 * b)
	if combo and lit:
		foot = game.words("已点亮", "LIT")
		foot_col = dark
	elif lit:
		foot = game.words("已接通", "POWERED")
		foot_col = Color(AMBER, .85 * b)
	elif combo:
		var missing: Array = Data.combo(id).from.filter(func(p): return not Data.owned(sim, str(p))).map(func(p): return title_of(str(p)))
		foot = game.words("还差：", "Needs: ") + "、".join(missing)
		foot_col = Color(AMBER, .8 * b)
	elif st == 1:
		foot = gate_text(id)
	elif st == 0:
		foot = game.words("第 %d 章开放", "Opens in chapter %d") % int(card.get("ch", 1))
	if foot != "":
		cv.draw_string(cfont, Vector2(r.position.x + pad, r.end.y - 13), foot, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - pad * 2, 17 if combo else 19, foot_col)
	if can_buy:
		var affordable: bool = Data.wallet(sim, id) >= price(id)
		cv.draw_string(cfont, Vector2(r.position.x + pad, r.end.y - 14), cost_text(id), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - pad * 2, 28, Color(AMBER if affordable else INK, (.98 if affordable else .45) * b))
		var tag := Rect2(Vector2(r.end.x - 112, r.position.y + 12), Vector2(98, 30))
		cv.draw_rect(tag, Color(AMBER, (.95 if pick else .0) * b))
		if not pick:
			cv.draw_rect(tag, Color(AMBER, .8 * b), false, 1.4)
		cv.draw_string(cfont, tag.position + Vector2(0, 22), game.words("下一步", "NEXT") if pick else game.words("可接通", "READY"), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 19, Color(.08, .06, .02, b) if pick else Color(AMBER, b))

func layout_hive() -> void:
	# Pointy-top hex cells. The core is a seven-cell cluster; trunks and peripherals ring it;
	# each trunk grows its chips outward one cell at a time; a reaction takes the free cell
	# that touches its parents best.
	core_c = Vector2.ZERO
	core_r = HEX_R * 2.3
	place("core", core_c, Vector2(HEX_R * 4.6, HEX_R * 4.2))
	cell_ids[Vector2i.ZERO] = "core"
	for d in HEX_DIRS:
		cell_ids[d] = "core"
	var ring: Array[Vector2i] = []
	for qq in range(-2, 3):
		for rr in range(-2, 3):
			var h := Vector2i(qq, rr)
			if hex_dist(h, Vector2i.ZERO) == 2:
				ring.append(h)
	ring.sort_custom(func(a, b): return wrapf(hex_px(a).angle() + PI * .5, 0.0, TAU) < wrapf(hex_px(b).angle() + PI * .5, 0.0, TAU))
	var ring_ids: Array[String] = ["T:damage", "war_bonds", "T:reload", "deploy", "T:turrets", "auto", "T:area", "T:pierce", "T:targets", "T:crit", "bulk_order", "T:machines"]
	for i in range(ring.size()):
		if ring_ids[i] != "":
			put_cell(ring_ids[i], ring[i])
	put_cell("T:" + Data.BODIES, free_cell_near(hex_px(cells["T:" + Data.MACHINES]) * 1.5 + Vector2(0, HEX_R * 2.0)))
	var limit := Vector2(560, 400)
	for r in Data.ROWS:
		var key: String = str(r.trunk)
		var tid: String = "T:" + key
		var cur: Vector2i = cells[tid]
		var dir: Vector2 = hex_px(cur).normalized()
		sector_of[key] = dir.angle()
		var chain: Array[String] = [tid]
		for chip in r.chips:
			var best := Vector2i(9999, 9999)
			var score: float = -INF
			for d2 in HEX_DIRS:
				var c: Vector2i = cur + d2
				var px: Vector2 = hex_px(c)
				if cell_ids.has(c) or absf(px.x) > limit.x or absf(px.y) > limit.y:
					continue
				var crowd: float = 0.0
				for d3 in HEX_DIRS:
					var other: String = str(cell_ids.get(c + d3, ""))
					if other != "" and other != "core" and not other in chain:
						crowd += 1.0
				var sc: float = (px - hex_px(cur)).normalized().dot(dir) * 1.2 + px.normalized().dot(dir) * .6 - crowd * 2.2
				if sc > score:
					score = sc
					best = c
			if best.x == 9999:
				best = free_cell_near(hex_px(cur) + dir * HEX_R * 2.0)
			put_cell(str(chip[0]), best)
			chain.append(str(chip[0]))
			cur = best
		chain_of[key] = chain
	for b in Data.BRIDGES:
		var best2 := Vector2i.ZERO
		var score2: float = INF
		for qq in range(-9, 10):
			for rr in range(-8, 9):
				var c2 := Vector2i(qq, rr)
				var px2: Vector2 = hex_px(c2)
				if cell_ids.has(c2) or absf(px2.x) > limit.x or absf(px2.y) > limit.y:
					continue
				var sc2: float = 0.0
				for parent in Data.shown_parents(b):
					var dd: int = hex_dist(c2, cells[str(parent)])
					sc2 += dd + (3.0 if dd > 1 else 0.0)
				sc2 += px2.length() * .002
				if sc2 < score2:
					score2 = sc2
					best2 = c2
		put_cell(str(b.id), best2)
	# Everything is placed around the origin; move it onto the canvas.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c3 in cell_ids:
		lo = lo.min(hex_px(c3))
		hi = hi.max(hex_px(c3))
	var shift: Vector2 = -lo + Vector2.ONE * (HEX_R * 2.6)
	canvas = hi - lo + Vector2.ONE * HEX_R * 5.2
	core_c += shift
	for id in rects:
		rects[id] = Rect2(rects[id].position + shift, rects[id].size)
	# Background: the empty cells of the whole sheet.
	var span: int = 12
	for qq in range(-span, span + 1):
		for rr in range(-span, span + 1):
			var c4 := Vector2i(qq, rr)
			if cell_ids.has(c4):
				continue
			var p: Vector2 = hex_px(c4) + shift
			if p.x < -HEX_R or p.y < -HEX_R or p.x > canvas.x + HEX_R or p.y > canvas.y + HEX_R:
				continue
			var corners: PackedVector2Array = hex_points(p, HEX_R - 3.0)
			for k2 in range(6):
				hive_bg.append(corners[k2])
				hive_bg.append(corners[(k2 + 1) % 6])
	# Paths run cell to cell; the feeding "trace" is the step from the previous cell.
	for key in chain_of:
		var chain2: Array = chain_of[key]
		var prev: String = "core"
		for id in chain2:
			var from: Vector2 = core_c if prev == "core" else node_center(prev)
			var step2 := PackedVector2Array([from, node_center(str(id))])
			feed(str(id), [step2], false)
			var p2 := PackedVector2Array(paths.get(prev, PackedVector2Array([core_c])))
			p2.append(node_center(str(id)))
			paths[str(id)] = p2
			prev = str(id)
	for id in PERIPHERALS:
		feed(id, [PackedVector2Array([core_c, node_center(id)])], false)
		paths[id] = PackedVector2Array([core_c, node_center(id)])
	for b in Data.BRIDGES:
		var traces: Array = []
		for parent in Data.shown_parents(b):
			traces.append(PackedVector2Array([node_center(str(parent)), node_center(str(b.id))]))
		feed(str(b.id), traces, false)
		var p3 := PackedVector2Array(paths[str(Data.shown_parents(b)[0])])
		p3.append(node_center(str(b.id)))
		paths[str(b.id)] = p3

func put_cell(id: String, c: Vector2i) -> void:
	cells[id] = c
	cell_ids[c] = id
	place(id, hex_px(c), Vector2(sqrt(3.0) * HEX_R, HEX_R * 2.0))
	order.append(id)

func free_cell_near(p: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var d_best: float = INF
	for qq in range(-10, 11):
		for rr in range(-9, 10):
			var c := Vector2i(qq, rr)
			if not cell_ids.has(c) and hex_px(c).distance_to(p) < d_best:
				d_best = hex_px(c).distance_to(p)
				best = c
	return best

static func hex_px(c: Vector2i) -> Vector2:
	return Vector2(HEX_R * sqrt(3.0) * (c.x + c.y * .5), HEX_R * 1.5 * c.y)

static func hex_dist(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return (absi(d.x) + absi(d.x + d.y) + absi(d.y)) / 2

static func hex_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		pts.append(c + Vector2.from_angle(PI / 6.0 + i * PI / 3.0) * r)
	return pts

static func catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(n + 1):
		var t: float = float(i) / n
		var t2: float = t * t
		out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t2 * t))
	return out

static func quad_curve(a: Vector2, c: Vector2, b: Vector2, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(n + 1):
		var t: float = float(i) / n
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out

func inside(id: String, p: Vector2) -> bool:
	if id == "core":
		if layout_name == "wafer":
			return p.distance_to(core_c) <= core_r
		if layout_name == "hive":
			return p.distance_to(core_c) <= core_r
	if layout_name == "hive":
		return p.distance_to(node_center(id)) <= HEX_R * .9
	return Rect2(rects[id]).grow(2).has_point(p)

func trim(poly: PackedVector2Array, from_id: String, to_id: String) -> PackedVector2Array:
	# Cut a trace back to where it leaves one chip and meets the next.
	var a: int = 0
	while a < poly.size() - 1 and inside(from_id, poly[a + 1]):
		a += 1
	var b: int = poly.size() - 1
	while b > a + 1 and inside(to_id, poly[b - 1]):
		b -= 1
	var out := PackedVector2Array()
	out.append(edge_point(poly[a], poly[a + 1], from_id))
	for i in range(a + 1, b):
		out.append(poly[i])
	out.append(edge_point(poly[b], poly[b - 1], to_id))
	return out

func edge_point(in_p: Vector2, out_p: Vector2, id: String) -> Vector2:
	# Bisect the step from a point inside a chip to one outside it down to the chip's edge.
	if not inside(id, in_p):
		return in_p
	var lo: Vector2 = in_p
	var hi: Vector2 = out_p
	for i in range(10):
		var mid: Vector2 = (lo + hi) * .5
		if inside(id, mid):
			lo = mid
		else:
			hi = mid
	return hi

static func chamfer(pts: PackedVector2Array) -> PackedVector2Array:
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

func feed(id: String, traces: Array, cut: bool = true) -> void:
	var done: Array = []
	var lens: Array = []
	for t in traces:
		var c: PackedVector2Array = chamfer(t) if cut else t
		done.append(c)
		lens.append(length_of(c))
	segs[id] = done
	seg_len[id] = lens

func decorate() -> void:
	# Fine copper the probe lamp brings out: short random traces and vias between chips.
	var blocked: Array[Rect2] = []
	for id in rects:
		blocked.append(Rect2(rects[id]).grow(12))
	var tries: int = 160 if layout_name == "wafer" else (110 if layout_name == "board" else 0)
	for i in range(tries):
		var p := Vector2(rng.randf_range(20, canvas.x - 20), rng.randf_range(20, canvas.y - 20))
		if layout_name == "wafer" and p.distance_to(canvas * .5) > canvas.x * .5 - 30.0:
			continue
		var ok: bool = true
		for c in blocked:
			if c.has_point(p):
				ok = false
				break
		if not ok:
			continue
		var dir: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][rng.randi() % 4]
		for step in range(rng.randi_range(2, 4)):
			var nq: Vector2 = p + dir * rng.randf_range(14, 52)
			deco_lines.append(p)
			deco_lines.append(nq)
			p = nq
			dir = dir.rotated(PI * .5 * (1 if rng.randf() < .5 else -1))
			if rng.randf() < .35:
				dir = (dir + dir.orthogonal()).normalized()
		deco_vias.append(p)
	for i in range(14 if layout_name != "hive" else 0):
		deco_marks.append([Vector2(rng.randf_range(40, canvas.x - 80), rng.randf_range(40, canvas.y - 30)), ["U", "R", "C", "Q", "L"][rng.randi() % 5] + str(rng.randi_range(1, 64))])

# --- projection ---

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func base_of(screen_p: Vector2) -> Vector2:
	return (screen_p - (size - BASE * k()) * 0.5) / k()

func plane_basis(pitch: float, yaw: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)

func project_with(b: Basis, p: Vector2) -> Vector2:
	# Canvas point -> pre-zoom screen units (relative to the board centre).
	var dist: float = float(VIEW[layout_name].dist)
	var w: Vector3 = b * Vector3(p.x - canvas.x * .5, p.y - canvas.y * .5, 0.0) + Vector3(0, 0, dist)
	return Vector2(w.x, w.y) * dist / maxf(w.z, 1.0)

func project(p: Vector2) -> Vector2:
	# Canvas point -> local screen pixels.
	return at(BOARD.get_center() + (project_with(rot, p) + offset - cam_shift) * view_k)

func unproject(screen_p: Vector2) -> Vector2:
	var dist: float = float(VIEW[layout_name].dist)
	var s: Vector2 = (base_of(screen_p) - BOARD.get_center()) / view_k - offset + cam_shift
	var d := Vector3(s.x, s.y, dist)
	var n: Vector3 = rot * Vector3(0, 0, 1)
	var c := Vector3(0, 0, dist)
	var dn: float = d.dot(n)
	if absf(dn) < 1e-5:
		return Vector2(-9999, -9999)
	var l: Vector3 = rot.transposed() * (d * (c.dot(n) / dn) - c)
	return Vector2(l.x, l.y) + canvas * .5

func outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	if layout_name == "wafer":
		for i in range(48):
			pts.append(canvas * .5 + Vector2.from_angle(i * TAU / 48.0) * canvas.x * .5)
	else:
		pts.append_array([Vector2.ZERO, Vector2(canvas.x, 0), canvas, Vector2(0, canvas.y)])
	return pts

func fit() -> void:
	# Zoom and centre so the board, at rest, fills the display rect.
	var b: Basis = plane_basis(float(VIEW[layout_name].pitch), 0.0)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in outline():
		var s: Vector2 = project_with(b, p)
		lo = lo.min(s)
		hi = hi.max(s)
	zoom = minf(BOARD.size.x * .95 / (hi.x - lo.x), BOARD.size.y * .95 / (hi.y - lo.y))
	offset = -(lo + hi) * .5
	fit_box = Rect2(BOARD.get_center() + (lo + offset) * zoom, (hi - lo) * zoom)
	map_dots.clear()
	for id in order:
		map_dots.append([id, BOARD.get_center() + (project_with(b, node_center(id)) + offset) * zoom])
	map_dots.append(["core", BOARD.get_center() + (project_with(b, core_c) + offset) * zoom])

func arrange() -> void:
	var s: float = k()
	var x0: float = PANEL.position.x + 24
	for n in [1, 10, 1000]:
		var b: Button = buttons["count%d" % n]
		var i: int = [1, 10, 1000].find(n)
		b.position = at(Vector2(x0 + i * 128, 168))
		b.size = Vector2(116, 34) * s
	for i in range(LAYOUTS.size()):
		var tab: Button = buttons["layout_" + LAYOUTS[i]]
		tab.position = at(Vector2(BOARD.end.x - LAYOUTS.size() * 104 + i * 104, 50))
		tab.size = Vector2(98, 30) * s
	# The network button sits a row above the auto trunks (TODO 399: they used to overlap).
	buttons.net.position = at(Vector2(x0, 524))
	buttons.net.size = Vector2(188, 30) * s
	buttons.doc.position = at(Vector2(x0 + 196, 524))
	buttons.doc.size = Vector2(188, 30) * s
	buttons.auto.position = at(Vector2(x0, 588))
	buttons.auto.size = Vector2(384, 30) * s
	buttons.buy.position = at(Vector2(x0, 720))
	buttons.buy.size = Vector2(384, 50) * s
	buttons.back.position = at(Vector2(x0, 786))
	buttons.back.size = Vector2(384, 40) * s
	screen.position = at(BOARD.position)
	screen.size = BOARD.size * s
	q = clampf(s * zoom * 1.2 * maxf(1.0, res_zoom), .5, 3.0)
	view.size = Vector2i(maxi(64, int(canvas.x * q)), maxi(64, int(canvas.y * q)))
	q = float(view.size.x) / canvas.x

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
		return 3 if int(sim.levels.get(trunk_key(id), 0)) > 0 or Data.free_row(trunk_key(id)) else 2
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
	if Data.free_row(trunk_key(id)):
		return 0.0
	if id.begins_with("T:"):
		return sim.upgrade_cost(trunk_index(id), count_for(id) * sim.Growth.LEVEL_STEP)
	if id == "deploy":
		return float(sim.stage_data().weapon_price)
	if id == "auto":
		return 200.0
	return Data.price(sim, id)

func cost_text(id: String) -> String:
	# A big upgrade is paid in research (TODO 399), everything else in money.
	if Data.uses_research(id):
		return game.words("科研 ", "Research ") + Catalog.number(price(id))
	return "$" + Catalog.number(price(id))

func count_for(id: String) -> int:
	if count < 1000:
		return count
	var n: int = 0
	var i: int = trunk_index(id)
	while n < 1000 and sim.upgrade_cost(i, (n + 1) * sim.Growth.LEVEL_STEP) <= sim.money + 0.00001:
		n += 1
	return maxi(1, n)

func title_of(id: String) -> String:
	if id == "core":
		return game.words("指挥核心", "Command Core")
	if trunk_key(id) == Data.MACHINES:
		return game.words("机关总线", "Machine Bus")
	if trunk_key(id) == Data.BODIES:
		return game.words("天体阵列", "Celestial Array")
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
		return game.words("电路供电核心。主干芯片可重复升级，提升对应属性。达到指定等级后，可接通后续机制芯片。反应芯片需同时接通 2 条或 3 条指定线路才能激活。", "Powers every circuit. Each trunk is a stat you can raise again and again; once a trunk reaches a chip's level, that mechanic chip can be powered. Reaction chips need two or three lines live at once.")
	if trunk_key(id) == Data.BODIES:
		return game.words("所有改装天体共用这套电路。依次接通芯片后，可以分别提升两级伤害、射速和波及范围。接通顶端芯片后，所有天体会按照固定间隔同时开火。完成第一颗天体的改装后，即可解锁这套电路。", "Every converted body shares this circuit. Power its chips in order to raise damage, fire rate and reach two levels each; the top chip makes every body fire together at a fixed interval. It unlocks once your first body is converted.")
	if trunk_key(id) == Data.MACHINES:
		return game.words("战场机关共用此电路。每种机关对应两枚芯片：冷却芯片缩短触发间隔，强化芯片提升机关效果。解锁对应机关后，即可接通芯片。", "Every machine on the field runs off this line. Each has one chip for its cooldown and one for its effect, opened by its chapter.")
	if id.begins_with("T:"):
		return TranslationServer.translate(sim.catalog.upgrades[trunk_index(id)].description)
	if id == "deploy":
		return TranslationServer.translate(sim.catalog.weapons[sim.stage].role)
	if id == "auto":
		return game.words("导弹自动索敌 · 无需手动点击发射", "Missiles pick their own targets; no more clicking to fire.")
	var card: Dictionary = Protocol.CARDS.get(id, {})
	return game.words(str(card.d[0]), str(card.d[1])) if not card.is_empty() else ""

func trunk_row(id: String) -> int:
	for i in range(Data.ROWS.size()):
		if "T:" + str(Data.ROWS[i].trunk) == id:
			return i
	return -1

func trunk_progress(id: String) -> Array:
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

func branch_of(id: String) -> String:
	# Which glyph a chip wears: its trunk, a reaction, or a peripheral's own.
	if id == "core":
		return "core"
	if id.begins_with("T:"):
		return trunk_key(id)
	if not Data.bridge(id).is_empty():
		return "react"
	if id == "deploy" or id == "auto":
		return id
	if id in ["war_bonds", "bulk_order"]:
		return "econ"
	var key: String = trunk_of(id)
	return key if key != "" else "core"

func tint_of(id: String) -> Color:
	return BRANCH_TINT.get(branch_of(id), AMBER)

func draw_glyph(ci: CanvasItem, branch: String, c: Vector2, r: float, col: Color) -> void:
	# Line icons, drawn in r (about half the icon's size); width scales with it.
	var w: float = maxf(1.2, r * .16)
	match branch:
		"damage":
			# A warhead: nose cone, body, fins.
			var nose := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * .42, -r * .35), c + Vector2(r * .42, r * .55), c + Vector2(-r * .42, r * .55), c + Vector2(-r * .42, -r * .35)])
			ci.draw_colored_polygon(nose, Color(col, col.a * .35))
			nose.append(nose[0])
			ci.draw_polyline(nose, col, w, true)
			ci.draw_line(c + Vector2(-r * .42, r * .55), c + Vector2(-r * .75, r * .95), col, w, true)
			ci.draw_line(c + Vector2(r * .42, r * .55), c + Vector2(r * .75, r * .95), col, w, true)
		"reload":
			# Two arrows chasing round a circle.
			ci.draw_arc(c, r * .72, -2.6, .3, 12, col, w, true)
			ci.draw_arc(c, r * .72, .55, 3.45, 12, col, w, true)
			for a in [.3, 3.45]:
				var tip: Vector2 = c + Vector2.from_angle(a) * r * .72
				var back: Vector2 = Vector2.from_angle(a + PI * .5)
				ci.draw_colored_polygon(PackedVector2Array([tip + back * r * .3, tip + Vector2.from_angle(a) * r * .28, tip - Vector2.from_angle(a) * r * .28]), col)
		"bodies":
			# A planet in its tilted orbit, the celestial row's own mark.
			ci.draw_circle(c, r * .3, col)
			var orbit := PackedVector2Array()
			for j in range(25):
				var t: float = j * TAU / 24.0
				orbit.append(c + Vector2(cos(t) * r * .9, sin(t) * r * .34).rotated(-.4))
			ci.draw_polyline(orbit, col, w, true)
			ci.draw_circle(c + Vector2(r * .9, 0.0).rotated(-.4), r * .12, col)
		"machines":
			# A heavy gear, the machines' own mark.
			ci.draw_arc(c, r * .62, 0.0, TAU, 24, col, w * 1.4, true)
			ci.draw_circle(c, r * .2, col)
			for j in range(8):
				var tooth: Vector2 = Vector2.from_angle(j * TAU / 8.0)
				ci.draw_line(c + tooth * r * .68, c + tooth * r, col, w * 1.6, true)
		"crit":
			var bolt := PackedVector2Array([c + Vector2(r * .25, -r), c + Vector2(-r * .45, r * .1), c + Vector2(r * .02, r * .1), c + Vector2(-r * .25, r), c + Vector2(r * .5, -r * .15), c + Vector2(r * .02, -r * .15)])
			ci.draw_colored_polygon(bolt, col)
		"area":
			ci.draw_circle(c, r * .22, col)
			ci.draw_arc(c, r * .55, 0, TAU, 16, col, w, true)
			for j in range(8):
				var d: Vector2 = Vector2.from_angle(j * TAU / 8.0 + .2)
				ci.draw_line(c + d * r * .72, c + d * r, col, w, true)
		"pierce":
			# A flame: an outer tongue and a hot inner one.
			var outer := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * .3, -r * .45), c + Vector2(r * .6, r * .1), c + Vector2(r * .5, r * .62), c + Vector2(0, r * .9), c + Vector2(-r * .5, r * .62), c + Vector2(-r * .6, r * .15), c + Vector2(-r * .3, -r * .2), c + Vector2(-r * .12, -r * .55)])
			ci.draw_colored_polygon(outer, Color(col, col.a * .85))
			var inner := PackedVector2Array([c + Vector2(0, -r * .2), c + Vector2(r * .28, r * .3), c + Vector2(0, r * .72), c + Vector2(-r * .28, r * .3)])
			ci.draw_colored_polygon(inner, Color(1, .96, .85, col.a))
		"targets":
			# A snowflake.
			for j in range(3):
				var d: Vector2 = Vector2.from_angle(j * PI / 3.0 + PI * .5)
				ci.draw_line(c - d * r, c + d * r, col, w, true)
				for sgn in [-1.0, 1.0]:
					var at: Vector2 = c + d * r * .6 * sgn
					ci.draw_line(at, at + (d * sgn * .5 + d.orthogonal() * .45).normalized() * r * .32, col, w * .8, true)
					ci.draw_line(at, at + (d * sgn * .5 - d.orthogonal() * .45).normalized() * r * .32, col, w * .8, true)
		"turrets":
			ci.draw_rect(Rect2(c + Vector2(-r * .7, r * .2), Vector2(r * 1.4, r * .55)), col)
			ci.draw_arc(c + Vector2(0, r * .2), r * .45, PI, TAU, 10, col, w, true)
			ci.draw_line(c + Vector2(0, r * .05), c + Vector2(r * .8, -r * .75), col, w * 1.4, true)
		"react":
			# An atom: three orbits round a nucleus.
			for j in range(3):
				var ang: float = j * PI / 3.0
				var pts := PackedVector2Array()
				for q in range(17):
					var t: float = q * TAU / 16.0
					pts.append(c + Vector2(cos(t) * r, sin(t) * r * .38).rotated(ang))
				ci.draw_polyline(pts, col, w * .8, true)
			ci.draw_circle(c, r * .2, col)
		"deploy":
			var body := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * .35, -r * .3), c + Vector2(r * .35, r * .5), c + Vector2(-r * .35, r * .5), c + Vector2(-r * .35, -r * .3)])
			body.append(body[0])
			ci.draw_polyline(body, col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * .2, r * .55), c + Vector2(r * .2, r * .55), c + Vector2(0, r * 1.0)]), Color(col, col.a * .7))
		"auto":
			ci.draw_arc(c, r * .55, 0, TAU, 16, col, w, true)
			ci.draw_circle(c, r * .18, col)
			for j in range(8):
				var d: Vector2 = Vector2.from_angle(j * TAU / 8.0)
				ci.draw_line(c + d * r * .62, c + d * r * .92, col, w * 1.3, true)
		"econ":
			ci.draw_arc(c, r * .85, 0, TAU, 18, col, w, true)
			ci.draw_string(cfont, c + Vector2(-r * .4, r * .45), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, int(maxf(8.0, r * 1.3)), col)
		_:
			for j in range(4):
				ci.draw_rect(Rect2(c + Vector2((j % 2) * r * .6 - r * .55, (j / 2) * r * .6 - r * .55), Vector2(r * .45, r * .45)), col)

func trunk_of(id: String) -> String:
	if id.begins_with("T:"):
		return trunk_key(id)
	var r: int = Data.row_of(id)
	return str(Data.ROWS[r].trunk) if r >= 0 else ""

# --- input ---

func chip_at(p: Vector2) -> String:
	for id in order:
		if state(id) > 0 and inside(id, p):
			return id
	if inside("core", p):
		return "core"
	# A near miss still counts: the closest chip whose edge is within a few screen pixels.
	var reach: float = PICK_SLACK / maxf(.01, k() * view_k)
	var best: String = ""
	var best_d: float = reach
	for id in order:
		if state(id) <= 0:
			continue
		var d: float
		if layout_name == "hive":
			d = p.distance_to(node_center(id)) - HEX_R * .9
		else:
			var r: Rect2 = rects[id]
			d = Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)).length()
		if d < best_d:
			best_d = d
			best = id
	return best

func _gui_input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var c: Vector2 = unproject(event.position)
		hover = chip_at(c)
		if layout_name == "hive" and BOARD.has_point(base_of(event.position)):
			ripples.append({"p": c, "age": 0.0, "big": 1.0})
		if event.double_click and selected != "" and (hover == "" or hover == selected):
			# A double-click buys what the first click picked, even if the camera moved
			# under the pointer in between.
			if state(selected) >= 2:
				try_buy(selected)
			accept_event()
		elif hover != "":
			if hover == selected and state(hover) >= 2:
				try_buy(hover)
			else:
				selected = hover
				game.audio.ui("ui_click")
			close_up(hover)
			accept_event()
		elif close_id != "":
			# A stray click in a close-up keeps the shot (right click / Esc leave it).
			accept_event()
	elif event is InputEventMouseButton and event.pressed and BOARD.has_point(base_of(event.position)):
		if close_id != "":
			# In a close-up only right click (or Esc) leaves it.
			if event.button_index == MOUSE_BUTTON_RIGHT:
				step_back()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(cam_goal * 1.15)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(cam_goal / 1.15)
			accept_event()

func close_up(id: String) -> void:
	# Cut to a close-up of the chip; already in one, the camera glides across to it.
	if not rects.has(id) or not motion():
		return
	if close_id == "":
		close_shift = project_with(rot, node_center(id)) + offset
	if id != close_id:
		close_t = 0.0
		track_t = 0.0
	close_id = id

func pan_gear() -> float:
	# How far the camera's anchor follows the cursor: the fit each layout had before the machines'
	# branch widened the board, over the fit it has now (1 when the board has not grown).
	return clampf(zoom / float(PAN_FIT.get(layout_name, zoom)), .3, 1.0)

func close_zoom() -> float:
	# Camera zoom for a close-up: the chip comes up the same size on screen in every layout.
	var z: float = maxf(CLOSE_ZOOM, CLOSE_SCALE / maxf(zoom, .01))
	if close_id != "" and rects.has(close_id) and (close_id in Data.BIG or not Data.combo(close_id).is_empty()):
		# The ladder's cards are five times a chip: they come up only a little closer (TODO 389).
		z = 1.9
	return z

func release_close() -> void:
	if close_id == "":
		return
	close_id = ""
	game.audio.ui("ui_click")

func step_back() -> bool:
	# Right click / Esc: out of a close-up the camera only pulls back a little, still over the
	# chip, so its branch shows round it; out of that, the next one leaves the circuit.
	# True when it stepped back.
	if close_id == "":
		return false
	var chip: String = close_id
	release_close()
	cam_goal = close_zoom() * BACK_SCALE
	# The anchor that keeps the chip dead centre at that zoom (the magnifier holds its anchor
	# still, so it sits past the chip, away from the centre); the next mouse move takes over.
	var chip_off: Vector2 = (project_with(plane_basis(float(VIEW[layout_name].pitch), 0.0), node_center(chip)) + offset) * zoom
	key_anchor = BOARD.get_center() + chip_off * cam_goal / maxf(cam_goal - 1.0, .01)
	return true

func set_zoom(z: float) -> void:
	cam_goal = clampf(z, CAM_MIN, CAM_MAX)
	last_zoom = cam_goal

func _input(event: InputEvent) -> void:
	if closing >= 0.0 or is_instance_valid(guide):
		return  # the guide, while it is up, takes every key and click itself
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2] and is_instance_valid(tabs):
		show_page("circuit" if event.keycode == KEY_1 else "protocol")
		get_viewport().set_input_as_handled()
		return
	if page == "protocol":
		# The protocol page takes its own keys and clicks; Esc still leaves the upgrades.
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			game.close_modal()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and step_back():
		get_viewport().set_input_as_handled()
		return
	# Right click is Esc: back out to the whole board first, then out of the circuit (only the wheel zooms).
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		if not step_back():
			game.close_modal()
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
	# Arrow keys move by what the eye sees: compare projected positions.
	var from: Vector2 = project(node_center(selected))
	var best: String = ""
	var score: float = INF
	for id in order:
		if id == selected or state(id) == 0:
			continue
		var d: Vector2 = project(node_center(id)) - from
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
		if close_id != "":
			close_up(best)
		# Park the camera over it (in overview terms, so it stays put on screen).
		key_anchor = BOARD.get_center() + (project_with(plane_basis(float(VIEW[layout_name].pitch), 0.0), node_center(best)) + offset) * zoom

func try_buy(id: String) -> void:
	if id == "core" or Data.free_row(trunk_key(id)) or pending.has(id):
		return
	var reachable: Dictionary = {}
	for other in order:
		reachable[other] = state(other) >= 2
	var ok: bool = false
	var surge: float = 1.0
	var level_before: int = int(sim.levels.get(trunk_key(id), 0))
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
	game.play_upgrade(branch_of(id))
	bought[trunk_key(id) if id.begins_with("T:") else "chip"] = true
	if id.begins_with("T:"):
		var gained: int = int(sim.levels.get(trunk_key(id), 0)) - level_before
		if gained > 0:
			floaters.append({"id": id, "age": -.25, "text": TranslationServer.translate("+%d 级") % gained})
	launch(id, surge)
	if id.begins_with("T:"):
		bump[id] = 1.0
	for other in order:
		if not bool(reachable[other]) and state(other) >= 2:
			charge[other] = 0.0
	game.update_hud()

func launch(id: String, strength: float) -> void:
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
	var c: Vector2 = node_center(id)
	shocks.append({"p": c, "age": 0.0, "big": strength})
	# A second, wider ring a beat behind the first.
	shocks.append({"p": c, "age": -.12, "big": strength * 1.6})
	if id == close_id:
		punch = 1.0
	for i in range(int(30 * strength) + 10):
		var a: float = rng.randf() * TAU
		sparks.append({"p": c + Vector2.from_angle(a) * 10.0, "v": Vector2.from_angle(a) * rng.randf_range(80, 320), "life": rng.randf_range(.25, .6), "age": 0.0})
	if layout_name == "hive":
		# The whole run turns over like a wave, outward from the chip that lit.
		var key: String = trunk_of(id)
		var run: Array = chain_of.get(key, [id]) if key != "" else [id]
		for other in run:
			if cells.has(other) and cells.has(id):
				flips[other] = clock + hex_dist(cells[other], cells[id]) * .07
		flips[id] = clock
		ripples.append({"p": c, "age": 0.0, "big": 1.4})

func emerge_from(point: Vector2) -> void:
	# Opened from the battle: the camera dives into the core first, then the board grows out
	# of that point with its own core chip pinned to it, and only then does the rest appear.
	if not motion():
		return
	emerge_pt = point
	emerge = -0.55
	intro = 0.0

func end_guide() -> void:
	if is_instance_valid(guide):
		guide.queue_free()
	guide = null
	guide_wait = -1.0
	game.see_tutorial("circuit")

func close() -> void:
	if motion() and emerge_pt.x >= 0.0:
		# Fold back into the core the board grew from.
		if not retreating:
			retreating = true
			emerge = minf(emerge, 1.0)
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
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
	if guide_wait >= 0.0 and closing < 0.0 and page == "circuit":   # the circuit guide waits for the circuit page
		guide_wait -= delta
		if guide_wait < 0.0:
			guide = CircuitGuide.new()
			add_child(guide)
			guide.setup(self)
	if retreating:
		emerge -= delta / 0.45
		if emerge <= 0.0:
			queue_free()
			return
	elif emerge < 1.0:
		emerge = minf(1.0, emerge + delta / 0.8)
		if emerge >= 1.0:
			# The board now covers the screen: stop drawing the paused field beneath it.
			game.field.visible = false
	if emerge >= 0.55 and not retreating:
		intro += delta
	chrome_a = clampf((emerge - 0.45) / 0.35, 0.0, 1.0) if retreating else 1.0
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
	for id in flips.keys():
		if clock - float(flips[id]) > .6:
			flips.erase(id)
	# Cursor: tilt the plane toward it, then find what lies under it on the tilted board.
	var cfg: Dictionary = VIEW[layout_name]
	# The circuit sits behind the curved glass: the camera follows where the cursor points through it.
	var mouse: Vector2 = game.cockpit.glass_map(get_local_mouse_position()) if mouse_override.x < 0.0 else mouse_override
	var mb: Vector2 = base_of(mouse)
	var aim := Vector2.ZERO
	var on_board: bool = BOARD.grow(30).has_point(mb) and closing < 0.0
	if on_board and motion():
		aim = ((mb - BOARD.get_center()) / (BOARD.size * .5)).clampf(-1.0, 1.0)
	tilt = Vector2(ease_to(tilt.x, aim.x, 5.0, delta), ease_to(tilt.y, aim.y, 5.0, delta))
	# The board settles into place as it opens: tipped back and small, then home.
	var rise: float = 1.0 - clampf(intro / .7, 0.0, 1.0) if motion() else 0.0
	rise = rise * rise * (3.0 - 2.0 * rise)
	var tv: Vector2 = cfg.tilt
	# Camera: magnify around the (eased) cursor - wherever it points, that part of the board
	# comes up - flattening the plane a little so the text faces the viewer. It opens on the
	# whole board, then dollies in.
	if mouse.distance_to(last_mouse) > .5:
		key_anchor = Vector2(-1, -1)
	var goal_anchor: Vector2 = anchor
	if key_anchor.x >= 0.0:
		goal_anchor = key_anchor
	elif on_board:
		# Geared down by however much the board has outgrown its old fit, so the view slides past
		# the chips no faster than before (the outermost ring then needs the wheel to come in).
		goal_anchor = BOARD.get_center() + (mb.clamp(BOARD.position, BOARD.end) - BOARD.get_center()) * pan_gear()
	if anchor.x < 0.0:
		anchor = BOARD.get_center()
	anchor = anchor.lerp(goal_anchor, 1.0 - exp(-5.0 * delta)) if motion() else goal_anchor
	var opening: float = clampf((intro - .3) / .9, 0.0, 1.0)
	opening = opening * opening * (3.0 - 2.0 * opening)
	var want: float = lerpf(CAM_MIN, cam_goal, opening) if motion() else cam_goal
	close_t += delta
	punch = maxf(0.0, punch - delta * 2.5)
	close_u = ease_to(close_u, 1.0 if close_id != "" else 0.0, 4.0, delta) if motion() else (1.0 if close_id != "" else 0.0)
	var cs: float = close_u * close_u * (3.0 - 2.0 * close_u)
	if close_id != "":
		# A slow push while the shot holds, and a kick when the chip powers up.
		want = close_zoom() * (1.0 + .04 * minf(close_t / 5.0, 1.0))
	want *= 1.0 + .06 * punch * punch
	cam_zoom = ease_to(cam_zoom, want, 5.0, delta) if motion() else want
	var cu: float = clampf((cam_zoom - 1.0) / (CAM_MAX - 1.0), 0.0, 1.0)
	var calm: float = (1.0 - .5 * cu) * (1.0 - .75 * cs)
	rot = plane_basis(float(cfg.pitch) * (1.0 - .35 * cu) + rise * .55 - tilt.y * tv.y * calm, -tilt.x * tv.x * calm)
	view_k = zoom * (1.0 - .08 * rise) * cam_zoom
	cam_shift = (anchor - BOARD.get_center()) * (cam_zoom - 1.0) / view_k
	if close_id != "":
		close_shift = close_shift.lerp(project_with(rot, node_center(close_id)) + offset, 1.0 - exp(-6.0 * delta))
	if cs > 0.0:
		# Close-up: the chip itself sits dead centre.
		cam_shift = cam_shift.lerp(close_shift, cs)
	var res_goal: float = close_zoom() if close_id != "" else cam_goal
	if absf(res_zoom - res_goal) > .15:
		res_zoom = res_goal
		arrange()
	mouse_c = unproject(mouse) if on_board else Vector2(-9999, -9999)
	if mouse.distance_to(last_mouse) > .5:
		if on_board:
			hover = chip_at(mouse_c)
			if layout_name == "hive" and motion() and (ripples.is_empty() or mouse_c.distance_to(Vector2(ripples.back().p)) > 110.0):
				ripples.append({"p": mouse_c, "age": 0.0, "big": .35})
		elif hover != "":
			hover = ""
		last_mouse = mouse
	lamp_a = ease_to(lamp_a, 1.0 if on_board else 0.0, 6.0, delta)
	if on_board:
		lamp = mouse_c if lamp.x < -9000.0 else lamp.lerp(mouse_c, 1.0 - exp(-16.0 * delta))
	tilt_mat.set_shader_parameter("rect_size", BOARD.size)
	tilt_mat.set_shader_parameter("canvas_size", canvas)
	tilt_mat.set_shader_parameter("rot", rot)
	tilt_mat.set_shader_parameter("dist", float(cfg.dist))
	tilt_mat.set_shader_parameter("zoom", view_k)
	tilt_mat.set_shader_parameter("offset", offset - cam_shift)
	var focus_p: Vector2 = unproject(at(anchor))
	if close_id != "":
		focus_p = focus_p.lerp(node_center(close_id), cs)
	tilt_mat.set_shader_parameter("focus", focus_p)
	tilt_mat.set_shader_parameter("dof", maxf(cu * .65, cs * .95) if motion() else 0.0)
	tilt_mat.set_shader_parameter("dof_near", BOARD.size.x * lerpf(.4, .3, cs) / view_k)
	tilt_mat.set_shader_parameter("dof_far", BOARD.size.x * lerpf(1.1, .85, cs) / view_k)
	tilt_mat.set_shader_parameter("grain", 1.0 if motion() else 0.0)
	# Tracking HUD: the chip under the cursor, else the nearest one close by.
	var lock: String = close_id if close_id != "" else hover
	if lock == "" and mouse_c.x > -9000.0:
		var best: float = 90.0
		for id in order:
			if state(id) > 0 and node_center(id).distance_to(mouse_c) < best:
				best = node_center(id).distance_to(mouse_c)
				lock = id
	if lock != track:
		track = lock
		track_t = 0.0
	track_t += delta
	shown_t += delta
	tilt_mat.set_shader_parameter("mouse", lamp)
	tilt_mat.set_shader_parameter("lens", float(cfg.lens) * lamp_a * (1.0 - .7 * cu) * (1.0 - cs) if motion() else 0.0)
	tilt_mat.set_shader_parameter("light", float(cfg.light) * lamp_a)
	apply_emerge()
	for id in order:
		var goal: float = 1.0 if id == hover or id == selected else 0.0
		lift[id] = ease_to(float(lift.get(id, 0.0)), goal * (1.0 if id == hover else .55), 14.0, delta)
	lift["core"] = ease_to(float(lift.get("core", 0.0)), 1.0 if hover == "core" else 0.0, 14.0, delta)
	var focus: String = close_id if close_id != "" else (hover if hover != "" else selected)
	if focus != shown:
		panel_t = maxf(0.0, panel_t - delta * 12.0)
		if panel_t <= 0.0:
			shown = focus
			shown_t = 0.0
	else:
		panel_t = minf(1.0, panel_t + delta * (6.0 if intro > .4 else 0.0))
	var real: float = maxf(0.0, sim.money)
	wallet = real if not motion() or wallet < 0.0 else exp(ease_to(log(wallet + 1.0), log(real + 1.0), 10.0, delta)) - 1.0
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
	for i in range(floaters.size() - 1, -1, -1):
		floaters[i].age = float(floaters[i].age) + delta
		if float(floaters[i].age) > 1.1:
			floaters.remove_at(i)
	for i in range(ripples.size() - 1, -1, -1):
		ripples[i].age = float(ripples[i].age) + delta
		if float(ripples[i].age) > 1.1:
			ripples.remove_at(i)
	while ripples.size() > 6:
		ripples.pop_front()
	queue_redraw()
	cv.queue_redraw()
	gl.queue_redraw()
	overlay.queue_redraw()

# --- drawing: flat (header, panel) ---

func apply_emerge() -> void:
	# Scale the board about its core chip, which travels from the battlefield's core to its
	# place: the circuit visibly grows out of (and folds back into) the core.
	var final_pos: Vector2 = at(BOARD.position)
	screen.size = BOARD.size * k()
	if emerge >= 1.0 or emerge_pt.x < 0.0:
		screen.scale = Vector2.ONE
		screen.position = final_pos
		screen.modulate.a = 1.0
		overlay.modulate.a = 1.0
		return
	var raw: float = clampf(emerge, 0.0, 1.0)
	# Growing: eases in and out (no snap). Folding back: it is sucked in from the first frame.
	var e: float = raw * raw if retreating else raw * raw * (3.0 - 2.0 * raw)
	var core_scr: Vector2 = project(core_c)
	screen.pivot_offset = core_scr - final_pos
	screen.scale = Vector2.ONE * lerpf(0.05, 1.0, e)
	screen.position = final_pos + (emerge_pt - core_scr) * (1.0 - e)
	screen.modulate.a = clampf(raw * 3.0, 0.0, 1.0)
	overlay.modulate.a = e

func boot(id: String) -> float:
	# 0..1 power-on of a chip during the opening sweep, spreading out from the core.
	if intro > 3.0:
		return 1.0
	var d: float = node_center(id).distance_to(core_c) / maxf(1.0, reach)
	var t: float = clampf((intro - .25 - d * .9) / .45, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func chip_rect(id: String) -> Rect2:
	var r: Rect2 = rects[id]
	var l: float = float(lift.get(id, 0.0))
	var b: float = boot(id)
	var grow: Vector2 = r.size * (.06 * l - .08 * (1.0 - b))
	var shake: float = sin(float(deny.get(id, 0.0)) * 60.0) * 4.0 * float(deny.get(id, 0.0)) / .35
	return Rect2(r.position - grow * .5 + Vector2(shake, 0.0), r.size + grow)

func _draw() -> void:
	var s: float = k()
	# The backdrop closes in behind the growing board (the dived-into core glows under it).
	var back_a: float = clampf((emerge - 0.3) / 0.45, 0.0, 1.0) if emerge < 1.0 else clampf(intro / .2, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(.026, .026, .025, back_a))
	draw_set_transform(at(Vector2.ZERO), 0.0, Vector2.ONE * s)
	draw_header()
	draw_panel()
	draw_set_transform(Vector2.ZERO)

func draw_header() -> void:
	var a: float = clampf(intro / .5, 0.0, 1.0) * chrome_a
	var title: String = game.words("防线电路", "DEFENSE CIRCUIT")
	var shown_chars: int = title.length() if intro > 1.0 or not motion() else int(title.length() * clampf(intro / .6, 0.0, 1.0)) + 1
	if not is_instance_valid(tabs):
		draw_string(game.font, Vector2(40, 72), title.left(shown_chars), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(INK, a))
	var line: String = game.words("战斗已暂停 · 升级主干芯片 · 接通机制芯片 · 满足多线路供电条件以激活反应芯片", "Battle paused · raise trunks · power mechanic chips · feed two lines to light a reaction")
	if not is_instance_valid(tabs):
		draw_string(game.font, Vector2(262, 70), decrypt(line, intro - .3, 60.0) if motion() else line, HORIZONTAL_ALIGNMENT_LEFT, 500, 12, Color(1, 1, 1, .42 * clampf((intro - .3) / .3, 0.0, 1.0)))
	draw_string(game.font, Vector2(BOARD.position.x + 4, BOARD.end.y + 22), hint_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, .32 * a))
	for lay in LAYOUTS:
		buttons["layout_" + lay].modulate = Color(1, 1, 1, a if lay == layout_name else .45 * a)

func draw_panel() -> void:
	var slide_in: float = 1.0 - clampf((intro - .15) / .5, 0.0, 1.0)
	slide_in = slide_in * slide_in
	var a: float = (1.0 - slide_in) * chrome_a
	var font: Font = game.font
	var origin := Vector2(PANEL.position.x + slide_in * 60.0, PANEL.position.y)
	panel_box.bg_color.a = .96 * a
	panel_box.border_color.a = .09 * a
	draw_style_box(panel_box, Rect2(origin, PANEL.size))
	var x: float = origin.x + 24
	draw_string(font, Vector2(x, 140), "$ " + Catalog.number(wallet), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(INK, a))
	draw_string(font, Vector2(x + 230, 140), game.words("科研 ", "Research ") + Catalog.number(sim.research), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(AMBER, .9 * a))
	for n in [1, 10, 1000]:
		var bt: Button = buttons["count%d" % n]
		bt.modulate = Color(1, 1, 1, a if count == n else .5 * a)
	var id: String = shown
	var st: int = state(id)
	var p: float = panel_t * panel_t * (3.0 - 2.0 * panel_t)
	var pa: float = a * p
	var dx: float = (1.0 - p) * 16.0
	var y: float = 262
	# Intel dossier: file number and status tag, the name decrypts, the brief types out.
	var tag: String = game.words("已通电", "ONLINE") if st == 3 else (game.words("可建立连接", "AVAILABLE") if st == 2 else game.words("已封锁", "LOCKED"))
	var tag_col: Color = AMBER if st == 3 else (INK if st == 2 else RED)
	draw_string(font, Vector2(x + dx, y - 20), game.words("情报档案", "INTEL DOSSIER") + "   #" + dossier_code(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, .4 * pa))
	var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 14.0
	var tag_box := Rect2(Vector2(x + 384 - tw, y - 33), Vector2(tw, 17))
	draw_rect(tag_box, Color(tag_col, .14 * pa))
	draw_rect(tag_box, Color(tag_col, .6 * pa), false, 1.0)
	draw_string(font, tag_box.position + Vector2(7, 12.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(tag_col, .95 * pa))
	var kind: String
	if id == "core":
		kind = game.words("主控芯片", "Command chip")
	elif Data.free_row(trunk_key(id)):
		kind = game.words("系统总线 · 无需升级", "Bus · nothing to level")
	elif id.begins_with("T:"):
		kind = game.words("主干芯片 · 支持重复升级", "Trunk chip · repeatable")
	elif id in PERIPHERALS:
		kind = game.words("外设模块", "Peripheral")
	elif not Data.bridge(id).is_empty():
		kind = game.words("反应芯片", "Reaction chip")
	else:
		kind = game.words("机制芯片", "Mechanic chip")
	draw_glyph(self, branch_of(id), Vector2(x + dx + 7, y - 2), 7.0, Color(tint_of(id), .95 * pa))
	draw_string(font, Vector2(x + dx + 20, y + 2), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(tint_of(id), .9 * pa))
	draw_string(font, Vector2(x + dx, y + 34), decrypt(title_of(id), shown_t, 26.0) if motion() else title_of(id), HORIZONTAL_ALIGNMENT_LEFT, 384, 24, Color(INK, pa))
	draw_line(Vector2(x + dx, y + 48), Vector2(x + dx + 384 * p, y + 48), Color(AMBER, .35 * pa), 1.0)
	var brief: String = detail_of(id)
	var typed: int = brief.length() if not motion() else mini(brief.length(), int(maxf(0.0, shown_t - .12) * 110.0))
	draw_multiline_string(font, Vector2(x + dx, y + 74), brief.left(typed) + ("▌" if typed < brief.length() and fmod(clock, .3) < .18 else ""), HORIZONTAL_ALIGNMENT_LEFT, 384, 14, 6, Color(1, 1, 1, .72 * pa))
	var ly: float = y + 204
	if Data.free_row(trunk_key(id)):
		pass
	elif id.begins_with("T:"):
		var lv: int = int(sim.levels.get(trunk_key(id), 0))
		draw_string(font, Vector2(x + dx, ly), game.words("当前等级：Lv.%d", "Level %d") % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .9 * pa))
		var prog: Array = trunk_progress(id)
		if str(prog[2]) != "":
			ly += 18
			var bar := Rect2(Vector2(x + dx, ly), Vector2(384, 4))
			draw_rect(bar, Color(1, 1, 1, .08 * pa))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(prog[0]) * p, bar.size.y)), Color(AMBER, .85 * pa))
			ly += 24
			draw_string(font, Vector2(x + dx, ly), game.words("达到 Lv.%d 可接通：%s", "Lv.%d powers: %s") % [int(prog[1]), title_of(str(prog[2]))], HORIZONTAL_ALIGNMENT_LEFT, 384, 13, Color(1, 1, 1, .55 * pa))
		ly += 26
		var note: String = game.upgrade_note(trunk_index(id))
		if note != "":
			draw_multiline_string(font, Vector2(x + dx, ly), note, HORIZONTAL_ALIGNMENT_LEFT, 384, 12, 4, Color(AMBER, .7 * pa))
	elif id != "core":
		for line in requirement_lines(id):
			draw_string(font, Vector2(x + dx, ly), ("✓  " if line[1] else "✕  ") + str(line[0]), HORIZONTAL_ALIGNMENT_LEFT, 384, 13, Color(AMBER, .85 * pa) if line[1] else Color(1, 1, 1, .45 * pa))
			ly += 22
	var bus: bool = Data.free_row(trunk_key(id)) and id.begins_with("T:")
	if not bus and (id != "core" and st != 3 or id.begins_with("T:")):
		var cost: float = price(id)
		var can: bool = (st >= 2) and Data.wallet(sim, id) + 0.00001 >= cost
		var label: String = (game.words("提升 %d 级  ", "+%d levels  ") % (count_for(id) * sim.Growth.LEVEL_STEP) if id.begins_with("T:") else "") + cost_text(id)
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
		buttons["count%d" % n].visible = id.begins_with("T:") and not bus
	buttons.back.modulate.a = a
	buttons.auto.modulate.a = a  # comes in with the panel, not before it (TODO 392)
	buttons.auto.visible = a > .02
	buttons.net.modulate.a = a
	buttons.net.visible = a > .02 and not sim.nodes.is_empty() and not sim.siege
	buttons.doc.modulate.a = a
	buttons.doc.visible = a > .02 and Civ.protocol_open(sim)
	if Civ.protocol_open(sim):
		buttons.doc.text = (game.words("主协议：%s >", "Protocol: %s >") % game.words(str(Civ.PROTOCOLS[sim.protocol].n[0]), str(Civ.PROTOCOLS[sim.protocol].n[1]))) if sim.protocol != "" else game.words("主协议 >", "Protocol >")

func decrypt(text: String, t: float, speed: float) -> String:
	# Letters resolve left to right out of cycling cipher glyphs.
	var known: int = int(maxf(0.0, t) * speed)
	if known >= text.length():
		return text
	var glyphs: String = "01#%&$@ABCDEFXZ"
	var out: String = text.left(known)
	var tick: int = int(clock * 30.0)
	for i in range(known, text.length()):
		out += " " if text[i] == " " else glyphs[(i * 7 + tick * 3) % glyphs.length()]
	return out

func dossier_code(id: String) -> String:
	var t: int = maxi(0, SECTORS.find(trunk_of(id))) + 1
	return "SG-%02d / %d%d-%03d" % [sim.stage + 1, t, maxi(0, Data.slot_of(id)) + 1, absi(hash(id)) % 1000]

func hint_text() -> String:
	return game.words("鼠标移动：查看电路 · 滚轮：缩放 · 单击芯片：聚焦 · 再次单击 / 双击：接通 · 右键 / Esc：退出聚焦，再按一次返回 · 1 / 2：电路 / 主协议", "Move the mouse to survey  ·  wheel zooms  ·  click a chip for a close-up, click again or double-click to power  ·  right-click / Esc leaves it, again to go back  ·  1 / 2: circuit / protocol")

func visible_texts() -> Array[String]:
	var out: Array[String] = [hint_text(), game.words("防线电路", "DEFENSE CIRCUIT"), game.words("战斗已暂停 · 升级主干芯片 · 接通机制芯片 · 满足多线路供电条件以激活反应芯片", "Battle paused · raise trunks · power mechanic chips · feed two lines to light a reaction")]
	for id in rects:
		if state(id) > 0:
			out.append(title_of(id))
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
		if key == Data.BODIES:
			out.append([game.words("完成至少 1 颗天体的改装后解锁", "Unlocks once at least one body is converted"), sim.total_bodies() > 0])
			var at: int = Data.slot_of(id)
			if at > 0:
				var before: String = str(Data.ROWS[r].chips[at - 1][0])
				out.append([game.words("接通 %s", "%s powered") % title_of(before), Data.owned(sim, before)])
			return out
		if key == Data.MACHINES:
			out.append([game.words("第 %d 章解锁", "Opens in chapter %d") % (Data.rig_stage(id) + 1), int(sim.stage) >= Data.rig_stage(id)])
			if not id.begins_with("rig_on_"):
				var first: String = "rig_on_" + id.substr(7)
				out.append([game.words("接通 %s", "%s powered") % title_of(first), Data.owned(sim, first)])
			return out
		out.append([game.words("%s 已升至 Lv.%d", "%s at Lv.%d") % [title_of(tid), Data.need_level(id)], int(sim.levels.get(key, 0)) >= Data.need_level(id)])
		var s2: int = Data.slot_of(id)
		if s2 > 0:
			var prev: String = str(Data.ROWS[r].chips[s2 - 1][0])
			out.append([game.words("接通 %s", "%s powered") % title_of(prev), Data.owned(sim, prev)])
	elif not Data.bridge(id).is_empty():
		for parent in Data.shown_parents(Data.bridge(id)):
			out.append([game.words("接通 %s", "%s powered") % title_of(str(parent)), Data.owned(sim, str(parent))])
	elif id == "auto" and not sim.automation and not sim.automation_available():
		out.append([game.words("随战役进度解锁", "Opens later in the campaign"), false])
	return out

# --- drawing: the board canvas ---

func draw_canvas() -> void:
	var shake := Vector2(sin(clock * 70.0), cos(clock * 53.0)) * kick * 3.0
	cv.draw_set_transform(shake * q, 0.0, Vector2.ONE * q)
	match layout_name:
		"wafer":
			draw_wafer()
		"board":
			draw_motherboard()
		"hive":
			draw_hive()
		"ladder":
			draw_ladder()
	cv.draw_set_transform(Vector2.ZERO)

func board_alpha() -> float:
	return clampf(intro / .4, 0.0, 1.0)

func draw_deco(a: float) -> void:
	if deco_lines.size() > 1:
		cv.draw_multiline(deco_lines, Color(COPPER, .32 * a), 1.0)
	for v in deco_vias:
		cv.draw_circle(v, 2.0, Color(COPPER, .6 * a))
	for m in deco_marks:
		cv.draw_string(cfont, m[0], str(m[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, .1 * a))

func draw_wafer() -> void:
	var a: float = board_alpha()
	var c: Vector2 = canvas * .5
	var r: float = canvas.x * .5 - 4.0
	cv.draw_circle(c, r, Color(.045, .047, .052, a))
	# Interference rings across the polished silicon.
	for i in range(14):
		var rr: float = r * (.18 + i * .06)
		var hue: Color = Color(.55, .75, 1.0) if i % 3 == 0 else (AMBER if i % 3 == 1 else Color(.8, .6, 1.0))
		cv.draw_arc(c, rr, 0, TAU, 96, Color(hue, .018 * a), 9.0, true)
	# Reticle: the die grid every wafer carries.
	var grid := PackedVector2Array()
	var cell: float = 46.0
	var x: float = c.x - floorf(r / cell) * cell
	while x < c.x + r:
		var h: float = sqrt(maxf(0.0, r * r - (x - c.x) * (x - c.x)))
		grid.append(Vector2(x, c.y - h))
		grid.append(Vector2(x, c.y + h))
		grid.append(Vector2(c.x - h, c.y + (x - c.x)))
		grid.append(Vector2(c.x + h, c.y + (x - c.x)))
		x += cell
	cv.draw_multiline(grid, Color(1, 1, 1, .035 * a), 1.0)
	draw_deco(a)
	# Sectors: faint wedges that fill with the trunk's progress, labels on the rim.
	var n: int = SECTORS.size()
	for i in range(n):
		var key: String = SECTORS[i]
		var a0: float = -PI * .5 + (i - .5) * TAU / n
		var edge: Vector2 = Vector2.from_angle(a0)
		cv.draw_line(c + edge * (core_r + 18.0), c + edge * (r - 6.0), Color(1, 1, 1, .05 * a), 1.0, true)
		var chain: Array = chain_of[key]
		var lit: int = 0
		for id in chain:
			if state(str(id)) == 3:
				lit += 1
		var fill := PackedVector2Array([c + Vector2.from_angle(a0) * (core_r + 10.0)])
		for j in range(13):
			fill.append(c + Vector2.from_angle(a0 + TAU / n * j / 12.0) * (r - 8.0))
		fill.append(c + Vector2.from_angle(a0 + TAU / n) * (core_r + 10.0))
		cv.draw_colored_polygon(fill, Color(AMBER, .022 * a * float(lit) / chain.size()))
		var tid: String = "T:" + key
		if state(tid) > 0:
			var lp: Vector2 = c + Vector2.from_angle(float(sector_of[key])) * (r - 20.0)
			cv.draw_string(cfont, lp + Vector2(-60, 4), title_of(tid), HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color(AMBER, .32 * a))
	cv.draw_arc(c, r, 0, TAU, 160, Color(1, 1, 1, .16 * a), 2.0, true)
	cv.draw_arc(c, r - 9.0, 0, TAU, 160, Color(1, 1, 1, .045 * a), 1.0, true)
	# The orientation notch at the bottom.
	cv.draw_colored_polygon(PackedVector2Array([c + Vector2(-13, r + 3), c + Vector2(13, r + 3), c + Vector2(0, r - 12)]), Color(.026, .026, .025, a))
	draw_traces()
	for id in order:
		draw_chip(id)
	draw_core_round()

func draw_motherboard() -> void:
	var a: float = board_alpha()
	var slab := Rect2(Vector2(12, 12), canvas - Vector2(24, 40))
	# Slab edge first (reads as thickness once tilted), then the top.
	cv.draw_rect(Rect2(slab.position + Vector2(0, 16), slab.size), Color(.018, .018, .017, a))
	cv.draw_style_box(box(Color(.04, .043, .04, a), Color(1, 1, 1, .08 * a), 0, Color(0, 0, 0, 0), 16), slab)
	var dots := PackedVector2Array()
	var y: float = slab.position.y + 30.0
	while y < slab.end.y - 20.0:
		var x: float = slab.position.x + 30.0
		while x < slab.end.x - 20.0:
			dots.append(Vector2(x, y))
			dots.append(Vector2(x + 1.5, y))
			x += 34.0
		y += 34.0
	cv.draw_multiline(dots, Color(1, 1, 1, .07 * a), 1.5)
	draw_deco(a)
	for corner in [slab.position + Vector2(24, 24), Vector2(slab.end.x - 24, slab.position.y + 24), Vector2(slab.position.x + 24, slab.end.y - 24), slab.end - Vector2(24, 24)]:
		cv.draw_arc(corner, 8.0, 0, TAU, 24, Color(COPPER, .9 * a), 2.0, true)
	# Copper rails: a wide dark bed with a bright crown, amber once live.
	for id in order:
		var st: int = state(id)
		var b: float = boot(id)
		if st == 0 or b <= 0.0:
			continue
		var lens: Array = seg_len[id]
		var i: int = 0
		for seg in segs[id]:
			var drawn: PackedVector2Array = seg if b >= 1.0 and float(charge.get(id, 1.0)) >= 1.0 else part_of(seg, 0.0, float(lens[i]) * minf(b, float(charge.get(id, 1.0))))
			cv.draw_polyline(drawn, Color(.12, .09, .05, .9 * b), 9.0, true)
			cv.draw_polyline(drawn, Color(AMBER, .75 * b) if st == 3 else (Color(.55, .42, .26, .7 * b) if st == 2 else Color(.3, .23, .14, .7 * b)), 3.0, true)
			i += 1
	# Blocks back to front, so nearer ones overlap farther ones.
	var sorted: Array[String] = order.duplicate()
	sorted.sort_custom(func(p, r2): return Rect2(rects[p]).end.y < Rect2(rects[r2]).end.y)
	for id in sorted:
		draw_block(id)
	draw_core_block()

func draw_block(id: String) -> void:
	var st: int = state(id)
	var b: float = boot(id)
	if st == 0 or b <= 0.0:
		return
	var r: Rect2 = chip_rect(id)
	var l: float = float(lift.get(id, 0.0))
	var h: float = (10.0 + 16.0 * l + 8.0 * float(flash.get(id, 0.0))) * b
	var top := Rect2(r.position - Vector2(0, h), r.size)
	cv.draw_rect(Rect2(r.position + Vector2(6, 10), r.size), Color(0, 0, 0, .45 * b))
	var side: Color = Color(.3, .22, .1, b) if st == 3 else Color(.09, .09, .085, b)
	cv.draw_rect(Rect2(Vector2(top.position.x, top.end.y - 4), Vector2(top.size.x, h + 4)), side)
	cv.draw_line(Vector2(top.position.x, r.end.y), r.end, Color(0, 0, 0, .5 * b), 1.0)
	draw_chip_face(id, top, st, b, 16, 14, 12)

func draw_core_block() -> void:
	var a: float = board_alpha()
	var r: Rect2 = rects["core"]
	var h: float = 26.0 + 6.0 * float(lift.get("core", 0.0))
	var top := Rect2(r.position - Vector2(0, h), r.size)
	cv.draw_rect(Rect2(r.position + Vector2(8, 14), r.size), Color(0, 0, 0, .5 * a))
	cv.draw_rect(Rect2(Vector2(top.position.x, top.end.y - 6), Vector2(top.size.x, h + 6)), Color(.34, .25, .1, a))
	cv.draw_style_box(box(Color(.13, .11, .07, a), Color(AMBER, .95 * a), 0, Color(0, 0, 0, 0), 10), top)
	draw_core_die(top.get_center() + Vector2(34, 4), 11.0, a)
	cv.draw_string(cfont, top.position + Vector2(14, 28), game.words("核心", "CORE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(INK, .92 * a))
	cv.draw_string(cfont, Vector2(top.position.x + 14, top.end.y - 14), "SG-%02d" % (sim.stage + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, .5 * a))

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
				cv.draw_polyline(drawn, Color(AMBER, .7 * b), 2.0, true)
			elif st == 2:
				cv.draw_polyline(drawn, Color(INK, (.28 + .1 * sin(clock * 2.0 + i)) * b), 1.5, true)
			else:
				cv.draw_polyline(drawn, Color(COPPER, .75 * b), 1.3, true)
			i += 1
		var last: PackedVector2Array = segs[id][0]
		cv.draw_circle(last[last.size() - 1], 2.4, Color(AMBER, .8 * b) if st == 3 else Color(COPPER, .9 * b))

func draw_chip(id: String) -> void:
	var st: int = state(id)
	if st == 0:
		return
	var b: float = boot(id)
	if b <= 0.0:
		return
	var trunk: bool = id.begins_with("T:")
	draw_chip_face(id, chip_rect(id), st, b, 13 if trunk else 12, 15, 11)

func draw_chip_face(id: String, r: Rect2, st: int, b: float, title_size: int, level_size: int, small: int) -> void:
	var trunk: bool = id.begins_with("T:")
	var style: StyleBoxFlat = styles.lit if st == 3 else (styles.open if st == 2 else styles.dim)
	cv.draw_style_box(style, r)
	var l: float = float(lift.get(id, 0.0))
	if id == selected or l > .05:
		cv.draw_rect(r.grow(3.0), Color(AMBER if st == 3 else INK, .35 * l + (.25 if id == selected else 0.0)), false, 1.2)
	var compact: bool = r.size.x < 100.0 and not trunk
	# The branch's tint runs down the left edge; its glyph sits beside the name.
	var tint: Color = tint_of(id)
	var hum: float = .55 + .35 * sin(clock * 4.0 + r.position.y * .03)
	cv.draw_rect(Rect2(r.position + Vector2(2, 4), Vector2(2.5, r.size.y - 8)), Color(tint, (hum if st == 3 else (.45 if st == 2 else .18)) * b))
	var icon_r: float = clampf(r.size.y * (.2 if trunk else .19), 5.0, 11.0) if not compact else clampf(r.size.y * .17, 4.5, 7.0)
	var die := Rect2(r.position + Vector2(7, r.size.y * .5 - icon_r - 2.0), Vector2(icon_r * 2.0 + 4.0, icon_r * 2.0 + 4.0))
	var glyph_col: Color = Color(tint, (.95 if st == 3 else (.75 if st == 2 else .3)) * b)
	if st == 3:
		cv.draw_circle(die.get_center(), icon_r * 1.25, Color(tint, .12 * b))
	draw_glyph(cv, branch_of(id), die.get_center(), icon_r, glyph_col)
	var font: Font = cfont
	var ink: Color = Color(INK, (.95 if st >= 2 else .38) * b)
	var tx: float = die.end.x + (5 if not compact else 3)
	var w: float = r.end.x - tx - 4
	var tall: bool = r.size.y >= 38.0
	draw_text_fit(Vector2(tx, r.position.y + (r.size.y * .44 if tall else r.size.y * .5 + title_size * .36)), title_of(id), w, title_size, ink)
	if not tall:
		return
	var foot: float = r.end.y - r.size.y * .16
	if trunk:
		var pop: float = float(bump.get(id, 0.0))
		cv.draw_string(font, Vector2(tx, foot), level_text(id), HORIZONTAL_ALIGNMENT_LEFT, w, int(level_size + 5 * pop), Color(AMBER.lerp(Color.WHITE, pop * .6), .95 * b))
	elif st == 2:
		var can: bool = Data.wallet(sim, id) >= price(id)
		cv.draw_string(font, Vector2(tx, foot), cost_text(id), HORIZONTAL_ALIGNMENT_LEFT, w, small, Color(AMBER if can else INK, (.85 if can else .35) * b))
	elif st == 1 and Data.row_of(id) >= 0:
		cv.draw_string(font, Vector2(tx, foot), gate_text(id), HORIZONTAL_ALIGNMENT_LEFT, w, small, Color(1, 1, 1, .28 * b))

func level_text(id: String) -> String:
	# The machines' bus has no level to show.
	return "" if Data.free_row(trunk_key(id)) else "Lv.%d" % int(sim.levels.get(trunk_key(id), 0))

func gate_text(id: String) -> String:
	# What a locked chip waits for: its trunk's level, or for the machines their chapter.
	var row: int = Data.row_of(id)
	if str(Data.ROWS[row].trunk) == Data.MACHINES:
		return game.words("第 %d 章", "Ch. %d") % (Data.rig_stage(id) + 1)
	if str(Data.ROWS[row].trunk) == Data.BODIES:
		return game.words("需要先获得天体", "Needs a body") if sim.total_bodies() == 0 else ""
	return "Lv.%d" % Data.need_level(id)

func draw_text_fit(p: Vector2, text: String, w: float, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	# Shrink a label until it fits its chip instead of clipping it.
	var fs: int = font_size
	while fs > 8 and game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	cv.draw_string(cfont, p, text, align, w, fs, color)

func draw_core_die(c: Vector2, cell: float, a: float) -> void:
	for cy in range(5):
		for cx in range(5):
			var d: float = Vector2(cx - 2, cy - 2).length()
			var wave: float = .5 + .5 * sin(clock * 3.0 - d * 1.2)
			cv.draw_rect(Rect2(c + Vector2((cx - 2.5) * cell + 1, (cy - 2.5) * cell + 1), Vector2(cell - 2, cell - 2)), Color(AMBER, (.18 + .55 * wave) * a))

func draw_core_round() -> void:
	var a: float = board_alpha()
	var l: float = float(lift.get("core", 0.0))
	cv.draw_circle(core_c, core_r + 3.0 * l, Color(.13, .11, .07, a))
	cv.draw_arc(core_c, core_r + 3.0 * l, 0, TAU, 72, Color(AMBER, .95 * a), 1.6, true)
	cv.draw_arc(core_c, core_r - 7.0, clock * .6, clock * .6 + PI * 1.3, 48, Color(AMBER, .45 * a), 1.0, true)
	draw_core_die(core_c + Vector2(0, 4), 10.0, a)
	cv.draw_string(cfont, core_c + Vector2(-40, -core_r + 22), game.words("核心", "CORE"), HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(INK, .9 * a))

func draw_hive() -> void:
	var a: float = board_alpha()
	if hive_bg.size() > 1:
		cv.draw_multiline(hive_bg, Color(1, 1, 1, .045 * a), 1.0)
	# Live links: the shared edge between two powered neighbours glows.
	for id in order:
		if state(id) == 0 or boot(id) <= 0.0:
			continue
		for seg in segs[id]:
			var from: Vector2 = seg[0]
			var to: Vector2 = seg[seg.size() - 1]
			var parent_lit: bool = true
			var d: float = from.distance_to(to)
			var mid: Vector2 = (from + to) * .5
			var across: Vector2 = (to - from).normalized().orthogonal() * HEX_R * .5
			if d > HEX_R * 1.9:
				# Not neighbours: a thin conduit across the gap.
				cv.draw_dashed_line(from, to, Color(AMBER, .3 * a) if state(id) == 3 else Color(1, 1, 1, .12 * a), 1.2, 6.0)
				continue
			var col: Color = Color(AMBER, .9 * a) if state(id) == 3 and parent_lit else (Color(INK, .35 * a) if state(id) == 2 else Color(1, 1, 1, .07 * a))
			cv.draw_line(mid - across, mid + across, col, 3.0 if state(id) == 3 else 1.5, true)
	# Far from the cursor first, so the cells turning toward it sit on top.
	var sorted: Array[String] = order.duplicate()
	if mouse_c.x > -9000.0:
		sorted.sort_custom(func(p, r2): return node_center(p).distance_squared_to(mouse_c) > node_center(r2).distance_squared_to(mouse_c))
	draw_core_hive()
	for id in sorted:
		draw_cell(id)

func cell_lean(c: Vector2) -> Array:
	# How a cell turns toward the cursor: [direction, angle, pull].
	if mouse_c.x < -9000.0 or not motion():
		return [Vector2.RIGHT, 0.0, 0.0]
	var v: Vector2 = mouse_c - c
	var d: float = v.length()
	var f: float = clampf(1.0 - d / 300.0, 0.0, 1.0)
	f = f * f
	return [v / maxf(d, 1.0), .75 * f * lamp_a, 5.0 * f * lamp_a]

func ripple_at(c: Vector2) -> float:
	var glow: float = 0.0
	for rp in ripples:
		var age: float = float(rp.age)
		var front: float = age * 520.0
		var d: float = c.distance_to(rp.p)
		glow += exp(-pow((d - front) / 46.0, 2.0)) * (1.0 - age / 1.1) * float(rp.big)
	return glow

func draw_cell(id: String) -> void:
	var st: int = state(id)
	var b: float = boot(id)
	if st == 0 or b <= 0.0:
		return
	var c: Vector2 = node_center(id)
	var lean: Array = cell_lean(c)
	var dir: Vector2 = lean[0]
	var ang: float = lean[1]
	var l: float = float(lift.get(id, 0.0))
	var flip: float = 0.0
	if flips.has(id):
		flip = clampf((clock - float(flips[id])) / .5, 0.0, 1.0)
	var turn: float = absf(cos(flip * PI))  # the cell turns over: edge-on halfway through
	var centre: Vector2 = c + dir * float(lean[2]) + Vector2(sin(float(deny.get(id, 0.0)) * 60.0) * 4.0 * float(deny.get(id, 0.0)) / .35, 0)
	var r: float = (HEX_R - 4.5) * (1.0 + .06 * l) * (.9 + .1 * b)
	var raw: PackedVector2Array = hex_points(Vector2.ZERO, r)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var base: Color = Color(.12, .1, .065) if st == 3 else (Color(.09, .09, .085) if st == 2 else Color(.068, .068, .065))
	var glow: float = ripple_at(c) * .5 + float(flash.get(id, 0.0)) * .5
	for p in raw:
		# Perspective lean: the side facing the cursor comes forward, the far side recedes.
		var along: float = p.dot(dir)
		var leaned: Vector2 = p * (1.0 + along / r * sin(ang) * .18)
		if flip > 0.0:
			leaned.x *= turn
		pts.append(centre + leaned)
		var shade: float = 1.0 + along / r * sin(ang) * .9 + glow
		cols.append(Color(base.r * shade + glow * .25, base.g * shade + glow * .2, base.b * shade + glow * .1, .96 * b))
	# Thickness under the tile, then the tile.
	var under := PackedVector2Array()
	for p2 in pts:
		under.append(p2 + Vector2(0, 5))
	cv.draw_colored_polygon(under, Color(0, 0, 0, .55 * b))
	cv.draw_polygon(pts, cols)
	var rim := PackedVector2Array(pts)
	rim.append(pts[0])
	var rim_col: Color = Color(AMBER, (.85 + .15 * glow) * b) if st == 3 else (Color(INK, .55 * b) if st == 2 else Color(1, 1, 1, .2 * b))
	cv.draw_polyline(rim, rim_col, 1.4 if id != selected else 2.4, true)
	if turn < .25:
		return
	var font: Font = cfont
	var w: float = r * 1.5
	var ink: Color = Color(INK, (.95 if st >= 2 else .38) * b * turn)
	draw_text_fit(centre + Vector2(-w * .5, -2), title_of(id), w, 12 if id.begins_with("T:") else 11, ink, HORIZONTAL_ALIGNMENT_CENTER)
	var line: String = ""
	var line_col: Color = Color(1, 1, 1, .3 * b)
	if id.begins_with("T:"):
		var pop: float = float(bump.get(id, 0.0))
		line = level_text(id)
		line_col = Color(AMBER.lerp(Color.WHITE, pop * .6), .95 * b)
	elif st == 2:
		line = cost_text(id)
		line_col = Color(AMBER, .85 * b) if Data.wallet(sim, id) >= price(id) else Color(INK, .35 * b)
	elif st == 1 and Data.row_of(id) >= 0:
		line = gate_text(id)
	if line != "":
		cv.draw_string(font, centre + Vector2(-w * .5, 16), line, HORIZONTAL_ALIGNMENT_CENTER, w, 11 if not id.begins_with("T:") else 13, Color(line_col, line_col.a * turn))
	# The branch glyph crowns the cell.
	var tint: Color = tint_of(id)
	draw_glyph(cv, branch_of(id), centre + Vector2(0, -r * .5), r * .16, Color(tint, (.95 if st == 3 else (.7 if st == 2 else .3)) * b * turn))

func draw_core_hive() -> void:
	var a: float = board_alpha()
	var lean: Array = cell_lean(core_c)
	var centre: Vector2 = core_c + Vector2(lean[0]) * float(lean[2]) * .4
	for d in [Vector2i.ZERO] + HEX_DIRS:
		var p: Vector2 = centre + hex_px(d)
		var glow: float = ripple_at(p) * .4
		var pts: PackedVector2Array = hex_points(p, HEX_R - 3.0)
		cv.draw_colored_polygon(pts, Color(.13 + glow * .2, .11 + glow * .15, .07, a))
		var rim := PackedVector2Array(pts)
		rim.append(pts[0])
		cv.draw_polyline(rim, Color(AMBER, .55 * a), 1.2, true)
	draw_core_die(centre + Vector2(0, 6), 11.0, a)
	cv.draw_string(cfont, centre + Vector2(-50, -HEX_R * 1.1), game.words("核心", "CORE"), HORIZONTAL_ALIGNMENT_CENTER, 100, 13, Color(INK, .9 * a))

# --- additive light (inside the viewport) ---

func draw_fx() -> void:
	gl.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * q)
	var flow: float = fmod(clock * 70.0, DASH_GAP)
	var dashes := PackedVector2Array()
	var hive: bool = layout_name == "hive"
	var raised: float = 0.0 if layout_name != "board" else 1.0
	for id in order:
		var st: int = state(id)
		var b: float = boot(id)
		if st == 0 or b <= 0.0 or hive:
			continue
		var lens: Array = seg_len[id]
		var i: int = 0
		for seg in segs[id]:
			var total: float = float(lens[i]) * minf(b, float(charge.get(id, 1.0)))
			if st == 3:
				gl.draw_polyline(seg if total >= float(lens[i]) else part_of(seg, 0.0, total), Color(AMBER, .09), 7.0 + 4.0 * raised, true)
				var d: float = flow
				while d < total:
					dashes.append(point_on(seg, d))
					dashes.append(point_on(seg, minf(total, d + 9.0)))
					d += DASH_GAP
			elif charge.has(id):
				glow_at(point_on(seg, total), 9.0, Color(1, 1, 1, .7))
			i += 1
	if dashes.size() > 1:
		gl.draw_multiline(dashes, Color(1, .88, .6, .55), 2.4)
	for id in order:
		if state(id) != 3 or boot(id) < 1.0:
			continue
		var r: Rect2 = chip_rect(id)
		var hum: float = .5 + .5 * sin(clock * 3.0 + r.position.y * .05)
		var spot: Vector2 = r.get_center() if hive else Vector2(r.position.x + 13, r.get_center().y - raised * 14.0)
		glow_at(spot, 18.0 if not hive else 30.0, Color(AMBER, (.14 + .1 * hum) * (1.0 if not hive else .7)))
		var fl: float = float(flash.get(id, 0.0))
		if fl > 0.0:
			glow_at(r.get_center(), 40.0 + 60.0 * (1.0 - fl), Color(1, .9, .7, .9 * fl))
	glow_at(core_c, core_r * 1.4, Color(AMBER, .28 + .1 * sin(clock * 2.2)))
	var focus: String = hover if hover != "" else selected
	if paths.has(focus):
		var route: PackedVector2Array = paths[focus]
		var rl: float = length_of(route)
		gl.draw_polyline(route, Color(1, .9, .7, .07 + .04 * sin(clock * 5.0)), 5.0, true)
		var run: float = fmod(clock * 640.0, rl + 240.0)
		for j in range(8):
			glow_at(point_on(route, clampf(run - j * 12.0, 0.0, rl)), 8.0 - j * .8, Color(1, .92, .75, .7 - j * .08))
	match layout_name:
		"wafer":
			# A radar sweep turns round the wafer.
			if intro > 1.0 and motion():
				var a0: float = clock * .9
				var fan := PackedVector2Array([core_c])
				var fan_c := PackedColorArray([Color(1, .9, .7, 0)])
				for j in range(9):
					fan.append(core_c + Vector2.from_angle(a0 - j * .06) * (canvas.x * .5 - 10.0))
					fan_c.append(Color(1, .88, .6, .07 * (1.0 - j / 8.0)))
				gl.draw_polygon(fan, fan_c)
		"board":
			var sweep: float = fmod(clock, 5.5) / 1.4
			if sweep < 1.0 and intro > 1.2:
				var bx: float = lerpf(-200.0, canvas.x + 200.0, sweep)
				var band := PackedVector2Array([Vector2(bx - 70, 0), Vector2(bx + 20, 0), Vector2(bx + 20 - 220, canvas.y), Vector2(bx - 70 - 220, canvas.y)])
				var mid := Color(1, .95, .85, .05 * sin(sweep * PI))
				gl.draw_polygon(band, PackedColorArray([Color(1, 1, 1, 0), mid, mid, Color(1, 1, 1, 0)]))
		"hive":
			for rp in ripples:
				var age: float = float(rp.age)
				gl.draw_arc(rp.p, age * 520.0, 0, TAU, 72, Color(1, .88, .6, .22 * (1.0 - age / 1.1) * float(rp.big)), 2.0, true)
	# The cursor's reticle, lying on the board.
	if mouse_c.x > -9000.0 and motion():
		var rr: float = 16.0 + 2.0 * sin(clock * 6.0)
		for j in range(3):
			var s0: float = clock * 2.0 + j * TAU / 3.0
			gl.draw_arc(mouse_c, rr, s0, s0 + .8, 10, Color(1, .9, .7, .5 * lamp_a), 1.4, true)
		glow_at(mouse_c, 26.0, Color(1, .85, .55, .16 * lamp_a))
	if intro < 2.4 and motion() and not hive:
		for id in order:
			var b2: float = boot(id)
			if b2 > 0.0 and b2 < 1.0:
				var seg2: PackedVector2Array = segs[id][0]
				glow_at(point_on(seg2, float(seg_len[id][0]) * b2), 10.0, Color(AMBER, .8))
	for p in pulses:
		var path2: PackedVector2Array = p.path
		var big: float = float(p.big)
		var head: Vector2 = point_on(path2, float(p.d))
		var beads: int = 11 if big > 0.0 else 6
		for j in range(1, beads):
			var qq: Vector2 = point_on(path2, maxf(0.0, float(p.d) - j * (5.0 + big * 10.0)))
			var tail: float = 1.0 - float(j) / beads
			glow_at(qq, (3.0 + big * 12.0) * (.3 + .7 * tail), Color(AMBER, (.45 + big * .45) * tail))
		if big > 0.0:
			glow_at(head, 22.0 + big * 30.0, Color(1, .8, .45, .35))
		glow_at(head, 5.0 + big * 22.0, Color(1, .97, .85, 1.0 if big > 0.0 else .55))
	for sh in shocks:
		if float(sh.age) < 0.0:
			continue
		var q2: float = float(sh.age) / .7
		var rad: float = 14.0 + (60.0 + 40.0 * float(sh.big)) * (1.0 - pow(1.0 - q2, 3.0))
		gl.draw_arc(sh.p, rad, 0, TAU, 48, Color(1, .9, .7, (1.0 - q2) * .35), 1.0 + 1.5 * (1.0 - q2), true)
		glow_at(sh.p, rad * .9, Color(1, .85, .55, (1.0 - q2) * (1.0 - q2) * .35))
	for sp in sparks:
		var life: float = 1.0 - float(sp.age) / float(sp.life)
		glow_at(sp.p, 3.0 + 3.0 * life, Color(1, .85, .5, life))
	gl.draw_set_transform(Vector2.ZERO)

func glow_at(p: Vector2, r: float, color: Color) -> void:
	gl.draw_texture_rect(glow_tex, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, color)

# --- flat light over the tilted board ---

func draw_overlay() -> void:
	draw_floaters()
	draw_close_up()
	draw_frame_hud()
	draw_viewfinder()
	draw_hologram()

func draw_floaters() -> void:
	# "+N levels" rising off the chip that just lit, amber, a little larger as it lands.
	for f in floaters:
		var age: float = float(f.age)
		if age < 0.0 or not rects.has(str(f.id)):
			continue
		var q: float = clampf(age / 1.1, 0.0, 1.0)
		var at_p: Vector2 = project(node_center(str(f.id)))
		var pop: float = 1.0 + .5 * exp(-age * 9.0)
		var size: int = int(26.0 * pop)
		var text: String = str(f.text)
		var w: float = game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var alpha: float = 1.0 - smoothstep(.6, 1.1, age)
		var p: Vector2 = at_p + Vector2(-w * .5, -34.0 - 46.0 * (1.0 - pow(1.0 - q, 2.0)))
		overlay.draw_string_outline(game.font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, .7 * alpha))
		overlay.draw_string(game.font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(AMBER.lerp(Color.WHITE, .3 * exp(-age * 6.0)), alpha))

func draw_viewfinder() -> void:
	# Tracking HUD: brackets close in on whatever the cursor rests over, a scan line runs
	# down it once, range ticks run out to the frame; the label decrypts.
	if not rects.has(track) or intro < .6:
		return
	if not Rect2(at(BOARD.position), BOARD.size * k()).has_point(project(node_center(track))):
		return
	var s: float = k()
	var a: float = clampf((intro - .6) / .4, 0.0, 1.0)
	var lock: float = clampf(track_t / .3, 0.0, 1.0)
	lock = 1.0 - pow(1.0 - lock, 3.0)
	var r: Rect2 = Rect2(rects[track])
	if layout_name == "board" and track != "core":
		# Blocks stand up off the board: frame the raised top face.
		r.position.y -= 10.0 + 16.0 * float(lift.get(track, 0.0))
	var c: Vector2 = project(r.get_center())
	var quad: Array[Vector2] = [project(r.position), project(Vector2(r.end.x, r.position.y)), project(r.end), project(Vector2(r.position.x, r.end.y))]
	var spread: float = (1.0 - lock) * 40.0 * s + 6.0 * s
	var col := Color(AMBER, .9 * a)
	for i in range(4):
		var p: Vector2 = quad[i]
		var corner: Vector2 = p + (p - c).normalized() * spread
		var to_next: Vector2 = (quad[(i + 1) % 4] - p).normalized()
		var to_prev: Vector2 = (quad[(i + 3) % 4] - p).normalized()
		overlay.draw_line(corner, corner + to_next * 12.0 * s, col, 1.6 * s, true)
		overlay.draw_line(corner, corner + to_prev * 12.0 * s, col, 1.6 * s, true)
	var frame := Rect2(at(BOARD.position), BOARD.size * s)
	var tick := Color(AMBER, .14 * a)
	var gap: float = spread + 14.0 * s
	overlay.draw_line(Vector2(frame.position.x, c.y), Vector2(minf(quad[0].x, quad[3].x) - gap, c.y), tick, 1.0)
	overlay.draw_line(Vector2(maxf(quad[1].x, quad[2].x) + gap, c.y), Vector2(frame.end.x, c.y), tick, 1.0)
	overlay.draw_line(Vector2(c.x, frame.position.y), Vector2(c.x, minf(quad[0].y, quad[1].y) - gap), tick, 1.0)
	overlay.draw_line(Vector2(c.x, maxf(quad[2].y, quad[3].y) + gap), Vector2(c.x, frame.end.y), tick, 1.0)
	var scan: float = (track_t - .1) / .45
	if scan > 0.0 and scan < 1.0:
		overlay.draw_line(quad[0].lerp(quad[3], scan), quad[1].lerp(quad[2], scan), Color(1, .92, .7, .8 * a * sin(scan * PI)), 2.0 * s, true)
	var st: int = state(track)
	var mark: String = "TRACKING" if st >= 2 else "LOCKED"
	var label: String = "%s  ·  %s" % [mark, decrypt(title_of(track), track_t, 24.0) if motion() else title_of(track)]
	# In a close-up the caption names the subject; the small tags step aside.
	var tags: float = a * (1.0 - close_u)
	if tags > .01:
		var top_y: float = minf(quad[0].y, quad[1].y) - spread - 8.0 * s
		overlay.draw_string(game.font, Vector2(quad[0].x - spread, top_y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(RED if st < 2 else AMBER, .8 * tags))
		var cc: Vector2 = node_center(track)
		overlay.draw_string(game.font, Vector2(quad[0].x - spread, maxf(quad[2].y, quad[3].y) + spread + 14.0 * s), "X %04d  Y %04d" % [int(cc.x), int(cc.y)], HORIZONTAL_ALIGNMENT_LEFT, -1, int(9 * s), Color(AMBER, .45 * tags * lock))

func draw_close_up() -> void:
	# The close-up as a film shot: letterbox bars slide in, a lower-third caption names
	# the subject - file number, decrypting name, live status.
	var cs: float = close_u * close_u * (3.0 - 2.0 * close_u)
	if cs < .01:
		return
	var s: float = k()
	var frame := Rect2(at(BOARD.position), BOARD.size * s)
	var bar: float = 58.0 * s * cs
	overlay.draw_rect(Rect2(frame.position, Vector2(frame.size.x, bar)), Color(0, 0, 0, .9))
	overlay.draw_rect(Rect2(Vector2(frame.position.x, frame.end.y - bar), Vector2(frame.size.x, bar)), Color(0, 0, 0, .9))
	var id: String = close_id if close_id != "" else track
	if not rects.has(id):
		return
	var font: Font = game.font
	var cam: String = "CAM-%02d  ·  CLOSE-UP  ·  %s" % [SECTORS.find(trunk_of(id)) + 2, dossier_code(id)]
	var cw: float = font.get_string_size(cam, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s)).x
	overlay.draw_string(font, Vector2(frame.get_center().x - cw * .5, frame.position.y + bar - 22.0 * s), cam, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(INK, .5 * cs))
	var st: int = state(id)
	var slide: float = (1.0 - cs) * 40.0 * s
	var x: float = frame.position.x + 34.0 * s - slide
	var y: float = frame.end.y - bar - 30.0 * s
	var head: String = ("TARGET ACQUIRED" if st >= 2 else "TARGET LOCKED") + "   #" + dossier_code(id)
	overlay.draw_string(font, Vector2(x, y - 64.0 * s), head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(RED if st < 2 else AMBER, .85 * cs))
	var rule: float = minf(1.0, close_t / .5) * 260.0 * s
	overlay.draw_line(Vector2(x, y - 56.0 * s), Vector2(x + rule, y - 56.0 * s), Color(AMBER, .5 * cs), 1.0)
	var caption: String = decrypt(title_of(id), close_t - .1, 16.0)
	overlay.draw_string(font, Vector2(x + 2.0 * s, y - 20.0 * s + 2.0 * s), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, int(32 * s), Color(0, 0, 0, .7 * cs))
	overlay.draw_string(font, Vector2(x, y - 20.0 * s), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, int(32 * s), Color(INK, cs))
	var line: String
	if st == 3:
		line = game.words("已通电", "ONLINE") + (("   " + level_text(id)) if id.begins_with("T:") else "")
	elif st == 2:
		line = game.words("可建立连接", "AVAILABLE") + "   $" + Catalog.number(price(id))
	else:
		line = game.words("已封锁", "LOCKED")
		var reqs: Array = requirement_lines(id)
		for r in reqs:
			if not bool(r[1]):
				line += "   " + str(r[0])
				break
	overlay.draw_string(font, Vector2(x, y + 4.0 * s), line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color(AMBER if st >= 2 else RED, .9 * cs))

func draw_frame_hud() -> void:
	# Surveillance frame: corner marks, a recording timecode, zoom readout, the minimap.
	var s: float = k()
	var a: float = clampf((intro - .2) / .4, 0.0, 1.0)
	if a <= 0.0:
		return
	var frame := Rect2(at(BOARD.position), BOARD.size * s)
	var col := Color(AMBER, .4 * a)
	var arm: float = 22.0 * s
	for corner in [[frame.position, Vector2(1, 1)], [Vector2(frame.end.x, frame.position.y), Vector2(-1, 1)], [Vector2(frame.position.x, frame.end.y), Vector2(1, -1)], [frame.end, Vector2(-1, -1)]]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		overlay.draw_line(p, p + Vector2(d.x * arm, 0), col, 1.5 * s)
		overlay.draw_line(p, p + Vector2(0, d.y * arm), col, 1.5 * s)
	var font: Font = game.font
	var t: float = clock + 3600.0 * 3.0 + 60.0 * 14.0
	var code: String = "%02d:%02d:%02d:%02d" % [int(t / 3600.0) % 24, int(t / 60.0) % 60, int(t) % 60, int(fmod(t, 1.0) * 24.0)]
	var pad := Vector2(14, 20) * s
	if fmod(clock, 1.0) < .6:
		overlay.draw_circle(frame.position + pad + Vector2(4, -4) * s, 4.0 * s, Color(RED, .9 * a))
	overlay.draw_string(font, frame.position + pad + Vector2(14, 0) * s, "REC  " + code, HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(INK, .6 * a))
	# (TODO 440: the ZOOM / SG / layout readout is gone.)
	# Minimap: every chip as a dot, the camera's view as a box.
	a *= 1.0 - close_u
	if a <= .01:
		return
	var mm := Rect2(frame.end - Vector2(196, 138) * s, Vector2(180, 122) * s)
	overlay.draw_rect(mm, Color(.02, .02, .02, .78 * a))
	overlay.draw_rect(mm, Color(AMBER, .3 * a), false, 1.0)
	var src: Rect2 = fit_box.grow(10)
	var scale_m: float = minf(mm.size.x / src.size.x, mm.size.y / src.size.y) / s
	var origin: Vector2 = mm.get_center() - src.get_center() * scale_m * s
	for dot in map_dots:
		var id: String = dot[0]
		var st2: int = state(id)
		if st2 == 0:
			continue
		var mp: Vector2 = origin + Vector2(dot[1]) * scale_m * s
		var dc: Color = Color(AMBER, .9 * a) if st2 == 3 else (Color(INK, .6 * a) if st2 == 2 else Color(1, 1, 1, .18 * a))
		overlay.draw_rect(Rect2(mp - Vector2.ONE * 1.5 * s, Vector2.ONE * 3.0 * s), dc)
	var seen := Rect2(anchor + (BOARD.position - anchor) / cam_zoom, BOARD.size / cam_zoom)
	var box_m := Rect2(origin + seen.position * scale_m * s, seen.size * scale_m * s).intersection(mm)
	overlay.draw_rect(box_m, Color(AMBER, .85 * a), false, 1.2)
	overlay.draw_string(font, mm.position + Vector2(6, -6) * s, "SAT-VIEW", HORIZONTAL_ALIGNMENT_LEFT, -1, int(9 * s), Color(AMBER, .5 * a))

func draw_hologram() -> void:
	# Board layout: the chip under the cursor projects an upright hologram of itself.
	if layout_name != "board" or hover == "" or hover == "core" or not rects.has(hover) or cam_zoom > 1.3:
		return
	var l: float = float(lift.get(hover, 0.0))
	if l < .05:
		return
	var s: float = k()
	var r: Rect2 = rects[hover]
	var foot: Vector2 = project(Vector2(r.get_center().x, r.position.y - 20.0))
	var top: Vector2 = foot + Vector2(0, -54.0 * s * l)
	var font: Font = game.font
	var title: String = title_of(hover)
	var st: int = state(hover)
	var sub: String = level_text(hover) if hover.begins_with("T:") else (cost_text(hover) if st == 2 else (game.words("已通电", "Powered") if st == 3 else ""))
	var w: float = maxf(150.0, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s)).x + 36.0 * s)
	var card := Rect2(top - Vector2(w * .5, 54.0 * s), Vector2(w, 50.0 * s))
	var flicker: float = (.85 + .15 * sin(clock * 37.0)) * l
	overlay.draw_line(foot, top, Color(AMBER, .5 * flicker), 1.5 * s, true)
	overlay.draw_rect(card, Color(.06, .05, .03, .82 * flicker))
	overlay.draw_rect(card, Color(AMBER, .75 * flicker), false, 1.0)
	var y: float = card.position.y + 4.0 * s
	while y < card.end.y:
		overlay.draw_line(Vector2(card.position.x, y), Vector2(card.end.x, y), Color(AMBER, .05 * flicker), 1.0)
		y += 4.0 * s
	overlay.draw_string(font, card.position + Vector2(14, 22) * s, title, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * s), Color(INK, flicker))
	if sub != "":
		overlay.draw_string(font, card.position + Vector2(14, 42) * s, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(AMBER, .9 * flicker))
