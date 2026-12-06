extends SceneTree
# TODO 457: the Defense Circuit strip in a fight — chips jumping and lighting as they change a shot,
# current running along the bus to the gun, each chip's merged number over its head, counting pins
# and "now" values on the faces. Windowed (--position 5000,5000); the save is never touched.
# Args: <out dir> <city|space|spam>
var out: String = ""
var mode: String = "city"

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	mode = args[1] if args.size() > 1 else "city"
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.6)
	main.open_expedition()
	await wait(.5)
	var game = main.expedition.get_child(0)
	game.seed_value = 7
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.run.modules = ["warhead", "opener", "echo", "full", "streak"]
	game.run.mod_state["streak"] = {"grow": .5, "count": 0, "sell": 0, "mark": ""}  # (two clean fights behind it)
	if mode == "space":
		game.run.round_index = 1
	game.sim.sync_loadout()
	game.set_phase("map")
	await wait(2.0)
	var until: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		if is_instance_valid(game.chart) and game.run.chosen < 0:
			game.chart.choose_slot(0)
		await wait(.2)
	var chips = game.chips
	await wait(1.0)
	if mode == "spam":
		# Far more triggers than a player could read: three chips on every gun, every frame.
		var t_end: int = Time.get_ticks_msec() + 2400
		var shots_taken: int = 0
		var next_tick: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() < t_end:
			for w in game.run.weapons:
				chips.feed("warhead", int(w.idx), "+", 10.0)
				chips.feed("opener", int(w.idx), "×", 4.0)
				chips.feed("full", int(w.idx), "×", 2.0)
			if Time.get_ticks_msec() >= next_tick:
				next_tick += 400
				chips.progress("echo")
			if Time.get_ticks_msec() > t_end - 1200 and shots_taken == 0:
				shots_taken = 1
				await shot("spam_" + str(chips.pulses.size()))
				print("SPAM pulses=%d pops=%d pend=%d" % [chips.pulses.size(), chips.pops.size(), chips.pend.size()])
			await process_frame
	else:
		for name_key in ["a", "b", "c"]:
			var until2: int = Time.get_ticks_msec() + 8000
			# A moment a player sees: a spark on the bus and at least two chips speaking.
			while Time.get_ticks_msec() < until2 and not (chips.pulses.size() >= 1 and chips.pops.size() >= 2 and chips.veil > .95):
				await process_frame
			await shot(mode + "_" + name_key)
			print("STATE pulses=%d pops=%d veil=%.2f" % [chips.pulses.size(), chips.pops.size(), chips.veil])
			await wait(.7)
	print("FIGHT hp=", game.sim.health, " kills=", game.sim.fight_kills)
	quit()
