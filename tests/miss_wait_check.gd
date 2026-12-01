extends SceneTree
# Left alone till it goes, the core lever or a field machine keeps its charge and comes back after
# Machines.MISS_WAIT (10 s); the dock counts that wait down. Saves stay off.
const Machines = preload("res://scripts/machines.gd")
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

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await process_frame
	var sim = game.sim
	var LateGame = sim.LateGame
	sim.stage = 3
	sim.mode = "wave"
	sim.paused = false
	for id in ["rig_on_lever", "rig_on_cord"]:
		if not id in sim.proto.held:
			sim.proto.held.append(id)
	sim.proto.cache.clear()
	# The lever: up, then left alone through its window.
	sim.overload_charge = 1.0
	sim.overload_cd = 0.0
	sim.overload_t = 0.0
	check(LateGame.overload_ready(sim), "the lever is up")
	LateGame.tick_lever(sim, LateGame.LEVER_WINDOW + .1)
	check(not LateGame.overload_ready(sim) and float(sim.overload_charge) >= 1.0 and absf(float(sim.overload_cd) - Machines.MISS_WAIT) < .01, "missed, the lever goes, still charged, for 10 s")
	var st: Dictionary = game.dock.state({"kind": "overload", "id": "overload"})
	check(float(st.k) < .05 and str(st.line).contains("10"), "the dock counts the 10 s down from empty (%s)" % st.line)
	LateGame.update(sim, 9.0)
	check(not LateGame.overload_ready(sim), "still away at 9 s")
	LateGame.update(sim, 1.2)
	check(LateGame.overload_ready(sim), "and back after 10 s")
	# The flywheel: up, then missed (the lever spent so it leaves room).
	sim.overload_charge = 0.0
	sim.overload_cd = 30.0
	sim.machine_cd["cord"] = 0.0
	sim.machine_charge["cord"] = 1.0
	sim.machine_used["cord"] = 1
	Machines.update(sim, .02)
	check("cord" in sim.machine_up, "the flywheel is up")
	Machines.missed(sim, "cord")
	check(not "cord" in sim.machine_up and float(sim.machine_charge["cord"]) >= 1.0 and absf(float(sim.machine_cd["cord"]) - Machines.MISS_WAIT) < .01, "missed, it goes, still charged, for 10 s")
	st = game.dock.rig_state("cord")
	check(float(st.k) < .05, "the dock bar starts the 10 s from empty")
	Machines.update(sim, 9.0)
	check(not "cord" in sim.machine_up, "still away at 9 s")
	Machines.update(sim, 1.2)
	Machines.update(sim, .02)
	check("cord" in sim.machine_up, "and up again after 10 s")
	print("MISS_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
