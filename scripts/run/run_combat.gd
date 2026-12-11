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
signal hand_bonus(kind: String, at: Vector2)   # TODO 480: a picked target's bonus paid ("cash" / "crack")
signal staked_lost(kind: String, cost: Dictionary)   # TODO 517: a staked fight lost (cost: {kind, cash, chip}); 全押: kind "run"
signal boss_retreated(left: int)               # TODO 503: a colossus fight lost, a rewind spent: back to the stop
signal retreated(boss: bool, left: int)        # TODO 507: any fight lost with a rewind spent: back to the stop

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
# TODO 480 (batch 1): the pledge's counter-blows waiting for the next step, its cooldown; the hand's bonuses.
var pledge_queue: Array = []
var pledge_ready: float = 0.0
var pledge_depth: int = 0
var hand_cash: int = 0
var hand_cracks: int = 0
var hand_cash_ready: float = 0.0
var hand_crack_ready: float = 0.0
# TODO 480 (batch 2): the lineage chip's first shots per gun (the cosmos kind), the charge chip's rate window.
var lineage_left: Dictionary = {}
var charge_times: Array = []
var support_told: bool = false   # the celestial fleet's gun has said it fired in the city
var hp_start: float = 100.0      # TODO 500: the core as the fight began (a collapse cuts from here)
# TODO 500: the chain receipt (连锁结算单): the fight's biggest shot as the chips worked it out, kept from the
# pipeline itself (never worked out again): {gun, base, steps [{id, op, v, after}], value, power, support, number}.
var best_shot: Dictionary = {}
var pressure_spawning: bool = false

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
		if k >= 0 and not D.GUN_LOOK.has(int(w.idx)):
			# (a gun with its own classic look stands on the roof too, but run_fx.gd draws it as itself)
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
	if run != null:
		# (TODO 511: the player's pick first for the planetary guns too, the colossus included, until it is spoken for)
		var focus: Dictionary = find_enemy(priority_id)
		if not focus.is_empty() and pending_hp(focus) > 0.0001:
			target = focus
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
	var support_k: float = D.CITY_SUPPORT_MULT if body_stage > stage else 1.0   # (the celestial fleet's gun, a scale early)
	note_best(gid, base, res, scale_power(), support_k)
	body_cache = float(res.value) * scale_power() * support_k / maxf(.001, every * star * body_modes.shot_share(body_stage, slot))
	fire_body_once(body_stage, slot, target, lanes, beat)
	body_cache = -1.0
	if body_stage > stage and not support_told:
		support_told = true
		notice.emit(D.t("天体炮开火"))
	charge_on_body()

func body_reach() -> int:
	# The celestial fleet (design 3.4): its first scale's gun fires in the city already; nothing else is let early.
	if run != null and stage == 0 and bool(run.fleet_def().get("city_support", false)):
		return 1
	return stage

func blast_area_bonus() -> float:
	# The lineage chip's galaxies: a kill's blast reaches 30% further.
	return super() + (float(D.LINEAGE.galaxy.blast) - 1.0 if run != null and live("lineage") and RunModules.body_kinds(run).has("galaxy") else 0.0)

func charge_on_body() -> void:
	# The charge chip (design 2.4): every planetary gun's attack in a fight, at most 4 a second, feeds the
	# counting chip on its left (the opener back towards 3, the echo up to its mark), or stacks its own x1.15.
	if run == null or not live("charge") or not mode in ["wave", "boss"]:
		return
	var per: int = int(D.ENGINE.charge.per_second)
	charge_times = charge_times.filter(func(t): return float(t) > elapsed - 1.0)
	if charge_times.size() >= per:
		return
	charge_times.append(elapsed)
	var tgt: String = str(RunModules.plan(run, short_off.keys()).get("charge_left", ""))
	match tgt:
		"opener":
			for g in opener_left:
				opener_left[g] = mini(D.OPENER_SHOTS, int(opener_left[g]) + 1)
			write_counts()
			module_progress.emit("opener")
		"echo":
			var mark: int = RunModules.echo_every(run)
			for g in echo_count:
				echo_count[g] = mini(mark, int(echo_count[g]) + 1)
			write_counts()
			module_progress.emit("echo")
		_:
			var st: Dictionary = RunModules.state(run, "charge")
			st["stacks"] = mini(int(D.ENGINE.charge.stacks), int(st.get("stacks", 0)) + 1)
	module_progress.emit("charge")

var body_cache: float = -1.0   # the hit of the planetary gun being fired (after the chips)

static func body_gun(body_stage: int, slot: int) -> int:
	# The "gun" a planetary gun is to the chips and the strip (never a weapon index).
	return 100 + body_stage * 10 + slot

func body_hit_base(body_stage: int, slot: int) -> float:
	# A planetary gun's hit before the chips, as fire_body hands it to them (the supply stop's
	# heavy-armour line reads it).
	return body_base(body_stage) * float(ATTACK_EVERY.get(body_attack(body_stage, slot), 1)) * star_scale(body_stage, slot)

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
	if run != null:
		run.begin_stake()
		hp_start = run.hp
	stage = scale_index()
	wave = clampi(int(b.zone) + 1, 1, 10)  # the place's own sky
	sync_loadout()
	begin()
	Campaign.start_wave(self)
	health = run.hp
	run_health = health

func start_boss_fight() -> void:
	blind = run.current() if run != null else {}
	if run != null:
		run.begin_stake()
		hp_start = run.hp
	stage = scale_index()
	wave = 10
	sync_loadout()
	begin()
	Campaign.start_boss(self)
	health = run.hp
	run_health = health
	draw_lottery()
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

func peak_kind() -> String:
	# TODO 468: the campaign's peak waves (a pack, a vanguard ship) are not the expedition's: its own
	# fights and its scale's roster only.
	return ""

func pick_boss_skill() -> String:
	# TODO 468: a scale may give its colossus its own moves (D.BOSS_MOVES, scale -> the rotation);
	# without an entry it keeps the classic one move (or the Earth's three).
	var list: Array = D.BOSS_MOVES.get(scale_index(), []) if run != null else []
	if list.is_empty():
		return super()
	var kind: String = str(list[boss_moves_used % list.size()])
	boss_moves_used += 1
	return kind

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
	pledge_queue.clear()
	pledge_ready = 0.0
	pledge_depth = 0
	hand_cash = 0
	hand_cracks = 0
	hand_cash_ready = 0.0
	hand_crack_ready = 0.0
	charge_times.clear()
	support_told = false
	best_shot = {}
	hand_marks.clear()
	priority_id = -1
	paused = false
	for id in run_cd:
		run_cd[id] = 0.0
	reset_counts()
	roulette_gun = -1
	lottery_until = 0.0
	lottery_mult = 1.0
	lottery_rate_until = 0.0
	spin_roulette()
	short_off.clear()
	short_warn.clear()
	short_clock = D.SHORT_EVERY
	brace_win.clear()
	phase_clock = D.PHASE_EVERY
	reset_moves()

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
	if mode in ["wave", "boss"] and not pledge_queue.is_empty():
		var blows: Array = pledge_queue
		pledge_queue = []
		for amt in blows:
			pledge_blow(float(amt))
	if mode in ["wave", "boss"]:
		auto_lens(delta)
		split_check()
	if mode == "boss":
		tick_rules(delta)
	if mode == "wave" and living_count() >= D.FIELD_CAP:
		spawn_clock = maxf(spawn_clock, .05)   # (a full screen: the next ones wait their turn)
	# TODO 468: the campaign's late threats (runner, jammer, bastion, rift) and the colossus's weak
	# points are not brought out here: their clocks never run down.
	special_clock = 1.0e9
	weak_clock = 1.0e9
	if mode == "boss":
		tick_moves(delta)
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
	# TODO 517: the stake. 全押 lost: the run is over, rewinds or not. Any other stake lost with a rewind left: the
	# rewind spent, its cost taken (小注 half the points, 大注 a chip), back to the stop.
	if run != null and mode in ["wave", "boss"] and str(run.stake) == "all":
		run.note_stake(false)
		run.stats["allin_lost"] = true
		staked_lost.emit("run", {"kind": "run"})
		health = 0.0
		end_fight(false)
		return
	if run != null and int(run.rewinds) > 0 and mode in ["wave", "boss"]:
		# TODO 503: a colossus is not fought again as it was: the rewind takes the run back to the stop before it.
		# TODO 507: a place on the route too (the run back way below stays for nothing now: kept for the classic shape).
		run.rewinds = int(run.rewinds) - 1
		var staked: String = str(run.stake)
		var cost: Dictionary = run.stake_loss() if staked != "none" else {}
		retreat_fight()
		if staked != "none":
			run.last_pay["stake"] = staked
			run.last_pay["stake_loss"] = cost
			staked_lost.emit(staked, cost)
		return
	if run != null:
		run.note_stake(false)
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

func retreat_fight() -> void:
	var boss: bool = mode == "boss"
	add_effect(defense_position(), "breach", 120.0)
	run.stats.kills = int(run.stats.kills) + fight_kills
	for w in fight_damage:
		run.stats.damage[w] = float(run.stats.damage.get(w, 0.0)) + float(fight_damage[w])
	clear_battle()
	mode = "run_idle"
	mode_time = 0.0
	run.retreat(hp_start)
	health = run.hp
	run_health = run.hp
	if boss:
		boss_retreated.emit(int(run.rewinds))
	retreated.emit(boss, int(run.rewinds))

func note_leak(e: Dictionary) -> void:
	super(e)
	run_health = health
	if run != null and run.has("streak") and RunModules.grow(run, "streak") > 0.0:
		run.on_leak()
		module_fired.emit("streak", D.t("清零"), Vector2(e.pos))
	if run != null and mode == "boss" and "tax" in run.rules() and int(run.money) > 0:
		# The golden maw: each threat that gets through takes points off the run, now (taken, not spent).
		run.lose_money(D.TAX)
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
	# The gap the gun waits between volleys: never under the floor. What the fire rate makes past it is
	# not lost: the volley holds that many logical shots (fire_volley).
	return maxf(D.FIRE_FLOOR, shot_interval_raw(index))

func shot_interval_raw(index: int) -> float:
	# The gap the fire rate asks for, with no floor (only a guard against a division by nothing).
	var w: Dictionary = D.WEAPONS.get(index, D.WEAPONS[0])
	var t: float = float(w.interval)
	if live("overclock"):
		t /= 1.25
	if salvo_t > 0.0:
		t /= 3.0
	elif slump_t > 0.0:
		t *= 2.0
	if live("profit"):
		t /= 1.0 + RunModules.grow(run, "profit")   # (the profit furnace: every point spent, 1% faster for good)
	if roulette_gun == index:
		t /= float(D.GAMBLE.roulette.rate)
	if lottery_rate_until > elapsed:
		t /= float(D.GAMBLE.lottery.rate)
	if dilate_until > elapsed:
		t *= dilate_k   # (the time dilation: the guns, not the planetary guns, shoot slower)
	if run != null:
		t /= RunModules.fire_rate(run, short_off.keys())   # (the chips' plan: the swap chip's rate, the one the preview shows)
	return maxf(0.002, t)

func volley_size(index: int) -> float:
	# How many logical shots one volley of the gun is worth (1 while the gap is over the floor).
	return maxf(1.0, D.FIRE_FLOOR / shot_interval_raw(index))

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

func has_trait(t: String) -> bool:
	# (TODO 480: rung 2's elite fights carry two traits)
	return str(blind.get("trait", "mixed")) == t or str(blind.get("trait2", "")) == t

func hp_scale(_at_wave: int = -1) -> float:
	var b: Dictionary = blind
	if str(b.get("kind", "")) == "boss":
		# (the colossus's guards and fragments: as strong as the route's last place, plain — the
		# boss fight's x2 is the colossus's own)
		b = {"kind": "small", "step": D.BOSS_STEP - 1}
	var k: float = D.ENEMY_HP / 100.0 * (run.enemy_mult(b) if run != null and not b.is_empty() else 1.0)
	if has_trait("rain"):
		k *= .6
	if bool(blind.get("elite_plus", false)):
		k *= D.PLUS_HP   # (rung 3: a strengthened place)
	if run != null:
		k *= run.pressure_hp()   # (TODO 500: x1.5 a level of pressure)
	if scale_index() > 0 and str(blind.get("kind", "")) != "boss":
		k *= float(D.STEP_HP_LATE[clampi(int(blind.get("step", 0)), 0, D.STEP_HP_LATE.size() - 1)])   # (TODO 507: the last places past the city)
	return k

func boss_max_hp() -> float:
	return D.BOSS_HP * (run.boss_mult() * run.pressure_hp() if run != null else 1.0)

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
	var table: Array = D.STEP_COUNTS_CITY if scale_index() == 0 else D.STEP_COUNTS
	var st: int = clampi(int(blind.get("step", 0)), 0, table.size() - 1)
	var n: int = int(table[st]) + int(D.BLINDS[str(blind.get("kind", "small"))].count)   # (TODO 507 / 510: by the place's step)
	if has_trait("rain"):
		n = int(n * 1.6)
	var plus_k: float = D.PLUS_COUNT if bool(blind.get("elite_plus", false)) else 1.0   # (rung 3: a strengthened place, +20%)
	if run != null:
		plus_k *= run.pressure_count()   # (TODO 500: +20% a level of pressure)
	# (TODO 461: one jump in number out of the city, then barely more)
	return int(round(n * plus_k * float(D.COUNT_SCALE[clampi(scale_index(), 0, D.COUNT_SCALE.size() - 1)])))

func wave_seconds() -> float:
	return D.FIGHT_SECONDS

func min_alive() -> int:
	return 0

func pick_arch() -> String:
	var t: String = fight_trait()
	if has_trait("iron"):
		t = "iron"   # (both traits: the rain's numbers and health, the iron's armour)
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
	if run != null and pledge_check(e):
		return float(e.get("pledge_short", 0.0))   # (pledged: the points paid instead; what they fell short by, off the core)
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

# --- the pledge (TODO 480, design 2.4): a leak paid in points, answered across the field ---

func pledge_check(e: Dictionary) -> bool:
	# Judged once per threat, the first time its breach is asked for (the classic asks twice).
	if e.has("pledge_judged"):
		return bool(e.get("pledged", false))
	e["pledge_judged"] = true
	if not live("pledge") or bool(e.get("fragment", false)):
		return false
	var spec: Dictionary = D.ENGINE.pledge
	var st: Dictionary = RunModules.state(run, "pledge")
	if int(st.get("count", 0)) >= int(spec.max) or elapsed < pledge_ready:
		return false   # (spent for this fight, or cooling: the leak hurts as ever)
	st.count = int(st.get("count", 0)) + 1
	pledge_ready = elapsed + float(spec.cool)
	e["pledged"] = true
	var took: int = run.lose_money(int(spec.cost))
	e["pledge_short"] = float(int(spec.cost) - took)
	var whole: float = float(e.get("unit_hp", 0.0)) * float(e.get("initial_members", 1))
	pledge_queue.append(whole * float(spec.share))
	run.stats["pledged"] = int(run.stats.get("pledged", 0)) + 1
	module_fired.emit("pledge", D.t("抵押 · 战备点 -%d") % int(spec.cost), Vector2(e.pos))
	module_progress.emit("pledge")
	return true

func pledge_blow(amount: float) -> void:
	# The counter-blow: every threat on the field takes the same number (the colossus 2% of its health at most).
	if amount <= 0.0:
		return
	pledge_depth += 1
	var boss_cap: float = float(D.ENGINE.pledge.boss_cap) * boss_max_hp()
	for o in enemies.duplicate():
		if bool(o.dead):
			continue
		apply_damage(o, minf(amount, boss_cap) if bool(o.boss) else amount, 1 << 20, 0)
	pledge_depth -= 1
	shell_burst.emit(defense_position(), 420.0, -1, true)

# --- the hand's bonuses (TODO 480, design 6): a picked target, shot down ---

func plain_hp() -> float:
	# One plain threat's health in this fight (the swarm's one member).
	var norm: Array = arch_norm(stage)
	return 100.0 * hp_scale() / (WAVE_SCALE if stage > 0 else 1) * float(ARCH_HP.swarm) * float(norm[0])

func hand_check(e: Dictionary) -> void:
	# The player's pick shot down: a big one pays a point, an armoured one cracks the ones near it.
	if run == null or bool(e.boss) or not (int(e.id) == int(priority_id) or hand_marks.has(int(e.id))) or pledge_depth > 0:
		return
	var h: Dictionary = D.HAND
	var whole: float = float(e.unit_hp) * float(e.initial_members)
	if whole >= float(h.big) * plain_hp() and hand_cash < int(h.cash_max) and elapsed >= hand_cash_ready:
		hand_cash += 1
		hand_cash_ready = elapsed + float(h.cool)
		run.earn(int(h.cash))
		run.stats["hand_pay"] = int(run.stats.get("hand_pay", 0)) + int(h.cash)
		hand_bonus.emit("cash", Vector2(e.pos))
	if (str(e.get("arch", "")) == "armored" or bool(e.elite)) and hand_cracks < int(h.crack_max) and elapsed >= hand_crack_ready:
		hand_cracks += 1
		hand_crack_ready = elapsed + float(h.cool)
		run.stats["hand_cracks"] = int(run.stats.get("hand_cracks", 0)) + 1
		for o in enemies:
			if not bool(o.dead) and not bool(o.boss) and Vector2(o.pos).distance_to(Vector2(e.pos)) <= float(h.crack_reach):
				o["crack_until"] = elapsed + float(h.crack_time)
		hand_bonus.emit("crack", Vector2(e.pos))

func hand_big(e: Dictionary) -> bool:
	# Whether a threat is big enough for the hand's point (the HUD rings it).
	return not bool(e.boss) and float(e.unit_hp) * float(e.initial_members) >= float(D.HAND.big) * plain_hp()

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
	lineage_left.clear()
	for w in run.weapons:
		opener_left[int(w.idx)] = D.OPENER_SHOTS if run.has("opener") else 0  # (counted even while shorted)
		echo_count[int(w.idx)] = 0
		lineage_left[int(w.idx)] = int(D.LINEAGE.cosmos.first)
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

var volley_carry: Dictionary = {}   # weapon -> the part of a logical shot the last volleys did not make
var volley_depth: int = 0           # > 0 while a volley is being worked out (an echo's replay inside one is not batched again)
var volley_bulk: bool = false       # the folded shot of a volley: the average of the ones worked out, no counts of its own
var volley_vals: Array = []         # the numbers of this volley's logical shots (the folded shot is their average)
var echo_made: int = 0              # replays this volley has made
var echo_owed: int = 0              # echoes past the batch cap: they fold into one replay at the end
var volley_log: Dictionary = {"volleys": 0, "logical": 0, "folded": 0, "replays": 0, "owed": 0}   # tests

func fire_weapon(index: int, target: Dictionary) -> void:
	# One volley of the gun (TODO 480). Under the floor's gap it is one shot. Faster, it is as many
	# logical shots as the rate is worth (at most LOGICAL_CAP, each through the chips on its own, so
	# heavy armour, the gambling chips' rolls and floors, the counts and the focus stacks see single
	# shots), and what is past the cap is one more shot of their average, times the shots it stands for.
	if run == null or target.is_empty() or echo_replay or volley_depth > 0 or not run.owns_weapon(index) or suppress_until.has(index):
		fire_one(index, target)
		return
	if WEAPON_MODES[index] == "sling" and not sling.is_empty():
		return
	var raw: float = shot_interval_raw(index)
	if raw >= D.FIRE_FLOOR:
		volley_carry.erase(index)
		fire_one(index, target)
		return
	var total: float = D.FIRE_FLOOR / raw + float(volley_carry.get(index, 0.0)) + 1.0e-6   # (a hair over: 2.9999999 is three)
	var n: int = int(floor(total))
	volley_carry[index] = total - n
	var logical: int = mini(n, D.LOGICAL_CAP)
	volley_depth += 1
	volley_vals.clear()
	echo_made = 0
	echo_owed = 0
	var cur: Dictionary = target
	var done: int = 0
	for j in logical:
		if j > 0 and (bool(cur.dead) or pending_hp(cur) <= 0.0):   # (TODO 511: the picked one too, once it is spoken for)
			cur = target_for_weapon()   # (the one before is spoken for: the next round goes on to the next)
			if cur.is_empty():
				break
		quiet_fire = j >= D.VISIBLE_SHOTS
		var before: int = shots.size()
		fire_one(index, cur)
		if quiet_fire:
			for k in range(before, shots.size()):
				shots[k]["quiet"] = true
				shots[k]["age"] = shots[k].duration   # (settles at once: only the first rounds are drawn)
		done += 1
	quiet_fire = false
	var rest: int = n - done if done == logical else 0
	volley_log.volleys += 1
	volley_log.logical += done
	if rest > 0 and not volley_vals.is_empty():
		# The folded shot: the average of the shots worked out, times the number it stands for.
		if bool(cur.dead) or pending_hp(cur) <= 0.0:
			cur = target_for_weapon()
		if not cur.is_empty():
			var mean: float = 0.0
			for v in volley_vals:
				mean += float(v)
			mean /= volley_vals.size()
			volley_bulk = true
			volley_mean = mean
			volley_keep = float(rest)
			hit_units = float(rest)
			quiet_fire = true
			var before2: int = shots.size()
			fire_one(index, cur)
			for k in range(before2, shots.size()):
				shots[k]["quiet"] = true
				shots[k]["units"] = float(rest)
				shots[k]["age"] = shots[k].duration
			quiet_fire = false
			volley_keep = 1.0
			hit_units = 1.0
			volley_bulk = false
			volley_log.folded += rest
			if live("echo"):
				# (the folded shots count for the echo too: whatever they make folds into one more replay)
				var every: int = RunModules.echo_every(run)
				var have: int = int(echo_count.get(index, 0)) + rest
				echo_owed += have / every
				echo_count[index] = have % every
				write_counts()
	if echo_owed > 0 and not cur.is_empty():
		# The echoes past the batch cap, folded into one replay worth that many.
		var again: Dictionary = cur if not bool(cur.dead) else target_for_weapon()
		if not again.is_empty():
			volley_log.owed += echo_owed
			echo_replay = true
			volley_keep = float(echo_owed)
			hit_units = float(echo_owed)
			var before3: int = shots.size()
			fire_one(index, again)
			for k in range(before3, shots.size()):
				shots[k]["units"] = float(echo_owed)
			volley_keep = 1.0
			hit_units = 1.0
			echo_replay = false
			module_fired.emit("echo", D.t("回响 ×%d") % echo_owed, Vector2(again.pos))
	volley_depth -= 1
	volley_vals.clear()

var volley_mean: float = 0.0

func fire_one(index: int, target: Dictionary) -> void:
	# One shot of the gun through the chips (what fire_weapon was before the volleys).
	if run != null and suppress_until.has(index):
		return  # (the pulse has this gun jammed)
	if run == null or target.is_empty() or not run.owns_weapon(index):
		super.fire_weapon(index, target)
		return
	if WEAPON_MODES[index] == "sling" and not sling.is_empty():
		return  # the mass is still circling: no shot until it is thrown (its laps bank the volleys)
	var base: float = base_shot(index)
	var power: float = scale_power()
	var track: Array = focus_track.get(index, [-1, -1])
	var stacks: int = int(track[1]) + 1 if int(track[0]) == int(target.id) else 0
	var ctx: Dictionary = {"focus_stacks": stacks, "opener": int(opener_left.get(index, 0)) > 0 and live("opener"),
		"lineage_first": int(lineage_left.get(index, 0)) > 0,
		"charge": live("charge") and str(RunModules.plan(run, short_off.keys()).get("charge_left", "")) == "" and int(RunModules.state(run, "charge").get("stacks", 0)) > 0}
	if volley_bulk:
		# (the folded shot: the average of the others, no roll, no count of its own; the stacks go on by what it stands for)
		focus_track[index] = [int(target.id), stacks + int(volley_keep) - 1]
		ctx["opener"] = false
		shot_base[index] = base
		shot_ctx[index] = ctx
		shot_cache[index] = volley_mean
		shot_mult[index] = volley_mean / power / maxf(.001, base)
		super.fire_weapon(index, target)
		shot_cache.erase(index)
		return
	focus_track[index] = [int(target.id), stacks]
	if live("gambler"):
		ctx["gambler"] = RunModules.pity_roll(run, "gambler", rng)   # (the roll, with its floor)
		module_progress.emit("gambler")
	if lottery_until > elapsed:
		ctx["lottery"] = lottery_mult
	var res: Dictionary = RunModules.pipeline(self, index, target, base, ctx)
	for st in res.steps:
		module_feed.emit(str(st.id), index, str(st.op), float(st.v))
	shot_base[index] = base
	shot_ctx[index] = ctx
	var number: float = float(res.value) * power
	if not is_finite(number):
		number = base * power
	shot_cache[index] = minf(number, D.DMG_CAP)
	shot_mult[index] = float(res.value) / maxf(.001, base)
	note_best(index, base, res, power, 1.0)
	if volley_depth > 0 and not echo_replay:
		volley_vals.append(shot_cache[index])
	super.fire_weapon(index, target)
	shot_cache.erase(index)
	if not echo_replay:
		lineage_left[index] = maxi(0, int(lineage_left.get(index, 0)) - 1)
		if bool(ctx.get("charge", false)):
			var cst: Dictionary = RunModules.state(run, "charge")
			cst["stacks"] = maxi(0, int(cst.get("stacks", 0)) - 1)
			module_progress.emit("charge")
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
			if volley_depth > 0 and echo_made >= D.EVENT_BATCH_CAP - 1:
				echo_owed += 1   # (past the batch cap: it folds into the one replay at the volley's end)
				return
			# The same shot again, every chip on it worked out again.
			var again: Dictionary = target if not bool(target.dead) else target_for_weapon()
			if not again.is_empty():
				echo_replay = true
				if volley_depth > 0:
					echo_made += 1
					volley_log.replays += 1
				fire_one(index, again)
				echo_replay = false
				module_fired.emit("echo", D.t("回响"), Vector2(again.pos))
		else:
			write_counts()
			module_progress.emit("echo")

func note_best(gun: int, base: float, res: Dictionary, power: float, support: float) -> void:
	# The receipt keeps the fight's biggest shot: the pipeline's own record of it.
	var number: float = minf(float(res.value) * power * support, D.DMG_CAP)
	if not is_finite(number) or number <= float(best_shot.get("number", 0.0)):
		return
	best_shot = {"gun": gun, "base": base, "steps": (res.steps as Array).duplicate(true), "value": float(res.value), "power": power, "support": support, "number": number}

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
	var gun: bool = weapon_index >= 0 and weapon_index < STAGE_COUNT and pledge_depth == 0
	if float(e.get("crack_until", -1.0)) > elapsed:
		k *= float(D.HAND.crack_mult)   # (cracked by a picked armoured kill: +25%)
	if e.has("slab") and amount < armor_floor() * .5:
		amount *= .5   # (the slab: a light hit barely chips the rock)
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
		if "armor" in rules and amount * k / maxf(1.0, hit_units) < armor_floor():
			# Too light to dent it (TODO 477): the round does a quarter of its damage.
			add_effect(Vector2(e.pos) + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20)), "impact", 6.0, weapon_index)
			k *= .25
		if "split" in rules and escorts_alive() > 0:
			k *= .3
		if not skill.is_empty() and str(skill.kind) == "coma_shield" and str(skill.phase) == "active":
			k *= .3   # (the coma's shield: three tenths for its three seconds)
		if "brace" in rules and gun and burst_depth < 0 and braced(weapon_index):
			# Bracing armour: each gun's first rounds of every window glance off.
			add_effect(Vector2(e.pos) + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20)), "impact", 6.0, weapon_index)
			return 0.0
	var dead_before: bool = bool(e.dead)
	var room: float = 0.0   # (TODO 478: what the threat could still take, for the overflow)
	if not bool(e.boss):
		room = float(e.get("shield", 0.0)) + float(e.hp) + float(maxi(0, int(e.members) - 1)) * float(e.unit_hp)
	var dealt: float = super(e, amount * k, cap, weapon_index, critical, defer_reward, target_part)
	if bool(e.boss) and dealt > 0.0 and mirror_until > elapsed:
		reflect_blow(dealt)
	if gun:
		fight_damage[weapon_index] = float(fight_damage.get(weapon_index, 0.0)) + dealt
		run.stats.best_hit = maxf(float(run.stats.best_hit), amount * k)
		var bb: Dictionary = run.stats.get("best_by", {})
		bb[weapon_index] = maxf(float(bb.get(weapon_index, 0.0)), amount * k)   # (each gun's best, for the locks)
		run.stats.best_by = bb
	var mult_shown: float = k * (float(shot_mult.get(weapon_index, 1.0)) if gun else 1.0) * (2.0 if critical else 1.0)
	var killed: bool = bool(e.dead) and not dead_before
	if dealt > 0.0:
		run_hit.emit(Vector2(e.pos), dealt, mult_shown, weapon_index, killed)
	if killed and not bool(e.boss):
		fight_kills += int(e.initial_members)
		if live("breeder"):
			var bst: Dictionary = RunModules.state(run, "breeder")
			bst.grow = float(bst.get("grow", 0.0)) + float(D.ENGINE.breeder.step)   # (the breeding furnace: every kill, for good)
		if live("overflow") and overflow_depth < int(D.ENGINE.overflow.hops):
			var spare: float = amount * k - room
			if spare > 1.0e-6:
				pass_overflow(e, spare, weapon_index)
		var arch: String = str(e.get("arch", ""))
		hand_check(e)
		if inert_at(Vector2(e.pos)):
			return dealt  # (inert wreckage: by the colossus a kill sets nothing off)
		if live("bounty") and arch != "" and str(RunModules.state(run, "bounty").mark) == arch:
			run.on_kill(arch)
			module_fired.emit("bounty", D.t("悬赏 +%d") % int(D.BOUNTY_STEP), Vector2(e.pos))
			module_progress.emit("bounty")
		var whole: float = float(e.unit_hp) * float(e.initial_members)
		if live("fuse") and burst_depth < 1 and RunModules.pity_roll(run, "fuse", rng):
			# The blind fuse: a kill that goes off (the chain's blast), rolled with its floor.
			queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": whole * D.CHAIN, "weapon": maxi(0, weapon_index), "depth": burst_depth + 1})
			splash_boss(Vector2(e.pos), whole * D.CHAIN, weapon_index)
			module_fired.emit("fuse", D.t("引爆"), Vector2(e.pos))
		if live("fuse"):
			module_progress.emit("fuse")
		if live("dice"):
			if RunModules.pity_roll(run, "dice", rng):
				run.earn(int(D.GAMBLE.dice.cash))
				module_fired.emit("dice", D.t("+%d 点") % int(D.GAMBLE.dice.cash), Vector2(e.pos))
			module_progress.emit("dice")
		if live("chain") and burst_depth < 1:
			queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": whole * D.CHAIN, "weapon": maxi(0, weapon_index), "depth": burst_depth + 1})
			splash_boss(Vector2(e.pos), whole * D.CHAIN, weapon_index)
			module_fired.emit("chain", D.t("殉爆"), Vector2(e.pos))
		if live("aftershock") and burst_depth < 1:
			queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": whole * D.AFTERSHOCK, "weapon": maxi(0, weapon_index), "depth": burst_depth + 1})
			splash_boss(Vector2(e.pos), whole * D.AFTERSHOCK, weapon_index)
			module_fired.emit("aftershock", D.t("余波"), Vector2(e.pos))
	return dealt

# --- the gambling chips (TODO 474) ---

func spin_roulette() -> void:
	# A fight begins: the wheel turns (50%, a sure one after two blanks) and gives one gun its speed.
	if run == null or not live("roulette") or run.weapons.is_empty():
		return
	if RunModules.pity_roll(run, "roulette", rng):
		roulette_gun = int(run.weapons[rng.randi() % run.weapons.size()].idx)
		module_fired.emit("roulette", D.t("轮盘 · %s") % str(D.WEAPONS.get(roulette_gun, {}).get("name", "")), defense_position())
	module_progress.emit("roulette")

func draw_lottery() -> void:
	# The colossus's fight begins: a ticket is drawn. After two consolations the next is the jackpot.
	if run == null or not live("lottery"):
		return
	var g: Dictionary = D.GAMBLE.lottery
	var st: Dictionary = RunModules.state(run, "lottery")
	var r: float = rng.randf()
	var prize: String = "jackpot" if int(st.get("miss", 0)) >= int(g.n) or r < .25 else ("rate" if r < .5 else "heal")
	if prize == "heal":
		st["miss"] = int(st.get("miss", 0)) + 1
		health = minf(run.core_max, health + float(g.heal))
		run_health = health
		module_fired.emit("lottery", D.t("安慰奖 · 核心生命 +%d") % int(g.heal), defense_position())
	else:
		st["miss"] = 0
		if prize == "jackpot":
			lottery_until = elapsed + float(g.jackpot_time)
			lottery_mult = float(g.jackpot)
			module_fired.emit("lottery", D.t("头奖 · 单发伤害 ×%d") % int(g.jackpot), defense_position())
		else:
			lottery_rate_until = elapsed + float(g.rate_time)
			module_fired.emit("lottery", D.t("二奖 · 射速 +60%"), defense_position())
	module_progress.emit("lottery")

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
				module_fired.emit(str(id), D.t("断电"), defense_position())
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

var overflow_depth: int = 0

func pass_overflow(from: Dictionary, spare: float, weapon_index: int) -> void:
	# The overflow: what a kill did not need goes whole to the nearest threat alive (it is damage passed
	# on, not an effect of the kill, so inert wreckage does not stop it); if that dies too with some left,
	# on again, four jumps at most.
	var best: Dictionary = {}
	var near: float = INF
	for o in enemies:
		if bool(o.dead) or o == from or pending_hp(o) <= 0.0001:
			continue
		var d: float = Vector2(o.pos).distance_to(from.pos)
		if d < near:
			near = d
			best = o
	if best.is_empty():
		return
	overflow_depth += 1
	module_fired.emit("overflow", D.t("溢流"), Vector2(best.pos))
	apply_damage(best, spare, 1 << 20, maxi(0, weapon_index))
	overflow_depth -= 1

func reflect_blow(dealt: float) -> void:
	# The mirror nave: every 1% of the colossus's health taken in its window costs the core 1 point,
	# up to a cap by phase (20, 25, 30).
	mirror_dealt += dealt
	var cap: float = [20.0, 25.0, 30.0][clampi(move_phase() - 1, 0, 2)]
	var due: float = minf(cap, 100.0 * mirror_dealt / maxf(1.0, boss_max_hp()))
	var step: float = due - mirror_lost
	if step < .05:
		return
	mirror_lost = due
	health = maxf(0.0, health - step)
	run_health = health
	add_effect(defense_position(), "breach", 40.0)
	if health <= 0.0 and mode == "boss":
		fail_stage()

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
	# (TODO 468: only the city's and the Oort cloud's meteor rain makes rain; the summoned fleet of the
	# inner planets and the corona's escorts are guards like any other.)
	var rain: bool = str(skill.get("phase", "")) == "active" and str(skill.get("kind", "")) == "meteor_rain"
	if not split_spawning and not rain and not pressure_spawning:
		escort_turn += 1
		if not opening and escort_turn % 3 != 0:
			return
		count = 4 if opening else 2   # (TODO 505: twice the guards, each half as tough)
		if run != null and str(run.stake) != "none":
			count = int(ceil(count * run.pressure_count()))   # (TODO 517: more guards under a stake)
	var before: int = enemies.size()
	super(count, opening)
	if rain:
		for i in range(before, enemies.size()):
			enemies[i].unit_hp = float(enemies[i].unit_hp) * D.RAIN_HP
			enemies[i].hp = enemies[i].unit_hp
			enemies[i]["rain"] = true

# TODO 511 (the user: "it locks on to odd ones; it should take the one nearest the ground"): the expedition's
# guns and turrets take the threat nearest the ground (the defense line), by where it is on the screen, not by
# the time it has left; one already spoken for by rounds in flight is passed over. A player's click locks every
# weapon on its threat, first of all (a clear reticle); a click on nothing lets it go; dead, the guns go back.
const URGENT_GAP := 150.0   # (a guard this near the ground comes before the colossus)

func ground_gap(e: Dictionary) -> float:
	# How far a threat is from the ground: in the city its height over the defense line; out in space, where
	# there is no ground, its distance from the core.
	var core: Vector2 = defense_position()
	if stage == 0:
		return maxf(0.0, core.y - float(Vector2(e.pos).y))
	return Vector2(e.pos).distance_to(core)

func nearest_ground(skip_boss: bool) -> Dictionary:
	var best: Dictionary = {}
	var gap: float = INF
	for e in enemies:
		if bool(e.dead) or pending_hp(e) <= 0.0001 or (skip_boss and bool(e.boss)):
			continue
		var g: float = ground_gap(e)
		if g < gap:
			gap = g
			best = e
	return best

func target_for_weapon() -> Dictionary:
	if run == null:
		return super()
	# The player's pick comes first, always (a guard or the colossus alike), until the rounds in flight are
	# enough to bring it down: then the spare guns go on to the one nearest the ground (TODO 511, the user).
	var picked: Dictionary = find_enemy(priority_id)
	if not picked.is_empty() and pending_hp(picked) > 0.0001:
		return picked
	picked = {}
	# In a boss fight the guns stay on the boss, unless a guard is near the ground.
	if mode == "boss":
		var urgent: Dictionary = {}
		var gap: float = URGENT_GAP
		for e in enemies:
			if bool(e.dead) or bool(e.boss) or e.has("sat") or pending_hp(e) <= 0.0001:
				continue
			var g: float = ground_gap(e)
			if g < gap:
				gap = g
				urgent = e
		if not urgent.is_empty():
			return urgent
		if "split" in run.rules() and escorts_alive() > 0:
			# The split shield: its guards first, they are what holds the damage off.
			for e in enemies:
				if not bool(e.dead) and str(e.kind) == "escort" and not e.has("rain") and not e.has("hit") and pending_hp(e) > 0.0001:
					return e
		if not picked.is_empty():
			return picked
		var boss: Dictionary = boss_actor()
		if not boss.is_empty():
			return boss
	if not picked.is_empty():
		return picked
	return nearest_ground(true)

func body_aim_target(body_stage: int, slot: int) -> Vector2:
	# TODO 515: where a planetary gun is about to shoot, for its barrel (battlefield.gd turns it there): the
	# player's pick, else its own place in the order nearest the ground (the guns spread over the field).
	var focus: Dictionary = find_enemy(priority_id)
	if not focus.is_empty() and pending_hp(focus) > 0.0001:
		return aim_point(focus)
	var lanes: Array[Dictionary] = turret_lanes()
	if lanes.is_empty():
		return Vector2.INF
	var nth: int = 0
	for s in range(body_stage + 1):
		for k in range(BODIES[s].size()):
			if s == body_stage and k == slot:
				break
			if body_converted_at(s, k):
				nth += 1
	return aim_point(lanes[(nth * 3) % lanes.size()])

func turret_lanes() -> Array[Dictionary]:
	# The turrets (planetary guns) in the same order: nearest the ground first (turret k takes the k-th).
	if run == null:
		return super()
	if lanes_ready:
		var alive: Array[Dictionary] = []
		for e in lanes_cache:
			if not bool(e.dead):
				alive.append(e)
		return alive
	var keys := PackedInt64Array()
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		if not bool(e.dead):
			keys.append((int(ground_gap(e) * 1000.0) << 16) | i)
	keys.sort()
	lanes_cache.clear()
	for k in keys:
		lanes_cache.append(enemies[k & 0xFFFF])
	lanes_ready = true
	return lanes_cache.duplicate()

var hand_marks: Dictionary = {}   # TODO 511: threats the player clicked (the hand's bonus counts them, locked or not)

func select_target(point: Vector2) -> int:
	# A click on a threat locks every weapon on it; a click on nothing lets go (a click is the only thing that
	# locks). The threat clicked is marked for the hand's bonus whether the lock stays or not.
	if run == null:
		return super(point)
	var got: int = super(point)
	if got < 0:
		priority_id = -1
		return -1
	hand_marks[got] = true   # (every click on a threat locks it: TODO 511, the user)
	return got

func escorts_alive() -> int:
	var n: int = 0
	for e in enemies:
		if not bool(e.dead) and str(e.kind) == "escort" and not e.has("rain") and not e.has("hit"):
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
		spawn_escorts(6, false)   # (TODO 505: twice the guards, half as tough: 3 -> 6)
		split_spawning = false
		notice.emit(TranslationServer.translate("分裂护盾 · 优先击毁护卫"))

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

# --- the colossus's own moves (TODO 468, design/远征Boss招式.md) ---
# A scale's rotation is D.BOSS_MOVES (the classic's own move, then the new one). The new moves hurt
# the core through projectiles that carry "hit" (the classic's update_escorts already takes a "hit"
# as the move's share of the blow, no countdown penalty), or work on the guns and chips for a while.

# TODO 474: the gambling chips' fight state.
var roulette_gun: int = -1        # the gun the wheel gave its speed to this fight (-1: none)
var lottery_until: float = 0.0    # the drawn bonus: the shots' multiplier until then ...
var lottery_mult: float = 1.0
var lottery_rate_until: float = 0.0   # ... or the guns' speed until then

var volleys: Array = []            # projectiles queued to leave a moment later: {at, from, to, share, hit, life, extra}
var suppress_until: Dictionary = {}  # weapon -> elapsed time its jamming ends (the pulse)
var dilate_until: float = 0.0      # the time dilation's end, and how much slower the guns shoot
var dilate_k: float = 1.0
var mirror_until: float = 0.0      # the mirror nave: damage to the colossus bounces back to the core until then
var mirror_dealt: float = 0.0
var mirror_lost: float = 0.0
var cut_until: float = 0.0         # the circuit cut: the chips in cut_ids are dark until then
var cut_ids: Array = []
var last_moves: Array = []         # what the colossus did last (the echo plays it again)
var replaying: bool = false

func reset_moves() -> void:
	volleys.clear()
	suppress_until.clear()
	dilate_until = 0.0
	dilate_k = 1.0
	mirror_until = 0.0
	mirror_dealt = 0.0
	mirror_lost = 0.0
	cut_until = 0.0
	cut_ids.clear()
	last_moves.clear()
	replaying = false

func move_phase() -> int:
	return BossMoves.phase(self)

func tier_hit() -> float:
	return float(BossMoves.TIER_HIT[clampi(stage, 0, BossMoves.TIER_HIT.size() - 1)])

func launch_hit(from: Vector2, to: Vector2, share: float, hit: float, life: float, extra: Dictionary = {}) -> Dictionary:
	# One projectile of a move: health a share of the colossus's, its blow `hit` core points when it lands.
	serial += 1
	var e: Dictionary = enemy_pool.pop_back() if not enemy_pool.is_empty() else {}
	e.clear()
	var hp: float = boss_max_hp() * share
	e.merge({"id": serial, "pos": from, "start": from, "end": to, "age": 0.0, "lifetime": life, "members": 1, "initial_members": 1, "unit_hp": hp, "hp": hp, "kind": "escort", "escort": stage, "hit": hit, "elite": false, "seed": rng.randi_range(1, 99999), "reserved": 0.0, "radius": 16.0, "boss": false, "dead": false})
	e.merge(extra, true)
	enemies.append(e)
	enemies_by_id[int(e.id)] = e
	return e

func queue_hit(delay: float, from: Vector2, to: Vector2, share: float, hit: float, life: float, extra: Dictionary = {}) -> void:
	if delay <= 0.0:
		launch_hit(from, to, share, hit, life, extra)
	else:
		volleys.append({"at": elapsed + delay, "from": from, "to": to, "share": share, "hit": hit, "life": life, "extra": extra})

func tick_moves(_delta: float) -> void:
	# The queued projectiles, the circuit cut's marks, the pulse's end; once a step, in a boss fight.
	for i in range(volleys.size() - 1, -1, -1):
		var v: Dictionary = volleys[i]
		if elapsed >= float(v.at):
			launch_hit(v.from, v.to, float(v.share), float(v.hit), float(v.life), v.extra)
			volleys.remove_at(i)
	for w in suppress_until.keys():
		if elapsed >= float(suppress_until[w]):
			suppress_until.erase(w)
	# What a move will aim at is chosen as it winds up, so the warning can show it.
	if not skill.is_empty() and str(skill.phase) == "windup" and not skill.has("aim") and not boss_actor().is_empty():
		skill["aim"] = true
		var core: Vector2 = defense_position()
		match str(skill.kind):
			"slab_drop":
				skill["xs"] = [core.x + rng.randf_range(-220.0, 220.0), core.x + rng.randf_range(-220.0, 220.0)]
			"suppress_pulse":
				var picked: Array = []
				for i in 2:
					var g: int = pick_target_gun(picked)
					if g >= 0:
						picked.append(g)
				skill["guns"] = picked
			"barrage":
				var spots: Array = []
				for i in 7:
					spots.append(core + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0))
				skill["spots"] = spots
			"tail_sweep":
				skill["flip"] = rng.randf() < .5
	# The circuit cut: while it winds up the chips to go dark flicker; while it burns they are cut off.
	if not skill.is_empty() and str(skill.kind) == "circuit_cut" and str(skill.phase) == "windup":
		if not skill.has("cut"):
			skill["cut"] = cut_list()
		for id in skill.cut:
			short_warn[id] = 1.0
	if cut_until > 0.0:
		if elapsed < cut_until:
			for id in cut_ids:
				short_off[id] = cut_until - elapsed
		else:
			for id in cut_ids:
				short_off.erase(id)
				short_warn.erase(id)
			cut_ids = []
			cut_until = 0.0

func cut_list() -> Array:
	# From the third chip on (the second when enraged): the chips that are not skills.
	var from: int = 1 if enraged else 2
	var out: Array = []
	for i in range(from, run.modules.size()):
		var id: String = str(run.modules[i])
		if str(D.MODULES.get(id, {}).get("kind", "")) != "skill":
			out.append(id)
	return out

func pick_target_gun(skip: Array) -> int:
	# The gun with the hardest single hit (the one it hurts most to lose).
	var best: int = -1
	var best_dmg: float = -1.0
	for w in run.weapons:
		var idx: int = int(w.idx)
		if idx in skip:
			continue
		var d: float = base_shot(idx)
		if d > best_dmg:
			best_dmg = d
			best = idx
	return best

func fire_boss_skill(kind: String, boss: Dictionary) -> void:
	if run == null:
		super(kind, boss)
		return
	var core: Vector2 = defense_position()
	var ph: int = move_phase()
	var rage: bool = enraged
	match kind:
		"slab_drop":
			# One heavy slab of rock straight down on the core; two when enraged.
			for i in (2 if rage else 1):
				var xs: Array = skill.get("xs", [core.x + rng.randf_range(-220.0, 220.0), core.x + rng.randf_range(-220.0, 220.0)])
				var x: float = float(xs[i])
				queue_hit(i * .7, Vector2(x, spawn_rect.position.y + 10.0), Vector2(x * .85 + core.x * .15, core.y), float(D.MOVE_HP["slab_hard" if rage else "slab"]), tier_hit(), 3.4, {"crust": true, "toss": Vector2.ZERO, "slab": true, "radius": 40.0})
		"suppress_pulse":
			# A jammer flies at the hardest-hitting gun: if it lands, the gun is dead for a while.
			var skip: Array = []
			var guns: Array = skill.get("guns", [])
			for i in (2 if rage else 1):
				var idx: int = int(guns[i]) if i < guns.size() else pick_target_gun(skip)
				if idx < 0:
					break
				skip.append(idx)
				launch_hit(Vector2(boss.pos), weapon_origin(idx), float(D.MOVE_HP.jammer), 0.0, 2.6, {"suppress": idx, "radius": 18.0})
		"barrage":
			var n: int = 7 if rage else 5
			var spots: Array = skill.get("spots", [])
			for i in n:
				var to: Vector2 = Vector2(spots[i]) if i < spots.size() else core + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0)
				queue_hit(i * .2, Vector2(boss.pos) + Vector2(rng.randf_range(-40.0, 40.0), 0.0), to, float(D.MOVE_HP.missile), tier_hit() / 5.0, 2.8)
		"tail_sweep":
			var n: int = 14 if rage else 10
			var flip: bool = bool(skill.get("flip", rng.randf() < .5))
			for i in n:
				var u: float = float(i) / float(n - 1)
				var x: float = lerpf(spawn_rect.position.x + 120.0, spawn_rect.end.x - 120.0, 1.0 - u if flip else u)
				var from := Vector2(x, spawn_rect.position.y + 14.0 + 50.0 * sin(u * PI))
				queue_hit(i * .15, from, Vector2(core.x + (x - core.x) * .25, core.y), float(D.MOVE_HP.shard), tier_hit() / 10.0, 2.0)
		"ring_quake":
			var n: int = 16 if rage else 12
			var per: float = 1.5 if rage else 2.0   # (24 of the 25 points in all)
			for i in n:
				var a: float = TAU * float(i) / float(n)
				queue_hit(0.0, core + Vector2(cos(a) * 320.0, sin(a) * 190.0 - 60.0), core, float(D.MOVE_HP.ring), per, 2.2)
			if rage:
				for i in 8:
					var a2: float = TAU * (float(i) + .5) / 8.0
					queue_hit(.8, core + Vector2(cos(a2) * 320.0, sin(a2) * 190.0 - 60.0), core, float(D.MOVE_HP.ring), 1.4, 2.2)
		"summon_ii":
			# More guards than the first fleet, each with a shield of its own.
			var before: int = enemies.size()
			split_spawning = true
			spawn_escorts(4, true)
			split_spawning = false
			for i in range(before, enemies.size()):
				enemies[i]["shield"] = float(enemies[i].unit_hp) * .5
				enemies[i]["shield_max"] = enemies[i].shield
		"mirror_nave":
			mirror_until = elapsed + float(SKILL_ACTIVE["mirror_nave"])
			mirror_dealt = 0.0
			mirror_lost = 0.0
		"time_dilation":
			dilate_until = elapsed + (6.0 if ph >= 3 else 5.0)
			dilate_k = 2.0 if rage else 1.6
		"siege_beam_ii":
			boss_penalty += 4.0
		"circuit_cut":
			var ids: Array = skill.get("cut", cut_list())
			cut_ids = ids.duplicate()
			cut_until = (elapsed + (5.0 if ph >= 2 else 4.0)) if not ids.is_empty() else 0.0
			for id in ids:
				short_warn.erase(id)
		"echo_collapse":
			# The last move again, as it was (two moves when enraged); the first time, a small fleet.
			if last_moves.is_empty():
				split_spawning = true
				spawn_escorts(3, true)
				split_spawning = false
			else:
				replaying = true
				var again: Array = last_moves.slice(maxi(0, last_moves.size() - (2 if rage else 1)))
				for k in again:
					fire_boss_skill(str(k), boss)
				replaying = false
			return
		_:
			super(kind, boss)
	if not replaying:
		last_moves.append(kind)

func update_escorts(delta: float) -> void:
	# The pulse's jammer that reaches its gun jams it.
	for e in enemies:
		if e.has("suppress") and not bool(e.dead) and float(e.age) + delta >= float(e.lifetime):
			var secs: float = 8.0 if enraged else 6.0
			suppress_until[int(e.suppress)] = elapsed + secs
			notice.emit(TranslationServer.translate("压制脉冲 · %s 停火 %d 秒") % [str(D.WEAPONS.get(int(e.suppress), {}).get("name", D.t("炮"))), int(secs)])
	super(delta)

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
	run_cd[id] = float(D.SKILL_COOLDOWN[id]) * (float(D.LINEAGE.made.skill_cd) if live("lineage") and RunModules.body_kinds(run).has("made") else 1.0)
	match id:
		"dash":
			dash_t = D.DASH_TIME
			# The jump's shock: every threat takes the hardest single round the core can fire.
			var best_base: float = base_shot(0) if run.weapons.is_empty() else 0.0
			var best_i: int = 0
			for w in run.weapons:
				var idx: int = int(w.idx)
				var b: float = base_shot(idx)
				if b > best_base:
					best_base = b
					best_i = idx
			var power: float = scale_power()
			var fed_strip: bool = false
			for e in enemies.duplicate():
				if bool(e.dead):
					continue
				var res: Dictionary = RunModules.pipeline(self, best_i, e, best_base, {})
				if not fed_strip and not res.steps.is_empty():
					fed_strip = true
					for st in res.steps:
						module_feed.emit(str(st.id), best_i, str(st.op), float(st.v))
				shot_mult[best_i] = float(res.value) / maxf(.001, best_base)
				apply_damage(e, float(res.value) * power, 1 << 20, best_i)
			shell_burst.emit(defense_position(), 420.0, -1, true)
			add_effect(defense_position(), "boss_burst", 90.0, best_i)
		"salvo":
			salvo_t = D.SALVO_TIME
			slump_t = 0.0
	calc.clear()
	run_skill.emit(id)
	return true
