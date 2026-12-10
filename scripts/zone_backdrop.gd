extends RefCounted
# Every zone its own sky (TODO 424): behind a chapter's scene, the place each wave is named for on the
# zone map — Mercury's craters, Venus's clouds, the Main Belt across the sky, Saturn's rings, Alpha
# Centauri's pair, an arm of the Milky Way, Andromeda tilted, a void — so a jump between zones of
# one scale is a real change of scenery. Drawn in the field's 1000 x 650 space, kept dim and to the
# edges so the threats stay readable. Each look is built from a few shared pieces.

const GlowTexture = preload("res://assets/glow.svg")
const ACCENT := Color("ffc94d")

# Per chapter, per zone (waves 1-10, then the colossus): [kind, x, y, r, colour, extra]
# Kinds: planet / ringed / star / belt / limb / nebula / spiral / cluster / web / void / sheet / city
const LOOKS := [
	[  # 0 city (TODO 432 redo): layered silhouettes, each district its own hour, weather and landmark
		["skyline", 760, 150, 30, Color(.72, .5, .9), "downtown"], ["skyline", 230, 170, 30, Color(.45, .6, .95), "harbour"], ["skyline", 760, 170, 30, Color(1, .62, .66), "shore"], ["skyline", 230, 160, 30, Color(.5, .75, 1), "tech"],
		["skyline", 760, 170, 30, Color(1, .66, .4), "old"], ["skyline", 230, 160, 30, Color(.55, .62, .9), "airport"], ["skyline", 760, 160, 30, Color(.62, .72, .55), "industry"], ["skyline", 230, 170, 30, Color(.55, .66, .98), "fields"],
		["skyline", 760, 160, 30, Color(.6, .72, .85), "ridge"], ["skyline", 230, 160, 30, Color(.85, .7, 1), "satellite"], ["star", 820, 90, 26, Color(1, .75, .5), "streak"],
	],
	[  # 1 Earth (TODO 431 redo): Earth stays at the centre; each zone shows what really is at that orbit
		["orbit", 175, 235, 30, Color(.4, .7, 1), "leo"], ["orbit", 850, 110, 70, Color(.75, .85, 1), "iss"], ["orbit", 560, 70, 30, Color(.4, 1, .7), "polar"], ["orbit", 140, 120, 30, Color(.55, .9, .95), "gps"],
		["orbit", 860, 560, 30, Color(.7, .75, 1), "geo"], ["orbit", 1230, 300, 145, Color(1, .75, .4), "l1"], ["orbit", 150, 110, 34, Color(.85, .85, .95), "lunar"], ["orbit", -150, 320, 210, Color(.95, .9, .8), "moon"],
		["orbit", 860, 110, 70, Color(.8, .65, 1), "l2"], ["orbit", 880, 120, 30, Color(1, .85, .7), "cislunar"], ["star", 160, 110, 22, Color(.9, .9, 1), "rogue"],
	],
	[  # 2 inner solar system (TODO 434 redo): each world lit by the Sun at the centre, in its true phase
		["world", 500, 70, 30, Color(1, .8, .5), "corona"], ["world", 1060, 140, 70, Color(.75, .72, .68), "mercury"], ["world", -60, 180, 110, Color(1, .92, .7), "venus"], ["world", 1070, 470, 46, Color(.45, .7, 1), "earth"],
		["world", 880, 120, 60, Color(.75, .7, .62), "nea"], ["world", -40, 470, 120, Color(1, .5, .3), "mars"], ["world", 880, 470, 40, Color(.8, .6, .5), "phobos"], ["world", 150, 120, 30, Color(.9, .85, .75), "belt"],
		["world", 1050, 170, 105, Color(.8, .78, .72), "vesta"], ["world", -10, 170, 115, Color(.8, .8, .78), "ceres"], ["star", 840, 120, 26, Color(1, .75, .5), "streak"],
	],
	[  # 3 outer planets (TODO 434 redo)
		["world", 1000, 470, 160, Color(.95, .8, .6), "jupiter"], ["world", -30, 150, 75, Color(.95, .92, .85), "europa"], ["world", 1030, 210, 95, Color(.95, .87, .65), "saturn"], ["world", -40, 460, 105, Color(1, .7, .35), "titan"],
		["world", 1080, 150, 85, Color(.6, .9, .95), "uranus"], ["world", -20, 470, 105, Color(.35, .5, 1), "neptune"], ["world", 1060, 470, 70, Color(.95, .82, .78), "triton"], ["world", -20, 160, 80, Color(1, .85, .75), "pluto"],
		["world", 1000, 140, 45, Color(.7, .55, .5), "kuiper"], ["world", -10, 470, 90, Color(.95, .95, 1), "eris"], ["star", 820, 110, 26, Color(1, .75, .5), "streak"],
	],
	[  # 4 the heliosphere and the Oort cloud
		["nebula", 820, 300, 520, Color(.6, .8, 1), "bow"], ["nebula", 150, 330, 600, Color(.55, .75, 1), "edge"], ["star", 880, 110, 8, Color(1, .95, .8), "probe"], ["star", 140, 140, 8, Color(1, .95, .8), "probe"],
		["star", 500, 120, 30, Color(1, .9, .7), "einstein"], ["planet", 840, 140, 40, Color(1, .55, .4), "plain"], ["belt", 0, 0, 0, Color(.8, .9, 1), "disc"], ["belt", 0, 0, 0, Color(.85, .92, 1), "shell"],
		["belt", 0, 0, 0, Color(.9, .95, 1), "sphere"], ["star", 800, 120, 12, Color(.85, .95, 1), "comet"], ["star", 160, 110, 22, Color(1, .7, .6), "rogue"],
	],
	[  # 5 the nearest stars
		["star", 850, 150, 46, Color(1, .9, .7), "binary"], ["star", 160, 140, 30, Color(1, .55, .4), "plain"], ["star", 840, 120, 26, Color(1, .5, .35), "flare"], ["star", 170, 130, 32, Color(1, .65, .5), "plain"],
		["star", 840, 140, 60, Color(.8, .9, 1), "binary_white"], ["star", 160, 150, 28, Color(1, .55, .45), "binary"], ["star", 850, 130, 28, Color(1, .6, .5), "plain"], ["star", 160, 130, 28, Color(1, .6, .5), "plain"],
		["star", 840, 140, 40, Color(1, .8, .6), "disk"], ["star", 170, 140, 50, Color(1, .97, .9), "binary_white"], ["star", 820, 120, 30, Color(1, .7, .6), "rogue"],
	],
	[  # 6 the Milky Way
		["spiral", 800, 260, 520, Color(1, .9, .75), "arm"], ["spiral", 200, 300, 560, Color(.85, .9, 1), "arm"], ["spiral", 820, 380, 600, Color(1, .8, .65), "arm_dust"], ["spiral", 160, 260, 600, Color(1, .88, .7), "arm_dust"],
		["spiral", 840, 200, 480, Color(.95, .85, .75), "arm"], ["nebula", 520, 330, 540, Color(1, .82, .55), "bar"], ["star", 840, 150, 50, Color(1, .8, .5), "hole"], ["cluster", 170, 160, 110, Color(1, .9, .8), "stream"],
		["cluster", 830, 170, 170, Color(.85, .9, 1), "lmc"], ["cluster", 170, 140, 120, Color(.85, .9, 1), "smc"], ["star", 820, 120, 30, Color(1, .7, .6), "rogue"],
	],
	[  # 7 the Local Group to Laniakea
		["spiral", 820, 170, 230, Color(1, .92, .8), "galaxy_tilt"], ["spiral", 170, 160, 160, Color(.85, .9, 1), "galaxy_face"], ["cluster", 500, 120, 300, Color(1, .92, .85), "group"], ["cluster", 160, 150, 200, Color(.9, .92, 1), "group"],
		["cluster", 840, 150, 200, Color(1, .9, .8), "group"], ["star", 840, 140, 60, Color(1, .85, .7), "jets"], ["cluster", 170, 150, 220, Color(1, .92, .85), "dense"], ["cluster", 830, 160, 260, Color(1, .92, .85), "dense"],
		["nebula", 820, 200, 420, Color(1, .82, .6), "pull"], ["web", 0, 0, 0, Color(1, .85, .6), "flow"], ["star", 820, 120, 30, Color(1, .7, .6), "rogue"],
	],
	[  # 8 the cosmic web
		["cluster", 830, 150, 230, Color(1, .92, .85), "dense"], ["web", 0, 0, 0, Color(1, .9, .75), "knot"], ["web", 0, 0, 0, Color(.9, .9, 1), "wall"], ["web", 0, 0, 0, Color(1, .88, .7), "wall"],
		["void", 0, 0, 0, Color(.6, .6, .7), ""], ["star", 840, 140, 18, Color(.8, .9, 1), "quasars"], ["nebula", 500, 330, 800, Color(.55, .65, 1), "cold"], ["star", 840, 130, 22, Color(1, .45, .35), "redshift"],
		["nebula", 500, 330, 900, Color(1, .75, .5), "cmb"], ["nebula", 500, 330, 900, Color(1, .9, .75), "horizon"], ["star", 820, 120, 30, Color(1, .7, .6), "rogue"],
	],
	[  # 9 the brane
		# TODO 428: one language with the chapter's own picture — universes as bubbles in the bulk.
		["bubble", 760, 40, 30, Color(1, .9, .72), "skin"], ["bubble", 560, 40, 30, Color(1, .88, .7), "ripples"], ["bubble", 150, 130, 30, Color(.8, .86, 1), "bulk"], ["bubble", 150, 290, 30, Color(.85, .9, 1), "leak"],
		["bubble", 1060, 230, 170, Color(.6, .88, .95), "alpha"], ["bubble", 1050, 440, 130, Color(.9, .8, 1), "beta"], ["bubble", 40, 330, 120, Color(.85, .88, .95), "gap"], ["bubble", 150, 80, 120, Color(1, .78, .55), "front"],
		["bubble", 900, 600, 30, Color(.8, .88, 1), "relic"], ["bubble", 150, 110, 30, Color(1, .95, .85), "strings"], ["bubble", 1460, 325, 640, Color(1, .62, .5), "other"],
	],
]

static func look(stage: int, wave: int) -> Array:
	var row: Array = LOOKS[clampi(stage, 0, LOOKS.size() - 1)]
	return row[clampi(wave - 1, 0, row.size() - 1)]

static func glow(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, col)

static func draw(ci: CanvasItem, stage: int, wave: int, t: float, a: float) -> void:
	# The zone's own sky, at strength a (0..1).
	if a <= 0.0:
		return
	var L: Array = look(stage, wave)
	var kind: String = L[0]
	var p := Vector2(float(L[1]), float(L[2]))
	var r: float = float(L[3])
	var col: Color = L[4]
	var extra: String = L[5]
	var seed_n: int = stage * 31 + wave * 7
	var col_raw: Color = col
	# (TODO 431/432: the city and Earth zones now carry their own light; no shared palette lerp.)
	# A wash of the zone's colour from one corner and its own scatter of stars: never the same twice.
	var corner := Vector2(-80 if seed_n % 2 == 0 else 1080, -60 if seed_n % 3 == 0 else 700)
	# Each zone its own light: a whole-screen tint in its colour from its own corner.
	var wash: float = .7 if (stage == 0 and wave == 1) else 1.0  # (style review: the loudest frame)
	glow(ci, corner, 900.0 + float(seed_n % 5) * 70.0, Color(desat(col, .2), (.14 + .02 * float(seed_n % 4)) * a * wash))
	# The zone's own motion: a slow stream of motes at its own angle and pace, in its colour.
	var dir_a: float = float(seed_n) * 1.37
	var dir := Vector2.from_angle(dir_a)
	var pace: float = 14.0 + float(seed_n % 7) * 6.0
	for i in range(16 if stage == 9 else 52):
		var h: float = absf(fmod(sin(float(seed_n * 61 + i * 13)) * 43758.5453, 1.0))
		var h2: float = absf(fmod(sin(float(seed_n * 67 + i * 17)) * 12345.678, 1.0))
		var along: float = fmod(h * 1400.0 + t * pace * (.6 + h2), 1400.0) - 700.0
		var across: float = (h2 - .5) * 760.0
		var mp: Vector2 = Vector2(500, 325) + dir * along + dir.orthogonal() * across
		var edge: float = clampf(maxf(absf(mp.x - 500.0) / 500.0, absf(mp.y - 325.0) / 325.0), 0.0, 1.0)
		var ma: float = (.18 + .3 * h2) * edge * a   # quiet toward the centre where the battle is
		ci.draw_line(mp - dir * (6.0 + 10.0 * h2), mp, Color(desat(col, .2).lerp(Color.WHITE, .3), ma), 1.2, true)
	# A slower layer of larger, fainter motes behind: parallax, so even a still zone drifts.
	for i in range(16):
		var h3: float = absf(fmod(sin(float(seed_n * 83 + i * 23)) * 43758.5453, 1.0))
		var h4: float = absf(fmod(sin(float(seed_n * 89 + i * 29)) * 12345.678, 1.0))
		var along2: float = fmod(h3 * 1400.0 + t * pace * .35, 1400.0) - 700.0
		var mp2: Vector2 = Vector2(500, 325) + dir * along2 + dir.orthogonal() * (h4 - .5) * 820.0
		var edge2: float = clampf(maxf(absf(mp2.x - 500.0) / 500.0, absf(mp2.y - 325.0) / 325.0), 0.0, 1.0)
		if stage == 9:
			edge2 = 0.0  # this chapter's sky has its own drifting bubbles: no loose glows to read as strays
		glow(ci, mp2, 9.0 + 9.0 * h4, Color(desat(col, .3).lerp(Color.WHITE, .2), (.08 + .07 * h3) * edge2 * a))
	glow(ci, Vector2(1000, 650) - corner, 700.0, Color(desat(col, .5), .04 * a))
	if not kind in ["planet", "ringed", "limb", "city"]:
		a *= 1.3  # (style review: the dust-and-light zones read too faint)
	for i in range(60):
		var h: float = fmod(sin(float(seed_n * 97 + i * 13)) * 43758.5453, 1.0)
		var h2: float = fmod(sin(float(seed_n * 57 + i * 31)) * 24634.6345, 1.0)
		var sp := Vector2(absf(h) * 1100.0 - 50.0, absf(h2) * 720.0 - 35.0)
		var tw: float = .5 + .5 * sin(t * (1.0 + absf(h) * 2.0) + i)
		ci.draw_circle(sp, .8 + absf(h2) * 1.2, Color(1, .97, .9, (.08 + .18 * tw) * a))
	if stage in [2, 3] and kind != "belt" and kind != "world":
		# An orbit sweeping across this zone's sky, its angle the zone's own.
		var orb_c := Vector2(500, 325) + Vector2.from_angle(seed_n * .9) * 900.0
		var pts := PackedVector2Array()
		for k in range(97):
			var ang: float = (orb_c - Vector2(500, 325)).angle() + PI + (k - 48) * .012
			pts.append(orb_c + Vector2.from_angle(ang) * 980.0)
		ci.draw_polyline(pts, Color(1, .95, .85, .07 * a), 1.0, true)
	if stage == 5:
		# The constellation round the named star: a few faint links.
		var prev := Vector2(-1, -1)
		for i in range(6):
			var h: float = absf(fmod(sin(float(seed_n * 71 + i * 17)) * 43758.5453, 1.0))
			var h2: float = absf(fmod(sin(float(seed_n * 73 + i * 19)) * 12345.678, 1.0))
			var cp := Vector2(80.0 + h * 840.0, 60.0 + h2 * 230.0)
			ci.draw_circle(cp, 1.8, Color(1, .97, .9, .5 * a))
			if prev.x >= 0.0:
				ci.draw_line(prev, cp, Color(1, .95, .85, .09 * a), 1.0, true)
			prev = cp
	match kind:
		"planet", "ringed":
			planet(ci, p, r, col, extra, t, a)
		"limb":
			limb(ci, p, r, col, extra, t, a)
		"star":
			star(ci, p, r, col, extra, t, a)
		"belt":
			belt(ci, col, extra, t, a, seed_n)
		"nebula":
			nebula(ci, p, r, col, extra, t, a)
		"spiral":
			spiral(ci, p, r, col, extra, t, a)
		"cluster":
			cluster(ci, p, r, col, extra, t, a, seed_n)
		"web":
			web(ci, col, extra, t, a, seed_n)
		"void":
			glow(ci, Vector2(500, 325), 700.0, Color(0, 0, 0, .55 * a))
			for i in range(5):
				var vp := Vector2(150 + i * 180, 120 + (i % 2) * 380)
				glow(ci, vp, 18.0, Color(col, .3 * a))
		"sheet":
			sheet(ci, col, extra, t, a, seed_n)
		"bubble":
			bubble_sky(ci, col, extra, t, a, seed_n)
		"orbit":
			earth_sky(ci, col, extra, t, a)
		"skyline":
			city_sky(ci, col_raw, extra, t, a)
		"world":
			world_sky(ci, col_raw, extra, t, a)
		"city":
			city(ci, col, extra, t, a, seed_n)
	label(ci, stage, wave, kind, p, r, a)

static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, rot: float, col: Color, width: float) -> void:
	# An ellipse as a polyline (a scaled transform would thicken the line unevenly).
	var pts := PackedVector2Array()
	for k in range(65):
		var t: float = k * TAU / 64.0
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry).rotated(rot))
	ci.draw_polyline(pts, col, width, true)

static var hush: float = 1.0   # (TODO 518: 0 while the expedition's stake show plays over the field)

static func label(ci: CanvasItem, stage: int, wave: int, kind: String, p: Vector2, r: float, a_in: float) -> void:
	# A small chart label by the zone's body, as on the zone map: where you are.
	if not ("font" in ci) or ci.font == null:
		return
	var a: float = a_in * hush
	if a <= 0.0:
		return
	var ZM = load("res://scripts/zone_map.gd")
	var name_zh: String
	var name_en: String
	if wave >= 11:
		return  # the colossus has its own banner
	name_zh = str(ZM.PLACES[clampi(stage, 0, 9)][wave - 1][0])
	name_en = str(ZM.PLACES[clampi(stage, 0, 9)][wave - 1][1]).to_upper()
	var at: Vector2
	if kind in ["bubble", "orbit", "skyline", "world"] and r <= 30.0:
		at = p
	elif kind == "world":
		var rw: float = minf(r, 200.0)
		at = p + Vector2(-20.0, -rw - 22.0)
		ci.draw_line(p + Vector2(0, -rw - 3.0), at + Vector2(14.0, 4.0), Color(1, .95, .85, .25 * a), 1.0, true)
	elif kind in ["planet", "ringed", "star", "spiral", "cluster", "nebula", "bubble", "orbit", "world"]:
		var rr: float = minf(r, 165.0) if kind in ["planet", "ringed"] else (minf(r, 200.0) if kind in ["bubble", "orbit", "world"] else minf(r, 120.0))
		var side: float = -1.0 if p.x > 500.0 else 1.0
		at = p + Vector2(side * (rr * .75 + 24.0), -rr * .75 - 12.0)
		var tip: Vector2 = p + Vector2(side * rr * .55, -rr * .55)
		ci.draw_line(tip, at + Vector2(-side * 4.0, 4.0), Color(1, .95, .85, .25 * a), 1.0, true)
		if side < 0.0:
			var w: float = ci.font.get_string_size(name_zh, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			at.x -= w
	else:
		at = Vector2(60, 200)
	var loc: String = TranslationServer.get_locale()
	var zh_on: bool = loc.begins_with("zh") and not loc.begins_with("zh_TW")
	var shown: String = name_zh
	if not zh_on:
		var tr: String = TranslationServer.translate(name_zh)
		shown = name_en.capitalize() if (loc.begins_with("en") or tr == name_zh) else tr   # each language's own name (TODO 441)
	ci.draw_string(ci.font, at, shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, .95, .85, .42 * a))
	if zh_on:
		ci.draw_string(ci.font, at + Vector2(0, 13), name_en, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, .95, .85, .25 * a))

static func desat(c: Color, k: float = .8) -> Color:
	# The house palette: near-grey bodies, only a hint of their own colour.
	var g: float = c.r * .3 + c.g * .59 + c.b * .11
	return c.lerp(Color(g, g, g, c.a), k)

static func planet(ci: CanvasItem, p: Vector2, r_in: float, col_in: Color, extra: String, t: float, a_in: float) -> void:
	# A world drawn in line, lit from the upper left: a dark disc, latitude lines, a soft terminator
	# light, a gold rim on the lit edge. Kept grey (the gold belongs to stars and colossi), kept
	# small and to the edge (V3 style review: under a quarter of the screen's height).
	var r: float = minf(r_in, 165.0)
	var a: float = a_in * .95
	# Its own colour, held back (user 11-29: colour yes, never loud); the worlds known by colour
	# (Mars, the ice giants, Titan) keep a little more of it.
	var col: Color = desat(col_in, .3 if extra in ["mars", "dark_spot", "tilted", "haze"] else .5)
	var light := Vector2(-.6, -.55).normalized()
	glow(ci, p, r * 1.4, Color(col, .07 * a))
	ci.draw_circle(p, r, Color(.022, .022, .026, .95 * a))
	glow(ci, p + light * r * .42, r * .95, Color(col, .26 * a))
	# Latitude lines: flattened circles, fading toward the poles.
	for k in range(-3, 4):
		var yo: float = k * r * .24
		var rr: float = sqrt(maxf(0.0, r * r - yo * yo))
		ellipse(ci, p + Vector2(0, yo), rr, rr * .16, 0.0, Color(col.lerp(Color.WHITE, .25), (.2 - absf(k) * .03) * a), 1.0)
	ci.draw_arc(p, r, 0, TAU, 96, Color(col.lerp(Color.WHITE, .3), .42 * a), 1.2, true)
	ci.draw_arc(p, r, light.angle() - 1.1, light.angle() + 1.1, 64, Color(ACCENT, .55 * a), 1.8, true)
	if extra == "asteroid":
		# A near-Earth asteroid close by: a lumpy outline, its long orbit sweeping past the Sun.
		ellipse(ci, Vector2(500, 330), 520.0, 150.0, -.2, Color(1, .9, .75, .14 * a), 1.0)
	if extra == "vesta":
		# Vesta: its great southern crater (Rheasilvia), dark inside, a bright rim and central peak.
		var cc: Vector2 = p + Vector2(0, r * .42)
		var pts := PackedVector2Array()
		for k in range(32):
			pts.append(cc + Vector2(cos(k * TAU / 32.0) * r * .55, sin(k * TAU / 32.0) * r * .26))
		ci.draw_colored_polygon(pts, Color(0, 0, 0, .45 * a))
		ellipse(ci, cc, r * .55, r * .26, 0.0, Color(col.lerp(Color.WHITE, .5), .6 * a), 1.8)
		ci.draw_circle(cc, r * .05, Color(col.lerp(Color.WHITE, .5), .55 * a))
	if extra == "heart":
		# Pluto: the bright heart (Tombaugh Regio).
		var hc: Vector2 = p + Vector2(r * .12, r * .15)
		var hp := PackedVector2Array()
		for k in range(40):
			var th: float = k * TAU / 40.0
			hp.append(hc + Vector2(16.0 * pow(sin(th), 3.0), -(13.0 * cos(th) - 5.0 * cos(2.0 * th) - 2.0 * cos(3.0 * th) - cos(4.0 * th))) * r * .022)
		ci.draw_colored_polygon(hp, Color(1, .96, .9, .3 * a))
	if extra == "craters":
		# Mercury: a hard crescent — the night side is a dark disc pushed away from the light.
		ci.draw_circle(p - light * r * .55, r * .92, Color(.02, .02, .025, .8 * a))
	if extra == "clouds":
		# Venus: a pale, even haze over the whole disc.
		glow(ci, p, r * 1.15, Color(1, .95, .8, .22 * a))
		ci.draw_circle(p, r * .98, Color(.9, .85, .7, .07 * a))
	if extra == "dark_spot":
		glow(ci, p, r * 1.2, Color(.4, .6, 1, .16 * a))
	match extra:
		"craters", "lumpy", "bright_spot", "asteroid", "vesta":
			for i in range(12):
				var ang: float = i * 2.399
				var d: float = r * (.15 + .65 * fmod(i * .618, 1.0))
				ci.draw_arc(p + Vector2.from_angle(ang) * d, r * (.04 + .05 * fmod(i * .37, 1.0)), 0, TAU, 16, Color(col, .2 * a), 1.0, true)
			if extra == "bright_spot":
				glow(ci, p + light * r * .3, r * .1, Color(1, 1, .95, .5 * a))
		"bands_spot", "dark_spot":
			for k in range(-4, 5):
				var yb: float = k * r * .19
				var rb: float = sqrt(maxf(0.0, r * r - yb * yb))
				ellipse(ci, p + Vector2(0, yb), rb * .98, rb * .16, 0.0, Color(col.lerp(Color.WHITE, .2) if k % 2 == 0 else col.darkened(.3), (.22 if k % 2 == 0 else .12) * a), 3.0 if k % 2 == 0 else 1.5)
			var spot: Vector2 = p + Vector2(-r * .3, r * .25)
			ellipse(ci, spot, r * .16, r * .1, 0.0, Color(Color(1, .5, .35) if extra == "bands_spot" else col.darkened(.4), .6 * a), 1.6)
			if extra == "bands_spot":
				ci.draw_circle(spot, r * .07, Color(1, .45, .3, .25 * a))
		"cracks":
			for i in range(7):
				var a0: float = i * .9
				ci.draw_line(p + Vector2.from_angle(a0) * r * .1, p + Vector2.from_angle(a0 + .5) * r * .85, Color(col, .18 * a), 1.0, true)
		"heart_old":
			pass
		"ice":
			glow(ci, p + Vector2(0, -r * .6), r * .35, Color(1, 1, 1, .3 * a))
		"mars":
			glow(ci, p + Vector2(0, -r * .72), r * .2, Color(1, 1, 1, .25 * a))
		"dots", "ring_thin":
			for i in range(12):
				var orb: float = r * (1.6 if extra == "dots" else 1.9)
				ci.draw_circle(p + Vector2(cos(t * .2 + i * TAU / 12.0) * orb, sin(t * .2 + i * TAU / 12.0) * orb * .35), 1.6, Color(ACCENT, .6 * a))
		"geo":
			# Geostationary: one bright ring far out on the equator, satellites parked along it.
			ellipse(ci, p, r * 3.2, r * .7, 0.0, Color(ACCENT, .3 * a), 1.4)
			for i in range(9):
				var ga: float = i * TAU / 9.0 + t * .05
				ci.draw_circle(p + Vector2(cos(ga) * r * 3.2, sin(ga) * r * .7), 1.8, Color(1, .95, .85, .6 * a))
		"transfer":
			# Cislunar space: the Moon far off, a transfer orbit drawn between them, dashed.
			var mp: Vector2 = Vector2(860, 150)
			ci.draw_arc(mp, 26.0, 0, TAU, 32, Color(.85, .85, .82, .5 * a), 1.4, true)
			glow(ci, mp, 40.0, Color(.85, .85, .82, .12 * a))
			for k in range(18):
				var q0: float = k / 18.0
				var q1: float = q0 + .5 / 18.0
				var c0: Vector2 = p.lerp(mp, q0) + Vector2(0, -sin(q0 * PI) * 160.0)
				var c1: Vector2 = p.lerp(mp, q1) + Vector2(0, -sin(q1 * PI) * 160.0)
				ci.draw_line(c0, c1, Color(1, .95, .85, .25 * a), 1.0, true)
		"heart":
			ci.draw_arc(p + Vector2(r * 2.2, -r * .9), r * .4, 0, TAU, 32, Color(.85, .85, .85, .45 * a), 1.2, true)
	if extra == "rings" or extra == "tilted":
		for k in range(4):
			var rk: float = r * (1.35 + k * .15)
			ellipse(ci, p, rk, rk * .28, -.35 if extra == "rings" else 1.2, Color(col.lerp(Color.WHITE, .3), (.5 - k * .08) * a), 2.0 - k * .3)

static func limb(ci: CanvasItem, p: Vector2, r: float, col: Color, extra: String, t: float, a: float) -> void:
	# A huge world below: just its curve, the air glowing along it.
	col = desat(col, .75)
	ci.draw_circle(p, r, Color(.025, .026, .03, .95 * a))
	for k in range(4):
		ci.draw_arc(p, r + k * 6.0, 0, TAU, 256, Color(col, (.22 - k * .05) * a), 2.0, true)
	ci.draw_arc(p, r, -PI * .75, -PI * .25, 128, Color(ACCENT, .45 * a), 1.6, true)
	glow(ci, p + Vector2(0, -r), r * .5, Color(col, .08 * a))
	if extra == "station":
		var sp := Vector2(760, 170)
		ci.draw_line(sp + Vector2(-60, 0), sp + Vector2(60, 0), Color(.9, .9, .85, .5 * a), 2.0, true)
		for x in [-60, -40, 40, 60]:
			ci.draw_rect(Rect2(sp + Vector2(x - 8, -18), Vector2(16, 36)), Color(.75, .75, .72, .3 * a), false, 1.0)
		ci.draw_rect(Rect2(sp + Vector2(-10, -6), Vector2(20, 12)), Color(.9, .9, .85, .6 * a))
	if extra in ["phobos", "triton"]:
		var mp2: Vector2 = Vector2(760, 200) if extra == "phobos" else Vector2(260, 190)
		var mr: float = 30.0 if extra == "phobos" else 26.0
		ci.draw_circle(mp2, mr, Color(.03, .03, .035, .95 * a))
		glow(ci, mp2 + Vector2(-mr * .3, -mr * .3), mr * 1.1, Color(desat(col, .4), .2 * a))
		ci.draw_arc(mp2, mr, -2.4, -.2, 32, Color(ACCENT, .55 * a), 1.4, true)
		if extra == "phobos":
			ci.draw_arc(mp2 + Vector2(mr * .3, mr * .1), mr * .3, 0, TAU, 16, Color(desat(col, .4), .35 * a), 1.0, true)
	if extra == "moonrise":
		var ep := Vector2(780, 160)
		ci.draw_circle(ep, 46, Color(.03, .03, .035, .9 * a))
		ci.draw_arc(ep, 46, PI * .9, PI * 1.9, 48, Color(ACCENT, .6 * a), 1.6, true)
		glow(ci, ep, 70, Color(.8, .85, .9, .12 * a))

static func star(ci: CanvasItem, p: Vector2, r: float, col_in: Color, extra: String, t: float, a: float) -> void:
	var col: Color = desat(col_in, .3)
	var beat: float = .5 + .5 * sin(t * 1.3)
	if extra in ["sun", "corona"] or r > 100.0:
		a *= .4
	if extra in ["jets", "redshift", "quasars"]:
		a *= .6  # big suns were the loudest thing on screen (style review): held down
	glow(ci, p, r * 4.0, Color(col, (.18 + .05 * beat) * a))
	glow(ci, p, r * 1.6, Color(col.lerp(Color.WHITE, .5), .55 * a))
	ci.draw_circle(p, r * .45, Color(col.lerp(Color.WHITE, .7), .85 * a))
	# Diffraction spikes, as a telescope sees a star.
	for k in range(4):
		var d := Vector2.from_angle(k * PI * .5 + .785)
		ci.draw_line(p - d * r * 3.0, p + d * r * 3.0, Color(col, .18 * a), 1.2, true)
	match extra:
		"corona":
			for k in range(10):
				var ang: float = PI + (k - 5) * .14
				var base: Vector2 = p + Vector2.from_angle(ang) * r * .95
				var tip: Vector2 = base + Vector2.from_angle(ang + sin(t * .4 + k) * .2) * r * (.15 + .1 * fmod(k * .37, 1.0))
				ci.draw_line(base, tip, Color(1, .6, .3, .45 * a), 3.0, true)
		"binary", "binary_white":
			var cp: Vector2 = p + Vector2.from_angle(t * .15) * r * 2.2
			glow(ci, cp, r * 1.2, Color(col.lerp(Color.WHITE, .3), .4 * a))
			ci.draw_circle(cp, r * .22, Color(1, 1, 1, .8 * a))
			if extra == "binary":
				ci.draw_circle(p + Vector2(-r * 5.0, r * 3.0), r * .12, Color(1, .5, .4, .7 * a))
		"flare":
			glow(ci, p + Vector2(r * .6, -r * .4), r * (.6 + .6 * beat), Color(1, .7, .5, .35 * a))
		"disk":
			ci.draw_set_transform(p, .3, Vector2(1.0, .3))
			ci.draw_arc(Vector2.ZERO, r * 2.6, 0, TAU, 64, Color(col, .3 * a), 2.0, true)
			ci.draw_arc(Vector2.ZERO, r * 3.4, 0, TAU, 64, Color(col, .18 * a), 2.0, true)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		"hole":
			ci.draw_circle(p, r * .6, Color(0, 0, 0, .95 * a))
			ci.draw_set_transform(p, -.2, Vector2(1.0, .32))
			ci.draw_arc(Vector2.ZERO, r * 1.3, 0, TAU, 96, Color(1, .75, .4, .7 * a), 4.0, true)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			ci.draw_arc(p, r * .75, PI, TAU, 48, Color(1, .85, .55, .5 * a), 2.0, true)
		"eclipse":
			ci.draw_circle(p, r * .5, Color(.01, .01, .015, a))
			ci.draw_arc(p, r * .52, 0, TAU, 64, Color(1, .95, .85, .9 * a), 2.0, true)
		"einstein":
			ci.draw_arc(p, r * 2.0, 0, TAU, 96, Color(1, .95, .8, .45 * a), 2.5, true)
		"jets":
			ci.draw_line(p + Vector2(-r * .2, -r * .2), p + Vector2(-r * 3.2, -r * 3.0), Color(.8, .9, 1, .35 * a), 3.0, true)
			ci.draw_line(p + Vector2(r * .2, r * .2), p + Vector2(r * 3.2, r * 3.0), Color(.8, .9, 1, .35 * a), 3.0, true)
			ci.draw_line(p + Vector2(-r * .9, 0), p + Vector2(r * .9, 0), Color(0, 0, 0, .7 * a), r * .2, true)
		"quasars":
			for i in range(6):
				var qp := Vector2(120 + i * 160, 100 + (i % 3) * 200)
				glow(ci, qp, 14.0, Color(col, .6 * a))
				ci.draw_line(qp + Vector2(0, -24), qp + Vector2(0, 24), Color(col, .3 * a), 1.0, true)
		"comet", "streak":
			var dir := Vector2(-1, .35).normalized()
			for k in range(10):
				ci.draw_line(p - dir * k * 22.0 * (2.0 if extra == "comet" else 1.0), p - dir * (k + 1) * 22.0 * (2.0 if extra == "comet" else 1.0), Color(col, (.45 - k * .04) * a), (6.0 - k * .5) * (1.5 if extra == "comet" else 1.0), true)
		"probe":
			ci.draw_line(p + Vector2(-14, 0), p + Vector2(14, 0), Color(1, 1, 1, .6 * a), 1.5, true)
			ci.draw_arc(p + Vector2(0, 6), 10, PI, TAU, 16, Color(1, 1, 1, .6 * a), 1.5, true)
			glow(ci, Vector2(500 + (p.x - 500) * -.6, 560), 20.0, Color(1, .9, .7, .5 * a))
		"redshift":
			ci.draw_set_transform(p, .6, Vector2(1.8, 1.0))
			glow(ci, Vector2.ZERO, r * 2.0, Color(1, .4, .3, .5 * a))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)

static func belt(ci: CanvasItem, col_in: Color, extra: String, t: float, a: float, seed_n: int) -> void:
	var col: Color = desat(col_in, .7)
	if extra in ["disc", "shell", "sphere"]:
		# The Oort cloud's three looks: the Hills cloud a dusty disc seen edge-on, the inner shell
		# an arc of comets, the outer cloud a whole faint sphere around a distant Sun.
		var sun := Vector2(500, 330)
		glow(ci, sun, 26.0, Color(1, .9, .7, .5 * a))
		for i in range(260):
			var h: float = absf(fmod(sin(float(seed_n * 13 + i * 7)) * 43758.5453, 1.0))
			var h2: float = absf(fmod(sin(float(seed_n * 29 + i * 11)) * 12345.678, 1.0))
			var ang: float = h * TAU + t * .01
			var dp: Vector2
			if extra == "disc":
				dp = sun + Vector2(cos(ang) * (300.0 + h2 * 260.0), sin(ang) * (40.0 + h2 * 30.0))
			elif extra == "shell":
				var arc: float = -PI * .9 + h * PI * .8
				dp = sun + Vector2.from_angle(arc) * (380.0 + (h2 - .5) * 50.0)
			else:
				dp = sun + Vector2.from_angle(ang) * (300.0 + h2 * 20.0) * Vector2(1.0, .9)
			ci.draw_circle(dp, .8 + h2 * 1.4, Color(col, (.25 + .35 * h2) * a))
		if extra == "sphere":
			ellipse(ci, sun, 310.0, 279.0, 0.0, Color(col, .12 * a), 1.0)
		return
	# A band of bodies across the sky, drifting slowly.
	var n: int = 220 if extra == "dense" else (90 if extra == "sparse" else 140)
	for i in range(n):
		var h: float = absf(fmod(sin(float(seed_n * 13 + i * 7)) * 43758.5453, 1.0))
		var h2: float = absf(fmod(sin(float(seed_n * 29 + i * 11)) * 12345.678, 1.0))
		var x: float = fmod(h * 1200.0 + t * (6.0 + 10.0 * h2), 1200.0) - 100.0
		var band: float = 60.0 + (h2 - .5) * (260.0 if extra == "dense" else 420.0)
		var y: float = band + x * .22
		var s: float = (1.0 + h2 * 3.5) * (1.4 if extra == "dense" else 1.0)
		if extra == "comets" and i % 18 == 0:
			ci.draw_line(Vector2(x, y), Vector2(x + 40, y - 12), Color(col, .3 * a), 1.5, true)
		var pts := PackedVector2Array()
		for k in range(5):
			pts.append(Vector2(x, y) + Vector2.from_angle(k * TAU / 5.0 + h * 6.0) * s * (.7 + .3 * fmod(k * .6 + h, 1.0)))
		ci.draw_colored_polygon(pts, Color(col, (.12 + .25 * h2) * a))

static func nebula(ci: CanvasItem, p: Vector2, r: float, col_in: Color, extra: String, t: float, a: float) -> void:
	var col: Color = desat(col_in, .6)
	for k in range(5):
		var off := Vector2(sin(k * 2.1 + t * .03) * r * .3, cos(k * 1.7 + t * .025) * r * .2)
		glow(ci, p + off, r * (.5 + k * .12), Color(col, .07 * a))
	match extra:
		"bow":
			for k in range(4):
				ci.draw_arc(p + Vector2(k * 30.0, 0), r * .6 + k * 18.0, PI * .6, PI * 1.4, 64, Color(col, (.3 - k * .06) * a), 2.0, true)
		"edge":
			ci.draw_arc(p + Vector2(-r * .2, 0), r * .9, -PI * .45, PI * .45, 96, Color(col, .3 * a), 2.5, true)
		"pull":
			for k in range(16):
				var from: Vector2 = p + Vector2.from_angle(k * TAU / 16.0) * r * 1.4
				ci.draw_line(from, from.lerp(p, .6), Color(col, .12 * a), 1.0, true)
		"cmb", "cold", "horizon":
			a *= .6
			for i in range(40):
				var mp := Vector2(fmod(i * 137.0, 1000.0), fmod(i * 89.0, 650.0))
				glow(ci, mp, 60.0 + fmod(i * 17.0, 50.0), Color(col if i % 2 == 0 else col.darkened(.3), .05 * a))
			if extra == "horizon":
				ci.draw_arc(Vector2(500, 325), 560, 0, TAU, 128, Color(col, .3 * a), 3.0, true)
		"bar":
			ci.draw_set_transform(p, .45, Vector2(1.0, .25))
			glow(ci, Vector2.ZERO, r * .9, Color(col, .25 * a))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)

static func spiral(ci: CanvasItem, p: Vector2, r: float, col: Color, extra: String, t: float, a: float) -> void:
	var tilt: float = .35 if extra in ["galaxy_tilt", "arm", "arm_dust"] else 1.0
	var spin: float = t * .01
	for arm in range(2 if extra.begins_with("galaxy") else 1):
		for i in range(140):
			var q: float = i / 140.0
			var ang: float = arm * PI + q * 5.0 + spin
			var d: float = r * (.08 + .9 * q)
			var sp: Vector2 = p + Vector2(cos(ang) * d, sin(ang) * d * tilt)
			var s: float = 10.0 + 30.0 * (1.0 - q)
			glow(ci, sp, s, Color(col, (.05 + .06 * (1.0 - q)) * a))
			if i % 3 == 0:
				ci.draw_circle(sp + Vector2(fmod(i * 7.0, 13.0) - 6.0, fmod(i * 5.0, 11.0) - 5.0), 1.1, Color(1, .97, .9, .45 * a))
	if extra == "arm_dust":
		ci.draw_line(p + Vector2(-r, r * .1), p + Vector2(r, -r * .15), Color(0, 0, 0, .35 * a), 14.0, true)
	if extra.begins_with("galaxy"):
		glow(ci, p, r * .25, Color(1, .95, .85, .5 * a))

static func cluster(ci: CanvasItem, p: Vector2, r: float, col: Color, extra: String, t: float, a: float, seed_n: int) -> void:
	if extra in ["stream", "lmc", "smc"]:
		# A dwarf torn into a stream across the sky; the Large Cloud with its bar; the Small, a teardrop.
		for i in range(150):
			var h: float = absf(fmod(sin(float(seed_n * 17 + i * 3)) * 43758.5453, 1.0))
			var h2: float = absf(fmod(sin(float(seed_n * 23 + i * 5)) * 12345.678, 1.0))
			var cp: Vector2
			if extra == "stream":
				var q: float = h
				cp = Vector2(-40.0 + q * 1080.0, 120.0 + sin(q * 3.2) * 70.0 + (h2 - .5) * 30.0)
			elif extra == "lmc":
				cp = p + Vector2((h - .5) * r * 2.2, (h2 - .5) * r * .9).rotated(-.4) + Vector2(sin(h * 9.0) * 30.0, 0)
			else:
				var tq: float = h
				cp = p + Vector2((tq - .3) * r * 1.6, (h2 - .5) * r * (1.0 - tq) * 1.1)
			ci.draw_circle(cp, .8 + h2 * 1.3, Color(1, .97, .9, (.25 + .3 * h2) * a))
			if i % 6 == 0:
				glow(ci, cp, 22.0, Color(col, .06 * a))
		if extra == "lmc":
			ellipse(ci, p, r * .7, r * .16, -.4, Color(col, .22 * a), 3.0)
		return
	var n: int = 60 if extra == "dense" else (14 if extra == "group" else 40)
	for i in range(n):
		var h: float = absf(fmod(sin(float(seed_n * 17 + i * 3)) * 43758.5453, 1.0))
		var h2: float = absf(fmod(sin(float(seed_n * 23 + i * 5)) * 12345.678, 1.0))
		var cp: Vector2 = p + Vector2.from_angle(h * TAU) * r * pow(h2, .7)
		if extra in ["group", "dense"]:
			ci.draw_set_transform(cp, h * 3.0, Vector2(1.0, .4 + .5 * h2))
			glow(ci, Vector2.ZERO, 8.0 + 14.0 * h, Color(col, (.25 + .2 * h2) * a))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			glow(ci, cp, 14.0 + 20.0 * h, Color(col, (.05 + .06 * h2) * a))
			ci.draw_circle(cp, 1.0, Color(1, .97, .9, .45 * a))

static func web(ci: CanvasItem, col: Color, extra: String, t: float, a: float, seed_n: int) -> void:
	# The cosmic web, each zone one signature: a knot of clusters, a great wall, a flow.
	col = desat(col, .3)
	var nodes: Array = []
	for i in range(16):
		var h: float = absf(fmod(sin(float(seed_n * 41 + i * 9)) * 43758.5453, 1.0))
		var h2: float = absf(fmod(sin(float(seed_n * 43 + i * 7)) * 12345.678, 1.0))
		var np := Vector2(h * 1000.0, h2 * 650.0)
		if extra == "wall":
			# A long wall: the nodes strung along one band across the sky.
			var along: float = h
			np = Vector2(-50.0 + along * 1100.0, 110.0 + along * (90.0 if seed_n % 2 == 0 else -40.0) + (h2 - .5) * 70.0)
		elif extra == "knot":
			np = Vector2(820, 170) + Vector2.from_angle(h * TAU) * 160.0 * pow(h2, .6)
		nodes.append(np)
	for i in range(nodes.size()):
		for j in range(i + 1, nodes.size()):
			var d: float = Vector2(nodes[i]).distance_to(nodes[j])
			var reach: float = 300.0 if extra == "wall" else (190.0 if extra == "knot" else 260.0)
			if d < reach:
				ci.draw_line(nodes[i], nodes[j], Color(col, (.05 + .16 * (1.0 - d / reach)) * a), 1.6, true)
		glow(ci, nodes[i], 30.0 if extra != "knot" else 22.0, Color(col, .24 * a))
	if extra == "knot":
		glow(ci, Vector2(820, 170), 120.0, Color(col, .18 * a))
	if extra == "flow":
		for i in range(22):
			var from := Vector2(fmod(i * 173.0, 1000.0), fmod(i * 97.0, 650.0))
			ci.draw_line(from, from.lerp(Vector2(860, 160), .4), Color(col, .1 * a), 1.0, true)

static func sheet(ci: CanvasItem, col_in: Color, extra: String, t: float, a_in: float, seed_n: int) -> void:
	# The bulk and its branes, each zone one signature shape.
	var col: Color = desat(col_in, .25)
	var a: float = a_in * 3.0  # (style review: the shapes were barely visible behind the chapter's rings)
	match extra:
		"ours", "ripples":
			var amp: float = 34.0 if extra == "ripples" else 10.0
			for i in range(18):
				var pts := PackedVector2Array()
				for k in range(26):
					var x: float = -60.0 + k * 46.0
					var r0: float = Vector2(x, 0).distance_to(Vector2(780, 0))
					var wv: float = sin(r0 * .03 - t * 1.2) * amp if extra == "ripples" else sin(x * .012 + t * .15 + i * .4) * amp
					pts.append(Vector2(x, 470.0 + i * 10.0 + wv))
				ci.draw_polyline(pts, Color(col, (.16 - i * .007) * a), 1.0, true)
		"bulk":
			for i in range(14):
				var x2: float = 40.0 + i * 70.0
				ci.draw_line(Vector2(x2, 0), Vector2(x2, 650), Color(col, .06 * a), 1.0, true)
			for k in range(40):
				glow(ci, Vector2(fmod(k * 131.0, 1000.0), fmod(k * 71.0, 650.0)), 8.0, Color(col, .3 * a))
		"leak":
			for i in range(5):
				ci.draw_arc(Vector2(820, 300), 30.0 + i * 34.0 + fmod(t * 20.0, 34.0), 0, TAU, 64, Color(col, (.25 - i * .045) * a), 1.4, true)
			glow(ci, Vector2(820, 300), 110.0, Color(col, .25 * a))
		"alpha", "beta":
			var tilt: float = -.18 if extra == "alpha" else .22
			for L in range(2):
				for i in range(12):
					var y0: float = (180.0 if L == 0 else 470.0) + i * 9.0
					ci.draw_line(Vector2(-60, y0 + (-60.0 if L == 0 else 0.0) * tilt * 4.0), Vector2(1060, y0 + 1120.0 * tilt * (1.0 if L == 0 else .2)), Color(col if L == 0 else Color(1, .9, .7), (.13 - i * .008) * a), 1.0, true)
		"gap":
			for L in range(2):
				for i in range(10):
					var y1: float = (150.0 if L == 0 else 430.0) + i * 9.0
					ci.draw_line(Vector2(-60, y1), Vector2(1060, y1), Color(col, (.12 - i * .009) * a), 1.0, true)
			for k in range(6):
				glow(ci, Vector2(100.0 + k * 170.0, 330.0), 60.0, Color(1, .95, .85, .1 * a))
		"front":
			for k in range(12):
				glow(ci, Vector2(700, 0).lerp(Vector2(860, 650), k / 11.0), 70.0, Color(col, .08 * a))
			for i in range(8):
				ci.draw_line(Vector2(700 + i * 18, 0), Vector2(860 + i * 18, 650), Color(col, (.12 - i * .014) * a), 1.0, true)
		"strings":
			for i in range(10):
				var xs: float = 80.0 + i * 95.0
				var pts2 := PackedVector2Array()
				for k in range(20):
					var yy: float = k * 34.0
					pts2.append(Vector2(xs + sin(yy * .02 + t * 1.5 + i) * 16.0, yy))
				ci.draw_polyline(pts2, Color(col, .14 * a), 1.0, true)

static func city(ci: CanvasItem, col_in: Color, extra: String, t: float, a: float, seed_n: int) -> void:
	# A district on the far skyline, each with its own silhouette, its own lights and its own sky.
	var y: float = 520.0
	var col: Color = desat(col_in, .4)
	var lit := Color(1, .85, .55)
	a *= 1.4  # (style review: the fainter districts were too faint to travel by)
	# The district's sky: a low band of its colour along the horizon.
	glow(ci, Vector2(500, y + 40), 620.0, Color(col, .07 * a))
	match extra:
		"towers":
			for i in range(18):
				var hgt: float = 80.0 + fmod(i * 53.0, 190.0)
				var x: float = 40 + i * 54
				ci.draw_rect(Rect2(x, y - hgt, 32, hgt), Color(col, .1 * a))
				ci.draw_rect(Rect2(x, y - hgt, 32, hgt), Color(col, .28 * a), false, 1.0)
				for wy in range(int(hgt / 22.0)):
					if (i * 3 + wy) % 4 != 0:
						ci.draw_rect(Rect2(x + 6, y - hgt + 8 + wy * 22, 6, 8), Color(lit, .17 * a))
		"harbour":
			ci.draw_line(Vector2(0, y + 10), Vector2(1000, y + 10), Color(col, .3 * a), 2.0)
			for i in range(5):
				var x2: float = 110 + i * 190
				ci.draw_line(Vector2(x2, y), Vector2(x2, y - 170), Color(col, .32 * a), 3.0)
				ci.draw_line(Vector2(x2 - 20, y - 160), Vector2(x2 + 110, y - 160), Color(col, .32 * a), 3.0)
				ci.draw_line(Vector2(x2 + 90, y - 160), Vector2(x2 + 90, y - 110), Color(col, .25 * a), 1.0)
				ci.draw_circle(Vector2(x2, y - 172), 3.0, Color(1, .3, .25, (.4 + .4 * sin(t * 2.0 + i)) * a))
			for i in range(3):
				ci.draw_rect(Rect2(200 + i * 260, y - 26, 150, 22), Color(col, .14 * a))
		"bridges":
			for i in range(2):
				var x0: float = 60 + i * 480
				var pts := PackedVector2Array()
				for k in range(25):
					var q: float = k / 24.0
					pts.append(Vector2(x0 + q * 420, y - 30 - sin(q * PI) * 120))
				ci.draw_polyline(pts, Color(col, .35 * a), 2.5, true)
				for k in range(1, 12):
					var px: float = x0 + k * 35.0
					ci.draw_line(Vector2(px, y - 30 - sin(k / 12.0 * PI) * 120), Vector2(px, y - 30), Color(col, .16 * a), 1.0)
				ci.draw_line(Vector2(x0, y - 30), Vector2(x0 + 420, y - 30), Color(lit, .3 * a), 1.5)
		"domes":
			for i in range(5):
				var r2: float = 60.0 + (i % 3) * 22.0
				var dc := Vector2(110 + i * 195, y)
				ci.draw_arc(dc, r2, PI, TAU, 40, Color(col, .35 * a), 2.0, true)
				for k in range(1, 4):
					ci.draw_arc(dc, r2 * (1.0 - k * .22), PI, TAU, 32, Color(col, .14 * a), 1.0, true)
				glow(ci, dc + Vector2(0, -r2 * .3), r2 * .6, Color(.75, .9, 1, .08 * a))
		"roofs":
			for i in range(20):
				var x3: float = 30 + i * 48
				var hh: float = 34.0 + (i % 3) * 10.0
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x3 - 4, y - hh * .55), Vector2(x3 + 22, y - hh), Vector2(x3 + 48, y - hh * .55)]), Color(col, .2 * a))
				ci.draw_rect(Rect2(x3, y - hh * .55, 44, hh * .55), Color(col, .1 * a))
				if i % 4 == 1:
					ci.draw_rect(Rect2(x3 + 16, y - hh * .4, 10, 8), Color(lit, .35 * a))
			# A pagoda over the old town.
			for k in range(5):
				var wk: float = 70.0 - k * 12.0
				ci.draw_line(Vector2(760 - wk, y - 60 - k * 34), Vector2(760 + wk, y - 60 - k * 34), Color(col, .4 * a), 2.0, true)
		"runway":
			for i in range(26):
				var blink: float = .5 + .5 * sin(t * 3.0 - i * .4)
				ci.draw_circle(Vector2(30 + i * 38, y - 4), 2.4, Color(lit, (.2 + .45 * blink) * a))
			ci.draw_rect(Rect2(780, y - 150, 30, 150), Color(col, .14 * a))
			ci.draw_rect(Rect2(760, y - 175, 70, 26), Color(col, .25 * a), false, 1.5)
			var pp := Vector2(fmod(t * 40.0, 1300.0) - 150.0, 210 - fmod(t * 40.0, 1300.0) * .12)
			ci.draw_line(pp - Vector2(26, 0), pp + Vector2(26, 0), Color(1, 1, 1, .4 * a), 2.0, true)
			ci.draw_line(pp + Vector2(-6, -12), pp + Vector2(-6, 12), Color(1, 1, 1, .4 * a), 2.0, true)
			ci.draw_circle(pp + Vector2(26, 0), 2.0, Color(1, .3, .25, .7 * a))
		"chimneys":
			for i in range(7):
				var x4: float = 90 + i * 140
				var hc: float = 150.0 + (i % 2) * 40.0
				ci.draw_rect(Rect2(x4, y - hc, 18, hc), Color(col, .16 * a))
				ci.draw_rect(Rect2(x4, y - hc, 18, hc), Color(col, .3 * a), false, 1.0)
				for k in range(4):
					glow(ci, Vector2(x4 + 9 + sin(t * .5 + i + k) * 14.0 + k * 18.0, y - hc - 30.0 - k * 34.0), 34.0 + k * 10.0, Color(.85, .85, .85, (.1 - k * .02) * a))
				ci.draw_circle(Vector2(x4 + 9, y - hc), 2.5, Color(1, .4, .3, (.5 + .4 * sin(t * 2.0 + i)) * a))
		"fields":
			for i in range(14):
				ci.draw_line(Vector2(-60 + i * 85, y + 40), Vector2(200 + i * 60, y - 50), Color(col, .2 * a), 1.0, true)
			for i in range(4):
				var wx: float = 150 + i * 230
				ci.draw_line(Vector2(wx, y - 50), Vector2(wx, y - 150), Color(col, .3 * a), 1.5)
				for k in range(3):
					var ang: float = t * 1.2 + k * TAU / 3.0 + i
					ci.draw_line(Vector2(wx, y - 150), Vector2(wx, y - 150) + Vector2.from_angle(ang) * 40.0, Color(col, .35 * a), 1.5, true)
		"ridge":
			for L in range(2):
				var pts2 := PackedVector2Array()
				for k in range(81):
					var xk: float = k * 13.0 - 20.0
					var hk: float = (sin(xk * .008 + L * 1.7) * .5 + sin(xk * .021 + L) * .3 + sin(xk * .053) * .12 + .9) * (110.0 - L * 40.0)
					pts2.append(Vector2(xk, y - 30 - L * 34 - hk))
				ci.draw_polyline(pts2, Color(col, (.38 - L * .14) * a), 2.0 - L * .6, true)
			ci.draw_line(Vector2(640, y - 220), Vector2(640, y - 300), Color(col, .4 * a), 1.5)
			ci.draw_circle(Vector2(640, y - 302), 3.0, Color(1, .3, .25, (.5 + .4 * sin(t * 2.5)) * a))
		"sparse":
			for i in range(9):
				ci.draw_rect(Rect2(60 + i * 110, y - 44 - (i % 2) * 22, 56, 44 + (i % 2) * 22), Color(col, .14 * a))
				ci.draw_rect(Rect2(76 + i * 110, y - 30, 8, 8), Color(lit, .3 * a))
			ci.draw_line(Vector2(860, y), Vector2(860, y - 260), Color(col, .4 * a), 2.0)
			for k in range(4):
				ci.draw_line(Vector2(860, y - 60 - k * 55), Vector2(860 + 26, y - 30 - k * 55), Color(col, .25 * a), 1.0)
				ci.draw_line(Vector2(860, y - 60 - k * 55), Vector2(860 - 26, y - 30 - k * 55), Color(col, .25 * a), 1.0)


# ---------- the brane chapter: universes as bubbles in the bulk (TODO 428) ----------
const OUR_R := 262.0  # the chapter's own picture draws our universe at this radius round the core

static func bub(ci: CanvasItem, c: Vector2, r: float, col_in: Color, t: float, a: float, phase: float) -> void:
	# A neighbouring universe: a faint inside, a ringing skin lit from the upper left, a thin
	# second skin within, a few drifting soap-film colours on the rim, its own galaxies as dust.
	var col: Color = desat(col_in, .35)
	glow(ci, c, r * 1.08, Color(col, .05 * a))
	# Volume: the lit side of the inside a little brighter, a darker crescent on the far side.
	glow(ci, c + Vector2(-.32, -.32) * r, r * .72, Color(col.lerp(Color.WHITE, .3), .07 * a))
	if r >= 45.0:  # small ones stay clean bubbles (round 4: the shading read as craters)
		ci.draw_arc(c + Vector2(.06, .06) * r, r * .9, .2, 1.4, 48, Color(0, 0, 0, .22 * a), r * .12, true)
	var wob: float = clampf(r / 60.0, .1, 1.0)
	var pts := PackedVector2Array()
	for k in range(129):
		var th: float = k * TAU / 128.0
		var rr: float = r + wob * (1.6 * sin(5.0 * th + t * .9 + phase) + .8 * sin(8.0 * th - t * .6))
		pts.append(c + Vector2.from_angle(th) * rr)
	ci.draw_polyline(pts, Color(col.lerp(Color.WHITE, .45), .34 * a), 1.2, true)
	ci.draw_arc(c, r - 5.0, 0, TAU, 96, Color(col, .1 * a), 1.0, true)
	ci.draw_arc(c, r, -2.35 - .55, -2.35 + .55, 40, Color(1, 1, 1, .34 * a), 1.7, true)
	var film: Array = [Color(.55, .9, .95), Color(1, .62, .78), Color(1, .86, .5)]
	for k in range(3):
		var a0: float = t * .05 + phase + k * 2.1
		ci.draw_arc(c, r + 1.5, a0, a0 + .5, 24, Color(film[k], .17 * a), 2.0, true)
	var n: int = 0 if r < 45.0 else int(clampf(r / 9.0, 4.0, 40.0))
	for k in range(n):
		var q: Vector2 = c + Vector2.from_angle(k * 2.399 + phase) * r * .82 * sqrt((k + .5) / float(n))
		ci.draw_circle(q, .9, Color(1, .97, .9, .22 * a))

static func our_rim(th: float) -> Vector2:
	return Vector2(500, 325) + Vector2.from_angle(th) * OUR_R

static func bubble_sky(ci: CanvasItem, col_in: Color, extra: String, t: float, a: float, seed_n: int) -> void:
	var col: Color = desat(col_in, .35)
	# Far universes everywhere, tiny and dim: the bulk is full of them.
	for i in range(14):
		var h: float = absf(fmod(sin(float(seed_n * 41 + i * 7)) * 43758.5453, 1.0))
		var h2: float = absf(fmod(sin(float(seed_n * 43 + i * 11)) * 12345.678, 1.0))
		var fp := Vector2(h * 1000.0, h2 * 650.0)
		if fp.distance_to(Vector2(500, 325)) < OUR_R + 30.0:
			continue
		var fr: float = 4.0 + 9.0 * absf(fmod(h * 7.3, 1.0))
		ci.draw_arc(fp, fr, 0, TAU, 24, Color(1, 1, 1, .14 * a), 1.0, true)
		glow(ci, fp, fr * 1.4, Color(col, .04 * a))
	match extra:
		"skin":
			# Our own membrane, close: a shimmer of film colours running round its rim.
			glow(ci, our_rim(-1.2), 160.0, Color(col, .05 * a))
			var film: Array = [Color(.55, .9, .95), Color(1, .62, .78), Color(1, .86, .5), Color(.7, .75, 1)]
			for k in range(8):
				var a0: float = t * .04 + k * .785
				for w in range(3):
					ci.draw_arc(Vector2(500, 325), OUR_R + 4.0 + w * 5.0, a0 + w * .05, a0 + .32 + w * .05, 20, Color(film[(k + w) % 4], (.26 - w * .06) * a), 1.8, true)
			# Loose film drifting off the skin, like colour sliding on a soap bubble.
			for k in range(6):
				var d0: float = t * (.03 + k * .006) + k * 1.05
				var rr0: float = OUR_R + 18.0 + 10.0 * sin(t * .4 + k)
				ci.draw_arc(Vector2(500, 325), rr0, d0, d0 + .34, 20, Color(film[k % 4], .21 * a), 1.4, true)
		"ripples":
			# A disturbance on our skin, its rings running outward into the bulk.
			var src: Vector2 = our_rim(-.75)
			var out_dir: float = -.75
			for k in range(6):
				var q: float = fmod(t * .12 + k / 6.0, 1.0)
				var rr: float = 20.0 + q * 230.0
				ci.draw_arc(src, rr, out_dir - 1.25, out_dir + 1.25, 48, Color(col.lerp(Color.WHITE, .3), .32 * (1.0 - q) * a), 1.3, true)
			glow(ci, src, 40.0, Color(col, .22 * a))
			var src2: Vector2 = our_rim(2.6)
			for k in range(4):
				var q3: float = fmod(t * .09 + k / 4.0 + .37, 1.0)
				ci.draw_arc(src2, 16.0 + q3 * 160.0, 2.6 - 1.1, 2.6 + 1.1, 40, Color(col.lerp(Color.WHITE, .3), .18 * (1.0 - q3) * a), 1.1, true)
			glow(ci, src2, 26.0, Color(col, .14 * a))
		"bulk":
			# The empty bulk: depth upon depth of universes, a slow drift past.
			for i in range(26):
				var h3: float = absf(fmod(sin(float(i * 97 + 13)) * 43758.5453, 1.0))
				var h4: float = absf(fmod(sin(float(i * 89 + 7)) * 12345.678, 1.0))
				var depth: float = .3 + .7 * h4
				var bp := Vector2(fmod(h3 * 1200.0 + t * 6.0 * depth, 1200.0) - 100.0, 40.0 + h4 * 570.0)
				if bp.distance_to(Vector2(500, 325)) < OUR_R + 20.0 or bp.distance_to(Vector2(710, 560)) < 110.0:
					continue  # (and clear of the "our universe" label)
				bub(ci, bp, 8.0 + 30.0 * depth * depth, col, t, a * (.4 + .6 * depth), float(i))
			# Near ones drifting past in front, large and soft.
			for fg in [[Vector2(-40, 500), 90.0, .0], [Vector2(1080, 120), 78.0, 1.7], [Vector2(975, 470), 58.0, 3.1]]:
				var fp2: Vector2 = Vector2(fg[0]) + Vector2(sin(t * .07 + float(fg[2])), cos(t * .05 + float(fg[2]))) * 8.0
				glow(ci, fp2, float(fg[1]) * 1.5, Color(col, .05 * a))
				bub(ci, fp2, float(fg[1]), col, t, a * .75, float(fg[2]))
		"leak":
			# Gravity leaking off our skin: a fan of faint threads opening into the bulk.
			var th0: float = 2.9
			var base: Vector2 = our_rim(th0)
			for k in range(11):
				var sp: float = (k - 5) * .065
				var pts := PackedVector2Array()
				for s in range(32):
					var u: float = s / 31.0
					# Bending as they go, as if drawn down a slope into the bulk.
					var ang: float = th0 + sp * (1.0 + u * 1.6) + .4 * u * u
					pts.append(base + Vector2.from_angle(ang) * (u * 340.0) + Vector2.from_angle(ang + PI * .5) * sin(u * 5.0 + t * .8 + k) * 3.0 * u)
				ci.draw_polyline(pts, Color(col.lerp(Color.WHITE, .5), (.32 - absf(k - 5) * .04) * a), 1.0, true)
			glow(ci, base, 70.0, Color(col.lerp(Color.WHITE, .3), .3 * a))
			glow(ci, base, 22.0, Color(1, 1, 1, .35 * a))
			glow(ci, base + Vector2.from_angle(th0) * 140.0, 120.0, Color(col, .05 * a))
		"alpha":
			# A neighbour seen close: its own spiral of galaxies glowing inside.
			var ac := Vector2(1060, 230)
			bub(ci, ac, 170.0, col, t, a, 0.0)
			var teal := Color(.42, .9, .92)
			glow(ci, ac, 100.0, Color(teal, .15 * a))
			ci.draw_arc(ac, 171.5, 0, TAU, 96, Color(teal, .22 * a), 2.0, true)
			for k in range(70):
				var arm: float = k * .16 + float(k % 2) * PI
				var q6: Vector2 = ac + Vector2.from_angle(arm + t * .02) * (8.0 + k * 1.7)
				ci.draw_circle(q6, .9 + .4 * float(k % 3), Color(teal.lerp(Color.WHITE, .55), (.36 - k * .003) * a))
		"beta":
			# A double universe: two fused, the shared wall bowed toward the smaller.
			var c1 := Vector2(1050, 440)
			var c2 := Vector2(895, 508)
			var r1: float = 130.0
			var r2: float = 70.0
			bub(ci, c1, r1, col, t, a, 1.0)
			bub(ci, c2, r2, col, t, a, 2.0)
			# The shared wall between the two, bowed into the smaller (Plateau's soap-film rule).
			var dd: float = c1.distance_to(c2)
			var xa: float = (dd * dd - r2 * r2 + r1 * r1) / (2.0 * dd)
			var ha: float = sqrt(maxf(0.0, r1 * r1 - xa * xa))
			var ax: Vector2 = (c2 - c1) / dd
			var m0: Vector2 = c1 + ax * xa
			var w0: Vector2 = m0 + ax.orthogonal() * ha
			var w1: Vector2 = m0 - ax.orthogonal() * ha
			var wall := PackedVector2Array()
			for k in range(25):
				var u: float = k / 24.0
				wall.append(w0.lerp(w1, u) + ax * 10.0 * sin(u * PI))
			ci.draw_polyline(wall, Color(1, 1, 1, .3 * a), 1.3, true)
			glow(ci, m0, 40.0, Color(col, .12 * a))
		"gap":
			# Two universes almost touching; the bulk between them drawn taut.
			var ga := Vector2(-40, 165)
			var gb := Vector2(-5, 505)
			bub(ci, ga, 155.0, col, t, a, .5)
			bub(ci, gb, 112.0, Color(.92, .84, 1), t, a, 1.5)
			# The bulk pulled thin between them: a light-bridge across the narrow gap, threads taut in it.
			var top: Vector2 = ga + (gb - ga).normalized() * 155.0
			var bot: Vector2 = gb + (ga - gb).normalized() * 112.0
			for k in range(7):
				var u: float = k / 6.0
				glow(ci, top.lerp(bot, u), 26.0, Color(col.lerp(Color.WHITE, .5), .12 * a))
			ci.draw_line(top, bot, Color(1, 1, 1, .4 * a), 1.2, true)
			for k in range(5):
				var u2: float = (k + .5) / 5.0
				var mid: Vector2 = top.lerp(bot, u2)
				var side: Vector2 = (bot - top).orthogonal().normalized()
				var w: float = 16.0 + 6.0 * sin(t * 1.2 + k)
				ci.draw_line(mid - side * w, mid + side * w, Color(1, 1, 1, .16 * a), 1.0, true)
		"front":
			# A collision: two universes meeting, the lens where they overlap lit warm, rings spreading.
			var fa := Vector2(120, 110)
			var fb := Vector2(320, 70)
			bub(ci, fa, 125.0, col, t, a, .3)
			bub(ci, fb, 110.0, Color(.85, .88, 1), t, a, 1.3)
			var fd: float = fa.distance_to(fb)
			var fx: float = (fd * fd - 110.0 * 110.0 + 125.0 * 125.0) / (2.0 * fd)
			var hit: Vector2 = fa + (fb - fa) / fd * fx
			glow(ci, hit, 80.0, Color(1, .8, .55, .3 * a))
			glow(ci, hit, 26.0, Color(1, .9, .7, .4 * a))
			for k in range(4):
				var q2: float = fmod(t * .15 + k * .25, 1.0)
				ci.draw_arc(hit, 15.0 + q2 * 150.0, .2, 2.5, 40, Color(1, .85, .65, .26 * (1.0 - q2) * a), 1.2, true)
		"relic":
			# Inflation's leftovers: great faint rings from far off, and new bubbles budding in them.
			for k in range(9):
				var rc: Color = Color(col, (.12 - k * .009) * (1.8 if k in [1, 3] else 1.0) * a)
				if k % 2 == 0:
					ci.draw_arc(Vector2(1300, 900), 520.0 + k * 85.0, PI * 1.02, PI * 1.5, 96, rc, 1.0, true)
				else:
					for j in range(0, 48, 2):
						var s0: float = PI * 1.02 + j * PI * .48 / 48.0
						ci.draw_arc(Vector2(1300, 900), 520.0 + k * 85.0, s0, s0 + PI * .48 / 48.0, 4, rc, 1.0, true)
			for k in range(3):
				var bp2: Vector2 = Vector2(1300, 900) + Vector2.from_angle(PI * [1.29, 1.41, 1.33][k]) * [605.0, 690.0, 860.0][k]
				var br: float = [22.0, 27.0, 30.0][k]
				bub(ci, bp2, br, col, t, a, float(k))
				ci.draw_circle(bp2 + Vector2.from_angle(-2.35) * br, 1.8, Color(1, .79, .3, .6 * a))
		"strings":
			# Strings between small universes, ringing in standing waves.
			var pairs: Array = [[Vector2(70, 120), Vector2(330, 40)], [Vector2(905, 90), Vector2(975, 330)], [Vector2(30, 430), Vector2(235, 540)]]
			for i in range(pairs.size()):
				var p0: Vector2 = pairs[i][0]
				var p1: Vector2 = pairs[i][1]
				bub(ci, p0, 18.0, col, t, a, float(i))
				bub(ci, p1, 13.0, col, t, a, float(i) + .5)
				var nrm: Vector2 = (p1 - p0).orthogonal().normalized()
				for layer in range(2):
					var pts2 := PackedVector2Array()
					for s in range(41):
						var u2: float = s / 40.0
						var amp: float = 9.0 * sin(u2 * PI * (3 + i)) * sin(t * (2.2 + i * .4) + layer * PI)
						pts2.append(p0.lerp(p1, u2) + nrm * amp)
					ci.draw_polyline(pts2, Color(1, .97, .9, (.46 if layer == 0 else .14) * a), 2.0 if layer == 0 else 1.0, true)
				for nd in range(1, 3 + i):
					var np2: Vector2 = p0.lerp(p1, float(nd) / float(3 + i))
					ci.draw_circle(np2, 2.0, Color(1, .79, .3, .65 * a))  # the standing wave's still nodes
					var nq: float = fmod(t * .5 + nd * .3, 1.0)
					ci.draw_arc(np2, 4.0 + nq * 14.0, 0, TAU, 20, Color(1, .82, .4, .3 * (1.0 - nq) * a), 1.0, true)
		"other":
			# The colossus: another universe bearing down, its skin filling the right of the sky.
			# The colossus: another universe bearing down — a dark body with a burning rim, and a warm
			# flare where it is about to touch our own skin.
			var oc := Vector2(1460, 325)
			ci.draw_circle(oc, 640.0, Color(0, 0, 0, .3 * a))
			glow(ci, Vector2(1000, 325), 260.0, Color(col, .08 * a))
			for k in range(7):
				var rim_p: Vector2 = oc + Vector2.from_angle(PI + (k - 3) * .14) * 600.0
				glow(ci, rim_p, 120.0, Color(1, .6, .4, .07 * a))  # warmth just inside the rim
			# A different cosmos inside: its own web, warmer than ours.
			for k in range(22):
				var hh: float = absf(fmod(sin(float(k * 37 + 5)) * 43758.5453, 1.0))
				var hv: float = absf(fmod(sin(float(k * 53 + 9)) * 12345.678, 1.0))
				var np := Vector2(850.0 + hh * 420.0, 20.0 + hv * 610.0)
				if np.distance_to(oc) > 625.0:
					continue
				glow(ci, np, 10.0, Color(1, .75, .5, .25 * a))
				ci.draw_circle(np, 1.5, Color(1, .85, .65, .7 * a))
				# Two or three short curved filaments leaving each node.
				for f in range(3):
					var fil := PackedVector2Array()
					var fa2: float = hh * TAU + f * 2.1
					for s in range(9):
						var u3: float = s / 8.0
						fil.append(np + Vector2.from_angle(fa2 + .6 * u3) * (u3 * (26.0 + 18.0 * hv)))
					ci.draw_polyline(fil, Color(1, .75, .55, .24 * a), 1.0, true)
			for k in range(90):
				var h5: float = absf(fmod(sin(float(k * 71 + 3)) * 43758.5453, 1.0))
				var h6: float = absf(fmod(sin(float(k * 29 + 1)) * 12345.678, 1.0))
				var dp := Vector2(830.0 + h5 * 450.0, h6 * 650.0)
				if dp.distance_to(oc) < 632.0:
					ci.draw_circle(dp, .8, Color(1, .85, .7, (.2 + .25 * h6) * a))
			bub(ci, oc, 640.0, col, t, a * 1.8, .7)
			for k in range(4):
				ci.draw_arc(oc, 640.0 - 4.0 - k * 7.0, PI * .8, PI * 1.2, 64, Color(col, (.22 - k * .05) * a), 2.0, true)
			# The threat felt on our side too: our skin warms faintly all along its left.
			ci.draw_arc(Vector2(500, 325), OUR_R + 3.0, PI * .7, PI * 1.3, 64, Color(1, .65, .45, .19 * a), 3.0, true)
			glow(ci, our_rim(PI), 100.0, Color(1, .6, .4, .08 * a))
			var touch := Vector2(820, 325)
			glow(ci, touch, 110.0 + 10.0 * sin(t * 2.0), Color(1, .7, .45, .2 * a))
			glow(ci, touch, 70.0, Color(1, .85, .6, .38 * a))
			for k in range(2):
				var fq: float = fmod(t * .4 + k * .5, 1.0)
				ci.draw_arc(touch, 24.0 + fq * 110.0, PI * .55, PI * 1.45, 40, Color(1, .8, .6, .4 * (1.0 - fq) * a), 1.6, true)


# ---------- Earth's orbits (TODO 431): what is really there, drawn round the Earth at the centre ----------
const EARTH := Vector2(500, 325)

static func sat(ci: CanvasItem, p: Vector2, s: float, ang: float, a: float) -> void:
	# A small satellite: a body and two solar wings, in line.
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	ci.draw_line(p - d * s * 2.2, p + d * s * 2.2, Color(1, 1, 1, .35 * a), 1.0, true)
	for side in [-1.0, 1.0]:
		var c0: Vector2 = p + d * side * s * 1.5
		var quad := PackedVector2Array([c0 - d * s * .6 - n * s * .45, c0 + d * s * .6 - n * s * .45, c0 + d * s * .6 + n * s * .45, c0 - d * s * .6 + n * s * .45])
		ci.draw_colored_polygon(quad, Color(.55, .65, .85, .22 * a))
		quad.append(quad[0])
		ci.draw_polyline(quad, Color(.85, .9, 1, .5 * a), 1.0, true)
	ci.draw_circle(p, s * .35, Color(1, .92, .75, .7 * a))

static func iss(ci: CanvasItem, p: Vector2, s: float, a: float, t: float) -> void:
	# The station: a long truss, four pairs of wide solar wings, the modules across the middle.
	var ink := Color(.9, .92, 1, .55 * a)
	ci.draw_line(p - Vector2(s, 0), p + Vector2(s, 0), ink, 1.6, true)
	for x in [-.82, -.56, .56, .82]:
		for sy in [-1.0, 1.0]:
			var r0 := Rect2(p + Vector2(x * s - s * .1, (0.06 if sy > 0 else -0.62) * s), Vector2(s * .2, s * .56))
			ci.draw_rect(r0, Color(.5, .62, .86, .2 * a))
			ci.draw_rect(r0, Color(.85, .9, 1, .45 * a), false, 1.0)
			for k in range(1, 4):
				var yy: float = r0.position.y + r0.size.y * k / 4.0
				ci.draw_line(Vector2(r0.position.x, yy), Vector2(r0.end.x, yy), Color(.85, .9, 1, .18 * a), 1.0)
	ci.draw_rect(Rect2(p + Vector2(-s * .07, -s * .32), Vector2(s * .14, s * .64)), Color(.85, .85, .8, .3 * a))
	ci.draw_rect(Rect2(p + Vector2(-s * .07, -s * .32), Vector2(s * .14, s * .64)), Color(1, .95, .85, .55 * a), false, 1.0)
	for x2 in [-.3, .3]:
		ci.draw_rect(Rect2(p + Vector2(x2 * s - s * .05, -s * .05), Vector2(s * .1, s * .1)), Color(1, .95, .85, .4 * a), false, 1.0)
	glow(ci, p + Vector2(s * .3, -s * .2), 10.0 + 4.0 * sin(t * 2.0), Color(1, .95, .8, .5 * a))  # a sun glint on the wings

static func jwst(ci: CanvasItem, p: Vector2, s: float, a: float) -> void:
	# The Webb telescope: the five-layer sunshield (a kite, edge-lit violet) and the gold mirror of hexagons.
	for layer in range(5):
		var k: float = 1.0 - layer * .07
		var off := Vector2(0, layer * s * .05)
		var kite := PackedVector2Array([p + off + Vector2(-s * 1.15, s * .1) * k, p + off + Vector2(0, -s * .2) * k, p + off + Vector2(s * 1.15, s * .1) * k, p + off + Vector2(0, s * .55) * k])
		ci.draw_colored_polygon(kite, Color(.75, .65, 1, .025 * a))
		kite.append(kite[0])
		ci.draw_polyline(kite, Color(.88, .8, 1, (.42 - layer * .06) * a), 1.0, true)
	var m: Vector2 = p + Vector2(0, -s * .62)
	var hr: float = s * .13
	var cells: Array = [Vector2.ZERO]
	for k2 in range(6):
		cells.append(Vector2.from_angle(k2 * TAU / 6.0 + PI / 6.0) * hr * 1.75)
	for k3 in range(12):
		var ang: float = k3 * TAU / 12.0 + PI / 6.0
		cells.append(Vector2.from_angle(ang) * hr * (3.5 if k3 % 2 == 0 else 3.03))
	for cpos in cells:
		var hx := PackedVector2Array()
		for v in range(7):
			hx.append(m + cpos + Vector2.from_angle(v * TAU / 6.0) * hr * .92)
		ci.draw_colored_polygon(hx, Color(1, .8, .35, .07 * a))
		ci.draw_polyline(hx, Color(1, .82, .4, .45 * a), 1.0, true)
	ci.draw_line(m, m + Vector2(0, -s * .5), Color(1, .9, .7, .35 * a), 1.0, true)
	ci.draw_circle(m + Vector2(0, -s * .5), 2.0, Color(1, .9, .7, .5 * a))

static func moon_disc(ci: CanvasItem, c: Vector2, r: float, sun_dir: Vector2, a: float) -> void:
	# The Moon in line: grey disc, the dark seas, crater rims, the night side away from the Sun.
	ci.draw_circle(c, r, Color(.1, .1, .11, .5 * a))
	glow(ci, c + sun_dir * r * .35, r * .9, Color(.95, .95, .9, .05 * a))
	var maria: Array = [[Vector2(-.25, -.2), .32], [Vector2(.18, -.3), .22], [Vector2(.05, .05), .26], [Vector2(-.35, .25), .18]]
	for mr in maria:
		var mp: Vector2 = c + Vector2(mr[0]) * r
		var pts := PackedVector2Array()
		for k in range(32):
			var th: float = k * TAU / 32.0
			pts.append(mp + Vector2.from_angle(th) * r * float(mr[1]) * (.85 + .12 * sin(th * 3.0 + mr[1] * 9.0) + .05 * sin(th * 7.0)))
		ci.draw_colored_polygon(pts, Color(.04, .04, .05, .2 * a))
	var craters: Array = [[Vector2(.3, .35), .09], [Vector2(-.1, .55), .07], [Vector2(.55, -.05), .06], [Vector2(-.55, -.45), .05], [Vector2(.4, .62), .04], [Vector2(-.62, .05), .05]]
	for cr in craters:
		ci.draw_arc(c + Vector2(cr[0]) * r, r * float(cr[1]), 0, TAU, 24, Color(.9, .9, .85, .35 * a), 1.0, true)
	# The night side, cut exactly by the terminator (a gibbous Moon), never spilling past the limb.
	var v: Vector2 = sun_dir.orthogonal()
	var night := PackedVector2Array()
	for k in range(33):
		var th: float = -PI * .5 + PI * k / 32.0
		night.append(c + (-sun_dir * cos(th) + v * sin(th)) * r)
	for k in range(33):
		var th2: float = PI * .5 - PI * k / 32.0
		night.append(c + (-sun_dir * cos(th2) * .35 + v * sin(th2)) * r)
	ci.draw_colored_polygon(night, Color(.015, .015, .02, .6 * a))
	# The lit rim: a hairline, brightest toward the Sun and fading into the shadow side.
	for k in range(24):
		var u: float = (k - 11.5) / 11.5
		var a0: float = sun_dir.angle() + u * 1.5
		ci.draw_arc(c, r, a0, a0 + 1.5 / 11.5, 6, Color(1, .95, .85, .5 * (1.0 - u * u) * a), 1.0, true)
	ci.draw_arc(c, r, 0, TAU, 96, Color(.9, .9, .88, .1 * a), 1.0, true)

static func earth_sky(ci: CanvasItem, col_in: Color, extra: String, t: float, a: float) -> void:
	var col: Color = desat(col_in, .3)
	match extra:
		"leo":
			# Low orbit: the air's own glow round the Earth, and a train of new satellites strung across the sky.
			ci.draw_arc(EARTH, 91.0, 0, TAU, 128, Color(.45, .75, 1, .4 * a), 7.0, true)
			ci.draw_arc(EARTH, 97.0, 0, TAU, 128, Color(.6, .85, 1, .16 * a), 2.0, true)
			glow(ci, EARTH, 150.0, Color(.4, .7, 1, .1 * a))
			for k in range(26):
				var u: float = fmod(k / 26.0 + t * .012, 1.0)
				var sp: Vector2 = Vector2(-80, 190).lerp(Vector2(420, 50), u) + Vector2(0, -sin(u * PI) * 40.0)
				ci.draw_circle(sp, 2.8, Color(1, .97, .9, (.95 * sin(u * PI)) * a))
				glow(ci, sp, 10.0, Color(.7, .85, 1, .32 * sin(u * PI) * a))
		"iss":
			ellipse(ci, EARTH, 430.0, 150.0, -.32, Color(.8, .88, 1, .12 * a), 1.0)
			iss(ci, Vector2(850, 110), 70.0, a, t)
		"polar":
			# Polar orbit over the top of the world, and the aurora's oval breathing above the pole.
			ellipse(ci, EARTH, 70.0, 360.0, .08, Color(.75, .9, 1, .14 * a), 1.0)
			# The southern lights: an oval of curtains round the south pole, hanging out into space.
			var ac: Vector2 = EARTH + Vector2(0, 138)
			glow(ci, ac + Vector2(0, 18), 190.0, Color(.4, 1, .7, .12 * a))
			for k in range(84):
				var th: float = (k + (hsh(602, k) - .5) * .8) * TAU / 84.0  # uneven spacing, not a comb
				var base: Vector2 = ac + Vector2(cos(th) * 140.0, sin(th) * 28.0)
				var hgt: float = 12.0 + 54.0 * pow(hsh(601, k), 2.0) + 10.0 * sin(th * 3.0 + t * 1.1) + 5.0 * sin(th * 7.0 - t * .7)
				var front: float = .5 + .5 * sin(th)
				var steps: int = 5
				for s in range(steps):
					var u0: float = float(s) / steps
					var u1: float = float(s + 1) / steps
					var ccol: Color = Color(.4, 1, .7).lerp(Color(.72, .5, 1), u0)
					ci.draw_line(base + Vector2(0, hgt * u0), base + Vector2(0, hgt * u1), Color(ccol, (.28 - .1 * u0) * front * a), 2.0, true)
				if hgt > 40.0:
					glow(ci, base + Vector2(0, hgt * .7), 9.0, Color(.72, .5, 1, .16 * front * a))  # a tall streamer's violet top
			ellipse(ci, ac, 140.0, 28.0, 0.0, Color(.55, 1, .8, .16 * a), 1.0)
			# Soft wide curtain washes between the streamers: glow, not teeth.
			for k in range(3):
				var wx: float = ac.x + (k - 1) * 90.0 + 20.0 * sin(t * .3 + k)
				ci.draw_set_transform(Vector2(wx, ac.y + 34.0), 0.0, Vector2(1.1, .55))
				glow(ci, Vector2.ZERO, 70.0, Color(.45, 1, .75, .1 * a))
				ci.draw_set_transform(Vector2(wx, ac.y + 52.0), 0.0, Vector2(1.0, .4))
				glow(ci, Vector2.ZERO, 60.0, Color(.72, .5, 1, .07 * a))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			sat(ci, EARTH + Vector2(cos(t * .2) * 70.0, sin(t * .2) * 360.0).rotated(.08), 5.0, t * .2 + PI * .5, a)
		"gps":
			# Six inclined planes of the navigation constellation, four satellites on each.
			for k in range(6):
				var rot: float = k * PI / 6.0
				ellipse(ci, EARTH, 330.0, 120.0, rot, Color(.75, .85, 1, .045 * a), 1.0)
				var tint: Color = [Color(.6, .9, 1), Color(1, .85, .5), Color(.7, 1, .85)][k % 3]
				for j in range(4):
					var th: float = t * .05 + j * TAU / 4.0 + k
					var sp2: Vector2 = EARTH + Vector2(cos(th) * 330.0, sin(th) * 120.0).rotated(rot)
					ci.draw_circle(sp2, 2.6, Color(tint, .95 * a))
					glow(ci, sp2, 13.0, Color(tint, .3 * a))
		"geo":
			# The Clarke belt: one ring of satellites hanging over the equator, and one close by.
			ellipse(ci, EARTH, 390.0, 110.0, -.05, Color(.85, .88, 1, .14 * a), 1.0)
			for k in range(40):
				var th2: float = k * TAU / 40.0 + t * .002
				var gp: Vector2 = EARTH + Vector2(cos(th2) * 390.0, sin(th2) * 110.0).rotated(-.05)
				ci.draw_circle(gp, 2.0, Color(.85, .88, 1, .85 * a))
				glow(ci, gp, 7.0, Color(.7, .75, 1, .2 * a))
			sat(ci, Vector2(860, 560), 11.0, -.4, a)
		"l1":
			# Sun–Earth L1: the Sun itself, huge at the edge, the line to it, the observatory parked between.
			var sun := Vector2(1230, 300)
			glow(ci, sun, 380.0, Color(1, .78, .45, .07 * a))
			glow(ci, sun, 190.0, Color(1, .88, .65, .1 * a))
			ci.draw_arc(sun, 145.0, PI * .55, PI * 1.45, 96, Color(1, .88, .6, .55 * a), 1.4, true)
			ci.draw_arc(sun, 139.0, PI * .6, PI * 1.4, 96, Color(1, .8, .5, .18 * a), 1.0, true)
			for k in range(8):
				var ang2: float = PI + (k - 3.5) * .16
				ci.draw_line(sun + Vector2.from_angle(ang2) * 150.0, sun + Vector2.from_angle(ang2 + sin(t * .3 + k) * .03) * (172.0 + 22.0 * fmod(k * .37, 1.0)), Color(1, .85, .6, .2 * a), 1.0, true)
			var l1p: Vector2 = EARTH.lerp(sun, .52)
			for k in range(0, 30, 2):
				var u8: float = .2 + k * .02
				if absf(u8 - .52) < .07:
					continue  # a clear gap round the observatory
				ci.draw_line(EARTH.lerp(sun, u8), EARTH.lerp(sun, u8 + .02), Color(1, .9, .7, .2 * a), 1.0)
			sat(ci, l1p, 11.0, 0.3, a * 1.2)
			ci.draw_arc(l1p, 26.0, 0, TAU, 32, Color(1, .85, .5, .35 * a), 1.0, true)
		"lunar":
			# The Moon's orbit sweeping wide round the Earth, the Moon on it in its phase.
			ci.draw_arc(EARTH, 620.0, 0, TAU, 256, Color(.9, .9, .88, .3 * a), 1.2, true)
			glow(ci, Vector2(150, 110), 140.0, Color(.85, .85, .95, .16 * a))
			moon_disc(ci, Vector2(150, 110), 46.0, Vector2(1, .3).normalized(), a * 1.4)
		"moon":
			moon_disc(ci, Vector2(-150, 320), 210.0, Vector2(1, -.25).normalized(), a)
		"l2":
			# Sun–Earth L2, out behind the Earth: the Webb telescope, its shield to the Sun.
			for k in range(0, 24, 2):
				ci.draw_line(EARTH.lerp(Vector2(860, 150), k / 24.0), EARTH.lerp(Vector2(860, 150), (k + 1) / 24.0), Color(.88, .8, 1, .16 * a), 1.0)
			ellipse(ci, Vector2(860, 150), 120.0, 42.0, -.25, Color(.85, .75, 1, .16 * a), 1.0)  # its halo orbit round L2
			glow(ci, Vector2(860, 106), 135.0, Color(.75, .6, 1, .24 * a))
			jwst(ci, Vector2(860, 150), 70.0, a)
		"cislunar":
			# Between the Earth and the Moon: a free-return path out round the Moon and home.
			var moon_p := Vector2(1010, 120)
			var path := PackedVector2Array()
			for k in range(97):
				var u2: float = k / 96.0
				var th3: float = u2 * TAU
				path.append(EARTH.lerp(moon_p, .5) + Vector2(cos(th3) * 300.0, sin(th3 * 2.0) * 60.0).rotated((moon_p - EARTH).angle()))
			ci.draw_polyline(path, Color(1, .9, .75, .42 * a), 1.6, true)
			for k in range(0, 96, 8):
				var nd: Vector2 = (path[k + 1] - path[k]).orthogonal().normalized()
				ci.draw_line(path[k] - nd * 3.0, path[k] + nd * 3.0, Color(1, .9, .75, .3 * a), 1.0, true)
			# The craft on its way out: a steady marker on the outbound leg, glowing, with a short wake.
			var u3: float = .18 + .1 * fmod(t * .02, 1.0)
			var ci3: int = int(u3 * 96.0)
			var craft: Vector2 = path[ci3]
			for k in range(1, 6):
				glow(ci, path[maxi(0, ci3 - k)], 8.0 - k, Color(1, .85, .55, (.3 - k * .05) * a))
			glow(ci, craft, 28.0, Color(1, .85, .5, .6 * a))
			ci.draw_circle(craft, 3.2, Color(1, .97, .8, a))
			moon_disc(ci, moon_p, 26.0, Vector2(-1, .2).normalized(), a)


# ---------- the city (TODO 432): far, mid and near silhouettes against the hour's light ----------
const HORIZON := 520.0

static func hsh(i: int, k: int) -> float:
	return absf(fmod(sin(float(i * 127 + k * 311)) * 43758.5453, 1.0))

static func sky_light(ci: CanvasItem, col: Color, strength: float, a: float) -> void:
	# The hour's light low on the horizon, thinning upward; and a faint haze band at the skyline.
	glow(ci, Vector2(500, HORIZON + 30.0), 760.0, Color(col, .1 * strength * a))
	glow(ci, Vector2(500, HORIZON - 10.0), 520.0, Color(col, .08 * strength * a))
	for k in range(6):
		var y: float = HORIZON - 8.0 - k * 9.0
		ci.draw_line(Vector2(-300, y), Vector2(1300, y), Color(col, (.05 - k * .007) * strength * a), 7.0)

static func silhouette(ci: CanvasItem, tops: PackedVector2Array, base: float, shade: float, rim: Color, a: float) -> void:
	# A row of shapes cut out of the light: filled near-black, the top edge caught by the hour's light.
	var poly := PackedVector2Array([Vector2(tops[0].x, base)])
	poly.append_array(tops)
	poly.append(Vector2(tops[tops.size() - 1].x, base))
	ci.draw_colored_polygon(poly, Color(shade, shade, shade * 1.05, .93 * a))
	ci.draw_polyline(tops, Color(rim, .32 * a), 1.0, true)

static func blocks(x0: float, x1: float, hmin: float, hmax: float, wmin: float, wmax: float, seed: int, base: float) -> PackedVector2Array:
	# Stepped roof tops of a row of buildings between x0 and x1.
	var out := PackedVector2Array()
	var x: float = x0
	var i: int = 0
	while x < x1:
		var w: float = lerpf(wmin, wmax, hsh(seed, i))
		var h: float = lerpf(hmin, hmax, pow(hsh(seed + 7, i), 1.4))
		out.append(Vector2(x, base - h))
		out.append(Vector2(x + w, base - h))
		x += w
		i += 1
	return out

static func windows(ci: CanvasItem, tops: PackedVector2Array, base: float, seed: int, density: float, lit: Color, a: float) -> void:
	for k in range(0, tops.size() - 1, 2):
		var l: Vector2 = tops[k]
		var r: Vector2 = tops[k + 1]
		var cols: int = int((r.x - l.x) / 7.0)
		var rows: int = int((base - l.y) / 9.0)
		for cx in range(1, cols):
			for cy in range(1, rows):
				if hsh(seed + k, cx * 37 + cy) < density:
					ci.draw_rect(Rect2(l.x + cx * 7.0 - 1.0, l.y + cy * 9.0, 2.0, 3.0), Color(lit, (.18 + .2 * hsh(seed, cx + cy * 11)) * a))

static func city_sky(ci: CanvasItem, col: Color, extra: String, t: float, a: float) -> void:
	var lit := Color(1, .85, .55)
	var dark: float = .028
	# Each district sits at its own height on the screen (round 2: one shared horizon flattened them).
	var dy: float = {"downtown": -24.0, "harbour": 18.0, "shore": 8.0, "tech": -12.0, "old": 14.0, "airport": 0.0, "industry": -4.0, "fields": 30.0, "ridge": -16.0, "satellite": 22.0}.get(extra, 0.0)
	ci.draw_set_transform(Vector2(0, dy))
	# High thin cloud lit from below at the hours with a low sun.
	if extra in ["downtown", "shore", "old", "fields"]:
		for k in range(5):
			var cy: float = 70.0 + 90.0 * hsh(301, k)
			var cx: float = -60.0 + 1120.0 * hsh(302, k)
			var cw: float = 120.0 + 160.0 * hsh(303, k)
			var tilt: float = (hsh(304, k) - .5) * .16
			ci.draw_set_transform(Vector2(cx + sin(t * .02 + k) * 14.0, cy + dy), tilt, Vector2(cw / 60.0, .22))
			glow(ci, Vector2.ZERO, 60.0, Color(col.lerp(Color.WHITE, .35), .1 * a))
			ci.draw_set_transform(Vector2(cx + sin(t * .02 + k) * 14.0, cy + dy), tilt)
			var wisp := PackedVector2Array()
			for s in range(13):
				var u: float = s / 12.0
				wisp.append(Vector2((u - .5) * cw * 1.4, 4.0 * sin(u * PI)))
			for s in range(12):
				var w: float = sin(PI * (s + .5) / 12.0)
				ci.draw_line(wisp[s], wisp[s + 1], Color(col.lerp(Color.WHITE, .5), .16 * w * a), 1.0 + w, true)
		ci.draw_set_transform(Vector2(0, dy))
	# A far, hazier skyline behind every district: depth before the black front.
	if extra in ["downtown", "harbour", "tech", "old", "industry", "satellite"]:
		var haze: PackedVector2Array = blocks(-250, 1250, 30, 110, 22, 48, 401 + extra.length(), HORIZON - 14.0)
		silhouette(ci, haze, HORIZON + 4.0, .12, col, a * .62)
		ci.draw_line(Vector2(-300, HORIZON - 12.0), Vector2(1300, HORIZON - 12.0), Color(col, .06 * a), 14.0)
	# The ground below the skyline, down past the defence line (the old foreground blocks are gone).
	ci.draw_rect(Rect2(-300, HORIZON + 6.0, 1600, 300), Color(.024, .024, .026, .95 * a))
	if extra in ["downtown", "fields"]:
		var pu: float = fmod(t * .02 + (0.3 if extra == "fields" else 0.0), 1.0)
		var pl := Vector2(-100.0 + 1200.0 * pu, 110.0 + 30.0 * pu)
		glow(ci, pl, 7.0, Color(1, .95, .85, .3 * a))
		ci.draw_circle(pl, 1.8, Color(1, .98, .92, .95 * a))
		ci.draw_circle(pl + Vector2(-6, 1), 1.5, Color(1, .3, .25, (.2 + .75 * float(int(t * 1.6) % 2)) * a))
	if extra == "downtown":
		glow(ci, Vector2(560, HORIZON), 200.0, Color(1, .7, .4, .14 * a))  # the last of the sun, low and narrow
	if extra == "fields":
		for s in range(24):
			var x0: float = -300.0 + s * 1600.0 / 24.0
			var mid: float = 1.0 - absf((x0 + 33.0) - 500.0) / 800.0
			ci.draw_line(Vector2(x0, HORIZON - 2.0), Vector2(x0 + 1600.0 / 24.0, HORIZON - 2.0), Color(1, .9, .6, (.25 + .45 * mid) * a), 1.6)  # first light, brightest at its middle
		glow(ci, Vector2(500, HORIZON - 2.0), 300.0, Color(1, .85, .55, .08 * a))
	if extra == "industry":
		for k in range(9):
			var hp := Vector2(-150.0 + 1300.0 * hsh(501, k), 330.0 + 150.0 * hsh(502, k))
			ci.draw_set_transform(hp + Vector2(sin(t * .05 + k) * 20.0, dy), 0.0, Vector2(2.6, .7))
			glow(ci, Vector2.ZERO, 70.0 + 60.0 * hsh(503, k), Color(.62, .7, .56, .07 * a))
		ci.draw_set_transform(Vector2(0, dy))
	match extra:
		"downtown":
			# Dusk downtown: the towers and a broadcast mast black against an amber sky.
			sky_light(ci, col, 1.3, a)
			var far: PackedVector2Array = blocks(-200, 1200, 40, 120, 26, 52, 11, HORIZON)
			silhouette(ci, far, HORIZON + 4.0, .05, col, a * .7)
			var mid: PackedVector2Array = blocks(-180, 1180, 70, 230, 30, 64, 23, HORIZON + 6.0)
			silhouette(ci, mid, HORIZON + 10.0, dark, col, a)
			windows(ci, mid, HORIZON + 6.0, 23, .12, lit, a)
			var tv := Vector2(700, HORIZON + 6.0)
			ci.draw_line(tv, tv + Vector2(0, -330), Color(dark, dark, dark, a), 6.0)
			ci.draw_circle(tv + Vector2(0, -250), 13.0, Color(dark, dark, dark, a))
			ci.draw_arc(tv + Vector2(0, -250), 13.0, PI * 1.1, PI * 1.9, 20, Color(col, .45 * a), 1.2, true)
			ci.draw_line(tv + Vector2(0, -330), tv + Vector2(0, -380), Color(col, .3 * a), 1.0)
			ci.draw_circle(tv + Vector2(0, -380), 2.0, Color(1, .3, .25, (.4 + .5 * absf(sin(t * 1.6))) * a))
		"harbour":
			# Night harbour: gantry cranes, a container ship, the water holding their lights.
			sky_light(ci, col, .9, a)
			silhouette(ci, blocks(-200, 1200, 20, 70, 30, 60, 31, HORIZON - 10.0), HORIZON, .045, col, a * .6)
			ci.draw_rect(Rect2(-300, HORIZON, 1600, 60), Color(.02, .025, .035, .9 * a))
			for i in range(4):
				var cx: float = 120.0 + i * 230.0
				var base := Vector2(cx, HORIZON)
				var leg: float = 150.0
				ci.draw_line(base + Vector2(-22, 0), base + Vector2(-10, -leg), Color(dark, dark, dark, a), 4.0)
				ci.draw_line(base + Vector2(22, 0), base + Vector2(10, -leg), Color(dark, dark, dark, a), 4.0)
				ci.draw_line(base + Vector2(-40, -leg), base + Vector2(110, -leg - 6.0), Color(dark, dark, dark, a), 5.0)
				ci.draw_line(base + Vector2(-40, -leg), base + Vector2(110, -leg - 6.0), Color(col, .28 * a), 1.0)
				ci.draw_line(base + Vector2(60, -leg - 3.0), base + Vector2(60, -leg + 40.0), Color(col, .2 * a), 1.0)
				ci.draw_circle(base + Vector2(-10, -leg - 4.0), 2.0, Color(1, .3, .25, (.35 + .45 * absf(sin(t * 1.3 + i))) * a))
				for k in range(6):
					ci.draw_line(Vector2(cx - 30 + k * 12, HORIZON + 8 + k * 7), Vector2(cx - 26 + k * 12, HORIZON + 8 + k * 7), Color(lit, .12 * a), 1.0)
			var hull := PackedVector2Array([Vector2(560, HORIZON - 4), Vector2(940, HORIZON - 4), Vector2(920, HORIZON + 14), Vector2(580, HORIZON + 14)])
			ci.draw_colored_polygon(hull, Color(dark, dark, dark, a))
			for k in range(9):
				var h2: float = 10.0 + 14.0 * hsh(41, k)
				ci.draw_rect(Rect2(600 + k * 30, HORIZON - 4 - h2, 26, h2), Color(dark + .01, dark + .01, dark + .015, a))
				ci.draw_line(Vector2(600 + k * 30, HORIZON - 4 - h2), Vector2(626 + k * 30, HORIZON - 4 - h2), Color(col.lerp(Color.WHITE, .3), .5 * a), 1.0)
			ci.draw_line(Vector2(560, HORIZON - 4), Vector2(940, HORIZON - 4), Color(col.lerp(Color.WHITE, .3), .45 * a), 1.2)
			for k in range(5):
				ci.draw_circle(Vector2(610 + k * 70, HORIZON + 4), 1.8, Color(lit, .85 * a))
				glow(ci, Vector2(610 + k * 70, HORIZON + 4), 8.0, Color(lit, .25 * a))
		"shore":
			# Dawn on the north shore: a cable-stayed bridge across the water, new towers behind.
			sky_light(ci, col, 1.2, a)
			var nb: PackedVector2Array = blocks(380, 1200, 50, 160, 24, 40, 51, HORIZON - 4.0)
			silhouette(ci, nb, HORIZON, .045, col, a * .8)
			windows(ci, nb, HORIZON - 4.0, 51, .06, lit, a * .7)
			ci.draw_rect(Rect2(-300, HORIZON, 1600, 60), Color(.02, .02, .03, .9 * a))
			var deck_y: float = HORIZON - 30.0
			ci.draw_line(Vector2(-100, deck_y + 12), Vector2(700, deck_y), Color(dark, dark, dark, a), 5.0)
			ci.draw_line(Vector2(-100, deck_y + 12), Vector2(700, deck_y), Color(col, .35 * a), 1.0)
			for px in [120.0, 470.0]:
				var top := Vector2(px, deck_y - 170.0)
				ci.draw_line(Vector2(px, HORIZON + 10), top, Color(dark, dark, dark, a), 7.0)
				ci.draw_line(Vector2(px - 2, HORIZON), top + Vector2(-2, 0), Color(col, .3 * a), 1.0)
				for k in range(1, 9):
					for sgn in [-1.0, 1.0]:
						var dx: float = px + sgn * k * 18.0
						ci.draw_line(top + Vector2(0, 8.0 + k * 3.0), Vector2(dx, lerpf(deck_y + 12, deck_y, (dx + 100.0) / 800.0)), Color(col, .16 * a), 1.0, true)
				ci.draw_circle(top, 2.0, Color(1, .3, .25, (.35 + .45 * absf(sin(t * 1.4 + px))) * a))
			for k in range(14):
				ci.draw_circle(Vector2(-100, deck_y + 12).lerp(Vector2(700, deck_y), k / 13.0) + Vector2(0, -3), 1.2, Color(lit, .4 * a))
		"tech":
			# The tech park at night: glass towers ruled with light, a ring building, dishes on a roof.
			sky_light(ci, col, .9, a)
			silhouette(ci, blocks(-200, 1200, 30, 80, 30, 60, 61, HORIZON), HORIZON + 4.0, .045, col, a * .6)
			for i in range(5):
				var x: float = 40.0 + i * 120.0 + 30.0 * hsh(62, i)
				var h: float = 140.0 + 120.0 * hsh(63, i)
				var w: float = 46.0 + 18.0 * hsh(64, i)
				var poly := PackedVector2Array([Vector2(x, HORIZON + 6), Vector2(x, HORIZON - h + 14), Vector2(x + w * .5, HORIZON - h), Vector2(x + w, HORIZON - h + 8), Vector2(x + w, HORIZON + 6)])
				ci.draw_colored_polygon(poly, Color(.03, .035, .045, .95 * a))
				for k in range(1, int(h / 12.0)):
					ci.draw_line(Vector2(x + 3, HORIZON - h + 14 + k * 12), Vector2(x + w - 3, HORIZON - h + 14 + k * 12), Color(col, .07 * a), 1.0)
				ci.draw_line(poly[1], poly[2], Color(col, .4 * a), 1.0, true)
				ci.draw_line(poly[2], poly[3], Color(col, .4 * a), 1.0, true)
			var ring := Vector2(820, HORIZON - 40)
			ci.draw_colored_polygon(PackedVector2Array([ring + Vector2(-120, 46), ring + Vector2(-120, 6), ring + Vector2(120, 6), ring + Vector2(120, 46)]), Color(.03, .035, .045, .95 * a))
			ellipse(ci, ring, 120.0, 22.0, 0.0, Color(col, .35 * a), 1.2)
			for k in range(3):
				var dp := Vector2(700 + k * 30, HORIZON - 54)
				ci.draw_arc(dp, 9.0, PI * .9, PI * 2.1, 16, Color(col, .3 * a), 1.0, true)
				ci.draw_line(dp, dp + Vector2(4, -10), Color(col, .25 * a), 1.0)
		"old":
			# Evening in the old town: pitched roofs, chimneys and a clock tower, lamps along a street.
			sky_light(ci, col, 1.2, a)
			var tops := PackedVector2Array()
			var x: float = -200.0
			var i: int = 0
			while x < 1200.0:
				var w: float = 40.0 + 30.0 * hsh(71, i)
				var h: float = 40.0 + 40.0 * hsh(72, i)
				tops.append(Vector2(x, HORIZON - h))
				tops.append(Vector2(x + w * .5, HORIZON - h - 22.0 - 10.0 * hsh(73, i)))
				tops.append(Vector2(x + w, HORIZON - h))
				if hsh(74, i) > .6:
					tops.append(Vector2(x + w, HORIZON - h - 2))
				x += w
				i += 1
			silhouette(ci, tops, HORIZON + 8.0, dark, col, a)
			var tw := Vector2(640, HORIZON)
			ci.draw_colored_polygon(PackedVector2Array([tw + Vector2(-16, 0), tw + Vector2(-16, -170), tw + Vector2(0, -205), tw + Vector2(16, -170), tw + Vector2(16, 0)]), Color(dark, dark, dark, a))
			ci.draw_circle(tw + Vector2(0, -150), 9.0, Color(lit, .35 * a))
			ci.draw_line(tw + Vector2(0, -150), tw + Vector2(0, -150) + Vector2.from_angle(t * .05 - PI * .5) * 7.0, Color(dark, dark, dark, a), 1.5)
			ci.draw_polyline(PackedVector2Array([tw + Vector2(-16, -170), tw + Vector2(0, -205), tw + Vector2(16, -170)]), Color(col, .4 * a), 1.0, true)
			for k in range(12):
				ci.draw_circle(Vector2(30 + k * 85, HORIZON + 2), 1.6, Color(lit, .55 * a))
				glow(ci, Vector2(30 + k * 85, HORIZON + 2), 12.0, Color(lit, .1 * a))
		"airport":
			# The airport at night: runway lights running in, the tower, a jet's lights climbing away.
			sky_light(ci, col, .8, a)
			silhouette(ci, blocks(-200, 1200, 10, 40, 40, 90, 81, HORIZON), HORIZON + 4.0, .04, col, a * .7)
			for row in [-1.0, 1.0]:
				for k in range(26):
					var u: float = k / 25.0
					var pp: Vector2 = Vector2(500 + row * (60.0 + 500.0 * u * u), HORIZON - 2 + 14.0 * u * u)
					ci.draw_circle(pp, .8 + 1.4 * u, Color(lit if row < 0 else Color(.7, .85, 1), (.25 + .45 * u) * a))
			var ct := Vector2(830, HORIZON)
			ci.draw_colored_polygon(PackedVector2Array([ct + Vector2(-9, 0), ct + Vector2(-6, -150), ct + Vector2(6, -150), ct + Vector2(9, 0)]), Color(dark, dark, dark, a))
			ci.draw_colored_polygon(PackedVector2Array([ct + Vector2(-30, -150), ct + Vector2(30, -150), ct + Vector2(22, -176), ct + Vector2(-22, -176)]), Color(.03, .035, .04, a))
			ci.draw_line(ct + Vector2(-27, -160), ct + Vector2(27, -160), Color(.6, .85, 1, .6 * a), 3.0)
			ci.draw_polyline(PackedVector2Array([ct + Vector2(-30, -150), ct + Vector2(-22, -176), ct + Vector2(22, -176), ct + Vector2(30, -150)]), Color(col, .45 * a), 1.0, true)
			ci.draw_line(ct + Vector2(0, -176), ct + Vector2(0, -196), Color(col, .3 * a), 1.0)
			ci.draw_circle(ct + Vector2(0, -196), 1.8, Color(1, .3, .25, (.4 + .5 * absf(sin(t * 1.5))) * a))
			var u2: float = fmod(t * .05, 1.0)
			var jet: Vector2 = Vector2(180, HORIZON - 20).lerp(Vector2(560, 120), u2)
			var trail := PackedVector2Array()
			for k in range(20):
				trail.append(Vector2(180, HORIZON - 20).lerp(Vector2(560, 120), maxf(0.0, u2 - k * .012)))
			ci.draw_polyline(trail, Color(1, .95, .85, .3 * a), 1.6, true)
			for k in range(1, 6):
				glow(ci, trail[k * 3], 10.0 - k, Color(1, .9, .7, (.22 - k * .035) * a))
			glow(ci, jet, 16.0, Color(1, .9, .7, .35 * a))
			ci.draw_circle(jet, 2.4, Color(1, .97, .9, a))
			ci.draw_circle(jet + Vector2(-4, 2), 1.2, Color(1, .3, .25, (.4 + .5 * absf(sin(t * 6.0))) * a))
		"industry":
			# The industrial belt under a smoggy sky: saw-tooth roofs, stacks, a cooling tower, smoke rising.
			sky_light(ci, col, 1.4, a)
			var saw := PackedVector2Array()
			for k in range(28):
				var x2: float = -200.0 + k * 50.0
				saw.append(Vector2(x2, HORIZON - 40))
				saw.append(Vector2(x2 + 36, HORIZON - 70))
				saw.append(Vector2(x2 + 50, HORIZON - 40))
			silhouette(ci, saw, HORIZON + 8.0, dark, col, a)
			for s in [[140.0, 190.0], [260.0, 230.0], [560.0, 200.0], [880.0, 170.0]]:
				var sx: float = s[0]
				var sh: float = s[1]
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx - 9, HORIZON), Vector2(sx - 6, HORIZON - sh), Vector2(sx + 6, HORIZON - sh), Vector2(sx + 9, HORIZON)]), Color(dark, dark, dark, a))
				ci.draw_line(Vector2(sx - 6, HORIZON - sh + 14), Vector2(sx + 6, HORIZON - sh + 14), Color(col, .3 * a), 2.0)
				for k in range(7):
					var q: float = fmod(t * .06 + k / 7.0 + sx * .01, 1.0)
					glow(ci, Vector2(sx + q * 70.0 + sin(q * 4.0 + sx) * 10.0, HORIZON - sh - q * 120.0), 14.0 + q * 34.0, Color(.75, .7, .65, .1 * (1.0 - q) * a))
			var cool := Vector2(720, HORIZON)
			var ct2 := PackedVector2Array()
			for k in range(11):
				var u3: float = k / 10.0
				ct2.append(cool + Vector2(-46.0 + 16.0 * sin(u3 * PI), -u3 * 120.0))
			for k in range(10, -1, -1):
				var u4: float = k / 10.0
				ct2.append(cool + Vector2(46.0 - 16.0 * sin(u4 * PI), -u4 * 120.0))
			ci.draw_colored_polygon(ct2, Color(dark, dark, dark, a))
			ci.draw_line(cool + Vector2(-30, -120), cool + Vector2(30, -120), Color(col, .35 * a), 1.0)
		"fields":
			# Dawn on the east fields: furrows running to the horizon, farmhouses, pylons striding across.
			sky_light(ci, col, 1.1, a)
			ci.draw_rect(Rect2(-300, HORIZON, 1600, 80), Color(.025, .025, .02, .9 * a))
			for k in range(24):
				var fx: float = -300.0 + k * 70.0
				ci.draw_line(Vector2(500 + (fx - 500) * .08, HORIZON + 1), Vector2(fx, HORIZON + 80), Color(col, .07 * a), 1.0)
			for k in range(6):
				var hx: float = 80.0 + k * 170.0 + 40.0 * hsh(91, k)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(hx, HORIZON), Vector2(hx, HORIZON - 12), Vector2(hx + 10, HORIZON - 20), Vector2(hx + 20, HORIZON - 12), Vector2(hx + 20, HORIZON)]), Color(dark, dark, dark, a))
				if hsh(92, k) > .4:
					ci.draw_rect(Rect2(hx + 6, HORIZON - 9, 3, 3), Color(lit, .5 * a))
			var prev := Vector2.ZERO
			for k in range(5):
				var px2 := Vector2(-40 + k * 260.0, HORIZON - 4 - k * 2.0)
				var hh: float = 120.0 - k * 12.0
				ci.draw_line(px2, px2 + Vector2(0, -hh), Color(dark, dark, dark, a), 3.0)
				ci.draw_line(px2 + Vector2(-16, -hh * .8), px2 + Vector2(16, -hh * .8), Color(dark, dark, dark, a), 3.0)
				ci.draw_line(px2 + Vector2(-12, 0), px2 + Vector2(0, -hh), Color(col, .2 * a), 1.0)
				if prev != Vector2.ZERO:
					for off in [-16.0, 16.0]:
						var c0: Vector2 = prev + Vector2(off, -(120.0 - (k - 1) * 12.0) * .8)
						var c1: Vector2 = px2 + Vector2(off, -hh * .8)
						var wire := PackedVector2Array()
						for s in range(13):
							var u5: float = s / 12.0
							wire.append(c0.lerp(c1, u5) + Vector2(0, sin(u5 * PI) * 14.0))
						ci.draw_polyline(wire, Color(col, .18 * a), 1.0, true)
				prev = px2
		"ridge":
			# The west ridge in mist: two mountain layers, wind turbines turning along the crest.
			sky_light(ci, col, 1.0, a)
			var far2 := PackedVector2Array()
			for k in range(41):
				var x3: float = -300.0 + k * 40.0
				far2.append(Vector2(x3, HORIZON - 120.0 - 60.0 * sin(k * .35) - 30.0 * sin(k * .9 + 1.0)))
			silhouette(ci, far2, HORIZON + 10.0, .05, col, a * .6)
			for k in range(4):
				ci.draw_line(Vector2(-300, HORIZON - 60 - k * 14), Vector2(1300, HORIZON - 60 - k * 14), Color(col, .04 * a), 10.0)
			var near := PackedVector2Array()
			for k in range(41):
				var x4: float = -300.0 + k * 40.0
				near.append(Vector2(x4, HORIZON - 40.0 - 50.0 * sin(k * .22 + 2.0)))
			silhouette(ci, near, HORIZON + 10.0, dark, col, a)
			for k in range(6):
				var wx: float = 60.0 + k * 170.0
				var gy: float = HORIZON - 40.0 - 50.0 * sin((wx + 300.0) / 40.0 * .22 + 2.0)
				var hub := Vector2(wx, gy - 90.0)
				ci.draw_line(Vector2(wx, gy), hub, Color(dark, dark, dark, a), 3.0)
				ci.draw_line(Vector2(wx - 1, gy), hub + Vector2(-1, 0), Color(col, .2 * a), 1.0)
				for bl in range(3):
					var ang: float = t * (.8 + .1 * k) + bl * TAU / 3.0 + k
					ci.draw_line(hub, hub + Vector2.from_angle(ang) * 42.0, Color(.85, .88, .92, .38 * a), 1.4, true)
				ci.draw_circle(hub, 2.2, Color(.9, .9, .9, .5 * a))
				ci.draw_circle(hub + Vector2(0, -3), 1.4, Color(1, .3, .25, (.3 + .5 * absf(sin(t * 1.2 + k))) * a))
		"satellite":
			# The satellite town: a far city's glow on the horizon, a highway's lights sweeping in.
			sky_light(ci, col, .9, a)
			glow(ci, Vector2(740, HORIZON - 10), 420.0, Color(col, .14 * a))
			glow(ci, Vector2(760, HORIZON - 6), 200.0, Color(lit, .1 * a))
			var ft: PackedVector2Array = blocks(600, 940, 30, 90, 14, 26, 101, HORIZON)
			silhouette(ci, ft, HORIZON + 4.0, .04, col, a * .8)
			windows(ci, ft, HORIZON, 101, .1, lit, a * .7)
			silhouette(ci, blocks(-200, 1200, 8, 30, 50, 120, 102, HORIZON + 6.0), HORIZON + 10.0, dark, col, a)
			for lane in range(2):
				var hw := PackedVector2Array()
				for k in range(41):
					var u6: float = k / 40.0
					hw.append(Vector2(-100 + u6 * 900.0, HORIZON + 12.0 - 10.0 * u6 + 6.0 * sin(u6 * PI) + lane * 5.0))
				ci.draw_polyline(hw, Color(1, .3, .25, .12 * a) if lane == 0 else Color(lit, .14 * a), 1.0, true)
				for k in range(8):
					var u7: float = fmod(k / 8.0 + t * (.05 if lane == 0 else -.04), 1.0)
					var idx: int = clampi(int(u7 * 40.0), 0, 40)
					ci.draw_circle(hw[idx], 1.6, Color(1, .35, .3, .6 * a) if lane == 0 else Color(1, .95, .8, .6 * a))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


# ---------- the planets (TODO 434): lit spheres in line, true phase from the Sun at the centre ----------
const SUN_C := Vector2(500, 325)

static func sun_from(c: Vector2) -> Vector2:
	return (SUN_C - c).normalized()

static func disc(ci: CanvasItem, c: Vector2, r: float, col: Color, a: float) -> void:
	ci.draw_circle(c, r, Color(col.r * .22, col.g * .22, col.b * .24, .85 * a))

static func chord_band(ci: CanvasItem, c: Vector2, r: float, y0: float, y1: float, col: Color) -> void:
	# A horizontal band exactly inside the disc (rows of chords), y relative to the centre.
	var y: float = y0
	while y < y1:
		var hw: float = sqrt(maxf(0.0, r * r - y * y))
		if hw > 0.5:
			ci.draw_line(c + Vector2(-hw, y), c + Vector2(hw, y), col, 2.0)
		y += 2.0

static func shade(ci: CanvasItem, c: Vector2, r: float, col: Color, sun: Vector2, k: float, a: float, atmo: float = 0.0) -> void:
	# The light and the dark: a soft glow on the lit side, the night cut exactly by the terminator
	# (k > 0 gibbous, k < 0 crescent), a hairline limb brightest toward the Sun, an air glow if any.
	glow(ci, c + sun * r * .35, r * .95, Color(col.lerp(Color.WHITE, .3), .1 * a))
	var v: Vector2 = sun.orthogonal()
	var night := PackedVector2Array()
	for i in range(33):
		var th: float = -PI * .5 + PI * i / 32.0
		night.append(c + (-sun * cos(th) + v * sin(th)) * r)
	for i in range(33):
		var th2: float = PI * .5 - PI * i / 32.0
		night.append(c + (-sun * cos(th2) * k + v * sin(th2)) * r)
	ci.draw_colored_polygon(night, Color(col.r * .05, col.g * .05, col.b * .06, .4 * a))
	var span: float = PI * .5 + .3 * (1.0 - k)
	for i in range(24):
		var u: float = (i - 11.5) / 11.5
		var a0: float = sun.angle() + u * span
		ci.draw_arc(c, r, a0 - span / 23.0, a0 + span / 23.0 + .01, 6, Color(col.lerp(Color.WHITE, .55), .6 * (1.0 - u * u) * a), 1.0, true)
	ci.draw_arc(c, r, 0, TAU, 96, Color(col, .14 * a), 1.0, true)
	if atmo > 0.0:
		ci.draw_arc(c, r + 3.0, sun.angle() - 1.6, sun.angle() + 1.6, 64, Color(col.lerp(Color.WHITE, .3), .3 * atmo * a), 4.0, true)
		glow(ci, c + sun * r * .5, r * 1.25, Color(col, .06 * atmo * a))

static func craters(ci: CanvasItem, c: Vector2, r: float, seed: int, n: int, a: float) -> void:
	for i in range(n):
		var ang: float = hsh(seed, i) * TAU
		var d: float = sqrt(hsh(seed + 1, i)) * r * .82
		var cr: float = r * (.04 + .1 * hsh(seed + 2, i))
		ci.draw_arc(c + Vector2.from_angle(ang) * d, cr, 0, TAU, 20, Color(.95, .93, .88, .28 * a), 1.0, true)

static func rock(ci: CanvasItem, c: Vector2, r: float, seed: int, col: Color, a: float) -> PackedVector2Array:
	# An irregular small body's outline.
	var pts := PackedVector2Array()
	for i in range(29):
		var th: float = i * TAU / 28.0
		pts.append(c + Vector2.from_angle(th) * r * (.78 + .22 * sin(th * 2.0 + seed) * .8 + .12 * sin(th * 5.0 + seed * 1.7)))
	ci.draw_colored_polygon(pts, Color(col.r * .32, col.g * .32, col.b * .34, .9 * a))
	return pts

static func rock_shade(ci: CanvasItem, pts: PackedVector2Array, c: Vector2, sun: Vector2, col: Color, a: float) -> void:
	# Light the irregular outline by facing: bright edges toward the Sun, dark away.
	for i in range(pts.size() - 1):
		var mid: Vector2 = (pts[i] + pts[i + 1]) * .5
		var facing: float = maxf(0.0, (mid - c).normalized().dot(sun))
		ci.draw_line(pts[i], pts[i + 1], Color(col.lerp(Color.WHITE, .6), (.1 + .8 * facing) * a), 1.0 + facing * .6, true)
	glow(ci, c + sun * 6.0, 30.0, Color(col, .1 * a))

static func world_sky(ci: CanvasItem, col_in: Color, extra: String, t: float, a: float) -> void:
	var col: Color = desat(col_in, .25)
	match extra:
		"corona":
			# The Sun's own corona: long streamers reaching out past the defence, a prominence loop.
			for i in range(20):
				var ang: float = i * TAU / 20.0 + .1 * sin(i * 3.1)
				var ln: float = 380.0 + 160.0 * hsh(701, i)
				var pts := PackedVector2Array()
				for s in range(17):
					var u: float = s / 16.0
					pts.append(SUN_C + Vector2.from_angle(ang + .05 * sin(u * 3.0 + t * .1 + i)) * (270.0 + ln * u))
				for s in range(16):
					ci.draw_line(pts[s], pts[s + 1], Color(1, .82, .55, .14 * (1.0 - s / 16.0) * a), 2.0 + 3.0 * (1.0 - s / 16.0), true)
			glow(ci, SUN_C, 520.0, Color(1, .8, .5, .06 * a))
			var pb: Vector2 = SUN_C + Vector2.from_angle(-1.1) * 262.0
			var loop := PackedVector2Array()
			for s in range(25):
				var u2: float = s / 24.0
				loop.append(pb + Vector2(-50.0 + 100.0 * u2, -sin(u2 * PI) * 70.0).rotated(-1.1 + PI * .5))
			ci.draw_polyline(loop, Color(1, .55, .35, .4 * a), 2.0, true)
			glow(ci, loop[12], 40.0, Color(1, .5, .3, .16 * a))
		"mercury":
			var c := Vector2(1060, 140)
			var r: float = 70.0
			disc(ci, c, r, col, a)
			craters(ci, c, r, 11, 16, a)
			shade(ci, c, r, col, sun_from(c), .5, a)
		"venus":
			var c2 := Vector2(-60, 180)
			var r2: float = 110.0
			disc(ci, c2, r2, col, a)
			glow(ci, c2, r2 * .95, Color(1, .95, .8, .12 * a))
			glow(ci, c2 + Vector2(20, -24), r2 * .6, Color(1, .97, .88, .08 * a))
			glow(ci, c2 + Vector2(-10, 30), r2 * .5, Color(1, .9, .7, .06 * a))
			shade(ci, c2, r2, col, sun_from(c2), -.45, a, 1.4)
		"earth":
			var c3 := Vector2(1070, 470)
			var r3: float = 46.0
			disc(ci, c3, r3, col, a)
			for i in range(6):
				var ca: float = hsh(731, i) * TAU
				ci.draw_arc(c3 + Vector2.from_angle(ca) * r3 * .45 * hsh(732, i), r3 * (.15 + .15 * hsh(733, i)), ca, ca + 2.2, 12, Color(1, 1, 1, .25 * a), 1.2, true)
			shade(ci, c3, r3, col, sun_from(c3), .3, a, 1.0)
			var mp: Vector2 = c3 + Vector2(-70, -40)
			ci.draw_circle(mp, 8.0, Color(.2, .2, .2, .8 * a))
			ci.draw_arc(mp, 8.0, sun_from(mp).angle() - 1.4, sun_from(mp).angle() + 1.4, 16, Color(.95, .95, .9, .6 * a), 1.0, true)
		"nea":
			var c4 := Vector2(880, 120)
			ellipse(ci, SUN_C, 520.0, 150.0, -.2, Color(1, .9, .75, .1 * a), 1.0)
			var pts4: PackedVector2Array = rock(ci, c4, 60.0, 3, col, a)
			craters(ci, c4, 45.0, 41, 6, a)
			rock_shade(ci, pts4, c4, sun_from(c4), col, a)
		"mars":
			var c5 := Vector2(-40, 470)
			var r5: float = 120.0
			disc(ci, c5, r5, col, a)
			for k in range(4):
				var cap := PackedVector2Array()
				var spread: float = .62 - k * .1
				for s in range(17):
					var th: float = -PI * .5 - spread + 2.0 * spread * s / 16.0
					cap.append(c5 + Vector2.from_angle(th) * r5)
				for s in range(17):
					var u: float = 1.0 - s / 16.0
					var xx: float = lerpf(-sin(spread), sin(spread), u) * r5
					cap.append(c5 + Vector2(xx, -cos(spread) * r5 + 6.0 * sin(u * PI)))
				ci.draw_colored_polygon(cap, Color(1, 1, 1, .08 * a))   # the polar cap, rounded to the limb
			for k in range(6):
				var dp: Vector2 = c5 + Vector2(hsh(751, k) * 120.0 - 60.0, hsh(752, k) * 90.0 - 10.0)
				ci.draw_circle(dp, 12.0 + 18.0 * hsh(753, k), Color(.18, .07, .04, .22 * a))  # the dark plains
			var scar := PackedVector2Array()
			for s in range(25):
				var u: float = s / 24.0
				scar.append(c5 + Vector2(-95.0 + 190.0 * u, -4.0 + 12.0 * sin(u * 3.0) + 4.0 * sin(u * 11.0)))
			for s in range(scar.size() - 1):
				var u: float = (s + .5) / (scar.size() - 1)
				var w: float = 1.0 + 3.0 * sin(u * PI)   # Valles Marineris, tapering at both ends
				ci.draw_line(scar[s], scar[s + 1], Color(.05, .015, .01, .8 * a), w, true)
			ci.draw_polyline(scar, Color(1, .75, .55, .16 * a), 1.0, true)
			for v in [Vector2(-66, -28), Vector2(-50, -40), Vector2(-38, -22)]:
				ci.draw_circle(c5 + v, 9.0, Color(.3, .1, .05, .3 * a))   # the Tharsis volcanoes, soft
			ci.draw_circle(c5 + Vector2(-92, -46), 13.0, Color(.3, .1, .05, .28 * a))
			ci.draw_arc(c5 + Vector2(-92, -46), 14.0, 0, TAU, 24, Color(1, .75, .55, .4 * a), 1.2, true)   # Olympus Mons
			shade(ci, c5, r5, col, sun_from(c5), .35, a, .5)
		"phobos":
			# Mars filling the lower right, Phobos crossing in front of it.
			var mc := Vector2(1300, 760)
			disc(ci, mc, 520.0, Color(.75, .5, .4), a * .8)
			ci.draw_circle(mc + Vector2(-330, -260), 70.0, Color(.15, .06, .03, .25 * a))
			ci.draw_circle(mc + Vector2(-250, -330), 44.0, Color(.15, .06, .03, .2 * a))
			shade(ci, mc, 520.0, Color(.85, .6, .45), sun_from(mc), .3, a * .7, .4)
			var c6 := Vector2(870, 480)
			var pts6: PackedVector2Array = rock(ci, c6, 30.0, 7, Color(.3, .25, .22), a)
			ci.draw_arc(c6 + Vector2(-7, 2), 8.0, 0, TAU, 14, Color(.95, .9, .85, .3 * a), 1.0, true)  # Stickney
			rock_shade(ci, pts6, c6, sun_from(c6), col, a)
		"belt":
			# The main belt: a wide drift of rocks round the Sun, a few close enough to see their shape.
			for i in range(260):
				var th: float = hsh(761, i) * TAU
				var rr: float = 420.0 + 90.0 * hsh(762, i)
				var bp: Vector2 = SUN_C + Vector2(cos(th + t * .003) * rr, sin(th + t * .003) * rr * .34).rotated(-.15)
				ci.draw_circle(bp, .7 + 1.3 * hsh(763, i), Color(.95, .9, .8, (.15 + .3 * hsh(764, i)) * a))
			for i in range(4):
				var rc: Vector2 = [Vector2(150, 120), Vector2(900, 560), Vector2(-120, 520), Vector2(1150, 160)][i]
				var pr: PackedVector2Array = rock(ci, rc, 22.0 + 12.0 * hsh(765, i), 20 + i, col, a)
				rock_shade(ci, pr, rc, sun_from(rc), col, a)
		"vesta":
			var c7 := Vector2(1050, 170)
			var r7: float = 105.0
			disc(ci, c7, r7, col, a)
			var bc: Vector2 = c7 + Vector2(0, r7 * .64)
			ci.draw_set_transform(bc, 0.0, Vector2(1.0, .3))
			ci.draw_circle(Vector2.ZERO, r7 * .6, Color(.04, .04, .04, .28 * a))
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			ellipse(ci, bc, r7 * .6, r7 * .18, 0.0, Color(.95, .93, .88, .4 * a), 1.2)   # Rheasilvia, foreshortened near the south limb
			ci.draw_circle(bc, 4.0, Color(.95, .93, .88, .35 * a))
			for i in range(3):
				var yo: float = -18.0 + i * 11.0
				var rx: float = sqrt(r7 * r7 - yo * yo) * .96
				var trough := PackedVector2Array()
				for s in range(33):
					var th: float = PI * s / 32.0
					trough.append(c7 + Vector2(cos(th) * rx, yo + sin(th) * rx * .22))
				ci.draw_polyline(trough, Color(.05, .05, .05, .4 * a), 2.0, true)   # the equatorial troughs, round the sphere
			shade(ci, c7, r7, col, sun_from(c7), .45, a)
		"ceres":
			var c8 := Vector2(-10, 170)
			var r8: float = 115.0
			disc(ci, c8, r8, col, a)
			craters(ci, c8, r8, 81, 14, a)
			var occ: Vector2 = c8 + Vector2(36, 10)
			ci.draw_arc(occ, 16.0, 0, TAU, 20, Color(.95, .93, .9, .3 * a), 1.0, true)
			ci.draw_circle(occ, 3.4, Color(1, 1, .98, a))   # Occator's bright salts
			ci.draw_circle(occ + Vector2(7, 2), 1.8, Color(1, 1, .98, .85 * a))
			glow(ci, occ, 18.0, Color(1, 1, .95, .5 * a))
			shade(ci, c8, r8, col, sun_from(c8), .45, a)
		"jupiter":
			var cj := Vector2(1000, 470)
			var rj: float = 160.0
			disc(ci, cj, rj, col, a)
			var bands: Array = [[-150, -128, .05], [-118, -78, .09], [-66, -52, .04], [-40, -6, .12], [8, 16, .05], [28, 64, .1], [80, 90, .04], [102, 148, .07]]
			for k in range(10):
				var wy: float = -120.0 + 240.0 * hsh(801, k)
				var wx: float = (hsh(802, k) - .5) * 200.0
				ci.draw_set_transform(cj + Vector2(wx, wy), 0.0, Vector2(2.4, .35))
				glow(ci, Vector2.ZERO, 16.0, Color(1, .92, .8, .06 * a))   # swirled wisps
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			for bd in bands:
				chord_band(ci, cj, rj, float(bd[0]), float(bd[1]), Color(col.lerp(Color(.8, .55, .4), .5), float(bd[2]) * a))
				# A wavy edge on each band: the turbulence between the zones and belts.
				var wv := PackedVector2Array()
				for s in range(25):
					var x: float = -1.0 + s / 12.0
					var y: float = float(bd[1]) + 2.5 * sin(x * 9.0 + float(bd[0]))
					var hw: float = sqrt(maxf(0.0, rj * rj - y * y))
					wv.append(cj + Vector2(x * hw * .98, y))
				ci.draw_polyline(wv, Color(1, .9, .75, .12 * a), 1.0, true)
			var gr: Vector2 = cj + Vector2(-48, 46)
			ci.draw_set_transform(gr, 0.0, Vector2(1.0, .55))
			ci.draw_circle(Vector2.ZERO, 26.0, Color(.55, .2, .12, .35 * a))
			glow(ci, Vector2.ZERO, 34.0, Color(.95, .45, .3, .3 * a))   # the Great Red Spot
			for k in range(3):
				ci.draw_arc(Vector2.ZERO, 8.0 + k * 7.0, t * .3 + k * 1.3, t * .3 + k * 1.3 + 4.0, 20, Color(1, .65, .5, (.35 - k * .08) * a), 1.0, true)  # its swirl
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			shade(ci, cj, rj, col, sun_from(cj), .55, a)
		"europa":
			var ce := Vector2(-30, 150)
			var re: float = 75.0
			disc(ci, ce, re, Color(.9, .9, .85), a)
			glow(ci, ce, re, Color(.95, .95, .9, .1 * a))
			for i in range(9):
				var pts := PackedVector2Array()
				var a0: float = hsh(771, i) * TAU
				var off: float = (hsh(772, i) - .5) * re
				for s in range(13):
					var u: float = s / 12.0 - .5
					var pp: Vector2 = ce + Vector2.from_angle(a0) * u * re * 1.8 + Vector2.from_angle(a0 + PI * .5) * (off + 10.0 * sin(u * 4.0 + i))
					if pp.distance_to(ce) < re - 2.0:
						pts.append(pp)
				if pts.size() > 1:
					ci.draw_polyline(pts, Color(.75, .45, .35, .35 * a), 1.0, true)  # the reddish lineae in the ice
			shade(ci, ce, re, Color(.95, .95, .9), sun_from(ce), .4, a)
		"saturn":
			var cs := Vector2(1030, 210)
			var rs: float = 95.0
			var tilt: float = -.22
			# The rings behind the planet first, then the planet, then the rings in front.
			for half in [0, 1]:
				if half == 1:
					disc(ci, cs, rs, col, a)
					var sb: Array = [[-90, -70, .04], [-58, -30, .07], [-18, -8, .03], [4, 30, .06], [46, 60, .03], [70, 92, .05]]
					for bd in sb:
						chord_band(ci, cs, rs, float(bd[0]), float(bd[1]), Color(col.lerp(Color(.85, .7, .5), .5), float(bd[2]) * a))
					shade(ci, cs, rs, col, sun_from(cs), .6, a)
				for k in range(9):
					var rx: float = rs * (1.28 + k * .1)
					if k == 5:
						continue  # the Cassini division
					var pts := PackedVector2Array()
					for s in range(49):
						var th: float = (PI if half == 0 else 0.0) + PI * s / 48.0
						pts.append(cs + Vector2(cos(th) * rx, sin(th) * rx * .22).rotated(tilt))
					ci.draw_polyline(pts, Color(.95, .87, .68, (.32 - absf(k - 3) * .03) * a), 1.4, true)
		"titan":
			var ct := Vector2(-40, 460)
			var rt: float = 105.0
			disc(ci, ct, rt, col, a)
			glow(ci, ct, rt * .9, Color(1, .65, .3, .16 * a))
			shade(ci, ct, rt, col, sun_from(ct), .4, a, 1.6)
			ci.draw_arc(ct, rt + 9.0, sun_from(ct).angle() - 1.2, sun_from(ct).angle() + 1.2, 48, Color(.7, .75, 1, .18 * a), 1.0, true)  # the detached blue haze
		"uranus":
			var cu := Vector2(1080, 150)
			var ru: float = 85.0
			disc(ci, cu, ru, col, a)
			glow(ci, cu, ru * .9, Color(.6, .95, 1, .12 * a))
			shade(ci, cu, ru, col, sun_from(cu), .5, a, .8)
			for k in range(4):
				ellipse(ci, cu, 26.0 + k * 4.0, ru * (1.45 + k * .1), .05, Color(.75, .95, 1, .2 * a), 1.0)  # rings on their side
		"neptune":
			var cn := Vector2(-20, 470)
			var rn: float = 105.0
			disc(ci, cn, rn, col, a)
			glow(ci, cn, rn * .9, Color(.35, .5, 1, .16 * a))
			ci.draw_set_transform(cn + Vector2(30, -20), 0.0, Vector2(1.0, .55))
			glow(ci, Vector2.ZERO, 22.0, Color(0, 0, .05, .5 * a))   # the Great Dark Spot
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			for i in range(3):
				ci.draw_line(cn + Vector2(10 + i * 14, -38 + i * 3), cn + Vector2(42 + i * 14, -40 + i * 3), Color(1, 1, 1, .35 * a), 1.2, true)  # bright clouds
			shade(ci, cn, rn, col, sun_from(cn), .45, a, .8)
		"triton":
			var cr := Vector2(1060, 470)
			var rr2: float = 70.0
			disc(ci, cr, rr2, col, a)
			for i in range(40):
				var sp: Vector2 = cr + Vector2.from_angle(hsh(781, i) * TAU) * sqrt(hsh(782, i)) * rr2 * .85
				ci.draw_circle(sp, 1.4 + 1.6 * hsh(783, i), Color(.9, .8, .75, .14 * a))   # the cantaloupe terrain
			chord_band(ci, cr, rr2, rr2 * .45, rr2, Color(1, .92, .9, .16 * a))  # the south polar cap
			for i in range(5):
				var gp: Vector2 = cr + Vector2(-30 + i * 14, rr2 * .62)
				ci.draw_line(gp, gp + Vector2(10, 8), Color(.1, .05, .05, .4 * a), 1.4, true)  # geyser streaks
			shade(ci, cr, rr2, col, sun_from(cr), .45, a)
		"pluto":
			var cp := Vector2(-20, 160)
			var rp: float = 80.0
			disc(ci, cp, rp, col, a)
			var hc: Vector2 = cp + Vector2(22, 12)
			for layer in range(3):
				var hp := PackedVector2Array()
				var sc: float = rp * (.026 - layer * .004)
				for i in range(48):
					var th: float = i * TAU / 48.0
					var wob: float = 1.0 + .1 * sin(th * 5.0 + layer) + .06 * sin(th * 9.0 + 2.0)
					var lean: float = 1.15 if sin(th) < 0.0 else .9   # the western lobe (Sputnik Planitia) larger
					hp.append(hc + Vector2(16.0 * pow(sin(th), 3.0) * lean, -(13.0 * cos(th) - 5.0 * cos(2.0 * th) - 2.0 * cos(3.0 * th) - cos(4.0 * th))) * sc * wob)
				ci.draw_colored_polygon(hp, Color(1, .97, .93, .11 * a))   # the pale heart, Tombaugh Regio, soft-edged
			var band := PackedVector2Array()
			for s in range(17):
				var u2: float = s / 16.0
				var x: float = lerpf(-.95, -.05, u2) * rp
				band.append(cp + Vector2(x, rp * (.16 + .04 * sin(u2 * 5.0))))
			for s in range(16, -1, -1):
				var u3: float = s / 16.0
				var x2: float = lerpf(-.95, -.05, u3) * rp
				band.append(cp + Vector2(x2, rp * (.38 - .1 * pow(absf(u3 - .45) * 2.0, 2.0))))
			ci.draw_colored_polygon(band, Color(.1, .045, .03, .5 * a))   # the dark Cthulhu region, one long band
			shade(ci, cp, rp, col, sun_from(cp), .45, a)
			var ch := Vector2(130, 70)
			disc(ci, ch, 38.0, Color(.8, .8, .8), a)
			for k in range(3):
				chord_band(ci, ch, 38.0, -38.0, -38.0 * (.7 - k * .06), Color(.35, .15, .1, .12 * a))  # Charon's dark red cap
			shade(ci, ch, 38.0, Color(.85, .85, .85), sun_from(ch), .45, a)
		"kuiper":
			# The Kuiper belt: icy bodies far out, one close — Arrokoth, two lobes touching.
			for i in range(220):
				var th: float = hsh(791, i) * TAU
				var rr3: float = 470.0 + 110.0 * hsh(792, i)
				var bp: Vector2 = SUN_C + Vector2(cos(th) * rr3, sin(th) * rr3 * .3)
				ci.draw_circle(bp, .7 + 1.0 * hsh(793, i), Color(.8, .88, 1, (.12 + .25 * hsh(794, i)) * a))
			var ak := Vector2(1000, 140)
			var l1: PackedVector2Array = rock(ci, ak + Vector2(-15, 0), 36.0, 31, col, a)
			var l2: PackedVector2Array = rock(ci, ak + Vector2(17, 4), 27.0, 33, col, a)
			ci.draw_circle(ak + Vector2(2, 3), 12.0, Color(col.r * .32, col.g * .32, col.b * .34, .9 * a))   # the neck joins them into one body
			ci.draw_line(ak + Vector2(0, -8), ak + Vector2(4, 14), Color(.05, .03, .03, .55 * a), 2.0, true)
			rock_shade(ci, l1, ak + Vector2(-15, 0), sun_from(ak), col, a)
			rock_shade(ci, l2, ak + Vector2(17, 4), sun_from(ak), col, a)
		"eris":
			var cx := Vector2(-10, 470)
			var rx2: float = 90.0
			disc(ci, cx, rx2, col, a)
			var sd: Vector2 = sun_from(cx)
			glow(ci, cx + sd * rx2 * .45 + Vector2(0, -20), 26.0, Color(1, 1, 1, .1 * a))   # frost patches
			glow(ci, cx + sd * rx2 * .3 + Vector2(10, 26), 18.0, Color(1, 1, 1, .08 * a))
			shade(ci, cx, rx2, col, sd, .4, a)
			var dy2 := Vector2(140, 400)
			ci.draw_circle(dy2, 6.0, Color(.25, .25, .27, .8 * a))
			ci.draw_arc(dy2, 6.0, sun_from(dy2).angle() - 1.4, sun_from(dy2).angle() + 1.4, 14, Color(.95, .95, .95, .6 * a), 1.0, true)
