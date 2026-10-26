extends SceneTree
# The stellar colossus (chapter 6) and its coronal mass ejection: windup and burst frames.
# Saves stay off. Usage: -- <out_prefix>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = 5
	sim.wave = 10
	sim.automation = true
	for i in range(6):
		sim.owned[i] = true
	sim.levels.damage = 60
	sim.start_boss()
	game.close_modal()
	for i in range(150):
		sim.health = 100.0
		sim.skill_clock = 99.0
		await process_frame
	var boss: Dictionary = sim.boss_actor()
	for pair in [["windup", .5, "a_windup"], ["windup", 1.5, "b_windup"], ["active", .25, "c_burst"], ["active", .8, "d_burst"]]:
		sim.skill = {"kind": "corona", "phase": pair[0], "age": pair[1], "hp": float(boss.hp)}
		sim.skill_clock = 99.0
		game.sim.paused = true
		for i in range(4):
			await process_frame
		await shot("%s_%s.png" % [out, pair[2]])
	quit()
