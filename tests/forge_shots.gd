extends SceneTree
# Every scale's machine inside the core, one frame each. Saves stay off. Usage: -- <out_prefix>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func field_hide(forge: Node2D) -> void:
	forge.field.visible = false

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	AudioServer.set_bus_mute(0, true)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	var forge: Node2D = game.forge
	var sim = game.sim
	sim.clear_battle()
	for stage in range(9):
		sim.stage = stage
		sim.mode = "gate"
		sim.gate_wait = true
		forge.begin()
		forge.visible = true
		forge.view = 1.0
		forge.phase = "work"
		forge.step = -1
		forge.next_job()
		forge.power_goal = .4
		forge.power = .4
		field_hide(forge)
		game.ui.modulate.a = 0.0
		for i in range(12):
			forge.clock = 0.0
			forge.step_clock = 0.0
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%d.png" % [out, stage + 1])
		forge.phase = ""
	sim.gate_wait = false
	quit()
