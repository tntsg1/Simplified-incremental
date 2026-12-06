extends SceneTree
# TODO 457: the build lines side by side on the city's colossus (scale 1), the same spend for
# each: three guns whose levels add up to 7, five chips (the line's core, then general ones). The
# player keeps the colossus picked (priority), as one would. Prints the boss kill time (75 s
# window), damage per second, and a plain fight's clearing time. Headless; prints only.
# Args: [first build] [last build] (indices, to split a long run) [boss rule, default jam].
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")

const BUILDS := [
	["无模块", [[0, 3], [4, 2], [1, 2]], [], {}],
	["单体爆发", [[1, 3], [0, 2], [4, 2]], ["opener", "scope", "focus", "warhead", "full"], {}],
	["回响", [[4, 3], [0, 2], [1, 2]], ["warhead", "echo", "resonator", "parallel", "full"], {}],
	["引力", [[0, 3], [3, 2], [4, 2]], ["gravshot", "warhead", "lens", "aftershock", "chain"], {}],
	# (the growing chips as after three fights: three clean wins, three marked kills, two chips sold,
	# three 4-point chips eaten)
	["滚雪球", [[0, 3], [4, 2], [1, 2]], ["bounty", "scrap", "streak", "warhead", "full"], {"bounty": 3.0 * D.BOUNTY_STEP, "scrap": 2.0 * D.SCRAP_STEP, "streak": 3.0 * D.STREAK_STEP}],
	["吃钱", [[0, 3], [4, 2], [1, 2]], ["warhead", "actuary", "bonds", "capacitor", "full"], {"money": 40}],
	["吞噬", [[0, 3], [4, 2], [1, 2]], ["relay", "devour", "warhead", "overclock", "full"], {"devour": 3.0 * 2.0 * 2.0}],
]
const SEEDS := [21, 22]

func _initialize() -> void:
	call_deferred("run")

func make(b: Array, seed_value: int):
	var s = RunState.new()
	s.start(seed_value)
	s.round_index = 0
	s.rewinds = 0
	s.weapons = []
	for w in b[1]:
		s.weapons.append({"idx": int(w[0]), "level": int(w[1])})
	s.modules = Array(b[2])
	var extra: Dictionary = b[3]
	for k in extra:
		if k == "money":
			s.money = int(extra[k])
		else:
			RM.state(s, k).grow = float(extra[k])
	return s

func fight(sim, boss: bool, limit: float) -> Array:
	var over: Array = []
	var cb := func(won, _c): over.append(won)
	sim.fight_over.connect(cb)
	var t: float = 0.0
	while over.is_empty() and t < limit:
		if boss:
			var bo: Dictionary = sim.boss_actor()
			sim.priority_id = int(bo.id) if not bo.is_empty() else -1
		sim.advance(1.0 / 60.0, false)
		t += 1.0 / 60.0
	sim.fight_over.disconnect(cb)
	return [t, not over.is_empty() and bool(over[0])]

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var lo: int = int(args[0]) if args.size() > 0 else 0
	var hi: int = int(args[1]) if args.size() > 1 else BUILDS.size() - 1
	var rule: String = args[2] if args.size() > 2 else "jam"
	for bi in range(lo, hi + 1):
		var b: Array = BUILDS[bi]
		var boss_t: Array = []
		var plain_t: Array = []
		var dps: Array = []
		var wins: int = 0
		for sd in SEEDS:
			var s = make(b, sd)
			var sim = RunCombat.new()
			sim.setup_run(s)
			var node: Dictionary = s.path[4]
			node.kind = "small"
			s.chosen = 4
			s.on_fight_start()
			sim.start_fight(node)
			plain_t.append(float(fight(sim, false, 120.0)[0]))
			s = make(b, sd)
			sim = RunCombat.new()
			sim.setup_run(s)
			s.rule = rule
			s.step = D.PATH_LAYERS.size()
			s.choose(s.path.size() - 1)
			sim.start_boss_fight()
			var r: Array = fight(sim, true, 80.0)
			var total: float = 0.0
			for w in sim.fight_damage:
				total += float(sim.fight_damage[w])
			boss_t.append(float(r[0]))
			dps.append(total / maxf(.1, float(r[0])))
			if bool(r[1]):
				wins += 1
		var avg := func(a: Array) -> float:
			var x: float = 0.0
			for v in a:
				x += float(v)
			return x / maxf(1, a.size())
		print("PROBE [%s] %s | Boss %.1fs (%d/%d 胜) dps=%.0f | 普通战 %.1fs" % [rule, b[0], avg.call(boss_t), wins, SEEDS.size(), avg.call(dps), avg.call(plain_t)])
	quit()
