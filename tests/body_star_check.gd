extends SceneTree
# Celestial stars and the circuit's celestial row (TODO 348): stars raise one body's damage and
# cost more each time, stop at three, survive a save; the row's chips speed, widen and salvo.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/body_star_check.gd -- [shot.png]
const Data = preload("res://scripts/tech_tree_data.gd")
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("STAR_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	root.add_child(game)
	await frames(3)
	game.start_challenge(2)
	await frames(10)
	var sim = game.sim
	sim.money = 1e30
	var s: int = sim.stage
	check(Data.blockers(sim, "body_power").has("no_body") or sim.total_bodies() > 0, "the celestial row waits for a body")
	var slot: int = -1
	for k in range(sim.BODIES[s].size()):
		if not sim.body_converted_at(s, k):
			slot = k
			break
	check(slot >= 0 and sim.convert_body(slot), "a body converts")
	var base: float = sim.body_weapon_stats(s, slot).damage
	var c0: float = sim.star_cost(s, slot)
	check(sim.raise_star(s, slot), "first star")
	var c1: float = sim.star_cost(s, slot)
	check(c1 > c0, "the next star costs more")
	check(is_equal_approx(sim.body_weapon_stats(s, slot).damage, base * sim.STAR_GAIN), "star 1 multiplies that body's damage")
	var interval1: float = sim.body_weapon_stats(s, slot).interval
	sim.raise_star(s, slot)
	check(is_equal_approx(sim.body_weapon_stats(s, slot).interval, interval1 / sim.STAR_RATE), "star 2 makes it fire faster")
	check(is_equal_approx(sim.body_weapon_stats(s, slot).damage, base * sim.STAR_GAIN), "star 2 leaves the damage")
	var cover2: int = sim.body_weapon_stats(s, slot).coverage
	sim.raise_star(s, slot)
	check(is_equal_approx(sim.body_weapon_stats(s, slot).damage, base * sim.STAR_GAIN * sim.STAR_GAIN), "star 3 multiplies the damage again")
	check(sim.body_weapon_stats(s, slot).coverage == cover2 * 2, "star 3 doubles what each attack reaches")
	check(sim.star_of(s, slot) == 3 and not sim.raise_star(s, slot), "three stars and no more")
	var data: Dictionary = sim.snapshot()
	sim.body_stars.clear()
	sim.restore(data)
	check(sim.star_of(s, slot) == 3, "stars survive a save")
	# The circuit row.
	var period0: float = sim.body_period()
	var cover0: int = sim.body_coverage()
	for id in ["body_power", "body_rate", "body_reach"]:
		check(Data.buy(sim, id), "buys " + id)
	check(sim.body_period() < period0, "cadence chip shortens the period")
	check(sim.proto.mult("body") > 1.4, "power chip raises celestial damage")
	check(not Data.buy(sim, "body_salvo"), "the salvo waits for the chips before it")
	for id in ["body_power2", "body_rate2", "body_reach2", "body_salvo"]:
		Data.buy(sim, id)
	check(Data.owned(sim, "body_salvo"), "the salvo chip goes in last")
	# The salvo: every body fires together now and then.
	var fired := [0]
	sim.body_fired.connect(func(_a, _b, _c, _d, _e): fired[0] += 1)
	sim.automation = true
	for i in range(int(sim.SALVO_EVERY * 60.0) + 30):
		sim.advance(1.0 / 60.0)
	check(fired[0] > 0, "bodies keep firing with the row bought")
	print("STAR cover ", cover0, "->", sim.body_coverage(), " period ", period0, "->", sim.body_period())
	# The card on a converted body shows its stars.
	game.open_body_details(s, slot)
	await frames(5)
	check(is_instance_valid(game.body_card_star) and game.body_card_star.disabled and game.body_card_stars.text.begins_with("★★★"), "the card shows three stars, full")
	game.close_body_card()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		sim.paused = true
		await frames(30)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		var at: Vector2 = game.cockpit.glass_unmap(game.field.get_global_transform_with_canvas() * sim.body_position(s, slot))
		var r := Rect2i(Vector2i(at) - Vector2i(110, 110), Vector2i(220, 220)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		img.save_png(args[0])
		print("STAR body at ", at)
	print("STAR checks=", checks, " failures=", failures)
	quit()
