extends RefCounted
# Colossal threats' signature moves. A big move winds up on a glowing part of the boss; only fire
# on that part (clicked: every gun focuses on it) fills the break meter, an ultimate breaks it at
# once. A break opens the boss (stunned, countdown held, double damage);
# a move that lands hurts the defense by the tier's share. Phases: chapter 1 one, 2-7 two,
# 8-10 three. Bosses without a signature move keep their old single skill.
# Satellites ring the field from every side and close in with the boss on the same countdown;
# each throws its own share of a big move, so shooting one down silences its side.
const TIER_HIT: Array[float] = [15.0, 15.0, 15.0, 25.0, 25.0, 25.0, 25.0, 35.0, 35.0, 35.0]
const BREAK_SHARE: float = .06       # share of the boss's health to deal to the part in the windup
const OPEN_TIME: float = 3.0         # the opening after a break: no approach, no countdown, x2 damage
const OPEN_DAMAGE: float = 2.0
const PHASE_TRANSFORM: float = 1.0   # small and middle tiers; the top tier gets a longer scene
# Per chapter: the moves it rotates through, and the move that replaces its signature in later phases.
const MOVES: Dictionary = {
	1: {"rotation": ["tidal_tear", "tidal_shield", "tidal_tear"], "phase2": {"tidal_tear": "tidal_tear3"}, "sats": 2},
}
const BIG: Array[String] = ["tidal_tear", "tidal_tear3"]
const PHASE_NAMES: Dictionary = {1: ["", "熔岩核心"]}
const CHUNK_RING: int = 6        # crust chunks thrown by one tidal tear
const CHUNK_WAVE: int = 5        # per wave once the core is bare (three waves)
const CHUNK_GAP: float = .55
const SAT_HP: float = .1           # a satellite's health as a share of the boss's
const SAT_CHUNKS: int = 3          # crust a satellite throws with each tidal tear
const SAT_STOP: float = 150.0      # how close to the defense the ring tightens
const CHUNK_HP: float = .08        # each chunk's health as a share of the boss's: breaking is the answer

const FIRST_MOVE: float = 4.0       # seconds into the fight before a signature boss's first move

static func has_moves(stage: int) -> bool:
	return MOVES.has(stage)

static func phases(stage: int) -> int:
	return 1 if stage == 0 else (2 if stage <= 6 else 3)

static func phase(ctx: RefCounted) -> int:
	var boss: Dictionary = ctx.boss_actor()
	if boss.is_empty():
		return 1
	var share: float = float(boss.hp) / maxf(1.0, ctx.boss_max_hp())
	match phases(ctx.stage):
		1: return 1
		2: return 2 if share < .5 else 1
		_: return 3 if share < 1.0 / 3.0 else (2 if share < 2.0 / 3.0 else 1)

static func phase_name(stage: int, p: int) -> String:
	var names: Array = PHASE_NAMES.get(stage, [])
	return str(names[p - 1]) if p - 1 < names.size() else ""

static func next_skill(ctx: RefCounted) -> String:
	if not has_moves(ctx.stage):
		return ctx.BOSS_SKILLS[mini(ctx.stage, ctx.BOSS_SKILLS.size() - 1)]
	var m: Dictionary = MOVES[ctx.stage]
	var rotation: Array = m.rotation
	var kind: String = str(rotation[ctx.boss_moves_used % rotation.size()])
	ctx.boss_moves_used += 1
	if phase(ctx) >= 2 and m.get("phase2", {}).has(kind):
		kind = str(m.phase2[kind])
	return kind

static func is_big(kind: String) -> bool:
	return kind in BIG

static func break_need(ctx: RefCounted, kind: String) -> float:
	return ctx.boss_max_hp() * (BREAK_SHARE if is_big(kind) else ctx.SKILL_BREAK_SHARE)

static func break_progress(ctx: RefCounted) -> float:
	# 0..1 of the current windup's break meter.
	var sk: Dictionary = ctx.skill
	var boss: Dictionary = ctx.boss_actor()
	if sk.is_empty() or boss.is_empty() or str(sk.phase) != "windup":
		return 0.0
	var dealt: float = float(sk.get("part_dealt", 0.0)) if is_big(str(sk.kind)) else float(sk.hp) - float(boss.hp)
	return clampf(dealt / maxf(1.0, break_need(ctx, str(sk.kind))), 0.0, 1.0)

static func part_point(ctx: RefCounted, boss: Dictionary) -> Vector2:
	# The charging part faces the defense.
	var to_core: Vector2 = (ctx.defense_position() - Vector2(boss.pos)).normalized()
	return Vector2(boss.pos) + to_core * float(boss.radius) * 1.12

static func part_radius(boss: Dictionary) -> float:
	return maxf(34.0, float(boss.radius) * .45)

static func charging_big(ctx: RefCounted) -> bool:
	return not ctx.skill.is_empty() and str(ctx.skill.phase) == "windup" and is_big(str(ctx.skill.kind))

static func part_focused(ctx: RefCounted) -> bool:
	# Every gun is on the glowing part: clicked, and the move still winding up.
	return charging_big(ctx) and bool(ctx.skill.get("part", false))

static func select_part(ctx: RefCounted, point: Vector2) -> bool:
	# Clicking the glowing part focuses every gun on it.
	var boss: Dictionary = ctx.boss_actor()
	if boss.is_empty() or not charging_big(ctx) or point.distance_to(part_point(ctx, boss)) > part_radius(boss):
		return false
	ctx.skill["part"] = true
	ctx.priority_id = int(boss.id)
	ctx.focus_shots(boss)
	return true

static func on_boss_damage(ctx: RefCounted, amount: float) -> float:
	# Returns the damage after the opening's bonus; fire on the selected part fills the meter.
	if ctx.boss_open > 0.0:
		amount *= OPEN_DAMAGE
	var sk: Dictionary = ctx.skill
	if not sk.is_empty() and str(sk.phase) == "windup" and bool(sk.get("part", false)):
		sk["part_dealt"] = float(sk.get("part_dealt", 0.0)) + amount
	return amount

static func can_break(kind: String, breakable: Array) -> bool:
	return is_big(kind) or kind in breakable

static func on_break(ctx: RefCounted, kind: String) -> void:
	if is_big(kind):
		ctx.boss_breaks += 1
	ctx.boss_open = OPEN_TIME

static func on_windup(ctx: RefCounted, kind: String) -> void:
	if is_big(kind):
		ctx.boss_bigs += 1

static func tick(ctx: RefCounted, delta: float) -> void:
	if ctx.boss_open > 0.0:
		ctx.boss_open = maxf(0.0, ctx.boss_open - delta)
		ctx.boss_penalty -= delta  # the countdown holds while the boss reels
	watch_sats(ctx)
	var p: int = phase(ctx)
	if p > ctx.boss_phase:
		ctx.boss_phase = p
		if phases(ctx.stage) >= 2:
			ctx.boss_skill.emit("phase", str(p), ctx.boss_actor().pos)

static func sat_count(stage: int) -> int:
	return int(MOVES.get(stage, {}).get("sats", 0))

static func sats(ctx: RefCounted) -> Array:
	var out: Array = []
	for e in ctx.enemies:
		if e.has("sat") and not bool(e.dead):
			out.append(e)
	return out

static func spawn_sats(ctx: RefCounted, boss: Dictionary) -> void:
	# Evenly round the defense, the boss's own bearing left out, from the field's edge inward.
	var n: int = sat_count(ctx.stage)
	var core: Vector2 = ctx.defense_position()
	var top: float = (Vector2(boss.pos) - core).angle()
	for i in range(n):
		var a: float = top + (i + 1) * TAU / (n + 1)
		var dir := Vector2.from_angle(a)
		var origin: Vector2 = edge_along(ctx, core, dir)
		ctx.serial += 1
		var e: Dictionary = ctx.enemy_pool.pop_back() if not ctx.enemy_pool.is_empty() else {}
		e.clear()
		var hp: float = ctx.boss_max_hp() * SAT_HP
		e.merge({"id": ctx.serial, "pos": origin, "start": origin, "end": core + dir * SAT_STOP, "age": 0.0, "lifetime": float(boss.lifetime), "members": 1, "initial_members": 1, "unit_hp": hp, "hp": hp, "kind": "escort", "escort": ctx.stage, "sat": i, "elite": true, "seed": 4100 + i * 37, "reserved": 0.0, "radius": 30.0, "boss": false, "dead": false})
		ctx.enemies.append(e)
		ctx.enemies_by_id[int(e.id)] = e

static func edge_along(ctx: RefCounted, from: Vector2, dir: Vector2) -> Vector2:
	# Where a ray from the defense leaves the field, pulled a little inside.
	var r: Rect2 = ctx.spawn_rect.grow(-30.0)
	var t: float = INF
	if absf(dir.x) > .0001:
		t = minf(t, ((r.end.x if dir.x > 0 else r.position.x) - from.x) / dir.x)
	if absf(dir.y) > .0001:
		t = minf(t, ((r.end.y if dir.y > 0 else r.position.y) - from.y) / dir.y)
	return from + dir * t

static func watch_sats(ctx: RefCounted) -> void:
	# A satellite that is gone (shot down) is announced once, where it last flew.
	var boss: Dictionary = ctx.boss_actor()
	if boss.is_empty() or sat_count(ctx.stage) == 0:
		return
	var seen: Dictionary = boss.get("sat_seen", {})
	var now: Dictionary = {}
	for s in sats(ctx):
		now[str(int(s.sat))] = [s.pos.x, s.pos.y]  # plain numbers: the boss is saved as JSON
	for key in seen:
		if not now.has(key):
			ctx.boss_skill.emit("sat_down", key, Vector2(float(seen[key][0]), float(seen[key][1])))
	boss["sat_seen"] = now

static func chunk_hit(ctx: RefCounted) -> float:
	# The move's full blow is spread over the boss's ring and every satellite's share at full
	# strength, so a satellite shot down takes its share with it.
	var full: int = CHUNK_RING + SAT_CHUNKS * sat_count(ctx.stage)
	return TIER_HIT[ctx.stage] / float(full)

static func fire(ctx: RefCounted, kind: String, boss: Dictionary) -> void:
	match kind:
		"tidal_tear":
			throw_chunks(ctx, boss, CHUNK_RING, chunk_hit(ctx), 0)
			for s in sats(ctx):
				throw_from(ctx, s, SAT_CHUNKS, chunk_hit(ctx), 0)
		"tidal_tear3":
			ctx.skill["waves"] = 1
			throw_chunks(ctx, boss, CHUNK_WAVE, chunk_hit(ctx) * 1.2 * CHUNK_RING / (CHUNK_WAVE * 3), 0)
			for s in sats(ctx):
				throw_from(ctx, s, SAT_CHUNKS, chunk_hit(ctx) * 1.2 / 3.0, 0)

static func active_tick(ctx: RefCounted, boss: Dictionary) -> void:
	# Later waves of a three-wave throw.
	var sk: Dictionary = ctx.skill
	if str(sk.kind) != "tidal_tear3":
		return
	var waves: int = int(sk.get("waves", 1))
	if waves < 3 and float(sk.age) >= CHUNK_GAP * waves:
		sk["waves"] = waves + 1
		throw_chunks(ctx, boss, CHUNK_WAVE, chunk_hit(ctx) * 1.2 * CHUNK_RING / (CHUNK_WAVE * 3), waves)
		for s in sats(ctx):
			throw_from(ctx, s, SAT_CHUNKS, chunk_hit(ctx) * 1.2 / 3.0, waves)

static func throw_from(ctx: RefCounted, sat: Dictionary, count: int, hit: float, wave: int) -> void:
	# A satellite's share of the tear, from its own side of the field.
	var core: Vector2 = ctx.defense_position()
	var from: Vector2 = Vector2(sat.pos) + (core - Vector2(sat.pos)).normalized() * float(sat.radius)
	launch(ctx, from, core, float(sat.radius) * 1.6, count, hit, wave)

static func throw_chunks(ctx: RefCounted, boss: Dictionary, count: int, hit: float, wave: int) -> void:
	# Crust torn off the tidal bulge, flung at the defense. Each one shot down is a hit not taken.
	launch(ctx, part_point(ctx, boss), ctx.defense_position(), float(boss.radius), count, hit, wave)

static func launch(ctx: RefCounted, from: Vector2, core: Vector2, size: float, count: int, hit: float, wave: int) -> void:
	var facing: float = (core - from).angle()
	var side: Vector2 = Vector2.from_angle(facing).orthogonal()
	for i in range(count):
		ctx.serial += 1
		var e: Dictionary = ctx.enemy_pool.pop_back() if not ctx.enemy_pool.is_empty() else {}
		e.clear()
		var spread: float = (i - (count - 1) * .5) / maxf(1.0, count - 1) * 1.1 + (wave - 1) * .12
		var origin: Vector2 = from + Vector2.from_angle(facing + spread * 1.6) * size * .35
		var end: Vector2 = core + Vector2.from_angle(facing + PI + spread * .9) * 46.0
		var unit_hp: float = ctx.boss_max_hp() * CHUNK_HP  # sized to the boss, so any loadout feels it
		# Each chunk swings wide to its own side before it falls, clear of the boss's glare.
		var swing: Vector2 = side * spread * size * 4.2
		e.merge({"id": ctx.serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": ctx.rng.randf_range(2.1, 2.5) + wave * .12, "members": 1, "initial_members": 1, "unit_hp": unit_hp, "hp": unit_hp, "kind": "escort", "escort": ctx.stage, "crust": true, "toss": swing, "hit": hit, "elite": false, "seed": ctx.rng.randi_range(1, 99999), "reserved": 0.0, "radius": 18.0, "boss": false, "dead": false})
		ctx.enemies.append(e)
		ctx.enemies_by_id[int(e.id)] = e

static func approach(ctx: RefCounted, boss: Dictionary) -> void:
	# The colossus looms larger as it closes in.
	if not boss.has("r0"):
		boss["r0"] = float(boss.radius)
	var k: float = clampf(float(boss.age) / maxf(1.0, float(boss.lifetime)), 0.0, 1.0)
	boss.radius = float(boss.r0) * (1.0 + .3 * smoothstep(.35, 1.0, k))
