extends RefCounted
# Chapters 7-10 (stages 6-9) ask for the player's hand:
# - Core overload (from chapter 2): charges from time and kills; 5 s of double fire rate for every
#   gun, turret and body, and it bursts bastion shields. Charged, a lever slides out for
#   LEVER_WINDOW s (core_lever.gd): haul it, or E and a five-key code. Missed, it keeps its charge
#   and comes back after Machines.MISS_WAIT s.
# - One new threat per chapter, spawned on a beat during waves (fewer in boss fights):
#   jammer (stage 6) hovers and silences the nearest main gun until shot down;
#   bastion (7) hovers and shields threats around it (80% less damage) until it falls or an
#   overload bursts it; runner (8) shows a warning line, then dashes at the core and hits hard;
#   rift (9) hovers and keeps releasing small threats until it is closed.
#   Hoverers move on after HOVER_TIME so a wave can never stall on them.
# - Colossus weak points (stages 6+): every WEAK_EVERY s three points light on the rim for
#   WEAK_TIME s; each click takes WEAK_SHARE of the boss (double in an overload), all three
#   break its skill and stun it (the countdown pauses).
# - Chapters 3-6 (stages 2-5) preview one threat each, weakened (half as often, half as tough,
#   half the rift's brood): runner, jammer, bastion, rift. No overload or weak points yet.
# Presentation lives in battlefield.gd; state lives on the sim (combat.gd) and is saved.

const FIRST_STAGE := 6
const Machines = preload("res://scripts/machines.gd")
const OVERLOAD_TIME := 5.0
const OVERLOAD_CHARGE := 25.0   # seconds of fighting for a full charge (kills speed it up)
const OVERLOAD_PER_KILL := 0.004
const OVERLOAD_COOLDOWN := 30.0
const OVERLOAD_STAGE := 1
const LEVER_WINDOW := 8.0
const CODE_LENGTH := 5
const KNOCK_COOLDOWN := 6.0
const KNOCK_RADIUS := 200.0
const KNOCK_PUSH := 1.6
const KNOCK_TOUCH := 36.0
const EXECUTE_WAIT := 2.0
const KIND_OF_STAGE: Array[String] = ["jammer", "bastion", "runner", "rift"]
const PREVIEW_OF_STAGE := {2: "runner", 3: "jammer", 4: "bastion", 5: "rift"}
const PREVIEW_EVERY := 2.0
const PREVIEW_HP := 0.5
const NAMES := {"jammer": "干扰体", "bastion": "护盾母舰", "runner": "突袭者", "rift": "裂隙"}
# Toughness in seconds of the defense's whole nominal fire: they scale with the player's power
# (wave HP climbs threefold a wave, so a share of the boss would be unkillable early on).
const HP_SECONDS := {"jammer": 3.0, "bastion": 4.0, "runner": 0.6, "rift": 5.0}
const EVERY := {"jammer": 15.0, "bastion": 17.0, "runner": 11.0, "rift": 22.0}
const MAX_ALIVE := {"jammer": 2, "bastion": 2, "runner": 3, "rift": 1}
const HOVER_AT := 0.5
const HOVER_TIME := 26.0
const BASTION_RADIUS := 150.0
const BASTION_CUT := 0.2
const RUNNER_WARN := 1.5
const RUNNER_DASH := 1.6
const RUNNER_BREACH := 2.5
const RIFT_EVERY := 1.6
const RIFT_CHILDREN := 26
const WEAK_EVERY := 10.0
const WEAK_TIME := 3.0
const WEAK_SHARE := 0.04
const WEAK_STUN := 1.5
const WEAK_PICK := 30.0

static func kind_now(ctx: RefCounted) -> String:
	var i: int = int(ctx.stage) - FIRST_STAGE
	if i < 0:
		return str(PREVIEW_OF_STAGE.get(int(ctx.stage), ""))
	return KIND_OF_STAGE[i] if i < KIND_OF_STAGE.size() else ""

static func preview(ctx: RefCounted) -> bool:
	# Chapters 3-6 meet the late threats in a weaker form.
	return int(ctx.stage) < FIRST_STAGE

# --- overload ---

static func overload_open(ctx: RefCounted) -> bool:
	return int(ctx.stage) >= OVERLOAD_STAGE

static func lever_open(ctx: RefCounted) -> bool:
	# The core knock comes with the chapter; the lever has to be bought on the Defense Circuit.
	# The developer's button charges it outright, which only ever brings out that one pull.
	return overload_open(ctx) and (ctx.proto.fx("rig_on_lever") > 0.0 or (bool(ctx.machines_all) and float(ctx.overload_charge) >= 1.0))

static func overload_ready(ctx: RefCounted) -> bool:
	return lever_open(ctx) and float(ctx.overload_charge) >= 1.0 and float(ctx.overload_t) <= 0.0 and float(ctx.overload_cd) <= 0.0 and ctx.mode in ["wave", "boss"] and not ctx.paused

static func fire_overload(ctx: RefCounted) -> bool:
	if not overload_ready(ctx):
		return false
	ctx.overload_t = overload_time(ctx) * float(ctx.machine_power)
	ctx.overload_charge = 0.0
	ctx.lever_wait = 0.0
	# Bastion shields cannot hold against it.
	for e in ctx.enemies:
		if str(e.get("special", "")) == "bastion" and not bool(e.dead):
			e["shield_down"] = true
	ctx.late_event.emit("overload", Vector2(ctx.defense_position()))
	return true

static func overload_time(ctx: RefCounted) -> float:
	return OVERLOAD_TIME + ctx.proto.fx("rig_up_lever")

static func overload_cooldown(ctx: RefCounted) -> float:
	return OVERLOAD_COOLDOWN * (1.0 - ctx.proto.fx("rig_cd_lever"))

static func fire_rate(ctx: RefCounted) -> float:
	return (2.0 if float(ctx.overload_t) > 0.0 else 1.0) * Machines.fire_rate(ctx)

static func tick_lever(ctx: RefCounted, delta: float) -> void:
	# In real seconds, and never while a hand is on it.
	if not overload_ready(ctx) or bool(ctx.lever_busy):
		return
	ctx.lever_wait = float(ctx.lever_wait) + delta
	if float(ctx.lever_wait) >= LEVER_WINDOW:
		ctx.lever_wait = 0.0
		if int(ctx.auto_ops) >= 1:
			# Left alone, it throws itself, at the auto share.
			ctx.machine_power = ctx.AUTO_POWER
			fire_overload(ctx)
			ctx.machine_power = 1.0
			ctx.late_event.emit("lever_auto", Vector2(ctx.defense_position()))
			return
		ctx.overload_cd = Machines.MISS_WAIT
		ctx.late_event.emit("lever_lost", Vector2(ctx.defense_position()))

static func new_code() -> Array[int]:
	var keys: Array[int] = []
	for i in range(CODE_LENGTH):
		keys.append(randi() % 4)
	return keys

# --- the core knock and the last blow ---

static func knock_core(ctx: RefCounted) -> bool:
	if not overload_open(ctx) or float(ctx.knock_cd) > 0.0:
		return false
	ctx.knock_cd = KNOCK_COOLDOWN
	var at: Vector2 = ctx.defense_position()
	for e in ctx.enemies:
		if bool(e.dead) or bool(e.boss) or Vector2(e.pos).distance_squared_to(at) > KNOCK_RADIUS * KNOCK_RADIUS:
			continue
		if not ctx.push_back(e, KNOCK_PUSH):
			ctx.BodyArsenal.hold(e, .5, 1.0)
	ctx.late_event.emit("knock", at)
	return true

static func execute(ctx: RefCounted) -> void:
	# The colossus has been held at its last sliver: this is the blow that ends it.
	ctx.execute_t = 0.0
	ctx.execute_fire = true
	var boss: Dictionary = ctx.boss_actor()
	if not boss.is_empty() and not bool(boss.dead):
		ctx.apply_damage(boss, float(boss.hp) * 2.0 + 1.0, 1, 0)
	ctx.execute_fire = false

# --- per tick ---

static func update(ctx: RefCounted, delta: float) -> void:
	ctx.knock_cd = maxf(0.0, float(ctx.knock_cd) - delta)
	if float(ctx.overload_t) > 0.0:
		ctx.overload_t = maxf(0.0, float(ctx.overload_t) - delta)
		if float(ctx.overload_t) <= 0.0:
			ctx.overload_cd = overload_cooldown(ctx)
	elif lever_open(ctx) and ctx.mode in ["wave", "boss"]:
		if float(ctx.overload_cd) > 0.0:
			ctx.overload_cd = maxf(0.0, float(ctx.overload_cd) - delta)
		elif float(ctx.overload_charge) < 1.0:
			var charge: float = minf(1.0, float(ctx.overload_charge) + delta / (OVERLOAD_CHARGE * (1.0 - ctx.proto.fx("rig_cd_lever"))) + float(ctx.late_kills) * OVERLOAD_PER_KILL)
			# Two on the field already: it waits its turn, a hair short of full.
			ctx.overload_charge = charge if charge < 1.0 or Machines.room(ctx) else .999
	Machines.update(ctx, delta)
	ctx.late_kills = 0
	update_stun(ctx, delta)
	if kind_now(ctx) == "" or ctx.mode not in ["wave", "boss"]:
		ctx.bastions.clear()
		ctx.jammed = {}
		return
	spawn_beat(ctx, delta)
	for e in ctx.enemies.duplicate():
		if bool(e.dead) or not e.has("special"):
			continue
		match str(e.special):
			"jammer", "bastion":
				hover(ctx, e, delta)
			"rift":
				if hover(ctx, e, delta):
					e.rift_t = float(e.rift_t) - delta
					if float(e.rift_t) <= 0.0 and int(e.rift_left) > 0:
						e.rift_t = RIFT_EVERY
						e.rift_left = int(e.rift_left) - 1
						rift_child(ctx, e)
				elif int(e.rift_left) <= 0 or float(e.hover_t) <= 0.0:
					# Spent or out of time, the rift seals itself (no breach, no reward).
					e.dead = true
					ctx.late_event.emit("rift_closed", Vector2(e.pos))
			"runner":
				if float(e.warn_t) > 0.0:
					e.warn_t = float(e.warn_t) - delta
					if float(e.warn_t) <= 0.0:
						ctx.late_event.emit("runner_go", Vector2(e.start))
	refresh_jams(ctx)
	refresh_bastions(ctx)
	if not preview(ctx):
		update_weak(ctx, delta)

static func holding(e: Dictionary) -> bool:
	# Hoverers stop at HOVER_AT of their path while their hold lasts; runners wait out the warning.
	if float(e.get("warn_t", 0.0)) > 0.0:
		return true
	return float(e.get("hover_t", 0.0)) > 0.0 and float(e.age) >= float(e.lifetime) * HOVER_AT

static func hover(ctx: RefCounted, e: Dictionary, delta: float) -> bool:
	# Counts down the hold once in place, then lets the threat move on. True while holding.
	if not holding(e):
		return false
	e.hover_t = float(e.hover_t) - delta
	return true

static func spawn_beat(ctx: RefCounted, delta: float) -> void:
	var kind: String = kind_now(ctx)
	if kind == "":
		return
	if ctx.mode == "wave" and int(ctx.spawn_left) <= 0:
		return
	ctx.special_clock = float(ctx.special_clock) - delta
	if float(ctx.special_clock) > 0.0:
		return
	ctx.special_clock = float(EVERY[kind]) * (1.6 if ctx.mode == "boss" else 1.0) * (PREVIEW_EVERY if preview(ctx) else 1.0)
	var alive: int = 0
	for e in ctx.enemies:
		if not bool(e.dead) and str(e.get("special", "")) == kind:
			alive += 1
	if alive >= int(MAX_ALIVE[kind]):
		return
	spawn_special(ctx, kind)

static func special_hp(ctx: RefCounted, kind: String) -> float:
	return maxf(1.0, ctx.nominal_dps()) * float(HP_SECONDS[kind]) * (PREVIEW_HP if preview(ctx) else 1.0)

static func spawn_special(ctx: RefCounted, kind: String) -> Dictionary:
	ctx.spawn_enemy(1)
	var e: Dictionary = ctx.enemies.back()
	var hp: float = special_hp(ctx, kind)
	e.elite = false
	e.members = 1
	e.initial_members = 1
	e.unit_hp = hp
	e.hp = hp
	e.erase("shield")
	e.erase("shield_max")
	e.erase("launch_t")
	e.arch = "armored"
	e.art = ""
	e.kind = "ship"
	e.mat = "exotic" if kind == "rift" else "metal"
	var CityBoss = ctx.CityBoss
	match kind:
		"jammer": e.title = CityBoss.words("干扰体", "Jammer")
		"bastion": e.title = CityBoss.words("护盾母舰", "Bastion")
		"runner": e.title = CityBoss.words("突袭者", "Runner")
		"rift": e.title = CityBoss.words("裂隙", "Rift")
	e["special"] = kind
	e.radius = {"jammer": 22.0, "bastion": 30.0, "runner": 16.0, "rift": 44.0}[kind]
	match kind:
		"jammer", "bastion":
			e.lifetime = ctx.rng.randf_range(16.0, 20.0)
			e["hover_t"] = HOVER_TIME
		"rift":
			e.lifetime = ctx.rng.randf_range(18.0, 22.0)
			e["hover_t"] = HOVER_TIME + 8.0
			e["rift_t"] = .8
			e["rift_left"] = RIFT_CHILDREN / 2 if preview(ctx) else RIFT_CHILDREN
		"runner":
			e.lifetime = RUNNER_DASH
			e["warn_t"] = RUNNER_WARN
			e["breach_x"] = RUNNER_BREACH
	if not ctx.introduced.has(kind):
		ctx.introduced.append(kind)
		ctx.arch_introduced.emit(kind, str(NAMES[kind]), int(e.id))
	ctx.late_event.emit("spawn_" + kind, Vector2(e.pos))
	return e

static func rift_child(ctx: RefCounted, rift: Dictionary) -> void:
	var groups: int = maxi(1, int(ctx.group_size()) / 3)
	ctx.spawn_enemy(groups)
	var c: Dictionary = ctx.enemies.back()
	c.start = Vector2(rift.pos)
	c.pos = c.start
	c.end = ctx.defense_position() + (Vector2(rift.pos) - ctx.defense_position()).normalized() * 68.0
	c.age = 0.0
	c.lifetime = ctx.rng.randf_range(8.0, 11.0)
	c["from_rift"] = true

# --- jams ---

static func refresh_jams(ctx: RefCounted) -> void:
	# Each hovering jammer silences the nearest owned main gun not already silenced.
	var jams: Dictionary = {}
	for e in ctx.enemies:
		if bool(e.dead) or str(e.get("special", "")) != "jammer" or float(e.hover_t) <= 0.0:
			continue
		if float(e.age) < float(e.lifetime) * HOVER_AT - .01:
			continue
		var best: int = -1
		var best_d: float = INF
		for i in range(ctx.STAGE_COUNT):
			if not ctx.owned[i] or jams.has(i):
				continue
			var d: float = Vector2(ctx.weapon_origin(i)).distance_to(e.pos)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			jams[best] = int(e.id)
	for i in jams:
		if not ctx.jammed.has(i):
			ctx.late_event.emit("jam", Vector2(ctx.weapon_origin(i)))
	ctx.jammed = jams

static func is_jammed(ctx: RefCounted, index: int) -> bool:
	return ctx.jammed.has(index)

# --- bastion shields ---

static func refresh_bastions(ctx: RefCounted) -> void:
	ctx.bastions.clear()
	if float(ctx.overload_t) > 0.0:
		return
	for b in ctx.enemies:
		if not bool(b.dead) and str(b.get("special", "")) == "bastion" and not bool(b.get("shield_down", false)):
			ctx.bastions.append(Vector2(b.pos))

static func shield_factor(ctx: RefCounted, e: Dictionary) -> float:
	if bool(e.boss) or e.has("special"):
		return 1.0
	for at in ctx.bastions:
		if at.distance_squared_to(e.pos) <= BASTION_RADIUS * BASTION_RADIUS:
			return BASTION_CUT
	return 1.0

# --- weak points ---

static func update_stun(ctx: RefCounted, delta: float) -> void:
	if float(ctx.boss_stun) > 0.0:
		ctx.boss_stun = maxf(0.0, float(ctx.boss_stun) - delta)
		ctx.boss_penalty = float(ctx.boss_penalty) - delta  # the countdown pauses

static func update_weak(ctx: RefCounted, delta: float) -> void:
	var boss: Dictionary = ctx.boss_actor()
	if boss.is_empty() or ctx.mode != "boss":
		ctx.weak = {}
		return
	if ctx.weak.is_empty():
		ctx.weak_clock = float(ctx.weak_clock) - delta
		if float(ctx.weak_clock) <= 0.0:
			ctx.weak_clock = WEAK_EVERY
			var base: float = ctx.rng.randf() * TAU
			ctx.weak = {"t": WEAK_TIME, "angles": [base, base + TAU / 3.0 + ctx.rng.randf_range(-.3, .3), base + TAU * 2.0 / 3.0 + ctx.rng.randf_range(-.3, .3)], "hit": [false, false, false]}
			ctx.late_event.emit("weak_open", Vector2(boss.pos))
		return
	ctx.weak.t = float(ctx.weak.t) - delta
	if float(ctx.weak.t) <= 0.0:
		ctx.weak = {}

static func weak_points(ctx: RefCounted) -> Array:
	# [position, already hit] for each live weak point.
	var out: Array = []
	var boss: Dictionary = ctx.boss_actor()
	if ctx.weak.is_empty() or boss.is_empty():
		return out
	var r: float = float(boss.radius) * 1.05
	var turn: float = float(ctx.elapsed) * .35
	for i in range(3):
		out.append([Vector2(boss.pos) + Vector2.from_angle(float(ctx.weak.angles[i]) + turn) * r, bool(ctx.weak.hit[i])])
	return out

static func hit_weak(ctx: RefCounted, point: Vector2) -> int:
	# 0 nothing, 1 a weak point, 2 the last of the three (skill broken, boss stunned).
	var points: Array = weak_points(ctx)
	var boss: Dictionary = ctx.boss_actor()
	for i in range(points.size()):
		if bool(points[i][1]) or Vector2(points[i][0]).distance_to(point) > WEAK_PICK:
			continue
		ctx.weak.hit[i] = true
		var share: float = WEAK_SHARE * (2.0 if float(ctx.overload_t) > 0.0 else 1.0)
		ctx.fixed_boss_hit = true
		ctx.apply_damage(boss, ctx.boss_max_hp() * share, 1, int(ctx.stage), true)
		ctx.fixed_boss_hit = false
		ctx.late_event.emit("weak_hit", Vector2(points[i][0]))
		var all_hit: bool = true
		for h in ctx.weak.hit:
			all_hit = all_hit and bool(h)
		if all_hit:
			ctx.weak = {}
			ctx.boss_stun = WEAK_STUN
			if not ctx.skill.is_empty():
				ctx.boss_skill.emit("broken", str(ctx.skill.kind), boss.pos)
				ctx.end_skill()
			ctx.late_event.emit("weak_break", Vector2(boss.pos))
			return 2
		return 1
	return 0
