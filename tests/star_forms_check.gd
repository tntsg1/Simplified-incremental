extends SceneTree
# Star forms (TODO 358): at star 2 attacks grow (more missiles, wider wells, more meteors ...);
# at star 3 most attacks cast a second time a moment later at 60%, while swarm, meteor, quake
# and chrono change their own way. Pure sim, saves untouched.
# Run: --headless --path . -s res://tests/star_forms_check.gd
const Combat = preload("res://scripts/combat.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FORMS_FAIL ", message)

func fresh(stage: int) -> Combat:
	var c := Combat.new()
	c.start_new(4262026)
	c.stage = stage
	c.mode = "wave"
	c.money = 1e300
	for i in range(30):
		c.spawn_enemy(1)
	return c

func fire_at(c: Combat, s: int, k: int, stars: int) -> void:
	c.bodies[s] |= 1 << k
	c.body_stars["%d:%d" % [s, k]] = stars
	c.in_step = true
	c.fire_body_once(s, k, c.enemies[0])
	c.in_step = false

func run() -> void:
	# Meteor (Mars, 2:2): 6 rocks, 9 at star 2, 9 + one great rock at star 3.
	for stars in [0, 2, 3]:
		var c := fresh(2)
		fire_at(c, 2, 2, stars)
		var rocks: int = c.wells.filter(func(w): return str(w.kind) == "meteor").size()
		var great: int = c.wells.filter(func(w): return bool(w.get("great", false))).size()
		check(rocks == [6, 0, 9, 10][stars] and great == (1 if stars == 3 else 0), "meteor rocks at star %d: %d (great %d)" % [stars, rocks, great])
	# Gravity (Jupiter, 3:0): wider at star 2; star 3 queues a second cast.
	var g0 := fresh(3)
	fire_at(g0, 3, 0, 0)
	var g2 := fresh(3)
	fire_at(g2, 3, 0, 2)
	check(float(g2.wells[0].radius) > float(g0.wells[0].radius), "star 2 widens the gravity well")
	var g3 := fresh(3)
	fire_at(g3, 3, 0, 3)
	check(g3.star_echoes.size() == 1, "star 3 queues a second cast")
	var fired := [0]
	g3.body_fired.connect(func(_a, _b, _c, _d, _e): fired[0] += 1)
	g3.run_echoes(1.0)
	check(fired[0] == 1 and g3.wells.size() == 2 and g3.star_echoes.is_empty(), "the second cast fires once and does not echo again")
	# Quake (Sedna, 4:1): a fourth shock at star 2, fissures at star 3, no second cast.
	var q3 := fresh(4)
	fire_at(q3, 4, 1, 3)
	check(q3.wells.filter(func(w): return bool(w.get("fissure", false))).size() == 3 and q3.star_echoes.is_empty(), "star 3 quake cracks three fissures instead of a second cast")
	# Swarm (west rooftop, 0:0): more missiles at star 2, split missiles at star 3.
	var s0 := fresh(0)
	fire_at(s0, 0, 0, 0)
	var s2 := fresh(0)
	fire_at(s2, 0, 0, 2)
	check(s2.shots.size() > s0.shots.size(), "star 2 swarm fires more missiles (%d > %d)" % [s2.shots.size(), s0.shots.size()])
	var s3 := fresh(0)
	fire_at(s3, 0, 0, 3)
	check(s3.shots.all(func(p): return bool(p.get("split", false))), "star 3 missiles split on their hit")
	# Arsenal attacks (Vega's loom, 5:3): wider net at star 2; a second net at star 3.
	var l0 := fresh(5)
	fire_at(l0, 5, 3, 0)
	var l2 := fresh(5)
	fire_at(l2, 5, 3, 2)
	check(float(l2.arsenal[0].radius) > float(l0.arsenal[0].radius), "star 2 widens Vega's net")
	var l3 := fresh(5)
	fire_at(l3, 5, 3, 3)
	l3.run_echoes(1.0)
	check(l3.arsenal.filter(func(a): return str(a.kind) == "loom").size() == 2, "star 3 casts a second net")
	print("FORMS checks=", checks, " failures=", failures)
	quit()
