extends RefCounted
# Depth around the battlefield (both behind the glass, so they bend with it):
# - backdrop: three star layers and a faint nebula behind the field, sliding against the cursor
#   by depth (assets/depth_backdrop.gdshader);
# - foreground: now and then a large out-of-focus mote drifts across in front of the field,
#   sliding the most with the cursor. At most three at once, faint, so threats stay clear.

const TINTS: Array[Color] = [Color(1, .84, .6), Color(1, .86, .64), Color(1, .8, .5), Color(.8, .88, 1), Color(.7, .85, 1), Color(.75, .9, 1), Color(.7, .95, .95), Color(.85, .75, 1), Color(.9, .72, 1), Color(1, .7, .95)]
const MOTE_MAX := 3

var game: Control
var backdrop: ColorRect
var backdrop_mat: ShaderMaterial
var front: Control
var motes: Array[Dictionary] = []
var spawn_t: float = 3.0
var clock: float = 0.0
var blur: GradientTexture2D

func setup(main: Control, behind_index: int) -> void:
	game = main
	backdrop = ColorRect.new()
	backdrop.name = "DepthBackdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop_mat = ShaderMaterial.new()
	backdrop_mat.shader = preload("res://assets/depth_backdrop.gdshader")
	backdrop.material = backdrop_mat
	main.add_child(backdrop)
	main.move_child(backdrop, behind_index)
	front = Control.new()
	front.name = "DepthFront"
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.draw.connect(draw_front)
	main.add_child(front)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, .55, .8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, .55), Color(1, 1, 1, .4), Color(1, 1, 1, .62), Color(1, 1, 1, 0)])
	blur = GradientTexture2D.new()
	blur.gradient = g
	blur.fill = GradientTexture2D.FILL_RADIAL
	blur.fill_from = Vector2(.5, .5)
	blur.fill_to = Vector2(1, .5)
	blur.width = 128
	blur.height = 128

func update(delta: float) -> void:
	clock += delta
	var battle: bool = game.field.visible and str(game.menu) not in ["title", "shop"]
	backdrop.visible = battle
	front.visible = battle
	if not battle:
		return
	var size: Vector2 = game.size
	var tint: Color = tint_now()
	var m: Vector2 = game.get_global_mouse_position()
	backdrop_mat.set_shader_parameter("view_size", size)
	backdrop_mat.set_shader_parameter("mouse", m)
	backdrop_mat.set_shader_parameter("time", clock)
	backdrop_mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	backdrop_mat.set_shader_parameter("strength", float(game.cockpit.fx.depth))
	if bool(game.ui_motion) and float(game.cockpit.fx.motes) > .5:
		spawn_t -= delta
		if spawn_t <= 0.0 and motes.size() < MOTE_MAX:
			spawn_t = randf_range(5.0, 10.0)
			var left: bool = randf() < .5
			var y: float = randf_range(.15, .85) * size.y
			motes.append({"pos": Vector2(-120.0 if left else size.x + 120.0, y), "vel": Vector2((1.0 if left else -1.0) * randf_range(28.0, 55.0), randf_range(-8.0, 8.0)), "r": randf_range(40.0, 95.0), "a": randf_range(.05, .1), "spin": randf() * TAU})
	for i in range(motes.size() - 1, -1, -1):
		var mo: Dictionary = motes[i]
		mo.pos = Vector2(mo.pos) + Vector2(mo.vel) * delta
		if Vector2(mo.pos).x < -200.0 or Vector2(mo.pos).x > size.x + 200.0:
			motes.remove_at(i)
	front.queue_redraw()

func draw_front() -> void:
	# Near motes slide the most against the cursor (they are closest to the glass).
	var size: Vector2 = game.size
	var m: Vector2 = game.get_global_mouse_position() - size * .5
	var tint: Color = tint_now()
	for mo in motes:
		var r: float = float(mo.r)
		var at: Vector2 = Vector2(mo.pos) - m * .07
		front.draw_texture_rect(blur, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(tint, float(mo.a)))

func tint_now() -> Color:
	# The chapter's tint, faded to neutral by the colour filter's warm light.
	var t: Color = TINTS[clampi(int(game.sim.stage), 0, TINTS.size() - 1)]
	return Color(.86, .86, .86).lerp(t, clampf(float(game.cockpit.fx.warm), 0.0, 1.0))
