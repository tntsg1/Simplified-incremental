extends SceneTree
# The cached inherited guns hide during a scale jump and come back after (TODO 369).
func _initialize() -> void:
	call_deferred("run")
func visible_items(field) -> int:
	var n := 0
	for key in field.body_items:
		if int(field.body_items[key].used) >= 0: n += 1
	return n
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(4)
	var sim = game.sim
	for s in range(sim.stage + 1):
		for k in range(sim.BODIES[s].size()):
			sim.bodies[s] |= 1 << k
	for i in 30: await process_frame
	var fails := 0
	var a: int = visible_items(game.field)
	sim.mode = "transition"
	sim.mode_time = 2.5
	for i in 10: await process_frame
	var b: int = visible_items(game.field)
	sim.mode = "wave"
	for i in 10: await process_frame
	var c: int = visible_items(game.field)
	print("CACHE before=%d transition=%d after=%d items=%d" % [a, b, c, game.field.body_items.size()])
	if a == 0 or b != 0 or c != a: fails += 1
	game.queue_free()
	for i in 3: await process_frame
	print("CACHE failures=", fails)
	quit()
