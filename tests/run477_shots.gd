extends SceneTree
# TODO 477: the stop's answering card, photographed — on a scale's own stop, and at the stop between two
# scales (where it answers the next one's rule, written there). Windowed (--position 5000,5000); the
# save and the profile are never touched; no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var out: String = ""
var fails: int = 0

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
	print("RUN477S ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	RunSave.use_memory()
	RunProfile.use_memory({})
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
	game.seed_value = 23
	game.new_run()
	game.run.rule = "armor"
	game.run.rule_rolled_for = 0
	game.run.weapons = [{"idx": 0, "level": 2}, {"idx": 4, "level": 1}]
	game.run.money = 20
	game.sim.sync_loadout()
	await wait(.8)
	game.run.choose(int(game.run.choices()[0]))
	game.on_fight_over(true, false)
	await wait(.8)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	check(await until_phase(game, "shop", 5.0), "the first stop")
	var r = game.run
	check(r.shop.filter(func(x): return str(x.card.get("counter", "")) == "armor").size() == 1, "one card on the shelf answers heavy armour")
	await wait(2.0)
	await shot("a_stop_with_answer")
	# the stop between two scales: the colossus down, the next rule drawn
	game.leave_shop()
	await wait(.8)
	game.run.step = D.PATH_LAYERS.size()
	game.run.chosen = game.run.path.size() - 1
	game.on_fight_over(true, false)
	await wait(.8)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	await until_phase(game, "leap", 5.0)
	await wait(.3)
	game.sim.skip_leap()
	await until_phase(game, "pick", 4.0)
	game.take_body(game.pick_cards[0])
	await wait(1.6)
	check(game.phase == "shop" and game.run.round_over() and game.run.rule_rolled_for == 1, "the stop before the next scale: its rule is already drawn (%s)" % game.run.rule)
	var answered: Array = game.run.shop.filter(func(x): return str(x.card.get("counter", "")) == game.run.rule)
	check(answered.size() == 1, "and the shelf answers it")
	await shot("b_stop_between_scales")
	print("RUN477S fails=%d" % fails)
	quit()
