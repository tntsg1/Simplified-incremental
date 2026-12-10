extends SceneTree
# TODO 462 (city wall): one loadout, as the bots reach the city's colossus, against it with its
# health scaled by k. Prints the outcome, time and the core lost. Headless; prints only.
# Args: <label> <guns "0:4,2:3"> <chips "warhead,full" or -> <k> [streak grow]
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var k: float = float(a[3])
	var wins: int = 0
	var lost: float = 0.0
	var tt: float = 0.0
	for sd in [5, 6, 7]:
		var s = RunState.new()
		s.start(sd)
		s.weapons = []
		for g in a[1].split(","):
			var p: PackedStringArray = g.split(":")
			s.weapons.append({"idx": int(p[0]), "level": int(p[1])})
		s.modules = [] if a[2] == "-" else Array(a[2].split(","))
		if s.has("streak"):
			RM.state(s, "streak").grow = 1.0
		s.money = 6
		var sim = RunCombat.new()
		sim.setup_run(s)
		s.step = D.PATH_LAYERS.size()
		s.choose(s.path.size() - 1)
		var hp0: float = s.hp
		sim.start_boss_fight()
		var b: Dictionary = sim.boss_actor()
		b.hp = float(b.hp) * k
		var over: Array = []
		sim.fight_over.connect(func(won, _c): over.append(won))
		var t: float = 0.0
		while over.is_empty() and t < 300.0:
			var bo: Dictionary = sim.boss_actor()
			if not bo.is_empty() and sim.priority_id < 0:
				sim.priority_id = int(bo.id)
			sim.advance(1.0 / 60.0, false)
			t += 1.0 / 60.0
		if not over.is_empty() and bool(over[0]):
			wins += 1
		lost += (hp0 - float(sim.health)) / 3.0
		tt += t / 3.0
	print("CITY k=%.2f %s | %d/3 胜 | %.0fs | 掉血 %.0f" % [k, a[0], wins, tt, lost])
	quit()
