extends SceneTree
# The command deck in each of its four builds (chapters 1, 4, 7, 10), a build sweeping in,
# and the deck raised behind a menu. The cursor lamp is simulated; the system cursor is never
# moved. Saves stay off. Usage: -- <out_prefix>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func frames(n: int) -> void:
	for i in range(n):
		game.sim.health = 100.0
		game.sim.special_clock = 999.0
		await process_frame

func battle(stage: int) -> void:
	var sim = game.sim
	sim.clear_battle()
	sim.stage = stage
	sim.wave = 4
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= stage
	sim.mode = "wave"
	sim.spawn_left = 100000
	game.close_modal()
	game.field.reset_growth()
	game.update_hud()
	game.layout()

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
	game.dock.mouse_override = Vector2(300, 600)
	for pair in [[0, "a_ground"], [3, "b_orbital"], [6, "c_bridge"], [9, "d_cosmic"]]:
		battle(int(pair[0]))
		game.cockpit.tier = game.cockpit.tier_of(int(pair[0]))
		game.cockpit.from_tier = game.cockpit.tier
		game.cockpit.morph = 1.0
		await frames(150)
		await shot("%s_%s.png" % [out, pair[1]])
	# A new build sweeping in (bridge -> cosmic), caught halfway.
	game.cockpit.from_tier = 2
	game.cockpit.tier = 3
	game.cockpit.morph = 0.0
	await frames(int(game.cockpit.MORPH_TIME * 60.0 * .45))
	await shot(out + "_e_morph.png")
	# The deck rises behind a menu.
	game.open_pause()
	await frames(60)
	await shot(out + "_f_menu.png")
	game.close_modal()
	await frames(20)
	game.open_shop()
	await frames(90)
	await shot(out + "_g_circuit.png")
	game.close_modal()
	await frames(20)
	game.show_title()
	await frames(120)
	await shot(out + "_h_title.png")
	game.open_star_chart()
	await frames(120)
	await shot(out + "_i_chart.png")
	quit()
