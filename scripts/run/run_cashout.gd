extends Control
# Expedition (TODO 446 step 2, reshaped for 455): the cash-out after every fight won, before the
# supply stop. Not a receipt: a wide strip of the defense's circuit board. Every source of points is
# a trace with a row of empty sockets along it; the count lights them one by one (a jump, a spark,
# a coin sound a little higher every time), and each point at once runs along its trace, up the
# bus at the strip's right end and into the 战备点 counter, which takes it with a jump — so the
# money is seen arriving while it is counted. A source that pays in something else (a repair, a
# module) shows what it gave at its end. When all is in, one button goes on to the supply stop.
# A click (or Enter) while it counts finishes at once; another goes on.
const D = preload("res://scripts/run/run_data.gd")
const INK := Color("ededed")
const GOLD := Color("ffc94d")
const BAND := Rect2(150, 220, 1300, 430)   # (its height follows the rows: band_rect())
const ROW := 66.0
const SLOT := 34.0
const BUS_X := 1395.0          # the bus up the strip's right end, to the counter
const TRACE_X0 := 520.0

var game = null
var run = null
var font: Font
var df: Font
var lines: Array = []          # {label, sub, amount, note, shown, lit, jump, pops: {k: age}}
var total: int = 0
var counted: int = 0
var start_cash: int = 0
var queue: Array = []
var clock: float = 0.0
var band_y: float = 0.0
var band_v: float = 0.0
var landed: bool = false
var done_counting: bool = false
var leaving: bool = false
var pitch_step: int = 0
var sparks: Array = []         # {path: PackedVector2Array, t, dur}
var go_button: Button = null
var jiggle: float = 0.0
var counter_at: Vector2 = Vector2(1560, 42)

func setup(g, use_font: Font) -> void:
	game = g
	run = g.run
	font = use_font
	df = g.display_font if g.display_font != null else use_font
	size = Vector2(1600, 900)
	pivot_offset = size * .5
	mouse_filter = Control.MOUSE_FILTER_STOP
	var p: Dictionary = run.last_pay
	var kind: String = str(p.get("kind", "small"))
	if bool(p.get("collapsed", false)):
		# TODO 500: a pressed fight that collapsed: nothing paid, the core cut (the place is behind the run).
		add_line(D.t("战斗失败 · ") + str(D.BLINDS[kind].name), D.t("加压 %d 档 · 本场奖励清零") % int(p.get("pressure", 0)), 0, D.t("核心生命 -%d") % int(round(float(p.get("core_cut", 0.0)))))
	else:
		add_line(D.t("守住 · ") + str(D.BLINDS[kind].name), D.t("第 %d 关") % (int(p.get("step", 0)) + 1) + (D.t("  ·  敌人撞击核心，基础奖励减半") if bool(p.get("crashed", false)) else ""), int(p.get("base", 0)))
		var turned: int = int(p.get("converted", 0))
		if int(p.get("kills", 0)) > 0 and turned > 0:
			# (TODO 480: the convert chip turned some of the bounty into a shot for good)
			var bty: int = int(p.get("bounty", 0))
			add_line(D.t("击落 %d 个敌人") % int(p.kills), D.t("击落奖励共 %d 点：其中 %d 点转为单发伤害 +%d，剩余 %d 点计入战备点") % [bty, turned, turned * int(p.get("convert_each", 6)), bty - turned], bty - turned)
		elif int(p.get("kills", 0)) > 0:
			add_line(D.t("击落 %d 个敌人") % int(p.kills), D.t("每击落 %d 个获得 1 点，最多 %d 点") % [D.KILL_STEP, D.KILL_CAP], int(p.get("bounty", 0)))
		if int(p.get("plus", 0)) > 0:
			add_line(D.t("强化敌群"), D.t("生命值 +25%，数量 +20%"), int(p.plus))   # (TODO 480: rung 3)
		if int(p.get("clean", 0)) > 0:
			add_line(D.t("无损"), D.t("核心未受损"), int(p.clean))
		add_line(D.t("利息"), D.t("城市尺度不计利息") if int(p.get("scale", 1)) == 0 else D.t("每持有 %d 点获得 1 点利息") % D.INTEREST_STEP, int(p.get("interest", 0)))
		if int(p.get("jackpot", 0)) > 0:
			add_line(D.t("彩金"), D.t("中奖"), int(p.jackpot))
		if str(p.get("tag", "")) != "":
			var tg: Dictionary = D.TAGS[str(p.tag)]
			var note: String = {"repair": D.t("核心 +%d") % int(D.REPAIR_AMOUNT), "coupon": D.t("下一件免费"), "upgrade": D.t("一门炮等级 +1"), "module": D.t("一个模块")}.get(str(p.tag), "")
			add_line(D.t("奖励「%s」") % tg.name, str(tg.text), int(p.get("tag_cash", 0)), note)
		if int(p.get("snowball", 0)) > 0:
			add_line(D.t("滚雪球"), D.t("成长芯片的成长值 +10%"), 0, D.t("%d 块") % int(p.snowball))   # (TODO 480: the snowball fleet, a scale cleared)
		if int(p.get("market_cash", 0)) > 0:
			add_line(D.t("行情"), D.t("过境商队"), int(p.market_cash))
		if str(p.get("stake", "none")) != "none" and not bool(p.get("stake_shown", false)):
			# (TODO 518: when the stake's own show has paid this already, the cash-out leaves it out)
			# TODO 517: the stake won: the fight's own points again (x2, x3), and what it dropped.
			var sid: String = str(p.stake)
			var drop: String = str(p.get("drop", ""))
			add_line(D.t("押注胜利 · ") + str(D.STAKES[sid].name), D.t("本场战备点 ×%s") % ("%.1f" % float(D.STAKES[sid].cash)).trim_suffix(".0") + (D.t("  ·  本尺度稀有包已达上限，改发 %d 点战备点") % D.RARE_CASH if bool(p.get("rare_full", false)) else ""), int(p.get("stake_cash", 0)), str(D.PACKS[drop].name) if drop != "" else "")
	for l in lines:
		total += int(l.amount)
	start_cash = run.money - total
	game.cash_shown = start_cash
	game.refresh_status()
	var cash = game.get("cash_text")
	if cash != null and is_instance_valid(cash):
		counter_at = cash.global_position + cash.size * Vector2(.8, .5)
	landed = not game.ui_motion
	band_y = 0.0 if landed else 700.0
	band_v = -2500.0
	if landed:
		plan(0.0)
	play("panel_fly", -6.0)

func add_line(label: String, sub: String, amount: int, note: String = "") -> void:
	lines.append({"label": label, "sub": sub, "amount": amount, "note": note, "shown": 0.0, "lit": 0, "jump": -1.0, "pops": {}})

func band_rect() -> Rect2:
	return Rect2(BAND.position + Vector2(0, band_y), Vector2(BAND.size.x, 96.0 + lines.size() * ROW))

func row_y(i: int) -> float:
	return BAND.position.y + band_y + 104.0 + i * ROW

func slot_at(i: int, k: int) -> Vector2:
	# Right-aligned against the row's figure: the points sit by what they add up to.
	var n: int = mini(int(lines[i].amount), 22)
	return Vector2(BUS_X - 160.0 - (n - 1 - k) * SLOT, row_y(i))

func plan(t0: float) -> void:
	var t: float = t0 + .2
	for i in lines.size():
		var li: int = i
		queue.append({"at": t, "fn": func():
			lines[li].shown = 1.0
			lines[li].jump = 0.0
			play("code_key", -10.0, .9 + .05 * li)})
		t += .24
		var n: int = int(lines[i].amount)
		var gap: float = .13 if n < 8 else (.07 if n < 20 else .04)
		for k in n:
			var kk: int = k
			queue.append({"at": t, "fn": func(): light(li, kk)})
			t += gap
		t += .2
	queue.append({"at": t + .15, "fn": func(): finish()})

func light(i: int, k: int) -> void:
	# A socket lights; its point runs along the trace, up the bus, into the counter.
	var l: Dictionary = lines[i]
	l.lit = int(l.lit) + 1
	l.pops[k] = 0.0
	counted += 1
	pitch_step += 1
	# The coin set into its socket: a bright ring, a step higher each time.
	play("coin", -5.0, minf(1.6, .9 + .025 * pitch_step) * randf_range(.98, 1.02))
	var from: Vector2 = slot_at(i, k)
	var path := PackedVector2Array([from, Vector2(BUS_X, from.y), Vector2(BUS_X, counter_at.y + 40.0), counter_at])
	sparks.append({"path": path, "t": 0.0, "dur": .55})

func finish() -> void:
	if done_counting:
		return
	done_counting = true
	# (Skipped: everything lit, everything in the counter.)
	for i in lines.size():
		lines[i].shown = 1.0
		lines[i].lit = int(lines[i].amount)
	counted = total
	queue.clear()
	if total > 0:
		play("coin_jackpot", -4.0)
	jiggle += .6
	show_button()

func show_button() -> void:
	if is_instance_valid(go_button):
		return
	go_button = Button.new()
	go_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	go_button.flat = true
	go_button.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		go_button.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	go_button.size = Vector2(260, 56)
	go_button.position = Vector2(BAND.end.x - 290, band_rect().end.y + 26)
	go_button.pivot_offset = go_button.size * .5
	go_button.scale = Vector2.ONE * .6
	go_button.modulate.a = 0.0
	var tw: Tween = go_button.create_tween()
	tw.tween_property(go_button, "modulate:a", 1.0, .12)
	tw.parallel().tween_property(go_button, "scale", Vector2.ONE, .5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	go_button.draw.connect(func():
		# A dark raised block on its shadow, a gold top edge, gold words (the stop's own buttons).
		var b := go_button
		var over: bool = b.is_hovered()
		var down: bool = b.button_pressed and over
		var r := Rect2(Vector2.ZERO, b.size)
		var sh := StyleBoxFlat.new()
		sh.set_corner_radius_all(14)
		sh.bg_color = Color(0, 0, 0, .75)
		b.draw_style_box(sh, Rect2(Vector2(0, 6), r.size))
		var fb := StyleBoxFlat.new()
		fb.set_corner_radius_all(14)
		fb.bg_color = Color(.15, .135, .1).lightened(.08 if over else 0.0)
		var fr := Rect2(Vector2(0, 6 if down else 0), r.size)
		b.draw_style_box(fb, fr)
		b.draw_rect(Rect2(fr.position + Vector2(fr.size.x * .12, 0), Vector2(fr.size.x * .76, 3)), GOLD)
		b.draw_string(font, fr.position + Vector2(20, 36), D.t("去补给站  →"), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
		b.draw_string(font, fr.position + Vector2(0, 36), "[Enter]", HORIZONTAL_ALIGNMENT_RIGHT, fr.size.x - 16.0, 13, Color(GOLD, .6)))
	go_button.pressed.connect(func():
		play("ui_click", -6.0)
		leave())
	add_child(go_button)
	game.dress(go_button)

func leave() -> void:
	if leaving:
		return
	leaving = true
	game.cash_shown = -1
	game.refresh_status()
	# The whole cash-out layer (its counters too) goes out before the stop comes in.
	var host: CanvasItem = get_parent() if get_parent() is CanvasItem else self
	var tw: Tween = create_tween()
	tw.tween_property(host, "modulate:a", 0.0, .22)
	tw.tween_callback(func(): game.after_cashout())  # (the shop, or first the scale jump: TODO 459)

func go_on() -> void:
	if not landed:
		return
	if not done_counting:
		finish()
		sparks.clear()
		game.cash_shown = run.money
		game.refresh_status()
		game.cash_pulse()
	else:
		leave()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not done_counting and landed:
		go_on()
		accept_event()

func _process(delta: float) -> void:
	clock += delta
	jiggle *= exp(-5.0 * delta)
	if not landed or absf(band_v) > 1.0 or absf(band_y) > .5:
		var was_below: bool = band_y > 0.0
		band_v += (-band_y * 260.0 - band_v * 15.0) * delta
		band_y += band_v * delta
		if not landed and was_below and band_y <= 0.0:
			landed = true
			jiggle += 1.2
			play("drop_arrive", -5.0, .95)
			plan(clock)
		if landed and absf(band_v) < 4.0 and absf(band_y) < .6:
			band_y = 0.0
			band_v = 0.0
	for q in queue.duplicate():
		if clock >= float(q.at):
			queue.erase(q)
			(q.fn as Callable).call()
	for l in lines:
		if float(l.jump) >= 0.0:
			l.jump = float(l.jump) + delta
			if float(l.jump) > .4:
				l.jump = -1.0
		for k in l.pops.keys():
			l.pops[k] = float(l.pops[k]) + delta
	for s in sparks.duplicate():
		s.t = float(s.t) + delta
		if float(s.t) >= float(s.dur):
			sparks.erase(s)
			# ...and dropping onto the pile in the counter: a small metal click under it.
			play("latch_click", -14.0, randf_range(1.35, 1.55))
			game.cash_shown = mini(run.money, int(game.cash_shown) + 1)
			game.refresh_status()
			game.cash_pulse()
	if game.ui_motion:
		position = Vector2(sin(clock * 19.9), sin(clock * 21.9)) * 2.6 * jiggle
	queue_redraw()
	if is_instance_valid(go_button):
		go_button.queue_redraw()

func path_point(path: PackedVector2Array, u: float) -> Vector2:
	var total_len: float = 0.0
	for j in range(1, path.size()):
		total_len += path[j - 1].distance_to(path[j])
	var d: float = u * total_len
	for j in range(1, path.size()):
		var seg: float = path[j - 1].distance_to(path[j])
		if d <= seg:
			return path[j - 1].lerp(path[j], d / maxf(seg, .001))
		d -= seg
	return path[path.size() - 1]

func _draw() -> void:
	draw_rect(Rect2(Vector2(-200, -200), size + Vector2(400, 400)), Color(0, 0, 0, .55))
	var r := band_rect()
	# The strip: a wide slab of circuit board, lit along its top and foot, a solder grid.
	draw_rect(Rect2(r.position + Vector2(0, 14), r.size), Color(0, 0, 0, .5))
	draw_rect(r, Color(.05, .05, .056, .99))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2)), Color(GOLD, .55))
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - 1), Vector2(r.size.x, 1)), Color(1, 1, 1, .1))
	var gy: float = r.position.y + 18.0
	while gy < r.end.y - 8.0:
		var gx: float = r.position.x + 18.0
		while gx < r.end.x - 8.0:
			draw_rect(Rect2(Vector2(gx, gy), Vector2(1.4, 1.4)), Color(1, 1, 1, .04))
			gx += 22.0
		gy += 22.0
	var head: String = D.t("Boss 击破") if str(run.last_pay.get("kind", "")) == "boss" else D.t("防守成功")
	draw_string(df, r.position + Vector2(40, 56), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, INK)
	draw_string(font, r.position + Vector2(44 + df.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 14.0, 54), D.t("结算"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, .45))
	# The bus: up the strip's right end and on to the counter at the top right.
	var bus_top: Vector2 = Vector2(BUS_X, counter_at.y + 40.0)
	draw_line(Vector2(BUS_X, r.end.y - 24.0), Vector2(BUS_X, r.position.y), Color(GOLD, .25), 2.0)
	draw_line(Vector2(BUS_X, r.position.y), bus_top, Color(GOLD, .16), 1.5)
	draw_line(bus_top, counter_at + Vector2(-6, 16), Color(GOLD, .16), 1.5)
	# The rows.
	for i in lines.size():
		var l: Dictionary = lines[i]
		var y: float = row_y(i)
		var on: bool = float(l.shown) > 0.0
		var j: float = 0.0
		if float(l.jump) >= 0.0:
			var left: float = maxf(0.0, 1.0 - float(l.jump) / .4)
			j = .7 * .4 * sin(50.8 * float(l.jump)) * pow(left, 3.0)
		var n: int = int(l.amount)
		# Its trace from the label to the bus; current runs it while points flow.
		draw_line(Vector2(TRACE_X0 - 14.0, y), Vector2(BUS_X, y), Color(GOLD if on and n > 0 else Color(1, 1, 1), .34 if on and n > 0 else .07), 1.6)
		if on and n > 0:
			# Current along the trace toward the bus.
			for m in 3:
				var px: float = TRACE_X0 + fmod(clock * 260.0 + m * 230.0 + i * 70.0, BUS_X - TRACE_X0)
				draw_circle(Vector2(px, y), 2.2, Color(GOLD, .6))
				draw_circle(Vector2(px, y), 5.0, Color(GOLD, .1))
		draw_circle(Vector2(BUS_X, y), 3.0, Color(GOLD, .5 if on and n > 0 else .12))
		if on:
			draw_set_transform(Vector2(r.position.x + 40.0, y + 6.0), 0.0, Vector2.ONE * (1.0 + j))
			draw_string(font, Vector2(0, 0), str(l.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
			draw_string(font, Vector2(0, 22), str(l.sub), HORIZONTAL_ALIGNMENT_LEFT, 330, 13, Color(INK, .5))
			draw_set_transform(Vector2.ZERO)
		# Its sockets (one per point): dark until lit; lit ones a gold coin with a jump.
		for k in mini(n, 22):
			var c: Vector2 = slot_at(i, k)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(5)
			sb.bg_color = Color(0, 0, 0, .5)
			sb.border_color = Color(1, 1, 1, .1)
			sb.set_border_width_all(1)
			draw_style_box(sb, Rect2(c - Vector2(13, 13), Vector2(26, 26)))
			if k < int(l.lit):
				var age: float = float(l.pops.get(k, 1.0))
				var pop: float = 1.0 + .5 * maxf(0.0, 1.0 - age / .25)
				if age < .3:
					draw_circle(c, 18.0 * (age / .3) + 6.0, Color(GOLD, .3 * (1.0 - age / .3)))
				diamond(c, 9.0 * pop, GOLD)
		# Its end: the points it gave, or what else it gave.
		var ex: float = BUS_X - 20.0
		if on:
			if n > 0:
				draw_string(df, Vector2(ex - 120.0, y + 11.0), "+%d" % int(l.lit), HORIZONTAL_ALIGNMENT_RIGHT, 120, 28, GOLD if int(l.lit) > 0 else Color(INK, .25))
			elif str(l.note) != "":
				draw_string(font, Vector2(ex - 220.0, y + 7.0), str(l.note), HORIZONTAL_ALIGNMENT_RIGHT, 220, 18, Color(INK, .85))
	# The counter's own line: before → after, by the counter while it fills.
	# The total, top right of the strip (it climbs with every point).
	draw_string(font, Vector2(BUS_X - 250.0, r.position.y + 50.0), D.t("合计"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(INK, .6))
	draw_string(df, Vector2(BUS_X - 200.0, r.position.y + 56.0), "✦ %d" % counted, HORIZONTAL_ALIGNMENT_RIGHT, 180, 32, Color(1, .93, .75))
	draw_string(font, Vector2(1180, 112), "%d  →  %d" % [start_cash, run.money], HORIZONTAL_ALIGNMENT_RIGHT, 400, 15, Color(GOLD, .8))
	if not done_counting and landed:
		draw_string(font, Vector2(r.position.x, r.end.y + 44.0), D.t("点击跳过"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(INK, .3))
	# Points running to the counter, each with a short gold trail.
	for s in sparks:
		var u: float = clampf(float(s.t) / float(s.dur), 0.0, 1.0)
		var e: float = u * u * (3.0 - 2.0 * u)
		for m in 4:
			var p: Vector2 = path_point(s.path, maxf(0.0, e - m * .035))
			draw_circle(p, 4.5 - m, Color(GOLD, .8 - m * .18))
		diamond(path_point(s.path, e), 6.0, GOLD)

func diamond(c: Vector2, s: float, col: Color) -> void:
	# The classic coin: an amber diamond with a white glint.
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * .8, 0), c + Vector2(0, s), c + Vector2(-s * .8, 0)]), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * .6), c + Vector2(s * .3, -s * .1), c + Vector2(0, s * .1), c + Vector2(-s * .3, -s * .1)]), Color(1, 1, 1, .7))

func play(key: String, db: float = -8.0, pitch: float = 1.0) -> void:
	if game.audio != null:
		game.audio.sfx(key, db, pitch, true)
