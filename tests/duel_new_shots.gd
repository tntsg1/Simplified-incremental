extends SceneTree
# Stills of the eight supports added to complete the twenty: cluster bomb, rocket pods, napalm,
# orbital laser, orbital railgun, mortar, arc tower, signal blackout. Saves stay off.
# Usage: -- out_prefix
var game: Control
var duel: Control
var out: String = ""

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name_part: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "_" + name_part + ".png")
	print("SHOT ", name_part)

func until(cond: Callable, limit: int = 600) -> void:
	for i in range(limit):
		await process_frame
		if cond.call():
			return

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_duel()
	await frames(10)
	duel = game.duel
	duel.start_match()
	duel.state = "live"
	for p in duel.players:
		p.hp = 2500.0
	var left: Dictionary = duel.players[0]
	var right: Dictionary = duel.players[1]
	duel.launch(right, "mortar")
	duel.launch(right, "arc")
	duel.launch(right, "turret")
	duel.launch(left, "arc")
	await frames(80)
	duel.launch(left, "cluster")
	await until(func(): return duel.threats.any(func(t): return bool(t.get("mini", false))))
	await frames(6)
	await shot("cluster")
	duel.launch(left, "rockets")
	await until(func(): return duel.threats.filter(func(t): return str(t.kind) == "rocket").size() >= 4)
	await frames(8)
	await shot("rockets")
	await until(func(): return duel.threats.any(func(t): return str(t.kind) == "lob"))
	await frames(30)
	await shot("mortar")
	duel.launch(right, "drones")
	await until(func(): return not duel.arcs.is_empty(), 400)
	await shot("arc")
	await frames(60)
	duel.launch(left, "napalm")
	await until(func(): return not duel.fires.is_empty())
	await frames(40)
	await shot("napalm")
	duel.launch(left, "laser")
	await frames(40)
	await shot("laser_warn")
	await frames(70)
	await shot("laser_burn")
	await frames(90)
	duel.launch(left, "railgun")
	await frames(150)
	await shot("rail_warn")
	await until(func(): return duel.pillars.size() >= 2)
	await frames(3)
	await shot("rail_hit")
	await frames(50)
	await shot("rail_cloud")
	duel.launch(left, "blackout")
	await frames(10)
	await shot("blackout")
	quit()
