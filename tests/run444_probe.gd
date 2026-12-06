extends SceneTree
# TODO 444 expedition: a bot plays whole runs headless (no screen), so the fight lengths, the core's
# losses and the boss timings can be tuned. Args: <strategy> <route: 0 random, 1 elites, 2 no elites> [seed] [noaim]
# Strategies: plain (never picks), random, rod (lone + focus + rod), shard (shotgun + chain +
# overclock), well (well + lens + missile), mixed (best damage per pick).
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const CityBoss = preload("res://scripts/city_boss.gd")
var aim: bool = true

const PREFS := {
	"rod": ["w1", "lone", "focus", "u1", "warhead", "salvo", "overclock", "repair"],
	"shard": ["w4", "chain", "overclock", "u4", "warhead", "w0", "u0", "repair"],
	"well": ["w3", "lens", "w0", "u3", "u0", "chain", "overclock", "repair"],
	"mixed": ["u0", "u1", "u4", "u3", "w1", "w4", "warhead", "overclock", "focus", "chain", "repair"],
	"plain": [],
}

var strategy: String = "mixed"
var skips: int = 0
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	call_deferred("run_all")

func key(card: Dictionary) -> String:
	match str(card.type):
		"weapon":
			return "w%d" % int(card.idx)
		"upgrade":
			return "u%d" % int(card.idx)
		"module":
			return str(card.id)
	return "repair"

func choose(cards: Array) -> int:
	if strategy == "plain" or cards.is_empty():
		return -1
	if strategy == "random":
		return rng.randi() % cards.size()
	var prefs: Array = PREFS[strategy]
	var best: int = -1
	var rank: int = 999
	for i in cards.size():
		var r: int = prefs.find(key(cards[i]))
		if r >= 0 and r < rank:
			rank = r
			best = i
	return best if best >= 0 else 0

func fight(sim, run) -> Dictionary:
	var b: Dictionary = run.current()
	var boss_fight: bool = str(b.kind) == "boss"
	if boss_fight:
		sim.start_boss_fight()
	else:
		sim.start_fight(b)
	var result := {}
	var cb := func(won: bool, crashed: bool): result.merge({"won": won, "crashed": crashed})
	sim.fight_over.connect(cb)
	var t: float = 0.0
	var hp0: float = run.hp
	var skills_t: float = 0.0
	while result.is_empty() and t < 400.0:
		sim.advance(1.0 / 60.0, false)
		t += 1.0 / 60.0
		skills_t += 1.0 / 60.0
		if aim and boss_fight:
			# A player who answers the fissure: aim and hold on it while the rain charges.
			var boss: Dictionary = sim.boss_actor()
			if not boss.is_empty() and CityBoss.charging(sim) and CityBoss.available(boss) and float(boss.rift_hp) > 0.0:
				var at: Vector2 = CityBoss.point(boss)
				if sim.priority_id != int(boss.id) or not bool(boss.rift_selected):
					sim.select_target(at)
				sim.city_aim_point = at
				sim.city_aim_held = true
			else:
				sim.city_aim_held = false
		if skills_t > 1.0:
			skills_t = 0.0
			for s in run.skills():
				sim.cast_run_skill(s)
	sim.fight_over.disconnect(cb)
	result.merge({"t": t, "lost": hp0 - run.hp, "hp": run.hp, "kind": str(b.kind), "zone": int(b.zone), "clean": run.hp >= hp0 - .01})
	return result

func shop(run, sim) -> void:
	for pass_i in 4:
		var cards: Array = []
		for s in run.shop:
			cards.append(s.card if not bool(s.sold) and not s.card.is_empty() else {"type": "none"})
		var c: int = choose(cards)
		if c < 0 or str(cards[c].type) == "none" or run.money < run.price_now(cards[c]):
			break
		run.buy(c, 0 if run.needs_slot(cards[c]) else -1)
	sim.sync_loadout()

func run_all() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	strategy = args[0] if args.size() > 0 else "mixed"
	skips = int(args[1]) if args.size() > 1 else 0
	var seed_value: int = int(args[2]) if args.size() > 2 else 7
	aim = not (args.size() > 3 and args[3] == "noaim")
	rng.seed = seed_value
	var run = RunState.new()
	run.start(seed_value)
	var sim = RunCombat.new()
	sim.setup_run(run)
	while not run.over:
		if run.round_over():
			run.open_round()
		var ch: Array = run.choices()
		var pick: int = int(ch[rng.randi() % ch.size()])
		for i in ch:
			var elite: bool = str(run.path[i].kind) == "big"
			if (skips == 1 and elite) or (skips == 2 and not elite):
				pick = int(i)
		run.choose(pick)
		var r: Dictionary = fight(sim, run)
		print("RUNPROBE R%d %-5s t=%5.1f lost=%4.1f hp=%5.1f%s" % [run.round_index + 1, r.kind, r.t, r.lost, r.hp, (" crashed=%s rule=%s leaks=%s" % [str(r.get("crashed", false)), run.rule, str(sim.loss_log)]) if r.kind == "boss" else ""])
		sim.loss_log.clear()
		if not bool(r.get("won", false)):
			run.over = true
			break
		run.fight_won(bool(r.clean), bool(r.get("crashed", false)))
		if run.over:
			break
		shop(run, sim)
	var guns: Array = []
	for w in run.weapons:
		guns.append("%s%d" % [D.WEAPONS[int(w.idx)].name, int(w.level)])
	print("RUNPROBE END strategy=%s won=%s round=%d fights=%d hp=%.0f money=%d guns=%s modules=%s" % [strategy, str(run.won), run.round_index + 1, int(run.stats.fights), run.hp, run.money, ",".join(guns), ",".join(run.modules)])
	quit()
