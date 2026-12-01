extends Control
# The wave report (TODO 346/348): a breath between waves. The fight holds for a few seconds while
# a dark band says how fast the wave fell, which guns did the work and what kind of damage it was.
# Any key or click goes on at once. No frame: a soft band, amber bars, the game's own type.

const Catalog = preload("res://scripts/catalog.gd")
const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)
const DIM := Color(.62, .62, .6)
const HOLD := 3.2   # seconds before it goes on by itself
const BAND := Vector2(1240, 440)
# The chart (TODO 371): kills (amber) and damage (white) over the wave on two axes, and a ring of
# the damage by kind. Colours follow the game's own fire / ice / volt marks.
const KIND_COLORS: Array[Color] = [Color("9a9a96"), Color(1.0, .62, .24), Color(.62, .84, 1.0), Color(.74, .62, 1.0), Color(1.0, .36, .30), Color(1.0, .42, .78), Color("f3e3a2")]
const KIND_ZH: Array[String] = ["物理", "燃烧", "冰冻", "电击", "爆炸", "元素反应", "终极技能"]
const KIND_EN: Array[String] = ["Physical", "Burn", "Frost", "Shock", "Blast", "Reactions", "Skills"]
const STRIDE := 9
# Entrance (TODO 375): after the last threat falls the field gets a moment (DELAY), then a hairline
# of light draws out across the middle with motes gathering onto it (LINE), the band unfolds from
# it (OPEN) and a sheen runs across as the numbers come up. Leaving folds it back into the line.
const DELAY := .6
const LINE := .32
const OPEN := .42
const FOLD := .34

var game: Control
var report: Dictionary = {}
var clock: float = 0.0
var leaving: float = -1.0
var sources: Array = []   # [[name, share], ...]
var kinds: Array = []     # [[name, share], ...]
# Between waves (TODO 353) the report is the break's own screen: the fight is already quiet, so it
# holds nothing and blocks nothing (U still opens the circuit); it counts the break down, Space ends it.
var break_mode: bool = false
var bucket: int = 2             # seconds per point
var b_kills := PackedFloat64Array()
var b_damage := PackedFloat64Array()
var b_kinds: Array = []         # per point: PackedFloat64Array of the seven kinds
var kind_total := PackedFloat64Array()
var ring_rows: Array = []       # [[kind index, share], ...] largest first
var b_from := PackedFloat64Array()  # each point's stretch: start and length in seconds
var b_len := PackedFloat64Array()
var hover_at: Vector2 = Vector2(-1, -1)  # tests: stands in for the mouse
var cclock: float = -9.0  # the content's own clock: 0 when the numbers start coming up

func setup(owner_game: Control, data: Dictionary) -> void:
	game = owner_game
	report = data
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sources = shares(data.get("damage", {}), func(tag): return game.damage_source_name(str(tag)), 4)
	kinds = shares(data.get("kinds", {}), func(tag): return kind_name(str(tag)), 6)
	build_series(data.get("series", PackedFloat64Array()), float(data.get("time", 0.0)))

func build_series(series: PackedFloat64Array, seconds: float) -> void:
	# Per-second rows folded into about twenty points across the wave.
	var rows: int = series.size() / STRIDE
	seconds = maxf(seconds, float(rows - 1) + .5) if rows > 0 else maxf(seconds, 1.0)
	bucket = maxi(2, int(ceil(seconds / 20.0)))
	var points: int = maxi(1, int(ceil(seconds / bucket)))
	# A short stretch at the very end joins the one before, so the curve does not dip at the close.
	if points > 1 and seconds - (points - 1) * bucket < bucket * .5:
		points -= 1
	b_from.resize(points)
	b_len.resize(points)
	for i in range(points):
		b_from[i] = i * bucket
		b_len[i] = (seconds - i * bucket) if i == points - 1 else float(bucket)
	b_kills.resize(points)
	b_damage.resize(points)
	b_kills.fill(0.0)
	b_damage.fill(0.0)
	b_kinds.clear()
	kind_total.resize(KIND_ZH.size())
	kind_total.fill(0.0)
	for i in range(points):
		var row := PackedFloat64Array()
		row.resize(KIND_ZH.size())
		b_kinds.append(row)
	for s in range(rows):
		var at: int = s * STRIDE
		var i: int = mini(s / bucket, points - 1)
		b_kills[i] += series[at]
		b_damage[i] += series[at + 1]
		var row: PackedFloat64Array = b_kinds[i]
		for k in range(KIND_ZH.size()):
			row[k] += series[at + 2 + k]
			kind_total[k] += series[at + 2 + k]
		b_kinds[i] = row
	var total: float = 0.0
	for v in kind_total:
		total += v
	ring_rows.clear()
	if total > 0.0:
		for k in range(KIND_ZH.size()):
			if kind_total[k] / total >= .005:
				ring_rows.append([k, kind_total[k] / total])
		ring_rows.sort_custom(func(a, b): return float(a[1]) > float(b[1]))

func kind_label(k: int) -> String:
	return game.words(KIND_ZH[k], KIND_EN[k])

func shares(table: Dictionary, name_of: Callable, count: int) -> Array:
	var total: float = 0.0
	for k in table:
		total += float(table[k])
	var rows: Array = []
	if total <= 0.0:
		return rows
	for k in table:
		var share: float = float(table[k]) / total
		if share >= .005:
			rows.append([name_of.call(k), share])
	rows.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	return rows.slice(0, count)

func kind_name(kind: String) -> String:
	return {
		"direct": game.words("直接命中", "Direct hits"),
		"crit": game.words("暴击", "Critical hits"),
		"element": game.words("元素伤害", "Elemental"),
		"reaction": game.words("元素反应", "Reactions"),
		"body": game.words("天体武器", "Celestial"),
		"turret": game.words("炮台", "Turrets"),
		"skill": game.words("终极技能", "Skills"),
	}.get(kind, kind)

func go_on() -> void:
	if leaving < 0.0:
		leaving = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		if break_mode:
			# A left click on the report starts the next wave, like Space.
			if event.button_index == MOUSE_BUTTON_LEFT and visible and opened() > .5:
				game.sim.skip_break()
		else:
			go_on()

func _has_point(point: Vector2) -> bool:
	# Between waves only the band itself takes clicks; the field around it stays the player's.
	return band_rect().has_point(point) if break_mode else true

func band_rect() -> Rect2:
	return Rect2(size * .5 + Vector2(0, -30) - BAND * .5, BAND)

func delay() -> float:
	return DELAY if break_mode else .12

func opened() -> float:
	# 0 while the line draws, 1 once the band is fully open; folds back to 0 on the way out.
	var lt: float = clock - delay()
	var o: float = clampf((lt - LINE) / OPEN, 0.0, 1.0)
	if leaving >= 0.0:
		o = minf(o, 1.0 - clampf(leaving / (FOLD * .65), 0.0, 1.0))
	return o

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if break_mode:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and visible:
			get_viewport().set_input_as_handled()
			game.sim.skip_break()
		return
	get_viewport().set_input_as_handled()
	go_on()

func _process(delta: float) -> void:
	clock += delta
	cclock = clock - delay() - LINE - OPEN * .55
	if break_mode:
		visible = game.menu == ""
		if game.sim.mode != "intermission":
			go_on()
	elif leaving < 0.0 and clock >= HOLD + delay() + LINE + OPEN:
		go_on()
	if leaving >= 0.0:
		leaving += delta
		if leaving >= FOLD:
			game.end_wave_report(self)
			return
	queue_redraw()

func fade() -> float:
	# The numbers' alpha: up as the band finishes opening, gone first when it folds.
	var a: float = clampf((cclock + .05) / .3, 0.0, 1.0)
	if leaving >= 0.0:
		a *= 1.0 - clampf(leaving / (FOLD * .4), 0.0, 1.0)
	return a

func out_back(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	var c1: float = 1.4
	return 1.0 + (c1 + 1.0) * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)

func out3(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)

func _draw() -> void:
	var lt: float = clock - delay()
	if lt <= 0.0:
		return
	var font: Font = game.font
	var c: Vector2 = size * .5 + Vector2(0, -30)
	var top_left: Vector2 = c - BAND * .5
	var gone: float = clampf(leaving / FOLD, 0.0, 1.0) if leaving >= 0.0 else 0.0
	# The field steps back so the numbers read.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, (.3 if break_mode else .46) * smoothstep(0.0, .6, lt) * (1.0 - gone)))
	# A hairline of light draws out from the middle; motes gather onto it.
	var line_t: float = out3(lt / LINE)
	if leaving >= 0.0:
		line_t = minf(line_t, 1.0 - clampf((leaving - FOLD * .55) / (FOLD * .45), 0.0, 1.0))
	var open: float = out_back(opened()) if leaving < 0.0 else opened()
	var half_w: float = BAND.x * .5 * line_t
	if line_t > 0.0:
		var glow_a: float = (1.0 - open * .7) * (1.0 - gone * .5)
		draw_rect(Rect2(c.x - half_w, c.y - 1.0, half_w * 2.0, 2.0), Color(ACCENT.lerp(Color.WHITE, .5), .9 * glow_a))
		draw_rect(Rect2(c.x - half_w, c.y - 5.0, half_w * 2.0, 10.0), Color(ACCENT, .12 * glow_a))
	if lt < LINE + OPEN * .5 and leaving < 0.0:
		var g: float = clampf(lt / (LINE + OPEN * .5), 0.0, 1.0)
		for j in range(28):
			var target: Vector2 = Vector2(c.x + (float(j) / 27.0 - .5) * BAND.x * .9, c.y)
			var from: Vector2 = target + Vector2(sin(j * 2.7) * 140.0, (1.0 if j % 2 == 0 else -1.0) * (90.0 + 70.0 * absf(cos(j * 1.3))))
			var u: float = out3(g * 1.15 - float(j % 5) * .03)
			var pt: Vector2 = from.lerp(target, u)
			draw_circle(pt, 1.6 + (1.0 - u) * 1.2, Color(1.0, .92, .7, (1.0 - u * u) * .9))
	# The band unfolds from the line: dark in the middle, melting out at the ends, no edge.
	var band_h: float = BAND.y * open
	if band_h > 1.0:
		var steps := 32
		for i in range(steps):
			var t0: float = float(i) / steps
			var t1: float = float(i + 1) / steps
			var edge: float = minf(minf(t0, 1.0 - t1) * 6.0, 1.0)
			draw_rect(Rect2(Vector2(top_left.x + BAND.x * t0, c.y - band_h * .5), Vector2(BAND.x * (t1 - t0) + 1.0, band_h)), Color(.015, .015, .015, .93 * edge))
		# Its two edges carry the line's light outward as it opens, then fade.
		var lit: float = (1.0 - clampf(open, 0.0, 1.0)) * .8 + .08
		for side in [-1.0, 1.0]:
			draw_rect(Rect2(c.x - half_w, c.y + side * band_h * .5 - .5, half_w * 2.0, 1.0), Color(ACCENT, lit))
	# A sheen crosses the band once as the numbers arrive.
	var sheen: float = (cclock + .1) / .7
	if sheen > 0.0 and sheen < 1.0 and leaving < 0.0:
		var sx: float = top_left.x + BAND.x * sheen
		for k in range(12):
			var w: float = 6.0
			draw_rect(Rect2(sx - k * w, top_left.y, w, BAND.y), Color(1.0, .95, .8, .05 * (1.0 - k / 12.0) * sin(sheen * PI)))
	var a: float = fade()
	if a <= 0.0:
		return
	top_left.y += 8.0 * (1.0 - a)
	var x0: float = top_left.x + 80.0
	var x1: float = top_left.x + BAND.x - 80.0
	var y: float = top_left.y + 46.0
	# Headline: the wave, then how quickly it fell and how much went out.
	var title: String = game.words("第 %d 波 · 战报", "Wave %d report") % int(report.get("wave", 0))
	draw_string(font, Vector2(x0, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ACCENT, a))
	var seconds: float = maxf(.1, float(report.get("time", 0.0)))
	var kills: int = int(report.get("kills", 0))
	var dealt: float = 0.0
	for v in b_damage:
		dealt += v
	var pace: String = game.words("用时 %d 秒 · 击杀 %s（每秒 %s）· 伤害 %s（每秒 %s）", "%ds · %s kills (%s/s) · %s damage (%s/s)") % [int(round(seconds)), Catalog.number(kills), Catalog.number(kills / seconds), Catalog.number(dealt), Catalog.number(dealt / seconds)]
	draw_string(font, Vector2(x0, y), pace, HORIZONTAL_ALIGNMENT_RIGHT, x1 - x0, 15, Color(INK, a))
	var split: float = x0 + (x1 - x0) * .63
	draw_chart(Rect2(x0 + 44.0, top_left.y + 104.0, split - x0 - 100.0, 226.0), a)
	draw_ring(Vector2(split + 70.0, top_left.y + 190.0), Vector2(split + 160.0, top_left.y + 104.0), x1, a)
	draw_sources(split + 10.0, top_left.y + 318.0, x1, a)
	# Bottom: the time left, as a hairline running out, and how to go on now.
	var bottom: float = top_left.y + BAND.y - 22.0
	if break_mode:
		var rest: float = game.sim.break_left()
		var left2: float = clampf(rest / game.sim.BREAK_TIME, 0.0, 1.0)
		draw_line(Vector2(x0, bottom - 14.0), Vector2(x0 + (x1 - x0) * left2, bottom - 14.0), Color(ACCENT, .7 * a), 1.0)
		var next: String = game.words("巨型威胁 %d 秒后来袭", "The colossus arrives in %d s") if int(report.get("wave", 0)) >= 10 else game.words("下一波 %d 秒后开始", "Next wave in %d s")
		draw_string(font, Vector2(x0, bottom + 2.0), (next % int(ceil(rest))) + game.words("   ·   空格或左键立即开始   ·   U 升级", "   ·   Space or click: start now   ·   U: upgrades"), HORIZONTAL_ALIGNMENT_CENTER, x1 - x0, 13, Color(INK, .8 * a))
	else:
		var left: float = clampf(1.0 - cclock / HOLD, 0.0, 1.0)
		draw_line(Vector2(x0, bottom - 14.0), Vector2(x0 + (x1 - x0) * left, bottom - 14.0), Color(ACCENT, .5 * a), 1.0)
		draw_string(font, Vector2(x0, bottom + 2.0), game.words("点击或按任意键继续", "Click or press any key to go on"), HORIZONTAL_ALIGNMENT_CENTER, x1 - x0, 12, Color(DIM, a))

func axis_number(v: float) -> String:
	return str(int(round(v))) if v < 1000.0 else Catalog.number(v)

func nice_top(v: float) -> float:
	# The axis top: 1, 2 or 5 times a power of ten, just over the largest value.
	if v <= 0.0:
		return 1.0
	var p: float = pow(10.0, floor(log(v) / log(10.0)))
	for m in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if m * p >= v:
			return m * p
	return 10.0 * p

func draw_chart(r: Rect2, a: float) -> void:
	var font: Font = game.font
	var n: int = b_kills.size()
	# Legend over the plot.
	var ly: float = r.position.y - 18.0
	draw_circle(Vector2(r.position.x + 4.0, ly - 5.0), 4.0, Color(ACCENT, a))
	draw_string(font, Vector2(r.position.x + 14.0, ly), game.words("击杀（左轴）", "Kills (left)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT, a))
	draw_circle(Vector2(r.position.x + 134.0, ly - 5.0), 4.0, Color(INK, a))
	draw_string(font, Vector2(r.position.x + 144.0, ly), game.words("伤害（右轴）", "Damage (right)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, a))
	draw_string(font, Vector2(r.position.x, ly), game.words("每 %d 秒一段", "per %d s") % bucket, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, 12, Color(DIM, a))
	var pk := PackedFloat64Array()
	var pd := PackedFloat64Array()
	for i in range(n):
		var scale: float = bucket / maxf(.5, b_len[i])
		pk.append(b_kills[i] * scale)
		pd.append(b_damage[i] * scale)
	var top_k: float = nice_top(float(Array(pk).max()) if n > 0 else 0.0)
	var top_d: float = nice_top(float(Array(pd).max()) if n > 0 else 0.0)
	# Grid: four quiet rows with both axes' values.
	for g in range(5):
		var gy: float = r.end.y - r.size.y * g / 4.0
		draw_line(Vector2(r.position.x, gy), Vector2(r.end.x, gy), Color(1, 1, 1, (.12 if g == 0 else .05) * a), 1.0)
		draw_string(font, Vector2(r.position.x - 44.0, gy + 4.0), axis_number(top_k * g / 4.0), HORIZONTAL_ALIGNMENT_RIGHT, 38.0, 11, Color(ACCENT, .75 * a))
		draw_string(font, Vector2(r.end.x + 6.0, gy + 4.0), axis_number(top_d * g / 4.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, .7 * a))
	if n < 2:
		draw_string(font, r.get_center() + Vector2(-80, 0), game.words("这一波太短，没有曲线", "Too short for a curve"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(DIM, a))
		return
	var step: float = r.size.x / float(n - 1)
	# Time ticks under the plot.
	var every: int = maxi(1, int(ceil(n / 6.0)))
	for i in range(0, n, every):
		var tx: float = r.position.x + step * i
		draw_line(Vector2(tx, r.end.y), Vector2(tx, r.end.y + 4.0), Color(1, 1, 1, .25 * a), 1.0)
		draw_string(font, Vector2(tx - 20.0, r.end.y + 18.0), "%ds" % (i * bucket), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 11, Color(DIM, a))
	# The lines draw themselves in left to right.
	var reveal: float = out3((cclock - .15) / .9)
	var limit: float = r.position.x + r.size.x * reveal
	var dmg := PackedVector2Array()
	var kil := PackedVector2Array()
	for i in range(n):
		dmg.append(Vector2(r.position.x + step * i, r.end.y - r.size.y * pd[i] / top_d))
		kil.append(Vector2(r.position.x + step * i, r.end.y - r.size.y * pk[i] / top_k))
	var dmg_cut: PackedVector2Array = cut(dmg, limit)
	var kil_cut: PackedVector2Array = cut(kil, limit)
	if dmg_cut.size() >= 2:
		var area := PackedVector2Array(dmg_cut)
		area.append(Vector2(dmg_cut[dmg_cut.size() - 1].x, r.end.y))
		area.append(Vector2(r.position.x, r.end.y))
		draw_colored_polygon(area, Color(1, 1, 1, .06 * a))
		draw_polyline(dmg_cut, Color(INK, .95 * a), 2.0, true)
	if kil_cut.size() >= 2:
		draw_polyline(kil_cut, Color(ACCENT, a), 2.4, true)
	for i in range(n):
		if dmg[i].x <= limit:
			draw_circle(dmg[i], 2.6, Color(INK, a))
		if kil[i].x <= limit:
			draw_circle(kil[i], 3.2, Color(ACCENT, a))
	# Hover: a hairline at the nearest point and what happened in that stretch.
	var m: Vector2 = hover_at if hover_at.x >= 0.0 else get_local_mouse_position()
	if r.grow_individual(10, 20, 10, 24).has_point(m) and reveal >= 1.0:
		var i: int = clampi(int(round((m.x - r.position.x) / step)), 0, n - 1)
		var hx: float = r.position.x + step * i
		draw_line(Vector2(hx, r.position.y), Vector2(hx, r.end.y), Color(1, 1, 1, .35 * a), 1.0)
		draw_circle(kil[i], 5.0, Color(ACCENT, a))
		draw_circle(dmg[i], 4.5, Color(INK, a))
		hover_card(i, Vector2(hx, r.position.y), r, a)

func cut(points: PackedVector2Array, limit: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(points.size()):
		if points[i].x <= limit:
			out.append(points[i])
		else:
			if i > 0:
				var p0: Vector2 = points[i - 1]
				out.append(p0.lerp(points[i], (limit - p0.x) / maxf(.001, points[i].x - p0.x)))
			break
	return out

func hover_card(i: int, at: Vector2, r: Rect2, a: float) -> void:
	var font: Font = game.font
	var row: PackedFloat64Array = b_kinds[i]
	var total: float = 0.0
	for v in row:
		total += v
	var lines: Array = []
	for k in range(row.size()):
		if total > 0.0 and row[k] / total >= .01:
			lines.append([k, row[k] / total])
	lines.sort_custom(func(p, q): return float(p[1]) > float(q[1]))
	lines = lines.slice(0, 4)
	var w: float = 196.0
	var h: float = 74.0 + lines.size() * 19.0
	var x: float = at.x + 14.0 if at.x < r.get_center().x else at.x - 14.0 - w
	var box := Rect2(Vector2(x, at.y + 6.0), Vector2(w, h))
	# A soft dark plate, no edge.
	draw_rect(box.grow(6.0), Color(0, 0, 0, .35 * a))
	draw_rect(box, Color(.03, .03, .03, .94 * a))
	var y: float = box.position.y + 20.0
	draw_string(font, Vector2(box.position.x + 12.0, y), game.words("第 %d–%d 秒", "%d–%d s") % [int(b_from[i]), int(round(b_from[i] + b_len[i]))], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(DIM, a))
	y += 22.0
	draw_string(font, Vector2(box.position.x + 12.0, y), game.words("击杀", "Kills"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(ACCENT, a))
	draw_string(font, Vector2(box.position.x + 12.0, y), Catalog.number(b_kills[i]), HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0, 14, Color(ACCENT, a))
	y += 20.0
	draw_string(font, Vector2(box.position.x + 12.0, y), game.words("伤害", "Damage"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, a))
	draw_string(font, Vector2(box.position.x + 12.0, y), Catalog.number(b_damage[i]), HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0, 14, Color(INK, a))
	for line in lines:
		y += 19.0
		var k: int = int(line[0])
		draw_circle(Vector2(box.position.x + 16.0, y - 4.0), 3.5, Color(KIND_COLORS[k], a))
		draw_string(font, Vector2(box.position.x + 26.0, y), kind_label(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, .85 * a))
		draw_string(font, Vector2(box.position.x + 12.0, y), "%d%%" % int(round(float(line[1]) * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0, 12, Color(KIND_COLORS[k], a))

func draw_ring(center: Vector2, legend_at: Vector2, right: float, a: float) -> void:
	var font: Font = game.font
	draw_string(font, center + Vector2(-70.0, -104.0), game.words("伤害类型占比", "Damage by kind"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(DIM, a))
	var radius: float = 62.0
	var width: float = 18.0
	draw_arc(center, radius, 0.0, TAU, 72, Color(1, 1, 1, .06 * a), width, true)
	if ring_rows.is_empty():
		return
	# The ring sweeps round once, each kind its own colour, a hair of gap between them.
	var sweep: float = out3((cclock - .25) / .8) * TAU
	var from: float = -PI * .5
	for row in ring_rows:
		var k: int = int(row[0])
		var span: float = float(row[1]) * TAU
		var to: float = minf(from + span, -PI * .5 + sweep)
		if to > from + .01:
			var gap: float = .02 if ring_rows.size() > 1 else 0.0
			draw_arc(center, radius, from + gap, to - gap, maxi(6, int(span * 24.0)), Color(KIND_COLORS[k], a), width, true)
		from += span
	var lead: Array = ring_rows[0]
	draw_string(font, center + Vector2(-50.0, 6.0), "%d%%" % int(round(float(lead[1]) * 100.0)), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 24, Color(KIND_COLORS[int(lead[0])], a))
	draw_string(font, center + Vector2(-50.0, 26.0), kind_label(int(lead[0])), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 12, Color(INK, .8 * a))
	# Legend: every kind that did its share, largest first.
	var y: float = legend_at.y + 6.0
	for i in range(ring_rows.size()):
		var row: Array = ring_rows[i]
		var k: int = int(row[0])
		var show: float = out3((cclock - .3 - i * .05) / .3) * a
		draw_rect(Rect2(Vector2(legend_at.x, y - 9.0), Vector2(10.0, 10.0)), Color(KIND_COLORS[k], show))
		draw_string(font, Vector2(legend_at.x + 18.0, y), kind_label(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, show))
		draw_string(font, Vector2(legend_at.x, y), "%d%%" % int(round(float(row[1]) * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, right - legend_at.x, 14, Color(KIND_COLORS[k], show))
		y += 24.0

func draw_sources(x0: float, y: float, x1: float, a: float) -> void:
	# Which guns did it: the top three, as before.
	var font: Font = game.font
	draw_string(font, Vector2(x0, y), game.words("伤害来源", "Damage by source"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(DIM, a))
	var row_y: float = y + 22.0
	var bar_x: float = x0 + 112.0
	var bar_w: float = x1 - bar_x - 48.0
	for i in range(mini(3, sources.size())):
		var row: Array = sources[i]
		var share: float = float(row[1])
		var grow: float = out3((cclock - .12 - i * .06) / .35)
		draw_string(font, Vector2(x0, row_y), str(row[0]), HORIZONTAL_ALIGNMENT_LEFT, bar_x - x0 - 10.0, 13, Color(INK, a))
		draw_rect(Rect2(bar_x, row_y - 8.0, bar_w, 5.0), Color(1, 1, 1, .07 * a))
		draw_rect(Rect2(bar_x, row_y - 8.0, bar_w * share * grow, 5.0), Color(ACCENT, (.95 if i == 0 else .6) * a))
		draw_string(font, Vector2(bar_x + bar_w + 8.0, row_y), "%d%%" % int(round(share * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT if i == 0 else INK, a))
		row_y += 24.0
	if sources.is_empty():
		draw_string(font, Vector2(x0, row_y), game.words("本波没有造成伤害", "No damage this wave"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(DIM, a))
