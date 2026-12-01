extends Control
# The core's jump to another zone (TODO 418), drawn over the field behind the glass.
#   0.00-0.45  charge: the field dims, rings close in on the core, light gathers, streaks are drawn in
#   0.45       the jump: white-out, a beat of stillness, the zone changes underneath (on_jump)
#   0.45-1.40  arrival: hyperspace streaks burst outward, a shock ring runs out, the field lights up
# Cross-scale jumps (step 4) add the scale opening or closing around this.

const ACCENT := Color("ffc94d")
var JUMP: float = .6
var LEN: float = 1.6
var lens: ColorRect              # the space itself bends (ending_warp.gdshader), under the overlays
var scale_dir: int = 0        # cross-scale: +1 out to a bigger scale, -1 in to a smaller one
var caption: String = ""

var game: Control
var field
var t: float = 0.0
var on_jump: Callable
var jumped: bool = false
var streaks: Array = []

func setup(g: Control, callback: Callable, dir: int = 0, text: String = "") -> void:
	scale_dir = dir
	caption = text
	if dir != 0:
		JUMP = 1.0
		LEN = 2.2
	game = g
	field = g.field
	on_jump = callback
	mouse_filter = Control.MOUSE_FILTER_STOP  # the jump takes a moment: no clicks through it
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_ticks_msec())
	for i in range(90):
		streaks.append([rng.randf() * TAU, rng.randf_range(.3, 1.0), rng.randf_range(.6, 1.6), rng.randf()])
	lens = ColorRect.new()
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/ending_warp.gdshader")
	lens.material = sm
	call_deferred("place_lens")
	game.audio.mech("panel_fly", -4.0, .7)
	game.audio.sfx("upgrade", -6.0, .55, true)

func place_lens() -> void:
	# Just below this overlay: it bends the field and everything under it, not the streaks.
	var parent: Node = get_parent()
	if parent == null:
		return
	parent.add_child(lens)
	parent.move_child(lens, get_index())

func _exit_tree() -> void:
	if is_instance_valid(lens):
		lens.queue_free()

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	t += delta
	if is_instance_valid(lens):
		lens.position = Vector2.ZERO
		lens.size = size
		var sm: ShaderMaterial = lens.material
		sm.set_shader_parameter("aspect", Vector2(size.x / maxf(1.0, size.y), 1.0))
		var big: float = 1.4 if scale_dir != 0 else 1.0
		if t < JUMP:
			# Charge: space is drawn into the core, winds round it, the colours split.
			var k: float = t / JUMP
			var e: float = k * k * k
			sm.set_shader_parameter("pull", .95 * e * big)
			sm.set_shader_parameter("twist", 1.3 * e * big * (1.0 if scale_dir >= 0 else -1.0))
			sm.set_shader_parameter("chroma", 3.0 * e)
			sm.set_shader_parameter("hole", .9 * e)
		else:
			# Arrival: the new place bursts out from the centre and settles.
			var v: float = clampf((t - JUMP) / (LEN - JUMP), 0.0, 1.0)
			var f: float = pow(1.0 - v, 3.0)
			sm.set_shader_parameter("pull", -1.1 * f * big)
			sm.set_shader_parameter("twist", -.7 * f * big * (1.0 if scale_dir >= 0 else -1.0))
			sm.set_shader_parameter("chroma", 2.4 * f)
			sm.set_shader_parameter("hole", 0.0)
	if t >= JUMP and not jumped:
		jumped = true
		game.field.hitstop_request = maxf(game.field.hitstop_request, .12)
		game.field.punch = maxf(game.field.punch, 1.1)
		game.field.trauma = minf(.8, game.field.trauma + .45)
		game.audio.mech("quake_boom", -2.0, 1.25)
		game.audio.sfx("kill_big", -3.0, 1.1, true)
		if on_jump.is_valid():
			on_jump.call()
	if t >= LEN:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = game.field_core_screen()
	var far: float = size.length() * .6
	if t < JUMP:
		var k: float = t / JUMP
		var e: float = k * k
		# The field dims toward the jump.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .55 * e))
		# Rings close in, faster and brighter.
		for j in range(3):
			var q: float = fmod(k * (1.6 + j * .35) + j * .3, 1.0)
			var r: float = lerpf(far * .55, 16.0, q * q * q)
			var ra: float = (.2 + .7 * e) * (1.0 - q * .3)
			draw_arc(c, r, 0, TAU, 96, Color(ACCENT, ra * .25), 10.0, true)
			draw_arc(c, r, 0, TAU, 96, Color(ACCENT.lerp(Color.WHITE, .3 * e), ra), 3.0 + 1.5 * e, true)
		# Streaks drawn in toward the core.
		for s in streaks:
			var a: float = float(s[0])
			var d0: float = far * (1.0 - e * float(s[1]))
			var d1: float = d0 + 40.0 + 120.0 * e * float(s[2])
			var dir := Vector2.from_angle(a)
			draw_line(c + dir * d0, c + dir * d1, Color(1, .92, .7, .25 * e * float(s[3])), 1.2, true)
		draw_texture_rect(field.GlowTexture, Rect2(c - Vector2.ONE * (60.0 + 220.0 * e), Vector2.ONE * (120.0 + 440.0 * e)), false, Color(1, .9, .65, .25 + .6 * e))
		if scale_dir != 0:
			# The scale itself opening (out) or closing (in): a lattice of rings racing past.
			for j in range(7):
				var q3: float = fmod(k * 1.4 + j / 7.0, 1.0)
				var u: float = q3 if scale_dir < 0 else 1.0 - q3
				var r3: float = 20.0 + far * u * u
				draw_arc(c, r3, 0, TAU, 128, Color(1, .95, .85, .28 * e * (1.0 - absf(u - .5) * 1.4)), 1.2, true)
			if caption != "":
				var font: Font = game.font
				var cw: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
				var ca: float = clampf(k / .3, 0.0, 1.0)
				draw_string_outline(font, Vector2(c.x - cw * .5, c.y - 120.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 10, Color(0, 0, 0, .8 * ca))
				draw_string(font, Vector2(c.x - cw * .5, c.y - 120.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(ACCENT, ca))
		return
	var v: float = t - JUMP
	var left: float = LEN - JUMP
	var f: float = 1.0 - clampf(v / left, 0.0, 1.0)
	# White-out, then it clears.
	# Full white for 80 ms, then it decays over 250 ms.
	var white: float = 1.0 if v < .08 else clampf(1.0 - (v - .08) / .25, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, .98, .92, .9 * white * white))
	draw_texture_rect(field.GlowTexture, Rect2(c - Vector2.ONE * 520.0, Vector2.ONE * 1040.0), false, Color(1, .95, .8, .7 * f * f))
	# Hyperspace: streaks burst outward, stretching.
	var burst: float = 1.0 - pow(1.0 - clampf(v / .9, 0.0, 1.0), 3.0)
	var tail: float = clampf(1.0 - (v - .4) / .55, 0.0, 1.0)
	for s in streaks:
		var dir := Vector2.from_angle(float(s[0]))
		var d0: float = 30.0 + far * burst * float(s[1])
		var d1: float = d0 + (120.0 + 520.0 * float(s[2])) * (1.0 - burst * .5)
		var sa: float = (.55 * float(s[3]) + .25) * tail
		draw_line(c + dir * d0, c + dir * d1, Color(1, .9, .65, sa * .3), 5.0, true)
		draw_line(c + dir * d0, c + dir * d1, Color(1, .97, .88, sa), 1.4 + 1.2 * tail, true)
	# The shock ring, gold then white.
	for j in range(2):
		var q2: float = clampf((v - j * .08) / .8, 0.0, 1.0)
		if q2 > 0.0 and q2 < 1.0:
			var r2: float = 40.0 + far * (1.0 - pow(1.0 - q2, 3.0))
			draw_arc(c, r2, 0, TAU, 128, Color(ACCENT if j == 0 else Color.WHITE, .85 * (1.0 - q2)), 3.0 * (1.0 - q2) + .8, true)
	# The field comes back up from dim.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .45 * clampf(1.0 - v / .5, 0.0, 1.0) * (1.0 - white)))
