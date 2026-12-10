extends Control
# The feedback page (TODO 491): a kind, the words, what goes with them (the picture from just before, which can be
# left out; the log; in an expedition the run's save), send. Black, white words, gold marks, no frames (the
# Skyguard UI rule). Esc or F8 closes it, Ctrl+Enter sends. Built by FeedbackHub, which pauses the game under it.
const INK := Color("ededed")
const DIM := Color("8a8a8a")
const GOLD := Color("ffc94d")
const W := 760.0

var hub = null
var shot: Image = null
var mode := ""
var has_save := false
var kind := "bug"
var with_shot := true
var with_save := true
var busy := false
var result := ""                      # "" | sent | saved (tests read it)
var font: Font
var text_in: TextEdit
var count_l: Label
var note_l: Label
var send_b: Button
var close_b: Button
var shot_b: Button
var save_b: Button
var kind_b := {}
var write_box: VBoxContainer
var mine_view: VBoxContainer
var mine_list: VBoxContainer
var mine_note: Label
var tab_b := {}
var mine_loaded := false              # tests: the list has been filled from the server's answer

func setup(h, img: Image, m: String, save_there: bool) -> void:
	hub = h
	shot = img
	mode = m
	has_save = save_there
	with_shot = img != null and not img.is_empty()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC"])
	font = sf
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, .95)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(W, 0)
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	col.add_child(label("反馈", 34, INK))
	col.add_child(label("遇到问题或有想法，写在这里，直接发给开发者。游戏已暂停。", 14, DIM))
	# two pages: write one, or see what became of those sent before
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	for tk in [["write", "写反馈"], ["mine", "我的反馈"]]:
		var key: String = str(tk[0])
		var tb := flat(str(tk[1]), func(): show_tab(key))
		tb.custom_minimum_size = Vector2(150, 40)
		tabs.add_child(tb)
		tab_b[key] = tb
	hub.badge(tab_b.mine)
	write_box = VBoxContainer.new()
	write_box.add_theme_constant_override("separation", 14)
	col.add_child(write_box)
	mine_view = VBoxContainer.new()
	mine_view.add_theme_constant_override("separation", 10)
	mine_view.visible = false
	col.add_child(mine_view)
	mine_note = label("", 14, DIM)
	mine_view.add_child(mine_note)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(W, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mine_view.add_child(sc)
	mine_list = VBoxContainer.new()
	mine_list.add_theme_constant_override("separation", 10)
	mine_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(mine_list)
	col = write_box
	# the kind
	var kinds := HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 6)
	col.add_child(kinds)
	for k in hub.KINDS:
		var b := flat(str(k[1]), func(): pick(str(k[0])))
		b.custom_minimum_size = Vector2(96, 38)
		kinds.add_child(b)
		kind_b[str(k[0])] = b
	pick(kind)
	# the words
	text_in = TextEdit.new()
	text_in.custom_minimum_size = Vector2(W, 190)
	text_in.placeholder_text = "说说你遇到了什么，在哪里，怎么出现的；或者你希望它变成什么样。"
	text_in.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_in.add_theme_font_override("font", font)
	text_in.add_theme_font_size_override("font_size", 16)
	text_in.add_theme_color_override("font_color", INK)
	text_in.add_theme_color_override("font_placeholder_color", Color(DIM, .7))
	text_in.add_theme_color_override("caret_color", GOLD)
	for st in ["normal", "focus", "read_only"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, .05 if st != "focus" else .075)
		s.set_content_margin_all(12)
		text_in.add_theme_stylebox_override(st, s)
	text_in.text_changed.connect(typed)
	col.add_child(text_in)
	count_l = label("0 / %d" % hub.MAX_TEXT, 12, DIM)
	count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(count_l)
	# what goes with it
	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 16)
	col.add_child(extras)
	if shot != null and not shot.is_empty():
		var thumb := TextureRect.new()
		var small := shot.duplicate() as Image
		if small.is_compressed():
			small.decompress()
		small.resize(224, int(224.0 * small.get_height() / maxf(1.0, small.get_width())), Image.INTERPOLATE_BILINEAR)
		thumb.texture = ImageTexture.create_from_image(small)
		thumb.custom_minimum_size = Vector2(224, 126)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		extras.add_child(thumb)
	var opts := VBoxContainer.new()
	opts.add_theme_constant_override("separation", 6)
	extras.add_child(opts)
	if shot != null and not shot.is_empty():
		shot_b = flat("", func():
			with_shot = not with_shot
			show_opts())
		opts.add_child(shot_b)
	if has_save:
		save_b = flat("", func():
			with_save = not with_save
			show_opts())
		opts.add_child(save_b)
	opts.add_child(label("一起发送：最近 200 行日志、游戏版本、系统与显卡信息、当前模式。", 12, DIM))
	show_opts()
	# send
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	send_b = flat("发送  [Ctrl+Enter]", send, true)
	send_b.custom_minimum_size = Vector2(220, 46)
	row.add_child(send_b)
	close_b = flat("取消  [Esc]", close)
	close_b.custom_minimum_size = Vector2(160, 46)
	row.add_child(close_b)
	note_l = label("", 14, DIM)
	note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_l.custom_minimum_size = Vector2(W, 0)
	col.add_child(note_l)
	show_tab("write")
	text_in.grab_focus.call_deferred()

func label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func flat(t: String, cb: Callable, main := false) -> Button:
	# a filled button, never a frame; the main one gold
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 15)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		var a: float = {"normal": .06, "hover": .12, "pressed": .16, "disabled": .03, "focus": .06}[st]
		s.bg_color = Color(GOLD, a + .1) if main else Color(1, 1, 1, a)
		s.set_content_margin_all(8)
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", GOLD if main else INK)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.pressed.connect(cb)
	return b

func pick(k: String) -> void:
	kind = k
	for key in kind_b:
		var b: Button = kind_b[key]
		var on: bool = key == k
		b.add_theme_color_override("font_color", GOLD if on else DIM)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, .08 if on else .03)
		s.border_width_bottom = 2 if on else 0   # (the chosen one is underlined in gold: a mark, not a frame)
		s.border_color = GOLD
		s.set_content_margin_all(8)
		b.add_theme_stylebox_override("normal", s)

func show_opts() -> void:
	if shot_b != null:
		shot_b.text = ("●  " if with_shot else "○  ") + "附带截图（按 F8 或打开菜单前的那一帧）"
		shot_b.add_theme_color_override("font_color", INK if with_shot else DIM)
	if save_b != null:
		save_b.text = ("●  " if with_save else "○  ") + "附带当前远征存档（只读取，不会改动）"
		save_b.add_theme_color_override("font_color", INK if with_save else DIM)

func typed() -> void:
	var n: int = text_in.text.length()
	if n > hub.MAX_TEXT:
		text_in.text = text_in.text.substr(0, hub.MAX_TEXT)
		text_in.set_caret_column(text_in.text.length())
		n = hub.MAX_TEXT
	count_l.text = "%d / %d" % [n, hub.MAX_TEXT]

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
	elif ev.keycode in [KEY_ENTER, KEY_KP_ENTER] and (ev.ctrl_pressed or result != ""):
		get_viewport().set_input_as_handled()
		send()

func close() -> void:
	if busy:
		return
	queue_free()
	hub.closed()

func send() -> void:
	if busy:
		return
	if result != "":
		close()
		return
	var words: String = text_in.text.strip_edges()
	if words == "":
		note_l.text = "先写几句再发送。"
		note_l.add_theme_color_override("font_color", GOLD)
		return
	busy = true
	send_b.disabled = true
	close_b.disabled = true
	note_l.add_theme_color_override("font_color", DIM)
	note_l.text = "正在发送……"
	await get_tree().process_frame
	var p: Dictionary = hub.payload(kind, words, with_shot, with_save and has_save)
	var d: Dictionary = await hub.post(p)
	busy = false
	send_b.disabled = false
	close_b.disabled = false
	text_in.editable = false
	send_b.text = "好的  [Enter]"
	if d.get("ok", false):
		result = "sent"
		note_l.add_theme_color_override("font_color", INK)
		note_l.text = "已发送，谢谢！"
		get_tree().create_timer(1.6, true, false, true).timeout.connect(func(): if is_instance_valid(self): close())
	else:
		var e := str(d.get("error", ""))
		var why := "连不上服务器"
		if e == "rate":
			why = "发得太快了，每分钟最多 3 条"
		elif e != "offline":
			why = e
		hub.keep(p)
		result = "saved"
		note_l.add_theme_color_override("font_color", GOLD)
		note_l.text = "没发出去（%s）。已存到本机，下次启动游戏时自动补发。" % why

# --- 我的反馈 ---

const STATES := {"open": "未处理", "done": "已处理", "fixed": "已修复", "wontfix": "不改"}

func show_tab(key: String) -> void:
	write_box.visible = key == "write"
	mine_view.visible = key == "mine"
	for k in tab_b:
		var b: Button = tab_b[k]
		var on: bool = k == key
		b.add_theme_color_override("font_color", GOLD if on else DIM)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, .08 if on else .03)
		s.border_width_bottom = 2 if on else 0   # (the page shown, underlined in gold: a mark, not a frame)
		s.border_color = GOLD
		s.set_content_margin_all(8)
		b.add_theme_stylebox_override("normal", s)
	if key == "mine":
		load_mine()

func load_mine() -> void:
	mine_note.text = "读取中……"
	fill_mine()
	var ok: bool = await hub.fetch_mine()
	if not is_inside_tree():
		return
	if ok:
		fill_mine()
		hub.mark_seen()
	elif not hub.mine_heard:
		mine_note.text = "连不上服务器，稍后再看。"
	mine_loaded = true

func fill_mine() -> void:
	for c in mine_list.get_children():
		c.queue_free()
	if not hub.mine_heard:
		return
	mine_note.text = "" if not hub.mine_items.is_empty() else "这台电脑还没有发过反馈。"
	var kinds := {}
	for k in hub.KINDS:
		kinds[str(k[0])] = str(k[1])
	var fresh: Dictionary = {}
	var cf: ConfigFile = hub.seen_map()
	for it in hub.mine_items:
		mine_list.add_child(mine_row(it, kinds, int(it.get("updated_at", 0)) > int(cf.get_value("seen", str(int(it.id)), 0)) and (str(it.get("state", "open")) != "open" or str(it.get("reply", "")) != "")))

func mine_row(it: Dictionary, kinds: Dictionary, fresh: bool) -> Control:
	# one sent before: its state, when and what kind, how it began; the developer's reply and the version it was fixed in
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, .045 if not fresh else .07)
	sb.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)
	var st := str(it.get("state", "open"))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	var sl := label(str(STATES.get(st, st)) + ("  ●" if fresh else ""), 15, GOLD if st == "fixed" or fresh else (INK if st == "done" else DIM))
	sl.custom_minimum_size = Vector2(96, 0)
	top.add_child(sl)
	var t := Time.get_datetime_dict_from_unix_time(int(it.get("created_at", 0)) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60)
	top.add_child(label("%d-%02d-%02d %02d:%02d" % [t.year, t.month, t.day, t.hour, t.minute], 13, DIM))
	top.add_child(label(str(kinds.get(str(it.get("kind", "")), it.get("kind", ""))), 13, DIM))
	var head := str(it.get("head", "")).replace("\n", " ")
	var hl := label(head + ("…" if head.length() >= 60 else ""), 15, INK)
	hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hl.custom_minimum_size = Vector2(W - 30, 0)
	v.add_child(hl)
	var reply := str(it.get("reply", "")).strip_edges()
	if reply != "":
		var rl := label("开发者：" + reply, 15, Color(INK, .95))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.custom_minimum_size = Vector2(W - 30, 0)
		v.add_child(rl)
	var fixed_in := str(it.get("fixed_in", ""))
	if st == "fixed" and fixed_in != "":
		v.add_child(label("在 %s 版本修复" % fixed_in, 13, GOLD))
	return box
