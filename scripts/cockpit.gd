extends Control
# The command deck (docs/COCKPIT_UI.md). Owns two full-screen layers between the battlefield
# and the HUD instruments: the curved glass (assets/cockpit_glass.gdshader reads everything
# drawn below it and bends it) and the housing (assets/cockpit_frame.gdshader: bezels, the
# hanging nameplate and the deck, in one of four builds by chapter). It also answers where the
# cursor really points through the glass (glass_map), raises the deck for menus, sweeps a new
# build in when the war outgrows the old one, and lights up for the big moments.

const BEND := 0.03            # glass curvature (cockpit_glass.gdshader `bend` uses the same)
const TOP_H := 26.0
const SIDE_W := 18.0
const DECK_H := 140.0         # in battle
const DECK_MENU := 250.0      # with a menu open over the battle
const DECK_SCENE := 12.0      # under full-screen menus (title, chapter select, star chart, circuit)
# Draw order (z_index): full-screen menus 0 < veil 40 < glass sheen 45 < housing 50 < HUD 60
# < menu sheets 70 < click sparks 80 < cursor 100. The HUD drops under full-screen menus.
const Z_VEIL := 40
const Z_SHEEN := 45
const Z_HOUSING := 50
const Z_HUD := 60
const Z_SHEET := 70
const PLATE_W := 380.0
const PLATE_H := 30.0
const MORPH_TIME := 1.6

var game: Control
var glass: ColorRect
var housing: ColorRect
var sheen: ColorRect
var sheen_mat: ShaderMaterial
var scene: bool = false      # a full-screen menu is up
var copy: BackBufferCopy
var glass_mat: ShaderMaterial
var frame_mat: ShaderMaterial
var tier: int = 0
var from_tier: int = 0
var morph: float = 1.0
var deck_h: float = DECK_H
var dim: float = 0.0
var glitch: float = 0.0
var alarm: float = 0.0
var heat: float = 0.0
var converge: float = 0.0
var wave_beat: float = 0.0
var clock: float = 0.0
var bend_on: bool = true

static func tier_of(stage: int) -> int:
	# Ground command post, orbital station, starship bridge, cosmic console.
	if stage <= 1:
		return 0
	if stage <= 4:
		return 1
	if stage <= 7:
		return 2
	return 3

func setup(main: Control) -> void:
	game = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	copy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	glass = ColorRect.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = preload("res://assets/cockpit_glass.gdshader")
	glass.material = glass_mat
	add_child(glass)
	housing = ColorRect.new()
	housing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	housing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame_mat = ShaderMaterial.new()
	frame_mat.shader = preload("res://assets/cockpit_frame.gdshader")
	housing.material = frame_mat
	housing.z_index = Z_HOUSING
	add_child(housing)
	sheen = ColorRect.new()
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheen_mat = ShaderMaterial.new()
	sheen_mat.shader = preload("res://assets/cockpit_sheen.gdshader")
	sheen.material = sheen_mat
	sheen.z_index = Z_SHEEN
	sheen.visible = false
	add_child(sheen)
	tier = tier_of(int(game.sim.stage))
	from_tier = tier

func glass_map(p: Vector2) -> Vector2:
	# What the cursor at screen point p sees through the glass (screen px of the scene below).
	if not bend_on or size.x <= 0.0:
		return p
	var c: Vector2 = p / size * 2.0 - Vector2.ONE
	var r2: float = c.dot(c)
	c *= 1.0 + BEND * r2 * r2
	return (c + Vector2.ONE) * .5 * size

func window_rect() -> Rect2:
	# The glass opening in battle (screen px).
	return Rect2(Vector2(SIDE_W, TOP_H), Vector2(size.x - SIDE_W * 2.0, size.y - TOP_H - DECK_H))

func on_frame(p: Vector2) -> bool:
	# Over the housing (no battlefield click lands there).
	var r: Rect2 = Rect2(Vector2(SIDE_W, TOP_H), Vector2(size.x - SIDE_W * 2.0, size.y - TOP_H - deck_h))
	if not r.has_point(p):
		return true
	return absf(p.x - size.x * .5) < PLATE_W * .5 - maxf(p.y - TOP_H, 0.0) * .9 and p.y < TOP_H + PLATE_H

func breach() -> void:
	alarm = 1.0
	glitch = maxf(glitch, .7)

func interference(amount: float) -> void:
	glitch = maxf(glitch, amount)

func new_wave() -> void:
	wave_beat = 1.0

func _process(delta: float) -> void:
	if game == null:
		return
	clock += delta
	var motion: bool = bool(game.ui_motion)
	var want_tier: int = tier_of(int(game.sim.stage))
	if want_tier != tier:
		# The war outgrew the deck: the new build sweeps in from the top.
		from_tier = tier
		tier = want_tier
		morph = 0.0 if motion else 1.0
		glitch = maxf(glitch, .5)
	morph = minf(1.0, morph + delta / MORPH_TIME)
	# The ending is its own film: the deck steps aside.
	var film: bool = is_instance_valid(game.cinema) and game.cinema.ending_active()
	housing.visible = not film
	glass.visible = not film
	scene = str(game.menu) in ["title", "shop"]
	sheen.visible = scene and not film
	var menu_open: bool = str(game.menu) != "" and not scene
	game.ui.z_index = Z_HUD if not scene else 0
	if is_instance_valid(game.toast):
		game.toast.z_index = Z_HUD - 5 if scene or menu_open else 0
	var deck_goal: float = DECK_SCENE if scene else (DECK_MENU if menu_open else DECK_H)
	deck_h = lerpf(deck_h, deck_goal, 1.0 - exp(-(7.0 if motion else 60.0) * delta))
	dim = lerpf(dim, .75 if menu_open else 0.0, 1.0 - exp(-6.0 * delta))
	var sim = game.sim
	heat = lerpf(heat, 1.0 if float(sim.overload_t) > 0.0 else 0.0, 1.0 - exp(-6.0 * delta))
	converge = lerpf(converge, 1.0 if sim.mode in ["wave", "boss"] and sim.ultimate_ready() else 0.0, 1.0 - exp(-4.0 * delta))
	glitch = maxf(0.0, glitch - delta * 1.8)
	alarm = maxf(0.0, alarm - delta * 1.5)
	wave_beat = maxf(0.0, wave_beat - delta * 1.1)
	var m: Vector2 = get_local_mouse_position()
	glass_mat.set_shader_parameter("view_size", size)
	glass_mat.set_shader_parameter("bend", BEND if bend_on else 0.0)
	glass_mat.set_shader_parameter("mouse", m)
	glass_mat.set_shader_parameter("time", clock)
	glass_mat.set_shader_parameter("glitch", glitch if motion else 0.0)
	glass_mat.set_shader_parameter("dim", dim)
	glass_mat.set_shader_parameter("heat", heat)
	glass_mat.set_shader_parameter("alarm", alarm)
	glass_mat.set_shader_parameter("scan", 1.0 if motion else .4)
	sheen_mat.set_shader_parameter("view_size", size)
	sheen_mat.set_shader_parameter("mouse", m)
	sheen_mat.set_shader_parameter("time", clock)
	sheen_mat.set_shader_parameter("scan", 1.0 if motion else .4)
	frame_mat.set_shader_parameter("view_size", size)
	frame_mat.set_shader_parameter("top_h", TOP_H)
	frame_mat.set_shader_parameter("side_w", SIDE_W)
	frame_mat.set_shader_parameter("deck_h", deck_h)
	frame_mat.set_shader_parameter("plate_w", PLATE_W)
	frame_mat.set_shader_parameter("plate_h", PLATE_H)
	frame_mat.set_shader_parameter("tier", float(tier))
	frame_mat.set_shader_parameter("from_tier", float(from_tier))
	frame_mat.set_shader_parameter("morph", morph)
	frame_mat.set_shader_parameter("time", clock)
	frame_mat.set_shader_parameter("mouse", m)
	frame_mat.set_shader_parameter("heat", heat)
	frame_mat.set_shader_parameter("alarm", alarm)
	frame_mat.set_shader_parameter("converge", converge)
	frame_mat.set_shader_parameter("wave_beat", wave_beat)
	if is_instance_valid(game.shade) and game.shade.material is ShaderMaterial:
		var veil: ShaderMaterial = game.shade.material
		veil.set_shader_parameter("view_size", size)
		veil.set_shader_parameter("top_h", TOP_H)
		veil.set_shader_parameter("side_w", SIDE_W)
		veil.set_shader_parameter("deck_h", deck_h)
		veil.set_shader_parameter("plate_w", PLATE_W)
		veil.set_shader_parameter("plate_h", PLATE_H)
	var q: Dictionary = game.dock.tile_of("ult") if is_instance_valid(game.dock) else {}
	if q.has("rect"):
		frame_mat.set_shader_parameter("q_x", Rect2(q.rect).get_center().x)
