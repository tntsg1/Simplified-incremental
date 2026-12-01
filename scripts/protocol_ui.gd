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
	game.sim.proto.reset(meta.run_nodes(), clampi(doom, 0, meta.doom_unlocked))
	run_glow = 0
	meta.runs += 1
	persist()

func open_doom_picker() -> void:
	ensure_meta()
	game.menu = "doom"
	var v: VBoxContainer = game.new_modal(minf(760, game.size.x - 64), game.words("末日等级", "Doom Level"), game.words("难度等级越高，挑战规则越严格，余晖奖励也越丰厚。通关当前等级后解锁下一等级。", "Higher levels add harsher rules and pay more afterglow. Each victory unlocks the next."))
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
		var rules: Label = game.label(game.words("难度规则逐级叠加 · 当前等级包含所有低等级规则", "Rules stack: a level includes every rule below it."), 13, Color("8f8f8f"))
		v.add_child(rules)
	v.add_child(game.button(game.words("返回", "Back"), game.show_title))

# --- draft ---

func pause_for_choice(menu_name: String) -> bool:
	var sim = game.sim
	if game.cinema.ending_active():
		return false
	game.close_body_card()
	game.menu = menu_name
	sim.paused = true
	sim.manual_held = false
	sim.manual_queued = false
	return true

func open_draft(reason: String) -> void:
	var sim = game.sim
	if sim.proto.offer.is_empty() or not pause_for_choice("draft"):
		return
	var heading: String = game.words("协议抽取", "Protocol Draft")
	var why: String = {"open": game.words("战役准备 · 选择 1 张初始协议带入本局", "Campaign start: take one protocol into this run"), "wave": game.words("请选择 1 项协议 · 战斗已暂停", "Choose a protocol. The battle is paused."), "boss": game.words("巨型威胁已击毁：为下一道防线选一张协议", "Colossal threat destroyed: choose a protocol for the next line")}.get(reason, game.words("航线奖励 · 请选择 1 项协议（战斗已暂停）", "Route reward: choose a protocol. The battle is paused."))
	if sim.proto.picks_left > 1:
		why = game.words("双星协议 · 从当前选项中选择 2 张", "Twin Stars: take two of these cards")
	var width: float = minf(1240, game.size.x - 64)
	var v: VBoxContainer = game.new_modal(width, heading, why)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var count: int = sim.proto.offer.size()
	var card_width: float = (width - 40 - 14 * (count - 1)) / count
	for id in sim.proto.offer:
		row.add_child(card_panel(id, card_width, reason))
	v.add_child(build_strip())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	v.add_child(footer)
	var held: Label = game.label(held_line(), 13, Color("9a9a9a"))
	held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	held.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(held)
	if sim.proto.rerolls_left > 0 and sim.proto.picks_left <= 1:
		var reroll: Button = game.button(game.words("刷新（剩余 %d 次）", "Reroll (%d left)") % sim.proto.rerolls_left, func():
			if sim.proto.reroll(sim.rng):
				game.audio.ui("ui_open")
				open_draft(reason))
		footer.add_child(reroll)

func card_panel(id: String, width: float, reason: String) -> Control:
	var proto = game.sim.proto
	var spec: Dictionary = Protocol.CARDS[id]
	var rarity: int = int(spec.r)
	var copies: int = proto.copies(id)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 270)
	var evolving: bool = copies == Protocol.EVOLVE_AT - 1
	panel.add_theme_stylebox_override("panel", game.panel_style(Color("1b1b1b") if rarity < 2 and not evolving else Color("221d12"), AMBER if evolving else RARITY_EDGE[rarity], 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var rarity_label: Label = game.label(t(Protocol.RARITY_NAME[rarity]), 12, AMBER if rarity == 2 else Color("9a9a9a") if rarity == 0 else Color("e6e6e6"))
	rarity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(rarity_label)
	var tag: String = str(spec.t)
	if tag != "":
		var count: int = proto.tag_count(tag)
		var tag_label: Label = game.label(t(Protocol.TAGS[tag].n) + "  %d" % count, 12, AMBER if count > 0 else Color("8a8a8a"))
		top.add_child(tag_label)
	var name: Label = game.label(t(spec.n), 24, AMBER if rarity == 2 else Color("f2f2f2"))
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size.x = width - 40
	box.add_child(name)
	# Stars: one per copy held, the third copy evolves the card.
	var stars: Label = game.label("★".repeat(copies) + "☆".repeat(Protocol.EVOLVE_AT - copies), 14, AMBER if copies > 0 else Color("5a5a5a"))
	box.add_child(stars)
	var detail: Label = game.label(t(spec.d), 15, Color("bdbdbd"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = width - 40
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(detail)
	var hints: Array[String] = []
	if evolving:
		hints.append(game.words("再获得 1 张即可进化，流派计数按 2 张计算", "One more evolves it: one extra copy of the effect, counts double for its tag"))
	if bool(spec.get("key", false)) and Protocol.ELEMENTS.has(tag):
		# Name the reactions this element would make with elements already in the run.
		for reaction in Protocol.REACTIONS:
			var pair: Array = Protocol.REACTIONS[reaction].pair
			if tag in pair:
				var other: String = str(pair[0]) if str(pair[1]) == tag else str(pair[1])
				if other != tag and proto.tag_count(other) > 0:
					hints.append(game.words("元素反应：", "Reaction: ") + t(Protocol.REACTIONS[reaction].n) + " · " + t(Protocol.REACTIONS[reaction].d))
	if tag != "" and bool(spec.get("key", false)) and proto.tag_count(tag) == 0:
		hints.append(game.words("开启流派：", "Opens a build: ") + t(Protocol.TAGS[tag].n) + game.words("获得此卡后，对应强化卡将加入后续抽取池", " (its support cards start appearing)"))
	if tag != "":
		var now: int = proto.tag_count(tag)
		var after: int = now + (2 if evolving else 1)
		for tier in Protocol.TAGS[tag].tiers:
			if now < int(tier.at) and after >= int(tier.at):
				hints.append(game.words("已达成", "Unlocks") + " " + t(Protocol.TAGS[tag].n) + " %d：" % int(tier.at) + t(tier.d))
	if not hints.is_empty():
		var hint: Label = game.label("\n".join(hints), 13, AMBER)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = width - 40
		box.add_child(hint)
	var take: Button = game.button(game.words("确认选择", "Take"), func(): pick(id, reason), true)
	box.add_child(take)
	return panel

func build_strip() -> Control:
	# The run's build: every tag you hold, its count and the tiers it has switched on.
	var proto = game.sim.proto
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 22)
	for tag in Protocol.TAG_ORDER:
		var count: int = proto.tag_count(tag)
		var tier: int = proto.tier_of(tag)
		var next: int = 0
		for step in Protocol.TAGS[tag].tiers:
			if count < int(step.at):
				next = int(step.at)
				break
		var text: String = t(Protocol.TAGS[tag].n) + "  " + "◆".repeat(tier) + "◇".repeat(3 - tier) + ("  %d/%d" % [count, next] if next > 0 else "  %d" % count)
		var chip: Label = game.label(text, 13, AMBER if tier > 0 else (Color("cfcfcf") if count > 0 else Color("5f5f5f")))
		strip.add_child(chip)
	return strip

func pick(id: String, reason: String = "") -> void:
	var sim = game.sim
	var proto = sim.proto
	var tag: String = str(Protocol.CARDS[id].t)
	var tier_before: int = proto.tier_of(tag) if tag != "" else 0
	if not sim.take_card(id):
		return
	game.play_tone("upgrade")
	var lines: Array[String] = [game.words("协议已激活 · ", "Protocol online · ") + t(Protocol.CARDS[id].n)]
	if proto.copies(id) == Protocol.EVOLVE_AT:
		lines = [game.words("协议已进化 · ", "Protocol evolved · ") + t(Protocol.CARDS[id].n) + " ★★★"]
	if tag != "" and proto.tier_of(tag) > tier_before:
		var tier: Dictionary = Protocol.TAGS[tag].tiers[proto.tier_of(tag) - 1]
		lines.append(game.words("流派效果已激活 · ", "Build online · ") + t(Protocol.TAGS[tag].n) + " %d：" % int(tier.at) + t(tier.d))
	game.show_notice("   ".join(lines))
	if not proto.offer.is_empty():
		open_draft(reason)
	else:
		game.close_modal()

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
		parts.append(t(Protocol.CARDS[id].n) + (" ★%d" % counts[id] if int(counts[id]) > 1 else ""))
	return game.words("已持有 %d 张：", "Held (%d): ") % held.size() + "  ·  ".join(parts)

# --- route forks and wave events ---

func open_fork() -> void:
	var sim = game.sim
	if sim.proto.fork.is_empty() or not pause_for_choice("fork"):
		return
	var width: float = minf(1180, game.size.x - 64)
	var v: VBoxContainer = game.new_modal(width, game.words("航线分支", "Route Fork"), game.words("第 %d 波 · 选择航线，不同的航线将改变本波战况及通关奖励", "Wave %d: pick a route. It shapes this wave and its reward.") % sim.wave)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var count: int = sim.proto.fork.size()
	var card_width: float = (width - 40 - 14 * (count - 1)) / count
	for id in sim.proto.fork:
		row.add_child(route_panel(id, card_width))
	v.add_child(build_strip())

func route_panel(id: String, width: float) -> Control:
	var spec: Dictionary = Protocol.ROUTES[id]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 230)
	var risky: bool = float(spec.fx.get("hp", 0.0)) > 0.0
	panel.add_theme_stylebox_override("panel", game.panel_style(Color("1b1b1b"), AMBER if spec.reward in ["legend", "twin", "rare"] else Color("5a5a5a"), 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(game.label(game.words("高风险", "HIGH RISK") if risky else game.words("稳妥", "SAFE"), 12, AMBER if risky else Color("9a9a9a")))
	var name: Label = game.label(t(spec.n), 26, Color("f2f2f2"))
	box.add_child(name)
	var wave_line: Label = game.label(game.words("当前波次：", "This wave: ") + t(spec.w), 15, Color("bdbdbd"))
	wave_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wave_line.custom_minimum_size.x = width - 40
	box.add_child(wave_line)
	var reward: Label = game.label(t(spec.g), 15, AMBER)
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward.custom_minimum_size.x = width - 40
	reward.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(reward)
	box.add_child(game.button(game.words("前往", "Go"), func(): choose_route(id), true))
	return panel

func choose_route(id: String) -> void:
	if not game.sim.choose_route(id):
		return
	game.audio.ui("ui_open")
	game.close_modal()
	game.show_notice(game.words("航线 · ", "Route · ") + t(Protocol.ROUTES[id].n) + "：" + t(Protocol.ROUTES[id].w))

func on_wave_event(id: String) -> void:
	if not Protocol.EVENTS.has(id):
		return
	game.show_notice(game.words("随机事件 · ", "Event · ") + t(Protocol.EVENTS[id].n) + "：" + t(Protocol.EVENTS[id].d))

func wave_effect_line() -> String:
	# Shown under the wave bar while a route or event shapes the wave.
	var spec: Dictionary = game.sim.proto.wave_spec()
	if spec.is_empty():
		return ""
	return t(spec.n) + " · " + t(spec.d)

# --- afterglow ---

func on_afterglow(amount: int, reason: String) -> void:
	ensure_meta()
	meta.gain(amount)
	run_glow += amount
	if reason == "victory":
		meta.record_victory(game.sim.proto.doom)
	persist()
	game.show_notice(game.words("余晖 +%d · 共 %d", "Afterglow +%d · %d total") % [amount, meta.afterglow])

func review_lines(v: VBoxContainer) -> void:
	# What went wrong, in numbers, and one change worth trying next time.
	var sim = game.sim
	var lines: Array[String] = []
	var tip: String = ""
	var boss: Dictionary = sim.fail_boss()
	if sim.fail_health() > 0.0 and not boss.is_empty():
		var left: float = clampf(float(boss.hp) / maxf(1.0, sim.boss_max_hp()), 0.0, 1.0)
		var gap: float = 1.0 / maxf(0.05, 1.0 - left)
		lines.append(game.words("巨型威胁还剩 %d%% 生命：伤害大约还差 %.1f 倍", "The colossal threat had %d%% HP left: about %.1f× more damage needed") % [int(round(left * 100.0)), gap])
		if sim.roguelite:
			tip = game.words("战术建议：切换单发模式，搭配破甲弹或处决效果提高伤害。冰霜叠层可延缓撞击倒计时，也可以选择预留能量流，在目标出现时释放。", "Try: single-shot installations, Armor Piercer or Cull; ice marks slow its countdown, and Energy cards let you open with the ultimate")
		else:
			tip = game.words("战术建议：优先提升弹头基础伤害与暴击，切换单发模式集中输出。保留终极技能，在巨型威胁出现时集中释放。", "Try: more warhead damage and crit, single-shot installations, and save the ultimate for the colossal threat")
		if sim.LateGame.overload_open(sim):
			# From chapter 7 the colossus fight is won by hand.
			tip = game.words("战术建议：巨像暴露弱点时，依次命中全部 3 处弱点。每处造成 4% 生命值伤害，全部命中可打断攻击并使其眩晕。过载期间，弱点伤害翻倍。", "Try: hit all 3 weak points when the colossus shows them (4% each; all three break and stun it), doubled during an overload")
	else:
		var report: Dictionary = sim.leak_report()
		var kind: String = str(report.kind)
		var names: Dictionary = {"elite": game.words("精英", "elites"), "dart": game.words("高速飞镖", "darts"), "armored": game.words("重型装甲", "armored threats"), "splitter": game.words("分裂者", "splitters"), "shielded": game.words("护盾舰", "shielded threats"), "mother": game.words("母舰", "motherships"), "swarm": game.words("成群的敌人", "swarms"), "jammer": game.words("干扰体", "jammers"), "bastion": game.words("护盾母舰", "bastions"), "runner": game.words("突袭者", "runners"), "rift": game.words("裂隙", "rifts")}
		if kind != "":
			lines.append(game.words("防线突破：%s（占比 %d%%）", "Most of the breach came from %s (%d%%)") % [names.get(kind, kind), int(round(float(report.share) * 100.0))])
		var tips: Dictionary = {
			"elite": game.words("战术建议：手动指定精英目标集中火力，或搭配处决效果，在目标进入低生命值状态后直接击杀。", "Try: click elites to focus them, or a Cull build to finish them off"),
			"dart": game.words("战术建议：利用冰霜减速限制目标移动，配合弹速与锁定升级，在目标接近防线前完成拦截。", "Try: Frost slows, more projectile speed or targets so they fall halfway in"),
			"armored": game.words("战术建议：升级弹头基础伤害并切换单发模式，提高单次攻击伤害；也可利用燃烧效果持续削减目标生命值。", "Try: more warhead damage, single-shot installations, or Burn to wear them down"),
			"splitter": game.words("战术建议：扩大火力覆盖范围，搭配爆破或雷电连锁效果，快速清除分裂产生的小型目标。", "Try: coverage, Blast or Shock chains to clear the pieces at once"),
			"shielded": game.words("战术建议：提升弹头贯穿，或切换三连发模式，通过连续命中快速击破护盾。", "Try: more pierce, or bursts that hit several times to strip shields"),
			"mother": game.words("战术建议：优先集火母舰，阻止其持续释放增援单位。", "Try: focus motherships first before they keep launching more"),
			"swarm": game.words("战术建议：优先提升攻击范围与装填效率，并搭配爆破或雷电效果，快速清除敌群。", "Try: more coverage and reload, or Blast and Shock to clear groups"),
		}
		# Chapters 7-10's threats are answered with the hand, not the shop.
		var late_tips: Dictionary = {
			"jammer": game.words("战术建议：干扰体出现后立即指定集火。击毁干扰体可使受干扰的主炮立即恢复射击。", "Try: click a jammer as soon as it appears; the gun it silenced comes straight back"),
			"bastion": game.words("战术建议：按 E 启动核心过载，快速击穿护盾；也可优先集火护盾母舰，解除敌方护盾保护。", "Try: press E to overload and burst the dome, or focus the bastion first"),
			"runner": game.words("战术建议：发现红色预警线后，立即集火突袭者，争取在其发动冲刺前将其击毁。", "Try: click a runner the moment its red warning line shows; it is easiest before the dash"),
			"rift": game.words("战术建议：优先集火裂隙，将其关闭。开启核心过载可加快摧毁速度。", "Try: click the rift to close it, faster during an overload"),
		}
		if not sim.roguelite:
			# Without builds, point at weapons, upgrades and targeting only.
			tips = {
				"elite": game.words("战术建议：优先集火精英目标，升级弹头基础伤害，提高单体输出能力。", "Try: click elites to focus them, and raise warhead damage"),
				"dart": game.words("战术建议：升级弹速与目标锁定，提高远距离拦截能力，在敌人接近防线前将其击毁。", "Try: more projectile speed and targets so they fall halfway in"),
				"armored": game.words("战术建议：提升弹头基础伤害，并将炮台切换至单发模式，强化单体输出。", "Try: more warhead damage and single-shot installations"),
				"splitter": game.words("战术建议：扩大攻击覆盖范围，一次性清除分裂产生的小型目标，避免敌群突破防线。", "Try: more coverage to clear the pieces at once"),
				"shielded": game.words("战术建议：提升弹头贯穿，或切换三连发模式，通过连续命中快速击破护盾。", "Try: more pierce, or bursts that hit several times to strip shields"),
				"mother": game.words("战术建议：优先集火母舰，阻止其持续释放增援单位。", "Try: focus motherships first before they keep launching more"),
				"swarm": game.words("战术建议：提升攻击范围与装填效率，增强持续火力覆盖。", "Try: more coverage and reload"),
			}
		tips.merge(late_tips)
		tip = tips.get(kind, tips.swarm)
	var report: String = game.chapter_report()
	if report != "":
		lines.append(game.words("本章伤害统计：", "Damage this chapter: ") + report)
	for line in lines:
		v.add_child(game.label(line, 16, AMBER))
	if tip != "":
		var hint: Label = game.label(tip, 14, Color("bdbdbd"))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = 620
		v.add_child(hint)

func result_lines(v: VBoxContainer, victory: bool) -> void:
	ensure_meta()
	var line: String = game.words("本局获得余晖 +%d · 当前持有 %d", "Afterglow this run +%d   ·   %d banked") % [run_glow, meta.afterglow]
	if victory and meta.doom_unlocked > game.sim.proto.doom:
		line += "   ·   " + game.words("末日 %d 已解锁", "Doom %d unlocked") % meta.doom_unlocked
	v.add_child(game.label(line, 16, AMBER))
	if not game.sim.proto.held.is_empty():
		var held: Label = game.label(held_line(), 13, Color("9a9a9a"))
		held.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		held.custom_minimum_size.x = 620
		v.add_child(held)
