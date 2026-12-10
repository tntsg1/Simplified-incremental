extends SceneTree
# TODO 462: each gun alone (Lv3, the same two chips) side by side: the city's colossus (kill time,
# damage per second, player keeps it picked) and a plain Earth-orbit fight (time, core lost).
# Headless; prints only. Args: <gun index>
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")

func _initialize() -> void:
	call_deferred("run")

func make(idx: int, sd: int, scale: int):
	var s = RunState.new()
	s.start(sd)
	s.round_index = scale
	if scale > 0:
		s.open_round()
	s.rewinds = 0
	s.weapons = [{"idx": idx, "level": 3}]
	s.modules = ["warhead", "full"]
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
	var idx: int = int(OS.get_cmdline_user_args()[0])
	var bt: float = 0.0
	var dps: float = 0.0
	var pt: float = 0.0
	var lost: float = 0.0
	for sd in [21, 22]:
		var s = make(idx, sd, 0)
		var sim = RunCombat.new()
		sim.setup_run(s)
		s.rule = "jam"
		s.step = D.PATH_LAYERS.size()
		s.choose(s.path.size() - 1)
		sim.start_boss_fight()
		var r: Array = fight(sim, true, 80.0)
		var total: float = 0.0
		for w in sim.fight_damage:
			total += float(sim.fight_damage[w])
		bt += float(r[0]) / 2.0
		dps += total / maxf(.1, float(r[0])) / 2.0
		s = make(idx, sd, 1)
		sim = RunCombat.new()
		sim.setup_run(s)
		var node: Dictionary = s.path[3]
		node.kind = "small"
		s.chosen = 3
		s.step = int(node.step)
		s.on_fight_start()
		var hp0: float = s.hp
		sim.start_fight(node)
		pt += float(fight(sim, false, 120.0)[0]) / 2.0
		lost += (hp0 - s.hp) / 2.0
	print("GUN %d %s | 城市Boss %.1fs dps=%.0f | 地球轨道普通战 %.1fs 掉血 %.0f" % [idx, D.WEAPONS[idx].name, bt, dps, pt, lost])
	quit()
