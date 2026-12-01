extends SceneTree
# Auto operation (TODO 379): left alone, each machine goes off by itself at AUTO_POWER when its window
# runs out (setting 1); with the setting off it is missed as before (0); at 2 a ready ultimate goes
# off by itself too, at the same share. Saves stay off. Usage: (no args)
const Machines = preload("res://scripts/machines.gd")
var game: Control
var rigs: Node2D
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("AUTO ", "ok " if ok else "FAIL ", what)

func frames(sim: RefCounted, count: int) -> void:
	for i in range(count):
		sim.health = 100.0
		sim.special_clock = 999.0
		sim.skill_clock = 99.0
		await process_frame

func setup(stage: int) -> RefCounted:
	var sim = game.sim
	sim.clear_battle()
	sim.stage = stage
	sim.wave = 4
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= stage
	sim.levels.damage = 40
	sim.mode = "wave"
	sim.spawn_left = 100000
	game.close_modal()
	game.field.reset_growth()
	sim.special_clock = 999.0
	var Data = preload("res://scripts/tech_tree_data.gd")
	for id in sim.proto.held.duplicate():
		if str(id).begins_with("rig_"):
			sim.proto.held.erase(id)
	for key in Data.RIG_STAGE:
		if stage >= int(Data.RIG_STAGE[key]):
			sim.proto.held.append("rig_on_" + str(key))
	sim.proto.cache.clear()
	sim.neutrino_clock = 9999.0
	sim.neutrino_up = false
	sim.overload_charge = 0.0
	sim.overload_cd = 30.0
	sim.machine_cd = {}
	sim.machine_used = {}
	sim.machine_charge = {"cord": 0.0, "hammer": 0.0, "knife": 0.0, "cover": 0.0}
	for type in Machines.TYPES:
		sim.machine_cd[type] = 999.0
	await frames(sim, 2)
	return sim

func run_out(sim: RefCounted, type: String) -> Dictionary:
	# Bring it up, then let its window run out with no hand on it.
	sim.machine_cd[type] = 0.0
	sim.machine_charge[type] = 1.0
	await frames(sim, 26)
	var u: Dictionary = rigs.entry_of(type)
	if u.is_empty():
		return u
	u.left = .05
	await frames(sim, 6)
	return u

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(6)
	rigs = game.rigs
	for i in 120: await process_frame
	var sim: RefCounted

	# Setting 1 (the default): each goes off by itself.
	check(game.auto_ops == 1, "machines go off on their own by default")
	sim = await setup(6)
	await run_out(sim, "cord")
	check(absf(float(sim.fly_t) - Machines.FLY_TIME * sim.AUTO_POWER) < .3, "the cord spins up by itself at the auto share (%.1f s)" % float(sim.fly_t))
	check(int(sim.machine_used.get("cord", 0)) == 1, "and counts as worked")
	sim = await setup(6)
	await run_out(sim, "hammer")
	check(float(sim.quake_t) > 0.0 and float(sim.quake_t) <= Machines.stun_for(sim, .5) * sim.AUTO_POWER + .05, "the hammer drops by itself, a shorter shock (%.2f s)" % float(sim.quake_t))
	sim = await setup(6)
	var before: int = sim.kills
	await run_out(sim, "knife")
	check(int(sim.machine_used.get("knife", 0)) == 1, "the knife comes down by itself")
	check(is_equal_approx(Machines.slash_half(sim), Machines.SLASH_HALF * (1.0 + Machines.power(sim, "knife"))), "and the power is back to full after it")
	# The lever throws itself.
	sim = await setup(6)
	sim.overload_cd = 0.0
	sim.overload_charge = 1.0
	await frames(sim, 30)
	sim.lever_wait = sim.LateGame.LEVER_WINDOW - .02
	await frames(sim, 4)
	check(float(sim.overload_t) > 0.0 and float(sim.overload_t) <= sim.LateGame.overload_time(sim) * sim.AUTO_POWER + .05, "the lever throws itself at the auto share (%.2f s)" % float(sim.overload_t))
	# The neutrino code types itself.
	sim = await setup(6)
	sim.neutrino_up = true
	await frames(sim, 20)
	check(game.lever.code_open(), "the neutrino code comes up")
	game.lever.code_idle = game.lever.CODE_IDLE - .02
	await frames(sim, 4)
	check(not game.lever.code_open() and not bool(sim.neutrino_up), "left alone it goes off by itself")

	# Setting 0: missed, as before.
	game.auto_ops = 0
	sim = await setup(6)
	await run_out(sim, "hammer")
	check(float(sim.quake_t) <= 0.0 and float(sim.machine_cd.get("hammer", 0.0)) > 0.0 and float(sim.machine_charge.get("hammer", 0.0)) >= 1.0, "with it off a machine left alone is missed and keeps its charge")
	sim = await setup(6)
	sim.overload_cd = 0.0
	sim.overload_charge = 1.0
	await frames(sim, 30)
	sim.lever_wait = sim.LateGame.LEVER_WINDOW - .02
	await frames(sim, 4)
	check(float(sim.overload_t) <= 0.0, "and the lever is missed")

	# Setting 2: a ready ultimate goes off by itself after its wait, at the auto share.
	game.auto_ops = 2
	sim = await setup(6)
	await frames(sim, 60)
	sim.ult_charge = 1.0
	await frames(sim, 30)
	check(sim.ult.is_empty(), "the ultimate waits a while first")
	game.ult_idle = sim.AUTO_ULT_WAIT - .02
	await frames(sim, 3)
	check(not sim.ult.is_empty() and is_equal_approx(float(sim.ult.get("power", 1.0)), sim.AUTO_POWER), "then goes off by itself at the auto share")
	game.auto_ops = 1
	print("AUTO failures=", failures)
	quit()
