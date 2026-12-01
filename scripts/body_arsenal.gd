extends RefCounted
# Named body weapons: every converted body that used to fire a line (beam, rail, chain,
# prism) now has an attack drawn from its own name. Each cast spawns one entity in
# sim.arsenal; update() advances them all and battlefield/body_arsenal_fx.gd draws them.
# Entities keep enemy ids, never enemy dictionaries (dead threats are pooled and cleared).

const EVERY: Dictionary = {"salvo": 2, "tide": 2, "kessler": 3, "induction": 2, "flare": 3, "crystal": 2, "vortex": 3, "bola": 2, "record": 2, "magnify": 3, "trisolar": 3, "hound": 2, "loom": 3, "pulsetrain": 2, "infall": 3, "darkmine": 3, "wall": 3, "quasar": 3, "chrono": 3, "ghost": 3, "goo": 3}
const MAX_ALIVE := 56  # entities across every body
const KIND_CAP: Dictionary = {"kessler": 4, "darkmine": 15, "goo": 4, "trisolar": 4, "vortex": 4}
const AMP := 1.35  # damage taken inside a magnifier
const SOUND: Dictionary = {"salvo": "swarm", "tide": "wave", "kessler": "ring", "induction": "chain", "flare": "meteor", "crystal": "prism", "vortex": "gravity", "bola": "rail", "record": "rail", "magnify": "prism", "trisolar": "beam", "hound": "chain", "loom": "ring", "pulsetrain": "beam", "infall": "cluster", "darkmine": "quake", "wall": "quake", "quasar": "beam", "chrono": "gravity", "ghost": "wave", "goo": "cluster", "crystal_burst": "prism", "quasar_jet": "rail", "chrono_snap": "quake"}

static func handles(attack: String) -> bool:
	return EVERY.has(attack)

# --- shared helpers ---

static func hit(sim, e: Dictionary, amount: float, a: Dictionary, critical: bool = false) -> float:
	if e.is_empty() or bool(e.dead):
		return 0.0
	sim.credit = "body"
	var dealt: float = sim.apply_damage(e, amount, int(a.cap), int(a.w), critical)
	sim.credit = ""
	sim.source_damage.body += dealt
	return dealt

static func around(sim, at: Vector2, radius: float, limit: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if limit <= 0:
		return out
	if not sim.grid_ready:
		sim.build_grid()
	for i in sim.near_indices(at, maxf(0.0, radius + float(sim.grid_max_radius) * .5)):
		var e: Dictionary = sim.enemies[i]
		if out.size() >= limit:
			break
		if not bool(e.dead):
			var reach: float = radius + float(e.radius) * .5
			if reach >= 0.0 and Vector2(e.pos).distance_squared_to(at) <= reach * reach:
				out.append(e)
	return out

static func hold(e: Dictionary, rate: float, time: float) -> void:
	# Movement rate for a while (below 1 slows); combat.enemy_rate floors it at PACE_FLOOR. Bosses ignore it.
	if bool(e.boss) or bool(e.dead):
		return
	if e.has("ar_t") and float(e.ar_rate) < rate and float(e.ar_t) > 0.05:
		e.ar_t = maxf(float(e.ar_t), time)
		return
	e.ar_t = time
	e.ar_rate = rate

static func nearest(sim, at: Vector2, radius: float, skip: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var d_best: float = radius * radius if radius > 0.0 else 0.0
	if radius <= 0.0:
		return best
	for i in sim.near_indices(at, radius):
		var e: Dictionary = sim.enemies[i]
		if bool(e.dead) or skip.has(int(e.id)):
			continue
		var d: float = Vector2(e.pos).distance_squared_to(at)
		if d < d_best:
			d_best = d
			best = e
	return best

static func ahead(sim, e: Dictionary, step: float) -> Vector2:
	# Where a threat will be a little further along its own flight path.
	var ratio: float = clampf(float(e.age) / maxf(.01, float(e.lifetime)) + step, 0.0, .97)
	return sim.enemy_point(e, ratio)

static func count_kind(sim, kind: String) -> int:
	var n: int = 0
	for a in sim.arsenal:
		if str(a.kind) == kind:
			n += 1
	return n

static func add(sim, a: Dictionary) -> void:
	var kind: String = str(a.kind)
	if KIND_CAP.has(kind) and count_kind(sim, kind) >= int(KIND_CAP[kind]):
		# The oldest of its kind gives way.
		for i in range(sim.arsenal.size()):
			if str(sim.arsenal[i].kind) == kind:
				sim.arsenal.remove_at(i)
				break
	if sim.arsenal.size() >= MAX_ALIVE:
		sim.arsenal.pop_front()
	a.age = 0.0
	sim.arsenal.append(a)

# --- casting ---

static func fire(sim, attack: String, body_stage: int, slot: int, target: Dictionary, lanes: Array[Dictionary], beat: int, amount: float, critical: bool, cap: int, origin: Vector2) -> void:
	var a: Dictionary = {"kind": attack, "w": body_stage, "slot": slot, "cap": cap, "amount": amount, "crit": critical, "from": origin, "tid": int(target.id), "to": Vector2(target.pos), "seed": sim.rng.randi() % 1000, "hits": {}}
	# Second star (TODO 358): each attack grows in its own way. The third star is a second cast
	# (combat.run_echoes), except for chrono, which simply holds a wider field.
	var st: int = int(sim.firing_star)
	var big: bool = st >= 2
	var points := PackedVector2Array()
	match attack:
		"salvo":
			# Four missiles climb off the tower top, roll over and dive on separate threats.
			if sim.awake(body_stage, slot) and body_stage == 0 and slot == 1:
				sim.city_alarm_t = 3.0
			var missiles: int = 6 if big else 4
			for j in range(missiles):
				var aim: Dictionary = target if j == 0 or lanes.is_empty() else lanes[(beat * 5 + j * 3) % lanes.size()]
				var side: float = (j - (missiles - 1) * .5) * 34.0
				add(sim, {"kind": "salvo", "w": body_stage, "slot": slot, "cap": cap, "amount": amount * .45, "crit": critical and j == 0, "from": origin, "ctrl": origin + Vector2(side, -190.0 - j * 18.0), "tid": int(aim.id), "to": Vector2(aim.pos), "delay": j * .08, "dur": .78 + j * .08, "seed": j, "hits": {}})
				points.append(aim.pos)
		"tide":
			a.merge({"pos": Vector2(target.pos), "axis": (Vector2(target.pos) - origin).angle(), "dur": 1.4 if big else 1.05, "tick": 0.0})
			add(sim, a)
		"kessler":
			a.merge({"pos": Vector2(target.pos), "dur": 4.0, "dur0": 4.0, "tick": 0.1, "radius": 100.0 if big else 78.0})
			add(sim, a)
		"induction":
			a.merge({"pos": Vector2(target.pos), "dur": 1.0, "fired": false})
			add(sim, a)
		"flare":
			var to: Vector2 = target.pos
			var lift: Vector2 = (to - origin).orthogonal().normalized() * minf(220.0, origin.distance_to(to) * .45)
			if lift.y > 0:
				lift = -lift
			a.merge({"ctrl": origin.lerp(to, .5) + lift, "dur": 3.0 if big else 2.3, "fly": .62, "pos": to, "tick": .62, "landed": false})
			add(sim, a)
		"crystal":
			a.merge({"dur": 1.8 if big else 2.4, "fly": .34, "tick": .34, "landed": false, "pos": Vector2(target.pos)})
			add(sim, a)
		"vortex":
			a.merge({"pos": Vector2(target.pos), "dur": 2.4, "tick": 0.0, "radius": 112.0 if big else 86.0, "drift": Vector2.ZERO})
			add(sim, a)
		"bola":
			var dir: Vector2 = (Vector2(target.pos) - origin).normalized()
			var reach: float = minf(1100.0, (origin.distance_to(target.pos) * 1.5 + 120.0) * (1.3 if big else 1.0))
			a.merge({"dir": dir, "reach": reach, "arrive": origin.distance_to(target.pos) / 760.0, "dur": reach / 760.0, "struck": false})
			add(sim, a)
		"record":
			a.merge({"dur": 1.15, "span": origin.distance_to(target.pos) * (1.3 if big else 1.0), "axis": (Vector2(target.pos) - origin).angle(), "leg": 0, "struck": false})
			add(sim, a)
		"magnify":
			a.merge({"pos": Vector2(target.pos), "dur": 3.0, "radius": 156.0 if big else 120.0, "tick": 0.0})
			hit(sim, target, amount, a, critical)
			add(sim, a)
		"trisolar":
			a.merge({"pos": Vector2(target.pos), "dur": 3.2 if big else 2.6, "tick": 0.0, "eject": sim.rng.randi() % 3, "spin": sim.rng.randf() * TAU})
			add(sim, a)
		"hound":
			a.merge({"hop": 0, "hop_t": 0.0, "hop_from": origin, "hop_len": maxf(.12, origin.distance_to(target.pos) / 1500.0), "dur": 5.5 if big else 4.0, "trail": [origin]})
			a.hits[int(target.id)] = true
			add(sim, a)
		"loom":
			a.merge({"pos": Vector2(target.pos), "dur": 1.9, "radius": 124.0 if big else 96.0, "caught": [], "done": false})
			add(sim, a)
		"pulsetrain":
			if sim.pulse_bonus and sim.awake(body_stage, slot) and body_stage == 6 and slot == 1:
				sim.pulse_bonus = false
				a.amount = float(a.amount) * 2.0
			var pulses: int = 12 if big else 8
			a.merge({"dir": (Vector2(target.pos) - origin).normalized(), "dur": pulses * .07 + 1.2, "pulses": []})
			for j in range(pulses):
				a.pulses.append({"t0": j * .07, "alive": true, "pos": origin})
			add(sim, a)
		"infall":
			var bits: Array = []
			var galaxies: int = 18 if big else 12
			for j in range(galaxies):
				bits.append({"ang": float(a.seed) * .1 + j * TAU / galaxies, "alive": true})
			a.merge({"pos": Vector2(target.pos), "dur": 1.05, "fall": .72, "bits": bits, "merged": false})
			add(sim, a)
		"darkmine":
			for k in range(7 if big else 5):
				var spot: Vector2 = ahead(sim, target, .03 + k * .035) + Vector2.from_angle(float(a.seed) + k * 2.1) * (8.0 + k * 6.0)
				add(sim, {"kind": "darkmine", "w": body_stage, "slot": slot, "cap": cap, "amount": amount * .9, "crit": critical and k == 0, "from": origin, "pos": spot, "dur": 6.0, "arm": .25 + k * .08, "boom": -1.0, "seed": k, "hits": {}})
				points.append(spot)
		"wall":
			var at: Vector2 = ahead(sim, target, .025)
			var along: Vector2 = (ahead(sim, target, .06) - at)
			var normal: Vector2 = along.orthogonal().normalized() if along.length() > .5 else Vector2.RIGHT
			if sim.echoing:
				normal = normal.orthogonal()  # the third star's second wall crosses the first
			a.merge({"pos": at, "normal": normal, "half": 120.0 if big else 92.0, "dur": 2.7 * (1.5 if sim.awake(body_stage, slot) and body_stage == 8 and slot == 0 else 1.0), "tick": .2})
			add(sim, a)
		"quasar":
			a.merge({"pos": Vector2(target.pos), "dur": 2.2 if big else 1.7, "tick": 0.0, "radius": 92.0, "jet": false, "tilt": (Vector2(target.pos) - origin).angle() + PI * .5})
			add(sim, a)
		"chrono":
			a.merge({"pos": Vector2(target.pos), "dur": 3.0 if big else 2.4, "radius": 116.0 * (1.4 if st >= 3 else 1.0), "inside": {}})
			add(sim, a)
		"ghost":
			if bool(target.boss) or target.has("ghost"):
				# A mind too large to hijack still takes the jolt.
				hit(sim, target, amount * 1.6, a, critical)
				a.merge({"pos": Vector2(target.pos), "dur": .6, "failed": true})
			else:
				target.ghost = true
				hold(target, -2.4, 1.6)
				a.merge({"pos": Vector2(target.pos), "dur": 1.6, "failed": false, "trail": []})
				if sim.awake(body_stage, slot) and body_stage == 9 and slot == 1:
					var skip: Dictionary = {}
					skip[int(target.id)] = true
					var twin: Dictionary = nearest(sim, Vector2(target.pos), 220.0, skip)
					if not twin.is_empty() and not bool(twin.boss) and not twin.has("ghost"):
						twin.ghost = true
						hold(twin, -2.4, 1.6)
						add(sim, {"kind": "ghost", "w": body_stage, "slot": slot, "cap": cap, "amount": amount, "crit": false, "from": origin, "tid": int(twin.id), "to": Vector2(twin.pos), "seed": 1, "hits": {}, "pos": Vector2(twin.pos), "dur": 1.6, "failed": false, "trail": [], "mirror": true})
			add(sim, a)
		"goo":
			var hosts: Dictionary = {}
			hosts[int(target.id)] = 0.0
			a.merge({"dur": 8.0 if big else 6.0, "hosts": hosts, "spread": .45, "tick": 0.0, "links": []})
			add(sim, a)
	sim.body_strike.emit(attack, body_stage, slot, origin, Vector2(target.pos), points, critical)

# --- per-frame ---

static func update(sim, delta: float) -> void:
	# Fields that hold or slow threats rescan the crowd ten times a second, not every frame;
	# their holds last longer than the gap. Mines check twenty times a second.
	var scan: bool = floor(sim.elapsed * 10.0) != floor((sim.elapsed - delta) * 10.0)
	var sense: bool = floor(sim.elapsed * 20.0) != floor((sim.elapsed - delta) * 20.0)
	for i in range(sim.arsenal.size() - 1, -1, -1):
		var a: Dictionary = sim.arsenal[i]
		a.age = float(a.age) + delta
		var done: bool = float(a.age) >= float(a.dur)
		match str(a.kind):
			"salvo": done = salvo(sim, a) or done
			"tide": tide(sim, a)
			"kessler": kessler(sim, a)
			"induction": induction(sim, a)
			"flare": flare(sim, a)
			"crystal": done = crystal(sim, a, scan) or done
			"vortex": vortex(sim, a, delta, scan)
			"bola": bola(sim, a)
			"record": record(sim, a)
			"magnify": magnify(sim, a)
			"trisolar": trisolar(sim, a)
			"hound": done = hound(sim, a, delta) or done
			"loom": loom(sim, a, scan)
			"pulsetrain": done = pulsetrain(sim, a, delta) or done
			"infall": infall(sim, a)
			"darkmine": done = darkmine(sim, a, sense) or done
			"wall": wall(sim, a, scan)
			"quasar": quasar(sim, a, scan)
			"chrono": chrono(sim, a, scan)
			"ghost": ghost(sim, a)
			"goo": done = goo(sim, a, delta) or done
		if done:
			if str(a.kind) == "chrono":
				chrono_snap(sim, a)
			elif str(a.kind) == "ghost":
				ghost_end(sim, a)
			elif str(a.kind) == "pulsetrain" and sim.awake(int(a.w), int(a.slot)) and int(a.w) == 6 and int(a.slot) == 1:
				sim.pulse_bonus = a.pulses.all(func(p): return p.has("hit_at"))
			elif str(a.kind) == "vortex" and sim.awake(int(a.w), int(a.slot)) and int(a.w) == 3 and int(a.slot) == 3:
				for e in around(sim, a.pos, float(a.radius) * 1.15, 20):
					hit(sim, e, float(a.amount) * 1.2, a)
				sim.burst_style = "triton"
				sim.shell_burst.emit(Vector2(a.pos), float(a.radius) * 1.15, int(a.w), false)
				sim.burst_style = ""
			sim.arsenal.remove_at(i)

static func ticks(a: Dictionary, step: float) -> int:
	# How many fixed ticks of `step` this entity has crossed since it last ticked.
	var n: int = 0
	while float(a.tick) <= float(a.age) and float(a.tick) <= float(a.dur):
		a.tick = float(a.tick) + step
		n += 1
	return n

static func bezier(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)

static func track(sim, a: Dictionary) -> void:
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if not e.is_empty():
		a.to = Vector2(e.pos)

static func salvo(sim, a: Dictionary) -> bool:
	var t: float = (float(a.age) - float(a.delay)) / (float(a.dur) - float(a.delay))
	if t < 1.0:
		track(sim, a)
		return false
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if e.is_empty():
		e = nearest(sim, a.to, 70.0, {})
	hit(sim, e, float(a.amount), a, bool(a.crit))
	for other in around(sim, a.to, 50.0, 6):
		if other != e:
			hit(sim, other, float(a.amount) * .6, a)
	sim.burst_style = "salvo"
	sim.shell_burst.emit(Vector2(a.to), 50.0, int(a.w), bool(a.crit))
	sim.burst_style = ""
	return true

static func tide(sim, a: Dictionary) -> void:
	# The Moon raises a tidal bulge: everything inside is dragged back along its course.
	for n in range(ticks(a, .26)):
		var u := Vector2.from_angle(float(a.axis))
		var count: int = 0
		for i in sim.near_indices(a.pos, 135.0):
			var e: Dictionary = sim.enemies[i]
			if count >= 20:
				break
			if bool(e.dead):
				continue
			var rel: Vector2 = Vector2(e.pos) - Vector2(a.pos)
			var along: float = rel.dot(u) / 135.0
			var across: float = rel.dot(u.orthogonal()) / 72.0
			if along * along + across * across > 1.0:
				continue
			count += 1
			var first: bool = not a.has("struck") and int(e.id) == int(a.tid)
			if first:
				a.struck = true
			hit(sim, e, float(a.amount) * (1.0 if first else .3), a, first and bool(a.crit))
			if not bool(e.boss) and not sim.push_back(e, float(e.lifetime) * .012):
				hold(e, .6, .3)
			elif sim.awake(int(a.w), int(a.slot)) and int(a.w) == 1 and int(a.slot) == 0:
				hold(e, .7, 3.0)

static func kessler(sim, a: Dictionary) -> void:
	# A debris ring keeps circling the spot; whatever crosses the band is shredded.
	for n in range(ticks(a, .25)):
		var count: int = 0
		if not sim.grid_ready:
			sim.build_grid()
		for i in sim.near_indices(a.pos, float(a.radius) + 24.0 + float(sim.grid_max_radius) * .5):
			var e: Dictionary = sim.enemies[i]
			if count >= 10:
				break
			if bool(e.dead):
				continue
			var d: float = Vector2(e.pos).distance_to(a.pos)
			if absf(d - float(a.radius)) <= 24.0 + float(e.radius) * .5:
				count += 1
				hit(sim, e, float(a.amount) * .14, a)
				if bool(e.dead) and sim.awake(int(a.w), int(a.slot)) and int(a.w) == 1 and int(a.slot) == 1:
					a.dur = minf(float(a.dur) + .5, float(a.get("dur0", 4.0)) * 2.0)

static func induction(sim, a: Dictionary) -> void:
	# The spike lands after a beat, then a magnetic pulse locks up every system nearby.
	if bool(a.fired) or float(a.age) < .26:
		return
	a.fired = true
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if not e.is_empty() and Vector2(e.pos).distance_to(a.pos) < 140.0:
		hit(sim, e, float(a.amount) * 1.5, a, bool(a.crit))
	var net: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 1 and int(a.slot) == 2
	if net and not e.is_empty():
		e.ind_t = 3.0
	for other in around(sim, a.pos, 112.0, 20):
		if other != e:
			hit(sim, other, float(a.amount) * .5, a)
		hold(other, 0.0, .85)
		if net:
			other.ind_t = 3.0
	sim.burst_style = "induction"
	sim.shell_burst.emit(Vector2(a.pos), 112.0, int(a.w), bool(a.crit))
	sim.burst_style = ""

static func flare(sim, a: Dictionary) -> void:
	# A prominence arcs out of the sphere, bursts on the target and leaves burning plasma.
	if not bool(a.landed):
		if float(a.age) < float(a.fly):
			track(sim, a)
			a.pos = a.to
			return
		a.landed = true
		var e: Dictionary = sim.find_enemy(int(a.tid))
		hit(sim, e, float(a.amount) * 1.2, a, bool(a.crit))
		for other in around(sim, a.pos, 100.0, 24):
			if other != e:
				hit(sim, other, float(a.amount) * .6, a)
		sim.burst_style = "flare"
		sim.shell_burst.emit(Vector2(a.pos), 100.0, int(a.w), bool(a.crit))
		sim.burst_style = ""
	for n in range(ticks(a, .2)):
		for e in around(sim, a.pos, 80.0, 16):
			hit(sim, e, float(a.amount) * .08, a)

static func crystal(sim, a: Dictionary, scan: bool) -> bool:
	# A seed lodges in the hull and grows: slower every moment, then it shatters outward.
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if not bool(a.landed):
		if float(a.age) < float(a.fly):
			track(sim, a)
			return false
		a.landed = true
	if e.is_empty():
		shatter(sim, a, {})
		return true
	a.pos = Vector2(e.pos)
	var grown: float = clampf((float(a.age) - float(a.fly)) / (float(a.dur) - float(a.fly)), 0.0, 1.0)
	if scan:
		hold(e, lerpf(.8, .25, grown), .15)
	for n in range(ticks(a, .25)):
		hit(sim, e, float(a.amount) * .1, a)
	if float(a.age) >= float(a.dur) - .02:
		shatter(sim, a, e)
		return true
	return false

static func shatter(sim, a: Dictionary, host: Dictionary) -> void:
	if a.has("shattered"):
		return
	a.shattered = true
	hit(sim, host, float(a.amount), a, bool(a.crit))
	var rain: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 3 and int(a.slot) == 2 and not bool(a.get("seeded", false))
	var seeded: int = 0
	for other in around(sim, a.pos, 92.0, 10):
		if other != host:
			hit(sim, other, float(a.amount) * .5, a)
			hold(other, .6, 1.0)
			if rain and seeded < 3 and not bool(other.dead):
				seeded += 1
				add(sim, {"kind": "crystal", "w": a.w, "slot": a.slot, "cap": a.cap, "amount": float(a.amount) * .5, "crit": false, "from": Vector2(a.pos), "tid": int(other.id), "to": Vector2(other.pos), "seed": seeded, "hits": {}, "dur": 2.4, "fly": .2, "tick": .2, "landed": false, "pos": Vector2(other.pos), "seeded": true})
	sim.burst_style = "crystal"
	sim.shell_burst.emit(Vector2(a.pos), 92.0, int(a.w), bool(a.crit))
	sim.burst_style = ""
	sim.body_strike.emit("crystal_burst", int(a.w), int(a.slot), Vector2(a.pos), Vector2(a.pos), PackedVector2Array(), bool(a.crit))

static func vortex(sim, a: Dictionary, delta: float, scan: bool) -> void:
	# A dark storm drifts toward the nearest threat; its winds hold back everything inside.
	var chase: Dictionary = nearest(sim, a.pos, 400.0, {})
	if not chase.is_empty():
		var want: Vector2 = (Vector2(chase.pos) - Vector2(a.pos)).limit_length(80.0)
		a.drift = Vector2(a.drift).lerp(want, minf(1.0, delta * 3.0))
		a.pos = Vector2(a.pos) + Vector2(a.drift) * delta
	var n: int = ticks(a, .2)
	if not scan and n == 0:
		return
	var inside: Array[Dictionary] = around(sim, a.pos, float(a.radius), 14)
	for e in inside:
		hold(e, .5, .15)
	for k in range(n):
		for e in inside:
			hit(sim, e, float(a.amount) * .09, a)

static func bola_points(a: Dictionary) -> Array[Vector2]:
	# Pluto and Charon tumble around their shared barycentre as the pair flies.
	var t: float = float(a.age)
	var center: Vector2 = Vector2(a.from) + Vector2(a.dir) * minf(float(a.reach), t * 760.0)
	var spin: Vector2 = Vector2.from_angle(t * 11.0 + float(a.seed))
	var pair: Array[Vector2] = [center - spin * 7.0, center + spin * 46.0]
	return pair

static func bola(sim, a: Dictionary) -> void:
	var pair: Array[Vector2] = bola_points(a)
	for k in range(2):
		for e in around(sim, pair[k], 22.0 + k * 8.0, 8):
			if not a.hits.has(int(e.id)):
				a.hits[int(e.id)] = true
				hit(sim, e, float(a.amount) * 1.15, a, bool(a.crit) and int(e.id) == int(a.tid))
				if sim.awake(int(a.w), int(a.slot)) and int(a.w) == 3 and int(a.slot) == 4 and not bool(e.boss):
					e.bola_lock = true
	if not bool(a.struck) and float(a.age) >= float(a.arrive):
		a.struck = true
		var e: Dictionary = sim.find_enemy(int(a.tid))
		if not e.is_empty() and not a.hits.has(int(e.id)):
			a.hits[int(e.id)] = true
			hit(sim, e, float(a.amount), a, bool(a.crit))

static func record_point(a: Dictionary, u: float) -> Vector2:
	# Out to the target on one side, home on the other: a boomerang loop.
	var axis := Vector2.from_angle(float(a.axis))
	var span: float = float(a.span)
	return Vector2(a.from) + axis * span * sin(PI * u) + axis.orthogonal() * minf(160.0, span * .32) * sin(TAU * u)

static func record(sim, a: Dictionary) -> void:
	var u: float = clampf(float(a.age) / float(a.dur), 0.0, 1.0)
	if u >= .5 and int(a.leg) == 0:
		a.leg = 1
		a.hits = {}
		if not bool(a.struck):
			a.struck = true
			hit(sim, sim.find_enemy(int(a.tid)), float(a.amount) * .6, a, bool(a.crit))
	var at: Vector2 = record_point(a, u)
	var golden: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 4 and int(a.slot) == 0
	for e in around(sim, at, 24.0, 8):
		if not a.hits.has(int(e.id)):
			a.hits[int(e.id)] = true
			if golden and not bool(e.boss):
				sim.golden_marks[int(e.id)] = float(a.amount) * .6
			hit(sim, e, float(a.amount) * .6, a)

static func magnify(sim, a: Dictionary) -> void:
	# Lensed space: anything inside takes more from every gun.
	var ring: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 4 and int(a.slot) == 3
	for n in range(ticks(a, .3)):
		var inside: Array[Dictionary] = around(sim, a.pos, float(a.radius), 30)
		for e in inside:
			e.amp_t = .45
		if ring:
			var lost: bool = false
			for id in a.get("lensed", []):
				var gone: Dictionary = sim.find_enemy(int(id))
				if gone.is_empty() or bool(gone.dead):
					lost = true
			if lost:
				var next: Dictionary = nearest(sim, a.pos, 600.0, {})
				if not next.is_empty():
					a.pos = Vector2(next.pos)
					inside = around(sim, a.pos, float(a.radius), 30)
			var ids: Array = []
			for e in inside:
				ids.append(int(e.id))
			a.lensed = ids

static func trisolar_points(a: Dictionary) -> Array[Vector2]:
	# The figure-eight three-body orbit; after a beat it turns chaotic and one sun is flung out.
	var t: float = float(a.age)
	var s: float = t * 4.2
	var out: Array[Vector2] = []
	var chaos: float = maxf(0.0, t - 1.3)
	var rot := Transform2D(float(a.spin), Vector2.ZERO)
	for k in range(3):
		var phase: float = s + k * TAU / 3.0
		var p := Vector2(sin(phase), sin(phase) * cos(phase)) * Vector2(92.0, 120.0)
		p += Vector2(sin(t * 7.3 + k * 2.0), cos(t * 5.1 + k)) * chaos * chaos * 40.0
		if k == int(a.eject) and chaos > 0.0:
			p += Vector2.from_angle(k * 2.1 + float(a.spin)) * chaos * chaos * 420.0
		out.append(Vector2(a.pos) + rot * p)
	return out

static func trisolar(sim, a: Dictionary) -> void:
	var suns: Array[Vector2] = trisolar_points(a)
	var chaos: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 5 and int(a.slot) == 0
	for n in range(ticks(a, .15)):
		for p in suns:
			for e in around(sim, p, 28.0, 6):
				hit(sim, e, float(a.amount) * .1, a)
		if chaos:
			var c: Vector2 = (suns[0] + suns[1] + suns[2]) / 3.0
			for e in around(sim, c, 80.0, 12):
				if Geometry2D.is_point_in_polygon(e.pos, PackedVector2Array(suns)):
					hold(e, -.5, 1.0)

static func hound(sim, a: Dictionary, delta: float) -> bool:
	# The white dwarf pounces from threat to threat, each leap a little weaker.
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if not e.is_empty():
		a.to = Vector2(e.pos)
	a.hop_t = float(a.hop_t) + delta
	if float(a.hop_t) < float(a.hop_len):
		return false
	var scent: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 5 and int(a.slot) == 1
	hit(sim, e, float(a.amount) * pow(.85, int(a.hop)) * (1.5 if scent and not e.is_empty() and bool(e.elite) else 1.0), a, bool(a.crit) and int(a.hop) == 0)
	a.trail.append(a.to)
	a.hop = int(a.hop) + 1
	if int(a.hop) >= 6:
		return true
	var next: Dictionary = nearest(sim, a.to, 260.0, a.hits)
	if scent:
		for x in around(sim, a.to, 360.0, 24):
			if bool(x.elite) and not a.hits.has(int(x.id)):
				next = x
				break
	if next.is_empty():
		return true
	a.hits[int(next.id)] = true
	a.hop_from = a.to
	a.tid = int(next.id)
	a.hop_t = 0.0
	a.hop_len = maxf(.1, Vector2(a.to).distance_to(next.pos) / 1500.0)
	return false

static func loom(sim, a: Dictionary, scan: bool) -> void:
	# Vega weaves a net over the spot, then pulls it shut on whatever it caught.
	var t: float = float(a.age)
	if t < 1.3:
		if not scan:
			return
		for e in around(sim, a.pos, float(a.radius), 24):
			hold(e, .4, .15)
		return
	if a.caught.is_empty() and not bool(a.done):
		for e in around(sim, a.pos, float(a.radius), 16):
			a.caught.append(int(e.id))
			hold(e, 0.0, .65)
	if not bool(a.done) and t >= 1.78:
		a.done = true
		var bridge: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 5 and int(a.slot) == 3
		for id in a.caught:
			var e: Dictionary = sim.find_enemy(int(id))
			if bridge and not e.is_empty():
				sim.gather(e, Vector2(a.pos), .8)
			hit(sim, e, float(a.amount) * (1.0 if int(id) == int(a.tid) else .9), a, bool(a.crit) and int(id) == int(a.tid))
		sim.burst_style = "loom"
		sim.shell_burst.emit(Vector2(a.pos), 40.0, int(a.w), bool(a.crit))
		sim.burst_style = ""

static func pulsetrain(sim, a: Dictionary, delta: float) -> bool:
	# Eight radio pulses in strict rhythm; each one breaks on the first threat it meets.
	var any: bool = false
	for p in a.pulses:
		if not bool(p.alive):
			continue
		var t: float = float(a.age) - float(p.t0)
		if t < 0.0:
			any = true
			continue
		p.pos = Vector2(a.from) + Vector2(a.dir) * t * 1050.0
		if t * 1050.0 > 1150.0:
			p.alive = false
			continue
		any = true
		var e: Dictionary = nearest(sim, p.pos, 26.0, {})
		if not e.is_empty():
			p.alive = false
			p.hit_at = float(a.age)
			hit(sim, e, float(a.amount) * .32, a, bool(a.crit) and float(p.t0) == 0.0)
	return not any and float(a.age) > .9

static func infall(sim, a: Dictionary) -> void:
	# A dozen small galaxies fall into the cluster's centre and merge in one flash.
	var t: float = clampf(float(a.age) / float(a.fall), 0.0, 1.0)
	if t < 1.0:
		var r: float = 236.0 * (1.0 - t * t)
		for b in a.bits:
			var at: Vector2 = Vector2(a.pos) + Vector2.from_angle(float(b.ang) + t * 1.4) * r
			for e in around(sim, at, 22.0, 4):
				if not a.hits.has(int(e.id)):
					a.hits[int(e.id)] = true
					hit(sim, e, float(a.amount) * .5, a)
	elif not bool(a.merged):
		a.merged = true
		for e in around(sim, a.pos, 72.0, 16):
			hit(sim, e, float(a.amount) * 1.6, a, bool(a.crit))
		if sim.awake(int(a.w), int(a.slot)) and int(a.w) == 7 and int(a.slot) == 2:
			sim.wells.append({"kind": "gravity", "pos": Vector2(a.pos), "age": 0.0, "dur": 2.0, "radius": 70.0, "tick": 0.0, "step": 0.2, "damage": float(a.amount) * .1, "coverage": int(a.cap), "weapon": int(a.w), "stage": int(a.w), "slot": int(a.slot)})
		sim.burst_style = "infall"
		sim.shell_burst.emit(Vector2(a.pos), 72.0, int(a.w), bool(a.crit))
		sim.burst_style = ""

static func darkmine(sim, a: Dictionary, sense: bool) -> bool:
	# Unseen mass waits on the path; the first threat to brush it sets off the annihilation.
	if float(a.boom) >= 0.0:
		return float(a.age) - float(a.boom) > .55
	if float(a.age) < float(a.arm) or not sense:
		return false
	var e: Dictionary = nearest(sim, a.pos, 34.0, {})
	if e.is_empty():
		return false
	a.boom = float(a.age)
	a.dur = maxf(float(a.dur), float(a.age) + .6)
	var halo: bool = sim.awake(int(a.w), int(a.slot)) and int(a.w) == 7 and int(a.slot) == 3
	for other in around(sim, a.pos, 72.0, 14):
		hit(sim, other, float(a.amount), a, bool(a.crit))
		if halo and not bool(other.dead):
			other.dm_t = 5.0
	sim.burst_style = "darkmine"
	sim.shell_burst.emit(Vector2(a.pos), 72.0, int(a.w), bool(a.crit))
	sim.burst_style = ""
	return false

static func wall(sim, a: Dictionary, scan: bool) -> void:
	# A filament of galaxies rises across the path and holds whatever runs into it.
	var n_ticks: int = ticks(a, .3)
	if not scan and n_ticks == 0:
		return
	var rise: float = minf(1.0, float(a.age) / .3)
	var n: Vector2 = a.normal
	var p0: Vector2 = Vector2(a.pos) - n * float(a.half) * rise
	var p1: Vector2 = Vector2(a.pos) + n * float(a.half) * rise
	var touching: Array[Dictionary] = []
	if not sim.grid_ready:
		sim.build_grid()
	for i in sim.near_indices(a.pos, float(a.half) + 16.0 + float(sim.grid_max_radius) * .5):
		var e: Dictionary = sim.enemies[i]
		if touching.size() >= 16:
			break
		if bool(e.dead):
			continue
		if Geometry2D.get_closest_point_to_segment(e.pos, p0, p1).distance_to(e.pos) <= 16.0 + float(e.radius) * .5:
			touching.append(e)
			hold(e, 0.0, .15)
			if sim.awake(int(a.w), int(a.slot)) and int(a.w) == 8 and int(a.slot) == 0:
				e.wall_t = .5
	for k in range(n_ticks):
		for e in touching:
			hit(sim, e, float(a.amount) * .2, a)

static func quasar(sim, a: Dictionary, scan: bool) -> void:
	# An accretion disc spins up on the spot, then fires twin jets out of its poles.
	if float(a.age) < 1.0:
		var n_ticks: int = ticks(a, .25)
		if not scan and n_ticks == 0:
			return
		var inside: Array[Dictionary] = around(sim, a.pos, float(a.radius), 16)
		for e in inside:
			hold(e, .6, .15)
		for n in range(n_ticks):
			for e in inside:
				hit(sim, e, float(a.amount) * .1, a)
		return
	if bool(a.jet):
		return
	a.jet = true
	var axis := Vector2.from_angle(float(a.tilt))
	var target: Dictionary = sim.find_enemy(int(a.tid))
	hit(sim, target, float(a.amount), a, bool(a.crit))
	var count: int = 0
	if not sim.grid_ready:
		sim.build_grid()
	for i in sim.near_indices(a.pos, 241.0 + float(sim.grid_max_radius) * .5):
		var e: Dictionary = sim.enemies[i]
		if count >= (99999 if sim.awake(int(a.w), int(a.slot)) and int(a.w) == 8 and int(a.slot) == 2 else 20):
			break
		if bool(e.dead) or e == target:
			continue
		var rel: Vector2 = Vector2(e.pos) - Vector2(a.pos)
		if absf(rel.dot(axis)) <= 215.0 and absf(rel.dot(axis.orthogonal())) <= 26.0 + float(e.radius) * .5:
			count += 1
			hit(sim, e, float(a.amount) * 1.2, a)
	sim.body_strike.emit("quasar_jet", int(a.w), int(a.slot), Vector2(a.pos), Vector2(a.pos) + axis * 215.0, PackedVector2Array(), bool(a.crit))

static func chrono(sim, a: Dictionary, scan: bool) -> void:
	# Time nearly stops inside the anchor; when it lets go, everything it held pays at once.
	if not scan:
		return
	for e in around(sim, a.pos, float(a.radius), 18):
		hold(e, .15, .15)
		a.inside[int(e.id)] = true

static func chrono_snap(sim, a: Dictionary) -> void:
	var count: int = 0
	for id in a.inside:
		if count >= 18:
			break
		var e: Dictionary = sim.find_enemy(int(id))
		if e.is_empty():
			continue
		count += 1
		var rewind: float = 2.0 if sim.awake(int(a.w), int(a.slot)) and int(a.w) == 9 and int(a.slot) == 0 else 1.0
		hit(sim, e, float(a.amount) * 1.3 * rewind, a, bool(a.crit) and int(id) == int(a.tid))
	sim.body_strike.emit("chrono_snap", int(a.w), int(a.slot), Vector2(a.pos), Vector2(a.pos), PackedVector2Array(), bool(a.crit))

static func ghost(sim, a: Dictionary) -> void:
	# The hijacked threat turns round and rams its own formation.
	if bool(a.failed):
		return
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if e.is_empty():
		a.dur = float(a.age)
		return
	a.pos = Vector2(e.pos)
	hold(e, -2.4, .2)
	if a.trail.size() == 0 or Vector2(a.trail[a.trail.size() - 1]).distance_to(e.pos) > 10.0:
		a.trail.append(e.pos)
		if a.trail.size() > 18:
			a.trail.remove_at(0)
	for other in around(sim, e.pos, float(e.radius) + 18.0, 6):
		if other != e and not a.hits.has(int(other.id)):
			a.hits[int(other.id)] = true
			hit(sim, other, float(a.amount) * .9, a)
			hold(other, 0.0, .3)

static func ghost_end(sim, a: Dictionary) -> void:
	if bool(a.failed):
		return
	var e: Dictionary = sim.find_enemy(int(a.tid))
	if not e.is_empty():
		e.erase("ghost")
		e.ar_t = 0.0
		hit(sim, e, float(a.amount) * 1.6, a, bool(a.crit))
	for other in around(sim, a.pos, 70.0, 12):
		if other != e:
			hit(sim, other, float(a.amount) * .8, a)
	sim.burst_style = "ghost"
	sim.shell_burst.emit(Vector2(a.pos), 70.0, int(a.w), bool(a.crit))
	sim.burst_style = ""

static func goo(sim, a: Dictionary, delta: float) -> bool:
	# Self-copying nanites eat the hull and jump to the next ship whenever they can.
	var hosts: Dictionary = a.hosts
	var living: int = 0
	for id in hosts.keys():
		var since: float = float(a.age) - float(hosts[id])
		var e: Dictionary = sim.find_enemy(int(id))
		if since > 3.0 or e.is_empty():
			continue
		living += 1
	for n in range(ticks(a, .25)):
		for id in hosts.keys():
			if float(a.age) - float(hosts[id]) <= 3.0:
				var grow: float = pow(1.1, maxi(0, hosts.size() - 1)) if sim.awake(int(a.w), int(a.slot)) and int(a.w) == 9 and int(a.slot) == 2 else 1.0
				hit(sim, sim.find_enemy(int(id)), float(a.amount) * .17 * grow, a)
	a.spread = float(a.spread) - delta
	if float(a.spread) <= 0.0 and hosts.size() < 9:
		a.spread = .45
		for id in hosts.keys():
			var from: Dictionary = sim.find_enemy(int(id))
			if from.is_empty() or float(a.age) - float(hosts[id]) > 3.0:
				continue
			var next: Dictionary = nearest(sim, from.pos, 95.0, hosts)
			if not next.is_empty():
				hosts[int(next.id)] = float(a.age)
				a.links.append({"a": Vector2(from.pos), "b": Vector2(next.pos), "t": float(a.age)})
				break
	return living == 0 and float(a.age) > .3
