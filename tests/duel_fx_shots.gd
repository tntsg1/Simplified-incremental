extends SceneTree
# Stills of the duel for review: the orbital strike's warning, fall and hit; the heavy bomb's mushroom
# cloud; the turret firing; the air wing on its pad being loaded; the two firing consoles mid-throw.
# Saves stay off.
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

func live() -> void:
	duel.start_match()
	duel.state = "live"
	duel.state_t = 0.0
	for p in duel.players:
		p.hp = 2500.0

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
	live()
	await frames(5)
	var left: Dictionary = duel.players[0]
	var right: Dictionary = duel.players[1]
	left.cards = ["precision", "turret"]
	right.cards = ["heavy", "jam"]
	# The consoles: the left mid-string with rounds in its breech, the right's dial just hitting a stop.
	duel.key(0, duel.RIGHT)
	duel.key(1, duel.UP)
	await frames(9)
	duel.key(0, duel.RIGHT)
	duel.key(1, duel.RIGHT)
	await frames(3)
	await shot("consoles")
	left.typed = []
	right.typed = []
	await frames(20)
	duel.launch(left, "precision")
	await until(func(): return duel.threats.any(func(t): return str(t.kind) == "shell" and float(t.age) > float(t.warn) * .85))
	await shot("orbital_warn")
	await until(func(): return duel.threats.any(func(t): return str(t.kind) == "shell" and float(t.age) > float(t.warn) + float(t.fall) * .6))
	await shot("orbital_fall")
	await until(func(): return not duel.pillars.is_empty())
	await frames(2)
	await shot("orbital_hit")
	await frames(40)
	await shot("orbital_cloud")
	duel.launch(right, "heavy")
	await until(func(): return not duel.mushrooms.is_empty() and duel.mushrooms.any(func(m): return int(m.side) == 1))
	await frames(25)
	await shot("mushroom_early")
	await frames(60)
	await shot("mushroom")
	duel.launch(left, "turret")
	duel.launch(right, "drones")
	await frames(70)
	await shot("turret_deploy")
	await frames(30)
	await shot("turret_fire")
	duel.launch(left, "strafe")
	await until(func(): return duel.slugs.any(func(sl): return sl.has("dmg") and int(sl.side) == 0) and duel.stars.size() > 2)
	await frames(2)
	await shot("strafe_hit")
	await frames(4)
	await shot("strafe_hit2")
	duel.launch(left, "heavy")
	await until(func(): return duel.floats.size() > 0)
	await frames(6)
	await shot("heavy_hit")
	await frames(14)
	await shot("heavy_fire")
	# The rearm: spend the right's sorties and follow it down onto its pad.
	right.sorties = 0
	duel.time_scale = 3.0
	await until(func(): return str(right.wing.phase) == "land", 900)
	duel.time_scale = 1.0
	await frames(20)
	await shot("pad_landing")
	duel.time_scale = 3.0
	await until(func(): return str(right.wing.phase) == "pad" and duel.arm_pose(right).carry, 900)
	duel.time_scale = 1.0
	await frames(8)
	await shot("pad_loading")
	quit()
