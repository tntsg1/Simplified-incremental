extends Node2D
const Guidance = preload("res://scripts/projectile_guidance.gd")
# Minimal monochrome battlefield: flat grey geometry, white threats, one amber
# accent for criticals, bosses and danger. Every shape is drawn in _draw; no textures.

const BG := Color("141414")
const DOT := Color("262626")
const INK := Color("ededed")
const GREY := Color("b4b4b4")
const DIM := Color("6a6a6a")
const DARK := Color("2c2c2c")
const SHADE := Color("1c1c1c")
const ACCENT := Color("ffc94d")
const HOT := Color("ff6a3d")  # an overclocked barrel, glowing
const RESONANCE := Color("efe6d2")  # the Resonance Breaker: a warm white
const BuildFx = preload("res://scripts/build_fx.gd")
const BodyArsenalFx = preload("res://scripts/body_arsenal_fx.gd")
const LateArt = preload("res://scripts/late_game_art.gd")
const GLOW_GAIN := 0.6   # additive attack glow (rounds, hits, beams) - lowered so threats read
const SHADE_GAIN := 0.65 # named body weapons' shader light
const HIT_GAIN := 0.5    # hit rings, sparks and strike marks over the threats
const KEEP_BRIGHT: Array[String] = ["boss_death", "convert", "click", "focus", "mandel", "shards", "flash", "embers", "pop"]
# Weapons from earlier chapters keep firing but step back visually: only this share of their
# hit marks is drawn, at this brightness. The chapter's own weapon and bodies stay full.
const LEGACY_KEEP := 0.25
const LEGACY_GAIN := 0.45
const LEGACY_STRIKE_KEEP := 0.4
const SCALE_STEP := 25.0  # a scale jump: the next chapter's world is this much larger
var transition_out := Transform2D.IDENTITY  # the old scale's transform this frame (tests read it)
const POPS_PER_FRAME := 8  # kill pops (the snap of a threat breaking) allowed per frame
const SHARDS_PER_FRAME := 8  # shard bursts from groups losing members, per frame
var build_fx: RefCounted
var reaction_label: Callable = func(id: String) -> String: return id.to_upper()

var sim: RefCounted
var font: Font
var clock: float = 0.0
var hover: Vector2 = Vector2(-1000, -1000)
var scene_transform := Transform2D.IDENTITY
var draw_ms: float = 0
var reduced_effects: bool = false
var city_combat_hints: bool = false
var core_shift: Vector2 = Vector2.ZERO  # TODO 433: the core's flight during an auto-push dash
var core_charge: float = 0.0            # and its charge just before it
var bd_key: String = ""                 # TODO 435: the zone whose sky is showing
var bd_fade: float = 1.0                # its fade-in (a new sky never pops in)
var bd_clock: float = 0.0
var bd_after_transition: bool = false
var trauma: float = 0
var labels_left: int = 24
# Key-art captures (store capsules) draw the battle without any text on the field.
var quiet_text: bool = false
var atlas = preload("res://scripts/cosmic_atlas.gd").new()
var ultimate_art = preload("res://scripts/ultimate_art.gd").new()
var feedback: Array[Dictionary] = []
var feedback_pool: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
var number_limits: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var recoil: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var overheat: float = 0.0  # 0..1: how far over their usual rate the guns run (core lever, flywheel)
var aims: Array[float] = [-PI * .5, -PI * .5, -PI * .5, -PI * .5, -PI * .5, -PI * .5, -PI * .5, -PI * .5, -PI * .5, -PI * .5]
var muzzle_limits: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var spark_limits: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var pierce_limits: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var core_pulse: float = 0
var core_morph: float = 0.0  # 0..1 as the core opens and grows its next shell (core_forge.gd)
var core_shells: int = 1
var core_open: float = 0.0  # 0..1 as the shells leave to stand as the ring gun (core_cannon.gd)
const MORPH_CLOSE := .36  # the shells have opened by here...
const MORPH_RUN := .56  # ...and lock home, outermost first, over this much of the move
const OPEN_REACH := 92.0  # where the shells are bound when the core opens for its ring gun
# Visible growth: purchases made in the (paused) upgrade panel replay on the
# battlefield once combat resumes, so the defense is seen to grow.
const GROWTH_NAMES := {"damage": "弹头", "speed": "弹头速度", "reload": "装填", "crit": "暴击", "area": "攻击范围", "pierce": "贯穿", "targets": "锁定", "turrets": "自动炮台"}
var prev_levels: Dictionary = {}
var prev_owned: Array = []
var growth: Array[Dictionary] = []
var growth_bounce: float = 0
var dock_age: Array[float] = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
var core_outer: float = 20
# Barrage layer: purely cosmetic rounds that show the real launcher count and
# fire rate. Combat timing and damage stay in the simulation untouched.
const BULLET_CAP: int = 900
var shell_bursts: int = 0
# Turret rounds: crisp grey needles, the ring's own signature.
const TURRET_STYLE: int = 16
const WEAPONS: int = 10
const NUMBER_CAP: int = 56
# Additive glow layer: light trails, flashes and halos drawn over the flat field.
const GlowTexture = preload("res://assets/glow.svg")
const ZoneBackdrop = preload("res://scripts/zone_backdrop.gd")

# TODO 509: the zone's sky (the city's skyline and TV tower, the planets, the district's name) on a canvas of its
# own under the threats' art canvases, so a threat low over the city stands in front of the buildings, as it did
# before the threats got canvases of their own.
class SkyLayer extends Node2D:
	const Backdrop = preload("res://scripts/zone_backdrop.gd")
	var font: Font                     # (the district's name needs it)
	var args: Array = []               # [stage, wave, clock, alpha]; empty: no sky this frame
	func _draw() -> void:
		if args.size() == 4:
			Backdrop.draw(self, int(args[0]), int(args[1]), float(args[2]), float(args[3]))
var sky_layer: SkyLayer
const COIN_CAP: int = 70
const ULT_COIN_CAP: int = 720
var glow: Node2D
var shade: Node2D  # shader layer for the named body weapons (body_arsenal_fx.gd)
var shade_soft: Node2D  # the same, dimmed, for effects over a boss
var boss_fx: ColorRect
var boss_sparks: CPUParticles2D
const BOSS_FX_KIND: Dictionary = {"star": 0, "magnetar": 1, "asteroid": 3, "planet": 4, "dwarf": 5, "mothership": 6, "cigar": 7, "cathedral": 8, "rift": 9, "brane": 10}
# Where the body sits inside the shader square (0.5 = its edge): smaller leaves room for tails.
const BOSS_FX_BODY: Dictionary = {"star": .3, "magnetar": .3, "asteroid": .14, "planet": .2, "dwarf": .16, "mothership": .2, "cigar": .18, "cathedral": .16, "rift": .18, "brane": .2}
var boss_fx_kind: String = ""
var boss_hit_age: float = 9.0
var boss_dying: float = -1.0
var boss_last: Dictionary = {}
var glow_trails := PackedVector2Array()
var glow_heads := PackedVector2Array()
var coins: Array[Dictionary] = []
var coin_arrivals: int = 0
var ult_arrivals: int = 0
var money_anchor := Vector2(500, -80)
var last_mode: String = ""
# Shockwaves ripple the background grid (shader) on every kill and big event.
const WAVE_CAP: int = 12
var grid_rect: ColorRect
var grid_material: ShaderMaterial
var waves: Array[Dictionary] = []
# Sim time not yet stepped this frame: threats move linearly, so drawing them at
# age + lead is exact and stays smooth on any refresh rate.
var render_lead: float = 0
# Big-moment staging: wave/boss banners, cinematic bars, boss-death slow motion.
var banner: Dictionary = {}
var banner_cache: Dictionary = {}
var letterbox: float = 0
var slowmo_request: bool = false
# Camera punch (main scales the field by it) and a rolling kill-combo counter.
var punch: float = 0
var combo_events: Array[Vector2] = []
var combo: int = 0
var combo_pop: float = 0
var combo_line: TextLine
var combo_shown: int = -1
var kills_seen: int = -1
# Celestial bodies: hover/flash state and the body under the cursor.
var body_flash: Dictionary = {}
const BODY_KICK_TIME: float = .28
const BODY_BUILD_TIME: float = 1.15
var body_build: Dictionary = {}
var body_aim: Dictionary = {}
# TODO 515: a planetary gun whose fight says where it is about to shoot (sim.body_aim_target: the expedition) turns
# its barrel there all the time, at a turning speed, not in a jump; with nothing to aim at it eases back upright.
# (The classic fight says nothing: its guns jump to each shot as they always did.)
const BODY_TURN := 6.0          # radians a second, tracking
const BODY_REST_TURN := 1.4     # ... easing back to rest
const BODY_REST_AFTER := 1.5    # seconds with nothing to aim at before it eases back
var body_idle: Dictionary = {}
var body_hover: int = -1
# Where the sim sent rounds whose target died (old id -> new id).
var redirects: Dictionary = {}
var banner_wave: String = ""
# Mouse reticle: follows with a little inertia and snaps open around threats.
var show_reticle: bool = false
var unified_cursor: bool = false
var reticle_pos := Vector2(500, 300)
var reticle_lock: float = 0
var lock_pos := Vector2.ZERO
var lock_radius: float = 12
var lock_priority: bool = false
# Ambient dust spiralling into the core keeps the field alive between waves.
const DUST: int = 70
var dust_angle := PackedFloat32Array()
var dust_radius := PackedFloat32Array()
var dust_speed := PackedFloat32Array()
var b_from := PackedVector2Array()
var b_ctrl := PackedVector2Array()
var b_to := PackedVector2Array()
var b_age := PackedFloat32Array()
var b_dur := PackedFloat32Array()
var b_style := PackedInt32Array()
var b_crit := PackedByteArray()
var b_value := PackedFloat32Array()
var b_target := PackedInt32Array()
# Times each cosmetic round has changed target; after MAX_RETARGETS it flies off.
var b_turns := PackedByteArray()
var b_launch := PackedFloat32Array()
var b_paths: Array[PackedFloat32Array] = []
# Shaped damage-number lines are reused by text; volleys repeat the same values.
var line_cache: Dictionary = {}
var numbers_this_frame: int = 0
var turret_flash := PackedFloat32Array()
var turret_aim := PackedFloat32Array()
var last_target := Vector2(500, 200)
# Fill-only shapes are fan-triangulated into one array and submitted in a single
# canvas call per layer; hundreds of draw_colored_polygon calls were the bottleneck.
var batching: bool = false
var tri_points := PackedVector2Array()
var tri_colors := PackedColorArray()
var tri_indices := PackedInt32Array()
var trail_lines := PackedVector2Array()
# Rings, arcs and short strokes collect here as coloured segments: hundreds of
# antialiased draw_arc calls per frame were the other big cost late game.
var seg_points := PackedVector2Array()
var seg_colors := PackedColorArray()
static var unit_ring_segments: Dictionary = {}

func _ready() -> void:
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	font = load("res://assets/fonts/SkyguardSC.ttf") if OS.has_feature("web") else system_font
	for i in range(160):
		feedback_pool.append({})
	grid_material = ShaderMaterial.new()
	grid_material.shader = preload("res://assets/grid_warp.gdshader")
	grid_material.set_shader_parameter("origin", Vector2(-150, -20))
	grid_rect = ColorRect.new()
	grid_rect.position = Vector2(-150, -20)
	grid_rect.size = Vector2(1300, 660)
	grid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid_rect.material = grid_material
	grid_rect.show_behind_parent = true
	add_child(grid_rect)
	for i in range(DUST):
		dust_angle.append(randf() * TAU)
		dust_radius.append(randf_range(60, 680))
		dust_speed.append(randf_range(14, 40))
	glow = Node2D.new()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	# Attack light stays readable over the threats: every additive glow is scaled down here.
	glow.modulate = Color(1, 1, 1, GLOW_GAIN)
	add_child(glow)
	glow.draw.connect(draw_glow)
	# Shader light for the named body weapons: one shared material, one quad per effect.
	shade = Node2D.new()
	var shade_material := ShaderMaterial.new()
	shade_material.shader = preload("res://assets/arsenal_fx.gdshader")
	shade_material.set_shader_parameter("gain", SHADE_GAIN)
	shade.material = shade_material
	add_child(shade)
	shade.draw.connect(func(): BodyArsenalFx.shade(self, shade))
	shade_soft = Node2D.new()
	var soft_material := ShaderMaterial.new()
	soft_material.shader = shade_material.shader
	soft_material.set_shader_parameter("gain", 0.25 * SHADE_GAIN)
	shade_soft.material = soft_material
	add_child(shade_soft)
	shade_soft.draw.connect(func(): BodyArsenalFx.shade(self, shade_soft, true))
	build_fx = BuildFx.new(self)
	# Threat art draws on canvases behind the battlefield's own layer, so build marks,
	# reticles, rounds and effects stay on top as before.
	art_layer = Node2D.new()
	art_layer.show_behind_parent = true
	add_child(art_layer)
	move_child(art_layer, 0)
	body_layer = Node2D.new()
	body_layer.show_behind_parent = true
	add_child(body_layer)
	move_child(body_layer, grid_rect.get_index() + 1)
	sky_layer = SkyLayer.new()
	sky_layer.show_behind_parent = true
	add_child(sky_layer)
	# Under the field's own drawing, back to front: the grid, the zone's sky, the bodies, the threats (TODO 509).
	move_child(sky_layer, grid_rect.get_index() + 1)
	move_child(body_layer, sky_layer.get_index() + 1)
	move_child(art_layer, body_layer.get_index() + 1)
	# Boss energy layer: a GPU shader square that follows the boss (plasma, field
	# light, corona) plus a particle stream; the line silhouette stays on top.
	boss_fx = ColorRect.new()
	boss_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fx_mat := ShaderMaterial.new()
	fx_mat.shader = preload("res://assets/boss_fx.gdshader")
	boss_fx.material = fx_mat
	boss_fx.visible = false
	add_child(boss_fx)
	boss_sparks = CPUParticles2D.new()
	boss_sparks.texture = GlowTexture
	var spark_mat := CanvasItemMaterial.new()
	spark_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	boss_sparks.material = spark_mat
	boss_sparks.amount = 90
	boss_sparks.lifetime = 1.8
	boss_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	boss_sparks.direction = Vector2.UP
	boss_sparks.spread = 180.0
	boss_sparks.gravity = Vector2.ZERO
	boss_sparks.initial_velocity_min = 20.0
	boss_sparks.initial_velocity_max = 70.0
	boss_sparks.radial_accel_min = 10.0
	boss_sparks.radial_accel_max = 40.0
	boss_sparks.damping_min = 5.0
	boss_sparks.damping_max = 20.0
	boss_sparks.scale_amount_min = .03
	boss_sparks.scale_amount_max = .09
	var fade := Gradient.new()
	fade.set_color(0, Color(1, .85, .5, .9))
	fade.set_color(1, Color(1, .79, .3, 0))
	boss_sparks.color_ramp = fade
	boss_sparks.emitting = false
	add_child(boss_sparks)

# ---------- shape helpers ----------

func ngon(sides: int, radius: float, rotation: float, center: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(sides):
		var a: float = rotation + i * TAU / sides
		points.append(center + Vector2(cos(a), sin(a)) * radius)
	return points

func shape(center: Vector2, radius: float, sides: int, rotation: float, fill: Color, outline: Color = Color(0, 0, 0, 0), width: float = 1.5) -> void:
	if radius <= .3:
		return
	if pen.is_valid():
		var corners := ngon(sides, radius, rotation, center)
		if fill.a > 0:
			pen_polygon(corners, fill)
		if outline.a > 0:
			corners.append(corners[0])
			pen_polyline(corners, outline, width * line_thin, true)
		return
	if batching and outline.a > 0 and width <= 2.0:
		if fill.a > 0:
			var base_fill: int = tri_points.size()
			for i in range(sides):
				var a: float = rotation + i * TAU / sides
				tri_points.append(center + Vector2(cos(a), sin(a)) * radius)
				tri_colors.append(fill)
			for i in range(1, sides - 1):
				tri_indices.append(base_fill)
				tri_indices.append(base_fill + i)
				tri_indices.append(base_fill + i + 1)
		var prev: Vector2 = center + Vector2(cos(rotation), sin(rotation)) * radius
		for i in range(1, sides + 1):
			var a: float = rotation + i * TAU / sides
			var next: Vector2 = center + Vector2(cos(a), sin(a)) * radius
			seg_points.append(prev)
			seg_points.append(next)
			seg_colors.append(outline)
			prev = next
		return
	if batching and outline.a <= 0:
		var base: int = tri_points.size()
		for i in range(sides):
			var a: float = rotation + i * TAU / sides
			tri_points.append(center + Vector2(cos(a), sin(a)) * radius)
			tri_colors.append(fill)
		for i in range(1, sides - 1):
			tri_indices.append(base)
			tri_indices.append(base + i)
			tri_indices.append(base + i + 1)
		return
	var points := ngon(sides, radius, rotation, center)
	if fill.a > 0:
		draw_colored_polygon(points, fill)
	if outline.a > 0:
		points.append(points[0])
		draw_polyline(points, outline, width * line_thin, true)

func begin_batch() -> void:
	batching = true

func flush_batch() -> void:
	batching = false
	if not trail_lines.is_empty():
		draw_multiline(trail_lines, Color(GREY, .14), 3.0 * line_thin)
		trail_lines.clear()
	if not tri_indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), tri_indices, tri_points, tri_colors)
	if not seg_points.is_empty():
		draw_multiline_colors(seg_points, seg_colors, 1.4 * line_thin)
	seg_points.clear()
	seg_colors.clear()
	tri_points.clear()
	tri_colors.clear()
	tri_indices.clear()
	for t in batch_text:
		draw_string(font, t[1], str(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(t[3]), t[2])
	batch_text.clear()

func shape_squash(center: Vector2, radius: float, sides: int, rotation: float, fill: Color, along: float, across: float, axis: float) -> void:
	# Squash and stretch: scale `along` the axis and `across` it, then fill.
	if radius <= .3:
		return
	var u := Vector2.from_angle(axis)
	var v := u.orthogonal()
	var points := PackedVector2Array()
	for i in range(sides):
		var a: float = rotation + i * TAU / sides
		var offset: Vector2 = Vector2(cos(a), sin(a)) * radius
		points.append(center + u * offset.dot(u) * along + v * offset.dot(v) * across)
	if batching:
		var base: int = tri_points.size()
		for point in points:
			tri_points.append(point)
			tri_colors.append(fill)
		for i in range(1, sides - 1):
			tri_indices.append(base)
			tri_indices.append(base + i)
			tri_indices.append(base + i + 1)
	else:
		draw_colored_polygon(points, fill)

func star(center: Vector2, radius: float, rotation: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(10):
		var a: float = rotation + i * TAU / 10
		points.append(center + Vector2(cos(a), sin(a)) * (radius if i % 2 == 0 else radius * .48))
	draw_colored_polygon(points, color)

func ink(text: String, pos: Vector2, color: Color = DIM, size: int = 12) -> void:
	if quiet_text:
		return
	text = TranslationServer.translate(text)
	if not scene_transform.is_equal_approx(Transform2D.IDENTITY):
		return
	if batching:
		# Labels wait for the batch and then draw together, on top of the shapes.
		batch_text.append([text, pos, color, size])
		return
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func ink_outlined(text: String, pos: Vector2, color: Color, size: int) -> void:
	if quiet_text:
		return
	text = TranslationServer.translate(text)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(BG, .9 * color.a))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func arc_segments(center: Vector2, radius: float, from: float, to: float, color: Color) -> void:
	var steps: int = clampi(int(radius * .35 * absf(to - from) / TAU), 8, 40)
	if is_zero_approx(from) and is_equal_approx(to, TAU):
		if not unit_ring_segments.has(steps):
			var unit := PackedVector2Array()
			var previous := Vector2.RIGHT
			for i in range(1, steps + 1):
				var next := Vector2.from_angle(i * TAU / steps)
				unit.append(previous)
				unit.append(next)
				previous = next
			unit_ring_segments[steps] = unit
		var transform := Transform2D(Vector2(radius, 0), Vector2(0, radius), center)
		seg_points.append_array(transform * unit_ring_segments[steps])
		var colors := PackedColorArray()
		colors.resize(steps)
		colors.fill(color)
		seg_colors.append_array(colors)
		return
	var step: float = (to - from) / steps
	var last: Vector2 = center + Vector2.from_angle(from) * radius
	for i in range(1, steps + 1):
		var next: Vector2 = center + Vector2.from_angle(from + i * step) * radius
		seg_points.append(last)
		seg_points.append(next)
		seg_colors.append(color)
		last = next

func bpoly(points: PackedVector2Array, color: Color) -> void:
	# A filled polygon that joins the batch (one draw for the lot) while batching.
	if not batching:
		draw_colored_polygon(points, color)
		return
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	if idx.is_empty():
		return
	var base: int = tri_points.size()
	for pt in points:
		tri_points.append(pt)
		tri_colors.append(color)
	for k in idx:
		tri_indices.append(base + k)

func bline(points: PackedVector2Array, color: Color, width: float = 1.4) -> void:
	# An outline that joins the batch's line set (thick ones still draw on their own).
	if not batching or width > 2.2:
		draw_polyline(points, color, width, true)
		return
	for k in range(points.size() - 1):
		seg_points.append(points[k])
		seg_points.append(points[k + 1])
		seg_colors.append(color)

func bcircle(center: Vector2, radius: float, color: Color) -> void:
	if not batching:
		draw_circle(center, radius, color)
		return
	shape(center, radius, clampi(int(radius * .8) + 6, 6, 18), 0.0, color)

func stroke(a: Vector2, b: Vector2, color: Color, width: float = 1.5) -> void:
	if batching:
		seg_points.append(a)
		seg_points.append(b)
		seg_colors.append(color)
	else:
		draw_line(a, b, color, width * line_thin, true)

func ring(center: Vector2, radius: float, color: Color, width: float = 1.0) -> void:
	if pen.is_valid():
		pen_arc(center, radius, 0, TAU, maxi(32, int(radius * .6)), color, width * line_thin, true)
		return
	if batching and width <= 2.0:
		arc_segments(center, radius, 0, TAU, color)
		return
	draw_arc(center, radius, 0, TAU, maxi(32, int(radius * .6)), color, width * line_thin, true)

func pop(age: float) -> float:
	# Ease-out-back from 0 to 1 over ~0.28 s for spawns.
	var t: float = clampf(age / .28, 0, 1)
	var c: float = 1.70158
	return 1 + (c + 1) * pow(t - 1, 3) + c * pow(t - 1, 2)

# ---------- feedback events ----------

func add_wave(pos: Vector2, strength: float, duration: float = 1.1) -> void:
	if reduced_effects:
		strength *= .4
	if waves.size() >= WAVE_CAP:
		waves.pop_front()
	waves.append({"pos": pos, "age": 0.0, "dur": duration, "strength": strength})

func update_waves(delta: float) -> void:
	var packed: Array[Vector4] = []
	for i in range(waves.size() - 1, -1, -1):
		waves[i].age = float(waves[i].age) + delta
		if float(waves[i].age) >= float(waves[i].dur):
			waves.remove_at(i)
	for w in waves:
		var t: float = float(w.age) / float(w.dur)
		var pos: Vector2 = w.pos
		packed.append(Vector4(pos.x, pos.y, float(w.age) * 520.0, float(w.strength) * (1 - t) * (1 - t)))
	while packed.size() < WAVE_CAP:
		packed.append(Vector4.ZERO)
	grid_material.set_shader_parameter("waves", packed)
	grid_material.set_shader_parameter("wave_count", waves.size())
	grid_material.set_shader_parameter("time", clock)

func mandel_orbit(point: Vector2) -> Dictionary:
	# Map the threat's screen position to its c in the fractal currently on screen
	# (the same mapping the shader uses), then iterate z -> z^2 + c from z = 0.
	var u: float = float(sim.ult.get("age", 0.0))
	var view_h: float = maxf(1.0, get_viewport_rect().size.y)
	var px: float = get_global_transform().get_scale().y
	var disc: float = sim.mandel_radius(u) * px / view_h
	var per_unit: float = maxf(1e-9, ultimate_art.mandel_scale(u, disc) * px / view_h)
	var focus: Vector2 = ultimate_art.mandel_focus(u)
	var core: Vector2 = sim.defense_position()
	var c: Vector2 = focus + Vector2(point.x - core.x, core.y - point.y) * per_unit
	var z := Vector2.ZERO
	var points := PackedVector2Array([point])
	var bounds: Rect2 = sim.spawn_rect.grow(60)
	var escaped: bool = false
	for i in range(16):
		z = Vector2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + c
		var q: Vector2 = core + Vector2(z.x - focus.x, focus.y - z.y) / per_unit
		if z.length() > 2.0 or not bounds.has_point(q):
			# Escapes to infinity: one last leap straight off the screen.
			var away: Vector2 = (q - points[points.size() - 1])
			if away.length() < 1.0:
				away = point - core
			points.append(points[points.size() - 1] + away.normalized() * 1400.0)
			escaped = true
			break
		points.append(q)
	return {"points": points, "escaped": escaped}

func legacy(index: int) -> bool:
	# A weapon (or a body) from a chapter before this one.
	return sim != null and sim.stage > 0 and index < sim.stage

func legacy_skip(index: int) -> bool:
	return legacy(index) and randf() > LEGACY_KEEP

func dim_last(index: int) -> void:
	if legacy(index) and not feedback.is_empty():
		feedback.back()["dim"] = true

# Moments the player caused and must see (TODO 376): never dropped by the cap or the crowd thinning.
# A busy late field keeps ~135 hit effects alive, so a gun coming online used to lose its rings.
const VITAL_FX: Array[String] = ["convert", "boss_death", "power_up"]

func add_feedback(kind: String, point: Vector2, index: int, size: float, duration: float, destination: Vector2 = Vector2.ZERO) -> void:
	var vital: bool = kind in VITAL_FX
	if not vital and feedback.size() >= [140, 90, 55][perf_level]:
		return
	if not vital and crowd_slow and feedback.size() >= FX_THIN_AT[0]:
		# A crowded, slow field: every third effect (every second past the higher mark) is left out.
		fx_n += 1
		if fx_n % (2 if feedback.size() >= FX_THIN_AT[1] else 3) == 0:
			return
	var fx: Dictionary = feedback_pool.pop_back() if not feedback_pool.is_empty() else {}
	fx.clear()
	fx.merge({"kind": kind, "pos": point, "weapon": index, "size": size, "age": 0.0, "duration": duration, "end": destination, "seed": int(point.x * 17 + point.y * 23)})
	feedback.append(fx)

func barrage_size(index: int) -> int:
	var launchers: float = float(sim.launcher_count())
	var packets: float = sim.salvo_packets(index)
	# Even the first silo volley is a small swarm; it thickens with every launcher
	# doubling, fire-rate packing and turret bought.
	var size: float = 3.0 + log(launchers) / log(2.0) * 1.6 + (ceilf(log(packets) / log(2.0)) if packets > 1.0 else 0.0)
	if sim.proto.fx("twin") > 0.0:
		size *= 2.0  # Twin Mount: two rounds from every launcher
	return clampi(int(size), 3, 24)

func flight_time(_index: int, from: Vector2, to: Vector2) -> float:
	return maxf(.001, from.distance_to(to) / sim.PROJECTILE_SPEED)

func curve_lengths(from: Vector2, control: Vector2, to: Vector2) -> PackedFloat32Array:
	var result := PackedFloat32Array([0.0])
	var previous: Vector2 = from
	for j in range(1, 33):
		var t: float = j / 32.0
		var p: Vector2 = from.lerp(control, t).lerp(control.lerp(to, t), t)
		result.append(result[-1] + previous.distance_to(p))
		previous = p
	return result

func round_parameter(i: int, progress: float) -> float:
	var lengths: PackedFloat32Array = b_paths[i]
	var distance: float = clampf(progress, 0, 1) * lengths[-1]
	var lo: int = 0
	var hi: int = lengths.size() - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		if lengths[mid] < distance:
			lo = mid
		else:
			hi = mid
	return (lo + (distance - lengths[lo]) / maxf(.0001, lengths[hi] - lengths[lo])) / 32.0

func round_position(i: int, progress: float) -> Vector2:
	var t: float = round_parameter(i, progress)
	return b_from[i].lerp(b_ctrl[i], t).lerp(b_ctrl[i].lerp(b_to[i], t), t)

func spawn_barrage(index: int, point: Vector2, destination: Vector2, critical: bool, override: int = -1) -> void:
	var count: int = barrage_size(index) if override < 0 else override
	if reduced_effects:
		count = maxi(1, count / 3)
	var room: int = BULLET_CAP - b_age.size()
	if room <= 0:
		return
	count = mini(count, room)
	# Lead the target: threats fly in straight lines at constant speed, so aiming
	# at where it will be on arrival keeps rounds on it instead of trailing behind.
	var velocity := Vector2.ZERO
	var share: float = 0.0
	var target_id: int = -1
	if not sim.shots.is_empty():
		share = float(sim.shots.back().effective) / count
		target_id = int(sim.shots.back().target)
		var target: Dictionary = sim.find_enemy(int(sim.shots.back().target))
		if not target.is_empty():
			velocity = (Vector2(target.end) - Vector2(target.start)) / maxf(.01, float(target.lifetime))
	for j in range(count):
		var from: Vector2 = point
		var travel: float = flight_time(index, from, destination)
		# Tight volley: rounds leave close together, so successive volleys stay apart.
		var delay: float = j * .006
		var to: Vector2 = destination + velocity * (travel + delay) + Vector2(randf_range(-2, 2), randf_range(-2, 2))
		var span: Vector2 = to - from
		# The initial tangent is the gun's firing axis, including predictive lead.
		var ctrl: Vector2 = from + (destination - point).normalized() * span.length() * .5
		var path: PackedFloat32Array = curve_lengths(from, ctrl, to)
		for prediction in range(3):
			travel = maxf(.001, path[-1] / sim.PROJECTILE_SPEED)
			to = destination + velocity * (travel + delay)
			ctrl = from + (destination - point).normalized() * from.distance_to(to) * .5
			path = curve_lengths(from, ctrl, to)
		travel = maxf(.001, path[-1] / sim.PROJECTILE_SPEED)
		var launch: float = (destination - point).angle()
		if not Guidance.accepts(from, ctrl, to, launch, sim.PROJECTILE_SPEED):
			to = from + Vector2.from_angle(launch) * maxf(1.0, (to - from).dot(Vector2.from_angle(launch)))
			ctrl = (from + to) * 0.5
			path = curve_lengths(from, ctrl, to)
			travel = maxf(.001, path[-1] / sim.PROJECTILE_SPEED)
		b_launch.append(launch)
		b_from.append(from)
		b_ctrl.append(ctrl)
		b_to.append(to)
		b_age.append(-delay)
		b_dur.append(travel)
		b_style.append(index)
		var distributed: bool = index == 0 and not sim.shots.is_empty() and bool(sim.shots.back().get("distributed", false))
		b_crit.append((1 if critical else 0) | (8 if distributed else 0))
		b_value.append(share)
		b_target.append(target_id)
		b_turns.append(0)
		b_paths.append(path)

func on_turret_fired(slot: int, origin: Vector2, destination: Vector2, critical: bool) -> void:
	ensure_turret_visuals()
	if slot < turret_flash.size():
		turret_flash[slot] = .12
		turret_aim[slot] = (destination - origin).angle()
	var direction: Vector2 = (destination - origin).normalized()
	var radius: float = 5.8 * (1.4 if sim.stage == 0 else 1.0) * (1.0 + core_pulse * .08 + growth_bounce * .22)
	spawn_barrage(TURRET_STYLE, origin + direction * (radius + 3), destination, critical, 1)

func on_fire(index: int, point: Vector2, destination: Vector2, critical: bool) -> void:
	last_target = destination
	recoil[index] = 1.0
	aims[index] = (destination - point).angle()
	var scale: float = .7 if sim.stage > 0 and index < sim.stage else 1.0
	var muzzle: Vector2 = point + Vector2.from_angle(aims[index]) * ((17 + index * 1.2) * scale - (3 + index))
	# Only the silo fires a cosmetic barrage; every later weapon has its own attack art.
	if index == 0:
		var count: int = maxi(1, barrage_size(index) / 3) if sim.city_mode == 1 else barrage_size(index)
		if legacy(index):
			# The silo is the oldest gun of all: past the city its swarm thins out.
			count = maxi(1, count / 3)
		spawn_barrage(index, muzzle, destination, critical, count)
	core_pulse = 1.0
	if muzzle_limits[index] > 0:
		return
	muzzle_limits[index] = .075
	if legacy_skip(index):
		return
	add_feedback("muzzle", point + Vector2(cos(aims[index]), sin(aims[index])) * 14, index, 7 + index, .12)
	dim_last(index)
	if critical:
		add_feedback("critical", destination, index, 16, .3)
		dim_last(index)

func on_hit(point: Vector2, index: int, amount: float, critical: bool, boss: bool, _kind: String) -> void:
	# Rounds pop their own small numbers on arrival; whole-hit numbers are kept
	# for the big moments: criticals and boss hits.
	if boss and amount > 0:
		# Boss hits from every gun are summed and shown as one number on the rim,
		# never piled over the boss itself.
		boss_hit_sum += amount
		boss_hit_crit = boss_hit_crit or critical
		if boss_hit_clock <= 0.0 and numbers.size() < NUMBER_CAP:
			var target: Dictionary = sim.boss_actor()
			var r: float = float(target.radius) if not target.is_empty() else 60.0
			var rim: Vector2 = point + Vector2.from_angle(randf_range(-PI * .95, -PI * .05)) * (r * 1.35 + 18.0)
			add_number(rim, boss_hit_sum, boss_hit_crit, true, 22)
			boss_hit_sum = 0.0
			boss_hit_crit = false
			boss_hit_clock = .16
	elif amount > 0 and critical and number_limits[index] <= 0 and numbers.size() < NUMBER_CAP:
		number_limits[index] = .1
		add_number(point + Vector2(randf_range(-10, 10), -10), amount, critical, false, 18)
	if spark_limits[index] > 0:
		return
	spark_limits[index] = .085
	if legacy_skip(index):
		return
	add_feedback("spark", point, index, 16 if critical else 10, .22)
	dim_last(index)

var pops_this_frame: int = 0
var batch_text: Array = []  # [text, pos, color, size] queued while batching
# Measurement only (tests): sections of the field draw to leave out, from SG_SKIP.
var skip: PackedStringArray = OS.get_environment("SG_SKIP").split(",", false)
var body_scale_mult: float = 1.0  # the expedition shows its few rooftop guns larger (classic: 1)
var kills_this_frame: int = 0
var shards_this_frame: int = 0
var status_live: Dictionary = {}  # live status strike effects per kind ("react" for all reactions)
var kill_quiet: float = 9.0  # seconds since a frame with kills
var boss_hit_sum: float = 0.0
var boss_hit_crit: bool = false
var boss_hit_clock: float = 0.0

func add_number(pos: Vector2, value: float, critical: bool, boss: bool, size: int) -> void:
	if "numbers" in skip:
		return  # the expedition shows its own (run_fx.gd)
	# Skip a number that would land on top of a fresh one: overlapping digits read as noise.
	if not boss:
		# Clarity (TODO 382): on a crowded field only a few numbers at a time, well apart.
		var crowd: bool = clarity and sim.enemies.size() > CLARITY_AT
		var gap: float = 90.0 if crowd else 26.0
		var young: int = 0
		for n in numbers:
			if float(n.age) < .3:
				young += 1
				if Vector2(n.pos).distance_squared_to(pos) < gap * gap:
					return
		if crowd and young >= 3:
			return
	var text: String = sim.Catalog.number(value)
	var key: String = text + "|" + str(size)
	var line: TextLine = line_cache.get(key)
	if line == null:
		if line_cache.size() > 400:
			line_cache.clear()
		line = TextLine.new()
		line.add_string(text, font, size)
		line_cache[key] = line
	numbers.append({"pos": pos, "line": line, "age": 0.0, "color": ACCENT if critical else INK if boss else Color("cfcfcf")})

func count_kills(members: int) -> void:
	combo_events.append(Vector2(clock, members))
	combo += members
	combo_pop = 1.0

func on_members_removed(point: Vector2, index: int, members: int, _kind: String) -> void:
	if sim.deferred_kill and str(sim.ult.get("kind", "")) in ["foil", "prime", "lightspeed", "pi", "droplet", "fourier", "mandelbrot", "strings"]:
		return
	# Groups shed members on most hits of a strong build: a handful of shard bursts a frame reads
	# the same as dozens.
	if clarity and wave_crowded:
		var cell := Vector2i(floori(point.x / TIDE_CELL), floori(point.y / TIDE_CELL))
		if float(burst_cells.get(cell, -9.0)) < clock - TIDE_CELL_GAP:
			burst_cells[cell] = clock
			tide_crumb(point, _kind.contains("ship"))
	if shards_this_frame >= SHARDS_PER_FRAME:
		return
	shards_this_frame += 1
	add_feedback("shards", point, index, 10 + minf(14, log(maxf(1, members)) * 1.2), .5)

func on_status_fx(kind: String, origin: Vector2, destination: Vector2) -> void:
	# Arcs, bolts, spreading fire, shards, culls and reactions; capped so a big chain stays readable.
	# Reactions share one budget across all six; strikes are capped per kind. The live counts are
	# taken once a frame (animate) and kept up as strikes are added: a big chain fires dozens a frame.
	var reacting: bool = kind.begins_with("react_")
	var bucket: String = "react" if reacting else kind
	var live: int = int(status_live.get(bucket, 0))
	var room: int = [1.0, 0.6, 0.35][perf_level] * (8 if reacting else (12 if kind in ["zap", "spread"] else 10))
	if live >= maxi(2, room):
		return
	var before: int = feedback.size()
	add_feedback("st_" + kind, origin, 0, 1.0, build_fx.life_of(kind), destination)
	if feedback.size() > before:
		status_live[bucket] = live + 1
	build_fx.on_event(kind, origin, destination)

func on_pierced(origin: Vector2, destination: Vector2, index: int) -> void:
	if pierce_limits[index] > 0:
		return
	pierce_limits[index] = .14
	if legacy_skip(index):
		return
	add_feedback("pierce", origin, index, 1, .22, destination)
	dim_last(index)

func on_destroyed(point: Vector2, index: int, members: int, boss: bool, _kind: String) -> void:
	# These clears have their own physical language. Ordinary explosion rings
	# would conceal the unfolding faces, execution columns and metric rupture.
	if not boss and sim.deferred_kill and str(sim.ult.get("kind", "")) in ["foil", "prime", "lightspeed", "pi", "droplet", "fourier", "mandelbrot", "strings"]:
		if str(sim.ult.get("kind", "")) == "mandelbrot" and feedback.size() < 120:
			# The threat runs its own iteration z -> z^2 + c from where it stands.
			var orbit: Dictionary = mandel_orbit(point)
			add_feedback("mandel", point, index, 8.0 + minf(10.0, log(maxf(1, members)) * 2.0), 1.1 if bool(orbit.escaped) else 1.3)
			feedback.back()["orbit"] = orbit.points
			feedback.back()["escaped"] = orbit.escaped
		return
	if boss and feedback.size() >= 140:
		feedback_pool.append(feedback.pop_front())
	var size: float = 110 if boss else 18 + minf(20, log(maxf(1, members)) * 2)
	if not boss and clarity and wave_crowded:
		# A whole group of the tide wiped out: a big burst, and (spaced out) a breath of stopped time.
		tide_burst(point, index, members, true, _kind.contains("ship"))
		if clear_cd <= 0.0:
			big_clear(false)
	if not boss and pops_this_frame < POPS_PER_FRAME:
		pops_this_frame += 1
		add_feedback("pop", point, index, size, .26)
		kills_this_frame += 1
	add_feedback("boss_death" if boss else "shards", point, index, size, 2.2 if boss else .7)
	add_feedback("flash", point, index, size * (5.0 if boss else 2.6), .9 if boss else .28)
	add_feedback("embers", point, index, size, 1.6 if boss else 1.0)
	add_wave(point, 60.0 if boss else 5.0 + minf(9.0, log(maxf(1, members))), 1.8 if boss else 1.0)
	# Loot flies to the money counter: the visible half of every reward.
	for k in range(0 if sim.deferred_kill else (3 if boss else (1 if members < 50 else 2))):
		if coins.size() >= COIN_CAP:
			break
		var burst := Vector2.from_angle(randf() * TAU) * randf_range(30, 80)
		coins.append({"from": point, "ctrl": point + burst, "age": -k * .05, "dur": randf_range(.55, .8)})
	# Shake is reserved for big moments; constant hit shake read as stutter.
	if boss:
		trauma = .75
		slowmo_request = true
		punch = 1.0
		# The energy layer outlives the body by a breath: it flares, ruptures and rings out.
		boss_dying = 0.0

func on_ultimate_loot(point: Vector2, members: int, flight: float) -> void:
	# Continuous curved streams share a soft inlet below the wallet. Slightly
	# different flight times keep the shower from moving as one rigid sheet.
	add_wave(point, 14.0, .45)
	for k in range(8 if members < 50 else 12):
		if coins.size() >= ULT_COIN_CAP:
			break
		var burst := Vector2.from_angle(randf() * TAU) * randf_range(90, 155)
		coins.append({"from": point, "ctrl": point + burst, "age": 0.0, "dur": flight * (1.0 if k == 0 else randf_range(.86, 1.0)), "ultimate": true, "lane": randf_range(-35, 35), "phase": randf() * TAU})

func update_boss_fx(delta: float) -> void:
	var boss: Dictionary = sim.boss_actor() if sim != null and sim.mode == "boss" else {}
	var live: bool = not boss.is_empty() and not reduced_effects
	if live:
		var radius: float = float(boss.radius)
		var lead: float = clampf((float(boss.age) + render_lead) / float(boss.lifetime), 0, 1)
		boss_last = {"kind": str(boss.kind), "radius": radius, "at": Vector2(boss.start).lerp(boss.end, lead) if not sim.paused else Vector2(boss.pos), "heading": (Vector2(boss.end) - Vector2(boss.start)).angle(), "hurt": 1.0 - clampf(float(boss.hp) / maxf(1.0, sim.boss_max_hp()), 0, 1)}
		boss_dying = -1.0
		var flash: float = clampf(float(boss.get("flash", 0.0)) / .09, 0, 1)
		boss_hit_age += delta
		if flash > .5 and boss_hit_age > .9:
			boss_hit_age = 0.0
	elif boss_dying >= 0.0:
		boss_dying += delta
		if boss_dying > 1.8:
			boss_dying = -1.0
	var on: bool = (live or boss_dying >= 0.0) and not boss_last.is_empty() and not reduced_effects
	boss_fx.visible = on
	boss_sparks.emitting = live
	if not on:
		return
	var kind: String = str(boss_last.kind)
	var radius: float = float(boss_last.radius)
	var at: Vector2 = boss_last.at
	# The shader square is sized so its body matches the drawn silhouette; dying, it grows to hold the blast.
	var body: float = float(BOSS_FX_BODY.get(kind, .3)) / (2.4 if boss_dying >= 0.0 else 1.0)
	var side: float = radius * (1.15 if kind == "star" else 1.0) / body
	boss_fx.position = at - Vector2.ONE * side * .5
	boss_fx.size = Vector2.ONE * side
	var m: ShaderMaterial = boss_fx.material
	m.set_shader_parameter("kind", int(BOSS_FX_KIND.get(kind, 2)))
	m.set_shader_parameter("time", clock)
	m.set_shader_parameter("body", body)
	m.set_shader_parameter("flash", clampf(float(boss.get("flash", 0.0)) / .09, 0, 1) if live else 0.0)
	m.set_shader_parameter("hit_age", boss_hit_age)
	m.set_shader_parameter("enrage", 1.0 if sim.enraged and live else 0.0)
	m.set_shader_parameter("spin", clock * (.55 if kind == "cigar" else .9))
	m.set_shader_parameter("heading", float(boss_last.heading))
	m.set_shader_parameter("aim", (sim.defense_position() - at).angle())
	m.set_shader_parameter("hurt", float(boss_last.hurt))
	m.set_shader_parameter("dying", maxf(0.0, boss_dying))
	var dk: float = doppler_k() if live else 0.0
	var motion: Vector2 = Vector2.from_angle(float(boss_last.heading))
	var approach: float = motion.dot((sim.defense_position() - at).normalized())
	m.set_shader_parameter("doppler", dk)
	m.set_shader_parameter("approach", approach)
	boss_sparks.modulate = Color.WHITE.lerp(BLUE_SHIFT if approach > 0 else RED_SHIFT, dk * .9)
	boss_sparks.position = at
	if kind != boss_fx_kind:
		boss_fx_kind = kind
		style_boss_sparks(kind, radius, float(boss_last.heading))

func style_boss_sparks(kind: String, radius: float, heading: float) -> void:
	# Each boss sheds its own matter: embers, exhaust, motes, infalling light.
	var s: CPUParticles2D = boss_sparks
	s.emission_sphere_radius = radius * (1.1 if kind == "star" else .5 if kind == "magnetar" else .9)
	s.direction = Vector2.UP
	s.spread = 180.0
	s.gravity = Vector2.ZERO
	s.initial_velocity_min = 20.0
	s.initial_velocity_max = 70.0
	s.radial_accel_min = 10.0
	s.radial_accel_max = 40.0
	s.lifetime = 1.8
	s.scale_amount_min = .03
	s.scale_amount_max = .09
	match kind:
		"asteroid":
			# Burning entry: embers ripped off the face and streamed back along the fire.
			var back := -Vector2.from_angle(heading)
			s.direction = back
			s.spread = 28.0
			s.gravity = back * 140.0
			s.initial_velocity_min = 80.0
			s.initial_velocity_max = 220.0
			s.radial_accel_min = 0.0
			s.radial_accel_max = 0.0
			s.lifetime = 1.2
		"dwarf", "mothership":
			s.direction = Vector2.UP
			s.spread = 22.0
			s.gravity = Vector2(0, -90)
			s.initial_velocity_min = 60.0
			s.initial_velocity_max = 160.0
			s.lifetime = 1.1
		"cathedral":
			s.gravity = Vector2(0, -25)
			s.initial_velocity_min = 8.0
			s.initial_velocity_max = 30.0
			s.lifetime = 2.6
		"rift":
			# Light falling in, never coming out.
			s.emission_sphere_radius = radius * 2.4
			s.initial_velocity_min = 0.0
			s.initial_velocity_max = 10.0
			s.radial_accel_min = -260.0
			s.radial_accel_max = -160.0
			s.lifetime = 1.0
		"brane":
			s.emission_sphere_radius = radius * 1.25
			s.radial_accel_min = 30.0
			s.radial_accel_max = 80.0
			s.lifetime = 2.2

# Frame-time governor for build visuals: a slow machine or a packed field drops fine detail
# (0 full, 1 lighter, 2 essentials only) and climbs back once frames are fast again.
var perf_level: int = 0
var frame_avg: float = 1.0 / 60.0
var perf_slow: float = 0.0
var perf_fast: float = 0.0
# Crowd thinning (TODO 328): only once frames have run under 55 fps for a moment does a crowd get
# thinned (rounds folded in the sim, effects and stacked threats drawn fewer); it lets go after
# 3 s back over 58. A fast machine thins nothing.
var crowd_slow: bool = false
var crowd_t: float = 0.0
var fx_n: int = 0
const FX_THIN_AT: Array[int] = [60, 100]
var stack_at: int = 110  # threats on the field before stacked ones are drawn fewer
const STACK_CELL := 16.0
const STACK_KEEP := 2  # drawn per cell at most

func govern(real_delta: float) -> void:
	if real_delta <= 0.0 or real_delta > 0.25:
		return
	frame_avg = lerpf(frame_avg, real_delta, 0.05)
	if frame_avg > 1.0 / 55.0:
		crowd_t = maxf(0.0, crowd_t) + real_delta
		if crowd_t > .5:
			crowd_slow = true
	elif frame_avg < 1.0 / 58.0:
		crowd_t = minf(0.0, crowd_t) - real_delta
		if crowd_t < -3.0:
			crowd_slow = false
	if sim != null:
		sim.thin_ok = crowd_slow
	# Step the effects down as soon as the field sinks below ~52 fps (a sim that falls behind
	# runs two steps a frame and sinks further); step back up only after 6 s of headroom.
	if frame_avg > 1.0 / 52.0:
		perf_slow += real_delta
		perf_fast = 0.0
		if perf_slow > 1.5 and perf_level < 2:
			perf_level += 1
			perf_slow = 0.0
	elif frame_avg < 1.0 / 57.0:
		perf_fast += real_delta
		perf_slow = 0.0
		if perf_fast > 6.0 and perf_level > 0:
			perf_level -= 1
			perf_fast = 0.0
	else:
		perf_slow = 0.0
		perf_fast = 0.0

func tracks_bodies() -> bool:
	return sim != null and sim.has_method("body_aim_target") and sim.get("run") != null

func turn_bodies(dt: float) -> void:
	# TODO 515: each planetary gun's barrel toward what it is about to shoot, at a turning speed.
	if not tracks_bodies() or not sim.mode in ["wave", "boss"]:
		return
	for s in range(sim.body_reach() + 1):
		for k in range(sim.BODIES[s].size()):
			if not sim.body_converted_at(s, k):
				continue
			var key: int = s * 16 + k
			var now: float = float(body_aim.get(key, -PI * .5))
			var goal: Vector2 = sim.body_aim_target(s, k)
			var want: float
			var rate: float = BODY_TURN
			if goal.x < INF:
				want = (goal - sim.body_position(s, k)).angle()
				body_idle[key] = 0.0
			else:
				body_idle[key] = float(body_idle.get(key, 0.0)) + dt
				if float(body_idle[key]) < BODY_REST_AFTER:
					continue
				want = -PI * .5
				rate = BODY_REST_TURN
			var d: float = wrapf(want - now, -PI, PI)
			body_aim[key] = now + clampf(d, -rate * dt, rate * dt)

func animate(delta: float, real_delta: float = -1.0) -> void:
	# Clarity's big moments (TODO 382): many threats breaking in one frame stop time for a breath.
	var rd: float = real_delta if real_delta >= 0.0 else delta
	turn_bodies(delta)
	clear_cd = maxf(0.0, clear_cd - rd)
	reach_dt = rd
	clear_flash = maxf(0.0, clear_flash - rd * 1.6)
	chain_n = 0
	age_tbursts(delta)
	if sim != null:
		if crowd_mode == "wave" and sim.mode == "intermission" and wave_crowded and clarity:
			big_clear(true)  # a crowded wave swept clean
		crowd_mode = sim.mode
		if sim.mode != "wave":
			wave_crowded = false
			burst_cells.clear()
	# A burst of kills after a quiet spell gives the camera a small kick. In a steady fight
	# threats break every frame, and kicking each time read as the screen shaking non-stop.
	if kills_this_frame > 0:
		if kills_this_frame >= 4 and kill_quiet > .9 and not reduced_effects:
			punch = maxf(punch, minf(.5, .22 + .03 * kills_this_frame))
		kill_quiet = 0.0
	else:
		kill_quiet += delta
	pops_this_frame = 0
	kills_this_frame = 0
	shards_this_frame = 0
	govern(real_delta)
	tend_art_canvases()
	update_boss_fx(delta)
	intro_t = maxf(0.0, intro_t - (real_delta if real_delta >= 0.0 else delta))
	if not skill_pop.is_empty():
		skill_pop.age = float(skill_pop.age) + delta
	animate_ultimates(delta)
	trauma = maxf(0, trauma - delta * 2.3)
	phase_dark = maxf(0.0, phase_dark - delta)
	if sim.mode == "boss" and not sim.boss_actor().is_empty():
		# The closing colossus: a low tremor that builds through the last third of its run.
		var near: float = smoothstep(.65, 1.0, float(sim.boss_actor().age) / maxf(1.0, float(sim.boss_actor().lifetime)))
		trauma = maxf(trauma, .22 * near)
	boss_hit_clock = maxf(0.0, boss_hit_clock - delta)
	core_pulse = maxf(0, core_pulse - delta * 6)
	# The barrels heat up fast as a boost comes on and cool more slowly after.
	var boost: float = clampf(float(sim.LateGame.fire_rate(sim)) - 1.0, 0.0, 1.0) if sim.mode in ["wave", "boss"] else 0.0
	overheat = move_toward(overheat, boost, delta * (4.0 if boost > overheat else 1.2))
	for i in range(WEAPONS):
		recoil[i] = maxf(0, recoil[i] - delta * 6.5)
		muzzle_limits[i] = maxf(0, muzzle_limits[i] - delta)
		spark_limits[i] = maxf(0, spark_limits[i] - delta)
		pierce_limits[i] = maxf(0, pierce_limits[i] - delta)
		number_limits[i] = maxf(0, number_limits[i] - delta)
	for i in range(numbers.size() - 1, -1, -1):
		numbers[i].age = float(numbers[i].age) + delta
		if float(numbers[i].age) >= .75:
			numbers.remove_at(i)
	status_live.clear()
	for i in range(feedback.size() - 1, -1, -1):
		var fb: Dictionary = feedback[i]
		fb.age = float(fb.age) + delta
		if float(fb.age) >= float(fb.duration):
			feedback_pool.append(fb)
			feedback.remove_at(i)
			continue
		var fb_kind: String = fb.kind
		if fb_kind.begins_with("st_"):
			var bucket: String = "react" if fb_kind.begins_with("st_react_") else fb_kind.substr(3)
			status_live[bucket] = int(status_live.get(bucket, 0)) + 1
	var fx_started: int = Time.get_ticks_usec()
	build_fx.advance(delta)
	profile_add("build_advance", fx_started)
	track_growth(delta)
	update_waves(delta)
	atlas.advance(delta, self)
	if not banner.is_empty():
		banner.age = float(banner.age) + delta
		if float(banner.age) >= float(banner.dur):
			banner = {}
	# The combo reads the sim's own kill counter, so it is always exact.
	if sim != null:
		if kills_seen < 0 or sim.kills < kills_seen:
			kills_seen = sim.kills
		elif sim.kills > kills_seen:
			count_kills(sim.kills - kills_seen)
			kills_seen = sim.kills
	# Waves roll into each other now, so a short banner marks each new wave.
	if sim != null and sim.mode == "wave" and not "banner" in skip:  # (the expedition has its own line)
		var key: String = "%d-%d" % [sim.stage, sim.wave]
		if key != banner_wave:
			banner_wave = key
			show_banner(TranslationServer.translate("第 %02d 波") % sim.wave, TranslationServer.translate(sim.stage_data().title) + "  ·  " + TranslationServer.translate(sim.stage_data().scale_label), 1.3)
	punch = maxf(0, punch - delta * 3.0)
	for key in body_flash.keys():
		body_flash[key] = maxf(0.0, float(body_flash[key]) - delta)
	for key in body_build.keys():
		body_build[key] = maxf(0.0, float(body_build[key]) - delta)
		if body_build[key] <= 0.0:
			body_build.erase(key)
	var real: float = real_delta if real_delta > 0.0 else delta
	for key in star_ups.keys():
		var up: Dictionary = star_ups[key]
		var before: float = float(up.t)
		up.t = before + real
		if before < STAR_UP_LOCK and float(up.t) >= STAR_UP_LOCK and not reduced_effects:
			# The fit-out locks home: the ground takes the blow.
			trauma = minf(.5, trauma + (.14 if int(up.s) == sim.stage else .08))
			punch = maxf(punch, .35)
		if float(up.t) >= star_up_length(int(up.stars)):
			star_ups.erase(key)
	reticle_pos = reticle_pos.lerp(hover, minf(1.0, delta * 24.0))
	var locked: Dictionary = {}
	if sim != null and show_reticle:
		var best: float = INF
		for e in sim.enemies:
			if bool(e.dead):
				continue
			var d: float = hover.distance_to(e.pos)
			if d < float(e.radius) + 16 and d < best:
				best = d
				locked = e
	if not locked.is_empty():
		lock_pos = lock_pos.lerp(locked.pos, minf(1.0, delta * 30.0)) if reticle_lock > .05 else Vector2(locked.pos)
		lock_radius = lerpf(lock_radius, float(locked.radius), minf(1.0, delta * 20.0))
		lock_priority = int(locked.id) == sim.priority_id
	reticle_lock = move_toward(reticle_lock, 1.0 if not locked.is_empty() else 0.0, delta * 9.0)
	combo_pop = maxf(0, combo_pop - delta * 5.0)
	while not combo_events.is_empty() and clock - combo_events[0].x > 1.5:
		combo -= int(combo_events[0].y)
		combo_events.pop_front()
	var bars_wanted: float = 1.0 if not banner.is_empty() and bool(banner.cinematic) and float(banner.age) < float(banner.dur) - .4 else 0.0
	letterbox = move_toward(letterbox, bars_wanted, delta * 3.5)
	for i in range(DUST):
		dust_radius[i] -= dust_speed[i] * delta * (1.0 + 60.0 / maxf(30.0, dust_radius[i]))
		dust_angle[i] += delta * 26.0 / maxf(30.0, dust_radius[i])
		if dust_radius[i] < 26:
			dust_radius[i] = randf_range(520, 700)
			dust_angle[i] = randf() * TAU
	for j in range(turret_flash.size()):
		turret_flash[j] = maxf(0, turret_flash[j] - delta)
	numbers_this_frame = 0
	for i in range(coins.size() - 1, -1, -1):
		if bool(coins[i].get("ultimate", false)) and sim.paused:
			continue
		var coin_delta: float = real_delta if bool(coins[i].get("ultimate", false)) and real_delta >= 0.0 else delta
		coins[i].age = float(coins[i].age) + coin_delta
		if float(coins[i].age) >= float(coins[i].dur):
			if bool(coins[i].get("ultimate", false)):
				ult_arrivals += 1
			coins.remove_at(i)
			coin_arrivals += 1
	if sim != null and sim.mode != last_mode:
		# The boss entrance is staged by the HUD cinematic.
		if sim.mode == "intermission" and sim.wave >= 10:
			# Only the break before the colossus: every wave has its own break (TODO 353).
			show_banner(TranslationServer.translate("第 10 波 · 防御完成"), TranslationServer.translate("警告 · 巨型威胁即将抵达"), 2.6)
			add_feedback("sweep", sim.defense_position(), 0, 900, 1.0)
			add_wave(sim.defense_position(), 22.0, 1.6)
		last_mode = sim.mode
	if glow != null:
		glow.queue_redraw()
	if shade != null:
		(shade.material as ShaderMaterial).set_shader_parameter("time", clock)
		(shade_soft.material as ShaderMaterial).set_shader_parameter("time", clock)
		shade.queue_redraw()
		shade_soft.queue_redraw()
	# Rounds whose target died swerve onto the threat the sim retargeted their
	# shot to (it still deals damage there), or fly off-screen if none is left.
	var living: Dictionary = {}
	if sim != null:
		for e in sim.enemies:
			if not bool(e.dead):
				living[int(e.id)] = e
	var alive: int = b_age.size()
	var i: int = 0
	var field_r: float = sim.magnet_field_radius() if sim != null else 0.0
	var field_boss: int = -1
	var field_at := Vector2.ZERO
	if field_r > 0.0:
		var magnetar: Dictionary = sim.boss_actor()
		field_boss = int(magnetar.id)
		field_at = magnetar.pos
	while i < alive:
		b_age[i] += delta
		if b_age[i] >= 0 and b_target[i] >= 0 and not living.has(b_target[i]) and b_age[i] < b_dur[i]:
			redirect_round(i, living)
		elif field_r > 0.0 and b_target[i] == field_boss and b_crit[i] & 4 == 0 and b_age[i] >= 0 and b_age[i] < b_dur[i]:
			var here: Vector2 = round_position(i, clampf(b_age[i] / b_dur[i], 0, 1))
			if here.distance_to(field_at) <= field_r:
				b_crit[i] = b_crit[i] | 4
				if randf() < sim.MAGNET_DEFLECT:
					deflect_round(i, here)
		if b_age[i] >= b_dur[i]:
			if b_value[i] >= 1.0 and numbers.size() < NUMBER_CAP and numbers_this_frame < 4:
				numbers_this_frame += 1
				add_number(b_to[i] + Vector2(randf_range(-22, 22), randf_range(-14, 6)), b_value[i], b_crit[i] & 1 == 1, false, 11)
			# Swap-remove: draw order of rounds does not matter.
			alive -= 1
			b_from[i] = b_from[alive]
			b_ctrl[i] = b_ctrl[alive]
			b_to[i] = b_to[alive]
			b_age[i] = b_age[alive]
			b_dur[i] = b_dur[alive]
			b_style[i] = b_style[alive]
			b_crit[i] = b_crit[alive]
			b_value[i] = b_value[alive]
			b_target[i] = b_target[alive]
			b_turns[i] = b_turns[alive]
			b_launch[i] = b_launch[alive]
			b_paths[i] = b_paths[alive]
		else:
			i += 1
	if alive != b_age.size():
		b_from.resize(alive)
		b_ctrl.resize(alive)
		b_to.resize(alive)
		b_age.resize(alive)
		b_dur.resize(alive)
		b_style.resize(alive)
		b_paths.resize(alive)
		b_crit.resize(alive)
		b_value.resize(alive)
		b_target.resize(alive)
		b_turns.resize(alive)
		b_launch.resize(alive)

func on_retargeted(old_target: int, new_target: int) -> void:
	if redirects.size() > 400:
		redirects.clear()
	redirects[old_target] = new_target

func on_focused(target_id: int) -> void:
	# Focus fire: every round on screen swerves onto the chosen threat.
	var target: Dictionary = sim.find_enemy(target_id)
	if target.is_empty():
		return
	for i in range(b_age.size()):
		if b_crit[i] & 8 == 0 and b_target[i] != target_id and b_target[i] >= 0 and b_turns[i] < sim.MAX_RETARGETS and b_age[i] < b_dur[i]:
			swerve(i, target)
	add_feedback("focus", target.pos, 0, float(target.radius), .55)
	add_wave(target.pos, 14.0, .9)
	punch = maxf(punch, .35)

func round_heading(i: int, progress: float) -> Vector2:
	var t: float = round_parameter(i, progress)
	return ((b_ctrl[i] - b_from[i]) * (1.0 - t) + (b_to[i] - b_ctrl[i]) * t).normalized()

func round_goal(i: int, target: Dictionary) -> Vector2:
	var progress: float = clampf(b_age[i] / b_dur[i], 0.0, 1.0)
	var here: Vector2 = round_position(i, progress)
	var velocity: Vector2 = (Vector2(target.end) - Vector2(target.start)) / maxf(.01, float(target.lifetime))
	return Vector2(target.pos) + velocity * here.distance_to(target.pos) / sim.PROJECTILE_SPEED

func round_can_follow(i: int, target: Dictionary) -> bool:
	var progress: float = clampf(b_age[i] / b_dur[i], 0.0, 1.0)
	var here: Vector2 = round_position(i, progress)
	var goal: Vector2 = round_goal(i, target)
	return Guidance.accepts(here, Guidance.control(here, round_heading(i, progress), goal), goal, b_launch[i], sim.PROJECTILE_SPEED)

func set_round_route(i: int, here: Vector2, heading: Vector2, goal: Vector2) -> void:
	b_from[i] = here
	b_ctrl[i] = Guidance.control(here, heading, goal)
	b_to[i] = goal
	b_age[i] = minf(0.0, b_age[i])
	b_paths[i] = curve_lengths(here, b_ctrl[i], goal)
	b_dur[i] = maxf(.001, b_paths[i][-1] / sim.PROJECTILE_SPEED)
	b_crit[i] = b_crit[i] | 2

func swerve(i: int, best: Dictionary) -> void:
	if not round_can_follow(i, best):
		return
	var progress: float = clampf(b_age[i] / b_dur[i], 0.0, 1.0)
	var here: Vector2 = round_position(i, progress)
	var heading: Vector2 = round_heading(i, progress)
	var goal: Vector2 = round_goal(i, best)
	set_round_route(i, here, heading, goal)
	b_target[i] = int(best.id)
	b_turns[i] += 1

func deflect_round(i: int, here: Vector2) -> void:
	var progress: float = clampf(b_age[i] / b_dur[i], 0.0, 1.0)
	var heading: Vector2 = round_heading(i, progress)
	var side: float = 1.0 if randf() < .5 else -1.0
	var offset: float = wrapf(heading.angle() - b_launch[i], -PI, PI)
	var desired: float = clampf(offset + side * .5, -Guidance.HALF_CONE, Guidance.HALF_CONE)
	var goal: Vector2 = here + Vector2.from_angle(b_launch[i] + (offset + desired) * .5) * 1400.0
	if not Guidance.accepts(here, Guidance.control(here, heading, goal), goal, b_launch[i], sim.PROJECTILE_SPEED):
		goal = here + heading * 1400.0
	set_round_route(i, here, heading, goal)
	b_target[i] = -1
	b_value[i] = 0.0
	if spark_limits[0] <= 0:
		spark_limits[0] = .05
		add_feedback("spark", here, 0, 9.0, .2)

func on_shot_deflected(point: Vector2, heading: Vector2, turned: float) -> void:
	add_feedback("spark", point, 1, 12.0, .25)

func redirect_round(i: int, living: Dictionary) -> void:
	var progress: float = clampf(b_age[i] / b_dur[i], 0.0, 1.0)
	var here: Vector2 = round_position(i, progress)
	var heading: Vector2 = round_heading(i, progress)
	var best: Dictionary = {}
	var nearest: float = INF
	var followed: int = int(redirects.get(b_target[i], -1))
	if b_turns[i] < sim.MAX_RETARGETS:
		if living.has(followed) and round_can_follow(i, living[followed]):
			best = living[followed]
		else:
			for e in living.values():
				var distance: float = here.distance_to(e.pos)
				if distance < nearest and round_can_follow(i, e):
					nearest = distance
					best = e
	if not best.is_empty():
		swerve(i, best)
	else:
		set_round_route(i, here, heading, here + heading * 1400.0)
		b_target[i] = -1
		b_value[i] = 0.0

func reset_growth() -> void:
	coins.clear()
	coin_arrivals = 0
	ult_arrivals = 0
	prev_levels = {}
	growth.clear()
	for i in range(WEAPONS):
		dock_age[i] = -1

func track_growth(delta: float) -> void:
	growth_bounce = maxf(0, growth_bounce - delta * 3)
	if sim == null or sim.paused or sim.mode == "title":
		return
	if prev_levels.is_empty():
		prev_levels = sim.levels.duplicate()
		prev_owned = sim.owned.duplicate()
	else:
		var delay: float = 0
		for key in sim.levels:
			var gained: int = int(sim.levels[key]) - int(prev_levels.get(key, 0))
			if gained > 0:
				growth.append({"key": key, "gained": gained, "age": -delay, "slot": growth.size() % 6})
				delay += .22
		for i in range(WEAPONS):
			if sim.owned[i] and not bool(prev_owned[i]):
				dock_age[i] = 0.0
		prev_levels = sim.levels.duplicate()
		prev_owned = sim.owned.duplicate()
	for i in range(growth.size() - 1, -1, -1):
		var before: float = float(growth[i].age)
		growth[i].age = before + delta
		if before < 0 and float(growth[i].age) >= 0:
			growth_bounce = 1.0
			add_wave(sim.defense_position(), 12.0, 1.0)
			core_pulse = 1.0
		if float(growth[i].age) > 1.6:
			growth.remove_at(i)
	for i in range(WEAPONS):
		if dock_age[i] >= 0:
			dock_age[i] += delta
			if dock_age[i] >= .9:
				dock_age[i] = -1
				add_feedback("shards", sim.weapon_origin(i), i, 26, .6)
				add_wave(sim.weapon_origin(i), 24.0, 1.2)
				trauma = minf(.5, trauma + .2)
				punch = maxf(punch, .5)

func on_late_event(kind: String, point: Vector2) -> void:
	match kind:
		"overload":
			add_wave(point, 40.0, 1.4)
			core_pulse = 1.0
			trauma = minf(.6, trauma + .25)
		"weak_hit":
			add_wave(point, 18.0, .7)
			punch = maxf(punch, .35)
		"weak_break":
			add_wave(point, 46.0, 1.3)
			trauma = minf(.7, trauma + .4)
			punch = maxf(punch, .8)
		"runner_go":
			add_wave(point, 10.0, .5)
		"knock":
			add_wave(point, 30.0, .9)
			core_pulse = maxf(core_pulse, .7)
			punch = maxf(punch, .3)

func draw_outlined_at(canvas: CanvasItem, pos: Vector2, text: String, size: int, color: Color) -> void:
	canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(BG, .9 * color.a))
	canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func shake_offset() -> Vector2:
	if reduced_effects:
		return Vector2.ZERO
	return Vector2(sin(clock * 19), sin(clock * 23 + 1.7)) * trauma * trauma * 9

# Inside the lowered-light-speed domain everything that moves is Doppler shifted
# as seen from the core: approaching = blue, receding = red, smeared along its motion.
const RED_SHIFT := Color("ff6b55")
const BLUE_SHIFT := Color("6fb8ff")

func doppler_k() -> float:
	if sim == null or sim.ult.is_empty() or str(sim.ult.kind) != "lightspeed":
		return 0.0
	return ultimate_art.doppler_strength(float(sim.ult.age))

func doppler_ghosts(p: Vector2, r: float, motion: Vector2, k: float) -> void:
	# Light lag: a blue image runs ahead of the body and a red one trails behind.
	if k <= .01 or motion == Vector2.ZERO:
		return
	var dir: Vector2 = motion.normalized()
	var lag: float = minf(r, 30.0) * (.5 + 1.8 * k)
	var segs: int = clampi(int(r), 16, 72)
	draw_arc(p + dir * lag, r, 0, TAU, segs, Color(BLUE_SHIFT, .15 * k), maxf(3.0, r * .12), true)
	draw_arc(p + dir * lag, r, 0, TAU, segs, Color(BLUE_SHIFT, .6 * k), 1.6, true)
	draw_arc(p - dir * lag, r, 0, TAU, segs, Color(RED_SHIFT, .15 * k), maxf(3.0, r * .12), true)
	draw_arc(p - dir * lag, r, 0, TAU, segs, Color(RED_SHIFT, .6 * k), 1.6, true)

func doppler_tint(base: Color, at: Vector2, motion: Vector2, k: float) -> Color:
	if k <= 0.0 or motion == Vector2.ZERO:
		return base
	var toward: float = motion.normalized().dot((sim.defense_position() - at).normalized())
	var shift: Color = BLUE_SHIFT if toward > 0 else RED_SHIFT
	return Color(base.lerp(shift, clampf(absf(toward) * 1.3, 0, 1) * k * .95), base.a)

func draw_bullets() -> void:
	# All rounds go out in three batched calls: white trails, amber trails, heads.
	var trails := PackedVector2Array()
	var hot := PackedVector2Array()
	var heads := PackedVector2Array()
	var needles := PackedVector2Array()
	sr_trails.clear()
	sr_hot.clear()
	sr_heads.clear()
	sr_needles.clear()
	sr_bright.clear()
	for i in range(b_age.size()):
		var age: float = b_age[i]
		if age < 0:
			continue
		var t: float = age / b_dur[i]
		var style: int = b_style[i]
		var round_look: int = sim.stage if style == TURRET_STYLE else style
		var pos: Vector2 = round_position(i, t)
		var dir: Vector2 = round_heading(i, t)
		# Fixed-length tracer that grows out of the muzzle: a glowing pellet,
		# not a hair-thin line spanning half the screen.
		# Fresh rounds grow their tracer out of the muzzle; swerved ones (flag 2) keep it.
		var grow: float = 1.0 if b_crit[i] & 2 else minf(1.0, t * 8.0)
		var streak: float = 1.0 + .8 * overheat  # overclocked rounds draw longer tracers
		var back: Vector2 = pos - dir * 14.0 * grow * streak
		var crit: bool = b_crit[i] & 1 == 1
		if round_look > 0:
			scale_round(round_look, pos, dir, grow, t, i, style == TURRET_STYLE, crit)
			continue
		# Only the silo and the turret ring fire cosmetic rounds; chapter weapons
		# draw their own attacks (draw_weapon_rounds / draw_sweeps / strikes).
		if style == TURRET_STYLE:
			if crit:
				hot.append(pos - dir * 10.0 * grow * streak)
				hot.append(pos)
			else:
				needles.append(pos - dir * 10.0 * grow * streak)
				needles.append(pos)
			continue
		if crit:
			hot.append(back)
			hot.append(pos)
		else:
			trails.append(back)
			trails.append(pos)
		heads.append(pos)
		heads.append(pos + dir * 2.5)
	# Scale rounds were collected in `sr` (packed arrays are passed by value).
	trails.append_array(sr_trails)
	hot.append_array(sr_hot)
	heads.append_array(sr_heads)
	needles.append_array(sr_needles)
	var bright: PackedVector2Array = sr_bright
	glow_trails = trails
	glow_heads = heads
	# Rounds fly away from the core: in the slow-light domain they burn red.
	var dk: float = doppler_k()
	var red_k: float = dk * .9
	# Clarity (TODO 382): a sky full of rounds steps back so the threats read; crits stay hot.
	var hush: float = 1.0
	if clarity:
		hush = lerpf(1.0, .4, smoothstep(60.0, 240.0, float(trails.size() + needles.size()) * .5))
		if hush < .99:
			glow_trails = PackedVector2Array()
	if trails.size() > 1:
		draw_multiline(trails, Color(INK.lerp(RED_SHIFT, red_k), (.45 + .35 * dk) * hush), 1.4 + 1.2 * dk)
	if hot.size() > 1:
		draw_multiline(hot, Color(ACCENT.lerp(RED_SHIFT, red_k), .75), 1.6)
	if heads.size() > 1:
		draw_multiline(heads, Color(INK.lerp(Color(1, .72, .66), red_k), lerpf(1.0, .55, 1.0 - hush) if hush < 1.0 else 1.0), 3.0 if hush > .7 else 2.2)
	if needles.size() > 1:
		draw_multiline(needles, Color(GREY.lerp(RED_SHIFT, red_k), .95 * hush), 1.3)
	if bright.size() > 1:
		draw_multiline(bright, Color(1, 1, 1, .95).lerp(RED_SHIFT, red_k), 2.0)

# Scale-round segments, appended in place (members, so no copies per append).
var sr_trails := PackedVector2Array()
var sr_hot := PackedVector2Array()
var sr_heads := PackedVector2Array()
var sr_needles := PackedVector2Array()
var sr_bright := PackedVector2Array()

func seg(key: String, a: Vector2, b: Vector2) -> void:
	match key:
		"trails":
			sr_trails.append(a)
			sr_trails.append(b)
		"hot":
			sr_hot.append(a)
			sr_hot.append(b)
		"heads":
			sr_heads.append(a)
			sr_heads.append(b)
		"needles":
			sr_needles.append(a)
			sr_needles.append(b)
		_:
			sr_bright.append(a)
			sr_bright.append(b)

func scale_round(look: int, pos: Vector2, dir: Vector2, grow: float, t: float, i: int, small: bool, crit: bool) -> void:
	# One projectile per scale (chapter 1 keeps the classic tracer in draw_bullets).
	var k: float = .7 if small else 1.0
	var nrm: Vector2 = dir.orthogonal()
	var lines: String = "hot" if crit else ("needles" if small else "trails")
	var core: String = "hot" if crit else "bright"
	match look:
		1:
			# Earth orbit - rail slug: a hard bright head with crackling sparks along it.
			seg(core, pos - dir * 4.0 * k, pos)
			var flick: float = 1.0 if (i + int(clock * 30.0)) % 2 == 0 else -1.0
			seg("hot", pos - dir * 6.0 * k, pos - dir * 9.0 * k + nrm * 3.0 * flick * k)
			seg(lines, pos - dir * 14.0 * grow * k, pos - dir * 5.0 * k)
		2:
			# Inner system - plasma: a soft ball (a cross of short strokes) with a short wake.
			for a in [0.0, PI * .5, PI * .25, -PI * .25]:
				var d: Vector2 = dir.rotated(a) * 2.6 * k
				seg("hot" if crit else "heads", pos - d, pos + d)
			seg(lines, pos - dir * 10.0 * grow * k, pos - dir * 3.0 * k)
		3:
			# Outer system - rail needle: long, thin, bright-tipped.
			seg(lines, pos - dir * 28.0 * grow * k, pos)
			seg(core, pos - dir * 3.0, pos)
		4:
			# Oort cloud - ice shard: a spinning diamond.
			var spin_dir: Vector2 = dir.rotated(t * 14.0 + i)
			var side: Vector2 = spin_dir.orthogonal()
			var tip: Vector2 = pos + spin_dir * 5.0 * k
			var tail: Vector2 = pos - spin_dir * 5.0 * k
			var l: Vector2 = pos + side * 2.2 * k
			var r: Vector2 = pos - side * 2.2 * k
			seg(core, tip, l)
			seg(core, l, tail)
			seg(core, tail, r)
			seg(core, r, tip)
		5:
			# Stellar neighbourhood - photon: a short, bright dash.
			seg(core, pos - dir * 9.0 * grow * k, pos)
			seg(lines, pos - dir * 18.0 * grow * k, pos - dir * 9.0 * k)
		6:
			# Milky Way - pulse: a small breathing hexagon.
			var r: float = (2.6 + 1.4 * sin(t * 24.0 + i)) * k
			var ring_key: String = "hot" if crit or i % 2 == 0 else "needles"
			for j in range(6):
				seg(ring_key, pos + Vector2.from_angle(j * TAU / 6) * r, pos + Vector2.from_angle((j + 1) * TAU / 6) * r)
		7:
			# Supercluster - graviton: a lensing ring around a pin-point core.
			for j in range(6):
				seg("hot", pos + Vector2.from_angle(j * TAU / 6 + t * 6.0) * 4.0 * k, pos + Vector2.from_angle((j + 1) * TAU / 6 + t * 6.0) * 4.0 * k)
			seg("bright", pos - dir * 1.0, pos + dir * 1.0)
		8:
			# Observable universe - cosmic ray: a zig-zag streak.
			var p0: Vector2 = pos - dir * 16.0 * grow * k
			var pts: Array[Vector2] = []
			for j in range(5):
				var wiggle: float = 0.0 if j == 0 or j == 4 else (2.5 if j % 2 else -2.5)
				pts.append(p0.lerp(pos, j / 4.0) + nrm * wiggle * k)
			for j in range(4):
				seg(core, pts[j], pts[j + 1])
		9:
			# The brane - string: a short vibrating sine segment.
			var p0: Vector2 = pos - dir * 14.0 * grow * k
			var phase: float = clock * 30.0 + i
			for j in range(5):
				seg("hot", p0.lerp(pos, j / 5.0) + nrm * sin(phase + j * 1.3) * 2.4 * k, p0.lerp(pos, (j + 1) / 5.0) + nrm * sin(phase + (j + 1) * 1.3) * 2.4 * k)

func scale_spark(look: int, p: Vector2, r: float, t: float, fade: float, col: Color, seed_value: float) -> void:
	var ease: float = 1.0 - pow(1.0 - t, 3)
	match look:
		1:
			# Electric: three jagged little arcs.
			for j in range(3):
				var a: float = j * TAU / 3 + seed_value
				var mid: Vector2 = p + Vector2.from_angle(a + .4) * r * .5 * ease
				stroke(p, mid, Color(col, fade))
				stroke(mid, p + Vector2.from_angle(a) * r * (.7 + ease * .5), Color(ACCENT, fade))
		2:
			# Plasma splash: a hot disc and a soft ring.
			draw_circle(p, r * .45 * (1.0 - t), Color(col, fade * .6))
			ring(p, r * (.5 + ease * .8), Color(col, fade), 1.2)
		3:
			# Pierce: one long bright line straight through the point.
			var d: Vector2 = Vector2.from_angle(seed_value)
			stroke(p - d * r * (.4 + ease * 1.4), p + d * r * (.4 + ease * 1.4), Color(col, fade))
		4:
			# Ice: little diamonds flung out.
			for j in range(5):
				var a: float = j * TAU / 5 + seed_value
				shape(p + Vector2.from_angle(a) * r * (.3 + ease * 1.1), 2.2 * (1.0 - t) + .5, 4, a, Color(col, fade))
		5:
			# Photon: a clean expanding halo.
			ring(p, r * (.3 + ease * 1.5), Color(col, fade), 1.6)
		6:
			# Pulse: two ripples.
			ring(p, r * (.3 + ease), Color(col, fade), 1.2)
			ring(p, r * (.1 + ease * .6), Color(ACCENT, fade * .7), 1.0)
		7:
			# Graviton: space pinching in - a ring that contracts.
			ring(p, r * (1.4 - ease * 1.1), Color(ACCENT, fade), 1.4)
			ring(p, r * .25, Color(col, fade), 1.0)
		8:
			# Cosmic ray: forked lightning.
			for j in range(3):
				var a: float = seed_value + j * 2.1
				var mid: Vector2 = p + Vector2.from_angle(a) * r * .6 * ease
				stroke(p, mid, Color(col, fade))
				stroke(mid, mid + Vector2.from_angle(a + .7) * r * .5 * ease, Color(col, fade * .8))
				stroke(mid, mid + Vector2.from_angle(a - .7) * r * .5 * ease, Color(col, fade * .8))
		9:
			# String: a wavy ring still ringing.
			var last: Vector2 = Vector2.ZERO
			for j in range(25):
				var a: float = j * TAU / 24
				var q: Vector2 = p + Vector2.from_angle(a) * r * (.5 + ease * .8) * (1.0 + .12 * sin(a * 6.0 + t * 20.0) * (1.0 - t))
				if j > 0:
					stroke(last, q, Color(ACCENT, fade))
				last = q
		_:
			ring(p, r * (.4 + t), Color(col, fade), 1.5)
			for j in range(4):
				var a: float = j * TAU / 4 + seed_value
				var dir := Vector2(cos(a), sin(a))
				stroke(p + dir * r * t, p + dir * r * (t + .35), Color(col, fade))

func coin_position(c: Dictionary, age_offset: float = 0.0) -> Vector2:
	var t: float = clampf((float(c.age) + age_offset) / float(c.dur), 0, 1)
	var e: float = t * t
	var from: Vector2 = c.from
	var ctrl: Vector2 = c.ctrl
	if bool(c.get("ultimate", false)):
		# One cubic path and one smooth clock: no stop/jump between scatter
		# and suction, and no velocity snap when the stream reaches the HUD.
		var u: float = t * t * (3.0 - 2.0 * t)
		var inlet: Vector2 = money_anchor + Vector2(float(c.get("lane", 0.0)), 85.0)
		var a: Vector2 = from.lerp(ctrl, u)
		var b: Vector2 = ctrl.lerp(inlet, u)
		var d: Vector2 = inlet.lerp(money_anchor, u)
		var point: Vector2 = a.lerp(b, u).lerp(b.lerp(d, u), u)
		var side: Vector2 = (money_anchor - from).normalized().orthogonal()
		return point + side * sin(u * TAU + float(c.get("phase", 0.0))) * sin(PI * t) * sin(PI * t) * 10.0
	return from.lerp(ctrl, e).lerp(ctrl.lerp(money_anchor, e), e)

func show_banner(title: String, subtitle: String, duration: float, cinematic: bool = false) -> void:
	banner = {"title": banner_line(title, 46), "subtitle": banner_line(subtitle, 15), "age": 0.0, "dur": duration, "cinematic": cinematic, "text": title}

func banner_line(text: String, size: int) -> TextLine:
	var key: String = text + "|" + str(size)
	if not banner_cache.has(key):
		if banner_cache.size() > 40:
			banner_cache.clear()
		var line := TextLine.new()
		line.add_string(text, font, size)
		banner_cache[key] = line
	return banner_cache[key]

func ease_out_back(t: float) -> float:
	var c: float = 1.70158
	return 1 + (c + 1) * pow(t - 1, 3) + c * pow(t - 1, 2)

func on_click(point: Vector2) -> void:
	add_feedback("click", point, 0, 26, .42)
	add_wave(point, 9.0, .8)

func draw_reticle() -> void:
	if not show_reticle or unified_cursor:
		return
	var k: float = smoothstep(0.0, 1.0, reticle_lock)
	var center: Vector2 = reticle_pos.lerp(lock_pos, k)
	var radius: float = lerpf(13.0, lock_radius + 12.0, k)
	var col: Color = (ACCENT if lock_priority else INK).lerp(INK, 1.0 - k) if k > 0 else INK
	var spin: float = clock * 1.4 * (1.0 - k)
	for j in range(4):
		var a: float = spin + PI * .25 + j * PI * .5
		draw_arc(center, radius, a - .32, a + .32, 8, col, 2.0, true)
	draw_circle(reticle_pos, 2.0, INK)
	if k > .5:
		for j in range(4):
			var dir := Vector2.from_angle(j * PI * .5)
			draw_line(center + dir * (radius + 3), center + dir * (radius + 9), Color(col, k), 1.5, true)

func draw_staging() -> void:
	if combo >= 10 and not "combo" in skip:
		if combo != combo_shown:
			combo_line = TextLine.new()
			combo_line.add_string(TranslationServer.translate("连击 ×") + sim.Catalog.number(combo), font, 26)
			combo_shown = combo
		var hot: bool = combo >= 100
		var scale: float = 1.0 + combo_pop * (.25 if hot else .12)
		var anchor := Vector2(1120, 30)
		var size: Vector2 = combo_line.get_size()
		draw_set_transform(anchor, 0, Vector2.ONE * scale)
		combo_line.draw_outline(get_canvas_item(), Vector2(-size.x, -size.y * .5), 6, Color(BG, .9))
		combo_line.draw(get_canvas_item(), Vector2(-size.x, -size.y * .5), ACCENT if hot else INK)
		draw_set_transform(Vector2.ZERO)
	# Cinematic bars for the boss entrance.
	if letterbox > 0:
		var h: float = 52 * smoothstep(0.0, 1.0, letterbox)
		draw_rect(Rect2(-150, -20, 1300, h), Color(BG, .96))
		draw_rect(Rect2(-150, 640 - h, 1300, h), Color(BG, .96))
	if banner.is_empty() or "banner" in skip:
		return
	var age: float = banner.age
	var dur: float = banner.dur
	var enter: float = clampf(age / .3, 0, 1)
	var leave: float = clampf((age - (dur - .4)) / .4, 0, 1)
	var alpha: float = smoothstep(0.0, 1.0, enter) * (1 - leave)
	var title: TextLine = banner.title
	var subtitle: TextLine = banner.subtitle
	var center := Vector2(500, 210)
	var grow: float = 1.12 - .12 * ease_out_back(enter)
	var rise: float = (1 - smoothstep(0.0, 1.0, enter)) * 26 - leave * 18
	var size: Vector2 = title.get_size()
	# Glyphs rise into place one after another, each with a slight overshoot.
	var text: String = str(banner.get("text", ""))
	var gx: float = center.x - size.x * .5
	for i in range(text.length()):
		var ch: String = text.substr(i, 1)
		var cw: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		var k: float = clampf((age - i * .045) / .4, 0, 1)
		var e: float = ease_out_back(k)
		var a: float = smoothstep(0.0, 1.0, k) * (1 - leave)
		var lift: float = (1.0 - e) * 22.0 - leave * 18.0
		var at := Vector2(gx, center.y + size.y * .3 + lift)
		draw_string_outline(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 8, Color(BG, .9 * a))
		draw_string(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(INK, a))
		gx += cw
	var span: float = 240 * smoothstep(0.0, 1.0, clampf((age - .1) / .45, 0, 1))
	var line_y: float = center.y + rise + size.y * .5 + 10
	draw_line(Vector2(center.x - span, line_y), Vector2(center.x - 20, line_y), Color(GREY, .7 * alpha), 1.2, true)
	draw_line(Vector2(center.x + 20, line_y), Vector2(center.x + span, line_y), Color(GREY, .7 * alpha), 1.2, true)
	var sub_size: Vector2 = subtitle.get_size()
	subtitle.draw(get_canvas_item(), Vector2(center.x - sub_size.x * .5, line_y + 8), Color(ACCENT if bool(banner.cinematic) else GREY, alpha))

func draw_glow() -> void:
	var prof: int = Time.get_ticks_usec()
	draw_glow_layer()
	profile_add("glow", prof)

func draw_glow_layer() -> void:
	# Everything here is additive: overlaps brighten instead of covering.
	if sim == null or reduced_effects:
		return
	if sim.mode == "transition":
		var reveal: float = smoothstep(4.2,6.2,sim.mode_time)
		var center: Vector2 = sim.defense_position_at(sim.stage+1)
		var halo: float = core_outer*(2.2+core_pulse*.6)
		glow.draw_texture_rect(GlowTexture,Rect2(center-Vector2.ONE*halo,Vector2.ONE*halo*2),false,Color(1,1,1,(.16+core_pulse*.12)*reveal))
		for s in range(sim.stage+1):
			for k in range(sim.BODIES[s].size()):
				if not sim.body_converted_at(s,k): continue
				var index: int = k
				for previous in range(s): index += sim.BODIES[previous].size()
				var at: Vector2 = center+Vector2.from_angle(index*.71+sim.elapsed*.25)*(150.0+index%3*14.0)
				var r: float = (float(sim.BODIES[s][k].size)*3.2+26.0)*.4
				glow.draw_texture_rect(GlowTexture,Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(1,1,1,.18*reveal))
		for i in range(DUST):
			var r: float = dust_radius[i]
			var spot: Vector2 = center+Vector2.from_angle(dust_angle[i])*r
			var near: float = clampf(1.0-r/600.0,0,1)
			var radius: float = 2.5+near*2.5
			glow.draw_texture_rect(GlowTexture,Rect2(spot-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,(.1+near*.25)*reveal))
		return
	if glow_trails.size() > 1:
		glow.draw_multiline(glow_trails, Color(.55, .55, .55, .07), 6.0)
	# Every round's head carries a soft light; dense fire becomes a rain of light.
	for j in range(0, glow_heads.size(), 4):
		var head: Vector2 = glow_heads[j]
		glow.draw_texture_rect(GlowTexture, Rect2(head - Vector2.ONE * 7, Vector2.ONE * 14), false, Color(1, 1, 1, .32))
	if glow_heads.size() > 1:
		glow.draw_multiline(glow_heads, Color(.8, .8, .8, .18), 7.0)
	var core_at: Vector2 = sim.defense_position()
	var halo: float = core_outer * (2.2 + core_pulse * .6)
	glow.draw_texture_rect(GlowTexture, Rect2(core_at - Vector2.ONE * halo, Vector2.ONE * halo * 2), false, Color(1, 1, 1, .16 + core_pulse * .12))
	for s in sim.slugs:
		glow.draw_texture_rect(GlowTexture, Rect2(Vector2(s.pos) - Vector2.ONE * 22, Vector2.ONE * 44), false, Color(ACCENT, .55))
	var fatigued: int = 0
	for e in sim.enemies:
		if fatigued >= 40:
			break
		if not bool(e.dead) and e.has("fatigue"):
			fatigued += 1
			var hum: float = minf(46.0, float(e.radius) * (1.6 + float(e.fatigue) * .12))
			glow.draw_texture_rect(GlowTexture, Rect2(Vector2(e.pos) - Vector2.ONE * hum, Vector2.ONE * hum * 2), false, Color(RESONANCE, .08 + .03 * float(e.fatigue)))
	for l in sim.lenses:
		build_fx.ring_at(glow, l.pos, sim.LENS_RADIUS * (.55 + .08 * sin(clock * 3.0)), Color(ACCENT, .22))
		if randf() < .5:
			build_fx.inflow(l.pos, sim.LENS_RADIUS)
	BodyArsenalFx.glow(self, glow)
	var overdrive_glow: int = 0
	for p in sim.shots:
		if str(p.get("mode", "")) == "overdrive":
			overdrive_glow += 1
			if overdrive_glow <= [60, 30, 12][perf_level]:
				glow.draw_texture_rect(GlowTexture, Rect2(Vector2(p.pos) - Vector2.ONE * 14.0, Vector2.ONE * 28.0), false, Color(ACCENT, .5))
			continue
		if str(p.get("mode", "")) == "sling":
			var gathered: float = minf(3.0, float(p.get("laps", 0.0)))
			var travel: Vector2 = (Vector2(p.end) - Vector2(p.from)).normalized()
			if p.has("ctrl"):
				travel = sim.curve_tangent(p.from, p.ctrl, p.end, clampf(float(p.age) / float(p.duration), 0, 1))
			glow.draw_texture_rect(GlowTexture, Rect2(Vector2(p.pos) - Vector2.ONE * (26.0 + gathered * 8.0), Vector2.ONE * (52.0 + gathered * 16.0)), false, Color(ACCENT, .7))
			build_fx.flame_at(glow, Vector2(p.pos) - travel * 18.0, 16.0 + gathered * 4.0, Color(1, .8, .5, .45), travel.angle() - PI * .5)
	if not sim.sling.is_empty():
		var sling_halo: float = 20.0 + minf(3.0, sim.sling_laps()) * 10.0
		glow.draw_texture_rect(GlowTexture, Rect2(sim.sling_point() - Vector2.ONE * sling_halo, Vector2.ONE * sling_halo * 2), false, Color(ACCENT, .6))
	for key in body_build:
		var bt: float = 1.0 - float(body_build[key]) / BODY_BUILD_TIME
		var s2: int = int(key) / 16
		var k2: int = int(key) % 16
		if bt > .5 and bt < .9 and sim.body_converted_at(s2, k2):
			var spot2: Vector2 = sim.body_position(s2, k2)
			var size2: float = body_visual_radius(s2, k2) * 2.4
			var power2: float = 1.0 - (bt - .5) / .4
			glow.draw_texture_rect(GlowTexture, Rect2(spot2 - Vector2.ONE * size2, Vector2.ONE * size2 * 2.0), false, Color(1, 1, 1, .5 * power2 * power2))
	for key in star_ups:
		var up: Dictionary = star_ups[key]
		var v: float = float(up.t) - STAR_UP_LOCK
		if v > -.25 and v < .5 and sim.body_converted_at(int(up.s), int(up.k)):
			var spot: Vector2 = sim.body_position(int(up.s), int(up.k))
			var size_now: float = body_visual_radius(int(up.s), int(up.k)) * (2.6 if v > 0.0 else 1.8)
			var power: float = (1.0 - v / .5) if v > 0.0 else (v + .25) / .25 * .3
			glow.draw_texture_rect(GlowTexture, Rect2(spot - Vector2.ONE * size_now, Vector2.ONE * size_now * 2.0), false, Color(1, 1, 1, .55 * power * power))
	var fx_started: int = Time.get_ticks_usec()
	build_fx.draw_glow(glow)
	profile_add("build_glow", fx_started)
	# Several ordinary impacts in the same small area quickly saturate to white.
	# Keep two glow layers per cell while leaving the actual hits, outlines and
	# distinctive skill effects untouched. Sparse fights draw every impact.
	var impact_cells: Dictionary = {}
	var crowded_impacts: bool = feedback.size() >= 12
	for fx in feedback:
		var t: float = float(fx.age) / float(fx.duration)
		var p: Vector2 = fx.pos
		var r: float = float(fx.size)
		if bool(fx.get("dim", false)):
			continue
		# Large flashes include bosses and signature abilities; retain them in full.
		if crowded_impacts and r <= 32.0 and str(fx.kind) in ["pop", "flash", "spark", "burst"] and not (str(fx.kind) == "burst" and int(fx.weapon) != 0):
			var cell := Vector2i(floori(p.x / 36.0), floori(p.y / 36.0))
			var layers: int = int(impact_cells.get(cell, 0))
			if layers >= 2:
				continue
			impact_cells[cell] = layers + 1
		match str(fx.kind):
			"pop":
				# The snap of a kill: a hot core that collapses fast.
				var core_r: float = r * (1.5 - t)
				glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * core_r, Vector2.ONE * core_r * 2), false, Color(1, .95, .82, pow(1 - t, 3.0) * .85))
			"flash":
				var size: float = r * (.6 + t * .8)
				glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * size, Vector2.ONE * size * 2), false, Color(1, 1, 1, (1 - t) * (1 - t) * .9))
				# Shockwave: a bright ring that thins as it races outward.
				var shock: float = r * .45 * (1 - pow(1 - t, 2.5))
				glow.draw_arc(p, shock, 0, TAU, 40, Color(1, 1, 1, (1 - t) * .55), 1 + 6 * (1 - t), true)
			"embers":
				for j in range(9):
					var a: float = j * 2.399 + int(fx.seed) * .7
					var drift: Vector2 = Vector2(cos(a), sin(a)) * r * (.5 + t * (.6 + (j % 3) * .25)) + Vector2(0, t * t * 16)
					var size: float = (5.0 - (j % 3)) * (1 - t)
					glow.draw_texture_rect(GlowTexture, Rect2(p + drift - Vector2.ONE * size, Vector2.ONE * size * 2), false, Color(1, .92, .8, (1 - t) * (1 - t) * .7))
			"convert":
				var bloom: float = clampf((t - .45) / .55, 0, 1)
				if bloom > 0:
					var size: float = r * 3 + bloom * r * 6 + 40
					glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * size, Vector2.ONE * size * 2), false, Color(1, .92, .7, (1 - bloom) * .9))
			"muzzle":
				# Overclocked the flash runs white-hot: larger, brighter, a warm halo round it.
				var flare: float = r * (2.4 + 1.4 * overheat)
				if overheat > .01:
					glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * flare * 1.5, Vector2.ONE * flare * 3.0), false, Color(HOT, (1 - t) * .35 * overheat))
				glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * flare, Vector2.ONE * flare * 2.0), false, Color(1, 1, 1, (1 - t) * (.5 + .4 * overheat)))
			"spark", "critical":
				var col: Color = Color(ACCENT, (1 - t) * .8) if fx.kind == "critical" else Color(1, 1, 1, (1 - t) * .45)
				glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * r * 1.6, Vector2.ONE * r * 3.2), false, col)
			"beam":
				glow.draw_line(p, fx.end, Color(1, 1, 1, (1 - t) * .25), r * 9, true)
			"burst":
				var size: float = r * (.5 + t * .7)
				glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * size, Vector2.ONE * size * 2), false, Color(1, 1, 1, (1 - t) * (1 - t) * .35))
			"sweep":
				var radius: float = r * (1 - pow(1 - t, 3))
				glow.draw_arc(p, radius, 0, TAU, 128, Color(1, 1, 1, (1 - t) * .35), 10.0 * (1 - t) + 2, true)
	for c in coins:
		if float(c.age) < 0:
			continue
		var q: Vector2 = coin_position(c)
		glow.draw_texture_rect(GlowTexture, Rect2(q - Vector2.ONE * 9, Vector2.ONE * 18), false, Color(1, 1, 1, .5))
	# Converted bodies glow, brighter on each shot: they should read as trophies.
	if sim.mode != "transition":
		for s in range(sim.stage + 1):
			for k in range(sim.BODIES[s].size()):
				if not sim.body_converted_at(s, k):
					continue
				var at: Vector2 = sim.body_position(s, k)
				var lit: float = pow(clampf(float(body_flash.get(s * 16 + k, 0.0)) / BODY_KICK_TIME, 0, 1), 3.0)
				var body_halo: float = (float(sim.BODIES[s][k].size) * 3.2 + 26.0) * (1.0 if s == sim.stage else .4)
				glow.draw_texture_rect(GlowTexture, Rect2(at - Vector2.ONE * body_halo, Vector2.ONE * body_halo * 2), false, Color(1, 1, 1, .18 + lit * .35))
	for i in range(DUST):
		var r: float = dust_radius[i]
		var spot: Vector2 = core_at + Vector2.from_angle(dust_angle[i]) * r
		var near: float = clampf(1.0 - r / 600.0, 0, 1)
		var size: float = 2.5 + near * 2.5
		glow.draw_texture_rect(GlowTexture, Rect2(spot - Vector2.ONE * size, Vector2.ONE * size * 2), false, Color(1, 1, 1, .1 + near * .25))

const WELL_STYLES := {"6:5": "hole", "7:4": "attractor", "8:4": "void", "9:4": "curl"}

func draw_well_style(style: String, at: Vector2, r: float, open: float, k: float) -> void:
	# The other gravity guns, each in its own shape (TODO 367). White only, no glare.
	match style:
		"hole":
			# Sagittarius A*: a tilted accretion disc round a black heart, its near side brighter.
			draw_circle(at, r * .2, Color(BG, .95 * open))
			draw_set_transform_matrix(scene_transform * Transform2D(.35, Vector2(1.0, .32), 0.0, at))
			for j in range(4):
				var rr: float = r * (.38 + j * .17)
				var spin: float = clock * (2.2 - j * .4)
				draw_arc(Vector2.ZERO, rr, spin, spin + TAU * .7, 32, Color(INK, (.8 - j * .15) * open), 2.0 - j * .3, true)
			draw_set_transform_matrix(scene_transform)
			draw_arc(at, r * .24, 0.0, TAU, 28, Color(INK, .9 * open), 1.6, true)
		"attractor":
			# The Great Attractor: galaxies stream in from every side along curving paths.
			for j in range(10):
				var d0: float = j * TAU / 10.0
				var u: float = fposmod(clock * .5 + j * .13, 1.0)
				var pts := PackedVector2Array()
				for q in range(9):
					var s: float = q / 8.0
					pts.append(at + Vector2.from_angle(d0 + s * .9) * r * (1.0 - s * .85))
				draw_polyline(pts, Color(INK, .25 * open), 1.0, true)
				var c: Vector2 = at + Vector2.from_angle(d0 + u * .9) * r * (1.0 - u * .85)
				draw_circle(c, 2.6 * (1.0 - u * .5), Color(INK, .9 * open))
		"void":
			# The cold spot: an empty disc, its rim a broken dotted line, nothing alight inside.
			draw_circle(at, r * .92, Color(BG, .55 * open))
			for j in range(36):
				var a: float = j * TAU / 36.0 + clock * .2
				if j % 3 != 0:
					draw_circle(at + Vector2.from_angle(a) * r, 1.5, Color(INK, .7 * open))
			for j in range(6):
				var a2: float = j * TAU / 6.0 - clock * .4
				draw_line(at + Vector2.from_angle(a2) * r * .9, at + Vector2.from_angle(a2) * r * .7, Color(INK, .45 * open), 1.0, true)
		"curl":
			# The ninth dimension: space wound into a coil, seen end on, turning.
			var turns: int = 3
			var pts2 := PackedVector2Array()
			for q in range(64):
				var s2: float = q / 63.0
				var a3: float = clock * 2.5 + s2 * TAU * turns
				pts2.append(at + Vector2.from_angle(a3) * r * (.15 + .85 * s2) * (1.0 - .3 * k))
			draw_polyline(pts2, Color(INK, .75 * open), 1.4, true)
			draw_rect(Rect2(at - Vector2.ONE * r * .12, Vector2.ONE * r * .24), Color(INK, .8 * open), false, 1.2)

func draw_jupiter_well(at: Vector2, r: float, open: float, k: float, spot: bool) -> void:
	# Jupiter's well (TODO 366): its cloud belts, flattened and turning, squeezing toward the middle
	# as the well closes, and the Great Red Spot riding round one side. No spirals, no glare.
	var flat := Transform2D(-.18, Vector2(1.0, .5), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(scene_transform * Transform2D(0.0, Vector2.ONE, 0.0, at) * flat)
	var squeeze: float = 1.0 - .45 * k
	for j in range(5):
		var rr: float = r * (.35 + j * .16) * squeeze
		var spin: float = clock * (.6 - j * .08) * (1.0 if j % 2 == 0 else -1.0)
		var gap: float = .5 + .25 * float(j % 3)
		draw_arc(Vector2.ZERO, rr, spin, spin + TAU - gap, 36, Color(INK, (.55 - j * .07) * open), 1.6 if j % 2 == 0 else 1.0, true)
	var eye_at: Vector2 = Vector2.from_angle(clock * .9) * r * .62 * squeeze
	var eye: float = r * (.16 if not spot else .24)
	draw_set_transform_matrix(scene_transform * Transform2D(0.0, Vector2.ONE, 0.0, at) * flat * Transform2D(0.0, Vector2(1.6, 1.0), 0.0, eye_at))
	draw_arc(Vector2.ZERO, eye, 0.0, TAU, 20, Color(INK, (.9 if spot else .65) * open), 1.8 if spot else 1.3, true)
	draw_arc(Vector2.ZERO, eye * .5, clock * 3.0, clock * 3.0 + 4.0, 10, Color(INK, .5 * open), 1.0, true)
	draw_set_transform_matrix(scene_transform)

const QUAKE_STYLES := {"0:2": "rooftop", "4:1": "ice", "5:4": "pulse", "6:0": "shell", "7:5": "flow"}

func draw_quake_style(style: String, at: Vector2, r: float, q: float, shock: int, seed_n: int) -> void:
	var a: float = 1.0 - q
	match style:
		"rooftop":
			# A hammer blow on the roof: jagged cracks run out across the ground, dust where they stop.
			for j in range(7):
				var dir: float = j * TAU / 7.0 + seed_n * .9
				var pts := PackedVector2Array([at])
				for k in range(1, 6):
					var bend: float = sin(seed_n * 1.3 + j * 2.1 + k * 1.9) * .35
					pts.append(at + Vector2.from_angle(dir + bend * .4) * r * k / 5.0)
				draw_polyline(pts, Color(INK, a * .85), 1.6 * a + .4, true)
				if shock == 0:
					draw_circle(pts[pts.size() - 1], 3.0 + 6.0 * q, Color(INK, a * .18))
		"ice":
			# Ice crystallises outward: a ring of spikes pointing away from the core.
			var spikes: int = 18
			for j in range(spikes):
				var d: Vector2 = Vector2.from_angle(j * TAU / spikes + seed_n * .3)
				var base: Vector2 = at + d * r * .82
				var tip: Vector2 = at + d * r * (1.0 + .12 * float(j % 3))
				var side: Vector2 = d.orthogonal() * r * .045
				draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), Color(INK, a * .55))
			if shock == 0:
				draw_circle(at, r * .82, Color(INK, a * .05))
		"pulse":
			# A star's pulsation: the halo swells, then strands of corona whip out of its edge.
			draw_circle(at, r * .85, Color(INK, a * .08))
			for j in range(9):
				var d0: float = j * TAU / 9.0 + seed_n * .5
				var pts := PackedVector2Array()
				for k in range(8):
					var u: float = k / 7.0
					pts.append(at + Vector2.from_angle(d0 + u * .55 * sin(seed_n + j)) * r * (.8 + .35 * u))
				draw_polyline(pts, Color(INK, a * (.7 - .3 * float(j % 2))), 1.3, true)
		"shell":
			# An exploding shell of gas: a grainy ring of particles, thicker the bigger the blast.
			var grains: int = 46 if r > 200.0 else 30
			for j in range(grains):
				var d: Vector2 = Vector2.from_angle(j * TAU / grains + float(seed_n) * .2)
				var spread: float = 1.0 + .14 * sin(j * 3.7 + seed_n)
				draw_circle(at + d * r * spread, 1.6 + .8 * float(j % 3), Color(INK, a * .8))
			draw_circle(at, r * .3 * a, Color(INK, a * .12))
		"flow":
			# Galaxies streaming outward along curved filaments.
			for j in range(6):
				var d0: float = j * TAU / 6.0 + seed_n * .4
				var pts := PackedVector2Array()
				for k in range(10):
					var u: float = k / 9.0
					pts.append(at + Vector2.from_angle(d0 + u * 1.1) * r * (.25 + .8 * u))
				draw_polyline(pts, Color(INK, a * .55), 1.2, true)
				draw_circle(pts[pts.size() - 1], 2.4, Color(INK, a * .9))

func draw_burst_style(style: String, p: Vector2, r: float, t: float, fade: float, col: Color, seed_value: float) -> void:
	# Each attack lands its own way (TODO 364), instead of every one ending in the same ring.
	var out: float = 1.0 - pow(1.0 - t, 3)
	match style:
		"salvo":
			# Sparks thrown out of a short flash.
			if t < .25:
				draw_circle(p, r * .35 * (1.0 - t / .25), Color(col, .45 * (1.0 - t / .25)))
			for j in range(10):
				var d: Vector2 = Vector2.from_angle(j * 2.39 + seed_value)
				var len: float = r * (.25 + .15 * float(j % 3))
				var a0: float = r * .2 + out * r * .75
				stroke(p + d * a0, p + d * (a0 + len * (1.0 - t)), Color(col, fade * .8), 1.4)
		"induction":
			# Lightning forks out from the spike.
			for j in range(6):
				var d: Vector2 = Vector2.from_angle(j * TAU / 6.0 + seed_value)
				var side: Vector2 = d.orthogonal()
				var pts := PackedVector2Array([p])
				for k in range(1, 5):
					var wob: float = (1.0 if (k + j) % 2 == 0 else -1.0) * r * .09 * sin(seed_value * 3.0 + k * 1.7 + t * 30.0)
					pts.append(p + d * r * out * k / 4.0 + side * wob)
				draw_polyline(pts, Color(col, fade * .85), 1.4, true)
		"flare":
			# A blob of plasma that boils and fades.
			var blob := PackedVector2Array()
			for j in range(18):
				var a: float = j * TAU / 18.0
				blob.append(p + Vector2.from_angle(a) * r * (.35 + .45 * out) * (1.0 + .18 * sin(a * 5.0 + t * 14.0 + seed_value)))
			draw_colored_polygon(blob, Color(col, .22 * fade))
			blob.append(blob[0])
			draw_polyline(blob, Color(col, .6 * fade), 1.2, true)
		"crystal":
			# Shards spinning out of the break.
			for j in range(8):
				var d: Vector2 = Vector2.from_angle(j * TAU / 8.0 + seed_value)
				var c: Vector2 = p + d * r * (.15 + .85 * out)
				var spin: float = seed_value + j + t * 9.0
				var s: float = r * .12 * (1.0 - t * .6)
				draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(spin) * s * 1.6, c + Vector2.from_angle(spin + 2.4) * s, c + Vector2.from_angle(spin - 2.4) * s]), Color(col, fade * .8))
		"loom":
			# The net's threads drawn in to a knot.
			var pull: float = r * 2.4 * (1.0 - out)
			for j in range(8):
				var d: Vector2 = Vector2.from_angle(j * TAU / 8.0 + seed_value)
				stroke(p + d * pull, p + d * pull * .25, Color(col, fade * .7), 1.1)
			draw_circle(p, 3.0 + 4.0 * t, Color(col, fade * .8))
		"infall":
			# Everything falls to the middle, then one flash.
			if t < .6:
				ring(p, r * 1.4 * (1.0 - t / .6), Color(col, .7 * (1.0 - t / .6) + .2), 1.4)
			else:
				var k: float = (t - .6) / .4
				draw_circle(p, r * .5 * (1.0 - k), Color(col, .5 * (1.0 - k)))
		"darkmine":
			# A hole in space opens and closes.
			var open: float = sin(t * PI)
			draw_circle(p, r * .7 * open, Color(BG, .9 * fade))
			ring(p, r * .7 * open, Color(col, fade * .5), 1.0)
		"ghost":
			# Two slashes cross where the hijacked threat struck.
			var s2: float = r * (.4 + .6 * out)
			for j in range(2):
				var d: Vector2 = Vector2.from_angle(seed_value + j * PI * .5 + PI * .25)
				stroke(p - d * s2, p + d * s2, Color(col, fade * .85), 1.6)
		"golden":
			# A four-point glint.
			var g: float = r * .6 * (1.0 - abs(t * 2.0 - 1.0))
			for j in range(4):
				var d: Vector2 = Vector2.from_angle(j * PI * .5 + t * 1.5)
				stroke(p - d * g * .15, p + d * g, Color(col, fade), 1.6)
		"corona":
			# The whole sky lights up once, without a ring.
			draw_circle(p, r, Color(col, .12 * (1.0 - t)))
		"triton":
			# Triton's one sweep round the dying storm.
			var a1: float = seed_value + out * TAU
			draw_arc(p, r, a1 - .9, a1, 16, Color(col, fade * .8), 2.0, true)
			draw_circle(p + Vector2.from_angle(a1) * r, 4.0, Color(col, fade))
		_:
			ring(p, r * out, Color(col, fade * .85), 1.0 + 1.2 * (1 - t))

func draw_feedback() -> void:
	for fx in feedback:
		var t: float = float(fx.age) / float(fx.duration)
		var p: Vector2 = fx.pos
		var fade: float = (1 - t) * (.55 if reduced_effects else 1.0)
		if not str(fx.kind) in KEEP_BRIGHT:
			fade *= HIT_GAIN
		if bool(fx.get("dim", false)):
			fade *= LEGACY_GAIN
		var r: float = float(fx.size)
		var seed_value: int = int(fx.seed)
		if str(fx.kind).begins_with("st_"):
			build_fx.draw_event(fx, t, fade)
			continue
		match str(fx.kind):
			"pop":
				# A kill snaps: a crisp ring punches out, four chunks are flung, all within a beat.
				var e: float = 1 - pow(1 - t, 3)
				ring(p, r * (.5 + 1.5 * e), Color(INK, (1 - t) * .95), 1.0 + 3.5 * (1 - t))
				for j in range(4):
					var a: float = j * TAU / 4 + seed_value * .37
					var q: Vector2 = p + Vector2.from_angle(a) * r * (.4 + 1.6 * e)
					shape(q, 4.5 * (1 - t) + 1.0, 3, a + t * 9.0, Color(INK, 1 - t))
			"burst":
				var reach: float = r * (1 - pow(1 - t, 3))
				var col: Color = ACCENT if int(fx.weapon) == 1 else INK
				if str(fx.get("style", "")) != "":
					draw_burst_style(str(fx.style), p, r, t, fade, col, seed_value)
					continue
				ring(p, reach, Color(col, fade * .85), 1.0 + 1.2 * (1 - t))
				if t < .35:
					draw_circle(p, r * .35 * (1 - t / .35), Color(col, .5 * HIT_GAIN * (1 - t / .35)))
				for j in range(8):
					var a: float = j * TAU / 8 + seed_value
					stroke(p + Vector2.from_angle(a) * reach * .8, p + Vector2.from_angle(a) * reach, Color(col, fade * .6), 1.2)
			"power_up":
				if t < 0.0:
					continue
				# A ring closes in on the gun, it flashes, three chevrons rise off it.
				var close_in: float = clampf(t / .45, 0.0, 1.0)
				if close_in < 1.0:
					ring(p, r * (3.2 - 2.2 * close_in * close_in), Color(ACCENT, .85 * close_in), 1.6)
				else:
					var k2: float = (t - .45) / .55
					if k2 < .4:
						draw_circle(p, r * (1.0 + .8 * k2), Color(1, 1, 1, .5 * (1.0 - k2 / .4)))
					ring(p, r * (1.0 + 1.6 * k2), Color(INK, .8 * (1.0 - k2)), 1.4)
					for j in range(3):
						var y0: float = -r - 6.0 - j * 7.0 - 18.0 * k2
						var w2: float = 5.0
						var a3: float = (1.0 - k2) * (1.0 - j * .25)
						stroke(p + Vector2(-w2, y0 + 4.0), p + Vector2(0, y0), Color(ACCENT, a3), 1.6)
						stroke(p + Vector2(0, y0), p + Vector2(w2, y0 + 4.0), Color(ACCENT, a3), 1.6)
			"pierce":
				var destination: Vector2 = fx.end
				for j in range(4):
					stroke(p.lerp(destination, j * .25), p.lerp(destination, j * .25 + .14), Color(GREY, fade * .7), 1.2)
				ring(destination, 4 + 6 * t, Color(GREY, fade * .6))
			"beam":
				var destination: Vector2 = fx.end
				draw_line(p, destination, Color(INK, fade * .08), r * 6, true)
				draw_line(p, destination, Color(INK, fade * .9), r, true)
			"muzzle":
				draw_circle(p, r * (1 - t * .5) * (1.0 + .35 * overheat), Color(INK.lerp(Color.WHITE, overheat), fade))
			"convert":
				if t < .5:
					var k: float = t / .5
					for j in range(3):
						var gather: float = (1 - pow(k, 1.6)) * (90 + j * 26) + r
						ring(p, gather, Color(ACCENT if j == 0 else INK, k * .9), 1.4)
				else:
					var k: float = (t - .5) / .5
					ring(p, r + 10 + k * 120, Color(INK, (1 - k) * .8), 1.4)
			"focus":
				# Lock lines from the core and every gun to the focused threat.
				var reach: float = 1 - pow(1 - minf(1.0, t * 3.0), 2)
				var origins: Array[Vector2] = [sim.defense_position()]
				for w in range(WEAPONS):
					if sim.owned[w]:
						origins.append(sim.weapon_origin(w))
				for o in origins:
					stroke(o, o.lerp(p, reach), Color(ACCENT, fade * .55), 1.2)
				ring(p, r + 14 + (1 - fade) * 26, Color(ACCENT, fade), 1.6)
			"mandel":
				# The threat hops along its own orbit of z -> z^2 + c: escapers leap
				# off the screen and burst, prisoners spiral into the set and vanish.
				var orbit: PackedVector2Array = fx.get("orbit", PackedVector2Array([p]))
				var escaped: bool = bool(fx.get("escaped", true))
				var last: int = orbit.size() - 1
				var hop: float = clampf(t * 1.15, 0, 1) * last
				var reached: int = int(hop)
				var ghost: Vector2 = orbit[mini(reached, last)].lerp(orbit[mini(reached + 1, last)], hop - reached)
				for j in range(mini(reached + 1, last)):
					if escaped and j == last - 1:
						break
					draw_line(orbit[j], orbit[j + 1], Color(ACCENT, fade * .22), 5.0, true)
					draw_line(orbit[j], orbit[j + 1], Color(ACCENT, fade), 1.6, true)
					draw_circle(orbit[j + 1], 2.6, Color(1, 1, 1, fade))
				if escaped and reached >= last - 1:
					# The leap to infinity: a streak and a burst where it left.
					var leave: Vector2 = orbit[last - 1]
					stroke(leave, ghost, Color(INK, fade * .8))
					ring(leave, 6.0 + (hop - (last - 1)) * 30.0, Color(ACCENT, fade), 1.4)
				elif not escaped and t > .75:
					ring(ghost, r * (1.0 - (t - .75) / .25) + 1.0, Color(INK, fade), 1.2)
				draw_circle(ghost, r * .9 * (1.0 - t * .5) + 2.0, Color(1, .85, .5, .2 * fade))
				shape(ghost, r * .5 * (1.0 - t * .5) + 1.5, 4, t * 9.0 + seed_value, Color(Color.WHITE, fade))
			"click":
				var ease: float = 1 - pow(1 - t, 3)
				ring(p, r * (.3 + ease), Color(INK, fade * .8), 1.4)
				for j in range(6):
					var dir := Vector2.from_angle(j * TAU / 6 + .3)
					stroke(p + dir * r * (.4 + ease * .7), p + dir * r * (.6 + ease * .9), Color(INK, fade))
			"spark", "critical":
				var col: Color = ACCENT if fx.kind == "critical" else INK
				scale_spark(sim.stage if sim != null else 0, p, r, t, fade, col, seed_value)
				if fx.kind == "critical":
					ink(TranslationServer.translate("暴击"), p + Vector2(14, -16 - t * 12), Color(ACCENT, fade), 12)
			"shards", "boss_death":
				var boss: bool = fx.kind == "boss_death"
				var travel: float = 1 - pow(1 - t, 3)
				if boss:
					for k in range(3):
						ring(p, r * (.2 + travel * (1.2 + k * .5)), Color(ACCENT if k == 0 else INK, fade * .7), 3.0 - k)
				else:
					ring(p, r * (.3 + travel * 1.4), Color(INK, fade * .5), 1.0)
				if not boss and not reduced_effects and batching:
					draw_shards_batched(fx, p, r, t, fade, travel)
				elif not reduced_effects or boss:
					# Shards fly at different speeds with a short motion trail.
					var lag: float = 1 - pow(1 - maxf(0, t - .08), 3)
					for j in range(28 if boss else 11):
						var a: float = j * 2.399 + seed_value
						var dir := Vector2(cos(a), sin(a))
						var reach: float = r * (.6 + (j % 5) * .32)
						var q: Vector2 = p + dir * reach * travel
						var size: float = (6.0 if boss else 3.4) * (1 - t * .8) + .6
						stroke(p + dir * reach * lag, q, Color(INK, fade * .45), 1.0)
						shape(q, size, 3, a + t * 11, Color(INK if j % 3 else GREY, fade))

const SHARD_PIECES := 11
const SHARD_COS := -0.5  # a third of a turn, for the shard triangles' other two corners
const SHARD_SIN := 0.8660254

func draw_shards_batched(fx: Dictionary, p: Vector2, r: float, t: float, fade: float, travel: float) -> void:
	# The kill shards (TODO 369): the same eleven pieces and trails as the plain loop, written
	# straight into the batch. A late fight keeps ~90 of these alive; per-piece calls cost ~2.4 ms.
	var reach: PackedVector2Array = fx.get("shard_reach", PackedVector2Array())
	var turn: PackedFloat32Array = fx.get("shard_turn", PackedFloat32Array())
	if reach.is_empty():
		var seed_value: int = int(fx.seed)
		for j in range(SHARD_PIECES):
			var a: float = j * 2.399 + seed_value
			reach.append(Vector2(cos(a), sin(a)) * r * (.6 + (j % 5) * .32))
			turn.append(a)
		fx.shard_reach = reach
		fx.shard_turn = turn
	var lag: float = 1 - pow(1 - maxf(0, t - .08), 3)
	var size: float = 3.4 * (1 - t * .8) + .6
	var spin: float = t * 11
	var trail := Color(INK, fade * .45)
	var bright := Color(INK, fade)
	var dim := Color(GREY, fade)
	var s0: int = seg_points.size()
	var c0: int = seg_colors.size()
	var v0: int = tri_points.size()
	var i0: int = tri_indices.size()
	seg_points.resize(s0 + SHARD_PIECES * 2)
	seg_colors.resize(c0 + SHARD_PIECES)
	tri_points.resize(v0 + SHARD_PIECES * 3)
	tri_colors.resize(v0 + SHARD_PIECES * 3)
	tri_indices.resize(i0 + SHARD_PIECES * 3)
	for j in range(SHARD_PIECES):
		var d: Vector2 = reach[j]
		var q: Vector2 = p + d * travel
		seg_points[s0] = p + d * lag
		seg_points[s0 + 1] = q
		seg_colors[c0 + j] = trail
		s0 += 2
		var c: Vector2 = Vector2.from_angle(turn[j] + spin) * size
		var fill: Color = bright if j % 3 else dim
		tri_points[v0] = q + c
		tri_points[v0 + 1] = q + Vector2(c.x * SHARD_COS - c.y * SHARD_SIN, c.x * SHARD_SIN + c.y * SHARD_COS)
		tri_points[v0 + 2] = q + Vector2(c.x * SHARD_COS + c.y * SHARD_SIN, -c.x * SHARD_SIN + c.y * SHARD_COS)
		tri_colors[v0] = fill
		tri_colors[v0 + 1] = fill
		tri_colors[v0 + 2] = fill
		tri_indices[i0] = v0
		tri_indices[i0 + 1] = v0 + 1
		tri_indices[i0 + 2] = v0 + 2
		v0 += 3
		i0 += 3

# ---------- scene ----------

func glare() -> float:
	# How much a small bright mark may shine at the current magnification: 1 at normal size, about
	# 7% at the start of a scale jump, when the next chapter's world is drawn SCALE_STEP times up
	# (its suns and the core would otherwise fill the screen with white).
	return 1.0 / pow(maxf(1.0, scene_transform.get_scale().x), .85)

func core(center: Vector2, layers: int, live: bool = false, view_stage: int = -1, reveal: float = 1.0) -> void:
	var stage_now: int = sim.stage if view_stage < 0 else view_stage
	# One hexagonal shell per scale reached; the live core also shows upgrades:
	# damage grows the heart and adds a shell per doubling milestone, launcher
	# tiers orbit as nodes, crit lights amber sparks, pierce/lock links the nodes.
	var swell: float = 1 + core_pulse * .08 + (growth_bounce * .22 if live else 0.0)
	var inner: float = 9.0
	var shells: int = layers
	if live:
		var damage: int = int(sim.levels.damage)
		inner += minf(10.0, damage * .06) * reveal
		for threshold in [10, 25, 50, 75, 100, 125, 150]:
			if damage >= threshold:
				shells += 1
		shells = mini(shells, 10)
	# Levelling up: the shells open like an iris with a new one among them, then lock home one at
	# a time, outermost first, each flaring as it seats.
	var morphing: bool = live and core_morph > 0.0
	if morphing:
		shells += 1
		core_shells = shells
	var heart: float = sin(core_morph * PI) if morphing else 0.0
	inner *= swell * (1.0 + heart * .9)
	var gap: float = 5.0 * swell
	# A scale jump starts with the next chapter's world SCALE_STEP times up: its core would fill the
	# middle of the screen with solid white (and the glass glow would bloom it). Magnified, the
	# heart dims (glare) and the shells keep thin on screen (line_thin), settling as the camera
	# pulls back.
	var g: float = glare()
	var leaving: float = core_open if live else 0.0
	for i in range(shells, 0, -1):
		var spin: float = clock * (.25 if i % 2 else -.18) + i * .3
		var opened: float = 0.0
		var seating: float = 0.0
		if morphing:
			var seat_at: float = MORPH_CLOSE + MORPH_RUN * float(shells - i) / shells
			var closing: float = clampf((core_morph - seat_at + MORPH_RUN / shells) / (MORPH_RUN / shells), 0.0, 1.0)
			opened = smoothstep(0.0, MORPH_CLOSE * .8, core_morph) * (1.0 - closing * closing * closing)
			seating = exp(-pow((core_morph - seat_at) / .05, 2.0))
			spin += opened * (2.4 if i % 2 else -2.4)
		spin += leaving * (1.6 if i % 2 else -1.6)
		var shell_r: float = lerpf(inner + i * gap * (1.0 + opened * 6.0), OPEN_REACH * (.7 + .3 * float(i) / shells), leaving)
		shape(center, shell_r, 6, spin, Color(0, 0, 0, 0), Color(ACCENT if seating > .3 else (GREY if i == 1 else DIM), .9 * (reveal if i > layers else 1.0) * (.4 + .6 * g) * (1.0 - leaving)), 1.4 if i <= layers else 1.0)
	shape(center, inner, 6, clock * .4, Color(INK, INK.a * g))
	var outer: float = inner + shells * gap
	if not live:
		return
	if sim.mode != "transition" and stage_now == sim.stage:
		# TODO 437: the rewind cracks belong to this chapter's core only — never on the next scale
		# arriving 25x large during a chapter transition (it showed as a giant band across the screen).
		core_cracks(center, inner, outer)
	var sparks: int = mini(16, int(sim.levels.crit) / 3)
	for j in range(sparks):
		var a: float = j * TAU / maxi(1, sparks) - clock * .3
		draw_circle(center + Vector2(cos(a), sin(a)) * (outer + 4), 1.6, Color(ACCENT, reveal))
	# Turrets bought with the turret upgrade: each one is a real shooter in the
	# sim and flashes and recoils on its own staggered beat.
	var count: int = sim.turret_count()
	ensure_turret_visuals()
	var city: bool = stage_now == 0
	if count >= 3 and not city and (int(sim.levels.pierce) > 0 or int(sim.levels.targets) > 0):
		var loop := PackedVector2Array()
		for j in range(mini(sim.TURRET_RINGS[0], count)):
			loop.append(sim.turret_position_at(j, stage_now))
		loop.append(loop[0])
		draw_polyline(loop, Color(GREY, .3 * reveal), 1.0, true)
	begin_batch()
	var far: float = outer
	for j in range(count):
		var lit: float = clampf(turret_flash[j] / .12, 0, 1)
		var home: Vector2 = sim.turret_position_at(j, stage_now)
		var arrive: float = smoothstep(float(j) / maxi(1,count) * .25, .7 + float(j) / maxi(1,count) * .25, reveal)
		far = maxf(far, home.distance_to(center))
		var aim: float = turret_aim[j]
		var barrel := Vector2.from_angle(aim)
		var spot: Vector2 = center.lerp(home, arrive) - barrel * 3.0 * lit
		var size: float = (4.6 + 1.2 * lit) * swell * (1.4 if city else 1.0)
		shape(spot, size, 3, aim, Color(GREY.lerp(INK, lit), arrive))
		stroke(spot, spot + barrel * (size + 6), Color(GREY.lerp(INK, lit).lerp(HOT, .85 * overheat), .9 * arrive))
	flush_batch()
	var owned_turrets: int = int(sim.levels.get("turrets", 0))
	if owned_turrets > count and count > 0:
		ink("×" + str(owned_turrets), sim.turret_position_at(count - 1,stage_now) + Vector2(16, 6), Color(GREY,reveal), 12)
	core_outer = outer + 16 if city or count == 0 else far + 6

func ensure_turret_visuals() -> void:
	var previous: int = turret_aim.size()
	var count: int = sim.turret_count()
	turret_flash.resize(count)
	turret_aim.resize(count)
	for j in range(previous, count):
		turret_aim[j] = -PI * .5

# Inner solar system: Earth's place on its orbit (the planetary defense shrinks into it).
const EARTH_ANGLE: float = 2.3
const EARTH_ORBIT: float = 165.0

# Lines in a magnified scene keep their on-screen width (set around each stage_scene; see glare()).
var line_thin: float = 1.0

func stage_scene(index: int, preview_reveal: float = -1.0) -> void:
	line_thin = 1.0 / pow(maxf(1.0, scene_transform.get_scale().x), .8)
	stage_scene_body(index, preview_reveal)
	line_thin = 1.0

func stage_scene_body(index: int, preview_reveal: float = -1.0) -> void:
	var c := Vector2(500, 325)
	var time: float = 0.0 if reduced_effects else clock
	match index:
		0:
			# TODO 432: the old block skyline is gone — each district's own silhouettes (zone_backdrop
			# city_sky) stand on this ground line now.
			draw_line(Vector2(-150, 600), Vector2(1150, 600), DIM, 1.5)
			# Left of centre: the notice line above the dock sits over the middle of the ground.
			if not "ground_label" in skip:  # (the expedition's module cards stand here)
				ink(TranslationServer.translate("01 / 防御指挥中心"), Vector2(-120, 624), DIM, 12)
		1:
			ring(c, 190, DARK)
			ring(c, 247, DARK)
			draw_circle(c, 81, SHADE)
			ring(c, 81, DIM, 2)
			if index != sim.stage or sim.mode == "transition":
				draw_circle(c + Vector2(247, -33), 9, DARK)
			ink(TranslationServer.translate("地球"), c + Vector2(-15, 106), DIM, 13)
		2:
			# Terrestrial planets inside the main asteroid belt.
			for r in [70.0, 118.0, EARTH_ORBIT, 215.0]:
				ring(c, r, DARK)
			atlas.points_at(self, atlas.belt, c, time * .01)
			var home: Vector2 = c + Vector2.from_angle(EARTH_ANGLE) * EARTH_ORBIT
			draw_circle(home, 6.0, Color("2c2c2c"))
			ring(home, 6.0, GREY, 1.4)
			ring(home, 13.0 + sin(time * 2.0) * 1.5, Color(ACCENT, .35))
			ink(TranslationServer.translate("地球"), home + Vector2(-34, 24), GREY, 12)
			draw_circle(c, 42, SHADE)
			ring(c, 42, GREY, 2)
			ink(TranslationServer.translate("太阳"), c + Vector2(-15, 62), DIM, 13)
			ink(TranslationServer.translate("主小行星带 / MAIN BELT"), Vector2(170, 590), Color(GREY, .8), 12)
		3:
			# Giant planets, with the whole inner system shrunk to a speck at the centre.
			for r in [92.0, 148.0, 205.0, 255.0]:
				ring(c, r, DARK)
			atlas.dashed_ring(self, c, 296.0, Color(DIM, .7), 1.0, 96)
			atlas.points_at(self, atlas.kuiper, c, time * .006)
			for r in [16.0, 22.0, 28.0]:
				ring(c, r, Color(DARK, .9))
			draw_circle(c, 9, Color("3a3a3a"))
			ring(c, 9, GREY, 1.4)
			ink(TranslationServer.translate("太阳"), c + Vector2(-15, 50), DIM, 12)
			ink(TranslationServer.translate("柯伊伯带 / KUIPER BELT"), Vector2(170, 590), Color(GREY, .8), 12)
		_:
			begin_batch()
			atlas.draw(self, index)
			flush_batch()
	var core_at: Vector2 = (Vector2(500, 572) if index == 0 else c) + (core_shift if index == sim.stage and preview_reveal < 0.0 else Vector2.ZERO)
	if core_charge > 0.0 and index == sim.stage:
		# The charge: light gathering hard into the core before the dash.
		var q: float = core_charge
		draw_texture_rect(GlowTexture, Rect2(core_at - Vector2.ONE * (60.0 + 90.0 * q), Vector2.ONE * (120.0 + 180.0 * q)), false, Color(1, .88, .6, .55 * q))
		draw_texture_rect(GlowTexture, Rect2(core_at - Vector2.ONE * 26.0, Vector2.ONE * 52.0), false, Color(1, 1, .95, .8 * q))
	core(core_at, index + 1, preview_reveal >= 0.0 or (index == sim.stage and sim.mode != "transition"), index, maxf(0.0,preview_reveal) if preview_reveal >= 0.0 else 1.0)

func body_pick_radius(body_stage: int, slot: int) -> float:
	return 44.0 if body_stage == 7 else 32.0 if body_stage == 8 else float(sim.BODIES[body_stage][slot].size) + 16.0

func body_has_disc(body_stage: int, slot: int) -> bool:
	return bool(sim.BODIES[body_stage][slot].get("disc", true))

func body_at(point: Vector2) -> int:
	# The unconverted body of the current scale under the cursor, or -1.
	if sim == null or sim.mode in ["title", "transition", "victory"]:
		return -1
	var best: int = -1
	var nearest: float = INF
	for k in range(sim.BODIES[sim.stage].size()):
		if sim.body_converted_at(sim.stage, k):
			continue
		var d: float = point.distance_to(sim.body_position(sim.stage, k))
		if d < body_pick_radius(sim.stage, k) and d < nearest:
			nearest = d
			best = k
	return best

func on_body_fired(body_stage: int, slot: int, origin: Vector2, destination: Vector2, critical: bool) -> void:
	var key: int = body_stage * 16 + slot
	body_flash[key] = BODY_KICK_TIME
	if not tracks_bodies():
		body_aim[key] = (destination - origin).angle()   # (the classic: the barrel jumps to the shot)
	var style: int = int(sim.BODIES[body_stage][slot].get("style", body_stage % 6))
	var radius: float = body_visual_radius(body_stage, slot)
	var scale: float = body_visual_scale(body_stage, slot)
	var build_t: float = 1.0 - float(body_build.get(key, 0.0)) / BODY_BUILD_TIME
	if not reduced_effects:
		radius *= 1.0 + sin(build_t * PI * 3.0) * pow(1.0 - build_t, 2.0) * .15
	var muzzle: Vector2 = origin + (destination - origin).normalized() * (radius + 7 * scale)
	if legacy_skip(body_stage):
		return
	add_feedback("muzzle", muzzle, style, 7.0 if body_stage == sim.stage else 4.0, .18)
	dim_last(body_stage)

const SHELL_SIDES: Dictionary = {"twin": 4, "pods": 3, "panels": 4, "dish": 4, "tri": 3, "penta": 5, "octa": 8, "dyson": 6, "node": 6}

func draw_shells() -> void:
	# Celestial cannons fire heavy shells shaped like their own silhouette, slow
	# and bright, trailing ghosts — never confused with the turret or arsenal rounds.
	begin_batch()
	draw_shells_batched()
	flush_batch()

func draw_shells_batched() -> void:
	for p in sim.shots:
		if not p.has("body") or p.has("swarm"):
			continue
		var bs: int = int(p.get("body_stage", 0))
		var slot: int = int(p.body)
		if bs >= sim.BODIES.size() or slot >= sim.BODIES[bs].size():
			continue
		var form: String = str(sim.BODIES[bs][slot].get("form", "node"))
		var at: Vector2 = p.pos
		var dir: Vector2 = (Vector2(p.end) - Vector2(p.from)).normalized()
		var col: Color = ACCENT if bool(p.crit) else INK
		var r: float = 6.5 if bs == sim.stage else 5.0
		var spin: float = clock * 5.0 + slot
		for g in range(3, 0, -1):
			var ghost: Vector2 = at - dir * g * (r * 1.6)
			shell_shape(form, ghost, r * (1.0 - g * .17), spin - g * .35, Color(col, .3 - g * .07), 1.0)
		shell_shape(form, at, r, spin, col, 1.7)

func shell_shape(form: String, at: Vector2, r: float, spin: float, col: Color, w: float) -> void:
	var none := Color(0, 0, 0, 0)
	if SHELL_SIDES.has(form):
		shape(at, r, int(SHELL_SIDES[form]), spin, none, col, w)
		if form == "dyson":
			ring(at, r * 1.6, Color(col, col.a * .6))
		return
	match form:
		"crescent":
			draw_arc(at, r, spin, spin + TAU * .7, 12, col, w * 1.6, true)
		"ringed":
			draw_circle(at, r * .55, col)
			arc_segments(at, r * 1.3, spin, spin + TAU * .8, col)
		"hole":
			for j in range(3):
				arc_segments(at, r * (.45 + j * .3), spin * (1.0 + j * .3) + j, spin * (1.0 + j * .3) + j + 4.0, Color(col, col.a * (1.0 - j * .25)))
		"spiral":
			for j in range(3):
				var a: float = spin + j * TAU / 3
				stroke(at, at + Vector2.from_angle(a) * r * 1.2, col)
				stroke(at + Vector2.from_angle(a) * r * 1.2, at + Vector2.from_angle(a + .7) * r * 1.6, col)
		_:
			if form.begins_with("star"):
				var points: int = int(form.substr(4))
				var outline := PackedVector2Array()
				for j in range(points * 2 + 1):
					outline.append(at + Vector2.from_angle(spin + j * PI / points) * (r * 1.25 if j % 2 == 0 else r * .55))
				draw_polyline(outline, col, w, true)
			else:
				shape(at, r, 6, spin, none, col, w)

const BURST_RINGS := 4

func on_shell_burst(point: Vector2, radius: float, body_stage: int, critical: bool) -> void:
	# Suppression made visible: a ring sweeps the whole blast area.
	if legacy_skip(body_stage):
		return
	# Fewer rings (TODO 363): a burst close to one that just went off adds no ring of its own,
	# and no more than BURST_RINGS are ever spreading at once. No screen ripple any more.
	var live: int = 0
	for fx in feedback:
		if str(fx.kind) != "burst" or str(fx.get("style", "")) != "" or str(sim.burst_style) != "":
			continue
		live += 1
		if float(fx.age) < .3 and Vector2(fx.pos).distance_to(point) < maxf(radius, float(fx.size)) * 1.2:
			return
	if live >= BURST_RINGS:
		return
	var style: String = str(sim.burst_style)
	var before: int = feedback.size()
	add_feedback("burst", point, 1 if critical else 0, radius, .9 if style == "corona" else .5)
	if feedback.size() > before:
		feedback.back().style = style
	dim_last(body_stage)
	shell_bursts += 1

# Raising a star (TODO 370): the gun does not just switch looks. Its new fit-out closes in from
# twice its size while the old one shudders and white streaks gather; at STAR_UP_LOCK it locks
# home with a flash, a shock ring and sparks, settles with a small overshoot and the new star
# stamps down over it. The third star then unrolls its awakening's name. Real time, no camera move.
const STAR_UP_LOCK := .55
var star_ups: Dictionary = {}  # s * 16 + k -> {t, stars, s, k}

func star_up_length(stars: int) -> float:
	return 2.0 if stars >= 3 else 1.2

func on_body_starred(body_stage: int, slot: int, stars: int) -> void:
	star_ups[body_stage * 16 + slot] = {"t": 0.0, "stars": stars, "s": body_stage, "k": slot}

func draw_star_up(up: Dictionary, form: String, mount: Vector2, at: Vector2, r: float, k: int, big: bool, aim: Vector2, scale: float, stars: int, sig: String, reach: float, own_parts: bool) -> void:
	var t: float = float(up.t)
	var seed_value: float = float(k) * 1.7 + float(up.s)
	var before_r: float = r / (1.0 + .05 * stars) * (1.0 + .05 * (stars - 1))
	if t < STAR_UP_LOCK:
		var u: float = t / STAR_UP_LOCK
		# The old fit-out shudders harder as the new one closes in.
		var shake: Vector2 = Vector2(sin(t * 97.0), cos(t * 83.0)) * 1.8 * u * maxf(scale, .5)
		draw_form(form, mount + shake, before_r, .4 * u, k, big, aim, 1.0, scale, stars - 1, sig)
		if not reduced_effects:
			var c: float = smoothstep(.1, 1.0, u)
			draw_form(form, mount, r * lerpf(2.3, 1.0, c * c), 1.0, k, big, aim, .1 + .55 * c, scale, stars, sig)
			for j in range(10):
				var d: Vector2 = Vector2.from_angle(j * TAU / 10.0 + seed_value)
				var r0: float = reach * (3.4 - 2.2 * u)
				draw_line(mount + d * r0, mount + d * maxf(reach * 1.05, r0 - reach * .7 * u), Color(1, 1, 1, .55 * u), 1.4, true)
		if stars - 1 > 0:
			draw_body_stars(at, reach, stars - 1, k, own_parts)
		return
	var v: float = t - STAR_UP_LOCK
	var settle: float = 1.0 + .16 * exp(-v * 12.0) * cos(v * 34.0)
	draw_form(form, mount, r * settle, maxf(0.0, 1.0 - v * 2.5), k, big, aim, 1.0, scale, stars, sig)
	draw_body_stars(at, reach, stars, k, own_parts)
	if v < .35:
		var f: float = 1.0 - v / .35
		draw_circle(mount, reach * (1.1 + .7 * (1.0 - f)), Color(1, 1, 1, .32 * f * f))
	if v < .7 and not reduced_effects:
		var q: float = v / .7
		var out: float = 1.0 - pow(1.0 - q, 3.0)
		draw_arc(mount, reach * (1.15 + 2.4 * out), 0.0, TAU, 64, Color(1, 1, 1, .85 * (1.0 - q)), 2.4 * (1.0 - q) + .6, true)
		for j in range(12):
			var d: Vector2 = Vector2.from_angle(j * TAU / 12.0 + seed_value * 1.3)
			var a0: float = reach * (1.05 + 1.8 * out)
			draw_line(mount + d * a0, mount + d * (a0 + reach * .55 * (1.0 - q)), Color(1, 1, 1, 1.0 - q), 1.5, true)
	# The new star stamps down: large and faint, then home with a ring.
	var top: Vector2 = at + Vector2(-(stars - 1) * 5.0, -reach - 9.0 - stars * 5.0)
	var c: Vector2 = top + Vector2((stars - 1) * 10.0, 0.0)
	var s_t: float = clampf(v / .25, 0.0, 1.0)
	if s_t < 1.0:
		var z: float = lerpf(3.2, 1.0, s_t * s_t)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4) * z, c + Vector2(3, 0) * z, c + Vector2(0, 4) * z, c + Vector2(-3, 0) * z]), Color(STAR_TINT, .35 + .65 * s_t))
	elif v < .75:
		var g: float = (v - .25) / .5
		draw_arc(c, 5.0 + 16.0 * g, 0.0, TAU, 24, Color(STAR_TINT, .9 * (1.0 - g)), 1.4, true)
	# The third star: its awakening unrolls beside the gun.
	if stars >= 3 and v > .3:
		var wake: Array = sim.AWAKENINGS.get(sig, [])
		if not wake.is_empty():
			var w: float = clampf((v - .3) / .35, 0.0, 1.0)
			var gone: float = 1.0 - clampf((t - star_up_length(stars) + .35) / .35, 0.0, 1.0)
			var e: float = 1.0 - pow(1.0 - w, 3.0)
			var side: float = 1.0 if at.x < 800.0 else -1.0
			var from: Vector2 = mount + Vector2(side * (reach + 10.0), -reach * .2)
			var length: float = 170.0 * e
			draw_line(from, from + Vector2(side * length, 0.0), Color(1, 1, 1, .8 * gone), 1.2, true)
			draw_circle(from + Vector2(side * length, 0.0), 2.2, Color(1, 1, 1, gone))
			var title: String = TranslationServer.translate("觉醒 · ") + (str(wake[1]) if TranslationServer.get_locale() == "en" else TranslationServer.translate(str(wake[0])))   # (TODO 525)
			var width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var tx: float = from.x + (8.0 if side > 0 else -8.0 - width)
			draw_string(font, Vector2(tx, from.y - 8.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(ACCENT, e * gone))

func power_up(keys: Array) -> void:
	# Back from the circuit (TODO 370): every gun the purchases reached charges up in turn, so the
	# player sees what got stronger. Turret trunks reach the turrets, the others the main guns and
	# the core; circuit chips the core alone.
	if sim == null or keys.is_empty():
		return
	var spots: Array[Vector2] = []
	if keys.has("turrets"):
		for i in range(sim.turret_count()):
			spots.append(sim.turret_position(i))
	var guns: bool = keys.any(func(k): return k != "turrets" and k != "chip")
	if guns:
		for i in range(WEAPONS):
			if sim.owned[i]:
				spots.append(sim.weapon_origin(i))
	spots.append(sim.defense_position())
	for i in range(spots.size()):
		add_feedback("power_up", spots[i], 0, 18.0 if i < spots.size() - 1 else core_outer + 6.0, 1.0)
		if not feedback.is_empty() and str(feedback.back().kind) == "power_up":
			feedback.back().age = -i * .06

func on_body_converted(body_stage: int, slot: int) -> void:
	var at: Vector2 = sim.body_position(body_stage, slot)
	var size: float = float(sim.BODIES[body_stage][slot].size)
	body_build[body_stage * 16 + slot] = BODY_BUILD_TIME
	add_feedback("convert", at, 0, size, 1.1)
	add_wave(at, 34.0, 1.6)
	punch = maxf(punch, .7)
	trauma = minf(.55, trauma + .25)
	show_banner(TranslationServer.translate(str(sim.BODIES[body_stage][slot].weapon)) + TranslationServer.translate("系统上线"), TranslationServer.translate(str(sim.BODIES[body_stage][slot].name)) + TranslationServer.translate("  · 天体武装改造完成"), 1.9)

func body_visual_radius(body_stage: int, slot: int, view_stage: int = -1) -> float:
	var original: float = (float(sim.BODIES[body_stage][slot].size) + 7.0) * 1.5
	var viewed: int = sim.stage if view_stage < 0 else view_stage
	if sim.body_on_sun(body_stage, slot, viewed):
		return 60.0  # the Dyson sphere keeps enclosing the Sun at the centre
	return original if body_stage == viewed else clampf(original * .45, 10.0, 18.0)

func body_visual_scale(body_stage: int, slot: int, view_stage: int = -1) -> float:
	return body_visual_radius(body_stage, slot, view_stage) / ((float(sim.BODIES[body_stage][slot].size) + 7.0) * 1.5)

# Converted bodies remain inspectable after they join the inherited orbit.
# body_at() deliberately continues to select only unconverted purchase targets.
func converted_body_at(point: Vector2) -> Vector2i:
	var found := Vector2i(-1, -1)
	var nearest: float = INF
	for s in range(sim.stage + 1):
		for k in range(sim.BODIES[s].size()):
			if not sim.body_converted_at(s, k):
				continue
			var distance: float = point.distance_to(sim.body_position(s, k))
			if distance < body_visual_radius(s, k) + 7.0 and distance < nearest:
				nearest = distance
				found = Vector2i(s, k)
	return found

func draw_bodies() -> void:
	if sim.mode == "transition":
		return
	var stage_now: int = sim.stage
	body_hover = body_at(hover)
	var inherited: int = 0
	for s in range(stage_now):
		inherited += sim.converted_count(s)
	if inherited > 0:
		ring(sim.defense_position(), sim.body_orbit_radius(), Color(DIM, .25), .8)
	# Use the original geometry and motion at both scales. A transform scales
	# even the internal collars, rails and rotors, rather than replacing the gun.
	for s in range(stage_now + 1):
		for k in range(sim.BODIES[s].size()):
			var converted: bool = sim.body_converted_at(s, k)
			if s < stage_now and not converted:
				continue
			var at: Vector2 = sim.body_position(s, k)
			var size: float = float(sim.BODIES[s][k].size)
			var key: int = s * 16 + k
			var kick_t: float = 1.0 - clampf(float(body_flash.get(key, 0.0)) / BODY_KICK_TIME, 0, 1)
			var lit: float = pow(1.0 - kick_t, 3.0)
			if s == stage_now:
				# The body itself: rooftops are blocks, the rest their own natural shape.
				if s == 0:
					if converted or not "body_sockets" in skip:  # (no empty rooftop blocks in the expedition)
						draw_rect(Rect2(at - Vector2(size, size * .5), Vector2(size * 2, size)), Color("2a2a2a"))
				elif body_has_disc(s, k):
					draw_circle(at, size, Color("2c2c2c").lerp(GREY, .25 if converted else 0.0))
				if not converted and s >= 2 and s != 7:
					natural_glyph(str(sim.BODIES[s][k].get("form", "node")), at, size, k)
			if converted:
				var scale: float = body_visual_scale(s, k) * body_scale_mult
				var radius: float = (size + 7.0) * 1.5
				var aim := Vector2.from_angle(float(body_aim.get(key, -PI * .5)))
				# Fast mechanical recoil, then a small damped return; no simulation movement.
				var kick: float = sin(kick_t * PI * 2.0) * exp(-kick_t * 5.0) * 9.0
				var build_t: float = 1.0 - float(body_build.get(key, 0.0)) / BODY_BUILD_TIME
				var settle: float = 1.0 if reduced_effects else 1.0 + sin(build_t * PI * 3.0) * pow(1.0 - build_t, 2.0) * .15
				var mount: Vector2 = at - aim * kick * 1.5 * scale * (.2 if reduced_effects else 1.0)
				var stars: int = sim.star_of(s, k)
				var grow: float = 1.0 + .05 * stars  # each star, a little more of it
				var sig_key: String = "%d:%d" % [s, k]
				var form_name: String = str(sim.BODIES[s][k].get("form", "node"))
				var up: Dictionary = star_ups.get(key, {})
				if not up.is_empty() and build_t >= 1.0 and int(up.stars) == stars:
					var own_up: bool = form_name in STAR_FORMS or STAR_KIT.has(form_name) or SIGNATURE.has(sig_key) or MECH.has(sig_key)
					draw_star_up(up, form_name, mount, at, radius * settle * grow, k, s == stage_now, aim, scale, stars, sig_key, radius * scale, own_up)
				elif s == stage_now or build_t < 1.0 or not cached_body(s, k, mount, aim, scale, radius * settle * grow, lit, stars, sig_key, form_name):
					draw_form(form_name, mount, radius * settle * grow, lit, k, s == stage_now, aim, build_t, scale, stars, sig_key)
				if stars > 0 and build_t >= 1.0 and up.is_empty():
					var own: String = str(sim.BODIES[s][k].get("form", "node"))
					draw_body_stars(at, radius * scale, stars, k, own in STAR_FORMS or STAR_KIT.has(own) or SIGNATURE.has("%d:%d" % [s, k]) or MECH.has("%d:%d" % [s, k]))
				if build_t < 1.0:
					draw_body_assembly(at, radius * scale, build_t, k)
				if lit > .01 and build_t > .35:
					draw_body_muzzle(mount, radius * scale, aim, lit, int(sim.BODIES[s][k].get("style", s)))
				if s < stage_now and hover.distance_to(at) < radius * scale + 7:
					ring(at, radius * scale + 5, Color(ACCENT, .6), 1.0)
					ink(TranslationServer.translate(str(sim.BODIES[s][k].weapon)), at + Vector2(-24, -radius * scale - 12), INK, 11)
				if s == stage_now and s not in atlas.MAPPED and hover.distance_to(at) < size + 16:
					ink(TranslationServer.translate(str(sim.BODIES[s][k].weapon)), at + Vector2(-24, -size - 22), INK, 12)
			elif s == stage_now and not "body_sockets" in skip:  # (the expedition has no sockets to buy)
				var hovered: bool = k == body_hover
				var dash_r: float = size + 9 + sin(clock * 3 + k) * 1.5
				for j in range(0, 16, 2):
					var a0: float = clock * .4 + j * TAU / 16
					draw_arc(at, dash_r, a0, a0 + TAU / 16, 4, Color(ACCENT if hovered else GREY, .9 if hovered else .45), 1.4, true)
				if hovered and s not in atlas.MAPPED:
					ink(TranslationServer.translate("装备改造 ") + TranslationServer.translate(str(sim.BODIES[s][k].name)) + "  $" + sim.Catalog.number(sim.body_cost()), at + Vector2(-40, -dash_r - 10), ACCENT, 12)

# Body canvas cache (TODO 369). Late chapters carry up to 45 inherited guns round the core, each
# with its star parts: drawn afresh every frame that was ~2 ms of script and ~440 draw calls. An
# inherited gun now keeps its drawing on a canvas item of its own (behind the field's layer, over
# the threats' art, like before); each frame only moves and turns it, and the drawing is
# re-recorded every BODY_REFRESH frames (staggered) so rotors keep turning.
const BODY_REFRESH: Array[int] = [1, 2, 3]  # a smooth field redraws every frame; only a slow one steps
var pen: RID = RID()  # while valid, the pen_* calls record onto this canvas item instead of the field
var body_layer: Node2D
var body_items: Dictionary = {}  # s * 16 + k -> {rid, used, drawn, stars, scale}

func pen_line(a: Vector2, b: Vector2, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	if pen.is_valid():
		RenderingServer.canvas_item_add_line(pen, a, b, color, width, antialiased)
	else:
		draw_line(a, b, color, width, antialiased)

func pen_circle(c: Vector2, r: float, color: Color) -> void:
	if pen.is_valid():
		RenderingServer.canvas_item_add_circle(pen, c, r, color)
	else:
		draw_circle(c, r, color)

func pen_arc(c: Vector2, r: float, from: float, to: float, count: int, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	if not pen.is_valid():
		draw_arc(c, r, from, to, count, color, width, antialiased)
		return
	if count < 2 or r <= 0.0:
		return
	var pts := PackedVector2Array()
	pts.resize(count)
	var step: float = (to - from) / float(count - 1)
	for i in range(count):
		pts[i] = c + Vector2.from_angle(from + step * i) * r
	RenderingServer.canvas_item_add_polyline(pen, pts, PackedColorArray([color]), width, antialiased)

func pen_polyline(points: PackedVector2Array, color: Color, width: float = -1.0, antialiased: bool = false) -> void:
	if pen.is_valid():
		RenderingServer.canvas_item_add_polyline(pen, points, PackedColorArray([color]), width, antialiased)
	else:
		draw_polyline(points, color, width, antialiased)

func pen_rect(rect: Rect2, color: Color, filled: bool = true, width: float = -1.0) -> void:
	if not pen.is_valid():
		draw_rect(rect, color, filled, width)
	elif filled:
		RenderingServer.canvas_item_add_rect(pen, rect, color)
	else:
		var a: Vector2 = rect.position
		var c: Vector2 = rect.end
		RenderingServer.canvas_item_add_polyline(pen, PackedVector2Array([a, Vector2(c.x, a.y), c, Vector2(a.x, c.y), a]), PackedColorArray([color]), width)

func pen_polygon(points: PackedVector2Array, color: Color) -> void:
	if pen.is_valid():
		if points.size() >= 3 and not Geometry2D.triangulate_polygon(points).is_empty():
			RenderingServer.canvas_item_add_polygon(pen, points, PackedColorArray([color]))
	else:
		draw_colored_polygon(points, color)

func pen_transform(m: Transform2D) -> void:
	if pen.is_valid():
		RenderingServer.canvas_item_add_set_transform(pen, m)
	else:
		draw_set_transform_matrix(m)

func cached_body(s: int, k: int, mount: Vector2, aim: Vector2, scale: float, radius: float, lit: float, stars: int, sig: String, form: String) -> bool:
	# Draws an inherited gun from its own canvas item; false when it must be drawn live instead.
	if body_layer == null or not scene_transform.is_equal_approx(Transform2D.IDENTITY) or sig in UPRIGHT:
		return false
	var key: int = s * 16 + k
	var item: Dictionary = body_items.get(key, {})
	if item.is_empty():
		var rid: RID = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(rid, body_layer.get_canvas_item())
		item = {"rid": rid, "used": -1, "drawn": -100, "stars": -1, "scale": -1.0}
		body_items[key] = item
	var rid: RID = item.rid
	var every: int = BODY_REFRESH[perf_level]
	if int(item.stars) != stars or not is_equal_approx(float(item.scale), scale) or draw_frame - int(item.drawn) >= every * 2 or (draw_frame + key) % every == 0:
		RenderingServer.canvas_item_clear(rid)
		pen = rid
		draw_form(form, Vector2.ZERO, radius, 0.0, k, false, Vector2.RIGHT, 1.0, 1.0, stars, sig)
		pen = RID()
		item.drawn = draw_frame
		item.stars = stars
		item.scale = scale
	if int(item.used) != draw_frame - 1:
		RenderingServer.canvas_item_set_visible(rid, true)
	item.used = draw_frame
	RenderingServer.canvas_item_set_transform(rid, Transform2D(aim.angle(), Vector2.ONE * scale, 0.0, mount))
	# The firing flash: the ink brightens toward white (INK to WHITE, as the live drawing does).
	var bright: float = 1.0 + (1.0 / INK.r - 1.0) * lit
	RenderingServer.canvas_item_set_modulate(rid, Color(bright, bright, bright, 1.0))
	return true

func tend_body_items() -> void:
	# Hide the cached guns that were not drawn this frame (another scale, a transition, skipped).
	for key in body_items:
		var item: Dictionary = body_items[key]
		if int(item.used) < draw_frame and int(item.used) != -2:
			RenderingServer.canvas_item_set_visible(item.rid, false)
			item.used = -2

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		free_body_items()

func free_body_items() -> void:
	for key in body_items:
		RenderingServer.free_rid(body_items[key].rid)
	body_items.clear()

func draw_body_stars(at: Vector2, r: float, stars: int, k: int, own_parts: bool = false) -> void:
	# A raised body (TODO 348): one amber orbit per star, each with its own number of marks running
	# round it, and the stars as small diamonds over the body. More stars, more of it turning.
	for i in range(0 if own_parts else stars):  # a form with parts of its own needs no borrowed orbits
		var orbit: float = r + 6.0 + i * 5.0
		var marks: int = 2 + i
		var spin: float = clock * (.7 - i * .18) * (1.0 if (k + i) % 2 == 0 else -1.0)
		draw_arc(at, orbit, 0.0, TAU, 40, Color(STAR_TINT, .16 + .06 * i), 1.0, true)
		for j in range(marks):
			var a0: float = spin + j * TAU / marks
			draw_arc(at, orbit, a0, a0 + .32, 6, Color(STAR_TINT, .75), 1.8, true)
	var top: Vector2 = at + Vector2(-(stars - 1) * 5.0, -r - 9.0 - stars * 5.0)
	for i in range(stars):
		var c: Vector2 = top + Vector2(i * 10.0, 0.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(3, 0), c + Vector2(0, 4), c + Vector2(-3, 0)]), STAR_TINT)

func draw_form(form: String, at: Vector2, r: float, lit: float, k: int, big: bool, aim: Vector2 = Vector2.UP, build: float = 1.0, visual_scale: float = 1.0, stars: int = 0, sig: String = "") -> void:
	# All geometry shares the same local firing axis; only interior rotors spin.
	glyph_base = scene_transform * Transform2D(aim.angle(), Vector2.ONE * visual_scale, 0.0, at)
	var upright: Transform2D = scene_transform * Transform2D(0.0, Vector2.ONE * visual_scale, 0.0, at)
	pen_transform(glyph_base)
	at = Vector2.ZERO
	aim = Vector2.RIGHT
	# Each converted body gets its own silhouette so the player can tell them apart.
	var col: Color = Color(INK.lerp(Color.WHITE, lit), .2 + .8 * smoothstep(.1, .65, build))
	var w: float = 1.6 if big else 1.1
	var spin: float = clock * .28 if form == "spiral" and not reduced_effects else 0.0
	var none := Color(0, 0, 0, 0)
	match form:
		"twin":
			pen_rect(Rect2(at - Vector2(r * .7, r * .5), Vector2(r * 1.4, r)), none, false, w)
			for side in [-1.0, 1.0]:
				var base: Vector2 = at + aim.orthogonal() * side * r * .3
				pen_line(base, base + aim * (r + 7), col, 2.0, true)
		"pods":
			shape(at, r, 3, -PI * .5, none, col, w)
			for j in range(3):
				pen_circle(at + Vector2.from_angle(-PI * .5 + j * TAU / 3) * r * .55, r * .18, col)
		"crescent":
			pen_arc(at, r, aim.angle() + .7, aim.angle() + TAU - .7, 24, col, w * 2.0, true)
			pen_line(at, at + aim * (r + 7), col, 2.5, true)
		"panels":
			pen_rect(Rect2(at - Vector2.ONE * r * .45, Vector2.ONE * r * .9), none, false, w)
			for side in [-1.0, 1.0]:
				pen_rect(Rect2(at + Vector2(side * r * .6 - (r * .9 if side < 0 else 0.0), -r * .25), Vector2(r * .9, r * .5)), Color(col, .5), true)
		"dish":
			shape(at, r * .7, 4, 0, none, col, w)
			pen_arc(at + aim * r * .5, r * .6, aim.angle() - 1.1, aim.angle() + 1.1, 12, col, w, true)
		"tri":
			shape(at, r, 3, spin, none, col, w)
		"penta":
			shape(at, r, 5, spin, none, col, w)
		"star4", "star5", "star6", "star7", "star8":
			var points: int = int(form.substr(4))
			var outline := PackedVector2Array()
			for j in range(points * 2 + 1):
				var a: float = spin + j * PI / points
				outline.append(at + Vector2.from_angle(a) * (r if j % 2 == 0 else r * .5))
			pen_polyline(outline, col, w, true)
		"octa":
			shape(at, r, 8, spin * .5, none, col, w)
			pen_line(at + Vector2(-r * .8, -r * .25), at + Vector2(r * .8, -r * .25), Color(col, .6), 1.0, true)
			pen_line(at + Vector2(-r * .8, r * .25), at + Vector2(r * .8, r * .25), Color(col, .6), 1.0, true)
		"ringed":
			ring(at, r * .7, col, w)
			ring(at, r * 1.25, Color(col, .7), w)
		"dyson":
			shape(at, r, 6, spin, none, col, w)
			shape(at, r + 10, 12, -clock * .3, none, Color(ACCENT, .7), 1.4)
		"hole":
			for j in range(4):
				var a0: float = clock * (1.2 - j * .2) + j
				pen_arc(at, r * (.5 + j * .2), a0, a0 + 4.2, 24, Color(col, 1.0 - j * .18), w, true)
		"spiral":
			# Barred, triangular, diffuse, compact, spindle, binary and ring galaxies.
			var arms: int = [2, 3, 4, 2, 2, 2, 5][k % 7]
			for j in range(arms):
				var arm := PackedVector2Array()
				for q in range(12):
					var a: float = spin + j * TAU / arms + q * (.16 if k == 4 else .28)
					var offset: Vector2 = Vector2.from_angle(a) * r * (.15 + q * .075)
					if k in [0, 4]:
						offset.y *= .48 if k == 4 else .7
					arm.append(at + offset)
				pen_polyline(arm, col, w, true)
			if k == 1:
				shape(at, r * 1.12, 3, spin, none, col, w)
			elif k in [3, 6]:
				ring(at, r * (1.15 if k == 6 else .5), col, w)
			elif k == 5:
				for side in [-1.0, 1.0]:
					ring(at + Vector2(side * r * .45, 0), r * .35, col, w)
			elif k == 0:
				pen_line(at - Vector2(r * .55, 0), at + Vector2(r * .55, 0), col, w * 2, true)
		"potato", "tilted", "trident", "binary", "probe", "sedna", "comet", "lens", "ice", "trinary", "pulsar", "globular", "cluster", "attractor", "node", "wall", "quasar", "cmb", "void", "calabi":
			glyph(form, at, r, col, w, k)
		_:
			var sides: int = [6, 3, 4, 5, 8, 6][k % 6]
			shape(at, r, sides, spin, none, col, w)
			if k == 5:
				ring(at, r * .55, col, w * 2.0)
			elif k == 4:
				shape(at, r * .65, 4, -spin, none, col, w)
			else:
				for j in range(sides):
					var dir := Vector2.from_angle(spin + j * TAU / sides)
					pen_line(at + dir * r * .4, at + dir * r, Color(col, .5), 1.0, true)
					pen_circle(at + dir * (r + 4), 2.0, col)
	if form not in ["crescent", "twin"] and not (stars >= 2 and (MECH.has(sig) or (SIGNATURE.has(sig) and sig not in UPRIGHT))):
		# (A body raised to its heavy barrel drops the twin rails: one gun, not two.)
		# Twin sliding rails give the muzzle a readable direction at every scale.
		for side in [-1.0, 1.0]:
			var root_at: Vector2 = at + aim * r * .6 + aim.orthogonal() * side * (2.5 if big else 1.3)
			pen_line(root_at, root_at + aim * (r * .4 + 7), col, w, true)
	if stars > 0 and MECH.has(sig):
		draw_mech(MECH[sig], stars, at, r, col, w)
	elif stars > 0 and SIGNATURE.has(sig):
		if sig in UPRIGHT:
			# Rooftop parts (masts, cranes, spires) stand up whichever way the guns turn.
			glyph_base = upright
			pen_transform(upright)
		draw_signature(sig, stars, at, r, col, w)
	elif stars > 0 and (form in STAR_FORMS or STAR_KIT.has(form)):
		draw_star_parts(form, stars, at, r, col, w, k)
	pen_transform(scene_transform)

# Star parts are drawn in white, never amber: the user found the yellow lines ugly (TODO 356).
const STAR_TINT := Color(1.0, 1.0, 1.0)

# Hand-made stars (TODO 354): each body grows its own story, one star at a time. Local frame: the
# muzzle points along +x, the body sits at `at` with radius r. Stars 1-2 in the body's ink, the
# third in amber with a lit core. Bodies not listed here fall back to STAR_FORMS / STAR_KIT.
const SIGNATURE := {"3:1": true, "0:0": true, "0:1": true, "0:2": true, "1:1": true, "1:2": true, "2:0": true, "2:1": true, "2:2": true, "2:3": true, "2:4": true, "3:2": true, "3:3": true, "3:4": true}

# Mechanisation (TODO 354, user's direction B): a converted body is fitted out a little more with
# each star. 1: clamps grip its limb. 2: an armour belt round the equator and a heavy barrel.
# 3: a plated shell over the whole body, its seams lit. White only, local frame muzzle along +x.
func mech_clamps(at: Vector2, r: float, n: int, rot: float, col: Color, w: float) -> void:
	for j in range(n):
		var d: Vector2 = Vector2.from_angle(rot + PI / n + j * TAU / n)
		var jaw: Vector2 = at + d * r * 1.04
		pen_line(at + d * r * 1.5, jaw, col, w * 2.2, true)
		pen_line(jaw - d.orthogonal() * r * .26, jaw + d.orthogonal() * r * .26, col, w * 2.2, true)

func mech_belt(at: Vector2, r: float, col: Color, w: float) -> void:
	# One heavy band round the equator, open where the barrel comes out.
	pen_arc(at, r * 1.12, .5, TAU - .5, 40, col, w * 3.0, true)

func mech_barrel(at: Vector2, r: float, length: float, col: Color, w: float) -> void:
	# One heavy barrel and its muzzle brake.
	pen_line(at + Vector2(r * .7, 0), at + Vector2(r * length, 0), col, w * 3.2, true)
	pen_line(at + Vector2(r * length, -r * .2), at + Vector2(r * length, r * .2), col, w * 2.2, true)

func mech_shell(at: Vector2, r: float, sides: int, rot: float, col: Color, w: float, solid: bool = true) -> void:
	# The plated shell: it covers what was under it (one clean outline, not lines on lines),
	# a soft light round its edge and three short seams.
	var outer := PackedVector2Array()
	for j in range(sides + 1):
		outer.append(at + Vector2.from_angle(rot + j * TAU / sides) * r * 1.08)
	var breath: float = .5 + .5 * sin(clock * 1.6)
	if solid:
		# Light plates, not a dark hole: from afar a third star reads as a solid bright body,
		# where the second is still an open band. The closing point is left out of the fill.
		pen_polygon(outer.slice(0, sides), Color(.07, .07, .07, .94 * col.a))
		pen_polygon(outer.slice(0, sides), Color(1, 1, 1, col.a * (.16 + .06 * breath)))
	pen_polyline(outer, Color(1, 1, 1, col.a * (.18 + .14 * breath)), w * 5.0, true)
	pen_polyline(outer, col, w * 1.6, true)
	for j in range(0, sides, maxi(1, sides / 3)):
		pen_line(outer[j], at + (outer[j] - at) * .7, col, w, true)

# Every other body, fitted out with the same kit (TODO 354): [clamps at star 1, clamp turn,
# barrel at star 2, shell sides at star 3, size of the fitting as a share of the radius]. The shell
# takes the body's own symmetry where it has one (a four-point star gets four sides, the fifth
# dimension five ... the tenth ten). Barrels: single, twin, tri (three fanned), rail (with coils),
# trident.
const MECH := {
	"1:0": [3, 0.0, "twin", 8, .85], "1:1": [2, PI * .5, "single", 4, .6], "1:2": [2, 0.0, "rail", 4, .7],
	"2:0": [3, 0.0, "single", 3, .8], "2:1": [3, .3, "twin", 5, .8], "2:2": [4, PI * .25, "single", 4, .8],
	"2:3": [3, .6, "tri", 7, .8],
	"3:0": [4, 0.0, "twin", 8, .8], "3:2": [2, PI * .5, "rail", 6, .75], "3:4": [2, .4, "single", 6, .95],
	"4:0": [2, 0.0, "rail", 4, .75], "4:1": [3, .2, "single", 7, .8], "4:2": [3, .5, "single", 5, .8],
	"4:3": [4, 0.0, "twin", 8, .8], "4:4": [3, .3, "tri", 6, .8],
	"5:0": [3, 0.0, "tri", 9, .9], "5:1": [3, .3, "twin", 5, .75], "5:2": [4, PI * .25, "single", 4, .75],
	"5:3": [3, .2, "rail", 7, .75], "5:4": [4, 0.0, "twin", 8, .75],
	"6:0": [3, 0.0, "single", 6, .75], "6:1": [2, PI * .5, "rail", 8, .8], "6:2": [4, .2, "tri", 9, .85],
	"6:3": [3, .4, "twin", 6, .8], "6:4": [2, .9, "single", 5, .8], "6:5": [4, 0.0, "rail", 12, .8],
	"7:0": [3, 0.0, "twin", 8, .75], "7:1": [3, .5, "tri", 3, .8], "7:2": [4, .2, "twin", 6, .8],
	"7:3": [3, .7, "single", 7, .8], "7:4": [4, 0.0, "rail", 10, .8], "7:5": [3, .3, "tri", 9, .8],
	"8:0": [2, PI * .5, "twin", 6, .8], "8:1": [2, PI * .5, "rail", 5, .8], "8:2": [2, PI * .5, "trident", 8, .8],
	"8:3": [4, .4, "single", 10, .8], "8:4": [3, 0.0, "twin", 9, .8], "8:5": [4, .2, "rail", 7, .8],
	"9:0": [3, 0.0, "single", 5, .8], "9:1": [3, .3, "twin", 6, .8], "9:2": [3, .6, "tri", 7, .8],
	"9:3": [3, .9, "rail", 8, .8], "9:4": [3, 1.2, "trident", 9, .8], "9:5": [3, 1.5, "twin", 10, .8],
}

func mech_gun(style: String, at: Vector2, r: float, col: Color, w: float) -> void:
	match style:
		"twin":
			for y in [-r * .2, r * .2]:
				pen_line(at + Vector2(r * .7, y), at + Vector2(r * 1.8, y), col, w * 2.6, true)
			pen_line(at + Vector2(r * 1.8, -r * .38), at + Vector2(r * 1.8, r * .38), col, w * 2.0, true)
		"tri":
			for a in [-.35, 0.0, .35]:
				var d: Vector2 = Vector2.from_angle(a)
				pen_line(at + d * r * .75, at + d * r * 1.6, col, w * 2.6, true)
		"rail":
			mech_barrel(at, r, 2.0, col, w)
			for x in [1.1, 1.45]:
				pen_arc(at + Vector2(r * x, 0), r * .2, 0, TAU, 12, col, w * 1.4, true)
		"trident":
			mech_barrel(at, r, 1.6, col, w)
			for side in [-1.0, 1.0]:
				pen_line(at + Vector2(r * 1.6, side * r * .2), at + Vector2(r * 1.6, side * r * .38), col, w * 2.0, true)
				pen_line(at + Vector2(r * 1.6, side * r * .38), at + Vector2(r * 2.0, side * r * .38), col, w * 2.0, true)
		_:
			mech_barrel(at, r, 1.9, col, w)

func draw_mech(spec: Array, stars: int, at: Vector2, r: float, col: Color, w: float) -> void:
	var rr: float = r * float(spec[4])
	if stars >= 3:
		mech_shell(at, rr, int(spec[3]), float(spec[1]) + .2, col, w)
	elif stars >= 2:
		mech_belt(at, rr, col, w)
	else:
		# Small bodies still get clamps that read: never under ten pixels of reach.
		mech_clamps(at, maxf(rr, 10.0), int(spec[0]), float(spec[1]), col, maxf(w, 1.3))
	if stars >= 2:
		mech_gun(str(spec[2]), at, rr, col, w)
	if stars >= 3:
		pen_circle(at, rr * .16, col)

const UPRIGHT: Array[String] = ["0:1"]

func poly(points: Array, col: Color, w: float, closed: bool = true) -> void:
	var line := PackedVector2Array(points)
	if closed:
		line.append(points[0])
	pen_polyline(line, col, w, true)

func draw_signature(sig: String, stars: int, at: Vector2, r: float, col: Color, w: float) -> void:
	var amber := Color(STAR_TINT, col.a)
	var soft := Color(col, col.a * .5)
	var glow := Color(STAR_TINT, col.a * .5)
	var t: float = clock
	match sig:
		"3:1":
			# Saturn. 1: the ring is plated into one heavy armour band. 2: a heavy barrel.
			# 3: the planet is shelled over, the band carrying a soft light.
			pen_transform(glyph_base * Transform2D(-.25, Vector2(1.0, .32), 0, at))
			if stars >= 3:
				pen_arc(Vector2.ZERO, r * 1.35, 0, TAU, 48, Color(1, 1, 1, col.a * .25), w * 7.0, true)
			pen_arc(Vector2.ZERO, r * 1.35, 0, TAU, 48, col, w * 3.0, true)
			pen_transform(glyph_base)
			if stars >= 2:
				mech_barrel(at, r, 1.85, col, w)
			if stars >= 3:
				mech_shell(at, r * .7, 6, .3, col, w)
				pen_circle(at, r * .16, amber)
		"0:0":
			# West skyscraper turret: everything grows on the gun itself, symmetric about the
			# barrels (base barrels run along +x at y = +-0.3r). 1: a turret housing over the barrel
			# roots. 2: a third barrel between them and muzzle brakes on all three. 3: the barrels
			# run longer through two cooling bands, a lit core in the housing.
			poly([at + Vector2(-r * .35, -r * .5), at + Vector2(r * .25, -r * .42), at + Vector2(r * .25, r * .42), at + Vector2(-r * .35, r * .5)], col, w)
			if stars >= 2:
				pen_line(at + Vector2(r * .25, 0), at + Vector2(r + 3.0, 0), col, 2.0, true)
				for y in [-r * .3, 0.0, r * .3]:
					var tip: float = r + (3.0 if y == 0.0 else 7.0)
					pen_line(at + Vector2(tip, y - r * .09), at + Vector2(tip, y + r * .09), col, 1.6, true)
			if stars >= 3:
				for y in [-r * .3, r * .3]:
					pen_line(at + Vector2(r + 7.0, y), at + Vector2(r * 1.45 + 7.0, y), amber, 2.0, true)
				for x in [r * .5, r * .75]:
					pen_line(at + Vector2(x, -r * .42), at + Vector2(x, r * .42), amber, 1.4, true)
				pen_circle(at + Vector2(-r * .05, 0), r * .14, amber)
		"0:1":
			# Central tower missiles. 1: a grid of vertical launch cells. 2: a spire with a
			# blinking beacon and launch rails. 3: a crown of missiles fanned over the tower.
			for i in range(3):
				for j in range(2):
					var cell: Vector2 = at + Vector2(-r * .35 + i * r * .25, -r * .05 + j * r * .25)
					pen_rect(Rect2(cell, Vector2(r * .17, r * .17)), soft, false, 1.0)
			if stars >= 2:
				var top: Vector2 = at + Vector2(0, -r)
				pen_line(top, top + Vector2(0, -r * .9), col, w, true)
				pen_circle(top + Vector2(0, -r * .9), 2.4, Color(STAR_TINT, col.a * (.3 + .7 * float(fmod(t, 1.0) < .5))))
				for side in [-1.0, 1.0]:
					pen_line(at + Vector2(side * r * .7, -r * .2), at + Vector2(side * r * .95, -r * 1.05), col, w, true)
			if stars >= 3:
				for j in range(5):
					var a: float = -PI * .5 + (j - 2) * .38
					var base: Vector2 = at + Vector2.from_angle(a) * r * 1.35
					var dir: Vector2 = Vector2.from_angle(a)
					poly([base + dir * r * .38, base + dir.orthogonal() * r * .09, base - dir.orthogonal() * r * .09], amber, 1.4)
					pen_line(base - dir * r * .15, base, glow, 1.2, true)
				pen_circle(at, r * .18, amber)
		"0:2":
			# East towers' turret, the same gun grown another way. 1: a round turret. 2: a missile
			# pod either side. 3: three coils down each barrel, the barrels longer, a lit core.
			ring(at, r * .45, col, w)
			if stars >= 2:
				for side in [-1.0, 1.0]:
					var pod := Rect2(at + Vector2(-r * .2, side * r * .62 - r * .1), Vector2(r * .65, r * .2))
					pen_rect(pod, col, false, w)
					pen_line(pod.position + Vector2(r * .22, 0), pod.position + Vector2(r * .22, r * .2), soft, 1.0, true)
					pen_line(pod.position + Vector2(r * .44, 0), pod.position + Vector2(r * .44, r * .2), soft, 1.0, true)
			if stars >= 3:
				for y in [-r * .3, r * .3]:
					pen_line(at + Vector2(r + 7.0, y), at + Vector2(r * 1.4 + 7.0, y), amber, 2.0, true)
					for x in [r * .55, r * .78, r * 1.01]:
						pen_line(at + Vector2(x, y - r * .1), at + Vector2(x, y + r * .1), amber, 1.4, true)
				pen_circle(at, r * .14, amber)
		"1:1":
			# Low Earth station. 1: a second pair of solar wings further out. 2: a turning habitat
			# ring. 3: two ships docking on their rounds, an amber keel truss.
			for side in [-1.0, 1.0]:
				var wing := Rect2(at + Vector2(side * r * 1.55 - (r * .55 if side < 0 else 0.0), -r * .2), Vector2(r * .55, r * .4))
				pen_rect(wing, Color(col, col.a * .45), true)
				pen_line(at + Vector2(side * r * .55, 0), at + Vector2(side * r * 1.55, 0), soft, 1.0, true)
			if stars >= 2:
				pen_transform(glyph_base * Transform2D(0.0, Vector2(1.0, .38), 0, at))
				pen_arc(Vector2.ZERO, r * 1.05, 0, TAU, 36, col, w, true)
				for j in range(4):
					var s: Vector2 = Vector2.from_angle(t * .7 + j * PI * .5) * r * 1.05
					pen_line(Vector2.ZERO, s, soft, 1.0, true)
				pen_transform(glyph_base)
			if stars >= 3:
				pen_line(at + Vector2(0, -r * 1.2), at + Vector2(0, r * 1.2), amber, 1.6, true)
				for j in range(2):
					var a: float = t * .5 + j * PI
					var ship: Vector2 = at + Vector2.from_angle(a) * r * 1.7
					var dir: Vector2 = Vector2.from_angle(a + PI * .5)
					poly([ship + dir * r * .22, ship - dir * r * .12 + dir.orthogonal() * r * .1, ship - dir * r * .12 - dir.orthogonal() * r * .1], amber, 1.3)
				pen_circle(at, r * .18, amber)
		"1:2":
			# Geostationary sensor. 1: a second, smaller dish behind. 2: its signal going out in
			# rings. 3: a relay of three small satellites tied to it in amber.
			pen_arc(at + Vector2(-r * .4, 0), r * .38, PI - 1.0, PI + 1.0, 10, col, w, true)
			if stars >= 2:
				for j in range(3):
					var f: float = fmod(t * .6 + j / 3.0, 1.0)
					pen_arc(at + Vector2(r * .5, 0), r * (.7 + f * 1.4), -.6, .6, 10, Color(col, col.a * (1.0 - f)), 1.2, true)
			if stars >= 3:
				var nodes: Array = []
				for j in range(3):
					nodes.append(at + Vector2.from_angle(t * .2 + j * TAU / 3.0 + .5) * r * 1.75)
				for j in range(3):
					pen_line(nodes[j], nodes[(j + 1) % 3], glow, 1.0, true)
					pen_rect(Rect2(nodes[j] - Vector2.ONE * r * .1, Vector2.ONE * r * .2), amber, true)
				pen_circle(at, r * .2, amber)
		"2:0":
			# Mercury. 1: a sunshade parasol on struts. 2: cluster pods at the three corners, the
			# rails run longer. 3: Caloris basin's rings in amber over a molten core.
			pen_arc(at + Vector2(-r * .2, 0), r * 1.35, PI - .75, PI + .75, 12, col, w * 1.3, true)
			for side in [-1.0, 1.0]:
				pen_line(at + Vector2(-r * .5, side * r * .3), at + Vector2.from_angle(PI + side * .6) * r * 1.35 + Vector2(-r * .2, 0), soft, 1.0, true)
			if stars >= 2:
				for j in range(3):
					var corner: Vector2 = at + Vector2.from_angle(j * TAU / 3.0) * r * 1.05
					ring(corner, r * .16, col, w)
				pen_line(at + Vector2(r, 0), at + Vector2(r * 1.6, 0), col, 1.6, true)
			if stars >= 3:
				for j in range(3):
					pen_arc(at + Vector2(r * .15, -r * .1), r * (.25 + j * .14), 0, TAU, 20, Color(STAR_TINT, col.a * (.9 - j * .25)), 1.2, true)
				pen_circle(at + Vector2(r * .15, -r * .1), r * .16, amber)
		"2:1":
			# Venus. 1: its cloud bands. 2: the polar vortex turning. 3: pressure waves rolling out
			# in amber from a hot core.
			for j in range(3):
				var y: float = (j - 1) * r * .3
				var band := PackedVector2Array()
				for q in range(9):
					var x: float = -r * .7 + q * r * .175
					band.append(at + Vector2(x, y + sin(q * 1.3 + t * 1.5 + j) * r * .06))
				pen_polyline(band, soft, 1.0, true)
			if stars >= 2:
				var swirl := PackedVector2Array()
				for q in range(16):
					swirl.append(at + Vector2.from_angle(-t * 1.6 + q * .5) * r * (.08 + q * .035))
				pen_polyline(swirl, col, 1.4, true)
			if stars >= 3:
				for j in range(2):
					var f: float = fmod(t * .5 + j * .5, 1.0)
					pen_arc(at, r * (1.05 + f * .9), 0, TAU, 40, Color(STAR_TINT, col.a * (1.0 - f)), 1.6, true)
				pen_circle(at, r * .2, amber)
		"2:2":
			# Mars. 1: Phobos and Deimos on their orbits. 2: a polar cap and Olympus Mons on the
			# limb. 3: a planet-wide dust storm in amber, three launch rails for the meteors.
			for j in range(2):
				var orbit: float = r * (1.3 + j * .45)
				pen_arc(at, orbit, 0, TAU, 32, Color(col, col.a * .2), 1.0, true)
				var m: Vector2 = at + Vector2.from_angle(t * (1.4 - j * .9) + j * 2.0) * orbit
				poly([m + Vector2(2.6, 0), m + Vector2(0, 1.8), m + Vector2(-2.2, .4), m + Vector2(-.6, -1.9)], col, 1.2)
			if stars >= 2:
				pen_arc(at, r * .62, -PI * .5 - .7, -PI * .5 + .7, 10, col, w * 2.0, true)
				var limb: Vector2 = at + Vector2.from_angle(PI * .75) * r * .55
				poly([limb + Vector2(-r * .35, r * .12), limb + Vector2(0, -r * .28), limb + Vector2(r * .35, r * .12)], col, w, false)
			if stars >= 3:
				for j in range(10):
					var a: float = -t * .5 + j * TAU / 10.0
					pen_arc(at, r * 1.08, a, a + .35, 5, amber, 1.8, true)
				for j in range(3):
					var y2: float = (j - 1) * r * .25
					pen_line(at + Vector2(r * .9, y2), at + Vector2(r * 1.7, y2 * 1.6), glow, 1.2, true)
				pen_circle(at, r * .18, amber)
		"2:3":
			# Vesta. 1: drone bays cut into the rock. 2: two mining drills and a tethered boulder.
			# 3: its swarm, a cloud of amber drones circling.
			for j in range(3):
				var bay: Vector2 = at + Vector2.from_angle(1.2 + j * 1.9) * r * .45
				pen_rect(Rect2(bay - Vector2.ONE * r * .1, Vector2.ONE * r * .2), col, false, 1.0)
			if stars >= 2:
				for side in [-1.0, 1.0]:
					var d: Vector2 = Vector2.from_angle(PI * .5 * side + .3)
					poly([at + d * r * .8 + d.orthogonal() * r * .12, at + d * r * 1.45, at + d * r * .8 - d.orthogonal() * r * .12], col, w)
				var rock: Vector2 = at + Vector2.from_angle(t * .6) * r * 1.6
				pen_line(at, rock, soft, 1.0, true)
				ring(rock, r * .17, col, w)
			if stars >= 3:
				for j in range(12):
					var orbit2: float = r * (1.2 + (j % 4) * .18)
					pen_circle(at + Vector2.from_angle(t * (1.0 + (j % 3) * .3) + j * 2.4) * orbit2, 1.5, amber)
				pen_circle(at, r * .18, amber)
		"2:4":
			# The Sun inside its Dyson lattice. 1: six pylons anchor the lattice to the star.
			# 2: every other face of the lattice is plated and a heavy emitter goes in. 3: the
			# sphere closes, every face plated, the seams burning white.
			for j in range(6):
				var d: Vector2 = Vector2.from_angle(j * TAU / 6.0)
				var bolt: Vector2 = at + d * r
				pen_rect(Rect2(bolt - Vector2.ONE * r * .07, Vector2.ONE * r * .14), col, true)
				pen_line(bolt, bolt + d * r * .22, col, w * 1.6, true)
			if stars >= 2:
				for j in range(0, 6, 2):
					var a0: float = j * TAU / 6.0
					var a1: float = (j + 1) * TAU / 6.0
					pen_polygon(PackedVector2Array([at, at + Vector2.from_angle(a0) * r, at + Vector2.from_angle(a1) * r]), Color(1, 1, 1, col.a * .22))
				mech_barrel(at, r, 1.6, col, w)
			if stars >= 3:
				mech_shell(at, r * .92, 6, 0.0, col, w, false)
		"3:2":
			# Uranus. 1: its upright ring lit up. 2: five moons riding the upright orbit.
			# 3: diamond rain falling through it, in amber.
			pen_transform(glyph_base * Transform2D(1.45, Vector2(1.0, .28), 0, at))
			pen_arc(Vector2.ZERO, r * 1.55, 0, TAU, 40, col, w * 1.3, true)
			if stars >= 2:
				for j in range(5):
					pen_circle(Vector2.from_angle(t * (.5 + j * .08) + j * 1.25) * r * (1.75 + j * .1), 2.4 / .28 * .28, col)
			pen_transform(glyph_base)
			if stars >= 3:
				for j in range(6):
					var x: float = (j - 2.5) * r * .22
					var y: float = fmod(t * .5 + j * .37, 1.0) * r * 1.2 - r * .6
					poly([at + Vector2(x, y - 3.0), at + Vector2(x + 2.0, y), at + Vector2(x, y + 3.0), at + Vector2(x - 2.0, y)], amber, 1.0)
				pen_circle(at, r * .18, amber)
		"3:3":
			# Neptune. 1: three clamps take hold of it. 2: an armour belt round the equator and a
			# heavy barrel. 3: a plated shell, seams lit; the barrel splits into a trident at the muzzle.
			mech_clamps(at, r * .75, 3, 0.0, col, w)
			if stars >= 2:
				mech_belt(at, r * .75, col, w)
				mech_barrel(at, r * .75, 2.3, col, w)
			if stars >= 3:
				mech_shell(at, r * .75, 7, .2, col, w)
				for side in [-1.0, 1.0]:
					pen_line(at + Vector2(r * 1.55, 0), at + Vector2(r * 1.7, side * r * .32), col, w * 1.4, true)
					pen_line(at + Vector2(r * 1.7, side * r * .32), at + Vector2(r * 2.0, side * r * .32), col, w * 1.4, true)
				pen_circle(at, r * .16, amber)
		"3:4":
			# Pluto and Charon. 1: the tether between them, drawn taut. 2: the heart of Tombaugh
			# Regio on Pluto's face. 3: the pair whirls as a bola in amber, four small moons outside.
			var a0: float = t * .9 + 4.0
			var big_at: Vector2 = at + Vector2.from_angle(a0) * -r * .55
			var small_at: Vector2 = at + Vector2.from_angle(a0) * r * .9
			pen_line(big_at, small_at, col, 1.6, true)
			if stars >= 2:
				var h: float = r * .22
				var hc: Vector2 = big_at + Vector2(0, h * .1)
				var heart := PackedVector2Array()
				for q in range(25):
					var s: float = q * TAU / 24.0
					heart.append(hc + Vector2(16.0 * pow(sin(s), 3.0), -(13.0 * cos(s) - 5.0 * cos(2.0 * s) - 2.0 * cos(3.0 * s) - cos(4.0 * s))) * h / 16.0)
				pen_polyline(heart, col, 1.2, true)
			if stars >= 3:
				pen_arc(at, r * 1.0, a0 - .9, a0, 12, amber, 2.0, true)
				pen_arc(at, r * .6, a0 + PI - .9, a0 + PI, 12, glow, 1.6, true)
				for j in range(4):
					pen_circle(at + Vector2.from_angle(t * .3 + j * TAU / 4.0) * r * (1.6 + j * .12), 1.6, amber)
				pen_circle(at, r * .16, amber)

# Forms that grow parts of their own as they are starred (TODO 352, sample set); the rest still
# wear the shared amber orbits.
const STAR_FORMS: Array[String] = ["crescent", "octa", "ringed"]
# Every other form's three stars, built from a small kit of parts (TODO 352). A part is
# [kind, count, reach as a share of the radius]; the body's slot turns and varies them, so two
# guns of one form still grow apart. The third star always lights the core amber besides.
const STAR_KIT := {
	"twin": [[["barrel", 2, .9]], [["plates", 2, 1.0], ["vents", 3, 0]], [["beam", 1, 1.6]]],
	"pods": [[["moons", 3, .95]], [["fins", 3, 1.45]], [["crown", 6, 1.5]]],
	"panels": [[["plates", 4, 1.35]], [["rotor", 4, 1.2]], [["halo", 8, 1.75]]],
	"dish": [[["shell", 0, 1.15]], [["rays", 3, 1.9]], [["halo", 6, 1.6]]],
	"tri": [[["shell", 3, .6]], [["fins", 3, 1.5]], [["crown", 6, 1.55]]],
	"penta": [[["shell", 5, .62]], [["vents", 4, 0], ["fins", 5, 1.3]], [["halo", 10, 1.6]]],
	"star4": [[["rays", 4, 1.7]], [["shell", 4, .55]], [["halo", 8, 1.5]]],
	"star5": [[["rays", 5, 1.7]], [["shell", 5, .55]], [["halo", 10, 1.5]]],
	"star6": [[["rays", 6, 1.75]], [["shell", 6, .55]], [["halo", 12, 1.55]]],
	"star7": [[["rays", 7, 1.7]], [["shell", 7, .55]], [["halo", 14, 1.5]]],
	"star8": [[["rays", 8, 1.7]], [["shell", 8, .55]], [["halo", 16, 1.5]]],
	"potato": [[["moons", 2, 1.4]], [["plates", 3, .95]], [["barrel", 2, 1.0], ["halo", 6, 1.55]]],
	"dyson": [[["shell", 6, 1.3]], [["rotor", 6, 1.45]], [["halo", 12, 1.7]]],
	"tilted": [[["shell", 0, 1.3]], [["moons", 2, 1.55]], [["halo", 8, 1.75]]],
	"trident": [[["fins", 2, 1.45]], [["rotor", 3, .65]], [["beam", 1, 1.7]]],
	"binary": [[["moons", 1, 1.35]], [["shell", 0, 1.1]], [["halo", 8, 1.6]]],
	"probe": [[["plates", 2, 1.3]], [["shell", 0, .55]], [["rays", 4, 1.9]]],
	"sedna": [[["shell", 7, 1.1]], [["crown", 5, 1.5]], [["halo", 10, 1.65]]],
	"comet": [[["rays", 3, 2.0]], [["shell", 0, 1.15]], [["halo", 8, 1.55]]],
	"lens": [[["shell", 0, 1.2]], [["rays", 4, 1.65]], [["halo", 12, 1.5]]],
	"ice": [[["moons", 3, 1.4]], [["crown", 6, 1.45]], [["halo", 9, 1.65]]],
	"trinary": [[["moons", 1, 1.45]], [["shell", 3, 1.15]], [["halo", 9, 1.7]]],
	"pulsar": [[["rays", 2, 2.1]], [["rotor", 4, 1.25]], [["halo", 8, 1.6]]],
	"globular": [[["moons", 6, 1.3]], [["shell", 0, 1.15]], [["halo", 12, 1.6]]],
	"spiral": [[["shell", 0, 1.2]], [["moons", 2, 1.55]], [["halo", 10, 1.7]]],
	"hole": [[["shell", 0, 1.15]], [["rays", 2, 2.2]], [["halo", 12, 1.6]]],
	"cluster": [[["moons", 5, 1.35]], [["shell", 0, 1.2]], [["halo", 10, 1.65]]],
	"attractor": [[["rays", 6, 1.8]], [["rotor", 5, 1.25]], [["halo", 10, 1.6]]],
	"node": [[["rays", 4, 1.8]], [["moons", 3, 1.4]], [["halo", 8, 1.65]]],
	"wall": [[["plates", 4, 1.15]], [["rays", 2, 1.9]], [["halo", 8, 1.6]]],
	"quasar": [[["rays", 2, 2.2]], [["shell", 0, 1.2]], [["halo", 10, 1.6]]],
	"cmb": [[["shell", 0, 1.15]], [["vents", 5, 0], ["moons", 4, 1.35]], [["halo", 14, 1.6]]],
	"void": [[["shell", 9, 1.15]], [["rays", 5, 1.55]], [["halo", 9, 1.7]]],
	"calabi": [[["shell", 4, 1.1]], [["rotor", 3, 1.3]], [["crown", 7, 1.55], ["halo", 7, 1.75]]],
}

func draw_kit_part(part: Array, tier: int, at: Vector2, r: float, col: Color, w: float, k: int) -> void:
	# Local frame, muzzle along +x. Tier 3 parts burn amber; lower tiers wear the body's ink.
	var kind: String = str(part[0])
	var n: int = int(part[1]) + (k % 2 if kind in ["moons", "fins", "crown", "rays", "plates"] and int(part[1]) > 1 else 0)
	var reach: float = r * float(part[2])
	var ink: Color = Color(STAR_TINT, col.a) if tier == 3 else col
	var soft: Color = Color(ink, ink.a * .55)
	var turn: float = .45 + k * .7
	match kind:
		"barrel":
			for i in range(n):
				var y: float = (1.0 if i % 2 == 0 else -1.0) * r * (.34 + (i / 2) * .12)
				pen_line(at + Vector2(r * .15, y), at + Vector2(reach + 6.0, y), ink, 1.8, true)
		"beam":
			pen_line(at + Vector2(r * .2, 0), at + Vector2(reach + 8.0, 0), ink, 2.4, true)
			for j in range(3):
				var vx: float = r * .5 + j * r * .25
				pen_line(at + Vector2(vx, -4.0), at + Vector2(vx + 3.0, -7.5), soft, 1.2, true)
		"vents":
			for j in range(n):
				var vx2: float = r * .35 + j * r * .18
				pen_line(at + Vector2(vx2, 3.5), at + Vector2(vx2 + 2.5, 7.0), soft, 1.1, true)
		"plates":
			for j in range(n):
				var a: float = turn + PI * .5 + j * TAU / n
				var c: Vector2 = at + Vector2.from_angle(a) * reach
				var u: Vector2 = Vector2.from_angle(a + PI * .5) * r * .22
				var v: Vector2 = Vector2.from_angle(a) * r * .1
				pen_polyline(PackedVector2Array([c - u - v, c + u - v, c + u + v, c - u + v, c - u - v]), ink, w, true)
				pen_line(at + Vector2.from_angle(a) * r, c - v, soft, 1.0, true)
		"fins":
			for j in range(n):
				var d: Vector2 = Vector2.from_angle(turn + PI / n + j * TAU / n)
				var side: Vector2 = d.orthogonal() * r * .12
				pen_polygon(PackedVector2Array([at + d * r * 1.02 - side, at + d * reach, at + d * r * 1.02 + side]), soft)
				pen_line(at + d * r * 1.02, at + d * reach, ink, w, true)
		"crown":
			for j in range(n):
				var d2: Vector2 = Vector2.from_angle(turn + j * TAU / n)
				pen_line(at + d2 * r * 1.08, at + d2 * reach, ink, w * 1.2, true)
				pen_circle(at + d2 * reach, 1.6, ink)
		"shell":
			if n == 0:
				pen_arc(at, reach, .55, TAU - .55, 30, soft, w * 1.3, true)
			else:
				var pts := PackedVector2Array()
				for j in range(n + 1):
					pts.append(at + Vector2.from_angle(turn + j * TAU / n) * reach)
				pen_polyline(pts, soft, w * 1.2, true)
		"rotor":
			var spin_r: float = clock * (1.1 if k % 2 == 0 else -1.1)
			pen_arc(at, reach, 0, TAU, 32, Color(ink, ink.a * .35), 1.0, true)
			for j in range(n):
				var a2: float = spin_r + j * TAU / n
				pen_arc(at, reach, a2, a2 + .5, 6, ink, w * 1.5, true)
				pen_line(at + Vector2.from_angle(a2 + .25) * r * .3, at + Vector2.from_angle(a2 + .25) * reach, soft, 1.0, true)
		"moons":
			for j in range(n):
				var a3: float = clock * (.7 - j * .08) * (1.0 if k % 2 == 0 else -1.0) + turn + j * TAU / n
				var orbit: float = reach * (1.0 + (j % 3) * .07)
				pen_circle(at + Vector2.from_angle(a3) * orbit, 1.9 + (j % 2) * .6, ink)
		"rays":
			for j in range(n):
				var a4: float = turn + j * TAU / n + clock * .08
				pen_line(at + Vector2.from_angle(a4) * r * 1.05, at + Vector2.from_angle(a4) * reach, soft, 1.2, true)
				pen_line(at + Vector2.from_angle(a4) * r * 1.05, at + Vector2.from_angle(a4) * (r + (reach - r) * .45), ink, 1.6, true)
		"halo":
			pen_arc(at, reach, 0, TAU, 48, Color(ink, ink.a * .4), 1.0, true)
			for j in range(n):
				var a5: float = -clock * .35 * (1.0 if k % 2 == 0 else -1.0) + j * TAU / n
				pen_arc(at, reach, a5, a5 + TAU / n * .45, 6, ink, 1.8, true)

func draw_star_parts(form: String, stars: int, at: Vector2, r: float, col: Color, w: float, k: int = 0) -> void:
	if STAR_KIT.has(form):
		var tiers: Array = STAR_KIT[form]
		for t in range(mini(stars, 3)):
			for part in tiers[t]:
				draw_kit_part(part, t + 1, at, r, col, w, k)
		if stars >= 3:
			pen_circle(at, r * .2, Color(STAR_TINT, col.a))
		return
	# Local frame: the muzzle points along +x. Each star adds to the gun's own silhouette;
	# the third also lights its core amber.
	var amber := Color(STAR_TINT, col.a)
	var soft := Color(STAR_TINT, col.a * .55)
	match form:
		"crescent":
			# The Moon gun. 1: a second, shorter barrel under the first. 2: an inner shell and
			# muzzle rings. 3: the shell nearly closes, a long rail with three vents, amber heart.
			var down := Vector2(0, r * .32)
			pen_line(at + down, at + down + Vector2(r * .85 + 5, 0), col, 2.0, true)
			if stars >= 2:
				pen_arc(at, r * .66, .9, TAU - .9, 20, soft, w * 1.4, true)
				for j in range(2):
					var x: float = r + 1.0 + j * 4.0
					pen_line(at + Vector2(x, -3.5), at + Vector2(x, 3.5), col, 1.4, true)
			if stars >= 3:
				pen_arc(at, r * 1.18, .35, TAU - .35, 30, amber, w * 1.2, true)
				pen_line(at + Vector2(r * .2, 0), at + Vector2(r + 17, 0), amber, 2.2, true)
				for j in range(3):
					var vx: float = r * .45 + j * r * .22
					pen_line(at + Vector2(vx, -4.0), at + Vector2(vx + 3.0, -7.5), soft, 1.2, true)
				pen_circle(at, r * .22, amber)
		"octa":
			# Jupiter's heavy gun. 1: outrigger struts on the bands. 2: the storm turns and four
			# stabiliser fins. 3: the four great moons ride round it, amber core.
			for y in [-.25, .25]:
				pen_line(at + Vector2(-r * 1.15, y * r), at + Vector2(-r * .82, y * r), col, w, true)
				pen_line(at + Vector2(r * .82, y * r), at + Vector2(r * 1.15, y * r), col, w, true)
			if stars >= 2:
				var storm: Vector2 = at + Vector2(-r * .3, r * .38)
				pen_arc(storm, r * .2, clock * 2.0, clock * 2.0 + 4.6, 10, soft, 1.4, true)
				for j in range(4):
					var d := Vector2.from_angle(PI * .25 + j * PI * .5)
					pen_line(at + d * r * 1.0, at + d * r * 1.32, col, w * 1.3, true)
			if stars >= 3:
				for j in range(4):
					var a: float = clock * (.9 - j * .15) + j * 1.7
					var orbit: float = r * (1.45 + j * .17)
					pen_circle(at + Vector2.from_angle(a) * orbit, 2.2 + j * .3, amber)
				pen_circle(at, r * .2, amber)
		"ringed":
			# Saturn's ring gun. 1: a second ring. 2: the rings break into bands with two shepherd
			# moons. 3: a wide amber ring plane turning slowly, amber core.
			var tilt := Transform2D(-.25, Vector2(1.0, .32), 0, at)
			pen_transform(glyph_base * tilt)
			pen_arc(Vector2.ZERO, r * 1.62, 0, TAU, 44, Color(col, col.a * .8), w, true)
			if stars >= 2:
				for j in range(6):
					var a0: float = clock * .25 + j * TAU / 6.0
					pen_arc(Vector2.ZERO, r * 1.9, a0, a0 + .7, 8, col, w * 1.3, true)
				for j in range(2):
					pen_circle(Vector2.from_angle(clock * .6 + j * PI) * r * 1.76, 2.0, col)
			if stars >= 3:
				pen_arc(Vector2.ZERO, r * 2.2, 0, TAU, 56, amber, w * 1.4, true)
				for j in range(12):
					var a1: float = -clock * .4 + j * TAU / 12.0
					pen_arc(Vector2.ZERO, r * 2.35, a1, a1 + .18, 4, soft, 1.2, true)
			pen_transform(glyph_base)
			if stars >= 3:
				pen_circle(at, r * .22, amber)

func natural_glyph(form: String, at: Vector2, size: float, k: int, alpha: float = 1.0) -> void:
	# Unconverted bodies look like themselves, in quiet grey; conversion turns them white.
	glyph_base = scene_transform
	glyph(form, at, size, Color(GREY, .75 * alpha), 1.1, k, true)

# Transform the glyph's own sub-transforms compose with (draw_form rotates to its aim).
var glyph_base := Transform2D.IDENTITY

func glyph(form: String, at: Vector2, r: float, col: Color, w: float, k: int, natural: bool = false) -> void:
	var t: float = 0.0 if reduced_effects else clock
	var none := Color(0, 0, 0, 0)
	var dim := Color(col, col.a * .45)
	match form:
		"tri":
			shape(at, r, 3, 0, none, col, w)
		"penta":
			shape(at, r, 5, 0, none, col, w)
		"star4", "star5", "star6", "star7", "star8":
			# A star: core dot and diffraction spikes.
			var points: int = int(form.substr(4))
			for j in range(points):
				var dir := Vector2.from_angle(j * TAU / points - PI * .5)
				pen_line(at + dir * r * .25, at + dir * r * (1.25 if j % 2 == 0 else .8), col, w, true)
			pen_circle(at, r * .3, col)
		"octa":
			ring(at, r, col, w)
			for y in [-.35, 0.0, .35]:
				var half: float = sqrt(1.0 - y * y) * r
				pen_line(at + Vector2(-half, y * r), at + Vector2(half, y * r), dim, 1.0, true)
			pen_circle(at + Vector2(r * .35, r * .3), r * .14, col)
		"ringed":
			ring(at, r * .7, col, w)
			pen_transform(glyph_base * Transform2D(-.25, Vector2(1.0, .32), 0, at))
			pen_arc(Vector2.ZERO, r * 1.35, 0, TAU, 40, col, w, true)
			pen_transform(glyph_base)
		"potato":
			var lump := PackedVector2Array()
			for j in range(10):
				var a: float = j * TAU / 10
				lump.append(at + Vector2.from_angle(a) * r * (.8 + .25 * sin(a * 3 + k) + .1 * cos(a * 5)))
			lump.append(lump[0])
			pen_polyline(lump, col, w, true)
			pen_circle(at + Vector2(-r * .2, r * .1), r * .18, dim)
		"tilted":
			# Uranus rolls on its side: the ring stands upright.
			ring(at, r * .7, col, w)
			pen_transform(glyph_base * Transform2D(1.45, Vector2(1.0, .28), 0, at))
			pen_arc(Vector2.ZERO, r * 1.3, 0, TAU, 40, col, w * .9, true)
			pen_transform(glyph_base)
		"trident":
			ring(at, r * .75, col, w)
			pen_circle(at + Vector2(-r * .2, -r * .15), r * .16, dim)
			var moon: Vector2 = at + Vector2.from_angle(-t * .8 + k) * r * 1.6
			pen_arc(at, r * 1.6, 0, TAU, 32, Color(col, col.a * .25), 1.0, true)
			pen_circle(moon, 2.0, col)
		"binary":
			var a: float = t * .9 + k
			for side in [-1.0, 1.0]:
				var q: Vector2 = at + Vector2.from_angle(a) * side * r * (.55 if side < 0 else .9)
				pen_circle(q, r * (.5 if side < 0 else .32), col)
			ring(at, r * .9, Color(col, col.a * .3), 1.0)
		"probe":
			# Voyager: a dish, a magnetometer boom and the thread of its long path home.
			pen_arc(at, r * .7, PI * .6, PI * 1.4, 12, col, w * 1.4, true)
			pen_line(at, at + Vector2(r * 1.6, 0), col, w, true)
			pen_line(at + Vector2(-r * .2, 0), at + Vector2(-r * .2, r * 1.1), dim, 1.0, true)
			pen_circle(at + Vector2(r * .1, 0), 1.8, col)
			if natural:
				var home: Vector2 = Vector2(500, 325)
				var j: float = 0.0
				while j < 1.0:
					pen_line(at.lerp(home, j), at.lerp(home, j + .03), Color(col, col.a * .25), 1.0, true)
					j += .07
		"sedna":
			pen_circle(at, r * .5, col)
			pen_transform(glyph_base * Transform2D(.6, Vector2(1.0, .35), 0, at + Vector2(-r * 3, r)))
			pen_arc(Vector2.ZERO, r * 3.3, -.4, 1.6, 24, Color(col, col.a * .35), 1.0, true)
			pen_transform(glyph_base)
		"comet":
			# Nucleus, coma, and two tails pointing away from the Sun.
			var away: Vector2 = (at - Vector2(500, 325)).normalized() if natural else Vector2.LEFT
			pen_circle(at, r * .3, col)
			ring(at, r * .65, dim, 1.0)
			pen_line(at, at + away * r * 4.2, Color(col, col.a * .6), w, true)
			var bend: Vector2 = (away + away.orthogonal() * .35).normalized()
			pen_line(at, at + bend * r * 3.0, Color(col, col.a * .35), w * 1.6, true)
		"lens":
			# The Sun's gravitational focus: nested Einstein-ring arcs.
			for j in range(3):
				var rr: float = r * (.45 + j * .3)
				pen_arc(at, rr, -1.0 + j * .2, 1.0 - j * .2, 16, col, w, true)
				pen_arc(at, rr, PI - 1.0 + j * .2, PI + 1.0 - j * .2, 16, col, w, true)
			pen_circle(at, 1.8, col)
		"ice":
			for j in range(7):
				var q: Vector2 = at + Vector2.from_angle(j * 2.399 + k) * r * (.25 + (j % 3) * .3)
				shape(q, 2.0 + (j % 2), 4 + j % 3, j + t * .2, col)
		"trinary":
			# Alpha Centauri A and B in a tight orbit, Proxima far out.
			var a: float = t * .6
			pen_circle(at + Vector2.from_angle(a) * r * .45, r * .35, col)
			pen_circle(at - Vector2.from_angle(a) * r * .55, r * .28, col)
			pen_circle(at + Vector2(r * 1.5, -r * 1.1), 1.8, col)
			pen_line(at, at + Vector2(r * 1.5, -r * 1.1), Color(col, col.a * .25), 1.0, true)
		"pulsar":
			var a: float = t * 6.0 + k
			pen_circle(at, r * .3, col)
			for side in [-1.0, 1.0]:
				var dir: Vector2 = Vector2.from_angle(a) * side
				pen_polygon(PackedVector2Array([at + dir * r * .3, at + dir * r * 1.7 + dir.orthogonal() * r * .35, at + dir * r * 1.7 - dir.orthogonal() * r * .35]), Color(col, col.a * .45))
			ring(at, r * .65, dim, 1.0)
		"globular":
			for j in range(18):
				var q: Vector2 = at + Vector2.from_angle(j * 2.399) * r * sqrt((j + .5) / 18.0)
				pen_circle(q, 1.1, col)
			ring(at, r, Color(col, col.a * .25), 1.0)
		"cluster":
			for j in range(7):
				var q: Vector2 = at + Vector2.from_angle(j * 2.1 + k) * r * (.2 + (j % 3) * .32)
				pen_transform(glyph_base * Transform2D(j * .7, Vector2(1.0, .5), 0, q))
				pen_arc(Vector2.ZERO, 3.0 + (j % 2) * 2.0, 0, TAU, 12, col, 1.0, true)
				pen_transform(glyph_base)
		"attractor":
			for j in range(6):
				var dir := Vector2.from_angle(j * TAU / 6 + t * .1)
				pen_line(at + dir * r * 1.4, at + dir * r * .45, Color(col, col.a * .6), w, true)
				pen_line(at + dir * r * .45, at + dir * r * .45 + (dir.rotated(2.5)) * 4.0, col, w, true)
			pen_circle(at, r * .25, col)
		"node":
			# Laniakea (TODO 468): a supercluster's web — a hub, filaments bending out to bright nodes.
			var hub: float = r * .22
			for j in range(5):
				var a: float = j * TAU / 5 + k * .3 + t * .05
				var mid: Vector2 = at + Vector2.from_angle(a + .35) * r * .7
				var tip: Vector2 = at + Vector2.from_angle(a) * r * (1.15 + (j % 2) * .25)
				pen_line(at + Vector2.from_angle(a) * hub, mid, col, w, true)
				pen_line(mid, tip, Color(col, col.a * .7), w, true)
				pen_circle(tip, 1.9 + (j % 2), col)
				pen_circle(mid, 1.1, dim)
			pen_circle(at, hub, col)
		"wall":
			for j in range(6):
				var q: Vector2 = at + Vector2(-r * 1.2 + j * r * .48, sin(j * 1.3 + k) * r * .25)
				pen_circle(q, 1.7, col)
				if j > 0:
					pen_line(q, at + Vector2(-r * 1.2 + (j - 1) * r * .48, sin((j - 1) * 1.3 + k) * r * .25), dim, 1.0, true)
		"quasar":
			pen_circle(at, r * .3, col)
			for side in [-1.0, 1.0]:
				pen_line(at, at + Vector2(0, side * r * 1.8), col, w, true)
				pen_arc(at + Vector2(0, side * r * 1.8), r * .3, 0, TAU, 12, dim, 1.0, true)
		"cmb":
			for j in range(16):
				var a: float = j * TAU / 16
				var rr: float = r * (.85 + .2 * sin(j * 2.7 + k))
				pen_line(at + Vector2.from_angle(a) * rr, at + Vector2.from_angle(a + TAU / 16) * (r * (.85 + .2 * sin((j + 1) * 2.7 + k))), col, w, true)
		"void":
			for j in range(0, 16, 2):
				pen_arc(at, r, j * TAU / 16, (j + 1) * TAU / 16, 4, col, w, true)
			pen_circle(at, 1.2, dim)
		"calabi":
			# A curled-up dimension: every point hides a tiny circle; a bead runs round it.
			var a: float = t * (1.2 + k * .25) + k
			ring(at, r * .62, col, w)
			ring(at, r * .2, Color(col, col.a * .5), 1.0)
			var bead: Vector2 = at + Vector2.from_angle(a) * r * .62
			pen_circle(bead, maxf(1.6, r * .14), col)
			pen_line(bead, bead + Vector2.from_angle(a + PI * .5) * r * .35, Color(col, col.a * .5), 1.0, true)
		_:
			ring(at, r * .7, col, w)

func draw_body_assembly(at: Vector2, r: float, t: float, slot: int) -> void:
	var fade: float = 1.0 - smoothstep(.68, 1.0, t)
	if reduced_effects:
		ring(at, r + 5, Color(INK, fade * .5), 1.2)
		return
	# TODO 370: a survey sweep first, a dashed blueprint circle where the gun will stand.
	if t < .5:
		var scan: float = t / .5
		var a0: float = slot * 1.1 + scan * TAU * 1.5
		draw_arc(at, r + 14.0, a0, a0 + 1.2, 18, Color(INK, .7 * (1.0 - scan)), 1.6, true)
		for j in range(24):
			if j % 2 == 0:
				var b0: float = j * TAU / 24.0 - scan * .6
				draw_arc(at, r + 9.0, b0, b0 + TAU / 24.0, 3, Color(INK, .35 * smoothstep(0.0, .2, t) * fade), 1.0, true)
	# Six staggered engineering brackets gather, latch, then release a clean ring.
	for j in range(6):
		var progress: float = clampf((t - j * .025) / .58, 0, 1)
		var distance: float = r + 5 + pow(1.0 - progress, 3.0) * 55
		var angle: float = j * TAU / 6 + slot * .3 + (1 - progress) * .35
		var dir := Vector2.from_angle(angle)
		var tip: Vector2 = at + dir * distance
		var side: Vector2 = dir.orthogonal() * 4
		draw_polyline(PackedVector2Array([tip + dir * 7 - side, tip - side, tip + side, tip + side + dir * 7]), Color(INK, fade * smoothstep(0, .1, t)), 1.6, true)
	# Welding at the latch: sparks off each bracket as it seats, then one flash.
	if t > .42 and t < .7:
		var weld: float = (t - .42) / .28
		for j in range(6):
			var dir2 := Vector2.from_angle(j * TAU / 6 + slot * .3)
			var tip2: Vector2 = at + dir2 * (r + 5)
			for s in range(3):
				var sd: Vector2 = Vector2.from_angle(dir2.angle() + (s - 1) * .7 + sin(t * 40.0 + j + s) * .3)
				draw_line(tip2 + sd * 2.0, tip2 + sd * (4.0 + 10.0 * weld), Color(1, 1, 1, (1.0 - weld) * .9), 1.2, true)
			draw_circle(tip2, 2.2 * (1.0 - weld) + .6, Color(1, 1, 1, 1.0 - weld))
	if t > .55 and t < .8:
		var f2: float = 1.0 - (t - .55) / .25
		draw_circle(at, r * (1.0 + .5 * (1.0 - f2)), Color(1, 1, 1, .3 * f2 * f2))
	if t > .55:
		var release: float = (t - .55) / .45
		ring(at, r + 7 + (1 - pow(1 - release, 3)) * 35, Color(INK, (1 - release) * .65), 1.4)
		var late: float = clampf((t - .63) / .37, 0.0, 1.0)
		if late > 0.0:
			ring(at, r + 7 + (1 - pow(1 - late, 3)) * 70, Color(ACCENT, (1 - late) * .45), 1.2)

func draw_body_muzzle(at: Vector2, r: float, aim: Vector2, light: float, style: int) -> void:
	var p: Vector2 = at + aim * (r + 7)
	var side: Vector2 = aim.orthogonal()
	var reach: float = (8 + style * 1.5) * light
	var col := Color(INK, light * .85)
	if reduced_effects:
		draw_circle(p, 2.0 * light, col)
		return
	# Directional diamond blast and expanding paired magnetic collars.
	draw_colored_polygon(PackedVector2Array([p - aim * 2, p + side * reach * .3, p + aim * reach, p - side * reach * .3]), col)
	for j in range(2):
		var center: Vector2 = p + aim * (1.0 - light) * (12 + j * 7)
		draw_line(center - side * (3 + j * 2) * light, center + side * (3 + j * 2) * light, Color(INK, light * .55), 1.4, true)

func transition_weapon_pose(index: int, outgoing: Transform2D, t: float) -> Dictionary:
	var gather: float = smoothstep(.32, .84, t)
	var old_size: float = .7 if sim.stage > 0 and index < sim.stage else 1.0
	var new_size: float = .7 if index < sim.stage + 1 else 1.0
	return {"point": (outgoing * sim.weapon_origin(index)).lerp(sim.weapon_origin_at(index,sim.stage+1),gather), "scale": lerpf(old_size*pow(1.0 / SCALE_STEP,t),new_size,gather)}

func draw_incoming_bodies(view_stage: int, reveal: float) -> void:
	if reveal <= .001:
		return
	for k in range(sim.BODIES[view_stage].size()):
		var spec: Dictionary = sim.BODIES[view_stage][k]
		var at: Vector2 = sim.scene_body_position(view_stage,k)
		var size: float = float(spec.size)
		if sim.body_converted_at(view_stage,k):
			if reveal > .1:
				draw_form(str(spec.get("form","node")),at,(size+7.0)*1.5*reveal,0,k,true,Vector2.UP)
			continue
		if body_has_disc(view_stage,k):
			draw_circle(at,size,Color(Color("2c2c2c"),reveal))
		if view_stage >= 2 and view_stage != 7:
			natural_glyph(str(spec.get("form","node")),at,size,k,reveal)
		var dash_r: float = size+9+sin(clock*3+k)*1.5
		for j in range(0,16,2):
			var a0: float = clock*.4+j*TAU/16
			draw_arc(at,dash_r,a0,a0+TAU/16,4,Color(GREY,.45*reveal),1.4,true)

func draw_transition_bodies(outgoing: Transform2D, t: float) -> void:
	# Collected bodies visibly travel into the next chapter's legacy orbit.
	for s in range(sim.stage + 1):
		for k in range(sim.BODIES[s].size()):
			if not sim.body_converted_at(s, k):
				continue
			var destination: Vector2 = sim.body_position_at(s, k, sim.stage + 1)
			var from: Vector2 = outgoing * sim.body_position(s, k)
			var gather: float = smoothstep(.35, 1.0, t)
			var at: Vector2 = from.lerp(destination, gather)
			var original: float = body_visual_radius(s, k)
			var destination_radius: float = body_visual_radius(s, k, sim.stage + 1)
			var radius: float = lerpf(maxf(3, original * pow(1.0 / SCALE_STEP, t)), destination_radius, gather)
			var aim := Vector2.from_angle(float(body_aim.get(s * 16 + k, -PI * .5)))
			var full_radius: float = (float(sim.BODIES[s][k].size) + 7) * 1.5
			draw_form(str(sim.BODIES[s][k].get("form", "node")), at, full_radius, 0, k, false, aim, 1.0, radius / full_radius)

func weapon(index: int, point: Vector2, small: bool = false, visual_scale: float = 1.0) -> void:
	var s: float = (.7 if small else 1.0) * visual_scale
	if dock_age[index] >= 0 and not small and sim.mode != "transition":
		# A newly deployed turret flies out of the core and snaps into place.
		var k: float = clampf(dock_age[index] / .9, 0, 1)
		var travel: float = 1 - pow(1 - k, 3)
		var from: Vector2 = sim.defense_position()
		draw_line(from, from.lerp(point, travel), Color(INK, .35 * (1 - k)), 1.5, true)
		point = from.lerp(point, travel)
		s *= .4 + .6 * travel + sin(k * PI) * .35
	var direction := Vector2(cos(aims[index]), sin(aims[index]))
	var p: Vector2 = point - direction * recoil[index] * (3 + index)
	var radius: float = (10 + index * 1.2) * s
	# Earlier chapters' weapons keep the same turret glyph as the current one, only smaller.
	shape(p, radius, 3 + index, aims[index], BG, INK, 1.6)
	if overheat > .01:
		# Overclocked: the barrel runs red-hot, a soft glow round it.
		draw_line(p, p + direction * (radius + 7 * s), Color(HOT, .28 * overheat), 7.0 * s, true)
	draw_line(p, p + direction * (radius + 7 * s), INK.lerp(HOT, .85 * overheat), 2.0 * s, true)
	if not small:
		var tier: int = mini(5, int(sim.levels.reload) / 10)
		for j in range(tier):
			draw_circle(p + Vector2(-radius + j * 4.5, radius + 6), 1.3, GREY)
	if sim.mode != "transition" and not small and (index == sim.stage or hover.distance_to(point) < 48):
		ink(TranslationServer.translate(sim.catalog.weapons[index].title), point + Vector2(-26, radius + 24), DIM, 10)

func draw_weapon_inspector() -> void:
	if sim.stage==0: return
	# Only while aiming at the field: never over a menu or through a camera dive.
	if not show_reticle: return
	if sim.mode in ["title", "transition"] or body_at(hover) >= 0:
		return
	for index in range(WEAPONS):
		var point: Vector2 = sim.weapon_origin(index)
		if not sim.owned[index] or hover.distance_to(point) >= 30:
			continue
		var panel: Vector2 = point + Vector2(-115, -96)
		var panel_height: float=85 if index==0 and sim.stage==0 and sim.wave>=6 else 65
		draw_rect(Rect2(panel, Vector2(230, panel_height)), Color("1a1a1a"))
		draw_rect(Rect2(panel, Vector2(230, panel_height)), DARK, false, 1)
		ink(TranslationServer.translate(sim.catalog.weapons[index].title) + TranslationServer.translate(" · 服役中"), panel + Vector2(10, 19), INK, 13)
		ink(TranslationServer.translate("齐射 ") + sim.Catalog.number(sim.shot_damage(index)) + " / " + ("%.2f s" % sim.shot_interval(index)), panel + Vector2(10, 38), GREY, 11)
		ink(TranslationServer.translate("单次覆盖范围 ") + sim.Catalog.number(sim.coverage(index)) + TranslationServer.translate(" 成员"), panel + Vector2(10, 55), DIM, 11)
		if panel_height>65:
			var hint: String = TranslationServer.translate("点击进入武器配置")   # (TODO 525: every language from the catalogue)
			ink(hint,panel+Vector2(10,75),ACCENT,11)
		return

func boss_silhouette(p: Vector2, radius: float, kind: String, flash: float) -> void:
	# The shader paints the light; underneath sits only a dark body in the boss's
	# exact outline, so background never shows through, plus one clean edge.
	var edge := Color(1, .92, .75, .45 + flash * .35)
	match kind:
		"star":
			draw_arc(p, radius * 1.1, 0, TAU, 96, edge, 1.6, true)
		"magnetar":
			draw_circle(p, radius * .36, BG)
			draw_arc(p, radius * .36, 0, TAU, 64, edge, 1.6, true)
		"asteroid":
			var rock := PackedVector2Array()
			for j in range(64):
				var a: float = j * TAU / 64
				var la: float = a - clock * .3
				rock.append(p + Vector2.from_angle(a) * radius * (1.0 + .08 * sin(la * 3.0 + 1.3) + .05 * sin(la * 7.0 + .4)))
			draw_colored_polygon(rock, BG)
			rock.append(rock[0])
			draw_polyline(rock, Color(edge, .3), 1.2, true)
		"planet", "dwarf":
			draw_circle(p, radius, BG)
			draw_arc(p, radius, 0, TAU, 96, Color(edge, .35), 1.2, true)
			if kind == "dwarf":
				for j in range(3):
					var a: float = -PI * .5 + (j - 1) * .62
					var root: Vector2 = p + Vector2.from_angle(a) * radius
					var tip: Vector2 = p + Vector2.from_angle(a) * radius * 1.42
					var side: Vector2 = Vector2.from_angle(a).orthogonal() * radius * .12
					var rig := PackedVector2Array([root + side, tip + side * .6, tip - side * .6, root - side])
					draw_colored_polygon(rig, BG)
					draw_polyline(rig, edge, 1.6, true)
		"mothership", "cathedral":
			shape(p, radius, 5, -PI * .5, BG, edge, 2)
			shape(p, radius * .55, 5, PI * .5 + clock * .4, Color(0, 0, 0, 0), Color(edge, .35), 1.2)
		"cigar":
			var axis := Vector2.from_angle(clock * .55)
			var side: Vector2 = axis.orthogonal()
			var hull := PackedVector2Array()
			for j in range(40):
				var a: float = j * TAU / 40
				hull.append(p + axis * cos(a) * radius * 1.55 + side * sin(a) * radius * .3)
			draw_colored_polygon(hull, BG)
			hull.append(hull[0])
			draw_polyline(hull, Color(edge, .4), 1.2, true)
		"rift":
			draw_circle(p, radius * .45, Color(0, 0, 0))
		"brane":
			var skin := PackedVector2Array()
			for j in range(96):
				var a: float = j * TAU / 96
				skin.append(p + Vector2.from_angle(a) * radius * 1.25 * (1.0 + .035 * sin(4.0 * a) * cos(clock * 1.7) + .02 * sin(7.0 * a + 1.0) * cos(clock * 1.1)))
			draw_colored_polygon(skin, BG)
			skin.append(skin[0])
			draw_polyline(skin, edge, 1.6, true)

func boss_shape(p: Vector2, radius: float, kind: String, flash: float, live: bool = false) -> void:
	var boss_dk: float = doppler_k() if live else 0.0
	if boss_dk > .01:
		var actor: Dictionary = sim.boss_actor()
		if not actor.is_empty():
			doppler_ghosts(p, radius * float({"star": 1.1, "magnetar": .55, "brane": 1.25, "rift": .7}.get(kind, 1.0)), Vector2(actor.end) - Vector2(actor.start), boss_dk)
	if live and BOSS_FX_KIND.has(kind) and not reduced_effects and scene_transform.is_equal_approx(Transform2D.IDENTITY) and sim.mode == "boss":
		boss_silhouette(p, radius, kind, flash)
		return
	boss_aura(p, radius, sim.stage, flash)
	# Hits brighten the body only a little: under constant fire it must not turn white.
	var fill: Color = SHADE.lerp(INK, flash * .3)
	match kind:
		"planet":
			draw_circle(p, radius, fill)
			ring(p, radius, INK, 3)
			ring(p, radius * .62, Color(GREY, .8), 1.5)
		"asteroid":
			# CHIRON (TODO 468): a lumpy rock, cratered and cracked, in the old line work.
			var rock := PackedVector2Array()
			for j in range(48):
				var a: float = j * TAU / 48
				var la: float = a - clock * .3
				rock.append(p + Vector2.from_angle(a) * radius * (1.0 + .08 * sin(la * 3.0 + 1.3) + .05 * sin(la * 7.0 + .4)))
			draw_colored_polygon(rock, fill)
			rock.append(rock[0])
			draw_polyline(rock, INK, 3.0, true)
			for j in range(6):
				var a: float = j * 2.399 + .5 - clock * .3
				var q: Vector2 = p + Vector2.from_angle(a) * radius * (.18 + (j % 3) * .2)
				draw_arc(q, radius * (.08 + (j % 2) * .05), 0, TAU, 16, Color(GREY, .8), 1.2, true)
			for j in range(3):
				var a: float = j * 2.1 + 1.0 - clock * .3
				var root: Vector2 = p + Vector2.from_angle(a) * radius * .3
				var mid: Vector2 = p + Vector2.from_angle(a + .25) * radius * .62
				var tip: Vector2 = p + Vector2.from_angle(a - .1) * radius * .92
				draw_polyline(PackedVector2Array([root, mid, tip]), Color(GREY, .75), 1.2, true)
		"star":
			star(p, radius * 1.1, clock * .3, fill)
			ring(p, radius * .55, INK, 2.5)
			draw_arc(p, radius + 12, clock, clock + 5.2, 80, Color(ACCENT, .7), 2, true)
		"rift":
			for j in range(6, 0, -1):
				draw_arc(p, radius * (.5 + j * .1), clock * (.1 + j * .05), clock * (.1 + j * .05) + 5.4, 80, Color(GREY, .25 + j * .05), 2, true)
			draw_circle(p, radius * .45, BG)
			ring(p, radius * .45, INK, 3)
		"mothership", "cathedral":
			shape(p, radius, 5, -PI * .5, fill, INK, 3)
			shape(p, radius * .55, 5, PI * .5 + clock * .4, Color(0, 0, 0, 0), GREY, 2)
		"dwarf":
			# CERES: a cratered dwarf planet strapped with alien thruster rigs.
			draw_circle(p, radius, fill)
			ring(p, radius, INK, 3)
			for j in range(7):
				var a: float = j * 2.399 + .4
				var q: Vector2 = p + Vector2.from_angle(a) * radius * (.25 + (j % 3) * .22)
				draw_arc(q, radius * (.09 + (j % 2) * .05), 0, TAU, 16, Color(GREY, .8), 1.2, true)
			draw_circle(p + Vector2(radius * .1, -radius * .2), radius * .12, Color(INK, .55))
			for j in range(3):
				var a: float = -PI * .5 + (j - 1) * .62
				var root: Vector2 = p + Vector2.from_angle(a) * radius
				var tip: Vector2 = p + Vector2.from_angle(a) * radius * 1.42
				var side: Vector2 = Vector2.from_angle(a).orthogonal() * radius * .12
				draw_polyline(PackedVector2Array([root + side, tip + side * .6, tip - side * .6, root - side]), INK, 2.0, true)
				draw_line(root + side, tip - side * .6, Color(GREY, .7), 1.0, true)
				draw_line(root - side, tip + side * .6, Color(GREY, .7), 1.0, true)
		"cigar":
			# 'OUMUAMUA: a ten-to-one shard tumbling end over end, catching the light.
			var spin: float = clock * .55
			var axis := Vector2.from_angle(spin)
			var side: Vector2 = axis.orthogonal()
			var hull := PackedVector2Array()
			for j in range(24):
				var a: float = j * TAU / 24
				hull.append(p + axis * cos(a) * radius * 1.55 + side * sin(a) * radius * .3 * (1.0 + .15 * sin(a * 3)))
			draw_colored_polygon(hull, fill)
			hull.append(hull[0])
			draw_polyline(hull, INK, 2.5, true)
			for j in range(5):
				var x: float = (j - 2) * .28
				draw_line(p + axis * radius * 1.55 * x + side * radius * .26, p + axis * radius * 1.55 * (x + .1) - side * radius * .26, Color(GREY, .6), 1.0, true)
			var glint: float = pow(maxf(0.0, sin(clock * 1.1)), 12.0)
			draw_circle(p + axis * radius * 1.1, 3.0 + glint * 9.0, Color(1, 1, 1, .4 + glint * .6))
		"magnetar":
			# MAGNETAR: a city-sized neutron star inside a dipole field cage.
			var tilt: float = clock * .9
			var axis := Vector2.from_angle(tilt)
			for j in range(5):
				var l: float = radius * (.75 + j * .32)
				for side in [-1.0, 1.0]:
					var loop := PackedVector2Array()
					for q in range(33):
						var th: float = .12 + (PI - .24) * q / 32.0
						var rr: float = l * sin(th) * sin(th)
						var local := Vector2(cos(th) * rr, sin(th) * rr * side)
						loop.append(p + axis * local.x + axis.orthogonal() * local.y)
					draw_polyline(loop, Color(INK, .5 - j * .07 + flash * .3), 1.3, true)
			for side in [-1.0, 1.0]:
				var beam: Vector2 = axis * side
				draw_line(p + beam * radius * .3, p + beam * radius * 3.6, Color(1, 1, 1, .2), 10.0, true)
				draw_line(p + beam * radius * .3, p + beam * radius * 3.6, Color(1, 1, 1, .85), 1.6, true)
			draw_circle(p, radius * .34, fill.lerp(INK, .6))
			ring(p, radius * .34, Color.WHITE, 2.5)
			for j in range(4):
				var a: float = j * 1.7 + 1.0
				draw_line(p + Vector2.from_angle(a) * radius * .08, p + Vector2.from_angle(a + .3) * radius * .3, Color(BG, .8), 1.2, true)
		"brane":
			# THE OTHER BRANE: a whole universe in its own bubble, its skin ringing.
			var skin := PackedVector2Array()
			for j in range(96):
				var a: float = j * TAU / 96
				skin.append(p + Vector2.from_angle(a) * radius * 1.25 * (1.0 + .035 * sin(4.0 * a) * cos(clock * 1.7) + .02 * sin(7.0 * a + 1.0) * cos(clock * 1.1)))
			draw_colored_polygon(skin, Color(BG, .92))
			skin.append(skin[0])
			draw_polyline(skin, INK.lerp(Color.WHITE, flash), 3.0, true)
			var back := PackedVector2Array()
			for j in range(73):
				var a: float = j * TAU / 72
				back.append(p + Vector2.from_angle(a) * radius * 1.17 * (1.0 + .03 * sin(4.0 * a + .6) * cos(clock * 1.7)))
			draw_polyline(back, Color(INK, .25), 1.0, true)
			# Its own cosmic web, turning slowly the other way.
			for j in range(26):
				var q: Vector2 = p + Vector2.from_angle(j * 2.399 - clock * .08) * radius * 1.05 * sqrt((j + .5) / 26.0)
				draw_circle(q, 1.3 + (j % 3) * .5, Color(GREY, .7))
				if j > 2:
					var o: Vector2 = p + Vector2.from_angle((j - 3) * 2.399 - clock * .08) * radius * 1.05 * sqrt((j - 2.5) / 26.0)
					draw_line(q, o, Color(GREY, .18), 1.0, true)
			draw_circle(p, radius * .14, Color(ACCENT, .85))
		_:
			shape(p, radius, 7, clock * .15, fill, INK, 3)
			shape(p, radius * .5, 4, -clock * .5, Color(0, 0, 0, 0), GREY, 2)

# How big each archetype is drawn relative to its group radius: size alone tells them apart.
const ARCH_SIZE: Dictionary = {"swarm": .75, "dart": 1.05, "armored": 1.3, "splitter": 1.1, "shielded": 1.1, "mother": 2.3}
const MonsterArt = preload("res://scripts/monster_art.gd")
const MonsterArtFine = preload("res://scripts/monster_art_fine.gd")
const MonsterArtV3 = preload("res://scripts/monster_art_v3.gd")
# Dark body tone for the large archetypes: they read by line work, not by a flat slab.
const DEEP := Color("161616")
const MAT_FILL: Dictionary = {"rock": Color("b4b4b4"), "metal": Color("ededed"), "energy": Color("f6f1e6"), "exotic": Color("1a1a1a")}
# Capture-only: draw threats on an empty field (no scenery, weapons or bodies).
var bare: bool = false
var intro_id: int = -1
var intro_t: float = 0.0

func hit_burst(e: Dictionary, q: Vector2, size: float, flash: float, a: float) -> void:
	# Impact: a white bloom on the body, a shock ring snapping outward, sparks thrown off it.
	# Each hit (new hp) picks its own spark angles.
	var k: float = 1.0 - flash
	draw_circle(q, size * (.5 + .3 * k), Color(1, 1, 1, .3 * flash * flash * a))
	draw_arc(q, size * (1.0 + 1.1 * k), 0, TAU, 40, Color(1, .95, .82, .9 * flash * a), .8 + 2.2 * flash, true)
	var hit_seed: int = int(e.seed) + int(float(e.get("hp", 0.0))) % 97
	for j in range(5):
		var u := Vector2.from_angle(hit_seed * 1.37 + j * 1.26 + .4 * sin(hit_seed + j * 3.0))
		var r0: float = size * (.85 + 1.2 * k)
		stroke(q + u * r0, q + u * (r0 + size * (.2 + .5 * flash)), Color(ACCENT.lerp(Color.WHITE, flash), flash * a), .8 + flash)


func shield_bubble(e: Dictionary, q: Vector2, size: float, flash: float, a: float) -> void:
	# Shield: a faint hex bubble with two light pulses running round its edge in opposite
	# directions, rippling inward when struck and thinning as it is worn down.
	var held: float = float(e.get("shield", 0.0)) / maxf(1.0, float(e.get("shield_max", 1.0)))
	if held <= 0.0:
		return
	var r: float = size * 1.75 * (1.0 + flash * .08 + .02 * sin(clock * 2.4 + int(e.seed)))
	var rot: float = clock * .35 + int(e.seed)
	var hex := ngon(6, r, rot, q)
	draw_colored_polygon(hex, Color(ACCENT, (.04 + .08 * flash) * held * a))
	hex.append(hex[0])
	draw_polyline(hex, Color(ACCENT.lerp(Color.WHITE, flash), (.22 + .35 * held) * a), 1.0, true)
	for dir_sign in [1.0, -1.0]:
		var u: float = fposmod(clock * .45 * dir_sign + (.5 if dir_sign < 0 else 0.0), 1.0) * 6.0
		var i: int = int(u)
		var a0: Vector2 = hex[i].lerp(hex[i + 1], u - i)
		var a1: Vector2 = hex[i].lerp(hex[i + 1], minf(1.0, u - i + .35))
		draw_line(a0, a1, Color(ACCENT.lerp(Color.WHITE, .5), (.5 + .5 * held) * a), 2.0, true)
		draw_circle(a0, 1.6, Color(1, 1, 1, .9 * held * a))
	if flash > 0.0:
		var inner := ngon(6, r * (1.0 - .35 * (1.0 - flash)), rot, q)
		inner.append(inner[0])
		draw_polyline(inner, Color(ACCENT, .7 * flash * a), 1.5, true)


const ArtCanvas = preload("res://scripts/art_canvas.gd")
const STRIKE_CAP: Array[int] = [90, 60, 36]  # strikes kept on screen, per governor level
const ART_REFRESH: Array[int] = [3, 4, 6]  # positions update every frame; animated interiors reuse their drawing briefly
var art_layer: Node2D
var art_canvases: Dictionary = {}  # enemy id -> canvas
var art_pool: Array[Node2D] = []
var art_known: Dictionary = {}  # art key -> whether any drawing exists for it
var draw_frame: int = 0

func art_canvas_for(e: Dictionary, key: String) -> Node2D:
	# Only for keys known to draw, on the plain battlefield (no transition or miniature transform).
	if art_layer == null or not bool(art_known.get(key, false)) or not scene_transform.is_equal_approx(Transform2D.IDENTITY):
		return null
	var id: int = int(e.id)
	if art_canvases.has(id):
		return art_canvases[id]
	if art_pool.is_empty():
		return null
	var canvas: Node2D = art_pool.pop_back()
	canvas.drawn_frame = -100
	art_canvases[id] = canvas
	return canvas

func tend_art_canvases() -> void:
	# Outside drawing: recycle canvases whose threat was not drawn last frame, keep spares ready.
	for id in art_canvases.keys():
		var canvas: Node2D = art_canvases[id]
		if int(canvas.used_frame) < draw_frame or sim == null or sim.find_enemy(int(id)).is_empty():
			canvas.visible = false
			canvas.e = {}
			art_canvases.erase(id)
			art_pool.append(canvas)
	while art_layer != null and art_pool.size() < 12 and art_canvases.size() + art_pool.size() < 600:
		var fresh: Node2D = ArtCanvas.new()
		fresh.visible = false
		art_layer.add_child(fresh)
		art_pool.append(fresh)

# The monster art draws through these (an ArtCanvas turns them into one triangle array); drawn
# straight on the field they are the plain canvas calls.
func fill_circle(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c, r, color)

func fill_poly(shape, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(shape), color)

func poly_line(points, color: Color, width: float = 1.0, antialiased: bool = false) -> void:
	draw_polyline(PackedVector2Array(points), color, width, antialiased)

func arc_line(c: Vector2, r: float, from: float, to: float, segments: int, color: Color, width: float = 1.0, antialiased: bool = false) -> void:
	draw_arc(c, r, from, to, segments, color, width, antialiased)

func art_line(a: Vector2, b: Vector2, color: Color, width: float = 1.0, antialiased: bool = false) -> void:
	draw_line(a, b, color, width, antialiased)

func arch_body(e: Dictionary, p: Vector2, size: float, heading: float, spin: float, fill: Color, along: float, across: float, flash: float, mat: String, quiet: bool) -> void:
	# Every named threat has its own drawing (monster_art.gd); archetype cues go on top.
	var arch: String = str(e.get("arch", "swarm"))
	var launch_open: float = clampf(1.0 - float(e.get("launch_t", 3.0)), 0.0, 1.0) if arch == "mother" and int(e.get("launched", 0)) < sim.MOTHER_LAUNCHES else 0.0
	var key: String = str(e.get("art", ""))
	# Keep each named threat's silhouette under load. The frame governor already reduces
	# art refresh frequency and transient effects without substituting generic geometry.
	if key != "":
		var head_dir := Vector2.from_angle(heading)
		if arch == "dart":
			stroke(p - head_dir * size * .6, p - head_dir * size * 5.5, Color(INK, .3 * fill.a))
		# Hit: a small nudge back along its path (the pose itself only swells, see enemy());
		# newborn threats stay stretched by their entry speed.
		var kick: float = flash * flash
		var q: Vector2 = p - head_dir * size * .06 * kick
		var axis := Transform2D(heading, Vector2.ZERO)
		var squash: Transform2D = axis * Transform2D.IDENTITY.scaled(Vector2(along, across)) * axis.affine_inverse()
		var drawn: bool = false
		var canvas: Node2D = art_canvas_for(e, key)
		if canvas != null:
			# The art lives on its own canvas item: move, squash and turn it every frame, and
			# re-record the drawing as often as the frame governor allows.
			drawn = true
			canvas.visible = true
			canvas.used_frame = draw_frame
			# A hit flash re-records every frame only while the field is light; under load a fresh
			# blow still shows within two frames and the fade follows the governor's cadence.
			var age: int = draw_frame - int(canvas.drawn_frame)
			var due: bool = age >= ART_REFRESH[perf_level] or canvas.key != key
			if not due and (flash > 0.0 or float(canvas.flash) > 0.0):
				due = flash > float(canvas.flash) + 0.2 and (perf_level == 0 or age >= 2)
			if due:
				canvas.key = key
				canvas.e = e
				canvas.size = size
				canvas.heading = heading
				canvas.spin = spin
				canvas.alpha = fill.a
				canvas.flash = flash
				canvas.open = launch_open
				canvas.clock = clock
				canvas.drawn_frame = draw_frame
				canvas.queue_redraw()
			canvas.transform = Transform2D(0.0, q) * squash * Transform2D(spin - float(canvas.spin), Vector2.ZERO)
		else:
			draw_set_transform_matrix(Transform2D(0.0, q) * squash * Transform2D(0.0, -p))
			drawn = MonsterArtV3.draw(self, key, e, p, size, heading, spin, fill.a, flash, launch_open) or MonsterArtFine.draw(self, key, e, p, size, heading, spin, fill.a, flash, launch_open) or MonsterArt.draw(self, key, e, p, size, heading, spin, fill.a, flash, launch_open)
			draw_set_transform_matrix(Transform2D.IDENTITY)
			art_known[key] = drawn
		if drawn:
			if arch == "shielded":
				shield_bubble(e, q, size, flash, fill.a)
			if flash > 0.0:
				hit_burst(e, q, size, flash, fill.a)
			return
	# Fallback: one silhouette family per archetype, dressed in the chapter's material.
	var edge := Color(INK, fill.a)
	var dir := Vector2.from_angle(heading)
	var nrm: Vector2 = dir.orthogonal()
	if mat == "energy" and not quiet and arch != "swarm":
		# Stars, plasma and galaxies burn: a thin amber corona around the body.
		ring(p, size * 1.55, Color(ACCENT, .35 * fill.a), 1.0)
	var hollow: bool = mat == "exotic"
	match arch:
		"dart":
			# A thin chevron down its curving path, trailing a long speed line.
			var tip: Vector2 = p + dir * size * 1.7
			var dart := PackedVector2Array([tip, p - dir * size * .8 + nrm * size * .72, p - dir * size * .3, p - dir * size * .8 - nrm * size * .72])
			bpoly(dart, Color(BG, fill.a) if hollow else fill)
			if hollow:
				dart.append(dart[0])
				bline(dart, edge, 1.2)
			stroke(p - dir * size * .5, p - dir * size * 7.0, Color(fill if not hollow else INK, .4 * fill.a))
			stroke(p - dir * size * .5, p - dir * size * 3.0, Color(ACCENT, .55 * fill.a))
			bcircle(tip, 1.8, Color(ACCENT, fill.a))
		"armored":
			# A faceted dark gem: crisp rim, inner facets, a pulsing amber core, and six
			# separate armour plates with rivets that fall away as it loses health.
			var sides: int = 6 if mat == "metal" else 7
			var rot: float = spin * .35
			var rim := PackedVector2Array()
			for j in range(sides):
				var jitter: float = 1.0 + (.09 * sin(j * 2.7 + float(e.seed)) if mat == "rock" else 0.0)
				rim.append(p + Vector2.from_angle(rot + j * TAU / sides) * size * jitter)
			bpoly(rim, Color(DEEP, fill.a))
			var outline := rim.duplicate()
			outline.append(rim[0])
			bline(outline, Color(edge if mat != "rock" else GREY, fill.a), 1.6)
			for j in range(0, sides, 2):
				stroke(p, rim[j], Color(edge, .28 * fill.a))
			match mat:
				"rock":
					stroke(rim[1].lerp(p, .2), p + (rim[3] - p) * .35, Color(GREY, .5 * fill.a))
				"metal":
					shape(p, size * .62, sides, rot, Color(0, 0, 0, 0), Color(edge, .35 * fill.a), 1.0)
				"energy":
					ring(p, size * .62, Color(ACCENT, .45 * fill.a), 1.0)
				_:
					shape(p, size * .82, sides, -rot, Color(0, 0, 0, 0), Color(INK, .5 * fill.a), 1.0)
			var pulse: float = .55 + .45 * sin(clock * 3.0 + float(e.seed))
			bcircle(p, size * .16 * (1.0 + flash * .5), Color(ACCENT.lerp(Color.WHITE, flash), (.5 + .5 * pulse) * fill.a))
			var health: float = float(e.members) / maxf(1.0, float(e.initial_members)) if int(e.initial_members) > 1 else float(e.hp) / maxf(1.0, float(e.unit_hp))
			var plates: int = ceili(6.0 * clampf(health, 0.0, 1.0))
			for j in range(plates):
				var mid: float = rot + j * TAU / 6 + TAU / 12
				var span: float = TAU / 6 * .32
				var r0: float = size * 1.22
				var r1: float = size * 1.42
				var plate := PackedVector2Array([p + Vector2.from_angle(mid - span) * r0, p + Vector2.from_angle(mid - span * .8) * r1,
					p + Vector2.from_angle(mid + span * .8) * r1, p + Vector2.from_angle(mid + span) * r0])
				bpoly(plate, Color(DEEP, fill.a))
				plate.append(plate[0])
				bline(plate, Color(edge, .85 * fill.a), 1.1)
				bcircle(p + Vector2.from_angle(mid) * size * 1.32, 1.3, Color(ACCENT, .8 * fill.a))
		"splitter":
			# Three dark shards held together by glowing amber seams.
			var seam: float = .6 + .35 * sin(clock * 6.0 + float(e.seed))
			for j in range(3):
				var a: float = spin * .6 + j * TAU / 3
				var c: Vector2 = p + Vector2.from_angle(a) * size * .45
				var shard := PackedVector2Array()
				for k in range(5):
					shard.append(c + Vector2.from_angle(a + spin * .2 + k * TAU / 5) * size * (.5 if k % 2 == 0 else .38))
				bpoly(shard, Color(DEEP, fill.a))
				shard.append(shard[0])
				bline(shard, Color(edge if mat != "rock" else GREY, fill.a), 1.2)
			for j in range(3):
				var a: float = spin * .6 + j * TAU / 3 + PI / 3
				stroke(p, p + Vector2.from_angle(a) * size * .9, Color(ACCENT, seam * fill.a))
			bcircle(p, 2.0, Color(ACCENT, seam * fill.a))
		"shielded":
			if hollow:
				shape(p, size * .85, 5, spin, Color(BG, fill.a), edge, 1.2)
			else:
				shape_squash(p, size * .85, 3 if mat == "metal" else 5, heading if mat == "metal" else spin, fill, along, across, heading)
			var held: float = float(e.get("shield", 0.0)) / maxf(1.0, float(e.get("shield_max", 1.0)))
			if held > 0.0:
				var hex := ngon(6, size * 1.8 * (1.0 + flash * .1), clock * .8, p)
				hex.append(hex[0])
				bline(hex, Color(ACCENT.lerp(Color.WHITE, flash), (.35 + .6 * held) * fill.a), 1.2 + 1.4 * held)
				var inner := ngon(6, size * 1.45, -clock * .5, p)
				inner.append(inner[0])
				bline(inner, Color(ACCENT, .25 * held * fill.a), 1.0)
		"mother":
			# A slim dark carrier: keel, ribs, twin engines, running lights, and a hangar
			# that only glows as it opens to launch.
			var hull := PackedVector2Array([p + dir * size * 1.5, p + dir * size * .9 + nrm * size * .42, p + dir * size * .1 + nrm * size * .62,
				p - dir * size * 1.1 + nrm * size * .55, p - dir * size * 1.3 + nrm * size * .25, p - dir * size * 1.3 - nrm * size * .25,
				p - dir * size * 1.1 - nrm * size * .55, p + dir * size * .1 - nrm * size * .62, p + dir * size * .9 - nrm * size * .42])
			bpoly(hull, Color(DEEP, fill.a))
			var outline := hull.duplicate()
			outline.append(hull[0])
			bline(outline, Color(edge, fill.a), 1.4)
			stroke(p + dir * size * 1.35, p - dir * size * 1.2, Color(edge, .35 * fill.a))
			for j in range(4):
				var x: float = .7 - j * .45
				stroke(p + dir * size * x + nrm * size * .45, p + dir * size * x - nrm * size * .45, Color(edge, .22 * fill.a))
			var open: float = clampf(1.0 - float(e.get("launch_t", 3.0)), 0.0, 1.0) if int(e.get("launched", 0)) < sim.MOTHER_LAUNCHES else 0.0
			var bay := PackedVector2Array([p - dir * size * .15 + nrm * size * .26, p - dir * size * .85 + nrm * size * .26,
				p - dir * size * .85 - nrm * size * .26, p - dir * size * .15 - nrm * size * .26])
			if open > 0.0:
				bpoly(bay, Color(ACCENT, open * .55 * fill.a))
			bay.append(bay[0])
			bline(bay, Color(ACCENT if open > 0.0 else edge, (.5 + .5 * open) * fill.a), 1.0)
			for side in [1.0, -1.0]:
				var engine: Vector2 = p - dir * size * 1.3 + nrm * size * .16 * side
				bcircle(engine, 1.8, Color(ACCENT, fill.a))
				stroke(engine, engine - dir * size * (.35 + .15 * sin(clock * 20.0 + side)), Color(ACCENT, .5 * fill.a))
			for j in range(5):
				var lit: bool = int(clock * 4.0) % 5 == j
				var x: float = 1.0 - j * .48
				var w: float = .48 if j < 2 else .58
				bcircle(p + dir * size * x + nrm * size * w, 1.2, Color(ACCENT if lit else DIM, fill.a))
				bcircle(p + dir * size * x - nrm * size * w, 1.2, Color(ACCENT if lit else DIM, fill.a))
		_:
			# Swarm: rock chips, metal darts, star sparks or exotic rings.
			match mat:
				"metal":
					shape_squash(p, size, 3, heading, fill, along, across, heading)
				"energy":
					shape_squash(p, size * .75, 4, spin, fill, along, across, heading)
					if not quiet:
						for j in range(4):
							var a: float = spin + j * PI * .5 + PI * .25
							stroke(p + Vector2.from_angle(a) * size * .6, p + Vector2.from_angle(a) * size * 1.35, Color(ACCENT, .7 * fill.a))
				"exotic":
					ring(p, size * .95, Color(INK, .9 * fill.a), 1.2)
					bcircle(p, size * .3, Color(ACCENT, fill.a))
				_:
					shape_squash(p, size, 4 if int(e.seed) % 2 == 0 else 5, spin, fill, along, across, heading)

# ---- Clarity: the tide (TODO 382) ----
# Past CLARITY_AT threats, plain threats are not drawn one by one: those sharing a TIDE_CELL merge
# into one clump (a body and up to six satellites, sized by how many it holds), grey and faint far
# out, white as it nears the core, an amber edge once it is about to land. What matters (elites,
# the peaks, the colossus, specials, the threat picked or hovered) stays drawn in full on top.
var clarity: bool = true
const CLARITY_AT := 40
var tide_at: Dictionary = {}  # cell -> where its clump is drawn (smoothed)
const TIDE_CELL := 34.0

# The tide breaking (TODO 382): each kill bursts into shards; kills in the same frame go off one
# after another (TIDE_CHAIN_STEP apart), a gold spark running from one to the next like popcorn.
# A whole group wiped out (CLEAR_GAP apart) or a crowded wave swept clean: a breath of stopped time, a white
# flash, a heavy blow (big_clear).
const TIDE_CHAIN := 5       # bursts a frame
const TIDE_CHAIN_STEP := .04
const TIDE_CELL_GAP := .2  # a clump of the tide crumbles at most this often
const CLEAR_GAP := 8.0  # real seconds: rare enough to stay a treat
signal cleared(final: bool)
var chain_n: int = 0
var chain_last: Vector2 = Vector2.ZERO
var burst_cells: Dictionary = {}
var crowd_mode: String = ""
var clear_cd: float = 0.0
var clear_flash: float = 0.0
var hitstop_request: float = 0.0
var wave_crowded: bool = false

# The bursts keep their own list (not the shared feedback budget, which a late field fills).
const TBURST_CAP := 40
var tbursts: Array[Dictionary] = []
var burst_vignette: float = 0.0

func tide_burst(point: Vector2, _index: int, members: int, whole: bool = false, ship: bool = false) -> void:
	if chain_n >= TIDE_CHAIN and not whole:
		return
	if tbursts.size() >= TBURST_CAP:
		var drop: int = 0
		while drop < tbursts.size() and bool(tbursts[drop].whole):
			drop += 1
		if drop >= tbursts.size():
			return
		tbursts.remove_at(drop)
	var size: float = (10.0 + minf(6.0, log(maxf(1.0, float(members))) * .6)) * (3.3 if whole else 1.0)
	# A crowded sky of bursts sheds pieces: each new one carries fewer.
	var pieces: int = 90 if whole else (36 if tbursts.size() < 16 else 16)
	var fx: Dictionary = {"pos": point, "size": size, "age": 0.0 if whole else -TIDE_CHAIN_STEP * chain_n, "dur": 1.0 if whole else .45, "n": pieces, "whole": whole, "seed": int(point.x * 17 + point.y * 23), "ship": ship}
	if chain_n > 0 and not whole:
		fx["from"] = chain_last
	tbursts.append(fx)
	chain_last = point
	chain_n += 1

func tide_crumb(point: Vector2, ship: bool) -> void:
	# A hit on the tide: a white flash and a few crumbs knocked off (the gold burst is for a clump
	# wiped out). Shares the burst list and its cap.
	if tbursts.size() >= TBURST_CAP:
		return
	tbursts.append({"pos": point, "size": 9.0, "age": 0.0, "dur": .32, "n": 5, "whole": false, "crumb": true, "seed": int(point.x * 31 + point.y * 7), "ship": ship})

func age_tbursts(delta: float) -> void:
	for i in range(tbursts.size() - 1, -1, -1):
		tbursts[i].age = float(tbursts[i].age) + delta
		if float(tbursts[i].age) >= float(tbursts[i].dur):
			tbursts.remove_at(i)

func draw_tbursts() -> void:
	# Gold, the colour of the player's own fire. Eight white rays round a round core; a brief
	# see-through white-gold disc (whole groups only); a thick gold ring with a slower, softer one
	# behind it; and the clump itself crushed: many small squares and triangles (the tide's own
	# shapes) thrown away from the core on short streaks, spinning down, over a settling grey dust.
	var core_at: Vector2 = sim.defense_position()
	for fx in tbursts:
		var t: float = float(fx.age) / float(fx.dur)
		if t < 0.0:
			continue
		var p: Vector2 = fx.pos
		var r: float = float(fx.size)
		var sd: int = int(fx.seed)
		var whole: bool = bool(fx.whole)
		var away: Vector2 = (p - core_at).normalized() if p.distance_to(core_at) > 1.0 else Vector2.UP
		if bool(fx.get("crumb", false)):
			# White flash, then crumbs falling away from the core side, grey as they go.
			if t < .3:
				bcircle(p, r * (.6 + .5 * t / .3), Color(1, 1, 1, .85 * (1.0 - t / .3)))
			for j in range(int(fx.n)):
				var h: int = (sd + j * 3571) % 887
				var dir: Vector2 = (Vector2.from_angle(float(h) * .53) + away * .6).normalized()
				var q: Vector2 = p + dir * r * (.4 + (1.4 + float(h % 7) * .15) * (1.0 - pow(1.0 - t, 2.5)))
				shape(q, 1.4 + float(h % 3) * .5, 4 if not bool(fx.ship) else 3, float(h) + t * 7.0, Color(Color.WHITE.lerp(GREY, t), 1.0 - t))
			continue
		if fx.has("from") and t < .25:
			var k: float = t / .25
			var a0: Vector2 = fx.from
			stroke(a0.lerp(p, minf(1.0, k * 1.4)), a0.lerp(p, minf(1.0, k * 1.4 + .3)), Color(ACCENT.lerp(Color.WHITE, .3), .95 * (1.0 - k)), 2.2)
		# Rays and core.
		if t < .1:
			var k1: float = t / .1
			var ray: float = r * (1.1 + 1.3 * k1)
			for j in range(8):
				var d: Vector2 = Vector2.from_angle(j * PI / 4.0 + sd * .2)
				stroke(p + d * r * .3, p + d * ray, Color(1, 1, 1, 1.0 - k1 * .6), 2.0 if j % 2 == 0 else 1.2)
			bcircle(p, r * .4, Color(1, 1, 1, 1.0 - k1 * .5))
		# The disc: whole groups only, see-through, a hot centre, gone by a tenth.
		if whole and t > .02 and t < .15:
			var k2: float = (t - .02) / .13
			var hold: float = 1.0 - maxf(0.0, k2 - .4) / .6
			bcircle(p, r * (1.0 - .2 * k2), Color(ACCENT.lerp(Color.WHITE, .3), .6 * hold))
			bcircle(p, r * .5, Color(Color.WHITE.lerp(ACCENT, k2 * .6), hold))
		# A breath of dark under the burst: the spot stands out from the field round it.
		if whole and t > .06 and t < .55:
			var kd: float = (t - .06) / .49
			bcircle(p, r * 3.4, Color(BG, .42 * sin(kd * PI)))
		# Rings: a thick bright one, then a slower, wider, softer one.
		if whole and t < .15:
			burst_vignette = maxf(burst_vignette, 1.0 - t / .15)
		if whole and t > .03 and t < .28:
			# The signal nothing else on the field has: a bright white shock ring racing out.
			var kw: float = (t - .03) / .25
			var wr: float = r * (.8 + 2.6 * (1.0 - pow(1.0 - kw, 2.0)))
			ring(p, wr, Color(1, 1, 1, .35 * (1.0 - kw)), 9.0 * (1.0 - kw) + 2.0)
			ring(p, wr, Color(1, 1, 1, 1.0 - kw), 4.5 * (1.0 - kw) + 1.5)
		if whole:
			# A shock band with a bright leading edge (twice the body), the ground inside swept dark.
			for layer in range(2):
				var lag: float = .05 + layer * .1
				var ring_t: float = clampf((t - lag) / (.55 + layer * .15), 0.0, 1.0)
				if ring_t > 0.0 and ring_t < 1.0:
					var er: float = 1.0 - pow(1.0 - ring_t, 2.4)
					var rr: float = r * (.9 + (1.4 + layer * .5) * er)
					var a_l: float = (1.0 - ring_t * .7) * (1.0 if layer == 0 else .4)
					if layer == 0:
						bcircle(p, rr - r * .1, Color(BG, .38 * (1.0 - ring_t)))
					ring(p, rr - r * .16, Color(ACCENT, a_l * .45), (9.0 if layer == 0 else 6.0) * (1.0 - ring_t * .5))
					ring(p, rr, Color(ACCENT.lerp(Color.WHITE, .45 * (1.0 - ring_t)), a_l), (4.0 if layer == 0 else 2.5) * (1.0 - ring_t * .4) + .8)
		else:
			# Not a full ring (the HUD has rings): four short arcs flung out and thinning.
			var ring_t: float = clampf((t - .04) / .5, 0.0, 1.0)
			if ring_t > 0.0 and ring_t < 1.0:
				var rr: float = r * (.9 + 1.4 * (1.0 - pow(1.0 - ring_t, 2.6)))
				for k in range(4):
					var a0: float = k * PI * .5 + sd * .7
					draw_arc(p, rr, a0, a0 + .85, 6, Color(ACCENT.lerp(Color.WHITE, .3 * (1.0 - ring_t)), 1.0 - ring_t), 4.0 * (1.0 - ring_t) + .8, true)
		# Dust settling where the clump was.
		if t > .15 and t < .75:
			var td: float = (t - .15) / .6
			for j in range(10 if whole else 4):
				var h: int = (sd + j * 4241) % 991
				var q: Vector2 = p + Vector2.from_angle(float(h) * .37) * r * (.2 + float(h % 50) / 50.0 * .9) * (1.0 + .4 * td)
				bcircle(q, 1.1, Color(GREY, .5 * (1.0 - td)))
		# The clump crushed, in three sizes: a few big pieces of its own shape on long streaks,
		# a spray of chips, and a dust of sparks. Angles hashed, so they never line up in a spiral.
		var n: int = int(fx.n)
		var sides: int = 3 if bool(fx.get("ship", false)) else 4
		for j in range(n):
			if t < .05:
				break  # the rays have the first frames to themselves
			var h: int = (sd * 13 + j * 7919 + j * j * 31) % 1009
			var tier: int = 0 if j < n / 10 else (1 if j < n * 4 / 10 else 2)
			var a: float = float(h) * 2.39996
			var dir: Vector2 = (Vector2.from_angle(a) + away * .2).normalized()
			var speed: float = [1.25, .95, .7][tier] * (.7 + float(h % 41) / 41.0 * .6)
			var life: float = [.65, .45, .35][tier] * (.8 + float(h % 17) / 17.0 * .4)
			var tj: float = clampf((t - .05) / life, 0.0, 1.0)
			if tj >= 1.0:
				continue
			var out: float = 1.0 - pow(1.0 - tj, 3.2)
			var q: Vector2 = p + dir * r * (.25 + 2.6 * speed * out)
			var fj: float = pow(1.0 - tj, 1.2)
			var col: Color = Color.WHITE.lerp(ACCENT, minf(1.0, tj * 3.0))
			match tier:
				0:
					stroke(q - dir * r * 1.2 * (1.0 - tj * .6), q, Color(ACCENT, .7 * fj), 2.0)
					shape(q, r * .16 + 1.5, sides, a + (1.0 - pow(1.0 - tj, 2.0)) * 6.0, Color(col, fj))
				1:
					stroke(q - dir * r * .4 * (1.0 - tj), q, Color(ACCENT, .4 * fj), 1.0)
					shape(q, r * .07 + 1.0, sides if j % 3 else 7 - sides, a + tj * 9.0, Color(col, fj))
				_:
					bcircle(q, 1.0, Color(col, .8 * fj))
		# Afterglow.
		if t > .3:
			var ta: float = (t - .3) / .7
			ring(p, r * (2.0 + .3 * ta), Color(ACCENT, .28 * (1.0 - ta)), 1.6)

func big_clear(final: bool) -> void:
	if reduced_effects:
		cleared.emit(final)
		return
	clear_cd = CLEAR_GAP
	hitstop_request = maxf(hitstop_request, .12 if final else .07)
	clear_flash = maxf(clear_flash, .32 if final else .2)
	trauma = maxf(trauma, .45 if final else .3)
	punch = maxf(punch, .7 if final else .5)
	add_wave(sim.defense_position(), 34.0 if final else 20.0, 1.4)
	cleared.emit(final)

# The tide line (TODO 382, B): how close this wave's plain threats came to the core, a dashed
# ring; the last wave's as a fainter ring. A stronger defense holds the tide further out, and the
# player sees it wave by wave, with no numbers. Space chapters only (the city's core is on the ground).
var reach_now: float = INF
var reach_prev: float = -1.0
var reach_key: int = -1
var reach_drawn: float = -1.0
var reach_dt: float = 1.0 / 60.0

func track_reach() -> void:
	var key: int = sim.stage * 100 + sim.wave
	if key != reach_key:
		if reach_key >= 0 and reach_now < INF:
			reach_prev = reach_now
		if reach_key < 0 or sim.stage * 100 != reach_key / 100 * 100:
			reach_prev = -1.0  # a new chapter starts its own record
		reach_key = key
		reach_now = INF
		reach_drawn = -1.0
	if sim.mode != "wave":
		return
	var center: Vector2 = sim.defense_position()
	for e in sim.enemies:
		if bool(e.dead) or bool(e.boss) or e.has("peak") or e.has("escort") or float(e.age) < .45:
			continue
		reach_now = minf(reach_now, Vector2(e.pos).distance_to(center))

func draw_reach(delta: float) -> void:
	if reach_now == INF:
		return
	var center: Vector2 = sim.defense_position()
	var floor_r: float = core_outer + 6.0
	var target: float = maxf(floor_r, reach_now)
	reach_drawn = target if reach_drawn < 0.0 else lerpf(reach_drawn, target, 1.0 - exp(-delta * 6.0))
	if reach_prev > 0.0 and absf(reach_prev - reach_drawn) > 6.0:
		dashed_ring(center, maxf(floor_r, reach_prev), Color(DIM, .32), 1.0, 0.0)
	var hot: float = smoothstep(floor_r + 80.0, floor_r, reach_drawn)  # the tide at the door: amber
	dashed_ring(center, reach_drawn, Color(INK.lerp(ACCENT, hot), .3 + .4 * hot), 1.4, clock * .05)

func dashed_ring(center: Vector2, radius: float, color: Color, width: float, turn: float) -> void:
	var dashes: int = clampi(int(radius * TAU / 14.0), 24, 160)
	for j in range(dashes):
		var a0: float = turn + j * TAU / dashes
		draw_arc(center, radius, a0, a0 + TAU / dashes * .5, 3, color, width, true)

func tide_member(e: Dictionary) -> bool:
	if bool(e.dead) or bool(e.boss) or bool(e.get("elite", false)) or e.has("peak") or e.has("special"):
		return false
	if e.has("escort") or e.has("siege_boss") or bool(e.get("fragment", false)):
		return false
	if int(e.id) == sim.priority_id or int(e.id) == intro_id:
		return false
	return float(e.age) > .45  # the warp-in plays in full first

func tide_add(tide: Dictionary, e: Dictionary) -> void:
	var ratio: float = clampf((float(e.age) + render_lead * sim.enemy_rate(e)) / float(e.lifetime), 0.0, 1.0)
	var p: Vector2 = sim.enemy_point(e, ratio) if not sim.paused else Vector2(e.pos)
	if hover.distance_to(p) < float(e.radius) + 13.0:
		enemy(e)  # the one under the cursor shows itself
		return
	# A threat keeps its clump until it is well past it (no flicking between clumps at a border).
	var cell: Vector2i = e.get("tc", Vector2i(-9999, -9999))
	if p.distance_to((Vector2(cell) + Vector2(.5, .5)) * TIDE_CELL) > TIDE_CELL * 1.05:
		cell = Vector2i(floori(p.x / TIDE_CELL), floori(p.y / TIDE_CELL))
		e["tc"] = cell
	var c: Array = tide.get(cell, [])
	if c.is_empty():
		c = [Vector2.ZERO, 0, 0.0, 0.0, str(e.kind).contains("ship"), int(e.seed)]
		tide[cell] = c
	c[0] = Vector2(c[0]) + p
	c[1] = int(c[1]) + 1
	c[2] = maxf(float(c[2]), ratio)
	c[3] = maxf(float(c[3]), clampf(float(e.get("flash", 0.0)) / .12, 0.0, 1.0))

func draw_tide(tide: Dictionary) -> void:
	var follow: float = 1.0 - exp(-reach_dt * 9.0)
	var kept: Dictionary = {}
	for cell in tide:
		var c: Array = tide[cell]
		var n: int = int(c[1])
		var p: Vector2 = Vector2(c[0]) / n
		# A clump glides to where its threats are: members coming and going never make it jump.
		if tide_at.has(cell):
			p = Vector2(tide_at[cell]).lerp(p, follow)
		kept[cell] = p
		var near: float = float(c[2])
		var flash: float = float(c[3])
		var ship: bool = bool(c[4])
		var seed_v: int = int(c[5])
		# Far: a dim grey mark; the last stretch to the core: full white.
		var k: float = smoothstep(.45, .9, near)
		var col: Color = DIM.lerp(INK, k)
		col.a = lerpf(.5, 1.0, k)
		var body: float = minf(13.0, 4.2 + 2.0 * sqrt(float(n)))
		var spin: float = clock * .5 + seed_v
		shape(p, body, 3 if ship else 4, spin, col)
		var sats: int = mini(n - 1, 6)
		for j in range(sats):
			var a: float = j * TAU / maxf(1.0, float(sats)) + clock * .7 + seed_v
			var q: Vector2 = p + Vector2.from_angle(a) * (body + 3.0 + 1.5 * sin(clock * 2.0 + j))
			shape(q, 1.9 + .25 * sqrt(float(n)), 3 if ship else 4, a, Color(col, col.a * .8))
		if flash > .05:
			ring(p, body + 2.5, Color(1, 1, 1, .8 * flash), 1.4)  # hit: a white rim, the clump holds still
		if near > .82:
			var hot: float = smoothstep(.82, .97, near)
			var a0: float = clock * 2.4 + seed_v
			arc_segments(p, body + 7.0, a0, a0 + 2.2, Color(ACCENT, .9 * hot))
			arc_segments(p, body + 7.0, a0 + PI, a0 + PI + 2.2, Color(ACCENT, .9 * hot))
	tide_at = kept

func enemy(e: Dictionary) -> void:
	var lead_ratio: float = clampf((float(e.age) + render_lead * sim.enemy_rate(e)) / float(e.lifetime), 0.0, 1.0)
	var p: Vector2 = sim.enemy_point(e, lead_ratio) if not sim.paused and sim.mode != "failed" else Vector2(e.pos)
	var radius: float = float(e.radius)
	var boss: bool = bool(e.boss)
	var focused: bool = int(e.id) == sim.priority_id or hover.distance_to(p) < radius + 13
	var dense: bool = sim.enemies.size() > 70
	var arch_name: String = str(e.get("arch", "swarm"))
	if dense and not boss and not focused and arch_name == "swarm":
		radius *= .75
	var flash: float = clampf(float(e.get("flash", 0)) / .12, 0, 1)
	if e.has("escort"):
		draw_escort(e, p, flash)
		return
	var appear: float = pop(float(e.age)) if not boss else 1.0
	var danger: float = float(e.age) / float(e.lifetime)
	var heading: float = (Vector2(e.end) - Vector2(e.start)).angle()
	if str(e.get("arch", "")) == "dart" and lead_ratio < .995:
		# Darts face along their curve, not the straight line.
		heading = (sim.enemy_point(e, minf(1.0, lead_ratio + .01)) - p).angle()
	var trail: Vector2 = -Vector2(cos(heading), sin(heading))
	if not boss:
		if batching:
			trail_lines.append(p)
			trail_lines.append(p + trail * radius * 2.6)
		else:
			draw_line(p, p + trail * radius * 2.6, Color(GREY, .14), maxf(1.0, radius * .35), true)
	var string_u: float = float(sim.ult.age) if not sim.ult.is_empty() and str(sim.ult.kind) == "strings" else -1.0
	if string_u >= 0.0 and ultimate_art.string_level(string_u) > .02 and not boss:
		# Under the doomsday weapon a threat shows what it is made of: a ringing string.
		var level: float = ultimate_art.string_level(string_u)
		if level < .98:
			shape(p, radius * .78 * (1.0 - level), 3 if str(e.kind).contains("ship") else 4, heading, Color(INK, 1.0 - level))
		ultimate_art.draw_string_threat(self, p, radius, int(e.seed), string_u, int(e.members))
	elif boss:
		boss_shape(p, radius * (1 + flash * .04), str(e.kind), flash, true)
		if sim.CityBoss.available(e): draw_city_rift(e, p)
	elif e.has("vanguard"):
		# The vanguard (TODO 379): the chapter's colossus, smaller, its life on a ring round it.
		boss_shape(p, radius * (1 + flash * .04), str(e.vanguard), flash)
		var life: float = clampf(float(e.hp) / maxf(1.0, float(e.get("van_max", e.hp))), 0.0, 1.0)
		draw_arc(p, radius * 1.45 + 8.0, 0.0, TAU, 64, Color(DIM, .5), 2.0, true)
		draw_arc(p, radius * 1.45 + 8.0, -PI * .5, -PI * .5 + TAU * life, 64, Color(ACCENT, .95), 3.0, true)
	elif bool(e.get("fragment", false)):
		# A small body thrown off by the droplet: a tumbling shard with a hot edge.
		var spin_f: float = clock * (2.0 + float(int(e.seed) % 5)) + int(e.seed)
		var shard := PackedVector2Array()
		for j in range(4):
			var a: float = spin_f + j * TAU / 4 + (.5 if j % 2 else 0.0)
			shard.append(p + Vector2.from_angle(a) * radius * (1.0 if j % 2 == 0 else .45))
		var shard_motion: Vector2 = Vector2(e.end) - Vector2(e.start)
		var shard_dk: float = doppler_k()
		if shard_dk > .01:
			doppler_ghosts(p, radius, shard_motion, shard_dk)
		bpoly(shard, doppler_tint(GREY.lerp(Color.WHITE, flash), p, shard_motion, shard_dk))
		shard.append(shard[0])
		bline(shard, Color(INK, .9), 1.0)
		if float(e.age) < .6:
			stroke(p, p - (Vector2(e.end) - Vector2(e.start)).normalized() * radius * 3.0 * (1.0 - float(e.age) / .6), Color(1, 1, 1, .6))
	elif e.has("special"):
		LateArt.threat(self, e, p, radius, flash)
		if int(e.id) == intro_id and intro_t > 0.0:
			var k: float = fposmod(clock * 1.6, 1.0)
			ring(p, radius * (2.0 + k * 1.6), Color(LateArt.HOSTILE_HOT, (1.0 - k) * .9 * minf(1.0, intro_t)), 1.5)
			ink(str(e.get("title", "")), p + Vector2(-20, -radius * 2.2 - 6), Color(LateArt.HOSTILE_HOT, minf(1.0, intro_t)), 12)
	else:
		var size: float = radius * .78 * appear * (1 + flash * .08)
		var spin: float = clock * (.6 + float(int(e.seed) % 7) * .15) + int(e.seed)
		var ship: bool = str(e.kind).contains("ship")
		var mat: String = str(e.get("mat", "metal" if ship else "rock"))
		var fill: Color = MAT_FILL.get(mat, GREY).lerp(Color.WHITE, flash)
		var dk: float = doppler_k()
		var motion: Vector2 = Vector2(e.end) - Vector2(e.start)
		if dk > 0.01:
			fill = doppler_tint(fill, p, motion, dk)
			# Light lag: a blue image runs ahead and a red one trails behind.
			var dir: Vector2 = motion.normalized()
			var lag: float = radius * (.5 + 1.8 * dk)
			shape_squash(p + dir * lag, size * .9, 3 if ship else 4, heading if ship else spin, Color(BLUE_SHIFT, .45 * dk), 1.4, .8, heading)
			shape_squash(p - dir * lag, size * .9, 3 if ship else 4, heading if ship else spin, Color(RED_SHIFT, .45 * dk), 1.4, .8, heading)
		# Threats materialise at the screen edge: they fade up behind their warp-in streak.
		fill.a *= smoothstep(0.0, 1.0, float(e.age) / .45)
		if dense and not focused:
			fill.a = clampf(.5 + danger * .5 + flash, .5, 1)
		var young: float = clampf(1.0 - float(e.age) / .4, 0, 1)
		# A hit swells the threat a touch and flashes it (no squash: it read as shrinking);
		# newborn threats stay stretched along their entry.
		var along: float = 1.0 + .55 * young
		var across: float = 1.0 - .2 * young
		arch_body(e, p, size * float(ARCH_SIZE.get(arch_name, 1.0)), heading, spin, fill, along, across, flash, mat, dense and not focused)
		if bool(e.elite):
			# Elite: the game's own four-segment reticle in amber, turning and breathing.
			var er: float = size * (1.95 + .08 * sin(clock * 3.0 + int(e.seed)))
			for j in range(4):
				var a0: float = clock * 1.1 + j * PI * .5
				if batching:
					arc_segments(p, er, a0, a0 + .75, Color(ACCENT, .85 * fill.a))
				else:
					draw_arc(p, er, a0, a0 + .75, 8, Color(ACCENT, .85 * fill.a), 1.6, true)
				if not dense:
					bcircle(p + Vector2.from_angle(a0 + .375) * (er + 4.0), 1.2, Color(ACCENT, .7 * fill.a))
		if int(e.id) == intro_id and intro_t > 0.0:
			# First of a new archetype: a pulsing ring and its name.
			var k: float = fposmod(clock * 1.6, 1.0)
			ring(p, size * (2.2 + k * 1.6), Color(ACCENT, (1.0 - k) * .9 * minf(1.0, intro_t)), 1.5)
			ink(str(e.get("title", "")), p + Vector2(-20, -size * 2.6 - 6), Color(ACCENT, minf(1.0, intro_t)), 12)
		if int(e.members) > 1:
			var companions: int = 0 if arch_name != "swarm" else 5 if not dense else 2 if focused or danger > .8 else 0
			for j in range(mini(companions, int(e.members) - 1)):
				var a: float = j * TAU / 5 + clock * .9 + int(e.seed)
				var q: Vector2 = p + Vector2(cos(a), sin(a)) * radius * 1.45 * appear
				shape(q, 2.6 * appear, 3 if ship else 4, a, Color(fill, fill.a * .8))
			if labels_left > 0 or focused:
				ink("×" + sim.Catalog.number(e.members), p + Vector2(-14, radius + 18), DIM, 11)
				labels_left -= 1
	var born: float = float(e.age)
	if not boss and born < .55:
		# Arrival rift: a bright tear across the flight line that seals behind it.
		var rift: float = 1.0 - born / .55
		var across_dir := Vector2(-trail.y, trail.x)
		stroke(p + across_dir * radius * 2.6 * rift, p - across_dir * radius * 2.6 * rift, Color(1, 1, 1, .9 * rift * rift))
		ring(p, radius * (1.2 + (1.0 - rift) * 3.2), Color(INK, .45 * rift))
	if not boss and born < .3:
		# Warp-in: a streak of light behind a threat that just dropped in.
		var fade: float = 1.0 - born / .3
		stroke(p, p + trail * radius * (4.0 + 14.0 * fade), Color(INK, .55 * fade))
	if not boss and born < .35:
		ring(p, radius * (1.0 + born * 5.0), Color(INK, (1 - born / .35) * .6))
	if e.has("burn_t") or e.has("chill") or e.has("frozen_t") or e.has("shock_t") or e.has("volt_t") or e.has("brittle_t"):
		build_fx.draw_marks(e, p, radius)
	if e.has("mark_t"):
		# Death Mark: a turning gold diamond reticle.
		var mr: float = radius * 1.7 + 4.0 * sin(clock * 6.0)
		var spin_m: float = clock * 1.8
		for j in range(4):
			var c4: Vector2 = p + Vector2.from_angle(spin_m + j * PI * .5) * mr
			var c5: Vector2 = p + Vector2.from_angle(spin_m + (j + 1) * PI * .5) * mr
			stroke(c4, c4.lerp(c5, .28), Color(ACCENT, .95), 1.6)
			stroke(c5, c5.lerp(c4, .28), Color(ACCENT, .95), 1.6)
	if e.has("fatigue"):
		# Structural fatigue from the Resonance Breaker: one thin ring per two stacks, cracks past six.
		var stacks: int = int(e.fatigue)
		var beat: float = .5 + .5 * sin(clock * 9.0 + float(e.seed))
		for j in range((stacks + 1) / 2):
			ring(p, radius * (1.2 + j * .22) + beat * 1.5, Color(RESONANCE, .6 + .08 * j), 1.6)
		if stacks >= 6:
			for j in range(stacks - 5):
				var a5: float = float(e.seed) + j * 2.3
				stroke(p + Vector2.from_angle(a5) * radius * .2, p + Vector2.from_angle(a5 + .3) * radius * 1.05, Color(1, 1, 1, .8), 1.1)
	if danger > .7 and not boss:
		if batching:
			arc_segments(p, radius + 8, -PI * .5, -PI * .5 + TAU * danger, Color(ACCENT, .85))
		else:
			draw_arc(p, radius + 8, -PI * .5, -PI * .5 + TAU * danger, 40, Color(ACCENT, .85), 1.5, true)
	if focused:
		var col: Color = INK if int(e.id) == sim.priority_id else GREY
		for j in range(4):
			var a: float = PI * .25 + j * PI * .5
			draw_arc(p, radius + 13, a, a + .45, 8, col, 2, true)
		if not boss and int(e.id) == sim.priority_id and not hover.distance_to(p) < radius + 13:
			ink("HP %s   /   %.1fs" % [sim.Catalog.number(float(e.hp) + (int(e.members) - 1) * float(e.unit_hp)), float(e.lifetime) - float(e.age)], p + Vector2(24, -radius - 16), col, 11)

func inspector() -> void:
	var selected: Dictionary = {}
	var distance: float = INF
	for e in sim.enemies:
		if bool(e.dead):
			continue
		var d: float = hover.distance_to(e.pos)
		if d < distance and d < float(e.radius) + 13:
			selected = e
			distance = d
	if selected.is_empty() or sim.CityBoss.available(selected):
		return
	var p := Vector2(-120 if hover.x > 500 else 865, 35)
	draw_rect(Rect2(p, Vector2(250, 190)), Color("1a1a1a"))
	draw_rect(Rect2(p, Vector2(250, 190)), DARK, false, 1)
	var kind: String = selected.kind
	var boss: bool = selected.boss
	var title: String = TranslationServer.translate(sim.stage_data().boss_title).split(" · ")[0] if boss else TranslationServer.translate("精英单位 · ") + TranslationServer.translate(str(selected.get("title", "重型装甲"))) if selected.elite else TranslationServer.translate(str(selected.title)) if selected.has("title") else TranslationServer.translate("外星舰队集群") if kind == "ship" else TranslationServer.translate("自然威胁集群") if int(selected.members) > 1 else TranslationServer.translate("来袭天体")
	ink(title, p + Vector2(14, 26), INK, 15)
	var icon: Vector2 = p + Vector2(55, 92)
	if boss:
		boss_shape(icon, 34, kind, 0)
	else:
		var key: String = str(selected.get("art", ""))
		var painted: bool = false
		if key != "":
			painted = MonsterArtV3.draw(self, key, selected, icon, 17.0, 0.0, clock * .5, 1.0, 0.0, 0.0) or MonsterArtFine.draw(self, key, selected, icon, 17.0, 0.0, clock * .5, 1.0, 0.0, 0.0) or MonsterArt.draw(self, key, selected, icon, 17.0, 0.0, clock * .5, 1.0, 0.0, 0.0)
		if not painted:
			shape(icon, 30, 3 if kind.contains("ship") else 6, clock * .5, INK if kind.contains("ship") else GREY)
	ink(TranslationServer.translate("成员 ") + sim.Catalog.number(selected.members), p + Vector2(110, 62), GREY, 12)
	ink(TranslationServer.translate("总生命值"), p + Vector2(110, 84), DIM, 11)
	var hp: float = float(selected.hp) + (int(selected.members) - 1) * float(selected.unit_hp)
	ink(sim.Catalog.number(hp), p + Vector2(110, 106), INK, 14)
	var remaining: float = maxf(0, float(selected.lifetime) - float(selected.age))
	ink(TranslationServer.translate("距离撞击：%.1f 秒") % remaining, p + Vector2(14, 146), ACCENT if remaining < 10 else GREY, 12)
	ink(TranslationServer.translate("在途伤害 ") + sim.Catalog.number(selected.reserved), p + Vector2(14, 165), DIM, 11)
	ink(TranslationServer.translate("点击目标 · 设为全体系优先攻击目标") if sim.automation else TranslationServer.translate("点击或长按目标 · 持续发射"), p + Vector2(14, 182), DIM, 11)

# Per-section draw cost (microseconds, accumulated) for performance tests.
var profile: Dictionary = {}

func profile_add(key: String, since: int) -> void:
	profile[key] = int(profile.get(key, 0)) + Time.get_ticks_usec() - since

# The breach rewind (TODO 379), drawn over the field: the world dims, tape bands crawl upward,
# every threat streaks back along its path, a clock face round the core runs its hands backward,
# and at REWIND_SNAP_AT the new crack snaps into the core with a flash.
const REWIND_SNAP_AT := .86

# The nuke (TODO 379): the doors take NUKE_DOORS of the flight, the siren runs while the launcher is
# armed and the warhead is up (nuke_alert, set by main), with the field's edges pulsing red.
const NUKE_DOORS := .26
var nuke_lifted: bool = false
var nuke_alert_on: bool = false
var nuke_alert: float = 0.0

func draw_silo(c: Vector2, u: float) -> void:
	var opened: float = 1.0 - pow(1.0 - clampf(u / NUKE_DOORS, 0.0, 1.0), 3.0)
	var gone: float = clampf((u - 1.05) / .3, 0.0, 1.0)
	var r: float = 30.0
	draw_circle(c, r * (.4 + .6 * opened), Color(0, 0, 0, .95 * (1.0 - gone)))
	draw_arc(c, r + 3.0, 0, TAU, 48, Color(GREY, .8 * (1.0 - gone)), 1.6, true)
	for side in [-1.0, 1.0]:
		var at_side: Vector2 = c + Vector2(side * r * 1.08 * opened, 0)
		var plate := PackedVector2Array()
		for j in range(13):
			var a: float = -PI * .5 + j * PI / 12.0
			plate.append(at_side + Vector2(cos(a) * side, sin(a)) * r)
		draw_colored_polygon(plate, Color(.1, .1, .1, .97 * (1.0 - gone)))
		plate.append(plate[0])
		draw_polyline(plate, Color(GREY, .9 * (1.0 - gone)), 1.4, true)
		for s in range(4):
			var y: float = (s - 1.5) * 12.0
			draw_line(at_side + Vector2(side * 3.0, y - 4.0), at_side + Vector2(side * 11.0, y + 4.0), Color(ACCENT, .85 * (1.0 - gone)), 2.4, true)
	# Smoke boils out of the shaft as the doors part and the warhead lights.
	for j in range(14):
		var born: float = .1 + j * .035
		var age: float = u - born
		if age <= 0.0 or age > 1.4:
			continue
		var q: float = age / 1.4
		var a: float = j * 2.399 + .4
		var p: Vector2 = c + Vector2.from_angle(a) * (16.0 + 70.0 * (1.0 - pow(1.0 - q, 2.0))) + Vector2(0, -20.0 * q)
		draw_circle(p, 8.0 + 26.0 * q, Color(GREY, .3 * (1.0 - q) * (1.0 - q)))

func view_rect() -> Rect2:
	# The screen, in the field's own coordinates (the camera moves and scales the field).
	var inv: Transform2D = get_global_transform_with_canvas().affine_inverse()
	var screen: Vector2 = get_viewport_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * screen
	return Rect2(a, b - a).abs()

func draw_alert() -> void:
	# Red pulse from the field's edges while the siren is up (eases in and out).
	var warned: bool = sim.peak_state == 1 or (sim.mode == "boss" and sim.mode_time < 3.0)
	var target: float = 1.0 if (nuke_alert_on or warned) and not reduced_effects else 0.0
	nuke_alert = move_toward(nuke_alert, target, get_process_delta_time() * (2.5 if target > 0.0 else 1.2))
	if nuke_alert <= 0.0:
		return
	var area: Rect2 = view_rect()
	var pulse: float = .55 + .45 * sin(clock * TAU / 1.4)
	var strong: Color = Color(.9, .08, .05, .34 * nuke_alert * pulse)
	var none: Color = Color(.9, .08, .05, 0.0)
	var depth: float = area.size.y * .22
	var o: Rect2 = area
	var i: Rect2 = area.grow(-depth)
	for quad in [[o.position, Vector2(o.end.x, o.position.y), Vector2(i.end.x, i.position.y), i.position], [Vector2(o.end.x, o.position.y), o.end, i.end, Vector2(i.end.x, i.position.y)], [o.end, Vector2(o.position.x, o.end.y), Vector2(i.position.x, i.end.y), i.end], [Vector2(o.position.x, o.end.y), o.position, i.position, Vector2(i.position.x, i.end.y)]]:
		draw_polygon(PackedVector2Array(quad), PackedColorArray([strong, strong, none, none]))

func draw_peak_warning() -> void:
	# A peak on its way (TODO 379): its name and the seconds left at the top of the screen, and
	# chevrons at the edge it will come from, pointing in.
	if sim.peak_state != 1:
		return
	var left: float = sim.peak_left()
	var view: Rect2 = view_rect()
	var s: float = view.size.y / 900.0
	var beat: float = .5 + .5 * sin(clock * TAU * 1.5)
	var kind: String = sim.peak_kind()
	var name: String = TranslationServer.translate("精英集群来袭") if kind == "pack" else TranslationServer.translate("先锋舰来袭")
	var size: int = int(30.0 * s)
	var text: String = "%s  %d" % [name, ceili(left)]
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at: Vector2 = Vector2(view.get_center().x - w * .5, view.position.y + view.size.y * .2)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(6.0 * s), Color(0, 0, 0, .8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ACCENT.lerp(Color(1, .35, .25), beat * .6), 1.0))
	var c: Vector2 = sim.defense_position()
	var from: Vector2 = sim.peak_from
	var inward: Vector2 = (c - from).normalized()
	var edge: Vector2 = from.clamp(view.position + Vector2.ONE * 60.0 * s, view.end - Vector2.ONE * 60.0 * s)
	for j in range(3):
		var run: float = fposmod(clock * 1.6 + j / 3.0, 1.0)
		var p: Vector2 = edge + inward * (20.0 + 90.0 * run) * s
		var side: Vector2 = inward.orthogonal() * 16.0 * s
		draw_polyline(PackedVector2Array([p - inward * 12.0 * s + side, p, p - inward * 12.0 * s - side]), Color(1, .3, .22, (1.0 - run) * .95), 3.0 * s, true)

func draw_rewind() -> void:
	if sim.mode != "failed" or sim.rewind_t < 0.0:
		return
	var t: float = sim.rewind_t
	var span: float = sim.REWIND_TIME
	var k: float = sim.rewind_k()
	var on: float = smoothstep(0.0, .14, t) * (1.0 - smoothstep(span * .8, span + .35, t))
	var c: Vector2 = sim.defense_position()
	var area: Rect2 = sim.spawn_rect.grow(260)
	if t < .16:
		draw_rect(area, Color(1, 1, 1, .22 * (1.0 - t / .16)))
	if on > 0.0:
		draw_rect(area, Color(0, 0, 0, .3 * on))
		for i in range(8):
			var y: float = area.end.y - fposmod(t * 760.0 + i * area.size.y / 8.0, area.size.y)
			var h: float = 2.0 + 9.0 * float(i % 3)
			draw_rect(Rect2(area.position.x, y, area.size.x, h), Color(1, 1, 1, .035 * on))
			draw_rect(Rect2(area.position.x, y + h + 3.0, area.size.x, 1.0), Color(ACCENT, .09 * on))
		# Threats streak back toward the spots they are leaving (their past is now ahead of them).
		# Streak length follows the rewind's speed: none at the start and none as it lands.
		var u: float = clampf(t / span, 0.0, 1.0)
		var speed: float = 4.0 * u * (1.0 - u)
		for e in sim.enemies:
			if bool(e.dead) or not e.has("rw_age") or speed < .05:
				continue
			var from_age: float = minf(float(e.rw_age), float(e.age) + float(e.rw_age) * .12 * speed)
			var behind: Vector2 = sim.enemy_point(e, clampf(from_age / maxf(.001, float(e.lifetime)), 0.0, 1.0))
			# Short and local: no lines across the screen.
			behind = Vector2(e.pos) + (behind - Vector2(e.pos)).limit_length(float(e.radius) * .8 + 22.0)
			draw_line(Vector2(e.pos), behind, Color(1, 1, 1, .3 * on), 1.4 if bool(e.boss) else 1.0, true)
		# A clock face round the core, its hands running back faster and faster.
		var r: float = core_outer + 36.0
		draw_arc(c, r, 0.0, TAU, 96, Color(ACCENT, .5 * on), 1.4, true)
		for j in range(60):
			var a: float = j * TAU / 60.0
			var long: bool = j % 5 == 0
			draw_line(c + Vector2.from_angle(a) * (r - (9.0 if long else 4.0)), c + Vector2.from_angle(a) * r, Color(GREY if long else DIM, .8 * on), 1.4 if long else 1.0, true)
		var turns: float = -k * 5.0
		var minute: float = -PI * .5 + turns * TAU
		var hour: float = -PI * .5 + turns * TAU / 12.0
		draw_arc(c, r + 6.0, minute, minute + 1.4, 24, Color(ACCENT, .4 * on), 3.0, true)
		draw_line(c, c + Vector2.from_angle(minute) * (r - 12.0), Color(ACCENT, .95 * on), 2.0, true)
		draw_line(c, c + Vector2.from_angle(hour) * (r * .55), Color(INK, .85 * on), 3.0, true)
		draw_circle(c, 3.0, Color(INK, on))
		# Chevrons on the rim point the way time is going.
		for j in range(3):
			var a: float = minute + .5 + j * TAU / 3.0
			var p: Vector2 = c + Vector2.from_angle(a) * (r + 14.0)
			var back: Vector2 = Vector2.from_angle(a - PI * .5)
			var side: Vector2 = Vector2.from_angle(a)
			draw_polyline(PackedVector2Array([p - back * 5.0 + side * 5.0, p + back * 2.0, p - back * 5.0 - side * 5.0]), Color(ACCENT, .7 * on), 1.6, true)
	# The snap: the crack goes in with a flash and a ring.
	var s: float = t - span * REWIND_SNAP_AT
	if s > 0.0 and s < .6:
		var q: float = s / .6
		draw_circle(c, core_outer * (1.0 + q), Color(1, 1, 1, .45 * (1.0 - q) * (1.0 - q)))
		draw_arc(c, core_outer + 20.0 + 160.0 * (1.0 - pow(1.0 - q, 3.0)), 0.0, TAU, 72, Color(INK, .8 * (1.0 - q)), 2.0 * (1.0 - q) + .5, true)

func core_cracks(center: Vector2, inner: float, outer: float) -> void:
	# One crack per rewind this chapter (at most six), each a jagged line from the heart out
	# through the shells; the newest glows amber for a moment after it snaps in.
	var count: int = mini(6, sim.chapter_cracks())
	if count <= 0:
		return
	var fresh: float = -1.0
	if sim.mode == "failed" and sim.rewind_t >= 0.0:
		var s: float = sim.rewind_t - sim.REWIND_TIME * REWIND_SNAP_AT
		if s < 0.0:
			count -= 1  # the newest crack has not gone in yet
		else:
			fresh = clampf(1.0 - s / 1.2, 0.0, 1.0)
	for i in range(count):
		# A fault right through the white heart (it has to read against the glow), running on out
		# through the shells, with a short branch.
		var a: float = i * 2.39996 + .7
		var pts := PackedVector2Array()
		var steps: int = 7
		for j in range(steps + 1):
			var u: float = float(j) / steps
			var d: float = lerpf(-inner * 1.05, outer + 6.0, u)
			var wob: float = sin(i * 12.9898 + j * 78.233) * 43758.5453
			wob = (wob - floorf(wob) - .5) * (.5 if absf(d) > inner else .25)
			var side: Vector2 = Vector2.from_angle(a).orthogonal()
			pts.append(center + Vector2.from_angle(a) * d + side * wob * minf(absf(d), inner) * .9)
		var fork: int = 4
		var branch := PackedVector2Array([pts[fork], pts[fork] + Vector2.from_angle(a + (.7 if i % 2 == 0 else -.7)) * (outer - inner) * .45])
		var newest: bool = i == count - 1 and fresh > 0.0
		var edge: Color = Color(ACCENT, .95 * fresh) if newest else Color(INK, .7)
		draw_polyline(pts, Color(0, 0, 0, .95), 4.6 * line_thin, true)
		draw_polyline(branch, Color(0, 0, 0, .9), 3.0 * line_thin, true)
		draw_polyline(pts, edge, 1.4 * line_thin, true)
		draw_polyline(branch, edge, .9 * line_thin, true)

func _draw() -> void:
	var started: int = Time.get_ticks_usec()
	_draw_field()
	tend_body_items()
	profile_add("field_total", started)

func _draw_field() -> void:
	var started: int = Time.get_ticks_usec()
	if sim == null or font == null:
		return

	var idx: int = sim.stage
	draw_frame += 1
	var sky_args: Array = []   # (TODO 509: the plain field's sky, drawn by sky_layer under the threats)
	labels_left = 6 if sim.enemies.size() > 70 else 24
	if sim.mode == "transition":
		if sky_layer != null and not sky_layer.args.is_empty():
			sky_layer.args = []   # (the move draws both skies itself, under its own transform)
			sky_layer.queue_redraw()
		# One camera pulling back (Powers of Ten): the old scale shrinks into its place inside the
		# next one while the next one, always exactly SCALE_STEP times larger, eases back to its
		# own size. Both follow the same log-zoom, so it reads as a single continuous move, and
		# both start and end exactly where they stand (no jump at either end).
		var t: float = clampf(sim.mode_time / sim.transition_length, 0.0, 1.0)
		var e: float = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
		var previous_center: Vector2 = Vector2(500, 570) if idx == 0 else Vector2(500, 325)
		var anchors: Array[Vector2] = [Vector2(547, 356), Vector2(500, 325) + Vector2.from_angle(EARTH_ANGLE) * EARTH_ORBIT, Vector2(500, 325), Vector2(500, 325), Vector2(500, 325), atlas.SUN_IN_GALAXY, Vector2(500, 325), Vector2(500, 325), Vector2(500, 325)]
		var spot: Vector2 = anchors[idx]  # where the old scale sits in the new one
		if not sim.siege and not reduced_effects:
			# TODO 435: the skies cross-fade through the move — the old one leaves as the camera
			# pulls back, the next chapter's first sky arrives before it settles (no pop at the end).
			draw_set_transform_matrix(Transform2D.IDENTITY)
			var out_a: float = 1.0 - smoothstep(0.0, .3, t)
			var in_a: float = smoothstep(.62, 1.0, t)
			if out_a > 0.0:
				ZoneBackdrop.draw(self, idx, 11, clock, out_a)
			if in_a > 0.0 and idx + 1 < 10:
				ZoneBackdrop.draw(self, idx + 1, 1, clock, in_a)
		bd_after_transition = true
		var scale_value: float = pow(1.0 / SCALE_STEP, e)
		var future_scale: float = scale_value * SCALE_STEP
		var focus: Vector2 = previous_center.lerp(spot, e)  # where that spot is on screen
		scene_transform = Transform2D(0, Vector2.ONE * future_scale, 0, focus - spot * future_scale)
		draw_set_transform_matrix(scene_transform)
		stage_scene(idx + 1, smoothstep(2.8, 5.8, sim.mode_time))
		draw_incoming_bodies(idx+1,smoothstep(3.1,5.5,sim.mode_time))
		scene_transform = Transform2D(0, Vector2.ONE * scale_value, 0, focus - previous_center * scale_value)
		draw_set_transform_matrix(scene_transform)
		stage_scene(idx)
		var outgoing: Transform2D = scene_transform
		transition_out = outgoing
		scene_transform = Transform2D.IDENTITY
		draw_set_transform(Vector2.ZERO)
		for i in range(WEAPONS):
			if sim.owned[i]:
				var pose: Dictionary = transition_weapon_pose(i, outgoing, e)
				weapon(i, pose.point, false, pose.scale)
		draw_transition_bodies(outgoing, e)
	else:
		var prof: int = Time.get_ticks_usec()
		if not bare and not "scene" in skip and not sim.siege:
			# Every zone its own sky behind the chapter's scene (TODO 424).
			var key: String = "%d_%d" % [idx, 11 if sim.mode == "boss" else int(sim.wave)]
			if key != bd_key:
				bd_key = key
				bd_fade = 1.0 if (bd_after_transition or reduced_effects) else 0.0
			bd_after_transition = false
			bd_fade = minf(1.0, bd_fade + maxf(0.0, clock - bd_clock) * 2.0)   # half a second in
			bd_clock = clock
			sky_args = [idx, 11 if sim.mode == "boss" else int(sim.wave), 0.0 if reduced_effects else clock, bd_fade * bd_fade * (3.0 - 2.0 * bd_fade)]
		if sky_layer != null:
			if not sky_args.is_empty() or not sky_layer.args.is_empty():
				sky_layer.font = font
				sky_layer.args = sky_args
				sky_layer.queue_redraw()
		elif not sky_args.is_empty():
			ZoneBackdrop.draw(self, int(sky_args[0]), int(sky_args[1]), float(sky_args[2]), float(sky_args[3]))
		if not bare and not "scene" in skip:
			stage_scene(idx)
		profile_add("scene", prof)
		ultimate_art.domain_background(self)
		prof = Time.get_ticks_usec()
		if not bare and not "weapons" in skip:
			for i in range(WEAPONS):
				if sim.owned[i]:
					weapon(i, sim.weapon_origin(i), idx > 0 and i < idx)
		if not bare and not "bodies" in skip:
			draw_bodies()
		profile_add("bodies", prof)
		prof = Time.get_ticks_usec()
		begin_batch()
		# Every threat keeps its own drawing, except on a slow, crowded field: there threats stacked on
		# the same spot are drawn two to a spot (bosses, elites and the one picked always are).
		var stacked: Dictionary = {}
		var thin_stack: bool = crowd_slow and sim.enemies.size() > stack_at
		# Clarity (TODO 382): on a crowded field the plain threats merge into a grey tide that
		# brightens as it nears the core; elites, peaks, bosses and specials keep their own art.
		if clarity and idx > 0 and sim.mode in ["wave", "intermission"]:
			track_reach()
			draw_reach(reach_dt)
		var tide: Dictionary = {}
		var tidal: bool = clarity and sim.enemies.size() > CLARITY_AT and sim.mode != "failed" and not "enemies" in skip
		if tidal and sim.mode == "wave":
			wave_crowded = true
		for e in sim.enemies:
			if tidal and tide_member(e):
				tide_add(tide, e)
				continue
			if not bool(e.dead) and not "enemies" in skip and not e.has("siege_boss"):
				if thin_stack and not bool(e.boss) and not bool(e.get("elite", false)) and int(e.id) != sim.priority_id:
					var cell := Vector2i(floori(float(e.pos.x) / STACK_CELL), floori(float(e.pos.y) / STACK_CELL))
					var n: int = int(stacked.get(cell, 0))
					stacked[cell] = n + 1
					if n >= STACK_KEEP:
						continue
				enemy(e)
		if tidal:
			draw_tide(tide)
		elif not tide_at.is_empty():
			tide_at.clear()
		flush_batch()
		profile_add("enemies", prof)
		prof = Time.get_ticks_usec()
		for p in sim.shots:
			if bool(p.beam) and not p.has("mode"):
				draw_line(p.from, p.end, Color(INK, .06), 9 + int(p.weapon) * 1.5, true)
				draw_line(p.from, p.end, Color(INK, .85), 1.2 + int(p.weapon) * .2, true)
		if not "bullets" in skip:
			draw_bullets()
		if not "rounds" in skip:
			draw_weapon_rounds()
		if not "kinetics" in skip:
			draw_kinetics()
		profile_add("rounds", prof)
		prof = Time.get_ticks_usec()
		draw_sweeps()
		profile_add("sweeps", prof)
		prof = Time.get_ticks_usec()
		if not "shells" in skip:
			draw_shells()
			draw_swarm()
		profile_add("shells", prof)
		prof = Time.get_ticks_usec()
		if not "strikes" in skip:
			draw_strikes()
		profile_add("strikes", prof)
		prof = Time.get_ticks_usec()
		draw_phase_dim()
		draw_boss_skill()
		LateArt.overlay(self)
		draw_ultimate()
		profile_add("ultimate", prof)
		var rewards_left: int = 16
		prof = Time.get_ticks_usec()
		begin_batch()
		for fx in sim.effects:
			var t: float = float(fx.age) / float(fx.duration)
			if fx.kind == "reward":
				if rewards_left > 0 and not "money" in skip:
					ink("+$" + sim.Catalog.number(fx.amount), Vector2(fx.pos) + Vector2(8, -16 - t * 22), Color(GREY, 1 - t), 11)
					rewards_left -= 1
			else:
				var r: float = 4 + float(fx.amount) * (t + .1)
				ring(fx.pos, r, Color(ACCENT if fx.kind == "breach" else GREY, (1 - t) * .7), 1.4)
		flush_batch()
		profile_add("effects", prof)
	var prof2: int = Time.get_ticks_usec()
	begin_batch()
	if not "feedback" in skip:
		draw_feedback()
		burst_vignette = 0.0
		draw_tbursts()
		if burst_vignette > .01:
			var vr: Rect2 = view_rect()
			var edge: float = vr.size.y * .22
			var dark := Color(BG, .45 * burst_vignette)
			var clear := Color(BG, 0.0)
			for side in range(4):
				var pts := PackedVector2Array()
				var cols := PackedColorArray()
				match side:
					0: pts = PackedVector2Array([vr.position, Vector2(vr.end.x, vr.position.y), Vector2(vr.end.x, vr.position.y + edge), Vector2(vr.position.x, vr.position.y + edge)])
					1: pts = PackedVector2Array([Vector2(vr.position.x, vr.end.y), vr.end, Vector2(vr.end.x, vr.end.y - edge), Vector2(vr.position.x, vr.end.y - edge)])
					2: pts = PackedVector2Array([vr.position, Vector2(vr.position.x + edge, vr.position.y), Vector2(vr.position.x + edge, vr.end.y), Vector2(vr.position.x, vr.end.y)])
					3: pts = PackedVector2Array([Vector2(vr.end.x, vr.position.y), Vector2(vr.end.x - edge, vr.position.y), Vector2(vr.end.x - edge, vr.end.y), vr.end])
				cols = PackedColorArray([dark, dark, clear, clear]) if side < 2 else PackedColorArray([dark, clear, clear, dark])
				draw_polygon(pts, cols)
	flush_batch()
	draw_rewind()
	draw_alert()
	draw_peak_warning()
	profile_add("feedback", prof2)
	prof2 = Time.get_ticks_usec()
	if sim.mode != "transition":
		var center: Vector2 = sim.defense_position()
		for g in growth:
			if float(g.age) < 0:
				continue
			var t: float = float(g.age) / 1.6
			var col: Color = ACCENT if g.key == "crit" else INK
			ring(center, core_outer + t * 150, Color(col, (1 - t) * .8), 2.0 * (1 - t) + .5)
			var label: String = "%s +%d" % [GROWTH_NAMES.get(g.key, g.key), int(g.gained)]
			var rise: float = 8 * (1 - pow(1 - minf(1, t * 3), 2))
			ink_outlined(label, center + Vector2(core_outer + 18, -20 - int(g.slot) * 23 - rise), Color(col, 1 - t * t * t), 15)
	for n in ([] as Array[Dictionary] if quiet_text or "numbers" in skip else numbers):
		var t: float = float(n.age) / .75
		var lift: float = 22 * (1 - pow(1 - t, 2))
		var grow: float = 1.0 + .35 * maxf(0, 1 - t * 6)
		var line: TextLine = n.line
		var alpha: float = 1 - t * t
		# Shaped once on hit; the pop is a transform, so no per-frame text shaping.
		draw_set_transform(Vector2(n.pos) + Vector2(-8, -lift), 0, Vector2.ONE * grow)
		var top := Vector2(0, -line.get_line_ascent())
		line.draw_outline(get_canvas_item(), top, 5, Color(BG, .9 * alpha))
		line.draw(get_canvas_item(), top, Color(n.color, alpha))
	draw_set_transform(Vector2.ZERO)
	profile_add("numbers", prof2)
	prof2 = Time.get_ticks_usec()
	begin_batch()
	for c in coins:
		if float(c.age) >= 0:
			var point: Vector2 = coin_position(c)
			if bool(c.get("ultimate", false)):
				var previous: Vector2 = coin_position(c, -.12)
				for segment in range(4):
					var next: Vector2 = coin_position(c, -.09 + segment * .03)
					stroke(previous, next, Color(ACCENT, .12 + segment * .14), .7 + segment * .4)
					previous = next
				var direction: Vector2 = (point - coin_position(c, -.015)).normalized()
				# Gold coins: an amber diamond with a white glint that winks as it tumbles.
				shape(point, 4.4, 4, direction.angle(), ACCENT.lerp(Color.WHITE, .25))
				if sin(clock * 14.0 + float(c.get("phase", 0.0)) * 3.0) > .6:
					shape(point, 1.8, 4, direction.angle() + PI * .25, Color.WHITE)
			else:
				shape(point, 3.2, 4, clock * 6, INK)
	flush_batch()
	profile_add("coins", prof2)
	if sim.mode != "transition":
		draw_staging()
	if ult_flash > 0.001:
		draw_rect(Rect2(-400, -400, 1800, 1450), Color(1, 1, 1, minf(1.0, ult_flash)))
	if clear_flash > 0.001:
		draw_rect(Rect2(-400, -400, 1800, 1450), Color(1, 1, 1, clear_flash * clear_flash * 2.0))
	inspector()
	draw_weapon_inspector()
	draw_reticle()
	draw_ms = (Time.get_ticks_usec() - started) / 1000.0

# ================= Celestial attack styles =================

var strikes: Array[Dictionary] = []
var prime_marks: Array[Dictionary] = []
var ulam: PackedVector2Array = PackedVector2Array()
const STRIKE_TIME: Dictionary = {"beam": .34, "rail": .42, "chain": .32, "ring": .6, "gravity": .3, "wave": .7, "quake": .3, "meteor": .2, "prism": .4, "crystal_burst": .45, "quasar_jet": .4, "chrono_snap": .6, "w_rod": .7, "w_well": .75, "w_jets": .65, "w_lance": .45, "w_web": .55, "w_standing": .45, "w_pulse": .3, "w_sling": .8, "w_resonance": .7, "w_lens_collapse": .7, "w_echo_replay": .5, "w_fold": .6, "w_lens": .3, "w_echo": .3}

func on_weapon_strike(kind: String, index: int, origin: Vector2, destination: Vector2, points: PackedVector2Array, critical: bool) -> void:
	while strikes.size() > STRIKE_CAP[perf_level]:
		strikes.pop_front()
	if legacy(index) and randf() > LEGACY_STRIKE_KEEP:
		return
	strikes.append({"kind": "w_" + kind, "age": 0.0, "dur": float(STRIKE_TIME.get("w_" + kind, .5)), "from": origin, "to": destination, "points": points, "crit": critical, "seed": randi() % 1000, "big": true, "weapon": index, "legacy": legacy(index)})
	match kind:
		"lens_collapse":
			add_wave(origin, 34.0, 1.2)
			trauma = maxf(trauma, .14)
		"fold":
			add_wave(origin, 18.0, .8)
		"sling":
			add_wave(destination, 40.0, 1.3)
			add_feedback("flash", destination, index, 90.0, .35)
			trauma = maxf(trauma, .22)
			build_fx.emit("ember", destination, 18, Vector2(140, 420), ACCENT, 3.5, Vector2(.3, .7), 20.0)
		"resonance":
			add_wave(origin, 22.0, 1.0)
			trauma = maxf(trauma, .1)
			build_fx.emit("shard", origin, 12, Vector2(90, 260), RESONANCE.lerp(Color.WHITE, .4), 4.5, Vector2(.4, .8))
		"rod":
			add_wave(destination, 26.0, 1.0)
			add_feedback("flash", destination, index, 60.0, .3)
			trauma = maxf(trauma, .12)
		"well":
			add_wave(destination, 30.0, 1.2)
		"jets", "lance":
			add_feedback("flash", destination if kind == "jets" else origin, index, 40.0, .25)
		"web":
			add_wave(destination, 16.0, .9)
		"standing":
			add_wave(sim.defense_position(), 12.0, .8)

func draw_kinetics() -> void:
	# Mass Driver slugs: a dense metal round, its heat trail and a shock cone behind it.
	for s in sim.slugs:
		var at: Vector2 = s.pos
		var dir: Vector2 = s.dir
		var n: Vector2 = dir.orthogonal()
		var trail_len: float = minf(140.0, float(s.travelled))
		draw_line(at - dir * trail_len, at, Color(ACCENT, .18), 7.0, false)
		draw_line(at - dir * trail_len * .55, at, Color(ACCENT.lerp(Color.WHITE, .3), .75), 2.2, true)
		for side in [-1.0, 1.0]:
			draw_line(at - dir * 6.0, at - dir * 26.0 + n * side * 11.0, Color(1, 1, 1, .45), 1.2, true)
		draw_colored_polygon(PackedVector2Array([at + dir * 13.0, at + n * 3.2, at - dir * 9.0, at - n * 3.2]), Color.WHITE)
	# Frost fields from the Frost skill: a cold disc etched with frost facets.
	for f in sim.frost_fields:
		var life: float = 1.0 - float(f.age) / sim.FROST_FIELD_TIME
		var fr: float = sim.FROST_FIELD_RADIUS
		draw_circle(f.pos, fr, Color(build_fx.ICE, .06 * life))
		draw_arc(f.pos, fr, 0, TAU, 64, Color(build_fx.ICE_HOT, .5 * life), 1.2, true)
		for j in range(6):
			var a6: float = j * TAU / 6 + clock * .15
			draw_line(Vector2(f.pos) + Vector2.from_angle(a6) * fr * .25, Vector2(f.pos) + Vector2.from_angle(a6) * fr * .9, Color(build_fx.ICE_HOT, .22 * life), 1.0, true)
	if sim.hair_trigger > 0.0:
		var hr: float = core_outer + 24.0 + 6.0 * sin(clock * 14.0)
		draw_arc(sim.defense_position(), hr, 0, TAU, 64, Color(ACCENT, .7 * minf(1.0, sim.hair_trigger)), 2.0, true)
	# Gravity lenses: an Einstein ring of broken arcs turning around a dark core.
	for l in sim.lenses:
		var k: float = float(l.age) / float(l.dur)
		var r: float = sim.LENS_RADIUS * (1.0 - .25 * k)
		var c: Vector2 = l.pos
		draw_circle(c, r * .28, Color(BG, .55))
		for j in range(4):
			var a0: float = clock * (.6 + j * .25) * (1.0 if j % 2 == 0 else -1.0) + j * 1.3
			var rr: float = r * (.42 + j * .16)
			draw_arc(c, rr, a0, a0 + 2.2, 32, Color(INK, .5 - j * .08), 1.2, true)
			draw_arc(c, rr, a0 + PI, a0 + PI + 1.4, 24, Color(ACCENT, .35 - j * .05), 1.0, true)
	# Causal echoes: a clock hand sweeping round the struck threat until the replay.
	for ec in sim.echoes:
		var k2: float = clampf(float(ec.age) / sim.ECHO_DELAY, 0.0, 1.0)
		var at3: Vector2 = ec.pos
		draw_arc(at3, 20.0, -PI * .5, -PI * .5 + TAU * k2, 40, Color(INK, .8), 1.4, true)
		draw_arc(at3, 24.0, 0, TAU, 40, Color(INK, .18), 1.0, true)
		draw_line(at3, at3 + Vector2.from_angle(-PI * .5 + TAU * k2) * 18.0, Color(1, 1, 1, .9), 1.2, true)
	# The Orbital Slingshot: a mass circling the star, faster and brighter every lap.
	if not sim.sling.is_empty():
		var laps: float = sim.sling_laps()
		var full: int = mini(sim.SLING_LAPS, int(floor(laps)))
		var center: Vector2 = sim.defense_position()
		var ang: float = laps * TAU - PI * .5
		var trail := PackedVector2Array()
		var span: float = .6 + minf(3.0, laps) * .45
		for j in range(14):
			trail.append(center + Vector2.from_angle(ang - span * j / 13.0) * sim.SLING_RADIUS)
		var at2: Vector2 = sim.sling_point()
		draw_sling_mass(at2, Vector2.from_angle(ang + PI * .5), laps, trail, false)
		for j in range(sim.SLING_LAPS):
			var pip: Vector2 = at2 + Vector2(-10.0 + j * 10.0, 18.0 + full * 2.0)
			if j < full:
				draw_circle(pip, 2.6, ACCENT)
			else:
				draw_arc(pip, 2.6, 0, TAU, 10, Color(ACCENT, .6), 1.0, true)
		if laps >= 0.5:
			ink(TranslationServer.translate("点击释放技能"), at2 + Vector2(14, -10), Color(ACCENT, .85), 11)

func draw_sling_mass(at: Vector2, dir: Vector2, laps: float, wake: PackedVector2Array, thrown: bool) -> void:
	# The slingshot's mass: a spinning, glowing core wrapped in captured debris, a tapered
	# wake of heated gas along its real path, and a bow shock that sharpens with speed.
	var gathered: float = minf(3.0, laps)
	var n: Vector2 = dir.orthogonal()
	var head_w: float = 5.0 + gathered * 2.2
	# Wake: a filled ribbon that narrows to nothing, amber at the head fading to grey.
	if wake.size() > 2:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		var cols := PackedColorArray()
		var count: int = wake.size()
		for j in range(count):
			var q: float = float(j) / (count - 1)
			var along: Vector2 = (wake[maxi(0, j - 1)] - wake[mini(count - 1, j + 1)]).normalized()
			var side: Vector2 = along.orthogonal() if along.length() > .01 else n
			var w: float = head_w * (1.0 - q) * (1.0 + .18 * sin(clock * 30.0 + j * 1.3))
			left.append(wake[j] + side * w)
			right.append(wake[j] - side * w)
		var ribbon := PackedVector2Array()
		var indices := PackedInt32Array()
		for j in range(count):
			var color := Color(ACCENT.lerp(GREY, float(j) / (count - 1)), .55 * (1.0 - float(j) / count))
			ribbon.append(left[j])
			ribbon.append(right[j])
			cols.append(color)
			cols.append(color)
			if j < count - 1:
				var base: int = j * 2
				indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
		# The wake can loop over itself. Independent triangles preserve the trail
		# without asking the renderer to triangulate one self-intersecting polygon.
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, ribbon, cols)
		var core_line := PackedVector2Array()
		for j in range(mini(count, 7)):
			core_line.append(wake[j])
		draw_polyline(core_line, Color(1, .95, .85, .85), 1.6 + gathered * .5, true)
	# Bow shock: two swept arcs in front of the mass, opening backward.
	if thrown or gathered >= 1.0:
		var shock: float = head_w * 2.2 + 4.0
		for side in [-1.0, 1.0]:
			var arc := PackedVector2Array()
			for j in range(7):
				var q: float = j / 6.0
				arc.append(at + dir * (head_w * .9) * (1.0 - q * q) - dir * shock * q * 1.2 + n * side * shock * q)
			draw_polyline(arc, Color(1, 1, 1, .55 - .1 * absf(sin(clock * 25.0))), 1.2, true)
	# The mass: hot core, a spinning faceted shell and three captured fragments.
	var spin: float = clock * (6.0 + gathered * 3.0)
	draw_circle(at, head_w + 3.0, Color(ACCENT, .25))
	draw_circle(at, head_w, Color(1, .97, .9))
	var shell := PackedVector2Array()
	for j in range(7):
		shell.append(at + Vector2.from_angle(spin + j * TAU / 6.0) * (head_w + 2.5))
	draw_polyline(shell, Color(ACCENT, .9), 1.4, true)
	for j in range(3):
		var orbit: Vector2 = Vector2.from_angle(-spin * 1.6 + j * TAU / 3.0) * (head_w + 6.0 + j * 1.5)
		draw_circle(at + orbit, 1.6 + gathered * .3, Color(INK, .85))
	if thrown and randf() < .35:
		build_fx.emit("ember", at - dir * head_w, 1, Vector2(30, 90), ACCENT, 2.6, Vector2(.2, .45))

func draw_weapon_rounds() -> void:
	# Projectiles of the chapter weapons, each with its own body.
	for p in sim.shots:
		if not p.has("mode"):
			continue
		var at: Vector2 = p.pos
		var travel: Vector2 = Vector2(p.end) - Vector2(p.from)
		var dir: Vector2 = travel.normalized() if travel.length() > .01 else Vector2.DOWN
		if p.has("ctrl"):
			# Curved rounds face along their path, not along the straight line.
			dir = sim.curve_tangent(p.from, p.ctrl, p.end, clampf(float(p.age) / float(p.duration), 0, 1))
		var crit: bool = bool(p.crit)
		var col: Color = ACCENT if crit else INK
		var t: float = clampf(float(p.age) / float(p.duration), 0, 1)
		match str(p.mode):
			"rod":
				# Re-entry: a white-hot rod with a plasma sheath and a long ionised trail.
				var tail: Vector2 = at - dir * (60.0 + t * 90.0)
				draw_line(tail, at, Color(INK, .12), 9.0, true)
				draw_line(at - dir * 50.0, at, Color(col, .8), 2.6, true)
				draw_line(at - dir * 16.0, at, Color.WHITE, 3.4, true)
				draw_colored_polygon(PackedVector2Array([at + dir * 6.0, at - dir * 4.0 + dir.orthogonal() * 4.5, at - dir * 4.0 - dir.orthogonal() * 4.5]), Color(ACCENT, .85))
				for k in range(3):
					var side: Vector2 = dir.orthogonal() * (k - 1) * 7.0
					draw_line(at - dir * 6.0 + side, at - dir * (22.0 + k * 6.0) + side * 1.6, Color(ACCENT, .35), 1.0, true)
			"well":
				# A dense slug bending light round itself: dark core, lensing rings.
				for k in range(3):
					var rr: float = 6.0 + k * 5.0 + sin(clock * 9.0 + k) * 1.2
					draw_arc(at, rr, clock * (3.0 - k) + k, clock * (3.0 - k) + k + 4.4, 20, Color(col, .7 - k * .18), 1.4, true)
				draw_circle(at, 4.5, BG)
				ring(at, 4.5, Color.WHITE, 1.4)
				for k in range(1, 5):
					draw_circle(at - dir * k * 9.0, 2.6 - k * .45, Color(GREY, .5 - k * .1))
			"shard":
				# Comet shard: an icy diamond with an ion tail and a curving dust tail.
				var n: Vector2 = dir.orthogonal()
				draw_line(at, at - dir * 30.0, Color(INK, .55), 1.4, true)
				draw_line(at, at - (dir + n * .28).normalized() * 22.0, Color(INK, .25), 2.4, true)
				draw_colored_polygon(PackedVector2Array([at + dir * 5.0, at + n * 2.4, at - dir * 3.0, at - n * 2.4]), col)
			"pulse", "resonance":
				# A pulsar tick: a short white-hot dash with a faint halo, nothing more.
				if float(p.age) < 0.0:
					continue
				var tick: Color = RESONANCE if str(p.mode) == "resonance" else col
				draw_line(at - dir * 18.0, at, Color(tick, .35), 6.0, true)
				draw_line(at - dir * 14.0, at, Color(1, 1, 1, .95), 2.0, true)
				draw_circle(at, 2.4, Color.WHITE)
			"sling":
				# The thrown mass flies on along its own curve; the wake follows that curve.
				var laps: float = float(p.get("laps", 0.0))
				var wake := PackedVector2Array()
				var reach_t: float = .12 + minf(3.0, laps) * .05
				for j in range(14):
					var u: float = maxf(0.0, t - reach_t * j / 13.0)
					wake.append(sim.curve_point(p.from, p.ctrl, p.end, u) if p.has("ctrl") else at - dir * 140.0 * reach_t * j)
				draw_sling_mass(at, dir, laps, wake, true)
			"overdrive":
				# Overdrive slug: a thick white-hot round in an amber sheath with a heat wake.
				var len2: float = 34.0 + 8.0 * sin(clock * 40.0 + float(p.get("lane", 0)))
				draw_line(at - dir * len2, at + dir * 4.0, Color(ACCENT if crit else GREY, .3), 6.0, false)
				draw_line(at - dir * 10.0, at + dir * 4.0, Color(1, .95, .82), 4.0, false)
			"jets":
				# Accretion knot: a bright core in a tilted disc.
				draw_set_transform(at, dir.angle(), Vector2(1.0, .35))
				draw_arc(Vector2.ZERO, 8.0, 0, TAU, 20, Color(col, .8), 1.4, true)
				draw_set_transform(Vector2.ZERO)
				draw_circle(at, 3.0, Color.WHITE)
				draw_line(at, at - dir * 24.0, Color(INK, .35), 2.0, true)

func draw_sweeps() -> void:
	# Fan beams and pulsar beacons drawn straight from the sim's sweep state.
	for sw in sim.sweeps:
		var k: float = clampf(float(sw.age) / float(sw.dur), 0, 1)
		var at: Vector2 = sw.origin
		var reach: float = float(sw.reach)
		var crit: bool = bool(sw.crit)
		var lighthouse: bool = str(sw.kind) == "lighthouse"
		for offset in sw.beams:
			var a: float = lerpf(float(sw.from), float(sw.to), k) + float(offset)
			# Afterglow: the swept sector stays faintly lit behind the beam.
			var trail := PackedVector2Array([at])
			var back: float = minf(k, .35)
			for j in range(9):
				var aj: float = lerpf(float(sw.from), float(sw.to), maxf(0.0, k - back * j / 8.0)) + float(offset)
				trail.append(at + Vector2.from_angle(aj) * reach)
			draw_colored_polygon(trail, Color(1, 1, 1, .025))
			var tip: Vector2 = at + Vector2.from_angle(a) * reach
			# Bright near the source, thinning out toward the edge of its reach.
			var mid: Vector2 = at.lerp(tip, .55)
			draw_line(at, mid, Color(ACCENT if crit else INK, .1), 8.0, true)
			draw_line(at, mid, Color(1, 1, 1, .85), 1.5, true)
			draw_line(mid, tip, Color(1, 1, 1, .3), 1.0, true)
			if lighthouse:
				# Pulse knots race outward along the beam.
				for j in range(6):
					var q: float = fposmod(clock * 3.0 + j / 6.0, 1.0)
					draw_circle(at.lerp(tip, q), 2.4, Color(1, 1, 1, .8 * (1.0 - q)))
		if lighthouse:
			var spin: float = lerpf(float(sw.from), float(sw.to), k)
			draw_circle(at, 7.0, Color.WHITE)
			ring(at, 12.0 + sin(clock * 30.0) * 2.0, Color(INK, .6), 1.4)
			for side in [-1.0, 1.0]:
				draw_line(at, at + Vector2.from_angle(spin + PI * .5) * side * 18.0, Color(INK, .35), 1.0, true)

func draw_weapon_strike(st: Dictionary, t: float) -> void:
	var a: Vector2 = st.from
	var b: Vector2 = st.to
	var col: Color = ACCENT if bool(st.crit) else INK
	var fade: float = 1.0 - t
	var pts: PackedVector2Array = st.points
	match str(st.kind):
		"w_rod":
			# Kinetic impact: a crater flash, a hard shock ring and a dust skirt.
			var ease_t: float = 1.0 - pow(1.0 - t, 3)
			draw_arc(b, 10.0 + ease_t * 80.0, 0, TAU, 48, Color(1, 1, 1, fade), 3.0 * fade + .5, true)
			draw_arc(b, 6.0 + ease_t * 50.0, 0, TAU, 40, Color(col, fade * .6), 1.2, true)
			for j in range(12):
				var ang: float = j * TAU / 12 + int(st.seed) * .1
				var r0: float = 8.0 + ease_t * 30.0
				draw_line(b + Vector2.from_angle(ang) * r0, b + Vector2.from_angle(ang) * (r0 + 14.0 * fade), Color(GREY, fade * .7), 1.2, true)
			if t < .25:
				draw_line(b + Vector2(0, -900), b, Color(1, 1, 1, (1.0 - t / .25) * .5), 4.0, true)
		"w_well":
			# The swarm is dragged in along curving streaks, then thrown back out.
			var pull: float = 1.0 - smoothstep(0.0, .45, t)
			for q in pts:
				var mid: Vector2 = q.lerp(b, .5 * pull)
				draw_line(q, mid, Color(INK, fade * .55), 1.2, true)
				draw_circle(q, 2.0 * fade, Color(1, 1, 1, fade))
			for k in range(3):
				var rr: float = lerpf(105.0 - k * 20.0, 8.0, smoothstep(0.0, .5, t)) + smoothstep(.5, 1.0, t) * 140.0
				draw_arc(b, rr, 0, TAU, 56, Color(col if k == 0 else INK, fade * (.8 - k * .2)), 1.6 - k * .3, true)
			draw_circle(b, 9.0 * (1.0 - smoothstep(.4, .6, t)), Color(0, 0, 0, .8))
		"w_jets":
			# Twin relativistic jets with travelling knots, sharp at birth, then fraying.
			var mid: Vector2 = a.lerp(b, .5)
			var grow: float = 1.0 - pow(1.0 - minf(1.0, t * 4.0), 3)
			var e0: Vector2 = mid.lerp(a, grow)
			var e1: Vector2 = mid.lerp(b, grow)
			draw_line(e0, e1, Color(col, .18 * fade), 12.0 * fade + 2.0, true)
			draw_line(e0, e1, Color(1, 1, 1, fade), 2.0, true)
			for j in range(6):
				var q: float = fposmod(t * 2.2 + j / 6.0, 1.0)
				draw_circle(mid.lerp(a, q * grow), 2.6 * fade, Color(1, 1, 1, fade))
				draw_circle(mid.lerp(b, q * grow), 2.6 * fade, Color(1, 1, 1, fade))
			draw_set_transform(mid, (b - a).angle() + PI * .5, Vector2(1.0, .3))
			draw_arc(Vector2.ZERO, 14.0 + t * 10.0, 0, TAU, 32, Color(col, fade), 2.0, true)
			draw_arc(Vector2.ZERO, 26.0 + t * 30.0, 0, TAU, 40, Color(INK, fade * .4), 1.0, true)
			draw_set_transform(Vector2.ZERO)
			# Central flare and the radio lobes that billow where each jet stops.
			draw_circle(mid, 10.0 * fade, Color(1, 1, 1, fade))
			for k in range(4):
				var ang: float = k * PI * .5 + PI * .25
				draw_line(mid + Vector2.from_angle(ang) * 4.0, mid + Vector2.from_angle(ang) * 30.0 * fade, Color(1, 1, 1, fade * .7), 1.0, true)
			if grow >= 1.0:
				var lobe: float = smoothstep(.2, 1.0, t)
				for end in [a, b]:
					var out: Vector2 = (end - mid).normalized()
					draw_set_transform(end + out * 14.0 * lobe, out.angle(), Vector2(1.0, .62))
					for k in range(3):
						draw_arc(Vector2.ZERO, 10.0 + lobe * (22.0 + k * 10.0), 0, TAU, 32, Color(col if k == 0 else INK, fade * (.75 - k * .2)), 1.4, true)
					draw_set_transform(Vector2.ZERO)
		"w_lance":
			var w: float = 6.0 * sqrt(fade) + 1.0
			draw_line(a, b, Color(col, .07 * fade), w * 4.0, true)
			draw_line(a, b, Color(1, 1, 1, .85 * fade), w * .4, true)
			for q in pts:
				draw_arc(q, 5.0 + t * 18.0, 0, TAU, 20, Color(col, fade), 1.4, true)
		"w_web":
			# Filaments light up generation by generation.
			for i in range(0, pts.size() - 1, 2):
				var gen: float = 0.0 if pts[i].distance_to(b) < 1.0 else .35
				var grow: float = clampf((t - gen * .5) / .3, 0, 1)
				if grow <= 0.0:
					continue
				# A filament: a soft glow under a thin line that wavers like plasma.
				var q: Vector2 = pts[i].lerp(pts[i + 1], grow)
				draw_line(pts[i], q, Color(col, .12 * fade), 9.0, true)
				var n: Vector2 = (q - pts[i]).orthogonal().normalized()
				var prev: Vector2 = pts[i]
				for j in range(1, 9):
					var u: float = j / 8.0
					var w: Vector2 = pts[i].lerp(q, u) + n * sin(u * PI * 3.0 + clock * 30.0 + i) * 3.5 * sin(u * PI)
					draw_line(prev, w, Color(1, 1, 1, fade * .95), 1.4, true)
					prev = w
				if grow >= 1.0:
					var bloom: float = clampf((t - gen * .5 - .3) / .25, 0, 1)
					draw_circle(pts[i + 1], 4.0 * fade + .5, Color(1, 1, 1, fade))
					draw_arc(pts[i + 1], 6.0 + bloom * 16.0, 0, TAU, 20, Color(col if gen == 0.0 else INK, fade * (1.0 - bloom * .6)), 1.4, true)
			draw_arc(b, 10.0 + t * 30.0, 0, TAU, 32, Color(col, fade), 2.0, true)
		"w_lens_collapse":
			# The lens snaps shut: everything it held is pulled to the centre, then struck.
			var inward: float = minf(1.0, t * 3.0)
			for q in pts:
				draw_line(q.lerp(b, inward * .8), b, Color(INK, fade * .5), 1.0, true)
			if t > .2:
				var k3: float = (t - .2) / .8
				for j in range(10):
					var ray: float = j * TAU / 10 + int(st.seed)
					draw_line(b + Vector2.from_angle(ray) * (10.0 + k3 * 40.0), b + Vector2.from_angle(ray) * (16.0 + k3 * 110.0), Color(1, 1, 1, (1.0 - k3) * .8), 1.2, true)
		"w_echo_replay":
			# The replay arrives as a ghost of the first strike, then echoes onward.
			draw_arc(b, 8.0 + t * 30.0, 0, TAU, 32, Color(INK, fade), 1.6, true)
			for q in pts:
				var dash: Vector2 = q - b
				for j in range(6):
					var u0: float = j / 6.0
					draw_line(b + dash * u0, b + dash * (u0 + .09), Color(INK, fade * .8), 1.2, true)
				draw_arc(q, 6.0 + t * 14.0, 0, TAU, 20, Color(INK, fade * .7), 1.0, true)
		"w_fold":
			# Space folds shut where the threats stood, and opens again far out where they land.
			var shut: float = 1.0 - minf(1.0, t * 2.2)
			var side: float = 46.0 * shut + 4.0
			var turn: float = t * 2.5
			var corners := PackedVector2Array()
			for j in range(5):
				corners.append(a + Vector2.from_angle(turn + j * PI * .5 + PI * .25) * side)
			draw_polyline(corners, Color(INK, fade), 1.6, true)
			for q in pts:
				draw_arc(q, 4.0 + t * 26.0, 0, TAU, 24, Color(ACCENT, fade), 1.4, true)
		"w_sling":
			# A heavy kinetic impact: a white flash, a double shock ring and thrown debris.
			var ease_s: float = 1.0 - pow(1.0 - t, 3)
			if t < .15:
				draw_circle(b, 26.0 * (1.0 - t / .15), Color(1, 1, 1, 1.0 - t / .15))
			draw_arc(b, 12.0 + ease_s * 120.0, 0, TAU, 56, Color(ACCENT, fade), 3.5 * fade + .5, true)
			draw_arc(b, 8.0 + ease_s * 80.0, 0, TAU, 48, Color(1, 1, 1, fade * .7), 1.5, true)
			for j in range(14):
				var ray: float = j * TAU / 14 + int(st.seed)
				draw_line(b + Vector2.from_angle(ray) * (16.0 + ease_s * 40.0), b + Vector2.from_angle(ray) * (24.0 + ease_s * 92.0), Color(ACCENT.lerp(Color.WHITE, .3), fade), 2.0, false)
		"w_resonance":
			# Structural failure: cracks run through the threat, then it shakes apart in rings.
			var ease_r: float = 1.0 - pow(1.0 - t, 2)
			for j in range(3):
				var k: float = clampf(t * 1.4 - j * .15, 0.0, 1.0)
				draw_arc(a, 10.0 + (1.0 - pow(1.0 - k, 3)) * (60.0 + j * 30.0), 0, TAU, 48, Color(RESONANCE, (1.0 - k) * fade), 2.0, true)
			for j in range(9):
				var ang: float = j * TAU / 9 + int(st.seed) * .1
				var crack := PackedVector2Array([a])
				var tip: Vector2 = a
				for step in range(3):
					tip += Vector2.from_angle(ang + sin(j * 3.1 + step) * .5) * (8.0 + ease_r * 14.0)
					crack.append(tip)
				draw_polyline(crack, Color(1, 1, 1, fade), 1.6, false)
			for q in pts:
				draw_arc(q, 6.0 + ease_r * 16.0, 0, TAU, 20, Color(RESONANCE, fade), 1.4, true)
		"w_pulse":
			# Each tick lands as a small sharp ring.
			draw_arc(b, 4.0 + t * 22.0, 0, TAU, 20, Color(col, fade), 1.6 * fade + .4, true)
			for q in pts:
				draw_circle(q, 2.0 * fade + .4, Color(1, 1, 1, fade))
		"w_standing":
			# The resonance shows only where it bites: each struck threat rings as a
			# short vertical string (nodes at both ends), the target brightest.
			if pts.is_empty():
				return
			var osc: float = cos(t * TAU * 3.0) * fade
			for j in range(0, pts.size()):
				var q: Vector2 = b if j == 0 else pts[j]
				var half: float = 34.0 if j == 0 else 20.0
				var prev: Vector2 = q + Vector2(0, -half)
				for k in range(1, 9):
					var u: float = k / 8.0
					var w: Vector2 = q + Vector2(sin(u * PI) * 7.0 * osc, -half + u * half * 2.0)
					draw_line(prev, w, Color(col if j == 0 else INK, fade * (.95 if j == 0 else .6)), 1.4, true)
					prev = w
				draw_circle(q + Vector2(0, -half), 1.6, Color(ACCENT, fade))
				draw_circle(q + Vector2(0, half), 1.6, Color(ACCENT, fade))

func on_body_strike(kind: String, body_stage: int, slot: int, origin: Vector2, destination: Vector2, points: PackedVector2Array, critical: bool) -> void:
	while strikes.size() > STRIKE_CAP[perf_level]:
		strikes.pop_front()
	if BodyArsenalFx.Arsenal.handles(kind):
		return  # the named weapon draws itself from sim.arsenal
	var old: bool = legacy(body_stage)
	if old and randf() > LEGACY_STRIKE_KEEP:
		return
	strikes.append({"kind": kind, "age": 0.0, "dur": float(STRIKE_TIME.get(kind, .4)), "from": origin, "to": destination, "points": points, "crit": critical, "seed": randi() % 1000, "big": body_stage == sim.stage, "legacy": old})
	if old:
		return  # older bodies keep their mark but not the extra flash and shockwave
	match kind:
		"crystal_burst":
			build_fx.emit("shard", origin, 10, Vector2(110, 280), BodyArsenalFx.ICE, 4.5, Vector2(.35, .7))
		"quasar_jet":
			add_feedback("flash", origin, 0, 40.0, .3)
			trauma = maxf(trauma, .12)
		"chrono_snap":
			add_wave(origin, 26.0, 1.0)
			add_feedback("flash", origin, 0, 30.0, .3)
		"beam", "rail", "prism":
			add_feedback("flash", destination, 0, 26.0 if kind != "rail" else 18.0, .28)
		"ring":
			add_wave(origin, 22.0, 1.0)
		"wave":
			add_wave(origin.lerp(destination, .5), 16.0, 1.0)

func centered(text: String, pos: Vector2, size: int, color: Color, outline: bool = false) -> void:
	if quiet_text:
		return
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at: Vector2 = pos - Vector2(w * .5, -size * .35)
	if outline:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(BG, .85 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func jagged(a: Vector2, b: Vector2, seed_value: int, amp: float) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	var n: Vector2 = (b - a).orthogonal().normalized()
	for j in range(1, 7):
		var t: float = j / 7.0
		var wob: float = sin(seed_value * 1.7 + j * 2.3 + clock * 40.0) * amp * sin(t * PI)
		out.append(a.lerp(b, t) + n * wob)
	out.append(b)
	return out

func draw_strikes() -> void:
	begin_batch()
	draw_strikes_batched()
	flush_batch()

func draw_strikes_batched() -> void:
	var seen: Dictionary = {}
	for st in strikes:
		var t: float = float(st.age) / float(st.dur)
		if t < 0 or t > 1 or BodyArsenalFx.stacked(seen, str(st.kind), st.to):
			continue
		var a: Vector2 = st.from
		var b: Vector2 = st.to
		var col: Color = ACCENT if bool(st.crit) else INK
		var fade: float = (1.0 - t) * (LEGACY_GAIN if bool(st.get("legacy", false)) else 1.0)
		match str(st.kind):
			"beam":
				# Charge for a beat, then a thick lance that thins out.
				var w: float = (7.0 if bool(st.big) else 4.0) * sqrt(fade)
				draw_line(a, b, Color(col, .14 * fade), w * 4.0, true)
				stroke(a, b, Color(col, .9 * fade))
				draw_line(a, b, Color(1, 1, 1, fade), maxf(1.0, w * .3), true)
				draw_circle(b, w * 1.6, Color(1, 1, 1, fade))
				for q in st.points:
					ring(q, 6 + t * 14, Color(col, fade * .8), 1.2)
			"rail":
				# Instant slug: the hairline stops just past the last threat it went through.
				var axis_r: Vector2 = (b - a).normalized()
				var reach_r: float = 420.0
				for q in st.points:
					reach_r = maxf(reach_r, (q - a).dot(axis_r) + 60.0)
				b = a + axis_r * minf(reach_r, a.distance_to(b))
				draw_line(a, b, Color(1, 1, 1, fade), 2.2 * fade + .6, true)
				var dir: Vector2 = (b - a).normalized()
				var n: Vector2 = dir.orthogonal()
				var length: float = a.distance_to(b)
				var d: float = 30.0
				while d < length:
					var c: Vector2 = a + dir * d
					var spread: float = 4.0 + t * 16.0
					stroke(c - n * spread, c + n * spread, Color(col, fade * .35))
					d += 46.0
				ring(a, 10 + t * 40, Color(col, fade), 1.6)
			"chain":
				var pts: PackedVector2Array = st.points
				for j in range(pts.size() - 1):
					var bolt: PackedVector2Array = jagged(pts[j], pts[j + 1], int(st.seed) + j * 13, 9.0)
					draw_polyline(bolt, Color(col, .25 * fade), 5.0, true)
					draw_polyline(bolt, Color(1, 1, 1, fade), 1.4, true)
					draw_circle(pts[j + 1], 3.0 * fade + 1, Color(1, 1, 1, fade))
			"ring":
				var r: float = 240.0 * (1.0 - pow(1.0 - t, 3))
				draw_arc(a, r, 0, TAU, 96, Color(col, .9 * fade), 3.0 * fade + .5, true)
				arc_segments(a, r * .82, 0, TAU, Color(col, .35 * fade))
				for q in st.points:
					if q.distance_to(a) < r:
						draw_circle(q, 3.0 * fade, Color(1, 1, 1, fade))
			"wave":
				# Three ripple fronts roll out in a cone, each a sine-wobbled arc.
				var axis: float = (b - a).angle()
				for k in range(3):
					var p: float = clampf(t * 1.25 - k * .12, 0, 1)
					if p <= 0:
						continue
					var r: float = 560.0 * (1.0 - pow(1.0 - p, 2))
					var arc := PackedVector2Array()
					for j in range(25):
						var ang: float = axis - .38 + .76 * j / 24.0
						var wob: float = sin(j * 1.1 + clock * 18.0 + k) * 5.0 * (1.0 - p)
						arc.append(a + Vector2.from_angle(ang) * (r + wob))
					draw_polyline(arc, Color(col, (1.0 - p) * (.9 - k * .25)), 2.4 - k * .6, true)
			"prism":
				var pts: PackedVector2Array = st.points
				if pts.size() > 0:
					draw_line(a, pts[0], Color(1, 1, 1, fade), 3.0 * fade + .6, true)
					# The refracted fan picks up faint spectral-grey bands.
					for j in range(1, pts.size()):
						for k in range(3):
							var off: Vector2 = (pts[j] - pts[0]).orthogonal().normalized() * (k - 1) * 2.0
							stroke(pts[0], pts[j] + off, Color(col, fade * (.85 - k * .25)))
					shape(pts[0], 8 * (1.0 - t * .5), 3, clock * 6.0, Color(0, 0, 0, 0), Color(1, 1, 1, fade), 1.4)
			"quake":
				var bolt: PackedVector2Array = jagged(a, b, int(st.seed), 3.0)
				draw_polyline(bolt, Color(col, .5 * fade), 1.2, true)
			_:
				if str(st.kind).begins_with("w_"):
					draw_weapon_strike(st, t)
				else:
					BodyArsenalFx.strike(self, st, t)
	# Named body weapons (salvo, tide, debris rings...) are owned by the sim.
	var arsenal_started: int = Time.get_ticks_usec()
	BodyArsenalFx.draw(self)
	profile_add("arsenal", arsenal_started)
	# Gravity wells, quakes and meteors are owned by the sim; draw them from it.
	for w in sim.wells:
		var age: float = float(w.age)
		var at: Vector2 = w.pos
		match str(w.get("kind", "gravity")):
			"burn":
				# The lance's track keeps burning: a heat shimmer along the line.
				var k: float = clampf(age / float(w.dur), 0, 1)
				var to: Vector2 = w.to
				var n: Vector2 = (to - at).normalized().orthogonal()
				draw_line(at, to, Color(ACCENT, .05 * (1.0 - k)), 12.0, true)
				var segs: int = 28
				var prev: Vector2 = at
				for j in range(1, segs + 1):
					var q: Vector2 = at.lerp(to, float(j) / segs) + n * sin(j * 1.9 + clock * 26.0) * 3.0 * (1.0 - k)
					stroke(prev, q, Color(ACCENT if j % 3 else INK, .32 * (1.0 - k)))
					prev = q
			"gravity":
				var k: float = clampf(age / float(w.dur), 0, 1)
				var open: float = minf(1.0, age / .25) * (1.0 - pow(k, 6))
				var r: float = float(w.radius) * open
				if int(w.get("stage", -1)) == 3 and int(w.get("slot", -1)) == 0:
					draw_jupiter_well(at, r, open, k, bool(w.get("spot", false)))
					continue
				var well_key: String = "%d:%d" % [int(w.get("stage", -1)), int(w.get("slot", -1))]
				if WELL_STYLES.has(well_key):
					draw_well_style(str(WELL_STYLES[well_key]), at, r, open, k)
					continue
				# Space dented, seen from above: rings slide inward and bunch toward the
				# centre, light falls in along spirals, a small horizon glints at the heart.
				# No dark fill - the threats being pulled in stay readable.
				arc_segments(at, r, clock * 2.0, clock * 2.0 + TAU * .8, Color(INK, .45 * open))
				for j in range(5):
					var u: float = fposmod(j / 5.0 + clock * .45, 1.0)
					var rr: float = r * pow(1.0 - u, 1.7)
					if rr > r * .14:
						arc_segments(at, rr, 0, TAU, Color(INK, .3 * open * smoothstep(0.0, .25, u) * (1.0 - u * .4)))
				for arm in range(4):
					var prev: Vector2 = at + Vector2.from_angle(clock * 5.0 + arm * TAU / 4) * r
					for j in range(1, 14):
						var q: float = j / 13.0
						var next: Vector2 = at + Vector2.from_angle(clock * 5.0 + arm * TAU / 4 + q * 3.2) * r * (1.0 - q * .86)
						stroke(prev, next, Color(ACCENT.lerp(INK, .5), (.12 + .5 * q) * open))
						prev = next
				ring(at, r * .14, Color(ACCENT, .85 * open), 1.6)
				draw_circle(at, r * .1, Color(0, 0, 0, .55 * open))
				for j in range(10):
					var phase: float = fmod(clock * 1.6 + j * .37, 1.0)
					var ang: float = j * 2.399 + clock
					draw_circle(at + Vector2.from_angle(ang + phase * 2.0) * r * (1.0 - phase), 1.6, Color(1, 1, 1, open * phase))
			"quake":
				var quake_key: String = "%d:%d" % [int(w.get("stage", -1)), int(w.get("slot", -1))]
				for shock in range(4):
					var since: float = age - shock * .3
					if since < 0 or since > .45:
						continue
					var q: float = since / .45
					var r: float = (float(w.get("radius", 90.0)) + 40.0 * shock) * (.35 + .65 * (1.0 - pow(1.0 - q, 3)))  # a supernova draws its own size
					if since < .05:
						trauma = minf(1.0, trauma + .06)
					if QUAKE_STYLES.has(quake_key):
						# Each quake gun shakes the ground its own way (TODO 365).
						draw_quake_style(str(QUAKE_STYLES[quake_key]), at, r, q, shock, int(w.get("slot", 0)) * 7 + shock)
						continue
					if shock == 0:
						# One ring per cast: the first shock (TODO 363). The ones after it land as a
						# soft flash on the ground, so a quake reads as one blow, not a stack of rings.
						var pts := PackedVector2Array()
						for j in range(33):
							var ang: float = j * TAU / 32
							pts.append(at + Vector2.from_angle(ang) * (r + sin(j * 7.0) * 4.0 * (1.0 - q)))
						draw_polyline(pts, Color(INK, (1.0 - q) * .8), 2.0 * (1.0 - q) + .6, true)
					else:
						draw_circle(at, r, Color(INK, (1.0 - q) * .07))
					if since < .05:
						trauma = minf(1.0, trauma + .06)
			"meteor":
				if age < 0:
					continue
				var q: float = clampf(age / float(w.dur), 0, 1)
				var sky: Vector2 = at + Vector2(-140, -420)
				var head: Vector2 = sky.lerp(at, q * q)
				draw_line(sky.lerp(at, maxf(0, q * q - .18)), head, Color(INK, .5), 2.0, true)
				shape(head, 5.0, 4, clock * 9.0, INK)
				arc_segments(at, 10 + (1.0 - q) * 26, 0, TAU, Color(INK, .25 + q * .4))

func draw_swarm() -> void:
	begin_batch()
	draw_swarm_batched()
	flush_batch()

func draw_swarm_batched() -> void:
	# Micro-missiles weave on curved paths with a short smoke trail.
	for p in sim.shots:
		if not p.has("swarm"):
			continue
		var t: float = clampf(float(p.age) / float(p.duration), 0, 1)
		var j: int = int(p.swarm)
		var side: float = 1.0 if j % 2 == 0 else -1.0
		var dir: Vector2 = (Vector2(p.end) - Vector2(p.from)).normalized()
		var n: Vector2 = dir.orthogonal()
		var curve := func(u: float) -> Vector2: return Vector2(p.from).lerp(p.end, u) + n * side * sin(u * PI) * (24.0 + j * 9.0)
		var head: Vector2 = curve.call(t)
		var back: Vector2 = curve.call(maxf(0, t - .04))
		for k in range(1, 3 if reduced_effects else 6):
			var puff: Vector2 = curve.call(maxf(0, t - k * .035))
			shape(puff, 1.6 + k * .35, 5, k, Color(GREY, .28 - k * .045))
		var heading: Vector2 = (head - back).normalized() if head != back else dir
		var col: Color = ACCENT if bool(p.crit) else INK
		shape_squash(head, 3.4, 3, 0.0, col, 1.5, .8, heading.angle())

# ================= Doomsday weapons =================

func on_ultimate_fired(kind: String, point: Vector2) -> void:
	ultimate_art.fired(kind, sim.enemies, sim.defense_position())
	var subtitles: Dictionary = {"nuke": TranslationServer.translate("半径 300 · 一切蒸发"), "photoid": TranslationServer.translate("光速粒子打击"), "droplet": TranslationServer.translate("瞬时贯穿 · 无可阻挡"), "foil": TranslationServer.translate("维度压缩 · 2D → 1D"), "fourier": "f(θ) = Σ c · e^(inθ)", "prime": "2 · 3 · 5 · 7 · 11 · 13 · 17 · 19 · 23 · 29", "mandelbrot": "z → z² + c", "lightspeed": "c = 299,792 km/s → 16.7 km/s", "pi": "π = 3.14159265… → 3", "strings": "11D → 4D"}
	# The HUD overlay carries the title card; the field keeps a quiet subtitle.
	banner = {}
	punch = maxf(punch, .5)
	if kind == "prime" and ulam.is_empty():
		# An Ulam spiral of primes: the maths the strike is drawn from.
		var x: int = 0
		var y: int = 0
		var dx: int = 1
		var dy: int = 0
		var leg: int = 1
		var walked: int = 0
		var turns: int = 0
		for n in range(1, 1600):
			if is_prime(n):
				ulam.append(Vector2(x, y))
			x += dx
			y += dy
			walked += 1
			if walked == leg:
				walked = 0
				var tmp: int = dx
				dx = -dy
				dy = tmp
				turns += 1
				if turns % 2 == 0:
					leg += 1

func is_prime(n: int) -> bool:
	if n < 2:
		return false
	var d: int = 2
	while d * d <= n:
		if n % d == 0:
			return false
		d += 1
	return true

func on_ultimate_impact(kind: String, point: Vector2) -> void:
	if kind == "lightspeed":
		var spots: Array = []
		for e in sim.enemies:
			spots.append(Vector2(e.pos))
		ultimate_art.spectral_burst(spots)
	trauma = 1.0
	punch = 1.2
	slowmo_request = true
	add_wave(point, 60.0, 1.6)
	add_wave(point, 40.0, 2.2)
	if kind == "nuke":
		add_feedback("flash", point, 0, 420.0, .9)

func on_prime_strike(prime: int, points: PackedVector2Array) -> void:
	prime_marks.append({"p": prime, "points": points, "age": 0.0})
	trauma = maxf(trauma, .25 + prime / 29.0 * .4)
	punch = maxf(punch, .2 + prime / 29.0 * .6)
	for q in points:
		add_wave(q, 10.0, .7)

func on_flattened(point: Vector2, radius: float, sides: int, heading: float, members: int) -> void:
	ultimate_art.flattened(point, radius, sides, heading, members)

func on_droplet_pass(points: PackedVector2Array) -> void:
	ultimate_art.droplet_passed(points)
	trauma = .8
	punch = 1.1
	add_wave(sim.defense_position(), 55.0, 1.2)
	add_feedback("flash", sim.defense_position(), 0, 160.0, .35)
	for i in range(0, points.size(), maxi(1, points.size() / 10)):
		add_wave(points[i], 16.0, .9)

func on_droplet_shatter(point: Vector2, radius: float, pieces: int, boss: bool) -> void:
	ultimate_art.droplet_shattered(point, radius, pieces, boss)
	# Every detonation lands: a ripple and a kick, stacking into a barrage.
	add_wave(point, 60.0 if boss else 20.0, 1.6 if boss else .8)
	trauma = minf(1.0, maxf(trauma, .45) + (.25 if boss else .03))
	punch = maxf(punch, .55 if boss else .3)

func on_droplet_arrive(point: Vector2) -> void:
	# The instant it is already there: white-out, a hard shake and a held frame.
	trauma = 1.0
	punch = 1.6
	add_wave(point, 70.0, 1.6)
	add_wave(sim.defense_position(), 45.0, 1.4)
	add_feedback("flash", point, 0, 220.0, .5)

func on_fourier_tour(points: PackedVector2Array, fractions: PackedFloat32Array) -> void:
	ultimate_art.fourier_tour_set(points, fractions, sim.defense_position())

func on_fourier_hit(point: Vector2, index: int, total: int) -> void:
	ultimate_art.fourier_struck(point, index, total)
	add_wave(point, 16.0, .8)
	punch = maxf(punch, .28)
	trauma = maxf(trauma, .16)

func on_string_snap(points: PackedVector2Array) -> void:
	ultimate_art.strings_snapped(points)

func animate_ultimates(delta: float) -> void:
	var presentation_delta: float = 0.0 if sim != null and sim.paused else delta
	ultimate_art.animate(presentation_delta, sim)
	# Dimensional resonance: the shaking extra dimensions ripple the whole grid.
	if sim != null and not sim.ult.is_empty() and str(sim.ult.kind) == "strings":
		var su: float = float(sim.ult.age)
		if su > sim.STRINGS_REVEAL * .6 and su < sim.STRINGS_IMPACT:
			string_pulse -= delta
			var res: float = ultimate_art.string_resonance(su)
			if string_pulse <= 0:
				string_pulse = .42 - res * .3
				add_wave(sim.defense_position(), 10.0 + res * 30.0, 1.2)
			trauma = maxf(trauma, .12 + res * .45)
	# The photoid bends space-time as it passes: the grid ripples along its path.
	if sim != null and not sim.ult.is_empty() and str(sim.ult.kind) == "photoid":
		var u: float = float(sim.ult.age)
		if u > .6 and u < sim.PHOTOID_IMPACT:
			photoid_ripple -= delta
			if photoid_ripple <= 0:
				photoid_ripple = .07
				add_wave(photoid_head(u), 9.0, .8)
			trauma = maxf(trauma, .25 * clampf((u - 1.4) / .8, 0, 1))
	for i in range(strikes.size() - 1, -1, -1):
		strikes[i].age = float(strikes[i].age) + delta
		if float(strikes[i].age) > float(strikes[i].dur):
			strikes.remove_at(i)
	for i in range(prime_marks.size() - 1, -1, -1):
		prime_marks[i].age = float(prime_marks[i].age) + presentation_delta
		if float(prime_marks[i].age) > .9:
			prime_marks.remove_at(i)

const PHOTOID_START := Vector2(70, 40)
var photoid_ripple: float = 0.0
var string_pulse: float = 0.0

func photoid_head(u: float) -> Vector2:
	var hit_t: float = sim.PHOTOID_IMPACT
	var p: float = clampf((u - .6) / (hit_t - .6), 0, 1)
	return PHOTOID_START.lerp(sim.ult.get("point", Vector2(500, 325)), pow(p, 2.6))

func ease_out(t: float, power: float = 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0, 1), power)

var ult_flash: float = 0.0

func draw_ultimate() -> void:
	ult_flash = 0.0
	var core_at: Vector2 = sim.defense_position()
	ultimate_art.draw_remnants(self)
	if sim.ult.is_empty():
		if sim.grace > 0 and sim.mode == "wave":
			var g: float = clampf(sim.grace / sim.STAGE_GRACE, 0, 1)
			draw_arc(core_at, 96, -PI / 2, -PI / 2 + TAU * g, 64, Color(INK, .6), 2.0, true)
			centered(TranslationServer.translate("新防线部署中 · 剩余 %.1f s") % sim.grace, core_at + Vector2(0, 122), 13, Color(GREY, .9))
		if sim.spawn_hold > 0 and sim.mode in ["wave", "boss"]:
			var k: float = clampf(sim.spawn_hold / 5.0, 0, 1)
			draw_arc(core_at, 96, -PI / 2, -PI / 2 + TAU * k, 64, Color(INK, .7), 2.0, true)
			centered(TranslationServer.translate("敌方信号消失 · %.1f s") % sim.spawn_hold, core_at + Vector2(0, 122), 13, Color(GREY, .9))
		return
	var kind: String = sim.ult.kind
	var u: float = float(sim.ult.age)
	var at: Vector2 = sim.ult.point
	match kind:
		"nuke":
			var hit_t: float = sim.NUKE_IMPACT
			if u < hit_t:
				# Launch flare, then a warhead climbing an arc with a thick smoke trail
				# while lock rings tighten round the target and the countdown runs.
				# TODO 379: the silo opens over the core first (NUKE_DOORS), smoke boils out of the
				# shaft, then the warhead leaves on a column of fire.
				var k: float = clampf((u - NUKE_DOORS) / (hit_t - NUKE_DOORS), 0, 1)
				var e: float = k * k * (3.0 - 2.0 * k)
				var ctrl: Vector2 = core_at.lerp(at, .5) + Vector2(0, -300)
				var head: Vector2 = core_at.lerp(ctrl, e).lerp(ctrl.lerp(at, e), e)
				draw_silo(core_at, u)
				if u > NUKE_DOORS and not nuke_lifted:
					nuke_lifted = true
					trauma = maxf(trauma, .45)
					punch = maxf(punch, .5)
				if u > NUKE_DOORS and u < NUKE_DOORS + .4:
					var f: float = 1.0 - (u - NUKE_DOORS) / .4
					draw_circle(core_at, 40.0 * f + 8.0, Color(1, 1, 1, .6 * f))
				for j in range(34):
					var g: float = maxf(0, e - j * .016)
					if g <= 0.0:
						break
					var q: Vector2 = core_at.lerp(ctrl, g).lerp(ctrl.lerp(at, g), g)
					var spread: float = j * 1.1
					q += Vector2(sin(j * 1.7 + clock * 3.0), cos(j * 1.3)) * spread
					draw_circle(q, 3.0 + j * .55, Color(GREY, .38 * (1.0 - j / 34.0)))
				var dir: Vector2 = (ctrl.lerp(at, e) - core_at.lerp(ctrl, e)).normalized() if k > 0.0 else Vector2.UP
				if k > 0.0:
					var side: Vector2 = dir.orthogonal()
					# Exhaust: a long amber flame with a white heart, flickering.
					var flame: float = 22.0 + 8.0 * sin(clock * 47.0)
					draw_colored_polygon(PackedVector2Array([head - dir * 10.0 + side * 5.0, head - dir * (10.0 + flame), head - dir * 10.0 - side * 5.0]), Color(ACCENT, .85))
					draw_colored_polygon(PackedVector2Array([head - dir * 10.0 + side * 2.6, head - dir * (10.0 + flame * .55), head - dir * 10.0 - side * 2.6]), Color(1, 1, 1, .95))
					# The warhead: nose, body, fins.
					draw_colored_polygon(PackedVector2Array([head + dir * 16.0, head + dir * 8.0 + side * 4.5, head - dir * 9.0 + side * 4.5, head - dir * 9.0 - side * 4.5, head + dir * 8.0 - side * 4.5]), Color.WHITE)
					draw_colored_polygon(PackedVector2Array([head - dir * 3.0 + side * 4.5, head - dir * 11.0 + side * 9.0, head - dir * 10.0 + side * 4.5]), Color(GREY, 1.0))
					draw_colored_polygon(PackedVector2Array([head - dir * 3.0 - side * 4.5, head - dir * 11.0 - side * 9.0, head - dir * 10.0 - side * 4.5]), Color(GREY, 1.0))
					draw_line(head + dir * 6.0 + side * 4.5, head + dir * 6.0 - side * 4.5, Color(ACCENT, .9), 1.6, true)
				for j in range(3):
					var r: float = lerpf(170.0 - j * 34, 16.0, ease_out(k, 2))
					draw_arc(at, r, clock * (2 + j), clock * (2 + j) + TAU * .7, 48, Color(ACCENT, .35 + k * .55), 1.6, true)
				draw_line(at + Vector2(-26, 0), at + Vector2(26, 0), Color(ACCENT, .8), 1.0, true)
				draw_line(at + Vector2(0, -26), at + Vector2(0, 26), Color(ACCENT, .8), 1.0, true)
				centered("NUCLEAR  ·  T-%.2f" % (hit_t - u), at + Vector2(0, -190), 14, Color(ACCENT, .95), true)
				if hit_t - u < .18:
					draw_circle(at, 30.0 * (1.0 - (hit_t - u) / .18), Color(1, 1, 1, .9))
			else:
				var n: float = u - hit_t
				var flash: float = pow(maxf(0, 1.0 - n / .45), 2)
				var fb: float = 300.0 * ease_out(n / .5)
				var fade: float = clampf(1.0 - (n - .3) / 1.9, 0, 1)
				nuke_lifted = false
				# The blast front runs on past the kill radius across the whole field.
				var reach: float = sim.spawn_rect.grow(300).size.length()
				var front: float = clampf(n / 1.1, 0.0, 1.0)
				var front_r: float = 300.0 + (reach - 300.0) * (1.0 - pow(1.0 - front, 2.0))
				if front < 1.0:
					draw_arc(at, front_r, 0, TAU, 160, Color(1, 1, 1, .1 * (1.0 - front)), 46.0 * (1.0 - front) + 4.0, true)
					draw_arc(at, front_r, 0, TAU, 160, Color(1, 1, 1, .75 * (1.0 - front)), 3.5 * (1.0 - front) + 1.0, true)
					draw_arc(at, front_r * .93, 0, TAU, 160, Color(ACCENT, .35 * (1.0 - front)), 2.0, true)
				# Scorched ground where everything vaporised, its rim still glowing.
				var scorch: float = clampf(1.0 - (n - .4) / 1.9, 0.0, 1.0) * smoothstep(0.0, .25, n)
				draw_circle(at, 300.0, Color(0, 0, 0, .3 * scorch))
				draw_arc(at, 300.0, 0, TAU, 128, Color(ACCENT, .55 * scorch), 2.5, true)
				draw_arc(at, 292.0, 0, TAU, 128, Color(HOT, .25 * scorch), 6.0, true)
				# The fireball, filled: amber shell, white heart.
				draw_circle(at, fb * .8, Color(1.0, .78, .4, .38 * fade * (1.0 - n * .3)))
				draw_circle(at, fb, Color(INK, .22 * fade))
				draw_circle(at, fb * .55, Color(1, 1, 1, .35 * fade))
				draw_arc(at, fb, 0, TAU, 128, Color(1, 1, 1, fade), 3.0, true)
				for j in range(3):
					var r: float = 300.0 + n * 700.0 * (1.0 + j * .35)
					draw_arc(at, r, 0, TAU, 128, Color(INK, fade * (.6 - j * .15)), 2.0 - j * .5, true)
				# Stylised mushroom: a rising stem and a spreading cap.
				var rise: float = ease_out(n / 1.4)
				var top: Vector2 = at + Vector2(0, -230 * rise)
				for j in range(9):
					var off: float = (j - 4) * 7.0 * (1.0 - rise * .4)
					var wob: float = sin(clock * 8.0 + j) * 3.0
					draw_line(at + Vector2(off, 0), top + Vector2(off * .6 + wob, 0), Color(INK, fade * .45), 1.2, true)
				draw_set_transform(top, 0, Vector2(1.0, .32))
				draw_arc(Vector2.ZERO, 40 + 120 * rise, 0, TAU, 64, Color(1, 1, 1, fade * .8), 3.0, true)
				draw_arc(Vector2.ZERO, 20 + 70 * rise, 0, TAU, 48, Color(1, 1, 1, fade * .4), 2.0, true)
				draw_set_transform(Vector2.ZERO)
				for j in range(36):
					var ang: float = j * TAU / 36 + .1
					var r0: float = fb * .9
					var r1: float = r0 + 40 + n * 260
					draw_line(at + Vector2.from_angle(ang) * r0, at + Vector2.from_angle(ang) * r1, Color(INK, fade * .35), 1.0, true)
				ult_flash = flash * .92
		"photoid":
			var hit_t: float = sim.PHOTOID_IMPACT
			var origin: Vector2 = PHOTOID_START
			if u < hit_t:
				# 1) It materialises: a point of light with cross spikes and a label.
				var appear: float = ease_out(u / .6)
				var p: float = clampf((u - .6) / (hit_t - .6), 0, 1)
				var head: Vector2 = photoid_head(u)
				var speed: float = pow(p, 1.6)
				# 2) The predicted path to the target, marching amber dashes.
				var to_go: float = head.distance_to(at)
				var dash_dir: Vector2 = (at - head).normalized()
				var d: float = fmod(clock * 120.0, 18.0)
				while d < to_go - 10.0:
					draw_line(head + dash_dir * d, head + dash_dir * minf(d + 8.0, to_go), Color(ACCENT, .55 * appear), 1.2, true)
					d += 18.0
				for j in range(3):
					var r: float = lerpf(120.0 - j * 26, 14.0, ease_out(p, 2))
					draw_arc(at, r, -clock * (2 + j), -clock * (2 + j) + TAU * .7, 48, Color(ACCENT, .3 + p * .6), 1.4, true)
				centered("T-%.2f" % (hit_t - u), at + Vector2(0, -150), 14, Color(ACCENT, .9 * appear), true)
				# 3) The trail: faint from the origin, white-hot near the head, with afterimages.
				draw_line(origin, head, Color(INK, .18 + .3 * speed), 1.0, true)
				draw_line(origin.lerp(head, maxf(0, 1.0 - .12 - speed * .25)), head, Color(1, 1, 1, .95), 2.2, true)
				for j in range(1, 6):
					var ghost: Vector2 = photoid_head(u - j * .05)
					draw_circle(ghost, 3.0 - j * .4, Color(1, 1, 1, .45 - j * .07))
				var spike: float = 14.0 + 70.0 * appear * (.5 + speed)
				draw_line(head - Vector2(spike, 0), head + Vector2(spike, 0), Color(1, 1, 1, .8), 1.2, true)
				draw_line(head - Vector2(0, spike * .7), head + Vector2(0, spike * .7), Color(1, 1, 1, .8), 1.2, true)
				draw_line(head - Vector2(spike, spike) * .3, head + Vector2(spike, spike) * .3, Color(1, 1, 1, .4), 1.0, true)
				draw_line(head - Vector2(spike, -spike) * .3, head + Vector2(spike, -spike) * .3, Color(1, 1, 1, .4), 1.0, true)
				draw_circle(head, 4.0 + 2.0 * sin(clock * 30.0) * (1.0 - p), Color.WHITE)
				for j in range(2):
					var rr: float = fmod(u * 1.6 + j * .5, 1.0)
					draw_arc(head, 6.0 + rr * 40.0, 0, TAU, 32, Color(1, 1, 1, (1.0 - rr) * .5 * (1.0 - p)), 1.0, true)
				# 4) Telemetry riding next to it.
				var c_speed: float = lerpf(.31, .999, pow(p, .8))
				ink_outlined(TranslationServer.translate("光粒 · PHOTOID"), head + Vector2(18, -22), Color(1, 1, 1, appear), 13)
				ink_outlined("v = %.3f c" % c_speed, head + Vector2(18, -6), Color(ACCENT, appear), 12)
			else:
				var n: float = u - hit_t
				var flash: float = pow(maxf(0, 1.0 - n / .5), 2)
				var fade: float = clampf(1.0 - n / 1.5, 0, 1)
				for j in range(64):
					var ang: float = j * TAU / 64 + sin(j * 3.1) * .05
					var reach_len: float = 80 + ease_out(n / .6) * (900 + (j % 5) * 60)
					draw_line(at + Vector2.from_angle(ang) * reach_len * .2, at + Vector2.from_angle(ang) * reach_len, Color(1, 1, 1, fade * (.25 + (j % 3) * .2)), 1.0, true)
				draw_arc(at, ease_out(n / 1.2) * 900, 0, TAU, 160, Color(1, 1, 1, fade), 2.5, true)
				ult_flash = flash
		"foil", "prime", "lightspeed", "pi", "droplet", "fourier", "mandelbrot", "strings":
			ultimate_art.draw(self, kind, u, at)

# ================= Boss presence and escorts =================

func on_boss_launched(point: Vector2, count: int) -> void:
	add_wave(point, 18.0 + count, 1.1)
	add_feedback("burst", point, 1, 140.0, .6)
	trauma = maxf(trauma, .18)

func boss_aura(p: Vector2, r: float, stage: int, flash: float) -> void:
	# Every boss carries its scale's own signature, so it never reads as just a bigger star.
	var t: float = clock
	var kind: String = str(sim.catalog.stages[stage].boss_kind)
	var none := Color(0, 0, 0, 0)
	# Shared: a slow pressure pulse that radiates from every boss.
	for j in range(3):
		var k: float = fposmod(t * .45 + j / 3.0, 1.0)
		draw_arc(p, r * (1.1 + k * 1.9), 0, TAU, 72, Color(WARN if sim.enraged else INK, (1.0 - k) * (.4 if sim.enraged else .22)), 1.5, true)
	match kind:
		"asteroid":
			# CHIRON: burning entry, a fire cone streaming behind and debris tumbling round it.
			for j in range(14):
				var w: float = (j - 6.5) / 6.5
				var reach: float = r * (2.2 + .9 * sin(t * 7.0 + j * 1.7))
				var base: Vector2 = p + Vector2(w * r * .8, -r * .4)
				draw_line(base, base + Vector2(w * r * .4, -reach), Color(ACCENT.lerp(INK, absf(w)), .35 * (1.0 - absf(w))), 3.0, true)
			for j in range(9):
				var a: float = t * (.9 + j * .07) + j * 2.1
				var q: Vector2 = p + Vector2(cos(a) * r * 1.5, sin(a) * r * .7)
				shape(q, 4.0 + (j % 3) * 2.0, 4 + j % 3, t * 2.0 + j, GREY)
			for j in range(5):
				var a: float = j * 1.3 + .4
				stroke(p + Vector2.from_angle(a) * r * .2, p + Vector2.from_angle(a + .3) * r * .85, Color(ACCENT, .55 + .3 * sin(t * 5.0 + j)))
		"planet":
			# NOMAD: an atmosphere halo, tidal ripples and a ring of captured moonlets.
			draw_circle(p, r * 1.18, Color(INK, .06))
			draw_arc(p, r * 1.18, 0, TAU, 72, Color(INK, .35), 2.0, true)
			for j in range(6):
				var a: float = t * .35 + j * TAU / 6
				var q: Vector2 = p + Vector2(cos(a) * r * 1.9, sin(a) * r * .9)
				draw_circle(q, 7.0, SHADE)
				draw_arc(q, 7.0, 0, TAU, 20, INK, 1.5, true)
				draw_circle(q + Vector2(2, -2), 1.6, GREY)
			draw_arc(p, r * 1.9, 0, TAU, 96, Color(INK, .12), 1.0, true)
		"mothership":
			# LEVIATHAN: a flickering hex shield, three engine plumes and hangar lights.
			var shield := ngon(6, r * 1.45, t * .1, p)
			shield.append(shield[0])
			draw_polyline(shield, Color(INK, .25 + .2 * absf(sin(t * 6.0)) + flash * .5), 2.0, true)
			for i in range(6):
				draw_line(p, shield[i], Color(INK, .06), 1.0, true)
			for j in range(3):
				var x: float = (j - 1) * r * .45
				var reach: float = r * (1.0 + .3 * sin(t * 12.0 + j))
				draw_line(p + Vector2(x, -r * .7), p + Vector2(x, -r * .7 - reach), Color(ACCENT, .5), 6.0, true)
				draw_line(p + Vector2(x, -r * .7), p + Vector2(x, -r * .7 - reach * .6), Color.WHITE, 2.0, true)
			for j in range(8):
				var on: bool = fposmod(t * 3.0 + j * .37, 1.0) < .5
				draw_circle(p + Vector2((j - 3.5) * r * .2, r * .62), 2.6, ACCENT if on else DIM)
		"star":
			# VESPER: an unstable corona, looping flares and a heat shimmer.
			for j in range(24):
				var a: float = j * TAU / 24 + t * .2
				var reach: float = r * (.35 + .3 * absf(sin(t * 3.0 + j * 1.9)))
				draw_line(p + Vector2.from_angle(a) * r * 1.05, p + Vector2.from_angle(a) * (r * 1.05 + reach), Color(ACCENT, .55), 2.0, true)
			for j in range(3):
				var a0: float = t * (.5 + j * .2) + j * 2.1
				var arc_r: float = r * (1.3 + .15 * j)
				draw_arc(p + Vector2.from_angle(a0) * r * .9, arc_r * .5, a0 - 1.2, a0 + 1.2, 24, Color(ACCENT, .7), 2.5, true)
			draw_circle(p, r * 1.6, Color(ACCENT, .05 + .03 * sin(t * 4.0)))
		"cathedral":
			# CATHEDRAL: counter-rotating arches, spires casting beams, a drone halo.
			for j in range(4):
				var rr: float = r * (1.25 + j * .28)
				var spin: float = t * (.3 if j % 2 == 0 else -.25) + j
				for k in range(3):
					var a: float = spin + k * TAU / 3
					draw_arc(p, rr, a, a + 1.4, 32, Color(INK, .45 - j * .08), 2.0, true)
			for j in range(5):
				var a: float = -PI / 2 + (j - 2) * .45
				var top: Vector2 = p + Vector2.from_angle(a) * r * 1.4
				draw_line(p + Vector2.from_angle(a) * r * .8, top, INK, 2.5, true)
				draw_line(top, top + Vector2.from_angle(a) * 220.0, Color(INK, .08 + .06 * sin(t * 4.0 + j)), 6.0, true)
			for j in range(12):
				var a: float = t * .6 + j * TAU / 12
				shape(p + Vector2.from_angle(a) * r * 2.3, 3.5, 4, a, Color(INK, .7))
		"dwarf":
			# CERES: three thruster plumes shove it forward; alien tugs ride alongside.
			for j in range(3):
				var a: float = -PI * .5 + (j - 1) * .62
				var tip: Vector2 = p + Vector2.from_angle(a) * r * 1.42
				var reach: float = r * (1.0 + .35 * sin(t * 14.0 + j * 2.0))
				draw_line(tip, tip + Vector2.from_angle(a) * reach, Color(ACCENT, .45), 7.0, true)
				draw_line(tip, tip + Vector2.from_angle(a) * reach * .6, Color.WHITE, 2.0, true)
				for k in range(4):
					var puff: float = fposmod(t * 1.6 + k * .25 + j * .1, 1.0)
					draw_circle(tip + Vector2.from_angle(a) * reach * (.6 + puff * 1.2), 2.0 + puff * 5.0, Color(GREY, .3 * (1.0 - puff)))
			for j in range(5):
				var a: float = t * .5 + j * TAU / 5
				var q: Vector2 = p + Vector2(cos(a) * r * 1.8, sin(a) * r * .8)
				shape(q, 4.5, 3, a + PI * .5, INK)
				draw_line(q, p + (q - p) * .62, Color(INK, .12), 1.0, true)
		"cigar":
			# 'OUMUAMUA: silent probe sweeps, and data glyphs orbiting in rings.
			for j in range(2):
				var a: float = t * (.7 + j * .4) + j * PI
				var dir := Vector2.from_angle(a)
				draw_line(p, p + dir * r * 4.5, Color(INK, .07), 26.0, true)
				draw_line(p, p + dir * r * 4.5, Color(INK, .35), 1.0, true)
			for j in range(3):
				var rr: float = r * (1.9 + j * .45)
				for k in range(10 + j * 4):
					var a: float = k * TAU / (10 + j * 4) + t * (.3 - j * .12)
					var q: Vector2 = p + Vector2(cos(a) * rr, sin(a) * rr * .55)
					if (k + j) % 3 == 0:
						draw_line(q - Vector2(3, 0), q + Vector2(3, 0), Color(INK, .5), 1.0, true)
					else:
						draw_circle(q, 1.3, Color(INK, .45))
		"magnetar":
			# MAGNETAR: starquake rings and a hard X-ray flicker.
			for j in range(3):
				var k: float = fposmod(t * .8 + j / 3.0, 1.0)
				var quake := PackedVector2Array()
				for q in range(41):
					var a: float = q * TAU / 40
					quake.append(p + Vector2.from_angle(a) * r * (1.0 + k * 2.6) * (1.0 + sin(a * 9.0 + t * 6.0) * .03))
				draw_polyline(quake, Color(INK, (1.0 - k) * .45), 1.4, true)
			var flick: float = pow(absf(sin(t * 7.3)), 18.0)
			draw_circle(p, r * 1.3, Color(1, 1, 1, .05 + flick * .12))
		"brane":
			# Interference: where the two membranes press, fringes race toward us.
			var core: Vector2 = sim.defense_position()
			var toward: float = (core - p).angle()
			var contact: Vector2 = p + Vector2.from_angle(toward) * r * 1.25
			for j in range(7):
				var k: float = fposmod(t * .5 + j / 7.0, 1.0)
				draw_arc(contact, 12.0 + k * r * 2.2, toward - 1.0, toward + 1.0, 40, Color(ACCENT if j % 2 == 0 else INK, (1.0 - k) * .45), 1.4, true)
			draw_circle(contact, 5.0 + sin(t * 6.0) * 1.5, Color(1, 1, 1, .8))
		"rift", _:
			# THE SILENCE: cracks in space reaching out, light falling inward.
			for j in range(9):
				var a: float = j * TAU / 9 + sin(t * .3 + j) * .2
				var pts := PackedVector2Array([p + Vector2.from_angle(a) * r * .5])
				var cur: float = r * .5
				for k in range(5):
					cur += r * (.25 + .1 * sin(j * 3.0 + k))
					pts.append(p + Vector2.from_angle(a + sin(j * 7.0 + k * 2.3) * .18) * cur)
				draw_polyline(pts, Color(INK, .55 + .3 * sin(t * 2.0 + j)), 1.5, true)
			for j in range(30):
				var k: float = fposmod(t * .5 + j * .033, 1.0)
				var a: float = j * 2.399
				draw_circle(p + Vector2.from_angle(a + k) * r * (3.0 - 2.5 * k), 1.6, Color(INK, k))
			draw_circle(p, r * .9, Color(0, 0, 0, .5))

func draw_escort(e: Dictionary, p: Vector2, flash: float) -> void:
	if e.has("crust"):
		draw_crust(e, p, flash)
		return
	if e.has("sat"):
		draw_satellite(e, p, flash)
		return
	var stage: int = int(e.escort)
	var kind: String = str(sim.catalog.stages[clampi(stage, 0, sim.LAST_STAGE)].boss_kind)
	var heading: float = (Vector2(e.end) - Vector2(e.start)).angle()
	var dir := Vector2.from_angle(heading)
	var born: float = float(e.age)
	var appear: float = pop(born)
	var t: float = clock + int(e.seed)
	var col: Color = INK.lerp(Color.WHITE, flash)
	var none := Color(0, 0, 0, 0)
	var s: float = 9.0 * appear
	var dk: float = doppler_k()
	if dk > .01:
		col = doppler_tint(col, p, dir, dk)
		doppler_ghosts(p, s * 1.1, dir, dk)
	match kind:
		"asteroid":
			stroke(p, p - dir * 26.0, Color(ACCENT, .55))
			shape(p, s, 5, t * 2.0, col)
		"planet":
			draw_circle(p, s, SHADE)
			draw_arc(p, s, 0, TAU, 20, col, 1.5, true)
			draw_circle(p + Vector2(2, -2), 2.0, GREY)
		"mothership", "dwarf":
			var nrm := dir.orthogonal()
			draw_colored_polygon(PackedVector2Array([p + dir * s * 1.4, p - dir * s * .8 + nrm * s, p - dir * s * .4, p - dir * s * .8 - nrm * s]), col)
			draw_circle(p - dir * s * .7, 2.2 + sin(t * 20.0), ACCENT)
		"star":
			var glow_col: Color = doppler_tint(ACCENT, p, dir, dk)
			draw_circle(p, s * 1.6, Color(glow_col, .15))
			draw_circle(p, s * .8, glow_col.lerp(Color.WHITE, flash))
			draw_arc(p, s * 1.2, t * 3.0, t * 3.0 + 4.0, 16, Color(ACCENT, .7), 1.5, true)
		"cigar":
			# Comets shed by the visitor: head, coma and a tail streaming behind.
			draw_line(p, p - dir * s * 4.0, Color(INK, .45), 2.0, true)
			draw_line(p, p - (dir + dir.orthogonal() * .3).normalized() * s * 3.0, Color(INK, .25), 3.0, true)
			draw_circle(p, s * .55, col)
			draw_arc(p, s * .95, 0, TAU, 16, Color(INK, .4), 1.0, true)
		"magnetar":
			# Plasma knots threaded on a field line.
			draw_circle(p, s * .6, col)
			draw_arc(p, s * 1.3, t * 4.0, t * 4.0 + 2.2, 14, Color(INK, .7), 1.4, true)
			draw_arc(p, s * 1.3, t * 4.0 + PI, t * 4.0 + PI + 2.2, 14, Color(INK, .7), 1.4, true)
		"brane":
			# Baby universes budding off the other brane.
			draw_circle(p, s * 1.1, Color(BG, .9))
			draw_arc(p, s * 1.1 * (1.0 + .08 * sin(t * 7.0)), 0, TAU, 20, col, 1.6, true)
			draw_circle(p, 1.6, Color(ACCENT, .9))
		"cathedral":
			shape(p, s, 4, PI / 4, none, col, 1.6)
			draw_arc(p, s * 1.5, t * 2.0, t * 2.0 + 3.6, 16, Color(INK, .6), 1.2, true)
			draw_circle(p, 2.0, col)
		"rift":
			# Primordial black holes (TODO 468): a dark point, its thin ring and a bent light arc.
			draw_circle(p, s * .75, Color(0, 0, 0, .95))
			draw_arc(p, s * .75, 0, TAU, 20, col, 1.4, true)
			draw_arc(p, s * 1.3, t * 3.0, t * 3.0 + 3.0, 16, Color(INK, .6), 1.2, true)
			draw_circle(p + Vector2.from_angle(t * 3.0 + 1.5) * s * 1.3, 1.5, col)
		_:
			var shard := PackedVector2Array([p + dir * s * 1.6, p + dir.orthogonal() * s * .6, p - dir * s * .9, p - dir.orthogonal() * s * .5])
			draw_colored_polygon(shard, Color(0, 0, 0, .85))
			shard.append(shard[0])
			draw_polyline(shard, col, 1.3, true)
	# A thin tether back toward where its boss launched it, for the first second.
	if born < 1.0:
		stroke(p, Vector2(e.start), Color(INK, .25 * (1.0 - born)))
	var danger: float = float(e.age) / float(e.lifetime)
	if danger > .7:
		draw_arc(p, 16.0, -PI * .5, -PI * .5 + TAU * danger, 24, Color(ACCENT, .85), 1.5, true)

# ================= Boss skills =================
var skill_pop: Dictionary = {}
var phase_dark: float = 0.0  # the field dims while a colossus changes form
const WARN := Color("ff5a47")

func on_boss_skill(event: String, kind: String, point: Vector2) -> void:
	var name: String = TranslationServer.translate(str(sim.SKILL_NAMES.get(kind, "")))
	var big: bool = sim.BossMoves.is_big(kind)
	match event:
		"windup":
			skill_pop = {"text": name, "sub": TranslationServer.translate("点击高亮弱点 · 集火打断技能") if big else "BOSS SKILL", "age": 0.0, "col": WARN if big else ACCENT, "above": big}
			trauma = maxf(trauma, .35 if big else .2)
		"fire":
			trauma = maxf(trauma, .75 if big else .55)
			punch = maxf(punch, .65 if big else .5)
			add_wave(point, 40.0, 1.4)
			if kind in ["siege_beam", "siege_beam_ii"]:
				add_feedback("flash", sim.defense_position(), 0, 260.0, .5)
		"broken":
			skill_pop = {"text": "成功打断！", "sub": (TranslationServer.translate("弱点暴露 · 受到伤害 ×2 · 撞击倒计时暂停") if big else name + "  ·  INTERRUPTED"), "age": 0.0, "col": INK, "above": big}
			add_feedback("burst", point, 0, 260.0 if big else 220.0, .7)
			add_wave(point, 30.0, 1.0)
			punch = maxf(punch, .8 if big else .6)
			if big:
				slowmo_request = true
		"phase":
			# A change of form: the field dims, time drags, the boss announces its new shape.
			var n: int = int(kind)
			var form: String = TranslationServer.translate(sim.BossMoves.phase_name(sim.stage, n))
			skill_pop = {"text": TranslationServer.translate("第三形态" if n >= 3 else "第二形态"), "sub": form if form != "" else "PHASE %d" % n, "age": 0.0, "col": WARN, "above": true}
			phase_dark = sim.BossMoves.PHASE_TRANSFORM
			slowmo_request = true
			trauma = maxf(trauma, .8)
			punch = maxf(punch, .7)
			add_wave(point, 70.0, 1.8)
			add_feedback("burst", point, 0, 320.0, .8)
		"sat_down":
			skill_pop = {"text": TranslationServer.translate("卫星击落"), "sub": TranslationServer.translate("这一侧不再甩出碎块"), "age": 0.0, "col": INK, "above": true}
			add_feedback("burst", point, 0, 200.0, .7)
			add_wave(point, 36.0, 1.2)
			trauma = maxf(trauma, .5)
			punch = maxf(punch, .5)
		"struck":
			trauma = maxf(trauma, .6)
			punch = maxf(punch, .5)
			add_feedback("flash", sim.defense_position(), 0, 170.0, .35)
		"enrage":
			# Chapters with phases announce the change of form instead (the "phase" event).
			trauma = maxf(trauma, .7)
			add_wave(point, 55.0, 1.6)
			if sim.BossMoves.phases(sim.stage) < 2:
				skill_pop = {"text": "狂暴", "sub": "BOSS ENRAGED", "age": 0.0, "col": WARN}

func draw_satellite(e: Dictionary, p: Vector2, flash: float) -> void:
	# A captured moon closing in from its side of the ring; it glows while NOMAD winds a tear up.
	var r: float = float(e.radius) * pop(float(e.age))
	var charging: bool = sim.BossMoves.charging_big(sim)
	var glow: float = .5 + .5 * absf(sin(clock * 9.0)) if charging else 0.0
	draw_circle(p, r * 1.5, Color(ACCENT, .08 + .14 * glow))
	draw_circle(p, r, SHADE.lerp(INK, flash * .3))
	draw_arc(p, r, 0, TAU, 48, Color(0, 0, 0, .85), 6.0, true)
	draw_arc(p, r, 0, TAU, 48, ACCENT.lerp(INK, .4) if charging else INK, 2.5, true)
	for j in range(5):
		var q: Vector2 = p + Vector2.from_angle(j * 2.399 + int(e.seed)) * r * (.2 + (j % 3) * .22)
		draw_arc(q, r * (.12 + (j % 2) * .07), 0, TAU, 14, Color(GREY, .9), 1.2, true)
	# Its health: an arc just outside the rim.
	var share: float = clampf(float(e.hp) / maxf(1.0, float(e.unit_hp)), 0.0, 1.0)
	draw_arc(p, r + 8, -PI / 2, -PI / 2 + TAU * share, 48, Color(INK, .85), 2.0, true)
	if hover.distance_to(p) < r + 14 or int(e.id) == sim.priority_id:
		ink_outlined(TranslationServer.translate("俘获卫星 · 集火中" if int(e.id) == sim.priority_id else "俘获卫星 · 点击指定集火"), p + Vector2(r + 14, -r - 6), INK, 14)

func draw_crust(e: Dictionary, p: Vector2, flash: float) -> void:
	# A torn crust chunk: a jagged plate with a molten underside and a short ember trail.
	var dir: Vector2 = (Vector2(e.end) - Vector2(e.start)).normalized()
	var t: float = clock * 3.0 + int(e.seed)
	var s: float = 22.0 * pop(float(e.age))
	stroke(p, p - dir * 34.0, Color(ACCENT, .6), 3.0)
	var rock := PackedVector2Array()
	for j in range(7):
		var a: float = j * TAU / 7 + t
		rock.append(p + Vector2.from_angle(a) * s * (.75 + .3 * sin(j * 2.7 + int(e.seed))))
	draw_colored_polygon(rock, SHADE)
	rock.append(rock[0])
	draw_polyline(rock, Color(0, 0, 0, .9), 5.0, true)
	draw_polyline(rock, INK.lerp(Color.WHITE, flash), 2.0, true)
	draw_circle(p - dir * s * .2, s * .3, Color(ACCENT, .7))

func draw_tidal_bulge(boss: Dictionary, k: float) -> void:
	# NOMAD's tidal bulge swells on the side facing the defense: the part to click and break.
	var p: Vector2 = boss.pos
	var r: float = float(boss.radius)
	var q: Vector2 = sim.BossMoves.part_point(sim, boss)
	var face: Vector2 = (q - p).normalized()
	var side: Vector2 = face.orthogonal()
	var swell: float = ease_out(k)
	var lens := PackedVector2Array()
	for j in range(25):
		var u: float = (j / 24.0) * 2.0 - 1.0
		var bulge: float = (1.0 - u * u) * r * (.18 + .32 * swell)
		lens.append(p + face * (r * sqrt(maxf(0.0, 1.0 - u * u * .55)) * .98 + bulge) + side * u * r * .74)
	var glow: float = .55 + .45 * absf(sin(clock * (6.0 + 10.0 * k)))
	draw_colored_polygon(lens, Color(ACCENT, (.25 + .4 * k) * glow))
	draw_polyline(lens, Color(0, 0, 0, .85), 8.0, true)
	draw_polyline(lens, Color(ACCENT, 1.0), 2.5 + 2.0 * k, true)
	# Crust plates lifting off the bulge.
	for j in range(7):
		var u: float = (j - 3) / 3.5
		var at: Vector2 = q + side * u * r * .5 + face * (r * .12 * swell * (1.0 - absf(u)) + sin(clock * 9.0 + j) * 2.0 * k)
		shape(at, 4.0 + 3.0 * k, 4 + j % 2, clock * 2.0 + j, Color(INK, .5 + .5 * k))
	var selected: bool = bool(sim.skill.get("part", false))
	var rr: float = sim.BossMoves.part_radius(boss)
	# A reticle marks the part to click; it locks (spins and tightens) once it is focused.
	var lock: float = .78 if selected else 1.0 + .08 * sin(clock * 8.0)
	for j in range(4):
		var a: float = j * PI * .5 + clock * (1.4 if selected else .3)
		draw_arc(q, rr * lock, a, a + .7, 10, Color(0, 0, 0, .8), 6.0, true)
		draw_arc(q, rr * lock, a, a + .7, 10, INK if selected else ACCENT, 2.5, true)
	var near: bool = hover.distance_to(q) <= rr + 10
	if near or selected or k < .6:
		var label_at: Vector2 = q + face * (rr + 26) + side * 46
		ink_outlined(TranslationServer.translate("潮汐隆起 · 集火锁定中" if selected else "潮汐隆起 · 点击指定集火"), label_at, ACCENT if not selected else INK, 15)
		var w: float = 96.0 * sim.BossMoves.break_progress(sim)
		draw_line(label_at + Vector2(0, 8), label_at + Vector2(96, 8), DARK, 3.0, true)
		draw_line(label_at + Vector2(0, 8), label_at + Vector2(w, 8), INK, 3.0, true)

func draw_molten_core(p: Vector2, r: float) -> void:
	# NOMAD, second form: the crust has split and the molten core glows through the cracks.
	var pulse: float = .6 + .4 * sin(clock * 3.0)
	draw_circle(p, r * .42, Color(ACCENT, .12 * pulse))
	for j in range(9):
		var a: float = j * 2.399 + .7
		var crack := PackedVector2Array()
		var at: Vector2 = p + Vector2.from_angle(a) * r * .25
		crack.append(at)
		for step in range(3):
			a += sin(j * 3.1 + step) * .5
			at += Vector2.from_angle(a) * r * (.22 + .05 * step)
			crack.append(at)
		draw_polyline(crack, Color(0, 0, 0, .85), 7.0, true)
		draw_polyline(crack, Color(ACCENT, .35 * pulse), 4.5, true)
		draw_polyline(crack, Color(ACCENT, 1.0), 1.8, true)

func draw_boss_opening(p: Vector2, r: float) -> void:
	# The opening after a break: a broken ring that counts the seconds down, "x2" over the boss.
	var left: float = sim.boss_open / sim.BossMoves.OPEN_TIME
	for j in range(12):
		var a: float = j * TAU / 12 + clock * .5
		draw_arc(p, r * 1.32, a, a + TAU / 12 * .55, 8, Color(INK, .5 + .5 * left), 3.0, true)
	draw_arc(p, r * 1.45, -PI / 2, -PI / 2 + TAU * left, 64, Color(INK, .9), 2.0, true)
	centered(TranslationServer.translate("弱点暴露") + "  ×2", p + Vector2(0, -r * 1.45 - 18), 16, Color(INK, .95), true)

func draw_phase_dim() -> void:
	if phase_dark <= 0.0 or reduced_effects:
		return
	var k: float = phase_dark / sim.BossMoves.PHASE_TRANSFORM
	draw_rect(Rect2(-2000, -2000, 5000, 5000), Color(0, 0, 0, .7 * sin(k * PI)))

func draw_city_rift(boss: Dictionary, rendered: Vector2) -> void:
	var point: Vector2 = rendered + Vector2(.32, .12) * float(boss.radius)
	var broken: bool = float(boss.rift_hp) <= 0.0
	var active: bool = sim.CityBoss.charging(sim) and not broken
	var exposed: bool = sim.CityBoss.exposed(sim,boss)
	var col: Color = INK if exposed else ACCENT if not broken else GREY
	var crack := PackedVector2Array([point + Vector2(-18,-25), point + Vector2(-4,-11), point + Vector2(-10,0), point + Vector2(8,10), point + Vector2(3,24)])
	if broken:
		# A persistent dark scar remains after the eruption source is removed.
		draw_polyline(crack, Color(0,0,0,.95), 10.0, true)
		draw_polyline(crack, Color(GREY,.8), 1.5, true)
		for side in [-1.0,1.0]:
			draw_line(point + Vector2(side * 10,-12), point + Vector2(side * 24,-20), Color(GREY,.65), 1.5, true)
	else:
		draw_polyline(crack, Color(col,.2), 10.0 if active else 6.0, true)
		draw_polyline(crack, col, 2.5, true)
		if active:
			for j in range(5):
				var phase: float = fposmod(clock * .9 + j * .2, 1.0)
				var direction := Vector2.from_angle(j * 2.4)
				draw_line(point + direction * (12 + phase * 30), point + direction * (18 + phase * 30), Color(col,1.0-phase), 2.0, true)
		if bool(boss.rift_selected):
			for j in range(4):
				var angle: float = j * PI * .5 + clock * .25
				draw_arc(point, 30, angle, angle+.65, 8, INK, 2.0, true)

	var near: bool=hover.distance_to(point)<=sim.CityBoss.hit_radius(boss)+14
	if exposed:
		var track: float=float(boss.get("rift_track",0.0))/sim.CityBoss.TRACK_TIME
		draw_arc(point,23,-PI*.5,-PI*.5+TAU*maxf(.015,track),40,INK,3.0,true)
		for j in range(4):
			var offset: Vector2=Vector2.from_angle(j*PI*.5)*(28+sin(clock*8)*2)
			draw_line(point+offset,point+offset*.78,INK,2.0,true)
	if city_combat_hints and (near or bool(boss.rift_selected) or active):
		var label_at: Vector2=point+Vector2(55,42)
		draw_line(point+Vector2(25,10),label_at+Vector2(-5,-17),Color(GREY,.7),1.0,true)
		var title: String=sim.CityBoss.words("裂隙", "Fissure")
		if broken:
			title=sim.CityBoss.words("裂隙已破坏 · 陨石雨 ×4", "Fissure broken · 4 meteors")
		else:
			title+="  %d%%" % int(ceil(float(boss.rift_hp)/float(boss.rift_max)*100))
		ink_outlined(title,label_at,col,16)
		if not broken:
			var prompt: String=sim.CityBoss.words("点击裂隙 · 指定集火", "Click fissure to focus")
			if exposed: prompt=sim.CityBoss.words("按住持续追踪目标 · 打断能量喷发", "Hold aim here to interrupt")
			elif active and not bool(boss.get("rift_aim_used",false)): prompt=sim.CityBoss.words("裂隙即将暴露", "Fissure about to open")
			elif bool(boss.get("rift_aim_used",false)): prompt=sim.CityBoss.words("已压制一次 · 火力破坏可削弱", "Interrupt spent · destroy to weaken")
			ink_outlined(prompt,label_at+Vector2(0,20),INK,14)
			var width: float=90.0*float(boss.rift_hp)/float(boss.rift_max)
			draw_line(label_at+Vector2(0,27),label_at+Vector2(90,27),DARK,2.0,true)
			draw_line(label_at+Vector2(0,27),label_at+Vector2(width,27),col,2.0,true)

func draw_boss_skill() -> void:
	var boss: Dictionary = sim.boss_actor()
	if boss.is_empty():
		skill_pop = {}
		return
	var p: Vector2 = boss.pos
	var r: float = float(boss.radius)
	var core: Vector2 = sim.defense_position()
	var t: float = clock
	if sim.enraged:
		# Enraged: a ragged red-amber corona flickers round the boss.
		for j in range(18):
			var a: float = j * TAU / 18 + t * .6
			var reach: float = r * (1.3 + .35 * absf(sin(t * 9.0 + j * 2.1)))
			draw_line(p + Vector2.from_angle(a) * r * 1.05, p + Vector2.from_angle(a) * reach, Color(WARN, .5), 2.0, true)
	if sim.boss_phase >= 2 and str(boss.kind) == "planet":
		draw_molten_core(p, r)
	if sim.boss_open > 0.0:
		draw_boss_opening(p, r)
	var sk: Dictionary = sim.skill
	if not sk.is_empty():
		var kind: String = sk.kind
		var windup: bool = str(sk.phase) == "windup"
		var dur: float = sim.boss_skill_windup(kind) if windup else float(sim.SKILL_ACTIVE[kind])
		var k: float = clampf(float(sk.age) / dur, 0, 1)
		if windup:
			# Charge ring round the boss; breakable skills show how much damage breaks them.
			var breakable: bool = sim.BossMoves.can_break(kind, sim.SKILL_BREAKABLE)
			draw_arc(p, r + 26, -PI / 2, -PI / 2 + TAU * k, 64, Color(WARN if breakable else ACCENT, .9), 3.0, true)
			if breakable and not sim.BossMoves.is_big(kind):  # a big move's part carries its own meter
				var dealt: float = sim.BossMoves.break_progress(sim)
				draw_arc(p, r + 34, -PI / 2, -PI / 2 + TAU * dealt, 64, Color(INK, .9), 2.0, true)
				centered(TranslationServer.translate("集火打断") + "  %d%%" % int(dealt * 100), p + Vector2(0, r + 58), 12, Color(INK, .9), true)
		match kind:
			"tidal_tear", "tidal_tear3":
				if windup:
					draw_tidal_bulge(boss, k)
				else:
					# The tear: the bulge snaps back and a ring of torn crust flies.
					var q: Vector2 = sim.BossMoves.part_point(sim, boss)
					draw_arc(q, r * (.5 + 1.6 * ease_out(k)), 0, TAU, 64, Color(ACCENT, 1.0 - k), 4.0 * (1.0 - k) + 1.0, true)
			"meteor_rain":
				if windup:
					var rain: int = sim.CityBoss.rain_count(boss)
					for i in range(rain):
						var x: float = lerpf(sim.spawn_rect.position.x + 60, sim.spawn_rect.end.x - 60, (i + .5) / float(rain))
						var target := Vector2(core.x + (x - core.x) * .15, core.y)
						var blink: float = .4 + .6 * absf(sin(t * 10.0 + i))
						draw_line(Vector2(x, sim.spawn_rect.position.y + 10), target, Color(WARN, .12 * k), 1.0, true)
						draw_arc(target, 10 + 6 * (1.0 - k), 0, TAU, 20, Color(WARN, blink * k), 1.5, true)
			"tidal_shield", "coma_shield":
				var rings: int = 4
				for j in range(rings):
					var rr: float = r * (1.25 + j * .22)
					if windup:
						rr = lerpf(r * (3.5 + j), rr, k)
					var spin: float = t * (1.2 if j % 2 == 0 else -1.0)
					draw_arc(p, rr, spin, spin + 4.2, 48, Color(INK, (.35 + .15 * j) * (k if windup else 1.0)), 2.0, true)
				if not windup:
					centered("伤害 -70%", p + Vector2(0, -r - 34), 12, Color(INK, .9), true)
			"siege_beam", "siege_beam_ii":
				if windup:
					var wobble: float = sin(t * 30.0) * 2.0 * (1.0 - k)
					for side in [-1.0, 1.0]:
						var off: Vector2 = (core - p).normalized().orthogonal() * side * (24.0 * (1.0 - k) + 2.0 + wobble)
						draw_line(p + off, core + off, Color(WARN, .25 + .5 * k), 1.0, true)
					draw_circle(p + (core - p).normalized() * r, 6.0 + 10.0 * k, Color(WARN, .5 + .5 * k))
					draw_arc(core, 70 - 40 * k, 0, TAU, 32, Color(WARN, .8), 2.0, true)
				else:
					var w: float = 26.0 * (1.0 - k)
					draw_line(p, core, Color(WARN, .35 * (1.0 - k)), w * 2.0, true)
					draw_line(p, core, Color(1, 1, 1, 1.0 - k), w * .5 + 1.0, true)
					centered(TranslationServer.translate("撞击倒计时缩短 %s 秒") % ("4" if kind == "siege_beam_ii" else "2.5"), core + Vector2(0, -110), 14, Color(WARN, 1.0 - k), true)
			"corona":
				if windup:
					draw_circle(p, r * (1.2 + .5 * k), Color(ACCENT, .1 + .15 * k))
					for j in range(16):
						var a: float = j * TAU / 16 + t
						draw_line(p + Vector2.from_angle(a) * r, p + Vector2.from_angle(a) * r * (1.4 + k), Color(ACCENT, .6), 2.0, true)
				else:
					var rr: float = 420.0 * ease_out(k)
					draw_arc(p, rr, 0, TAU, 128, Color(ACCENT, (1.0 - k)), 6.0 * (1.0 - k) + 1.0, true)
					draw_arc(p, rr * .9, 0, TAU, 128, Color(1, 1, 1, (1.0 - k) * .5), 1.0, true)
			"summon", "summon_ii":
				var portals: Array = [p + Vector2(-r * 2.6, r * .4), p + Vector2(r * 2.6, r * .4), p + Vector2(0, -r * 1.9)]
				for q in portals:
					var open: float = k if windup else 1.0 - k
					for j in range(3):
						draw_arc(q, (10 + j * 9) * open, t * (2 + j), t * (2 + j) + 4.5, 32, Color(INK, .8 - j * .2), 2.0, true)
					draw_circle(q, 6.0 * open, Color(0, 0, 0, .9))
			"magnetic_field":
				# The dipole field flares out to its edge; rounds inside it bend away.
				var field: float = r * sim.MAGNET_FIELD
				var reach: float = field * (k if windup else 1.0)
				var tilt: float = t * .9
				var axis := Vector2.from_angle(tilt)
				for j in range(4):
					var l: float = reach * (.45 + j * .19)
					for side in [-1.0, 1.0]:
						var loop := PackedVector2Array()
						for q in range(41):
							var th: float = .1 + (PI - .2) * q / 40.0
							var rr: float = l * sin(th) * sin(th)
							var local := Vector2(cos(th) * rr, sin(th) * rr * side)
							loop.append(p + axis * local.x + axis.orthogonal() * local.y)
						draw_polyline(loop, Color(ACCENT if j == 3 else INK, (.18 + .1 * j) * (k if windup else .7 + .3 * sin(t * 8.0))), 1.2, true)
				draw_arc(p, reach, 0, TAU, 96, Color(ACCENT, .55 if not windup else .3 * k), 1.6, true)
				if not windup:
					centered(TranslationServer.translate("磁场干扰 · 弹道偏折"), p + Vector2(0, -r - 34), 12, Color(ACCENT, .95), true)
			"devour":
				for j in range(40):
					var ph: float = fposmod(t * .9 + j * .025, 1.0)
					var a: float = j * 2.399 + t * .3
					var q: Vector2 = p + Vector2.from_angle(a) * r * (5.0 - 4.2 * ph)
					draw_line(q, q + (p - q).normalized() * 12.0, Color(INK, ph * (k if windup else 1.0 - k)), 1.2, true)
				draw_circle(p, r * .5 * (k if windup else 1.0), Color(0, 0, 0, .7))
				if not windup:
					centered("+5% HP", p + Vector2(0, -r - 34), 13, Color(WARN, 1.0 - k), true)
	# Skill name pops in over the boss: overshoot in, hold, rise away.
	if not skill_pop.is_empty():
		var a: float = float(skill_pop.age)
		var inn: float = ease_out_back(clampf(a / .35, 0, 1))
		var out: float = clampf((a - 1.4) / .4, 0, 1)
		if out >= 1.0:
			skill_pop = {}
		else:
			# Beside the boss for signature moves and changes of form: below it sits the part to click.
			var above: bool = bool(skill_pop.get("above", false))
			var at: Vector2 = p + (Vector2(r * 3.2, -r * .2 - out * 20) if above else Vector2(0, r + 96 - out * 20))
			draw_set_transform(at, 0, Vector2.ONE * (.6 + .4 * inn))
			centered(str(skill_pop.text), Vector2.ZERO, 30, Color(skill_pop.col, 1.0 - out), true)
			centered(str(skill_pop.sub), Vector2(0, 24), 11, Color(GREY, 1.0 - out), true)
			draw_set_transform(Vector2.ZERO)
