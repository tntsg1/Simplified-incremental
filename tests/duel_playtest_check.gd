extends SceneTree
# TODO 397: the duel is in the Playtest too. In both the full game and the Playtest, with the siege
# open (chapter 3 reached, the Playtest's furthest), the chapter select's core view shows an
# enabled duel button, start_duel() opens the duel, and two computers play a match out without
# script errors. Saves off. Run: --headless --path . -s res://tests/duel_playtest_check.gd
const Combat = preload("res://scripts/combat.gd")
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func open_select() -> Node:
	game.open_chapter_select()
	await frames(5)
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd") and not child.is_queued_for_deletion():
			return child
	return null

func one_pass(tag: String) -> void:
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.victories = 0
	game.protocol_ui.meta.reached = 2
	check(game.siege_open(), tag + ": the siege is open once chapter 3 is reached")
	game.show_title()
	await frames(10)
	game.menu = "title"
	var select: Node = await open_select()
	check(select != null, tag + ": the chapter select opens")
	if select != null:
		select.target = select.CORE
		await frames(90)
		check(select.buttons.duel.visible and not select.buttons.duel.disabled, tag + ": the core view shows an enabled duel button")
		select.target = 0
		await frames(10)
		check(not select.buttons.duel.visible, tag + ": a chapter view hides it")
		select.queue_free()
	await frames(2)
	game.start_duel()
	await frames(20)
	var duel: Control = game.duel
	check(is_instance_valid(duel) and duel.state == "lobby" and game.menu == "duel", tag + ": start_duel opens the duel lobby")
	if not is_instance_valid(duel):
		return
	duel.time_scale = 6.0
	duel.opponent = 2
	duel.start_match()
	duel.set_bot(0, "normal")
	var started: int = Time.get_ticks_msec()
	while duel.state != "over" and Time.get_ticks_msec() - started < 40000:
		await process_frame
	check(duel.state == "over" and duel.match_winner >= 0, tag + ": two computers play a match out (%d : %d, %.0f s)" % [int(duel.players[0].wins), int(duel.players[1].wins), (Time.get_ticks_msec() - started) / 1000.0])
	game.leave_duel()
	await frames(5)
	check(not is_instance_valid(game.duel), tag + ": leave_duel closes it")

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	Combat.playtest_forced = false
	await one_pass("full game")
	Combat.playtest_forced = true
	await one_pass("playtest")
	Combat.playtest_forced = false
	print("DUEL_PT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
