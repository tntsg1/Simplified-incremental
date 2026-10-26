extends Control
# The battle's curved glass (docs/COCKPIT_UI.md): one full-screen layer over the battlefield and
# its HUD that reads what is drawn below it and bends it like an old tube screen
# (assets/cockpit_glass.gdshader), with edge colour fringing, vignette, reflections that slide
# with the cursor, scanlines and interference / heat / alarm reactions. The HUD's buttons bend
# with the field, so main.gd hands every battle mouse event on at the point behind the glass
# (glass_map); things drawn over the glass use glass_unmap / bent_rect to find where a HUD item
# shows. No frame around it: the user found any border took them out of the game. Menus and
# full-screen screens keep their original look (the glass only covers the battle).

const BEND := 0.03            # glass curvature (cockpit_glass.gdshader `bend` uses the same)

var game: Control
var glass: ColorRect
var copy: BackBufferCopy
var glass_mat: ShaderMaterial
var glitch: float = 0.0
var alarm: float = 0.0
var heat: float = 0.0
var clock: float = 0.0
var bend_on: bool = true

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

func active() -> bool:
	# Only the battle (and menus opened over it) sits behind the glass.
	var film: bool = is_instance_valid(game.cinema) and game.cinema.ending_active()
	return not film and str(game.menu) not in ["title", "shop"]

func glass_map(p: Vector2) -> Vector2:
	# What the cursor at screen point p sees through the glass (screen px of the scene below).
	if not bend_on or size.x <= 0.0 or not glass.visible:
		return p
	var c: Vector2 = p / size * 2.0 - Vector2.ONE
	var r2: float = c.dot(c)
	c *= 1.0 + BEND * r2 * r2
	return (c + Vector2.ONE) * .5 * size

func glass_unmap(p: Vector2) -> Vector2:
	# Where a point of the scene behind the glass shows on screen (inverse of glass_map).
	if not bend_on or size.x <= 0.0 or not glass.visible:
		return p
	var d: Vector2 = p
	for i in range(5):
		d -= glass_map(d) - p
	return d

func bent_rect(r: Rect2) -> Rect2:
	# The on-screen box of a rect behind the glass.
	var box := Rect2(glass_unmap(r.position), Vector2.ZERO)
	for q in [Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y)]:
		box = box.expand(glass_unmap(q))
	return box

var breach_rest: float = 0.0

func breach(lost: float) -> void:
	# A real blow to the line (not a trickle) tears the glass for a moment, at most every 2 s.
	if lost < 2.0 or breach_rest > 0.0:
		return
	breach_rest = 2.0
	alarm = 1.0
	glitch = maxf(glitch, .35)

func interference(amount: float) -> void:
	glitch = maxf(glitch, amount)

func new_wave() -> void:
	pass

func _process(delta: float) -> void:
	if game == null:
		return
	clock += delta
	breach_rest = maxf(0.0, breach_rest - delta)
	glass.visible = active()
	if not glass.visible:
		return
	var motion: bool = bool(game.ui_motion)
	var sim = game.sim
	heat = lerpf(heat, 1.0 if float(sim.overload_t) > 0.0 else 0.0, 1.0 - exp(-6.0 * delta))
	glitch = maxf(0.0, glitch - delta * 1.8)
	alarm = maxf(0.0, alarm - delta * 1.5)
	glass_mat.set_shader_parameter("view_size", size)
	glass_mat.set_shader_parameter("bend", BEND if bend_on else 0.0)
	glass_mat.set_shader_parameter("mouse", get_local_mouse_position())
	glass_mat.set_shader_parameter("time", clock)
	glass_mat.set_shader_parameter("glitch", glitch if motion else 0.0)
	glass_mat.set_shader_parameter("dim", 0.0)
	glass_mat.set_shader_parameter("heat", heat)
	glass_mat.set_shader_parameter("alarm", alarm)
	glass_mat.set_shader_parameter("scan", 1.0 if motion else .4)
