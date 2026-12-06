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
	label(self, "补给站", Vector2(40, 18), 400, 34, INK, true)
	var pay: Dictionary = run.last_pay
	var parts: Array = ["战备点 +%d" % int(pay.get("base", 0))]
	if int(pay.get("clean", 0)) > 0:
		parts.append("无损 +%d" % int(pay.clean))
	parts.append("利息 +%d" % int(pay.get("interest", 0)))
	if str(pay.get("tag", "")) != "":
		parts.append("奖励「%s」" % D.TAGS[str(pay.tag)].name)
	label(self, "  ·  ".join(parts), Vector2(42, 66), 900, 14, Color(INK, .75))
	build_owned()
	build_panel()
	first_open = false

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
	return D.BODY_SLOTS if run.round_index >= 1 or not run.bodies.is_empty() else 0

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
		var gc = owned_chip({"type": "weapon", "idx": int(w.idx), "level": int(w.level)}, gun_at(j), GUN, ("卖出  ✦ %d" % value) if can else "最后一门不能卖", can, func(c): sell_owned(jj, c))
		gc.formula_fn = func(): return RunCard.formula_steps(run, int(run.weapons[jj].idx))   # hover: this gun's whole formula, live
	for j in run.bodies.size():
		# A planetary gun in its socket: hover for what it does (no sale: it came with the scale).
		var b: Dictionary = run.bodies[j]
		var bc = owned_chip({"type": "body", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)}, body_at(j), BODY, "", false, func(_c): pass)
		bc.actions = []
	for i in run.modules.size():
		var value2: int = run.sell_value({"type": "module", "id": run.modules[i]})
		var ii: int = run.weapons.size() + i
		var mc = owned_chip({"type": "module", "id": str(run.modules[i])}, mod_at(i), mod_size(), "卖出  ✦ %d" % value2, true, func(c): sell_owned(ii, c))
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
		var say: String = "移到第 %d 位" % (drag_to + 1) + ("  ·  电流先经过它左边 %d 块" % drag_to if drag_to > 0 else "  ·  电流第一个经过它")
		st.draw_string_outline(font, Vector2(32, 27), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, .85))
		st.draw_string(font, Vector2(32, 27), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, GOLD)
	else:
		st.draw_string(font, Vector2(32, 27), "模块 %d/%d" % [run.modules.size(), run.module_slots()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .88))
	st.draw_string(font, Vector2(1400, 27), "炮位 %d/%d" % [run.weapons.size(), run.weapon_slots()], HORIZONTAL_ALIGNMENT_RIGHT, 170, 15, Color(INK, .88))
	var rects: Array = []
	for i in run.module_slots():
		rects.append({"r": Rect2(mod_at(i), mod_size()), "live": i < run.modules.size(), "kind": "module", "to": drag_from >= 0 and i == drag_to})
	for j in body_sockets():
		rects.append({"r": Rect2(body_at(j), BODY), "live": j < run.bodies.size(), "kind": "body"})
	if body_sockets() > 0:
		# (a hairline between the planetary sockets and the guns, the group named over it)
		var dx: float = (body_at(body_sockets() - 1).x + BODY.x + gun_at(0).x) * .5
		st.draw_line(Vector2(dx, OWNED_Y - 8.0), Vector2(dx, OWNED_Y + MOD.y + 4.0), Color(1, 1, 1, .14), 1.0)
		st.draw_string(font, Vector2(body_at(0).x, 26), "天体炮 %d/%d" % [run.bodies.size(), D.BODY_SLOTS], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .88))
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
			st.draw_string(font, Vector2(r.position.x, r.get_center().y + 5.0), {"module": "空槽", "body": "天体炮位"}.get(str(so.kind), "空炮位"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 1, 1, .6))
	if drop_glow > .01:
		var a: float = drop_glow
		st.draw_rect(Rect2(Vector2(0, 0), Vector2(st.size.x, 2)), Color(GOLD, (.5 + .3 * sin(clock * 6.0)) * a))
		st.draw_string(font, Vector2(0, 26), "松手买下", HORIZONTAL_ALIGNMENT_CENTER, VW, 16, Color(GOLD, .95 * a))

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
		["出发  →  星图" if not run.round_over() else "出发 → " + str(D.SCALE_NAMES[clampi(run.round_index, 0, D.ROUNDS - 1)]), "Enter", 236.0, func(): game.leave_shop(), true, true],
		["刷新   ✦ %d" % run.refresh_cost, "R", 170.0, func(): refresh(), run.money >= run.refresh_cost, false],
		[("抢修 · 核心 +%d   ✦ %d" % [int(D.REPAIR_AMOUNT), run.repair_price()]) if not run.repaired else "本站已抢修", "", 232.0, func(): repair(), not run.repaired and run.money >= run.repair_price() and run.hp < run.core_max, false]]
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
		label(self, "优惠券：下一件免费", Vector2(1100, 164), 480, 14, GOLD, false, HORIZONTAL_ALIGNMENT_RIGHT)
	# One row on the board: the three offers and the standing order, then (a step apart) the crates.
	var gap: float = 26.0
	var sep: float = 50.0
	var n_all: int = run.shop.size() + 1 + run.packs.size()
	var total: float = n_all * BIG.x + (n_all - 2) * gap + sep
	var x: float = (PANEL.size.x - total) * .5
	var y0: float = 124.0
	label(panel, "货架", Vector2(x, 30), 300, 15, Color(INK, .6))
	hint = label(panel, "点一下拿起 · 拖到下方电路栏直接买下 · 卡右上角的锁：留到下一站", Vector2(0, 516), PANEL.size.x, 13, Color(INK, .4), false, HORIZONTAL_ALIGNMENT_CENTER)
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
		c.actions = [{"text": ("购买   ✦ %d" % price) if price > 0 else "免费拿走", "ok": c.price_ok, "cb": func(): buy_item(slot, c)}]
		c.on_drop = func(gp: Vector2) -> bool:
			if gp.y > STRIP_Y - 30.0 and c.price_ok:
				buy_item(slot, c)
				return true
			return false
		c.on_lock = func():
			run.toggle_lock(slot)
			c.locked = not c.locked
			c.juice("", Color(-1, 0, 0), .06)
			play("latch_click", -10.0)
		order += 1
	var at1 := Vector2(x, y0)
	x += BIG.x + sep
	add_socket(at1, not run.order_offer.is_empty() and not bool(run.order_offer.sold))
	if not run.order_offer.is_empty() and not bool(run.order_offer.sold):
		var oc = offer_card({"type": "order", "id": str(run.order_offer.id)}, at1, run.order_price(), order)
		oc.actions = [{"text": "购买   ✦ %d" % run.order_price(), "ok": oc.price_ok, "cb": func(): buy_order(oc)}]
		oc.on_drop = func(gp: Vector2) -> bool:
			if gp.y > STRIP_Y - 30.0 and oc.price_ok:
				buy_order(oc)
				return true
			return false
		order += 1
	label(panel, "补给箱 · 打开三选一", Vector2(x, 30), 300, 15, Color(INK, .6))
	for i in run.packs.size():
		var pk: Dictionary = run.packs[i]
		var at2 := Vector2(x, y0)
		x += BIG.x + gap
		add_socket(at2, not bool(pk.sold))
		if bool(pk.sold):
			continue
		var pc = offer_card({"type": "pack", "id": str(pk.id)}, at2, 0 if run.coupon else run.pack_price(str(pk.id)), order)
		var pi: int = i
		pc.actions = [{"text": ("打开   ✦ %d" % pc.price) if pc.price > 0 else "打开", "ok": pc.price_ok, "cb": func(): open_pack(pi, pc)}]
		pc.draggable = false
		# A crate is a sealed pack, a size smaller than the chips on offer.
		pc.resize(Vector2(196, 104))
		pc.position = at2 + Vector2(9, 7)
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
		strip.draw_string(font, Vector2(0, 38), "存着的战备点", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .7))
		strip.draw_string(font, Vector2(110, 40), "✦ %d" % run.money, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GOLD)
		strip.draw_string(font, Vector2(260, 38), "下一站利息", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .7))
		for k in cap:
			var c := Vector2(358.0 + k * 30.0, 32.0)
			var lit: bool = k < now
			if lit:
				strip.draw_circle(c, 10.0, Color(GOLD, .12 + .05 * sin(clock * 2.6 + k)))
			strip.draw_circle(c, 6.5, Color(GOLD, .9) if lit else Color(1, 1, 1, .1))
			strip.draw_string(font, c + Vector2(-10, 30), str((k + 1) * D.INTEREST_STEP), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Color(INK, .65 if lit else .3))
		strip.draw_string(font, Vector2(372.0 + cap * 30.0, 38), "+%d" % now, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD if now > 0 else Color(INK, .35))
		strip.draw_string(font, Vector2(430.0 + cap * 30.0, 38), "每存 %d 给 1 · 上限 %d" % [D.INTEREST_STEP, cap], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, .6)))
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
				pn.draw_string(font, r.position + Vector2(0, r.size.y * .5 + 6.0), "已取走", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 1, 1, .14))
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
			pn.draw_string(font, r.position + Vector2(0, r.size.y * .5 + 6.0), "空", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 1, 1, .12))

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
	for host in [panel, owned_row, overlay]:
		if is_instance_valid(host):
			for c in host.get_children():
				if c is RunCard:
					out.append(c)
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
	var cards: Array = host.get_children().filter(func(c): return c is RunCard)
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
		if c is RunCard and str(c.card.type) != "pack":
			c.break_up()
	game.refresh_status()
	get_tree().create_timer(.36).timeout.connect(func():
		if not is_instance_valid(self):
			return
		build()
		for c in panel.get_children():
			if c is RunCard and str(c.card.type) != "pack":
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
		c.juice("钱不够", Color(1, .5, .45), .08)
	play("ui_deny")

func pulse_cash() -> void:
	var t = game.get("cash_text")
	if t == null or not is_instance_valid(t):
		return
	t.pivot_offset = t.size * Vector2(1.0, .5)
	t.scale = Vector2.ONE * 1.3
	var tw: Tween = t.create_tween()
	tw.tween_property(t, "scale", Vector2.ONE, .35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# --- a crate: open it, take one of three ---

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
		c.break_up()
	show_choices("打开了「%s」 · 挑一个" % D.PACKS[str(run.packs[i].id)].name, choices)

func show_choices(title: String, choices: Array) -> void:
	overlay = veil()
	label(overlay, title, Vector2(0, 190), VW, 30, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
	var w: float = 290.0
	var gap: float = 44.0
	var x0: float = VW * .5 - (choices.size() * w + (choices.size() - 1) * gap) * .5
	for k in choices.size():
		var card: Dictionary = choices[k].duplicate()
		if str(card.type) == "upgrade":
			card["level"] = run.weapon_level(int(card.idx))
		var c = RunCard.new()
		overlay.add_child(c)
		c.setup(card, font, rim, true)
		c.resize(Vector2(290, 150))
		c.position = Vector2(x0 + k * (w + gap), 320)
		c.born = -(.2 + k * .12) if game.ui_motion else 1.0
		var pick: Dictionary = choices[k]
		c.actions = [{"text": "拿走", "ok": true, "cb": func(): take(pick)}]
		c.on_click = func(): select(c)
	label(overlay, "点一张拿起，再点下面的「拿走」", Vector2(0, 560), VW, 15, Color(INK, .5), false, HORIZONTAL_ALIGNMENT_CENTER)
	action(overlay, "都不要", "", Vector2(VW * .5 - 90, 676), Vector2(180, 48), func(): close_overlay(), true)
	get_tree().create_timer(.2).timeout.connect(func(): play("bonus_appear", -14.0, randf_range(.62, .7)))

func take(card: Dictionary) -> void:
	if run.needs_slot(card):
		ask_replace(card, func(rep: int):
			if run.apply_card(card, rep):
				game.sim.sync_loadout()
				play("plug_in", -8.0)
			close_overlay())
		return
	if run.apply_card(card):
		game.sim.sync_loadout()
		play("plug_in", -8.0)
		jiggle += .5
	close_overlay()

func close_overlay() -> void:
	rebuild()

# --- a full rack: which one goes? ---

func ask_replace(card: Dictionary, done: Callable) -> void:
	if is_instance_valid(overlay):
		overlay.queue_free()
	overlay = veil()
	var weapon: bool = str(card.type) == "weapon"
	var body: bool = str(card.type) == "body"
	label(overlay, ("炮位已满 · 换掉哪一门？" if weapon else ("天体炮位已满 · 换掉哪一个？" if body else "模块槽已满 · 换掉哪一个？")), Vector2(0, 220), VW, 28, INK, true, HORIZONTAL_ALIGNMENT_CENTER)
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
		c.actions = [{"text": "换掉它", "ok": true, "cb": func(): done.call(slot)}]
		c.on_click = func(): select(c)
	action(overlay, "算了", "", Vector2(VW * .5 - 90, 640), Vector2(180, 48), func(): close_overlay(), true)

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
		var ty: float = fr.position.y + fr.size.y * .5 + fs * .36
		if key != "":
			b.draw_string(font, Vector2(fr.position.x + 18.0, ty), text, HORIZONTAL_ALIGNMENT_LEFT, fr.size.x - 70.0, fs, ink)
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
