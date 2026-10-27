extends SceneTree
# The battle behind the curved glass (chapters 1, 4, 7, 10), a menu over it, and the
# full-screen menus in their own look. The cursor is simulated; the system cursor is never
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
		await frames(150)
		await shot("%s_%s.png" % [out, pair[1]])
	game.show_notice("金星改造完成 · 金星炮上线")
	await frames(30)
	await shot(out + "_m_notice.png")
	# Cinema cards play behind the glass too: a boss arrival, then a scale jump.
	game.cinema.play("boss", 2.9, "外星巨构战舰", "CATHEDRAL")
	await frames(50)
	await shot(out + "_j_card.png")
	game.cinema.play("jump", 3.0, "地球", "EARTH / ORBITAL WATCH", "+ $1.2K", "02", "10 km", "12,742 km")
	await frames(70)
	await shot(out + "_k_jump.png")
	await frames(140)
	# A blast lights its surroundings (an ultimate's impact on a threat).
	var lit: Array = game.sim.enemies.filter(func(e): return not bool(e.dead))
	if not lit.is_empty():
		game.cockpit.light_field(Vector2(lit[0].pos), 1.0, 640.0)
	await frames(3)
	await shot(out + "_e_light.png")
	await frames(40)
	# A menu over the battle.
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
	game.open_chapter_select()
	await frames(150)
	await shot(out + "_l_select.png")
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd"):
			child.queue_free()
	game.show_title()
	await frames(60)
	game.open_star_chart()
	await frames(120)
	await shot(out + "_i_chart.png")
	quit()
