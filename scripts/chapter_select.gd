extends Control
# Chapter select: the ten scales of the campaign on one zoom axis (assets/scale_journey.gdshader).
# Browsing flies the camera through the scales; the panel offers to continue the campaign
# where it stands, or to replay any chapter already reached as a stand-alone challenge
# (standard start + star chart, rewards afterglow, never touches the campaign save).

const BASE := Vector2(1600, 900)
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const RULER_Y := 780.0
const RULER_X0 := 310.0
const RULER_X1 := 1440.0
const CORE_X := 160.0  # Core Siege's mark, set apart before the first scale: a campaign of its own
const SPLIT_X := 256.0  # the upright line between Core Siege and the campaign
const ICON_Y := 34.0   # how far above the line each scale's little emblem sits
const CORE := -1       # `target` when the core is picked

var game: Control
var sim: RefCounted
var backdrop: ColorRect
var material_: ShaderMaterial
var view: float = 0.0       # continuous chapter position the camera shows
var target: int = 0         # chapter the camera is flying to
var velocity: float = 0.0
var clock: float = 0.0
var intro: float = 0.0
var opening_flight: bool = true
var closing: float = -1.0
var furthest: int = 0       # highest chapter unlocked
var campaign_stage: int = -1  # chapter the saved campaign stands in (-1: no campaign)
var campaign_wave: int = 1
var all_clear: bool = false
var buttons: Dictionary = {}
# The actions are bare words (no fill, no box, no brackets): under the cursor an amber bar
# grows at their left, a faint wash runs out behind them and the label slides a touch.
var holo_hover: Dictionary = {}  # button -> 0..1
var holo_primary: Dictionary = {}  # button -> the main action (brighter, with an arrow)
var overlay: Control  # chapter card and ruler, above the backdrop
var dragging: bool = false
var drag_from: float = 0.0
var drag_view: float = 0.0
var hover_tick: int = -2  # the ruler mark under the pointer (CORE for the core), -2 for none

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	game.protocol_ui.ensure_meta()
	var meta = game.protocol_ui.meta
	all_clear = int(meta.victories) > 0
	if not game.saved.is_empty():
		campaign_stage = sim.saved_stage(game.saved)
		campaign_wave = int(game.saved.get("wave", 1))
	furthest = 9 if all_clear else maxi(int(meta.reached), maxi(campaign_stage, 0))
	# The Playtest's "all clear" is its chapter 3: chapters past it stay shut (a playtester
	# could replay chapter 10 after beating the Playtest's last boss).
	furthest = mini(furthest, sim.final_stage())
	target = maxi(campaign_stage, 0)
	# Opening flies the whole journey: from the city out through every scale to the chapter
	# you are on (the critically damped flight below races through the ones in between).
	view = 0.0 if game.get("ui_motion") != false else float(target)
	backdrop = ColorRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material_ = ShaderMaterial.new()
	material_.shader = preload("res://assets/scale_journey.gdshader")
	backdrop.material = material_
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(backdrop, 0)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(draw_overlay)
	var cont: Button = game.button("", func():
		if target == CORE: enter_core()
		else: continue_campaign(), true)
	var replay: Button = game.button("", func(): replay_chapter())
	var back: Button = game.button(game.words("返回   Esc", "Back   Esc"), close)
	var duel: Button = game.button(game.words("双人对战", "Duel"), func():
		if not game.siege_open():
			enter_core()  # says why it is shut
			return
		queue_free()
		game.start_duel())
	var fresh: Button = game.button(game.words("开始新战役（覆盖当前进度）", "New campaign (replaces current progress)"), func():
		close()
		game.confirm_new())
	for b in [cont, replay, back, fresh, duel]:
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		holo(b, b == cont)
	buttons = {"continue": cont, "replay": replay, "back": back, "new": fresh, "duel": duel}
	resized.connect(arrange)
	arrange()
	if not motion():
		intro = 3.0
	else:
		modulate.a = 0.0

func holo(b: Button, primary: bool) -> void:
	var face := StyleBoxEmpty.new()
	face.content_margin_left = 22
	face.content_margin_right = 34
	for state_name in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(state_name, face)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 22 if primary else 16)
	b.add_theme_color_override("font_color", INK if primary else Color(INK, .62))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", AMBER)
	b.add_theme_color_override("font_disabled_color", Color(INK, .3))
	# The stock hover pour belongs to boxed keys; a nameplate lights itself.
	if b.has_meta("fx"):
		var fx: Node = b.get_meta("fx")
		b.remove_meta("fx")
		b.set_meta("frame", true)  # the arrow still frames it
		if fx.buffer != null:
			fx.buffer.queue_free()
		fx.queue_free()
	holo_hover[b] = 0.0
	holo_primary[b] = primary

func draw_holo(b: Button) -> void:
	if not b.visible:
		return
	var h: float = float(holo_hover.get(b, 0.0))
	var primary: bool = bool(holo_primary.get(b, false))
	var r := Rect2(b.position, b.size)
	var a: float = (.85 if primary else .3) + .15 * h
	if b.disabled:
		a *= .4
	var mid_y: float = r.get_center().y
	# A faint wash running out from the left as the cursor arrives.
	if h > .01:
		var wash: float = r.size.x * (.25 + .75 * h)
		overlay.draw_rect(Rect2(r.position + Vector2(0, 4), Vector2(wash, r.size.y - 8)), Color(AMBER, .06 * h))
	# The amber bar at the left: the main action always carries one; the others grow it under the cursor.
	var bar: float = (r.size.y - 14.0) * (.55 + .45 * h if primary else h)
	if bar > .5:
		overlay.draw_rect(Rect2(Vector2(r.position.x, mid_y - bar * .5), Vector2(3.0 * k(), bar)), Color(AMBER, a))
	# The main action points onward, right after its words; going back points back.
	if primary:
		var font: Font = b.get_theme_font("font")
		var words_w: float = font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		var x: float = r.position.x + b.get_theme_stylebox("normal").content_margin_left + words_w + 18.0 * k() + 6.0 * h * k()
		overlay.draw_line(Vector2(x - 12.0 * k(), mid_y), Vector2(x, mid_y), Color(AMBER, a), 2.0, true)
		overlay.draw_colored_polygon(PackedVector2Array([Vector2(x - 4 * k(), mid_y - 6 * k()), Vector2(x + 4 * k(), mid_y), Vector2(x - 4 * k(), mid_y + 6 * k())]), Color(AMBER, a))

func motion() -> bool:
	return game.get("ui_motion") != false

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func arrange() -> void:
	var s: float = k()
	buttons.continue.position = at(Vector2(96, 560))
	buttons.continue.size = Vector2(470, 56) * s
	buttons.replay.position = at(Vector2(96, 620))
	buttons.replay.size = Vector2(470, 42) * s
	buttons.new.position = at(Vector2(96, 664))
	buttons.new.size = Vector2(470, 38) * s
	buttons.duel.position = at(Vector2(96, 620))
	buttons.duel.size = Vector2(470, 42) * s
	buttons.back.position = at(Vector2(1330, 64))
	buttons.back.size = Vector2(180, 40) * s
	if material_ != null:
		material_.set_shader_parameter("res", size)

func status(i: int) -> int:
	# 3 cleared, 2 the campaign's current chapter, 1 unlocked (reached), 0 locked.
	if i > sim.final_stage():
		return 0
	if i == campaign_stage:
		return 2
	if all_clear or i < furthest:
		return 3
	if i <= furthest:
		return 1
	return 0

func can_replay(i: int) -> bool:
	return i <= sim.final_stage() and (all_clear or i < furthest)

func stage_res(i: int) -> Resource:
	return sim.catalog.stages[i]

func go(i: int) -> void:
	opening_flight = false
	var to: int = clampi(i, CORE, 9)
	if to != target:
		target = to
		game.audio.ui("ui_click")

func enter_core() -> void:
	# Core Siege: the journey dives back into the core it started from.
	if not game.siege_open():
		game.play_tone("deny")
		game.show_notice(game.words("通关第 2 章后开放", "Opens once chapter 2 is cleared"))
		return
	fly_out()
	game.start_siege()

func siege_best() -> String:
	var meta = game.protocol_ui.meta
	if not game.siege_open():
		return game.words("通关第 2 章后开放", "Opens once chapter 2 is cleared")
	if int(meta.siege_wave) >= 11:
		return game.words("已通关 · 最快 %d:%02d", "Cleared · best %d:%02d") % [int(meta.siege_time) / 60, int(meta.siege_time) % 60]
	if int(meta.siege_wave) > 0:
		return game.words("最远第 %d 波", "Best: wave %d") % int(meta.siege_wave)
	return game.words("尚无纪录", "No run yet")

func continue_campaign() -> void:
	if campaign_stage < 0:
		game.start_game()
	else:
		game.continue_game()
	fly_out()

func replay_chapter() -> void:
	if not can_replay(target):
		game.play_tone("deny")
		return
	var chapter: int = target
	fly_out()
	game.start_challenge(chapter)

func fly_out() -> void:
	# Into the battle: the journey swells past the camera and dissolves as the battle
	# pulls back out of the defense core behind it.
	if not motion():
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in buttons.values():
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size * .5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE * 1.5, .55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, .45).set_delay(.08)
	tw.chain().tween_callback(queue_free)

func close() -> void:
	# Back to the title: it is already underneath; the journey fades off it.
	game.audio.ui("ui_close")
	if is_instance_valid(game.title_screen):
		game.title_screen.show()
		if motion():
			# The title gathers back out of its core as the journey fades off it.
			game.title_screen.settle_back()
	if closing < 0.0:
		closing = 0.0

func _input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_RIGHT, KEY_D, KEY_DOWN]:
			go(target + 1)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_LEFT, KEY_A, KEY_UP]:
			go(target - 1)
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if target == CORE:
				enter_core()
			elif target == campaign_stage or campaign_stage < 0 and target == 0:
				continue_campaign()
			else:
				replay_chapter()
			get_viewport().set_input_as_handled()

func tick_x(i: int) -> float:
	if i == CORE:
		return CORE_X
	return RULER_X0 + (RULER_X1 - RULER_X0) * i / 9.0

func view_x(v: float) -> float:
	# Where the camera stands on the ruler: between the core and the first scale it crosses the gap.
	if v < 0.0:
		return lerpf(RULER_X0, CORE_X, clampf(-v, 0.0, 1.0))
	return RULER_X0 + (RULER_X1 - RULER_X0) * clampf(v, 0.0, 9.0) / 9.0

func _gui_input(event: InputEvent) -> void:
	if closing >= 0.0:
		return
	var base: Vector2 = Vector2.ZERO
	if event is InputEventMouse:
		base = (event.position - (size - BASE * k()) * 0.5) / k()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			go(target + 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			go(target - 1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if hover_tick >= CORE:
				go(hover_tick)
			else:
				dragging = true
				drag_from = base.x
				drag_view = view
		accept_event()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
	elif event is InputEventMouseMotion:
		hover_tick = -2
		if base.y > RULER_Y - ICON_Y - 30.0 and base.y < RULER_Y + 40.0:
			for i in range(CORE, 10):
				if absf(base.x - tick_x(i)) < 40.0:
					hover_tick = i
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover_tick >= CORE else Control.CURSOR_ARROW
		if dragging:
			# Dragging left pulls the next, larger scale in.
			go(int(round(drag_view + (drag_from - base.x) / 160.0)))

func _process(delta: float) -> void:
	clock += delta
	intro += delta
	for b in holo_hover:
		var goal: float = 1.0 if is_instance_valid(b) and b.is_hovered() and not b.disabled else 0.0
		holo_hover[b] = lerpf(float(holo_hover[b]), goal, 1.0 - exp(-(14.0 if goal > 0.0 else 8.0) * delta)) if motion() else goal
		# The label slides a touch with the bar.
		var face: StyleBox = b.get_theme_stylebox("normal")
		if face is StyleBoxEmpty:
			face.content_margin_left = 22.0 + 8.0 * float(holo_hover[b])
	if closing >= 0.0:
		closing += delta
		modulate.a = clampf(1.0 - closing / .3, 0.0, 1.0)
		if closing > .3:
			queue_free()
	elif motion() and modulate.a < 1.0 and scale.x <= 1.0:
		modulate.a = clampf(intro / .6, 0.0, 1.0)
	# A critically damped flight toward the target chapter: long jumps race through the
	# scales in between, every stop settles softly.
	# The opening flight is slower, so the trip out through the scales reads as a journey;
	# browsing afterwards keeps the quick, settled flight.
	if opening_flight and (absf(float(target) - view) < .05 or intro > 3.0):
		opening_flight = false
	var stiffness: float = 7.0 if opening_flight else 26.0
	var accel: float = (float(target) - view) * stiffness - velocity * 2.0 * sqrt(stiffness)
	velocity += accel * delta
	view += velocity * delta
	if not motion():
		view = float(target)
		velocity = 0.0
	# The core sits before the first scale: the backdrop holds on the city and darkens under it.
	var core_amt: float = clampf(-view, 0.0, 1.0)
	material_.set_shader_parameter("view", maxf(view, 0.0))
	material_.set_shader_parameter("time", clock)
	material_.set_shader_parameter("focus", Vector2(0.2, 0.0))
	var st: int = status(target)
	var on_core: bool = target == CORE
	buttons.continue.visible = on_core or target == campaign_stage or (campaign_stage < 0 and target == 0)
	if on_core:
		buttons.continue.text = game.words("进入核心", "Enter the core")
		buttons.continue.disabled = not game.siege_open()
	else:
		buttons.continue.text = (game.words("继续主线 · 第 %d 波", "Continue campaign · wave %d") % campaign_wave) if campaign_stage >= 0 else game.words("开始战役", "Start campaign")
		buttons.continue.disabled = false
	buttons.replay.visible = not on_core and can_replay(target)
	buttons.duel.visible = on_core  # TODO 397: the Playtest has the duel too
	buttons.duel.disabled = not game.siege_open()
	buttons.duel.modulate.a = clampf((intro - .6) / .4, 0.0, 1.0)
	buttons.replay.text = game.words("重玩这一章 · 标准开局 · 可重复获取余晖", "Replay this chapter · standard start · earns afterglow")
	buttons.continue.modulate.a = clampf((intro - .5) / .4, 0.0, 1.0)
	buttons.replay.modulate.a = clampf((intro - .6) / .4, 0.0, 1.0)
	if st == 0:
		buttons.replay.visible = false
	buttons.new.visible = target == 0 and campaign_stage >= 0
	buttons.new.modulate.a = clampf((intro - .7) / .4, 0.0, 1.0)
	overlay.queue_redraw()

func draw_overlay() -> void:
	# On the core the scales fall away into the dark (the backdrop's shader sets its own colour,
	# so it is veiled from above rather than modulated).
	var veil: float = clampf(-view, 0.0, 1.0)
	if veil > .01:
		overlay.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.02, .9 * veil))
	for b in holo_hover:
		if is_instance_valid(b):
			draw_holo(b)
	var s: float = k()
	overlay.draw_set_transform(at(Vector2.ZERO), 0.0, Vector2.ONE * s)
	var font: Font = game.font
	var a: float = clampf(intro / .5, 0.0, 1.0)
	draw_core_art(a * clampf(-view, 0.0, 1.0))
	var core_amt: float = clampf(-view, 0.0, 1.0)
	overlay.draw_string(font, Vector2(96, 86), game.words("尺 度 之 旅", "J O U R N E Y   O F   S C A L E S"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(AMBER, .9 * a * (1.0 - core_amt)))
	overlay.draw_string(font, Vector2(96, 86), game.words("核 心 攻 防 战", "C O R E   S I E G E"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(AMBER, .9 * a * core_amt))
	overlay.draw_string(font, Vector2(96, 112), game.words("滚轮 / 方向键切换 · 点击标尺跳转 · 回车进入", "Wheel / arrows to browse · click the ruler to fly · Enter to go"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, .45 * a))
	# The mark shown nearest the camera: its card fades across as the view travels.
	var shown: int = clampi(int(round(view)), CORE, 9)
	var settle: float = 1.0 - clampf(absf(view - shown) * 2.2, 0.0, 1.0)
	var card_a: float = a * (.35 + .65 * settle)
	var slide: float = (view - shown) * -40.0
	var title: String
	var subtitle: String
	var scale_line: String
	var tag: String
	var tag_col: Color = AMBER
	var briefing: String = ""
	var index: String
	if shown == CORE:
		index = game.words("独立战役 · 与主线进度互不影响", "SIDE CAMPAIGN · APART FROM THE MAIN CAMPAIGN")
		title = game.words("核心攻防战", "Core Siege")
		subtitle = "CORE SIEGE / THE CORE ALONE"
		scale_line = game.words("只有核心 · 方向键组装武器", "The core alone · arrow keys build its weapons")
		tag = siege_best()
		if not game.siege_open():
			tag_col = Color(1, 1, 1, .5)
		briefing = game.words("没有炮台，只剩防御核心。按方向键输入箭头串，把零件一件件装上核心，组成武器迎击来袭的天体，守住十波和敌方核心。", "No turrets, only the defense core. Key in arrow strings to fit its parts one by one, build weapons against the incoming bodies, and hold ten waves and the enemy core.")
	else:
		var res: Resource = stage_res(shown)
		var st: int = status(shown)
		index = "%02d  /  10" % (shown + 1)
		title = TranslationServer.translate(res.title) if st > 0 else game.words("未知尺度", "Uncharted scale")
		subtitle = TranslationServer.translate(res.subtitle) if st > 0 else "— — —"
		scale_line = TranslationServer.translate(res.scale_label)
		match st:
			3: tag = game.words("已通关 · 可重玩刷余晖", "Cleared · replay for afterglow")
			2: tag = game.words("主线战斗进行中 · 第 %d 波", "Campaign here · wave %d") % campaign_wave
			1: tag = game.words("已抵达", "Reached")
			_:
				tag = game.words("完整版开放", "In the full game") if shown > sim.final_stage() else game.words("通关前一章后解锁", "Clear the chapter before to unlock")
				tag_col = Color(1, 1, 1, .5)
		if st > 0:
			briefing = TranslationServer.translate(res.briefing)
	overlay.draw_string(font, Vector2(98 + slide, 236), index, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(AMBER, .85 * card_a))
	overlay.draw_string(font, Vector2(94 + slide, 300), title, HORIZONTAL_ALIGNMENT_LEFT, 560, 54, Color(INK, card_a))
	overlay.draw_string(font, Vector2(98 + slide, 334), subtitle, HORIZONTAL_ALIGNMENT_LEFT, 520, 13, Color(1, 1, 1, .5 * card_a))
	overlay.draw_string(font, Vector2(98 + slide, 372), scale_line, HORIZONTAL_ALIGNMENT_LEFT, 520, 19, Color(AMBER, .9 * card_a))
	# Status: a dot and its words, no box.
	overlay.draw_circle(Vector2(103 + slide, 399), 3.5, Color(tag_col, card_a))
	overlay.draw_string(font, Vector2(116 + slide, 404), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(tag_col, card_a))
	if briefing != "":
		overlay.draw_multiline_string(font, Vector2(98 + slide, 448), briefing, HORIZONTAL_ALIGNMENT_LEFT, 470, 15, 5, Color(1, 1, 1, .62 * card_a))
	draw_ruler(a)
	overlay.draw_set_transform(Vector2.ZERO)

func scene_centre() -> Vector2:
	# The backdrop's scene centre (its `focus`), in the 1600x900 frame.
	return Vector2(800.0 + .2 * 900.0, 450.0)

func hexagon(c: Vector2, r: float, turn: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(6):
		points.append(c + Vector2.from_angle(turn + TAU * i / 6.0) * r)
	return points

func draw_core_art(a: float) -> void:
	# The defense core the journey starts from: nested turning hexagons, a ring of guard
	# triangles, a slow pulse going out. It swells in as the camera reaches the core.
	if a <= .01:
		return
	var c: Vector2 = scene_centre()
	var grow: float = .7 + .3 * a
	var lit: bool = game.siege_open()
	var tone: Color = AMBER if lit else INK
	for i in range(3):
		var pulse: float = fposmod(clock * .3 + i / 3.0, 1.0)
		overlay.draw_arc(c, (120.0 + pulse * 260.0) * grow, 0.0, TAU, 96, Color(tone, (1.0 - pulse) * .12 * a), 1.5, true)
	overlay.draw_arc(c, 230.0 * grow, 0.0, TAU, 128, Color(1, 1, 1, .08 * a), 1.0, true)
	overlay.draw_arc(c, 150.0 * grow, 0.0, TAU, 96, Color(1, 1, 1, .12 * a), 1.0, true)
	for j in range(4):
		var ring: PackedVector2Array = hexagon(c, (40.0 + j * 26.0) * grow, clock * (.3 if j % 2 == 0 else -.25))
		ring.append(ring[0])
		overlay.draw_polyline(ring, Color(tone, (.5 - j * .08) * a), 2.0 if j == 0 else 1.4, true)
	overlay.draw_colored_polygon(hexagon(c, 30.0 * grow, 0.0), Color(tone, .9 * a))
	overlay.draw_colored_polygon(hexagon(c, 14.0 * grow, 0.0), Color(1, 1, 1, a))
	for j in range(14):
		var angle: float = j * TAU / 14.0 + clock * .2
		var p: Vector2 = c + Vector2.from_angle(angle) * 190.0 * grow
		var tri := PackedVector2Array([p + Vector2.from_angle(angle) * 9.0, p + Vector2.from_angle(angle + 2.4) * 9.0, p + Vector2.from_angle(angle - 2.4) * 9.0])
		overlay.draw_colored_polygon(tri, Color(1, 1, 1, .5 * a))

func draw_icon(i: int, c: Vector2, r: float, col: Color) -> void:
	# A small emblem for each scale, drawn from lines: what that chapter looks like from far off.
	var w: float = maxf(1.2, r * .12)
	match i:
		CORE:
			overlay.draw_colored_polygon(hexagon(c, r * .62, 0.0), col)
			var ring: PackedVector2Array = hexagon(c, r, clock * .4)
			ring.append(ring[0])
			overlay.draw_polyline(ring, col, w, true)
		0:  # the city: a skyline
			var heights := [.5, .9, .65, 1.0, .4]
			for j in range(5):
				var x: float = c.x - r + j * r * .5
				overlay.draw_rect(Rect2(Vector2(x, c.y + r * .7 - r * 1.4 * heights[j]), Vector2(r * .34, r * 1.4 * heights[j])), col)
		1:  # the earth and its moon
			overlay.draw_circle(c, r * .62, col, false, w, true)
			overlay.draw_arc(c, r * .62, PI * .15, PI * .85, 12, col, w * 1.8, true)
			overlay.draw_circle(c + Vector2(r * .95, -r * .55), r * .16, col)
		2:  # the inner planets round the sun
			overlay.draw_circle(c, r * .26, col)
			overlay.draw_arc(c, r * .62, 0.0, TAU, 28, col, w, true)
			overlay.draw_circle(c + Vector2.from_angle(clock * .8) * r * .62, r * .13, col)
		3:  # the outer planets, wider orbits
			overlay.draw_circle(c, r * .2, col)
			overlay.draw_arc(c, r * .5, 0.0, TAU, 24, Color(col, col.a * .7), w, true)
			overlay.draw_arc(c, r * .95, 0.0, TAU, 32, col, w, true)
			overlay.draw_circle(c + Vector2.from_angle(clock * .4 + 2.0) * r * .95, r * .15, col)
		4:  # the Oort cloud: a shell of dust
			overlay.draw_circle(c, r * .16, col)
			for j in range(14):
				overlay.draw_circle(c + Vector2.from_angle(j * TAU / 14.0 + clock * .1) * r * (.8 + .15 * sin(j * 2.3)), r * .07, col)
		5:  # the stellar neighbourhood: a few stars, joined
			var stars := [Vector2(-.7, .3), Vector2(-.15, -.6), Vector2(.5, -.2), Vector2(.8, .55), Vector2(.05, .7)]
			for j in range(stars.size() - 1):
				overlay.draw_line(c + stars[j] * r, c + stars[j + 1] * r, Color(col, col.a * .5), w * .8, true)
			for p in stars:
				overlay.draw_circle(c + p * r, r * .13, col)
		6:  # the galaxy: two arms round a bright centre
			overlay.draw_circle(c, r * .2, col)
			for arm in range(2):
				var pts := PackedVector2Array()
				for j in range(12):
					var t: float = j / 11.0
					pts.append(c + Vector2.from_angle(arm * PI + t * 3.6 + clock * .15) * r * (.22 + .8 * t) * Vector2(1.0, .6))
				overlay.draw_polyline(pts, col, w, true)
		7:  # the supercluster: galaxies strung along a filament
			var knots := [Vector2(-.9, .4), Vector2(-.45, .05), Vector2(-.05, .25), Vector2(.35, -.2), Vector2(.85, -.45)]
			for j in range(knots.size() - 1):
				overlay.draw_line(c + knots[j] * r, c + knots[j + 1] * r, Color(col, col.a * .45), w, true)
			for j in range(knots.size()):
				overlay.draw_circle(c + knots[j] * r, r * (.12 + .06 * (j % 2)), col)
		8:  # the observable universe: a sphere full of web
			overlay.draw_circle(c, r * .9, col, false, w, true)
			overlay.draw_line(c + Vector2(-.6, -.3) * r, c + Vector2(.2, .1) * r, Color(col, col.a * .6), w * .8, true)
			overlay.draw_line(c + Vector2(.2, .1) * r, c + Vector2(.5, -.5) * r, Color(col, col.a * .6), w * .8, true)
			overlay.draw_line(c + Vector2(.2, .1) * r, c + Vector2(-.1, .65) * r, Color(col, col.a * .6), w * .8, true)
			overlay.draw_circle(c + Vector2(.2, .1) * r, r * .12, col)
		9:  # the brane: two sheets, rippling
			for sheet in [-.32, .32]:
				var pts := PackedVector2Array()
				for j in range(13):
					var t: float = j / 12.0
					pts.append(c + Vector2((t - .5) * 2.0 * r, sheet * r + sin(t * TAU + clock * 1.5 + sheet * 4.0) * r * .16))
				overlay.draw_polyline(pts, col, w, true)

func fit_px(text: String, px: int) -> int:
	# The core's words stay on their side of the split line, shrinking a size at a time if a language runs long.
	var room: float = (SPLIT_X - CORE_X - 8.0) * 2.0
	while px > 9 and game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	return px

func draw_ruler(a: float) -> void:
	# The scale ruler, from the core out to the brane: every scale's emblem above its mark,
	# the one in view large, the camera's position gliding along it.
	var font: Font = game.font
	overlay.draw_line(Vector2(RULER_X0 - 24, RULER_Y), Vector2(RULER_X1 + 24, RULER_Y), Color(1, 1, 1, .22 * a), 2.0)
	var lit_to: float = tick_x(furthest)
	overlay.draw_line(Vector2(RULER_X0, RULER_Y), Vector2(lit_to, RULER_Y), Color(AMBER, .65 * a), 3.0)
	# Core Siege stands apart: no line runs to it, an upright mark splits it from the campaign,
	# and each side is named under its numbers.
	var open: bool = game.siege_open()
	overlay.draw_line(Vector2(SPLIT_X, RULER_Y - 64.0), Vector2(SPLIT_X, RULER_Y + 62.0), Color(1, 1, 1, .2 * a), 1.0)
	var side_name: String = game.words("独立战役", "SIDE CAMPAIGN")
	var main_name: String = game.words("主线战役 · 第 1–10 章", "MAIN CAMPAIGN · CHAPTERS 1–10")
	var side_px: int = fit_px(side_name, 12)
	var side_w: float = font.get_string_size(side_name, HORIZONTAL_ALIGNMENT_LEFT, -1, side_px).x
	var main_w: float = font.get_string_size(main_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	overlay.draw_string(font, Vector2(CORE_X - side_w * .5, RULER_Y + 60.0), side_name, HORIZONTAL_ALIGNMENT_LEFT, -1, side_px, Color(AMBER, (.7 if open else .3) * a))
	overlay.draw_string(font, Vector2((RULER_X0 + RULER_X1) * .5 - main_w * .5, RULER_Y + 60.0), main_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, .45 * a))
	var focus_at: float = clampf(view, float(CORE), 9.0)
	for i in range(CORE, 10):
		var tx: float = tick_x(i)
		var lit: bool = (open if i == CORE else status(i) > 0)
		var near: float = 1.0 - clampf(absf(focus_at - i), 0.0, 1.0)
		var hover: float = 1.0 if i == hover_tick else 0.0
		var col: Color
		if i == CORE:
			col = Color(AMBER, (.95 if open else .3) * a)
		elif status(i) >= 2 or status(i) == 3:
			col = Color(AMBER, .9 * a)
		elif lit:
			col = Color(INK, .8 * a)
		else:
			col = Color(1, 1, 1, .25 * a)
		var big: float = 1.0 + .9 * near + .2 * hover
		var h: float = 6.0 + 6.0 * near + 3.0 * hover
		overlay.draw_line(Vector2(tx, RULER_Y - h), Vector2(tx, RULER_Y + h), col, 2.0)
		if near > .05:
			overlay.draw_arc(Vector2(tx, RULER_Y - ICON_Y - 4.0 * near), 24.0 * big, 0.0, TAU, 48, Color(AMBER, .3 * near * a), 1.2, true)
		draw_icon(i, Vector2(tx, RULER_Y - ICON_Y - 4.0 * near), 13.0 * big, col)
		var label: String = game.words("核心攻防战", "CORE SIEGE") if i == CORE else "%02d" % (i + 1)
		var size_px: int = 15 if near > .5 else 13
		if i == CORE:
			size_px = fit_px(label, size_px)
		var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		overlay.draw_string(font, Vector2(tx - w * .5, RULER_Y + 32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(col, maxf(col.a * (.7 + .3 * near), .3 * a)))
		if i == CORE and game.siege_new():
			# Open and never entered: a small "new" over the core's emblem.
			var pulse_new: float = .75 + .25 * sin(clock * 3.0)
			var new_text: String = game.words("新", "NEW")
			var new_w: float = font.get_string_size(new_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			overlay.draw_string(font, Vector2(tx - new_w * .5, RULER_Y - ICON_Y - 4.0 * near - 28.0 * big), new_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(AMBER, pulse_new * a))
		if i >= 0 and i == campaign_stage:
			# Where the campaign stands: a small amber pip under the number.
			overlay.draw_circle(Vector2(tx, RULER_Y + 44), 3.0, Color(AMBER, a))
	# The camera cursor: a breathing glow that slides between the marks.
	var cx: float = view_x(view)
	var pulse: float = .5 + .5 * sin(clock * 3.0)
	overlay.draw_circle(Vector2(cx, RULER_Y), 6.0 + pulse * 2.0, Color(AMBER, (.35 + .3 * pulse) * a))
	overlay.draw_circle(Vector2(cx, RULER_Y), 3.5, Color(1, 1, 1, a))
