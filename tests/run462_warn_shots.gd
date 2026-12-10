extends SceneTree
# TODO 462: the heavy-armour line on a gun's hover at the supply stop, and breaking up a gun on
# offer. Windowed (--position 5000,5000); the save is never touched; the pointer is a test pointer
# (RunCard.test_mouse), never moved. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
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
	print("RUN462 ", "ok " if ok else "FAIL ", what)

func cards(n: Node, acc: Array) -> Array:
	for c in n.get_children():
		if c is RunCard:
			acc.append(c)
		cards(c, acc)
	return acc

func find_card(game, pred: Callable):
	for c in cards(game.layers["shop"], []):
		if pred.call(c):
			return c
	return null

func hover(c) -> void:
	RunCard.test_mouse = c.get_global_transform_with_canvas() * (c.size * .5)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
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
	game.seed_value = 21
	game.new_run()
	var r = game.run
	r.rule = "armor"
	r.weapons = [{"idx": 0, "level": 1}, {"idx": 1, "level": 1}]
	while r.weapons.size() < r.weapon_slots():
		r.weapons.append({"idx": 3, "level": 1})
	r.modules = ["overclock", "aftershock"]
	r.money = 12
	r.roll_shop()
	r.shop[0] = {"slot": 0, "card": {"type": "weapon", "idx": 4}, "locked": false, "sold": false}
	game.sim.sync_loadout()
	game.set_phase("shop")
	await wait(2.2)
	var gun = find_card(game, func(c): return str(c.card.type) == "weapon" and int(c.card.idx) == 0 and c.held)
	check(gun != null, "the missile battery's chip in the strip")
	if gun == null:
		quit(1)
		return
	check(gun.popup_text().contains(RunCard.WARN), "heavy armour ahead, a bare missile: the red line")
	var rod = find_card(game, func(c): return str(c.card.type) == "weapon" and int(c.card.idx) == 1 and c.held)
	check(rod != null and not rod.popup_text().contains(RunCard.WARN), "the orbital rod (120): no line")
	hover(gun)
	await wait(1.0)
	await shot("w01_hover_short")
	# The chips moved (as a drag would leave them): the line follows at once.
	r.modules = ["overclock", "scope"]
	check(not gun.popup_text().contains(RunCard.WARN), "scope added (the boss picked): the line goes")
	r.modules = ["overclock", "aftershock"]
	r.rule = "jam"
	check(not gun.popup_text().contains(RunCard.WARN), "another rule ahead: never shown")
	r.rule = "armor"
	# The gun on offer, every slot full: picked, it shows buy and break up.
	var offer = find_card(game, func(c): return str(c.card.type) == "weapon" and int(c.card.idx) == 4 and not c.held)
	check(offer != null and offer.actions.size() == 2 and str(offer.actions[1].text).begins_with("拆解"), "a gun on offer with the slots full: 拆解 beside 购买")
	if offer != null:
		offer.selected = true
		hover(offer)
		await wait(1.0)
		await shot("w02_offer_dismantle")
		var m0: int = r.money
		offer.actions[1].cb.call()
		await wait(.8)
		check(r.money == m0 + r.sell_value({"type": "weapon", "idx": 4}) and r.dismantled, "broken up: its points")
	RunCard.test_mouse = Vector2.INF
	print("RUN462 fails=%d" % fails)
	quit()
