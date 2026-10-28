extends Control
# A choice list that drops from the control it belongs to: the game's own buttons (hover motion,
# click bursts, the pointer frame) inside the game's panel, drawn on the same canvas so the
# cockpit glass covers it. It unfolds out of the control and folds back into it, like a page.
# Esc or a click outside closes it without a change.
signal picked(index: int)

var game: Control
var anchor_rect := Rect2()
var panel: PanelContainer
var box: GridContainer
var closing := false

func setup(owner_game: Control, anchor: Control, labels: Array, current: int) -> void:
	game = owner_game
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_STOP  # the catcher: a click outside closes the list
	position = Vector2.ZERO
	size = get_viewport_rect().size / get_global_transform_with_canvas().get_scale()
	anchor_rect = anchor.get_global_rect()
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", game.panel_style(Color("111111"), Color("454545"), 14))
	add_child(panel)
	# Long lists sit in two columns so they stay close to the control.
	box = GridContainer.new()
	box.columns = 2 if labels.size() > 6 else 1
	box.add_theme_constant_override("h_separation", 6)
	box.add_theme_constant_override("v_separation", 6)
	panel.add_child(box)
	for i in range(labels.size()):
		var b: Button = game.button(str(labels[i]) + ("   ✓" if i == current else ""), func(): choose(i), i == current)
		b.name = "Choice%d" % i
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(b)
	panel.custom_minimum_size.x = anchor_rect.size.x
	panel.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(panel):
		return
	# Below the control when the list fits there, otherwise above it.
	var h: float = panel.size.y
	var below: float = anchor_rect.end.y + 6.0
	var y: float = below if below + h <= size.y - 12.0 else maxf(12.0, anchor_rect.position.y - 6.0 - h)
	var home := Vector2(anchor_rect.position.x, y)
	panel.position = home
	var focus: Button = box.get_child(clampi(current, 0, box.get_child_count() - 1))
	focus.grab_focus()
	if game.ui_motion:
		box.modulate.a = 0.0
		panel.pivot_offset = Vector2.ZERO
		panel.position = anchor_rect.position
		panel.scale = Vector2(1.0, anchor_rect.size.y / maxf(1.0, h))
		var tw := create_tween().set_parallel(true)
		tw.tween_property(panel, "position", home, .32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(panel, "scale", Vector2.ONE, .32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(box, "modulate:a", 1.0, .16).set_delay(.14)

func choose(index: int) -> void:
	if closing:
		return
	close(func(): picked.emit(index))

func close(after: Callable = Callable()) -> void:
	if closing:
		return
	closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	propagate_call("set", ["mouse_filter", Control.MOUSE_FILTER_IGNORE])
	if game.ui_motion and is_instance_valid(panel):
		# Fold back into the control it dropped from.
		var tw := create_tween().set_parallel(true)
		tw.tween_property(box, "modulate:a", 0.0, .08)
		tw.tween_property(panel, "position", anchor_rect.position, .22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(panel, "scale", Vector2(1.0, anchor_rect.size.y / maxf(1.0, panel.size.y)), .22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		tw.tween_property(panel, "modulate:a", 0.0, .1).set_delay(.14)
		tw.chain().tween_callback(func():
			if after.is_valid(): after.call()
			queue_free())
	else:
		if after.is_valid():
			after.call()
		queue_free()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		close()

func _input(event: InputEvent) -> void:
	# Esc closes only the list, never the page under it.
	if not closing and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
