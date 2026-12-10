extends SceneTree
# TODO 515: a planetary gun's barrel turns to what it is about to shoot, at a turning speed (never a jump), the
# player's pick first; with nothing to aim at it eases back upright; the expedition's screen hears the guns fire
# (body_fired), the classic jump on a shot unchanged. Headless, memory only.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const Combat = preload("res://scripts/combat.gd")
const Battlefield = preload("res://scripts/battlefield.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN515 ", "ok " if ok else "FAIL ", what)

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	var s = RunState.new()
	s.start(515)
	s.round_index = 1
	s.rule_rolled_for = 1
	s.open_round()
	s.choose(int(s.choices()[0]))
	s.bodies = [{"stage": 1, "slot": 0, "level": 1}]
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_fight(s.current())
	sim.spawn_left = 0
	sim.spawn_enemy(1)
	var e: Dictionary = sim.enemies.filter(func(x): return not bool(x.dead))[0]
	var origin: Vector2 = sim.body_position(1, 0)
	e.pos = origin + Vector2(300, 40)   # (to the right, a little below: far from upright)
	sim.lanes_ready = false
	var f = Battlefield.new()
	f.sim = sim
	check(f.tracks_bodies(), "the expedition's fight says where its guns aim")
	var want: float = (sim.body_aim_target(1, 0) - origin).angle()
	var start: float = float(f.body_aim.get(16, -PI * .5))
	f.turn_bodies(1.0 / 60.0)
	var one: float = float(f.body_aim.get(16, -PI * .5))
	check(absf(wrapf(one - start, -PI, PI)) <= Battlefield.BODY_TURN / 60.0 + 1e-4 and absf(wrapf(one - start, -PI, PI)) > 0.0, "a frame: it turns, no more than its turning speed (%.3f rad)" % absf(one - start))
	for i in 90:
		f.turn_bodies(1.0 / 60.0)
	check(absf(wrapf(float(f.body_aim[16]) - want, -PI, PI)) < .02, "a second and a half: on its target")
	# the pick first
	sim.spawn_enemy(1)
	var p: Dictionary = sim.enemies.filter(func(x): return not bool(x.dead) and int(x.id) != int(e.id))[0]
	p.pos = origin + Vector2(-250, -200)
	sim.priority_id = int(p.id)
	for i in 120:
		f.turn_bodies(1.0 / 60.0)
	check(absf(wrapf(float(f.body_aim[16]) - (sim.aim_point(p) - origin).angle(), -PI, PI)) < .02, "a pick: it turns to the pick")
	# nothing to aim at: back upright, slowly
	sim.priority_id = -1
	for x in sim.enemies:
		x.dead = true
	sim.lanes_ready = false
	var before: float = float(f.body_aim[16])
	for i in 60:
		f.turn_bodies(1.0 / 60.0)
	check(is_equal_approx(float(f.body_aim[16]), before), "nothing to aim at: it holds a moment")
	for i in 600:
		f.turn_bodies(1.0 / 60.0)
	check(absf(wrapf(float(f.body_aim[16]) + PI * .5, -PI, PI)) < .02, "then eases back upright")
	# a shot heard: the expedition's barrel does not jump
	var held: float = float(f.body_aim[16])
	f.on_body_fired(1, 0, origin, origin + Vector2(0, 300), false)
	check(is_equal_approx(float(f.body_aim[16]), held) and float(f.body_flash.get(16, 0.0)) > 0.0, "a shot: the recoil, no jump")
	# the classic: jumps on a shot as ever
	var c = Combat.new()
	var g = Battlefield.new()
	g.sim = c
	check(not g.tracks_bodies(), "the classic fight: no tracking")
	g.on_body_fired(1, 0, Vector2.ZERO, Vector2(0, 100), false)
	check(is_equal_approx(float(g.body_aim[16]), PI * .5), "the classic: the barrel jumps to the shot, as before")
	# the expedition's screen hears the guns
	var src: String = FileAccess.get_file_as_string("res://scripts/run/run_main.gd")
	check(src.contains("sim.body_fired.connect(field.on_body_fired)"), "the expedition's screen hears the planetary guns fire")
	f.free()
	g.free()
	print("RUN515 failures=", failures)
	quit(1 if failures > 0 else 0)
