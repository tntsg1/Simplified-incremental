extends SceneTree
# Ladder, chapter 1 slice (TODO 381): five small chips folded into their trunk, and two big upgrades
# (Twin Mount, High-Explosive Warhead) bought off the Defense Circuit. No UI.
const Combat = preload("res://scripts/combat.gd")
const Protocol = preload("res://scripts/protocol.gd")
const Data = preload("res://scripts/tech_tree_data.gd")
var failed: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + description)

func near(a: float, b: float) -> bool:
	return absf(a - b) <= absf(b) * 1e-6 + 1e-9

func run() -> void:
	var c = Combat.new()
	c.proto.reset([], 0)
	c.start_new(4262026)
	# The folded chips are gone from the board but still defined as cards.
	for id in ["high_explosive", "quick_load", "belt_feed", "volley", "wide_fuse"]:
		check(Data.row_of(id) < 0 and not id in Data.all_chips(), id + " is no longer a chip on the board")
		check(Protocol.folded(id), id + " is listed as folded")
	for id in ["twin_mount", "hi_ex"]:
		check(Data.row_of(id) >= 0 and Protocol.CARDS.has(id), id + " sits on the board")
	# Folded numbers follow the trunk level, free: the same thresholds the chips used to need.
	var base: float = c.proto.mult("dmg")
	c.levels.damage = 4
	check(near(c.Growth.fold_mult(c, "dmg"), 1.0), "damage 4: nothing folded yet")
	c.levels.damage = 5
	check(near(c.Growth.fold_mult(c, "dmg"), 1.2 * (1.0 + Protocol.RESONANCE)), "damage 5: High Explosive x1.2 (+ a card of resonance)")
	check(near(c.damage_multiplier(), pow(1.15, 5) * base * 1.2 * (1.0 + Protocol.RESONANCE)), "damage_multiplier carries the fold")
	c.levels.reload = 4
	var slow: float = c.Growth.theoretical_interval(c, 0)
	c.levels.reload = 5
	check(near(c.Growth.fold_mult(c, "rate"), 1.15), "reload 5: Quick Load x1.15")
	check(c.Growth.theoretical_interval(c, 0) < slow, "faster at reload 5")
	c.levels.reload = 15
	check(near(c.Growth.fold_mult(c, "rate"), 1.15 * 1.1), "reload 15: Belt Feed adds x1.10")
	check(near(c.Growth.fold_mult(c, "dmg"), 1.2 * 1.06 * pow(1.0 + Protocol.RESONANCE, 3.0)), "reload 15 also folds Belt Feed's damage")
	c.levels.reload = 25
	check(near(c.Growth.fold_mult(c, "rate"), 1.15 * 1.1 * 1.25), "reload 25: Volley Order adds x1.25")
	check(near(c.Growth.fold_sum(c, "turret"), 0.01), "reload 25: Volley Order's turret bonus")
	c.levels.area = 3
	check(near(c.Growth.fold_mult(c, "cover"), 1.25), "area 3: Wide Fuse x1.25")
	# A big upgrade: gated by its trunk level, priced on its own units, changes the guns.
	c.levels.damage = 2
	check("level" in Data.blockers(c, "hi_ex"), "High-Explosive Warhead waits for damage level 4")
	c.levels.damage = 4
	c.levels.reload = 2
	check(Data.blockers(c, "hi_ex").is_empty() and Data.blockers(c, "twin_mount").is_empty(), "the big upgrades open at damage 4 / reload 2")
	var units: float = float(Protocol.CARDS.twin_mount.units)
	var trunk_price: float = c.upgrade_cost(Data.upgrade_index(c, "reload")) * c.proto.mult("chipcost")
	check(near(Data.price(c, "twin_mount"), trunk_price * units), "Twin Mount costs its own units of the reload trunk price")
	var before_dmg: float = c.shot_damage(0)
	c.money = 1e30
	check(Data.buy(c, "twin_mount") and "twin_mount" in c.proto.held, "Twin Mount can be bought")
	c.calc.clear()
	check(c.proto.fx("twin") > 0.0, "Twin Mount raises the twin flag (two rounds per launcher)")
	check(c.shot_damage(0) > before_dmg * 1.2, "Twin Mount adds about 25% damage")
	var cover: int = c.coverage(0)
	check(Data.buy(c, "hi_ex"), "High-Explosive Warhead can be bought")
	c.calc.clear()
	check(c.coverage(0) > cover, "High-Explosive Warhead widens the blast")
	# Old saves: folded cards held by a save are dropped on load (no double count).
	var data: Dictionary = c.snapshot()
	data.protocol.held = ["quick_load", "high_explosive", "twin_mount", "ignite"]
	var restored = Combat.new()
	check(restored.restore(JSON.parse_string(JSON.stringify(data))), "an old save restores")
	check(restored.proto.held == ["twin_mount", "ignite"], "folded chips in an old save are dropped, the rest stay")
	print("LADDER_CHECK %d checks, %d failed" % [checks, failed])
	quit(1 if failed > 0 else 0)
