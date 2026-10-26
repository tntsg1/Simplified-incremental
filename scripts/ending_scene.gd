extends Control
# The ending: the camera flies back down through all ten scales, from the edge of the bulk to
# the city where it began. At every scale that chapter's colossal threat flickers back into
# being and is shattered again while the chapter's record rolls in. The player plays along
# the whole time: the cursor parts the stardust (hold to gather it), every click sends a
# firework missile up into the sky. It ends on the Honor Archive, which stays until the
# player picks what next. Time is the Cinema's `t`; presentation only, no simulation writes.

const Catalog = preload("res://scripts/catalog.gd")
const JOURNEY = preload("res://assets/scale_journey.gdshader")
const LENGTH := 72.0       # flight and finale; the archive then holds
const INTRO := 5.0
const STOP := 6.0          # seconds at each chapter (ten of them)
const FLIGHT := 1.4        # the last part of a stop flies down to the next scale
const FINALE_AT := 65.0
const ARCHIVE_AT := 72.0
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const DUST := 460

var game: Control
var cinema: Control
var record: Dictionary
var backdrop: ColorRect
var journey: ShaderMaterial
var art: Control
var glow: Control
var glow_tex: GradientTexture2D
var font: Font
var buttons: Array[Button] = []
var dust_p := PackedVector2Array()
var dust_v := PackedVector2Array()
var sparks: Array[Dictionary] = []    # firework and shatter sparks: p, v, age, life, hot
var missiles: Array[Dictionary] = []  # fireworks on their way up: from, to, age, dur, tone
var rings: Array[Dictionary] = []
var shards: Array[Dictionary] = []    # pieces of the shattered threat: pts, p, v, spin, a, age, tone
var struck: Dictionary = {}           # stop -> true once its threat has shattered
var sounded: Dictionary = {}          # one-shot cues already played
var auto_clock: float = 0.0
var last_click: float = -1.0
var last_t: float = 0.0
var holding: bool = false
var mouse_override := Vector2(-1, -1)  # a presentation driver points here instead of the real cursor
var cursor := Vector2(-1, -1)          # eased cursor the reticle and the dust follow
var rng := RandomNumberGenerator.new()
var shake: float = 0.0       # screen shake after a threat breaks (decays)
var flash: float = 0.0       # white-out after a threat breaks

func setup(owner_game: Control, owner_cinema: Control, data: Dictionary) -> void:
	game = owner_game
	cinema = owner_cinema
	record = data
	font = game.font
	rng.seed = 8061023
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop = ColorRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	journey = ShaderMaterial.new()
	journey.shader = JOURNEY
	backdrop.material = journey
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.draw.connect(draw_art)
	glow = Control.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	add_child(glow)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.draw.connect(draw_glow)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, .5), Color(1, 1, 1, .12), Color(1, 1, 1, 0)])
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = g
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(.5, .5)
	glow_tex.fill_to = Vector2(1, .5)
	for i in range(DUST):
		dust_p.append(Vector2(rng.randf(), rng.randf()))
		dust_v.append(Vector2.ZERO)
	resized.connect(spread_dust)
	spread_dust.call_deferred()

func spread_dust() -> void:
	# Dust lives in screen pixels; it is seeded in unit coordinates until the size is known.
	if size.x < 8.0:
		return
	for i in range(dust_p.size()):
		if dust_p[i].x <= 1.0 and dust_p[i].y <= 1.0:
			dust_p[i] = dust_p[i] * size

func reduced() -> bool:
	return bool(cinema.get("reduced_effects"))

func skip() -> void:
	# Esc / Skip: straight to the archive (the record is what matters).
	if float(cinema.t) < ARCHIVE_AT:
		cinema.t = ARCHIVE_AT

# --- time ---

func unit() -> float:
	return minf(size.x / 1600.0, size.y / 900.0)

static func ease_out(x: float, p: float = 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), p)

static func smooth(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

func stop_of(time: float) -> int:
	# Which stop of the journey (0 = chapter 10 ... 9 = chapter 1), -1 before/after.
	if time < INTRO or time >= FINALE_AT:
		return -1
	return mini(9, int((time - INTRO) / STOP))

func stop_time(time: float) -> float:
	return time - INTRO - stop_of(time) * STOP

func chapter_of(stop: int) -> int:
	return 9 - stop

func view_at(time: float) -> float:
	if time < INTRO:
		return 9.0
	if time >= FINALE_AT - STOP:
		return 0.0
	var stop: int = stop_of(time)
	var u: float = stop_time(time)
	var base: float = 9.0 - stop
	# The camera never rests: a slow push inward while a chapter holds, then the flight.
	var drift: float = .07 * smooth(u / (STOP - FLIGHT))
	if u > STOP - FLIGHT:
		return base - .07 - .93 * smooth((u - (STOP - FLIGHT)) / FLIGHT)
	return base - drift

# --- data ---

func stage_info(k: int) -> Dictionary:
	var stages: Array = record.get("stages", [])
	return stages[k] if k >= 0 and k < stages.size() else {}

func chapter_record(k: int) -> Dictionary:
	for entry in record.get("chapters", []):
		if int(entry.get("stage", -1)) == k:
			return entry
	return {}

func accent(k: int) -> Color:
	var c: Variant = stage_info(k).get("accent", AMBER)
	return c if c is Color else AMBER

static func clock_text(seconds: float) -> String:
	if seconds < 0.0:
		return "—"
	var s: int = int(seconds)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]

func rank() -> Array:
	# [zh, en] title the archive awards for this campaign.
	var doom: int = int(record.get("doom", 0))
	var retries: int = int(record.get("attempts", 0))
	var hours: float = float(record.get("seconds", 0.0)) / 3600.0
	if doom >= 6:
		return ["终焉守望者", "WARDEN OF THE END"]
	if retries == 0 and doom >= 1:
		return ["无瑕的天穹", "FLAWLESS SKY"]
	if retries == 0:
		return ["完美防线", "PERFECT DEFENSE"]
	if hours < 1.0:
		return ["疾速守护者", "SWIFT GUARDIAN"]
	return ["天穹守护者", "GUARDIAN OF THE SKY"]

# --- input ---

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			holding = event.pressed
			if event.pressed:
				launch(event.position, false)
				accept_event()

func launch(to: Vector2, auto: bool) -> void:
	# A firework missile rises from the city line toward the point and bursts there.
	var now: float = float(cinema.t)
	if not auto:
		if now - last_click < 0.12:
			return
		last_click = now
	var from := Vector2(clampf(to.x + rng.randf_range(-160, 160), 40, size.x - 40), size.y + 10)
	var k: int = chapter_of(stop_of(now)) if stop_of(now) >= 0 else 0
	var tone: Color = accent(k).lerp(AMBER, .45) if rng.randf() < .6 else INK
	missiles.append({"from": from, "to": to, "age": 0.0, "dur": rng.randf_range(.38, .55), "tone": tone})
	if not auto:
		game.audio.sfx("w0_fire", -9.0, rng.randf_range(.9, 1.15))

func burst(at: Vector2, tone: Color, big: float) -> void:
	var n: int = int((70 if not reduced() else 26) * big)
	for i in range(n):
		var a: float = rng.randf() * TAU
		var speed: float = rng.randf_range(90, 520) * big * unit()
		sparks.append({"p": at, "v": Vector2.from_angle(a) * speed, "age": 0.0, "life": rng.randf_range(.8, 1.7), "tone": tone if rng.randf() < .75 else INK, "fall": 1.0})
	rings.append({"p": at, "age": 0.0, "r": 150.0 * big, "tone": tone})
	game.audio.sfx("kill_energy", -8.0 if big < 1.5 else -4.0, rng.randf_range(.85, 1.2))

# --- frame ---

func _process(delta: float) -> void:
	var now: float = float(cinema.t)
	var dt: float = clampf(now - last_t, 0.0, .1) if now >= last_t else delta
	last_t = now
	var u_scale: float = unit()
	journey.set_shader_parameter("view", view_at(now))
	journey.set_shader_parameter("time", now)
	journey.set_shader_parameter("res", size)
	journey.set_shader_parameter("focus", Vector2(0.0, 0.0))
	cues(now)
	shake = maxf(0.0, shake - dt * 2.2)
	flash = maxf(0.0, flash - dt * 3.0)
	if not reduced():
		position = Vector2(sin(now * 83.0), cos(now * 71.0)) * 14.0 * u_scale * shake * shake
	else:
		position = Vector2.ZERO
	# Shatter each threat at its moment.
	var stop: int = stop_of(now)
	if stop >= 0 and not struck.has(stop) and stop_time(now) >= 1.6:
		struck[stop] = true
		shatter(chapter_of(stop))
	# Stardust: drifts round the centre, parts before the cursor, gathers while held.
	var raw: Vector2 = get_local_mouse_position() if mouse_override.x < 0.0 else mouse_override
	cursor = raw if cursor.x < 0.0 else cursor.lerp(raw, 1.0 - exp(-22.0 * dt))
	var mouse: Vector2 = cursor
	var centre: Vector2 = size * .5
	var reach: float = 190.0 * u_scale
	var flying: bool = stop >= 0 and stop_time(now) > STOP - FLIGHT
	for i in range(dust_p.size()):
		var p: Vector2 = dust_p[i]
		var v: Vector2 = dust_v[i]
		var from_c: Vector2 = p - centre
		var swirl: Vector2 = from_c.orthogonal().normalized() * 18.0 * u_scale
		# During a flight the dust streams outward past the camera.
		var stream: Vector2 = from_c.normalized() * (520.0 if flying else 6.0) * u_scale
		v = v.lerp(swirl + stream, 1.0 - exp(-1.4 * dt))
		var d: Vector2 = p - mouse
		var dist: float = d.length()
		if dist < reach and dist > 1.0:
			var f: float = pow(1.0 - dist / reach, 2.0)
			v += d / dist * f * (2600.0 * u_scale) * dt * (-1.6 if holding else 1.0)
		p += v * dt
		if p.x < -20.0 or p.y < -20.0 or p.x > size.x + 20.0 or p.y > size.y + 20.0:
			p = centre + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, 160.0) * u_scale
			v = Vector2.ZERO
		dust_p[i] = p
		dust_v[i] = v
	# Fireworks.
	if now >= FINALE_AT:
		auto_clock -= dt
		if auto_clock <= 0.0:
			auto_clock = rng.randf_range(.22, .45) if now < ARCHIVE_AT else rng.randf_range(.6, 1.1)
			var aim := Vector2(rng.randf_range(.12, .88) * size.x, rng.randf_range(.12, .5) * size.y)
			if now >= ARCHIVE_AT:
				# Around the archive, never over it.
				var side: float = -1.0 if rng.randf() < .5 else 1.0
				aim = Vector2(size.x * (.5 + side * rng.randf_range(.33, .44)), rng.randf_range(.12, .55) * size.y)
			launch(aim, true)
	for i in range(missiles.size() - 1, -1, -1):
		var m: Dictionary = missiles[i]
		m.age = float(m.age) + dt
		if float(m.age) >= float(m.dur):
			burst(m.to, m.tone, 1.0)
			missiles.remove_at(i)
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.age = float(s.age) + dt
		s.v = Vector2(s.v) * exp(-1.7 * dt) + Vector2(0, 70.0 * u_scale * float(s.fall)) * dt
		s.p = Vector2(s.p) + Vector2(s.v) * dt
		if float(s.age) >= float(s.life):
			sparks.remove_at(i)
	while sparks.size() > 1600:
		sparks.pop_front()
	for i in range(rings.size() - 1, -1, -1):
		rings[i].age = float(rings[i].age) + dt
		if float(rings[i].age) > 1.0:
			rings.remove_at(i)
	for i in range(shards.size() - 1, -1, -1):
		var sh: Dictionary = shards[i]
		sh.age = float(sh.age) + dt
		sh.p = Vector2(sh.p) + Vector2(sh.v) * dt
		sh.v = Vector2(sh.v) * exp(-.6 * dt)
		sh.a = float(sh.a) + float(sh.spin) * dt
		if float(sh.age) > 4.0:
			shards.remove_at(i)
	if now >= ARCHIVE_AT and buttons.is_empty():
		open_archive()
	art.queue_redraw()
	glow.queue_redraw()

func cues(now: float) -> void:
	for cue in [[0.0, "victory", -2.0], [ARCHIVE_AT, "milestone", -6.0]]:
		if now >= float(cue[0]) and not sounded.has(cue[1]):
			sounded[cue[1]] = true
			game.audio.sfx(str(cue[1]), float(cue[2]))
	var stop: int = stop_of(now)
	if stop >= 0 and stop < 9 and stop_time(now) > STOP - FLIGHT and not sounded.has("jump%d" % stop):
		sounded["jump%d" % stop] = true
		game.audio.sfx("jump", -10.0)

func glyph_points(k: int, c: Vector2, r: float, turn: float) -> PackedVector2Array:
	# Each chapter's threat as a star-shaped silhouette of its own (spikes from its kind).
	var kind: String = str(stage_info(k).get("boss_kind", "boss%d" % k))
	var spikes: int = 5 + absi(hash(kind)) % 5
	var depth: float = .42 + float(absi(hash(kind + "d")) % 30) / 100.0
	var pts := PackedVector2Array()
	for i in range(spikes * 2):
		var a: float = turn + PI * i / spikes
		var wob: float = 1.0 + .08 * sin(a * 3.0 + float(k))
		pts.append(c + Vector2.from_angle(a) * r * (wob if i % 2 == 0 else depth))
	return pts

func threat_centre() -> Vector2:
	return size * Vector2(.62, .46)

func shatter(k: int) -> void:
	# Break the silhouette into wedges and split each again: they fly apart with spin.
	var u_scale: float = unit()
	var c: Vector2 = threat_centre()
	var pts: PackedVector2Array = glyph_points(k, c, 162.0 * u_scale, float(cinema.t) * .2)
	var tone: Color = accent(k)
	for i in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var mid: Vector2 = (a + b) * .5
		for piece in [[c, a, mid], [c, mid, b]]:
			var cen: Vector2 = (piece[0] + piece[1] + piece[2]) / 3.0
			var local := PackedVector2Array([piece[0] - cen, piece[1] - cen, piece[2] - cen])
			var dir: Vector2 = (cen - c).normalized()
			shards.append({"pts": local, "p": cen, "v": dir * rng.randf_range(160, 620) * u_scale + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60)) * u_scale, "spin": rng.randf_range(-4.0, 4.0), "a": 0.0, "age": 0.0, "tone": tone})
	for i in range(90 if not reduced() else 30):
		var ang: float = rng.randf() * TAU
		sparks.append({"p": c, "v": Vector2.from_angle(ang) * rng.randf_range(120, 900) * u_scale, "age": 0.0, "life": rng.randf_range(.6, 1.6), "tone": tone.lerp(INK, rng.randf() * .6), "fall": 0.0})
	rings.append({"p": c, "age": 0.0, "r": 1100.0, "tone": tone})
	rings.append({"p": c, "age": -.04, "r": 760.0, "tone": AMBER})
	rings.append({"p": c, "age": -.08, "r": 300.0, "tone": INK})
	shake = 1.0
	flash = 1.0
	game.audio.sfx("boss_death", -5.0)

# --- drawing: solid layer ---

func draw_art() -> void:
	var now: float = float(cinema.t)
	var u_scale: float = unit()
	var cine: float = 1.0 - smooth((now - ARCHIVE_AT) / .8)
	var stop: int = stop_of(now)
	if stop >= 0:
		draw_stop(stop, stop_time(now), u_scale)
	for sh in shards:
		var fade: float = 1.0 - float(sh.age) / 4.0
		var xf := Transform2D(float(sh.a), Vector2(sh.p))
		var poly := PackedVector2Array()
		for q in sh.pts:
			poly.append(xf * Vector2(q))
		art.draw_colored_polygon(poly, Color(Color(sh.tone).lerp(Color.WHITE, .2), .85 * fade))
		var edge := PackedVector2Array(poly)
		edge.append(poly[0])
		art.draw_polyline(edge, Color(INK, .6 * fade), 1.0, true)
	if now < INTRO + 0.5:
		draw_intro(now, u_scale)
	if now >= FINALE_AT:
		draw_finale(now, u_scale)
	# Letterbox and the journey's progress run under the film; they lift for the archive.
	var bar: float = 54.0 * u_scale * cine
	if bar > .5:
		art.draw_rect(Rect2(0, 0, size.x, bar), Color(0, 0, 0, .94))
		art.draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0, 0, 0, .94))
		var y: float = size.y - bar * .5
		art.draw_line(Vector2(40, y), Vector2(size.x - 40, y), Color(1, 1, 1, .1 * cine), 1.0)
		art.draw_line(Vector2(40, y), Vector2(40 + (size.x - 80) * clampf(now / LENGTH, 0, 1), y), Color(AMBER, .6 * cine), 1.0)
		for k in range(10):
			var x: float = 40 + (size.x - 80) * (INTRO + (9 - k) * STOP + 1.6) / LENGTH
			var lit: bool = struck.has(9 - k)
			art.draw_circle(Vector2(x, y), (3.0 if lit else 2.0) * u_scale, Color(AMBER if lit else INK, .9 if lit else .3))
	if now < ARCHIVE_AT and now > 2.5:
		var hint_a: float = clampf((now - 2.5) / .6, 0, 1) * (1.0 - smooth((now - 14.0) / 1.0))
		if hint_a > 0.0:
			text(game.words("移动光标拨开星尘 · 按住聚拢 · 点击发射礼花", "Move to part the stardust · hold to gather · click to launch fireworks"), Vector2(size.x * .5, size.y - 54.0 * u_scale - 18.0 * u_scale), int(13 * u_scale), Color(INK, .55 * hint_a))
	if now >= ARCHIVE_AT:
		draw_archive(now - ARCHIVE_AT, u_scale)
	draw_reticle(u_scale)

func text(value: String, centre: Vector2, px: int, col: Color) -> void:
	var w: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	art.draw_string(font, Vector2(centre.x - w * .5, centre.y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

func spaced_text(value: String, centre: Vector2, px: int, col: Color, reveal: float, spacing: float) -> void:
	# Letters arrive one by one, rising into place.
	var widths: Array[float] = []
	var total: float = 0.0
	for ch in value:
		var w: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(w)
		total += w + spacing
	var x: float = centre.x - total * .5
	for i in range(value.length()):
		var a: float = clampf(reveal * value.length() * .9 - i, 0.0, 1.0)
		if a > 0.0:
			art.draw_string(font, Vector2(x, centre.y + (1.0 - ease_out(a)) * 26.0), value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, col.a * a))
		x += widths[i] + spacing

func draw_threat(k: int, c: Vector2, u: float, u_scale: float) -> void:
	# The colossus, layered: a dark spiked hull, a counter-turning inner shell, a burning
	# core, debris on orbit, arcs crawling between the spikes; cracks race across it as the
	# volley lands, and it shudders before it breaks.
	var now: float = float(cinema.t)
	var tone: Color = accent(k)
	var come: float = ease_out((u - .25) / .7)
	var flicker: float = .7 + .3 * sin(u * 40.0) if u < .9 else 1.0
	var strain: float = smooth((u - 1.0) / .6)
	var r: float = 150.0 * u_scale * lerpf(.55, 1.0, come) * (1.0 + .06 * strain)
	var jitter := Vector2(sin(now * 97.0), cos(now * 83.0)) * 5.0 * u_scale * strain
	var cc: Vector2 = c + jitter
	var hull: PackedVector2Array = glyph_points(k, cc, r, now * .18)
	art.draw_colored_polygon(hull, Color(Color(.04, .04, .05).lerp(tone, .22), .94 * come * flicker))
	var rim := PackedVector2Array(hull)
	rim.append(hull[0])
	art.draw_polyline(rim, Color(tone.lerp(Color.WHITE, .35), come * flicker), 2.2 * u_scale, true)
	var shell: PackedVector2Array = glyph_points(k, cc, r * .62, -now * .35 + 1.0)
	var shell_rim := PackedVector2Array(shell)
	shell_rim.append(shell[0])
	art.draw_polyline(shell_rim, Color(tone, .7 * come), 1.4 * u_scale, true)
	var core := PackedVector2Array()
	var pulse: float = 1.0 + .12 * sin(now * 6.0) + .35 * strain
	for i in range(6):
		core.append(cc + Vector2.from_angle(PI / 6.0 + i * PI / 3.0 + now * .8) * r * .2 * pulse)
	art.draw_colored_polygon(core, Color(tone.lerp(Color.WHITE, .55 + .4 * strain), come))
	for j in range(3):
		var a0: float = now * (j + 1) * .7
		art.draw_arc(cc, r * (.3 + j * .18), a0, a0 + 4.0, 32, Color(tone, .5 * come), 1.2, true)
	for j in range(10):
		var a1: float = now * (.6 + j * .05) + j * TAU / 10.0
		var orbit: float = r * (1.25 + .12 * sin(j * 1.7 + now))
		var bit: Vector2 = cc + Vector2(cos(a1), sin(a1) * .55) * orbit
		art.draw_rect(Rect2(bit - Vector2.ONE * 3.0 * u_scale, Vector2.ONE * 6.0 * u_scale), Color(tone.lerp(INK, .4), .8 * come))
	# Arcs crawling spike to spike.
	for j in range(0, hull.size(), 2):
		if hash(Vector2i(j, int(now * 9.0))) % 3 != 0:
			continue
		var a: Vector2 = hull[j]
		var b: Vector2 = hull[(j + 4) % hull.size()]
		var mid: Vector2 = (a + b) * .5 + (cc - (a + b) * .5) * .4
		art.draw_polyline(PackedVector2Array([a, mid + Vector2(sin(now * 50.0 + j), cos(now * 47.0 + j)) * 10.0 * u_scale, b]), Color(tone.lerp(Color.WHITE, .6), .6 * come), 1.2 * u_scale, true)
	# Cracks as the volley lands.
	if strain > 0.0:
		for j in range(7):
			var dir: Vector2 = Vector2.from_angle(j * 2.3 + float(k))
			var reach: float = r * strain * (.6 + .4 * float(j % 3) / 2.0)
			var p0: Vector2 = cc
			var p1: Vector2 = cc + dir * reach * .5 + dir.orthogonal() * reach * .12
			var p2: Vector2 = cc + dir * reach
			art.draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1, .97, .9, .9 * strain), 2.0 * u_scale, true)

func draw_reticle(u_scale: float) -> void:
	# The cursor during the ending: a targeting reticle that tightens while held.
	if cursor.x < 0.0:
		return
	var now: float = float(cinema.t)
	var r: float = (12.0 if holding else 20.0) * u_scale + 2.0 * sin(now * 6.0) * u_scale
	var pop: float = clampf(1.0 - (now - last_click) / .25, 0.0, 1.0) if last_click >= 0.0 else 0.0
	r += pop * 14.0 * u_scale
	for j in range(4):
		var a: float = now * 1.6 + j * PI * .5
		art.draw_arc(cursor, r, a, a + .9, 10, Color(AMBER, .9), 1.6 * u_scale, true)
	art.draw_circle(cursor, 2.2 * u_scale, Color(INK, .95))
	if holding:
		art.draw_arc(cursor, r * 2.4, 0, TAU, 40, Color(AMBER, .25), 1.0, true)

func draw_intro(now: float, u_scale: float) -> void:
	var a: float = clampf(now / .6, 0, 1) * (1.0 - smooth((now - 4.3) / .7))
	var c: Vector2 = size * Vector2(.5, .42)
	spaced_text(game.words("防线守住了", "THE LINE HELD"), c, int(64 * u_scale), Color(INK, a), clampf((now - .3) / 1.4, 0, 1), 18.0 * u_scale)
	text("THE LAST LIGHT HOLDS  ·  " + game.words("十道防线 · 全部守住", "TEN LINES · ALL HELD"), c + Vector2(0, 64 * u_scale), int(15 * u_scale), Color(AMBER, .85 * a * clampf((now - 1.4) / .6, 0, 1)))

func draw_stop(stop: int, u: float, u_scale: float) -> void:
	var k: int = chapter_of(stop)
	var info: Dictionary = stage_info(k)
	var tone: Color = accent(k)
	var c: Vector2 = threat_centre()
	# The threat flickers back into being, then the defense's last volley converges on it.
	if u < 1.6:
		draw_threat(k, c, u, u_scale)
		var come2: float = ease_out((u - .25) / .7)
		var r2: float = 150.0 * u_scale * lerpf(.55, 1.0, come2)
		spaced_text(str(info.get("boss_title", "")), c + Vector2(0, r2 + 52 * u_scale), int(18 * u_scale), Color(INK, .85 * come2), clampf((u - .3) / .6, 0, 1), 4.0 * u_scale)
	# Big chapter numeral and name: they ride in with the card.
	var card_in: float = ease_out((u - 1.8) / .55) * (1.0 - smooth((u - (STOP - FLIGHT - .3)) / .5))
	if card_in <= 0.0:
		return
	var slide: float = (1.0 - card_in) * -60.0 * u_scale
	var x0: float = 96.0 * u_scale + slide
	art.draw_string(font, Vector2(x0 - 6 * u_scale, 250 * u_scale), "%02d" % (k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(120 * u_scale), Color(INK, .14 * card_in))
	art.draw_string(font, Vector2(x0, 300 * u_scale), str(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, int(40 * u_scale), Color(INK, card_in))
	art.draw_string(font, Vector2(x0, 330 * u_scale), str(info.get("subtitle", "")) + "   ·   " + str(info.get("scale_label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * u_scale), Color(1, 1, 1, .5 * card_in))
	var stamp: String = game.words("已击败  ", "DEFEATED  ") + str(info.get("boss_title", ""))
	art.draw_string(font, Vector2(x0, 366 * u_scale), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * u_scale), Color(tone.lerp(AMBER, .5), card_in))
	art.draw_line(Vector2(x0, 380 * u_scale), Vector2(x0 + 360 * u_scale * card_in, 380 * u_scale), Color(AMBER, .5 * card_in), 1.0)
	# The record rolls up.
	var roll: float = ease_out((u - 2.0) / 1.7, 4.0)
	var entry: Dictionary = chapter_record(k)
	var rows: Array = []
	if entry.is_empty():
		rows = [[game.words("用时", "TIME"), "—"], [game.words("击毁", "DESTROYED"), "—"], [game.words("主力武器", "LEAD WEAPON"), "—"]]
	else:
		var weapon: int = int(entry.get("weapon", -1))
		var names: Array = record.get("weapons", [])
		var weapon_name: String = str(names[weapon]) if weapon >= 0 and weapon < names.size() else "—"
		rows = [[game.words("用时", "TIME"), clock_text(float(entry.get("seconds", -1.0)) * roll)],
			[game.words("击毁", "DESTROYED"), Catalog.number(float(entry.get("kills", 0)) * roll)],
			[game.words("主力武器", "LEAD WEAPON"), weapon_name + "   " + Catalog.number(float(entry.get("damage", 0.0)) * roll)],
			[game.words("巨型威胁战", "COLOSSUS FIGHT"), clock_text(float(entry.get("boss_seconds", -1.0)) * roll)]]
		if int(entry.get("retries", 0)) > 0:
			rows.append([game.words("重试", "RETRIES"), str(int(entry.get("retries", 0)))])
	var y: float = 418 * u_scale
	for i in range(rows.size()):
		var row_a: float = card_in * clampf((u - 1.95 - i * .12) / .3, 0, 1)
		art.draw_string(font, Vector2(x0, y), str(rows[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * u_scale), Color(1, 1, 1, .45 * row_a))
		art.draw_string(font, Vector2(x0 + 120 * u_scale, y), str(rows[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * u_scale), Color(INK, row_a))
		y += 34 * u_scale
	if entry.is_empty():
		art.draw_string(font, Vector2(x0, y + 6 * u_scale), game.words("这一章打在记录开始之前", "Fought before records began"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * u_scale), Color(1, 1, 1, .3 * card_in))

func draw_finale(now: float, u_scale: float) -> void:
	var a: float = clampf((now - FINALE_AT - .3) / 1.0, 0, 1) * (1.0 - smooth((now - ARCHIVE_AT + .4) / .6))
	if a <= 0.0:
		return
	var c: Vector2 = size * Vector2(.5, .36)
	spaced_text(game.words("最后的光，留给文明。", "THE LAST LIGHT, LEFT FOR CIVILISATION."), c, int(46 * u_scale), Color(INK, a), clampf((now - FINALE_AT - .3) / 1.6, 0, 1), 8.0 * u_scale)
	text(game.words("从城市的第一座发射井，一直守到宇宙之外", "From the city's first silo to beyond the universe"), c + Vector2(0, 54 * u_scale), int(16 * u_scale), Color(AMBER, .8 * a))

func archive_rect(u_scale: float, rise: float) -> Rect2:
	var w: float = 820.0 * u_scale
	var h: float = 520.0 * u_scale
	return Rect2(Vector2((size.x - w) * .5, (size.y - h) * .5 + (1.0 - rise) * 90.0 * u_scale), Vector2(w, h))

func draw_archive(age: float, u_scale: float) -> void:
	var rise: float = ease_out(age / .8)
	var box: Rect2 = archive_rect(u_scale, rise)
	# The night behind dims so the archive reads; fireworks keep going over it.
	art.draw_rect(Rect2(-position, size), Color(0, 0, 0, .45 * rise))
	art.draw_rect(box, Color(.035, .035, .04, .97 * rise))
	art.draw_rect(box, Color(1, 1, 1, .08 * rise), false, 1.0)
	var arm: float = 22.0 * u_scale
	for corner in [[box.position, Vector2(1, 1)], [Vector2(box.end.x, box.position.y), Vector2(-1, 1)], [Vector2(box.position.x, box.end.y), Vector2(1, -1)], [box.end, Vector2(-1, -1)]]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		art.draw_polyline(PackedVector2Array([p + Vector2(0, d.y * arm), p, p + Vector2(d.x * arm, 0)]), Color(AMBER, .8 * rise), 1.6 * u_scale)
	var x: float = box.position.x + 44 * u_scale
	var y: float = box.position.y + 52 * u_scale
	art.draw_string(font, Vector2(x, y), game.words("荣誉档案", "HONOR ARCHIVE") + "  ·  SKYGUARD", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * u_scale), Color(AMBER, .85 * rise))
	var title: Array = rank()
	spaced_text(game.words(str(title[0]), str(title[1])), Vector2(box.get_center().x, y + 66 * u_scale), int(44 * u_scale), Color(INK, rise), clampf((age - .3) / 1.0, 0, 1), 10.0 * u_scale)
	if game.words("zh", "en") == "zh":
		# Chinese titles carry their English line beneath.
		text(str(title[1]), Vector2(box.get_center().x, y + 96 * u_scale), int(12 * u_scale), Color(AMBER, .6 * rise))
	# Six figures roll up together.
	var roll: float = ease_out((age - .6) / 1.6, 4.0)
	var tiles: Array = [
		[game.words("总用时", "TOTAL TIME"), clock_text(float(record.get("seconds", 0.0)) * roll)],
		[game.words("总击毁", "DESTROYED"), Catalog.number(float(record.get("kills", 0)) * roll)],
		[game.words("总伤害", "TOTAL DAMAGE"), Catalog.number(float(record.get("damage", 0.0)) * roll)],
		[game.words("重试", "RETRIES"), str(int(round(float(record.get("attempts", 0)) * roll)))],
		[game.words("末日等级", "DOOM"), str(int(record.get("doom", 0)))],
		[game.words("本局余晖", "AFTERGLOW"), "+" + str(int(round(float(record.get("afterglow", 0)) * roll)))]]
	var tw: float = (box.size.x - 88 * u_scale) / 3.0
	for i in range(tiles.size()):
		var tx: float = x + (i % 3) * tw
		var ty: float = y + 150 * u_scale + (i / 3) * 78 * u_scale
		var ta: float = rise * clampf((age - .5 - i * .08) / .4, 0, 1)
		art.draw_string(font, Vector2(tx, ty), str(tiles[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * u_scale), Color(1, 1, 1, .45 * ta))
		art.draw_string(font, Vector2(tx, ty + 34 * u_scale), str(tiles[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * u_scale), Color(INK, ta))
	# Ten chapter stamps: hover one for its record.
	var sy: float = y + 324 * u_scale
	var step: float = (box.size.x - 88 * u_scale) / 10.0
	var mouse: Vector2 = get_local_mouse_position()
	var tip := ""
	for k in range(10):
		var cx: float = x + step * (k + .5)
		var sa: float = rise * clampf((age - 1.0 - k * .06) / .3, 0, 1)
		var hot: bool = mouse.distance_to(Vector2(cx, sy)) < 22 * u_scale
		var hex := PackedVector2Array()
		for j in range(6):
			hex.append(Vector2(cx, sy) + Vector2.from_angle(PI / 6.0 + j * PI / 3.0) * (18.0 if hot else 15.0) * u_scale)
		art.draw_colored_polygon(hex, Color(accent(k).lerp(Color(.08, .07, .05), .55), sa))
		hex.append(hex[0])
		art.draw_polyline(hex, Color(AMBER, (1.0 if hot else .6) * sa), 1.4, true)
		text("%02d" % (k + 1), Vector2(cx, sy + 5 * u_scale), int(12 * u_scale), Color(INK, sa))
		var entry: Dictionary = chapter_record(k)
		text(clock_text(float(entry.get("seconds", -1.0))) if not entry.is_empty() else "—", Vector2(cx, sy + 40 * u_scale), int(10 * u_scale), Color(1, 1, 1, .45 * sa))
		if hot:
			tip = "%s  ·  %s  ·  %s" % [str(stage_info(k).get("title", "")), str(stage_info(k).get("boss_title", "")), clock_text(float(entry.get("seconds", -1.0))) if not entry.is_empty() else "—"]
	if tip != "":
		text(tip, Vector2(box.get_center().x, sy - 30 * u_scale), int(13 * u_scale), Color(AMBER, rise))
	var glow_line: String = game.words("余晖已存入星图 · 末日等级 %d 已解锁", "Afterglow banked in the star chart · doom %d unlocked") % int(record.get("doom_unlocked", 0))
	text(glow_line, Vector2(box.get_center().x, box.end.y - 84 * u_scale), int(12 * u_scale), Color(1, 1, 1, .45 * rise))
	layout_buttons(box, u_scale, rise)

func open_archive() -> void:
	for pair in [[game.words("返回主菜单", "Main menu"), "menu"], [game.words("打开星图", "Star chart"), "chart"], [game.words("重播结局", "Replay ending"), "replay"]]:
		var action: String = pair[1]
		var b: Button = game.button(str(pair[0]), func(): game.ending_action(action), action == "menu")
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		buttons.append(b)

func layout_buttons(box: Rect2, u_scale: float, rise: float) -> void:
	var w: float = 220.0 * u_scale
	var gap: float = 16.0 * u_scale
	var total: float = w * buttons.size() + gap * (buttons.size() - 1)
	for i in range(buttons.size()):
		var b: Button = buttons[i]
		b.size = Vector2(w, 46 * u_scale)
		b.position = Vector2(box.get_center().x - total * .5 + i * (w + gap), box.end.y - 66 * u_scale)
		b.modulate.a = clampf((rise - .6) / .4, 0, 1)

# --- drawing: light layer ---

func draw_glow() -> void:
	var now: float = float(cinema.t)
	var u_scale: float = unit()
	if flash > 0.0:
		glow.draw_rect(Rect2(-position, size), Color(1, .96, .88, flash * flash * (.18 if reduced() else .55)))
	# The victory flash.
	if now < 1.0:
		glow.draw_rect(Rect2(Vector2.ZERO, size), Color(1, .95, .85, pow(1.0 - now, 2.0) * (.35 if reduced() else .8)))
	# Stardust, streaking with its speed.
	var warm := PackedVector2Array()
	var cool := PackedVector2Array()
	for i in range(dust_p.size()):
		var p: Vector2 = dust_p[i]
		var tail: Vector2 = dust_v[i] * .035
		if tail.length_squared() < 1.0:
			tail = Vector2(1.2, 0)
		var into: PackedVector2Array = warm if i % 3 == 0 else cool
		into.append(p)
		into.append(p - tail)
	if warm.size() > 1:
		glow.draw_multiline(warm, Color(AMBER, .55), 1.8 * u_scale)
	if cool.size() > 1:
		glow.draw_multiline(cool, Color(.85, .88, 1.0, .35), 1.4 * u_scale)
	var mouse: Vector2 = get_local_mouse_position()
	glow_at(mouse, (60.0 if holding else 34.0) * u_scale, Color(AMBER, .22 if holding else .12))
	# The converging volley just before each threat breaks.
	var stop: int = stop_of(now)
	if stop >= 0:
		var u: float = stop_time(now)
		var c: Vector2 = threat_centre()
		if u > 1.05 and u < 1.65:
			var v: float = (u - 1.05) / .55
			for j in range(7):
				var from := Vector2(size.x * (.08 + j * .14), size.y + 20)
				var head: Vector2 = from.lerp(c, ease_out(v, 2.0))
				glow.draw_line(from.lerp(head, .55), head, Color(AMBER, .7), 3.0 * u_scale, true)
				glow_at(head, 16.0 * u_scale, Color(1, .9, .7, .8))
		if u > 1.6 and u < 2.4:
			var f: float = 1.0 - (u - 1.6) / .8
			glow_at(c, (180.0 + 520.0 * (1.0 - f)) * u_scale, Color(accent(chapter_of(stop)).lerp(Color.WHITE, .4), .55 * f))
		if u < 1.6:
			glow_at(c, 160.0 * u_scale, Color(accent(chapter_of(stop)), .18 * ease_out((u - .25) / .7)))
	for m in missiles:
		var e: float = ease_out(float(m.age) / float(m.dur), 2.0)
		var head2: Vector2 = Vector2(m.from).lerp(m.to, e)
		glow.draw_line(Vector2(m.from).lerp(head2, maxf(0.0, e - .25) / maxf(e, .01)), head2, Color(m.tone, .7), 2.0 * u_scale, true)
		glow_at(head2, 12.0 * u_scale, Color(1, .95, .8, .9))
	var tinted: Dictionary = {}
	for s in sparks:
		var life: float = 1.0 - float(s.age) / float(s.life)
		var p2: Vector2 = s.p
		var seg: Vector2 = Vector2(s.v) * .04
		var key: Color = Color(s.tone)
		var level: int = int(life * 4.0)
		var bucket: int = key.to_rgba32() * 8 + level
		if not tinted.has(bucket):
			tinted[bucket] = [PackedVector2Array(), Color(key, .2 + .8 * float(level) / 4.0)]
		tinted[bucket][0].append(p2)
		tinted[bucket][0].append(p2 - seg)
	for bucket in tinted:
		var pair: Array = tinted[bucket]
		if (pair[0] as PackedVector2Array).size() > 1:
			glow.draw_multiline(pair[0], pair[1], 2.0 * u_scale)
	for r in rings:
		var age2: float = float(r.age)
		if age2 < 0.0:
			continue
		var g2: float = ease_out(age2)
		var wide: float = (6.0 if float(r.r) > 600.0 else 2.0) * u_scale * (1.0 - age2 * .6)
		glow.draw_arc(r.p, float(r.r) * u_scale * g2, 0, TAU, 96, Color(r.tone, .7 * (1.0 - age2)), wide, true)
		if float(r.r) > 600.0:
			glow.draw_arc(r.p, float(r.r) * u_scale * g2 * .96, 0, TAU, 96, Color(r.tone, .25 * (1.0 - age2)), wide * 3.0, true)

func glow_at(p: Vector2, r: float, color: Color) -> void:
	glow.draw_texture_rect(glow_tex, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, color)
