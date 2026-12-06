extends SceneTree

const Model = preload("res://scripts/industry_prototype_model.gd")
const Prototype = preload("res://scripts/industry_prototype.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func step(sim: Model, seconds: float) -> void:
	for tick in roundi(seconds / Model.DUEL_STEP):
		sim.step(Model.DUEL_STEP)


func encounter(sim: Model) -> void:
	for tick in 35 * 60:
		if sim.active < 0:
			return
		sim.step(Model.DUEL_STEP)


func screenshot(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := args[0].path_join(name + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, "screenshot saves to " + path)


func run() -> void:
	var fire_time := try_opening(false)
	var industry_time := try_opening(true)
	check(fire_time > 0.0 and industry_time > fire_time, "early firepower clears sooner while the three-factory opening can also clear")
	print("FIRST_CLEAR fire=%.1fs industry=%.1fs" % [fire_time, industry_time])
	var game: Prototype = preload("res://scenes/industry_prototype.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	var sim := game.sim
	check(not sim.can_advance() and not sim.can_buy("center"), "initial encounter and center have clear gates")
	await screenshot("01-base")
	var buy_factory: Button = game.item_views.factory.buy
	buy_factory.pressed.emit()
	check(sim.money == 20.0 and sim.factories_bought == 1 and not game.deploy.disabled, "the factory purchase starts income and opens the encounter")
	game._toggle_pause()
	game._process(0.1)
	check(sim.money == 20.0 and game.deploy.disabled, "pause stops production and deployment")
	game._toggle_pause()
	game.auto.button_pressed = true
	step(sim, 3.0)
	check(sim.active == 0, "automatic advance starts the available encounter")
	encounter(sim)
	check(sim.result == "city_fail" and sim.stats.bounties == 0.0 and sim.stats.retreats == 1 and not sim.auto_push, "an underfunded attempt retreats and stops auto advance without bounty")
	check(sim.factories_bought == 1 and sim.money > 20.0, "retreat preserves the factory and its income")
	game.deploy.pressed.emit()
	game.withdraw.pressed.emit()
	check(sim.active == -1 and sim.result == "withdrew" and sim.stats.bounties == 0.0, "manual retreat immediately returns the player to industry without paying a bounty")
	game.item_views.volley.buy.pressed.emit()
	game.deploy.pressed.emit()
	step(sim, 3.5)
	game._refresh()
	game.field.animate(0.45)
	await screenshot("02-city")
	encounter(sim)
	check(sim.result == "city_clear" and sim.stats.bounties == Model.REWARDS[0], "a single volley upgrade clears the first region and pays once")
	check(not sim.can_advance(), "orbit opens after building the first center")
	step(sim, maxf(0.0, (Model.CENTER_BASE - sim.money) / sim.income()) + 0.1)
	game._refresh()
	game.item_views.center.buy.pressed.emit()
	check(sim.centers_bought == 1 and sim.can_advance(), "buying a center opens orbital deployment")
	var baseline := sim.money
	step(sim, 20.0)
	check(is_equal_approx(sim.factories_generated, 1.0) and is_equal_approx(sim.money - baseline, 30.0), "the center adds one factory in 20 seconds and pays the integrated output in cash")
	check(sim.factories_bought == 1 and sim.price("factory") == 10.0, "generated factories do not increase purchase prices or milestones")
	game.deploy.pressed.emit()
	encounter(sim)
	check(sim.result == "orbit_fail" and sim.stats.bounties == Model.REWARDS[0] and sim.centers_bought == 1, "the armored ship defeats the unprepared defense while keeping its industry")
	step(sim, maxf(0.0, (Model.ARMOR_PRICE - sim.money) / sim.income()) + 0.1)
	game._refresh()
	game.item_views.armor.buy.pressed.emit()
	game.deploy.pressed.emit()
	step(sim, 7.0)
	game._refresh()
	game.field.animate(0.45)
	var armor_actor: Dictionary = {}
	for actor in game.field.display.enemies:
		if bool(actor.elite):
			armor_actor = actor
			break
	check(not armor_actor.is_empty() and game.field.display.stage == 1 and str(armor_actor.art) == "1_armored", "Orbit uses the campaign's armored enemy artwork")
	if not armor_actor.is_empty():
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = game.field.battlefield.transform * Vector2(armor_actor.pos)
		game.field._gui_input(click)
		check(sim.marked_id == int(armor_actor.id), "clicking the native artwork selects the correct model target")
	await screenshot("03-orbit")
	encounter(sim)
	game._refresh()
	check(sim.result == "orbit_clear" and sim.stats.bounties == Model.REWARDS[0] + Model.REWARDS[1] and sim.active == -1, "a volley upgrade and armor piercing clear orbit and finish the prototype")
	game.field.animate(0.45)
	await screenshot("04-complete")
	game._restart()
	check(game.sim.money == 30.0 and game.sim.factories_bought == 0 and game.sim.cleared == 0, "restarting creates a fresh run")
	var batch := Model.new()
	batch.money = 100.0
	for number in 10:
		check(batch.buy("factory"), "ten factories are affordable at their first batch price")
	check(is_equal_approx(batch.income(), 20.0) and batch.price("factory") == 50.0, "the tenth purchase doubles production and raises the next batch price")
	game.free()
	await check_main_menu()
	print("INDUSTRY_PROTOTYPE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func try_opening(industry_first: bool) -> float:
	var sim := Model.new()
	sim.buy("factory")
	if industry_first:
		sim.buy("factory")
		sim.buy("factory")
		step(sim, 7.0)
	sim.buy("volley")
	sim.advance()
	encounter(sim)
	return sim.elapsed if sim.cleared == 1 and sim.can_buy("center") else -1.0


func check_main_menu() -> void:
	var main = preload("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	root.add_child(main)
	await process_frame
	main.audio.set_enabled(false)
	main.sound_on = false
	main.sim.money = 543.0
	var before: Dictionary = main.saved.duplicate(true)
	var button: Button = main.title_screen.canvas.get_node("Menu05")
	await screenshot("00-main-menu")
	button.grab_focus()
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	root.push_input(enter)
	enter = InputEventKey.new()
	enter.keycode = KEY_ENTER
	root.push_input(enter)
	await process_frame
	check(is_instance_valid(main.industry_trial) and not main.title_screen.visible and not main.is_processing_input(), "the actual title button opens the trial and hands over keyboard input")
	if is_instance_valid(main.industry_trial):
		var trial: Prototype = main.industry_trial.get_child(0)
		await screenshot("05-embedded")
		check(trial.embedded and trial.theme == main.theme and trial.muted and trial.reduced_effects == main.reduced_effects, "the embedded trial uses the campaign theme and settings")
		trial.item_views.factory.buy.pressed.emit()
		var back: Button = trial.find_child("BackToTitle", true, false)
		back.pressed.emit()
		check(trial.exit_dialog.visible, "leaving an active trial asks before discarding progress")
		trial.exit_dialog.confirmed.emit()
		await process_frame
		check(main.title_screen.visible and main.is_processing_input() and not is_instance_valid(main.industry_trial), "the trial returns to the actual main menu")
	check(main.saved == before and main.sim.money == 543.0, "the campaign state and save data are kept separate from the trial")
	main.free()
