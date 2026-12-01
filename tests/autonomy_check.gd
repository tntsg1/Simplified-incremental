extends SceneTree
# TODO 399 step 5: the autonomy modules. What runs (free before chapter 4, then the autonomy share
# powers them top to bottom by their need, switched-off ones never), and what each does: threat sort
# aims at an elite first, auto call calls the wave once the field is clear, auto big upgrades buys
# the protocol's core with research, self-building expands a node with spare money; the switches
# survive a save. Windowed (--position 5000,5000).
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("AUTONOMY ", "ok " if ok else "FAIL ", what)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(1)
	var sim = game.sim
	await wait(.5)
	# Chapter 2: threat sort is open and runs free; the rest are shut.
	var on: Dictionary = Civ.powered(sim)
	check(bool(on.threat) and not bool(on.autowave) and not bool(on.autobig), "chapter 2: threat sort runs free, nothing else is open")
	Civ.toggle_module(sim, "threat")
	check(not Civ.module_on(sim, "threat"), "switched off it stops")
	Civ.toggle_module(sim, "threat")
	# Chapter 9 in a replay: eight nodes; power them from the autonomy share.
	game.start_challenge(8)
	sim = game.sim
	await wait(.5)
	sim.energy_split = [1.0, 0.0, 0.0]
	check(not Civ.module_on(sim, "threat"), "chapter 9, nothing sent to autonomy: nothing runs")
	var e: float = Civ.energy(sim)
	sim.energy_split = [1.0 - 4.5 / e, 0.0, 4.5 / e]  # 4.5 energy: threat (1) + auto call (3), not auto big (8)
	on = Civ.powered(sim)
	check(bool(on.threat) and bool(on.autowave) and not bool(on.autobig), "4.5 autonomy powers threat sort and auto call, not auto big (needs 8)")
	Civ.toggle_module(sim, "threat")
	sim.energy_split = [1.0 - 9.0 / e, 0.0, 9.0 / e]
	on = Civ.powered(sim)
	check(not bool(on.threat) and bool(on.autowave) and not bool(on.autobig), "with threat sort off its energy is not spent: 9 powers auto call, auto big needs 8 more after it")
	sim.energy_split = [1.0 - 11.5 / e, 0.0, 11.5 / e]
	check(Civ.module_on(sim, "autobig"), "11.5 powers auto call and auto big")
	Civ.toggle_module(sim, "threat")
	# Threat sort aims at an elite over a closer plain threat.
	sim.energy_split = [0.0, 0.0, 1.0]
	sim.enemies.clear()
	sim.spawn_enemy(1)
	sim.spawn_enemy(1)
	var plain: Dictionary = sim.enemies[0]
	var elite: Dictionary = sim.enemies[1]
	plain.lifetime = 10.0
	plain.age = 6.0
	elite.lifetime = 10.0
	elite.age = 2.0
	elite.elite = true
	check(int(sim.target_for_weapon().get("id", -1)) == int(elite.id), "threat sort: the elite (8 s out) before the plain one (4 s out)")
	Civ.toggle_module(sim, "threat")
	check(int(sim.target_for_weapon().get("id", -1)) == int(plain.id), "without it: the closest")
	Civ.toggle_module(sim, "threat")
	# Auto big upgrades: research in hand buys the protocol's core.
	Civ.choose(sim, "volley")
	sim.research = 50.0
	var held_before: int = sim.proto.held.size()
	game.autonomy_t = 0.0
	game.auto_modules(.1)
	var Data = preload("res://scripts/tech_tree_data.gd")
	print("AUTONOMY bought: ", sim.proto.held.slice(held_before), " research left ", sim.research)
	check(sim.proto.held.size() == held_before + 1 and sim.research < 50.0, "auto big upgrades buys one big upgrade with research")
	check(Data.owned(sim, "twin_mount") or not Data.blockers(sim, "twin_mount").is_empty(), "... the protocol's core first when it is open")
	# Self-building: spare money expands a node.
	var before: int = 0
	for key in sim.nodes:
		before += int(sim.nodes[key])
	sim.money = 1e30
	game.autonomy_t = 0.0
	game.auto_modules(.1)
	var after: int = 0
	for key in sim.nodes:
		after += int(sim.nodes[key])
	check(after == before, "self-building is shut before chapter 10")
	game.start_challenge(9)
	sim = game.sim
	await wait(.5)
	sim.energy_split = [0.0, 0.0, 1.0]
	sim.money = 1e30
	before = 0
	for key in sim.nodes:
		before += int(sim.nodes[key])
	game.autonomy_t = 0.0
	game.auto_modules(.1)
	after = 0
	for key in sim.nodes:
		after += int(sim.nodes[key])
	check(Civ.module_on(sim, "selfbuild") and after == before + 1, "chapter 10: self-building expands a node with spare money")
	# Auto call: a clear field mid-wave calls the rest in.
	sim.mode = "wave"
	sim.enemies.clear()
	sim.spawn_left = 5
	sim.called_early = false
	sim.wave_elapsed = 5.0
	game.autonomy_t = 0.0
	game.auto_modules(.1)
	check(sim.called_early, "auto call: the field clear, the rest of the wave is called")
	# The switches survive a save.
	Civ.toggle_module(sim, "autowave")
	var data: Dictionary = {"civ": Civ.save(sim)}
	sim.modules_off = []
	Civ.load_from(sim, data)
	check("autowave" in sim.modules_off, "a switched-off module stays off after loading")
	print("AUTONOMY failures=%d" % failures)
	quit()
