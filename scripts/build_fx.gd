extends RefCounted
# Build visuals: what fire, ice and current look like on threats, the strikes they throw,
# and the six reactions. Thin bright geometry on the battlefield, coloured bloom on the
# additive glow layer, and a small particle pool (embers, ice shards, sparks, steam).
const GlowTexture = preload("res://assets/glow.svg")
# A restrained palette inside the game's white and amber: each element keeps a hint of hue only.
const FIRE := Color(1.0, 0.62, 0.24)
const FIRE_HOT := Color(1.0, 0.88, 0.62)
const ICE := Color(0.70, 0.88, 1.0)
const ICE_HOT := Color(0.93, 0.97, 1.0)
const VOLT := Color(0.82, 0.84, 1.0)
const VOLT_HOT := Color(0.97, 0.97, 1.0)
const PLASMA := Color(1.0, 0.80, 0.56)
const GOLD := Color(1.0, 0.79, 0.30)
const RESONANCE := Color(0.94, 0.90, 0.82)
const RING_PEAK := 0.84  # where the ring texture is brightest, as a share of its radius
const MAX_PARTICLES := 450
const CROWD_PARTICLES := 260  # the cap while the field is thinning a crowd (TODO 328)

func particle_cap() -> int:
	return CROWD_PARTICLES if bool(field.crowd_slow) else MAX_PARTICLES
const PARTICLE_CAP: Array[int] = [450, 280, 150]  # live particles per frame-governor level
const DRAG := {"steam": 1.6, "ember": 1.2, "shard": 2.2, "glint": 3.0}
const HALO_BUDGET := 90
const HALO_MAX := 34.0
const REACTION_COLOR := {"vaporize": GOLD, "overload": PLASMA, "superconduct": ICE, "flashfire": FIRE, "fracture": ICE, "pulse": VOLT}
const EVENT_LIFE := {"zap": .26, "bolt": .55, "spread": .4, "shatter": .6, "freeze": .45, "cull": .45, "slug": .2, "skill_inferno": .6, "skill_frost": .7, "skill_trigger": .8, "skill_mark": .6}

var field: Node2D
var particles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var ring_tex: GradientTexture2D
var flare_tex: ImageTexture

func _init(owner_field: Node2D) -> void:
	field = owner_field
	rng.seed = 5427621
	ring_tex = make_ring()
	flare_tex = make_flare()

static func make_ring() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.66, 0.78, RING_PEAK, 0.92, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, .45), Color(1, 1, 1, 1), Color(1, 1, 1, .3), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 256
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5)
	t.fill_to = Vector2(1.0, .5)
	return t

static func make_flare() -> ImageTexture:
	# Built once: a soft core with long thin horizontal and vertical spikes.
	var size: int = 96
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: float = (size - 1) * .5
	for y in range(size):
		for x in range(size):
			var dx: float = (x - c) / c
			var dy: float = (y - c) / c
			var core: float = exp(-(dx * dx + dy * dy) * 40.0)
			var spikes: float = exp(-dy * dy * 900.0) * exp(-absf(dx) * 3.2) + exp(-dx * dx * 900.0) * exp(-absf(dy) * 3.2)
			var halo: float = exp(-(dx * dx + dy * dy) * 6.0) * .25
			img.set_pixel(x, y, Color(1, 1, 1, clampf(core + spikes * .85 + halo, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func life_of(kind: String) -> float:
	return .95 if kind.begins_with("react_") else float(EVENT_LIFE.get(kind, .3))

# --- particles ---

func emit(kind: String, at: Vector2, count: int, speed: Vector2, color: Color, size: float, life: Vector2, up: float = 0.0) -> void:
	var level: int = int(field.perf_level)
	if bool(field.reduced_effects) or level == 1:
		count = (count + 1) / 2
	elif level >= 2:
		count = mini(count, 2)
	var cap: int = PARTICLE_CAP[clampi(level, 0, 2)]
	for i in range(count):
		if particles.size() >= cap:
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
		"skill_inferno":
			emit("ember", origin, 10, Vector2(60, 220), FIRE_HOT, 3.4, Vector2(.4, .8), 50.0)
		"skill_frost":
			emit("glint", origin, 10, Vector2(20, 120), ICE_HOT, 4.0, Vector2(.4, .8))
		"skill_mark":
			emit("spark", origin, 8, Vector2(60, 160), GOLD, 2.6, Vector2(.2, .4))
		"slug":
			# Sparks thrown forward along the slug's line.
			for i in range(5):
				if particles.size() >= particle_cap():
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
				if particles.size() >= particle_cap():
					break
				var dir: Vector2 = Vector2.from_angle(TAU * i / 14.0)
				particles.append({"kind": "spark", "p": origin, "v": dir * 260.0, "age": 0.0, "life": .4, "size": 3.0, "c": VOLT_HOT, "spin": 0.0, "rot": 0.0})

func inflow(center: Vector2, radius: float) -> void:
	# Dust drawn into a gravity lens: born on the rim, falling toward the centre.
	if particles.size() >= particle_cap() or int(field.perf_level) >= 2:
		return
	var rim: Vector2 = center + Vector2.from_angle(rng.randf() * TAU) * radius * rng.randf_range(.8, 1.0)
	particles.append({"kind": "spark", "p": rim, "v": (center - rim) * 1.6, "age": 0.0, "life": .55, "size": 2.2, "c": FIRE_HOT, "spin": 0.0, "rot": 0.0})

func advance(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var q: Dictionary = particles[i]
		q.age = float(q.age) + delta
		if float(q.age) >= float(q.life):
			particles.remove_at(i)
			continue
		var kind: String = q.kind
		var v: Vector2 = Vector2(q.v) * exp(-delta * float(DRAG.get(kind, 3.2)))
		if kind == "ember":
			v.y -= 60.0 * delta
		elif kind == "shard":
			v.y += 40.0 * delta
		q.v = v
		q.p = Vector2(q.p) + v * delta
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
	# Crisp cues on the battlefield (inside the enemy batch: only stroke/ring/shape).
	# The light itself — flames, frost glow, charge — is drawn on the additive layer.
	var clock: float = float(field.clock)
	var seed_value: float = float(e.seed)
	var busy: bool = field.sim.enemies.size() > 140 or int(field.perf_level) >= 1
	if e.has("burn_t"):
		# A heat rim that breathes with the flames above it.
		field.ring(p, radius * 1.08, Color(FIRE_HOT, .35 + .15 * sin(clock * 9.0 + seed_value)), 1.2)
	if float(e.get("frozen_t", 0.0)) > 0.0:
		# A thin crystal shell: six facets and three inner cleavage lines.
		var spin: float = .26 + sin(seed_value) * .2
		field.shape(p, radius * 1.5, 6, spin, Color(ICE, .08), Color(ICE_HOT, .75), 1.1)
		if not busy:
			for j in range(0, 6, 2):
				field.stroke(p, p + Vector2.from_angle(spin + j * TAU / 6) * radius * 1.5, Color(ICE_HOT, .3), .8)
	elif float(e.get("chill", 0.0)) > 0.0:
		# Frost gathering: one fine tick per stack around a faint cold rim.
		var chill: int = int(minf(5.0, float(e.chill)))
		for j in range(chill):
			var a2: float = clock * .5 + j * TAU / 5 + seed_value
			field.stroke(p + Vector2.from_angle(a2) * radius * 1.22, p + Vector2.from_angle(a2) * radius * 1.42, Color(ICE_HOT, .7), 1.0)
		field.ring(p, radius * 1.3, Color(ICE, .14 + .05 * chill), .8)
	if float(e.get("volt_t", 0.0)) > 0.0 or float(e.get("shock_t", 0.0)) > 0.0:
		if sin(clock * 47.0 + seed_value * 3.0) > -.2:
			var a3: float = clock * 6.0 + seed_value
			var pts: PackedVector2Array = jag(p + Vector2.from_angle(a3) * radius * 1.05, p + Vector2.from_angle(a3 + 1.1) * radius * 1.2, int(seed_value), 4, 2.5)
			for k in range(pts.size() - 1):
				field.stroke(pts[k], pts[k + 1], Color(VOLT_HOT, .85), 1.0)
	if float(e.get("brittle_t", 0.0)) > 0.0 and not busy:
		for j in range(3):
			var d: Vector2 = Vector2.from_angle(seed_value + j * PI / 3) * radius * 1.15
			field.stroke(p - d, p + d, Color(ICE_HOT, .35), .8)

func draw_event(fx: Dictionary, t: float, fade: float) -> void:
	# The crisp part of strikes and reactions; their light is drawn in draw_glow.
	var p: Vector2 = fx.pos
	var to: Vector2 = fx.end
	var seed_value: int = int(fx.seed)
	var kind: String = str(fx.kind).substr(3)
	var grow: float = 1.0 - pow(1.0 - t, 3)
	match kind:
		"zap", "bolt":
			var bolt: bool = kind == "bolt"
			var pts: PackedVector2Array = jag(p, to, seed_value, 10 if bolt else 7, 16.0 if bolt else 8.0)
			field.draw_polyline(pts, Color(VOLT_HOT, fade), 1.8 if bolt else 1.1, false)
			for j in ([3, 6] if bolt else []):
				if j < pts.size() - 1:
					var twig: PackedVector2Array = jag(pts[j], pts[j] + (pts[j + 1] - pts[j]).rotated(.8 if j == 3 else -.8) * 1.5, seed_value + j, 3, 4.0)
					field.draw_polyline(twig, Color(VOLT, fade * .7), .9, false)
		"spread":
			var head: Vector2 = p.lerp(to, minf(1.0, t * 1.8))
			field.draw_line(p.lerp(to, maxf(0.0, t * 1.8 - .35)), head, Color(FIRE_HOT, fade * .8), 1.4, true)
		"shatter":
			# Ice splinters: slim diamonds flung outward.
			for j in range(6):
				var a: float = j * TAU / 6 + seed_value
				var reach: float = 8.0 + grow * 40.0
				var tip: Vector2 = p + Vector2.from_angle(a) * reach
				var side: Vector2 = Vector2.from_angle(a + PI * .5) * 2.0 * (1.0 - t)
				var mid: Vector2 = p + Vector2.from_angle(a) * reach * .55
				field.draw_colored_polygon(PackedVector2Array([mid + side, tip, mid - side, p + Vector2.from_angle(a) * reach * .3]), Color(ICE_HOT, fade))
		"freeze":
			var snap: float = lerpf(1.7, 1.0, minf(1.0, t * 3.0))
			var hexagon := PackedVector2Array()
			for j in range(7):
				hexagon.append(p + Vector2.from_angle(.26 + j * TAU / 6) * 15.0 * snap)
			field.draw_polyline(hexagon, Color(ICE_HOT, fade * .8), 1.0, true)
		"cull":
			var dir: Vector2 = Vector2.from_angle(-.8 + float(seed_value % 7) * .05)
			var span: float = 24.0 + grow * 8.0
			var n: Vector2 = dir.orthogonal() * 2.2 * (1.0 - t)
			field.draw_colored_polygon(PackedVector2Array([p - dir * span, p + n, p + dir * span, p - n]), Color(GOLD.lerp(Color.WHITE, .4), fade))
		_:
			if kind.begins_with("react_"):
				draw_reaction(kind.substr(6), p, t, fade, grow, seed_value)

func draw_reaction(id: String, p: Vector2, t: float, fade: float, grow: float, seed_value: int) -> void:
	# Each reaction keeps one signature shape; rings and flares come from the light layer.
	var tint: Color = REACTION_COLOR.get(id, GOLD)
	match id:
		"vaporize":
			# Fine rays of escaping heat.
			if t > .1:
				var k: float = (t - .1) / .9
				for j in range(12):
					var a: float = j * TAU / 12 + seed_value * .1
					field.draw_line(p + Vector2.from_angle(a) * (14.0 + k * 34.0), p + Vector2.from_angle(a) * (22.0 + k * 62.0), Color(FIRE_HOT, (1.0 - k) * .8), 1.0, true)
		"overload":
			# A few curved plasma filaments whipping outward.
			for j in range(5):
				var a: float = j * TAU / 5 + seed_value
				var reach: float = 18.0 + grow * 60.0
				var bend: Vector2 = Vector2.from_angle(a + .5) * reach * .5
				var pts := PackedVector2Array()
				for k in range(7):
					var u: float = k / 6.0
					pts.append(p.lerp(p + Vector2.from_angle(a) * reach, u) + bend * sin(u * PI) * .35)
				field.draw_polyline(pts, Color(PLASMA.lerp(Color.WHITE, .5), fade), 1.2, false)
		"superconduct":
			# Crystal spikes breaking out of the lattice.
			for j in range(6):
				var a: float = j * TAU / 6 + PI / 6
				var reach: float = 10.0 + grow * 46.0
				var side: Vector2 = Vector2.from_angle(a + PI * .5) * 2.4
				field.draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * reach * .35 + side, p + Vector2.from_angle(a) * reach, p + Vector2.from_angle(a) * reach * .35 - side]), Color(ICE_HOT, fade * .9))
		"flashfire":
			for j in range(8):
				var a: float = j * TAU / 8 + seed_value
				field.draw_line(p + Vector2.from_angle(a) * (10.0 + grow * 20.0), p + Vector2.from_angle(a) * (16.0 + grow * 44.0), Color(FIRE_HOT, fade), 1.4, true)
		"fracture":
			for j in range(8):
				var a: float = j * TAU / 8 + seed_value * .3
				var reach: float = 12.0 + grow * 40.0
				var side: Vector2 = Vector2.from_angle(a + PI * .5) * 1.8
				field.draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a) * reach * .4 + side, p + Vector2.from_angle(a) * reach, p + Vector2.from_angle(a) * reach * .4 - side]), Color(ICE_HOT, fade))
		"pulse":
			var r: float = 10.0 + grow * 80.0
			for j in range(24):
				var a: float = j * TAU / 24 + float(field.clock) * 2.0
				field.draw_arc(p, r, a, a + TAU / 48, 3, Color(VOLT_HOT, fade * .8), 1.2, false)
	draw_label(id, p, t, fade, tint)

func draw_label(id: String, p: Vector2, t: float, fade: float, tint: Color) -> void:
	# The reaction's name: white, lightly tinted, rising and settling.
	var word: String = field.reaction_label.call(id)
	var pop: float = minf(1.0, t / .14)
	var size_px: int = int(17 + 5 * sin(pop * PI * .5) * (1.0 - t * .5))
	var font: Font = field.font
	var at: Vector2 = p + Vector2(-font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * .5, -30 - t * 26)
	field.draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0, 0, 0, fade * .8))
	field.draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(Color.WHITE.lerp(tint, .45), fade))

# --- additive light layer ---

func glow_at(glow: Node2D, p: Vector2, r: float, color: Color) -> void:
	glow.draw_texture_rect(GlowTexture, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, color)

func ring_at(canvas: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	# A soft, thick shock ring whose brightest band sits at radius r.
	var half: float = r / RING_PEAK
	canvas.draw_texture_rect(ring_tex, Rect2(p - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, color)

func flare_at(canvas: CanvasItem, p: Vector2, size: float, color: Color, rot: float = 0.0) -> void:
	# A four-point star flare: hot centre, long thin spikes.
	canvas.draw_set_transform(p, rot, Vector2.ONE)
	canvas.draw_texture_rect(flare_tex, Rect2(-Vector2.ONE * size, Vector2.ONE * size * 2.0), false, color)
	canvas.draw_set_transform(Vector2.ZERO)

func flame_at(glow: Node2D, p: Vector2, r: float, color: Color, sway: float) -> void:
	# A tongue of fire: the soft glow stretched upward and leaning with the flicker.
	glow.draw_set_transform(p, sway, Vector2(.55, 1.0))
	glow.draw_texture_rect(GlowTexture, Rect2(Vector2(-r, -r * 1.7), Vector2(r * 2.0, r * 2.0)), false, color)
	glow.draw_set_transform(Vector2.ZERO)

func draw_glow(glow: Node2D) -> void:
	var clock: float = float(field.clock)
	var crowd: int = field.sim.enemies.size()
	var halos: int = 0
	var budget: int = [HALO_BUDGET, 40, 0][int(field.perf_level)]
	for e in field.sim.enemies:
		if bool(e.dead):
			continue
		var has_any: bool = e.has("burn_t") or e.has("chill") or e.has("frozen_t") or e.has("volt_t") or e.has("brittle_t")
		if not has_any or halos >= budget:
			continue
		halos += 1
		var p: Vector2 = e.pos
		var r: float = minf(float(e.radius), 26.0)
		var seed_value: float = float(e.seed)
		if e.has("burn_t"):
			# Two or three tongues of fire licking upward, flickering out of phase.
			var stacks: int = int(e.get("burn_s", 1))
			for j in range(2 if crowd > 100 else mini(3, 1 + stacks)):
				var phase: float = clock * (7.0 + j * 1.3) + seed_value + j * 2.1
				var lick: float = .75 + .25 * sin(phase)
				var at: Vector2 = p + Vector2((j - 1) * r * .35, -r * .25)
				flame_at(glow, at, r * (.7 + .12 * stacks) * lick, Color(FIRE, .22 + .05 * stacks), sin(phase * .7) * .18)
			glow_at(glow, p, r * 1.8, Color(FIRE, .12))
		if float(e.get("frozen_t", 0.0)) > 0.0:
			glow_at(glow, p, r * 2.0, Color(ICE, .14))
			var glint: float = fposmod(clock * .7 + seed_value, 1.0)
			if glint < .18:
				flare_at(glow, p + Vector2.from_angle(.26 + int(seed_value) % 6 * TAU / 6) * r * 1.5, 10.0 * sin(glint / .18 * PI), Color(ICE_HOT, .9))
		elif float(e.get("chill", 0.0)) > 0.0 and crowd < 120:
			glow_at(glow, p, r * 1.7, Color(ICE, .04 + .015 * float(e.chill)))
		if float(e.get("volt_t", 0.0)) > 0.0:
			glow_at(glow, p, r * 1.8, Color(VOLT, .12 * (.6 + .4 * sin(clock * 31.0 + seed_value))))
	for q in particles:
		var k: float = float(q.age) / float(q.life)
		var c: Color = q.c
		var size: float = float(q.size)
		match str(q.kind):
			"steam":
				glow_at(glow, q.p, size * (1.0 + k * 1.6), Color(c, .16 * (1.0 - k)))
			"shard":
				var d: Vector2 = Vector2.from_angle(float(q.rot)) * size
				glow.draw_line(Vector2(q.p) - d, Vector2(q.p) + d, Color(c, 1.0 - k), 1.6, false)
			"glint":
				flare_at(glow, q.p, size * 1.6 * sin(k * PI), Color(c, .9))
			_:
				var tail: Vector2 = Vector2(q.v) * .03
				glow.draw_line(Vector2(q.p) - tail, Vector2(q.p), Color(c, 1.0 - k), size * .6, false)
				glow_at(glow, q.p, size * 1.8, Color(c, .3 * (1.0 - k)))
	for fx in field.feedback:
		var kind: String = str(fx.kind)
		if not kind.begins_with("st_"):
			continue
		var t: float = float(fx.age) / float(fx.duration)
		var fade: float = 1.0 - t
		var grow: float = 1.0 - pow(1.0 - t, 3)
		var p2: Vector2 = fx.pos
		kind = kind.substr(3)
		match kind:
			"zap", "bolt":
				var bolt: bool = kind == "bolt"
				var pts: PackedVector2Array = jag(p2, fx.end, int(fx.seed), 10 if bolt else 7, 16.0 if bolt else 8.0)
				glow.draw_polyline(pts, Color(VOLT, .32 * fade), 8.0 if bolt else 4.0, false)
				flare_at(glow, fx.end, (34.0 if bolt else 16.0) * (.6 + .4 * fade), Color(VOLT_HOT, .8 * fade))
				if bolt:
					ring_at(glow, fx.end, 8.0 + grow * 46.0, Color(VOLT, .5 * fade))
			"spread":
				glow_at(glow, Vector2(p2).lerp(fx.end, minf(1.0, t * 1.8)), 12.0, Color(FIRE, .55 * fade))
			"shatter":
				ring_at(glow, p2, 6.0 + grow * 42.0, Color(ICE, .6 * fade))
				flare_at(glow, p2, 26.0 * fade, Color(ICE_HOT, .9 * fade), .4)
			"freeze":
				ring_at(glow, p2, lerpf(30.0, 14.0, minf(1.0, t * 3.0)), Color(ICE, .45 * fade))
			"cull":
				flare_at(glow, p2, 30.0 * fade, Color(GOLD, .9 * fade), PI * .25)
			"slug":
				flare_at(glow, p2, 18.0 * fade, Color(GOLD.lerp(Color.WHITE, .5), fade))
			"skill_inferno":
				flare_at(glow, p2, 40.0 * fade, Color(FIRE_HOT, fade))
				ring_at(glow, p2, 8.0 + grow * 46.0, Color(FIRE, .7 * fade))
			"skill_frost":
				ring_at(glow, p2, 20.0 + grow * 110.0, Color(ICE, .7 * fade))
			"skill_trigger":
				ring_at(glow, p2, 30.0 + grow * 260.0, Color(GOLD, .55 * fade))
			"skill_mark":
				flare_at(glow, p2, 36.0 * fade, Color(GOLD, fade), PI * .25)
			_:
				if kind.begins_with("react_"):
					var tint: Color = REACTION_COLOR.get(kind.substr(6), GOLD)
					# A white core flash, then a soft tinted shock ring with a pale one trailing it.
					if t < .3:
						flare_at(glow, p2, 64.0 * (1.0 - t / .3), Color(1, 1, 1, .9 * (1.0 - t / .3)))
					ring_at(glow, p2, 12.0 + grow * 88.0, Color(tint, .75 * fade))
					ring_at(glow, p2, 8.0 + (1.0 - pow(1.0 - maxf(0.0, t - .12) / .88, 3)) * 60.0, Color(1, 1, 1, .35 * fade))
					glow_at(glow, p2, 30.0 + 40.0 * grow, Color(tint, .18 * fade))
	# Heavy weapon impacts read through the same light.
	for st in field.strikes:
		var sk: String = str(st.kind)
		if not sk in ["w_sling", "w_resonance", "w_lens_collapse", "w_echo_replay", "w_fold"]:
			continue
		var t3: float = float(st.age) / float(st.dur)
		var fade3: float = 1.0 - t3
		var grow3: float = 1.0 - pow(1.0 - t3, 3)
		var at3: Vector2 = st.to if sk in ["w_sling", "w_echo_replay"] else st.from
		var tone: Color = {"w_sling": GOLD, "w_resonance": RESONANCE, "w_lens_collapse": GOLD, "w_echo_replay": ICE_HOT, "w_fold": FIRE_HOT}[sk]
		if t3 < .25:
			flare_at(glow, at3, 80.0 * (1.0 - t3 / .25), Color(1, 1, 1, 1.0 - t3 / .25))
		ring_at(glow, at3, 14.0 + grow3 * (120.0 if sk == "w_sling" else 90.0), Color(tone, .8 * fade3))
		ring_at(glow, at3, 10.0 + grow3 * 70.0, Color(1, 1, 1, .3 * fade3))
