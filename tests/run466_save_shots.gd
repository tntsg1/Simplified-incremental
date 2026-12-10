extends SceneTree
# TODO 466 on screen: the expedition's own keeping of a run. The file's text is in memory only
# (RunSave.use_memory): the player's save is never read or written. Checks: each stop is kept as the
# run reaches it, leaving in a fight goes back to before it, a finished run is cleared, the entry
# offers "继续远征" and asks twice before "新远征" writes over it, Esc has "保存并退出". Windowed
# (--position 5000,5000); no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var out: String = ""
var fails: int = 0
var left: Array = []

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

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RUN466S ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func kept() -> Dictionary:
	return RunSave.parse(RunSave.read_text())

func key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	RunSave.use_memory()
	RunProfile.use_memory({"points": 20})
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
	# (the host closes the expedition on exit_requested: here it is only counted, the run stays up)
	for link in game.exit_requested.get_connections():
		game.exit_requested.disconnect(link.callable)
	game.exit_requested.connect(func(): left.append(game.phase))
	game.seed_value = 55
	game.new_run()
	await wait(1.0)
	# (TODO 469) The opening chart is no stop to resume: nothing is kept until the first fight is won.
	var got: Dictionary = {}
	check(not RunSave.exists() and not game.save_hold, "the opening chart is not kept: no file as the run begins")
	# A fight chosen and fought: the file stays at the chart, before it.
	var r = game.run
	var money0: int = r.money
	game.chart.choose_slot(0)
	await wait(2.5)
	check(game.phase in ["fight", "launch"] or game.phase == "map", "(a fight begins: %s)" % game.phase)
	await until_phase(game, "fight", 4.0)
	await wait(1.5)
	check(game.phase == "fight" and not RunSave.exists(), "in the first fight there is still no file")
	# Esc in the fight: the menu offers 保存并退出 (back to before this fight).
	key(KEY_ESCAPE)
	await wait(.6)
	check(game.phase == "pause", "Esc: the pause menu")
	await shot("s01_pause_in_fight")
	game.save_and_leave()
	check(left.size() == 1 and not RunSave.exists(), "leaving in the first fight: out, nothing kept (the next sitting begins a new run, no entry)")
	key(KEY_ESCAPE)
	await wait(.3)
	# Won: cash-out, then the stop — kept as the stop.
	game.sim.end_fight(true)   # (the fight won: fight_over → the cash-out)
	await wait(.8)
	r = game.run
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	check(await until_phase(game, "shop", 4.0), "after the fight: the supply stop")
	await wait(1.0)
	got = kept()
	check(got.place == "shop" and int(got.run.step) == 1 and int(got.run.money) == r.money, "the stop is kept as it is reached (step %d, ✦%d)" % [int(got.run.step), int(got.run.money)])
	# A purchase at the stop is kept too.
	r.money += 20
	var sold: int = -1
	for i in r.shop.size():
		if not bool(r.shop[i].sold) and not r.shop[i].card.is_empty() and r.price_now(r.shop[i].card) <= r.money and not r.needs_slot(r.shop[i].card):
			sold = i
			break
	var shop_node = null
	for c in game.layers["shop"].get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_shop.gd"):
			shop_node = c
	if sold >= 0 and shop_node != null:
		r.buy(sold)
		game.sim.sync_loadout()
		shop_node.rebuild()
		await wait(.5)
		got = kept()
		check(int(got.run.money) == r.money and got.run.weapons.size() == r.weapons.size() and got.run.modules.size() == r.modules.size(), "a purchase at the stop is kept (✦%d)" % r.money)
	# Save and leave at the stop, then come back through the entry.
	key(KEY_ESCAPE)
	await wait(.5)
	await shot("s02_pause_at_stop")
	var want_money: int = r.money
	var want_hp: float = r.hp
	game.save_and_leave()
	check(left.size() == 2 and kept().place == "shop" and int(kept().run.money) == want_money, "保存并退出 at the stop: kept as it stands")
	# The entry: a kept run is offered, and nothing is written over it.
	main.close_expedition()
	await wait(.6)
	main.open_expedition()
	await wait(1.2)
	var g2 = main.expedition.get_child(0)
	check(g2.phase == "entry" and g2.save_hold and kept().place == "shop", "opened again: the entry, the kept run untouched behind it")
	await shot("s03_entry_continue")
	# New run asks twice.
	g2.entry.skip()   # (TODO 502: the entry's opening, skipped)
	var new_btn = g2.layers["entry"].find_child("new", true, false)   # (TODO 502: the buttons are in the entry's card)
	if new_btn != null:
		new_btn.pressed.emit()
		await wait(.5)
		check(g2.phase == "entry" and g2.entry_sure and kept().place == "shop", "新远征 once: it asks again, the kept run still there")
		await shot("s04_entry_confirm")
	# Continue.
	g2.entry_sure = false
	g2.resume_run(g2.entry_kept)
	await wait(1.5)
	var r2 = g2.run
	check(g2.phase == "shop" and r2.money == want_money and is_equal_approx(r2.hp, want_hp) and r2.round_index == 0 and r2.step == 1, "继续远征: the supply stop, the same points and core")
	await shot("s05_resumed_shop")
	# Ending a run clears the file and banks once.
	r2.over = true
	r2.won = false
	r2.stats.fights = 3
	g2.set_phase("result")
	await wait(.8)
	check(not RunSave.exists(), "the run's end clears the file")
	var pts: int = int(RunProfile.data.points)
	main.close_expedition()
	await wait(.5)
	main.open_expedition()
	await wait(1.0)
	var g3 = main.expedition.get_child(0)
	check(g3.phase == "map" and int(RunProfile.data.points) == pts and not RunSave.exists() and not g3.save_hold, "opened again: no entry (nothing to continue), the new run's opening chart not kept, no points twice")
	print("RUN466S fails=%d" % fails)
	quit()
