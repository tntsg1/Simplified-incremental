extends SceneTree
# Auto trunks (TODO 388): with the switch on, the trunks buy their own levels in battle, cheapest
# first, but never with the money an open big upgrade needs; off, nothing is bought.
# Run: --headless -s res://tests/auto_trunks_check.gd
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("AUTO_TRUNKS ", "ok " if ok else "FAIL ", what)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func levels(sim) -> int:
	var n: int = 0
	for key in sim.levels:
		n += int(sim.levels[key])
	return n

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(1)
	var sim = game.sim
	Civ.choose(sim, "volley")  # (TODO 399: otherwise the protocol choice opens and holds the fight)
	await wait(.5)
	var Data = preload("res://scripts/tech_tree_data.gd")
	# Off: nothing moves.
	game.auto_trunks = false
	sim.money = 1e6
	var before: int = levels(sim)
	await wait(1.2)
	check(levels(sim) == before, "off: no trunk is bought")
	# On, with no big upgrade open (all owned): money goes into the trunks.
	for big in Data.BIG:
		if not big in sim.proto.held:
			sim.proto.held.append(big)
	sim.proto.cache.clear()
	game.auto_trunks = true
	sim.money = 1e6
	before = levels(sim)
	await wait(1.2)
	check(levels(sim) > before and sim.money < 1e6, "on: trunks buy their own levels (%d -> %d)" % [before, levels(sim)])
	# On, with a big upgrade open: its price stays in the bank.
	sim.proto.held.erase("arc_chain")
	sim.proto.cache.clear()
	sim.levels.crit = maxi(int(sim.levels.get("crit", 0)), 8)
	var reserve: float = Data.price(sim, "arc_chain")
	sim.money = reserve * 1.2
	await wait(1.2)
	check(sim.money >= reserve - 0.001, "it never spends the money the open big upgrade needs (%.0f kept, %.0f needed)" % [sim.money, reserve])
	check(not "arc_chain" in sim.proto.held, "the big upgrade itself stays a choice by hand")
	print("AUTO_TRUNKS failures=%d" % failures)
	quit()
