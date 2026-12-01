extends SceneTree
var game: Control
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func click_field(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = game.field.to_global(at)
	game._unhandled_input(event)

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.preferences_path = "user://skyguard_feedback_test_preferences.cfg"
	root.add_child(game)
	await process_frame
	game.language = "zh"
	var title_list := VBoxContainer.new()
	root.add_child(title_list)
	game.title_screen.build_settings(title_list)
	check(title_list.find_child("ClickPriority", true, false) != null, "title settings also expose click priority")
	title_list.queue_free()
	game.start_game()
	game.close_modal()
	var sim = game.sim
	sim.clear_battle()
	sim.stage = 1
	sim.automation = true
	sim.mode = "wave"
	sim.spawn_left = 100000
	sim.spawn_enemy(1)
	var at: Vector2 = sim.body_position(1, 0)
	var enemy: Dictionary = sim.enemies[0]
	enemy.pos = at
	var enemy_id: int = int(enemy.id)
	game.enemy_click_priority = false
	click_field(at)
	check(is_instance_valid(game.body_card), "planet priority opens planet at overlapping enemy")
	game.close_body_card()
	game.enemy_click_priority = true
	click_field(at)
	check(sim.priority_id == enemy_id and not is_instance_valid(game.body_card), "enemy priority focuses enemy at overlapping planet")
	sim.enemies.clear()
	click_field(at)
	check(is_instance_valid(game.body_card), "enemy priority still opens planet when no enemy is present")
	game.close_body_card()
	check(bool(game.settings_payload().enemy_click_priority), "click priority included in saved settings")
	game.open_pause(true)
	var found := false
	for b in game.modal.find_children("*", "Button", true, false):
		if str(b.text).contains("点击优先"):
			found = true
			game.store.path = "user://skyguard_feedback_test_save.json"
			game.store.enabled = true
			b.pressed.emit()
			var saved := ConfigFile.new()
			check(saved.load(game.preferences_path) == OK and not bool(saved.get_value("ui", "enemy_click_priority", true)), "settings toggle persists priority to preferences")
			game.store.enabled = false
			break
	check(found, "settings page exposes click priority")
	game.close_modal()
	sim.stage = 5
	sim.ult_override = "prime"
	sim.ult_charge = 1.0
	game.rigs.arm(Vector2.INF)
	var u: Dictionary = game.rigs.up.back()
	var o: Dictionary = u.rig.ops[0]
	var combinations := {}
	var seen_digits := {}
	for i in 200:
		var labels: Array = game.rigs.random_prime_labels()
		if i == 0:
			check(labels.size() == 3 and labels[0] != labels[1] and labels[0] != labels[2] and labels[1] != labels[2], "three distinct prime labels")
		combinations[str(labels)] = true
		for digit in labels:
			seen_digits[digit] = true
	check(combinations.size() > 1 and seen_digits.size() == 4, "random labels include 2, 3, 5, 7 and vary in order")
	o.prime_labels = [7, 2, 5]
	if DisplayServer.get_name() != "headless":
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://build/feedback-check")
		root.get_texture().get_image().save_png("res://build/feedback-check/random-primes.png")
	check(game.rigs.prime_key(KEY_1) == false, "unrelated keys are not consumed")
	key(KEY_3)
	check(not bool(o.wanted[0]) and not bool(o.wanted[1]) and not bool(o.wanted[2]), "a digit absent from the panel presses nothing")
	key(KEY_7)
	check(bool(o.wanted[0]) and not bool(o.wanted[1]), "7 presses the button labelled 7")
	key(KEY_KP_2)
	check(bool(o.wanted[1]) and not bool(o.wanted[2]), "keypad 2 presses the button labelled 2")
	key(KEY_5)
	check(bool(o.wanted[2]), "5 presses the third prime button")
	for i in 45:
		await process_frame
	check(str(sim.ult.get("kind", "")) == "prime", "the three keyboard inputs release the real prime ultimate")
	check(not game.rigs.prime_key(KEY_2), "after launch, the key is no longer consumed")
	sim.ult = {}
	sim.ult_charge = 1.0
	game.rigs.arm(Vector2.INF)
	var mixed: Dictionary = game.rigs.up.back()
	var mixed_op: Dictionary = mixed.rig.ops[0]
	mixed_op.prime_labels = [5, 7, 3]
	for i in 25:
		await process_frame
	key(KEY_5)
	var mouse_point: Vector2 = mixed.rig.to_global(mixed.rig.button_at(mixed_op, 1))
	check(game.rigs.press(mouse_point), "mouse can press a button after a keyboard input")
	for i in 24:
		await process_frame
	game.rigs.release()
	check(bool(mixed_op.wanted[0]) and bool(mixed_op.wanted[1]), "keyboard and mouse buttons remain locked together")
	key(KEY_3)
	for i in 40:
		await process_frame
	check(str(sim.ult.get("kind", "")) == "prime", "mixed mouse and keyboard inputs release prime ultimate")
	game.queue_free()
	await process_frame
	print("FEEDBACK_RESULT failures=", failures)
	quit(1 if failures else 0)
