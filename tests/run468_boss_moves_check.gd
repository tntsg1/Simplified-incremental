extends SceneTree
# TODO 468 (design/远征Boss招式.md): the colossus's two moves a scale. Headless: the rotation, then each
# new move forced and read off the fight — its projectiles' number, health share and blow, the jam, the
# cut chips, the mirror's cap, the dilation, the shield, the echo — and that the blows reach the core
# through "hit" (no countdown penalty) and that the guards are no rain.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN468M ", "ok " if ok else "FAIL ", what)

func boss_fight(scale_i: int, modules: Array = [], weapons: Array = []):
	var s = RunState.new()
	s.start(500 + scale_i)
	s.round_index = scale_i
	s.open_round()
	s.rule = "tax"   # (a rule that changes nothing in these tests)
	s.modules = modules.duplicate()
	if not weapons.is_empty():
		s.weapons = weapons
	s.step = D.PATH_LAYERS.size()
	s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_boss_fight()
	sim.skill_clock = 1.0e6   # (the colossus makes no move of its own: only the forced ones)
	return [s, sim]

func step(sim, seconds: float) -> void:
	for i in int(seconds * 60.0):
		sim.advance(1.0 / 60.0, false)

func hits(sim) -> Array:
	return sim.enemies.filter(func(e): return e.has("hit") and not bool(e.dead))

func force(sim, kind: String) -> void:
	var boss: Dictionary = sim.boss_actor()
	sim.skill = {"kind": kind, "phase": "windup", "age": 0.0, "hp": float(boss.hp)}
	sim.mode_time = sim.mode_time
	# (wind up for real, then it fires on its own)
	step(sim, float(Combat.SKILL_WINDUP[kind]) + .1)

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	# --- the table and the rotation ---
	check(D.BOSS_MOVES.size() == 9 and not D.BOSS_MOVES.has(1), "nine scales have their own two moves; the Earth keeps the classic three")
	var tables_ok: bool = true
	for sc in D.BOSS_MOVES:
		check(D.BOSS_MOVES[sc].size() == 2, "scale %d: two moves (%s)" % [int(sc), ", ".join(D.BOSS_MOVES[sc])])
		for k in D.BOSS_MOVES[sc]:
			tables_ok = tables_ok and Combat.SKILL_NAMES.has(k) and Combat.SKILL_WINDUP.has(k) and Combat.SKILL_ACTIVE.has(k)
	check(tables_ok, "every move is in the skill tables (name, wind-up, active)")
	var no_repeat: bool = true
	var firsts: Array = []
	for sc in D.BOSS_MOVES:
		firsts.append(D.BOSS_MOVES[sc][0])
	check(firsts.count("meteor_rain") == 1 and firsts.count("siege_beam") == 1 and firsts.count("summon") == 1, "the repeated chapters' moves are not repeated (the Oort cloud shield, the second fleet, the second siege)")
	for sc in D.BOSS_MOVES:
		var bf: Array = boss_fight(int(sc))
		var seq: Array = []
		for i in 4:
			seq.append(bf[1].pick_boss_skill())
		no_repeat = no_repeat and seq == [D.BOSS_MOVES[sc][0], D.BOSS_MOVES[sc][1], D.BOSS_MOVES[sc][0], D.BOSS_MOVES[sc][1]]
	check(no_repeat, "the colossus alternates its classic move and its new one")

	# --- slab drop (the city) ---
	var bf0: Array = boss_fight(0)
	var sim = bf0[1]
	var H: float = sim.boss_max_hp()
	force(sim, "slab_drop")
	var slabs: Array = sim.enemies.filter(func(e): return e.has("slab"))
	check(slabs.size() == 1 and is_equal_approx(float(slabs[0].unit_hp), H * .10) and is_equal_approx(float(slabs[0].hit), 15.0), "slab drop: one slab, a tenth of the colossus's health, 15 core points")
	var hp0: float = float(slabs[0].hp)
	sim.apply_damage(slabs[0], sim.armor_floor() * .2, 1, 0)
	check(float(slabs[0].hp) > hp0 - sim.armor_floor() * .2 * .6, "a light hit only half-chips the slab")
	var core0: float = sim.health
	step(sim, 3.6)
	check(sim.health < core0 and is_equal_approx(core0 - sim.health, 15.0) or sim.mode != "boss", "left alone it lands: -15 on the core")
	check(not sim.enemies.any(func(e): return e.has("rain")), "slab drop is no rain")
	sim.enraged = true
	force(sim, "slab_drop")
	step(sim, .8)
	check(sim.enemies.filter(func(e): return e.has("slab") and not bool(e.dead)).size() == 2, "enraged: two slabs")

	# --- suppress pulse (the inner planets) ---
	var bf2: Array = boss_fight(2, [], [{"idx": 0, "level": 1}, {"idx": 1, "level": 3}])
	sim = bf2[1]
	force(sim, "suppress_pulse")
	var jam: Array = sim.enemies.filter(func(e): return e.has("suppress"))
	check(jam.size() == 1 and int(jam[0].suppress) == 1 and is_equal_approx(float(jam[0].unit_hp), sim.boss_max_hp() * .04), "suppress pulse: one jammer, at the gun that hits hardest (the rod), 4% health")
	sim.priority_id = -1
	for e in sim.enemies:
		if e.has("suppress"):
			e.hp = 1.0e30
			e.unit_hp = 1.0e30   # (too tough to shoot down)
	step(sim, 2.8)
	check(sim.suppress_until.has(1) and not sim.suppress_until.has(0), "it lands: the rod is jammed, the missile gun is not")
	var shots0: int = sim.shots.size()
	var before_cd: float = float(sim.cooldowns[1])
	sim.fire_weapon(1, sim.boss_actor())
	check(sim.shots.size() == shots0, "a jammed gun does not fire")
	step(sim, 6.2)
	check(not sim.suppress_until.has(1), "six seconds, then it is free")

	# --- barrage, tail sweep, ring quake: projectiles ---
	for pair in [[3, "barrage", 5, 25.0], [4, "tail_sweep", 10, 25.0], [6, "ring_quake", 12, 24.0]]:
		var bf3: Array = boss_fight(int(pair[0]))
		var sm = bf3[1]
		var seen: Dictionary = {}
		force(sm, str(pair[1]))
		for i in 60 * 3:
			sm.advance(1.0 / 60.0, false)
			for e in sm.enemies:
				if e.has("hit") and not e.has("rain"):
					seen[int(e.id)] = [float(e.hit), float(e.unit_hp) / sm.boss_max_hp()]
		var total: float = 0.0
		for id in seen:
			total += float(seen[id][0])
		check(seen.size() == int(pair[2]) and is_equal_approx(total, float(pair[3])), "%s: %d projectiles, %.0f core points in all (%d, %.1f)" % [str(pair[1]), int(pair[2]), float(pair[3]), seen.size(), total])
		check(not sm.enemies.any(func(e): return e.has("rain")), "%s: no rain mark" % str(pair[1]))
	# a blow reaches the core with no countdown penalty
	var bfb: Array = boss_fight(3)
	sim = bfb[1]
	sim.launch_hit(Vector2(500, 100), sim.defense_position(), .03, 5.0, .5)
	var pen0: float = sim.boss_penalty
	var hp1: float = sim.health
	step(sim, .8)
	check(is_equal_approx(hp1 - sim.health, 5.0) and is_equal_approx(sim.boss_penalty, pen0), "a projectile's blow: its own points on the core, the countdown untouched")
	check(sim.escorts_alive() == sim.enemies.filter(func(e): return not bool(e.dead) and str(e.kind) == "escort" and not e.has("hit") and not e.has("rain")).size(), "projectiles are not guards (the split shield ignores them)")

	# --- coma shield ---
	var bf4: Array = boss_fight(4)
	sim = bf4[1]
	var boss4: Dictionary = sim.boss_actor()
	var h0: float = float(boss4.hp)
	sim.apply_damage(boss4, sim.boss_max_hp() * .1, 1 << 20, 0)
	var plain: float = h0 - float(boss4.hp)
	boss4.hp = h0
	sim.skill = {"kind": "coma_shield", "phase": "active", "age": 0.0, "hp": h0}
	sim.apply_damage(boss4, sim.boss_max_hp() * .1, 1 << 20, 0)
	var shielded: float = h0 - float(boss4.hp)
	check(plain > 0.0 and absf(shielded / plain - .3) < .02, "coma shield: the colossus takes three tenths (%.2f)" % (shielded / maxf(1.0, plain)))

	# --- circuit cut ---
	var chips: Array = ["warhead", "scope", "focus", "full", "echo"]
	var bf5: Array = boss_fight(5, chips)
	sim = bf5[1]
	var boss5: Dictionary = sim.boss_actor()
	sim.skill = {"kind": "circuit_cut", "phase": "windup", "age": 0.0, "hp": float(boss5.hp)}
	step(sim, .5)
	check(sim.short_warn.has("focus") and sim.short_warn.has("echo") and not sim.short_warn.has("scope"), "circuit cut: from the third chip on they flicker in the wind-up")
	step(sim, 1.5)
	check(sim.short_off.has("focus") and sim.short_off.has("full") and sim.short_off.has("echo") and not sim.short_off.has("warhead") and not sim.short_off.has("scope"), "then the third chip and the ones right of it are dark")
	check(not sim.live("focus") and sim.live("warhead"), "a cut chip is not live; the ones on its left work")
	step(sim, 4.2)
	check(sim.short_off.is_empty() and sim.short_warn.is_empty(), "four seconds, then power is back")
	var bf5b: Array = boss_fight(5, ["warhead", "scope"])
	var s5b = bf5b[1]
	check(s5b.cut_list().is_empty(), "two chips only: nothing to cut")

	# --- mirror nave ---
	var bf7: Array = boss_fight(7)
	sim = bf7[1]
	var boss7: Dictionary = sim.boss_actor()
	sim.mirror_until = sim.elapsed + 4.0
	var hc: float = sim.health
	sim.fixed_boss_hit = false
	sim.apply_damage(boss7, sim.boss_max_hp() * .08, 1 << 20, 0)
	check(absf((hc - sim.health) - 8.0) < .6, "mirror nave: 8%% of the colossus taken, 8 points back on the core (%.1f)" % (hc - sim.health))
	sim.apply_damage(boss7, sim.boss_max_hp() * .2, 1 << 20, 0)
	check(absf((hc - sim.health) - 20.0) < .6, "capped at 20 in the first phase (%.1f)" % (hc - sim.health))

	# --- time dilation ---
	var bf8: Array = boss_fight(8)
	sim = bf8[1]
	var iv0: float = sim.shot_interval(0)
	force(sim, "time_dilation")
	check(absf(sim.shot_interval(0) / iv0 - 1.6) < .01 and sim.dilate_until > sim.elapsed, "time dilation: the guns shoot 1.6 times slower")
	step(sim, 5.2)
	check(absf(sim.shot_interval(0) / iv0 - 1.0) < .01, "five seconds, then back")

	# --- the second fleet ---
	var bf7b: Array = boss_fight(7)
	sim = bf7b[1]
	force(sim, "summon_ii")
	var fleet: Array = sim.enemies.filter(func(e): return str(e.kind) == "escort" and e.has("shield"))
	check(fleet.size() == 4 and fleet.all(func(e): return not e.has("rain") and is_equal_approx(float(e.shield), float(e.unit_hp) * .5)), "fleet II: four guards, each with a shield, none is rain")

	# --- the last scale: siege II and the echo ---
	var bf9: Array = boss_fight(9)
	sim = bf9[1]
	var p0: float = sim.boss_penalty
	sim.fire_boss_skill("siege_beam_ii", sim.boss_actor())
	check(is_equal_approx(sim.boss_penalty, p0 + 4.0), "siege II: the countdown 4 seconds shorter")
	var p1: float = sim.boss_penalty
	sim.fire_boss_skill("echo_collapse", sim.boss_actor())
	check(is_equal_approx(sim.boss_penalty, p1 + 4.0), "the echo plays the last move again")
	var bf9b: Array = boss_fight(9)
	var s9 = bf9b[1]
	s9.fire_boss_skill("echo_collapse", s9.boss_actor())
	check(s9.enemies.filter(func(e): return str(e.kind) == "escort").size() == 3, "the first move being the echo: a small fleet instead")
	check(Combat.SKILL_BREAKABLE.has("siege_beam_ii") and Combat.SKILL_BREAKABLE.has("echo_collapse"), "siege II and the echo can be broken")

	# --- the Earth is untouched ---
	var bf1: Array = boss_fight(1)
	var s1 = bf1[1]
	check(s1.pick_boss_skill() == "tidal_tear", "the Earth keeps its own classic rotation")
	print("RUN468M failures=", failures)
	quit(1 if failures > 0 else 0)
