extends RefCounted
# Expedition (TODO 492): the picture on each fleet card of 出征准备 — the fleet as it sets out, drawn with the
# game's own art instead of small line symbols: chips as on the strip (the Defense Circuit block, its branch
# mark), guns and the moon as the battlefield draws them (draw_form, the cards' field_ref), the gold of the
# money and the price tags, the pack's crystal. live 0..1: hovered or picked, the picture moves a little (the
# orbit turns, the growth marks climb, the money bobs). a: the whole picture's strength (a locked fleet: dim,
# its shape still readable). Black, white and gold, no frames.
const D = preload("res://scripts/run/run_data.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
const TechTree = preload("res://scripts/tech_tree.gd")
const PackArt = preload("res://scripts/run/run_pack_art.gd")
const Pack3D = preload("res://scripts/run/run_pack_3d.gd")
const GLOW = preload("res://assets/glow.svg")
const INK := Color("ededed")
const GOLD := Color("ffc94d")
const CHIP := Vector2(66, 40)

static var glyphs = null

static func glyph(c: CanvasItem, branch: String, at: Vector2, r: float, col: Color) -> void:
	if glyphs == null:
		glyphs = TechTree.new()
	glyphs.draw_glyph(c, branch, at, r, col)

static func chip(c: CanvasItem, r: Rect2, branch: String, on: bool, a: float, font: Font, label: String = "", value: String = "") -> void:
	# a chip as it sits on the strip: a raised block, its lit top edge, solder points, the branch stripe and mark
	var foot := StyleBoxFlat.new()
	foot.bg_color = Color(0, 0, 0, .45 * a)
	foot.set_corner_radius_all(5)
	c.draw_style_box(foot, Rect2(r.position + Vector2(2, 4), r.size))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.12, .1, .065, .97 * a) if on else Color(.085, .085, .08, .95 * a)
	sb.set_corner_radius_all(5)
	c.draw_style_box(sb, r)
	var edge: Color = Color(GOLD, .8 * a) if on else Color(INK, .28 * a)
	c.draw_line(r.position + Vector2(6, 1), Vector2(r.end.x - 6, r.position.y + 1), edge, 1.3, true)
	for px in [r.position.x + 6.0, r.end.x - 6.0]:
		c.draw_circle(Vector2(px, r.position.y + 1.5), 1.7, Color(GOLD, .8 * a) if on else Color(1, 1, 1, .3 * a))
	c.draw_rect(Rect2(r.position + Vector2(1.5, 4), Vector2(2.5, r.size.y - 8)), Color(GOLD if on else Color(.9, .9, .88), (.85 if on else .5) * a))
	var lx: float = r.position.x + 8.0
	if branch != "":
		glyph(c, branch, Vector2(r.position.x + 17, r.get_center().y), minf(9.0, r.size.y * .24), Color(INK.lerp(GOLD, .55) if on else INK, .95 * a))
		lx = r.position.x + 30.0
	if label != "" and font != null:
		var ly: float = r.get_center().y + (4.0 if value == "" else -1.0)
		c.draw_string(font, Vector2(lx, ly), label, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - lx - 4, 12, Color(INK, .92 * a))
	if value != "" and font != null:
		c.draw_string(font, Vector2(lx, r.end.y - 5 if label != "" else r.get_center().y + 5), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if label != "" else 15, Color(GOLD, a))

static func socket(c: CanvasItem, r: Rect2, a: float) -> void:
	# an empty place on the strip: a darker hollow, no chip in it
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.1, .1, .105, .95 * a)
	sb.set_corner_radius_all(5)
	c.draw_style_box(sb, r)
	c.draw_line(Vector2(r.position.x + 5, r.position.y + 1), Vector2(r.end.x - 5, r.position.y + 1), Color(INK, .38 * a), 1.0, true)
	c.draw_circle(r.get_center(), 1.6, Color(INK, .3 * a))   # (a place to count)

static func gun(c: CanvasItem, at: Vector2, r: float, a: float, lit: float = .3) -> void:
	# the missile battery as the cards draw it: the battlefield's own rooftop gun (draw_form), else its chip mark
	var f = RunCard.field_ref
	if f != null and is_instance_valid(f):
		var k: int = int(RunCard.BODY_PREF.get(0, 0))
		var spec: Dictionary = f.sim.BODIES[0][k]
		f.pen = c.get_canvas_item()
		f.draw_form(str(spec.get("form", "node")), at, r, lit, k, false, Vector2.UP, 1.0, 1.0, 0, "0:%d" % k)
		f.pen = RID()
		if a < 1.0:
			c.draw_circle(at, r * 1.4, Color(0.035, 0.035, 0.04, 1.0 - a))   # (dimmed: a veil over what the field drew)
	else:
		glyph(c, "turrets", at, r * .9, Color(INK, a))

static func body(c: CanvasItem, stage: int, slot: int, at: Vector2, r: float, a: float, lit: float) -> void:
	var f = RunCard.field_ref
	if f != null and is_instance_valid(f):
		var spec: Dictionary = f.sim.BODIES[stage][slot]
		f.pen = c.get_canvas_item()
		f.draw_form(str(spec.get("form", "node")), at, r, lit, slot, false, Vector2(.62, -.78), 1.0, 1.0, 0, "%d:%d" % [stage, slot])
		f.pen = RID()
		if a < 1.0:
			c.draw_circle(at, r * 1.3, Color(0.035, 0.035, 0.04, 1.0 - a))
	else:
		c.draw_arc(at, r, 0, TAU, 40, Color(INK, a), 1.6, true)

static func coin(c: CanvasItem, at: Vector2, r: float, a: float, font: Font) -> void:
	# a 战备点: a gold token with the game's ✦
	c.draw_circle(at + Vector2(0, 2), r, Color(0, 0, 0, .45 * a))
	c.draw_circle(at, r, Color(GOLD, .95 * a))
	c.draw_circle(at, r * .78, Color(.16, .12, .05, a))
	if font != null:
		c.draw_string(font, at + Vector2(-r, r * .42), "✦", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.2), Color(GOLD, a))

static func tag(c: CanvasItem, at: Vector2, text: String, a: float, font: Font) -> void:
	# a price tag as the shelf's cards wear it
	var pw: float = (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x if font != null else 40.0) + 20.0
	var pr := Rect2(at - Vector2(pw * .5, 11), Vector2(pw, 22))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(5)
	sb.bg_color = Color(.09, .085, .07, .97 * a)
	c.draw_style_box(sb, pr)
	c.draw_line(pr.position + Vector2(6, .5), Vector2(pr.end.x - 6, pr.position.y + .5), Color(GOLD, .7 * a), 1.2, true)
	if font != null:
		c.draw_string(font, pr.position + Vector2(0, 16), text, HORIZONTAL_ALIGNMENT_CENTER, pw, 13, Color(GOLD, a))

static func roof(c: CanvasItem, r: Rect2, a: float, seed: int) -> void:
	# a rooftop as the city draws one under its guns (run_fx draw_rooftops): near-black, the district's light on
	# its top edge, a few lit windows
	c.draw_rect(r, Color(.034, .034, .04, a))
	c.draw_line(r.position, Vector2(r.end.x, r.position.y), Color(.72, .6, .9, .6 * a), 1.2, true)
	c.draw_line(r.position, Vector2(r.position.x, r.end.y), Color(.72, .6, .9, .2 * a), 1.0)
	c.draw_line(Vector2(r.end.x, r.position.y), r.end, Color(.72, .6, .9, .2 * a), 1.0)
	var row: int = 0
	var wy: float = r.position.y + 9.0
	while wy < r.end.y - 6.0:
		for k in 4:
			if (k * 5 + row * 3 + seed) % 3 != 0:
				c.draw_rect(Rect2(Vector2(r.position.x + r.size.x * (.2 + .2 * k) - 1.0, wy), Vector2(2.0, 3.0)), Color(1, .85, .55, .45 * a))
		wy += 10.0
		row += 1

static func caption(c: CanvasItem, at: Vector2, text: String, a: float, font: Font, gold := false) -> void:
	# one line on what is special: white, readable even on a locked card
	if font != null:
		c.draw_string(font, at + Vector2(-130, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 260, 15, Color(GOLD if gold else INK, .92 * maxf(a, .55)))

static func gun_chip(c: CanvasItem, r: Rect2, a: float, font: Font) -> void:
	# the missile battery as it sits in the strip's gun place
	chip(c, r, "turrets", true, a, font, D.t("导弹炮"))

static func empty_place(c: CanvasItem, r: Rect2, text: String, a: float, font: Font) -> void:
	socket(c, r, a)
	if font != null:
		c.draw_string(font, r.position + Vector2(0, r.size.y * .5 + 5), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(INK, .4 * a))

static func hero_glow(c: CanvasItem, at: Vector2, r: float, a: float, live: float) -> void:
	# the picked fleet's main piece stands in a little light
	if live > 0.0:
		c.draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(GOLD, .3 * live * a))
		c.draw_texture_rect(GLOW, Rect2(at + Vector2(-r * .9, r * .55), Vector2(r * 1.8, r * .5)), false, Color(GOLD, .25 * live * a))   # (a light under it: lifted)

static func draw(c: CanvasItem, id: String, at: Vector2, a: float, t: float, live: float, font: Font, tree: SceneTree = null) -> void:
	# One layout for all five: the fleet's main piece on top, the strip it sets out with under it (the run's
	# own chips and places), one line in gold saying what is special. at: the picture's middle (about 236 x 150).
	var bob: float = (-10.0 * live) + 2.0 * live * sin(t * 2.2)
	var hero: Vector2 = at + Vector2(0, -36 + bob)
	var strip_y: float = at.y + 12.0
	match id:
		"standard":
			# three gun places: the missile battery in the first, two waiting
			hero_glow(c, hero, 56.0, a, live)
			gun(c, hero + Vector2(0, -4), 36.0, a, .45 + .4 * live)
			for i in 3:
				var r := Rect2(Vector2(at.x - 117 + i * 80, strip_y), Vector2(74, 40))
				if i == 0:
					gun_chip(c, r, a, font)
				else:
					empty_place(c, r, D.t("空炮位"), a, font)
			caption(c, at + Vector2(0, 74), D.t("3 个炮位 · 5 个芯片槽"), a, font)
		"slim":
			# one gun place only, but seven chip places, the 孤炮 already in the first
			hero_glow(c, hero, 66.0, a, live)
			gun(c, hero + Vector2(0, -10), 46.0, a, .45 + .4 * live)
			var r0 := Rect2(Vector2(at.x - 117, strip_y), Vector2(62, 40))
			chip(c, r0, "", true, a, font)
			if font != null:
				c.draw_string(font, r0.position + Vector2(0, 26), D.t("孤炮"), HORIZONTAL_ALIGNMENT_CENTER, r0.size.x, 14, Color(GOLD, a))
			for i in 6:
				var r := Rect2(Vector2(at.x - 50 + i * 28, strip_y + 4), Vector2(24, 32))
				socket(c, r, a)
				var pulse: float = live * maxf(0.0, sin(t * 3.0 - i * .6))
				c.draw_line(Vector2(r.position.x + 4, r.position.y + 1), Vector2(r.end.x - 4, r.position.y + 1), Color(INK.lerp(GOLD, pulse), (.25 + .5 * pulse) * a), 1.0, true)
			caption(c, at + Vector2(0, 74), D.t("1 个炮位 · 7 个芯片槽"), a, font)
		"market":
			# the shelf's pack at half price, the refresh free: the pack's crystal, its price struck down, ✦ 0
			hero_glow(c, hero, 56.0, a, live)
			c.draw_texture_rect(GLOW, Rect2(hero - Vector2(52, 52), Vector2(104, 104)), false, Color(GOLD, .1 * a))
			var ic: Dictionary = Pack3D.icon("module", tree)
			if ic.is_empty():
				PackArt.draw(c, "module", hero, 34.0, 0.0, false, a)
			else:
				var s: float = 132.0
				c.draw_texture_rect(ic.tex, Rect2(hero - Vector2.ONE * s * .5, Vector2(s, s)), false, Color(1, 1, 1, a))
			# the crystal catches the light: a white glint on its crown
			var gl: Vector2 = hero + Vector2(-20, -28 + bob * 0.0)
			c.draw_texture_rect(GLOW, Rect2(gl - Vector2(14, 14), Vector2(28, 28)), false, Color(1, 1, 1, .55 * a))
			c.draw_line(gl + Vector2(0, -9), gl + Vector2(0, 9), Color(1, 1, 1, .9 * a), 1.4, true)
			c.draw_line(gl + Vector2(-6, 0), gl + Vector2(6, 0), Color(1, 1, 1, .9 * a), 1.4, true)
			# shelf-style price capsules, the old price struck through on the same line
			for k in 2:
				var tc: Vector2 = Vector2(at.x - 59 + k * 118, strip_y + 20)
				price(c, tc, (D.t("补充包") if k == 0 else D.t("刷新")), ("✦4" if k == 0 else "✦2"), ("✦2" if k == 0 else D.t("免费")), a, font)
			caption(c, at + Vector2(0, 74), D.t("开局 0 战备点 · 每站免费刷新 2 次"), a, font)
		"celestial":
			# the moon, a planetary gun from the first fight on, on its orbit; it sits in the strip's body place
			var tilt: float = -.3
			var spin: float = t * (.35 + .9 * live)
			hero_glow(c, hero, 60.0, a, live)
			var orbit := PackedVector2Array()
			for i in 49:
				var th: float = TAU * i / 48.0
				orbit.append(hero + Vector2(cos(th) * 80.0, sin(th) * 20.0).rotated(tilt))
			c.draw_polyline(orbit, Color(INK, .45 * a), 1.4, true)
			# the moon's face: a dark grey disc lit on one side, the gun drawn over it as the battlefield does
			c.draw_circle(hero, 30.0, Color(.12, .12, .14, a))
			c.draw_arc(hero, 27.0, -PI * .95, -PI * .1, 28, Color(.85, .87, .92, .55 * a), 4.0, true)
			for crater in [[Vector2(-9, 6), 5.0], [Vector2(8, -4), 3.5], [Vector2(3, 12), 3.0]]:
				c.draw_arc(hero + crater[0], crater[1], 0, TAU, 14, Color(INK, .25 * a), 1.0, true)
			body(c, 1, 0, hero, 30.0, a, .55 + .35 * live)
			for j in 9:
				var sp: float = spin - j * .07
				if sin(sp) < -0.3:
					continue
				var mp: Vector2 = hero + Vector2(cos(sp) * 80.0, sin(sp) * 20.0).rotated(tilt)
				c.draw_circle(mp, 5.0 - j * .5, Color(GOLD, (1.0 - j * .1) * a))
				if j == 0:
					c.draw_texture_rect(GLOW, Rect2(mp - Vector2(16, 16), Vector2(32, 32)), false, Color(GOLD, .5 * a))
			var rb := Rect2(Vector2(at.x - 74, strip_y + 2), Vector2(148, 40))
			chip(c, rb, "bodies", true, a, font, D.t("月球 · 天体炮 Lv1"))
			caption(c, at + Vector2(0, 74), D.t("开局获得一门天体炮，首场战斗即可使用"), a, font)
		"snowball":
			# 废料装甲 already at +20, the same chip growing scale after scale
			hero_glow(c, hero, 50.0, a, live)
			glyph(c, str(RunCard.MODULE_BRANCH.get("scrap", "machines")), hero, 24.0, Color(INK.lerp(GOLD, .55), a))
			for j in 3:
				var rr: float = 34.0 + j * 9.0 + 4.0 * live * sin(t * 2.0 - j)
				c.draw_arc(hero, rr, -PI * .85, -PI * .15, 24, Color(GOLD, (.5 - j * .14) * a), 1.4, true)
			var vals := ["+20", "+22", "+24"]
			var x: float = at.x - 108
			for i in 3:
				var w: float = 52.0 + i * 10.0
				var h: float = 32.0 + i * 6.0
				var r := Rect2(Vector2(x, strip_y + 44 - h), Vector2(w, h))
				chip(c, r, "", i == 2, a * (.7 + .15 * i), font, "", vals[i])
				x = r.end.x + 18
				if i < 2 and font != null:
					c.draw_string(font, Vector2(r.end.x + 2, strip_y + 30), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(GOLD, .95 * a))
			caption(c, at + Vector2(0, 74), D.t("开局 +20 · 每个尺度成长 +10%"), a, font)

static func price(c: CanvasItem, at: Vector2, what: String, old: String, now: String, a: float, font: Font) -> void:
	# a shelf price capsule: what, the old price struck through, the new one in gold, on one line
	if font == null:
		return
	var fs: int = 13
	var w1: float = font.get_string_size(what + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w2: float = font.get_string_size(old + " ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w3: float = font.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pw: float = w1 + w2 + w3 + 18.0
	var pr := Rect2(at - Vector2(pw * .5, 12), Vector2(pw, 24))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(5)
	sb.bg_color = Color(.09, .085, .07, .97 * a)
	c.draw_style_box(sb, pr)
	c.draw_line(pr.position + Vector2(6, .5), Vector2(pr.end.x - 6, pr.position.y + .5), Color(GOLD, .55 * a), 1.2, true)
	var x: float = pr.position.x + 9.0
	var y: float = pr.position.y + 17.0
	c.draw_string(font, Vector2(x, y), what, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, .85 * a))
	x += w1
	c.draw_string(font, Vector2(x, y), old, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, .5 * a))
	c.draw_line(Vector2(x - 1, y - 5), Vector2(x + w2 - 5, y - 5), Color(INK, .7 * a), 1.3, true)
	x += w2
	c.draw_string(font, Vector2(x, y), now, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(GOLD, a))
