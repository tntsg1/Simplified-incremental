extends SceneTree
# Core Siege: the two strings, the pick, the wrong key, the bonus, the overload, and every form firing.
# Saves stay off.
# Usage: -- [out_prefix] [form,form,...]
var game: Control
var siege: Node2D
var out: String = ""
var checks: int = 0
var failures: int = 0
const SHOT_AT := {"chakram": .45, "needles": .55, "fissure": .55, "flame": .5, "crawler": 1.6, "swarm": .45, "ram": .3, "gravity": .5, "phantom": .9, "rewind": .7, "prism": .45, "lance": .3, "spike": .66}  # where in the fire it looks best

func _init() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + what)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name: String) -> void:
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + name + ".png")

func settle_pick() -> void:
	# A wave ended: take the left card and go on.
	if not siege.picking:
		return
	while siege.pick_clock < .6:
		await process_frame
	siege.key(2)
	while siege.picking:
		await process_frame

func until_work() -> void:
	# Until the core is free and two strings are up to pick from.
	var waited: int = 0
	await settle_pick()
	while not (siege.can_type() and siege.picked < 0 and siege.phase == "rest") and waited < 600:
		await settle_pick()
		await settle_counter()
		await process_frame
		waited += 1

func card_of(kind: String) -> int:
	for k in range(siege.cards.size()):
		if str(siege.cards[k].form) == kind:
			return k
	return -1

func settle_counter() -> void:
	# An enemy core's red string came up: answer it first.
	while siege.boss.counter_open():
		siege.key(int(siege.boss.counter[siege.boss.counter_at]))
		await frames(3)

func play(k: int, take_bonus: bool, look: String = "") -> void:
	# Pick card k, key the rest of its string, then the bonus or let it run out.
	await settle_pick()
	await settle_counter()
	siege.key(int(siege.cards[k].code[0]))
	await frames(4)
	var total: int = siege.code.size()
	while siege.picked >= 0 and siege.code_at < siege.code.size():
		await settle_counter()
		await settle_pick()
		if siege.picked < 0:
			break
		siege.key(int(siege.code[siege.code_at]))
		await frames(4)
		if siege.code_at == total - 1 and look != "":
			await frames(6)
			await shot(look)
	if look != "" and siege.bonus_open:
		await frames(8)
		await shot(look + "_gold")
	if take_bonus and siege.bonus_open:
		# The gold row is up under the next strings: take it before picking on.
		for way in siege.bonus_code.duplicate():
			siege.key(int(way))
			await frames(2)
	while siege.picking:
		await settle_pick()
		await process_frame

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.dev_god = true  # the test plays slowly: the flood must not end the run
	game.start_siege()
	siege = game.siege
	siege.queue = ["lance"]
	await frames(240)
	var sim: RefCounted = game.sim
	check(siege.on and sim.mode == "wave", "the siege is running")
	check(not sim.owned.has(true) and int(sim.levels.turrets) == 0, "no guns but the core")
	await until_work()
	check(siege.cards.size() == 2 and str(siege.cards[0].form) == "lance", "two strings are up, the queued one first")
	check(int(siege.cards[0].code[0]) != int(siege.cards[1].code[0]), "the two strings start different ways")
	check(siege.START.has(str(siege.cards[1].form)), "the other card comes from the opening hand")
	await frames(20)
	await shot("_0_cards")
	var neither: int = 0
	while neither == int(siege.cards[0].code[0]) or neither == int(siege.cards[1].code[0]):
		neither += 1
	siege.key(neither)
	await frames(4)
	check(siege.picked == -1 and siege.code_at == 0, "a first key neither string starts with takes nothing")
	siege.key(int(siege.cards[0].code[0]))
	siege.key(int(siege.code[1]))
	await frames(10)
	await shot("_0_picked")
	check(siege.picked == 0 and siege.form == "lance" and siege.code_at == 2 and siege.landed.count(true) == 2, "the first key picks, the next seats a part")
	siege.key((int(siege.code[2]) + 1) % 4)
	await frames(8)
	check(siege.picked == -1 and siege.code_at == 0 and siege.landed.count(true) == 0, "a wrong key throws them back and opens the pick again")
	# The next strings come up the moment one is done, and a second one keyed meanwhile waits its turn.
	check(str(siege.cards[0].form) == "lance", "the same two strings stay up")
	await play(0, true)
	check(siege.bonus, "two gold keys in time make it a bonus")
	check(siege.can_type() and siege.phase in ["charge", "fire"], "the next two strings are up while the shot is still going")
	var waiting: String = str(siege.cards[0].form)
	siege.key(int(siege.cards[0].code[0]))
	for i in range(1, siege.code.size()):
		siege.key(int(siege.code[i]))
	check(not siege.queued.is_empty() and str(siege.queued.form) == waiting and not siege.can_type(), "a string done while the core is busy waits its turn")
	var turn: int = 0
	while not siege.queued.is_empty() and turn < 600:
		await process_frame
		turn += 1
	check(siege.form == waiting and siege.phase in ["work", "charge", "fire"], "the waiting one goes the moment the core is free")
	# Half a string keyed while the core is busy: when it comes free, those parts go on and the rest follow key by key.
	while not (siege.can_type() and siege.picked < 0):
		await settle_counter()
		await process_frame
	while siege.phase in ["rest", "work"]:
		await process_frame
	siege.key(int(siege.cards[0].code[0]))
	siege.key(int(siege.code[1]))
	var half: int = siege.code_at
	while siege.phase != "rest" and siege.phase != "work":
		await process_frame
	await frames(20)
	check(siege.on_core and siege.form == siege.typing_form and siege.landed.count(true) == half, "half a string keyed while busy goes on as far as it was keyed")
	siege.key(int(siege.code[siege.code_at]))
	await frames(20)
	check(siege.landed.count(true) == half + 1, "and the next key puts the next part on")
	while siege.picked >= 0:
		siege.key(int(siege.code[siege.code_at]))
		await frames(3)
	# The pick of three: an attack still locked comes first, the left key takes it, the fight goes on.
	while siege.phase == "charge" or siege.phase == "fire" or siege.picking:
		await settle_pick()
		await process_frame
	var hand: int = siege.pool.size()
	siege.open_pick()
	check(siege.picking and sim.paused and siege.offer.size() == 3 and str(siege.offer[0].kind) == "weapon", "the pick opens three cards, a new attack first, and stops the fight")
	await frames(40)  # past the pick's half-second lock even with no stills being taken
	await shot("_0_pick")
	siege.key(2)
	await frames(100)  # the pick plays its 1.25 s landing (TODO 373)
	check(not siege.picking and not sim.paused and siege.pool.size() == hand + 1, "the left key takes the new attack and the fight goes on")
	siege.take({"kind": "less", "form": "lance"})
	check(siege.keys_of("lance") == 4 and siege.string_of("lance").size() == 4, "a card takes a key off a string")
	var hurt: float = 40.0
	sim.health = hurt
	siege.take({"kind": "mend"})
	check(is_equal_approx(float(sim.health), hurt + 30.0), "the repair card mends the core")
	check(not game.money_label.visible and not game.speed_button.visible, "the money and the speed are off the screen")
	await until_work()
	var forms: Array = siege.ORDER.duplicate()
	if args.size() > 1:
		forms = Array(args[1].split(","))
	siege.pool = siege.ORDER.duplicate()
	siege.queue = forms.duplicate()
	var tiers: Array = []
	for kind in forms:
		await until_work()
		while card_of(kind) < 0:
			await play(0, false)
			await until_work()
		var k: int = card_of(kind)
		var total: int = int(siege.FORMS[kind])
		await play(k, true, "_" + kind + "_set")
		check(siege.picked < 0 and siege.form == kind, kind + " was picked and keyed")
		tiers.append(siege.tier)
		var before: int = sim.kills
		while siege.phase == "charge" or siege.picking:
			await settle_pick()
			await process_frame
		await frames(int(siege.fire_len * 60.0 * float(SHOT_AT.get(kind, .5))))
		await shot("_" + kind + "_fire")
		if kind == "phantom":
			await frames(120)
			await shot("_" + kind + "_fire2")
		while siege.phase == "fire" or siege.picking:
			await settle_pick()
			await process_frame
		await frames(30)
		print("FORM ", kind, " tier ", siege.shot_tier, " kills ", sim.kills - before)
		check(siege.parts[kind].size() == total, kind + " has a part to a key")
	check(tiers.max() == 3, "clean strings climb the overload to full")
	await frames(30)
	game.stop_siege()
	print("SIEGE_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
