extends SceneTree
# TODO 505: a full sky, measured. The last scale, pressed to 3, a volley build (the fire rate past the floor), the
# field at its 80; frame times taken for some seconds of the fight as it really draws (windowed, off screen).
# Prints the average, the 99th percentile and the slowest frame, and how full the field was.
# Windowed (--position 5000,5000); memory only; the pointer is never moved. Args: [seconds] [speed]
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seconds: float = float(args[0]) if args.size() > 0 else 12.0
	var speed: int = int(args[1]) if args.size() > 1 else 1
	var mode: String = args[2] if args.size() > 2 else "volley"   # "full": weak guns, the field stays at its 80
	RunSave.use_memory()
	RunProfile.use_memory({"points": 0})
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.0)
	main.show_title()
	await wait(.5)
	main.open_expedition()
	await wait(1.2)
	var game = main.expedition.get_child(0)
	game.seed_value = 505
	game.new_run()
	await wait(.3)
	var r = game.run
	r.round_index = 9
	r.rule_rolled_for = 9
	r.open_round()
	r.weapons = [{"idx": 0, "level": 5}, {"idx": 1, "level": 5}, {"idx": 4, "level": 5}]
	r.modules = ["profit", "overclock", "warhead", "echo", "full"]   # (fast: volleys past the floor, echoes)
	preload("res://scripts/run/run_modules.gd").state(r, "profit").grow = float(OS.get_environment("PROFIT") if OS.get_environment("PROFIT") != "" else "30")   # (the furnace well fed: every gun past the floor)
	if mode == "full" or mode == "city":
		r.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 1}, {"idx": 4, "level": 1}]
		r.modules = []
	if mode == "city":
		# (in the city every threat is one on its own: the field's 80 is reached; elsewhere they come in groups)
		r.round_index = 0
		r.rule_rolled_for = 0
		r.open_round()
	r.stats.fights = 1
	r.core_max = 1.0e6   # (the core holds: the measure is the full field, not the fight's end)
	r.hp = 1.0e6
	game.sim.sync_loadout()
	r.stake_next = "all"   # (TODO 517: the stake that weighs most)
	game.speed = speed
	r.choose(int(r.choices()[r.choices().size() - 1]))
	if is_instance_valid(game.chart):
		game.chart.queue_free()
		game.chart = null
	game.play_node()
	# a sky kept full: far more to come than the field holds, coming fast (the field's cap of 80 holds them back)
	game.sim.wave_total = 600
	game.sim.spawn_left = 600
	await wait(3.0)
	var times: Array = []
	var peak_alive: int = 0
	var peak_fx: int = 0
	var volley_shots: int = 0
	var proc_sum: float = 0.0
	var proc_max: float = 0.0
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	while float(Time.get_ticks_usec() - t0) / 1e6 < seconds and game.phase == "fight":
		await process_frame
		var now: int = Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		peak_alive = maxi(peak_alive, game.sim.living_count())
		peak_fx = maxi(peak_fx, game.sim.effects.size())
		var pr: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		proc_sum += pr
		proc_max = maxf(proc_max, pr)
	volley_shots = int(game.sim.volley_log.get("logical", 0))
	times.sort()
	var n: int = times.size()
	var avg: float = 0.0
	for x in times:
		avg += float(x)
	avg /= maxf(1.0, n)
	print("PERF_PROCESS avg=%.2fms max=%.2fms (scripts: the fight's steps, the HUD, the effects)" % [proc_sum / maxf(1.0, times.size()), proc_max])
	print("PERF " + mode + " frames=%d avg=%.2fms p99=%.2fms max=%.2fms fps_avg=%.0f peak_alive=%d peak_effects=%d volley_logical=%d speed=%d stake=%s" % [n, avg, float(times[int(n * .99)]) if n > 0 else 0.0, float(times[n - 1]) if n > 0 else 0.0, 1000.0 / maxf(.001, avg), peak_alive, peak_fx, volley_shots, speed, str(r.stake)])
	quit()

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame
