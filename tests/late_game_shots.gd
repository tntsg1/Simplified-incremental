extends SceneTree
# Chapters 7-10's new threats, overload and colossus weak points, one frame each.
# Saves stay off. Usage: -- <out_prefix>
const LateGame = preload("res://scripts/late_game.gd")
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func setup(stage: int, boss: bool) -> RefCounted:
	var sim = game.sim
	sim.clear_battle()
	sim.stage = stage
	sim.wave = 4
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= stage
	sim.levels.damage = 40
	if boss:
		sim.start_boss()
	else:
		sim.mode = "wave"
		sim.spawn_left = 100000
	game.close_modal()
	game.field.reset_growth()
	sim.special_clock = 999.0
	return sim

func settle(sim: RefCounted, frames: int) -> void:
	for i in range(frames):
		sim.health = 100.0
		sim.special_clock = 999.0
		sim.skill_clock = 99.0
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	# Chapter 7: two jammers in place, silencing guns.
	var sim = setup(6, false)
	await settle(sim, 120)
	for k in range(2):
		var j: Dictionary = LateGame.spawn_special(sim, "jammer")
		j.age = float(j.lifetime) * LateGame.HOVER_AT
	sim.overload_charge = 1.0
	await settle(sim, 90)
	await shot(out + "_a_jammer.png")
	# Chapter 8: a bastion dome over the swarm, then the overload bursting it.
	sim = setup(7, false)
	await settle(sim, 150)
	var b: Dictionary = LateGame.spawn_special(sim, "bastion")
	b.age = float(b.lifetime) * LateGame.HOVER_AT
	await settle(sim, 90)
	await shot(out + "_b_bastion.png")
	sim.overload_charge = 1.0
	game.fire_overload()
	await settle(sim, 40)
	await shot(out + "_c_overload.png")
	# Chapter 9: runners on their warning lines.
	sim = setup(8, false)
	await settle(sim, 150)
	for k in range(3):
		LateGame.spawn_special(sim, "runner")
	await settle(sim, 50)
	await shot(out + "_d_runner.png")
	# Chapter 10: an open rift.
	sim = setup(9, false)
	await settle(sim, 150)
	var r: Dictionary = LateGame.spawn_special(sim, "rift")
	r.age = float(r.lifetime) * LateGame.HOVER_AT
	await settle(sim, 150)
	await shot(out + "_e_rift.png")
	# Chapter 8's colossus with its weak points open.
	sim = setup(7, true)
	await settle(sim, 240)
	sim.weak_clock = 0.0
	await settle(sim, 30)
	var points: Array = LateGame.weak_points(sim)
	if not points.is_empty():
		LateGame.hit_weak(sim, Vector2(points[0][0]))
		game.field.hover = Vector2(points[1][0])
	await settle(sim, 10)
	await shot(out + "_f_weak.png")
	quit()
