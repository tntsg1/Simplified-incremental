extends RefCounted

static func start_new(ctx: RefCounted, seed_value: int = 4262026) -> void:
	for effect in ctx.effects:
		ctx.effect_pool.append(effect)
	ctx.effects.clear()
	ctx.stage = 0
	ctx.wave = 1
	ctx.money = 0.0
	ctx.research = 0.0
	ctx.nodes = {}
	ctx.energy_split = [1.0, 0.0, 0.0]
	ctx.protocol = ""
	ctx.specs = []
	ctx.modules_off = []
	ctx.body_roles = {}
	ctx.split_seen = false
	ctx.zone_max = {}
	ctx.frontier = -1
	ctx.auto_push = true  # TODO 429: on by default; chapter 1 pushes regardless until the first breach
	ctx.farm_open = false
	ctx.mastery = 0
	ctx.mastery_zone = ""
	ctx.quick_break = false
	ctx.spec_state = {}
	ctx.spec_spent = 0.0
	ctx.node_base = 0.0
	ctx.proto.extra_fx = []
	ctx.proto.cache.clear()
	ctx.reward_batches.clear()
	ctx.boss_reward_queued = false
	ctx.health = 100.0
	for key in ctx.levels:
		ctx.levels[key] = 0
	ctx.owned.assign([])
	ctx.bodies.assign([])
	ctx.body_stars.clear()
	ctx.salvo_clock = 0.0
	ctx.weapon_damage.assign([])
	for i in range(ctx.STAGE_COUNT):
		ctx.owned.append(i == 0)
		ctx.bodies.append(0)
		ctx.weapon_damage.append(0.0)
	ctx.automation = false
	ctx.siege = false
	ctx.paused = false
	ctx.manual_held = false
	ctx.elapsed = 0.0
	ctx.fire_clock = 0.0
	ctx.kills = 0
	ctx.attempts = 0
	ctx.stage_bosses = 0
	ctx.boss_spawned = 0
	ctx.serial = 0
	ctx.rng.seed = seed_value
	# A new campaign drops last run's cards but keeps the star chart and doom it was given.
	ctx.proto.reset(ctx.proto.nodes.duplicate(), ctx.proto.doom)
	ctx.breakdown.clear()
	ctx.skill_cd.clear()
	# Star chart head starts (the protocol was reset with this run's nodes and doom).
	ctx.money += ctx.proto.fx("start_cash")
	ctx.levels.damage = int(ctx.proto.fx("start_damage"))
	ctx.levels.turrets = int(ctx.proto.fx("start_turrets"))
	# Keystone chips (star chart, Circuit): powered from the first wave.
	for key in ctx.proto.cache.keys():
		var chip: String = str(key).trim_prefix("chip_")
		if str(key).begins_with("chip_") and ctx.proto.fx(str(key)) > 0.0 and not chip in ctx.proto.held:
			ctx.proto.held.append(chip)
	ctx.proto.cache.clear()
	chapter_head_start(ctx)
	ctx.chapter_log.clear()
	ctx.mark_chapter()
	ctx.start_wave()
	if ctx.proto.fx("open_draft") > 0.0:
		ctx.draft("open")

static func chapter_head_start(ctx: RefCounted) -> void:
	# Star chart head starts that apply as each chapter opens: the ultimate's warm charge,
	# trunks that open this chapter starting a few levels up, a free first celestial body.
	ctx.ult_charge = clampf(maxf(ctx.ult_charge, ctx.proto.fx("warm_ult")), 0.0, 1.0)
	for up in ctx.catalog.upgrades:
		var key: String = str(up.key)
		var head: int = int(ctx.proto.fx("start_" + key))
		if key in ["damage", "turrets"] or head <= 0 or bool(up.retired) or ctx.stage < int(up.unlock_stage):
			continue
		ctx.levels[key] = maxi(int(ctx.levels.get(key, 0)), head)
	if ctx.proto.fx("free_body") > 0.0 and ctx.BODIES[ctx.stage].size() > 0 and not ctx.body_converted_at(ctx.stage, 0):
		ctx.bodies[ctx.stage] |= 1
		ctx.body_converted.emit(ctx.stage, 0)

static func advance_phase(ctx: RefCounted) -> bool:
	if ctx.mode=="intermission":
		if ctx.mode_time>=(3.0 if ctx.siege else ctx.break_time()):
			# Zones (TODO 417): with auto push off the wave just held runs again (farming); on, the
			# next one comes — after wave 10, the colossus.
			var push: bool = ctx.push_on() or ctx.siege or int(ctx.challenge) >= 0
			if ctx.wave<10 or not push:
				if push:
					ctx.wave+=1
				ctx.start_wave()
				ctx.wave_interest()
				ctx.wave_began()
			else:
				ctx.start_boss()
		return true
	if ctx.mode=="gate":
		# The core is levelling up (core_forge.gd); the jump starts when it is done.
		return true
	if ctx.mode=="transition":
		if ctx.mode_time>=ctx.transition_length:
			ctx.stage+=1
			ctx.wave=1
			ctx.start_wave()
			ctx.grace = ctx.STAGE_GRACE
			ctx.proto.new_chapter()
			chapter_head_start(ctx)
			ctx.mark_chapter()
			ctx.stage_entered.emit()
			ctx.breakdown.clear()
			ctx.draft("boss")
		return true
	return false


static func start_wave(ctx: RefCounted) -> void:
	if int(ctx.wave) <= 1:
		Civ.anchor_chapter(ctx)
	ctx.clear_battle()
	ctx.rewind_t = -1.0
	ctx.called_early = false
	ctx.peak_state = 0
	ctx.van_id = -1
	ctx.van = {}
	ctx.city_mode = ctx.city_mode_next
	ctx.mode = "wave"
	ctx.mode_time = 0.0
	ctx.wave_elapsed = 0.0
	ctx.leaks.clear()
	if not ctx.siege:
		ctx.health = 100.0
	ctx.wave_total = ctx.wave_size()
	ctx.spawn_left = ctx.wave_total
	ctx.flood_paid = 0.0
	ctx.wave_killed = 0
	ctx.wave_damage.clear()
	ctx.wave_kinds.clear()
	ctx.wave_series.clear()
	ctx.spawn_clock = 0.25
	# Space waves open with 1, 2, 3, 4 ... groups instead of a flood (TODO 372); the city trickles
	# in one at a time already, Core Siege keeps its own flow.
	ctx.ramp_on = ctx.stage > 0 and not ctx.siege
	ctx.ramp_batch = 1
	ctx.ramp_clock = 0.25
	for i in range(ctx.STAGE_COUNT):
		ctx.cooldowns[i] = 0.0
	ctx.checkpoint.emit()


static func next_wave(ctx: RefCounted) -> void:
	ctx.city_mode = ctx.city_mode_next
	# Seamless: the field is not cleared, the defense heals, spawning continues.
	ctx.wave_closed.emit(ctx.close_wave_report())
	ctx.wave += 1
	ctx.called_early = false
	ctx.peak_state = 0
	if ctx.stage == 0 and ctx.wave == 6:
		ctx.notice.emit(TranslationServer.translate("导弹射击模式已解锁 · 重点拦截：集中火力打击高威胁目标 · 分路拦截：同时应对多路敌群"))
	if not ctx.siege:
		# Core Siege keeps its wounds from wave to wave: only its repair card mends the core.
		ctx.health = 100.0
	ctx.siege_wave_health = ctx.health
	ctx.wave_elapsed = 0.0
	ctx.leaks.clear()
	ctx.wave_total = ctx.wave_size()
	ctx.spawn_left = ctx.wave_total
	ctx.flood_paid = 0.0
	ctx.wave_killed = 0
	ctx.spawn_clock = 0.0
	ctx.wave_interest()
	ctx.wave_began()
	ctx.checkpoint.emit()


static func start_boss(ctx: RefCounted) -> void:
	ctx.clear_battle()
	ctx.proto.clear_wave()
	ctx.boss_reward_queued = false
	ctx.city_mode = ctx.city_mode_next
	ctx.mode = "boss"
	ctx.mode_time = 0.0
	if not ctx.chapter_mark.is_empty() and float(ctx.chapter_mark.get("boss_at", -1.0)) < 0.0:
		ctx.chapter_mark["boss_at"] = ctx.elapsed
	ctx.wave_elapsed = 0.0
	ctx.leaks.clear()
	ctx.boss_spawned += 1
	ctx.boss_remaining = float(ctx.stage_data().boss_window) * ctx.proto.mult("bosstime")
	ctx.ult_charge = minf(1.0, ctx.ult_charge + ctx.proto.fx("ultboss"))
	ctx.boss_penalty = 0.0
	ctx.escort_clock = -99.0
	ctx.skill = {}
	ctx.skill_clock = ctx.BossMoves.FIRST_MOVE if ctx.BossMoves.has_moves(ctx.stage) else 6.0
	ctx.enraged = false
	ctx.boss_open = 0.0
	ctx.boss_breaks = 0
	ctx.boss_bigs = 0
	ctx.boss_moves_used = 0
	ctx.boss_phase = 1
	ctx.serial += 1
	var e: Dictionary = ctx.enemy_pool.pop_back() if not ctx.enemy_pool.is_empty() else {}
	e.clear()
	var hp: float = ctx.boss_max_hp()
	var origin := Vector2(500.0, 52.0)
	var end: Vector2 = Vector2(500.0, 525.0) if ctx.stage == 0 else Vector2(500.0, 225.0)
	e.merge({"id": ctx.serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": float(ctx.stage_data().boss_window) * ctx.proto.mult("bosstime"), "members": 1, "initial_members": 1, "unit_hp": hp, "hp": hp, "kind": ctx.stage_data().boss_kind, "elite": true, "seed": 995 + ctx.stage * 17, "reserved": 0.0, "radius": 68.0 + ctx.stage * 4.0, "boss": true, "dead": false})
	if ctx.stage == 0: ctx.CityBoss.setup(e, hp)
	ctx.enemies.append(e)
	ctx.enemies_by_id[int(e.id)] = e
	ctx.BossMoves.spawn_sats(ctx, e)
	ctx.notice.emit(TranslationServer.translate("巨型威胁正在接近 · ") + TranslationServer.translate(ctx.stage_data().boss_title))
	ctx.checkpoint.emit()


static func finish_boss(ctx: RefCounted) -> void:
	if not ctx.boss_reward_queued:
		ctx.money += float(ctx.stage_data().boss_reward) * ctx.reward_scale()
	ctx.boss_reward_queued = false
	ctx.stage_bosses += 1
	Civ.chapter_cleared(ctx)
	# "Perfect breaks x/y" heads the chapter's closing notice; all of at least two is a perfect fight.
	# The colossus is down: its satellites break apart with it.
	for s in ctx.BossMoves.sats(ctx):
		ctx.add_effect(s.pos, "boss_burst", float(s.radius) * 2.0, 0)
	var tally: String = ""
	if int(ctx.boss_bigs) > 0:
		tally = TranslationServer.translate("完美打断：%d/%d") % [ctx.boss_breaks, ctx.boss_bigs] + "  ·  "
		if int(ctx.boss_bigs) >= 2 and int(ctx.boss_breaks) >= int(ctx.boss_bigs):
			ctx.boss_skill.emit("perfect", "", ctx.defense_position())
	if int(ctx.challenge) < 0:
		ctx.log_chapter()
	ctx.afterglow_gained.emit(ctx.proto.afterglow_for_boss(ctx.stage), "boss")
	ctx.clear_battle()
	ctx.health = 100.0
	ctx.mode_time = 0.0
	if int(ctx.challenge) >= 0:
		# A replayed chapter ends here: no jump to the next scale, the campaign is untouched.
		ctx.mode = "cleared"
		ctx.notice.emit(tally + TranslationServer.translate("挑战完成 · 余晖奖励已结算"))
		return
	if ctx.stage == ctx.final_stage():
		ctx.mode = "victory"
		ctx.afterglow_gained.emit(ctx.proto.afterglow_for_victory(), "victory")
		if ctx.playtest():
			ctx.notice.emit(tally + (TranslationServer.translate("试玩版到此结束 · 完整版共 10 章") if TranslationServer.get_locale().begins_with("zh") and not TranslationServer.get_locale().begins_with("zh_TW") else "End of the Playtest · the full game has 10 chapters"))
		else:
			ctx.notice.emit(tally + TranslationServer.translate("灾变核心已彻底瓦解 · 天穹防御任务完成"))
	else:
		ctx.transition_from = ctx.stage
		ctx.gate_wait = bool(ctx.gate_on)
		ctx.mode = "gate" if ctx.gate_wait else "transition"
		ctx.notice.emit(tally + TranslationServer.translate("尺度跃迁 · 下一防御阶段：") + TranslationServer.translate(ctx.catalog.stages[ctx.stage + 1].title))
	ctx.checkpoint.emit()


static func fail_stage(ctx: RefCounted) -> void:
	ctx.body_modes.pending.clear()
	ctx.mode = "failed"
	ctx.manual_held = false
	ctx.attempts += 1
	ctx.start_rewind()
	ctx.notice.emit(TranslationServer.translate("防线突破 · 资金、升级和武器全部保留"))
	ctx.checkpoint.emit()


static func retry(ctx: RefCounted) -> void:
	# Chapters run ~9 minutes, so a breach restarts only the wave that broke
	# through (a failed boss replays wave 10, then the boss). Growth is kept.
	ctx.wave = clampi(ctx.wave, 1, 10)
	ctx.paused = false
	ctx.start_wave()


static func progress(ctx: RefCounted) -> float:
	if ctx.mode == "boss":
		return 1.0
	var completed: float = ctx.wave_total - ctx.spawn_left
	return clampf(completed / maxi(1, ctx.wave_total), 0.0, 1.0)
