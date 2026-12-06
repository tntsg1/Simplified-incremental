extends "res://scripts/combat.gd"
# Expedition (TODO 444): the classic fight, with the expedition's rules. The classic Combat does the
# flying, firing, hitting and drawing; this class only swaps the numbers and decides when a fight
# is over. The classic mode never instantiates it, so nothing here changes the classic game.
const D = preload("res://scripts/run/run_data.gd")
const RunModules = preload("res://scripts/run/run_modules.gd")

signal fight_over(won: bool, crashed: bool)
signal rewound(left: int)      # a lost fight is being run back (the classic breach rewind) to be fought again
signal run_skill(id: String)
# TODO 447: what the screen shows of the build at work — a module doing its thing (its chip on the
# bar jumps, the words float up) and every hit's number with how much the build multiplied it.
signal module_fired(id: String, text: String, at: Vector2)
signal run_hit(at: Vector2, amount: float, mult: float, weapon: int, killed: bool)
# TODO 457: a chip changed a shot's number (the strip adds them up), a counting chip moved.
signal module_feed(id: String, gun: int, op: String, v: float)
signal module_progress(id: String)
signal leap_over()             # TODO 459: the scale jump between two scales has played out

var run = null                 # run_state.gd
var blind: Dictionary = {}     # the fight being played (run_state.gd path node): kind, place, trait
var run_health: float = 100.0  # the core between fights (Combat resets health on its own)
var focus_track: Dictionary = {}  # weapon -> [target id, stacks]
var run_cd: Dictionary = {}    # skill id -> seconds left
var dash_t: float = 0.0
var salvo_t: float = 0.0
var slump_t: float = 0.0
var lens_clock: float = 8.0
var split_mark: float = 1.0
var crashed: bool = false
var fight_kills: int = 0
var fight_damage: Dictionary = {}  # weapon -> damage this fight

func setup_run(state) -> void:
	run = state
	start_new(int(state.rng.seed) & 0x7fffffff)
	automation = true
	execute_on = false
	gate_on = false
	challenge = -1
	clear_battle()
	mode = "run_idle"
	stage = 0
	wave = 1
	sync_loadout()

func sync_loadout() -> void:
	for i in STAGE_COUNT:
		owned[i] = false
	for w in run.weapons:
		owned[int(w.idx)] = true
	calc.clear()
	# In the city the guns are the classic campaign's rooftop arsenal (TODO 449, user 12-05): each
	# gun takes one of the three converted rooftops, drawn by the field with its stars (level - 1).
	# The rooftops never fire on their own (fire_body is off); the run's guns fire from them.
	body_stars.clear()
	body_of = assign_bodies()
	bodies[0] = 0
	for w in run.weapons:
		var k: int = int(body_of.get(int(w.idx), -1))
		if k >= 0:
			bodies[0] |= 1 << k
			body_stars["0:%d" % k] = clampi(int(w.level) - 1, 0, 3)
	# The planetary guns (TODO 461): the classic bodies converted, their stars = level - 1.
	for st in range(1, STAGE_COUNT):
		bodies[st] = 0
	for b in run.bodies:
		var bs: int = int(b.stage)
		var bk: int = int(b.slot)
		if bs >= 1 and bs < STAGE_COUNT and bk < BODIES[bs].size():
			bodies[bs] |= 1 << bk
			body_stars["%d:%d" % [bs, bk]] = clampi(int(b.level) - 1, 0, 3)
	rank_cache.clear()

# Which rooftop each gun stands on: the central tower's missile array for the missile battery,
# the west skyscraper's twin turret for the shard cannon, the east towers' turret for the rod or
# the well; whatever is left goes to a free roof.
const BODY_PREF := {0: [1, 0, 2], 4: [0, 2, 1], 1: [2, 0, 1], 3: [2, 0, 1]}
var body_of: Dictionary = {}   # weapon index -> rooftop slot (-1: none free)

func assign_bodies() -> Dictionary:
	var out: Dictionary = {}
	var used: Array = []
	for w in run.weapons:
		var idx: int = int(w.idx)
		var pick: int = -1
		for k in BODY_PREF.get(idx, [0, 1, 2]):
			if not int(k) in used:
				pick = int(k)
				break
		out[idx] = pick
		if pick >= 0:
			used.append(pick)
	return out

func fire_body(body_stage: int, slot: int, target: Dictionary, lanes: Array[Dictionary] = [], beat: int = 0) -> void:
	# The rooftops are the run's guns, fired by the run's own rules. A planetary gun (TODO 461)
	# fires the classic way (fire_body_once: its own attack), its hit worked out first through the
	# chips like any shot (the strip hears it as the body's own "gun", body_gun()).
	if body_stage == 0 or run == null or target.is_empty():
		return
	var attack: String = body_attack(body_stage, slot)
	var every: float = float(ATTACK_EVERY.get(attack, 1))
	var star: float = star_scale(body_stage, slot)
	var base: float = body_base(body_stage) * every * star
	var gid: int = body_gun(body_stage, slot)
	var res: Dictionary = RunModules.pipeline(self, gid, target, base, {})
	for st in res.steps:
		module_feed.emit(str(st.id), gid, str(st.op), float(st.v))
	body_cache = float(res.value) * scale_power() / maxf(.001, every * star * body_modes.shot_share(body_stage, slot))
	fire_body_once(body_stage, slot, target, lanes, beat)
	body_cache = -1.0

var body_cache: float = -1.0   # the hit of the planetary gun being fired (after the chips)

static func body_gun(body_stage: int, slot: int) -> int:
	# The "gun" a planetary gun is to the chips and the strip (never a weapon index).
	return 100 + body_stage * 10 + slot

func body_base(body_stage: int) -> float:
	return float(D.BODY_HIT[clampi(body_stage, 0, D.BODY_HIT.size() - 1)])

func body_shot_damage() -> float:
	if body_cache >= 0.0:
		return body_cache
	if run == null:
		return super()
	return body_base(clampi(stage, 1, D.BODY_HIT.size() - 1)) * scale_power()  # (a third star's second cast, a card's figures)

func body_coverage() -> int:
	return 3 if run != null else super()

# --- starting and ending fights ---

func start_fight(b: Dictionary) -> void:
	blind = b
	stage = scale_index()
	wave = clampi(int(b.zone) + 1, 1, 10)  # the place's own sky
	sync_loadout()
	begin()
	Campaign.start_wave(self)
	health = run.hp
	run_health = health

func start_boss_fight() -> void:
	blind = run.current() if run != null else {}
	stage = scale_index()
	wave = 10
	sync_loadout()
	begin()
	Campaign.start_boss(self)
	health = run.hp
	run_health = health
	boss_remaining = D.BOSS_WINDOW
	# Combat counts the colossus down from the chapter's own window; the expedition's is longer.
	boss_penalty = float(stage_data().boss_window) - D.BOSS_WINDOW
	var boss: Dictionary = boss_actor()
	if not boss.is_empty():
		boss.lifetime = D.BOSS_WINDOW

const GROUND_DROP := 64.0  # (field units) the city guns stand down on the ground band, not up on the rooftops (user 12-05)

func scene_body_position(body_stage: int, slot: int) -> Vector2:
	var p: Vector2 = super(body_stage, slot)
	if run != null and body_stage == 0:
		p.y += GROUND_DROP
	return p

func weapon_origin_at(index: int, view_stage: int) -> Vector2:
	# The run's guns stand apart where every one of them can be seen (TODO 447): in a row along the
	# city's ground, or round the core out in space, in the order they were bought.
	if run == null:
		return super(index, view_stage)
	var slot: int = -1
	for i in run.weapons.size():
		if int(run.weapons[i].idx) == index:
			slot = i
	if slot < 0:
		return defense_position_at(view_stage)  # the lens module's small well
	var n: int = run.weapons.size()
	var k: int = int(body_of.get(index, -1))
	if k >= 0:
		return body_position_at(0, k, view_stage)  # from its rooftop (carried along out in space)
	if view_stage == 0:
		return Vector2(500.0 + [-170.0, 170.0, 380.0, -380.0][mini(slot, 3)], 536.0)
	var angle: float = -PI * .5 + (slot - (n - 1) * .5) * .9
	return defense_position_at(view_stage) + Vector2(cos(angle), sin(angle)) * 92.0

func start_leap() -> void:
	# The colossus of a scale is down and paid for: the jump to the next scale (run.round_index is
	# already the next one). From the old scale's last sky.
	clear_battle()
	stage = clampi(scale_index() - 1, 0, D.ROUNDS - 1)
	transition_from = stage
	wave = 10
	mode = "transition"
	mode_time = 0.0
	paused = false

func skip_leap() -> void:
	if mode == "transition":
		mode_time = maxf(mode_time, transition_length)

func scale_index() -> int:
	# The scale the run stands in: the classic chapter of the same index (its sky, threats, colossus).
	return clampi(int(run.round_index), 0, D.ROUNDS - 1) if run != null else 0

func elite_period() -> int:
	return 1000000  # the classic outer chapters' own elites: the expedition's elite fights bring theirs

var retry_kind: String = ""   # "wave"/"boss" while a lost fight is being run back

func begin() -> void:
	focus_track.clear()
	dash_t = 0.0
	salvo_t = 0.0
	slump_t = 0.0
	lens_clock = 8.0
	split_mark = 1.0
	crashed = false
	fight_kills = 0
	fight_damage.clear()
	priority_id = -1
	paused = false
	for id in run_cd:
		run_cd[id] = 0.0
	reset_counts()
	short_off.clear()
	short_warn.clear()
	short_clock = D.SHORT_EVERY
	brace_win.clear()
	phase_clock = D.PHASE_EVERY

func end_fight(won: bool) -> void:
	run.hp = maxf(0.0, health)
	run.stats.kills = int(run.stats.kills) + fight_kills
	for w in fight_damage:
		run.stats.damage[w] = float(run.stats.damage.get(w, 0.0)) + float(fight_damage[w])
	clear_battle()
	mode = "run_idle"
	mode_time = 0.0
	fight_over.emit(won, crashed)

func advance_step(delta: float, visuals: bool = true) -> void:
	if mode == "transition":
		# TODO 459: the classic scale jump, drawn by battlefield.gd as in the campaign (the old
		# scale shrinks into its place in the next one while the next eases to its own size). Here
		# only its clock runs: none of the campaign's chapter change (campaign.gd advance_phase).
		mode_time += delta
		elapsed += delta
		age_effects(delta, visuals)
		if mode_time >= transition_length:
			stage = scale_index()
			wave = 1
			mode = "run_idle"
			mode_time = 0.0
			sync_loadout()
			leap_over.emit()
		return
	if mode == "run_idle":
		age_effects(delta, visuals)
		return
	if paused:
		return
	tick_skills(delta)
	if mode in ["wave", "boss"]:
		auto_lens(delta)
		split_check()
	if mode == "boss":
		tick_rules(delta)
	if mode == "wave" and living_count() >= D.FIELD_CAP:
		spawn_clock = maxf(spawn_clock, .05)   # (a full screen: the next ones wait their turn)
	var before: String = mode
	super(delta, visuals)
	if mode == "failed" and retry_kind != "" and rewind_t >= REWIND_TIME:
		# Run back: the same fight again, from the health the core had when it began.
		var kind: String = retry_kind
		retry_kind = ""
		rewind_t = -1.0
		var hp0: float = run.hp
		if kind == "boss":
			start_boss_fight()
		else:
			start_fight(blind)
		health = hp0
		run_health = hp0
		return
	if before == "wave" and mode == "intermission":
		# The wave fell. Combat heals the core here; the expedition does not.
		health = run_health
		end_fight(true)

func age_effects(delta: float, visuals: bool) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var fx: Dictionary = effects[i]
		fx.age = float(fx.age) + delta
		if float(fx.age) >= float(fx.duration) or not visuals:
			effect_pool.append(fx)
			effects.remove_at(i)

func finish_boss() -> void:
	run_health = health
	end_fight(true)

func fail_stage() -> void:
	# A lost fight (the colossus reaching the core, or the core falling): while the run has rewinds
	# left, time runs back the classic way and the same fight starts again (TODO 454).
	if run != null and int(run.rewinds) > 0 and mode in ["wave", "boss"]:
		run.rewinds = int(run.rewinds) - 1
		retry_kind = mode
		add_effect(defense_position(), "breach", 120.0)
		mode = "failed"
		start_rewind()
		rewound.emit(int(run.rewinds))
		return
	if false and mode == "boss" and health > 0.0:
		# The countdown ran out: the colossus crashes into the defense. Left standing, the core
		# has won anyway, at a price.
		var boss: Dictionary = boss_actor()
		var left: float = clampf(float(boss.hp) / maxf(1.0, boss_max_hp()), 0.0, 1.0) if not boss.is_empty() else 0.0
		health = maxf(0.0, health - (D.BOSS_CRASH + D.CRASH_LEFT * left))
		add_effect(defense_position(), "breach", 120.0)
		if health > 0.0:
			crashed = true
			end_fight(true)
			return
	health = 0.0
	end_fight(false)

func note_leak(e: Dictionary) -> void:
	super(e)
	run_health = health
	if run != null and run.has("streak") and RunModules.grow(run, "streak") > 0.0:
		run.on_leak()
		module_fired.emit("streak", "清零", Vector2(e.pos))
	if run != null and mode == "boss" and "tax" in run.rules() and int(run.money) > 0:
		# The golden maw: each threat that gets through takes points off the run, now.
		run.money = maxi(0, int(run.money) - D.TAX)
		notice.emit(TranslationServer.translate("吞金 · 战备点 -%d") % D.TAX)

# --- numbers ---

func level_of(index: int) -> int:
	return maxi(1, run.weapon_level(index)) if run != null else 1

func shot_damage(index: int) -> float:
	if shot_cache.has(index):
		return float(shot_cache[index])  # (the shot being fired, after the chips and the scale)
	return base_shot(index) * scale_power()

func base_shot(index: int) -> float:
	# The gun's own hit at its level, before the chips and the scale's power.
	var w: Dictionary = D.WEAPONS.get(index, D.WEAPONS[0])
	var dmg: float = float(w.dmg) * D.level_mult(level_of(index))
	if not owned[index]:
		dmg *= .5  # the lens module's small well
	return dmg

func scale_power() -> float:
	# TODO 461: every gun's hit grows with the scale the run stands in (the classic scale growth).
	return float(D.SCALE_POWER[clampi(scale_index(), 0, D.SCALE_POWER.size() - 1)]) if run != null else 1.0

func shot_interval(index: int) -> float:
	var w: Dictionary = D.WEAPONS.get(index, D.WEAPONS[0])
	var t: float = float(w.interval)
	if live("overclock"):
		t /= 1.25
	if salvo_t > 0.0:
		t /= 3.0
	elif slump_t > 0.0:
		t *= 2.0
	return maxf(.12, t)

func salvo_packets(_index: int) -> float:
	return 1.0

func coverage(index: int) -> int:
	return int(D.WEAPONS.get(index, D.WEAPONS[0]).cover)

func crit_chance() -> float:
	return .05

func crit_multiplier() -> float:
	return 2.0

func damage_multiplier() -> float:
	return 1.0

func fight_trait() -> String:
	return str(blind.get("trait", "mixed"))

func hp_scale(_at_wave: int = -1) -> float:
	var b: Dictionary = blind
	if str(b.get("kind", "")) == "boss":
		# (the colossus's guards and fragments: as strong as the route's last place, plain — the
		# boss fight's x2 is the colossus's own)
		b = {"kind": "small", "step": D.BOSS_STEP - 1}
	var k: float = D.ENEMY_HP / 100.0 * (run.enemy_mult(b) if run != null and not b.is_empty() else 1.0)
	if fight_trait() == "rain":
		k *= .6
	return k

func boss_max_hp() -> float:
	return D.BOSS_HP * (run.boss_mult() if run != null else 1.0)

func member_reward() -> float:
	return 0.0

func reward_scale() -> float:
	return 0.0

func add_effect(point: Vector2, kind: String, amount: float = 0.0, weapon: int = 0) -> void:
	if kind == "reward":
		return  # no coins: the expedition pays per fight
	if effects.size() >= D.EFFECT_CAP and not kind in ["breach", "boss_burst"]:
		return  # (TODO 461: a calm screen; the classic allows more)
	super(point, kind, amount, weapon)

func wave_size() -> int:
	# More of them at each step along the route (TODO 448: the pressure grows, so the build must).
	var n: int = D.FIGHT_COUNT + int(D.BLINDS[str(blind.get("kind", "small"))].count) + D.STEP_COUNT * int(blind.get("step", 0))
	if fight_trait() == "rain":
		n = int(n * 1.6)
	# (TODO 461: one jump in number out of the city, then barely more)
	return int(round(n * float(D.COUNT_SCALE[clampi(scale_index(), 0, D.COUNT_SCALE.size() - 1)])))

func wave_seconds() -> float:
	return D.FIGHT_SECONDS

func min_alive() -> int:
	return 0

func pick_arch() -> String:
	var t: String = fight_trait()
	if stage > 0:
		# Out past the city the scale's own threats come in; the trait only leans the mix.
		if t == "rain" and rng.randf() < .7:
			return "swarm"
		if t == "iron" and rng.randf() < .45:
			return "armored"
		return super()
	match t:
		"rain":
			return "armored" if rng.randf() < .08 else "swarm"
		"iron":
			return "armored" if rng.randf() < .55 else "swarm"
	return "armored" if rng.randf() < .25 else "swarm"

func spawn_enemy(members: int) -> void:
	super(members)
	if str(blind.get("kind", "")) != "big":
		return
	if serial % D.ELITE_EVERY != 0:
		return
	# The elite fight: every few threats is a heavy (the city has none of its own).
	var e: Dictionary = enemies.back()
	e.elite = true
	e.kind = "elite_ship" if str(e.kind) == "ship" else "heavy"
	e.unit_hp = float(e.unit_hp) * 3.0
	e.hp = e.unit_hp
	e.radius = float(e.radius) + 8.0
	e.lifetime = float(e.lifetime) * .85

var loss_log: Dictionary = {}  # tests: what hurt the core in boss fights, by kind

func breach_damage(e: Dictionary) -> float:
	if dash_t > 0.0:
		return 0.0
	if mode == "boss":
		var k: String = "rain" if e.has("rain") else ("escort" if str(e.kind) == "escort" else "other")
		loss_log[k] = float(loss_log.get(k, 0.0)) + 1.0
	if bool(e.elite):
		return D.LEAK.elite
	if e.has("rain"):
		return D.LEAK.rain
	if str(e.kind) == "escort":
		return D.LEAK.escort
	return float(D.LEAK.get(str(e.get("arch", "swarm")), D.LEAK.swarm))

# --- module effects on every shot (TODO 457: run_modules.gd's pipeline) ---
# A shot's number is worked out as it is fired: the gun's base, then the chips left to right on
# that shot's target (the strip hears every change: module_feed). The shot carries the result;
# the classic flight and splash do the rest. Counting chips (the opener's first shots, the echo's
# every Nth) count here, per gun.

var shot_cache: Dictionary = {}   # weapon -> this shot's number while it is being fired
var shot_base: Dictionary = {}    # weapon -> the base under it
var shot_ctx: Dictionary = {}     # weapon -> the pipeline's ctx for this shot
var shot_mult: Dictionary = {}    # weapon -> what the chips made of its last shot (number / base)
var opener_left: Dictionary = {}  # weapon -> first shots still to come this fight
var echo_count: Dictionary = {}   # weapon -> shots since its last echo
var echo_replay: bool = false

func reset_counts() -> void:
	opener_left.clear()
	echo_count.clear()
	shot_mult.clear()
	if run == null:
		return
	for w in run.weapons:
		opener_left[int(w.idx)] = D.OPENER_SHOTS if run.has("opener") else 0  # (counted even while shorted)
		echo_count[int(w.idx)] = 0
	write_counts()

func write_counts() -> void:
	# The strip shows one count per chip: the gun nearest to its next echo, the most first shots left.
	if run.has("opener"):
		var most: int = 0
		for g in opener_left:
			most = maxi(most, int(opener_left[g]))
		RunModules.state(run, "opener").count = most
	if run.has("echo"):
		var near: int = 0
		for g in echo_count:
			near = maxi(near, int(echo_count[g]))
		RunModules.state(run, "echo").count = near

func fire_weapon(index: int, target: Dictionary) -> void:
	if run == null or target.is_empty() or not run.owns_weapon(index):
		super(index, target)
		return
	var base: float = base_shot(index)
	var power: float = scale_power()
	var track: Array = focus_track.get(index, [-1, -1])
	var stacks: int = int(track[1]) + 1 if int(track[0]) == int(target.id) else 0
	focus_track[index] = [int(target.id), stacks]
	var ctx: Dictionary = {"focus_stacks": stacks, "opener": int(opener_left.get(index, 0)) > 0 and live("opener")}
	var res: Dictionary = RunModules.pipeline(self, index, target, base, ctx)
	for st in res.steps:
		module_feed.emit(str(st.id), index, str(st.op), float(st.v))
	shot_base[index] = base
	shot_ctx[index] = ctx
	shot_cache[index] = float(res.value) * power
	shot_mult[index] = float(res.value) / maxf(.001, base)
	super(index, target)
	shot_cache.erase(index)
	if bool(ctx.opener) and not echo_replay:
		opener_left[index] = int(opener_left[index]) - 1
		write_counts()
		module_progress.emit("opener")
	if live("echo") and not echo_replay:
		echo_count[index] = int(echo_count.get(index, 0)) + 1
		if int(echo_count[index]) >= RunModules.echo_every(run):
			echo_count[index] = 0
			write_counts()
			module_progress.emit("echo")
			# The same shot again, every chip on it worked out again.
			var again: Dictionary = target if not bool(target.dead) else target_for_weapon()
			if not again.is_empty():
				echo_replay = true
				fire_weapon(index, again)
				echo_replay = false
				module_fired.emit("echo", "回响", Vector2(again.pos))
		else:
			write_counts()
			module_progress.emit("echo")

func make_shot(target: Dictionary, from: Vector2, duration: float, amount: float, critical: bool, cap: int, index: int, extra: Dictionary) -> void:
	# The shard cannon's other shards: by default only the main shard (shard 0) goes through the
	# chips; with the parallel chip each shard goes through them on its own target.
	if run != null and shot_cache.has(index) and str(extra.get("mode", "")) == "shard" and int(extra.get("shard", 0)) > 0:
		var crit_k: float = crit_multiplier() if critical else 1.0
		var b: float = float(shot_base[index]) * SHARD_SHARE
		if live("parallel"):
			var c: Dictionary = shot_ctx.get(index, {}).duplicate()
			c.focus_stacks = 0
			var res: Dictionary = RunModules.pipeline(self, index, target, b, c)
			for st in res.steps:
				module_feed.emit(str(st.id), index, str(st.op), float(st.v))
			amount = float(res.value) * scale_power() * crit_k
		else:
			amount = b * scale_power() * crit_k
	super(target, from, duration, amount, critical, cap, index, extra)

func apply_damage(e: Dictionary, amount: float, cap: int, weapon_index: int, critical: bool = false, defer_reward: bool = false, target_part: bool = false) -> float:
	if bool(e.dead):
		return 0.0
	var k: float = 1.0
	var gun: bool = weapon_index >= 0 and weapon_index < STAGE_COUNT
	if live("lens") and weapon_index == 3:
		e["lens_until"] = elapsed + 2.0  # (held by the well: the lens's ×1.5 on the shots after)
	if gun and weapon_index == 0 and live("gravshot") and burst_depth < 0:
		# A missile's hit opens a small pull for a moment: everything near counts as held.
		for o in enemies:
			if not bool(o.dead) and Vector2(o.pos).distance_to(e.pos) <= D.GRAVSHOT_REACH:
				o["lens_until"] = maxf(float(o.get("lens_until", -1.0)), elapsed + D.GRAVSHOT_TIME)
	if bool(e.boss):
		var rules: Array = run.rules()
		# (Heavy armour judges the shot after the chips: a "+N" before the "×N" still counts.)
		if "armor" in rules and amount * k < armor_floor():
			# Too light to dent it: the round glances off.
			add_effect(Vector2(e.pos) + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20)), "impact", 6.0, weapon_index)
			return 0.0
		if "split" in rules and escorts_alive() > 0:
			k *= .3
		if "brace" in rules and gun and burst_depth < 0 and braced(weapon_index):
			# Bracing armour: each gun's first rounds of every window glance off.
			add_effect(Vector2(e.pos) + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20)), "impact", 6.0, weapon_index)
			return 0.0
	var dead_before: bool = bool(e.dead)
	var dealt: float = super(e, amount * k, cap, weapon_index, critical, defer_reward, target_part)
	if gun:
		fight_damage[weapon_index] = float(fight_damage.get(weapon_index, 0.0)) + dealt
		run.stats.best_hit = maxf(float(run.stats.best_hit), amount * k)
	var mult_shown: float = k * (float(shot_mult.get(weapon_index, 1.0)) if gun else 1.0) * (2.0 if critical else 1.0)
	var killed: bool = bool(e.dead) and not dead_before
	if dealt > 0.0:
		run_hit.emit(Vector2(e.pos), dealt, mult_shown, weapon_index, killed)
	if killed and not bool(e.boss):
		fight_kills += int(e.initial_members)
		var arch: String = str(e.get("arch", ""))
		if inert_at(Vector2(e.pos)):
			return dealt  # (inert wreckage: by the colossus a kill sets nothing off)
		if live("bounty") and arch != "" and str(RunModules.state(run, "bounty").mark) == arch:
			run.on_kill(arch)
			module_fired.emit("bounty", "悬赏 +%d" % int(D.BOUNTY_STEP), Vector2(e.pos))
			module_progress.emit("bounty")
		var whole: float = float(e.unit_hp) * float(e.initial_members)
		if live("chain") and burst_depth < 1:
			queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": whole * D.CHAIN, "weapon": maxi(0, weapon_index), "depth": burst_depth + 1})
			splash_boss(Vector2(e.pos), whole * D.CHAIN, weapon_index)
			module_fired.emit("chain", "殉爆", Vector2(e.pos))
		if live("aftershock") and burst_depth < 1:
			queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": whole * D.AFTERSHOCK, "weapon": maxi(0, weapon_index), "depth": burst_depth + 1})
			splash_boss(Vector2(e.pos), whole * D.AFTERSHOCK, weapon_index)
			module_fired.emit("aftershock", "余波", Vector2(e.pos))
	return dealt

# --- the colossus's rules (TODO 460, design/远征难度.md section 5) ---

var short_off: Dictionary = {}    # module id -> seconds it stays cut off (the short-circuit rule)
var short_warn: Dictionary = {}   # module id -> seconds of warning flicker before it goes
var short_clock: float = 10.0
var brace_win: Dictionary = {}    # weapon -> [window, rounds in it] (bracing armour)
var phase_clock: float = 8.0

func live(id: String) -> bool:
	# The run holds the chip and it is not cut off right now.
	return run != null and run.has(id) and not short_off.has(id)

func tick_rules(delta: float) -> void:
	var rules: Array = run.rules()
	if "short" in rules:
		for id in short_off.keys():
			short_off[id] = float(short_off[id]) - delta
			if float(short_off[id]) <= 0.0:
				short_off.erase(id)
		for id in short_warn.keys():
			short_warn[id] = float(short_warn[id]) - delta
			if float(short_warn[id]) <= 0.0:
				short_warn.erase(id)
				short_off[id] = D.SHORT_TIME
				module_fired.emit(str(id), "断电", defense_position())
		short_clock -= delta
		if short_clock <= 0.0:
			short_clock = D.SHORT_EVERY
			var pool: Array = run.modules.filter(func(m): return str(D.MODULES.get(m, {}).get("kind", "")) != "skill" and not short_off.has(m))
			if not pool.is_empty():
				short_warn[str(pool[rng.randi() % pool.size()])] = D.SHORT_WARN
	if "phase" in rules:
		phase_clock -= delta
		if phase_clock <= 0.0:
			# Phase drift: every gun's run of hits on it starts again, the pick on it is lost.
			phase_clock = D.PHASE_EVERY
			focus_track.clear()
			var b: Dictionary = boss_actor()
			if not b.is_empty() and priority_id == int(b.id):
				priority_id = -1
			if not b.is_empty():
				add_effect(Vector2(b.pos), "impact", 30.0, 0)

func braced(weapon_index: int) -> bool:
	# Bracing armour: the first BRACE_SHOTS hits of each gun in every BRACE_EVERY seconds.
	var window: int = int(elapsed / D.BRACE_EVERY)
	var w: Array = brace_win.get(weapon_index, [-1, 0])
	if int(w[0]) != window:
		w = [window, 0]
	w[1] = int(w[1]) + 1
	brace_win[weapon_index] = w
	return int(w[1]) <= D.BRACE_SHOTS

func inert_at(at: Vector2) -> bool:
	if mode != "boss" or not "inert" in run.rules():
		return false
	var b: Dictionary = boss_actor()
	return not b.is_empty() and Vector2(b.pos).distance_to(at) <= D.INERT_REACH + float(b.get("radius", 0.0))

func armor_floor() -> float:
	return float(D.ARMOR_FLOOR[clampi(scale_index(), 0, D.ARMOR_FLOOR.size() - 1)])

func splash_boss(at: Vector2, blast: float, weapon_index: int) -> void:
	# A kill's blast (aftershock, chain) with the colossus in its reach: the colossus takes
	# BOSS_SPLASH of it. (The classic blasts skip the boss; and the boss is never "shot down", so
	# this never sets off another blast.)
	var b: Dictionary = boss_actor()
	if b.is_empty() or bool(b.dead):
		return
	var reach: float = 95.0 + float(b.get("radius", 0.0))
	if Vector2(b.pos).distance_to(at) > reach:
		return
	var depth: int = burst_depth
	burst_depth = maxi(1, burst_depth + 1)
	apply_damage(b, blast * D.BOSS_SPLASH, 1 << 20, maxi(0, weapon_index))
	burst_depth = depth

var split_spawning: bool = false
var escort_turn: int = 0

func spawn_escorts(count: int, opening: bool) -> void:
	# The classic colossus pours in a retinue for the turrets to thin; the expedition has no
	# turrets, so its retinue is small: two at the start, one every third batch after.
	# The colossus's own move (the city's meteor rain) spawns through here too: never skipped,
	# since the move edits the threat it just made, only lighter, so the guns can answer it.
	var rain: bool = str(skill.get("phase", "")) == "active"
	if not split_spawning and not rain:
		escort_turn += 1
		if not opening and escort_turn % 3 != 0:
			return
		count = 2 if opening else 1
	var before: int = enemies.size()
	super(count, opening)
	if rain:
		for i in range(before, enemies.size()):
			enemies[i].unit_hp = float(enemies[i].unit_hp) * D.RAIN_HP
			enemies[i].hp = enemies[i].unit_hp
			enemies[i]["rain"] = true

func target_for_weapon() -> Dictionary:
	# In a boss fight the guns stay on the boss, unless a guard is about to reach the core (even
	# with the boss or its fissure picked: only a guard the player picked comes first).
	var picked: Dictionary = find_enemy(priority_id)
	if mode == "boss" and (picked.is_empty() or bool(picked.boss)):
		var urgent: Dictionary = {}
		var soonest: float = 5.0
		for e in enemies:
			if bool(e.dead) or bool(e.boss) or e.has("sat") or pending_hp(e) <= 0.0001:
				continue
			var left: float = float(e.lifetime) - float(e.age)
			if left < soonest:
				soonest = left
				urgent = e
		if not urgent.is_empty():
			return urgent
		if "split" in run.rules() and escorts_alive() > 0:
			# The split shield: its guards first, they are what holds the damage off.
			for e in enemies:
				if not bool(e.dead) and str(e.kind) == "escort" and not e.has("rain") and pending_hp(e) > 0.0001:
					return e
	return super()

func escorts_alive() -> int:
	var n: int = 0
	for e in enemies:
		if not bool(e.dead) and str(e.kind) == "escort":
			n += 1
	return n

func split_check() -> void:
	if mode != "boss" or not "split" in run.rules():
		return
	var boss: Dictionary = boss_actor()
	if boss.is_empty():
		return
	var share: float = float(boss.hp) / maxf(1.0, boss_max_hp())
	if share <= split_mark - .15:
		split_mark -= .15
		split_spawning = true
		spawn_escorts(3, false)
		split_spawning = false
		notice.emit(TranslationServer.translate("分裂护盾 · 护卫出现：先打掉护卫"))

func auto_lens(delta: float) -> void:
	if not live("lens") or owned[3]:
		return
	lens_clock -= delta
	if lens_clock > 0.0:
		return
	lens_clock = 8.0
	var target: Dictionary = target_for_weapon()
	if not target.is_empty():
		fire_special("well", 3, target)

# --- active skills ---

func skill_cd_scale() -> float:
	return .5 if mode == "boss" and "jam" in run.rules() and not boss_actor().is_empty() else 1.0

func tick_skills(delta: float) -> void:
	var rate: float = skill_cd_scale()
	for id in run_cd.keys():
		run_cd[id] = maxf(0.0, float(run_cd[id]) - delta * rate)
	dash_t = maxf(0.0, dash_t - delta)
	if salvo_t > 0.0:
		salvo_t -= delta
		if salvo_t <= 0.0:
			salvo_t = 0.0
			slump_t = D.SALVO_SLUMP
	else:
		slump_t = maxf(0.0, slump_t - delta)

func run_skill_ready(id: String) -> bool:
	return run.has(id) and float(run_cd.get(id, 0.0)) <= 0.0 and mode in ["wave", "boss"]

func cast_run_skill(id: String) -> bool:
	if not run_skill_ready(id):
		return false
	run_cd[id] = float(D.SKILL_COOLDOWN[id])
	match id:
		"dash":
			dash_t = D.DASH_TIME
			# The jump's shock: every threat takes the hardest single round the core can fire.
			var best: float = 0.0
			var best_i: int = 0
			for w in run.weapons:
				var s: float = shot_damage(int(w.idx))
				if s > best:
					best = s
					best_i = int(w.idx)
			for e in enemies.duplicate():
				if not bool(e.dead):
					apply_damage(e, best, 1 << 20, best_i)
			shell_burst.emit(defense_position(), 420.0, -1, true)
			add_effect(defense_position(), "boss_burst", 90.0, best_i)
		"salvo":
			salvo_t = D.SALVO_TIME
			slump_t = 0.0
	calc.clear()
	run_skill.emit(id)
	return true
