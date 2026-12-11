extends Control

# Expanding outline that leaves a button when it is clicked.
class Ripple extends Control:
	var t: float = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t >= .38:
			queue_free()
	func _draw() -> void:
		var k: float = t / .38
		var grow: float = 2.0 + (1.0 - pow(1.0 - k, 3.0)) * 16.0
		draw_rect(Rect2(-Vector2.ONE * grow, size + Vector2.ONE * grow * 2.0), Color(1, 1, 1, (1.0 - k) * .55), false, 1.5)

const Combat = preload("res://scripts/combat.gd")
const Battlefield = preload("res://scripts/battlefield.gd")
const UiFx = preload("res://scripts/ui_fx.gd")
const DropList = preload("res://scripts/drop_list.gd")
const SaveStore = preload("res://scripts/save_store.gd")
const RenderMode = preload("res://scripts/render_mode.gd")
const WaveReport = preload("res://scripts/wave_report.gd")
const CivView = preload("res://scripts/civ_view.gd")
const CivHud = preload("res://scripts/civ_hud.gd")
const DoctrineView = preload("res://scripts/doctrine_view.gd")
const ZoneMap = preload("res://scripts/zone_map.gd")
const ZoneWarp = preload("res://scripts/zone_warp.gd")
const ZoneGuide = preload("res://scripts/zone_guide.gd")
const Tutor = preload("res://scripts/tutor.gd")
const PushGlide = preload("res://scripts/push_glide.gd")
const BarKey = preload("res://scripts/bar_key.gd")
const ScreenPinch = preload("res://scripts/screen_pinch.gd")
const IntroCard = preload("res://scripts/intro_card.gd")
const Catalog = preload("res://scripts/catalog.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
const Growth = preload("res://scripts/growth.gd")
const AudioDirector=preload("res://scripts/audio_director.gd")
var audio: Node
var steam_features: Node
var city_combat_hints: bool=false
var camera_comfort: bool=false
var reduced_effects: bool=false
var auto_ops: int=1  # TODO 379: 0 off, 1 machines go off on their own, 2 the ultimate too
var auto_trunks: bool=false  # TODO 388: the trunks buy their own levels (the big upgrades stay by hand)
var auto_trunk_t: float=0.0
var ult_idle: float=0.0
var ui_motion: bool=true
var enemy_click_priority: bool=false
var language: String = "zh"
# Interface languages: Chinese is the source text, every other language has locales/<code>.json.
const LANGUAGES: Array[String] = ["zh", "en", "ja", "ko", "zh_TW", "fr", "de", "es", "pt_BR", "ru", "ar"]
const LANGUAGE_NAMES: Dictionary = {"zh": "简体中文", "en": "English", "ja": "日本語", "ko": "한국어", "zh_TW": "繁體中文", "fr": "Français", "de": "Deutsch", "es": "Español", "pt_BR": "Português", "ru": "Русский", "ar": "العربية"}
# Windows system faces that draw each script natively; the shared Chinese face stays as fallback.
const LANGUAGE_FONTS: Dictionary = {"ja": ["Yu Gothic UI", "Meiryo UI"], "ko": ["Malgun Gothic"], "zh_TW": ["Microsoft JhengHei UI", "Microsoft JhengHei"], "ar": ["Segoe UI", "Tahoma"]}
var preferences_path := "user://skyguard_preferences.cfg"
var title_screen: Control
var tech_tree: Control  # the Defense Circuit while it is open
var power_base: float = -1.0  # nominal_dps when the circuit opened (TODO 381); -1 = none
# Seamless screen changes: the camera dives into the defense core and back out of it.
const DIVE_ZOOM := 2.4
const FREEZE := 0.35            # pausing: battle time runs down to a stop over this long
var dive: float = 0.0           # 0 normal view .. 1 the camera deep inside the defense core
var dive_goal: float = 0.0
var dive_rate: float = 3.0
# The dive runs on a timed ease-in-out (slow start, glide, soft landing), never a lunge.
var dive_from: float = 0.0
var dive_t: float = 1.0
var dive_len: float = 1.0
var dive_glow: Control          # the core's light flooding the screen as the camera dives
var dive_tex: GradientTexture2D
var freeze_t: float = 0.0
var modal_origin := Vector2(-1, -1)  # the next modal rises out of this screen point
var language_button: Button
var pointer_frame: UiFx.PointerFrame
var cursor_finder: UiFx.CursorFinder
var checkpoint_save_requested: bool = false
var field_origin:=Vector2.ZERO
var field_zoom: float=1.0
var sim = Combat.new()
var store = SaveStore.new()
var field: Node2D
var font: Font
var ui: Control
var shade: ColorRect
var modal: PanelContainer
var stage_label: Label
var money_label: Label
# Live firepower readout under the money: damage and kills per game second.
var rate_label: Label
var rate_timer: float=0
var rate_damage: float=0
var rate_kills: float=0
var last_damage_total: float=0
var last_kills: int=0
var last_rate_time: float=0
var wave_label: Label
var health_label: Label
var hint: Label
var scale_label: Label
var city_tactics: Node
var boss_box: Control
var boss_title: Label
var boss_timer: Label
var boss_bar: ProgressBar
var wave_fx_label: Label
var skill_buttons: Dictionary = {}  # build -> Button
var skill_aim: String = ""  # a build skill waiting for a click on the field
var tutorials_seen: Array = []  # "world", "circuit": the one-time guides already shown (TODO 349)
var tutorials_on: bool = not SaveStore.test_run()  # tests switch the guides on when they want them
var wave_reports: bool = true  # the few seconds' report between waves (tests may switch it off)
var pending_report: Dictionary = {}
var wave_report: Control
var civ_view: Control  # the civilization network (TODO 399)
var civ_hud: Control    # its ring on the battlefield and the chapter-end draw-in
var civ_was_paused: bool = false
var doctrine_view: Control  # the main protocol (TODO 399 step 3)
var doctrine_was_paused: bool = false
var protocol_prompt: bool = not SaveStore.test_run()  # the choice opens by itself (tests opt in)
var test_cursor: Vector2 = Vector2.INF  # tests aim here instead of moving the real mouse
var aim_drag: bool = false  # the left button is held from a press on an enemy or on bare field
# Smoothed HUD values: bars glide, the boss bar keeps a lagging "damage ghost",
# lost defense shakes the health readout, a new wave number pops.
var boss_ghost: ProgressBar
var boss_shown: float = 100
var ghost_shown: float = 100
var ghost_hold: float = 0
var boss_fx: UiFx.BossBar
var ult_overlay: UiFx.UltOverlay
var cam_zoom: float = 1.0
var cam_target: float = 1.0
var cam_focus: Vector2 = Vector2(500,325)
var hitstop: float = 0.0
var boss_was_visible: bool = false
var cinema: UiFx.Cinema
var ending_skip: Button
var cine_mode: String = ""
var cam_hold: float = 0.0
var shatter: ColorRect
var resume_fx: UiFx.Resume
var lens: ColorRect
var mandel: ColorRect
var shatter_seeds: PackedVector2Array = PackedVector2Array()
var wave_shown: float = 0
var health_seen: float = 100
var health_shake: float = 0
var wave_seen: String = ""
var wave_bar: ProgressBar
var render_fell_back: bool = false  # this start turned compatibility rendering on (RenderMode)
var toast: Label
var toast_time: float = 0
var siege_news: String = ""  # Core Siege's opening notice, held until the toast is free
var accumulator: float = 0
const SIM_STEP: float = 1.0 / 60.0
const MAX_SIM_STEPS: int = 16
# Enough for three late-game ticks: the battle keeps real time down to about 20 fps
# (a smaller budget turned slow frames into slow motion).
const SIM_BUDGET_USEC: int = 13000
var sim_steps_this_frame: int = 0
var save_timer: float = 0
var ui_timer: float = 0
var purchase_count: int = 1
var menu: String = ""
var protocol_ui: Node
var cards: Array[Dictionary] = []
var auto_button: Button
var hud_auto_button: Button
var ult_button: Button
var overload_button: Button  # core overload, from chapter 2 (late_game.gd)
var lever: Node2D  # the overload's lever and code (core_lever.gd)
var rigs: Node2D  # the other machines on the field (field_rigs.gd)
const SIEGE_STAGE := 2  # whose enemies come at the core
var forge: Node2D  # the machine inside the core, between scales (core_forge.gd)
var siege: Node2D  # Core Siege, the level with no guns but the core (core_siege.gd)
var duel: Control  # Core Siege's duel, two players and two cores (siege_duel.gd), while it is up
var dock: Control  # action_dock.gd: skills, overload and the ultimate as one row of keycaps
var bar_fx: Control  # bar_fx.gd: the bottom bar as a live panel (tilt, light, waves)
var cockpit: Control  # cockpit.gd: curved glass + command-deck housing (docs/COCKPIT_UI.md)
var display_font: Font  # Chakra Petch for numbers and titles, the UI font behind it
var depth: RefCounted  # depth_layers.gd: parallax backdrop behind the field, motes in front
var health_x: float = 0.0
var deck_panel: Control  # deck_panel.gd: gauges, rolling money, console keys
var overload_fill: ColorRect
var weak_hint_seen: bool = false
var ult_fill: ColorRect
var ult_ready_seen: bool = false
# Fast-forward: the fixed 60 Hz sim simply takes more steps per frame, so a run
# plays out identically at any speed; field animation scales with it.
const SPEEDS: Array[int]=[1,2,4,8]
const RELEASE_SPEEDS: Array[int]=[1,2]
var game_speed: int=1
var speed_button: Button
var map_button: Button
var zone_map: Control
var zone_was_paused: bool = false
var zone_guide: Control   # the first-time guide to the zone map (TODO 420)
var tutor: Node            # the new-player steps (TODO 429)
var push_button: Button    # the auto-push switch (TODO 429)
var farm_hint: bool = false  # the first breach: the zone map says how to go back
var push_glide_mark: String = ""  # TODO 430: the break whose glide has been played
var zone_pinch: Control   # the bend into / out of the map (TODO 424)
# Developer mode (` key): test shortcuts and extra fast-forward steps.
var dev_mode: bool=false
# Celestial conversion card: opens beside a clicked body, battle keeps running.
var body_card: PanelContainer
var body_card_slot: int=-1
var body_card_stage: int=-1
var body_card_readonly: bool=false
var body_card_silo: bool=false
var silo_card_modes: Array[Button]=[]
var silo_card_options: VBoxContainer
var body_card_modes: Array[Button] = []
var body_card_pinned: bool=false
var body_card_details: Label
var body_card_button: Button
var body_card_price: Label
var body_card_star: Button  # raise this body a star (TODO 348)
var body_card_stars: Label
var body_card_roles: Array[Button] = []   # body specialisation (TODO 399 step 6)
var body_card_role_note: Label
var body_card_role_box: VBoxContainer
# Boss kills play in slow motion for a moment (real seconds left).
var slowmo: float=0
var dev_god: bool=false
var dev_bar: HFlowContainer
var dev_god_button: Button
var dev_ult_button: Button
var dev_ult_kind_button: Button
var dev_lever_button: Button
var dev_rig_button: Button
var dev_neutrino_button: Button
var rig_buttons: Dictionary = {}  # machine type -> its keycap on the dock
var dev_rig_next: int = 0
var weapon_button: Button
var saved: Dictionary = {}
var proof: bool = false
var proof_frame: int = 0
var capture_at: int = 120
var capture_path: String = ""
var benchmark: bool = false
var performance_frames: Array[float] = []
var sound_on: bool = true
var old_kills: int = 0
var old_shots: int = 0
var display_mode: String=""
var display_stage: int=-1
# Money rolls toward the real value and pops on income.
var shown_money: float=0
var money_pulse: float=0
# Ultimate loot counter under the wallet: rolls up with the coin stream, lands on the real total.
var loot_label: Label
var loot_peak: float=0
var loot_shown: float=0
var loot_hold: float=0
var loot_pop: float=0

func panel_style(color: Color, edge: Color = Color("373737"), radius: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	return box

const KEY_RADIUS := 10

func soft_key(color: Color, edge: Color, glow: bool) -> StyleBoxFlat:
	# The game's button: a rounded dark-glass key with a warm hairline; main actions glow softly.
	var box := panel_style(color, edge, KEY_RADIUS)
	box.anti_aliasing = true
	box.corner_detail = 10
	if glow:
		box.shadow_color = Color(1, .79, .3, .1)
		box.shadow_size = 10
	return box

func label(text: String, size: int = 18, color: Color = Color("eeeeee")) -> Label:
	var l := Label.new()
	l.text = TranslationServer.translate(text)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func button(text: String, callback: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = TranslationServer.translate(text)
	b.custom_minimum_size = Vector2(0,46)
	b.add_theme_stylebox_override("normal",soft_key(Color(.12,.12,.125,.92) if primary else Color(.09,.09,.095,.9),Color(1,.82,.45,.5) if primary else Color(1,.86,.6,.16),primary))
	b.add_theme_stylebox_override("hover",soft_key(Color(.13,.13,.135,.95),Color("ededed"),primary))
	b.add_theme_stylebox_override("pressed",soft_key(Color(.12,.12,.12,.95),Color("ffffff"),false))
	b.add_theme_stylebox_override("disabled",soft_key(Color(.07,.07,.075,.8),Color(1,1,1,.08),false))
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("ededed")
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",Color("efefef"))
	b.add_theme_color_override("font_disabled_color",Color("6c6c6c"))
	b.pressed.connect(callback)
	juice(b)
	b.set_meta("fx",UiFx.decorate(b, func(): return ui_motion))
	return b

# Click feedback; the shared FxLayer owns continuous hover/press motion.
func bar_style(b: Button, primary: bool) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_color_override("font_color", Color("ffc94d") if primary else Color(.86, .86, .84))
	b.add_theme_color_override("font_hover_color", Color(1, .9, .6) if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color("ffc94d") if primary else Color(.86, .86, .84))
	var deco: Control = BarKey.new()
	b.add_child(deco)
	deco.setup(b, primary, field.GlowTexture if field != null else null)

func juice(b: Button) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * .5)
	b.button_up.connect(func():
		if ui_motion and b.is_hovered() and not b.disabled:
			burst(b, false, false))

func burst(anchor: Control, amber: bool, large: bool) -> void:
	if not is_instance_valid(anchor):
		return
	var fx := UiFx.ClickBurst.new()
	var rect: Rect2 = cockpit.bent_rect(anchor.get_global_rect())
	var mouse: Vector2 = get_global_mouse_position()
	fx.setup(rect, mouse if rect.has_point(mouse) else rect.get_center(), amber, large)
	add_child(fx)

func spring(node: Control, target: float, duration: float) -> void:
	if not is_instance_valid(node):
		return
	var previous = node.get_meta("spring_tween") if node.has_meta("spring_tween") else null
	if previous is Tween and previous.is_valid():
		previous.kill()
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE * target, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	node.set_meta("spring_tween", tween)

# A purchase lights its card and floats "+N" off the button.
func celebrate(anchor: Control, text: String) -> void:
	if not is_instance_valid(anchor):
		return
	var card: Control = anchor.get_parent().get_parent() if anchor.get_parent() and anchor.get_parent().get_parent() is Control else anchor
	burst(anchor, true, true)
	card.modulate = Color(1.9, 1.9, 1.9)
	card.create_tween().tween_property(card, "modulate", Color.WHITE, .35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var tag := label(text, 26, Color("ffc94d"))
	tag.position = anchor.global_position + Vector2(anchor.size.x * .5 - 16, -6)
	tag.z_index = 60
	add_child(tag)
	tag.pivot_offset = Vector2(16, 14)
	tag.scale = Vector2.ONE * .4
	var rise := tag.create_tween().set_parallel(true)
	rise.tween_property(tag, "scale", Vector2.ONE, .32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(tag, "position:y", tag.position.y - 54, .75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.tween_property(tag, "modulate:a", 0.0, .45).set_delay(.35)
	rise.chain().tween_callback(tag.queue_free)

# Children fade and rise in one after another instead of popping together.
func stagger(container: Node, gap: float = .035) -> void:
	var i: int = 0
	for child in container.get_children():
		if child is Control:
			var item: Control = child
			item.modulate.a = 0.0
			var tween := item.create_tween()
			tween.tween_interval(i * gap)
			tween.tween_property(item, "modulate:a", 1.0, .22)
			i += 1

func _ready() -> void:
	render_fell_back = RenderMode.on_start()
	if sim.playtest():
		# The Playtest keeps its own saves, star chart and achievements: a full-game save on the
		# same machine is never read, shortened or overwritten by it.
		store.legacy_path = "user://steam_playtest/skyguard_save_v1.json"
		store.path = store.legacy_path
		store.profile_root = "user://steam_playtest"
		if not SaveStore.test_run():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://steam_playtest"))
	var preferences := ConfigFile.new()
	if not OS.has_feature("web") and preferences.load(preferences_path) == OK:
		language = str(preferences.get_value("ui", "language", language_code(OS.get_locale())))
	elif not OS.has_feature("web"):
		language = language_code(OS.get_locale())
	apply_language(language, false)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	# The startup language picks the primary face; the fallbacks draw every other script, so a
	# language switch never edits a live font (doing that blanked already-shaped title text).
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(LANGUAGE_FONTS.get(language, []) + ["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
	var fallbacks: Array[Font] = []
	for code in LANGUAGE_FONTS:
		var face := SystemFont.new()
		face.font_names = PackedStringArray(LANGUAGE_FONTS[code])
		fallbacks.append(face)
	system_font.fallbacks = fallbacks
	font = load("res://assets/fonts/SkyguardSC.ttf") if OS.has_feature("web") else system_font
	var skin := Theme.new()
	skin.default_font = font
	skin.default_font_size = 16
	theme = skin
	var bg := ColorRect.new()
	bg.color = Color("141414")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	field = Battlefield.new()
	field.sim = sim
	add_child(field)
	sim.execute_on = not store.test_run()
	sim.gate_on = sim.execute_on
	# Rewritten pi: the rendered battlefield shatters (shader over a fresh frame copy).
	var shatter_copy := BackBufferCopy.new()
	shatter_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(shatter_copy)
	shatter = ColorRect.new()
	shatter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shatter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shatter_mat := ShaderMaterial.new()
	shatter_mat.shader = preload("res://assets/shatter.gdshader")
	shatter.material = shatter_mat
	shatter.visible = false
	add_child(shatter)
	# Photoid: a gravitational lens follows the particle in.
	lens = ColorRect.new()
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lens_mat := ShaderMaterial.new()
	lens_mat.shader = preload("res://assets/lens.gdshader")
	lens.material = lens_mat
	lens.visible = false
	add_child(lens)
	# Mandelbrot: the real set blooms over the battlefield (no screen copy needed).
	mandel = ColorRect.new()
	mandel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mandel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mandel_mat := ShaderMaterial.new()
	mandel_mat.shader = preload("res://assets/mandelbrot.gdshader")
	mandel.material = mandel_mat
	mandel.visible = false
	add_child(mandel)
	dive_glow = Control.new()
	dive_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dive_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_add := CanvasItemMaterial.new()
	glow_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	dive_glow.material = glow_add
	var glow_grad := Gradient.new()
	glow_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	glow_grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, .45), Color(1, 1, 1, .1), Color(1, 1, 1, 0)])
	dive_tex = GradientTexture2D.new()
	dive_tex.gradient = glow_grad
	dive_tex.fill = GradientTexture2D.FILL_RADIAL
	dive_tex.fill_from = Vector2(.5, .5)
	dive_tex.fill_to = Vector2(1, .5)
	dive_glow.draw.connect(draw_dive_glow)
	add_child(dive_glow)
	# Depth: stars and nebula behind the field (right after the background), motes in front of it.
	depth = preload("res://scripts/depth_layers.gd").new()
	depth.setup(self, bg.get_index() + 1)
	var face: FontFile = load("res://assets/fonts/ChakraPetch-SemiBold.ttf")
	display_font = face.duplicate()
	display_font.fallbacks = [font]
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui)
	# The battle and its HUD are seen through curved glass, like a tube screen.
	cockpit = preload("res://scripts/cockpit.gd").new()
	cockpit.name = "Cockpit"
	add_child(cockpit)
	cockpit.setup(self)
	build_hud()
	for readout in [stage_label, money_label, loot_label, wave_label, health_label]:
		readout.add_theme_font_override("font", display_font)
	# The veil reads the frame as bent by the glass.
	var veil_copy := BackBufferCopy.new()
	veil_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(veil_copy)
	shade = ColorRect.new()
	# Menus over the battle drain and dim it instead of blacking it out.
	shade.color = Color.WHITE
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://assets/pause_veil.gdshader")
	shade.material = veil
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	shade.hide()
	sim.notice.connect(show_notice)
	sim.wave_closed.connect(func(report: Dictionary):
		# TODO 429: a wave held inside 40 s goes straight on — no report card.
		if wave_reports and not sim.siege and float(report.get("time", 0.0)) >= sim.FAST_CLEAR:
			pending_report = report
		if is_instance_valid(tutor):
			tutor.wave_held()
		if sim.quick_break and sim.mastery > 0 and not sim.push_on() and not sim.siege:
			show_notice(words("速通 · 熟练 %d 层 · 本区域赏金 +%d%%", "Fast clear · mastery %d · this zone's bounty +%d%%") % [sim.mastery, int(round(sim.mastery * sim.MASTERY_STEP * 100.0))]))
	sim.checkpoint.connect(func(): checkpoint_save_requested=true)
	sim.node_added.connect(func(st: int): if is_instance_valid(civ_hud): civ_hud.play_join(st, field.get_global_transform_with_canvas() * sim.defense_position()))
	store.save_failed.connect(func(_file: String, reason: String):
		push_warning("Autosave failed: "+reason)
		if is_instance_valid(toast) and is_inside_tree():
			show_notice(words("存档未能写入，请检查磁盘空间或目录权限", "Save failed. Check disk space and folder permissions.")))
	sim.zone_opened.connect(func(s: int, w: int):
		show_notice(words("新区域已开放 · %s · 打开区域地图前往 [M]", "New zone open · %s · open the zone map to go [M]") % (words("巨型威胁", "the colossus") if w >= 11 else words("第 %d 波", "wave %d") % w))
		if tutorials_on and not "zones" in tutorials_seen and not is_instance_valid(zone_guide) and not (is_instance_valid(tutor) and is_instance_valid(tutor.tip)):
			zone_guide = ZoneGuide.new()
			ui.add_child(zone_guide)
			zone_guide.setup(self))
	sim.stage_changed.connect(func():
		update_hud()
		refresh_push_button()
		layout())
	sim.stage_entered.connect(func():
		if protocol_prompt and Civ.protocol_open(sim) and sim.protocol == "":
			# Chapter 2 (or a replayed later chapter): the main protocol is chosen as it begins.
			get_tree().create_timer(1.2).timeout.connect(func(): if sim.protocol == "" and menu == "": open_doctrine_view())
		if sim.challenge < 0 and protocol_ui != null:
			protocol_ui.ensure_meta()
			if sim.stage > protocol_ui.meta.reached:
				protocol_ui.meta.reached = sim.stage
				protocol_ui.persist()
		var report: String = chapter_report()
		if sim.challenge < 0:
			siege_news = announce_siege(false)
		show_notice((words("上一章伤害：", "Last chapter's damage: ") + report + "\n" if report != "" else "") + sim.stage_data().briefing))
	protocol_ui = preload("res://scripts/protocol_ui.gd").new()
	protocol_ui.setup(self)
	add_child(protocol_ui)
	sim.draft_ready.connect(func(reason): protocol_ui.call_deferred("open_draft", reason))
	sim.fork_ready.connect(func(): protocol_ui.call_deferred("open_fork"))
	sim.wave_event.connect(func(id): protocol_ui.on_wave_event(id))
	sim.afterglow_gained.connect(func(amount, reason): protocol_ui.on_afterglow(amount, reason))
	audio=AudioDirector.new()
	add_child(audio)
	lever = preload("res://scripts/core_lever.gd").new()
	field.add_child(lever)
	lever.setup(self)
	rigs = preload("res://scripts/field_rigs.gd").new()
	field.add_child(rigs)
	rigs.setup(self)
	forge = preload("res://scripts/core_forge.gd").new()
	add_child(forge)
	forge.setup(self)
	siege = preload("res://scripts/core_siege.gd").new()
	field.add_child(siege)
	siege.setup(self)
	audio.set_enabled(false)
	sim.fired.connect(audio.fire)
	sim.turret_fired.connect(audio.turret)
	sim.arch_introduced.connect(on_arch_introduced)
	sim.shield_broken.connect(audio.shield_broken)
	sim.enemy_split.connect(audio.enemy_split)
	sim.minion_launched.connect(audio.minion_launched)
	sim.ultimate_fired.connect(audio.ultimate)
	sim.ultimate_impact.connect(audio.ultimate_impact)
	sim.droplet_arrive.connect(audio.droplet_arrive)
	sim.droplet_shatter.connect(audio.droplet_shatter)
	sim.flattened.connect(audio.flattened)
	sim.fourier_hit.connect(audio.fourier_hit)
	sim.prime_strike.connect(audio.prime_strike)
	sim.boss_skill.connect(audio.boss_skill)
	sim.late_event.connect(audio.late_event)
	sim.late_event.connect(field.on_late_event)
	sim.late_event.connect(on_late_event)
	sim.boss_launched.connect(audio.boss_launched)
	sim.shot_deflected.connect(audio.deflected)
	sim.body_strike.connect(audio.body_strike)
	sim.shell_burst.connect(audio.shell_burst)
	sim.hit.connect(audio.impact)
	sim.destroyed.connect(audio.destruction)
	sim.fired.connect(field.on_fire)
	sim.hit.connect(field.on_hit)
	sim.destroyed.connect(field.on_destroyed)
	field.cleared.connect(func(final: bool):
		# The tide breaking all at once (TODO 382): a heavy blow; the last of a crowded wave, deeper.
		audio.sfx("quake_boom" if final else "kill_big", -4.0 if final else -7.0, .85 if final else .9, true))
	sim.destroyed.connect(dock.on_kill)
	# Big blasts light their surroundings on the glass; sounds sit where they happen.
	sim.destroyed.connect(light_boss_fall)
	sim.ultimate_impact.connect(light_ultimate)
	sim.late_event.connect(light_late_event)
	audio.pan_of = func(point: Vector2) -> float: return (field.get_global_transform_with_canvas() * point).x / maxf(1.0, size.x)
	sim.members_removed.connect(field.on_members_removed)
	sim.pierced.connect(field.on_pierced)
	sim.status_fx.connect(field.on_status_fx)
	sim.speed_clear.connect(func(bonus: float, saved: float): show_notice(words("快速歼灭 · 提前 %d%% · 奖励 $", "Speed clear · %d%% early · bonus $") % int(round(saved * 100)) + Catalog.number(bonus)))
	field.reaction_label = func(id: String) -> String: return protocol_ui.t(protocol_ui.Protocol.REACTIONS[id].n) if protocol_ui.Protocol.REACTIONS.has(id) else id
	sim.turret_fired.connect(field.on_turret_fired)
	sim.body_fired.connect(field.on_body_fired)
	sim.shell_burst.connect(field.on_shell_burst)
	sim.body_strike.connect(field.on_body_strike)
	sim.ultimate_fired.connect(field.on_ultimate_fired)
	sim.ultimate_impact.connect(field.on_ultimate_impact)
	sim.prime_strike.connect(field.on_prime_strike)
	sim.flattened.connect(field.on_flattened)
	sim.droplet_pass.connect(field.on_droplet_pass)
	sim.droplet_shatter.connect(field.on_droplet_shatter)
	sim.fourier_tour.connect(field.on_fourier_tour)
	sim.fourier_hit.connect(field.on_fourier_hit)
	sim.string_snap.connect(field.on_string_snap)
	sim.weapon_strike.connect(field.on_weapon_strike)
	sim.shot_deflected.connect(field.on_shot_deflected)
	sim.droplet_pass.connect(func(_pts): hitstop = maxf(hitstop, .05))
	sim.droplet_arrive.connect(field.on_droplet_arrive)
	sim.droplet_arrive.connect(func(_p): hitstop = maxf(hitstop, .18))
	sim.fourier_hit.connect(func(_p,_i,_n): hitstop = maxf(hitstop,.012))
	sim.boss_launched.connect(field.on_boss_launched)
	sim.boss_skill.connect(field.on_boss_skill)
	sim.ultimate_loot.connect(field.on_ultimate_loot)
	sim.ultimate_fired.connect(on_ult_fired)
	sim.ultimate_impact.connect(on_ult_impact)
	sim.prime_strike.connect(func(_p,_pts): hitstop = maxf(hitstop,.035))
	sim.body_converted.connect(field.on_body_converted)
	sim.body_starred.connect(field.on_body_starred)
	sim.wave_called.connect(on_wave_called)
	sim.peak_warned.connect(on_peak_warned)
	sim.peak_came.connect(on_peak_came)
	sim.vanguard_down.connect(on_vanguard_down)
	sim.body_starred.connect(star_up_sound)
	sim.retargeted.connect(field.on_retargeted)
	sim.focused.connect(field.on_focused)
	resized.connect(layout)
	parse_proof()
	steam_features = preload("res://scripts/steam_features.gd").new()
	add_child(steam_features)
	steam_features.setup(self)
	audio.set_enabled(sound_on and (not proof or "--listen" in OS.get_cmdline_user_args()))
	if not proof:
		saved = store.read_game()
		if not OS.has_feature("web") and not preferences.has_section_key("ui", "language"):
			apply_language(str(saved.get("settings", {}).get("language", language)), false)
		sound_on = bool(saved.get("settings",{}).get("sound",true))
		city_combat_hints=bool(saved.get("settings",{}).get("city_combat_hints",false))
		camera_comfort=bool(saved.get("settings",{}).get("camera_comfort",false))
		reduced_effects=bool(saved.get("settings",{}).get("reduced_effects",false))
		auto_ops=clampi(int(saved.get("settings",{}).get("auto_ops",1)),0,2)
		auto_trunks=bool(saved.get("settings",{}).get("auto_trunks",false))
		ui_motion=bool(saved.get("settings",{}).get("ui_motion",true))
		enemy_click_priority=bool(saved.get("settings",{}).get("enemy_click_priority",false))
		audio.music_level=clampf(float(saved.get("settings",{}).get("music_level",.55)),0,1)
		audio.effects_level=clampf(float(saved.get("settings",{}).get("effects_level",.65)),0,1)
		game_speed=int(saved.get("settings",{}).get("game_speed",1))
		tutorials_seen=Array(saved.get("settings",{}).get("tutorials",[]))
		cockpit.load_settings(saved.get("settings",{}).get("screen_fx",{}))
		if game_speed not in allowed_speeds():
			game_speed=1
		if not OS.has_feature("web") and preferences.has_section("ui"):
			sound_on = bool(preferences.get_value("ui","sound",sound_on))
			city_combat_hints=bool(preferences.get_value("ui","city_combat_hints",city_combat_hints))
			camera_comfort = bool(preferences.get_value("ui","camera_comfort",camera_comfort))
			reduced_effects = bool(preferences.get_value("ui","reduced_effects",reduced_effects))
			auto_ops = clampi(int(preferences.get_value("ui","auto_ops",auto_ops)),0,2)
			auto_trunks = bool(preferences.get_value("ui","auto_trunks",auto_trunks))
			ui_motion = bool(preferences.get_value("ui","ui_motion",ui_motion))
			enemy_click_priority = bool(preferences.get_value("ui","enemy_click_priority",enemy_click_priority))
			audio.music_level = clampf(float(preferences.get_value("ui","music_level",audio.music_level)),0,1)
			audio.effects_level = clampf(float(preferences.get_value("ui","effects_level",audio.effects_level)),0,1)
			cockpit.load_settings(preferences.get_value("ui","screen_fx",{}))
			tutorials_seen=Array(preferences.get_value("ui","tutorials",tutorials_seen))
		refresh_speed_button()
		audio.set_enabled(sound_on)
		show_title()
	if DisplayServer.get_name()=="headless":audio.set_enabled(false)
	if "--silent-output" in OS.get_cmdline_user_args():AudioServer.set_bus_volume_db(0,-80)
	layout()
	update_hud()
	pointer_frame = UiFx.PointerFrame.new()
	pointer_frame.motion_enabled = func(): return ui_motion
	pointer_frame.style_id = 2  # the glowing arrow that splits into a button's corner frame (TODO 339)
	pointer_frame.target_rect = cursor_target_rect
	pointer_frame.over_button = func(): return cursor_button() != null
	pointer_frame.normal_style = func():
		var lock: float = smoothstep(0.0,1.0,field.reticle_lock) if field.show_reticle else 0.0
		return {"spin":field.clock*1.4*(1.0-lock),"lock":lock,"ink":(UiFx.ACCENT if field.lock_priority else UiFx.INK).lerp(UiFx.INK,1.0-lock)}
	# Finding the pointer without changing it (TODO 359): edge rulers, a dark pool, shake rings.
	cursor_finder = UiFx.CursorFinder.new()
	cursor_finder.frame = pointer_frame
	cursor_finder.unmap = cockpit.glass_unmap
	cursor_finder.map = cockpit.glass_map
	cursor_finder.active = func(): return menu=="" and sim.mode in ["wave","boss","intermission"] and not cinema.ending_active()
	cursor_finder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cursor_finder)
	var rulers := UiFx.RulerLayer.new()
	rulers.finder = cursor_finder
	rulers.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rulers)
	move_child(rulers, cockpit.get_index())  # behind the glass: the tube filter applies
	add_child(pointer_frame)
	field.unified_cursor = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func light_boss_fall(point: Vector2, _weapon: int, _members: int, boss: bool, _kind: String) -> void:
	if boss:
		cockpit.light_field(point, 1.0, 520.0)

func light_ultimate(_kind: String, point: Vector2) -> void:
	cockpit.light_field(point, 1.0, 640.0)

func light_late_event(kind: String, point: Vector2) -> void:
	match kind:
		"weak_break":
			cockpit.light_field(point, .8, 260.0)
		"overload":
			cockpit.light_field(point, .7, 360.0)

func cursor_screen() -> Vector2:
	return get_global_mouse_position() if test_cursor == Vector2.INF else test_cursor

func cursor_button() -> Button:
	var b: Button = UiFx.hovered_button(get_viewport())
	# "frame": buttons that dropped the stock hover pour for their own look (chapter nameplates,
	# dock keys) still get the arrow's corner frame like every other button.
	if b != null and (b.has_meta("fx") or b.has_meta("frame")) and not b.disabled and b.is_visible_in_tree():
		return b
	return null

func cursor_target_rect(mouse: Vector2) -> Rect2:
	var b: Button = cursor_button()
	if b != null:
		var box: Rect2 = cockpit.bent_rect(b.get_global_rect())
		return box.grow(7.0)
	var center: Vector2 = mouse
	var radius: float = 13.0
	if forge.hovering():
		center = cockpit.glass_unmap(forge.hover_point())
		radius = 46.0
		return Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0)
	if lever.hover != "":
		center = cockpit.glass_unmap(field.to_global(lever.hover_point()))
		radius = lever.hover_radius() * field.global_scale.x
		return Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0)
	if field.show_reticle and field.reticle_lock > 0.0:
		var lock: float = smoothstep(0.0,1.0,field.reticle_lock)
		center = mouse.lerp(cockpit.glass_unmap(field.to_global(field.lock_pos)),lock)
		radius = lerpf(radius,(field.lock_radius+12.0)*field.global_scale.x,lock)
	return Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0)

func build_hud() -> void:
	var line := ColorRect.new()
	line.color = Color("2d2d2d")
	line.position = Vector2(36,116)
	line.size = Vector2(1528,1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(line)
	stage_label = label(TranslationServer.translate("城市"),30)
	ui.add_child(stage_label)
	scale_label = label("",13,Color("8a8a8a"))
	ui.add_child(scale_label)
	money_label = label("$ 0",28,Color("ededed"))
	ui.add_child(money_label)
	loot_label = label("",24,Color("ffc94d"))
	loot_label.visible = false
	ui.add_child(loot_label)
	rate_label = label("",13,Color("8a8a8a"))
	ui.add_child(rate_label)
	wave_label = label(TranslationServer.translate("第 01 / 10 波"),19)
	ui.add_child(wave_label)
	health_label = label(TranslationServer.translate("防线耐久 100%"),18,Color("b4b4b4"))
	ui.add_child(health_label)
	wave_fx_label = label("",13,Color("ffc94d"))
	ui.add_child(wave_fx_label)
	wave_bar = ProgressBar.new()
	wave_bar.show_percentage = false
	wave_bar.add_theme_stylebox_override("background",panel_style(Color("262626"),Color("262626"),2))
	wave_bar.add_theme_stylebox_override("fill",panel_style(Color("ededed"),Color("ededed"),2))
	for key in ["background","fill"]:
		var bar_style: StyleBoxFlat = wave_bar.get_theme_stylebox(key)
		bar_style.content_margin_top=0
		bar_style.content_margin_bottom=0
	ui.add_child(wave_bar)
	boss_box = Control.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(boss_box)
	boss_title = label(TranslationServer.translate("巨型威胁"),16,Color("ededed"))
	boss_box.add_child(boss_title)
	boss_timer = label("",16,Color("ffc94d"))
	boss_box.add_child(boss_timer)
	boss_timer.position = Vector2(470,0)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.position = Vector2(0,30)
	boss_bar.size = Vector2(640,5)
	boss_bar.add_theme_stylebox_override("background",panel_style(Color("2a2a2a"),Color("2a2a2a"),2))
	boss_bar.add_theme_stylebox_override("fill",panel_style(Color("ffc94d"),Color("ffc94d"),2))
	for key in ["background","fill"]:
		var bar_style: StyleBoxFlat = boss_bar.get_theme_stylebox(key)
		bar_style.content_margin_top=0
		bar_style.content_margin_bottom=0
	boss_ghost = ProgressBar.new()
	boss_ghost.show_percentage = false
	boss_ghost.position = boss_bar.position
	boss_ghost.size = boss_bar.size
	boss_ghost.add_theme_stylebox_override("background",panel_style(Color(0,0,0,0),Color(0,0,0,0),2))
	boss_ghost.add_theme_stylebox_override("fill",panel_style(Color("ededed"),Color("ededed"),2))
	for key in ["background","fill"]:
		var ghost_style: StyleBoxFlat = boss_ghost.get_theme_stylebox(key)
		ghost_style.content_margin_top=0
		ghost_style.content_margin_bottom=0
	boss_box.add_child(boss_ghost)
	boss_box.add_child(boss_bar)
	boss_bar.visible = false
	boss_ghost.visible = false
	boss_title.visible = false
	boss_timer.visible = false
	boss_fx = UiFx.BossBar.new()
	boss_fx.size = Vector2(640,70)
	boss_box.add_child(boss_fx)
	boss_bar.add_theme_stylebox_override("background",panel_style(Color(0,0,0,0),Color(0,0,0,0),2))
	# The bar is painted by bar_fx (under it); the panel only holds its buttons.
	bar_fx = preload("res://scripts/bar_fx.gd").new()
	bar_fx.name = "BarFx"
	bar_fx.game = self
	ui.add_child(bar_fx)
	var bottom := Panel.new()
	bottom.name = "Bottom"
	bottom.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	ui.add_child(bottom)
	bar_fx.bar = bottom
	ui.move_child(boss_box,-1)
	hint = label("",15,Color("a6a6a6"))
	bottom.add_child(hint)
	hint.position = Vector2(24,23)
	hud_auto_button = button(TranslationServer.translate("开启自动防御 · $200"),buy_automation_from_hud,true)
	hud_auto_button.name = "AutomationButton"
	hud_auto_button.visible = false
	bottom.add_child(hud_auto_button)
	var shop := button(TranslationServer.translate("防线升级 [U]"),func():open_shop(),true)
	shop.name = "ShopButton"
	bottom.add_child(shop)
	var pause := button(TranslationServer.translate("暂停  [Esc]"),func():open_pause())
	pause.name = "PauseButton"
	bottom.add_child(pause)
	# Build skills: one button per opened build, above the ultimate, keys 1-5.
	for tag in ["burn", "frost", "shock", "blast", "cull"]:
		var skill_tag: String = tag
		var b: Button = button("", func(): activate_skill(skill_tag))
		b.visible = false
		b.focus_mode = Control.FOCUS_NONE
		ui.add_child(b)
		skill_buttons[tag] = b
	ult_button = button("",fire_ultimate_from_hud,true)
	ult_button.name = "UltButton"
	ult_button.clip_contents = true
	ult_fill = ColorRect.new()
	ult_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ult_fill.show_behind_parent = false
	ult_button.add_child(ult_fill)
	ult_button.move_child(ult_fill,0)
	bottom.add_child(ult_button)
	for type in sim.LateGame.Machines.TYPES:
		var keycap: Button = button("", func(): dock.refuse("rig_" + type), true)
		keycap.name = "RigButton_" + type
		keycap.visible = false
		bottom.add_child(keycap)
		rig_buttons[type] = keycap
	call_button = button("", call_wave_now, true)
	call_button.name = "CallWaveButton"
	call_button.focus_mode = Control.FOCUS_NONE
	call_button.visible = false
	bottom.add_child(call_button)
	overload_button = button("", press_overload, true)
	overload_button.name = "OverloadButton"
	overload_button.focus_mode = Control.FOCUS_NONE
	overload_button.clip_contents = true
	overload_button.visible = false
	overload_fill = ColorRect.new()
	overload_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overload_button.add_child(overload_fill)
	overload_button.move_child(overload_fill, 0)
	ui.add_child(overload_button)
	push_button = button("", toggle_auto_push)
	push_button.name = "PushButton"
	bottom.add_child(push_button)
	map_button = button(words("区域地图 [M]", "Zone map [M]"), open_zone_map)
	map_button.name = "MapButton"
	bottom.add_child(map_button)
	tutor = Tutor.new()
	add_child(tutor)
	tutor.setup(self)
	speed_button = button("",cycle_speed)
	speed_button.name = "SpeedButton"
	speed_button.tooltip_text = TranslationServer.translate("游戏速度：×1 / ×2 / ×4 / ×8" if OS.is_debug_build() else "游戏速度：×1 / ×2")
	bottom.add_child(speed_button)
	# TODO 423: the system buttons lose their boxes — words, a divider, a gold line on hover.
	for pair in [[bottom.get_node("PauseButton"), false], [bottom.get_node("ShopButton"), true], [speed_button, false], [map_button, false], [push_button, false]]:
		bar_style(pair[0], pair[1])
	# Wraps onto a second row upwards when the buttons outgrow the screen's width.
	dev_bar = HFlowContainer.new()
	dev_bar.add_theme_constant_override("h_separation",8)
	dev_bar.add_theme_constant_override("v_separation",8)
	dev_bar.visible = false
	dev_bar.minimum_size_changed.connect(place_dev_bar)
	ui.add_child(dev_bar)
	for pair in [[TranslationServer.translate("开发：资金 ×10"),dev_money],[TranslationServer.translate("上一波"),dev_prev_wave],[TranslationServer.translate("跳过本波"),dev_skip_wave],[TranslationServer.translate("击毁 Boss"),dev_kill_boss],[TranslationServer.translate("上一章"),dev_prev_stage],[TranslationServer.translate("直达下一章"),dev_next_stage]]:
		var dev_button := button(pair[0],pair[1])
		dev_button.custom_minimum_size = Vector2(0,38)
		dev_bar.add_child(dev_button)
	dev_god_button = button(TranslationServer.translate("无敌：关"),dev_toggle_god)
	dev_god_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(dev_god_button)
	dev_ult_button = button(TranslationServer.translate("终极技能冷却：正常"),dev_toggle_ult)
	dev_ult_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(dev_ult_button)
	dev_ult_kind_button = button(TranslationServer.translate("终极技能：本章"),dev_cycle_ult_kind)
	dev_ult_kind_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(dev_ult_kind_button)
	dev_lever_button = button(words("弹出拉杆", "Pop Lever"), dev_pop_lever)
	dev_lever_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(dev_lever_button)
	dev_rig_button = button("", dev_pop_rig)
	dev_rig_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(dev_rig_button)
	dev_neutrino_button = button(words("弹出中微子", "Pop Neutrino"), dev_pop_neutrino)
	dev_neutrino_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(dev_neutrino_button)
	var siege_button: Button = button("核心攻防战", start_siege)
	siege_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(siege_button)
	var practice_button: Button = button("攻防练习场", start_siege_practice)
	practice_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(practice_button)
	var lab_button: Button = button("机关试验场", dev_open_lab)
	lab_button.custom_minimum_size = Vector2(0,38)
	dev_bar.add_child(lab_button)
	refresh_rig_button()
	refresh_speed_button()
	toast = label("",17,Color("dbdbdb"))
	if render_fell_back:
		show_notice.call_deferred(words("上次游戏没有正常退出，已自动切换到兼容渲染模式（更稳定但更慢）。可在设置 › 画面设置中切回。","The last session did not close normally, so compatibility rendering is now on (steadier, slower). Switch it back in Settings › Picture."))
	# Just the words: a faint shadow keeps them clear of the field's own labels (no plate).
	toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .7))
	toast.add_theme_constant_override("shadow_offset_x", 0)
	toast.add_theme_constant_override("shadow_offset_y", 2)
	toast.add_theme_constant_override("shadow_outline_size", 6)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(toast)
	deck_panel = preload("res://scripts/deck_panel.gd").new()
	deck_panel.name = "DeckPanel"
	deck_panel.game = self
	deck_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(deck_panel)
	dock = preload("res://scripts/action_dock.gd").new()
	dock.name = "ActionDock"
	dock.game = self
	ui.add_child(dock)
	dock.bar_fx = bar_fx
	bar_fx.dock = dock
	var bar_front := Control.new()
	bar_front.name = "BarFront"
	bar_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(bar_front)
	bar_front.draw.connect(func(): bar_fx.draw_front(bar_front))
	bar_fx.front = bar_front
	for b in [speed_button, bottom.get_node("ShopButton"), bottom.get_node("PauseButton")]:
		var pressed_button: Control = b
		b.pressed.connect(func(): bar_fx.ripple(pressed_button.get_global_rect().get_center().x - bar_fx.get_global_rect().position.x))
	bar_fx.magnets.assign([speed_button, bottom.get_node("ShopButton"), bottom.get_node("PauseButton")])
	for tag in skill_buttons:
		dock.adopt(skill_buttons[tag])
	dock.adopt(overload_button)
	dock.adopt(call_button)
	for type in rig_buttons:
		dock.adopt(rig_buttons[type])
	dock.adopt(ult_button)
	ult_overlay = UiFx.UltOverlay.new()
	ui.add_child(ult_overlay)
	cinema = UiFx.Cinema.new()
	add_child(cinema)
	resume_fx = UiFx.Resume.new()
	resume_fx.hide()
	add_child(resume_fx)
	# Chapter cards, boss arrivals and the resume count play on the screen, behind the curved
	# glass like the rest of the battle (the glass steps aside for the ending film itself).
	move_child(cinema, cockpit.get_index())
	move_child(resume_fx, cockpit.get_index())
	civ_hud = CivHud.new()
	add_child(civ_hud)
	civ_hud.setup(self)
	move_child(civ_hud, cockpit.get_index())
	ending_skip = button(TranslationServer.translate("跳过结局 [Esc]"),func():cinema.skip_ending())
	ending_skip.custom_minimum_size = Vector2(154,36)
	ending_skip.visible = false
	cinema.add_child(ending_skip)
	city_tactics = preload("res://scripts/city_tactics.gd").new()
	ui.add_child(city_tactics)
	city_tactics.setup(self)

func layout() -> void:
	body_card_pinned=false
	if field == null:
		return
	var w: float = size.x
	var h: float = size.y
	var zoom: float = minf((w-90)/1100,(h-265)/620)
	field_zoom = zoom
	field.scale = Vector2.ONE*zoom
	field.position = Vector2(w*.5-500*zoom,145)
	field_origin=field.position
	# Threats materialise just inside the visible edge of the battlefield, so
	# every shot the defense fires lands somewhere the player can see.
	var top_left: Vector2 = (Vector2(0,118)-field_origin)/zoom
	var bottom_right: Vector2 = (Vector2(w,h-104)-field_origin)/zoom
	sim.spawn_rect = Rect2(top_left,bottom_right-top_left).grow(-16)
	# The dot grid covers the whole window (with room for camera shake).
	var screen: Rect2 = Rect2(-field_origin/zoom,Vector2(w,h)/zoom).grow(90)
	if field.grid_rect != null:
		field.grid_rect.position = screen.position
		field.grid_rect.size = screen.size
		field.grid_material.set_shader_parameter("origin",screen.position)
	stage_label.position = Vector2(40,26)
	scale_label.position = Vector2(42,72)
	money_label.position = Vector2(w*.45,29)
	rate_label.position = Vector2(w*.45+2,74)
	loot_label.position = Vector2(w*.45+2,94)
	wave_label.position = Vector2(w-395,32)
	health_x = w-180
	health_label.position = Vector2(health_x,35)
	wave_bar.position = Vector2(w-395,75)
	wave_fx_label.position = Vector2(w-395,86)
	wave_bar.size = Vector2(340,4)
	var line: Control = ui.get_child(0)
	line.size.x = w-72
	place_boss_bar(hud_auto_button.visible)
	var bottom: Control = ui.get_node("Bottom")
	bottom.position = Vector2(36,h-101)
	bottom.size = Vector2(w-72,72)
	hud_auto_button.position = Vector2(24,13)
	hud_auto_button.size = Vector2(320,46)
	place_system_buttons()
	bar_fx.position = Vector2.ZERO
	bar_fx.size = Vector2(w,h)
	bar_fx.bar_rect = Rect2(36,h-101,w-72,72)
	# Battle actions: the dock, centred, keycaps standing on the bar's button line.
	dock.position = Vector2.ZERO
	dock.size = Vector2(w,h)
	dock.baseline = h-101+13+46+6
	# The action dock stops short of the leftmost visible system button (the auto-push switch included).
	var leftmost_sys: float = speed_button.position.x
	for sb in [map_button, push_button]:
		if is_instance_valid(sb) and sb.visible:
			leftmost_sys = minf(leftmost_sys, sb.position.x)
	dock.right_limit = 36 + leftmost_sys
	dock.left_limit = 36+(360.0 if hud_auto_button.visible else 24.0)
	place_skill_buttons()
	dev_bar.size = Vector2(w-72,0)
	place_dev_bar()
	if is_instance_valid(ult_overlay):
		ult_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if is_instance_valid(cinema):
		cinema.position = Vector2.ZERO
		cinema.size = Vector2(w,h)
		ending_skip.position = Vector2(w-180,12)
		ending_skip.size = Vector2(154,36)
	toast.position = Vector2(w*.2,h-142)
	toast.size = Vector2(w*.6,30)
	if is_instance_valid(modal):
		modal.position = (size-modal.size)*.5

func place_boss_bar(auto_visible: bool) -> void:
	# The boss bar lives in the bottom row, left of the ultimate button, and shrinks to fit.
	# When the automation offer leaves too little room, it sits just above the bottom row.
	var x: float = 36 + (360 if auto_visible else 24)
	if is_instance_valid(dock):
		dock.left_limit = x
	var room: float = (dock.rest_left - 24.0 if is_instance_valid(dock) and dock.rest_left > 0.0 else size.x - 892.0) - x
	if room >= 300.0:
		boss_fx.size.x = minf(room, 640.0)
		boss_box.position = Vector2(x, size.y - 87)
	else:
		boss_fx.size.x = clampf(size.x - 952, 300.0, 640.0)
		boss_box.position = Vector2(60, size.y - 176)

func field_core_screen() -> Vector2:
	# Where the defense core is on screen right now.
	return get_global_transform().affine_inverse() * (field.get_global_transform() * sim.defense_position())

func arrive_in_battle() -> void:
	# Out of a menu into the battle: the camera starts deep in the defense core and pulls
	# back to the field while the HUD comes up.
	if not ui_motion:
		return
	dive = 1.0
	dive_to(0.0, 1.1)
	ui.modulate.a = 0.0
	var tw := ui.create_tween()
	tw.tween_interval(.35)
	tw.tween_property(ui, "modulate:a", 1.0, .45)

func dive_into_core(rate: float = 3.2) -> void:
	# `rate` 3.2 is a one-second dive; larger is quicker.
	dive_to(1.0 if ui_motion else 0.0, 3.2 / maxf(rate, .1))

func dive_to(goal: float, length: float) -> void:
	dive_from = dive
	dive_goal = goal
	dive_len = maxf(length, .05)
	dive_t = 0.0

func freeze_soon() -> void:
	# Battle time runs down to a stop instead of cutting off (pause menus).
	if not ui_motion or sim.paused:
		sim.paused = true
		return
	freeze_t = FREEZE

func draw_dive_glow() -> void:
	if not field.visible:
		return
	var p: Vector2 = field_core_screen()
	if dive > .003:
		# The light rises early so the magnified field is veiled by the core's glow.
		var e: float = sqrt(dive)
		var r: float = 90.0 + 1700.0 * e
		dive_glow.draw_texture_rect(dive_tex, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(1, .8, .45, .8 * e))
		var core: float = 30.0 + 420.0 * e
		dive_glow.draw_texture_rect(dive_tex, Rect2(p - Vector2.ONE * core, Vector2.ONE * core * 2.0), false, Color(1, .95, .85, .95 * e))
	# A modal rising out of the core trails a beam of light back to it.
	if is_instance_valid(modal) and modal.has_meta("origin") and modal.scale.x < .98:
		var o: Vector2 = modal.get_meta("origin")
		var top: Vector2 = modal.position + modal.size * .5
		var a: float = 1.0 - modal.scale.x
		dive_glow.draw_line(o, top, Color(1, .8, .45, .55 * a), 2.0, true)
		dive_glow.draw_texture_rect(dive_tex, Rect2(o - Vector2.ONE * 60.0, Vector2.ONE * 120.0), false, Color(1, .8, .45, .5 * a))

func new_modal(width: float, title: String, subtitle: String) -> VBoxContainer:
	if is_instance_valid(modal):
		modal.queue_free()
	if not shade.visible or shade.modulate.a < 1.0:
		var fade := shade.create_tween()
		fade.tween_property(shade,"modulate:a",1.0,.3)
	shade.show()
	if is_instance_valid(title_screen) and title_screen.visible:
		move_child(shade,get_child_count()-1)
		title_screen.set_menu_focus(false)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	modal = PanelContainer.new()
	if modal_origin.x >= 0.0:
		modal.set_meta("origin", modal_origin)
		modal_origin = Vector2(-1, -1)
	audio.ui("ui_open")
	modal.add_theme_stylebox_override("panel",panel_style(Color("161616"),Color("454545"),14))
	modal.size.x = width
	add_child(modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",16)
	modal.add_child(v)
	var heading := label(title,30)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size.x = width - 40
	v.add_child(heading)
	var explanation := label(subtitle,14,Color("a2a2a2"))
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.custom_minimum_size.x = width - 40
	v.add_child(explanation)
	call_deferred("center_modal")
	return v

func current_menu_staggers() -> bool:
	return menu in ["title","pause","city_pause","result"]

func center_modal() -> void:
	# Wrapped labels settle their minimum height after container layout.
	# Measuring immediately can clamp the panel to its initial unwrapped height.
	var panel := modal
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(panel) or panel != modal:
		return
	if is_instance_valid(modal):
		modal.size = modal.get_combined_minimum_size()
		modal.position = (size-modal.size)*.5
		# Panels spring open instead of popping in.
		# Panels unfold from a bright hairline into the full sheet.
		modal.pivot_offset = modal.size*.5
		if modal.has_meta("origin") and ui_motion:
			# A hologram rising out of the defense core: it starts as a point of light at
			# the core and swings up into place.
			var home: Vector2 = modal.position
			var origin: Vector2 = modal.get_meta("origin")
			modal.position = origin - modal.pivot_offset
			modal.scale = Vector2(.04,.04)
			modal.modulate = Color(1.8,1.4,.7,0)
			var rise := modal.create_tween().set_parallel(true)
			rise.tween_property(modal,"position",home,.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			rise.tween_property(modal,"scale",Vector2.ONE,.46).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			rise.tween_property(modal,"modulate",Color.WHITE,.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			modal.scale = Vector2(.6,.012)
			modal.modulate = Color(2.2,2.2,2.2,0)
			var tween := modal.create_tween().set_parallel(true)
			tween.tween_property(modal,"scale:x",1.0,.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tween.tween_property(modal,"scale:y",1.0,.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_delay(.12)
			tween.tween_property(modal,"modulate",Color.WHITE,.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var body: Node = modal.get_child(0) if modal.get_child_count() > 0 else null
		if body is VBoxContainer:
			stagger(body,.03 if current_menu_staggers() else .012)

func show_title() -> void:
	if OS.has_feature("web"):
		show_classic_title()
		return
	var from_battle: bool = menu != "title" and is_instance_valid(title_screen) and not title_screen.visible
	leave_siege()
	if is_instance_valid(cinema):
		cinema.stop_ending()
		ending_skip.hide()
	if is_instance_valid(modal):
		modal.queue_free()
		modal = null
	if shade.visible and ui_motion:
		var veil_out := shade.create_tween()
		veil_out.tween_property(shade, "modulate:a", 0.0, .3)
		veil_out.tween_callback(func(): if modal == null: shade.hide())
	else:
		shade.hide()
	ui.hide()
	freeze_t = 0.0
	menu = "title"
	sim.paused = true
	sim.manual_held = false
	sim.manual_queued = false
	if not is_instance_valid(title_screen):
		title_screen = preload("res://scripts/title_screen.gd").new()
		add_child(title_screen)
		title_screen.setup(self)
	else:
		title_screen.refresh()
	title_screen.show()
	siege_news = ""
	var news: String = announce_siege()
	if news != "":
		show_notice(news)
	if from_battle and ui_motion:
		# The camera dives into the core while the title rises out of it.
		dive_into_core(3.0)
		title_screen.enter()

func persist_preferences() -> void:
	if OS.has_feature("web") or not store.enabled or SaveStore.protected(preferences_path): return
	var config := ConfigFile.new()
	for key in settings_payload(): config.set_value("ui",key,settings_payload()[key])
	config.save(preferences_path)

# --- chapter replays ---

func chapter_starts() -> Array:
	var file := FileAccess.open("res://data/chapter_starts.json", FileAccess.READ)
	if file == null:
		return []
	var data = JSON.parse_string(file.get_as_text())
	return data if data is Array else []

func start_challenge(stage: int) -> void:
	# A stand-alone replay of one chapter: its standard start (recorded from the campaign
	# route), the star chart's permanent bonuses, nothing saved to the campaign.
	leave_siege()
	var starts: Array = chapter_starts()
	if stage < 0 or stage >= starts.size() or stage > sim.final_stage():
		return  # (the Playtest ends at chapter 3: nothing past it can be replayed)
	leave_title()
	close_modal()
	if is_instance_valid(title_screen):
		title_screen.hide()
	sim.challenge = -1
	if not sim.restore(starts[stage]):
		return
	sim.challenge = stage
	Civ.challenge_start(sim, stage)
	sim.mark_chapter()  # the replay counts its own chapter (cracks in the core, the chapter log)
	protocol_ui.ensure_meta()
	sim.proto.reset(protocol_ui.meta.run_nodes(), 0)
	Civ.sync(sim)
	sim.paused = false
	menu = ""
	ui.show()
	field.reset_growth()
	arrive_in_battle()
	show_notice(words("第 %d 关 · 重玩模式 · 不影响主线进度", "Chapter %d · replay challenge · the campaign is untouched") % (stage + 1))
	if protocol_prompt and Civ.protocol_open(sim) and sim.protocol == "" and not sim.siege:
		get_tree().create_timer(1.2).timeout.connect(func(): if sim.protocol == "" and menu == "" and not sim.siege: open_doctrine_view())

func start_siege() -> void:
	# Core Siege: a chapter's enemies and nothing to meet them with but the core.
	start_challenge(SIEGE_STAGE)
	if sim.challenge != SIEGE_STAGE:
		return
	sim.siege = true
	sim.nodes = {}  # Core Siege: the core alone, no network behind it
	sim.automation = false
	for i in range(sim.owned.size()):
		sim.owned[i] = false
	for key in sim.levels:
		sim.levels[key] = 0
	sim.bodies.fill(0)
	sim.body_stars.clear()
	sim.siege_fallen = false
	sim.health = 100.0
	sim.siege_wave_health = 100.0
	sim.siege_extra = 0
	siege.begin()
	protocol_ui.ensure_meta()
	if not protocol_ui.meta.siege_seen:
		protocol_ui.meta.siege_seen = true
		protocol_ui.meta.siege_told = true
		protocol_ui.persist()
	siege_news = ""
	show_notice(words("核心攻防战 · 使用方向键组装武器并攻击敌人", "Core Siege · build weapons with the arrow keys and attack the enemy"))

func place_dev_bar() -> void:
	# Its bottom row stays where the one row always stood; more rows stack upwards.
	dev_bar.size.y = 0.0
	dev_bar.position = Vector2(36,size.y-104-dev_bar.get_combined_minimum_size().y)

func start_siege_practice() -> void:
	# The practice room: any weapon, tier and enemy core, from the controls down the left.
	start_siege()
	if not sim.siege:
		return
	siege.begin_practice()
	show_notice(words("核心攻防战 · 练习场 · 左边选武器和设置", "Core Siege · practice · weapon and settings on the left"))

func siege_open() -> bool:
	# Core Siege opens once chapter 2 is behind you.
	protocol_ui.ensure_meta()
	var meta = protocol_ui.meta
	return int(meta.victories) > 0 or int(meta.reached) >= 2 or (not saved.is_empty() and sim.saved_stage(saved) >= 2)

func siege_new() -> bool:
	# Open but never entered: the title core and the chapter ruler wear a "new" mark.
	return siege_open() and not protocol_ui.meta.siege_seen

func announce_siege(mark: bool = true) -> String:
	# The first time Core Siege stands open, say so once; returns the line ("" otherwise).
	# `mark` false only peeks, for a notice that waits its turn.
	if not siege_open() or protocol_ui.meta.siege_told:
		return ""
	if mark:
		protocol_ui.meta.siege_told = true
		protocol_ui.persist()
	return words("新的独立战役已开放：核心攻防战 · 从标题画面的核心或关卡选择进入", "New side campaign open: Core Siege · enter from the core on the title screen or in chapter select")

func start_duel() -> void:
	# The duel stands on its own screen: the battle stays paused behind it.
	leave_siege()
	close_modal(true)
	leave_title()
	if is_instance_valid(title_screen):
		title_screen.hide()
	sim.paused = true
	ui.hide()
	menu = "duel"
	duel = preload("res://scripts/siege_duel.gd").new()
	add_child(duel)
	duel.setup(self)
	audio.ui("ui_open")

func leave_duel() -> void:
	if is_instance_valid(duel):
		duel.queue_free()
	duel = null
	audio.menu_music = ""
	menu = ""
	show_title()

func leave_siege() -> void:
	# Whichever way the player left Core Siege (pause menu, results, title), nothing of it
	# may follow them into the campaign: hidden money, held waves, its weapons on the core.
	if sim.siege or siege.on:
		stop_siege()

func stop_siege() -> void:
	sim.siege = false
	sim.siege_fallen = false
	sim.siege_hold = false
	sim.siege_extra = 0
	siege.stop()

func show_challenge_result() -> void:
	var stage: int = sim.challenge
	var v: VBoxContainer = new_modal(620, words("第 %d 关 · 挑战成功", "Chapter %d cleared") % (stage + 1), words("余晖已存入星图", "Afterglow banked in the star chart · campaign unchanged"))
	v.add_child(label(words("当前余晖：%d", "Afterglow banked: %d") % protocol_ui.meta.afterglow, 18, Color("ffc94d")))
	v.add_child(button(words("重新挑战", "Play again"), func(): start_challenge(stage), true))
	v.add_child(button(words("返回关卡选择", "Back to chapters"), open_chapter_select))
	v.add_child(button(words("返回主菜单", "Main menu"), func(): sim.challenge = -1; saved = store.read_game(); show_title()))

func leave_title() -> void:
	# The title flies apart into its core (title_screen.leave); it hides itself when done.
	if is_instance_valid(title_screen) and title_screen.visible and ui_motion:
		title_screen.leave()

var industry_trial: CanvasLayer

func open_industry_trial() -> void:
	if menu != "title" or is_instance_valid(industry_trial):
		return
	var trial = preload("res://scenes/industry_prototype.tscn").instantiate()
	trial.embedded = true
	trial.muted = not sound_on
	trial.reduced_effects = reduced_effects
	trial.theme = theme
	trial.campaign_button = button
	trial.exit_requested.connect(close_industry_trial)
	industry_trial = CanvasLayer.new()
	industry_trial.layer = 20
	add_child(industry_trial)
	industry_trial.add_child(trial)
	if is_instance_valid(title_screen):
		title_screen.hide()
	if is_instance_valid(modal):
		modal.hide()
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)

func close_industry_trial() -> void:
	if not is_instance_valid(industry_trial):
		return
	industry_trial.hide()
	industry_trial.queue_free()
	industry_trial = null
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	show_title()

# --- the expedition (TODO 444): its own screen over the title, like the industry trial ---
var expedition: CanvasLayer
var expedition_pan: Callable

func open_expedition() -> void:
	if menu != "title" or is_instance_valid(expedition) or is_instance_valid(industry_trial):
		return
	var run = preload("res://scenes/run.tscn").instantiate()
	run.host = self
	run.exit_requested.connect(close_expedition)
	expedition = CanvasLayer.new()
	expedition.layer = 20
	add_child(expedition)
	expedition.add_child(run)
	if is_instance_valid(title_screen):
		title_screen.hide()
	if is_instance_valid(modal):
		modal.hide()
	# The title's own glass would bend the expedition's input a second time: it has its own.
	cockpit.set_process_input(false)
	cockpit.hide()
	hide()   # (TODO 520: everything of the classic screen under the expedition's own layer stops drawing)
	expedition_pan = audio.pan_of
	audio.pan_of = func(point: Vector2) -> float: return (run.field.get_global_transform_with_canvas() * point).x / maxf(1.0, size.x)
	audio.menu_music = ""
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)

func close_expedition() -> void:
	if not is_instance_valid(expedition):
		return
	expedition.hide()
	expedition.queue_free()
	expedition = null
	show()
	cockpit.set_process_input(true)
	cockpit.show()
	if expedition_pan.is_valid():
		audio.pan_of = expedition_pan
	audio.muffled = false
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	show_title()

func open_chapter_select() -> void:
	var from_results: bool = menu != "title"
	close_modal(true)
	# The title dives into its core while the journey of scales fades up over it.
	leave_title()
	if from_results:
		# Left from a finished replay's results: that run is over. Without this the results
		# reopened every frame behind the chapter select (mode still "cleared"/"failed" with no
		# menu up), and its Main menu then only closed them, under the chapter select.
		leave_siege()
		sim.challenge = -1
		saved = store.read_game()
		ui.hide()
		if is_instance_valid(title_screen):
			title_screen.refresh()  # its Back lands on the title, as if from there
	# The chapter select stands on the title: battle keys (U, Esc) and the results stay shut.
	menu = "title"
	sim.paused = true
	var select = preload("res://scripts/chapter_select.gd").new()
	add_child(select)
	select.setup(self)
	audio.ui("ui_open")

func show_classic_title() -> void:
	if is_instance_valid(cinema):
		cinema.stop_ending()
		ending_skip.hide()
	if is_instance_valid(pointer_frame):
		pointer_frame.suppressed = false
		pointer_frame.show()
	menu = "title"
	ui.hide()
	var v: VBoxContainer = new_modal(610,TranslationServer.translate("天穹防线"),TranslationServer.translate("SKYGUARD  /  从城市进化到5维超时空膜，你就是宇宙热寂的最后一道光！"))
	var emblem := TextureRect.new()
	emblem.texture = preload("res://assets/emblem.svg")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(0,96)
	v.add_child(emblem)
	v.add_child(label(TranslationServer.translate("城市 → 地球 → 太阳系 → 银河系 → 星系团 → 宇宙"),15,Color("c3c3c3")))
	var intro := label(TranslationServer.translate("击毁敌方目标获取资金，升级并扩展防御体系。初始阶段点击目标手动开火；解锁自动化后，点击目标可指定集火。部署防线迎战巨型威胁，阻止宇宙热寂。"),16,Color("bababa"))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size.y = 87
	v.add_child(intro)
	if not saved.is_empty():
		v.add_child(button(TranslationServer.translate("继续战役 · ")+TranslationServer.translate(sim.catalog.stages[sim.saved_stage(saved)].title),continue_game,true))
	v.add_child(button(TranslationServer.translate("开始新战役"),func():
		if saved.is_empty():
			start_game()
		else:
			confirm_new(),saved.is_empty()))
	v.add_child(button(words("工业前线试玩", "Industry trial"), open_industry_trial))
	v.add_child(button(TranslationServer.translate("退出"),func():get_tree().quit()))
	language_button = button(str(LANGUAGE_NAMES.get(language, language)) + "  ▾", open_language_menu)
	v.add_child(language_button)
	v.add_child(label(TranslationServer.translate("鼠标操作优先 · U 防线升级 · Esc 暂停 · F11 切换全屏"),13,Color("7f7f7f")))

func open_star_chart() -> void:
	var chart = preload("res://scripts/star_chart.gd").new()
	add_child(chart)
	chart.setup(self, protocol_ui)
	audio.ui("ui_open")

func confirm_new() -> void:
	var v: VBoxContainer = new_modal(540,TranslationServer.translate("开始新的防线？"),TranslationServer.translate("开始新战役将覆盖当前存档进度"))
	var start: Button = button(TranslationServer.translate("开始新战役"),start_game,true)
	v.add_child(start)
	start.grab_focus()
	v.add_child(button(TranslationServer.translate("返回"),show_title))

func start_game(doom: int = -1) -> void:
	if doom < 0 and protocol_ui.wants_doom_choice():
		protocol_ui.open_doom_picker()
		return
	leave_title()
	close_modal()
	leave_siege()
	sim.challenge = -1
	protocol_ui.begin_run(maxi(doom, 0))
	sim.start_new()
	field.reset_growth()
	arrive_in_battle()
	show_notice(TranslationServer.translate("点击或长按来袭目标发射导弹 · 打开升级面板时自动暂停战斗"))
	if tutorials_on and not "world" in tutorials_seen:
		# The first campaign opens on the world card; the fight waits behind it.
		menu = "intro"
		sim.paused = true
		var card := IntroCard.new()
		add_child(card)
		card.setup(self)

func end_intro_card(card: Control) -> void:
	if is_instance_valid(card):
		card.queue_free()
	see_tutorial("world")
	if menu == "intro":
		menu = ""
		sim.paused = false

func see_tutorial(key: String) -> void:
	if not key in tutorials_seen:
		tutorials_seen.append(key)
		persist_preferences()

func play_resume() -> void:
	# Restore sequence, then the battle opens from the core with a small settle.
	if not ui_motion or not is_instance_valid(resume_fx):
		return
	resume_fx.size = size
	var chapter: String = "%02d  %s" % [sim.stage + 1, TranslationServer.translate(sim.stage_data().title)]
	var detail: String = (TranslationServer.translate("第 %d 波") % sim.wave) if sim.mode != "boss" else TranslationServer.translate("巨型威胁")
	resume_fx.play(field.get_global_transform() * sim.defense_position(), chapter, detail)
	cam_zoom = 1.12
	cam_target = 1.0
	cam_focus = sim.defense_position()

func continue_game() -> void:
	leave_siege()
	sim.challenge = -1
	if sim.restore(saved):
		field.reset_growth()
		# Recreate only the remaining visual flight, without releasing the reward twice.
		for batch in sim.reward_batches:
			if bool(batch.released):
				for drop in batch.drops:
					field.on_ultimate_loot(drop.pos,int(drop.members),maxf(.01,sim.ULT_LOOT_DELAY+sim.ULT_LOOT_FLIGHT-float(batch.age)))
		leave_title()
		close_modal()
		play_resume()
		arrive_in_battle()
		show_notice(TranslationServer.translate("战役进度已恢复 · 离线期间不计入收益与战斗进度"))
		if sim.roguelite and not sim.proto.offer.is_empty():
			protocol_ui.call_deferred("open_draft", "resume")
		elif sim.roguelite and not sim.proto.fork.is_empty():
			protocol_ui.call_deferred("open_fork")
	else:
		show_notice(TranslationServer.translate("存档无法读取，请开始新战役"))

func show_power_jump() -> void:
	# Back from the circuit (TODO 381/383): the gain says itself big over the core: "+32%" in large
	# gold (pops in, rises, fades), and under it, small, "火力 120 → 159" with the number rolling
	# up. The core rings once as it lands, every turret flashes; the trunks' own small "+n" labels
	# wait until it is gone. No frame: a soft dark halo keeps it legible over the field.
	var before: float = power_base
	power_base = -1.0
	if before <= 0.0 or sim == null:
		return
	var after: float = sim.nominal_dps()
	if after < before * 1.01:
		return
	var pct: int = int(roundf((after / before - 1.0) * 100.0))
	var box := VBoxContainer.new()
	box.name = "PowerJump"
	box.add_to_group("power_jump")
	box.set_meta("line", TranslationServer.translate("火力") + " " + Catalog.number(before) + " → " + Catalog.number(after) + "（+" + str(pct) + "%）")
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", -6)
	box.modulate.a = 0.0
	# Tiers: under 20% white, 20-50% gold, 50% and more gold with a double ring and a jolt.
	var tone: Color = Color("ededed") if pct < 20 else Color("ffc94d")
	var big := label("+" + str(pct) + "%", 72 if pct < 20 else (86 if pct < 50 else 98), tone)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	var tag := label(TranslationServer.translate("火力"), 18, Color("a8a397"))
	var was := label(Catalog.number(before), 26, Color("dad5ca"))
	var arrow := label("➜", 24, Color("dad5ca"))
	var now := label(Catalog.number(before), 34, Color("ffc94d"))
	var diff := label("+" + Catalog.number(after - before), 18, Color("ffc94d"))
	diff.modulate.a = 0.0
	for l in [tag, was, arrow, now, diff]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l in [big, tag, was, arrow, now, diff]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .6))
		l.add_theme_constant_override("outline_size", 6 if l == big else 8)
	box.add_child(big)
	box.add_child(row)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	# The gain as a bar: grey for what there was, gold for what was added (no frame round it).
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_part := ColorRect.new()
	base_part.color = Color(1, 1, 1, .4)
	var gain_part := ColorRect.new()
	gain_part.color = Color("ffc94d")
	var tip := ColorRect.new()
	tip.color = Color(1, .97, .85)
	for part in [base_part, gain_part, tip]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(part)
	box.add_child(bar)
	var share: float = clampf(before / after, .05, .95)
	# Behind it all: a soft dark oval (the field's lines stop under the words), then a gold glow.
	var halo := TextureRect.new()
	var glow := TextureRect.new()
	for pair in [[halo, Color(.043, .043, .055, .82)], [glow, Color(1, .79, .3, .3)]]:
		var g := Gradient.new()
		g.set_color(0, pair[1])
		g.set_color(1, Color(pair[1], 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(.5, .5)
		tex.fill_to = Vector2(.5, 0.0)
		tex.width = 128
		tex.height = 128
		pair[0].texture = tex
		pair[0].stretch_mode = TextureRect.STRETCH_SCALE
		pair[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pair[0])
		move_child(pair[0], cockpit.get_index())  # behind the glass: the tube filter applies
	var beam := ColorRect.new()
	beam.color = Color(1, .82, .4, .0)
	beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(beam)
	move_child(beam, cockpit.get_index())
	add_child(box)
	move_child(box, cockpit.get_index())
	box.tree_exiting.connect(func():
		halo.queue_free()
		glow.queue_free()
		beam.queue_free())
	var landed := [false]
	var lift := func(t: float):
		if not is_instance_valid(box): return
		var core: Vector2 = field_core_screen()
		var pop: float = 1.0 + .4 * (1.0 - smoothstep(0.0, .1, t))  # 1.4x down to 1x in 0.15 s
		box.pivot_offset = box.size * .5
		box.scale = Vector2.ONE * pop
		var home := Vector2(clampf(core.x - box.size.x * .5, 20.0, size.x - box.size.x - 20.0), maxf(112.0, core.y - 260.0 - 50.0 * smoothstep(.1, 1.0, t)))
		# It flies out of the core (0.12 s), then rises: the gain comes from the core.
		var fly: float = 1.0 - pow(1.0 - smoothstep(0.0, .1, t), 3.0)
		box.position = (core - box.size * .5).lerp(home, fly)
		var beam_a: float = .28 * (1.0 - smoothstep(.15, .5, t)) * smoothstep(.06, .12, t)
		beam.color = Color(1, .82, .4, beam_a)
		var beam_top: float = box.position.y + box.size.y
		beam.position = Vector2(core.x - 3.0, beam_top)
		beam.size = Vector2(6.0, maxf(0.0, core.y - beam_top - 30.0))
		box.modulate.a = minf(1.0, t * 14.0) * (1.0 - smoothstep(.72, 1.0, t))
		var mid: Vector2 = box.position + box.size * .5
		halo.size = box.size * Vector2(1.7, 1.9)
		bar.custom_minimum_size.x = row.size.x
		diff.modulate.a = smoothstep(.3, .4, t)
		halo.position = mid - halo.size * .5
		halo.modulate.a = box.modulate.a
		var flare: float = 1.0 + .6 * maxf(0.0, 1.0 - absf(t - .36) / .08)  # it flares as the number lands
		glow.size = Vector2(box.size.x * 1.1, big.size.y * 1.3) * flare
		glow.position = box.position + Vector2(box.size.x * .5, big.size.y * .55) - glow.size * .5
		glow.modulate.a = box.modulate.a * (.8 + .6 * (flare - 1.0))
		var grow_bar: float = smoothstep(.08, .33, t)
		base_part.size = Vector2(bar.size.x * share, 7)
		base_part.position = Vector2(0, 4)
		gain_part.size = Vector2(bar.size.x * (1.0 - share) * grow_bar, 7)
		gain_part.position = Vector2(bar.size.x * share, 4)
		tip.size = Vector2(4, 13)
		tip.position = Vector2(bar.size.x * share + gain_part.size.x - 2.0, 1)
		big.add_theme_color_override("font_color", Color.WHITE.lerp(tone, clampf(absf(t - .36) / .08, 0.0, 1.0)))
		var roll: float = smoothstep(.08, .33, t)  # the number rolls up over ~0.4 s
		now.text = Catalog.number(lerpf(before, after, roll))
		# Landing: the new number bounces once and flashes white.
		var since: float = (t - .33) / .12
		now.pivot_offset = now.size * .5
		if since >= 0.0 and since < 1.0:
			now.scale = Vector2.ONE * (1.0 + .3 * sin(since * PI))
			now.add_theme_color_override("font_color", Color.WHITE.lerp(Color("ffc94d"), since))
			if not landed[0]:
				landed[0] = true
				audio.sfx("upgrade", -8.0, 1.0 + minf(.25, pct * .004), true)
		else:
			now.scale = Vector2.ONE
	var rise := box.create_tween()
	rise.tween_method(lift, 0.0, 1.0, 1.6 if pct < 20 else 1.9)
	rise.tween_callback(box.queue_free)
	# The core rings as the number lands; a big jump rings twice and jolts the view.
	field.add_wave(sim.defense_position(), 16.0 + minf(20.0, pct * .2), 1.2)
	if pct >= 20:
		get_tree().create_timer(.18).timeout.connect(func(): field.add_wave(sim.defense_position(), 30.0, 1.4))
	if pct >= 50:
		get_tree().create_timer(.26).timeout.connect(func(): field.add_wave(sim.defense_position(), 44.0, 1.6))
		field.trauma = maxf(field.trauma, .25)
	# The trunks' own "+n" labels wait for it.
	get_tree().create_timer(.05).timeout.connect(func():
		for g in field.growth:
			g.age = minf(float(g.age), -1.4))
	get_tree().create_timer(.6).timeout.connect(func():
		for j in range(field.turret_flash.size()):
			field.turret_flash[j] = .4)

func close_modal(keep_title: bool = false) -> void:
	freeze_t = 0.0
	if is_instance_valid(tech_tree):
		show_power_jump()
		# The circuit folds back into the core and the camera pulls back out of it.
		var bought: Array = tech_tree.bought.keys()
		if not bought.is_empty():
			get_tree().create_timer(.55).timeout.connect(func():
				field.power_up(bought)
				audio.mech("overload_up_1", -8.0, 1.1))
		tech_tree.close()
		tech_tree = null
		audio.menu_music = ""
		field.visible = true
		dive_to(0.0, 1.0)
		audio.ui("ui_close")
	if is_instance_valid(title_screen) and not keep_title and not title_screen.leaving: title_screen.hide()
	if is_instance_valid(modal):
		audio.ui("ui_close")
		# Fold back into a hairline, then go.
		var old: PanelContainer = modal
		modal = null
		# The folding sheet no longer takes clicks.
		old.propagate_call("set",["mouse_filter",Control.MOUSE_FILTER_IGNORE])
		old.pivot_offset = old.size*.5
		var fold := old.create_tween().set_parallel(true)
		if old.has_meta("origin") and ui_motion and menu != "title":
			# Back down into the core it rose from.
			var origin: Vector2 = field_core_screen()
			fold.tween_property(old,"position",origin - old.pivot_offset,.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			fold.tween_property(old,"scale",Vector2(.04,.04),.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			fold.tween_property(old,"modulate",Color(1.8,1.4,.7,0),.3).set_delay(.05)
		else:
			fold.tween_property(old,"scale:y",.012,.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			fold.tween_property(old,"scale:x",.5,.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(.14)
			fold.tween_property(old,"modulate",Color(2,2,2,0),.3).set_delay(.06)
		fold.chain().tween_callback(old.queue_free)
	if shade.visible:
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fade := shade.create_tween()
		fade.tween_property(shade,"modulate:a",0.0,.25)
		fade.tween_callback(func(): if modal == null: shade.hide())
	menu = ""
	ui.show()
	if ui.modulate.a < 1.0 and not (is_instance_valid(title_screen) and title_screen.leaving):
		ui.create_tween().tween_property(ui, "modulate:a", 1.0, .3)
	sim.paused = false
	sim.manual_held = false
	sim.manual_queued = false
	cards.clear()
	auto_button = null
	weapon_button = null
	accumulator = 0
	save_game()

func open_shop() -> void:
	# The upgrade shop is now the Defense Circuit tech tree (tech_tree.gd).
	if sim.mode in ["title","victory"] or sim.siege:
		return
	if is_instance_valid(tech_tree):
		tech_tree.queue_free()
	elif power_base < 0.0:
		power_base = sim.nominal_dps()
	menu = "shop"
	sim.paused = true
	sim.manual_held = false
	sim.manual_queued = false
	tech_tree = TechTree.new()
	add_child(tech_tree)
	tech_tree.setup(self)
	audio.menu_music = "music/upgrade"
	# The camera dives into the defense core and the circuit grows out of it; once the board
	# covers the screen the tree stops the (paused) field from drawing underneath.
	tech_tree.emerge_from(field_core_screen())
	dive_into_core(3.2)
	if ui_motion:
		var hud_out := ui.create_tween()
		hud_out.tween_property(ui, "modulate:a", 0.0, .35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		hud_out.tween_callback(func(): if menu == "shop": ui.hide())
	else:
		ui.hide()
	audio.ui("ui_open")

func open_classic_shop() -> void:
	# The pre-circuit shop panel, kept for reference; nothing opens it any more.
	if sim.mode in ["title","victory"]:
		return
	menu = "shop"
	sim.paused = true
	sim.manual_held = false
	sim.manual_queued = false
	cards.clear()
	var v: VBoxContainer = new_modal(minf(1120,size.x-80),TranslationServer.translate("防线升级"),TranslationServer.translate("游戏已暂停 · 战斗、撞击计时及收入结算暂停 · 已购买武器共享升级效果"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	v.add_child(row)
	var wallet := label("$ "+Catalog.number(sim.money),24,Color("ededed"))
	wallet.name = "Wallet"
	wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(wallet)
	for pair in [[1,TranslationServer.translate("购买 ×1")],[10,TranslationServer.translate("购买 ×10")],[1000,TranslationServer.translate("购买 MAX")]]:
		var count: int = pair[0]
		row.add_child(button(pair[1],func():purchase_count=count;update_shop()))
	if sim.automation_available():
		auto_button = button(TranslationServer.translate("解锁自动防御 · $200 · 导弹自动索敌"),func():
			if sim.buy_automation():
				play_tone("upgrade")
				open_shop()
			else:
				play_tone("deny"),true)
		v.add_child(auto_button)
	if not sim.owned[sim.stage]:
		weapon_button = button(TranslationServer.translate("部署")+TranslationServer.translate(sim.catalog.weapons[sim.stage].title)+"  $"+Catalog.number(sim.stage_data().weapon_price)+"  ·  "+TranslationServer.translate(sim.catalog.weapons[sim.stage].role),func():
			if sim.buy_weapon():
				play_tone("upgrade")
				open_shop()
			else:
				play_tone("deny"),true)
		v.add_child(weapon_button)
	var grid := GridContainer.new()
	grid.columns = 4 if sim.stage>=4 else 3
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	v.add_child(grid)
	for i in range(sim.catalog.upgrades.size()):
		var spec: Resource = sim.catalog.upgrades[i]
		if sim.stage < int(spec.unlock_stage) or bool(spec.retired):
			continue
		var p := PanelContainer.new()
		var card_width: float=(minf(1120,size.x-80)-40-12*(grid.columns-1))/grid.columns
		p.custom_minimum_size = Vector2(card_width,149)
		p.add_theme_stylebox_override("panel",panel_style(Color("1e1e1e"),Color("363636"),9))
		grid.add_child(p)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation",7)
		p.add_child(card)
		var title := label("",19)
		card.add_child(title)
		var detail := label(TranslationServer.translate(spec.description),12,Color("acacac"))
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.custom_minimum_size = Vector2(card_width-40,48 if grid.columns==4 else 36)
		card.add_child(detail)
		var index: int = i
		var buy := button("",func():
			var bought: int = sim.buy_upgrade(index,purchase_count)
			if bought>0:
				for entry in cards:
					if int(entry.index)==index:
						celebrate(entry.button,"+%d" %bought)
				play_tone("buy")
				update_shop()
			else:
				play_tone("deny"),true)
		var note := label("",12,Color("ffc94d"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = card_width-40
		card.add_child(note)
		card.add_child(buy)
		cards.append({"index":i,"title":title,"button":buy,"note":note})
	var milestones := label("",13,Color("969696"))
	milestones.name="Milestones"
	v.add_child(milestones)
	var power := label("",14,Color("c9c9c9"))
	power.name="Power"
	v.add_child(power)
	v.add_child(button(TranslationServer.translate("返回战斗 [U / Esc]"),close_modal,true))
	update_shop()
	stagger(grid,.04)

func update_shop() -> void:
	if not is_instance_valid(modal):
		return
	var wallet: Label = modal.find_child("Wallet",true,false)
	if wallet:
		wallet.text = "$ "+Catalog.number(sim.money)
	var milestones: Label=modal.find_child("Milestones",true,false)
	if milestones:
		var next_damage: int=-1
		for threshold in [10,25,50,75,100,125,150]:
			if int(sim.levels.damage)<threshold:
				next_damage=threshold
				break
		var damage_text: String=TranslationServer.translate("弹头突破全部完成") if next_damage<0 else TranslationServer.translate("弹头 Lv.%d 伤害翻倍")%next_damage
		var reload_text: String=TranslationServer.translate("发射器规模已达上限") if int(sim.levels.reload)>=140 else TranslationServer.translate("装填升至 Lv.%d · 发射器数量翻倍")%((int(sim.levels.reload)/10+1)*10)
		milestones.text=TranslationServer.translate("下一项技术突破：")+damage_text+"   ·   "+reload_text+TranslationServer.translate("   ·   上一阶段的次级武器会作为下一阶段的轨道武器继续运行")
	var power: Label = modal.find_child("Power",true,false)
	if power:
		power.text=TranslationServer.translate("理论单体伤害 $d / s · 齐射发射器 $l · 最大覆盖成员数 $c").replace("$d",Catalog.number(sim.nominal_dps())).replace("$l",Catalog.number(sim.launcher_count())).replace("$c",Catalog.number(sim.coverage(sim.stage) if sim.owned[sim.stage] else sim.coverage(maxi(0,sim.stage-1))))
	for c in cards:
		var spec: Resource = sim.catalog.upgrades[int(c.index)]
		c.title.text = TranslationServer.translate(spec.title)+"  Lv."+str(sim.levels[spec.key])
		c.note.text = upgrade_note(int(c.index))
		c.note.visible = c.note.text != ""
		# Long upgrade names (German, Russian...) shrink to the card instead of widening the shop.
		var title_room: float = (c.title.get_parent().get_parent() as Control).custom_minimum_size.x-28
		var title_px := 19
		while title_px > 13 and font.get_string_size(c.title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x > title_room:
			title_px -= 1
		c.title.add_theme_font_size_override("font_size", title_px)
		var count: int = purchase_count
		if count==1000:
			var first: float = sim.upgrade_cost(int(c.index))
			var g: float=float(sim.catalog.upgrades[int(c.index)].cost_growth)
			count = maxi(1,int(floor(log(1+sim.money*(g-1)/first)/log(g))))
		var price: float = sim.upgrade_cost(int(c.index),count)
		c.button.text = "+%d  ·  $%s" %[count,Catalog.number(price)]
		c.button.disabled = sim.money+0.00001<price
	if is_instance_valid(auto_button):
		auto_button.disabled = sim.money<200
	if is_instance_valid(weapon_button):
		weapon_button.disabled = sim.money<float(sim.stage_data().weapon_price)

func upgrade_note(index: int) -> String:
	# What this upgrade does for the run's builds, and the surcharge for running it far ahead.
	var key: String = str(sim.catalog.upgrades[index].key)
	var lines: Array[String] = []
	var p = sim.proto
	match key:
		"damage":
			if p.fx("burn") > 0.0: lines.append(words("燃烧 · 持续灼烧伤害随单发伤害提升", "Burn: burns grow with each hit"))
		"reload":
			var rounds: int = sim.overdrive_rounds(sim.stage)
			if rounds > 0: lines.append(words("超频 · 每轮齐射追加 %d 发重型弹头", "Overdrive: %d extra heavy rounds per volley") % rounds)
			elif sim.stage > 0: lines.append(words("射速到顶后进入超频，每轮额外发射重弹", "Past the fire-rate cap, volleys add heavy overdrive rounds"))
		"crit":
			if p.fx("zap") > 0.0: lines.append(words("雷电 · 电弧触发概率 +%.1f%%", "Shock: arc chance +%.1f%%") % (sim.crit_arc_bonus() * 100.0))
			if p.fx("cull") > 0.0: lines.append(words("处决：斩杀线 +%.1f%%", "Cull: cull line +%.1f%%") % (sim.cull_crit_bonus() * 100.0))
		"area":
			if p.fx("burst") > 0.0: lines.append(words("爆破 · 爆炸范围扩大 %d%%", "Blast: blast radius +%d%%") % int(round(sim.blast_area_bonus() * 100.0)))
		"targets":
			if p.fx("chill") > 0.0: lines.append(words("冰霜 · 冻结所需层数 -%d（每 10 级降低 1 层）", "Frost: %d fewer stacks to freeze (one per 10 levels)") % sim.target_hops())
			if p.fx("zap") > 0.0: lines.append(words("雷电 · 电弧弹射次数 +%d（每 10 级 +1）", "Shock: arcs hop %d more (one per 10 levels)") % sim.target_hops())
	var excess: int = Growth.stack_excess(sim, index)
	if excess > 0:
		lines.append(words("核心等级间差距过大 · 升级费用 +%d%%", "Far ahead of your other core upgrades: price +%d%%") % int(round((pow(Growth.STACK_TAX, excess) - 1.0) * 100.0)))
	return "
".join(lines)

func open_pause(general: bool=false) -> void:
	if sim.mode=="title":
		return
	# Every chapter pauses to the same three choices; this page is Defense Settings.
	if not general:
		city_tactics.open_pause_root()
		return
	menu = "city_general"
	sim.paused = true
	sim.manual_held = false
	sim.manual_queued = false
	var v: VBoxContainer = new_modal(510,words("防御配置","Defense Settings"),TranslationServer.translate("模拟运行已停止 · 计时已暂停 · 进度已保存"))
	var settings_root: VBoxContainer=v
	v.add_theme_constant_override("separation",10)
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(0,minf(400,size.y-280))
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",10)
	scroll.add_child(content)
	v=content
	language_button = button(str(LANGUAGE_NAMES.get(language, language)) + "  ▾", open_language_menu)
	v.add_child(language_button)
	v.add_child(button(words("点击优先：敌人", "Click priority: Enemy") if enemy_click_priority else words("点击优先：行星", "Click priority: Planet"), func():
		enemy_click_priority = not enemy_click_priority
		persist_preferences()
		open_pause(true)
		save_game()))
	var audio_toggle := button(TranslationServer.translate("声音：开启") if sound_on else TranslationServer.translate("声音：关闭"),func():
		sound_on = not sound_on
		audio.set_enabled(sound_on)
		open_pause(sim.stage==0)
		save_game())
	v.add_child(audio_toggle)
	for setting in ["music_level","effects_level"]:
		var audio_row:=HBoxContainer.new()
		audio_row.add_theme_constant_override("separation",14)
		var caption:=label(TranslationServer.translate("背景音乐") if setting=="music_level" else TranslationServer.translate("游戏音效"),14)
		caption.custom_minimum_size=Vector2(58,30)
		audio_row.add_child(caption)
		var slider:=HSlider.new()
		slider.min_value=0
		slider.max_value=100
		slider.value=float(audio.get(setting))*100
		slider.step=1
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		audio_row.add_child(slider)
		var value_label:=label("%.0f%%"%slider.value,14)
		value_label.custom_minimum_size=Vector2(48,30)
		audio_row.add_child(value_label)
		var key: String=setting
		slider.value_changed.connect(func(value: float):audio.set(key,value/100);audio.set_enabled(sound_on);value_label.text="%.0f%%"%value)
		v.add_child(audio_row)
	if sim.stage==0:
		v.add_child(button(words("战斗提示：开","Combat text hints: On") if city_combat_hints else words("战斗提示：关","Combat text hints: Off"),func():city_combat_hints=not city_combat_hints; field.city_combat_hints=city_combat_hints; open_pause(true); save_game()))
		if OS.is_debug_build():
			v.add_child(button(words("开发者模式：开启  [~]","Developer mode: On  [~]") if dev_mode else words("开发者模式：关闭  [~]","Developer mode: Off  [~]"),func():toggle_dev_mode(false); open_pause(true)))
	# The tube screen, one press per level (the title's Settings page tunes each trait).
	var tube: String = cockpit.preset_name()
	var tube_name: String = {"max": words("最高","Full"), "soft": words("柔和","Soft"), "off": words("关闭","Off")}.get(tube, words("自定义","Custom"))
	v.add_child(button(words("屏幕效果：","Screen effects: ") + tube_name + "  ▸",func():
		cockpit.apply_preset({"max": "soft", "soft": "off"}.get(cockpit.preset_name(), "max"))
		persist_preferences()
		open_pause(sim.stage==0)
		save_game()))
	var tone_name: String = {"chapter": words("章节主题色调","Chapter tones"), "mono": words("经典黑白","Original B&W"), "gray": words("纯灰度模式","Greyscale")}.get(cockpit.tone_name(), words("自定义","Custom"))
	v.add_child(button(words("当前滤镜：","Filter: ") + tone_name + "  ▸",func():
		cockpit.apply_tone({"chapter": "mono", "mono": "gray"}.get(cockpit.tone_name(), "chapter"))
		persist_preferences()
		open_pause(sim.stage==0)
		save_game()))
	v.add_child(button(TranslationServer.translate("战斗特效：柔和") if reduced_effects else TranslationServer.translate("战斗特效：标准"),func():reduced_effects=not reduced_effects;open_pause(sim.stage==0);save_game()))
	var auto_name: String = [words("关闭","Off"), words("机关自动","Machines"), words("全自动","Everything")][auto_ops]
	v.add_child(button(words("自动操作：","Auto operation: ") + auto_name + "  ▸",func():auto_ops=(auto_ops+1)%3;persist_preferences();open_pause(sim.stage==0);save_game()))
	v.add_child(button(TranslationServer.translate("UI 动态效果：开启") if ui_motion else TranslationServer.translate("UI 动态效果：关闭"),func():ui_motion=not ui_motion;open_pause(sim.stage==0);save_game()))
	v.add_child(button(words("镜头动态：关闭", "Camera motion: Off") if camera_comfort else words("镜头动态：开启", "Camera motion: On"),func():camera_comfort=not camera_comfort;open_pause(sim.stage==0);save_game()))
	settings_root.add_child(button(words("返回","Back"),open_pause))
	v.add_child(label(TranslationServer.translate("累计防御时长：%.1f 分钟 · 累计击毁目标：%s") %[sim.elapsed/60,Catalog.number(sim.kills)],14,Color("969696")))
	save_game()

func save_and_exit_to_title() -> void:
	save_game()
	saved = store.read_game()
	show_title()

var rewind_heard: int = 0  # 0 none, 1 the ticks started, 2 the snap landed

func hear_rewind() -> void:
	# The breach rewind's sound: the clock running back, then the snap as the core cracks.
	if sim.mode != "failed" or sim.rewind_t < 0.0:
		rewind_heard = 0
		return
	if rewind_heard == 0:
		rewind_heard = 1
		audio.mech("rewind_ticks", 0.0, 1.0)
	elif rewind_heard == 1 and sim.rewind_t >= sim.REWIND_TIME * field.REWIND_SNAP_AT:
		rewind_heard = 2
		audio.mech("rewind_snap", 2.0, 1.0)
		field.trauma = minf(.6, field.trauma + .25)
		field.punch = maxf(field.punch, .5)

func show_result() -> void:
	if menu in ["result","shop"]:
		return
	ui.show()
	menu = "result"
	if sim.mode == "cleared":
		show_challenge_result()
		return
	var victory: bool = sim.mode=="victory"
	if victory and sim.playtest():
		show_playtest_end()
		return
	var v: VBoxContainer = new_modal(660,TranslationServer.translate("为了阻止热寂的最后一道光。") if victory else TranslationServer.translate("防线失守"),TranslationServer.translate("战役通关 / SKYGUARD") if victory else TranslationServer.translate("重新挑战当前波次 · 保留现有资金、全部升级及已部署武器"))
	var advice: String=TranslationServer.translate("巨型威胁未在撞击前击毁。升级伤害与暴击，缩短 Boss 战。") if sim.fail_health()>0 else TranslationServer.translate("敌群数量超出当前拦截能力 · 升级装填至 Lv.%d 可增加发射器数量")%((int(sim.levels.reload)/10+1)*10)
	if not victory and sim.fail_health()<=0 and sim.stage>=2:advice+=TranslationServer.translate("\n当前火力覆盖不足 · 建议优先提升范围伤害与弹头贯穿，并部署本阶段解锁的新型炮台")
	var result_text := label(TranslationServer.translate("完美的防守！你的防线一路扩张到了从未有人，也不会有人到达的尺度，“神”这个词似乎也无法评价你了！") if victory else advice,17,Color("c1c1c1"))
	result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_text.custom_minimum_size.x = 620
	if victory:
		v.add_child(result_text)
	else:
		protocol_ui.review_lines(v)
	v.add_child(label(TranslationServer.translate("防御时长 %.1f 分钟 · 击毁目标 %s · 重试次数 %d") %[sim.elapsed/60,Catalog.number(sim.kills),sim.attempts],16,Color("d5d5d5")))
	protocol_ui.result_lines(v, victory)
	if victory:
		v.add_child(button(TranslationServer.translate("结局回放 · 宇宙的新生"),play_ending))
		v.add_child(button(TranslationServer.translate("返回主菜单"),func():saved=store.read_game();show_title(),true))
	else:
		v.add_child(button(TranslationServer.translate("重新挑战本波"),func():close_modal();sim.retry(),true))
		v.add_child(button(TranslationServer.translate("请先升级防线"),open_shop))
		if sim.challenge >= 0:
			v.add_child(button(words("返回关卡选择", "Back to chapters"),open_chapter_select))

func show_playtest_end() -> void:
	# The Playtest's close after chapter 3's boss: what was done, and what the full game holds.
	var v: VBoxContainer = new_modal(660,words("试玩到此结束", "End of the Playtest"),words("天穹防线 · Playtest", "SKYGUARD · Playtest"))
	var body := label(words("你守住了前 3 章。完整版共 10 章，还有核心攻防战的完整战役和双人对战。感谢试玩！", "You held the first 3 chapters. The full game has 10, with the full Core Siege and the two-player Duel. Thanks for playing!"),17,Color("c1c1c1"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 620
	v.add_child(body)
	v.add_child(label(TranslationServer.translate("防御时长 %.1f 分钟 · 击毁目标 %s · 重试次数 %d") %[sim.elapsed/60,Catalog.number(sim.kills),sim.attempts],16,Color("d5d5d5")))
	protocol_ui.result_lines(v, true)
	v.add_child(button(TranslationServer.translate("返回主菜单"),func():saved=store.read_game();show_title(),true))

func buy_automation_from_hud() -> void:
	if sim.buy_automation():
		play_tone("upgrade")
		update_hud()

func update_hud() -> void:
	ui.get_node("Bottom/PauseButton").text = TranslationServer.translate("暂停  [Esc]")
	refresh_push_button()
	dev_bar.visible=dev_mode
	city_tactics.refresh()
	stage_label.text = "%02d   %s" %[sim.stage+1,TranslationServer.translate(sim.stage_data().title)]
	scale_label.text = TranslationServer.translate(sim.stage_data().subtitle)+"     /     "+TranslationServer.translate(sim.stage_data().scale_label)
	if sim.siege:
		stage_label.text = TranslationServer.translate("核心攻防战 · 练习场" if siege.practice else "核心攻防战")
		scale_label.text = TranslationServer.translate("只有核心 · 按方向键组装武器")
	wave_label.text = TranslationServer.translate("巨型威胁") if sim.mode=="boss" else TranslationServer.translate("第 %02d / 10 波") %sim.wave
	health_label.text = TranslationServer.translate("防线耐久 %.0f%%") %sim.health
	wave_fx_label.text = protocol_ui.wave_effect_line() if sim.mode=="wave" else ""
	wave_fx_label.visible = wave_fx_label.text != ""
	health_label.modulate = Color("ffc94d") if sim.health<40 else Color.WHITE

	boss_box.visible = sim.mode=="boss" and menu==""
	if boss_box.visible and not boss_was_visible:
		var current_hp: float = 1.0
		if not sim.enemies.is_empty() and bool(sim.enemies[0].boss):
			current_hp = float(sim.enemies[0].hp) / sim.boss_max_hp()
		boss_fx.reset(current_hp)
	boss_was_visible = boss_box.visible
	if sim.mode=="boss":
		boss_title.text = TranslationServer.translate(sim.stage_data().boss_title)
		boss_timer.text = TranslationServer.translate("撞击倒计时：%.1f 秒") %sim.boss_remaining
		boss_fx.name_text = boss_title.text
		boss_fx.timer_text = boss_timer.text
		if not sim.enemies.is_empty() and bool(sim.enemies[0].boss):
			boss_fx.set_hp(float(sim.enemies[0].hp)/sim.boss_max_hp())
		if not sim.enemies.is_empty():
			var target: float = float(sim.enemies[0].hp)/sim.boss_max_hp()*100
			if target < boss_shown - .01:
				ghost_hold = .35
			boss_shown = target if target > boss_shown else boss_shown
			boss_title.text += "   /   HP "+Catalog.number(sim.enemies[0].hp)
	var parts: Array[String] = []
	for i in range(sim.STAGE_COUNT):
		if sim.owned[i]:
			parts.append(TranslationServer.translate(sim.catalog.weapons[i].title).trim_suffix(TranslationServer.translate("防御阵列")))
	var auto_available: bool = sim.automation_available() and sim.mode not in ["title","victory"] and not sim.siege
	if auto_available and not hud_auto_button.visible:
		show_notice(TranslationServer.translate("自动防御已解锁 · 消耗 $200 启用全武器自动索敌"))
	hud_auto_button.visible = auto_available
	hud_auto_button.disabled = sim.money<200
	hud_auto_button.text = TranslationServer.translate("开启自动防御 · $200") if sim.money>=200 else TranslationServer.translate("解锁自动防御 · $200（还需 $%d）")%ceili(200-sim.money)
	hud_auto_button.tooltip_text = TranslationServer.translate("自动索敌 · 购买后所有武器自动攻击，点击目标可指定集火")
	hint.position.x = 360 if auto_available else 24
	hint.visible = sim.mode!="boss" and size.x>1500
	update_ult_button()
	update_skill_buttons()
	place_boss_bar(auto_available)
	if auto_available:
		hint.text = TranslationServer.translate("已开放购买 · 开启后自动攻击")
	elif not sim.automation:
		hint.text = TranslationServer.translate("点击或长按目标开火 · 第 6 波起可花费 $200 解锁自动防御")
	elif not sim.owned[sim.stage]:
		hint.text = TranslationServer.translate("新武器已解锁，可部署：")+TranslationServer.translate(sim.catalog.weapons[sim.stage].title)+TranslationServer.translate("  · 强化防线")
	else:
		hint.text = TranslationServer.translate("自动拦截中 · 点击目标集火 /    ")+" + ".join(parts)
	if hint.text.length()>52:
		hint.add_theme_font_size_override("font_size",12)
	else:
		hint.add_theme_font_size_override("font_size",15)
	# Long weapon lists end in an ellipsis before the ultimate button instead of running under it.
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.size.x = maxf(0.0, (dock.rest_left-36.0 if dock.rest_left > 0.0 else size.x-912.0)-hint.position.x-24.0)

const ARCH_LABEL: Dictionary = {"swarm": "蜂群", "dart": "飞镖", "armored": "重型装甲", "splitter": "分裂者", "shielded": "护盾者", "mother": "母舰"}
const ARCH_HINT: Dictionary = {"dart": "高速移动 · 弧线轨迹", "armored": "高耐久 · 低机动性 · 装甲将随受击逐步剥落", "splitter": "击毁后将分裂为 2 个目标", "shielded": "护盾未击破 · 本体免疫伤害", "mother": "持续释放小型敌方单位"}

func on_arch_introduced(arch: String, title: String, id: int) -> void:
	# A new kind of threat: a short tag, and a ring on the first one. No pause.
	if sim.siege:
		# Core Siege says nothing of new threats: its own hints teach what matters there.
		return
	field.intro_id = id
	field.intro_t = 3.0
	var cjk: bool = language in ["zh", "zh_TW", "ja"]
	if arch in sim.LateGame.NAMES:
		show_notice(late_intro(arch))
		return
	show_notice(TranslationServer.translate("新威胁出现 · ") + TranslationServer.translate(title) + ("（" if cjk else " (") + TranslationServer.translate(ARCH_LABEL.get(arch, arch)) + ("）—— " if cjk else ") — ") + TranslationServer.translate(ARCH_HINT.get(arch, "")))

func late_intro(kind: String) -> String:
	match kind:
		"jammer":
			return words("新威胁：干扰体 · 使距离最近的主炮停止射击，点击目标集中火力将其摧毁", "New threat · Jammer — silences the nearest gun; click it to focus fire")
		"bastion":
			if not sim.LateGame.overload_open(sim):
				# Chapter 5 previews it before the overload exists.
				return words("新威胁：护盾母舰 · 护盾范围内的敌人仅承受 20% 伤害。", "New threat · Bastion — threats in its dome take 20% damage: click it to shoot it down")
			return words("新威胁：护盾母舰 · 护盾范围内的敌人仅承受 20% 伤害。建议：优先击毁母舰，或按 E 启动核心过载快速处理", "New threat · Bastion — threats in its dome take 20% damage: shoot it down or overload [E]")
		"runner":
			return words("新威胁：突袭者 · 红色预警线出现后，将不顾一切代价高速冲向核心并造成大量伤害", "New threat · Runner — after its red warning line it dashes at the core and hits hard")
		"rift":
			return words("新威胁：裂隙 · 持续生成敌方单位，直至裂隙被关闭。", "New threat · Rift — keeps releasing threats until closed; click it to focus")
	return ""

func show_notice(message: String) -> void:
	# Over a menu (title, chapter select) the battle HUD is hidden: the notice comes up above the menu.
	var host: Control = ui if ui.visible else self
	if toast.get_parent() != host:
		toast.reparent(host, false)
	if host == self:
		move_child(toast, -1)
	toast.text = message
	toast_time = 5.0
	if is_instance_valid(audio) and (message.to_lower().contains(TranslationServer.translate("突破").to_lower()) or message.to_lower().contains(TranslationServer.translate("协议进化").to_lower())):
		audio.play("milestone",-11,1,false,true)

func place_skill_buttons() -> void:
	var open: Array[String] = sim.skills_open() if sim != null else []
	# A row above the right half of the bottom bar, shared evenly by the opened skills.
	# The dock (action_dock.gd) places and paints them; here only which ones show.
	for tag in skill_buttons:
		var b: Button = skill_buttons[tag]
		b.visible = open.has(tag) and sim.mode in ["wave", "boss"] and menu == ""

func update_skill_buttons() -> void:
	place_skill_buttons()
	var open: Array[String] = sim.skills_open()
	for tag in skill_buttons:
		var b: Button = skill_buttons[tag]
		if not b.visible:
			continue
		var cd: float = float(sim.skill_cd.get(tag, 0.0))
		var name: String = protocol_ui.t(sim.SKILLS[tag].n)
		var key: String = "%d" % (open.find(tag) + 1)
		b.text = ("%s  [%s]" % [name, key]) if cd <= 0.0 else ("%s  %.0fs" % [name, ceil(cd)])
		b.disabled = cd > 0.0
		b.modulate = Color(1, .9, .6) if skill_aim == tag else Color.WHITE

func activate_skill(tag: String) -> void:
	if not sim.skill_ready(tag):
		play_tone("deny")
		dock.refuse(tag)
		return
	dock.flash(tag)
	if bool(sim.SKILLS[tag].aim):
		# Aimed skills wait for a click on the battlefield; right click or Esc cancels.
		skill_aim = "" if skill_aim == tag else tag
		if skill_aim != "":
			show_notice(words("选择战场位置释放：", "Click the field to cast: ") + protocol_ui.t(sim.SKILLS[tag].n))
		return
	if sim.cast_skill(tag):
		audio.ui("ui_open")
		show_notice(protocol_ui.t(sim.SKILLS[tag].n))
	else:
		play_tone("deny")

func chapter_report() -> String:
	# What carried the chapter: the largest damage sources by share.
	var parts: Array[String] = []
	for row in sim.breakdown_top(4):
		parts.append("%s %d%%" % [damage_source_name(str(row[0])), int(round(float(row[1]) * 100.0))])
	return "   ·   ".join(parts)

func damage_source_name(tag: String) -> String:
	if tag.begins_with("w"):
		return TranslationServer.translate(sim.catalog.weapons[int(tag.substr(1))].title)
	return {"burn": words("燃烧", "Burn"), "frost": words("冰霜", "Frost"), "shock": words("雷电", "Shock"), "blast": words("爆破", "Blast"), "cull": words("处决", "Cull"), "reaction": words("元素反应", "Reactions"), "skill": words("终极技能", "Skills"), "body": words("天体武器", "Celestial"), "turret": words("炮台", "Turrets")}.get(tag, tag)

func show_wave_report() -> void:
	# A wave closed: once nothing else is up, hold the fight a moment and show what happened.
	if pending_report.is_empty() or is_instance_valid(wave_report):
		return
	if int(pending_report.get("stage", -1)) != sim.stage or sim.siege or not (sim.mode in ["wave", "intermission", "boss"]):
		pending_report = {}
		return
	if menu != "" or cinema.ending_active():
		return
	var report: Dictionary = pending_report
	pending_report = {}
	wave_report = WaveReport.new()
	# Between waves the field is already quiet: the report is the break's screen and holds nothing.
	wave_report.break_mode = sim.mode == "intermission"
	if not wave_report.break_mode:
		menu = "wave_report"
		sim.paused = true
		sim.manual_held = false
	add_child(wave_report)
	wave_report.setup(self, report)

func end_wave_report(node: Control) -> void:
	if is_instance_valid(node):
		node.queue_free()
	wave_report = null
	if menu == "wave_report":
		menu = ""
		sim.paused = false

func update_ult_button() -> void:
	var combat: bool = sim.mode in ["wave","boss","intermission"]
	ult_button.visible = combat
	if not combat:
		return
	var ready: bool = sim.ultimate_ready()
	var name: String = sim.ultimate_name()
	if not sim.ult.is_empty() and not sim.ult_unlimited:
		ult_button.text = name+TranslationServer.translate(" · 正在执行打击")
	elif ready:
		ult_button.text = name+TranslationServer.translate(" · 已就绪 [Q]")
	else:
		ult_button.text = "%s  %d%%" %[name,int(sim.ult_charge*100)]
	var px := 16
	while px > 9 and font.get_string_size(ult_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 166:
		px -= 1
	ult_button.add_theme_font_size_override("font_size", px)
	ult_button.disabled = not ready
	if ready and not ult_ready_seen and not rigs.armed() and not sim.siege:
		show_notice(name+TranslationServer.translate("已就绪 · 按 Q 或点击按钮发动"))
		dock.flash("ult")
	ult_ready_seen = ready

const ULT_ENGLISH: Dictionary = {"nuke":"NUCLEAR STRIKE","photoid":"PHOTOID STRIKE","droplet":"DROPLET  ·  STRONG INTERACTION","foil":"ONE-VECTOR FOIL","fourier":"FOURIER DECOMPOSITION","prime":"PRIME STRIKE","mandelbrot":"MANDELBROT  z → z² + c","lightspeed":"LIGHT SPEED · LOWERED","pi":"REWRITE  π  =  3","strings":"DIMENSIONAL RESONANCE"}

func on_ult_fired(kind: String, point: Vector2) -> void:
	ult_overlay.play(sim.ultimate_name(),str(ULT_ENGLISH.get(kind,"")),float(sim.ULT_DURATION.get(kind,3.0))*.8)
	# Lean the camera toward the strike while it winds up.
	cam_focus = point if kind in ["nuke","foil"] else sim.defense_position()
	cam_target = 1.04 if kind in ["photoid","droplet","mandelbrot"] else 1.1

# Big beats get a full-screen cinematic: boss entrance, boss destroyed + scale jump.
func stage_cinema() -> void:
	if sim.mode == cine_mode or sim.gate_wait:
		return
	var previous: String = cine_mode
	cine_mode = sim.mode
	if sim.mode == "boss":
		var parts: PackedStringArray = TranslationServer.translate(sim.stage_data().boss_title).split(" · ")
		cinema.play("boss",2.9,parts[0],parts[-1] if parts.size() > 1 else "WARNING")
		field.banner = {}
		for e in sim.enemies:
			if bool(e.boss):
				cam_focus = e.pos
		cam_target = 1.13
		cam_hold = 1.7
		field.trauma = maxf(field.trauma,.5)
	elif sim.mode == "transition" and previous == "boss":
		hitstop = .24
		field.punch = 1.4
		toast_time = 0
		var next: Resource = sim.catalog.stages[sim.stage + 1]
		audio.prepare_stage(sim.stage + 1)
		cinema.play("jump",sim.transition_length,TranslationServer.translate(next.title),TranslationServer.translate(next.subtitle),"+ $"+Catalog.number(float(sim.stage_data().boss_reward)*sim.reward_scale()),"%02d" %(sim.stage + 2),TranslationServer.translate(sim.stage_data().scale_label),TranslationServer.translate(next.scale_label))
	elif sim.mode == "victory" and previous == "boss":
		hitstop = .3
		field.punch = 1.6
		if sim.playtest():
			show_result()  # the Playtest stops after chapter 3: no ending film, its own close
		else:
			play_ending()

func play_ending() -> void:
	close_modal()
	close_body_card()
	ui.hide()
	sim.manual_held = false
	toast_time = 0.0
	cinema.reduced_effects = reduced_effects or camera_comfort
	cinema.start_ending(self, ending_record())
	ending_skip.visible = true
	# The ending's own score: Solar Wind's climb crests (205 s) as the meteor falls; silent at the cut, its outro under the archive.
	audio.forced_music = "music/solar_wind"
	audio.forced_from = 150.0
	audio.current_music_key = ""

func ending_record() -> Dictionary:
	# Everything the ending shows off: the ten scales, this campaign's totals and the
	# per-chapter record (sim.chapter_log; chapters fought before it existed show "—").
	var stages: Array = []
	for st in sim.catalog.stages:
		stages.append({"title": TranslationServer.translate(st.title), "subtitle": st.subtitle, "scale_label": TranslationServer.translate(st.scale_label), "boss_title": TranslationServer.translate(st.boss_title), "boss_kind": st.boss_kind, "accent": st.accent})
	var weapons: Array = []
	for w in sim.catalog.weapons:
		weapons.append(TranslationServer.translate(w.title))
	var total: float = 0.0
	for d in sim.weapon_damage:
		total += d
	protocol_ui.ensure_meta()
	return {"stages": stages, "weapons": weapons, "chapters": sim.chapter_log.duplicate(true), "seconds": sim.elapsed, "kills": sim.kills, "attempts": sim.attempts, "damage": total, "doom": sim.proto.doom, "afterglow": protocol_ui.run_glow, "doom_unlocked": protocol_ui.meta.doom_unlocked}

func ending_action(action: String) -> void:
	# The Honor Archive's buttons.
	cinema.stop_ending()
	audio.forced_music = ""
	ending_skip.hide()
	if action == "replay":
		play_ending()
		return
	saved = store.read_game()
	show_title()
	if action == "chart":
		open_star_chart()
	elif action == "next":
		if saved.is_empty():
			start_game()
		else:
			confirm_new()

func update_lens() -> void:
	var on: bool = not sim.ult.is_empty() and str(sim.ult.kind) == "photoid" and not reduced_effects
	var u: float = float(sim.ult.age) if on else 0.0
	on = on and u > .5 and u < sim.PHOTOID_IMPACT + .05
	lens.visible = on
	if not on:
		return
	var p: float = clampf((u - .6) / (sim.PHOTOID_IMPACT - .6), 0, 1)
	var head: Vector2 = field.get_global_transform() * field.photoid_head(u)
	var m: ShaderMaterial = lens.material
	m.set_shader_parameter("center", Vector2(head.x / size.x, head.y / size.y))
	m.set_shader_parameter("radius", (70.0 + 110.0 * p) / size.y)
	m.set_shader_parameter("strength", smoothstep(.5, .9, u) * (.45 + .55 * p))
	m.set_shader_parameter("aspect", Vector2(size.x / size.y, 1.0))

func update_mandel() -> void:
	var on: bool = not sim.ult.is_empty() and str(sim.ult.kind) == "mandelbrot"
	var u: float = float(sim.ult.age) if on else 0.0
	on = on and u > sim.MANDEL_START and u < float(sim.ULT_DURATION.mandelbrot)
	mandel.visible = on
	if not on:
		return
	var art = field.ultimate_art
	var xf: Transform2D = field.get_global_transform()
	var core: Vector2 = xf * sim.defense_position()
	var px_scale: float = xf.get_scale().y
	var m: ShaderMaterial = mandel.material
	m.set_shader_parameter("core", Vector2(core.x / size.x, core.y / size.y))
	m.set_shader_parameter("aspect", Vector2(size.x / size.y, 1.0))
	var disc: float = sim.mandel_radius(u) * px_scale / size.y
	m.set_shader_parameter("radius", disc)
	m.set_shader_parameter("scale", art.mandel_scale(u, disc))
	m.set_shader_parameter("focus", art.mandel_focus(u))
	m.set_shader_parameter("max_iter", art.mandel_iterations(u))
	m.set_shader_parameter("time", 0.0 if reduced_effects else u)
	m.set_shader_parameter("fade", (1.0 - smoothstep(4.9, 5.6, u)) * (.75 if reduced_effects else 1.0))

func update_shatter() -> void:
	var on: bool = not sim.ult.is_empty() and str(sim.ult.kind) == "pi" and not reduced_effects
	var u: float = float(sim.ult.age) if on else 0.0
	var hit: float = sim.PI_IMPACT
	on = on and u > hit - .7 and u < hit + 1.7
	shatter.visible = on
	if not on:
		shatter_seeds.clear()
		return
	var core: Vector2 = field.get_global_transform() * sim.defense_position()
	var center: Vector2 = Vector2(core.x / size.x, core.y / size.y)
	if shatter_seeds.is_empty():
		# Shards are smaller near the strike and larger toward the edges.
		for i in range(20):
			var a: float = i * 2.39996 + randf() * .3
			var r: float = sqrt((i + .5) / 20.0) * .75
			shatter_seeds.append(center + Vector2(cos(a) * r * size.y / size.x, sin(a) * r))
	var m: ShaderMaterial = shatter.material
	var crack: float = smoothstep(hit - .7, hit, u)
	var fall: float = clampf((u - hit) / 1.0, 0, 1)
	m.set_shader_parameter("crack", crack)
	m.set_shader_parameter("progress", 1.0 - pow(1.0 - fall, 2.0) if u > hit else 0.0)
	m.set_shader_parameter("settle", smoothstep(hit + 1.0, hit + 1.7, u))
	m.set_shader_parameter("center", center)
	m.set_shader_parameter("aspect", Vector2(size.x / size.y, 1.0))
	m.set_shader_parameter("seeds", shatter_seeds)

func on_ult_impact(_kind: String, _point: Vector2) -> void:
	hitstop = .13
	cam_target = 1.0
	cam_zoom = 1.2

func press_overload() -> void:
	# Charged, the only way in is the lever or its code; otherwise this refuses as ever.
	if sim.LateGame.overload_ready(sim):
		lever.open_code()
	else:
		fire_overload()

func lever_locked() -> void:
	# The lever reached its seat.
	if not sim.LateGame.fire_overload(sim):
		return
	audio.mech("lever_thunk", 3.0)
	audio.mech("lever_slam", -4.0)
	hitstop = maxf(hitstop, .09)
	field.punch = maxf(field.punch, .8)
	field.trauma = minf(.8, field.trauma + .3)
	dock.flash("overload")

func hide_hud(hidden: bool) -> void:
	# The HUD and the battlefield's labels step aside for the inside of the core.
	var goal: float = 0.0 if hidden else 1.0
	if ui_motion:
		var fade := ui.create_tween()
		fade.tween_property(ui, "modulate:a", goal, .35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		ui.modulate.a = goal

func engage_jump() -> void:
	# The core has its new shell: the jump's film and sound start from here.
	sim.gate_wait = false
	sim.mode = "transition"
	sim.mode_time = 0.0
	hitstop = maxf(hitstop, .1)
	field.punch = maxf(field.punch, 1.0)
	field.trauma = minf(.9, field.trauma + .4)

func land_last_blow() -> void:
	var boss: Dictionary = sim.boss_actor()
	if not boss.is_empty():
		lever.last_blow(boss.pos)
	field.trauma = minf(1.0, field.trauma + .6)
	field.punch = maxf(field.punch, 1.4)
	sim.LateGame.execute(sim)
	audio.mech("last_blow", 0.0)   # (TODO 521: its own recording; was lever_thunk + lever_slam)

func fire_overload() -> void:
	if menu != "" or not sim.LateGame.fire_overload(sim):
		if sim.LateGame.overload_open(sim):
			play_tone("deny")
			dock.refuse("overload")
		return
	dock.flash("overload")

func update_overload_button() -> void:
	var LateGame = sim.LateGame
	var show: bool = sim.mode in ["wave", "boss"] and LateGame.lever_open(sim) and menu == ""
	overload_button.visible = show
	if not show:
		return
	var title: String = words("核心过载", "Core Overload")
	var ready: bool = LateGame.overload_ready(sim)
	var k: float = float(sim.overload_charge)
	if float(sim.overload_t) > 0.0:
		overload_button.text = title + "  %.1fs" % float(sim.overload_t)
		k = float(sim.overload_t) / LateGame.overload_time(sim)
	elif float(sim.overload_cd) > 0.0:
		overload_button.text = title + "  " + words("冷却中", "cooling") + " %ds" % ceili(float(sim.overload_cd))
		k = 0.0
	elif ready:
		overload_button.text = title + "  [E]"
	else:
		overload_button.text = title + "  %d%%" % int(k * 100.0)
	var px := 15
	while px > 10 and font.get_string_size(overload_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > overload_button.size.x - 16:
		px -= 1
	overload_button.add_theme_font_size_override("font_size", px)
	overload_button.disabled = not ready and float(sim.overload_t) <= 0.0
	overload_fill.size = Vector2(overload_button.size.x * clampf(k, 0.0, 1.0), overload_button.size.y)
	var glow: float = .5 + .5 * sin(Time.get_ticks_msec() * .008)
	overload_fill.color = Color(1, .62, .2, .35 + .2 * glow) if float(sim.overload_t) > 0.0 else (Color(1, .79, .3, .18 + .14 * glow) if ready else Color(1, 1, 1, .1))

func on_late_event(kind: String, _point: Vector2) -> void:
	match kind:
		"overload":
			show_notice(words("核心过载 · 全部武器射速提升 100%，持续 5 秒，并可击穿护盾母舰的护盾", "Core overload · every gun fires twice as fast for 5 s; bastion shields burst") if sim.stage >= 4 else words("核心过载 · 全部武器射速提升 100%，持续 5 秒", "Core overload · every gun fires twice as fast for 5 s"))
		"weak_open":
			if not weak_hint_seen:
				weak_hint_seen = true
				show_notice(words("巨像弱点暴露 · 点击 3 个亮点：每个扣 4% 血，全中打断技能并眩晕", "Colossus weak points · click all 3: each takes 4%, all three break its skill and stun it"))
		"weak_break":
			show_notice(words("弱点全破 · 技能被打断，巨像眩晕", "All weak points hit · skill broken, colossus stunned"))

var siren_voice: AudioStreamPlayer = null
var call_button: Button
const CALL_KEY_GRACE := 2.0  # seconds into a wave before Space can call it (TODO 385)

func call_wave_now() -> void:
	# Space or the dock's keycap during a space wave: the rest of the wave comes in now (TODO 379).
	if menu != "" or not sim.call_wave():
		if menu == "" and sim.mode == "wave":
			dock.refuse("call")
		return
	dock.flash("call")

func on_peak_warned(kind: String, _from: Vector2) -> void:
	audio.mech("boss_alarm", -3.0, 1.0)
	show_notice(words("警报 · 精英集群即将来袭", "Warning · an elite pack is coming") if kind == "pack" else words("警报 · 先锋舰即将来袭 · 击毁可得赏金", "Warning · a vanguard is coming · bounty for bringing it down"))

func on_peak_came(_kind: String, from: Vector2) -> void:
	audio.mech("lever_slam", -2.0, .7)
	field.trauma = minf(.6, field.trauma + .3)
	field.punch = maxf(field.punch, .5)
	field.add_wave(from, 50.0, 1.2)

func on_vanguard_down(at: Vector2, bounty: float) -> void:
	audio.mech("quake_boom", 0.0, 1.2)
	field.trauma = minf(.7, field.trauma + .4)
	field.punch = maxf(field.punch, .8)
	field.add_wave(at, 70.0, 1.6)
	field.add_feedback("flash", at, 0, 160.0, .6)
	show_notice(words("先锋舰击毁 · 赏金 +%s", "Vanguard down · bounty +%s") % Catalog.number(bounty))

func on_wave_called(amount: float) -> void:
	audio.mech("panel_fly", -2.0, .8)
	audio.mech("lever_slam", -6.0, 1.3)
	field.punch = maxf(field.punch, .35)
	field.add_wave(sim.defense_position(), 40.0, 1.0)
	show_notice(words("提前叫波 · 本波剩余敌人立即来袭 · 本波收入 +%s 已到账", "Wave called early · the rest comes in now · this wave's income +%s paid") % Catalog.number(amount))

func auto_buy_trunks(delta: float) -> bool:
	# TODO 388: with auto upgrade on, the trunks buy their next level, cheapest first, twice a second.
	# Never with the money the cheapest big upgrade open right now needs: it saves for the big steps.
	if not auto_trunks or menu != "" or sim.paused or proof or not sim.mode in ["wave", "intermission", "boss"]:
		return false
	auto_trunk_t -= delta
	if auto_trunk_t > 0.0:
		return false
	auto_trunk_t = .5
	var Data = preload("res://scripts/tech_tree_data.gd")
	var reserve: float = 0.0
	for big in Data.BIG:
		if not Data.owned(sim, big) and Data.blockers(sim, big).is_empty() and not Data.uses_research(big):
			var cost: float = Data.price(sim, big)
			reserve = cost if reserve <= 0.0 else minf(reserve, cost)
	var bought: bool = false
	# TODO 439: the chips first, then the trunks — a chip that is open now is bought before any
	# trunk level, and until it can be paid for the trunks wait (a trunk level raises every chip's
	# price on its row, so levelling first used to price the chips out for good).
	for n in range(8):
		var chip: String = ""
		var chip_cost: float = INF
		for id in Data.all_chips():
			if Data.owned(sim, id) or Data.uses_research(id) or id in Data.BIG or not Data.blockers(sim, id).is_empty():
				continue
			var cc: float = Data.price(sim, id)
			if cc < chip_cost:
				chip_cost = cc
				chip = id
		if chip == "":
			break
		if sim.money - chip_cost < reserve or not Data.buy(sim, chip):
			reserve = maxf(reserve, chip_cost)  # save for it before any trunk level
			break
		bought = true
		if is_instance_valid(tech_tree):
			tech_tree.queue_redraw()
	for n in range(12):
		var best: int = -1
		var best_cost: float = INF
		for i in range(sim.catalog.upgrades.size()):
			var key: String = str(sim.catalog.upgrades[i].key)
			if Data.free_row(key) or not Data.trunk_open(sim, key):
				continue
			var cost2: float = sim.upgrade_cost(i, sim.Growth.LEVEL_STEP)
			if cost2 < best_cost:
				best_cost = cost2
				best = i
		if best < 0 or sim.money - best_cost < reserve or sim.buy_upgrade(best, 1) <= 0:
			break
		bought = true
	if bought:
		update_hud()
	return bought

var autonomy_t: float = 0.0

func field_clear() -> bool:
	for e in sim.enemies:
		if not bool(e.dead):
			return false
	return true

func auto_modules(delta: float) -> void:
	# The autonomy modules that act from here (TODO 399 step 5); threat sort lives in the sim's aim.
	if menu != "" or sim.paused or proof or sim.siege or not sim.mode in ["wave", "intermission", "boss"]:
		return
	autonomy_t -= delta
	if autonomy_t > 0.0:
		return
	autonomy_t = .5
	var on: Dictionary = Civ.powered(sim)
	if bool(on.autowave) and sim.can_call_wave() and sim.wave_elapsed >= CALL_KEY_GRACE and field_clear():
		call_wave_now()
	if bool(on.autobig):
		var id: String = Civ.next_big(sim)
		var Data = preload("res://scripts/tech_tree_data.gd")
		if id != "" and sim.research - Data.price(sim, id) >= Civ.spec_reserve(sim) - 0.00001 and Data.buy(sim, id):
			var card: Dictionary = preload("res://scripts/protocol.gd").CARDS.get(id, {})
			var title: String = words(str(card.n[0]), str(card.n[1])) if not card.is_empty() else id
			show_notice(words("自动大升级 · %s", "Auto big upgrade · %s") % title)
			audio.sfx("upgrade", -4.0, 1.0, true)
			update_hud()
	if bool(on.selfbuild):
		var best: int = -1
		var best_cost: float = INF
		for key in sim.nodes:
			var c: float = Civ.node_cost(sim, int(key))
			if c < best_cost:
				best_cost = c
				best = int(key)
		if best >= 0 and best_cost <= sim.money * .1 and Civ.expand(sim, best):
			update_hud()

func auto_ultimate(delta: float) -> void:
	# Full auto: a ready ultimate left alone goes off by itself after AUTO_ULT_WAIT s, at the auto
	# share, on the densest crowd, without its launcher (no siren, no doors to open by hand).
	if auto_ops < 2 or menu != "" or rigs.armed() or not sim.ultimate_ready() or sim.siege or proof:
		ult_idle = 0.0
		return
	ult_idle += delta
	if ult_idle >= sim.AUTO_ULT_WAIT:
		ult_idle = 0.0
		fire_ultimate_at(Vector2.INF)
		if not sim.ult.is_empty():
			sim.ult["power"] = sim.AUTO_POWER

func fire_ultimate_from_hud() -> void:
	ask_ultimate(Vector2.INF)

func ask_ultimate(point: Vector2) -> void:
	# No ultimate goes without the red button: asked again, it goes back unused.
	if rigs.armed():
		rigs.disarm()
		if is_instance_valid(siren_voice):
			siren_voice.stop()
	elif menu == "" and sim.ultimate_ready():
		rigs.arm(point)
		toast_time = 0  # the "ready, press Q" line has done its work
		if sim.ultimate_kind() == "nuke":
			# The air-raid siren (a real mechanical siren, pitched down) goes up as the launcher opens.
			audio.mech("nuke_siren", -3.0, .72)
			siren_voice = audio.last_voice
	else:
		fire_ultimate_at(point)

func fire_ultimate_at(point: Vector2) -> void:
	if menu!="" or not sim.fire_ultimate(point):
		if menu=="" and sim.mode in ["wave","boss"]:
			dock.refuse("ult")
		return
	# Ultimates with their own designed sound carry themselves; the rest get a cue.
	if not audio.SFX.has("ult_"+str(sim.ult.get("kind",""))):
		audio.play("milestone",-6)
	toast_time = 0
	dock.flash("ult")
	update_ult_button()

func animate_hud(delta: float) -> void:
	if is_instance_valid(overload_button):
		update_overload_button()
	if is_instance_valid(ult_button) and ult_button.has_meta("fx"):
		ult_button.get_meta("fx").amber = sim.ultimate_ready()
	if is_instance_valid(ult_fill):
		var k: float = 1.0 if sim.ultimate_ready() else sim.ult_charge
		ult_fill.size = Vector2(ult_button.size.x*k,ult_button.size.y)
		var glow_k: float = .5+.5*sin(Time.get_ticks_msec()*.006) if sim.ultimate_ready() else 0.0
		ult_fill.color = Color(1,.79,.3,.18+.14*glow_k) if sim.ultimate_ready() else Color(1,1,1,.1)
	wave_shown = lerpf(wave_shown, sim.progress()*100, minf(1, delta*10))
	wave_bar.value = wave_shown
	if sim.mode == "boss" and not sim.enemies.is_empty():
		var target: float = float(sim.enemies[0].hp)/sim.boss_max_hp()*100
		boss_shown = lerpf(boss_shown, target, minf(1, delta*14))
		ghost_hold = maxf(0, ghost_hold-delta)
		if ghost_hold <= 0:
			ghost_shown = move_toward(ghost_shown, boss_shown, delta*45)
		ghost_shown = maxf(ghost_shown, boss_shown)
	else:
		boss_shown = 100
		ghost_shown = 100
	boss_bar.value = boss_shown
	boss_ghost.value = ghost_shown
	if sim.health < health_seen - .01:
		health_shake = 1.0
		cockpit.breach(health_seen - sim.health)
	health_seen = sim.health
	health_shake = maxf(0, health_shake-delta*3)
	health_label.position.x = health_x+(0.0 if camera_comfort else sin(Time.get_ticks_msec()*.07)*6*health_shake)
	if health_shake > 0:
		health_label.modulate = Color.WHITE.lerp(Color("ffc94d"), health_shake)
	if wave_label.text != wave_seen:
		wave_seen = wave_label.text
		cockpit.new_wave()
		wave_label.pivot_offset = wave_label.size*.5
		wave_label.scale = Vector2.ONE*1.25
		wave_label.create_tween().tween_property(wave_label,"scale",Vector2.ONE,.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var enter: float = clampf((5.0-toast_time)/.3,0,1)
	# Clear of the action dock as it swells.
	var lift: float = 36.0*dock.open if is_instance_valid(dock) and not dock.tiles.is_empty() else 0.0
	# Sized to its text and standing on its bottom edge (two-line notices grow upwards),
	# above the developer row when that is open.
	toast.size = toast.get_combined_minimum_size()
	toast.position.x = (size.x - toast.size.x) * .5
	var floor_y: float = size.y - 108.0 - lift - (dev_bar.size.y+14.0 if dev_bar.visible else 0.0)
	if toast.get_parent() == self:
		# Over a menu: up top, clear of the menu's own rows and the chapter ruler.
		floor_y = size.y * .2 + toast.size.y
	toast.position.y = floor_y - toast.size.y + (1-enter)*(1-enter)*18
	toast.visible = toast.text != ""
	# Away from the bottom the bar fades back so the battlefield reads; hotkeys still work.
	if is_instance_valid(dock):
		var o: float = dock.open
		for b in [speed_button, ui.get_node("Bottom/ShopButton"), ui.get_node("Bottom/PauseButton")]:
			b.modulate.a = lerpf(.5, 1.0, o)
		hint.modulate.a = lerpf(.55, 1.0, o)

func open_body_card(slot: int) -> void:
	close_body_card()
	body_card_slot = slot
	body_card_stage = sim.stage
	var spec: Dictionary = sim.BODIES[sim.stage][slot]
	body_card = PanelContainer.new()
	body_card.add_theme_stylebox_override("panel",panel_style(Color("1a1a1a"),Color("ffc94d"),10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	body_card.add_child(v)
	v.add_child(label(TranslationServer.translate("装备改造 ") + TranslationServer.translate(str(spec.name)),20))
	var detail := label("→ " + TranslationServer.translate(str(spec.weapon)) + TranslationServer.translate("  · 每 0.4 攻击一次，火力提升 12%"),13,Color("b4b4b4"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = 260
	v.add_child(detail)
	var fold := label(TranslationServer.translate("切换章节后自动收回核心，保持火力输出"),12,Color("7f7f7f"))
	fold.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fold.custom_minimum_size.x = 260
	v.add_child(fold)
	body_card_price = label("",15,Color("ffc94d"))
	v.add_child(body_card_price)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	body_card_button = button(TranslationServer.translate("装备改造"),confirm_body_card,true)
	body_card_button.custom_minimum_size = Vector2(150,40)
	row.add_child(body_card_button)
	var cancel := button(TranslationServer.translate("取消"),close_body_card)
	cancel.custom_minimum_size = Vector2(100,40)
	row.add_child(cancel)
	v.add_child(row)
	ui.add_child(body_card)
	refresh_body_card()
	body_card.call_deferred("set","pivot_offset",Vector2(150,60))
	body_card.scale = Vector2.ONE*.85
	body_card.modulate.a = 0
	var tween := body_card.create_tween().set_parallel(true)
	tween.tween_property(body_card,"scale",Vector2.ONE,.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(body_card,"modulate:a",1.0,.14)

func open_body_details(body_stage: int, slot: int) -> void:
	close_body_card()
	body_card_stage = body_stage
	body_card_slot = slot
	body_card_readonly = true
	var spec: Dictionary = sim.BODIES[body_stage][slot]
	body_card = PanelContainer.new()
	body_card.add_theme_stylebox_override("panel",panel_style(Color("1a1a1a"),Color("ffc94d"),10))
	var shell:=VBoxContainer.new()
	shell.add_theme_constant_override("separation",8)
	body_card.add_child(shell)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.x=308
	shell.add_child(scroll)
	body_card.set_meta("detail_scroll",scroll)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(label(TranslationServer.translate(str(spec.weapon)),20))
	v.add_child(label(TranslationServer.translate(str(spec.name)) + words(" · 服役中"," · ACTIVE"),13,Color("b4b4b4")))
	body_card_details = label("",14,Color("ededed"))
	body_card_details.custom_minimum_size.x = 270
	v.add_child(body_card_details)
	body_card_stars = label("",16,Color("ffc94d"))
	body_card_stars.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_card_stars.custom_minimum_size.x = 270
	v.add_child(body_card_stars)
	body_card_star = button("",confirm_body_star,true)
	body_card_star.custom_minimum_size = Vector2(200,40)
	v.add_child(body_card_star)
	if sim.stage >= Civ.ROLE_OPEN and not sim.siege:
		# Specialisation: three roles for research once the body has a star.
		body_card_role_box = VBoxContainer.new()
		body_card_role_box.add_theme_constant_override("separation",6)
		v.add_child(body_card_role_box)
		body_card_role_box.add_child(label(words("天体专精 · 科研 %s", "Specialisation · %s research") % Catalog.number(Civ.ROLE_COST),16))
		var roles := HBoxContainer.new()
		roles.add_theme_constant_override("separation",6)
		body_card_role_box.add_child(roles)
		for key in Civ.ROLE_ORDER:
			var role: String = key
			var choice: Button = button("",func(): confirm_body_role(role))
			choice.custom_minimum_size = Vector2(88,38)
			roles.add_child(choice)
			body_card_roles.append(choice)
		body_card_role_note = label("",13,Color("b4b4b4"))
		body_card_role_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_card_role_note.custom_minimum_size.x = 270
		body_card_role_box.add_child(body_card_role_note)
	var inherited: String = words("保留原攻击方式","Original attack · Global upgrades apply")
	var note := label(inherited,12,Color("b4b4b4"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 270
	v.add_child(note)
	if sim.stage==0 and body_stage==0:
		var caption := label(words("当前炮台 · 射击模式", "This installation's fire mode"),16)
		v.add_child(caption)
		var modes := HBoxContainer.new()
		modes.add_theme_constant_override("separation",8)
		v.add_child(modes)
		for shots in [1,3]:
			var count: int=shots
			var choice: Button = button("",func():configure_body_shots(count))
			choice.custom_minimum_size=Vector2(140,42)
			modes.add_child(choice)
			body_card_modes.append(choice)
		var explanation := label(words("仅作用于当前炮台。单发模式：每次射击造成 100% 伤害，适合对付 Boss 及高耐久目标。三连发模式：连续发射 3 枚弹丸，每发造成 30% 伤害，总计 90%，可通过多次命中提高燃烧、冰霜、电弧及暴击的触发机会。模式切换将在下一轮攻击时生效。", "Only this installation changes. Single shot: full damage in one hit, best against bosses and tough targets. Burst: 30% per shot (90% in all) but three hits, so burn, frost, arcs and crits land more often. Applies from the next volley."),13,Color("b4b4b4"))
		explanation.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		explanation.custom_minimum_size.x=270
		v.add_child(explanation)
	shell.add_child(button(words("关闭","CLOSE"),close_body_card))
	ui.add_child(body_card)
	refresh_body_card()

func open_silo_card() -> void:
	close_body_card()
	body_card_silo=true
	body_card=PanelContainer.new()
	body_card.custom_minimum_size.x=328
	body_card.add_theme_stylebox_override("panel",panel_style(Color("1a1a1a"),Color("ffc94d"),10))
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	body_card.add_child(column)
	column.add_child(label(words("导弹发射井","Missile silo"),20))
	column.add_child(label(words("城市防线 · 运行中","City · ACTIVE"),13,Color("b4b4b4")))
	body_card_details=label("",14)
	body_card_details.custom_minimum_size.x=270
	column.add_child(body_card_details)
	silo_card_options=VBoxContainer.new()
	silo_card_options.add_theme_constant_override("separation",8)
	column.add_child(silo_card_options)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	silo_card_options.add_child(row)
	for value in range(2):
		var selected: int=value
		var choice: Button=button("",func():sim.set_city_mode(selected); refresh_body_card(); save_game())
		choice.custom_minimum_size=Vector2(140,42)
		row.add_child(choice); silo_card_modes.append(choice)
	var note:=label(words("重点拦截：全部火力集中于单一目标。分路拦截：同时锁定最多 3 个目标，每个目标分配 1/3 火力。战斗期间可调整，下波生效。","Focus: one target. Split: up to three targets, 1/3 payload each. Combat changes apply next wave."),13,Color("b4b4b4"))
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x=270
	silo_card_options.add_child(note)
	column.add_child(button(words("关闭","Close"),close_body_card))
	ui.add_child(body_card)
	refresh_body_card()

func configure_body_shots(count: int) -> void:
	if body_card_readonly and sim.set_body_shots(body_card_stage,body_card_slot,count):
		refresh_body_card()
		save_game()

func refresh_body_card() -> void:
	if not is_instance_valid(body_card):
		return
	if body_card.has_meta("detail_scroll"):
		var scroll: ScrollContainer=body_card.get_meta("detail_scroll")
		var content: Control=scroll.get_child(0)
		var shell: VBoxContainer=scroll.get_parent()
		var close: Control=shell.get_child(1)
		var chrome: float=body_card.get_theme_stylebox("panel").get_minimum_size().y+close.get_combined_minimum_size().y+shell.get_theme_constant("separation")
		var height: float=minf(content.get_combined_minimum_size().y,maxf(100.0,size.y-234.0-chrome))
		if scroll.custom_minimum_size.y!=height:
			scroll.custom_minimum_size.y=height
			body_card.reset_size()
	if (body_card_slot < 0 and not body_card_silo) or (body_card_silo and sim.stage!=0) or sim.mode in ["title","transition","victory","failed"] or (not body_card_silo and not body_card_readonly and sim.body_converted_at(sim.stage,body_card_slot)):
		close_body_card()
		return
	if body_card_silo:
		body_card_details.text=words("基础齐射  ","Base volley  ")+Catalog.number(sim.shot_damage(0))+"\n"+words("射击间隔  ","Attack interval  ")+("%.2f s" % sim.shot_interval(0))
		if silo_card_options.visible!=(sim.wave>=6):
			silo_card_options.visible=sim.wave>=6
			body_card.reset_size()
			body_card.call_deferred("reset_size")
			body_card_pinned=false
		for i in range(silo_card_modes.size()):
			silo_card_modes[i].text=("● " if sim.city_mode_next==i else "")+(words("优先拦截","Focused") if i==0 else words("多路拦截","Split"))
			silo_card_modes[i].disabled=sim.wave<6 or sim.city_mode_next==i
	elif body_card_readonly:
		var stats: Dictionary = sim.body_weapon_stats(body_card_stage,body_card_slot)
		if is_instance_valid(body_card_star):
			var stars: int = int(stats.get("stars", 0))
			# What the next star brings (TODO 358): 1 damage, 2 cadence, 3 damage + reach + awakening.
			var next_star: String = [words("下一星：伤害 ×1.5", "Next star: ×1.5 damage"), words("下一星：射速 +40%", "Next star: +40% fire rate"), words("下一星：伤害 ×1.5、覆盖目标翻倍、觉醒", "Next star: ×1.5 damage, twice the reach, awakening"), words("已觉醒", "Awakened")][mini(stars, 3)]
			var wake: Array = sim.AWAKENINGS.get("%d:%d" % [body_card_stage, body_card_slot], [])
			if not wake.is_empty():
				# The awakening by name: what the third star brings, or what it now does.
				next_star += "\n" + words("觉醒 · ", "Awakening · ") + words(str(wake[0]), str(wake[1])) + "\n" + words(str(wake[2]), str(wake[3]))
			body_card_stars.text = "★".repeat(stars) + "☆".repeat(sim.STAR_MAX - stars) + "   " + next_star
			if stars >= sim.STAR_MAX:
				body_card_star.text = words("已满星", "Fully starred")
				body_card_star.disabled = true
			else:
				var cost: float = sim.star_cost(body_card_stage,body_card_slot)
				var short: float = cost - sim.money
				body_card_star.disabled = short > 0
				body_card_star.text = (words("升星  $", "Raise a star  $") + Catalog.number(cost)) if short <= 0 else (words("资金缺口 $", "Short $") + Catalog.number(short))
		if not body_card_roles.is_empty():
			var open: bool = Civ.role_open(sim, body_card_stage, body_card_slot)
			var held: String = Civ.role_of(sim, body_card_stage, body_card_slot)
			var can: bool = sim.research + 0.00001 >= Civ.ROLE_COST
			for i in range(body_card_roles.size()):
				var key: String = Civ.ROLE_ORDER[i]
				body_card_roles[i].text = ("● " if held == key else "") + words(str(Civ.ROLES[key].n[0]), str(Civ.ROLES[key].n[1]))
				body_card_roles[i].disabled = not open or held == key or not can
			if not open:
				body_card_role_note.text = words("升到 1 星后可选专精", "Raise it one star to specialise")
			elif held != "":
				body_card_role_note.text = words(str(Civ.ROLES[held].d[0]), str(Civ.ROLES[held].d[1]))
			else:
				var lines: PackedStringArray = []
				for key in Civ.ROLE_ORDER:
					lines.append(words(str(Civ.ROLES[key].n[0]), str(Civ.ROLES[key].n[1])) + "：" + words(str(Civ.ROLES[key].d[0]), str(Civ.ROLES[key].d[1])))
				body_card_role_note.text = "
".join(lines) + ("" if can else "
" + words("科研不足", "Not enough research"))
		if not body_card_modes.is_empty():
			body_card_details.text = words("单发基础伤害  ","Base damage per shot  ") + Catalog.number(stats.damage) + "\n" + words("单轮发射数  ","Shots per volley  ") + str(stats.shots) + "\n" + words("单轮基础伤害  ","Base damage per volley  ") + Catalog.number(stats.volley_damage) + "\n" + words("射击间隔  ","Volley interval  ") + ("%.2f s" % stats.interval) + "\n" + words("单发覆盖范围  ","Coverage per shot  ") + Catalog.number(stats.coverage)
			for i in range(body_card_modes.size()):
				var shots: int=1 if i==0 else 3
				body_card_modes[i].text=("● " if int(stats.shots)==shots else "") + (words("单发射击", "Single shot") if shots==1 else words("三连射", "Three-shot burst"))
				body_card_modes[i].disabled=int(stats.shots)==shots
		else:
			body_card_details.text = words("基础齐射  ","Base volley  ") + Catalog.number(stats.damage) + "\n" + words("射击间隔  ","Attack interval  ") + ("%.2f s" % stats.interval) + "\n" + words("单次覆盖范围  ","Coverage  ") + Catalog.number(stats.coverage)
	else:
		var price: float = sim.body_cost()
		var missing: float = price - sim.money
		body_card_price.text = TranslationServer.translate("价格  $") + Catalog.number(price)
		body_card_button.disabled = missing > 0
		body_card_button.text = TranslationServer.translate("装备改造") if missing <= 0 else TranslationServer.translate("资金缺口 $") + Catalog.number(missing)
	if (body_card_silo or not body_card_modes.is_empty()) and body_card_pinned:
		var settled: Vector2 = body_card.size.max(body_card.get_combined_minimum_size())
		body_card.position.x=clampf(body_card.position.x,20,maxf(20,size.x-settled.x-20))
		body_card.position.y=clampf(body_card.position.y,124,maxf(124,size.y-110-settled.y))
		return
	var anchor: Vector2 = field.to_global(sim.weapon_origin(0) if body_card_silo else sim.body_position(body_card_stage,body_card_slot))
	var card_size: Vector2 = body_card.get_combined_minimum_size()
	var place: Vector2 = anchor + Vector2(28,-card_size.y*.5)
	if place.x + card_size.x > size.x - 20:
		place.x = anchor.x - 28 - card_size.x
	place.y = clampf(place.y,124,size.y-110-card_size.y)
	body_card.position = place if body_card_silo or not body_card_modes.is_empty() else (body_card.position.lerp(place,.35) if body_card.modulate.a > .5 else place)
	if body_card_silo or not body_card_modes.is_empty():
		body_card.position.x = clampf(body_card.position.x,20,size.x-card_size.x-20)
		body_card_pinned = true

func confirm_body_card() -> void:
	if not body_card_readonly and body_card_slot >= 0 and sim.convert_body(body_card_slot):
		play_tone("buy")
		close_body_card()

func confirm_body_role(role: String) -> void:
	if body_card_readonly and Civ.set_role(sim, body_card_stage, body_card_slot, role):
		audio.sfx("upgrade", -2.0, 1.0, true)
		field.add_feedback("flash", sim.body_position(body_card_stage, body_card_slot), 0, 90.0, .45)
		refresh_body_card()
		update_hud()
		save_game()

func confirm_body_star() -> void:
	if body_card_readonly and sim.raise_star(body_card_stage,body_card_slot):
		play_tone("buy")
		refresh_body_card()
		pop_card_stars()
		save_game()

func star_up_sound(_body_stage: int, _slot: int, stars: int) -> void:
	# Real recordings (no synth): parts flying in, the latch and slam at the lock, the third star's surge.
	audio.mech("panel_fly", -6.0, 1.1)
	get_tree().create_timer(field.STAR_UP_LOCK).timeout.connect(func():
		audio.mech("latch_click", -2.0)
		audio.mech("lever_slam", -5.0, 1.15))
	if stars >= 3:
		get_tree().create_timer(field.STAR_UP_LOCK + .3).timeout.connect(func(): audio.mech("overload_up_3", -4.0))

func pop_card_stars() -> void:
	# The card answers too: its stars swell and flash white, then settle back to amber.
	if not is_instance_valid(body_card_stars):
		return
	var lbl: Label = body_card_stars
	lbl.pivot_offset = Vector2(0.0, lbl.size.y * .5)
	lbl.scale = Vector2(1.18, 1.18)
	lbl.modulate = Color(1.6, 1.6, 1.6)
	var tw: Tween = lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, .45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(field.STAR_UP_LOCK * .5)
	tw.tween_property(lbl, "modulate", Color.WHITE, .6).set_delay(field.STAR_UP_LOCK * .5)

func close_body_card() -> void:
	if is_instance_valid(body_card):
		body_card.queue_free()
	body_card = null
	body_card_silo=false
	silo_card_modes.clear()
	silo_card_options=null
	body_card_slot = -1
	body_card_stage = -1
	body_card_readonly = false
	body_card_details = null
	body_card_modes.clear()
	body_card_roles.clear()
	body_card_role_note = null
	body_card_role_box = null
	body_card_pinned = false

func settings_payload() -> Dictionary:
	return {"city_combat_hints":city_combat_hints,"sound":sound_on,"camera_comfort":camera_comfort,"reduced_effects":reduced_effects,"auto_ops":auto_ops,"auto_trunks":auto_trunks,"ui_motion":ui_motion,"enemy_click_priority":enemy_click_priority,"music_level":audio.music_level,"effects_level":audio.effects_level,"game_speed":game_speed,"language":language,"screen_fx":cockpit.fx.duplicate(),"tutorials":tutorials_seen.duplicate()}

func available_languages() -> Array[String]:
	# The web build ships one Chinese/Latin font subset, so it offers Chinese and English only.
	return ["zh", "en"] if OS.has_feature("web") else LANGUAGES

func language_code(value: String) -> String:
	var v: String = value.replace("-", "_")
	if v in LANGUAGES:
		return v
	if v.begins_with("zh_TW") or v.begins_with("zh_HK") or v.begins_with("zh_MO") or v.begins_with("zh_Hant"):
		return "zh_TW"
	var base: String = v.split("_")[0]
	if base == "pt":
		return "pt_BR"
	return base if base in LANGUAGES else "en"

func words(zh: String, en: String) -> String:
	# Inline bilingual pairs: Chinese and English as written, other languages from the catalogue.
	if language == "zh":
		return zh
	if language == "en":
		return en
	# Japanese and Traditional Chinese often write a word exactly as the source does, so ask the
	# catalogue whether it has the message instead of comparing the result with the key.
	var catalogue: Translation = TranslationServer.get_translation_object(TranslationServer.get_locale())
	return TranslationServer.translate(zh) if catalogue != null and catalogue.get_message(zh) != "" else en

func open_language_menu() -> void:
	# Every language at once, each written in itself, the current one ticked: pick, don't cycle.
	# The list is drawn on the page's own canvas (scripts/drop_list.gd), with the game's buttons.
	var anchor: Control = get_viewport().gui_get_focus_owner()
	if not anchor is Button or not anchor.is_visible_in_tree():
		anchor = language_button if is_instance_valid(language_button) and language_button.is_visible_in_tree() else null
	if anchor == null:
		return
	var layer: Node = anchor
	while layer != null and not layer is CanvasLayer and layer != self:
		layer = layer.get_parent()
	var langs: Array[String] = available_languages()
	var names: Array = []
	for code in langs:
		names.append(str(LANGUAGE_NAMES.get(code, code)))
	var list: Control = DropList.new()
	list.name = "LanguageMenu"
	(layer if layer != null else self).add_child(list)
	list.picked.connect(func(i: int): pick_language(langs[i]))
	list.setup(self, anchor, names, langs.find(language))

func pick_language(code: String) -> void:
	# Switch, then put any scrolled settings page back where it was (the rebuild starts at the top).
	if code == language:
		return
	var keep: Array = []
	for sc in find_children("*", "ScrollContainer", true, false):
		if (sc as Control).is_visible_in_tree() and (sc as ScrollContainer).scroll_vertical > 0:
			keep.append(sc.get_path())
			keep.append((sc as ScrollContainer).scroll_vertical)
	apply_language(code)
	save_game()
	for _i in range(2):
		await get_tree().process_frame
	var scrolls: Array = find_children("*", "ScrollContainer", true, false).filter(func(c): return (c as Control).is_visible_in_tree())
	for i in range(0, keep.size(), 2):
		var same: Node = get_node_or_null(keep[i])
		var target: ScrollContainer = same if same is ScrollContainer and same.is_visible_in_tree() else (scrolls[0] if scrolls.size() == 1 else null)
		if target != null:
			target.scroll_vertical = int(keep[i + 1])

func toggle_language() -> void:
	var langs: Array[String] = available_languages()
	apply_language(langs[(langs.find(language) + 1) % langs.size()])
	save_game()

func apply_language(value: String, rebuild: bool = true) -> void:
	language = language_code(value)
	if not language in available_languages():
		language = "en" if language != "zh" else "zh"
	TranslationServer.set_locale(language)
	preload("res://scripts/run/run_data.gd").relocalize()   # (TODO 525: the expedition's tables in this language)
	if is_instance_valid(language_button):
		language_button.text = str(LANGUAGE_NAMES.get(language, language)) + "  ▾"
	if rebuild and store.enabled and not OS.has_feature("web") and not SaveStore.protected(preferences_path):
		var preferences := ConfigFile.new()
		preferences.load(preferences_path)
		preferences.set_value("ui", "language", language)
		preferences.save(preferences_path)
	if not rebuild or not is_instance_valid(ui):
		return
	# Static HUD controls may have been constructed while English was selected.
	# Refresh from Chinese message IDs so switching back works after a native restart too.
	ui.get_node("Bottom/ShopButton").text = TranslationServer.translate("防线升级 [U]")
	ui.get_node("Bottom/PauseButton").text = TranslationServer.translate("暂停  [Esc]")
	place_system_buttons()
	ending_skip.text = TranslationServer.translate("跳过结局 [Esc]")
	speed_button.tooltip_text = TranslationServer.translate("游戏速度：×1 / ×2 / ×4 / ×8" if OS.is_debug_build() else "游戏速度：×1 / ×2")
	var dev_labels := ["开发：资金 ×10", "上一波", "跳过本波", "击毁 Boss", "上一章", "直达下一章"]
	for i in range(dev_labels.size()):
		dev_bar.get_child(i).text = TranslationServer.translate(dev_labels[i])
	dev_lever_button.text = words("弹出拉杆", "Pop Lever")
	dev_neutrino_button.text = words("弹出中微子", "Pop Neutrino")
	refresh_rig_button()
	dev_god_button.text = TranslationServer.translate("无敌：开" if dev_god else "无敌：关")
	dev_ult_button.text = TranslationServer.translate("终极技能冷却：0" if sim.ult_unlimited else "终极技能冷却：正常")
	dev_ult_kind_button.text = TranslationServer.translate("终极技能：本章") if sim.ult_override == "" else TranslationServer.translate("终极技能：") + sim.ultimate_name()
	# Rebuild composed strings from their templates; preserve the paused campaign.
	toast_time = 0.0
	field.banner = {}
	close_body_card()
	update_hud()
	refresh_speed_button()
	update_rates(.25)
	match menu:
		"title": show_title()
		"pause": open_pause()
		"city_general": open_pause(true)
		"city_pause": city_tactics.open_pause_root()
		"shop": open_shop()
		"result":
			menu = ""
			show_result()

func update_rates(delta: float) -> void:
	rate_timer += delta
	if rate_timer < .25:
		return
	rate_timer = 0
	var total: float=0
	for amount in sim.weapon_damage:
		total += amount
	var span: float=sim.elapsed-last_rate_time
	if span > .001 and total >= last_damage_total and sim.kills >= last_kills:
		rate_damage = lerpf(rate_damage,(total-last_damage_total)/span,.35)
		rate_kills = lerpf(rate_kills,float(sim.kills-last_kills)/span,.35)
	elif span < 0 or total < last_damage_total:
		rate_damage = 0
		rate_kills = 0
	last_damage_total = total
	last_kills = sim.kills
	last_rate_time = sim.elapsed
	rate_label.visible = sim.mode in ["wave","boss","intermission"]
	rate_label.text = TranslationServer.translate("每秒伤害：%s · 每秒击毁：%s") %[Catalog.number(rate_damage),Catalog.number(rate_kills)]
	if not sim.siege:
		rate_label.text += "  ·  " + words("科研：%s", "Research: %s") % Catalog.number(sim.research)  # TODO 399

func allowed_speeds() -> Array[int]:
	return SPEEDS if OS.is_debug_build() else RELEASE_SPEEDS

func cycle_speed() -> void:
	if sim.siege:
		return
	var steps: Array[int]=allowed_speeds().duplicate()
	if OS.is_debug_build() and dev_mode:
		steps.append_array([16,32])
	game_speed = steps[(steps.find(game_speed)+1)%steps.size()]
	refresh_speed_button()

func update_loot_counter(delta: float) -> void:
	var flowing: float=0.0
	var progress: float=1.0
	for batch in sim.reward_batches:
		if bool(batch.released):
			flowing+=float(batch.reward)
			progress=minf(progress,clampf((float(batch.age)-sim.ULT_LOOT_DELAY)/sim.ULT_LOOT_FLIGHT,0.0,1.0))
	if flowing>0.0:
		loot_peak=flowing
		loot_shown=flowing*progress*progress*(3.0-2.0*progress)
		loot_hold=1.8
	elif loot_peak>0.0:
		if loot_shown<loot_peak:
			loot_shown=loot_peak
			loot_pop=1.0
		loot_hold-=delta
		if loot_hold<=0.0:
			loot_peak=0.0
	loot_pop=maxf(0.0,loot_pop-delta*2.5)
	loot_label.visible=loot_peak>0.0
	if loot_label.visible:
		loot_label.text="+ $"+Catalog.number(loot_shown)
		loot_label.modulate.a=clampf(loot_hold/.5,0.0,1.0)
		loot_label.pivot_offset=Vector2(0,loot_label.size.y*.5)
		loot_label.scale=Vector2.ONE*(1.0+.35*loot_pop+.05*money_pulse)

func toggle_dev_mode(refresh_menu: bool=true) -> void:
	if not OS.is_debug_build():
		return
	dev_mode = not dev_mode
	dev_bar.visible = dev_mode
	sim.machines_all = dev_mode
	if not dev_mode:
		dev_god = false
		dev_god_button.text = TranslationServer.translate("无敌：关")
		sim.ult_unlimited = false
		sim.ult_override = ""
		dev_ult_button.text = TranslationServer.translate("终极技能冷却：正常")
		dev_ult_kind_button.text = TranslationServer.translate("终极技能：本章")
		if game_speed not in allowed_speeds():
			game_speed = allowed_speeds().back()
			refresh_speed_button()
	if refresh_menu and menu in ["city_pause","city_general"]: city_tactics.open_pause_root()
	show_notice(TranslationServer.translate("开发者模式：") + (TranslationServer.translate("开启 · 加速可到 ×32") if dev_mode else TranslationServer.translate("关闭")))

func dev_money() -> void:
	if not OS.is_debug_build():
		return
	sim.money = sim.money * 10.0 + 1000.0
	update_hud()

func dev_skip_wave() -> void:
	if not OS.is_debug_build():
		return
	if sim.mode == "wave":
		sim.clear_battle()
		sim.spawn_left = 0

func dev_prev_wave() -> void:
	if not OS.is_debug_build():
		return
	if sim.mode == "boss":
		sim.wave = 10
	elif sim.mode in ["wave","intermission","failed"] and sim.wave > 1:
		sim.wave -= 1
	else:
		show_notice(TranslationServer.translate("已经是本章第一波"))
		return
	sim.start_wave()
	show_notice(TranslationServer.translate("返回第 %d 波") % sim.wave)

func dev_prev_stage() -> void:
	if not OS.is_debug_build():
		return
	if sim.stage <= 0:
		show_notice(TranslationServer.translate("已经是第一章"))
		return
	sim.stage -= 1
	sim.wave = 1
	sim.start_wave()
	field.reset_growth()
	show_notice(TranslationServer.translate("返回至") + TranslationServer.translate(sim.stage_data().title))

func dev_open_lab() -> void:
	# The test bench for every hands-on job (core_forge.gd).
	if OS.is_debug_build() and menu == "" and sim.mode in ["wave","boss"]:
		forge.open_lab()

func dev_pop_lever() -> void:
	if not OS.is_debug_build():
		return
	if not sim.LateGame.overload_open(sim) or sim.mode not in ["wave","boss"]:
		show_notice(words("拉杆装置将在第 2 章及后续章节的战斗中启用", "The lever only appears in battle from chapter 2"))
		return
	sim.overload_t = 0.0
	sim.overload_cd = 0.0
	sim.lever_wait = 0.0
	sim.overload_charge = 1.0

func refresh_rig_button() -> void:
	var names: Array = [words("飞轮", "Flywheel"), words("重锤", "Hammer"), words("铡刀", "Guillotine")]
	dev_rig_button.text = words("弹出：", "Pop: ") + str(names[dev_rig_next])

func dev_pop_rig() -> void:
	# Any machine in any battle, past its chapter and the limit on the field, one per click.
	if not OS.is_debug_build():
		return
	if sim.mode not in ["wave","boss"]:
		show_notice(words("仅限战斗期间弹出", "Machines only appear in battle"))
		return
	var types: Array[String] = sim.LateGame.Machines.TYPES
	if not types[dev_rig_next] in sim.machine_up:
		sim.machine_up.append(types[dev_rig_next])
	dev_rig_next = wrapi(dev_rig_next + 1, 0, types.size())
	refresh_rig_button()

func dev_pop_neutrino() -> void:
	# The core's event at once, in any chapter: the five keys and the ring gun.
	if not OS.is_debug_build():
		return
	if sim.mode not in ["wave","boss"]:
		show_notice(words("仅限战斗期间弹出", "Machines only appear in battle"))
		return
	sim.neutrino_up = true

func dev_kill_boss() -> void:
	if not OS.is_debug_build():
		return
	if sim.mode != "boss":
		show_notice(TranslationServer.translate("当前不是 Boss 战"))
		return
	for e in sim.enemies:
		if bool(e.boss) and not bool(e.dead):
			sim.apply_damage(e, float(e.hp) + 1.0, 1, 0)

func dev_next_stage() -> void:
	if not OS.is_debug_build():
		return
	if sim.stage >= sim.LAST_STAGE:
		show_notice(TranslationServer.translate("已经是最后一章"))
		return
	if sim.mode in ["wave","intermission","boss"]:
		sim.finish_boss()

func dev_toggle_god() -> void:
	if not OS.is_debug_build():
		return
	dev_god = not dev_god
	dev_god_button.text = TranslationServer.translate("无敌：开") if dev_god else TranslationServer.translate("无敌：关")

func dev_toggle_ult() -> void:
	if not OS.is_debug_build():
		return
	sim.ult_unlimited = not sim.ult_unlimited
	if sim.ult_unlimited:
		sim.ult_charge = 1.0
	dev_ult_button.text = TranslationServer.translate("终极技能冷却：0") if sim.ult_unlimited else TranslationServer.translate("终极技能冷却：正常")
	update_ult_button()

func dev_cycle_ult_kind() -> void:
	if not OS.is_debug_build():
		return
	# 本章 → 核弹 → 光粒打击 → … → 改写 π → 本章
	var kinds: Array[String] = sim.ULT_KINDS
	var i: int = kinds.find(sim.ult_override)
	sim.ult_override = kinds[i + 1] if i + 1 < kinds.size() else ""
	dev_ult_kind_button.text = TranslationServer.translate("终极技能：本章") if sim.ult_override == "" else TranslationServer.translate("终极技能：")+sim.ultimate_name()
	update_ult_button()

func refresh_speed_button() -> void:
	if is_instance_valid(speed_button):
		speed_button.text = TranslationServer.translate("战斗加速 ×%d [F]") %game_speed
		refresh_push_button()
		place_system_buttons()

func refresh_push_button() -> void:
	# The zone map button in the campaign; the auto-push switch once there is a choice (TODO 429:
	# chapter 1 runs on by itself until the first breach).
	if not is_instance_valid(map_button):
		return
	var show: bool = not sim.siege and sim.challenge < 0 and sim.mode != "title"
	var show_push: bool = show and (sim.home() > 0 or sim.farm_open)
	var text: String = words("自动推进：开 [P]", "Auto push: on [P]") if sim.auto_push else words("自动推进：关 [P]", "Auto push: off [P]")
	var changed: bool = map_button.visible != show or push_button.visible != show_push or push_button.text != text
	map_button.visible = show
	push_button.visible = show_push
	push_button.text = text
	if changed:
		place_system_buttons()

func auto_push_glide() -> void:
	# TODO 430: auto push moves on with a sideways glide, started so the zone changes mid-smear.
	if sim.mode != "intermission" or sim.siege or sim.challenge >= 0 or not sim.push_on() or sim.paused:
		return
	if menu != "" or is_instance_valid(zone_map) or cinema.ending_active() or not ui_motion:
		return
	var mark: String = "%d_%d_%d" % [sim.stage, sim.wave, sim.attempts]
	if mark == push_glide_mark or sim.break_left() > PushGlide.LEN * PushGlide.SWAP:
		return
	push_glide_mark = mark
	var next_w: int = int(sim.wave) + 1
	var place: String = words("巨型威胁", "the colossus") if next_w >= 11 else words(str(ZoneMap.PLACES[sim.stage][next_w - 1][0]), str(ZoneMap.PLACES[sim.stage][next_w - 1][1]))
	var to_w: String = words("巨型威胁", "Colossus") if next_w >= 11 else words("第 %d 波", "Wave %d") % next_w
	var g: Control = PushGlide.new()
	add_child(g)
	move_child(g, ui.get_index())  # under the HUD: only the field glides, the readouts stay put
	g.setup(self, words("推进 · 第 %d 波 → %s · %s", "Push · wave %d → %s · %s") % [sim.wave, to_w, place])

func toggle_auto_push() -> void:
	sim.auto_push = not sim.auto_push
	refresh_push_button()
	show_notice(words("自动推进已开 · 守住一波就自动打下一波", "Auto push on · each wave held moves on to the next") if sim.auto_push else words("自动推进已关 · 守住的这一波会原地循环", "Auto push off · the wave you hold runs again"))
	audio.ui("ui_open" if sim.auto_push else "ui_close")
	save_game()

func place_system_buttons() -> void:
	# Speed, upgrade and pause sit right-aligned at the end of the bar, each as wide as its own
	# words need (languages differ a lot), measured in the buttons' own font. Only when the group
	# would take more than 40% of the bar does the type step down. Rerun whenever a label changes.
	if not is_instance_valid(ui) or not is_instance_valid(speed_button):
		return
	var bottom: Control = ui.get_node("Bottom")
	var row: Array[Control] = [bottom.get_node("PauseButton"), bottom.get_node("ShopButton"), speed_button]
	var least: Array[float] = [140.0, 192.0, 124.0]
	if is_instance_valid(map_button) and map_button.visible:
		row.append(map_button)
		least.append(140.0)
	if is_instance_valid(push_button) and push_button.visible:
		row.append(push_button)
		least.append(150.0)
	var px: int = 16
	var widths: Array[float] = []
	while true:
		widths.clear()
		var total: float = 16.0
		for i in range(row.size()):
			var f: Font = row[i].get_theme_font("font")
			widths.append(maxf(least[i], ceilf(f.get_string_size(row[i].text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x) + 36.0))
			total += widths[i]
		if total <= bottom.size.x * .4 or px <= 12:
			break
		px -= 1
	var x: float = bottom.size.x - 20.0
	for i in range(row.size()):
		x -= widths[i]
		row[i].size = Vector2(widths[i], 46)
		row[i].position = Vector2(x, 13)
		row[i].add_theme_font_size_override("font_size", px)
		row[i].set_meta("base_pos", row[i].position)
		x -= 22.0  # room for the hover lift and the divider (TODO 423: they used to touch)
	for i in range(row.size()):
		for c in row[i].get_children():
			if c is BarKey:
				c.first = i == row.size() - 1
	if is_instance_valid(dock):
		# The action dock stops short of the leftmost system button (the map button included).
		var leftmost: float = speed_button.position.x
		for b in row:
			leftmost = minf(leftmost, b.position.x)
		dock.right_limit = 36 + leftmost

func save_game() -> void:
	checkpoint_save_requested=false
	persist_preferences()
	store.save_game(sim,settings_payload())

func play_upgrade(branch: String) -> void:
	# Each branch of the Defense Circuit has its own fixed upgrade sound, from the ones the user
	# picked (tools/sfx_upgrade_specs.py); weapon deploys and automation share the core's.
	# Branches without one of their own keep the original upgrade sound.
	if branch in ["deploy", "auto"]:
		branch = "core"
	var key: String = "upgrade_" + branch
	audio.sfx(key if audio.SFX.has(key) else "upgrade", audio.LEVEL.reward, 1.0, true)

func play_tone(kind: String) -> void:
	match kind:
		"buy":audio.play("purchase")
		"upgrade":play_upgrade("core")
		"deny":audio.ui("ui_deny")

func advance_frame(delta: float, time_scale: float) -> float:
	# Fixed ticks keep combat deterministic. Under load, yield to rendering and
	# input instead of multiplying a slow frame into ever more catch-up work.
	sim_steps_this_frame = 0
	if sim.paused:
		return 0.0
	# Loot uses real seconds: fast-forward must not erase the collection beat.
	sim.external_reward_clock = true
	sim.update_rewards(delta)
	if time_scale <= 0.0:
		return 0.0
	accumulator = minf(accumulator + minf(delta, .1) * time_scale, SIM_STEP * MAX_SIM_STEPS)
	var deadline: int = Time.get_ticks_usec() + SIM_BUDGET_USEC
	var sim_started: int = Time.get_ticks_usec()
	while accumulator >= SIM_STEP and sim_steps_this_frame < MAX_SIM_STEPS:
		sim.advance(SIM_STEP)
		accumulator -= SIM_STEP
		sim_steps_this_frame += 1
		if Time.get_ticks_usec() >= deadline:
			break
	field.profile_add("sim", sim_started)
	return sim_steps_this_frame * SIM_STEP

func _process(delta: float) -> void:
	var started: int=Time.get_ticks_usec()
	_process_frame(delta)
	field.profile_add("main_process", started)

func _process_frame(delta: float) -> void:
	store.poll()
	var started: int=Time.get_ticks_usec()
	show_wave_report()
	if proof and benchmark:
		sim.mode="wave"
		sim.health=100
		sim.spawn_clock=1000
		sim.spawn_left=1
		while sim.enemies.size()<120:
			sim.spawn_enemy(maxi(1,int(sim.stage_data().count_multiplier)/16))
			var actor: Dictionary=sim.enemies.back()
			actor.age=float(actor.lifetime)*(.1+float(int(actor.id)%12)*.04)
	if field.slowmo_request:
		field.slowmo_request=false
		slowmo=.7
	if field.hitstop_request > 0.0:
		hitstop = maxf(hitstop, field.hitstop_request)
		field.hitstop_request = 0.0
	slowmo=maxf(0,slowmo-delta)
	hitstop=maxf(0,hitstop-delta)
	cam_hold=maxf(0,cam_hold-delta)
	update_shatter()
	update_lens()
	update_mandel()
	stage_cinema()
	if sim.ult.is_empty() and cam_hold<=0:
		cam_target=.95 if menu in ["city_pause","city_general","pause"] and ui_motion else 1.0
	cam_zoom=lerpf(cam_zoom,cam_target,1.0-exp(-delta*(2.4 if cam_target>cam_zoom else 4.0)))
	if sim.execute_t > 0.0 and menu == "":
		sim.execute_t = maxf(0.0, sim.execute_t - delta)
		if sim.execute_t <= 0.0:
			land_last_blow()
	var time_scale: float=0.0 if hitstop>0 or sim.execute_t>0.0 else game_speed*(.2 if slowmo>0 else 1.0)
	if freeze_t > 0.0:
		freeze_t = maxf(0.0, freeze_t - delta)
		var run_down: float = freeze_t / FREEZE
		time_scale *= run_down * run_down
		if freeze_t <= 0.0 and menu != "":
			sim.paused = true
	var was_diving: bool = dive > 0.0
	if ui_motion and dive_t < 1.0:
		dive_t = minf(1.0, dive_t + delta / dive_len)
		var e: float = dive_t * dive_t * dive_t * (dive_t * (dive_t * 6.0 - 15.0) + 10.0)
		dive = lerpf(dive_from, dive_goal, e)
	else:
		dive = dive_goal
		dive_t = 1.0
	if was_diving or dive > 0.0 or (is_instance_valid(modal) and modal.has_meta("origin")):
		dive_glow.queue_redraw()
	if is_instance_valid(resume_fx) and resume_fx.active():
		time_scale*=resume_fx.time_gate()
	if dev_god:
		sim.health = 100.0
	# Direct weak-point input belongs to the battlefield, never a target menu.
	var aiming_control: Control = get_viewport().gui_get_hovered_control()
	var aiming_on_ui: bool = aiming_control != null and aiming_control != ui and ui.is_ancestor_of(aiming_control)
	sim.city_aim_point = field.to_local(cockpit.glass_map(cursor_screen()))
	sim.city_aim_held = menu=="" and sim.manual_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not aiming_on_ui
	steer_held_aim(aiming_on_ui)
	var advanced: float = advance_frame(delta, time_scale)
	# Cosmetic rounds and hit feedback follow the ticks actually processed,
	# including when a low-end browser cannot sustain the requested speed.
	var speed: float=advanced / maxf(delta, .000001) if not sim.paused else 1.0
	field.clock += delta*speed
	field.reduced_effects=reduced_effects
	field.city_combat_hints=city_combat_hints
	field.animate(delta*speed, delta)
	# Camera punch: a quick zoom kick around the field centre on big moments.
	var kick: float=(1.0+field.punch*field.punch*.035)*cam_zoom
	var pivot: Vector2=Vector2(500,320).lerp(cam_focus,clampf((cam_zoom-1.0)/.12,0,1))
	if camera_comfort: kick = 1.0
	# Diving into the defense core (menus open out of it): zoom about the core itself.
	var into: float = dive  # already eased (dive_to)
	if into > 0.0:
		kick *= lerpf(1.0, 1.6 if camera_comfort else DIVE_ZOOM, into)
		pivot = pivot.lerp(sim.defense_position(), clampf(dive * 4.0, 0.0, 1.0))
	field.scale=Vector2.ONE*field_zoom*kick
	field.position=field_origin+(Vector2.ZERO if camera_comfort else field.shake_offset())-pivot*field_zoom*(kick-1.0)
	audio.cinematic_cut = false
	audio.muffled = menu != "" and menu != "title" and menu != "duel"  # the duel is a fight, not a menu: heard clear
	depth.update(delta)
	audio.update(sim,delta)
	# The cursor looks through the curved glass: the field sees where it points (cockpit.gd).
	field.hover = field.to_local(cockpit.glass_map(cursor_screen()))
	# Preserve combat targeting eligibility while the shared cursor covers all UI.
	var mouse: Vector2 = cursor_screen()
	var seen: Vector2 = cockpit.glass_map(mouse)
	var over_field: bool = menu=="" and sim.mode in ["wave","boss","intermission"] and seen.y > 118 and seen.y < size.y-104
	var hovered_button: Button = UiFx.hovered_button(get_viewport())
	var over_button: bool = ui_motion and hovered_button != null and (hovered_button.has_meta("fx") or hovered_button.has_meta("frame")) and not hovered_button.disabled
	field.show_reticle = over_field and not over_button
	if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if proof and "--inspect" in OS.get_cmdline_user_args() and not sim.enemies.is_empty():field.hover=sim.enemies[mini(3,sim.enemies.size()-1)].pos
	field.render_lead = minf(accumulator, SIM_STEP) if not sim.paused else 0.0
	if sim.money<shown_money or sim.money<=0:
		shown_money=sim.money
	elif sim.money>shown_money*1.0001+.5:
		money_pulse=1.0
		shown_money=lerpf(shown_money,sim.money,minf(1,delta*9)) if shown_money<=0 else exp(lerpf(log(shown_money),log(sim.money),minf(1,delta*9)))
	else:
		shown_money=sim.money
	money_pulse=maxf(0,money_pulse-delta*4)
	money_label.text="$ "+Catalog.number(shown_money)
	field.money_anchor=field.to_local(money_label.global_position+Vector2(36,22))
	if field.coin_arrivals>0:
		audio.coins(field.coin_arrivals,field.ult_arrivals)
		money_pulse=maxf(money_pulse,2.6 if field.ult_arrivals>0 else (1.8 if field.coin_arrivals>=8 else .7))
		field.coin_arrivals=0
		field.ult_arrivals=0
	update_rates(delta)
	money_label.pivot_offset=Vector2(0,money_label.size.y*.5)
	money_label.scale=Vector2.ONE*(1+money_pulse*.07)
	money_label.modulate=Color.WHITE.lerp(Color(1.0,.84,.45),clampf(money_pulse*.4,0.0,1.0))
	update_loot_counter(delta)
	ui_timer += delta
	if ui_timer>.1 or display_mode!=sim.mode or display_stage!=sim.stage:
		ui_timer = 0
		update_hud()
		display_mode=sim.mode
		display_stage=sim.stage
	animate_hud(delta)
	refresh_body_card()
	toast_time = maxf(0,toast_time-delta)
	if toast_time <= 0 and siege_news != "" and menu == "" and not sim.paused:
		# Core Siege's opening waits for the chapter's own notices to finish.
		show_notice(siege_news)
		siege_news = ""
		announce_siege()
	toast.modulate.a = minf(1,toast_time)
	save_timer += delta
	# Checkpoints emitted inside a fixed tick are captured only after the tick completes.
	# Multiple purchases/checkpoints in the same frame share one consistent snapshot.
	if checkpoint_save_requested or (save_timer>=10 and not sim.paused):
		checkpoint_save_requested=false
		save_timer = 0
		store.save_game_async(sim,settings_payload())
	# A boss can fall during advance_frame: start its ending before opening results.
	stage_cinema()
	ending_skip.visible = cinema.ending_active() and cinema.t < UiFx.Cinema.EndingScene.ARCHIVE_AT
	# The ending draws its own targeting reticle as the cursor.
	pointer_frame.suppressed = cinema.ending_active()
	if not cinema.ending_active() and audio.forced_music != "":
		audio.forced_music = ""
	pointer_frame.visible = not pointer_frame.suppressed
	hear_rewind()
	sim.auto_ops = auto_ops
	auto_ultimate(delta)
	auto_buy_trunks(delta)
	auto_modules(delta)
	field.nuke_alert_on = (rigs.armed() and sim.ultimate_kind() == "nuke") or (not sim.ult.is_empty() and str(sim.ult.get("kind", "")) == "nuke" and float(sim.ult.get("age", 9.0)) < sim.NUKE_IMPACT)
	auto_push_glide()
	if sim.mode == "failed" and sim.challenge < 0 and not sim.siege and menu == "" and not cinema.ending_active() and not sim.rewinding():
		# TODO 417: a breach is just the rewind — time runs back and the wave begins again. No
		# panel; to go somewhere easier, the zone map.
		# TODO 429: a breach turns auto push off (no failing the same wave over and over) and, the
		# first time, opens going back to farm what was held.
		var first_breach: bool = not sim.farm_open
		sim.farm_open = true
		var was_pushing: bool = sim.auto_push
		sim.auto_push = false
		sim.retry()
		refresh_push_button()
		if first_breach:
			farm_hint = true
			if is_instance_valid(tutor):
				tutor.breached()
			show_notice(words("时间回退 · 本波重新开始 · 打不过可以回到之前的区域刷钱 [M]", "Rewound · the wave begins again · go back to an earlier zone to farm [M]"))
		elif was_pushing:
			show_notice(words("时间回退 · 本波重新开始 · 自动推进已关闭", "Rewound · the wave begins again · auto push off"))
		else:
			show_notice(words("时间回退 · 本波重新开始 · 想换区域请打开地图", "Rewound · the wave begins again · open the map to go elsewhere"))
	elif sim.mode in ["failed","victory","cleared"] and menu=="" and not cinema.ending_active() and not sim.rewinding():
		show_result()
	field.queue_redraw()
	if proof:
		proof_frame += 1
		if benchmark and proof_frame>60:
			performance_frames.append(delta*1000)
			if proof_frame%30==0:
				print("BENCH_PROGRESS frame=",proof_frame," fps=",Engine.get_frames_per_second()," actors=",sim.enemies.size()," process_ms=",(Time.get_ticks_usec()-started)/1000.0," draw_ms=",field.draw_ms," shots=",sim.shots.size()," bullets=",field.b_age.size())
		if proof_frame==capture_at:
			capture_frame.call_deferred()

func _input(event: InputEvent) -> void:
	# Behind the glass mapping (cockpit.gd), ahead of the interface: a hand on the lever keeps it
	# wherever the cursor wanders.
	if forge.lab and event is InputEventKey and event.pressed and not event.echo:
		if forge.lab_key(event.keycode):
			get_viewport().set_input_as_handled()
			return
	if forge.lab and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		forge.press(event.position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and rigs.prime_key(event.keycode):
		get_viewport().set_input_as_handled()
		return
	# The red button stands on a keycap, so its hand has to come ahead of the keycap.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and rigs.armed() and (rigs.press(event.position) or rigs.over_plate(event.position)):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		lever.drag_to(field.to_local(event.position))
		rigs.drag(event.position)
		forge.drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		lever.release()
		rigs.release()
		forge.release()
	elif event is InputEventKey and event.pressed and not event.echo and lever.code_open():
		# Before the interface, so the arrows never move a button's focus and Esc never pauses.
		if event.keycode == KEY_ESCAPE:
			lever.close_code()
			get_viewport().set_input_as_handled()
			return
		var way: int = lever.key_of(event.keycode)
		if way >= 0:
			lever.key(way)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE and menu == "" and sim.mode == "wave" and (is_instance_valid(wave_report) or sim.wave_elapsed < CALL_KEY_GRACE):
		# TODO 385: a Space meant to close the wave's report (still folding away) or to start the wave
		# must not also call the wave that has just begun. Swallowed, it does nothing.
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE and menu == "" and sim.can_call_wave():
		# Ahead of the interface, so a focused button never takes the Space meant for the wave.
		call_wave_now()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and siege.on and lever.key_of(event.keycode) >= 0:
		siege.key(lever.key_of(event.keycode))
		get_viewport().set_input_as_handled()

func open_civ_view() -> void:
	# The civilization network (TODO 399): the fight holds while it is open.
	if is_instance_valid(civ_view) or sim.siege or menu == "title":
		return
	civ_was_paused = sim.paused
	sim.paused = true
	if int(sim.stage) >= Civ.SPLIT_OPEN:
		sim.split_seen = true
	civ_view = CivView.new()
	ui.hide()  # the battle HUD steps aside
	add_child(civ_view)
	civ_view.setup(self)
	move_child(civ_view, cockpit.get_index())  # behind the glass like the rest of the screen

func open_doctrine_view() -> void:
	# TODO 438: the main protocol is a page of the upgrades now — open them on it.
	if not Civ.protocol_open(sim) or menu == "title" or sim.siege:
		return
	if not is_instance_valid(tech_tree):
		open_shop()
	if is_instance_valid(tech_tree):
		tech_tree.show_page("protocol")

func open_doctrine_window() -> void:
	# The old stand-alone protocol window (kept; nothing opens it now).
	if is_instance_valid(doctrine_view) or not Civ.protocol_open(sim) or menu == "title":
		return
	doctrine_was_paused = sim.paused
	sim.paused = true
	ui.hide()
	doctrine_view = DoctrineView.new()
	add_child(doctrine_view)
	doctrine_view.setup(self)
	move_child(doctrine_view, cockpit.get_index())

func close_doctrine_view() -> void:
	if not is_instance_valid(doctrine_view):
		return
	doctrine_view.queue_free()
	doctrine_view = null
	sim.paused = doctrine_was_paused
	if menu == "":
		ui.show()
	audio.ui("ui_close")

func open_zone_map() -> void:
	# The zone map (TODO 417): the fight holds while it is open. First the battle is drawn into
	# the core (screen_pinch.gd), then the map opens out of that point.
	if is_instance_valid(zone_map) or is_instance_valid(zone_pinch) or sim.siege or sim.challenge >= 0 or menu == "title" or not sim.mode in ["wave", "boss", "intermission"]:
		return
	zone_was_paused = sim.paused
	sim.paused = true
	if ui_motion:
		zone_pinch = ScreenPinch.new()
		add_child(zone_pinch)
		zone_pinch.setup("in", .32, open_zone_map_now)
		move_child(zone_pinch, cockpit.get_index())
		audio.sfx("upgrade", -10.0, .45, true)
		return
	open_zone_map_now()

func open_zone_map_now() -> void:
	zone_pinch = null
	zone_map = ZoneMap.new()
	zone_map.guide = is_instance_valid(zone_guide)
	ui.hide()
	add_child(zone_map)
	zone_map.setup(self)
	move_child(zone_map, cockpit.get_index())

func close_zone_map() -> void:
	if not is_instance_valid(zone_map):
		return
	zone_map.queue_free()
	zone_map = null
	if menu == "":
		ui.show()
	sim.paused = zone_was_paused
	audio.ui("ui_close")
	if ui_motion:
		# The battle comes back pushing out from the core.
		var p: Control = ScreenPinch.new()
		add_child(p)
		p.setup("out", .5)
		move_child(p, cockpit.get_index())

func zone_travel(s: int, w: int) -> void:
	# The core goes to zone (s, w): within the chapter, or across scales (TODO 419).
	if not sim.zone_open(s, w):
		audio.ui("ui_deny")
		return
	if is_instance_valid(zone_map):
		zone_map.queue_free()
		zone_map = null
		if menu == "":
			ui.show()
	# The core charges, jumps, arrives: the zone changes at the white-out (zone_warp.gd). Across
	# scales the scale opens (out) or closes (in) around the core first.
	var resume: bool = not zone_was_paused
	sim.paused = true
	var dir: int = signi(s - int(sim.stage))
	var caption: String = ""
	if dir != 0:
		caption = words("尺度跃迁 · %s → %s", "Scale jump · %s → %s") % [TranslationServer.translate(sim.stage_data().title), TranslationServer.translate(sim.catalog.stages[s].title)]
	var warp: Control = ZoneWarp.new()
	add_child(warp)
	warp.setup(self, func():
		sim.paused = not resume
		if sim.travel_zone(s, w):
			if is_instance_valid(zone_guide):
				zone_guide.queue_free()
				zone_guide = null
				see_tutorial("zones")
			farm_hint = false
			show_notice(words("跃迁完成 · %s · %s", "Jumped · %s · %s") % [TranslationServer.translate(sim.stage_data().title), words("巨型威胁", "the colossus") if w >= 11 else words("第 %d 波", "wave %d") % w])
			update_hud()
			layout()
			save_game(), dir, caption)
	move_child(warp, cockpit.get_index())

func close_civ_view() -> void:
	if not is_instance_valid(civ_view):
		return
	civ_view.queue_free()
	civ_view = null
	if menu == "":
		ui.show()
	sim.paused = civ_was_paused
	audio.ui("ui_close")

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(civ_view):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			civ_view.close()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(doctrine_view):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			doctrine_view.close()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(zone_map):
		if event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.keycode == KEY_M):
			zone_map.close()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P and push_button.visible:
			toggle_auto_push()
			get_viewport().set_input_as_handled()
		return
	if cinema.ending_active():
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			cinema.skip_ending()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11:
			var window_mode: int = DisplayServer.window_get_mode()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if window_mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif event.keycode==KEY_QUOTELEFT and sim.mode!="title":
			toggle_dev_mode()
		elif event.keycode==KEY_J and dev_mode and menu=="" and is_instance_valid(civ_hud):
			# Dev: replay the chapter-end draw-in (TODO 399) without beating a colossus.
			civ_hud.play_join(sim.stage, field.get_global_transform_with_canvas() * sim.defense_position())
		elif event.keycode==KEY_F and menu=="" and sim.mode!="title":
			cycle_speed()
		elif event.keycode==KEY_M and menu=="" and sim.mode in ["wave","boss","intermission"]:
			open_zone_map()
		elif event.keycode==KEY_P and menu=="" and is_instance_valid(push_button) and push_button.visible:
			toggle_auto_push()
		elif event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5] and menu=="" and sim.mode in ["wave","boss"]:
			var open: Array[String] = sim.skills_open()
			var slot: int = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5].find(event.keycode)
			if slot < open.size():
				activate_skill(open[slot])
		elif event.keycode==KEY_ESCAPE and skill_aim != "":
			skill_aim = ""
		elif event.keycode==KEY_E and menu=="" and sim.gate_wait:
			forge.hand_it_over()
		elif event.keycode==KEY_E and menu=="" and sim.mode in ["wave","boss"]:
			press_overload()
		elif event.keycode==KEY_Q and menu=="" and sim.mode in ["wave","boss"]:
			ask_ultimate(field.hover if field.show_reticle else Vector2.INF)
		elif event.keycode==KEY_ESCAPE and is_instance_valid(body_card):
			close_body_card()
		elif event.keycode in [KEY_U,KEY_ESCAPE] and sim.mode!="title" and menu!="title":
			if event.keycode==KEY_ESCAPE and menu=="city_general":
				city_tactics.open_pause_root()
			elif menu in ["draft","doom","fork"]:
				pass
			elif menu!="":
				close_modal()
			elif event.keycode==KEY_U:
				open_shop()
			else:
				open_pause()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and rigs.armed():
		rigs.disarm()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and skill_aim != "":
		skill_aim = ""
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		close_body_card()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:
			sim.manual_held = false
			aim_drag = false
		elif menu=="" and sim.gate_wait:
			forge.press(event.position)
		elif menu=="" and sim.mode in ["wave","boss"]:
			if sim.execute_t > 0.0:
				sim.execute_t = 0.0
				land_last_blow()
				return
			# Battle mouse events already carry the point behind the glass (see _input).
			var point: Vector2 = field.to_local(event.position)
			if skill_aim != "":
				var aimed: String = skill_aim
				skill_aim = ""
				if sim.cast_skill(aimed, point):
					audio.ui("ui_open")
				else:
					play_tone("deny")
				return
			if sim.sling_point().distance_to(point) < 28.0 and sim.release_sling():
				return
			if lever.press(point) or rigs.press(event.position):
				return
			if sim.LateGame.hit_weak(sim, point) > 0:
				return
			if sim.stage > 0 and point.distance_to(sim.defense_position()) <= sim.LateGame.KNOCK_TOUCH and sim.LateGame.knock_core(sim):
				lever.knocked()
				return
			field.on_click(point)
			if enemy_click_priority:
				var enemy: int = sim.select_target(point)
				if enemy >= 0:
					close_body_card()
					aim_drag = true
					if not sim.automation or (sim.stage==0 and sim.CityBoss.available(sim.boss_actor())):
						sim.manual_held = true
						if not sim.automation: sim.manual_queued = true
					return
			var body: int = field.body_at(point)
			if body >= 0:
				open_body_card(body)
				return
			var converted: Vector2i = field.converted_body_at(point)
			if converted.x >= 0:
				open_body_details(converted.x,converted.y)
				return
			close_body_card()
			if sim.stage==0 and sim.owned[0] and point.distance_to(sim.weapon_origin(0))<=30.0:
				city_tactics.open_silo()
				return
			var selected: int = sim.select_target(point)
			# On an enemy or on bare field alike, the held button now steers (steer_held_aim):
			# dragged onto an enemy from bare field, it locks on — the way past a planet over it.
			aim_drag = true
			if selected>=0 and (not sim.automation or (sim.stage==0 and sim.CityBoss.available(sim.boss_actor()))):
				sim.manual_held = true
				if not sim.automation: sim.manual_queued = true

func steer_held_aim(on_ui: bool) -> void:
	# Held fire follows the cursor (a playtester's ask): whichever enemy it passes over becomes
	# the target, so a kill no longer needs a release and a fresh press; off enemies the last
	# target stays. Only where a press itself could hold fire (no auto attack, or the city boss).
	if not aim_drag:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or menu != "" or skill_aim != "":
		aim_drag = false
		return
	if on_ui or sim.paused or not (sim.mode in ["wave","boss"]) or sim.execute_t > 0.0:
		return
	if sim.automation and not (sim.stage==0 and sim.CityBoss.available(sim.boss_actor())):
		return
	var point: Vector2 = sim.city_aim_point
	var over: int = sim.enemy_at(point)
	if over < 0 or (over == sim.priority_id and sim.manual_held):
		return
	if sim.select_target(point) >= 0:
		sim.manual_held = true
		if not sim.automation: sim.manual_queued = true

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()

func parse_proof() -> void:
	if not OS.is_debug_build():
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
			proof = true
		if arg.begins_with("--frames="):
			capture_at = int(arg.trim_prefix("--frames="))
		if arg=="--benchmark":
			benchmark = true
	if not proof:
		return
	if benchmark:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	store.enabled = false
	# Proof runs measure the fight itself: no first-run card, no breaks held by the report.
	tutorials_on = false
	wave_reports = false
	start_game()
	var idx: int = 0
	var proof_mode: String = "wave"
	for arg in args:
		if arg.begins_with("--stage="):
			idx = clampi(int(arg.trim_prefix("--stage=")),0,sim.LAST_STAGE)
		if arg.begins_with("--mode="):
			proof_mode = arg.trim_prefix("--mode=")
	sim.stage = idx
	sim.wave = 10
	sim.money = 850*pow(24,idx)
	sim.levels.damage = 8+idx*23
	sim.levels.reload = 7+idx*12
	sim.levels.speed = 5+idx*4
	sim.levels.area = idx*4
	sim.levels.pierce = maxi(0,idx-2)*4
	sim.levels.targets = maxi(0,idx-3)*3
	sim.levels.turrets = 6+idx*8
	sim.automation = true
	for i in range(idx+1):
		sim.owned[i] = true
	sim.start_wave()
	toast_time=0
	if proof_mode=="boss":
		sim.start_boss()
		sim.wave_elapsed = 4
	else:
		for i in range(28 if idx>0 else 10):
			sim.spawn_enemy(1 if idx==0 else 5+idx*idx*85)
			var e: Dictionary = sim.enemies.back()
			e.age = e.lifetime*(.1+float(i%10)*.045)
	if proof_mode=="shop":
		open_shop()
	if proof_mode=="pause":
		open_pause()
	if proof_mode=="transition":
		sim.clear_battle()
		sim.mode = "transition"
		sim.mode_time = 2.5
	if proof_mode=="title":
		show_title()
	if "--save-smoke" in args:
		store.path="user://skyguard_export_check.json"
		store.enabled=true
		var written: bool=store.save_game(sim,{"sound":false})
		var restored=Combat.new()
		var data: Dictionary=store.read_game()
		var loaded: bool=restored.restore(data)
		var passed: bool=written and loaded and is_equal_approx(sim.money,restored.money) and sim.enemies.size()==restored.enemies.size() and sim.stage==restored.stage
		print("EXPORT_SAVE_SMOKE ",passed," stage=",restored.stage," enemies=",restored.enemies.size())
		if passed:
			saved=data
			sim.clear_battle()
			sim.mode="title"
			sim.money=0
			continue_game()
			passed=sim.mode==restored.mode and is_equal_approx(sim.money,restored.money) and sim.enemies.size()==restored.enemies.size()
			print("EXPORT_CONTINUE_SMOKE ",passed)
		store.enabled=false
		DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path+".bak"))
		if not passed:
			get_tree().quit(1)
	field.reset_growth()
	if proof_mode=="wave" and not benchmark:
		for i in range(idx+1):
			if not sim.enemies.is_empty():
				sim.fire_weapon(i,sim.enemies[mini(i*3,sim.enemies.size()-1)])
		for projectile in sim.shots:
			projectile.age=projectile.duration*.42
			projectile.pos=Vector2(projectile.from).lerp(projectile.end,.42)
		for actor in sim.enemies:
			actor.pos=Vector2(actor.start).lerp(actor.end,float(actor.age)/float(actor.lifetime))
		sim.paused=true

func capture_frame() -> void:
	await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	var err: int = picture.save_png(capture_path)
	print("CAPTURE ",capture_path," result=",err," size=",picture.get_size())
	if benchmark and not performance_frames.is_empty():
		performance_frames.sort()
		var total: float = 0
		for ms in performance_frames:
			total += ms
		print("RENDER_BENCH frames=",performance_frames.size()," mean_ms=",total/performance_frames.size()," p95_ms=",performance_frames[int(performance_frames.size()*.95)]," fps=",Engine.get_frames_per_second()," actors=",sim.enemies.size()," shots=",sim.shots.size())
	get_tree().quit()

func _exit_tree() -> void:
	RenderMode.on_clean_exit()
	if checkpoint_save_requested:
		store.save_game(sim,settings_payload())
	store.finish_pending()
