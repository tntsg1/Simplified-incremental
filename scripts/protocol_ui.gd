extends Node
# Screens for the Last Light Protocol: the three-card draft, the doom level picker,
# afterglow notices and the run summary. Permanent progress lives in meta_store.gd.
const Protocol = preload("res://scripts/protocol.gd")
const MetaStore = preload("res://scripts/meta_store.gd")
const AMBER := Color("ffc94d")
const RARITY_EDGE: Array[Color] = [Color("5a5a5a"), Color("e6e6e6"), Color("ffc94d")]

var game: Control
var meta = MetaStore.new()
var loaded_path: String = "-"
var run_glow: int = 0

func setup(owner_game: Control) -> void:
	game = owner_game

func ensure_meta() -> void:
	# Tests run with the campaign store disabled: they get a blank meta and never touch the player's file.
	if not game.store.enabled:
		if loaded_path != "":
			meta.apply({})
			meta.path = ""
			loaded_path = ""
		return
	if loaded_path != game.store.path:
		meta.load_from(game.store.path)
		loaded_path = game.store.path

func persist() -> void:
	meta.save(game.store.enabled)

func t(pair: Array) -> String:
	return Protocol.text(pair, game.language)

# --- new campaign ---

func wants_doom_choice() -> bool:
	ensure_meta()
	return meta.doom_unlocked > 0

func begin_run(doom: int) -> void:
	ensure_meta()
	game.sim.proto.reset(meta.nodes, clampi(doom, 0, meta.doom_unlocked))
	run_glow = 0
	meta.runs += 1
	persist()

func open_doom_picker() -> void:
	ensure_meta()
	game.menu = "doom"
	var v: VBoxContainer = game.new_modal(minf(760, game.size.x - 64), game.words("末日等级", "Doom Level"), game.words("等级越高规则越严苛，余晖收益越多。每通关一次解锁下一级。", "Higher levels add harsher rules and pay more afterglow. Each victory unlocks the next."))
	v.add_theme_constant_override("separation", 8)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, minf(minf(520, game.size.y - 260), (meta.doom_unlocked + 1) * 62.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	for level in range(meta.doom_unlocked, -1, -1):
		var title: String = game.words("末日 %d", "Doom %d") % level if level > 0 else game.words("标准", "Standard")
		var detail: String = game.words("余晖 ×%.2f", "Afterglow ×%.2f") % (1.0 + Protocol.AFTERGLOW_PER_DOOM * level)
		if level > 0:
			detail += "   ·   " + t(Protocol.DOOM[level - 1].n)
		var pick: Button = game.button(title + "      " + detail, func(): game.start_game(level), level == meta.doom_unlocked)
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.clip_text = true
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(pick)
	if meta.doom_unlocked > 1:
		var rules: Label = game.label(game.words("规则逐级叠加：所选等级包含它以下的全部规则。", "Rules stack: a level includes every rule below it."), 13, Color("8f8f8f"))
		v.add_child(rules)
	v.add_child(game.button(game.words("返回", "Back"), game.show_title))

# --- draft ---

func open_draft(reason: String) -> void:
	var sim = game.sim
	if sim.proto.offer.is_empty() or game.cinema.ending_active():
		return
	game.close_body_card()
	game.menu = "draft"
	sim.paused = true
	sim.manual_held = false
	sim.manual_queued = false
	var heading: String = game.words("协议抽取", "Protocol Draft")
	var why: String = {"open": game.words("战役开始：选一张协议带进这一局", "Campaign start: take one protocol into this run"), "wave": game.words("第 5 波：选一张协议，战斗暂停中", "Wave 5: choose a protocol. The battle is paused."), "boss": game.words("巨型威胁已击毁：为下一道防线选一张协议", "Colossal threat destroyed: choose a protocol for the next line")}.get(reason, game.words("选一张协议，战斗暂停中", "Choose a protocol. The battle is paused."))
	var width: float = minf(1180, game.size.x - 64)
	var v: VBoxContainer = game.new_modal(width, heading, why)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var count: int = sim.proto.offer.size()
	var card_width: float = (width - 40 - 14 * (count - 1)) / count
	for id in sim.proto.offer:
		row.add_child(card_panel(id, card_width))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	v.add_child(footer)
	var held: Label = game.label(held_line(), 13, Color("9a9a9a"))
	held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	held.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(held)
	if sim.proto.rerolls_left > 0:
		var reroll: Button = game.button(game.words("刷新（剩 %d 次）", "Reroll (%d left)") % sim.proto.rerolls_left, func():
			if sim.proto.reroll(sim.rng):
				game.audio.ui("ui_open")
				open_draft(reason))
		footer.add_child(reroll)

func card_panel(id: String, width: float) -> Control:
	var spec: Dictionary = Protocol.CARDS[id]
	var rarity: int = int(spec.r)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 230)
	panel.add_theme_stylebox_override("panel", game.panel_style(Color("1b1b1b") if rarity < 2 else Color("221d12"), RARITY_EDGE[rarity], 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var tag: Label = game.label(t(Protocol.RARITY_NAME[rarity]), 12, AMBER if rarity == 2 else Color("9a9a9a") if rarity == 0 else Color("e6e6e6"))
	box.add_child(tag)
	var name: Label = game.label(t(spec.n), 24, AMBER if rarity == 2 else Color("f2f2f2"))
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size.x = width - 40
	box.add_child(name)
	var copies: int = game.sim.proto.held.count(id)
	var detail: Label = game.label(t(spec.d) + ("\n" + game.words("已持有 %d 张，效果叠加", "Held ×%d, effects stack") % copies if copies > 0 else ""), 15, Color("bdbdbd"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = width - 40
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(detail)
	var take: Button = game.button(game.words("选择", "Take"), func(): pick(id), true)
	box.add_child(take)
	return panel

func pick(id: String) -> void:
	var sim = game.sim
	if not sim.take_card(id):
		return
	game.play_tone("upgrade")
	game.close_modal()
	game.show_notice(game.words("协议生效 · ", "Protocol online · ") + t(Protocol.CARDS[id].n))

func held_line() -> String:
	var held: Array = game.sim.proto.held
	if held.is_empty():
		return game.words("尚未持有协议", "No protocols held yet")
	var counts := {}
	var order: Array = []
	for id in held:
		if not counts.has(id):
			order.append(id)
		counts[id] = int(counts.get(id, 0)) + 1
	var parts: Array[String] = []
	for id in order:
		parts.append(t(Protocol.CARDS[id].n) + (" ×%d" % counts[id] if int(counts[id]) > 1 else ""))
	return game.words("已持有 %d 张：", "Held (%d): ") % held.size() + "  ·  ".join(parts)

# --- afterglow ---

func on_afterglow(amount: int, reason: String) -> void:
	ensure_meta()
	meta.gain(amount)
	run_glow += amount
	if reason == "victory":
		meta.record_victory(game.sim.proto.doom)
	persist()
	game.show_notice(game.words("余晖 +%d · 共 %d", "Afterglow +%d · %d total") % [amount, meta.afterglow])

func result_lines(v: VBoxContainer, victory: bool) -> void:
	ensure_meta()
	var line: String = game.words("本局余晖 +%d   ·   现有 %d", "Afterglow this run +%d   ·   %d banked") % [run_glow, meta.afterglow]
	if victory and meta.doom_unlocked > game.sim.proto.doom:
		line += "   ·   " + game.words("末日 %d 已解锁", "Doom %d unlocked") % meta.doom_unlocked
	v.add_child(game.label(line, 16, AMBER))
	if not game.sim.proto.held.is_empty():
		var held: Label = game.label(held_line(), 13, Color("9a9a9a"))
		held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		held.custom_minimum_size.x = 620
		v.add_child(held)
