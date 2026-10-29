extends SceneTree
# Per-step caches in the sim: turret lanes (natively sorted) and weapon numbers (calc) must
# match the direct computation. Headless, no saves.
const Combat = preload("res://scripts/combat.gd")
const Growth = preload("res://scripts/growth.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("SIM_CACHE_FAIL ", message)

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sim = Combat.new()
	for i in range(120):
		sim.enemies.append({"id": i, "pos": Vector2.ZERO, "radius": 10.0, "dead": i % 9 == 0, "lifetime": rng.randf_range(5, 30), "age": rng.randf_range(0, 5)})
	var lanes: Array[Dictionary] = sim.turret_lanes()
	var alive: int = 0
	for e in sim.enemies:
		if not bool(e.dead):
			alive += 1
	check(lanes.size() == alive, "lanes hold every living threat")
	for k in range(lanes.size() - 1):
		var a: float = float(lanes[k].lifetime) - float(lanes[k].age)
		var b: float = float(lanes[k + 1].lifetime) - float(lanes[k + 1].age)
		check(a <= b + 0.000002, "lanes sorted soonest first at %d" % k)
	sim.enemies[5].dead = true
	var again: Array[Dictionary] = sim.turret_lanes()
	check(not again.has(sim.enemies[5]), "cached lanes drop a threat killed later in the step")
	# Weapon numbers: cached inside a step, identical to the formulas, keyed by chapter.
	sim.levels.damage = 40
	sim.levels.reload = 30
	sim.levels.crit = 12
	sim.levels.area = 9
	sim.levels.turrets = 20
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = true
	for s in [3, 8]:
		sim.stage = s
		var direct: Array = []
		for i in range(sim.STAGE_COUNT):
			direct.append([Growth.shot_damage(sim, i), Growth.shot_interval(sim, i), Growth.coverage(sim, i)])
		var turret_direct: float = sim.turret_shot_damage_now()
		sim.in_step = true
		for pass_n in range(2):
			for i in range(sim.STAGE_COUNT):
				check(is_equal_approx(sim.shot_damage(i), direct[i][0]) and is_equal_approx(sim.shot_interval(i), direct[i][1]) and sim.coverage(i) == direct[i][2], "stage %d weapon %d numbers (pass %d)" % [s, i, pass_n])
			check(is_equal_approx(sim.turret_shot_damage(), turret_direct), "stage %d turret damage (pass %d)" % [s, pass_n])
		sim.in_step = false
	print("SIM_CACHE checks=%d failures=%d" % [checks, failures])
	quit()
