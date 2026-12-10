extends SceneTree
# TODO 463-②: the carry-over on screen — the way in at a run's first chart, the growth page (perks
# above, the codex of locks below), a perk bought, and the result screen banking points and new
# unlocks (mid-arrival and settled). Windowed (--position 5000,5000); the profile is in memory
# only (never the player's), the campaign save is never touched, no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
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
	print("RUN463S ", "ok " if ok else "FAIL ", what)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	RunProfile.use_memory({"points": 85, "perks": {"cash": 1, "core": 2}, "unlocked": ["w2", "m_capacitor", "b1:2", "m_devour"]})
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
	game.seed_value = 41
	game.new_run()
	await wait(1.6)
	check(game.run.money == D.START_MONEY + 1 and is_equal_approx(game.run.core_max, D.CORE_MAX + 20.0), "the perks held act on the run (+1 point, core +20)")
	check(not 9 in game.run.weapon_cards().map(func(c): return int(c.idx)) and 2 in game.run.weapon_cards().map(func(c): return int(c.idx)), "locked guns out of the pool, opened ones in")
	await shot("g01_map_entry")
	game.open_growth()
	await wait(1.4)
	await shot("g02_growth")
	for c in game.layers["growth"].find_children("*", "", true, false):
		if c is RunCard and str(c.card.get("type", "")) == "weapon" and int(c.card.get("idx", -1)) == 6:
			RunCard.test_mouse = c.get_global_transform_with_canvas() * (c.size * .5)
	await wait(.8)
	await shot("g03_growth_hover_locked")
	RunCard.test_mouse = Vector2.INF
	var pts0: int = int(RunProfile.data.points)
	game.buy_perk("refresh", null)
	await wait(.6)
	check(RunProfile.perk("refresh") == 1 and int(RunProfile.data.points) == pts0 - 30, "a perk bought on the page")
	await shot("g04_growth_bought")
	game.close_growth()
	await wait(.8)
	check(game.phase == "map" and game.run.free_refresh == 1, "back to the chart: the run started again with the new perk")
	# The end of a run: points counted in, two new unlocks arriving in gold.
	var r = game.run
	r.stats.fights = 9
	r.stats.bosses = 1
	r.round_index = 1
	r.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 3}, {"idx": 4, "level": 2}]
	r.modules = ["warhead", "focus", "full"]
	r.stats.best_by = {1: 260.0}
	r.stats.sold = 1
	r.stats.peak_money = 31
	r.stats.damage = {0: 4000.0, 1: 6000.0, 4: 2500.0}
	r.over = true
	game.set_phase("result")
	await wait(1.9)
	await shot("g05_result_arriving")
	await wait(2.2)
	await shot("g06_result_settled")
	check(not game.last_bank.is_empty() and "w6" in game.last_bank.unlocks and int(game.last_bank.points) == r.meta_points(), "the result banked its points and the rod's 260 opened the breaker")
	print("RUN463S fails=%d" % fails)
	quit()
