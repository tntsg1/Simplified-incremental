extends Control
# Expedition (TODO 446, reworked for 451): the supply stop, after every fight won. Built the way
# the deckbuilder builds its shop (studied from its source, drawn our own way):
# - what you hold along the top; the supply board rises from below the screen and settles;
# - every offer forms out of specks one after another; a refresh breaks them up and forms new ones;
# - a card under the pointer turns toward it, catches the light, ticks; a click picks it up and
#   shows its button underneath (buy / sell / take); a card can be dragged up into your row;
# - buttons are raised blocks that sink into their shadow when pressed; the whole stop leans a
#   little toward the pointer and shakes a touch on every press.
# The board is a Defense Circuit board: sockets where the chips sit, traces with current in them.
const D = preload("res://scripts/run/run_data.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
const RunModules = preload("res://scripts/run/run_modules.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
const GLOW = preload("res://assets/glow.svg")
const INK := Color("ededed")
const DIM := Color("9a9a9a")
const FAINT := Color("5e5e5e")
const GOLD := Color("ffc94d")
const VW := 1600.0
const VH := 900.0
const PANEL := Rect2(40, 196, 1520, 560)
const STRIP_Y := 788.0          # what you hold: the Defense Circuit strip along the foot (TODO 454)
const OWNED_Y := 40.0           # the chips' top inside the strip
const BIG := Vector2(214, 118)
const GLOW_TEX = preload("res://assets/glow.svg")
const MOD := Vector2(150, 54)
const GUN := Vector2(160, 54)
const BODY := Vector2(128, 54)   # a planetary gun's socket (TODO 461)
var panel_v: float = 0.0        # the board's rise: a spring, launched hard from below the screen
var panel_landed: bool = true

var game = null
var run = null
var font: Font
var rim: Color
var panel: Control
var owned_row: Control
var overlay: Control = null     # a crate opened, or a full rack asking what to replace
var first_open: bool = true
var sockets: Array = []         # panel-space rects where chips sit (sold ones stay empty)
var traces: Array = []          # panel-space polylines from the left column into each socket
var buttons: Array = []         # the stop's own buttons (redrawn every frame)
var clock: float = 0.0
var jiggle: float = 0.0
var eased_mouse: Vector2 = Vector2(VW * .5, VH * .5)
var hint: Label                 # the board's hint line (steps aside under a chip's words)
var drop_glow: float = 0.0       # the owned row lit as a drop target while a card is dragged
var busy: bool = false          # a card in flight / a refresh breaking up: no new orders meanwhile
var drag_from: int = -1         # a module chip being dragged along the strip: its slot when it was picked up
var drag_to: int = -1           # ... and the slot it would land in (the others have made room)

func setup(g, use_font: Font, rim_col: Color) -> void:
	game = g
	run = g.run
	font = use_font
	rim = rim_col
	size = Vector2(VW, VH)
	pivot_offset = size * .5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	RunCard.audio_ref = g.audio
	RunCard.run_ref = g.run
	build()

func build() -> void:
	for c in get_children():
		c.queue_free()
	overlay = null
	buttons.clear()
	busy = false
	# Title and what the last fight paid (the cash-out screen comes next: TODO 446 step 2).
	label(self, D.t("补给站"), Vector2(40, 18), 400, 34, INK, true)
	var pay: Dictionary = run.last_pay
	var parts: Array = [D.t("战备点 +%d") % int(pay.get("base", 0))]
	if bool(pay.get("collapsed", false)):
		parts = [D.t("战斗失败 · 本场奖励清零 · 核心生命 -%d") % int(round(float(pay.get("core_cut", 0.0))))]   # (TODO 500)
	if bool(pay.get("boss_retreat", false)):
		parts = [D.t("时间回溯 · 调整舰队后再战 Boss · 剩余 %d 次回溯") % int(pay.get("rewinds_left", 0))]   # (TODO 503)
	elif bool(pay.get("fight_retreat", false)):
		parts = [D.t("时间回溯 · 调整舰队后再战 · 剩余 %d 次回溯") % int(pay.get("rewinds_left", 0))]   # (TODO 507)
	if int(pay.get("stake_cash", 0)) > 0:
		parts.append(D.t("押注收益（%s）+%d") % [str(D.STAKES[str(pay.get("stake", "none"))].name), int(pay.stake_cash)])   # (TODO 517)
	elif not (pay.get("stake_loss", {}) as Dictionary).is_empty():
		var lc: Dictionary = pay.stake_loss
		parts.append((D.t("押注失败 · 战备点 -%d") % int(lc.cash)) if int(lc.get("cash", 0)) > 0 else (D.t("押注失败 · 失去芯片「%s」") % str(D.MODULES[str(lc.chip)].name) if str(lc.get("chip", "")) != "" else D.t("押注失败")))
	if int(pay.get("clean", 0)) > 0:
		parts.append(D.t("无损 +%d") % int(pay.clean))
	parts.append(D.t("利息 +%d") % int(pay.get("interest", 0)))
	if str(pay.get("tag", "")) != "":
		parts.append(D.t("奖励「%s」") % D.TAGS[str(pay.tag)].name)
	label(self, "  ·  ".join(parts), Vector2(42, 66), 900, 14, Color(INK, .75))
	if run.round_over() and run.rule != "" and run.counter_rule() != "":
		label(self, D.t("下一尺度 Boss 规则：%s") % str(D.RULES[run.rule].name), Vector2(42, 134), 800, 15, Color(INK, .8))   # (TODO 477: known at this stop)
	build_rule2()
	var market_line: String = run.market_text()
	if market_line != "":
		label(self, market_line, Vector2(42, 108), 800, 17, GOLD)   # (TODO 474: the market's word, one line)
	build_owned()
	build_panel()
	first_open = false
	if not run.open_cards.is_empty():
		if run.pack_drop != "":
			# TODO 500: the pack a pressed fight dropped, torn open as the stop opens (free: it was won).
			run.pack_drop = ""
			pack_from = Vector2(VW * .5, -120.0)
			tear_open(str(run.open_pack), run.open_cards)
		else:
			# A pack torn open and not chosen from (a stop left or reloaded mid-choice): the cards are still there.
			show_choices(pack_title(run.open_pack), run.open_cards, false)

func build_rule2() -> void:
	# TODO 480 (rung 4): the colossus's second rule, said at the top (the shelf answers only the first); with the
	# waiver held, a "取消" switch by each rule picks the one it lets the colossus off (the first by default).
	if run.rule2 == "" or (run.round_over() and run.rule_rolled_for != run.round_index):
		return
	var which: String = D.t("下一尺度") if run.round_over() else D.t("本尺度")
	var y: float = 156.0 if run.round_over() else 134.0   # (under the next scale's rule line when there is one)
	label(self, D.t("%s Boss 第二条规则：%s（补给站无保底）") % [which, str(D.RULES[run.rule2].name)], Vector2(42, y), 520, 15, Color(INK, .8))
	if not run.has("waiver"):
		return
	var sy: float = 162.0   # (the switches: under the stop's own buttons, over the shelf's line)
	label(self, D.t("豁免一条规则，Boss 生命值 +30%"), Vector2(560, sy + 1), 240, 13, Color(GOLD, .8))
	var x: float = 790.0
	for rid in run.all_rules():
		var off: bool = run.waived() == str(rid)
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = (D.t("已豁免 ✓  ") if off else D.t("豁免  ")) + str(D.RULES[rid].name)
		b.position = Vector2(x, sy - 4)
		b.size = Vector2(160, 28)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", GOLD if off else Color(INK, .7))
		b.add_theme_color_override("font_hover_color", GOLD)
		var r_id: String = str(rid)
		b.pressed.connect(func():
			run.waiver_mark = r_id
			if game != null and game.get("audio") != null and game.audio.has_method("ui"):
				game.audio.ui("code_key")
			build())
		add_child(b)
		buttons.append(b)
		x += 170.0

# --- what you hold, along the foot (the fight's own strip: modules left, guns right) ---

func owned_cards() -> Array:
	var cards: Array = []
	for w in run.weapons:
		cards.append({"type": "weapon", "idx": int(w.idx), "level": int(w.level)})
	for m in run.modules:
		cards.append({"type": "module", "id": str(m)})
	return cards

var mod_w: float = 150.0   # the module chips' width: narrower when the planetary sockets need the room

func mod_size() -> Vector2:
	return Vector2(mod_w, MOD.y)

func body_sockets() -> int:
	# The planetary sockets show from the first scale with planetary guns (TODO 461).
	return run.body_slots() if run.round_index >= 1 or not run.bodies.is_empty() else 0

func body_at(j: int) -> Vector2:
	var nb: int = body_sockets()
	return Vector2(gun_at(0).x - 14.0 - (nb - j) * (BODY.x + 10.0) + 10.0, OWNED_Y)

func fit_modules() -> void:
	var right: float = (body_at(0).x if body_sockets() > 0 else gun_at(0).x) - 16.0
	var n: int = maxi(1, run.module_slots())
	mod_w = clampf((right - 30.0) / n - 10.0, 96.0, MOD.x)

func mod_at(i: int) -> Vector2:
	return Vector2(30.0 + i * (mod_w + 10.0), OWNED_Y)

func gun_at(j: int) -> Vector2:
	var ws: int = run.weapon_slots()
	return Vector2(1570.0 - ws * GUN.x - (ws - 1) * 10.0 + j * (GUN.x + 10.0), OWNED_Y)

func fire_line(idx: int) -> String:
	# TODO 480 (design 2.3③): the shot and how often, and past the 0.12 s floor the volley it makes.
	if game == null or game.get("sim") == null:
		return ""
	var steps: Array = RunCard.formula_steps(run, idx)
	if steps.is_empty():
		return ""
	var per: float = float(steps[steps.size() - 1].get("after", 0.0))
	var raw: float = float(game.sim.shot_interval_raw(idx))
	var line: String = D.t("单发伤害 %s；射速 %s 发/秒") % [D.num_text(per), ("%.1f" % (1.0 / maxf(.001, raw))).trim_suffix(".0")]
	if raw < D.FIRE_FLOOR:
		line += D.t("；批量 ×%s") % ("%.1f" % (D.FIRE_FLOOR / raw)).trim_suffix(".0")
	return line

func build_owned() -> void:
	fit_modules()
	owned_row = Control.new()
	owned_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owned_row.position = Vector2(0, STRIP_Y)
	owned_row.size = Vector2(VW, VH - STRIP_Y)
	owned_row.draw.connect(draw_strip.bind(owned_row))
	add_child(owned_row)
	buttons.append(owned_row)
	for j in run.weapons.size():
		var w: Dictionary = run.weapons[j]
		var value: int = run.weapon_sell_value(j)
		var can: bool = run.weapons.size() > 1
		var jj: int = j
		var gc = owned_chip({"type": "weapon", "idx": int(w.idx), "level": int(w.level)}, gun_at(j), GUN, (D.t("卖出  ✦ %d") % value) if can else D.t("不能出售最后一门炮"), can, func(c): sell_owned(jj, c))
		gc.formula_fn = func(): return RunCard.formula_steps(run, int(run.weapons[jj].idx))   # hover: this gun's whole formula, live
		gc.rate_fn = func(): return fire_line(int(run.weapons[jj].idx))
		var gcard: Dictionary = gc.card
		gc.warn_fn = func(): return armor_warn(gcard)
	for j in run.bodies.size():
		# A planetary gun in its socket: hover for what it does (no sale: it came with the scale).
		var b: Dictionary = run.bodies[j]
		var bc = owned_chip({"type": "body", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)}, body_at(j), BODY, "", false, func(_c): pass)
		bc.actions = []
		var bcard: Dictionary = bc.card
		bc.warn_fn = func(): return armor_warn(bcard)
	for i in run.modules.size():
		var value2: int = run.sell_value({"type": "module", "id": run.modules[i]})
		var ii: int = run.weapons.size() + i
		var mc = owned_chip({"type": "module", "id": str(run.modules[i])}, mod_at(i), mod_size(), D.t("卖出  ✦ %d") % value2, true, func(c): sell_owned(ii, c))
		# A module can be dragged along the strip: the others make room, it lands in the nearest socket.
		mc.draggable = true
		mc.set_meta("slot", i)
		mc.on_drag = func(gp: Vector2): drag_module(mc, gp)
		mc.on_drop = func(_gp: Vector2) -> bool: return drop_module(mc)

func owned_chip(card: Dictionary, at: Vector2, sz: Vector2, sell_text: String, can: bool, sell: Callable):
	var c = RunCard.new()
	owned_row.add_child(c)
	c.setup(card, font, rim, false)
	c.resize(sz)
	c.held = true
	c.position = at
	c.born = 1.0
	c.actions_up = true
	c.actions = [{"text": sell_text, "ok": can, "cb": func(): sell.call(c)}]
	c.on_click = func(): select(c)
	return c

# --- moving a module along the circuit: the current runs left to right, so the order is a choice ---

func drag_module(c, _gp: Vector2) -> void:
	var from: int = int(c.get_meta("slot"))
	if drag_from != from:
		drag_from = from
		drag_to = from
	var n: int = run.modules.size()
	# The nearest socket to the chip's own middle.
	var to: int = clampi(roundi((c.position.x - 30.0) / (mod_w + 10.0)), 0, maxi(0, n - 1))
	if to == drag_to:
		return
	drag_to = to
	play("code_key", -17.0, 1.0 + .06 * to)
	# The others slide to where they will stand with the held chip lifted out and put in at `to`.
	var rest: Array = owned_chips().filter(func(o): return o != c and str(o.card.type) == "module")
	rest.sort_custom(func(a, b): return int(a.get_meta("slot")) < int(b.get_meta("slot")))
	for k in rest.size():
		rest[k].home = mod_at(k if k < to else k + 1)

func drop_module(c) -> bool:
	var from: int = int(c.get_meta("slot"))
	var to: int = drag_to if drag_from == from else from
	drag_from = -1
	drag_to = -1
	busy = true
	if to != from and not run.move_module(from, to):
		to = from   # refused: the chip springs back
	c.home = mod_at(to)
	if to != from:
		game.sim.sync_loadout()
		game.refresh_status()
		play("plug_in", -8.0)
		jiggle += .5
		c.juice("", GOLD, .1)
		c.spray(12, GOLD, 90.0)
	else:
		play("card_pick", -16.0, .85)
	# Once it has settled, the strip is built again in the new order (each chip's sell button follows).
	get_tree().create_timer(.34).timeout.connect(func():
		if is_instance_valid(self):
			rebuild())
	return true

func draw_strip(st: Control) -> void:
	# The strip: a dark board under everything, a solder grid, its top edge lit; a socket per slot
	# (the free ones dark: what this stop can fill); while a card is dragged it lights up to take it.
	st.draw_rect(Rect2(Vector2(0, 0), st.size), Color(.02, .02, .024, .9))
	st.draw_rect(Rect2(Vector2(0, 0), Vector2(st.size.x, 1)), Color(rim, .22))
	var y: float = 12.0
	while y < st.size.y:
		var x: float = 12.0
		while x < st.size.x:
			st.draw_rect(Rect2(Vector2(x, y), Vector2(1.4, 1.4)), Color(1, 1, 1, .04))
			x += 22.0
		y += 22.0
	if drag_from >= 0 and drag_to >= 0:
		# Moving a chip: say where it goes and what that means for the current.
		var say: String = D.t("移到第 %d 位") % (drag_to + 1) + (D.t("  ·  电流先经过左侧 %d 个芯片") % drag_to if drag_to > 0 else D.t("  ·  电流最先经过此芯片"))
		st.draw_string_outline(font, Vector2(32, 27), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, .85))
		st.draw_string(font, Vector2(32, 27), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, GOLD)
	else:
		st.draw_string(font, Vector2(32, 27), D.t("模块 %d/%d") % [run.modules.size(), run.module_slots()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .88))
	st.draw_string(font, Vector2(1400, 27), D.t("炮位 %d/%d") % [run.weapons.size(), run.weapon_slots()], HORIZONTAL_ALIGNMENT_RIGHT, 170, 15, Color(INK, .88))
	var rects: Array = []
	for i in run.module_slots():
		rects.append({"r": Rect2(mod_at(i), mod_size()), "live": i < run.modules.size(), "kind": "module", "to": drag_from >= 0 and i == drag_to})
	for j in body_sockets():
		rects.append({"r": Rect2(body_at(j), BODY), "live": j < run.bodies.size(), "kind": "body"})
	if body_sockets() > 0:
		# (a hairline between the planetary sockets and the guns, the group named over it)
		var dx: float = (body_at(body_sockets() - 1).x + BODY.x + gun_at(0).x) * .5
		st.draw_line(Vector2(dx, OWNED_Y - 8.0), Vector2(dx, OWNED_Y + MOD.y + 4.0), Color(1, 1, 1, .14), 1.0)
		st.draw_string(font, Vector2(body_at(0).x, 26), D.t("天体炮 %d/%d") % [run.bodies.size(), run.body_slots()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .88))
	for j in run.weapon_slots():
		rects.append({"r": Rect2(gun_at(j), GUN), "live": j < run.weapons.size(), "kind": "weapon"})
	for so in rects:
		var r: Rect2 = Rect2(so.r).grow(6.0)
		r.position.y -= 8.0
		r.size.y += 8.0
		var sb := StyleBoxFlat.new()
		var target: bool = bool(so.get("to", false))
		var beat: float = .5 + .5 * sin(clock * 7.0)
		if target:
			# Where the held chip will land: the socket glows gold from inside (it shows round the
			# chip held over it), a bright bar along its foot, bars at its sides.
			st.draw_texture_rect(GLOW, r.grow(30.0), false, Color(GOLD, .55 + .25 * beat))
		sb.bg_color = Color(GOLD, .3 + .1 * beat) if target else (Color(GOLD, .1 * drop_glow) if not bool(so.live) and drop_glow > .01 else Color(0, 0, 0, .45 if bool(so.live) else .25))
		sb.set_corner_radius_all(10)
		st.draw_style_box(sb, r)
		st.draw_line(r.position + Vector2(10, .5), Vector2(r.end.x - 10, r.position.y + .5), Color(0, 0, 0, .6), 1.0)  # (a recess: shaded at its top, no frame)
		if target:
			st.draw_rect(Rect2(Vector2(r.position.x + 12.0, r.end.y - 2.0), Vector2(r.size.x - 24.0, 2.0)), Color(GOLD, .8))
			var sr: Rect2 = so.r
			st.draw_rect(Rect2(Vector2(sr.position.x - 7.0, sr.position.y - 8.0), Vector2(4.0, sr.size.y + 8.0)), Color(GOLD, .95))
			st.draw_rect(Rect2(Vector2(sr.end.x + 3.0, sr.position.y - 8.0), Vector2(4.0, sr.size.y + 8.0)), Color(GOLD, .95))
		for k in 6:
			var px: float = r.position.x + 16.0 + k * (r.size.x - 32.0) / 5.0
			st.draw_rect(Rect2(Vector2(px - 2.5, r.end.y - 1), Vector2(5, 3)), Color(1, 1, 1, .09))
		if not bool(so.live):
			st.draw_string(font, Vector2(r.position.x, r.get_center().y + 5.0), {"module": D.t("空槽"), "body": D.t("天体炮位")}.get(str(so.kind), D.t("空炮位")), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 1, 1, .75))
	if drop_glow > .01:
		var a: float = drop_glow
		st.draw_rect(Rect2(Vector2(0, 0), Vector2(st.size.x, 2)), Color(GOLD, (.5 + .3 * sin(clock * 6.0)) * a))
		st.draw_string(font, Vector2(0, 26), D.t("松开鼠标购买"), HORIZONTAL_ALIGNMENT_CENTER, VW, 16, Color(GOLD, .95 * a))

func owned_chips() -> Array:
	return owned_row.get_children().filter(func(o): return o is RunCard) if is_instance_valid(owned_row) else []

func sell_owned(i: int, c) -> void:
	var n_w: int = run.weapons.size()
	var ok: bool = run.sell_weapon(i) if i < n_w else run.sell_module(i - n_w)
	if not ok:
		return
	game.sim.sync_loadout()
	play("coin", -6.0, randf_range(.95, 1.05))
	jiggle += .7
	pulse_cash()
	if is_instance_valid(c):
		c.break_up()
	# The rest of its group slides down a socket while it breaks.
	var group: Array = owned_chips().filter(func(o): return o != c and is_instance_valid(c) and str(o.card.type) == str(c.card.type))
	for k in group.size():
		group[k].home = gun_at(k) if str(c.card.type) == "weapon" else mod_at(k)
	busy = true
	get_tree().create_timer(.4).timeout.connect(func():
		if is_instance_valid(self):
			rebuild())

# --- the supply board ---

func build_panel() -> void:
	panel = Control.new()
	panel.position = PANEL.position
	panel.size = PANEL.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(draw_board.bind(panel))
	add_child(panel)
	move_child(panel, 0)  # (behind the strip: it rises from under it)
	sockets.clear()
	traces.clear()
	panel_landed = true
	if first_open and game.ui_motion:
		# Launched hard from below the screen; a spring catches it (it overshoots and bounces), and
		# where it first reaches its place it lands with a thud that shakes the stop.
		panel.position.y = VH + 60.0
		panel_v = -3400.0
		panel_landed = false
		play("panel_fly", -4.0)
	# The stop's buttons: a row under the counters, top right (they drop in one after another).
	var bx: float = 1580.0
	var row: Array = [
		[D.t("出发  →  星图") if not run.round_over() else D.t("出发 → ") + str(D.SCALE_NAMES[clampi(run.round_index, 0, D.ROUNDS - 1)]), "Enter", 236.0, func(): game.leave_shop(), true, true],
		[(D.t("刷新   ✦ %d") % run.refresh_price()) if run.refresh_price() > 0 else D.t("刷新   免费"), "R", 170.0, func(): refresh(), run.money >= run.refresh_price(), false],
		[(D.t("抢修 · 核心 +%d   ✦ %d") % [int(D.REPAIR_AMOUNT), run.repair_price()]) if not run.repaired else D.t("本站已抢修"), "", 232.0, func(): repair(), not run.repaired and run.money >= run.repair_price() and run.hp < run.core_max, false]]
	for k in row.size():
		var spec: Array = row[k]
		bx -= float(spec[2])
		var b: Button = action(self, str(spec[0]), str(spec[1]), Vector2(bx, 100), Vector2(float(spec[2]), 56), spec[3], bool(spec[4]), bool(spec[5]))
		bx -= 12.0
		if first_open and game.ui_motion:
			b.modulate.a = 0.0
			b.scale = Vector2.ONE * .6
			var tw: Tween = b.create_tween()
			tw.tween_interval(.45 + k * .07)
			tw.tween_property(b, "modulate:a", 1.0, .12)
			tw.parallel().tween_property(b, "scale", Vector2.ONE, .5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if run.coupon:
		label(self, D.t("优惠券：下一件免费"), Vector2(1100, 164), 480, 14, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	# One row on the board: the three offers and the standing order, then (a step apart) the crates.
	var gap: float = 26.0
	var sep: float = 50.0
	var n_all: int = run.shop.size() + 1 + run.packs.size()
	var total: float = n_all * BIG.x + (n_all - 2) * gap + sep
	var x: float = (PANEL.size.x - total) * .5
	var y0: float = 124.0
	label(panel, D.t("货架"), Vector2(x, 30), 300, 15, Color(INK, .6))
	hint = label(panel, D.t("点击卡牌选中，拖入下方电路栏购买；点击卡牌右上角的锁，将商品保留至下一站"), Vector2(0, 516), PANEL.size.x, 13, Color(INK, .4), false, HORIZONTAL_ALIGNMENT_CENTER)
	var order := 0
	for i in run.shop.size():
		var s: Dictionary = run.shop[i]
		var at := Vector2(x, y0)
		x += BIG.x + gap
		add_socket(at, not (bool(s.sold) or s.card.is_empty()))
		if bool(s.sold) or s.card.is_empty():
			continue
		var card: Dictionary = s.card.duplicate()
		if str(card.type) == "upgrade":
			card["level"] = run.weapon_level(int(card.idx))
		if str(card.type) == "body_up":
			card["level"] = run.body_level(int(card.stage), int(card.slot))
		var price: int = run.price_now(s.card)
		var c = offer_card(card, at, price, order)
		c.locked = bool(s.locked)
		c.lockable = true
		var slot: int = i
		c.actions = [{"text": (D.t("购买   ✦ %d") % price) if price > 0 else D.t("免费领取"), "ok": c.price_ok, "cb": func(): buy_item(slot, c)}]
		if run.can_dismantle(slot):
			# Every gun slot full: this one can be broken up for its sale price instead (once a stop).
			c.actions.append({"text": D.t("拆解   ✦ %d") % run.sell_value(s.card), "ok": true, "cb": func(): dismantle_item(slot, c)})
		var wcard: Dictionary = card
		c.warn_fn = func(): return armor_warn(wcard)
		c.on_drop = func(gp: Vector2) -> bool:
			if gp.y > STRIP_Y - 30.0 and c.price_ok:
				buy_item(slot, c)
				return true
			return false
		c.set_meta("lock_slot", slot)
		c.on_lock = func():
			run.toggle_lock(slot)
			sync_locks()
			c.juice("", Color(-1, 0, 0), .06)
			play("latch_click", -10.0)
		order += 1
	var at1 := Vector2(x, y0)
	x += BIG.x + sep
	add_socket(at1, not run.order_offer.is_empty() and not bool(run.order_offer.sold))
	if not run.order_offer.is_empty() and not bool(run.order_offer.sold):
		var oc = offer_card({"type": "order", "id": str(run.order_offer.id)}, at1, run.order_price(), order)
		oc.actions = [{"text": D.t("购买   ✦ %d") % run.order_price(), "ok": oc.price_ok, "cb": func(): buy_order(oc)}]
		oc.on_drop = func(gp: Vector2) -> bool:
			if gp.y > STRIP_Y - 30.0 and oc.price_ok:
				buy_order(oc)
				return true
			return false
		order += 1
	label(panel, D.t("补充包 · 本局第一个免费") if not run.free_pack_used else D.t("补充包 · 撕开挑 1 个"), Vector2(x, 30), 300, 15, Color(GOLD, .9) if not run.free_pack_used else Color(INK, .6))
	for i in run.packs.size():
		var pk: Dictionary = run.packs[i]
		var at2 := Vector2(x, y0)
		x += BIG.x + gap
		add_socket(at2, not bool(pk.sold))
		if bool(pk.sold):
			continue
		var pc = offer_card({"type": "pack", "id": str(pk.id)}, at2, run.pack_cost(str(pk.id)), order)
		var pi: int = i
		pc.actions = [{"text": (D.t("打开   ✦ %d") % pc.price) if pc.price > 0 else D.t("打开"), "ok": pc.price_ok, "cb": func(): open_pack(pi, pc)}]
		pc.draggable = false
		pc.locked = bool(pk.get("locked", false))
		pc.lockable = true
		pc.set_meta("lock_pack", pi)
		pc.on_lock = func():
			run.toggle_lock_pack(pi)
			sync_locks()
			pc.juice("", Color(-1, 0, 0), .06)
			play("latch_click", -10.0)
		# TODO 486: a pack stands on the shelf at the size and line of the cards on offer (its lock and price tag where theirs are).
		order += 1
	build_state_strip()

func land() -> void:
	# The board hits its place: a thud, the stop shakes, dust off its top edge, and the offers form.
	panel_landed = true
	jiggle += 1.4
	play("drop_arrive", -4.0, .9)
	play("lever_slam", -12.0, .8)
	if game.field != null:
		game.field.trauma = minf(.5, game.field.trauma + .2)
	var dust := Control.new()
	dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dust.size = panel.size
	var bits: Array = []
	for k in 46:
		var p := Vector2(randf_range(30.0, panel.size.x - 30.0), 0.0)
		bits.append({"p": p, "v": Vector2(randf_range(-160, 160), randf_range(-260, -60)), "r": randf_range(1.2, 2.8)})
	var age := [0.0]
	dust.draw.connect(func():
		var k: float = age[0] / .7
		for b in bits:
			dust.draw_rect(Rect2(Vector2(b.p) - Vector2.ONE * float(b.r), Vector2.ONE * float(b.r) * 2.0), Color(1, 1, 1, .35 * (1.0 - k))))
	panel.add_child(dust)
	var tw: Tween = dust.create_tween()
	tw.tween_method(func(t: float):
		age[0] = t
		for b in bits:
			b.v = Vector2(b.v) + Vector2(0, 520.0) * (1.0 / 60.0)
			b.p = Vector2(b.p) + Vector2(b.v) * (1.0 / 60.0)
		dust.queue_redraw(), 0.0, .7, .7)
	tw.tween_callback(dust.queue_free)
	if game.ui_motion:
		get_tree().create_timer(.05).timeout.connect(func(): play("bonus_appear", -16.0, randf_range(.62, .7)))

func build_state_strip() -> void:
	# Along the board's foot: what you have, and the interest it will earn at the next fight's end
	# (one lamp per point, lit as far as the money reaches; the cap's lamps beyond stay dark).
	var cap: int = (D.INTEREST_CAP_BONDS if run.has("bonds") else D.INTEREST_CAP) + (2 if "interest" in run.orders else 0)
	var now: int = mini(cap, int(run.money / D.INTEREST_STEP))
	var strip := Control.new()
	strip.position = Vector2(250, 404)
	strip.size = Vector2(1020, 70)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(strip)
	strip.draw.connect(func():
		cap = (D.INTEREST_CAP_BONDS if run.has("bonds") else D.INTEREST_CAP) + (2 if "interest" in run.orders else 0)
		now = mini(cap, int(run.money / D.INTEREST_STEP))
		strip.draw_line(Vector2(0, 0), Vector2(strip.size.x, 0), Color(1, 1, 1, .06), 1.0)
		strip.draw_string(font, Vector2(0, 38), D.t("持有战备点"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .7))
		strip.draw_string(font, Vector2(110, 40), "✦ %d" % run.money, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GOLD)
		if run.round_index == 0:
			strip.draw_string(font, Vector2(260, 38), D.t("城市尺度不计利息"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .7))   # (TODO 478)
			return
		strip.draw_string(font, Vector2(260, 38), D.t("下一站利息"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .7))
		for k in cap:
			var c := Vector2(358.0 + k * 30.0, 32.0)
			var lit: bool = k < now
			if lit:
				strip.draw_circle(c, 10.0, Color(GOLD, .12 + .05 * sin(clock * 2.6 + k)))
			strip.draw_circle(c, 6.5, Color(GOLD, .9) if lit else Color(1, 1, 1, .1))
			strip.draw_string(font, c + Vector2(-10, 30), str((k + 1) * D.INTEREST_STEP), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Color(INK, .65 if lit else .3))
		strip.draw_string(font, Vector2(372.0 + cap * 30.0, 38), "+%d" % now, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD if now > 0 else Color(INK, .35))
		strip.draw_string(font, Vector2(430.0 + cap * 30.0, 38), D.t("每持有 %d 点可获 1 点利息 · 上限 %d") % [D.INTEREST_STEP, cap], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, .6)))
	buttons.append(strip)

func add_socket(at: Vector2, live: bool = true) -> void:
	# A socket on the board where a chip sits, and a trace from the left column into it.
	var r := Rect2(at - Vector2(10, 18), BIG + Vector2(20, 30))
	sockets.append({"r": r, "live": live})
	# (current runs from the board's foot, where your strip is, up into the socket)
	var tx: float = r.position.x + 30.0 + 14.0 * (traces.size() % 3)
	var bend_y: float = 370.0 + 8.0 * (traces.size() % 4)
	var foot_x: float = r.get_center().x + (traces.size() - 3) * 6.0
	traces.append(PackedVector2Array([Vector2(foot_x, PANEL.size.y + 36.0), Vector2(foot_x, bend_y + 20.0), Vector2(tx, bend_y), Vector2(tx, r.end.y)]))

func draw_board(pn: Control) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(.032, .032, .036, .97)
	s.set_corner_radius_all(26)
	pn.draw_style_box(s, Rect2(Vector2.ZERO, pn.size))
	pn.draw_rect(Rect2(Vector2(40, 0), Vector2(pn.size.x - 80, 2)), Color(rim, .3))
	# The board's grid of solder points.
	var y: float = 30.0
	while y < pn.size.y - 20.0:
		var x: float = 30.0
		while x < pn.size.x - 20.0:
			pn.draw_rect(Rect2(Vector2(x, y), Vector2(1.5, 1.5)), Color(1, 1, 1, .045))
			x += 24.0
		y += 24.0
	# Traces, each with a pulse of current running into its socket.
	for i in traces.size():
		var pts: PackedVector2Array = traces[i]
		var on: bool = bool(sockets[i].live) if i < sockets.size() else true
		pn.draw_polyline(pts, Color(1, 1, 1, .07 if on else .035), 2.0, true)
		if not on:
			continue
		var total: float = 0.0
		for j in range(1, pts.size()):
			total += pts[j - 1].distance_to(pts[j])
		var d: float = fmod(clock * 140.0 + i * 97.0, total + 220.0)
		var acc: float = 0.0
		for j in range(1, pts.size()):
			var seg: float = pts[j - 1].distance_to(pts[j])
			if seg > 0.0 and d >= acc and d <= acc + seg:
				var p: Vector2 = pts[j - 1].lerp(pts[j], (d - acc) / seg)
				pn.draw_circle(p, 2.2, Color(GOLD, .55))
				pn.draw_circle(p, 5.0, Color(GOLD, .08))
			acc += seg
		pn.draw_circle(pts[0], 3.0, Color(1, 1, 1, .12))
	# The sockets: a recess with pins along its long sides.
	var first_empty: bool = true
	for so in sockets:
		var r: Rect2 = so.r
		if not bool(so.live):
			# Taken: no black hole — a faint recess, the contacts left broken, its lamp out.
			var sb0 := StyleBoxFlat.new()
			sb0.bg_color = Color(0, 0, 0, .16)
			sb0.set_corner_radius_all(12)
			pn.draw_style_box(sb0, r)
			for k in 8:
				var px2: float = r.position.x + 22.0 + k * (r.size.x - 44.0) / 7.0
				if k % 3 != 1:
					pn.draw_rect(Rect2(Vector2(px2 - 3, r.position.y - 3), Vector2(6, 3)), Color(1, 1, 1, .06))
			pn.draw_circle(Vector2(r.position.x + 14.0, r.end.y - 12.0), 2.4, Color(1, 1, 1, .1))
			if first_empty:
				pn.draw_string(font, r.position + Vector2(0, r.size.y * .5 + 6.0), D.t("已取走"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, .14))
				first_empty = false
			continue
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, .35)
		sb.set_corner_radius_all(12)
		pn.draw_style_box(sb, r)
		pn.draw_line(r.position + Vector2(12, .5), Vector2(r.end.x - 12, r.position.y + .5), Color(0, 0, 0, .6), 1.0)  # (a recess, no frame)
		for k in 8:
			var px: float = r.position.x + 22.0 + k * (r.size.x - 44.0) / 7.0
			if k % 7 == 0:
				continue   # (the contacts stop short of the corners: a row of pins, not a frame)
			pn.draw_rect(Rect2(Vector2(px - 3, r.position.y - 3), Vector2(6, 4)), Color(1, 1, 1, .07))
			pn.draw_rect(Rect2(Vector2(px - 3, r.end.y - 1), Vector2(6, 4)), Color(1, 1, 1, .09))
		# Its lamp: lit while a chip stands in it, dark once it is taken.
		var lp := Vector2(r.position.x + 14.0, r.end.y - 12.0)
		if bool(so.live):
			pn.draw_circle(lp, 6.0, Color(GOLD, .1 + .06 * sin(clock * 3.0 + r.position.x)))
			pn.draw_circle(lp, 2.4, Color(GOLD, .8))
		else:
			pn.draw_circle(lp, 2.4, Color(1, 1, 1, .12))
			pn.draw_string(font, r.position + Vector2(0, r.size.y * .5 + 6.0), D.t("空"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 1, 1, .12))

func offer_card(card: Dictionary, at: Vector2, price: int, order: int, is_big := true):
	var c = RunCard.new()
	panel.add_child(c)
	c.setup(card, font, rim, is_big)
	c.position = at
	c.price = price
	c.price_ok = run.money >= price
	c.short_by = maxi(0, price - run.money)
	c.dim = not c.price_ok
	c.draggable = true
	c.on_click = func(): select(c)
	# One after another as the board arrives: each forms out of specks.
	c.born = -(.42 + order * .08) if first_open and game.ui_motion else 1.0
	return c

# --- picking a card up ---

func all_cards() -> Array:
	var out: Array = []
	for host in [panel, owned_row]:
		if is_instance_valid(host):
			for c in host.get_children():
				if c is RunCard:
					out.append(c)
	out.append_array(overlay_cards())   # (TODO 487: the pack's cards sit in holders on the veil)
	return out

func select(c) -> void:
	if busy:
		return
	if c.selected:
		c.selected = false
		play("card_pick", -16.0, .85)
		return
	for o in all_cards():
		o.selected = false
	c.selected = true
	c.juice("", Color(-1, 0, 0), .08)
	play("latch_click", -11.0, randf_range(.95, 1.05))

func _input(event: InputEvent) -> void:
	# TODO 487: Esc always cuts a pack's show short (to its end: nothing is lost)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not pshow.is_empty():
		skip_show()
		get_viewport().set_input_as_handled()
		return
	# A click on nothing puts down whatever is picked up.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for c in all_cards():
			if c.is_visible_in_tree() and c._has_point(c.get_local_mouse_position()):
				return
		for c in all_cards():
			c.selected = false

func _process(delta: float) -> void:
	clock += delta
	# The stop leans a little toward the pointer and shakes a touch on each press (decaying).
	var mouse: Vector2 = get_viewport().get_mouse_position() if RunCard.test_mouse == Vector2.INF else RunCard.test_mouse
	eased_mouse = eased_mouse.lerp(mouse, 1.0 - exp(-4.0 * delta))
	jiggle *= exp(-5.0 * delta)
	if game.ui_motion:
		position = (eased_mouse - size * .5) * .008 + Vector2(sin(clock * .913), sin(clock * .952)) * 1.2 + Vector2(sin(clock * 19.9), sin(clock * 21.9)) * 2.4 * jiggle
		rotation = .0006 * sin(clock * .3) + .0035 * jiggle * sin(clock * 39.9)
	if is_instance_valid(panel):
		panel.queue_redraw()
		if not panel_landed or absf(panel_v) > 1.0 or absf(panel.position.y - PANEL.position.y) > .5:
			var off: float = panel.position.y - PANEL.position.y
			panel_v += (-off * 260.0 - panel_v * 15.0) * delta
			var was_below: bool = off > 0.0
			panel.position.y += panel_v * delta
			if not panel_landed and was_below and panel.position.y - PANEL.position.y <= 0.0:
				land()
			if panel_landed and absf(panel_v) < 4.0 and absf(panel.position.y - PANEL.position.y) < .6:
				panel.position.y = PANEL.position.y
				panel_v = 0.0
	for b in buttons:
		if is_instance_valid(b):
			b.queue_redraw()
	# The card under the pointer leads; the others on the same surface step back.
	var host: Node = overlay if is_instance_valid(overlay) else panel
	if not is_instance_valid(host):
		return
	var cards: Array = overlay_cards() if host == overlay else host.get_children().filter(func(c): return c is RunCard)
	var any_hot: bool = cards.any(func(c): return c.hot > .5 or c.dragging)
	drop_glow = move_toward(drop_glow, 1.0 if cards.any(func(c): return c.dragging and c.on_drop.is_valid()) else 0.0, delta * 6.0)
	for c in cards:
		c.recede = move_toward(c.recede, 1.0 if any_hot and c.hot < .5 and not c.dragging else 0.0, .1)
	if is_instance_valid(hint):
		# The hint steps aside while a chip's words are up over it (or one is being moved).
		var covered: bool = owned_chips().any(func(o): return o.hot > .05 or o.dragging) or cards.any(func(o): return o.dragging)
		hint.modulate.a = move_toward(hint.modulate.a, 0.0 if covered else 1.0, delta * 8.0)

func rebuild() -> void:
	build()
	game.refresh_status()
	game.autosave()   # (TODO 466: what was bought, sold or moved is kept)

# --- buying ---

func buy_item(slot: int, c) -> void:
	var s: Dictionary = run.shop[slot]
	var price: int = run.price_now(s.card)
	if run.money < price:
		deny(c)
		return
	if run.needs_slot(s.card):
		ask_replace(s.card, func(rep: int):
			if run.buy(slot, rep):
				game.sim.sync_loadout()
				play("purchase")
			close_overlay())
		return
	if run.buy(slot):
		game.sim.sync_loadout()
		bought(c, price)

func dismantle_item(slot: int, c) -> void:
	if busy or not run.dismantle(slot):
		deny(c)
		return
	play("coin", -6.0, randf_range(.95, 1.05))
	jiggle += .7
	pulse_cash()
	game.refresh_status()
	if is_instance_valid(c):
		c.juice("+✦%d" % run.sell_value(c.card), GOLD, .12)
		c.break_up()
	busy = true
	get_tree().create_timer(.4).timeout.connect(func():
		if is_instance_valid(self):
			rebuild())

func armor_warn(card: Dictionary) -> String:
	# The heavy-armour line on a gun's hover (TODO 462): only when this scale's colossus carries
	# the rule and the gun's one hit, the chips as they stand, falls short. No figures.
	match str(card.get("type", "")):
		"weapon":
			return RunCard.WARN if RunModules.armor_short(run, int(card.idx)) else ""
		"body":
			var st: int = int(card.stage)
			var sl: int = int(card.slot)
			return RunCard.WARN if RunModules.armor_short(run, game.sim.body_gun(st, sl), game.sim.body_hit_base(st, sl)) else ""
	return ""

func buy_order(c) -> void:
	var price: int = run.order_price()
	if run.buy_order():
		game.sim.sync_loadout()
		bought(c, price)
	else:
		deny(c)

func repair() -> void:
	if run.buy_repair():
		play("purchase")
		jiggle += .5
		pulse_cash()
		rebuild()

func refresh() -> void:
	if busy or is_instance_valid(overlay):
		return
	if not run.refresh_shop():
		play("ui_deny")
		return
	# The old offers break into specks; the new ones form in their sockets.
	busy = true
	play("card_miss", -12.0, .9)
	pulse_cash()
	for c in panel.get_children():
		if c is RunCard:
			c.break_up()
	game.refresh_status()
	get_tree().create_timer(.36).timeout.connect(func():
		if not is_instance_valid(self):
			return
		build()
		for c in panel.get_children():
			if c is RunCard:
				c.born = -(.04 + .08 * float(c.get_index() % 5))
		play("bonus_appear", -16.0, randf_range(.62, .7)))

func bought(c, price: int) -> void:
	# The card springs up into your row and plugs in; the money counter takes the hit.
	play("purchase")
	jiggle += .7
	pulse_cash()
	game.refresh_status()
	if c == null or not is_instance_valid(c) or not game.ui_motion:
		play("plug_in", -8.0)
		rebuild()
		return
	busy = true
	c.selected = false
	c.actions = []
	c.popup_on = false
	c.price = -1
	c.dragging = false
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.spray(16, GOLD, 110.0)
	c.juice("-✦%d" % price if price > 0 else "", GOLD, .12)
	c.base_z = 30
	if c.has_meta("rest_y"):
		c.remove_meta("rest_y")
	var kind: String = str(c.card.type)
	var old: Array = owned_chips()
	var into = null          # an upgrade: the gun's own chip it merges into
	var dest_local := Vector2(VW * .5, -60.0)   # (strip space) an order flies up and breaks
	var to_size := mod_size()
	if kind == "upgrade":
		for o in old:
			if str(o.card.type) == "weapon" and int(o.card.idx) == int(c.card.idx):
				into = o
				dest_local = o.home if o.home != Vector2.INF else o.position
				to_size = GUN
	elif kind == "weapon":
		dest_local = gun_at(run.weapons.size() - 1)
		to_size = GUN
	elif kind == "module":
		dest_local = mod_at(run.modules.size() - 1)
	elif kind == "body":
		dest_local = body_at(run.bodies.size() - 1)
		to_size = BODY
	elif kind == "body_up":
		for o in old:
			if str(o.card.type) == "body" and int(o.card.stage) == int(c.card.stage) and int(o.card.slot) == int(c.card.slot):
				into = o
				dest_local = o.home if o.home != Vector2.INF else o.position
				to_size = BODY
	# The card shrinks to a chip on the way down.
	c.big = false
	var tw: Tween = c.create_tween()
	tw.tween_method(func(v: Vector2): c.resize(v), c.size, to_size, .3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var dest_global: Vector2 = owned_row.get_global_transform() * dest_local
	c.home = c.get_parent().get_global_transform().affine_inverse() * dest_global
	get_tree().create_timer(.42).timeout.connect(func():
		if not is_instance_valid(self):
			return
		if into != null and is_instance_valid(into):
			# Merged: the gun's chip takes the level with a jump.
			into.juice("Lv%d" % (run.weapon_level(int(c.card.idx)) if kind == "upgrade" else run.body_level(int(c.card.stage), int(c.card.slot))), GOLD, .16)
			into.spray(18, GOLD, 120.0)
			play("upgrade", -6.0)
			if is_instance_valid(c):
				c.queue_free()
			get_tree().create_timer(.45).timeout.connect(func():
				if is_instance_valid(self):
					rebuild())
			return
		if kind == "order" and is_instance_valid(c):
			c.break_up()
		play("plug_in", -8.0)
		rebuild())

func deny(c) -> void:
	if c != null and is_instance_valid(c):
		c.juice(D.t("战备点不足"), Color(1, .5, .45), .08)
	play("ui_deny")

func pulse_cash() -> void:
	var t = game.get("cash_text")
	if t == null or not is_instance_valid(t):
		return
	t.pivot_offset = t.size * Vector2(1.0, .5)
	t.scale = Vector2.ONE * 1.3
	var tw: Tween = t.create_tween()
	tw.tween_property(t, "scale", Vector2.ONE, .35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# --- a pack: tear it open, take one of what it shows (or none) ---

func pack_title(id: String) -> String:
	return D.t("「%s」· 任选 1 项") % str(D.PACKS.get(id, {}).get("name", D.t("补充包")))

func sync_locks() -> void:
	# The one lock may have moved: every card on the board shows what the run says.
	for c in panel.get_children():
		if c is RunCard:
			if c.has_meta("lock_slot"):
				c.locked = bool(run.shop[int(c.get_meta("lock_slot"))].locked)
			elif c.has_meta("lock_pack"):
				c.locked = bool(run.packs[int(c.get_meta("lock_pack"))].get("locked", false))
			c.queue_redraw()
	game.autosave()

func open_pack(i: int, c) -> void:
	var choices: Array = run.buy_pack(i)
	if choices.is_empty():
		deny(c)
		return
	play("purchase")
	jiggle += .6
	pulse_cash()
	game.refresh_status()
	if c != null and is_instance_valid(c):
		pack_from = get_global_transform().affine_inverse() * c.get_global_rect().get_center()
		c.break_up()
	game.autosave()   # (paid and torn: what it shows is kept with the run)
	tear_open(str(run.open_pack), run.open_cards)

# --- the pack's pshow (TODO 487): every move is a function of one clock t, eased, frame by frame; a
# click (or Esc) jumps the clock to the end, so skipping never loses anything. The run is changed
# before any of it plays: the pshow is only how it looks. ---

const PackArt = preload("res://scripts/run/run_pack_art.gd")
const Pack3D = preload("res://scripts/run/run_pack_3d.gd")   # TODO 489: the crystal in 3D, one live viewport while a pack opens
const VP_PX := 346   # the opening's 3D view, rendered at the size it is shown (SHOW_R x 3.08: no rescaling)
const SHOW_C := Vector2(800.0, 330.0)   # where the crystal splits
const SHOW_R := 112.0
const T_FLY := .55      # the crystal comes off the shelf to the middle
const T_SPLIT := .95    # ... shakes harder and harder, then splits
const T_OUT := 1.1     # the first card leaves the light
const T_GAP := .11      # each next card this much later
const T_CARD := .56     # a card's flight to its place
var pack_from: Vector2 = Vector2(1280.0, 380.0)
var pshow: Dictionary = {}      # the show now playing (empty: none)

func tear_open(id: String, cards: Array) -> void:
	# The crystal leaves the shelf for the middle of the dark, shakes, splits at its gold girdle with a
	# flash, and the cards fly out of the light one after another to their places.
	overlay = veil()
	var stage := Control.new()
	stage.size = Vector2(VW, VH)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(stage)
	var parts: Dictionary = build_choices(overlay, pack_title(id), cards)
	if not game.ui_motion:
		return
	var n: int = parts.cards.size()
	var sparks: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + n
	for k in 64:
		var a: float = -PI * .5 + rng.randf_range(-1.35, 1.35)
		sparks.append({"x": rng.randf_range(-SHOW_R * .7, SHOW_R * .7), "v": Vector2.from_angle(a) * rng.randf_range(160.0, 560.0), "life": rng.randf_range(.45, 1.05), "w": rng.randf_range(1.4, 3.2)})
	pshow = {"kind": "open", "t": 0.0, "end": T_OUT + (n - 1) * T_GAP + T_CARD + .25, "id": id, "stage": stage, "parts": parts,
		"sparks": sparks, "fired": {}, "rings": [], "vp": null, "cr": null}
	if Pack3D.live():
		# the crystal itself, live: one viewport for the opening, on a layer of its own over the light
		# (ordinary blending: the glows behind it never wash it out)
		var vp3: SubViewport = Pack3D.stage(Vector2i(VP_PX, VP_PX), 6.6)
		stage.add_child(vp3)
		var cr3: Node3D = Pack3D.build(id)
		vp3.add_child(cr3)
		var layer := TextureRect.new()
		layer.texture = vp3.get_texture()
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		var lm := ShaderMaterial.new()
		var lsh := Shader.new()
		lsh.code = Pack3D.LIVE_ALPHA
		lm.shader = lsh
		layer.material = lm
		overlay.add_child(layer)
		overlay.move_child(layer, stage.get_index() + 1)
		pshow.vp = vp3
		pshow.cr = cr3
		pshow["layer"] = layer
	for k in n:
		var c = parts.cards[k]
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE   # (no picking until it has landed)
		c.set_meta("land", parts.carriers[k].position)
	for f in parts.fade:
		f.modulate.a = 0.0
	stage.draw.connect(func(): draw_show(stage))
	overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and not pshow.is_empty():
			skip_show())
	play("latch_click", -8.0, .8)
	busy = true
	show_step(0.0)
	var tw: Tween = stage.create_tween()
	tw.tween_method(func(v: float): show_step(v), 0.0, float(pshow.end), float(pshow.end))
	tw.tween_callback(func(): end_show())
	pshow["tw"] = tw

func skip_show() -> void:
	# A click jumps the clock to the end of whichever show is on (TODO 516: the opening and the flight into the
	# strip share the overlay and its click; each is stepped by its own function).
	if pshow.is_empty():
		return
	if pshow.has("tw") and is_instance_valid(pshow.tw):
		pshow.tw.kill()
	match str(pshow.get("kind", "")):
		"open":
			show_step(float(pshow.end))
		"install":
			install_step(float(pshow.end))
	end_show()

func end_show() -> void:
	if pshow.is_empty():
		return
	var kind: String = str(pshow.kind)
	var done: Callable = pshow.get("done", Callable())
	pshow = {}
	busy = false
	if kind == "open":
		if is_instance_valid(overlay):
			for c in overlay_cards():
				c.mouse_filter = Control.MOUSE_FILTER_STOP
	if done.is_valid():
		done.call()

func ease_back(u: float, s: float = 1.6) -> float:
	var v: float = u - 1.0
	return 1.0 + v * v * ((s + 1.0) * v + s)

func ease_expo(u: float) -> float:
	return 1.0 if u >= 1.0 else 1.0 - pow(2.0, -10.0 * u)

func bez(a: Vector2, b: Vector2, c: Vector2, u: float) -> Vector2:
	return a.lerp(b, u).lerp(b.lerp(c, u), u)

func card_path(k: int, n: int, land: Vector2) -> Array:
	# from the light in the gap, up and out on a curve, down onto its place
	var from := SHOW_C + Vector2((float(k) - (n - 1) * .5) * 26.0, -10.0)
	var mid := (from + land) * .5 + Vector2((land.x - from.x) * .2, -190.0)
	return [from, mid, land]

func show_step(t: float) -> void:
	# Everything the opening shows at time t (the stage draws the light; the cards are moved here).
	if pshow.is_empty() or str(pshow.get("kind", "")) != "open":
		return
	pshow.t = t
	var parts: Dictionary = pshow.parts
	var n: int = parts.cards.size()
	var fired: Dictionary = pshow.fired
	# the dark comes down over the stop
	var veil_rect: ColorRect = overlay.get_child(0) if is_instance_valid(overlay) and overlay.get_child_count() > 0 else null
	if veil_rect != null:
		veil_rect.color.a = .98 * ease_expo(clampf(t / .3, 0.0, 1.0))
	if pshow.get("cr") != null and is_instance_valid(pshow.cr):
		# turning slowly, faster and faster as it charges, the core brightening; split at the girdle
		var cp: float = clampf((t - T_FLY) / (T_SPLIT - T_FLY), 0.0, 1.0)
		var open3: float = ease_expo(clampf((t - T_SPLIT) / .4, 0.0, 1.0))
		Pack3D.pose(pshow.cr, .9 * t + 4.5 * pow(cp, 2.5), .12, open3, .5 + 1.1 * cp)
		var cf: Dictionary = crystal_frame(t)
		var layer: TextureRect = pshow.layer
		layer.position = Vector2(cf.at) - Vector2.ONE * float(cf.size) * .5
		layer.size = Vector2.ONE * float(cf.size)
		layer.modulate.a = float(cf.fade)
		layer.visible = float(cf.fade) > 0.0
		if float(cf.fade) <= 0.0:
			pshow.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED   # (gone: stop rendering it)
	if t >= T_SPLIT and not fired.has("split"):
		fired["split"] = true
		jiggle += 1.9
		play("bonus_appear", -9.0, .66)
		play("plug_in", -14.0, .7)
	for k in n:
		var holder: Control = parts.carriers[k]
		var c = parts.cards[k]
		var u: float = clampf((t - T_OUT - k * T_GAP) / T_CARD, 0.0, 1.0)
		var land: Vector2 = c.get_meta("land")
		var path: Array = card_path(k, n, land)
		holder.position = bez(path[0], path[1], path[2], ease_back(u, 1.25))
		holder.scale = Vector2.ONE * lerpf(.18, 1.0, clampf(ease_back(u, 1.9), 0.0, 1.2))
		var rot0: float = (float(k) - (n - 1) * .5) * .55
		holder.rotation = rot0 * pow(1.0 - u, 2.0) * cos(u * 9.0)
		holder.modulate.a = smoothstep(0.0, .18, u)
		if u >= 1.0 and not fired.has("land%d" % k):
			fired["land%d" % k] = true
			pshow.rings.append({"at": land, "t": t})
			if is_instance_valid(c):
				c.spray(14, GOLD, 90.0)
				c.juice("", GOLD, .06)
			jiggle += .18
			play("card_pick", -16.0, .9 + .08 * k)
	# the words and the button once the cards are down
	var words: float = smoothstep(float(pshow.end) - .3, float(pshow.end), t)
	for f in parts.fade:
		if is_instance_valid(f):
			f.modulate.a = words
	if is_instance_valid(pshow.stage):
		pshow.stage.queue_redraw()

func draw_show(ci: Control) -> void:
	if pshow.is_empty() or str(pshow.kind) != "open":
		return
	var t: float = float(pshow.t)
	var id: String = str(pshow.id)
	var cf: Dictionary = crystal_frame(t)
	var u: float = clampf(t / T_FLY, 0.0, 1.0)
	var lift := (pack_from + SHOW_C) * .5 + Vector2(-60.0, -230.0)
	var at: Vector2 = cf.at
	var r: float = cf.r
	if u < 1.0:
		# its wake on the way in
		var prev: Vector2 = at
		for j in range(1, 8):
			var uj: float = clampf(u - j * .045, 0.0, 1.0)
			var q: Vector2 = bez(pack_from, lift, SHOW_C, 1.0 - pow(1.0 - uj, 3.0))
			var a3: float = (1.0 - float(j) / 8.0) * (1.0 - u)
			ci.draw_line(prev, q, Color(GOLD, .5 * a3), 4.0 * a3 + 1.0, true)
			prev = q
	# the charge: a shake that grows to the split, the girdle warming, motes rising off it
	var charge: float = float(cf.charge)
	var open: float = float(cf.open)
	var fade: float = float(cf.fade)
	var waist_y: float = at.y + float(PackArt.SHAPES[PackArt.kind_of(id)].waist) * r
	var vp3 = pshow.get("vp")
	var size3: float = float(cf.size)
	var o3: Vector2 = at - Vector2.ONE * size3 * .5
	var pts3: Dictionary = {}
	if vp3 != null and is_instance_valid(vp3):
		pts3 = Pack3D.points_2d(vp3, pshow.cr)
		waist_y = o3.y + float(pts3.girdle.y) / float(VP_PX) * size3
	if charge > 0.0:
		ci.draw_texture_rect(GLOW_TEX, Rect2(Vector2(at.x, waist_y) - Vector2(r * 1.1, r * .55), Vector2(r * 2.2, r * 1.1)), false, Color(1, .85, .5, .2 * charge))
		for k in 10:
			var ph: float = fposmod(t * 1.4 + k * .137, 1.0)
			var mx: float = at.x + (fposmod(k * .618, 1.0) - .5) * r * 1.4
			ci.draw_circle(Vector2(mx, waist_y - ph * 90.0), 1.6, Color(GOLD, (1.0 - ph) * charge * .8))
	if fade > 0.0:
		if not pts3.is_empty():
			# (the crystal itself is on its own layer above this one; here only its glint)
			Pack3D.glint(ci, o3 + Vector2(pts3.tip) / float(VP_PX) * size3, r * .16, fade * (1.0 - open))
		else:
			PackArt.draw(ci, id, at, r, open, true, fade)
	# the split: a white flash over everything, a burst of sparks from the gap, and the light standing in it
	var since: float = t - T_SPLIT
	if since >= 0.0:
		var gap := Vector2(SHOW_C.x, waist_y)
		var fl: float = 1.0 - ease_expo(clampf(since / .4, 0.0, 1.0))
		ci.draw_texture_rect(GLOW_TEX, Rect2(gap - Vector2(700, 520), Vector2(1400, 1040)), false, Color(1, .96, .86, .28 * fl))   # (a soft flash: no edge)
		# the shock: a thin ring racing out
		var sk: float = clampf(since / .38, 0.0, 1.0)
		if sk < 1.0:
			ci.draw_arc(gap, lerpf(SHOW_R * 1.3, SHOW_R * 2.4, ease_expo(sk)), 0, TAU, 96, Color(1, .78, .32, .6 * (1.0 - sk)), 3.0 * (1.0 - sk) + 1.0, true)   # (outside the crystal: it never covers it)
		var beam: float = (1.0 - smoothstep(.2, 1.1, since)) * smoothstep(0.0, .06, since)
		ci.draw_texture_rect(GLOW_TEX, Rect2(gap - Vector2(300, 120), Vector2(600, 240)), false, Color(1, .86, .5, .4 * beam))
		ci.draw_line(gap + Vector2(-SHOW_R * 1.2 * open, 0), gap + Vector2(SHOW_R * 1.2 * open, 0), Color(1, .95, .8, .9 * beam), 2.0, true)
		for sp in pshow.sparks:
			var life: float = float(sp.life)
			if since > life:
				continue
			var k2: float = 3.2
			var v: Vector2 = sp.v
			var p: Vector2 = gap + Vector2(float(sp.x), 0) + v * (1.0 - exp(-k2 * since)) / k2 + Vector2(0, 260.0) * since * since * .5
			var vel: Vector2 = v * exp(-k2 * since) + Vector2(0, 260.0) * since
			var a: float = pow(1.0 - since / life, 1.5)
			ci.draw_line(p, p - vel.normalized() * minf(40.0, vel.length() * .07 + 4.0), Color(GOLD, .95 * a), float(sp.w), true)
			if float(sp.w) > 2.6:
				ci.draw_circle(p, float(sp.w) * .6, Color(1, .95, .8, .9 * a))
	# each card's trail while it flies, its ring when it lands
	var parts: Dictionary = pshow.parts
	var n: int = parts.cards.size()
	for k in n:
		var c = parts.cards[k]
		if not is_instance_valid(c):
			continue
		var uk: float = (t - T_OUT - k * T_GAP) / T_CARD
		if uk <= 0.0 or uk >= 1.15:
			continue
		var path: Array = card_path(k, n, c.get_meta("land"))
		var prev: Vector2 = bez(path[0], path[1], path[2], ease_back(clampf(uk, 0.0, 1.0), 1.25))
		for j in range(1, 9):
			var uj: float = clampf(uk - j * .035, 0.0, 1.0)
			var q: Vector2 = bez(path[0], path[1], path[2], ease_back(uj, 1.25))
			var a2: float = (1.0 - float(j) / 9.0) * (1.0 - smoothstep(.8, 1.15, uk))
			ci.draw_line(prev, q, Color(GOLD, .55 * a2), 5.0 * a2 + 1.0, true)
			prev = q
		if uk < 1.0:
			var head: Vector2 = bez(path[0], path[1], path[2], ease_back(uk, 1.25))
			ci.draw_texture_rect(GLOW_TEX, Rect2(head - Vector2.ONE * 90.0, Vector2.ONE * 180.0), false, Color(1, .86, .5, .3 * (1.0 - uk)))
	for rg in pshow.rings:
		var rt: float = (t - float(rg.t)) / .4
		if rt < 0.0 or rt > 1.0:
			continue
		var e: float = ease_expo(rt)
		ci.draw_arc(rg.at, lerpf(60.0, 200.0, e), 0, TAU, 64, Color(GOLD, .9 * (1.0 - e)), 3.0 * (1.0 - e) + 1.0, true)
		ci.draw_texture_rect(GLOW_TEX, Rect2(Vector2(rg.at) - Vector2(170, 95), Vector2(340, 190)), false, Color(1, .86, .5, .35 * (1.0 - e)))

func crystal_frame(t: float) -> Dictionary:
	# Where the opening's crystal is at time t: off the shelf on a curve (growing with a little
	# overshoot), shaking harder up to the split, both halves fading together soon after it.
	var u: float = clampf(t / T_FLY, 0.0, 1.0)
	var lift := (pack_from + SHOW_C) * .5 + Vector2(-60.0, -230.0)
	var at: Vector2 = bez(pack_from, lift, SHOW_C, 1.0 - pow(1.0 - u, 3.0))
	var r: float = SHOW_R * lerpf(.22, 1.0, clampf(ease_back(u, 1.7), 0.0, 1.15))
	var charge: float = clampf((t - T_FLY) / (T_SPLIT - T_FLY), 0.0, 1.0) if t < T_SPLIT else 0.0
	at += Vector2(sin(t * 71.0), cos(t * 83.0) * .5) * 7.0 * charge * charge
	return {"at": at, "r": r, "size": r * 3.08, "charge": charge, "open": ease_expo(clampf((t - T_SPLIT) / .4, 0.0, 1.0)),
		"fade": 1.0 - smoothstep(T_SPLIT + .15, T_SPLIT + .55, t)}

func build_choices(parent: Control, title: String, choices: Array) -> Dictionary:
	# The pack's cards side by side, each in a holder (the pshow moves, turns and scales the holder; the
	# card itself keeps its own hover and float). Returns {cards, carriers, fade: the words and the button}.
	var out := {"cards": [], "carriers": [], "fade": []}
	out.fade.append(label(parent, title, Vector2(0, 170), VW, 30, INK, true, HORIZONTAL_ALIGNMENT_CENTER))
	var w: float = 290.0
	var gap: float = 44.0
	var x0: float = VW * .5 - (choices.size() * w + (choices.size() - 1) * gap) * .5
	for k in choices.size():
		var card: Dictionary = choices[k].duplicate()
		if str(card.type) == "upgrade":
			card["level"] = run.weapon_level(int(card.idx))
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2(x0 + k * (w + gap) + w * .5, 320.0 + 75.0)
		parent.add_child(holder)
		var c = RunCard.new()
		holder.add_child(c)
		c.setup(card, font, rim, true)
		c.resize(Vector2(290, 150))
		c.position = -c.size * .5
		c.home = c.position
		c.born = 1.0
		var pick: Dictionary = choices[k]
		c.actions = [{"text": D.t("领取"), "ok": true, "cb": func(): take(pick, c)}]
		c.on_click = func(): select(c)
		out.cards.append(c)
		out.carriers.append(holder)
	var refund_line: Label = label(parent, D.t("点击卡片，再点击「领取」确认。放弃领取也不退款。"), Vector2(0, 560), VW, 15, Color(INK, .5), false, HORIZONTAL_ALIGNMENT_CENTER)
	refund_line.visible = not run.pack_free   # (TODO 502/503: a pack a pressed fight dropped cost nothing: no line about money)
	out.fade.append(refund_line)
	var refuse: String = D.t("放弃领取 · 不退款")
	if run.pack_free:
		refuse = refuse.split(" · ")[0]   # (TODO 505: a free pack's button says no more than that)
	out.fade.append(action(parent, refuse, "", Vector2(VW * .5 - 110, 676), Vector2(220, 48), func():
		if not pshow.is_empty():
			return
		run.close_pack()
		close_overlay(), true))
	return out

func overlay_cards() -> Array:
	# the cards on the veil: its own, and the pack's in their holders
	var out: Array = []
	if is_instance_valid(overlay):
		for h in overlay.get_children():
			if h is RunCard:
				out.append(h)
			elif h is Control and not (h is Button):
				for c in h.get_children():
					if c is RunCard:
						out.append(c)
	return out

func show_choices(title: String, choices: Array, animate: bool = true) -> void:
	overlay = veil()
	build_choices(overlay, title, choices)

func take(card: Dictionary, from = null) -> void:
	if not pshow.is_empty():
		return
	if run.needs_slot(card):
		ask_replace(card, func(rep: int):
			if run.apply_card(card, rep):
				game.sim.sync_loadout()
				run.close_pack()
				game.autosave()
				install(card, null, rep)
			else:
				close_overlay())
		return
	if run.apply_card(card):
		game.sim.sync_loadout()
		run.close_pack()
		game.autosave()   # (TODO 487: the run is settled before the card flies; the flight is only the look)
		install(card, from, -1)
		return
	close_overlay()

# --- the chosen card goes in (TODO 487): it flies on a curve to where it belongs — a gun to its gun
# socket, a chip to its socket on the strip, an upgrade into its gun — the others break up, the stop
# comes back from under the dark, and the socket lights when it lands. ---

const T_INSTALL := .62

func install_target(card: Dictionary, rep: int) -> Dictionary:
	# Where the card lands, in this node's space: {at: the socket's middle, size, merge: an upgrade}
	var at := Vector2(VW * .5, STRIP_Y + OWNED_Y)
	var sz: Vector2 = mod_size()
	var merge: bool = false
	match str(card.type):
		"weapon", "upgrade":
			var j: int = rep
			if j < 0:
				for q in run.weapons.size():
					if int(run.weapons[q].idx) == int(card.idx):
						j = q
			at = gun_at(maxi(0, j))
			sz = GUN
			merge = str(card.type) == "upgrade"
		"module":
			var i: int = rep if rep >= 0 else run.modules.find(str(card.id))
			at = mod_at(maxi(0, i))
		"body", "body_up":
			var b: int = rep
			if b < 0:
				for q in run.bodies.size():
					if int(run.bodies[q].stage) == int(card.stage) and int(run.bodies[q].slot) == int(card.slot):
						b = q
			at = body_at(maxi(0, b))
			sz = BODY
			merge = str(card.type) == "body_up"
	return {"at": Vector2(0, STRIP_Y) + at + sz * .5, "size": sz, "merge": merge}

func install(card: Dictionary, from, rep: int) -> void:
	if not game.ui_motion or not is_instance_valid(overlay):
		play("upgrade" if str(card.type) in ["upgrade", "body_up"] else "plug_in", -8.0)
		close_overlay()
		land_flash(card)
		return
	var tgt: Dictionary = install_target(card, rep)
	# the card that flies: the one picked, or (after a replace question) a fresh one in the middle
	var holder: Control
	var c = from
	if c != null and is_instance_valid(c) and c.get_parent() is Control and c.get_parent() != overlay:
		holder = c.get_parent()
	else:
		holder = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2(VW * .5, 395.0)
		overlay.add_child(holder)
		c = RunCard.new()
		holder.add_child(c)
		c.setup(card, font, rim, true)
		c.resize(Vector2(290, 150))
		c.position = -c.size * .5
		c.home = c.position
		c.born = 1.0
	c.selected = false
	c.actions = []
	c.popup_on = false
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.spray(16, GOLD, 110.0)
	c.juice("", GOLD, .1)
	# the rest break up; the words and the button go; the stop comes back under the dark
	var shards: Array = []
	var srng := RandomNumberGenerator.new()
	srng.seed = 487
	for o in overlay_cards():
		if o != c and is_instance_valid(o):
			# the others come apart into fine line shards and sink away (no dissolve: the card's edge would flare)
			o.mouse_filter = Control.MOUSE_FILTER_IGNORE
			o.actions = []
			var oc: Vector2 = o.get_parent().position
			o.get_parent().visible = false   # (gone at once: its shards carry it away)
			for q in 30:
				var p0: Vector2 = oc + Vector2(srng.randf_range(-140, 140), srng.randf_range(-70, 70))
				shards.append({"p": p0, "v": (p0 - oc).normalized() * srng.randf_range(60, 200) + Vector2(0, srng.randf_range(-60, 20)),
					"a": srng.randf_range(0, TAU), "spin": srng.randf_range(-6, 6), "len": srng.randf_range(5, 14), "life": srng.randf_range(.18, .32), "gold": srng.randf() < .25})
			var oh: Control = o.get_parent()
			var tw1: Tween = oh.create_tween().set_parallel(true)
			tw1.tween_property(oh, "modulate:a", 0.0, .22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw1.tween_property(oh, "scale", Vector2.ONE * .86, .3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
			tw1.tween_property(oh, "position:y", oh.position.y + 24.0, .3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for ch in overlay.get_children():
		if ch is Label or ch is Button:
			var tw0: Tween = ch.create_tween()
			tw0.tween_property(ch, "modulate:a", 0.0, .18)
	if is_instance_valid(panel):
		panel.visible = true
	if is_instance_valid(owned_row):
		owned_row.visible = true
	# the card shrinks to a chip on the way; it ends its flight on the socket
	c.big = false
	var start: Vector2 = holder.position
	var end: Vector2 = tgt.at
	var ctrl := (start + end) * .5 + Vector2((end.x - start.x) * .15, -260.0)
	var stage := Control.new()
	stage.size = Vector2(VW, VH)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(stage)
	overlay.move_child(stage, 1)
	pshow = {"kind": "install", "t": 0.0, "end": T_INSTALL + .5, "fired": {}, "shards": shards, "card": card, "holder": holder, "c": c, "start": start, "ctrl": ctrl,
		"end_at": end, "size0": c.size, "size1": tgt.size, "merge": tgt.merge, "stage": stage, "rep": rep}
	pshow["done"] = func(): install_done(card)
	stage.draw.connect(func(): draw_install(stage))
	busy = true
	play("card_pick", -12.0, .8)
	var tw: Tween = stage.create_tween()
	tw.tween_method(func(v: float): install_step(v), 0.0, float(pshow.end), float(pshow.end))
	tw.tween_callback(func(): end_show())
	pshow["tw"] = tw

func install_step(t: float) -> void:
	if pshow.is_empty() or str(pshow.get("kind", "")) != "install":
		return
	pshow.t = t
	var u: float = clampf(t / T_INSTALL, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - u, 3.0)
	var holder: Control = pshow.holder
	var c = pshow.c
	if is_instance_valid(holder):
		var p: Vector2 = bez(pshow.start, pshow.ctrl, pshow.end_at, e)
		var p2: Vector2 = bez(pshow.start, pshow.ctrl, pshow.end_at, minf(1.0, e + .02))
		holder.position = p
		# leans into its flight, settles flat as it drops in
		holder.rotation = clampf((p2.x - p.x) * .02, -.35, .35) * (1.0 - u)
		holder.scale = Vector2.ONE * (1.0 + .08 * sin(u * PI))
	if is_instance_valid(c):
		c.resize(Vector2(pshow.size0).lerp(pshow.size1, smoothstep(.6, .97, u)))   # (it keeps its face until it nears the socket)
		c.position = -c.size * .5
		c.home = c.position
		c.vel = Vector2.ZERO
	var veil_rect: ColorRect = overlay.get_child(0) if is_instance_valid(overlay) and overlay.get_child_count() > 0 else null
	if veil_rect != null:
		veil_rect.color.a = .98 * (1.0 - smoothstep(.42, .95, t / T_INSTALL))   # (the others are gone first, then the stop comes up slowly)
	# the neighbours on the strip make room as it comes in, and settle back
	var near: float = smoothstep(.55, .9, u) * (1.0 - smoothstep(.95, 1.25, t / T_INSTALL))
	if is_instance_valid(owned_row):
		for o in owned_row.get_children():
			if o is RunCard and o.home != Vector2.INF:
				var mid: Vector2 = o.home + o.size * .5 + Vector2(0, STRIP_Y)
				var dx: float = mid.x - float(pshow.end_at.x)
				if not o.has_meta("home0"):
					o.set_meta("home0", o.home)
				var h0: Vector2 = o.get_meta("home0")
				mid = h0 + o.size * .5 + Vector2(0, STRIP_Y)
				dx = mid.x - float(pshow.end_at.x)
				if absf(dx) > 4.0 and absf(dx) < 260.0 and absf(mid.y - float(pshow.end_at.y)) < 40.0:
					o.home.x = h0.x + signf(dx) * 14.0 * near
	if u >= 1.0 and not pshow.fired.has("in"):
		pshow.fired["in"] = true
		if int(pshow.rep) >= 0 and is_instance_valid(owned_row):
			# a replace: the chip that was in the socket breaks up under it
			for o in owned_row.get_children():
				if o is RunCard and o.has_meta("home0") == false and (Vector2(0, STRIP_Y) + o.position + o.size * .5).distance_to(pshow.end_at) < 12.0:
					o.break_up()
		jiggle += .5
		play("upgrade" if bool(pshow.merge) else "plug_in", -7.0)
	if is_instance_valid(pshow.stage):
		pshow.stage.queue_redraw()

func draw_install(ci: Control) -> void:
	if pshow.is_empty() or str(pshow.kind) != "install":
		return
	var t: float = float(pshow.t)
	var u: float = clampf(t / T_INSTALL, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - u, 3.0)
	# its trail
	var prev: Vector2 = bez(pshow.start, pshow.ctrl, pshow.end_at, e)
	for j in range(1, 10):
		var uj: float = clampf(u - j * .03, 0.0, 1.0)
		var q: Vector2 = bez(pshow.start, pshow.ctrl, pshow.end_at, 1.0 - pow(1.0 - uj, 3.0))
		var a: float = (1.0 - float(j) / 10.0) * (1.0 - smoothstep(.85, 1.0, u))
		ci.draw_line(prev, q, Color(GOLD, .6 * a), 6.0 * a + 1.0, true)
		prev = q
	# the socket waits for it: a gold outline breathing in, then a flash when it lands
	var sz: Vector2 = pshow.size1
	var at: Vector2 = pshow.end_at
	var wait: float = smoothstep(.2, .8, u) * (1.0 - smoothstep(1.0, 1.15, t / T_INSTALL))
	if wait > 0.0:
		var rr := Rect2(at - sz * .5 - Vector2.ONE * (8.0 * (1.0 - wait)), sz + Vector2.ONE * (16.0 * (1.0 - wait)))
		ci.draw_texture_rect(GLOW_TEX, rr.grow(30.0), false, Color(1, .86, .5, .3 * wait))
	for sh in pshow.shards:
		var life: float = float(sh.life)
		if t > life:
			continue
		var p: Vector2 = Vector2(sh.p) + Vector2(sh.v) * t + Vector2(0, 220.0) * t * t * .5
		var d: Vector2 = Vector2.from_angle(float(sh.a) + float(sh.spin) * t) * float(sh.len) * .5
		ci.draw_line(p - d, p + d, Color(GOLD if bool(sh.gold) else INK, .85 * pow(1.0 - t / life, 1.4)), 1.3, true)
	var since: float = t - T_INSTALL
	if since >= 0.0:
		# it clicks in: a bright flash on the socket, a ring out from it
		var f: float = 1.0 - ease_expo(clampf(since / .25, 0.0, 1.0))
		ci.draw_texture_rect(GLOW_TEX, Rect2(at - Vector2(sz.x * 1.3, sz.y * 2.0), Vector2(sz.x * 2.6, sz.y * 4.0)), false, Color(1, .9, .6, 1.0 * f))
		var rk: float = clampf(since / .3, 0.0, 1.0)
		ci.draw_arc(at, lerpf(sz.x * .45, sz.x * 1.0, ease_expo(rk)), 0, TAU, 64, Color(GOLD, .9 * (1.0 - rk)), 3.0 * (1.0 - rk) + 1.0, true)
		var edge: float = 1.0 - smoothstep(.2, .5, since)   # (the socket's lit edge stays a beat)
		ci.draw_line(at + Vector2(-sz.x * .5 + 6.0, -sz.y * .5 - 2.0), at + Vector2(sz.x * .5 - 6.0, -sz.y * .5 - 2.0), Color(1, .9, .6, edge), 2.5, true)
		ci.draw_texture_rect(GLOW_TEX, Rect2(at + Vector2(-sz.x * .6, -sz.y * .5 - 16.0), Vector2(sz.x * 1.2, 30.0)), false, Color(1, .86, .5, .5 * edge))

func install_done(card: Dictionary) -> void:
	close_overlay()
	land_flash(card)

func land_flash(card: Dictionary) -> void:
	# On the rebuilt strip: the socket it went into lights (an upgrade: the gun jumps with its new level).
	if not is_instance_valid(owned_row):
		return
	for o in owned_row.get_children():
		if not (o is RunCard):
			continue
		var oc: Dictionary = o.card
		var hit: bool = false
		match str(card.type):
			"weapon", "upgrade":
				hit = str(oc.type) == "weapon" and int(oc.idx) == int(card.idx)
			"module":
				hit = str(oc.type) == "module" and str(oc.id) == str(card.id)
			"body", "body_up":
				hit = str(oc.type) == "body" and int(oc.stage) == int(card.stage) and int(oc.slot) == int(card.slot)
		if hit:
			var lv: String = ""
			if str(card.type) == "upgrade":
				lv = "Lv%d" % run.weapon_level(int(card.idx))
			elif str(card.type) == "body_up":
				lv = "Lv%d" % run.body_level(int(card.stage), int(card.slot))
			o.juice(lv, GOLD, .16)
			o.spray(18, GOLD, 120.0)

func close_overlay() -> void:
	rebuild()

# --- a full rack: which one goes? ---

func ask_replace(card: Dictionary, done: Callable) -> void:
	if is_instance_valid(overlay):
		overlay.queue_free()
	overlay = veil()
	var weapon: bool = str(card.type) == "weapon"
	var body: bool = str(card.type) == "body"
	label(overlay, (D.t("炮位已满，请选择要替换的武器") if weapon else (D.t("天体炮位已满，请选择要替换的天体炮") if body else D.t("模块槽已满，请选择要替换的模块"))), Vector2(0, 220), VW, 28, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var items: Array = []
	if weapon:
		for w in run.weapons:
			items.append({"type": "weapon", "idx": int(w.idx), "level": int(w.level)})
	elif body:
		for b in run.bodies:
			items.append({"type": "body", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)})
	else:
		for m in run.modules:
			items.append({"type": "module", "id": str(m)})
	var w2: float = 240.0
	var gap: float = 30.0
	var x0: float = VW * .5 - (items.size() * w2 + (items.size() - 1) * gap) * .5
	for k in items.size():
		var c = RunCard.new()
		overlay.add_child(c)
		c.setup(items[k], font, rim, true)
		c.position = Vector2(x0 + k * (w2 + gap), 290)
		c.born = 1.0
		c.held = true
		var slot: int = k
		c.actions = [{"text": (D.t("替换 · 拆解获得 ✦ %d") % run.weapon_sell_value(k)) if weapon else D.t("替换"), "ok": true, "cb": func(): done.call(slot)}]
		c.on_click = func(): select(c)
	action(overlay, D.t("取消"), "", Vector2(VW * .5 - 90, 640), Vector2(180, 48), func(): close_overlay(), true)

# --- small helpers ---

func action(parent: Control, text: String, key: String, at: Vector2, sz: Vector2, cb: Callable, live: bool = true, main: bool = false) -> Button:
	# The stop's buttons: a raised block on its own shadow (the shadow leans away from the screen's
	# middle); under the pointer it brightens and gives a little jump; pressed, it sinks into the
	# shadow for a moment, ticks, and the whole stop shakes a touch. No frames, no white slabs.
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = ""
	b.set_meta("label", text)
	b.position = at
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not live
	b.flat = true
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var state := {"down": false, "clicked": -9.0, "hot": 0.0, "was": false}
	b.button_down.connect(func(): state.down = true)
	b.button_up.connect(func(): state.down = false)
	b.draw.connect(func():
		var over: bool = b.is_hovered() and live
		state.hot = move_toward(float(state.hot), 1.0 if over else 0.0, .12)
		if over and not bool(state.was):
			b.pivot_offset = b.size * .5
			var tw: Tween = b.create_tween()
			b.scale = Vector2.ONE * 1.03
			tw.tween_property(b, "scale", Vector2.ONE, .25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			play("code_key", -22.0, randf_range(.9, 1.1))
		state.was = over
		var down: bool = (bool(state.down) and over) or clock - float(state.clicked) < .1
		var px: float = (b.get_global_rect().get_center().x - VW * .5) / (VW * .5)
		var depth: float = 0.0 if down or not live else 3.0
		var face: Color
		var ink: Color
		if main:
			face = Color(.15, .135, .1).lightened(.08 * float(state.hot))
			ink = GOLD
		elif live:
			face = Color(.13, .13, .145).lightened(.08 * float(state.hot))
			ink = INK
		else:
			face = Color(.07, .07, .075)
			ink = Color(INK, .3)
		# (a thin plate: inset top and bottom inside the button's area, a shallow shadow)
		var r := Rect2(Vector2(0, 5), b.size - Vector2(0, 10))
		if live:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(10)
			sb.bg_color = Color(0, 0, 0, .6)
			b.draw_style_box(sb, Rect2(r.position + Vector2(-px * 2.0, 3.0), r.size))
		var fb := StyleBoxFlat.new()
		fb.set_corner_radius_all(10)
		fb.bg_color = face
		var fr := Rect2(r.position + Vector2(0, 3.0 - depth), r.size)
		b.draw_style_box(fb, fr)
		if main:
			b.draw_rect(Rect2(fr.position + Vector2(fr.size.x * .12, 0), Vector2(fr.size.x * .76, 3)), Color(GOLD, .85 + .15 * float(state.hot)))
			b.draw_texture_rect(preload("res://assets/glow.svg"), Rect2(fr.position + Vector2(fr.size.x * .1, -14), Vector2(fr.size.x * .8, 30)), false, Color(GOLD, .08 + .1 * float(state.hot)))
		elif live:
			b.draw_rect(Rect2(fr.position + Vector2(fr.size.x * .2, 0), Vector2(fr.size.x * .6, 2)), Color(INK, .12 + .2 * float(state.hot)))
		var fs: int = 19 if main else 16
		# (TODO 525: a longer label in another language comes down in size until it fits beside its key)
		var room: float = fr.size.x - 24.0
		if key != "":
			room = fr.size.x - 18.0 - 16.0 - 10.0 - font.get_string_size("[%s]" % key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		while fs > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		var ty: float = fr.position.y + fr.size.y * .5 + fs * .36
		if key != "":
			b.draw_string(font, Vector2(fr.position.x + 18.0, ty), text, HORIZONTAL_ALIGNMENT_LEFT, maxf(room, fr.size.x - 70.0), fs, ink)
			b.draw_string(font, Vector2(fr.position.x, ty), "[%s]" % key, HORIZONTAL_ALIGNMENT_RIGHT, fr.size.x - 16.0, 14, Color(ink, .6))
		else:
			b.draw_string(font, Vector2(fr.position.x, ty), text, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, fs, ink))
	b.pressed.connect(func():
		state.clicked = clock
		jiggle += .5
		play("ui_click", -6.0, randf_range(.97, 1.03))
		cb.call())
	parent.add_child(b)
	buttons.append(b)
	game.dress(b)
	return b

func veil() -> Control:
	# A choice in front: the supply stop behind it goes away entirely (nothing shows through).
	if is_instance_valid(panel):
		panel.visible = false
	if is_instance_valid(owned_row):
		owned_row.visible = false
	var v := Control.new()
	v.size = Vector2(VW, VH)
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(v)
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, .98)
	r.position = Vector2(-2000, -2000)
	r.size = Vector2(VW + 4000, VH + 4000)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r)
	return v

func label(parent: Control, text: String, at: Vector2, width: float, fs: int, col: Color, display := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.position = at
	l.size = Vector2(width, fs * 1.6)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if display and game.display_font != null:
		l.add_theme_font_override("font", game.display_font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func play(key: String, db: float = -8.0, pitch: float = 1.0) -> void:
	if game.audio != null:
		game.audio.sfx(key, db, pitch, true)
