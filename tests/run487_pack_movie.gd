extends SceneTree
# TODO 487: the pack's show, filmed (run with --write-movie <file.avi> --fixed-fps 60): the shelf, a pack
# opened (the crystal splits, the cards fly out), the pointer over a card, a card taken and flown into
# its socket. Waits count frames (the movie's clock is fixed). Prints CLIP <first> <last> (frames).
# Args: <pack id> <card to take> Windowed (--position 5000,5000);
# the save and the profile are never touched; no pointer moves. Args: <out dir>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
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
	print("RUN487M ", "ok " if ok else "FAIL ", what)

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

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var pack_id: String = args[0] if args.size() > 0 else "module"
	var take_k: int = int(args[1]) if args.size() > 1 else 1
	RunSave.use_memory()
	RunProfile.use_memory({})
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await frames(70)
	main.show_title()
	await frames(36)
	main.open_expedition()
	await frames(30)
	var game = main.expedition.get_child(0)
	game.seed_value = 19
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 2}, {"idx": 4, "level": 1}]
	game.run.modules = ["warhead", "gambler", "dice"]
	game.sim.sync_loadout()
	await frames(48)
	game.run.choose(int(game.run.choices()[0]))
	game.on_fight_over(true, false)
	await frames(48)
	for i in 6:
		if game.phase == "cashout" and is_instance_valid(game.cashout):
			game.cashout.go_on()
		await frames(27)
	var t_end: int = 300
	while game.phase != "shop" and t_end > 0:
		await process_frame
		t_end -= 1
	check(game.phase == "shop", "the supply stop")
	var r = game.run
	var sn = shop_node(game)
	r.free_pack_used = true
	r.money = 30
	r.packs = [{"id": pack_id, "sold": false, "locked": false}]
	sn.rebuild()
	await frames(150)
	var pc = null
	for c in sn.all_cards():
		if c.has_meta("lock_pack"):
			pc = c
	var first: int = Engine.get_frames_drawn()
	await frames(6)
	sn.open_pack(0, pc)
	var guard: int = 400
	while not sn.pshow.is_empty() and guard > 0:
		await process_frame
		guard -= 1
	check(guard > 0, "the opening show ends by itself")
	var cards: Array = sn.overlay_cards()
	check(cards.size() == r.open_cards.size() and cards.size() > 0, "the pack's cards are out: %d" % cards.size())
	# the pointer drifts onto a card and rests there
	var k: int = clampi(take_k, 0, cards.size() - 1)
	var target: Vector2 = cards[k].get_global_rect().get_center()
	for i in 18:
		RunCard.test_mouse = Vector2(800, 700).lerp(target, smoothstep(0.0, 1.0, float(i) / 17.0))
		await process_frame
	await frames(14)
	var picked: Dictionary = cards[k].card.duplicate()
	var before: int = r.modules.size() + r.weapons.size()
	cards[k].actions[0].cb.call()
	RunCard.test_mouse = Vector2(800, 860)
	guard = 200
	while not sn.pshow.is_empty() and guard > 0:
		await process_frame
		guard -= 1
	await frames(10)
	var last: int = Engine.get_frames_drawn()
	check(r.open_cards.is_empty(), "the pack is closed")
	check(str(picked.type) == "upgrade" or r.modules.size() + r.weapons.size() == before + 1, "the card went in: %s" % str(picked))
	print("CLIP %d %d" % [first, last])
	print("RUN487M fails=%d" % fails)
	quit()
