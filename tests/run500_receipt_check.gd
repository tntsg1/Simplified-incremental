extends SceneTree
# TODO 500: the chain receipt (连锁结算单). Headless, memory only. The fight keeps its biggest shot as the
# pipeline worked it out; the receipt's lines are that record (each line's number is the step's own), its total
# is the shot's number, and a shot fired is that number (crit aside). It plays in about a second (a colossus's
# in 3-4), faster at the fight's speed, at once with reduced motion; a click lands the total, another goes on.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunReceipt = preload("res://scripts/run/run_receipt.gd")
const RunMain = preload("res://scripts/run/run_main.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN500R ", "ok " if ok else "FAIL ", what)

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	record()
	same_shot()
	timing()
	await screen()
	print("RUN500R failures=", failures)
	quit(1 if failures > 0 else 0)

func fight_with(mods: Array, seed_value: int, scale: int = 0):
	var s = RunState.new()
	s.start(seed_value)
	s.modules = mods
	s.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 2}]
	s.round_index = scale
	s.rule_rolled_for = scale
	s.open_round()
	s.choose(int(s.choices()[0]))
	var sim = RunCombat.new()
	sim.setup_run(s)
	sim.start_fight(s.current())
	return [s, sim]

func refold(rec: Dictionary) -> Array:
	# The steps worked again from the base by their own ops: [value, worst gap to a step's recorded number].
	var cur: float = float(rec.base)
	var gap: float = 0.0
	for st in rec.steps:
		if not bool(st.get("to_rate", false)) and not bool(st.get("cond", false)):
			cur = cur + float(st.v) if str(st.op) == "+" else cur * float(st.v)
		gap = maxf(gap, absf(cur - float(st.after)) / maxf(1.0, absf(cur)))
	return [cur, gap]

func record() -> void:
	var got: Array = fight_with(["warhead", "lone", "focus", "full"], 600, 1)
	var s = got[0]
	var sim = got[1]
	for i in 240:
		sim.advance(1.0 / 60.0, false)
	var rec: Dictionary = sim.best_shot
	check(not rec.is_empty() and rec.steps.size() >= 3, "a fight keeps its biggest shot, with its steps (%d)" % rec.get("steps", []).size())
	var ids: Array = rec.steps.map(func(st): return str(st.id))
	var order_ok: bool = true
	var last: int = -1
	for id in ids:
		var at: int = s.modules.find(id)
		order_ok = order_ok and at >= last
		last = at
	check(order_ok, "its steps in the strip's order, left to right (%s)" % str(ids))
	var rf: Array = refold(rec)
	check(absf(float(rf[0]) - float(rec.value)) <= 1e-6 * float(rec.value) and float(rf[1]) < 1e-6, "the steps, worked from the base, give the pipeline's own value")
	check(is_equal_approx(float(rec.number), float(rec.value) * float(rec.power) * float(rec.support)), "its number: the value x the scale's power")
	var tiles: Array = RunReceipt.tiles_of(rec)
	check(str(tiles[0].name) == "基础伤害" and is_equal_approx(float(tiles[0].after), float(rec.base)), "the receipt starts from the base")
	check(is_equal_approx(RunReceipt.total_of(rec), float(rec.number)), "the receipt's total is the shot's number (%s)" % D.num_text(float(rec.number)))
	check(str(tiles[tiles.size() - 1].name) == "尺度" and str(tiles[tiles.size() - 1].op).begins_with("×"), "the scale's power is its last line")
	var best: float = 0.0
	for st in [rec]:
		best = maxf(best, float(st.number))
	check(float(s.stats.best_hit) <= float(rec.number) * 2.0 * float(D.HAND.crack_mult) + 1e-6, "no hit landed bigger than the kept shot could make (crit, crack)")

func same_shot() -> void:
	# One shot fired by hand: what it carries is the kept number (a crit doubles it).
	var got: Array = fight_with(["warhead", "lone"], 610, 1)
	var sim = got[1]
	var target: Dictionary = {}
	for i in 900:
		sim.advance(1.0 / 60.0, false)
		for e in sim.enemies:
			if not bool(e.get("dead", false)) and not bool(e.get("boss", false)) and float(e.get("hp", 0.0)) > 0.0:
				target = e
				break
		if not target.is_empty():
			break
	check(not target.is_empty(), "(a threat to fire at)")
	sim.best_shot = {}
	var before: int = sim.shots.size()
	sim.fire_one(0, target)
	var rec: Dictionary = sim.best_shot
	var shot: Dictionary = sim.shots[sim.shots.size() - 1] if sim.shots.size() > before else {}
	var carried: float = float(shot.get("damage", -1.0)) / (2.0 if bool(shot.get("crit", false)) else 1.0)
	check(not rec.is_empty() and not shot.is_empty() and is_equal_approx(carried, float(rec.number)), "the shot fired carries the kept number (%.1f / %.1f)" % [carried, float(rec.get("number", 0.0))])

func play(r, seconds_cap: float, dt: float = 1.0 / 60.0) -> float:
	var t: float = 0.0
	while not r.finished and t < seconds_cap:
		r._process(dt)
		t += dt
	return t

func timing() -> void:
	var rec: Dictionary = {"gun": 0, "base": 26.0, "value": 26.0 * 1.2 + 16.0, "power": 4.0, "support": 1.0, "number": (26.0 * 1.2 + 16.0) * 4.0,
		"steps": [{"id": "lone", "op": "×", "v": 1.2, "after": 31.2}, {"id": "warhead", "op": "+", "v": 16.0, "after": 47.2}]}
	rec.value = 47.2
	rec.number = 47.2 * 4.0
	var done: Array = []
	var r = RunReceipt.new()
	r.setup(null, rec, false, 1.0, true, func(): done.append(1))
	var t: float = play(r, 10.0)
	check(done.size() == 1 and t >= .8 and t <= 1.3, "a fight's receipt: about a second (%.2f s)" % t)
	check(is_equal_approx(r.shown_value, 188.8) and r.landed, "it lands on the total (%s)" % D.num_text(r.shown_value))
	r.free()
	var f = RunReceipt.new()
	f.setup(null, rec, true, 1.0, true, func(): pass)
	var tf: float = play(f, 10.0)
	check(tf >= 3.0 and tf <= 4.2, "a colossus's: 3-4 s (%.2f s)" % tf)
	f.free()
	var q = RunReceipt.new()
	q.setup(null, rec, true, 3.0, true, func(): pass)
	var tq: float = play(q, 10.0)
	check(tq <= tf / 3.0 + .05, "at the fight's speed x3: a third of it (%.2f s)" % tq)
	q.free()
	var m = RunReceipt.new()
	m.setup(null, rec, true, 1.0, false, func(): pass)
	check(m.landed and m.lit == m.tiles.size() - 1 and is_equal_approx(m.shown_value, 188.8), "reduced motion: only the total, at once")
	m.free()
	var k = RunReceipt.new()
	var kd: Array = []
	k.setup(null, rec, true, 1.0, true, func(): kd.append(1))
	k._process(.1)
	k.skip()
	check(k.landed and is_equal_approx(k.shown_value, 188.8) and kd.is_empty(), "a click: the total at once")
	k.skip()
	check(kd.size() == 1, "another: on")
	k.free()
	var tl: Array = RunReceipt.tiles_of(rec)
	check(tl.size() == 4 and str(tl[1].op) == "×1.2" and str(tl[2].op) == "+16" and str(tl[3].op) == "×4", "its lines: ×1.2, +16, ×4 (%s)" % str(tl.map(func(x): return x.op)))

func screen() -> void:
	RunSave.clear()
	var g = RunMain.new()
	g.test_mode = true
	g.ui_motion = false
	g.seed_value = 620
	root.add_child(g)
	await process_frame
	g.run.modules = ["warhead"]
	g.run.choose(int(g.run.choices()[0]))
	g.play_node()
	for i in 6000:
		g.sim.advance(1.0 / 60.0, false)
		if g.phase != "fight":
			break
	check(g.phase == "receipt" and is_instance_valid(g.receipt) and g.receipt.landed and not g.receipt_full, "a fight won: the receipt first (short, the total at once with reduced motion) (%s)" % g.phase)
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.pressed = true
	g._unhandled_input(ev)
	await process_frame
	check(g.phase == "cashout", "Space: on to the cash-out")
	g.queue_free()
	await process_frame
