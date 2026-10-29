extends SceneTree
const Arsenal = preload("res://scripts/body_arsenal.gd")
const Combat = preload("res://scripts/combat.gd")

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 123456
	var sim = Combat.new()
	for i in range(160):
		sim.enemies.append({"id": i, "pos": Vector2(rng.randf_range(-600, 600), rng.randf_range(-600, 600)), "radius": rng.randf_range(1, 40), "dead": i % 11 == 0})
	var checks := 0
	for sample in range(400):
		var center := Vector2(rng.randf_range(-500, 500), rng.randf_range(-500, 500))
		var radius: float = rng.randf_range(0, 400)
		var limit: int = 1 + sample % 25
		var skip: Dictionary = {sample % 160: true}
		var old_nearest: Dictionary = {}
		var best: float = radius
		var old_around: Array[Dictionary] = []
		for e in sim.enemies:
			if not bool(e.dead) and not skip.has(int(e.id)):
				var d: float = Vector2(e.pos).distance_to(center)
				if d < best:
					best = d
					old_nearest = e
			if old_around.size() < limit and not bool(e.dead) and Vector2(e.pos).distance_to(center) <= radius + float(e.radius) * .5:
				old_around.append(e)
		if Arsenal.nearest(sim, center, radius, skip) != old_nearest or Arsenal.around(sim, center, radius, limit) != old_around:
			push_error("Arsenal search result changed in case %d" % sample)
			quit(1)
			return
		checks += 2
	print("ARSENAL_SPATIAL checks=", checks, " failures=0")
	quit()
