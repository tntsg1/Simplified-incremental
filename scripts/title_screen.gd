extends Control
# Native port of stellar-web/public/stellar/skyguard/play/index.html.
# Decorative orbital motion has no access to campaign simulation or progress.
var game: Control
var canvas: Control
var sheet: Control
var new_button: Button
var continue_button: Button
const MENU_TOP := 410.0
const MENU_STEP := 62.0
const MENU_ROW := 54.0
const CORE_AT := Vector2(1056, 450)  # the core on the right, in the 1600x900 frame
const DUEL_AT := Vector2(0, 166)  # the duel's line, under the core's name and best result
const CORE_REACH := 72.0
var core_hover := 0.0  # the core lighting up under the pointer, 0..1
var dialog: Control
var active_view := ""
var view_from := Rect2()  # the menu button a page opened from (canvas units); it folds back into it
var clock := 0.0
var enemies: Array[Dictionary] = []
var bodies := [{"r":175.0,"sp":.22,"a":0.0,"sides":5}, {"r":250.0,"sp":-.15,"a":2.4,"sides":0}, {"r":320.0,"sp":.1,"a":4.1,"sides":3}]
var rng := RandomNumberGenerator.new()
# The dot grid is baked into a texture once per window size; drawing ~1300
# antialiased circles every frame was the main cost of this screen.
var grid_tex: ImageTexture
var grid_size := Vector2i.ZERO
var draw_usec := 0

var leaving: bool = false

func core_point() -> Vector2:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return (size - Vector2(1600, 900) * k) * .5 + Vector2(1056, 450) * k

func leave() -> void:
	# Into the battle: the whole title swells into its own core and dissolves while the
	# battlefield pulls back out of the defense core behind it.
	leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = core_point()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE * 1.7, .6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, .5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(.08)
	tw.chain().tween_callback(func():
		hide()
		leaving = false
		scale = Vector2.ONE
		modulate.a = 1.0
		mouse_filter = Control.MOUSE_FILTER_STOP)

func settle_back(fade_in: bool = false) -> void:
	# Back from a screen laid over the title (chapter select, star chart): the title is already
	# there underneath; it eases back into place (and, from the star chart, fades up) as that
	# screen pulls away.
	pivot_offset = core_point()
	scale = Vector2.ONE * 1.12
	modulate.a = 0.0 if fade_in else 1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, .7 if fade_in else .55).set_trans(Tween.TRANS_SINE if fade_in else Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT if fade_in else Tween.EASE_OUT)
	if fade_in:
		tw.tween_property(self, "modulate:a", 1.0, .5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func enter() -> void:
	# Back from the battle: the title gathers out of its core over the battle diving in.
	pivot_offset = core_point()
	scale = Vector2.ONE * 1.6
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, .6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_delay(.15)
	tw.tween_property(self, "modulate:a", 1.0, .45).set_delay(.15)
	tw.chain().tween_callback(func():
		game.dive = 0.0
		game.dive_goal = 0.0)

func setup(owner_game: Control) -> void:
	game = owner_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A hand-placed composition: Arabic text still shapes right-to-left inside each label,
	# but the page itself must not mirror.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	mouse_filter = Control.MOUSE_FILTER_STOP
	rng.seed = 5427620
	for i in range(65):
		enemies.append({"angle":rng.randf()*TAU,"phase":rng.randf(),"duration":rng.randf_range(9,15),"size":rng.randf_range(5,12),"sides":[3,4,4,6][i%4],"spin":rng.randf_range(-.7,.7)})
	resized.connect(arrange)
	refresh()

func words(zh: String, en: String) -> String:
	return game.words(zh, en)

func text(value: String, point: Vector2, width: float, font_size: int, color := Color("ededed")) -> Label:
	var l: Label = game.label(value, font_size, color)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = value
	l.position = point
	l.size = Vector2(width, 36)
	canvas.add_child(l)
	return l

func refresh() -> void:
	if is_instance_valid(canvas):
		dialog = null
		remove_child(canvas)
		canvas.queue_free()
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = Vector2(1600,900)
	add_child(canvas)
	var nav := Panel.new()
	nav.position = Vector2(28,22)
	nav.size = Vector2(1544,52)
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_theme_stylebox_override("panel",game.panel_style(Color(.035,.035,.035,.85),Color(1,1,1,.11),game.KEY_RADIUS))
	canvas.add_child(nav)
	text("✦  S K Y G U A R D",Vector2(52,35),350,14)
	# Star chart, achievements, language and exit live in the menu list below.
	game.protocol_ui.ensure_meta()
	text("—  T H E  L A S T  L I G H T  O F  C I V I L I Z A T I O N",Vector2(128,219),660,10,Color("b4b4b4"))
	text("S K Y G U A R D",Vector2(122,249),780,68)
	text(words("天 穹 防 线","LAST LIGHT"),Vector2(128,337),500,18,Color("b4b4b4"))
	text(words("从城市进化到5维超时空膜，你就是宇宙热寂的最后一道光。","From the first missile to the last light in the universe."),Vector2(128,378),570,14,Color("898989"))
	# The campaign and the industrial trial each have a title entry.
	var has_save: bool = not game.saved.is_empty()
	var chapter := ""
	if has_save:
		var index: int = game.sim.saved_stage(game.saved)
		chapter = TranslationServer.translate(game.sim.catalog.stages[index].title) + " · " + words("第 %d 波","WAVE %d") % int(game.saved.get("wave",1))
	# TODO 444: the expedition is the main entry; the classic campaign sits below it.
	new_button = row("01",words("远征","Expedition"),words("新模式 · 构筑跑团  ↗","NEW · ROGUELITE  ↗"),MENU_TOP,game.open_expedition,true)
	continue_button = row("02",words("经典战役 · 继续","Classic · continue") if has_save else words("经典战役","Classic campaign"),chapter if has_save else "CLASSIC ↗",MENU_TOP + MENU_STEP,func():
		if has_save: game.continue_game()
		else: game.start_game())
	# Core Siege has no row: the core on the right is its door (press_core).
	row("03",words("关卡选择","Chapters"),"10 SCALES  ↗",MENU_TOP + MENU_STEP * 2,game.open_chapter_select)
	var chart: Button = row("04",words("星图","Star chart"),"✦  %d" % game.protocol_ui.meta.afterglow,MENU_TOP + MENU_STEP * 3,game.open_star_chart)
	for child in chart.get_children():
		if child is Label and child.text.begins_with("✦"): child.add_theme_color_override("font_color",Color("ffc94d"))
	row("05",words("设置","Settings"),"SETTINGS",MENU_TOP + MENU_STEP * 4,func():open_view("settings"))
	var lx: float = 128.0
	for link in [[words("成就","Achievements"),func():open_view("achievements")],[words("操作说明","Field manual"),func():open_view("manual")],[words("工业试玩","Industry trial"),game.open_industry_trial],[words("退出","Exit"),func():game.get_tree().quit()]]:
		var b: Button = game.button(str(link[0]),link[1])
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.name = "Link" + str(lx)
		b.position = Vector2(lx,MENU_TOP + MENU_STEP * 5 + 10)
		b.size = Vector2(100,34)
		b.custom_minimum_size = Vector2(100,34)
		b.add_theme_font_size_override("font_size",14)
		b.add_theme_color_override("font_color",Color("9a9a9a"))
		b.add_theme_color_override("font_hover_color",Color("ededed"))
		for state in ["normal","hover","pressed","focus"]:
			b.add_theme_stylebox_override(state,game.panel_style(Color(0,0,0,0),Color(1,1,1,.0 if state == "normal" else .25),8))
		canvas.add_child(b)
		lx += 112.0
	text(words("战役进度已保存至本机" if not game.saved.is_empty() else "部署你的第一道防线","Campaign saved · On this computer" if not game.saved.is_empty() else "Your first line of defense awaits."),Vector2(128,MENU_TOP + MENU_STEP * 5 + 64),580,12,Color("898989"))
	text(words("点击或长按目标开火 · F 战斗加速 · U 防线升级 · Esc 暂停 · F11 全屏","Click / hold to fire · F speed · U upgrades · Esc pause · F11 fullscreen"),Vector2(128,866),1000,12,Color("777777"))
	text("O R B I T A L   D E F E N S E   N E T W O R K",Vector2(1250,760),350,9,Color("777777"))
	text(words("为了阻止热寂的最后一道光。","The last light belongs to civilization."),Vector2(1250,786),340,13,Color("a2a2a2"))
	arrange()
	if active_view == "": call_deferred("focus_default")
	if active_view != "": open_view(active_view, false)

func focus_default() -> void:
	if is_visible_in_tree() and active_view == "" and game.modal == null and is_instance_valid(new_button) and new_button.is_inside_tree() and new_button.focus_mode == Control.FOCUS_ALL:
		new_button.grab_focus()

func siege_best() -> String:
	var meta = game.protocol_ui.meta
	if not game.siege_open():
		return words("通关第 2 章后开放","Opens after chapter 2")
	if int(meta.siege_wave) >= 11:
		return words("已通关 · 最快 %d:%02d","Cleared · best %d:%02d") % [int(meta.siege_time) / 60, int(meta.siege_time) % 60]
	if int(meta.siege_wave) > 0:
		return words("最远第 %d 波","Best: wave %d") % int(meta.siege_wave)
	return words("尚无纪录","No run yet")

func over_core() -> bool:
	# The pointer on the core (through the screen's curved glass), with nothing laid over the title.
	if active_view != "" or game.modal != null or leaving or not is_visible_in_tree():
		return false
	var at: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * game.cockpit.glass_map(get_global_mouse_position())
	return at.distance_to(CORE_AT) < CORE_REACH

func over_duel() -> bool:
	# The duel's line under the core's name, shown while the core is lit and the siege is open.
	if core_hover < .5 or not game.siege_open() or active_view != "" or game.modal != null or leaving or not is_visible_in_tree():
		return false
	var at: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * game.cockpit.glass_map(get_global_mouse_position())
	return Rect2(CORE_AT + DUEL_AT - Vector2(100, 22), Vector2(200, 34)).has_point(at)

func press_core() -> void:
	# Core Siege's door: the title dives into its core and the siege opens out of it.
	if game.siege_open():
		game.audio.ui("ui_open")
		game.start_siege()
	else:
		game.play_tone("deny")
		game.show_notice(words("核心攻防战 · 通关第 2 章后开放", "Core Siege · opens once chapter 2 is cleared"))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and over_duel():
		game.audio.ui("ui_open")
		game.start_duel()
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and over_core():
		press_core()
		accept_event()

func row(index: String, caption: String, tag: String, y: float, callback: Callable, primary := false, x := 128.0, wide := 440.0) -> Button:
	var b: Button = game.button("",callback)
	b.name = "Menu" + index
	b.position = Vector2(x,y)
	b.size = Vector2(wide,MENU_ROW)
	b.custom_minimum_size = Vector2(wide,MENU_ROW)
	var ink := Color("0b0b0b") if primary else Color("ededed")
	b.add_theme_stylebox_override("normal",game.panel_style(Color("ededed") if primary else Color(.045,.045,.045,.94),Color("ededed") if primary else Color(1,.86,.6,.16),game.KEY_RADIUS))
	b.add_theme_stylebox_override("hover",game.panel_style(Color("ffffff") if primary else Color("242424"),Color("ededed"),game.KEY_RADIUS))
	b.add_theme_stylebox_override("pressed",game.panel_style(Color("b4b4b4") if primary else Color("383838"),Color.WHITE,game.KEY_RADIUS))
	canvas.add_child(b)
	for data in [[index,Vector2(20,0),28,10],[caption,Vector2(50,0),wide - 200.0,17],[tag,Vector2(wide - 185.0,0),163,10]]:
		var l: Label = game.label(str(data[0]),int(data[3]),ink if data[0] == caption else (Color("777777") if primary else Color("999999")))
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.text = str(data[0])
		l.position = data[1]
		l.size = Vector2(data[2],MENU_ROW)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if data[0] == tag: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(l)
	return b

func arrange() -> void:
	if not is_instance_valid(canvas): return
	var k := minf(size.x/1600.0,size.y/900.0)
	canvas.scale = Vector2.ONE*k
	canvas.position = (size-Vector2(1600,900)*k)*.5
	queue_redraw()

func set_menu_focus(enabled: bool) -> void:
	for item in canvas.find_children("*","BaseButton",true,false):
		if is_instance_valid(dialog) and dialog.is_ancestor_of(item): continue
		item.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

func source_rect() -> Rect2:
	# The menu button under the pointer (a page grows out of it), else the Settings row.
	var at: Vector2 = canvas.get_global_transform_with_canvas().affine_inverse() * game.cockpit.glass_map(get_global_mouse_position())
	for b in canvas.find_children("*", "BaseButton", false, false):
		var r := Rect2(b.position, b.size)
		if r.has_point(at):
			return r
	var fallback: Node = canvas.get_node_or_null("Menu04")
	return Rect2(fallback.position, fallback.size) if fallback is Control else Rect2(510, 420, 580, 60)

func build_settings(v: VBoxContainer) -> void:
	# Grouped and scrollable: screen effects (a preset and each trait on its own), picture,
	# sound, interface. Every change applies at once and is saved on this computer.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(610, 540)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var cockpit = game.cockpit
	var sliders: Dictionary = {}
	var preset_buttons: Dictionary = {}
	var tone_buttons: Dictionary = {}
	var refresh_preset := func():
		# Light up the chosen preset and filter; "custom" once a slider has moved off them.
		for pair in [[preset_buttons, cockpit.preset_name(), "PresetCustom"], [tone_buttons, cockpit.tone_name(), "ToneCustom"]]:
			var buttons: Dictionary = pair[0]
			for key in buttons:
				var b: Button = buttons[key]
				b.modulate = Color(1, .86, .5) if key == pair[1] else Color(1, 1, 1, .75)
			var custom: Label = list.get_node_or_null(str(pair[2]))
			if custom != null:
				custom.visible = pair[1] == "custom"
	var save := func():
		game.persist_preferences()
		game.save_game()
	var sync_sliders := func():
		for key in sliders:
			sliders[key].set_value_no_signal(float(cockpit.fx[key]) * 100.0)
			sliders[key].get_meta("readout").text = "%d%%" % int(round(float(cockpit.fx[key]) * 100.0))
		refresh_preset.call()
		save.call()
	var choice_row := func(options: Array, buttons: Dictionary, apply: Callable, custom_name: String):
		# Three choices side by side, the current one lit, with a "custom" note under them.
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		for pair in options:
			var choice: String = pair[0]
			var b: Button = game.button(pair[1], func():
				apply.call(choice)
				sync_sliders.call())
			b.custom_minimum_size = Vector2(150, 42)
			row.add_child(b)
			buttons[choice] = b
		list.add_child(row)
		var custom: Label = note(words("当前：自定义","Current: custom"))
		custom.name = custom_name
		list.add_child(custom)

	list.add_child(section(words("屏幕效果","SCREEN EFFECTS")))
	list.add_child(note(words("模拟经典 CRT 显示效果，包括屏幕曲率、扫描线和色差。可选择预设档位，也可在下方单独调整各项参数。选择「关闭」将恢复平直画面，并使用原版黑白滤镜。","The battle is seen on an old tube screen: curved glass, scanlines, fringing. Pick a level, or tune each trait below. Off is the flat original screen, with the filter back to the original black and white.")))
	choice_row.call([["max", words("最高","Full")], ["soft", words("柔和","Soft")], ["off", words("关闭","Off")]], preset_buttons, cockpit.apply_preset, "PresetCustom")
	for entry in [["bend", words("屏幕弯曲","Screen curvature")], ["fringe", words("边缘色散","Edge colour fringing")], ["scan", words("CRT 扫描线","Scanlines")], ["halo", words("荧光光晕","Phosphor glow")], ["vignette", words("画面暗角","Corner vignette")], ["reflect", words("玻璃反射效果","Glass reflections")], ["glitch", words("受击干扰","Hit interference")]]:
		sliders[entry[0]] = fx_slider(list, entry[1], str(entry[0]), 0, 100, func(): refresh_preset.call(); save.call())

	list.add_child(section(words("画面滤镜","COLOUR FILTER")))
	list.add_child(note(words("章节色调：根据章节环境调整画面色彩，地球区域偏暖，深空区域偏冷。经典黑白：关闭所有色彩调整及暖色光照，黑白风格。纯灰度：所有画面元素均以灰度显示，包括状态提示色。","Chapter tones: each chapter has its own tint (warm Earth, cold deep space). Original: no grade and no warm light, the first black-and-white look. Greyscale: every colour turns grey.")))
	choice_row.call([["chapter", words("章节主题色调","Chapter tones")], ["mono", words("经典黑白","Original B&W")], ["gray", words("纯灰度模式","Greyscale")]], tone_buttons, cockpit.apply_tone, "ToneCustom")
	sliders["grade"] = fx_slider(list, words("章节色彩","Chapter colour grade"), "grade", 0, 100, func(): refresh_preset.call(); save.call())
	sliders["warm"] = fx_slider(list, words("暖色光","Warm light (glow, core, blasts)"), "warm", 0, 100, func(): refresh_preset.call(); save.call())
	sliders["color"] = fx_slider(list, words("色彩饱和度","Colour saturation"), "color", 0, 100, func(): refresh_preset.call(); save.call())

	list.add_child(section(words("画面设置","PICTURE")))
	sliders["depth"] = fx_slider(list, words("星空景深背景","Starfield depth"), "depth", 0, 100, save)
	sliders["brightness"] = fx_slider(list, words("画面亮度","Brightness"), "brightness", 70, 130, save)
	var motes := CheckButton.new()
	motes.text = words("前景虚化光斑","Drifting foreground motes")
	motes.custom_minimum_size.y = 40
	motes.button_pressed = float(cockpit.fx.motes) > .5
	motes.toggled.connect(func(on: bool): cockpit.fx.motes = 1.0 if on else 0.0; save.call())
	list.add_child(motes)
	if not OS.has_feature("web"):
		var RenderMode = preload("res://scripts/render_mode.gd")
		var compat := CheckButton.new()
		compat.text = words("兼容渲染模式","Compatibility rendering")
		compat.custom_minimum_size.y = 40
		compat.button_pressed = RenderMode.compat_on()
		compat.toggled.connect(func(on: bool): RenderMode.set_compat(on); game.show_notice(words("重启游戏后生效。","Takes effect after a restart.")))
		list.add_child(compat)
		list.add_child(note(words("更稳定但帧率更低。游戏异常退出后会自动开启；重启游戏后生效。","Steadier but slower. Switched on by itself after the game closes abnormally; takes effect after a restart.")))
	for entry in [["reduced_effects",words("柔和战斗特效","Softer combat effects")],["camera_comfort",words("禁用镜头动态效果","Disable camera motion (shake, zoom)")]]:
		list.add_child(toggle_row(str(entry[0]), entry[1]))

	list.add_child(section(words("音频设置","SOUND")))
	list.add_child(toggle_row("sound_on", words("音频设置","Sound")))
	for key in ["music_level","effects_level"]:
		var line := HBoxContainer.new()
		var caption: Label = game.label(words("背景音乐","Music") if key == "music_level" else words("游戏音效","Effects"),16)
		caption.custom_minimum_size.x = 170
		line.add_child(caption)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.value = float(game.audio.get(key))*100
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(slider)
		var value: Label = game.label("%.0f%%" % slider.value,14)
		value.custom_minimum_size.x = 60
		line.add_child(value)
		slider.value_changed.connect(func(amount: float):game.audio.set(key,amount/100.0);value.text="%.0f%%" % amount;game.persist_preferences())
		list.add_child(line)

	list.add_child(section(words("界面与控制","INTERFACE")))
	var hit_priority: Button = game.button("", func(): pass)
	hit_priority.name = "ClickPriority"
	var priority_text := func():
		hit_priority.text = words("点击优先：敌人", "Click priority: Enemy") if game.enemy_click_priority else words("点击优先：行星", "Click priority: Planet")
	priority_text.call()
	hit_priority.pressed.connect(func():
		game.enemy_click_priority = not game.enemy_click_priority
		priority_text.call()
		save.call())
	list.add_child(hit_priority)
	list.add_child(toggle_row("ui_motion", words("主页与界面动态效果","Menu and interface motion")))
	list.add_child(game.button(words("窗口模式 / 全屏模式 [F11]","Window / fullscreen  [F11]"),func():
		var mode := DisplayServer.window_get_mode()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)))
	var language: Button = game.button(words("语言","Language") + "  ·  " + str(game.LANGUAGE_NAMES.get(game.language, game.language)) + "  ▾",game.open_language_menu)
	language.name = "LanguageTag"
	list.add_child(language)
	list.add_child(note(words("设置将自动保存至本地，并在下次启动时生效。","Preferences are saved on this computer.")))
	refresh_preset.call()

func section(text: String) -> Label:
	var l: Label = game.label(text, 13, Color("ffc94d"))
	l.custom_minimum_size.y = 34
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l

func note(text: String) -> Label:
	var l: Label = game.label(text, 13, Color("969696"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 590
	return l

func toggle_row(key: String, caption: String) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = caption
	toggle.custom_minimum_size.y = 40
	toggle.button_pressed = game.get(key)
	toggle.toggled.connect(func(on: bool):game.set(key,on);game.audio.set_enabled(game.sound_on);game.persist_preferences();game.save_game();queue_redraw())
	return toggle

func fx_slider(list: VBoxContainer, caption: String, key: String, low: float, high: float, changed: Callable) -> HSlider:
	# One screen setting (cockpit.fx[key], shown as a percentage).
	var line := HBoxContainer.new()
	var label: Label = game.label(caption, 15)
	label.custom_minimum_size.x = 170
	line.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 1
	slider.value = float(game.cockpit.fx[key]) * 100.0
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(slider)
	var value: Label = game.label("%d%%" % int(round(slider.value)), 14)
	value.custom_minimum_size.x = 60
	line.add_child(value)
	slider.set_meta("readout", value)
	slider.value_changed.connect(func(amount: float):
		game.cockpit.fx[key] = amount / 100.0
		value.text = "%d%%" % int(round(amount))
		changed.call())
	list.add_child(line)
	return slider

func open_view(view: String, animate: bool = true) -> void:
	if animate:
		view_from = source_rect()
	active_view = view
	set_menu_focus(false)
	if is_instance_valid(dialog):
		canvas.remove_child(dialog)
		dialog.queue_free()
	dialog = Control.new()
	dialog.size = Vector2(1600,900)
	canvas.add_child(dialog)
	var veil := ColorRect.new()
	veil.color = Color(0,0,0,.84)
	veil.size = dialog.size
	dialog.add_child(veil)
	var panel := PanelContainer.new()
	panel.position = Vector2(470,90) if view == "settings" else Vector2(510,150)
	panel.size = Vector2(660,720) if view == "settings" else Vector2(580,600)
	panel.add_theme_stylebox_override("panel",game.panel_style(Color("111111"),Color("454545"),14))
	dialog.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",18)
	panel.add_child(v)
	var heading := words("设置","SETTINGS") if view == "settings" else (words("成就","ACHIEVEMENTS") if view == "achievements" else words("操作说明","FIELD MANUAL"))
	v.add_child(game.label(heading,28))
	if view == "settings":
		build_settings(v)
	elif view == "achievements":
		var features = game.steam_features
		var status_line: Label = game.label(words("已解锁 %d / %d","UNLOCKED %d / %d") % [features.unlocked.size(),features.CATALOG.size()],16)
		v.add_child(status_line)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(530,385)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation",14)
		scroll.add_child(list)
		for item in features.CATALOG:
			var name_text: String = words(item.name_zh,item.name_en)
			var desc: String = words(item.description_zh,item.description_en)
			var row_box := VBoxContainer.new()
			row_box.add_child(game.label(("✓  " if features.unlocked.has(item.id) else "□  ")+name_text,17))
			var detail: Label = game.label(desc,13,Color("969696"))
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.custom_minimum_size.x = 500
			row_box.add_child(detail)
			list.add_child(row_box)
		v.add_child(scroll)
		var hint := words("成就已保存至本机 · Steam 服务恢复后将自动重试同步","Achievements save locally and retry syncing when Steam is available.")
		if features.status == "awaiting_configuration": hint = words("Steam 成就同步尚未启用，本机记录已保留。","Steam achievement sync is not enabled yet. Local progress is preserved.")
		var caption: Label = game.label(hint,13,Color("969696"))
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.custom_minimum_size.x = 530
		v.add_child(caption)
	else:
		var copy: Label = game.label(words("01  点击来袭目标，手动发射导弹。\n\n02  按 U 打开升级面板，在升级面板界面时战斗暂停。\n\n03  自动防御开放后，在升级面板购买自动化；\n      点击目标指定集火。\n\n04  按 Q 或点终极技能按钮，操作弹出的装置发射终极技能；按 F 切换 ×1 / ×2。\n\n05  Esc 暂停；F11 切换全屏。\n\n战役会自动保存，可随时继续或导出本地备份。","01  Click or hold incoming targets to fire missiles.\n\n02  Press U to upgrade. Combat pauses while upgrading.\n\n03  Buy automation when it becomes available.\n      Click targets to focus your automated defenses.\n\n04  Q fires a charged ultimate. F switches ×1 / ×2 speed.\n\n05  Esc pauses. F11 toggles fullscreen.\n\nYour campaign saves automatically. Continue or export a backup."),16)
		copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.custom_minimum_size = Vector2(530,400)
		v.add_child(copy)
	var back: Button = game.button(words("返回主页  [Esc]","BACK TO MENU  [Esc]"),dismiss_view,true)
	v.add_child(back)
	back.grab_focus()
	if game.ui_motion and animate and view_from.size.x > 0.0:
		# The button the page opened from flies to the centre and unfolds into the page;
		# the contents appear once it has opened, the veil deepens behind it.
		veil.modulate.a = 0.0
		v.modulate.a = 0.0
		panel.pivot_offset = Vector2.ZERO
		var home: Vector2 = panel.position
		panel.position = view_from.position
		panel.scale = view_from.size / panel.size
		var tw := dialog.create_tween().set_parallel(true)
		tw.tween_property(veil, "modulate:a", 1.0, .35)
		tw.tween_property(panel, "position", home, .45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "scale", Vector2.ONE, .45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "modulate:a", 1.0, .22).set_delay(.22)

func dismiss_view() -> void:
	active_view = ""
	if is_instance_valid(dialog):
		var old: Control = dialog
		dialog = null
		var page: Control = null
		for child in old.get_children():
			if child is PanelContainer:
				page = child
		if game.ui_motion and page != null and view_from.size.x > 0.0:
			# Fold back down into the button it came from, the veil lifting with it.
			old.propagate_call("set", ["mouse_filter", Control.MOUSE_FILTER_IGNORE])
			page.pivot_offset = Vector2.ZERO
			var tw := old.create_tween().set_parallel(true)
			if page.get_child_count() > 0:
				tw.tween_property(page.get_child(0), "modulate:a", 0.0, .1)
			tw.tween_property(page, "position", view_from.position, .36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(page, "scale", view_from.size / page.size, .36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(old.get_child(0), "modulate:a", 0.0, .4)
			tw.tween_property(page, "modulate:a", 0.0, .12).set_delay(.3)
			tw.chain().tween_callback(old.queue_free)
		else:
			old.queue_free()
	set_menu_focus(true)
	new_button.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and active_view != "" and event.is_action_pressed("ui_cancel"):
		dismiss_view()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var on_duel: bool = over_duel()
	var on_core: bool = over_core() or on_duel
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on_core else Control.CURSOR_ARROW
	var was: float = core_hover
	core_hover = lerpf(core_hover, 1.0 if on_core else 0.0, 1.0 - exp(-(12.0 if on_core else 7.0) * delta)) if game.ui_motion else (1.0 if on_core else 0.0)
	if game.ui_motion:
		clock += minf(delta,.05)
		queue_redraw()
	elif absf(was - core_hover) > .001:
		queue_redraw()

func polygon(center: Vector2, radius: float, sides: int, rotation: float, color: Color, filled := false) -> void:
	var points := PackedVector2Array()
	for i in range(sides): points.append(center+Vector2.from_angle(rotation+TAU*i/sides)*radius)
	if filled: draw_colored_polygon(points,color)
	else:
		points.append(points[0])
		draw_polyline(points,color,1.0,true)

func _draw() -> void:
	var started := Time.get_ticks_usec()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b0b0b"))
	var k := minf(size.x/1600.0,size.y/900.0)
	var offset := (size-Vector2(1600,900)*k)*.5
	var core := offset+Vector2(1056,450)*k
	var parallax := (get_local_mouse_position()-size*.5)*-.012 if is_instance_valid(game) and game.ui_motion else Vector2.ZERO
	# A pointer far off the window (another screen, an off-screen test window) must not fling the field away.
	parallax = parallax.limit_length(40.0)
	var want := Vector2i(int(size.x)+68,int(size.y)+68)
	if grid_tex == null or grid_size != want:
		grid_size = want
		var img := Image.create(want.x,want.y,false,Image.FORMAT_RGBA8)
		for x in range(0,want.x,34):
			for y in range(0,want.y,34):
				var alpha := .09 if x-34 > offset.x+600*k else .025
				for dx in range(2):
					for dy in range(2):
						img.set_pixel(mini(x+dx,want.x-1),mini(y+dy,want.y-1),Color(1,1,1,alpha*.8))
		grid_tex = ImageTexture.create_from_image(img)
	draw_texture(grid_tex,Vector2(-34,-34)+parallax)
	for body in bodies:
		var radius: float = float(body.r)*k
		draw_arc(core,radius,0,TAU,100,Color(1,1,1,.07),1,true)
		var angle: float = float(body.a)+clock*float(body.sp)
		var pos := core+Vector2(cos(angle),sin(angle)*.9)*radius
		if body.sides == 0: draw_arc(pos,12*k,clock,clock+TAU*.72,24,Color(1,1,1,.6),3*k,true)
		else: polygon(pos,12*k,int(body.sides),clock*.3,Color(1,1,1,.58))
		for j in range(3):
			draw_arc(pos,(27+j*18)*k,0,TAU,40,Color(1,1,1,.08),1,true)
	# The core is Core Siege's door: once open it breathes amber, and under the pointer it
	# lights up with a ring and its name.
	var amber := Color("ffc94d")
	var open: bool = game.siege_open()
	var breathe: float = .5 + .5 * sin(clock * 1.6)
	var h: float = core_hover
	var ink := Color(1,1,1).lerp(amber, (.35 + .25 * breathe) * (1.0 - h) + h if open else 0.0)
	for j in range(4): polygon(core,(12+j*11)*k*(1.0 + .12 * h),6,clock*(.3 if j%2 == 0 else -.25),Color(ink,.24 + .4 * h))
	polygon(core,10*k*(1.0 + .2 * h),6,0,Color("b4b4b4").lerp(amber, .7 if open else 0.0),true)
	if h > .01:
		var tone: Color = amber if open else Color("9a9a9a")
		draw_arc(core,(64.0 + 6.0 * h)*k,0,TAU,96,Color(tone,.75 * h),2.0*k,true)
		draw_arc(core,(78.0 + 10.0 * h)*k,clock,clock+TAU*.3,32,Color(tone,.5 * h),1.4*k,true)
		draw_arc(core,(78.0 + 10.0 * h)*k,clock+PI,clock+PI+TAU*.3,32,Color(tone,.5 * h),1.4*k,true)
		var name_text: String = words("核心攻防战","CORE SIEGE")
		var best: String = siege_best()
		var nw: float = game.font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,int(20*k)).x
		var bw: float = game.font.get_string_size(best,HORIZONTAL_ALIGNMENT_LEFT,-1,int(13*k)).x
		var below := core + Vector2(0, (112.0 + 6.0 * (1.0 - h)) * k)
		draw_string(game.font,below + Vector2(-nw * .5, 0),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,int(20*k),Color(tone,h))
		draw_string(game.font,below + Vector2(-bw * .5, 24*k),best,HORIZONTAL_ALIGNMENT_LEFT,-1,int(13*k),Color(tone,.75 * h))
		if open:
			var duel_text: String = words("双人对战  >", "Duel  >")
			var dw: float = game.font.get_string_size(duel_text,HORIZONTAL_ALIGNMENT_LEFT,-1,int(16*k)).x
			var lit: float = 1.0 if over_duel() else .7
			draw_string(game.font,core + DUEL_AT * k + Vector2(-dw * .5, 0),duel_text,HORIZONTAL_ALIGNMENT_LEFT,-1,int(16*k),Color(tone,lit * h))
	if game.siege_new() and h < .99:
		# Open and never entered: the core says so until the pointer brings up its name.
		var tag: String = words("新 · 核心攻防战","NEW · CORE SIEGE")
		var tw: float = game.font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*k)).x
		draw_string(game.font,core + Vector2(-tw * .5, 112.0*k),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,int(14*k),Color(amber,(.65 + .3 * breathe) * (1.0 - h)))
	for j in range(14):
		var angle := j*TAU/14+clock*.2
		polygon(core+Vector2.from_angle(angle)*60*k,3.6*k,3,angle,Color(1,1,1,.42),true)
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		var phase := fposmod(float(e.phase)+clock/float(e.duration),1.0)
		var distance := lerpf(950,90,phase)*k
		var pos := core+Vector2.from_angle(float(e.angle))*distance+parallax
		# A soft veil keeps the left menu readable, like the web launcher's radial overlay.
		var opacity := .66 if pos.x > offset.x+610*k else .13
		polygon(pos,float(e.size)*k,int(e.sides),clock*float(e.spin),Color(1,1,1,opacity),true)
		if i%3 == 0:
			draw_line(pos,pos+Vector2.from_angle(float(e.angle))*24*k,Color(1,1,1,opacity*.15),1,true)
		if i%5 == 0:
			var shot := fposmod(clock*1.4+float(e.phase),1.0)
			var point := core.lerp(pos,shot)
			draw_line(point,point+(pos-core).normalized()*10*k,Color(1,1,1,opacity*.5),1.3*k,true)
	draw_string(game.font,offset+Vector2(1250,834)*k,"INTERCEPTED  %d" % int(clock*4),HORIZONTAL_ALIGNMENT_LEFT,-1,int(11*k),Color("898989"))
	for i in range(3):
		var pulse := fposmod(clock*.35+i/3.0,1.0)
		draw_arc(core,(80+pulse*250)*k,0,TAU,100,Color(1,1,1,(1-pulse)*.07),1,true)
	draw_usec = Time.get_ticks_usec()-started
