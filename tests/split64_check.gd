extends SceneTree
# TODO 399 v2 step 6.4: split breakthroughs. Each direction's energy passing 10 / 40 / 160 / 640 is a
# breakthrough: firepower x1.1 more, research +25% more, autonomy needs -10% more, per step.
# Headless.
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("SPLIT64 ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var c := Combat.new()
	c.start_new(4)
	c.stage = 5
	c.nodes = {"0": 12, "1": 12, "2": 12, "3": 12, "4": 12}
	var e: float = Civ.energy(c)
	check(e > 200.0, "a grown network (%.0f energy)" % e)
	c.energy_split = [9.0 / e, 0.0, 1.0 - 9.0 / e]
	var f9: float = Civ.fire_mult(c)
	check(Civ.split_tier(c, 0) == 0 and is_equal_approx(Civ.next_tier_at(c, 0), 10.0), "9 energy to firepower: no breakthrough yet, next at 10")
	c.energy_split = [10.0 / e, 0.0, 1.0 - 10.0 / e]
	var f10: float = Civ.fire_mult(c)
	check(Civ.split_tier(c, 0) == 1 and f10 / f9 > 1.09, "10 energy: the first breakthrough, firepower jumps ~10%% (%.3f)" % (f10 / f9))
	c.energy_split = [160.0 / e, 0.0, 1.0 - 160.0 / e]
	check(Civ.split_tier(c, 0) == 3, "160 energy: three breakthroughs")
	c.energy_split = [0.0, 40.0 / e, 1.0 - 40.0 / e]
	check(Civ.split_tier(c, 1) == 2 and Civ.split_tier(c, 2) >= 3, "40 to research: two steps; the rest to autonomy")
	check(is_equal_approx(Civ.module_need(c, "autobig"), 8.0 * .7), "V3.0.1: autonomy has no breakthroughs (auto big needs 8, less only the oort node's 30%)")
	var spare: float = Civ.autonomy_surplus(c)
	check(spare > 0.0 and absf(Civ.autonomy_body_rate(c) - (1.0 + .05 * log(1.0 + spare) / log(2.0))) < .0001, "its spare energy (%.0f) speeds the bodies: x%.3f" % [spare, Civ.autonomy_body_rate(c)])
	c.energy_split = [1.0, 0.0, 0.0]
	check(is_equal_approx(Civ.autonomy_body_rate(c), 1.0), "no autonomy share: no body bonus")
	c.energy_split = [0.0, 40.0 / e, 1.0 - 40.0 / e]
	c.energy_split = [1.0, 0.0, 0.0]
	check(Civ.split_tier(c, 1) == 0 and is_equal_approx(Civ.research_rate(c), 0.0), "nothing to research: no research, no step")
	print("SPLIT64 failures=%d" % failures)
	quit()
