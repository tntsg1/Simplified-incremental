extends SceneTree
# TODO 399 step 6: body specialisation. Shut before chapter 3 and below one star; a role costs
# research; sweep doubles reach for a little damage, pierce is ×1.5 damage, support speeds the bodies
# beside it in its chapter; changing costs again; the roles survive a save; the body card shows
# three role buttons. Windowed (--position 5000,5000). Args: <out dir>
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("ROLE ", "ok " if ok else "FAIL ", what)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(1)
	var sim = game.sim
	await wait(.4)
	sim.bodies[1] = sim.bodies[1] | 3
	sim.body_stars["1:0"] = 1
	sim.research = 20.0
	check(not Civ.set_role(sim, 1, 0, "pierce"), "chapter 2: no specialisation yet")
	game.start_challenge(2)
	sim = game.sim
	await wait(.4)
	sim.bodies[2] = sim.bodies[2] | 7
	sim.body_stars["2:1"] = 1
	sim.research = 20.0
	check(not Civ.set_role(sim, 2, 0, "pierce"), "chapter 3, a body with no star: no specialisation")
	var dmg: float = sim.star_scale(2, 1)
	var cover: int = sim.star_cover(2, 1)
	check(Civ.set_role(sim, 2, 1, "pierce") and absf(sim.research - 18.0) < .001, "one star: pierce taken for 2 research")
	check(absf(sim.star_scale(2, 1) - dmg * 1.5) < .0001, "pierce: ×1.5 damage")
	check(Civ.set_role(sim, 2, 1, "clear") and absf(sim.research - 16.0) < .001, "changing to sweep costs 2 again")
	check(sim.star_cover(2, 1) == cover * 2 and absf(sim.star_scale(2, 1) - dmg * .85) < .0001, "sweep: twice the reach, ×0.85 damage")
	var r0: float = sim.star_rate(2, 0)
	var r2: float = sim.star_rate(2, 2)
	check(Civ.set_role(sim, 2, 1, "support"), "support taken")
	check(absf(sim.star_rate(2, 0) - r0 * 1.25) < .0001 and absf(sim.star_rate(2, 2) - r2 * 1.25) < .0001, "support: the bodies on either side fire 25% faster")
	check(absf(sim.star_scale(2, 1) - dmg) < .0001, "support itself keeps its damage")
	sim.research = 1.0
	check(not Civ.set_role(sim, 2, 1, "pierce"), "short of research: no change")
	var data: Dictionary = {"civ": Civ.save(sim)}
	sim.body_roles = {}
	Civ.load_from(sim, data)
	check(Civ.role_of(sim, 2, 1) == "support", "the role survives a save")
	# The card.
	sim.research = 20.0
	game.open_body_details(2, 1)
	await wait(.4)
	check(game.body_card_roles.size() == 3 and game.body_card_roles[2].text.begins_with("●"), "the body card shows the three roles, support marked")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/role_card.png")
	game.body_card_roles[1].pressed.emit()
	await wait(.2)
	check(Civ.role_of(sim, 2, 1) == "pierce" and game.body_card_roles[1].text.begins_with("●"), "pressing pierce on the card takes it")
	game.close_body_card()
	game.start_challenge(2)
	check(game.sim.body_roles.is_empty(), "a fresh replay starts with no roles")
	print("ROLE failures=%d" % failures)
	quit()
