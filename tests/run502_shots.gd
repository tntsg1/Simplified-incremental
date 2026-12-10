extends SceneTree
# TODO 502, photographed (or filmed: Movie Maker, arg "film"): the entry to a kept run, animated. The opening at
# a few moments, the page standing, 新远征's warning, the jump out of 继续远征 and the stop it lands in.
# Windowed (--position 5000,5000); memory only; the pointer is never moved. Args: <out dir | film>
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
var out: String = ""
var film: bool = false
var fails: int = 0
var frame: int = 0

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	# (frames, not the clock: a film runs at its own pace)
	for i in int(round(seconds * 60.0)):
		await process_frame
		frame += 1

func shot(name_key: String) -> void:
	if film:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RUN502S ", "ok " if ok else "FAIL ", what)

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	film = out == "film"
	RunSave.use_memory()
	RunProfile.use_memory({"fleets": ["standard", "celestial"], "points": 12})
	# the kept run: the celestial fleet, out in Earth orbit, at a supply stop
	var s = RunState.new()
	s.start(5020, "celestial")
	for k in 7:
		s.choose(int(s.choices()[0]))
		s.fight_won(true, false, 24)
	s.open_round()
	s.choose(int(s.choices()[0]))
	s.fight_won(true, false, 24)
	s.money = 58
	s.hp = 72.0
	RunSave.store(s, "shop")
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.0)
	main.show_title()
	await wait(.6)
	print("CLIP_START ", frame)
	main.open_expedition()
	await process_frame
	frame += 1
	var game = main.expedition.get_child(0)
	check(game.phase == "entry", "the entry")
	await wait(.25)
	await shot("01_opening_card_rising")
	await wait(.45)
	await shot("02_opening_lines")
	await wait(.55)
	await shot("03_opening_counting")
	await wait(1.2)
	check(game.entry.done, "the opening done")
	await shot("04_entry_standing")
	await wait(1.2 if film else .3)
	(game.entry.card.find_child("new", true, false) as Button).pressed.emit()
	await wait(.12)
	await shot("05_new_warning")
	await wait(1.6 if film else .6)
	await shot("06_new_warning_settled")
	(game.entry.card.find_child("continue", true, false) as Button).pressed.emit()
	await wait(.3)
	await shot("07_jump_streaks")
	await wait(.2)
	await shot("08_jump_white")
	await wait(.15)
	await shot("09_out_of_white")
	await wait(2.0 if film else .8)
	check(game.phase == "shop", "the kept stop")
	await shot("10_kept_stop")
	print("CLIP_END ", frame)
	print("RUN502S failures=", fails)
	quit(1 if fails > 0 else 0)
