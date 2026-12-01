extends SceneTree
# Chapter replays: a stand-alone run of one chapter from its recorded standard start,
# ending in "cleared" (no scale jump) with afterglow paid and the campaign left alone.
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	var starts: Array = game.chapter_starts()
	check(starts.size() == 10, "a standard start is recorded for every chapter (%d)" % starts.size())
	var glow: Array[int] = [0]
	game.sim.afterglow_gained.connect(func(amount, _reason): glow[0] += int(amount))
	game.start_challenge(2)
	var sim = game.sim
	check(sim.challenge == 2 and sim.stage == 2 and sim.wave == 1 and sim.mode == "wave", "the replay opens chapter 3 at its first wave")
	check(sim.proto.held.is_empty(), "a replay starts without the campaign's circuit chips")
	check(sim.owned[2] or sim.owned[1], "the standard start carries the chapter's arsenal")
	sim.wave = 10
	sim.start_boss()
	var boss: Dictionary = sim.boss_actor()
	check(not boss.is_empty(), "the replay reaches its boss")
	sim.apply_damage(boss, float(boss.hp) * 10.0, 1, 0)
	for i in range(30):
		sim.advance(1.0 / 60.0)
		await process_frame
	check(sim.mode == "cleared", "beating the boss ends the replay instead of jumping a scale (mode=%s)" % sim.mode)
	check(sim.stage == 2, "the replay stays in its chapter")
	check(glow[0] > 0, "the replay pays afterglow")
	await process_frame
	await process_frame
	check(game.menu == "result" and game.modal != null, "the clear screen opens")
	# "Back to chapters" from the clear screen: the results must not reopen behind the chapter
	# select, and its Back lands on the title (a player saw both go wrong).
	game.open_chapter_select()
	for i in range(20):
		await process_frame
	var select: Node = null
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd") and not child.is_queued_for_deletion():
			select = child
	check(select != null, "the chapter select opens from the clear screen")
	check(game.menu == "title" and game.modal == null, "the clear screen stays shut behind the chapter select (menu=%s modal=%s)" % [game.menu, game.modal])
	check(sim.challenge == -1, "leaving the clear screen ends the replay")
	if select != null:
		select.close()
		for i in range(60):
			await process_frame
	check(is_instance_valid(game.title_screen) and game.title_screen.visible and game.modal == null and game.menu == "title", "Back from it lands on the title with no results over it")
	game.open_chapter_select()
	for i in range(10):
		await process_frame
	check(game.modal == null, "opening the chapter select again from the title shows no stale results")
	print("CHALLENGE checks=", checks, " failures=", failures)
	quit()
