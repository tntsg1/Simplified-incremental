extends SceneTree
# Frame time with the Defense Circuit open over a late-chapter battle.
var game: Control

func _initialize() -> void:
	call_deferred("run")

func measure(seconds: float) -> String:
	var frames: Array[float] = []
	var last: int = Time.get_ticks_usec()
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame
		var now: int = Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
	frames.sort()
	return "p50=%.1fms p95=%.1fms" % [frames[frames.size() / 2], frames[int(frames.size() * .95)]]

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = 8
	for i in range(9):
		sim.owned[i] = true
	for s in range(9):
		sim.bodies[s] = (1 << sim.BODIES[s].size()) - 1
	sim.automation = true
	for key in ["damage", "reload", "crit", "area", "pierce", "targets", "turrets"]:
		sim.levels[key] = 60
	sim.money = 1e40
	sim.start_wave()
	game.close_modal()
	var until: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until:
		sim.health = 100.0
		await process_frame
	game.open_shop()
	var tree = game.tech_tree
	for id in tree.order:
		if tree.state(id) == 2:
			tree.try_buy(id)
	var until2: int = Time.get_ticks_msec() + 3500
	while Time.get_ticks_msec() < until2:
		await process_frame
	print("TREE_PERF open: ", await measure(4.0))
	quit()
