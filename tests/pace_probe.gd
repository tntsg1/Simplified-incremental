extends SceneTree
# Control never pins a threat: under every weapon and body, each ordinary threat's
# path age must keep growing at PACE_FLOOR or faster. Usage: -- <stage>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage: int = int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 8
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = stage
	sim.wave = 6
	sim.automation = true
	for i in range(stage + 1):
		sim.owned[i] = true
		sim.bodies[i] = (1 << sim.BODIES[i].size()) - 1
	sim.levels.damage = 2 + stage * 6
	sim.levels.reload = 10 + stage * 13
	sim.levels.area = stage * 5
	sim.levels.targets = maxi(0, stage - 3) * 3
	sim.levels.turrets = mini(48, 6 + stage * 5)
	sim.money = 1e30
	var dt: float = 1.0 / 60.0
	for i in range(600):
		sim.health = 100.0
		sim.advance(dt)
	var ages: Dictionary = {}
	var was_pushed: Dictionary = {}
	for e in sim.enemies:
		if not bool(e.dead) and not bool(e.boss):
			ages[int(e.id)] = float(e.age)
			was_pushed[int(e.id)] = bool(e.get("pushed", false))
	var window: float = 2.0
	for i in range(int(window / dt)):
		sim.health = 100.0
		sim.advance(dt)
	var tracked: int = 0
	var stuck: int = 0
	var knocked: int = 0
	var slowest: float = INF
	for e in sim.enemies:
		if bool(e.dead) or not ages.has(int(e.id)) or float(e.age) >= float(e.lifetime):
			continue
		if bool(e.get("pushed", false)) and not bool(was_pushed[int(e.id)]):
			knocked += 1
			continue
		tracked += 1
		var pace: float = (float(e.age) - float(ages[int(e.id)])) / window
		slowest = minf(slowest, pace)
		if pace < sim.PACE_FLOOR - 0.01:
			stuck += 1
	print("PACE stage=%d tracked=%d knocked_once=%d stuck=%d slowest=%.2f" % [stage, tracked, knocked, stuck, slowest])
	quit()
