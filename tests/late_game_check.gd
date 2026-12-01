extends SceneTree
# Chapters 7-10's hand-skill layer (late_game.gd): jammers silence a gun, bastions shield,
# runners warn then hit hard, rifts release threats, the overload doubles fire and bursts
# shields, colossus weak points take their share and stun, and all of it saves. Headless sim.
const Combat = preload("res://scripts/combat.gd")
const LateGame = preload("res://scripts/late_game.gd")
var checks := 0
var failures := 0
var fired_count := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("LATE_FAIL ", message)

func battle(stage: int) -> RefCounted:
	var c = Combat.new()
	c.start_new()
	c.proto.held.append("rig_on_lever")
	c.proto.cache.clear()
	c.stage = stage
	c.wave = 3
	for i in range(Combat.STAGE_COUNT):
		c.owned[i] = i <= stage
	c.automation = true
	c.mode = "wave"
	c.spawn_left = 100000
	c.grace = 0.0
	c.special_clock = 999.0
	return c

func hold(c: RefCounted, e: Dictionary) -> void:
	e.age = float(e.lifetime) * LateGame.HOVER_AT
	e.pos = c.enemy_point(e, LateGame.HOVER_AT)

func run(c: RefCounted, seconds: float) -> void:
	for i in range(int(seconds * 60.0)):
		c.health = 100.0
		if c.has_meta("no_specials"):
			c.special_clock = 999.0
		c.advance(1.0 / 60.0, false)

func _initialize() -> void:
	# Chapters 1-2 have none of this; chapters 3-6 preview one threat each, weakened, with no
	# overload or weak points.
	var early = battle(1)
	early.special_clock = 0.0
	run(early, 30.0)
	var specials: int = 0
	for e in early.enemies:
		specials += 1 if e.has("special") else 0
	check(specials == 0 and LateGame.overload_open(early), "chapter 2 has no specials, and opens the overload")
	for pair in [[2, "runner"], [3, "jammer"], [4, "bastion"], [5, "rift"]]:
		var pre = battle(int(pair[0]))
		check(LateGame.kind_now(pre) == str(pair[1]) and LateGame.preview(pre) and LateGame.overload_open(pre), "chapter %d previews the %s, without the overload" % [int(pair[0]) + 1, pair[1]])
	var pre5 = battle(5)
	var full6 = battle(9)
	check(absf(LateGame.special_hp(pre5, "rift") / maxf(1.0, pre5.nominal_dps()) - LateGame.special_hp(full6, "rift") / maxf(1.0, full6.nominal_dps()) * .5) < .01, "the preview rift is half as tough")

	# Jammer: once in place it silences the nearest gun until it falls.
	var c = battle(6)
	c.set_meta("no_specials", true)
	var jam: Dictionary = LateGame.spawn_special(c, "jammer")
	check(float(jam.hp) > 0.0 and str(jam.special) == "jammer", "a jammer spawns")
	hold(c, jam)
	run(c, .1)
	check(c.jammed.size() == 1, "the jammer silences one gun")
	var silenced: int = int(c.jammed.keys()[0]) if not c.jammed.is_empty() else -1
	fired_count = 0
	var counter := func(index: int, _o, _d, _c):
		if index == silenced:
			fired_count += 1
	c.fired.connect(counter)
	run(c, 3.0)
	check(fired_count == 0, "the silenced gun holds fire (%d shots)" % fired_count)
	check(c.find_enemy(int(jam.id)).size() > 0 and float(jam.hover_t) < LateGame.HOVER_TIME, "the jammer hovers in place")
	c.apply_damage(jam, float(jam.hp) * 2.0, 1, 0)
	run(c, .1)
	check(c.jammed.is_empty(), "a downed jammer frees the gun")
	fired_count = 0
	run(c, 3.0)
	check(fired_count > 0, "the freed gun fires again (%d shots)" % fired_count)

	# Bastion: threats inside its dome take a fifth of the damage until an overload.
	c = battle(7)
	c.set_meta("no_specials", true)
	c.automation = false
	var bastion: Dictionary = LateGame.spawn_special(c, "bastion")
	hold(c, bastion)
	c.spawn_enemy(50)
	var inside: Dictionary = c.enemies.back()
	inside.pos = Vector2(bastion.pos) + Vector2(40, 0)
	inside.age = 0.0
	inside.lifetime = 999.0
	inside.start = inside.pos
	inside.end = inside.pos
	run(c, 1.0 / 60.0)
	var before: float = c.pending_hp(inside)
	c.apply_damage(inside, float(inside.unit_hp) * 10.0, 50, 0)
	var shielded_loss: float = before - c.pending_hp(inside)
	c.overload_charge = 1.0
	check(LateGame.fire_overload(c), "the overload fires when charged")
	run(c, 1.0 / 60.0)
	before = c.pending_hp(inside)
	c.apply_damage(inside, float(inside.unit_hp) * 10.0, 50, 0)
	var open_loss: float = before - c.pending_hp(inside)
	check(shielded_loss > 0.0 and absf(shielded_loss / open_loss - LateGame.BASTION_CUT) < .05, "the dome cuts damage to %.0f%% (%.3f)" % [LateGame.BASTION_CUT * 100, shielded_loss / maxf(open_loss, 1.0)])
	check(bool(bastion.get("shield_down", false)), "the overload bursts the bastion's dome")

	# Overload: every gun, turret and body fires about twice as often for its 5 s.
	var shots: Array[int] = [0, 0]
	for trial in range(2):
		c = battle(6)
		c.set_meta("no_specials", true)
		c.levels.turrets = 6
		run(c, 6.0)
		var tally: Array[int] = [0]
		c.fired.connect(func(_i, _o, _d, _c): tally[0] += 1)
		c.turret_fired.connect(func(_i, _o, _d, _c): tally[0] += 1)
		if trial == 1:
			c.overload_charge = 1.0
			LateGame.fire_overload(c)
		run(c, LateGame.OVERLOAD_TIME - .05)
		shots[trial] = tally[0]
	check(shots[1] > shots[0] * 1.6, "the overload nearly doubles fire (%d -> %d)" % shots)
	check(float(c.overload_t) <= .1 and float(c.overload_charge) == 0.0, "the overload spends its charge")
	run(c, .2)
	check(float(c.overload_cd) > LateGame.OVERLOAD_COOLDOWN - 1.0 and not LateGame.overload_ready(c), "then cools down")

	# Runner: holds at its edge through the warning, then dashes and hits four times harder.
	c = battle(8)
	c.set_meta("no_specials", true)
	c.automation = false
	for i in range(Combat.STAGE_COUNT):
		c.owned[i] = false
	var runner: Dictionary = LateGame.spawn_special(c, "runner")
	var start: Vector2 = runner.start
	run(c, LateGame.RUNNER_WARN - .1)
	check(Vector2(runner.pos).distance_to(start) < 1.0, "the runner waits out its warning")
	var plain: Dictionary = runner.duplicate()
	plain.erase("breach_x")
	check(absf(c.breach_damage(runner) / c.breach_damage(plain) - LateGame.RUNNER_BREACH) < .01, "a runner breach hits x%.0f" % LateGame.RUNNER_BREACH)
	var health_before: float = 100.0
	var arrived: float = -1.0
	for i in range(int(4.0 * 60.0)):
		health_before = c.health
		c.advance(1.0 / 60.0, false)
		if bool(runner.dead) or c.find_enemy(int(runner.id)).is_empty():
			arrived = i / 60.0
			break
	check(arrived > 0.0 and arrived < LateGame.RUNNER_DASH + .5, "then dashes in (%.2f s)" % arrived)
	check(health_before - c.health >= c.breach_damage(plain) * (LateGame.RUNNER_BREACH - .5), "and hits hard (%.1f)" % (health_before - c.health))

	# Rift: releases threats on a beat while it holds, then seals itself.
	c = battle(9)
	c.set_meta("no_specials", true)
	c.automation = false
	for i in range(Combat.STAGE_COUNT):
		c.owned[i] = false
	var rift: Dictionary = LateGame.spawn_special(c, "rift")
	hold(c, rift)
	var children: int = 0
	var seen: Dictionary = {}
	for i in range(int(10.0 * 60.0)):
		c.health = 100.0
		c.advance(1.0 / 60.0, false)
		for e in c.enemies:
			if e.has("from_rift") and not seen.has(int(e.id)):
				seen[int(e.id)] = true
				children += 1
	check(children >= 5, "the rift releases threats (%d in 10 s)" % children)

	# Weak points: three on the colossus rim; each takes its share, all three stun it.
	c = battle(6)
	c.set_meta("no_specials", true)
	c.start_boss()
	c.skill_clock = 999.0
	var boss: Dictionary = c.boss_actor()
	c.weak_clock = 0.0
	run(c, 2.0 / 60.0)
	var points: Array = LateGame.weak_points(c)
	check(points.size() == 3, "three weak points open")
	c.skill = {"kind": "summon", "phase": "windup", "age": 0.0, "hp": float(boss.hp)}
	var full: float = c.boss_max_hp()
	var results: Array[int] = []
	for wp in points:
		var hp0: float = float(boss.hp)
		results.append(LateGame.hit_weak(c, Vector2(wp[0])))
		check(absf((hp0 - float(boss.hp)) / full - LateGame.WEAK_SHARE) < .002, "a weak point takes %.0f%%" % (LateGame.WEAK_SHARE * 100))
	check(results == [1, 1, 2], "the third point breaks it (%s)" % str(results))
	check(c.skill.is_empty() and float(c.boss_stun) > 0.0, "skill broken, colossus stunned")
	check(LateGame.hit_weak(c, Vector2(points[0][0])) == 0, "spent points do nothing")
	var left0: float = float(c.boss_remaining)
	var age0: float = float(boss.age)
	run(c, 1.0)
	check(absf(float(c.boss_remaining) - left0) < .05 and absf(float(boss.age) - age0) < .01, "a stun pauses the colossus and its countdown")

	# Save and load keep the layer's state.
	c.overload_charge = .7
	c.weak_clock = 3.5
	var data: Dictionary = c.snapshot()
	var d = Combat.new()
	d.start_new()
	check(d.restore(JSON.parse_string(JSON.stringify(data))), "a late-game save restores")
	check(absf(float(d.overload_charge) - .7) < .001 and absf(float(d.weak_clock) - 3.5) < .001 and absf(float(d.fire_clock) - float(c.fire_clock)) < .001, "late-game state survives a save")
	print("LATE_GAME checks=", checks, " failures=", failures)
	quit(failures)
