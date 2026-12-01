extends SceneTree
# Leaving Core Siege by any door must leave nothing of it behind: a new campaign or a continued
# one gets its money, its waves and its turrets back. Saves stay off.
var game: Control
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + what)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func clean(what: String) -> void:
	check(not game.sim.siege and not game.siege.on and game.field.skip.is_empty() and not game.sim.siege_hold, what + ": Core Siege fully off")

func into_siege() -> void:
	game.start_siege()
	await frames(90)
	check(game.sim.siege and game.siege.on, "Core Siege is running")

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	# The pause menu's "main menu", then a new campaign.
	await into_siege()
	game.save_and_exit_to_title()
	await frames(20)
	clean("pause menu to title")
	game.start_game(0)
	await frames(600)
	clean("new campaign after it")
	check(game.sim.challenge == -1 and float(game.sim.money) > 0.0, "the campaign has its money")
	check(game.sim.enemies.size() > 0, "and its threats come (%d on the field)" % game.sim.enemies.size())
	# Straight from the siege into a continued campaign.
	game.save_game()
	var snapshot: Dictionary = game.store.read_game() if game.store.enabled else {}
	await into_siege()
	game.saved = snapshot if not snapshot.is_empty() else game.saved
	game.continue_game()
	await frames(10)
	clean("continue campaign")
	var shop: Control = game.ui.get_node("Bottom/ShopButton")
	check(shop.visible and game.money_label.visible and game.speed_button.visible, "the campaign's upgrade button, money and speed are back")
	# And into a chapter replay.
	await into_siege()
	game.start_challenge(0)
	await frames(10)
	clean("chapter replay")
	print("LEAVE_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
