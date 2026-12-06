extends Control
# The ending is a cycle. The final colossus falls and two branes collide: the universe bursts
# out, flies apart to its widest, stops, and falls all the way back into a single point. That
# point bursts again, and the camera rides the new universe down through all ten scales -
# every chapter's own threats (their battle art) stream past, every colossus (its battle
# shader) flares up and breaks - to the city where it began, where the first meteor falls.
# Cut to black, then the Honor Archive. The player plays along the whole time: the cursor
# parts the stardust (hold to gather it), every click sends a firework up. Time is the
# Cinema's `t`; presentation only, no simulation writes. Every sound is a library recording.

const Catalog = preload("res://scripts/catalog.gd")
const ArtCanvas = preload("res://scripts/art_canvas.gd")
const Field = preload("res://scripts/battlefield.gd")
const JOURNEY = preload("res://assets/scale_journey.gdshader")
const BOSS_FX = preload("res://assets/boss_fx.gdshader")
const WARP = preload("res://assets/ending_warp.gdshader")
const BRANES := 1.2          # the two branes meet: the first bang
const TURN := 7.2            # the expansion stops at its widest
const POINT := 12.6          # everything has fallen back into one point
const BANG2 := 13.1          # and it bursts again
const JOURNEY_AT := 15.5     # the camera starts down through the scales
const STOP := 3.5            # seconds at each scale (ten of them)
const FLIGHT := 1.2          # the last part of a stop dives to the next scale
const BREAK_AT := 1.5        # into a stop, its colossus breaks
const METEOR_AT := 50.5      # the city: the first meteor falls
const CUT_AT := 55.0         # hard cut to black, just before it strikes
const ARCHIVE_AT := 57.5
const LENGTH := ARCHIVE_AT
const AMBER := Color("ffc94d")
const INK := Color("eeeeea")
const DUST := 460
const COSMOS := 1500         # matter of the universe that bursts, falls back and bursts again
const CLUSTERS := 26         # filaments of the cosmic web, and the galaxies on them
const SWARM := 14            # threats streaming past at each scale
const ARCHES: Array[String] = ["swarm", "dart", "armored", "splitter", "shielded", "mother"]

var game: Control
var cinema: Control
var record: Dictionary
var backdrop: ColorRect
var journey: ShaderMaterial
var monsters: Node2D
var swarm: Array = []        # ArtCanvas nodes for the threats streaming past
var meteor: Node2D           # the first meteor's ArtCanvas
var boss_rect: ColorRect
var boss_mat: ShaderMaterial
var art: Control
var glow: Control
var cover: Control           # the hard cut to black and its line
var warp: ColorRect
var warp_mat: ShaderMaterial
var glow_tex: GradientTexture2D
var font: Font
var buttons: Array[Button] = []
var dust_p := PackedVector2Array()
var dust_v := PackedVector2Array()
var cos_angle := PackedFloat32Array()
var cos_reach := PackedFloat32Array()
var cos_spin := PackedFloat32Array()
var cluster_angle := PackedFloat32Array()
var sparks: Array[Dictionary] = []    # firework and shatter sparks: p, v, age, life, tone, fall
var missiles: Array[Dictionary] = []  # fireworks on their way up: from, to, age, dur, tone
var rings: Array[Dictionary] = []
var struck: Dictionary = {}           # stop -> true once its colossus has broken
var sounded: Dictionary = {}          # one-shot cues already played
var auto_clock: float = 0.0
var last_click: float = -1.0
var last_t: float = 0.0
var holding: bool = false
var mouse_override := Vector2(-1, -1)  # a presentation driver points here instead of the real cursor
var cursor := Vector2(-1, -1)          # eased cursor the reticle and the dust follow
var rng := RandomNumberGenerator.new()
var shake: float = 0.0       # screen shake (decays)
var flash: float = 0.0       # white-out (decays)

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
	# The chapters' threats, drawn by their own battle art.
	monsters = Node2D.new()
	add_child(monsters)
	for i in range(SWARM):
		var c: Node2D = ArtCanvas.new()
		c.visible = false
		monsters.add_child(c)
		swarm.append(c)
	meteor = ArtCanvas.new()
	meteor.visible = false
	monsters.add_child(meteor)
	# Each colossus, painted by its battle shader.
	boss_rect = ColorRect.new()
	boss_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_mat = ShaderMaterial.new()
	boss_mat.shader = BOSS_FX
	boss_rect.material = boss_mat
	boss_rect.visible = false
	add_child(boss_rect)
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
	# Space itself bends: pulled into the point, pushed out by each bang. The bend reads the
	# ending's own picture, so the screen is copied right here (not the battlefield behind).
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	warp = ColorRect.new()
	warp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warp_mat = ShaderMaterial.new()
	warp_mat.shader = WARP
	warp.material = warp_mat
	warp.visible = false
	add_child(warp)
	warp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover = Control.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.draw.connect(draw_cover)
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
	# The cosmic web: most matter strung along filaments, the rest scattered between them.
	for i in range(CLUSTERS):
		cluster_angle.append(rng.randf() * TAU)
	for i in range(COSMOS):
		var on_web: bool = rng.randf() < .72
		var a: float = cluster_angle[i % CLUSTERS] + rng.randfn(0.0, .05) if on_web else rng.randf() * TAU
		cos_angle.append(a)
		# The first CLUSTERS grains are the galaxies: spread from near the centre to the edge.
		cos_reach.append(.16 + .74 * float(i) / CLUSTERS if i < CLUSTERS else sqrt(rng.randf_range(.004, 1.0)))
		cos_spin.append(rng.randf_range(.6, 1.6))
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

static func ease_in(x: float, p: float = 3.0) -> float:
	return pow(clampf(x, 0.0, 1.0), p)

static func smooth(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

func stop_of(time: float) -> int:
	# Which scale the camera is at (0 = chapter 10 ... 9 = chapter 1, the city), -1 outside.
	if time < JOURNEY_AT or time >= CUT_AT:
		return -1
	return mini(9, int((time - JOURNEY_AT) / STOP))

func stop_time(time: float) -> float:
	return time - JOURNEY_AT - stop_of(time) * STOP

func chapter_of(stop: int) -> int:
	return 9 - stop

func view_at(time: float) -> float:
	if time < JOURNEY_AT:
		return 9.0
	var stop: int = stop_of(time)
	if stop < 0 or stop >= 9:
		return 0.0
	var u: float = stop_time(time)
	var base: float = 9.0 - stop
	# The camera never rests: a slow push inward while a scale holds, then the dive.
	if u > STOP - FLIGHT:
		return base - .06 - .94 * smooth((u - (STOP - FLIGHT)) / FLIGHT)
	return base - .06 * smooth(u / (STOP - FLIGHT))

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
		return ["无瑕天穹", "FLAWLESS SKY"]
	if retries == 0:
		return ["防线完好", "PERFECT DEFENSE"]
	if hours < 1.0:
		return ["极速守护者", "SWIFT GUARDIAN"]
	return ["天穹守卫者", "GUARDIAN OF THE SKY"]

# --- input ---

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			holding = event.pressed
			if event.pressed:
				launch(event.position, false)
				accept_event()

func launch(to: Vector2, auto: bool) -> void:
	# A firework rises from below toward the point and bursts there.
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
		game.audio.sfx("ending_firework_up", -8.0, rng.randf_range(.95, 1.08))

func burst(at: Vector2, tone: Color, big: float) -> void:
	var n: int = int((70 if not reduced() else 26) * big)
	for i in range(n):
		var a: float = rng.randf() * TAU
		var speed: float = rng.randf_range(90, 520) * big * unit()
		sparks.append({"p": at, "v": Vector2.from_angle(a) * speed, "age": 0.0, "life": rng.randf_range(.8, 1.7), "tone": tone if rng.randf() < .75 else INK, "fall": 1.0})
	rings.append({"p": at, "age": 0.0, "r": 150.0 * big, "tone": tone})
	game.audio.sfx("ending_firework", -9.0 if big < 1.5 else -5.0, rng.randf_range(.92, 1.08))

# --- the universe ---

func cosmos_at(i: int, t: float) -> Vector2:
	# One grain of matter, from the screen centre: it flies out with the bang, slows to a stop,
	# falls back spiralling ever faster into the point, and flies out again with the second bang.
	var far: float = size.length() * .55
	var a: float = cos_angle[i]
	var reach: float = cos_reach[i]
	var r: float = 0.0
	if t < BRANES:
		return Vector2.INF
	elif t < TURN:
		var k: float = ease_out((t - BRANES) / (TURN - BRANES), 4.0)
		r = far * reach * k
		a += .35 * k
	elif t < POINT:
		var fall: float = ease_in((t - TURN) / (POINT - TURN), 2.6)
		r = far * reach * (1.0 - fall)
		a += .35 + 4.5 * fall * cos_spin[i]
	elif t < BANG2:
		r = 0.0
	else:
		var k2: float = ease_out((t - BANG2) / 3.2, 5.0)
		r = far * 1.35 * reach * k2
		a -= .25 * k2
	return Vector2.from_angle(a) * r

func cosmos_alpha(t: float) -> float:
	if t < BRANES:
		return 0.0
	if t < BANG2:
		return clampf((t - BRANES) / .15, 0.0, 1.0) * (.7 + .3 * smooth((t - TURN) / (POINT - TURN)))
	return 1.0 - smooth((t - (JOURNEY_AT - .5)) / 1.6)

func draw_cosmos(now: float, u_scale: float) -> void:
	var a: float = cosmos_alpha(now)
	if a <= 0.0:
		return
	var c: Vector2 = size * .5
	var hot := PackedVector2Array()
	var warm := PackedVector2Array()
	var cool := PackedVector2Array()
	var step: int = 2 if reduced() else 1
	for i in range(0, COSMOS, step):
		var p: Vector2 = cosmos_at(i, now)
		if p == Vector2.INF:
			continue
		var q: Vector2 = cosmos_at(i, now - .045)
		if q == Vector2.INF:
			q = Vector2.ZERO
		var tail: Vector2 = p - q
		if tail.length_squared() < 6.0:
			tail = Vector2(2.6, 0)  # a resting grain still reads as a point of light
		var into: PackedVector2Array = hot if i % 7 == 0 else (warm if i % 3 == 0 else cool)
		into.append(c + p)
		into.append(c + p - tail)
	if hot.size() > 1:
		glow.draw_multiline(hot, Color(1, .96, .88, a), 3.0 * u_scale)
	if warm.size() > 1:
		glow.draw_multiline(warm, Color(AMBER, .85 * a), 2.4 * u_scale)
	if cool.size() > 1:
		glow.draw_multiline(cool, Color(.8, .86, 1.0, .6 * a), 1.9 * u_scale)
	# While the universe is wide: galaxies kindle on the filaments, strung into the cosmic web.
	var lit: float = smooth((now - 2.4) / 1.4) * (1.0 - smooth((now - TURN - 1.5) / 2.0))
	if now > BANG2:
		lit = smooth((now - BANG2 - .8) / 1.0) * (1.0 - smooth((now - JOURNEY_AT + .2) / 1.2))
	if lit <= 0.0:
		return
	var nodes: Array[Vector2] = []
	for j in range(CLUSTERS):
		var p2: Vector2 = cosmos_at(j, now)
		nodes.append(c + p2 if p2 != Vector2.INF else Vector2.INF)
	var web := PackedVector2Array()
	for j in range(CLUSTERS):
		if nodes[j] == Vector2.INF:
			continue
		# Each galaxy reaches for its two nearest neighbours.
		var best := [-1, -1]
		var dist := [INF, INF]
		for o in range(CLUSTERS):
			if o == j or nodes[o] == Vector2.INF:
				continue
			var d: float = nodes[j].distance_squared_to(nodes[o])
			if d < dist[0]:
				dist[1] = dist[0]
				best[1] = best[0]
				dist[0] = d
				best[0] = o
			elif d < dist[1]:
				dist[1] = d
				best[1] = o
		for o in best:
			if o > j:
				web.append(nodes[j])
				web.append(nodes[o])
	if web.size() > 1:
		glow.draw_multiline(web, Color(AMBER, .16 * lit * a), 1.4 * u_scale)
	for j in range(CLUSTERS):
		if nodes[j] == Vector2.INF:
			continue
		draw_galaxy(nodes[j], (22.0 + 14.0 * float(j % 4)) * u_scale * (.6 + .4 * lit), now * (.5 + .1 * float(j % 3)) + j, Color(AMBER.lerp(INK, float(j % 3) * .35), lit * a))

func draw_galaxy(p: Vector2, r: float, turn: float, col: Color) -> void:
	# A two-armed spiral round a bright core.
	glow_at(p, r * 1.6, Color(col, .35 * col.a))
	glow_at(p, r * .35, Color(1, .96, .88, .9 * col.a))
	for arm in range(2):
		var pts := PackedVector2Array()
		for i in range(18):
			var f: float = float(i) / 17.0
			var a: float = turn + arm * PI + f * 4.2
			pts.append(p + Vector2(cos(a), sin(a) * .55) * r * (.15 + .85 * f))
		glow.draw_polyline(pts, Color(col, .55 * col.a), 1.6, true)

func draw_branes(now: float, u_scale: float) -> void:
	# Two luminous membranes sweep in from the sides and meet in the middle.
	if now >= BRANES + .25:
		return
	var k: float = ease_in(now / BRANES, 2.2)
	for side in [-1.0, 1.0]:
		var x0: float = size.x * .5 + side * size.x * .62 * (1.0 - k)
		for layer in range(4):
			var pts := PackedVector2Array()
			var y: float = -20.0
			while y <= size.y + 20.0:
				var bend: float = sin(y * .011 + now * 4.0 + layer * .7) * 26.0 * u_scale + sin(y * .027 - now * 6.0) * 10.0 * u_scale
				var bulge: float = -side * 90.0 * u_scale * k * (1.0 - pow((y - size.y * .5) / (size.y * .6), 2.0))
				pts.append(Vector2(x0 + bend + bulge + side * layer * 14.0 * u_scale, y))
				y += 14.0
			var col: Color = Color(1, .95, .85) if layer == 0 else AMBER
			glow.draw_polyline(pts, Color(col, (.9 - layer * .2) * clampf(now / .3, 0, 1)), (4.0 - layer * .7) * u_scale, true)
	if now < BRANES:
		glow_at(size * .5, (60.0 + 600.0 * k) * u_scale, Color(1, .9, .7, .25 * k))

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
	# The scales are born out of the second bang; before it, only the universe itself.
	backdrop.modulate.a = smooth((now - (JOURNEY_AT - 1.4)) / 1.6) if now < ARCHIVE_AT else 1.0
	cues(now)
	events(now)
	shake = maxf(0.0, shake - dt * 2.2)
	flash = maxf(0.0, flash - dt * 2.4)
	if now >= METEOR_AT and now < CUT_AT:
		shake = maxf(shake, .9 * ease_in((now - METEOR_AT) / (CUT_AT - METEOR_AT), 2.0))
	if not reduced():
		position = Vector2(sin(now * 83.0), cos(now * 71.0)) * 16.0 * u_scale * shake * shake
	else:
		position = Vector2.ZERO
	update_warp(now)
	update_swarm(now, u_scale)
	update_boss(now, u_scale)
	update_meteor(now, u_scale)
	# Stardust: drifts round the centre, parts before the cursor, gathers while held.
	var raw: Vector2 = get_local_mouse_position() if mouse_override.x < 0.0 else mouse_override
	cursor = raw if cursor.x < 0.0 else cursor.lerp(raw, 1.0 - exp(-22.0 * dt))
	var mouse: Vector2 = cursor
	var centre: Vector2 = size * .5
	var reach: float = 190.0 * u_scale
	var stop: int = stop_of(now)
	var flying: bool = stop >= 0 and stop < 9 and stop_time(now) > STOP - FLIGHT
	var falling: bool = now > TURN and now < POINT
	for i in range(dust_p.size()):
		var p: Vector2 = dust_p[i]
		var v: Vector2 = dust_v[i]
		var from_c: Vector2 = p - centre
		var swirl: Vector2 = from_c.orthogonal().normalized() * 18.0 * u_scale
		# Dives stream the dust out past the camera; the crunch draws it all in.
		var stream: Vector2 = from_c.normalized() * (520.0 if flying else (-420.0 if falling else 6.0)) * u_scale
		v = v.lerp(swirl + stream, 1.0 - exp(-1.4 * dt))
		var d: Vector2 = p - mouse
		var dist: float = d.length()
		if dist < reach and dist > 1.0:
			var f: float = pow(1.0 - dist / reach, 2.0)
			v += d / dist * f * (2600.0 * u_scale) * dt * (-1.6 if holding else 1.0)
		p += v * dt
		if p.x < -20.0 or p.y < -20.0 or p.x > size.x + 20.0 or p.y > size.y + 20.0 or (falling and from_c.length() < 6.0):
			p = centre + Vector2.from_angle(rng.randf() * TAU) * (rng.randf_range(.45, .6) * size.length() if falling else rng.randf_range(10.0, 160.0) * u_scale)
			v = Vector2.ZERO
		dust_p[i] = p
		dust_v[i] = v
	# Fireworks over the archive.
	if now >= ARCHIVE_AT:
		auto_clock -= dt
		if auto_clock <= 0.0:
			auto_clock = rng.randf_range(.6, 1.1)
			var side: float = -1.0 if rng.randf() < .5 else 1.0
			launch(Vector2(size.x * (.5 + side * rng.randf_range(.33, .44)), rng.randf_range(.12, .55) * size.y), true)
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
	if now >= ARCHIVE_AT and buttons.is_empty():
		open_archive()
	art.queue_redraw()
	glow.queue_redraw()
	cover.queue_redraw()

func cues(now: float) -> void:
	# Library recordings only (tools/sfx_ending.py).
	var list: Array = [[BRANES - .05, "ending_bang", -1.0], [POINT - 6.1, "ending_crunch", -3.0], [BANG2 - .02, "ending_bang2", 0.0], [METEOR_AT - .1, "ending_meteor", -2.0], [ARCHIVE_AT, "ending_firework", -6.0]]
	for s in range(9):
		list.append([JOURNEY_AT + s * STOP + STOP - FLIGHT - .3, "ending_whoosh", -6.0, "whoosh%d" % s])
	for cue in list:
		var key: String = str(cue[3]) if cue.size() > 3 else str(cue[1])
		# Cues only fire near their moment: a skip or replay never sets off a backlog.
		if now >= float(cue[0]) and now < float(cue[0]) + .5 and not sounded.has(key):
			sounded[key] = true
			game.audio.sfx(str(cue[1]), float(cue[2]), 1.0, true)
	# The score falls silent at the cut and returns under the archive.
	game.audio.forced_level = -60.0 if now >= CUT_AT and now < ARCHIVE_AT else -11.0

func events(now: float) -> void:
	# One-shot moments: the two bangs and each colossus breaking.
	var c: Vector2 = size * .5
	var u_scale: float = unit()
	if now >= BRANES and now < BRANES + .5 and not struck.has("bang"):
		struck["bang"] = true
		bang(c, 1.0)
	if now >= BANG2 and now < BANG2 + .5 and not struck.has("bang2"):
		struck["bang2"] = true
		bang(c, 1.5)
	var stop: int = stop_of(now)
	if stop >= 0 and not struck.has(stop) and stop_time(now) >= BREAK_AT and stop_time(now) < BREAK_AT + .5:
		struck[stop] = true
		var at: Vector2 = boss_centre()
		var tone: Color = accent(chapter_of(stop))
		for i in range(90 if not reduced() else 30):
			sparks.append({"p": at, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(120, 900) * u_scale, "age": 0.0, "life": rng.randf_range(.6, 1.6), "tone": tone.lerp(INK, rng.randf() * .6), "fall": 0.0})
		rings.append({"p": at, "age": 0.0, "r": 1100.0, "tone": tone})
		rings.append({"p": at, "age": -.04, "r": 700.0, "tone": AMBER})
		shake = maxf(shake, .8)
		flash = maxf(flash, .55)
		game.audio.sfx("ending_shatter", -4.0, 1.0, true)

func bang(c: Vector2, big: float) -> void:
	var u_scale: float = unit()
	flash = 1.0
	shake = 1.0
	for i in range(int((260 if not reduced() else 80) * big)):
		sparks.append({"p": c, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(200, 1700) * u_scale * big, "age": 0.0, "life": rng.randf_range(.5, 1.8), "tone": AMBER if rng.randf() < .5 else INK, "fall": 0.0})
	rings.append({"p": c, "age": 0.0, "r": 1500.0 * big, "tone": INK})
	rings.append({"p": c, "age": -.05, "r": 1000.0 * big, "tone": AMBER})
	rings.append({"p": c, "age": -.12, "r": 520.0 * big, "tone": INK})

func update_warp(now: float) -> void:
	# Space bends: the bangs push it out, the crunch pulls it in and twists it round the point.
	var pull: float = 0.0
	var twist: float = 0.0
	var chroma: float = 0.0
	var hole: float = 0.0
	var fall: float = smooth((now - (TURN + .8)) / (POINT - TURN - .8))
	if now > TURN and now < POINT + .1:
		pull = .55 * fall
		twist = 2.2 * fall * fall
		chroma = fall
		hole = .9 * fall
	for at in [BRANES, BANG2]:
		var since: float = now - at
		if since >= 0.0 and since < 1.2:
			pull -= .35 * (1.0 - ease_out(since / 1.2)) * (1.4 if at == BANG2 else 1.0)
			chroma += 1.2 * (1.0 - since / 1.2)
	if reduced():
		pull *= .35
		twist *= .35
		chroma = 0.0
	var on: bool = absf(pull) > .002 or chroma > .01 or hole > .01
	warp.visible = on
	if on:
		warp_mat.set_shader_parameter("pull", pull)
		warp_mat.set_shader_parameter("twist", twist)
		warp_mat.set_shader_parameter("chroma", chroma)
		warp_mat.set_shader_parameter("hole", hole)
		warp_mat.set_shader_parameter("aspect", Vector2(size.x / maxf(1.0, size.y), 1.0))

func update_swarm(now: float, u_scale: float) -> void:
	# The chapter's own threats stream out of the depth and past the camera.
	var stop: int = stop_of(now)
	var k: int = chapter_of(stop) if stop >= 0 else -1
	var c: Vector2 = size * .5
	for j in range(SWARM):
		var canvas: Node2D = swarm[j]
		if k < 0:
			canvas.visible = false
			continue
		var born: float = .1 + j * (STOP - .6) / SWARM
		var age: float = stop_time(now) - born
		if age < 0.0 or age > 2.6:
			canvas.visible = false
			continue
		var a: float = j * 2.399 + k * .7
		var r: float = 30.0 * u_scale * exp(1.55 * age)
		var p: Vector2 = c + Vector2(cos(a) * 1.25, sin(a) * .85) * r
		if p.x < -120.0 or p.y < -120.0 or p.x > size.x + 120.0 or p.y > size.y + 120.0:
			canvas.visible = false
			continue
		var key: String = "%d_%s" % [k, ARCHES[j % ARCHES.size()]]
		canvas.key = key
		canvas.e = {"id": j, "seed": 300 + j * 17 + k * 101, "hp": 1.0, "unit_hp": 1.0, "members": 1, "initial_members": 1, "elite": j % 6 == 2, "age": age, "lifetime": 3.0, "arch": ARCHES[j % ARCHES.size()], "launched": 0, "launch_t": 3.0, "boss": false, "dead": false, "radius": 14.0, "reserved": 0.0, "pos": p, "start": c, "end": p}
		canvas.position = p
		canvas.size = (6.0 + 34.0 * age * age) * u_scale
		canvas.heading = a
		canvas.spin = now * (1.0 + float(j % 3) * .4) + j
		canvas.alpha = clampf(age / .25, 0.0, 1.0)
		canvas.flash = 0.0
		canvas.open = 0.0
		canvas.clock = now
		canvas.visible = true
		canvas.queue_redraw()

func boss_centre() -> Vector2:
	return size * Vector2(.62, .44)

func update_boss(now: float, u_scale: float) -> void:
	# Each colossus flares up in its battle shader, takes the converging volley and breaks.
	var stop: int = stop_of(now)
	if stop < 0 or reduced():
		boss_rect.visible = false
		return
	var k: int = chapter_of(stop)
	var u: float = stop_time(now)
	if u > BREAK_AT + 1.6:
		boss_rect.visible = false
		return
	var kind: String = str(stage_info(k).get("boss_kind", "star"))
	var dying: float = maxf(0.0, u - BREAK_AT)
	var body: float = float(Field.BOSS_FX_BODY.get(kind, .3)) / (2.4 if dying > 0.0 else 1.0)
	var radius: float = 120.0 * u_scale * lerpf(.4, 1.0, ease_out(u / .45))
	var side: float = radius * (1.15 if kind == "star" else 1.0) / body
	boss_rect.visible = true
	boss_rect.position = boss_centre() - Vector2.ONE * side * .5
	boss_rect.size = Vector2.ONE * side
	boss_mat.set_shader_parameter("kind", int(Field.BOSS_FX_KIND.get(kind, 2)))
	boss_mat.set_shader_parameter("time", now)
	boss_mat.set_shader_parameter("body", body)
	var hits: float = smooth((u - 1.0) / .5)
	boss_mat.set_shader_parameter("flash", hits * (.5 + .5 * sin(now * 40.0)) if dying <= 0.0 else 0.0)
	boss_mat.set_shader_parameter("hit_age", fposmod(u * 3.0, 1.0) if hits > 0.0 else 9.0)
	boss_mat.set_shader_parameter("enrage", 1.0 if u > .9 else 0.0)
	boss_mat.set_shader_parameter("spin", now * (.55 if kind == "cigar" else .9))
	boss_mat.set_shader_parameter("heading", PI * .5)
	boss_mat.set_shader_parameter("aim", PI * .5)
	boss_mat.set_shader_parameter("hurt", hits)
	boss_mat.set_shader_parameter("dying", dying)
	boss_mat.set_shader_parameter("doppler", 0.0)
	boss_mat.set_shader_parameter("approach", 0.0)
	boss_mat.set_shader_parameter("strength", clampf(u / .25, 0.0, 1.0))

func meteor_point(now: float) -> Vector2:
	var k: float = ease_in((now - METEOR_AT) / (CUT_AT - METEOR_AT), 2.2)
	return Vector2(size.x * .86, -60.0).lerp(Vector2(size.x * .47, size.y * .8), k)

func update_meteor(now: float, u_scale: float) -> void:
	# The first meteor of the first chapter, falling on the city: the cycle closes.
	if now < METEOR_AT or now >= CUT_AT:
		meteor.visible = false
		return
	var k: float = (now - METEOR_AT) / (CUT_AT - METEOR_AT)
	var p: Vector2 = meteor_point(now)
	var heading: float = (meteor_point(now + .05) - p).angle()
	meteor.key = "0_armored"
	meteor.e = {"id": 999, "seed": 1987, "hp": 1.0, "unit_hp": 1.0, "members": 1, "initial_members": 1, "elite": false, "age": k, "lifetime": 1.0, "arch": "armored", "boss": false, "dead": false, "radius": 20.0, "reserved": 0.0, "pos": p, "start": p, "end": p}
	meteor.position = p
	meteor.size = (10.0 + 70.0 * ease_in(k, 1.8)) * u_scale
	meteor.heading = heading
	meteor.spin = now * .6
	meteor.alpha = 1.0
	meteor.flash = .3 * k
	meteor.open = 0.0
	meteor.clock = now
	meteor.visible = true
	meteor.queue_redraw()

# --- drawing: solid layer ---

func draw_art() -> void:
	var now: float = float(cinema.t)
	var u_scale: float = unit()
	var cine: float = 1.0 - smooth((now - ARCHIVE_AT) / .8)
	# Before the scales exist there is only black and the universe.
	if now < JOURNEY_AT:
		art.draw_rect(Rect2(-position - Vector2.ONE * 40.0, size + Vector2.ONE * 80.0), Color(0, 0, 0, 1.0 - backdrop.modulate.a))
	var stop: int = stop_of(now)
	if stop >= 0:
		draw_stop(stop, stop_time(now), u_scale)
	if now < 3.2:
		draw_title(now, u_scale)
	# Letterbox and the journey's progress run under the film; they lift for the archive.
	var bar: float = 54.0 * u_scale * cine
	if bar > .5:
		art.draw_rect(Rect2(0, 0, size.x, bar), Color(0, 0, 0, .94))
		art.draw_rect(Rect2(0, size.y - bar, size.x, bar), Color(0, 0, 0, .94))
		var y: float = size.y - bar * .5
		art.draw_line(Vector2(40, y), Vector2(size.x - 40, y), Color(1, 1, 1, .1 * cine), 1.0)
		art.draw_line(Vector2(40, y), Vector2(40 + (size.x - 80) * clampf(now / LENGTH, 0, 1), y), Color(AMBER, .6 * cine), 1.0)
		for s in range(10):
			var x: float = 40 + (size.x - 80) * (JOURNEY_AT + s * STOP + BREAK_AT) / LENGTH
			var lit: bool = struck.has(s)
			art.draw_circle(Vector2(x, y), (3.0 if lit else 2.0) * u_scale, Color(AMBER if lit else INK, .9 if lit else .3))
	if now < ARCHIVE_AT and now > JOURNEY_AT + .5:
		var hint_a: float = clampf((now - JOURNEY_AT - .5) / .6, 0, 1) * (1.0 - smooth((now - JOURNEY_AT - 9.0) / 1.0))
		if hint_a > 0.0:
			text(game.words("移动光标驱散星尘 · 长按聚集星光 · 单击释放礼花", "Move to part the stardust · hold to gather · click to launch fireworks"), Vector2(size.x * .5, size.y - 54.0 * u_scale - 18.0 * u_scale), int(13 * u_scale), Color(INK, .55 * hint_a))
	if now >= ARCHIVE_AT:
		draw_archive(now - ARCHIVE_AT, u_scale)
	draw_reticle(u_scale)

func text(value: String, centre: Vector2, px: int, col: Color, on: CanvasItem = null) -> void:
	var w: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	(on if on != null else art).draw_string(font, Vector2(centre.x - w * .5, centre.y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

func spaced_text(value: String, centre: Vector2, px: int, col: Color, reveal: float, spacing: float, on: CanvasItem = null) -> void:
	# Letters arrive one by one, rising into place.
	var target: CanvasItem = on if on != null else art
	var widths: Array[float] = []
	var total: float = 0.0
	for ch in value:
		var w: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		widths.append(w)
		total += w + spacing
	var x: float = centre.x - total * .5
	for i in range(value.length()):
		var a: float = clampf(reveal * (value.length() + 1.0) - i, 0.0, 1.0)
		if a > 0.0:
			target.draw_string(font, Vector2(x, centre.y + (1.0 - ease_out(a)) * 26.0), value[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, col.a * a))
		x += widths[i] + spacing

func draw_title(now: float, u_scale: float) -> void:
	# Over the colliding branes: the line held.
	var a: float = clampf(now / .4, 0, 1) * (1.0 - smooth((now - 2.4) / .8))
	spaced_text(game.words("防御成功 · 防线坚守至最后一刻", "THE LINE HELD"), size * Vector2(.5, .3), int(56 * u_scale), Color(INK, a), clampf(now / 1.0, 0, 1), 16.0 * u_scale)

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

func draw_stop(stop: int, u: float, u_scale: float) -> void:
	# One line per scale: its number, its name, one figure from this campaign's record.
	var k: int = chapter_of(stop)
	var info: Dictionary = stage_info(k)
	var a: float = ease_out((u - .35) / .4) * (1.0 - smooth((u - (STOP - .55)) / .45 if k > 0 else 0.0))
	if a <= 0.0:
		return
	var x0: float = 96.0 * u_scale + (1.0 - a) * -40.0 * u_scale
	var y0: float = size.y - 150.0 * u_scale
	art.draw_string(font, Vector2(x0 - 4 * u_scale, y0 - 38 * u_scale), "%02d" % (k + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(84 * u_scale), Color(INK, .13 * a))
	art.draw_string(font, Vector2(x0, y0), str(info.get("title", "")) + "   ·   " + str(info.get("boss_title", "")).split(" · ")[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * u_scale), Color(INK, a))
	var entry: Dictionary = chapter_record(k)
	var figure: String = game.words("目标击毁  ", "DESTROYED  ") + (Catalog.number(float(entry.get("kills", 0)) * ease_out((u - .4) / 1.2)) if not entry.is_empty() else "—")
	art.draw_string(font, Vector2(x0, y0 + 30 * u_scale), figure, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * u_scale), Color(accent(k).lerp(AMBER, .5), a))
	art.draw_line(Vector2(x0, y0 + 42 * u_scale), Vector2(x0 + 300 * u_scale * a, y0 + 42 * u_scale), Color(AMBER, .45 * a), 1.0)

func draw_cover() -> void:
	# The cut to black just before the meteor strikes, and the cycle's line.
	var now: float = float(cinema.t)
	if now < CUT_AT or now >= ARCHIVE_AT + .9:
		return
	var u_scale: float = unit()
	var lift: float = 1.0 - smooth((now - ARCHIVE_AT) / .9)
	cover.draw_rect(Rect2(-position - Vector2.ONE * 40.0, size + Vector2.ONE * 80.0), Color(0, 0, 0, lift))
	var a: float = clampf((now - CUT_AT - .5) / .5, 0, 1) * (1.0 - smooth((now - ARCHIVE_AT + .5) / .5))
	if a > 0.0:
		spaced_text(game.words("轮回 · 最后的光，再次亮起", "AND AGAIN · THE LAST LIGHT"), size * Vector2(.5, .5), int(40 * u_scale), Color(INK, a), clampf((now - CUT_AT - .5) / 1.2, 0, 1), 10.0 * u_scale, cover)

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
	art.draw_string(font, Vector2(x, y), game.words("荣誉记录", "HONOR ARCHIVE") + "  ·  SKYGUARD", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * u_scale), Color(AMBER, .85 * rise))
	var title: Array = rank()
	spaced_text(game.words(str(title[0]), str(title[1])), Vector2(box.get_center().x, y + 66 * u_scale), int(44 * u_scale), Color(INK, rise), clampf((age - .3) / 1.0, 0, 1), 10.0 * u_scale)
	if game.words("zh", "en") == "zh":
		# Chinese titles carry their English line beneath.
		text(str(title[1]), Vector2(box.get_center().x, y + 96 * u_scale), int(12 * u_scale), Color(AMBER, .6 * rise))
	# Six figures roll up together.
	var roll: float = ease_out((age - .6) / 1.6, 4.0)
	var tiles: Array = [
		[game.words("战斗总时长", "TOTAL TIME"), clock_text(float(record.get("seconds", 0.0)) * roll)],
		[game.words("累计击毁", "DESTROYED"), Catalog.number(float(record.get("kills", 0)) * roll)],
		[game.words("累计伤害", "TOTAL DAMAGE"), Catalog.number(float(record.get("damage", 0.0)) * roll)],
		[game.words("重新挑战", "RETRIES"), str(int(round(float(record.get("attempts", 0)) * roll)))],
		[game.words("末日等级", "DOOM"), str(int(record.get("doom", 0)))],
		[game.words("本局获得余晖", "AFTERGLOW"), "+" + str(int(round(float(record.get("afterglow", 0)) * roll)))]]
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
	var mouse: Vector2 = cursor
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
	var glow_line: String = game.words("余晖已结算至星图 · 解锁末日难度 Lv.%d", "Afterglow banked in the star chart · doom %d unlocked") % int(record.get("doom_unlocked", 0))
	text(glow_line, Vector2(box.get_center().x, box.end.y - 84 * u_scale), int(12 * u_scale), Color(1, 1, 1, .45 * rise))
	layout_buttons(box, u_scale, rise)

func open_archive() -> void:
	for pair in [[game.words("开启下一轮", "Start next run"), "next"], [game.words("进入星图", "Star chart"), "chart"], [game.words("返回主菜单", "Main menu"), "menu"], [game.words("重温结局", "Replay ending"), "replay"]]:
		var action: String = pair[1]
		var b: Button = game.button(str(pair[0]), func(): game.ending_action(action), action == "menu")
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
		buttons.append(b)

func layout_buttons(box: Rect2, u_scale: float, rise: float) -> void:
	var gap: float = 16.0 * u_scale
	var w: float = minf(220.0 * u_scale, (box.size.x - 48.0 * u_scale - gap * (buttons.size() - 1)) / maxf(1, buttons.size()))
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
	draw_branes(now, u_scale)
	draw_cosmos(now, u_scale)
	# The point: everything that was, in one spark.
	if now > POINT - .6 and now < BANG2 + .2:
		var k: float = smooth((now - (POINT - .6)) / .6)
		var beat: float = .75 + .25 * sin(now * 38.0)
		glow_at(size * .5, (8.0 + 30.0 * k * beat) * u_scale, Color(1, .97, .9, .9 * k))
	if flash > 0.0:
		glow.draw_rect(Rect2(-position - Vector2.ONE * 40.0, size + Vector2.ONE * 80.0), Color(1, .96, .88, flash * flash * (.18 if reduced() else .75)))
	# Stardust, streaking with its speed.
	var warm := PackedVector2Array()
	var cool := PackedVector2Array()
	var dust_a: float = 1.0 if now >= JOURNEY_AT - 1.0 else .45
	for i in range(dust_p.size()):
		var p: Vector2 = dust_p[i]
		var tail: Vector2 = dust_v[i] * .035
		if tail.length_squared() < 1.0:
			tail = Vector2(1.2, 0)
		var into: PackedVector2Array = warm if i % 3 == 0 else cool
		into.append(p)
		into.append(p - tail)
	if warm.size() > 1:
		glow.draw_multiline(warm, Color(AMBER, .55 * dust_a), 1.8 * u_scale)
	if cool.size() > 1:
		glow.draw_multiline(cool, Color(.85, .88, 1.0, .35 * dust_a), 1.4 * u_scale)
	glow_at(cursor, (60.0 if holding else 34.0) * u_scale, Color(AMBER, .22 if holding else .12))
	# The converging volley just before each colossus breaks.
	var stop: int = stop_of(now)
	if stop >= 0:
		var u: float = stop_time(now)
		var c: Vector2 = boss_centre()
		if u > BREAK_AT - .55 and u < BREAK_AT + .05:
			var v: float = (u - (BREAK_AT - .55)) / .6
			for j in range(9):
				var from := Vector2(size.x * (.06 + j * .11), size.y + 20)
				var head: Vector2 = from.lerp(c, ease_out(v, 2.0))
				glow.draw_line(from.lerp(head, .55), head, Color(AMBER, .75), 3.0 * u_scale, true)
				glow_at(head, 16.0 * u_scale, Color(1, .9, .7, .8))
		if u > BREAK_AT and u < BREAK_AT + .9:
			var f: float = 1.0 - (u - BREAK_AT) / .9
			glow_at(c, (200.0 + 600.0 * (1.0 - f)) * u_scale, Color(accent(chapter_of(stop)).lerp(Color.WHITE, .4), .55 * f))
	# The meteor's burning trail.
	if now >= METEOR_AT and now < CUT_AT:
		var k2: float = (now - METEOR_AT) / (CUT_AT - METEOR_AT)
		var head2: Vector2 = meteor_point(now)
		for j in range(14):
			var back: Vector2 = meteor_point(maxf(METEOR_AT, now - .06 * (j + 1)))
			var front: Vector2 = meteor_point(maxf(METEOR_AT, now - .06 * j))
			glow.draw_line(front, back, Color(AMBER.lerp(Color(1, .5, .2), float(j) / 14.0), .8 * (1.0 - float(j) / 14.0)), (18.0 - j) * u_scale * (.4 + k2), true)
		glow_at(head2, (40.0 + 160.0 * k2) * u_scale, Color(1, .85, .6, .5 + .4 * k2))
	for m in missiles:
		var e: float = ease_out(float(m.age) / float(m.dur), 2.0)
		var head3: Vector2 = Vector2(m.from).lerp(m.to, e)
		glow.draw_line(Vector2(m.from).lerp(head3, maxf(0.0, e - .25) / maxf(e, .01)), head3, Color(m.tone, .7), 2.0 * u_scale, true)
		glow_at(head3, 12.0 * u_scale, Color(1, .95, .8, .9))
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
