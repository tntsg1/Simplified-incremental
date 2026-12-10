extends SceneTree
# TODO 468: the expedition played across its ten scales through the real screens, and photographed.
# For each scale in the range: its colossus fight (a screenshot, boss on the field), the cash-out,
# the classic jump to the next scale (shots of three different jumps), the free planetary gun pick
# (a shot of the three), the supply stop, the engine (the Enter key skips it), and the next scale's
# first fight. Windowed (--position 5000,5000); the save and the profile are never touched; no pointer
# moves. Args: <out dir> <first scale> <last scale>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var out: String = ""
var fails: int = 0
var LEAP_SHOTS := [2, 5, 8]      # the jumps photographed (from this scale)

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
	print("RUN468 ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	var first: int = int(args[1])
	var last: int = int(args[2])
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
	game.seed_value = 17 + first
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.run.money = 40
	if first > 0:
		game.run.round_index = first
		game.run.open_round()
		game.run.apply_card(game.run.leap_bodies()[0])
		game.sim.setup_run(game.run)
		game.sim.stage = first
		game.sim.run_cd.clear()
	game.sim.sync_loadout()
	game.set_phase("map")
	await wait(.8)
	for s in range(first, last + 1):
		# --- the colossus of this scale ---
		game.run.step = D.PATH_LAYERS.size()
		game.run.chosen = game.run.path.size() - 1
		game.play_node()
		await wait(7.0)
		var boss: Dictionary = game.sim.boss_actor()
		check(game.phase == "fight" and not boss.is_empty() and int(game.sim.stage) == s and game.scale_name() == str(D.SCALE_NAMES[s]), "scale %d (%s): the colossus is on the field (%s)" % [s, game.scale_name(), str(boss.get("kind", ""))])
		await shot("boss_%d" % s)
		if s in [0, 8]:
			# (the line-work drawing the colossus has where the shader light is off)
			game.field.reduced_effects = true
			await wait(.6)
			await shot("boss_%d_line" % s)
			game.field.reduced_effects = false
		game.on_fight_over(true, false)
		if s == D.ROUNDS - 1:
			await wait(.8)
			check(game.phase == "result" and game.run.won, "the tenth colossus down: the expedition is won")
			await wait(1.5)
			await shot("result_won")
			break
		var trail: Array = []
		await wait(.8)
		trail.append(game.phase)
		for i in 4:
			if game.phase == "cashout" and is_instance_valid(game.cashout):
				game.cashout.go_on()
			await wait(.45)
		await until_phase(game, "leap", 5.0)
		trail.append(game.phase)
		if s in LEAP_SHOTS:
			await wait(2.0)
			await shot("leap_%d_%d" % [s, s + 1])
		await wait(.3)
		game.sim.skip_leap()
		await until_phase(game, "pick", 4.0)
		trail.append(game.phase)
		check(game.pick_cards.size() >= 1 and game.pick_cards.size() <= 3, "scale %d: the jump offers %d planetary guns to pick from" % [s + 1, game.pick_cards.size()])
		await wait(.8)
		await shot("pick_%d" % (s + 1))
		var card: Dictionary = game.pick_cards[0]
		if game.run.needs_slot(card):
			# (both sockets held: the second page asks which one goes; the first goes)
			game.take_body(card)
			await wait(.5)
			await shot("replace_%d" % (s + 1))
			game.run.apply_card(card, 0)
			game.sim.sync_loadout()
			game.set_phase("shop")
		else:
			game.take_body(card)
		await wait(.6)
		trail.append(game.phase)
		game.leave_shop()
		trail.append(game.phase)
		check(trail == ["cashout", "leap", "pick", "shop", "forge"], "scale %d → %d: cash-out → jump → pick → stop → engine (%s)" % [s, s + 1, " → ".join(trail)])
		await wait(4.0)
		key(KEY_ENTER)
		await wait(.3)
		var landed: bool = await until_phase(game, "fight", 8.0)
		check(landed and int(game.sim.stage) == s + 1 and game.run.round_index == s + 1 and not game.sim.gate_wait, "the warp lands in %s's first fight" % str(D.SCALE_NAMES[s + 1]))
		await wait(1.0)
	print("RUN468 fails=%d" % fails)
	quit()
