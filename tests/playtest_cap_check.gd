extends SceneTree
# The Playtest ends at chapter 3: after its last boss (a victory) the chapter select must not
# open chapters 4-10 for replay, and start_challenge refuses them. The full game is unchanged.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/playtest_cap_check.gd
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
		print("CAP_FAIL ", message)

func open_select() -> Node:
	game.open_chapter_select()
	for i in range(5):
		await process_frame
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd") and not child.is_queued_for_deletion():
			return child
	return null

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.victories = 1
	game.protocol_ui.meta.reached = 2
	game.menu = "title"
	# Full game: a victory opens every chapter.
	var select: Node = await open_select()
	check(select != null and select.can_replay(9) and select.status(9) == 3, "full game: after a victory chapter 10 can be replayed")
	if select != null: select.queue_free()
	await process_frame
	# Playtest: the same victory opens chapters 1-3 only.
	Combat.playtest_forced = true
	game.menu = "title"
	select = await open_select()
	check(select != null, "the chapter select opens")
	if select != null:
		check(select.can_replay(2) and select.status(2) == 3, "playtest: chapter 3 is cleared and replayable")
		check(not select.can_replay(3) and select.status(3) == 0, "playtest: chapter 4 stays shut")
		check(not select.can_replay(9) and select.status(9) == 0, "playtest: chapter 10 stays shut")
		select.queue_free()
	await process_frame
	game.start_challenge(9)
	check(game.sim.challenge == -1, "playtest: start_challenge refuses chapter 10")
	game.start_challenge(1)
	check(game.sim.challenge == 1, "playtest: chapter 2 still replays")
	Combat.playtest_forced = false
	print("CAP checks=", checks, " failures=", failures)
	quit()
