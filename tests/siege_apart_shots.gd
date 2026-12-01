extends SceneTree
# Core Siege set apart from the campaign: the title core's "new" tag, the chapter ruler split in two
# (side campaign / main campaign), the header turning to Core Siege on the core, the one-time
# opening notice, and the "new" mark going once the siege has been entered. Saves stay off.
# Usage: -- out_prefix [language]
var game: Control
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

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func find_select() -> Control:
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd"):
			return child
	return null

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	if OS.get_cmdline_user_args().size() > 1:
		game.apply_language(OS.get_cmdline_user_args()[1], false)
	game.protocol_ui.ensure_meta()
	var meta = game.protocol_ui.meta
	check(not game.siege_open() and not game.siege_new() and game.announce_siege() == "", "closed: no notice, no new mark")
	meta.reached = 2
	check(game.siege_new(), "open and never entered: new")
	game.show_title()
	await frames(60)
	check(game.toast.is_visible_in_tree() and game.toast.get_index() > game.title_screen.get_index(), "the notice is seen over the title")
	check(meta.siege_told and game.toast.text.contains(game.words("核心攻防战", "Core Siege")), "the title announces the opening once")
	check(game.announce_siege() == "", "the announcement does not repeat")
	if out != "":
		await shot(out + "_title_new.png")
	game.open_chapter_select()
	await frames(240)
	var select: Control = find_select()
	select.go(1)
	await frames(90)
	if out != "":
		await shot(out + "_select_ch2.png")
	select.go(select.CORE)
	await frames(90)
	if out != "":
		await shot(out + "_select_core.png")
	# Entering the siege takes the mark away for good.
	game.start_siege()
	await frames(10)
	check(meta.siege_seen and not game.siege_new(), "entered once: the new mark is gone")
	game.leave_siege()
	# A campaign that crosses into chapter 3 tells of the siege once the chapter's own notices are done.
	meta.siege_told = false
	meta.siege_seen = false
	meta.reached = 1
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(20)
	game.sim.paused = false
	game.sim.stage = 2
	game.sim.stage_entered.emit()
	await frames(5)
	check(not meta.siege_told and game.siege_news != "", "the opening notice waits its turn")
	game.toast_time = 0.0
	await frames(3)
	check(meta.siege_told and game.toast.text.contains(game.words("核心攻防战", "Core Siege")), "then it shows, once")
	check(game.siege_news == "", "and is not queued again")
	print("APART_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
