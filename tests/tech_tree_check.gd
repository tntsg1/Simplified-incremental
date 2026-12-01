extends SceneTree
# The Defense Circuit: opens from the shop entry, buys trunks / chips / a reaction chip,
# and captures the boot, idle and surge moments. Usage: -- <out_dir>
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func shot(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return  # no frame is ever drawn headless, so frame_post_draw would wait forever
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "build/tech_tree"
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.stage = 4
	sim.wave = 3
	for i in range(5):
		sim.owned[i] = true
	sim.automation = true
	sim.levels.damage = 18
	sim.levels.reload = 12
	sim.levels.crit = 20
	sim.levels.area = 12
	sim.levels.pierce = 6
	sim.levels.targets = 4
	sim.money = 1e14
	sim.research = 1e9
	sim.start_wave()
	game.close_modal()
	await wait(1.0)
	game.open_shop()
	check(is_instance_valid(game.tech_tree) and game.menu == "shop" and sim.paused, "the shop entry opens the circuit and pauses the battle")
	await wait(.7)
	await shot(out + "/boot.png")
	await wait(2.0)
	await shot(out + "/idle.png")
	var tree = game.tech_tree
	var held_before: int = sim.proto.held.size()
	var lv: int = int(sim.levels.damage)
	tree.try_buy("T:damage")
	check(int(sim.levels.damage) == lv + sim.Growth.LEVEL_STEP, "a trunk chip buys a level")
	tree.try_buy("ignite")
	check("ignite" in sim.proto.held, "a mechanic chip adds its card")
	tree.try_buy("chill_wave")
	tree.try_buy("hi_ex")
	check(not "fuel" in sim.proto.held, "nothing is bought that was not asked for")
	tree.selected = "thermal_shock"
	tree.try_buy("thermal_shock")
	check("thermal_shock" in sim.proto.held, "a reaction chip lights once both rows are powered")
	tree.try_buy("static_field")
	check(not "static_field" in sim.proto.held, "a chip with an unpowered predecessor stays dark")
	check(sim.proto.held.size() == held_before + 4, "four chips powered")
	await wait(.25)
	await shot(out + "/surge.png")
	await wait(1.2)
	tree.hover = "conductor"
	await wait(.2)
	await shot(out + "/hover.png")
	game.close_modal()
	await wait(.4)
	check(not is_instance_valid(game.tech_tree) or game.tech_tree == null, "closing returns to the battle")
	check(not sim.paused and game.menu == "", "the battle resumes")
	check(game.field.visible and game.ui.visible, "the field and HUD come back after the circuit closes")
	print("TECH_TREE checks=", checks, " failures=", failures)
	quit()
