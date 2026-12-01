extends SceneTree
# TODO 429: chapter 1 runs on by itself until the first breach; the auto-push switch (on by default)
# after that; mastery from fast clears in one zone (+5% a stack, at most 10, gone on a breach or
# another zone); a wave held inside 40 s skips the report and takes a 1 s breath; the first breach
# turns auto push off and opens farming with its guide. Headless; the main scene for the UI part.
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("FARM429 ", "ok " if ok else "FAIL ", what)

func wait_frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	var c := Combat.new()
	c.start_new(9)
	check(c.auto_push and not c.farm_open, "a new campaign: auto push on, farming not yet open")
	c.auto_push = false
	check(c.home() == 0 and c.push_on(), "chapter 1 pushes even with the switch off, until the first breach")
	c.farm_open = true
	check(not c.push_on(), "after the first breach the switch decides in chapter 1 too")
	c.mode = "intermission"
	c.mode_time = 999.0
	c.wave = 3
	c.zone_max = {"0": 3}
	c.Campaign.advance_phase(c)
	check(c.wave == 3 and c.mode == "wave", "switch off: the held wave runs again")
	# Mastery.
	c.stage = 2
	c.wave = 4
	c.mode = "wave"
	c.reward_cache = -1.0
	var base: float = c.member_reward()
	c.note_clear(25.0)
	check(c.mastery == 1 and c.quick_break and is_equal_approx(c.break_time(), 1.0), "a fast clear: one stack and a 1 s breath")
	c.reward_cache = -1.0
	check(absf(c.member_reward() / base - 1.05) < .001, "one stack pays +5%")
	for i in 15:
		c.note_clear(20.0)
	c.reward_cache = -1.0
	check(c.mastery == 10 and absf(c.member_reward() / base - 1.5) < .001, "stacks stop at 10 (+50%)")
	c.note_clear(55.0)
	check(c.mastery == 10 and not c.quick_break and is_equal_approx(c.break_time(), c.BREAK_TIME), "a slow clear keeps the stacks, the full break")
	c.wave = 5
	check(c.mastery_stacks() == 0, "the stacks belong to their zone")
	c.wave = 4
	var data: Dictionary = {"civ": Civ.save(c)}
	c.mastery = 0
	c.auto_push = true
	c.farm_open = false
	Civ.load_from(c, data)
	check(c.mastery == 10 and c.mastery_zone == "2_4" and not c.auto_push and c.farm_open, "switch, farming and mastery survive a save")
	c.zone_max = {"2": 6}
	c.mode = "intermission"
	c.travel_wave(3)
	check(c.mastery == 0, "another zone: the streak starts again")
	c.wave = 4
	c.note_clear(10.0)
	c.note_clear(10.0)
	c.mode = "failed"
	c.retry()
	check(c.mastery == 0, "a breach ends the streak")
	# The UI: a breach in chapter 2 with auto push on.
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = true
	root.add_child(game)
	await wait_frames(3)
	game.start_game()
	await wait_frames(5)
	game.tutorials_on = true
	game.tutorials_seen = ["world", "fire", "upgrade", "wave"]
	var sim = game.sim
	sim.stage = 1
	sim.wave = 4
	sim.zone_max = {"1": 3}
	sim.auto_push = true
	sim.farm_open = false
	sim.start_wave()
	game.refresh_push_button()
	await wait_frames(3)
	check(game.push_button.visible and game.push_button.text.find("开") >= 0, "chapter 2: the switch is on the bar, on")
	sim.health = 0.0
	sim.mode = "failed"
	await wait_frames(4)
	check(not sim.auto_push and sim.farm_open and game.farm_hint, "the first breach: auto push off, farming open")
	check(is_instance_valid(game.tutor.tip) and game.tutor.tip.key == "farm", "the farm guide rings the zone map button")
	game.pending_report = {}
	sim.wave_closed.emit({"stage": sim.stage, "wave": 4, "time": 20.0})
	check(game.pending_report.is_empty(), "a wave held inside 40 s: no report")
	sim.wave_closed.emit({"stage": sim.stage, "wave": 4, "time": 50.0})
	check(not game.pending_report.is_empty(), "a longer wave: the report")
	game.pending_report = {}
	var was: bool = sim.auto_push
	game.toggle_auto_push()
	check(sim.auto_push != was, "the switch toggles")
	# Chapter 1 hides the switch until the first breach.
	sim.stage = 0
	sim.frontier = -1
	sim.farm_open = false
	game.refresh_push_button()
	check(not game.push_button.visible, "chapter 1 before any breach: no switch")
	print("FARM429 failures=", failures)
	quit()
