extends SceneTree
# TODO 439: auto upgrade buys the open chips before any trunk level, and saves for a chip it cannot
# pay for yet instead of levelling the trunks (which would price the chip out). Headless main scene.
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("AUTOCHIP ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var Data = preload("res://scripts/tech_tree_data.gd")
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_game()
	for i in 5: await process_frame
	var sim = game.sim
	sim.stage = 1
	sim.wave = 3
	sim.start_wave()
	sim.paused = false
	game.auto_trunks = true
	game.menu = ""
	sim.levels["damage"] = 12
	# Find an open chip and its price.
	var chip: String = ""
	for id in Data.all_chips():
		if not Data.owned(sim, id) and not Data.uses_research(id) and not id in Data.BIG and Data.blockers(sim, id).is_empty():
			chip = id
			break
	check(chip != "", "an open chip exists to test with (" + chip + ")")
	var cp: float = Data.price(sim, chip)
	var lv0: Dictionary = sim.levels.duplicate()
	sim.money = cp * .5  # enough for trunk levels, not for the chip
	game.auto_trunk_t = 0.0
	game.auto_buy_trunks(1.0)
	check(sim.levels == lv0, "short of the chip: no trunk levels bought — it saves for the chip")
	var held0: int = sim.proto.held.size()
	sim.money = cp * 1.01
	game.auto_trunk_t = 0.0
	game.auto_buy_trunks(1.0)
	check(sim.proto.held.size() > held0 and sim.levels == lv0, "with enough money a chip is bought, still before any trunk level")
	print("AUTOCHIP failures=", failures)
	quit()
