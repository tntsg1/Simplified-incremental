extends RefCounted
# Build visuals: what fire, ice and current look like on threats, the strikes they throw,
# and the six reactions. Thin bright geometry on the battlefield, coloured bloom on the
# additive glow layer, and a small particle pool (embers, ice shards, sparks, steam).
const GlowTexture = preload("res://assets/glow.svg")
const FIRE := Color(1.0, 0.42, 0.10)
const FIRE_HOT := Color(1.0, 0.84, 0.42)
const ICE := Color(0.36, 0.80, 1.0)
const ICE_HOT := Color(0.86, 0.97, 1.0)
const VOLT := Color(0.62, 0.50, 1.0)
const VOLT_HOT := Color(0.92, 0.90, 1.0)
const PLASMA := Color(1.0, 0.30, 0.80)
const GOLD := Color(1.0, 0.79, 0.30)
const MAX_PARTICLES := 450
const HALO_BUDGET := 90
const HALO_MAX := 34.0
const REACTION_COLOR := {"vaporize": GOLD, "overload": PLASMA, "superconduct": ICE, "flashfire": FIRE, "fracture": ICE, "pulse": VOLT}
const EVENT_LIFE := {"zap": .26, "bolt": .55, "spread": .4, "shatter": .6, "freeze": .45, "cull": .45, "slug": .2}

var field: Node2D
var particles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func _init(owner_field: Node2D) -> void:
	field = owner_field
	rng.seed = 5427621

func life_of(kind: String) -> float:
	return .95 if kind.begins_with("react_") else float(EVENT_LIFE.get(kind, .3))

# --- particles ---

func emit(kind: String, at: Vector2, count: int, speed: Vector2, color: Color, size: float, life: Vector2, up: float = 0.0) -> void:
	var level: int = int(field.perf_level)
	if bool(field.reduced_effects) or level == 1:
		count = (count + 1) / 2
	elif level >= 2:
		count = mini(count, 2)
	for i in range(count):
		if particles.size() >= MAX_PARTICLES:
			return
		var dir: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		particles.append({"kind": kind, "p": at + dir * rng.randf_range(0.0, 4.0), "v": dir * rng.randf_range(speed.x, speed.y) + Vector2(0, -up), "age": 0.0, "life": rng.randf_range(life.x, life.y), "size": size * rng.randf_range(.7, 1.3), "c": color, "spin": rng.randf_range(-6.0, 6.0), "rot": rng.randf() * TAU})

func on_event(kind: String, origin: Vector2, destination: Vector2) -> void:
	match kind:
		"zap":
			emit("spark", destination, 5, Vector2(60, 200), VOLT_HOT, 3.0, Vector2(.15, .35))
		"bolt":
			emit("spark", destination, 16, Vector2(90, 320), VOLT_HOT, 3.5, Vector2(.2, .5))
			emit("spark", destination, 8, Vector2(40, 140), VOLT, 6.0, Vector2(.25, .5))
		"spread":
			for i in range(5):
				emit("ember", origin.lerp(destination, i / 4.0), 1, Vector2(10, 40), FIRE_HOT, 3.0, Vector2(.4, .8), 30.0)
		"shatter":
			emit("shard", origin, 12, Vector2(120, 300), ICE_HOT, 5.0, Vector2(.4, .75))
			emit("spark", origin, 6, Vector2(40, 120), ICE, 5.0, Vector2(.2, .45))
		"freeze":
			emit("glint", origin, 5, Vector2(10, 40), ICE_HOT, 4.0, Vector2(.3, .6))
		"cull":
			emit("spark", origin, 9, Vector2(80, 240), GOLD, 3.0, Vector2(.18, .4))
		"slug":
			# Sparks thrown forward along the slug's line.
			for i in range(5):
				if particles.size() >= MAX_PARTICLES:
					break
				var spray: Vector2 = Vector2(destination).rotated(rng.randf_range(-.6, .6)) * rng.randf_range(120.0, 320.0)
				particles.append({"kind": "spark", "p": origin, "v": spray, "age": 0.0, "life": rng.randf_range(.15, .3), "size": 2.6, "c": GOLD.lerp(Color.WHITE, .4), "spin": 0.0, "rot": 0.0})
		"react_vaporize":
			emit("steam", origin, 14, Vector2(20, 70), Color(1, .95, .85), 12.0, Vector2(.6, 1.1), 50.0)
			emit("spark", origin, 12, Vector2(120, 340), GOLD, 3.5, Vector2(.25, .55))
		"react_overload":
			emit("spark", origin, 22, Vector2(160, 420), PLASMA, 3.5, Vector2(.25, .6))
			emit("spark", origin, 8, Vector2(40, 120), VOLT_HOT, 6.0, Vector2(.2, .4))
		"react_superconduct":
			emit("shard", origin, 10, Vector2(50, 150), ICE_HOT, 4.0, Vector2(.5, .9))
			emit("spark", origin, 10, Vector2(60, 180), VOLT, 3.0, Vector2(.3, .6))
		"react_flashfire":
			emit("ember", origin, 14, Vector2(80, 220), FIRE_HOT, 3.5, Vector2(.4, .8), 40.0)
		"react_fracture":
			emit("shard", origin, 12, Vector2(140, 320), ICE_HOT, 5.0, Vector2(.4, .7))
		"react_pulse":
			for i in range(14):
				if particles.size() >= MAX_PARTICLES:
					break
				var dir: Vector2 = Vector2.from_angle(TAU * i / 14.0)
				particles.append({"kind": "spark", "p": origin, "v": dir * 260.0, "age": 0.0, "life": .4, "size": 3.0, "c": VOLT_HOT, "spin": 0.0, "rot": 0.0})

func advance(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var q: Dictionary = particles[i]
		q.age = float(q.age) + delta
		if float(q.age) >= float(q.life):
			particles.remove_at(i)
			continue
		var drag: float = {"steam": 1.6, "ember": 1.2, "shard": 2.2, "glint": 3.0}.get(str(q.kind), 3.2)
		q.v = Vector2(q.v) * exp(-delta * drag)
		if str(q.kind) == "ember":
			q.v = Vector2(q.v) + Vector2(0, -60.0 * delta)
		elif str(q.kind) == "shard":
			q.v = Vector2(q.v) + Vector2(0, 40.0 * delta)
		q.p = Vector2(q.p) + Vector2(q.v) * delta
		q.rot = float(q.rot) + float(q.spin) * delta
	# Living statuses shed a little: embers off fire, glints off ice, sparks off charge.
	if field.sim == null or bool(field.reduced_effects) or int(field.perf_level) >= 1:
		return
	var crowded: bool = field.sim.enemies.size() > 120
	for e in field.sim.enemies:
		if bool(e.dead):
			continue
		if e.has("burn_t") and rng.randf() < delta * (1.5 + 1.0 * int(e.get("burn_s", 1))):
			emit("ember", Vector2(e.pos) + Vector2(rng.randf_range(-1, 1) * float(e.radius), 0), 1, Vector2(5, 30), FIRE_HOT if rng.randf() < .4 else FIRE, 3.0, Vector2(.5, .9), 45.0)
		if float(e.get("frozen_t", 0.0)) > 0.0 and crowded == false and rng.randf() < delta * 2.0:
			emit("glint", Vector2(e.pos) + Vector2.from_angle(rng.randf() * TAU) * float(e.radius) * 1.3, 1, Vector2(0, 8), ICE_HOT, 4.0, Vector2(.25, .45))
		if float(e.get("volt_t", 0.0)) > 0.0 and rng.randf() < delta * 3.0:
			emit("spark", Vector2(e.pos), 1, Vector2(60, 150), VOLT_HOT, 2.5, Vector2(.12, .25))

# --- battlefield geometry ---

func jag(a: Vector2, b: Vector2, seed_value: int, steps: int, wobble: float) -> PackedVector2Array:
	var points := PackedVector2Array([a])
	var normal: Vector2 = (b - a).orthogonal().normalized()
	var flick: float = floor(float(field.clock) * 28.0)
	for j in range(1, steps):
		var k: float = float(j) / steps
		points.append(a.lerp(b, k) + normal * sin(seed_value * 1.7 + j * 2.9 + flick * 1.3) * wobble * sin(k * PI))
	points.append(b)
	return points

func draw_marks(e: Dictionary, p: Vector2, radius: float) -> void:
	# Drawn inside the enemy batch, so only stroke/ring/shape (which batch) are used.
	var clock: float = float(field.clock)
	var seed_value: float = float(e.seed)
	# Level of detail: a packed field keeps the colour cues and drops the fine work.
	var busy: bool = field.sim.enemies.size() > 140 or int(field.perf_level) >= 1
	if e.has("burn_t"):
		var stacks: int = int(e.get("burn_s", 1))
		var tongues: int = 2 if busy else 3 + stacks
		for j in range(tongues):
			var a: float = PI * (0.15 + 0.7 * float(j) / maxf(1, tongues - 1)) + sin(clock * 3.0 + seed_value) * .15
			var base: Vector2 = p + Vector2(cos(a), sin(a) * .45) * radius * .9
			var lick: float = (.55 + .45 * sin(clock * 13.0 + j * 2.3 + seed_value)) * (6.0 + radius * (.6 + .12 * stacks))
			var sway: float = sin(clock * 8.0 + j * 1.7) * 3.0
			var tip: Vector2 = base + Vector2(sway, -lick)
			field.stroke(base, tip, Color(FIRE, .95), 2.4)
			field.stroke(base, base.lerp(tip, .55) + Vector2(sway * .3, 0), Color(FIRE_HOT, .95), 1.1)
		field.ring(p, radius * 1.12, Color(FIRE, .55 + .2 * sin(clock * 9.0 + seed_value)), 1.4)
	if float(e.get("frozen_t", 0.0)) > 0.0:
		var spin: float = .26 + sin(seed_value) * .2
		field.shape(p, radius * 1.55, 6, spin, Color(ICE, .12), Color(ICE_HOT, .9), 1.6)
		for j in range(0, 0 if busy else 6, 2):
			var corner: Vector2 = p + Vector2.from_angle(spin + j * TAU / 6) * radius * 1.55
			field.stroke(p, corner, Color(ICE, .55), 1.0)
		var glint: float = fposmod(clock * .8 + seed_value, 1.0)
		if glint < .2:
			var at: Vector2 = p + Vector2.from_angle(spin + int(seed_value) % 6 * TAU / 6) * radius * 1.55
			var g: float = sin(glint / .2 * PI) * 6.0
			field.stroke(at - Vector2(g, 0), at + Vector2(g, 0), Color(ICE_HOT, 1), 1.2)
			field.stroke(at - Vector2(0, g), at + Vector2(0, g), Color(ICE_HOT, 1), 1.2)
	elif float(e.get("chill", 0.0)) > 0.0:
		var chill: int = int(minf(5.0, float(e.chill)))
		for j in range(chill):
			var a2: float = clock * .6 + j * TAU / 5 + seed_value
			var tip2: Vector2 = p + Vector2.from_angle(a2) * radius * 1.45
			var back: Vector2 = p + Vector2.from_angle(a2) * radius * 1.15
			field.stroke(back, tip2, Color(ICE_HOT, .9), 1.3)
			field.stroke(tip2, tip2 + Vector2.from_angle(a2 + 2.4) * 4.0, Color(ICE, .9), 1.1)
			field.stroke(tip2, tip2 + Vector2.from_angle(a2 - 2.4) * 4.0, Color(ICE, .9), 1.1)
		field.ring(p, radius * 1.3, Color(ICE, .25 + .1 * chill), 1.0)
	if float(e.get("volt_t", 0.0)) > 0.0 or float(e.get("shock_t", 0.0)) > 0.0:
		if sin(clock * 47.0 + seed_value * 3.0) > -.3:
			for j in range(1 if busy else 2):
				var a3: float = clock * 6.0 + j * PI + seed_value
				var from: Vector2 = p + Vector2.from_angle(a3) * radius * 1.1
				var to: Vector2 = p + Vector2.from_angle(a3 + .9) * radius * 1.25
				var pts: PackedVector2Array = jag(from, to, int(seed_value) + j, 4, 3.0)
				for k in range(pts.size() - 1):
					field.stroke(pts[k], pts[k + 1], Color(VOLT_HOT, .95), 1.3)
	if float(e.get("brittle_t", 0.0)) > 0.0:
		for j in range(3):
			var a4: float = seed_value + j * PI / 3
			var d: Vector2 = Vector2.from_angle(a4) * radius * 1.2
			field.stroke(p - d, p + d, Color(ICE_HOT, .5), 1.0)

func draw_event(fx: Dictionary, t: float, fade: float) -> void:
	# Strikes and reactions on the battlefield layer.
	var p: Vector2 = fx.pos
	var to: Vector2 = fx.end
	var seed_value: int = int(fx.seed)
	var kind: String = str(fx.kind).substr(3)
	var grow: float = 1.0 - pow(1.0 - t, 3)
	match kind:
		"zap", "bolt":
			var bolt: bool = kind == "bolt"
			var pts: PackedVector2Array = jag(p, to, seed_value, 10 if bolt else 7, 18.0 if bolt else 9.0)
			field.draw_polyline(pts, Color(VOLT_HOT, fade), 2.6 if bolt else 1.8, false)
			# Side twigs off the main channel (bolts only; arcs are many and quick).
			for j in ([2, 5] if bolt else []):
				if j < pts.size() - 1:
					var twig: PackedVector2Array = jag(pts[j], pts[j] + (pts[j + 1] - pts[j]).rotated(.9 if j == 2 else -.9) * 1.6, seed_value + j, 3, 4.0)
					field.draw_polyline(twig, Color(VOLT, fade * .8), 1.1, true)
			field.ring(to, (5.0 if bolt else 3.0) + grow * (34.0 if bolt else 12.0), Color(VOLT_HOT, fade), 2.0 if bolt else 1.2)
		"spread":
			var head: Vector2 = p.lerp(to, minf(1.0, t * 1.8))
			field.draw_line(p.lerp(to, maxf(0.0, t * 1.8 - .4)), head, Color(FIRE, fade), 3.0, true)
			field.draw_circle(head, 3.5, Color(FIRE_HOT, fade))
		"shatter":
			for j in range(8):
				var a: float = j * TAU / 8 + seed_value
				var reach: float = 6.0 + grow * 46.0
				var tip: Vector2 = p + Vector2.from_angle(a) * reach
				var side: Vector2 = Vector2.from_angle(a + PI * .5) * 3.0 * (1.0 - t)
				field.draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * reach * .35 + side, tip, p + Vector2.from_angle(a) * reach * .35 - side]), Color(ICE_HOT, fade))
		"freeze":
			var snap: float = lerpf(1.8, 1.0, minf(1.0, t * 3.0))
			var pts2 := PackedVector2Array()
			for j in range(7):
				pts2.append(p + Vector2.from_angle(.26 + j * TAU / 6) * 16.0 * snap)
			field.draw_polyline(pts2, Color(ICE_HOT, fade), 2.0, true)
		"slug":
			# A hard white hit where the slug punches through.
			field.ring(p, 3.0 + grow * 14.0, Color(1, 1, 1, fade), 1.6)
		"cull":
			var dir: Vector2 = Vector2.from_angle(-.8 + float(seed_value % 7) * .05)
			var span: float = 26.0 + grow * 10.0
			var n: Vector2 = dir.orthogonal() * 3.0 * (1.0 - t)
			field.draw_colored_polygon(PackedVector2Array([p - dir * span, p + n, p + dir * span, p - n]), Color(GOLD, fade))
			field.draw_line(p - dir * span * 1.1, p + dir * span * 1.1, Color(1, 1, 1, fade * .9), 1.0, true)
		_:
			if kind.begins_with("react_"):
				draw_reaction(kind.substr(6), p, t, fade, grow, seed_value)

func draw_reaction(id: String, p: Vector2, t: float, fade: float, grow: float, seed_value: int) -> void:
	var tint: Color = REACTION_COLOR.get(id, GOLD)
	match id:
		"vaporize":
			# Implode, then burst: a white-gold flash with a cold ring lagging behind.
			if t < .15:
				field.ring(p, lerpf(54.0, 8.0, t / .15), Color(ICE_HOT, 1.0), 2.0)
			else:
				var k: float = (t - .15) / .85
				var g2: float = 1.0 - pow(1.0 - k, 3)
				field.ring(p, 10.0 + g2 * 80.0, Color(GOLD, (1.0 - k)), 3.0 * (1.0 - k) + 1.0)
				field.ring(p, 6.0 + g2 * 58.0, Color(ICE, (1.0 - k) * .8), 1.6)
				for j in range(10):
					var a: float = j * TAU / 10 + seed_value
					field.draw_line(p + Vector2.from_angle(a) * (12.0 + g2 * 30.0), p + Vector2.from_angle(a) * (20.0 + g2 * 60.0), Color(1, .96, .85, 1.0 - k), 1.6, true)
		"overload":
			field.ring(p, 8.0 + grow * 90.0, Color(PLASMA, fade), 3.0 * fade + 1.0)
			for j in range(9):
				var a: float = j * TAU / 9 + seed_value
				var reach: float = 14.0 + grow * 70.0
				field.draw_polyline(jag(p, p + Vector2.from_angle(a) * reach, seed_value + j, 5, 7.0), Color(PLASMA.lerp(Color.WHITE, .4), fade), 1.6, false)
			if t < .2:
				field.draw_circle(p, 20.0 * (1.0 - t / .2), Color(1, .85, .95, 1.0 - t / .2))
		"superconduct":
			# The frozen lattice cracks outward as a honeycomb.
			var cell: float = 14.0 + grow * 12.0
			var centers: Array[Vector2] = [p]
			for j in range(6):
				centers.append(p + Vector2.from_angle(j * TAU / 6 + PI / 6) * cell * 1.73 * (0.6 + grow * .7))
			for c in centers:
				var hexagon := PackedVector2Array()
				for j in range(7):
					hexagon.append(c + Vector2.from_angle(j * TAU / 6) * cell)
				field.draw_polyline(hexagon, Color(ICE_HOT.lerp(VOLT, float(centers.find(c)) / 6.0), fade), 1.4, false)
		"flashfire":
			field.ring(p, 8.0 + grow * 70.0, Color(FIRE, fade), 3.0)
			for j in range(8):
				var a: float = j * TAU / 8 + seed_value
				var r: float = 10.0 + grow * 40.0
				field.draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a - .18) * r * .5, p + Vector2.from_angle(a) * r, p + Vector2.from_angle(a + .18) * r * .5]), Color(FIRE_HOT, fade))
		"fracture":
			field.ring(p, 8.0 + grow * 60.0, Color(ICE, fade), 2.4)
			for j in range(8):
				var a: float = j * TAU / 8 + seed_value * .3
				field.draw_line(p + Vector2.from_angle(a) * (8.0 + grow * 20.0), p + Vector2.from_angle(a) * (16.0 + grow * 52.0), Color(ICE_HOT, fade), 2.0, true)
		"pulse":
			for ring_i in range(2):
				var k: float = clampf(t * 1.3 - ring_i * .2, 0.0, 1.0)
				var r: float = 10.0 + (1.0 - pow(1.0 - k, 3)) * 90.0
				for j in range(24):
					var a: float = j * TAU / 24 + float(field.clock) * 2.0
					field.draw_arc(p, r, a, a + TAU / 48, 4, Color(VOLT_HOT, (1.0 - k) * fade), 2.0, true)
	draw_label(id, p, t, fade, tint)

func draw_label(id: String, p: Vector2, t: float, fade: float, tint: Color) -> void:
	var word: String = field.reaction_label.call(id)
	var pop: float = minf(1.0, t / .14)
	var size_px: int = int(22 + 10 * sin(pop * PI * .5) * (1.0 - t * .6))
	var font: Font = field.font
	var at: Vector2 = p + Vector2(-font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * .5, -30 - t * 30)
	field.draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0, 0, 0, fade * .85))
	field.draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(tint.lerp(Color.WHITE, .35 * (1.0 - pop)), fade))

# --- additive glow layer ---

func glow_at(glow: Node2D, p: Vector2, r: float, color: Color) -> void:
	glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, color)

func draw_glow(glow: Node2D) -> void:
	var clock: float = float(field.clock)
	var crowd: int = field.sim.enemies.size()
	var halos: int = 0
	var budget: int = [HALO_BUDGET, 40, 0][int(field.perf_level)]
	for e in field.sim.enemies:
		if bool(e.dead):
			continue
		var has_any: bool = e.has("burn_t") or e.has("chill") or e.has("frozen_t") or e.has("volt_t") or e.has("brittle_t")
		if not has_any:
			continue
		var p: Vector2 = e.pos
		var r: float = float(e.radius)
		var seed_value: float = float(e.seed)
		# One halo per threat: its elements mix into a single colour, so a crowded field stays cheap.
		var tint := Color(0, 0, 0, 0)
		var size: float = 0.0
		if e.has("burn_t"):
			var stacks: int = int(e.get("burn_s", 1))
			var flick: float = .8 + .2 * sin(clock * 17.0 + seed_value)
			tint += Color(FIRE, 1.0) * (.22 + .05 * stacks) * flick
			size = maxf(size, 2.2 + .3 * stacks)
		if float(e.get("frozen_t", 0.0)) > 0.0:
			tint += Color(ICE, 1.0) * .2
			size = maxf(size, 2.3)
		elif float(e.get("chill", 0.0)) > 0.0 and crowd < 120:
			tint += Color(ICE, 1.0) * (.05 + .02 * float(e.chill))
			size = maxf(size, 2.0)
		if float(e.get("volt_t", 0.0)) > 0.0:
			tint += Color(VOLT, 1.0) * .22 * (.6 + .4 * sin(clock * 31.0 + seed_value))
			size = maxf(size, 2.2)
		if float(e.get("brittle_t", 0.0)) > 0.0:
			tint += Color(ICE_HOT, 1.0) * .12
			size = maxf(size, 1.8)
		if size > 0.0 and halos < budget:
			# Capped size and count: overlapping cyan adds up to white and fills the GPU.
			halos += 1
			glow_at(glow, p, minf(r * size, HALO_MAX), Color(tint.r, tint.g, tint.b, 1.0))
	for q in particles:
		var k: float = float(q.age) / float(q.life)
		var c: Color = q.c
		var size: float = float(q.size)
		match str(q.kind):
			"steam":
				glow_at(glow, q.p, size * (1.0 + k * 1.6), Color(c, .22 * (1.0 - k)))
			"shard":
				var d: Vector2 = Vector2.from_angle(float(q.rot)) * size
				glow.draw_line(Vector2(q.p) - d, Vector2(q.p) + d, Color(c, 1.0 - k), 2.0, false)
				glow_at(glow, q.p, size * 1.6, Color(ICE, .3 * (1.0 - k)))
			"glint":
				var g: float = sin(k * PI) * size
				glow.draw_line(Vector2(q.p) - Vector2(g, 0), Vector2(q.p) + Vector2(g, 0), Color(c, 1.0), 1.4, true)
				glow.draw_line(Vector2(q.p) - Vector2(0, g), Vector2(q.p) + Vector2(0, g), Color(c, 1.0), 1.4, true)
			_:
				var tail: Vector2 = Vector2(q.v) * .03
				glow.draw_line(Vector2(q.p) - tail, Vector2(q.p), Color(c, 1.0 - k), size * .7, false)
				glow_at(glow, q.p, size * 2.2, Color(c, .45 * (1.0 - k)))
	for fx in field.feedback:
		var kind: String = str(fx.kind)
		if not kind.begins_with("st_"):
			continue
		var t: float = float(fx.age) / float(fx.duration)
		var fade: float = 1.0 - t
		var p2: Vector2 = fx.pos
		kind = kind.substr(3)
		match kind:
			"zap", "bolt":
				var bolt: bool = kind == "bolt"
				var pts: PackedVector2Array = jag(p2, fx.end, int(fx.seed), 10 if bolt else 7, 18.0 if bolt else 9.0)
				glow.draw_polyline(pts, Color(VOLT, .55 * fade), 9.0 if bolt else 5.0, false)
				glow_at(glow, fx.end, (40.0 if bolt else 18.0) * (1.0 + t), Color(VOLT, .6 * fade))
			"spread":
				glow_at(glow, Vector2(p2).lerp(fx.end, minf(1.0, t * 1.8)), 16.0, Color(FIRE, .6 * fade))
			"shatter", "freeze":
				glow_at(glow, p2, 26.0 * (.6 + t), Color(ICE, .3 * fade))
			"cull":
				glow_at(glow, p2, 36.0, Color(GOLD, .5 * fade))
			_:
				if kind.begins_with("react_"):
					var tint: Color = REACTION_COLOR.get(kind.substr(6), GOLD)
					var flash: float = maxf(0.0, 1.0 - t * 3.0)
					glow_at(glow, p2, 40.0 + 80.0 * (1.0 - pow(1.0 - t, 3)), Color(tint, .35 * fade))
					glow_at(glow, p2, 30.0, Color(1, 1, 1, .45 * flash))
