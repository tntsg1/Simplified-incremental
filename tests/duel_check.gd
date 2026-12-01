extends SceneTree
# The duel (siege_duel.gd): the strings are fixed and none starts another; real WASD and arrow
# keys reach the two sides; the intercept stops what is coming; the air wing flies its sorties and
# goes home to rearm, and while it is away no wing card is dealt; the jammer scrambles, the EMP
# locks; two computers play a whole match out to a winner. Saves stay off.
# Usage: -- [out_prefix]
var game: Control
var duel: Control
var checks: int = 0
var failures: int = 0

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

func press(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)
	var up := InputEventKey.new()
	up.keycode = code
	up.pressed = false
	root.push_input(up)
	await frames(1)

func shot(out: String, name_part: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "_" + name_part + ".png")

func click_item(id: String) -> void:
	var rect: Rect2 = Rect2()
	for item in duel.menu_items():
		if str(item[0]) == id:
			rect = item[1]
	var at: Vector2 = duel.get_global_transform() * (duel.stage.position + rect.get_center() * duel.stage.scale.x)
	# Pushed input is in window pixels; the game draws at its own stretched size.
	at *= Vector2(root.size) / root.get_visible_rect().size
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move)
	await frames(1)
	var down := InputEventMouseButton.new()
	down.position = at
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down)
	var up := InputEventMouseButton.new()
	up.position = at
	up.button_index = MOUSE_BUTTON_LEFT
	root.push_input(up)
	await frames(2)

func key_string(side: int, code: Array) -> void:
	var keys: Array = [[KEY_W, KEY_S, KEY_A, KEY_D], [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]][side]
	for way in code:
		await press(keys[int(way)])

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.reached = 3
	game.show_title()
	await frames(20)
	game.start_duel()
	await frames(20)
	duel = game.duel
	check(is_instance_valid(duel) and duel.state == "lobby" and game.menu == "duel", "the duel opens on its lobby")
	check(game.audio.menu_music == "", "the lobby keeps the title music")
	await shot(out, "lobby")
	# No string starts another, and only the intercepts start with a down key.
	var S: Dictionary = duel.SUPPORTS
	var clash: Array = []
	for a in S:
		for b in S:
			if a != b and S[b].code.size() >= S[a].code.size() and S[b].code.slice(0, S[a].code.size()) == S[a].code and not (str(S[a].kind) == "guard" and str(S[b].kind) == "guard"):
				clash.append("%s/%s" % [a, b])
		if (int(S[a].code[0]) == duel.DOWN) != (str(S[a].kind) == "guard" or a == "railgun"):
			clash.append(a + " starts wrong")
		check(S[a].code.size() >= 3 and S[a].code.size() <= 8, "%s keys in 3-8 (%d)" % [a, S[a].code.size()])
	check(clash.is_empty(), "the strings never start one another (%s)" % ", ".join(clash))
	# The lobby answers the mouse: a click picks an option, without moving the real cursor.
	await click_item("opt0_2")
	check(duel.opponent == 2 and duel.hover == "opt0_2", "a click on an opponent picks it")
	await click_item("opt1_1")
	check(duel.length_pick == 1, "a click on a round count picks it")
	await click_item("opt0_0")
	await click_item("opt1_0")
	check(duel.opponent == 0 and duel.length_pick == 0, "and back")
	# The attack codex: Tab opens it, each attack plays on the field, no core takes damage.
	await press(KEY_TAB)
	check(duel.state == "codex" and duel.CODEX.size() == 20, "Tab opens the attack codex with all twenty")
	duel.codex_show(duel.CODEX.find("precision"))
	await frames(160)
	check(float(duel.players[1].hp) == duel.CORE_HP and float(duel.players[1].white) >= 0.0 and duel.stats.fired[0] == 0, "the codex lets an attack go without taking the core down")
	await press(KEY_ESCAPE)
	check(duel.state == "lobby", "Esc closes the codex")
	# Two players on one keyboard.
	await press(KEY_ENTER)
	check(duel.state == "pick", "Enter opens the picking of supports")
	await press(KEY_SPACE)
	await press(KEY_D)
	await press(KEY_SPACE)
	await press(KEY_DOWN)
	await press(KEY_ENTER)
	check(duel.picked[0] == ["strafe", "carpet"] and duel.picked[1] == ["heavy"], "each side picks with its own keys (%s / %s)" % [duel.picked[0], duel.picked[1]])
	duel.picked[0] = duel.LOADOUT.duplicate()
	duel.picked[1] = ["cluster", "rockets", "napalm", "laser", "railgun", "mortar", "arc", "blackout"]
	await frames(2)
	check(duel.pick_go > 0.0, "both at eight: the count to the fight starts")
	duel.pick_go = .01
	await frames(3)
	check(duel.state == "count" and duel.players[1].loadout.has("railgun") and duel.players[0].loadout == duel.LOADOUT, "and the match starts with the eight each picked")
	duel.players[1].loadout = duel.LOADOUT.duplicate()
	duel.state_t = 0.0
	await frames(3)
	check(duel.state == "live", "and it goes live after the count")
	check(game.audio.menu_music == "music/orbital", "the fight has its own music (%s)" % game.audio.menu_music)
	duel.players[0].wins = duel.wins_needed() - 1
	duel.players[1].wins = duel.wins_needed() - 1
	await frames(2)
	check(game.audio.menu_music == "music/boss_fury", "the deciding round turns to a harder track")
	duel.players[0].wins = 0
	duel.players[1].wins = 0
	var left: Dictionary = duel.players[0]
	var right: Dictionary = duel.players[1]
	left.cards = ["precision", "turret"]
	right.cards = ["jam", "carpet"]
	await key_string(0, duel.SUPPORTS.precision.code)
	check(left.cards[0] == "" and float(left.cd.get("precision", 0.0)) > 0.0 and duel.threats.any(func(t): return str(t.kind) == "shell" and int(t.side) == 1), "WASD keys the left string: a precision strike falls on the right")
	await frames(8)
	check(float(left.rig.bolt) > 0.0 and (left.rig.rounds as Array).is_empty(), "the left's string loads its breech round by round and the bolt slams home")
	await key_string(1, duel.SUPPORTS.intercept.code)
	await frames(8)
	check(float(right.rig.ring) > 0.0 and absf(angle_difference(float(right.rig.ang), float(right.rig.goal))) < .6, "the right's dial is thrown stop to stop and locks on the last key")
	check(not duel.threats.any(func(t): return str(t.kind) == "shell" and int(t.side) == 1) and int(duel.stats.intercepted[1]) == 1, "the arrows key the right side's intercept: the shell is gone")
	await key_string(1, duel.SUPPORTS.jam.code)
	check(not (left.jammed[1] as Array).is_empty(), "the jammer scrambles the left side's strings")
	right.wrong_t = 0.0
	await press(KEY_DOWN)
	await press(KEY_DOWN)
	check(int(right.tier) == 0 and float(right.wrong_t) > 0.0, "a wrong key throws the string back")
	# The air wing: three sorties, then home to rearm, no wing cards meanwhile.
	right.wrong_t = 0.0
	right.cards = ["carpet", "strafe"]
	right.cd = {}
	for i in range(3):
		duel.launch(right, "strafe")
	check(int(right.sorties) == 0, "three sorties spent")
	duel.time_scale = 3.0
	for i in range(400):
		await process_frame
		if float(right.rearm) > 0.0:
			break
	check(float(right.rearm) > 0.0 and str(right.wing.phase) == "approach", "spent, it heads down to its pad to rearm (%s, %.1f)" % [right.wing.phase, float(right.rearm)])
	await frames(10)
	check(not ["strafe", "carpet", "heavy"].has(str(right.cards[0])) and not ["strafe", "carpet", "heavy"].has(str(right.cards[1])), "no wing card is dealt while it rearms (%s, %s)" % [right.cards[0], right.cards[1]])
	for i in range(600):
		await process_frame
		if str(right.wing.phase) == "pad" and int(right.wing.loaded) >= 1:
			break
	check(str(right.wing.phase) == "pad" and int(right.wing.loaded) >= 1 and absf(float(right.wing.pos.x) - duel.pad_x(1)) < 2.0, "it lands on its pad and the loader puts munitions on it (%s, %d, %s, rearm %.1f)" % [right.wing.phase, int(right.wing.loaded), right.wing.pos, float(right.rearm)])
	right.rearm = .01
	await frames(5)
	check(int(right.sorties) == duel.WING_SORTIES and str(right.wing.phase) in ["takeoff", "enter"], "rearmed, it has its sorties back and lifts off")
	# Flak downs a wing on its way over.
	await frames(30)
	right.wrong_t = 0.0
	duel.launch(right, "heavy")
	for i in range(240):
		await process_frame
		if duel.inbound(right):
			break
	left.lock = 0.0
	left.wrong_t = 0.0
	left.typed = []
	check(duel.slot_of(left) == "flak", "with their wing coming over, the slot offers flak")
	await key_string(0, duel.SUPPORTS.flak.code)
	check(bool(right.wing.down) and float(right.rearm) > 0.0, "flak downs it and sends it to rearm")
	# The EMP locks the other side's keys.
	duel.launch(left, "emp")
	for i in range(120):
		await process_frame
		if float(right.lock) > 0.0:
			break
	check(float(right.lock) > 0.0, "the EMP locks their keys")
	# A big hit breaks off the string being keyed; a clean intercept pays; a side far behind comes back.
	left.typed = [duel.RIGHT]
	duel.hurt(0, 100.0, Vector2(300, 600))
	check((left.typed as Array).is_empty() and duel.notes.any(func(n): return int(n.side) == 0), "a big hit breaks off the string they were keying")
	right.tier = 2
	left.guard_cd = {"intercept": 0.0, "flak": 0.0}
	left.cd = {"precision": 6.0}
	duel.add_threat({"kind": "shell", "owner": 1, "side": 0, "at": Vector2(300, 640), "warn": 2.0, "fall": .35, "dmg": 380.0, "r": 90.0})
	duel.guard(left)
	check(int(right.tier) == 1 and float(left.cd.precision) <= 3.01, "a clean intercept drops their overload and cools ours sooner")
	left.hp = float(right.hp) - 700.0
	duel.hurt(0, 1.0)
	check(bool(left.behind) and duel.max_tier(left) == 4 and bool(left.free_guard), "far behind: the overload cap rises and an intercept comes free")
	left.hp = float(right.hp)
	left.behind = false
	await shot(out, "fight")
	# Two computers play a whole match.
	duel.time_scale = 6.0
	duel.opponent = 3
	duel.start_match()
	duel.set_bot(0, "normal")
	var started: int = Time.get_ticks_msec()
	var saw_mid: bool = false
	while duel.state != "over" and Time.get_ticks_msec() - started < 60000:
		await process_frame
		if not saw_mid and duel.state == "live" and duel.round_no == 1 and float(duel.players[0].hp) < 700.0:
			saw_mid = true
			duel.time_scale = 1.0
			await frames(20)
			await shot(out, "bots")
			duel.time_scale = 6.0
	check(duel.state == "over" and duel.match_winner >= 0, "two computers play it out to a winner (%d : %d, %d rounds, %.0f s)" % [int(duel.players[0].wins), int(duel.players[1].wins), duel.round_no, (Time.get_ticks_msec() - started) / 1000.0])
	check(int(duel.stats.intercepted[0]) + int(duel.stats.intercepted[1]) > 0, "they intercept (%d / %d)" % [int(duel.stats.intercepted[0]), int(duel.stats.intercepted[1])])
	print("STATS fired %s intercepted %s downed %s" % [str(duel.stats.fired), str(duel.stats.intercepted), str(duel.stats.downed)])
	duel.time_scale = 1.0
	await frames(60)
	await shot(out, "over")
	await press(KEY_ESCAPE)
	await frames(10)
	check(not is_instance_valid(game.duel) and game.menu == "title", "Esc leaves for the title")
	check(game.audio.menu_music == "", "and the duel's music goes with it")
	print("DUEL_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
