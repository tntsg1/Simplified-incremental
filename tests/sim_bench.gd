extends SceneTree
# Simulation cost alone: a late crush wave with every chip lit, stepped by hand at 60 Hz with
# the real signal listeners attached (headless: no drawing). Prints microseconds per step.
# Saves stay off. Usage: -- <stage> <wave> <steps>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var stage: int = int(args[0]) if args.size() > 0 else 9
	var wave: int = int(args[1]) if args.size() > 1 else 9
	var steps: int = int(args[2]) if args.size() > 2 else 1200
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	game.audio.set_enabled(false)
	var sim = game.sim
	sim.rng.seed = int(args[3]) if args.size() > 3 else 20261028
	sim.stage = stage
	sim.wave = wave
	sim.automation = true
	for i in range(stage + 1):
		sim.owned[i] = true
		sim.bodies[i] = (1 << sim.BODIES[i].size()) - 1
	sim.levels.damage = 10 + stage * 22
	sim.levels.reload = 10 + stage * 13
	sim.levels.crit = 5 + stage * 3
	sim.levels.area = stage * 5
	sim.levels.pierce = maxi(0, stage - 2) * 4
	sim.levels.targets = maxi(0, stage - 3) * 3
	sim.levels.turrets = mini(48, 6 + stage * 5)
	sim.money = 1e30
	var Data = preload("res://scripts/tech_tree_data.gd")
	for row in Data.ROWS:
		for pair in row.chips:
			Data.buy(sim, str(pair[0]))
	for bridge in Data.BRIDGES:
		Data.buy(sim, str(bridge.id))
	sim.start_wave()
	game.close_modal()

	sim.paused = false
	# Warm up so the field fills, then time.
	for i in range(240):
		sim.health = 100.0
		sim.advance(1.0 / 60.0)
	if OS.get_environment("SG_NOSIG") != "":
		# Measurement: cut the sim's signals to the listed listeners (field, audio, dock, main).
		var cut: PackedStringArray = OS.get_environment("SG_NOSIG").split(",")
		var owners := {"field": game.field, "audio": game.audio, "dock": game.dock, "main": game}
		var n_cut: int = 0
		for sig in sim.get_signal_list():
			for c in sim.get_signal_connection_list(sig.name):
				for key in cut:
					if owners.has(key) and c.callable.get_object() == owners[key]:
						sim.disconnect(sig.name, c.callable)
						n_cut += 1
		print("CUT ", n_cut)
	if OS.get_environment("SG_PROFILE") == "1":
		sim.profiling = true
	sim.sim_profile.clear()
	var counts := {"retarget": 0}
	sim.retargeted.connect(func(_a, _b): counts.retarget += 1)
	var total: int = 0
	var enemies: int = 0
	var restarts: int = 0
	for i in range(steps):
		sim.health = 100.0
		if sim.mode not in ["wave", "boss"]:
			sim.mode = "wave"
			sim.start_wave()
			restarts += 1
		var t0: int = Time.get_ticks_usec()
		sim.advance(1.0 / 60.0)
		total += Time.get_ticks_usec() - t0
		enemies += sim.enemies.size()
		if i % 60 == 0:
			await process_frame
	var dealt: float = 0.0
	for v in sim.weapon_damage:
		dealt += float(v)
	print("SIM_BENCH stage=%d wave=%d steps=%d us_per_step=%.0f enemies=%.0f kills=%d mode=%s wave_now=%d dealt=%s waves_started=%d" % [stage, wave, steps, float(total) / steps, float(enemies) / steps, sim.kills, sim.mode, sim.wave, String.num_scientific(dealt), restarts])
	var sp: Array = []
	for k in sim.sim_profile:
		sp.append("%s=%.0f" % [k, float(sim.sim_profile[k]) / steps])
	print("SIM_PARTS us/step: ", " ".join(sp))
	print("SIM_COUNTS retargets/step=%.2f shots=%d" % [float(counts.retarget) / steps, sim.shots.size()])
	quit()
