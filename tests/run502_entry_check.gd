extends SceneTree
# TODO 502: the way back into a kept run, animated (run_entry.gd). Headless, memory only. The opening's start and
# end (the card below and clear, then in place; the numbers from 0 to the kept run's; the buttons in turn), a key
# or a click skipping it, reduced motion standing still, the new run's first click asking in place (the card
# shudders, the words show, the kept run untouched), 继续远征 leaving through the white into the kept stop, the new
# run the same way into a fresh run.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunMain = preload("res://scripts/run/run_main.gd")
const RunEntry = preload("res://scripts/run/run_entry.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN502 ", "ok " if ok else "FAIL ", what)

func keep_run() -> void:
	var s = RunState.new()
	s.start(502)
	s.choose(int(s.choices()[0]))
	s.fight_won(true, false, 24)
	s.money = 37
	s.hp = 64.0
	RunSave.store(s, "shop")

func open(motion: bool):
	var g = RunMain.new()
	g.test_mode = true
	g.ui_motion = motion
	g.seed_value = 900
	root.add_child(g)
	await process_frame
	return g

func step(e, seconds: float) -> void:
	var n: int = int(seconds * 60.0)
	for i in n:
		e._process(1.0 / 60.0)

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	keep_run()
	var g = await open(true)
	check(g.phase == "entry" and is_instance_valid(g.entry), "a kept run: the entry")
	var e = g.entry
	check(e.card.position.y > RunEntry.CARD.position.y + 100.0 and e.card.modulate.a < .05, "the opening: the card starts below, clear")
	check(e.count_label.text.begins_with("✦ 0") and e.buttons.all(func(b): return b.modulate.a < .05), "the numbers start at 0, the buttons unseen (%s)" % e.count_label.text)
	step(e, .5)
	var mid_y: float = e.card.position.y
	step(e, 1.6)
	check(e.done and is_equal_approx(e.card.position.y, RunEntry.CARD.position.y) and is_equal_approx(e.card.modulate.a, 1.0), "then in place (it rose: %.0f on the way)" % mid_y)
	check(e.count_label.text == "✦ 37   ·   核心 64 / 100", "the numbers counted up to the kept run's (%s)" % e.count_label.text)
	check(e.buttons.all(func(b): return is_equal_approx(b.modulate.a, 1.0)) and e.hint.modulate.a > .99, "the buttons and the hint in")
	check(g.sim.stage == 0, "the field behind: the kept run's scale")
	# the new run's first click: asked in place
	var first: Button = e.card.find_child("new", true, false)
	first.pressed.emit()
	await process_frame
	var warn_seen: bool = false
	for l in e.card.get_children():
		if l is Label and l.text.contains("覆盖") and l.visible:
			warn_seen = true
	check(g.phase == "entry" and g.entry_sure and warn_seen and e.shake > 0.0 and e.warn > 0.0, "新远征 once: the card shudders and warms, the words say it, still the entry")
	check(RunSave.exists() and is_instance_valid(e) and g.entry == e, "the kept run untouched; the page not built again")
	# 继续远征: out through the white into the kept stop
	var go: Button = e.card.find_child("continue", true, false)
	go.pressed.emit()
	check(e.leaving >= 0.0 and g.phase == "entry", "继续远征: the jump begins")
	step(e, RunEntry.LEAVE + .05)
	await process_frame
	check(g.phase == "shop" and g.run.money == 37, "... and the kept stop opens (%s)" % g.phase)
	var white: bool = false
	for n in g.hud.get_children():
		if n is ColorRect and n.z_index == 300:
			white = true
	check(white, "out of the white")
	g.queue_free()
	await process_frame
	# a key skips the opening
	keep_run()
	var k = await open(true)
	var ev := InputEventKey.new()
	ev.keycode = KEY_A
	ev.pressed = true
	k._unhandled_input(ev)
	check(k.entry.done and k.entry.count_label.text.begins_with("✦ 37") and k.phase == "entry", "a key: the opening done at once")
	k.queue_free()
	await process_frame
	# a click too
	keep_run()
	var m = await open(true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	m.entry.catcher.gui_input.emit(click)
	check(m.entry.done and not is_instance_valid(m.entry.catcher), "a click: the opening done (and the click pressed nothing)")
	# the new run, asked twice: into a fresh run through the white
	(m.entry.card.find_child("new", true, false) as Button).pressed.emit()
	(m.entry.card.find_child("new_sure", true, false) as Button).pressed.emit()
	step(m.entry, RunEntry.LEAVE + .05)
	await process_frame
	check(m.phase == "map" and not RunSave.exists() and not m.save_hold, "新远征 twice: a fresh run, the kept one gone")
	m.queue_free()
	await process_frame
	# reduced motion: it simply stands there; leaving is at once
	keep_run()
	var q = await open(false)
	check(q.entry.done and is_equal_approx(q.entry.card.position.y, RunEntry.CARD.position.y) and q.entry.count_label.text.begins_with("✦ 37") and q.entry.catcher == null, "reduced motion: the end at once")
	(q.entry.card.find_child("continue", true, false) as Button).pressed.emit()
	await process_frame
	check(q.phase == "shop", "reduced motion: 继续远征 goes at once")
	q.queue_free()
	await process_frame
	print("RUN502 failures=", failures)
	quit(1 if failures > 0 else 0)
