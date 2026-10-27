extends Control
# Chapter select: the ten scales of the campaign on one zoom axis (assets/scale_journey.gdshader).
# Browsing flies the camera through the scales; the panel offers to continue the campaign
# where it stands, or to replay any chapter already reached as a stand-alone challenge
# (standard start + star chart, rewards afterglow, never touches the campaign save).

const BASE := Vector2(1600, 900)
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const RULER_Y := 812.0
const RULER_X0 := 640.0
const RULER_X1 := 1520.0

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
# The actions are hologram nameplates (no fill, no box): amber corner brackets that close in
# and brighten under the cursor, with a faint glow inside and the label sliding a touch.
var holo_hover: Dictionary = {}  # button -> 0..1
var holo_primary: Dictionary = {}  # button -> the main action (brighter, with an arrow)
var overlay: Control  # chapter card and ruler, above the backdrop
var dragging: bool = false
var drag_from: float = 0.0
var drag_view: float = 0.0
var hover_tick: int = -1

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
	var cont: Button = game.button("", func(): continue_campaign(), true)
	var replay: Button = game.button("", func(): replay_chapter())
	var back: Button = game.button(game.words("返回  [Esc]", "Back  [Esc]"), close)
	var fresh: Button = game.button(game.words("开始新战役（覆盖当前进度）", "New campaign (replaces current progress)"), func():
		close()
		game.confirm_new())
	for b in [cont, replay, back, fresh]:
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		holo(b, b == cont)
	buttons = {"continue": cont, "replay": replay, "back": back, "new": fresh}
	resized.connect(arrange)
	arrange()
	if not motion():
		intro = 3.0
	else:
		modulate.a = 0.0

func holo(b: Button, primary: bool) -> void:
	var face := StyleBoxEmpty.new()
	face.content_margin_left = 26
	face.content_margin_right = 34
	for state_name in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(state_name, face)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_color_override("font_color", INK if primary else Color(INK, .72))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", AMBER)
	b.add_theme_color_override("font_disabled_color", Color(INK, .3))
	# The stock hover pour belongs to boxed keys; a nameplate lights itself.
	if b.has_meta("fx"):
		var fx: Node = b.get_meta("fx")
		b.remove_meta("fx")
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
	var a: float = (.55 if primary else .26) + .45 * h
	if b.disabled:
		a *= .4
	# A faint glow inside, from the left, as the cursor arrives.
	if h > .01:
		overlay.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x * (.35 + .65 * h), r.size.y - 4)), Color(AMBER, .07 * h))
	var arm: float = minf(16.0, r.size.y * .4)
	var inset: float = 4.0 * h
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx: float = 1.0 if corner.x <= r.position.x + .5 else -1.0
		var sy: float = 1.0 if corner.y <= r.position.y + .5 else -1.0
		var c: Vector2 = corner + Vector2(sx, sy) * inset
		overlay.draw_line(c, c + Vector2(sx * arm, 0), Color(AMBER, a), 1.6, true)
		overlay.draw_line(c, c + Vector2(0, sy * arm), Color(AMBER, a), 1.6, true)
	# The main action points onward; going back points back.
	var mid_y: float = r.get_center().y
	if primary:
		var x: float = r.end.x - 20.0 + 4.0 * h
		overlay.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, mid_y - 6), Vector2(x + 3, mid_y), Vector2(x - 5, mid_y + 6)]), Color(AMBER, .6 + .4 * h))
	elif b == buttons.get("back"):
		overlay.draw_line(Vector2(r.position.x + 10 - 3 * h, mid_y), Vector2(r.position.x + 18 - 3 * h, mid_y - 5), Color(INK, .5 + .5 * h), 1.4, true)
		overlay.draw_line(Vector2(r.position.x + 10 - 3 * h, mid_y), Vector2(r.position.x + 18 - 3 * h, mid_y + 5), Color(INK, .5 + .5 * h), 1.4, true)

func motion() -> bool:
	return game.get("ui_motion") != false

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func at(p: Vector2) -> Vector2:
	return (size - BASE * k()) * 0.5 + p * k()

func arrange() -> void:
	var s: float = k()
	buttons.continue.position = at(Vector2(96, 620))
	buttons.continue.size = Vector2(430, 52) * s
	buttons.replay.position = at(Vector2(96, 684))
	buttons.replay.size = Vector2(430, 46) * s
	buttons.new.position = at(Vector2(96, 738))
	buttons.new.size = Vector2(430, 40) * s
	buttons.back.position = at(Vector2(96, 790))
	buttons.back.size = Vector2(200, 40) * s
	if material_ != null:
		material_.set_shader_parameter("res", size)

func status(i: int) -> int:
	# 3 cleared, 2 the campaign's current chapter, 1 unlocked (reached), 0 locked.
	if i == campaign_stage:
		return 2
	if all_clear or i < furthest:
		return 3
	if i <= furthest:
		return 1
	return 0

func can_replay(i: int) -> bool:
	return all_clear or i < furthest

func stage_res(i: int) -> Resource:
	return sim.catalog.stages[i]

func go(i: int) -> void:
	opening_flight = false
	var to: int = clampi(i, 0, 9)
	if to != target:
		target = to
		game.audio.ui("ui_click")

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
			if target == campaign_stage or campaign_stage < 0 and target == 0:
				continue_campaign()
			else:
				replay_chapter()
			get_viewport().set_input_as_handled()

func tick_x(i: int) -> float:
	return RULER_X0 + (RULER_X1 - RULER_X0) * i / 9.0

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
			if hover_tick >= 0:
				go(hover_tick)
			else:
				dragging = true
				drag_from = base.x
				drag_view = view
		accept_event()
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
	elif event is InputEventMouseMotion:
		hover_tick = -1
		if absf(base.y - RULER_Y) < 30.0:
			for i in range(10):
				if absf(base.x - tick_x(i)) < 30.0:
					hover_tick = i
		if dragging:
			# Dragging left pulls the next, larger scale in.
			go(int(round(drag_view + (drag_from - base.x) / 160.0)))

func _process(delta: float) -> void:
	clock += delta
	intro += delta
	for b in holo_hover:
		var goal: float = 1.0 if is_instance_valid(b) and b.is_hovered() and not b.disabled else 0.0
		holo_hover[b] = lerpf(float(holo_hover[b]), goal, 1.0 - exp(-(14.0 if goal > 0.0 else 8.0) * delta)) if motion() else goal
		# The label slides a touch with the brackets.
		var face: StyleBox = b.get_theme_stylebox("normal")
		if face is StyleBoxEmpty:
			face.content_margin_left = 26.0 + 8.0 * float(holo_hover[b])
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
	material_.set_shader_parameter("view", view)
	material_.set_shader_parameter("time", clock)
	material_.set_shader_parameter("focus", Vector2(0.2, 0.0))
	var st: int = status(target)
	buttons.continue.visible = target == campaign_stage or (campaign_stage < 0 and target == 0)
	buttons.continue.text = (game.words("继续主线 · 第 %d 波", "Continue campaign · wave %d") % campaign_wave) if campaign_stage >= 0 else game.words("开始战役", "Start campaign")
	buttons.replay.visible = can_replay(target)
	buttons.replay.text = game.words("重玩挑战 · 标准开局 · 刷余辉", "Replay challenge · standard start · earns afterglow")
	buttons.continue.modulate.a = clampf((intro - .5) / .4, 0.0, 1.0)
	buttons.replay.modulate.a = clampf((intro - .6) / .4, 0.0, 1.0)
	if st == 0:
		buttons.replay.visible = false
	buttons.new.visible = target == 0 and campaign_stage >= 0
	buttons.new.modulate.a = clampf((intro - .7) / .4, 0.0, 1.0)
	overlay.queue_redraw()

func draw_overlay() -> void:
	for b in holo_hover:
		if is_instance_valid(b):
			draw_holo(b)
	var s: float = k()
	overlay.draw_set_transform(at(Vector2.ZERO), 0.0, Vector2.ONE * s)
	var font: Font = game.font
	var a: float = clampf(intro / .5, 0.0, 1.0)
	overlay.draw_string(font, Vector2(96, 92), game.words("尺度之旅", "JOURNEY OF SCALES"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(AMBER, .85 * a))
	overlay.draw_string(font, Vector2(96, 116), game.words("滚轮 / 方向键浏览 · 点击刻度直达", "Wheel / arrows to browse · click a mark to fly there"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, .4 * a))
	# The chapter shown nearest the camera: its card fades across as the view travels.
	var shown: int = clampi(int(round(view)), 0, 9)
	var settle: float = 1.0 - clampf(absf(view - shown) * 2.2, 0.0, 1.0)
	var res: Resource = stage_res(shown)
	var st: int = status(shown)
	var card_a: float = a * (.35 + .65 * settle)
	var slide: float = (view - shown) * -40.0
	overlay.draw_string(font, Vector2(92 + slide, 300), "%02d" % (shown + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 110, Color(INK, .14 * card_a))
	overlay.draw_string(font, Vector2(96 + slide, 330), TranslationServer.translate(res.title) if st > 0 else game.words("未知尺度", "Uncharted scale"), HORIZONTAL_ALIGNMENT_LEFT, 520, 46, Color(INK, card_a))
	overlay.draw_string(font, Vector2(98 + slide, 368), TranslationServer.translate(res.subtitle) if st > 0 else "— — —", HORIZONTAL_ALIGNMENT_LEFT, 520, 14, Color(1, 1, 1, .55 * card_a))
	overlay.draw_string(font, Vector2(98 + slide, 404), TranslationServer.translate(res.scale_label), HORIZONTAL_ALIGNMENT_LEFT, 520, 18, Color(AMBER, .9 * card_a))
	var tag: String
	var tag_col: Color = AMBER
	match st:
		3: tag = game.words("已通关 · 可重玩刷余辉", "Cleared · replay for afterglow")
		2: tag = game.words("主线进行中 · 第 %d 波", "Campaign here · wave %d") % campaign_wave
		1: tag = game.words("已抵达", "Reached")
		_:
			tag = game.words("通关上一关后解锁", "Clear the chapter before to unlock")
			tag_col = Color(1, 1, 1, .5)
	var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24
	overlay.draw_rect(Rect2(Vector2(96 + slide, 424), Vector2(tw, 26)), Color(tag_col, .12 * card_a))
	overlay.draw_rect(Rect2(Vector2(96 + slide, 424), Vector2(tw, 26)), Color(tag_col, .6 * card_a), false, 1.0)
	overlay.draw_string(font, Vector2(108 + slide, 442), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(tag_col, card_a))
	if st > 0:
		overlay.draw_multiline_string(font, Vector2(98 + slide, 486), TranslationServer.translate(res.briefing), HORIZONTAL_ALIGNMENT_LEFT, 440, 14, 5, Color(1, 1, 1, .62 * card_a))
	draw_ruler(a)
	overlay.draw_set_transform(Vector2.ZERO)

func draw_ruler(a: float) -> void:
	# The scale ruler: ten marks, the camera's position glides along it.
	var font: Font = game.font
	overlay.draw_line(Vector2(RULER_X0 - 20, RULER_Y), Vector2(RULER_X1 + 20, RULER_Y), Color(1, 1, 1, .18 * a), 1.0)
	var lit_to: float = tick_x(0) + (RULER_X1 - RULER_X0) * furthest / 9.0
	overlay.draw_line(Vector2(RULER_X0, RULER_Y), Vector2(lit_to, RULER_Y), Color(AMBER, .55 * a), 2.0)
	for i in range(10):
		var x: float = tick_x(i)
		var st: int = status(i)
		var col: Color = Color(AMBER, .9 * a) if st >= 2 or st == 3 else (Color(INK, .7 * a) if st == 1 else Color(1, 1, 1, .22 * a))
		var h: float = 14.0 if i == target else 8.0
		if i == hover_tick:
			h += 4.0
		overlay.draw_line(Vector2(x, RULER_Y - h), Vector2(x, RULER_Y + h), col, 2.0 if i == target else 1.4)
		var label: String = "%02d" % (i + 1)
		var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		overlay.draw_string(font, Vector2(x - w * .5, RULER_Y + 34), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col if i == target else Color(col, col.a * .7))
		if i == campaign_stage:
			overlay.draw_circle(Vector2(x, RULER_Y - 26), 3.0, Color(AMBER, a))
	# The camera cursor: a breathing glow that slides between the marks.
	var cx: float = RULER_X0 + (RULER_X1 - RULER_X0) * clampf(view, 0.0, 9.0) / 9.0
	var pulse: float = .5 + .5 * sin(clock * 3.0)
	overlay.draw_circle(Vector2(cx, RULER_Y), 5.0 + pulse * 2.0, Color(AMBER, (.35 + .3 * pulse) * a))
	overlay.draw_circle(Vector2(cx, RULER_Y), 3.0, Color(1, 1, 1, a))
	var scale_text: String = TranslationServer.translate(stage_res(clampi(int(round(view)), 0, 9)).scale_label)
	var sw: float = font.get_string_size(scale_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	overlay.draw_string(font, Vector2(cx - sw * .5, RULER_Y - 40), scale_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, .7 * a))
