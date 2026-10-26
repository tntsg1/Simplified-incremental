extends RefCounted
# Draws the named body weapons of body_arsenal.gd as light: each effect is one or a few quads
# on the battlefield's shade layer, shaded by assets/arsenal_fx.gdshader (one shared material,
# so they batch). The glow layer adds only soft trails and afterglow. No line art.

const Arsenal = preload("res://scripts/body_arsenal.gd")
const ICE := Color(.70, .88, 1.0)
const ACCENT := Color("ffc94d")
const BURSTS: Array[String] = ["crystal_burst", "quasar_jet", "chrono_snap"]
# Shader kind ids; HALF is each kind's quad half-size in pixels (half_of() in the shader).
const KIND: Dictionary = {"loom": 1, "quasar": 2, "infall": 3, "tide": 4, "kessler": 5, "induction": 6, "static": 7,
	"flare_head": 8, "flare_pool": 9, "crystal": 10, "crystal_burst": 11, "vortex": 12, "bola": 13, "record": 14,
	"magnify": 15, "amp": 16, "sun": 17, "hound": 18, "pulse": 19, "darkmine": 20, "wall": 21, "chrono": 22,
	"chrono_snap": 23, "ghost": 24, "goo": 25, "salvo": 26}
const HALF: Dictionary = {1: Vector2(120, 120), 2: Vector2(240, 120), 3: Vector2(250, 250), 4: Vector2(170, 100), 5: Vector2(120, 120),
	6: Vector2(150, 330), 7: Vector2(24, 24), 8: Vector2(70, 40), 9: Vector2(120, 120), 10: Vector2(44, 44), 11: Vector2(110, 110),
	12: Vector2(120, 120), 13: Vector2(70, 70), 14: Vector2(70, 30), 15: Vector2(140, 140), 16: Vector2(22, 22), 17: Vector2(36, 36),
	18: Vector2(60, 22), 19: Vector2(30, 30), 20: Vector2(90, 90), 21: Vector2(120, 36), 22: Vector2(130, 130), 23: Vector2(140, 140),
	24: Vector2(44, 44), 25: Vector2(30, 30), 26: Vector2(50, 18)}
const STACK_CELL := 60.0  # effects of one kind closer than this count as stacked
const STACK_MAX := 2      # stacked effects drawn per cell; the eye cannot count more
const MARKS := 12         # small per-threat marks (sparks, focus rings, nanites) per effect
const CROWD_CELL := 110.0 # any effects at all closer than this count as one crowd
const CROWD_MAX := 3      # whatever their kind, at most this many light up one spot
const LEGACY_SOFT := 14  # older chapters' body effects drawn (softly) at once
const BOSS_SOFT := 2      # effects drawn (on the dimmed layer) over a boss
static var white: ImageTexture

static func stacked(seen: Dictionary, kind: String, at: Vector2) -> bool:
	# Overlapping copies of one effect add cost, not detail: draw only the first few per cell.
	var key: String = "%s:%d:%d" % [kind, int(floor(at.x / STACK_CELL)), int(floor(at.y / STACK_CELL))]
	var n: int = int(seen.get(key, 0))
	seen[key] = n + 1
	return n >= STACK_MAX

static func crowded(seen: Dictionary, at: Vector2) -> bool:
	var key: String = "*:%d:%d" % [int(floor(at.x / CROWD_CELL)), int(floor(at.y / CROWD_CELL))]
	var n: int = int(seen.get(key, 0))
	seen[key] = n + 1
	return n >= CROWD_MAX

static func quad(node: Node2D, kind: String, at: Vector2, rot: float, t: float, seed: float, extra: float = 1.0) -> void:
	var id: int = int(KIND[kind])
	var half: Vector2 = HALF[id]
	node.draw_set_transform(at, rot, Vector2.ONE)
	node.draw_texture_rect(white, Rect2(-half, half * 2.0), false, Color(id / 255.0, clampf(t, 0.0, 1.0), seed, clampf(extra, 0.0, 1.0)))

static func seed_of(a: Dictionary) -> float:
	return fposmod(float(a.get("seed", 0)) * .1, TAU) / TAU

static func heading(from: Vector2, to: Vector2, fallback: Vector2 = Vector2.RIGHT) -> Vector2:
	var d: Vector2 = to - from
	return d.normalized() if d.length() > .01 else fallback

static func salvo_head(a: Dictionary) -> Array:
	var t: float = clampf((float(a.age) - float(a.delay)) / (float(a.dur) - float(a.delay)), 0.0, 1.0)
	var tt: float = pow(t, 1.35)
	return [tt, Arsenal.bezier(a.from, a.ctrl, a.to, tt)]

static func hound_head(a: Dictionary) -> Array:
	var q: float = clampf(float(a.hop_t) / float(a.hop_len), 0.0, 1.0)
	var from: Vector2 = a.hop_from
	var to: Vector2 = a.to
	var lift: Vector2 = (to - from).orthogonal().normalized() * minf(60.0, from.distance_to(to) * .3)
	if lift.y > 0:
		lift = -lift
	return [q, from, from.lerp(to, .5) + lift, to]

static func near(f, at: Vector2, radius: float, key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in f.sim.enemies:
		if out.size() >= MARKS:
			break
		if not bool(e.dead) and e.has(key) and Vector2(e.pos).distance_to(at) <= radius:
			out.append(e)
	return out

static func over_boss(boss: Dictionary, at: Vector2) -> bool:
	return not boss.is_empty() and at.distance_to(boss.pos) < float(boss.radius) * 1.4 + 40.0

static func shade(f, node: Node2D, soft: bool = false) -> void:
	# Two passes share this: the main layer skips whatever sits over a boss; the soft layer
	# (drawn at a fraction of the light) carries only those, and only a few, so the boss
	# itself always stays readable under the fire.
	var sim = f.sim
	if sim == null or bool(f.reduced_effects):
		return
	var boss: Dictionary = sim.boss_actor()
	var soft_left: int = BOSS_SOFT
	# Bodies from earlier chapters draw on the soft layer too: the chapter's own bodies
	# keep the full light, older ones step back so the new scale reads.
	var legacy_left: int = LEGACY_SOFT
	if white == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		white = ImageTexture.create_from_image(img)
	var seen: Dictionary = {}
	for a in sim.arsenal:
		var kind: String = str(a.kind)
		var spot: Vector2 = a.pos if a.has("pos") else a.get("to", Vector2.ZERO)
		var over: bool = over_boss(boss, spot)
		var old: bool = int(a.get("w", sim.stage)) < sim.stage
		if (over or old) != soft:
			continue
		if soft:
			if over:
				if soft_left <= 0:
					continue
				soft_left -= 1
			else:
				if legacy_left <= 0:
					continue
				legacy_left -= 1
		if a.has("pos") and (stacked(seen, kind, a.pos) or crowded(seen, a.pos)):
			continue
		var t: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
		var sd: float = seed_of(a)
		match kind:
			"salvo":
				if float(a.age) < float(a.delay):
					continue
				var head: Array = salvo_head(a)
				var p: Vector2 = head[1]
				var dir: Vector2 = heading(Arsenal.bezier(a.from, a.ctrl, a.to, maxf(0.0, float(head[0]) - .03)), p, Vector2.UP)
				quad(node, "salvo", p - dir * 26.0, dir.angle(), t, sd)
			"tide":
				quad(node, "tide", a.pos, float(a.axis), t, sd)
			"kessler":
				quad(node, "kessler", a.pos, 0.0, t, sd)
			"induction":
				quad(node, "induction", Vector2(a.pos) + Vector2(0, -180), 0.0, t, sd)
				if float(a.age) >= .26:
					for e in near(f, a.pos, 125.0, "ar_t"):
						quad(node, "static", e.pos, 0.0, t, fposmod(float(e.id) * .37, 1.0))
			"flare":
				var fly: float = float(a.fly)
				if float(a.age) < fly:
					var q: float = clampf(float(a.age) / fly, 0.0, 1.0)
					var tt: float = q * q * (3.0 - 2.0 * q)
					var at: Vector2 = Arsenal.bezier(a.from, a.ctrl, a.to, tt)
					var dir2: Vector2 = heading(Arsenal.bezier(a.from, a.ctrl, a.to, maxf(0.0, tt - .03)), at)
					quad(node, "flare_head", at - dir2 * 30.0, dir2.angle(), q, sd)
				else:
					quad(node, "flare_pool", a.pos, 0.0, (float(a.age) - fly) / (float(a.dur) - fly), sd)
			"crystal":
				if not bool(a.landed):
					var q2: float = clampf(float(a.age) / float(a.fly), 0.0, 1.0)
					quad(node, "crystal", Vector2(a.from).lerp(a.to, q2), heading(a.from, a.to).angle(), t * .99, sd)
				else:
					quad(node, "crystal", a.pos, 0.0, maxf(t, .143), sd)
			"vortex":
				quad(node, "vortex", a.pos, 0.0, t, sd)
			"bola":
				var center: Vector2 = Vector2(a.from) + Vector2(a.dir) * minf(float(a.reach), float(a.age) * 760.0)
				quad(node, "bola", center, 0.0, t, sd, fposmod(float(a.age) * 11.0 + float(a.seed), TAU) / TAU)
			"record":
				var u: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
				var disc: Vector2 = Arsenal.record_point(a, u)
				var dir3: Vector2 = heading(Arsenal.record_point(a, maxf(0.0, u - .02)), disc)
				quad(node, "record", disc - dir3 * 40.0, dir3.angle(), t, sd)
			"magnify":
				quad(node, "magnify", a.pos, 0.0, t, sd)
				for e in near(f, a.pos, float(a.radius) + 20.0, "amp_t"):
					quad(node, "amp", e.pos, 0.0, t, fposmod(float(e.id) * .37, 1.0))
			"trisolar":
				var k: int = 0
				for p2 in Arsenal.trisolar_points(a):
					quad(node, "sun", p2, 0.0, t, fposmod(sd + k * .31, 1.0))
					k += 1
			"hound":
				var hop: Array = hound_head(a)
				var at2: Vector2 = Arsenal.bezier(hop[1], hop[2], hop[3], hop[0])
				var dir4: Vector2 = heading(Arsenal.bezier(hop[1], hop[2], hop[3], maxf(0.0, float(hop[0]) - .05)), at2)
				quad(node, "hound", at2 - dir4 * 40.0, dir4.angle(), t, sd)
			"loom":
				quad(node, "loom", a.pos, 0.0, t, sd)
			"pulsetrain":
				var dir5: Vector2 = a.dir
				for p3 in a.pulses:
					if bool(p3.alive) and float(a.age) >= float(p3.t0):
						quad(node, "pulse", p3.pos, dir5.angle(), t, sd)
			"infall":
				quad(node, "infall", a.pos, 0.0, t, sd)
			"darkmine":
				var boom: float = -1.0 if float(a.boom) < 0.0 else clampf((float(a.age) - float(a.boom)) / .55, 0.0, 1.0)
				quad(node, "darkmine", a.pos, 0.0, fposmod(float(a.age) * .05, 1.0), sd, (boom + 1.0) * .5)
			"wall":
				quad(node, "wall", a.pos, Vector2(a.normal).angle(), t, sd)
			"quasar":
				quad(node, "quasar", a.pos, float(a.tilt), t, sd)
			"chrono":
				quad(node, "chrono", a.pos, 0.0, t, sd)
			"ghost":
				quad(node, "ghost", a.pos, 0.0, t, sd, 1.0 if bool(a.failed) else 0.0)
			"goo":
				var shown: int = 0
				for id in a.hosts:
					if shown >= MARKS:
						break
					var since: float = float(a.age) - float(a.hosts[id])
					var host: Dictionary = sim.find_enemy(int(id))
					if since > 3.0 or host.is_empty():
						continue
					shown += 1
					quad(node, "goo", host.pos, 0.0, t, fposmod(float(id) * .37, 1.0), since / 3.0)
	# Second beats carried as strikes: the crystal shatter and time snapping back.
	for st in f.strikes:
		var kind2: String = str(st.kind)
		if kind2 in ["crystal_burst", "chrono_snap"] and over_boss(boss, st.from) == soft and not stacked(seen, kind2, st.from):
			quad(node, kind2, st.from, 0.0, float(st.age) / float(st.dur), fposmod(float(st.seed) * .01, 1.0))
	node.draw_set_transform(Vector2.ZERO)

static func draw(_f) -> void:
	pass  # every named weapon is shader light now (shade); nothing is drawn as lines

static func strike(_f, st: Dictionary, _t: float) -> bool:
	# Casts and second beats of the named weapons are drawn by shade(); report them handled.
	var kind: String = str(st.kind)
	return kind in BURSTS or Arsenal.handles(kind)

# --- additive light: trails and afterglow only ---

static func glow(f, glow: Node2D) -> void:
	var sim = f.sim
	if sim == null or sim.arsenal.is_empty():
		return
	var fx = f.build_fx
	var boss: Dictionary = sim.boss_actor()
	var budget: int = [40, 24, 12][int(f.perf_level)]
	for a in sim.arsenal:
		if budget <= 0:
			return
		if a.has("pos") and over_boss(boss, a.pos):
			continue
		budget -= 1
		var t: float = float(a.age)
		match str(a.kind):
			"salvo":
				# A thin smoke trail of soft grey puffs along the climb.
				if t >= float(a.delay):
					var head: Array = salvo_head(a)
					for j in range(1, 4):
						var u: float = maxf(0.0, float(head[0]) - j * .07)
						fx.glow_at(glow, Arsenal.bezier(a.from, a.ctrl, a.to, u), 6.0 + j * 2.5, Color(.6, .6, .6, .22 - j * .05))
			"flare":
				if bool(a.landed):
					var k: float = clampf((t - float(a.fly)) / (float(a.dur) - float(a.fly)), 0.0, 1.0)
					fx.glow_at(glow, a.pos, 90.0, Color(ACCENT, .25 * (1.0 - k)))
			"trisolar":
				# Each sun drags a fading wake of light along its chaotic path.
				var now: float = t
				for j in range(1, 6):
					a.age = maxf(0.0, now - j * .07)
					for p in Arsenal.trisolar_points(a):
						fx.glow_at(glow, p, 12.0 - j, Color(1, .75, .4, .3 - j * .05))
				a.age = now
			"hound":
				var trail: Array = a.trail
				for j in range(trail.size()):
					fx.glow_at(glow, trail[j], 8.0, Color(ICE, .25 * float(j + 1) / trail.size()))
			"quasar":
				if t >= 1.0 and t < 1.3:
					fx.flare_at(glow, a.pos, 110.0, Color(1, 1, 1, .6 * (1.0 - (t - 1.0) / .3)), float(a.tilt) - PI * .25)
			"darkmine":
				if float(a.boom) >= 0.0:
					var k2: float = clampf((t - float(a.boom)) / .55, 0.0, 1.0)
					fx.flare_at(glow, a.pos, 70.0, Color(1, 1, 1, .5 * (1.0 - k2)), 0.0)
			"induction":
				if t >= .26 and t < .5:
					fx.flare_at(glow, a.pos, 70.0, Color(ACCENT, (.5 - t) * 3.0), 0.0)
			"infall":
				if t >= float(a.fall):
					var k3: float = clampf((t - float(a.fall)) / (float(a.dur) - float(a.fall)), 0.0, 1.0)
					fx.flare_at(glow, a.pos, 90.0, Color(1, 1, 1, .8 * (1.0 - k3)), f.clock)
			"pulsetrain":
				for p2 in a.pulses:
					if not bool(p2.alive) and p2.has("hit_at") and t - float(p2.hit_at) < .2:
						fx.flare_at(glow, p2.pos, 22.0, Color(1, .9, .7, .6 * (1.0 - (t - float(p2.hit_at)) / .2)), 0.0)
			"goo":
				# Fresh jumps: a mote of nanites streaming from one ship to the next.
				for link in a.links:
					var since: float = t - float(link.t)
					if since < .45:
						fx.glow_at(glow, Vector2(link.a).lerp(link.b, since / .45), 7.0, Color(.8, .82, .86, .5 * (1.0 - since / .45)))
