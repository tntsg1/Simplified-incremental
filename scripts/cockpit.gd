extends Control
# The battle's curved glass (docs/COCKPIT_UI.md): one full-screen layer over the battlefield and
# its HUD that reads what is drawn below it and bends it like an old tube screen
# (assets/cockpit_glass.gdshader), with edge colour fringing, vignette, reflections that slide
# with the cursor, scanlines and interference / heat / alarm reactions. The HUD's buttons bend
# with the field, so main.gd hands every battle mouse event on at the point behind the glass
# (glass_map); things drawn over the glass use glass_unmap / bent_rect to find where a HUD item
# shows. It also carries the tube's character (phosphor halation, a grade per chapter) and
# light: the core rims nearby threats, big blasts light their surroundings (light_field).
# No frame around it: the user found any border took them out of the game. Menus and
# The glass covers every screen but the ending film; screens with cursor-driven cameras (the
# star chart, the Defense Circuit) read the cursor through glass_map. It keeps itself the last layer, and
# its _input (which runs before any other screen's) hands each mouse event on at the point
# behind the glass, so every button and screen answers where it is seen.

const BEND := 0.03            # glass curvature (cockpit_glass.gdshader `bend` uses the same)
# Each chapter's grade: [shadow tint, highlight gain, saturation]. Warm on Earth, golden near
# the Sun, cold past the planets, teal in the galaxy, violet towards the cosmos and the brane.
const GRADES: Array = [
	[Vector3(.018, .010, .000), Vector3(1.05, 1.00, .94), 1.00],  # city
	[Vector3(.016, .010, .002), Vector3(1.04, 1.00, .95), 1.00],  # Earth
	[Vector3(.028, .014, .000), Vector3(1.06, 1.00, .90), 1.04],  # inner Sun
	[Vector3(.004, .010, .020), Vector3(1.00, 1.00, 1.02), .98],  # outer planets
	[Vector3(.000, .012, .030), Vector3(.96, 1.00, 1.06), .94],  # Oort cloud
	[Vector3(.002, .014, .028), Vector3(.98, 1.00, 1.05), .98],  # stellar neighbourhood
	[Vector3(.000, .018, .026), Vector3(1.00, 1.01, 1.04), 1.00],  # galaxy
	[Vector3(.014, .000, .032), Vector3(1.00, .98, 1.05), 1.00],  # supercluster
	[Vector3(.020, .000, .036), Vector3(1.02, .97, 1.06), 1.02],  # observable universe
	[Vector3(.030, .000, .034), Vector3(1.04, .96, 1.05), 1.04],  # the brane
]

var game: Control
var glass: ColorRect
var copy: BackBufferCopy
var glass_mat: ShaderMaterial
var glitch: float = 0.0
var alarm: float = 0.0
var heat: float = 0.0
var clock: float = 0.0
var bend_on: bool = true
# Player settings for the screen (title Settings page, pause menu). 0..1 strengths for the
# tube's traits, the grade and the depth layers; brightness is a gain around 1.
const TUBE_KEYS: Array[String] = ["bend", "fringe", "scan", "halo", "vignette", "reflect", "glitch"]
const PRESETS := {
	"max": {"bend": 1.0, "fringe": 1.0, "scan": 1.0, "halo": 1.0, "vignette": 1.0, "reflect": 1.0, "glitch": 1.0, "grade": 1.0, "warm": 1.0},
	"soft": {"bend": .45, "fringe": .35, "scan": .5, "halo": .7, "vignette": .6, "reflect": .5, "glitch": .4, "grade": .6, "warm": .6},
	# Off is the original screen: flat, and no tint at all (the game began black and white).
	"off": {"bend": 0.0, "fringe": 0.0, "scan": 0.0, "halo": 0.0, "vignette": 0.0, "reflect": 0.0, "glitch": 0.0, "grade": 0.0, "warm": 0.0},
}
# The colour filter: the chapter's tones, the original black and white (no grade, no warm
# light), or every colour drained to grey. "warm" tints the glow, the core's rim light, blasts'
# light and the starry backdrop; "color" is the final saturation.
const TONE_KEYS: Array[String] = ["grade", "warm", "color"]
const TONES := {
	"chapter": {"grade": 1.0, "warm": 1.0, "color": 1.0},
	"mono": {"grade": 0.0, "warm": 0.0, "color": 1.0},
	"gray": {"grade": 0.0, "warm": 0.0, "color": 0.0},
}
# Starts on the middle preset ("soft"; the user, 2026-11-21: default to the middle, not the most).
# "v" marks settings saved after that change.
var fx: Dictionary = {"bend": .45, "fringe": .35, "scan": .5, "halo": .7, "vignette": .6, "reflect": .5, "glitch": .4, "grade": .6, "warm": .6, "color": 1.0, "depth": 1.0, "motes": 1.0, "brightness": 1.0, "v": 2.0}
var amount: float = 1.0  # the glass fades in and out (0.4 s) instead of switching
var grade_low := Vector3.ZERO
var grade_high := Vector3.ONE
var grade_sat: float = 1.0
var light: float = 0.0
var light_pos := Vector2.ZERO
var light_r: float = 400.0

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

var handing_on: bool = false

func apply_preset(preset: String) -> void:
	if PRESETS.has(preset):
		fx.merge(PRESETS[preset], true)

func preset_name() -> String:
	# Which preset the tube settings match ("custom" once a slider has been moved off one).
	for preset in PRESETS:
		var same: bool = true
		for key in TUBE_KEYS:
			same = same and absf(float(fx[key]) - float(PRESETS[preset][key])) < .01
		if same:
			return preset
	return "custom"

func apply_tone(tone: String) -> void:
	if TONES.has(tone):
		fx.merge(TONES[tone], true)

func tone_name() -> String:
	for tone in TONES:
		var same: bool = true
		for key in TONE_KEYS:
			same = same and absf(float(fx[key]) - float(TONES[tone][key])) < .01
		if same:
			return tone
	return "custom"

func load_settings(saved: Variant) -> void:
	if saved is Dictionary:
		for key in saved:
			if fx.has(key):
				fx[key] = clampf(float(saved[key]), 0.0, 2.0)
		# Saved before the default moved to the middle, and never tuned off the old default
		# (the full preset): move it to the middle once. Anything the player set stays.
		if not saved.has("v"):
			if preset_name() == "max":
				apply_preset("soft")
			fx["v"] = 2.0

func active() -> bool:
	# Everything sits behind the glass but the ending film. (The star chart and the Defense
	# Circuit read the cursor through glass_map, so their cameras follow it truly; keeping them
	# behind the glass too means no screen ever flips between flat and curved.)
	return not (is_instance_valid(game.cinema) and game.cinema.ending_active())

func _input(event: InputEvent) -> void:
	# Hand every mouse event on at the point the cursor sees through the glass. This node is
	# the last layer, so it hears input before any screen does; the original is swallowed.
	if handing_on or not event is InputEventMouse or not glass.visible:
		return
	var seen: InputEventMouse = event.duplicate()
	seen.position = glass_map(event.position)
	seen.global_position = seen.position
	get_viewport().set_input_as_handled()
	handing_on = true
	get_viewport().push_input(seen, true)
	handing_on = false

func glass_map(p: Vector2) -> Vector2:
	# What the cursor at screen point p sees through the glass (screen px of the scene below).
	if not bend_on or size.x <= 0.0 or not glass.visible:
		return p
	var c: Vector2 = p / size * 2.0 - Vector2.ONE
	var r2: float = c.dot(c)
	c *= 1.0 + BEND * amount * float(fx.bend) * r2 * r2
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

func light_at(scene_pos: Vector2, strength: float, radius: float) -> void:
	# A blast lights its surroundings for a moment (scene px, i.e. where it is behind the glass).
	if strength >= light * .6:
		light_pos = scene_pos
		light_r = radius
	light = maxf(light, strength)

func light_field(point: Vector2, strength: float, radius: float) -> void:
	# The same for a battlefield point (field px); the radius scales with the field.
	var xf: Transform2D = game.field.get_global_transform_with_canvas()
	light_at(xf * point, strength, radius * xf.get_scale().x)

func interference(amount: float) -> void:
	glitch = maxf(glitch, amount)

func new_wave() -> void:
	pass

func _process(delta: float) -> void:
	if game == null:
		return
	clock += delta
	breach_rest = maxf(0.0, breach_rest - delta)
	# Stay the last layer: screens opened later (title, chapter select, menus) go behind it.
	var parent: Node = get_parent()
	if get_index() != parent.get_child_count() - 1:
		parent.move_child(self, -1)
	var want: float = 1.0 if active() else 0.0
	amount = move_toward(amount, want, delta / .4) if bool(game.ui_motion) else want
	glass.visible = amount > .001
	if not glass.visible:
		return
	var motion: bool = bool(game.ui_motion)
	var sim = game.sim
	heat = lerpf(heat, 1.0 if float(sim.overload_t) > 0.0 else 0.0, 1.0 - exp(-6.0 * delta))
	light = maxf(0.0, light - delta * 1.6)
	# The chapter's grade eases in over a couple of seconds.
	# Title and chapter select stay neutral; the battle (and its menus) wear the chapter's grade.
	var g: Array = [Vector3.ZERO, Vector3.ONE, 1.0] if str(game.menu) == "title" else GRADES[clampi(int(sim.stage), 0, GRADES.size() - 1)]
	var k: float = 1.0 - exp(-1.5 * delta)
	grade_low = grade_low.lerp(g[0], k)
	grade_high = grade_high.lerp(g[1], k)
	grade_sat = lerpf(grade_sat, float(g[2]), k)
	var xf: Transform2D = game.field.get_global_transform_with_canvas()
	var fighting: bool = sim.mode in ["wave", "boss", "intermission"]
	glitch = maxf(0.0, glitch - delta * 1.8)
	alarm = maxf(0.0, alarm - delta * 1.5)
	glass_mat.set_shader_parameter("view_size", size)
	glass_mat.set_shader_parameter("bend", BEND * amount * float(fx.bend) if bend_on else 0.0)
	glass_mat.set_shader_parameter("fringe_k", float(fx.fringe))
	glass_mat.set_shader_parameter("vignette_k", float(fx.vignette))
	glass_mat.set_shader_parameter("reflect_k", float(fx.reflect))
	glass_mat.set_shader_parameter("grade_k", float(fx.grade))
	glass_mat.set_shader_parameter("brightness", float(fx.brightness))
	glass_mat.set_shader_parameter("warm", float(fx.warm))
	glass_mat.set_shader_parameter("color_k", float(fx.color))
	glass_mat.set_shader_parameter("amount", amount)
	glass_mat.set_shader_parameter("mouse", get_local_mouse_position())
	glass_mat.set_shader_parameter("time", clock)
	glass_mat.set_shader_parameter("glitch", glitch * float(fx.glitch) if motion else 0.0)
	glass_mat.set_shader_parameter("dim", 0.0)
	glass_mat.set_shader_parameter("heat", heat)
	glass_mat.set_shader_parameter("alarm", alarm)
	glass_mat.set_shader_parameter("scan", (1.0 if motion else .4) * float(fx.scan))
	glass_mat.set_shader_parameter("grade_low", grade_low)
	glass_mat.set_shader_parameter("grade_high", grade_high)
	glass_mat.set_shader_parameter("sat", grade_sat)
	glass_mat.set_shader_parameter("halo", float(fx.halo))
	glass_mat.set_shader_parameter("core", xf * sim.defense_position())
	glass_mat.set_shader_parameter("core_r", 170.0 * xf.get_scale().x if fighting else 0.0)
	glass_mat.set_shader_parameter("light_pos", light_pos)
	glass_mat.set_shader_parameter("light", light)
	glass_mat.set_shader_parameter("light_r", light_r)
