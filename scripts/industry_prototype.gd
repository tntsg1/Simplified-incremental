extends Control

signal exit_requested

const Model = preload("res://scripts/industry_prototype_model.gd")
const Field = preload("res://scripts/industry_prototype_field.gd")
const Catalog = preload("res://scripts/catalog.gd")
const INK := Color("ededed")
const DIM := Color("adaba5")
const GOLD := Color("ffc94d")
const RED := Color("ff988d")

var sim := Model.new()
var speed := 1
var stopped := false
var muted := false
var embedded := false
var reduced_effects := false
var campaign_button: Callable
var accumulator := 0.0
var refresh_wait := 0.0
var cash: Label
var production: Label
var region: Label
var status: Label
var health: Label
var bar: ProgressBar
var deploy: Button
var withdraw: Button
var auto: CheckButton
var pause_button: Button
var speed_button: Button
var field: Field
var audio_player := AudioStreamPlayer.new()
var restart: ConfirmationDialog
var exit_dialog: ConfirmationDialog
var item_views: Dictionary = {}


func _ready() -> void:
	if not embedded:
		get_window().title = TranslationServer.translate("天穹防线｜工业前线试玩")
	_build_interface()
	add_child(audio_player)
	audio_player.volume_db = -15.0
	_bind_run()
	_refresh()
	item_views.factory.buy.grab_focus()


func _style(fill: Color, edge: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style


func _label(value: String, font_size: int, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(label: String, action: Callable, primary: bool = false) -> Button:
	if campaign_button.is_valid():
		var native: Button = campaign_button.call(label, action, primary)
		native.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		native.add_theme_font_size_override("font_size", 17)
		return native
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 42.0
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_stylebox_override("normal", _style(Color("20201d") if primary else Color("171717"), Color("a98b47") if primary else Color("3f382a")))
	button.add_theme_stylebox_override("hover", _style(Color("292724"), INK))
	button.add_theme_stylebox_override("pressed", _style(Color("26231c"), GOLD))
	button.add_theme_stylebox_override("disabled", _style(Color("121212"), Color("2b2b2b")))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD))
	button.add_theme_color_override("font_disabled_color", Color("797773"))
	button.pressed.connect(action)
	return button


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("0e0e0e")
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 14)
	margin.add_child(shell)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	shell.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title_box)
	title_box.add_child(_label(TranslationServer.translate("工业前线试玩"), 30))
	title_box.add_child(_label(TranslationServer.translate("天穹防线"), 16, DIM))
	var wallet := VBoxContainer.new()
	wallet.custom_minimum_size.x = 230
	header.add_child(wallet)
	cash = _label("", 29, GOLD)
	production = _label("", 17, DIM)
	wallet.add_child(cash)
	wallet.add_child(production)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(tools)
	speed_button = _button(TranslationServer.translate("速度 ×1"), _cycle_speed)
	speed_button.custom_minimum_size.x = 100
	tools.add_child(speed_button)
	pause_button = _button(TranslationServer.translate("暂停"), _toggle_pause)
	pause_button.custom_minimum_size.x = 82
	tools.add_child(pause_button)
	var sound := _button(TranslationServer.translate("静音"), func():
		muted = not muted
		if muted:
			audio_player.stop())
	sound.custom_minimum_size.x = 72
	sound.toggle_mode = true
	sound.set_pressed_no_signal(muted)
	tools.add_child(sound)
	var reset := _button(TranslationServer.translate("重开"), func(): restart.popup_centered())
	reset.custom_minimum_size.x = 72
	tools.add_child(reset)
	if embedded:
		var back := _button(TranslationServer.translate("主菜单"), _ask_exit)
		back.name = "BackToTitle"
		back.custom_minimum_size.x = 86
		tools.add_child(back)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	shell.add_child(columns)
	var desk := VBoxContainer.new()
	desk.size_flags_horizontal = SIZE_EXPAND_FILL
	desk.add_theme_constant_override("separation", 12)
	columns.add_child(desk)
	var display := PanelContainer.new()
	display.size_flags_vertical = SIZE_EXPAND_FILL
	display.custom_minimum_size.y = 320.0
	display.add_theme_stylebox_override("panel", _style(Color("141414"), Color("3f3625"), 2))
	desk.add_child(display)
	field = Field.new()
	field.reduced_effects = reduced_effects
	display.add_child(field)
	var readout := VBoxContainer.new()
	readout.add_theme_constant_override("separation", 7)
	desk.add_child(readout)
	region = _label("", 26)
	readout.add_child(region)
	status = _label("", 18, DIM)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 53
	readout.add_child(status)
	health = _label("", 15, DIM)
	readout.add_child(health)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	bar.add_theme_stylebox_override("background", _style(Color("33302a"), Color("33302a"), 2))
	bar.add_theme_stylebox_override("fill", _style(GOLD, GOLD, 2))
	readout.add_child(bar)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	readout.add_child(actions)
	deploy = _button("", _deploy, true)
	deploy.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(deploy)
	withdraw = _button(TranslationServer.translate("撤回基地"), func():
		if not stopped:
			sim.retreat()
		_refresh())
	withdraw.custom_minimum_size.x = 130
	actions.add_child(withdraw)
	auto = CheckButton.new()
	auto.text = TranslationServer.translate("自动推进")
	auto.add_theme_font_size_override("font_size", 17)
	auto.toggled.connect(func(checked: bool):
		sim.auto_push = checked
		sim.auto_delay = 2.5
		_refresh())
	actions.add_child(auto)

	var console := VBoxContainer.new()
	console.custom_minimum_size.x = 440
	console.add_theme_constant_override("separation", 10)
	columns.add_child(console)
	console.add_child(_label(TranslationServer.translate("工业"), 22, GOLD))
	_add_item(console, "factory", TranslationServer.translate("军工厂"), true)
	_add_item(console, "center", TranslationServer.translate("轨道制造中心"), true)
	console.add_child(_label(TranslationServer.translate("防线"), 22, GOLD))
	_add_item(console, "volley", TranslationServer.translate("炮台齐射"), false)
	_add_item(console, "armor", TranslationServer.translate("穿甲弹"), false)

	restart = ConfirmationDialog.new()
	restart.title = TranslationServer.translate("重开试玩")
	restart.dialog_text = TranslationServer.translate("重开后，本局的资金、设施和战斗进度会清零。")
	restart.ok_button_text = TranslationServer.translate("重开")
	restart.cancel_button_text = TranslationServer.translate("继续本局")
	restart.confirmed.connect(_restart)
	add_child(restart)
	if embedded:
		exit_dialog = ConfirmationDialog.new()
		exit_dialog.title = TranslationServer.translate("返回主菜单")
		exit_dialog.dialog_text = TranslationServer.translate("本次试玩的资金、设施和战斗进度会清零。")
		exit_dialog.ok_button_text = TranslationServer.translate("返回主菜单")
		exit_dialog.cancel_button_text = TranslationServer.translate("继续试玩")
		exit_dialog.confirmed.connect(func(): exit_requested.emit())
		add_child(exit_dialog)


func _ask_exit() -> void:
	if sim.factories_bought == 0 and sim.volleys == 0 or sim.cleared == Model.REGIONS.size():
		exit_requested.emit()
	else:
		exit_dialog.popup_centered()


func _add_item(console: VBoxContainer, id: String, title: String, batch: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("161616"), Color("302d26"), 3))
	console.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 13 if side in ["left", "right"] else 10)
	card.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	margin.add_child(body)
	var line := HBoxContainer.new()
	body.add_child(line)
	var name := _label(title, 21)
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(name)
	var count := _label("", 20, GOLD)
	line.add_child(count)
	var info := _label("", 15, DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.y = 44.0 if batch else 24.0
	body.add_child(info)
	var row := HBoxContainer.new()
	body.add_child(row)
	var buy := _button("", func(): _buy(id, 1))
	buy.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(buy)
	var rapid: Button
	if batch:
		rapid = _button(TranslationServer.translate("买到整组"), func(): _buy(id, 10 - (_bought(id) % 10)))
		rapid.custom_minimum_size.x = 124.0
		row.add_child(rapid)
	item_views[id] = {"count": count, "info": info, "buy": buy, "batch": rapid}


func _bind_run() -> void:
	field.bind(sim)
	sim.encounter_ended.connect(func(won: bool):
		if sim.result != "withdrew":
			_sound(preload("res://assets/audio/sfx/kill_big_0.ogg") if won else preload("res://assets/audio/failed.ogg"))
		_refresh())


func _process(delta: float) -> void:
	if not stopped and not _dialog_visible():
		accumulator += minf(delta, 0.12) * speed
		while accumulator >= Model.DUEL_STEP:
			sim.step(Model.DUEL_STEP)
			accumulator -= Model.DUEL_STEP
		field.animate(delta)
	refresh_wait -= delta
	if refresh_wait <= 0.0:
		refresh_wait = 0.1
		_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _dialog_visible():
		return
	match event.keycode:
		KEY_ESCAPE: _toggle_pause()
		KEY_F: _cycle_speed()
		_: return
	get_viewport().set_input_as_handled()


func _dialog_visible() -> bool:
	return restart.visible or (is_instance_valid(exit_dialog) and exit_dialog.visible)


func _bought(id: String) -> int:
	return sim.factories_bought if id == "factory" else sim.centers_bought


func _buy(id: String, quantity: int) -> void:
	if stopped:
		return
	var bought := false
	for index in quantity:
		if not sim.buy(id):
			break
		bought = true
	if bought:
		_sound(preload("res://assets/audio/sfx/purchase_0.ogg"))
	_refresh()


func _deploy() -> void:
	if not stopped and sim.advance():
		_sound(preload("res://assets/audio/sfx/ui_click_0.ogg"))
	_refresh()


func _toggle_pause() -> void:
	stopped = not stopped
	_refresh()


func _cycle_speed() -> void:
	speed = 1 if speed == 4 else speed * 2
	_refresh()


func _restart() -> void:
	sim = Model.new()
	stopped = false
	speed = 1
	accumulator = 0.0
	_bind_run()
	_refresh()


func _sound(stream: AudioStream) -> void:
	if muted:
		return
	audio_player.stream = stream
	audio_player.play()


func _update_item(id: String, count: String, info: String, locked: bool, capped: bool = false) -> void:
	var view: Dictionary = item_views[id]
	view.count.text = count
	view.info.text = info
	view.buy.text = TranslationServer.translate("城市外缘通关后解锁") if locked else (TranslationServer.translate("已升满") if capped else "%s · $%s" % [TranslationServer.translate("购入") if id in ["factory", "center"] else TranslationServer.translate("升级"), Catalog.number(sim.price(id))])
	view.buy.disabled = stopped or not sim.can_buy(id)
	if is_instance_valid(view.batch):
		var remaining := 10 - (_bought(id) % 10)
		view.batch.disabled = stopped or not sim.can_buy(id) or sim.money + 0.000001 < sim.price(id) * remaining
		view.batch.tooltip_text = TranslationServer.translate("买 %d 座 · $%s") % [remaining, Catalog.number(sim.price(id) * remaining)]


func _refresh() -> void:
	cash.text = "$%s" % Catalog.number(sim.money)
	var rate := sim.income()
	production.text = TranslationServer.translate("工业收入 +$%s / 秒") % ("%.1f" % rate if rate < 100.0 else Catalog.number(rate))
	speed_button.text = TranslationServer.translate("速度 ×%d") % speed
	pause_button.text = TranslationServer.translate("继续") if stopped else TranslationServer.translate("暂停")
	auto.set_pressed_no_signal(sim.auto_push)
	auto.disabled = stopped or sim.cleared == Model.REGIONS.size()
	var factory_info := TranslationServer.translate("买入 %d 座，自动产出 %.1f 座\n再买 %d 座，军工厂的单座产能 ×2") % [sim.factories_bought, sim.factories_generated, 10 - sim.factories_bought % 10]
	var center_info := TranslationServer.translate("每秒生产 %.2f 座军工厂\n再买 %d 座，轨道制造产能 ×2") % [sim.center_output(), 10 - sim.centers_bought % 10]
	_update_item("factory", TranslationServer.translate("%.1f 座") % sim.factory_count(), factory_info, false)
	_update_item("center", TranslationServer.translate("%d 座") % sim.centers_bought, center_info if sim.cleared > 0 else TranslationServer.translate("制造中心会不断造出新工厂，推高你的收入。"), sim.cleared == 0)
	_update_item("volley", TranslationServer.translate("%d 个目标") % (1 + sim.volleys), TranslationServer.translate("每次开火多拦截一个目标。"), false, sim.volleys >= 3)
	_update_item("armor", "Lv.%d" % sim.piercing, TranslationServer.translate("穿透装甲舰的外壳，增加对装甲舰的伤害。"), sim.cleared == 0, sim.piercing >= 3)
	_show_region()


func _show_region() -> void:
	bar.value = sim.core_hp if sim.active >= 0 else 100.0
	health.text = TranslationServer.translate("核心耐久 %d%%") % roundi(sim.core_hp) if sim.active >= 0 else TranslationServer.translate("基地安全 · 生产持续")
	status.add_theme_color_override("font_color", DIM)
	deploy.disabled = stopped or not sim.can_advance()
	withdraw.visible = sim.active >= 0
	withdraw.disabled = stopped
	if sim.active >= 0:
		region.text = TranslationServer.translate(Model.REGIONS[sim.active])
		status.text = TranslationServer.translate("拦下密集敌群。炮台自动开火，点击敌人可指定优先目标。") if sim.active == 0 else TranslationServer.translate("装甲舰正在接近。穿甲弹能重创它，漏过装甲舰会摧毁核心。")
		deploy.text = TranslationServer.translate("战斗进行中")
	elif sim.cleared == Model.REGIONS.size():
		region.text = TranslationServer.translate("地球轨道已夺回")
		status.text = TranslationServer.translate("用时 %d 秒 · 工业收入 $%s · 战斗奖励 $%s · 撤回基地 %d 次") % [roundi(sim.elapsed), Catalog.number(sim.stats.industrial), Catalog.number(sim.stats.bounties), sim.stats.retreats]
		deploy.text = TranslationServer.translate("试玩完成")
		health.text = TranslationServer.translate("地球轨道安全 · 本局已结束")
	else:
		region.text = TranslationServer.translate("城市基地")
		deploy.text = TranslationServer.translate("挑战") + TranslationServer.translate(Model.REGIONS[sim.cleared])
		match sim.result:
			"city_clear": status.text = TranslationServer.translate("守住了城市外缘，获得 $%s。先造一座轨道制造中心，再出发挑战地球轨道。") % Catalog.number(Model.REWARDS[0])
			"city_fail": status.text = TranslationServer.translate("敌群冲破了防线，已撤回基地。可以升级炮台，让它同时拦截更多目标。")
			"orbit_fail": status.text = TranslationServer.translate("核心被摧毁，已撤回基地。工厂还在生产，可以攒钱强化穿甲弹和炮台后重试。")
			"withdrew": status.text = TranslationServer.translate("已撤回基地，工业继续生产。调整防线后可以再次出发。")
			_:
				status.text = TranslationServer.translate("先买一座军工厂。用同一笔钱扩大生产，或升级炮台后出发。") if sim.factories_bought == 0 else TranslationServer.translate("军工厂已开始生产。现在可以追加投资、升级炮台，或直接出发。")
		if sim.result.ends_with("fail"):
			status.add_theme_color_override("font_color", RED)
		if sim.cleared == 1 and sim.centers_bought > 0 and sim.result == "city_clear":
			status.text = TranslationServer.translate("制造中心正在生产军工厂。可以先买穿甲弹，也可以直接挑战装甲舰。")
		if sim.auto_push and sim.can_advance():
			status.text += TranslationServer.translate(" 自动出发剩余 %d 秒。") % ceili(maxf(0.0, sim.auto_delay))
	if stopped:
		health.text = TranslationServer.translate("已暂停 · 生产与战斗暂停")
