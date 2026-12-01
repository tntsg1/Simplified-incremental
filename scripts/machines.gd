extends RefCounted
# The machines that come up on the battlefield beside the lever, one more with every few chapters.
# Each has its own cycle: it cools, charges with time and kills (the lever's rule, core_lever.gd), then
# comes up somewhere on the field for a window of real seconds. Worked in time it does its one thing;
# missed, it stays charged and comes back after MISS_WAIT s. At most MAX_UP stand at once, the lever among them; the
# rest wait their turn. They work on colossi too, in full.
# - cord (chapter 3): start the flywheel and it holds its speed, firing faster for FLY_TIME s.
# - hammer (5): drive the wedge home; the last blow alone sends a shock across the whole field,
#   knocking everything back and pinning it, for as long as that blow fell from high.
#   A pinned colossus's countdown waits (update_stun).
# - knife (7): the blade comes down and its line cracks the field open: everything the crack
#   touches is removed outright, and a colossus loses a fixed share.
# The ultimate's launcher is not one of these: every ultimate goes off through a control of its own on
# its keycap (LAUNCH, field_rigs.gd arm).
# Nor is the core's own event: at random moments it catches a strange neutrino, the five-key code
# comes up (core_lever.gd), and got right the core bursts, clearing the small threats round it.
# Hands and looks are in field_rigs.gd; state lives on the sim (combat.gd) and is saved.

const TYPES: Array[String] = ["cord", "hammer", "knife"]
const STAGE := {"cord": 2, "hammer": 4, "knife": 6, "core": 1}
const EVERY := {"cord": 40.0, "hammer": 50.0, "knife": 60.0}  # half cooling, half charging
const WINDOW := {"cord": 8.0, "hammer": 8.0, "knife": 6.0, "cover": 6.0, "launch": 6.0, "seal": 6.0, "slow": 6.0, "plug": 6.0, "sling": 6.0, "bleed": 6.0, "button3": 6.0, "pump": 6.0, "slide": 6.0, "coord": 12.0}
const LAUNCH := {"nuke": "launch", "photoid": "plug", "droplet": "sling", "foil": "seal", "fourier": "bleed", "prime": "button3", "mandelbrot": "pump", "lightspeed": "slow", "pi": "slide", "strings": "coord"}
const MAX_UP := 2
const PER_KILL := 0.004
const FIRST_CHARGE := 6.0  # the first time, it does not keep the player waiting
const MISS_WAIT := 10.0  # left alone till it went, it keeps its charge and comes back after this
const GUIDE_USES := 3  # how many times its arrows are shown
const FLY_TIME := 10.0
const FLY_RATE := 0.5
const STUN_MIN := 1.0
const STUN_MAX := 2.5
const NEUTRINO_FIRST := 12.0
const NEUTRINO_MIN := 30.0
const NEUTRINO_MAX := 60.0
const BURST_RADIUS := 460.0
const BURST_SECONDS := 6.0  # what it does to the tough ones, in seconds of the whole nominal fire
const SLASH_HALF := 46.0
const SLASH_BOSS := 0.05  # the crack removes everything else outright; a colossus loses this share

static func open(ctx: RefCounted, type: String) -> bool:
	# Its chapter opens the chip on the Defense Circuit; the chip is what brings the machine out.
	# Developer mode lifts the chapter, never the chip: its buttons bring one out by hand.
	return ctx.proto.fx("rig_on_" + type) > 0.0 and (bool(ctx.machines_all) or int(ctx.stage) >= int(STAGE[type]))

static func every(ctx: RefCounted, type: String) -> float:
	return float(EVERY[type]) * (1.0 - ctx.proto.fx("rig_cd_" + type))

static func power(ctx: RefCounted, type: String) -> float:
	return ctx.proto.fx("rig_up_" + type)

static func room(ctx: RefCounted) -> bool:
	var lever_up: bool = float(ctx.overload_charge) >= 1.0 and float(ctx.overload_t) <= 0.0 and float(ctx.overload_cd) <= 0.0
	return ctx.machine_up.size() + (1 if lever_up else 0) < MAX_UP

static func fire_rate(ctx: RefCounted) -> float:
	return 1.0 + (FLY_RATE + power(ctx, "cord")) if float(ctx.fly_t) > 0.0 else 1.0

static func launch_of(kind: String) -> String:
	return str(LAUNCH.get(kind, "cover"))

static func uses(ctx: RefCounted, type: String) -> int:
	return int(ctx.machine_used.get(type, 0))

static func update(ctx: RefCounted, delta: float) -> void:
	ctx.fly_t = maxf(0.0, float(ctx.fly_t) - delta)
	ctx.quake_t = maxf(0.0, float(ctx.quake_t) - delta)
	if ctx.mode not in ["wave", "boss"]:
		return
	if open(ctx, "core") and not bool(ctx.neutrino_up):
		ctx.neutrino_clock = float(ctx.neutrino_clock) - delta
		if float(ctx.neutrino_clock) <= 0.0:
			ctx.neutrino_up = true
			ctx.neutrino_clock = ctx.rng.randf_range(NEUTRINO_MIN, NEUTRINO_MAX)
	for type in TYPES:
		if not open(ctx, type) or type in ctx.machine_up or (type == "cord" and float(ctx.fly_t) > 0.0):
			continue
		var cooling: float = float(ctx.machine_cd.get(type, 0.0))
		if cooling > 0.0:
			ctx.machine_cd[type] = maxf(0.0, cooling - delta)
			continue
		var charge: float = float(ctx.machine_charge.get(type, 0.0))
		if charge < 1.0:
			var span: float = FIRST_CHARGE if uses(ctx, type) == 0 else every(ctx, type) * .5
			charge = minf(1.0, charge + delta / span + float(ctx.late_kills) * PER_KILL)
			ctx.machine_charge[type] = charge
		if charge >= 1.0 and room(ctx):
			ctx.machine_up.append(type)

static func missed(ctx: RefCounted, type: String) -> void:
	ctx.machine_up.erase(type)
	ctx.machine_charge[type] = 1.0
	ctx.machine_cd[type] = MISS_WAIT

static func worked(ctx: RefCounted, type: String) -> void:
	ctx.machine_up.erase(type)
	ctx.machine_charge[type] = 0.0
	ctx.machine_cd[type] = every(ctx, type) * .5
	ctx.machine_used[type] = uses(ctx, type) + 1

# --- what each does ---

static func spin_up(ctx: RefCounted) -> void:
	ctx.fly_t = FLY_TIME * float(ctx.machine_power)

static func core_burst(ctx: RefCounted) -> void:
	# Small threats go outright; the tough ones and a colossus take a hard hit.
	var at: Vector2 = ctx.defense_position()
	var power: float = float(ctx.machine_power)
	var hard: float = maxf(1.0, ctx.nominal_dps()) * BURST_SECONDS * power
	var reach: float = BURST_RADIUS * sqrt(power)  # (on its own: the same share of the area)
	for e in ctx.enemies.duplicate():
		if bool(e.dead) or e.has("siege_boss") or Vector2(e.pos).distance_to(at) > reach + float(e.get("radius", 20.0)):
			continue
		if e.has("peak"):
			ctx.apply_damage(e, float(e.base_hp) * ctx.PEAK_HIT_SHARE * power, 1, 0)
		elif bool(e.boss) or e.has("special"):
			ctx.apply_damage(e, hard, 1000000, 0)
		elif ctx.siege and bool(e.elite):
			# Core Siege: a blast only takes a share of the hard ones, more as the overload climbs.
			ctx.apply_damage(e, (float(e.hp) + (int(e.members) - 1) * float(e.unit_hp)) * float(ctx.siege_hard), int(e.members), 0)
		else:
			e["shield"] = 0.0
			ctx.apply_damage(e, (float(e.hp) + (int(e.members) - 1) * float(e.unit_hp) + 1.0) * 6.0, int(e.members), 0)

static func stun_for(ctx: RefCounted, fell: float) -> float:
	# How high the last blow fell from.
	return lerpf(STUN_MIN, STUN_MAX + power(ctx, "hammer"), clampf(fell, 0.0, 1.0))

static func quake(ctx: RefCounted, seconds: float) -> void:
	ctx.quake_t = seconds
	ctx.quake_full = maxf(.01, seconds)
	for e in ctx.enemies:
		if bool(e.dead):
			continue
		if bool(e.boss):
			ctx.boss_stun = maxf(float(ctx.boss_stun), seconds)
		else:
			ctx.push_back(e, seconds)

static func slash_half(ctx: RefCounted) -> float:
	return SLASH_HALF * (1.0 + power(ctx, "knife")) * float(ctx.machine_power)

static func on_line(e: Dictionary, from: Vector2, way: Vector2, half: float) -> bool:
	return absf((Vector2(e.pos) - from).cross(way)) <= half + float(e.get("radius", 20.0))

static func slash(ctx: RefCounted, from: Vector2, way: Vector2) -> void:
	# Whatever the crack touches is gone; a colossus only loses its fixed share.
	var half: float = slash_half(ctx)
	for e in ctx.enemies.duplicate():
		if bool(e.dead) or not on_line(e, from, way, half):
			continue
		if e.has("peak"):
			ctx.apply_damage(e, float(e.base_hp) * ctx.PEAK_HIT_SHARE * float(ctx.machine_power), 1, 0)
		elif bool(e.boss):
			ctx.fixed_boss_hit = true
			ctx.apply_damage(e, ctx.boss_max_hp() * SLASH_BOSS * float(ctx.machine_power), 1, 0)
			ctx.fixed_boss_hit = false
		else:
			# Past any shield: the sum is six times over, so even a bastion's cover does not save it.
			e["shield"] = 0.0
			ctx.apply_damage(e, (float(e.hp) + (int(e.members) - 1) * float(e.unit_hp) + 1.0) * 6.0, int(e.members), 0)

# --- bookkeeping ---

static func reset(ctx: RefCounted) -> void:
	ctx.machine_up.clear()
	ctx.fly_t = 0.0
	ctx.quake_t = 0.0
	ctx.neutrino_up = false
	ctx.neutrino_clock = NEUTRINO_FIRST

static func snapshot(ctx: RefCounted) -> Dictionary:
	return {"cd": ctx.machine_cd.duplicate(), "charge": ctx.machine_charge.duplicate(), "used": ctx.machine_used.duplicate(), "fly": ctx.fly_t}

static func restore(ctx: RefCounted, saved: Dictionary) -> void:
	ctx.machine_cd = Dictionary(saved.get("cd", {})).duplicate()
	ctx.machine_charge = Dictionary(saved.get("charge", {})).duplicate()
	ctx.machine_used = Dictionary(saved.get("used", {})).duplicate()
	ctx.machine_up.clear()
	ctx.fly_t = clampf(float(saved.get("fly", 0.0)), 0.0, FLY_TIME)
	ctx.quake_t = 0.0
