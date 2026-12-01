extends Control
# Auto push between zones (TODO 430/433): the quantum dash — not a scene swap. The core charges
# hard (light pulled into it, the picture drawn in toward it, a tremor), tears away to the right in
# a burst with a streak and afterimages while the old zone smears and slips, the zone changes while
# it is gone, and it flies in from the left to land with a shock ring. One line says where.

const LEN := 1.6
const CHARGE := .37     # of LEN: the charge ends, the dash begins
const SWAP := .58       # of LEN: the core is off-screen — the next zone begins here
const ACCENT := Color("ffc94d")
const FLY := 1150.0     # field units the core travels off each side

var game: Control
var lens: ColorRect
var t: float = 0.0
var caption: String = ""
var seeds: Array = []
var trail: Array = []   # recent screen positions of the core, for the streak
var cues: int = 0       # sounds played: charge, dash, landing

func setup(g: Control, text: String) -> void:
	game = g
	caption = text
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens = ColorRect.new()
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/pan_streak.gdshader")
	sm.set_shader_parameter("seed", float(Time.get_ticks_msec() % 1000))
	lens.material = sm
	lens.color = Color.WHITE
	get_parent().add_child(lens)
	get_parent().move_child(lens, get_index())
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_usec()
	for i in 22:
		seeds.append([rng.randf(), rng.randf(), rng.randf()])

func _exit_tree() -> void:
	if game != null and is_instance_valid(game.field):
		game.field.core_shift = Vector2.ZERO
		game.field.core_charge = 0.0

static func out_back(x: float) -> float:
	var c1: float = 1.9
	var c3: float = c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)

func comet(from: Vector2, to: Vector2, w_head: float, col: Color, a: float) -> void:
	# One smooth tapered stroke: thin and clear at the tail, wide and bright at the head.
	var n := (to - from).orthogonal().normalized()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var steps: int = 16
	for k in range(steps + 1):
		var u: float = float(k) / steps
		var w: float = 1.0 + w_head * pow(u, 1.6)
		pts.append(from.lerp(to, u) + n * w * .5)
		cols.append(Color(col, a * pow(u, 1.2)))
	for k in range(steps, -1, -1):
		var u2: float = float(k) / steps
		var w2: float = 1.0 + w_head * pow(u2, 1.6)
		pts.append(from.lerp(to, u2) - n * w2 * .5)
		cols.append(Color(col, a * pow(u2, 1.2)))
	if from.distance_to(to) > 2.0:
		draw_polygon(pts, cols)

func core_screen() -> Vector2:
	var f = game.field
	return f.get_global_transform_with_canvas() * (game.sim.defense_position() + f.core_shift)

func _process(delta: float) -> void:
	t += delta
	var vs: Vector2 = get_viewport_rect().size
	position = Vector2.ZERO
	size = vs
	lens.position = Vector2.ZERO
	lens.size = vs
	var q: float = clampf(t / LEN, 0.0, 1.0)
	var f = game.field
	var sm: ShaderMaterial = lens.material
	if cues == 0:
		cues = 1
		game.audio.mech("panel_fly", -9.0, 1.35)       # the charge winding up
	elif cues == 1 and q >= CHARGE:
		cues = 2
		game.audio.mech("quake_boom", -7.0, 1.7)       # the tear away
		game.audio.sfx("kill_big", -9.0, 1.5, true)
	elif cues == 2 and q >= SWAP + (1.0 - SWAP) * .55:
		cues = 3
		game.audio.sfx("upgrade", -9.0, .8, true)      # landing
	var blur: float = 0.0
	var glitch: float = 0.0
	var zoom: float = 0.0
	var lift: float = 0.0
	if q < CHARGE:
		var e: float = pow(q / CHARGE, 2.0)
		f.core_charge = e
		f.core_shift = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 3.5 * e
		zoom = .07 * e
		lift = .4 * e
	elif q < SWAP:
		var dl: float = (q - CHARGE) / (SWAP - CHARGE)
		var d: float = pow(dl, 3.0)
		f.core_charge = 1.0 - d
		var punch: float = maxf(0.0, 1.0 - dl * 6.0)  # the first frames: a hard kick
		f.core_shift = Vector2(FLY * d, 0) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 6.0 * punch
		blur = .03 + .1 * d
		glitch = .6 + .4 * d
		zoom = .07 * (1.0 - d) - .05 * punch
		lift = .8 * punch
	else:
		var r: float = clampf((q - SWAP) / (1.0 - SWAP), 0.0, 1.0)
		f.core_charge = 0.0
		f.core_shift = Vector2(-FLY * (1.0 - out_back(r)), 0)
		blur = .13 * pow(1.0 - r, 2.0)
		glitch = .9 * clampf(1.0 - r / .35, 0.0, 1.0)  # the new zone resolves out of the bands
		lift = 0.0
	if q >= 1.0:
		f.core_shift = Vector2.ZERO
	sm.set_shader_parameter("blur", blur)
	sm.set_shader_parameter("glitch", glitch)
	sm.set_shader_parameter("zoom", zoom)
	sm.set_shader_parameter("chroma", 3.0 * glitch + 1.5 * blur * 10.0)
	sm.set_shader_parameter("lift", lift)
	var cs: Vector2 = core_screen()
	sm.set_shader_parameter("focus", Vector2(cs.x / maxf(1.0, vs.x), cs.y / maxf(1.0, vs.y)))
	trail.push_front(cs)
	if trail.size() > 10:
		trail.pop_back()
	queue_redraw()
	if t >= LEN + .45:
		lens.queue_free()
		queue_free()

func _draw() -> void:
	var vs: Vector2 = size
	var q: float = clampf(t / LEN, 0.0, 1.0)
	var cs: Vector2 = core_screen()
	var glow_tex: Texture2D = game.field.GlowTexture
	if q < CHARGE:
		# Energy streaming in: short bright dashes falling into the core from all round.
		var e: float = q / CHARGE
		for s in seeds:
			var ang: float = float(s[0]) * TAU
			var u: float = fmod(float(s[1]) + t * (1.4 + float(s[2])), 1.0)
			var r0: float = 340.0 * (1.0 - u) + 30.0
			var p0: Vector2 = cs + Vector2.from_angle(ang) * r0
			var p1: Vector2 = cs + Vector2.from_angle(ang) * (r0 - 40.0 - 50.0 * e)
			draw_line(p0, p1, Color(ACCENT if float(s[2]) > .6 else Color(1, .97, .9), (.15 + .5 * e) * u), 1.4, true)
		var rr: float = 90.0 * (1.0 - e) + 18.0
		draw_arc(cs, rr, 0, TAU, 48, Color(ACCENT, .7 * e), 1.6, true)
		draw_arc(cs, rr * 1.6, 0, TAU, 48, Color(1, 1, 1, .25 * e), 1.0, true)
	elif q < SWAP:
		# Tearing away: a burst where it stood, a streak behind it, afterimages along the way.
		var d: float = (q - CHARGE) / (SWAP - CHARGE)
		var start: Vector2 = game.field.get_global_transform_with_canvas() * game.sim.defense_position()
		var burst: float = 1.0 - d
		# The kick: a white-gold flash where it stood, held long enough to be seen (~0.15 s).
		var flash: float = clampf(1.0 - (t - LEN * CHARGE) / .24, 0.0, 1.0)
		draw_texture_rect(glow_tex, Rect2(start - Vector2.ONE * 260.0, Vector2.ONE * 520.0), false, Color(1, .97, .9, .9 * flash))
		draw_texture_rect(glow_tex, Rect2(start - Vector2.ONE * 90.0, Vector2.ONE * 180.0), false, Color(1, 1, 1, flash))
		draw_texture_rect(glow_tex, Rect2(start - Vector2.ONE * 140.0, Vector2.ONE * 280.0), false, Color(1, .9, .7, .7 * burst))
		draw_arc(start, 30.0 + 260.0 * d, 0, TAU, 64, Color(1, .95, .85, .7 * burst), 2.4, true)
		# A comet: a bright head, the tail thinning and fading back to where it left.
		comet(start, cs, 14.0, ACCENT, .55)
		comet(start, cs, 4.0, Color(1, .97, .9), .95)
		draw_texture_rect(glow_tex, Rect2(cs - Vector2.ONE * 70.0, Vector2.ONE * 140.0), false, Color(1, .95, .8, .85))
		# Afterimages, spaced wider as it gathers speed.
		for k in range(1, 6):
			var gp: Vector2 = start.lerp(cs, 1.0 - .05 * k * k)
			draw_arc(gp, 44.0 - k * 5.0, PI / 6.0, PI / 6.0 + TAU, 7, Color(1, .9, .7, .8 - k * .13), 2.0, true)  # hexagons, as the core
	else:
		# Arriving: the streak it brings in, then the landing shock.
		var r: float = (q - SWAP) / (1.0 - SWAP)
		if r < .55:
			# Flying in: a leading glow and a long streak behind it from the left edge.
			var tail: Vector2 = Vector2(0, cs.y)
			comet(tail, cs, 10.0, ACCENT, .5 * (1.0 - r / .55))
			comet(tail, cs, 3.0, Color(1, .97, .9), .9 * (1.0 - r / .55))
			draw_texture_rect(glow_tex, Rect2(cs - Vector2.ONE * 85.0, Vector2.ONE * 170.0), false, Color(ACCENT, .55 * (1.0 - r / .55)))
			draw_texture_rect(glow_tex, Rect2(cs - Vector2.ONE * 40.0, Vector2.ONE * 80.0), false, Color(1, .97, .88, .95 * (1.0 - r / .55)))  # a gold head, as the dash
		if r > .5:
			var s2: float = (r - .5) / .5
			draw_arc(cs, 24.0 + 280.0 * s2, 0, TAU, 72, Color(ACCENT, .85 * (1.0 - s2)), 2.6, true)
			draw_arc(cs, 12.0 + 150.0 * s2, 0, TAU, 56, Color(1, 1, 1, .9 * (1.0 - s2)), 2.0, true)
			draw_texture_rect(glow_tex, Rect2(cs - Vector2.ONE * 130.0, Vector2.ONE * 260.0), false, Color(1, .9, .7, .55 * (1.0 - s2)))
	# Speed lines while it is moving.
	var moving: float = clampf((q - CHARGE) / .1, 0.0, 1.0) * clampf((1.0 - q) / .2, 0.0, 1.0)
	if moving > 0.0:
		for s in seeds:
			var y: float = 90.0 + float(s[0]) * (vs.y - 260.0)
			var ln: float = 120.0 + float(s[1]) * 380.0
			var x: float = vs.x * (1.2 - fmod(float(s[2]) + t * (2.6 + float(s[1])), 1.4))
			draw_line(Vector2(x, y), Vector2(x + ln, y), Color(ACCENT if float(s[2]) > .8 else Color(1, 1, 1), (.12 + .3 * float(s[1])) * moving), 1.0, true)
	# Where it went.
	var a: float = clampf((t - LEN * SWAP) / .2, 0.0, 1.0) * (1.0 - clampf((t - LEN) / .45, 0.0, 1.0))
	if a > 0.0:
		var font: Font = game.font
		var fs: int = 17
		var w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(vs.x * .5 - w * .5, 162.0)
		draw_line(Vector2(at.x - 46.0, at.y - 6.0), Vector2(at.x - 12.0, at.y - 6.0), Color(ACCENT, .7 * a), 1.2, true)
		draw_line(Vector2(at.x + w + 12.0, at.y - 6.0), Vector2(at.x + w + 46.0, at.y - 6.0), Color(ACCENT, .7 * a), 1.2, true)
		draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0, 0, 0, .8 * a))
		draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, .95, .85, .92 * a))
