extends SceneTree
# TODO 474: the supply stop's chance, photographed. The shelf with its packs and the market's word,
# a pack torn open (three frames) and its cards, the one lock on a pack and on a card, and a gambling
# chip's card with its expected worth, its floor's pins on the strip. Windowed (--position 5000,5000);
# the save and the profile are never touched; no pointer moves. Args: <out dir>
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
	print("RUN474S ", "ok " if ok else "FAIL ", what)

func until_phase(game, p: String, limit: float) -> bool:
	var t_end: int = Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < t_end and game.phase != p:
		await process_frame
	return game.phase == p

func shop_node(game):
	for c in game.layers["shop"].get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_shop.gd"):
			return c
	return null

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
	game.seed_value = 19
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 2}, {"idx": 4, "level": 1}]
	game.run.modules = ["warhead", "gambler", "dice"]
	game.run.mod_state["gambler"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": 4}
	game.run.mod_state["dice"] = {"grow": 0.0, "count": 0, "sell": 0, "mark": "", "miss": 13}
	game.sim.sync_loadout()
	await wait(.8)
	game.run.choose(int(game.run.choices()[0]))
	game.on_fight_over(true, false)
	await wait(.8)
	for i in 4:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await wait(.45)
	check(await until_phase(game, "shop", 5.0), "the supply stop")
	var r = game.run
	# a market word and a pack of each kind on the shelf (the stop's own roll is random)
	r.money = 30
	r.free_pack_used = true   # (TODO 478: the run's first pack is free; here the pack is paid for)
	r.packs = [{"id": "weapon", "sold": false, "locked": false}, {"id": "rare", "sold": false, "locked": false}]
	r.market = {"kind": "deal", "slot": 1, "name": r.card_name(r.shop[1].card), "used": false}
	for s in r.shop:
		s.card.erase("deal")
	r.shop[1].card["deal"] = true
	var sn = shop_node(game)
	sn.rebuild()
	await wait(2.2)
	check(sn != null and r.market_text() != "", "the market's word: %s" % r.market_text())
	await shot("a_shop_packs_market")
	# the one lock: first on a pack, then it moves to a card
	r.toggle_lock_pack(1)
	sn.sync_locks()
	await wait(.5)
	await shot("b_lock_on_pack")
	r.toggle_lock(0)
	sn.sync_locks()
	await wait(.5)
	check(r.locks_held() == 1 and bool(r.shop[0].locked) and not bool(r.packs[1].locked), "the lock moved from the pack to the card: one at most")
	await shot("c_lock_moved_to_card")
	r.toggle_lock(0)
	sn.sync_locks()
	# tearing a pack open: three frames, then the cards
	var money0: int = r.money
	sn.open_pack(0, null)
	await wait(.22)
	await shot("d1_pack_shake")
	await wait(.38)
	await shot("d2_pack_tear")
	await wait(.2)
	await shot("d3_pack_parting")
	await wait(1.6)
	check(r.open_cards.size() == 3 and money0 - r.money == r.pack_price("weapon"), "the gun pack: paid, three cards shown")
	await shot("d4_pack_cards")
	# skip: nothing taken, no money back
	for c in sn.get_children():
		pass
	r.close_pack()
	sn.rebuild()
	await wait(1.0)
	check(r.open_cards.is_empty() and money0 - r.money == r.pack_price("weapon"), "taking none: the money stays spent")
	# a gambling chip: its card on the shelf (the expected worth under its words), its pins on the strip
	r.shop[2].card = {"type": "module", "id": "gambler"}
	r.shop[2].sold = false
	sn.rebuild()
	await wait(2.0)
	await shot("e_gamble_chip_card")
	print("RUN474S fails=%d" % fails)
	quit()
