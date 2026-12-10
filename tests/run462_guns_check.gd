extends SceneTree
# TODO 462 (second batch): the four chapter guns in the expedition — fired by the classic code,
# through the chips, judged by the heavy-armour line, on sale like the others. Headless.
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN462G ", "ok " if ok else "FAIL ", what)

func fight_with(idx: int, seconds: float, mods: Array = []) -> Array:
	var s = RunState.new()
	s.start(40 + idx)
	s.weapons = [{"idx": idx, "level": 1}]
	s.modules = mods
	var sim = RunCombat.new()
	sim.setup_run(s)
	var fed: Array = []
	sim.module_feed.connect(func(id, gun, _op, _v): if gun == idx: fed.append(id))
	var throws: Array = []
	sim.fired.connect(func(i, _a, _b, _c): if i == idx: throws.append(sim.elapsed))
	sim.start_fight(s.path[0])
	for i in int(60 * seconds):
		sim.advance(1.0 / 60.0, false)
	return [s, sim, fed, throws]

func run() -> void:
	check(D.WEAPON_POOL.size() == 8 and [2, 5, 6, 9].all(func(i): return i in D.WEAPON_POOL), "four more guns in the pool")
	for i in [2, 5, 6, 9]:
		var w: Dictionary = D.WEAPONS[i]
		check(str(w.weak) != "" and int(w.price) == 6 and D.GUN_LOOK.has(i), "%s: a weakness, the guns' price, its own classic look" % w.name)
	var looks: Array = D.GUN_LOOK.values()
	check(looks.size() == 4 and not looks.has(Vector2i(0, 0)) and not looks.has(Vector2i(0, 1)) and not looks.has(Vector2i(0, 2)), "no look shared with the rooftop guns")
	for i in [2, 5, 6, 9]:
		var f: Array = fight_with(i, 14.0, ["warhead"])
		var sim = f[1]
		check(float(sim.source_damage.main) > 0.0 and f[3].size() >= 2, "%s fires the classic way and lands (dealt %.0f, %d shots)" % [D.WEAPONS[i].name, float(sim.source_damage.main), f[3].size()])
		check("warhead" in f[2], "%s: its shot runs through the chips" % D.WEAPONS[i].name)
	# The slingshot: one shot through the chips per throw, not one per beat while it circles.
	var fs: Array = fight_with(5, 9.0, ["warhead"])
	var feeds: int = fs[2].count("warhead")
	check(feeds <= fs[3].size() + 1 and fs[3].size() >= 1, "slingshot: the chips feed once a throw (%d feeds, %d throws)" % [feeds, fs[3].size()])
	var sim5 = fs[1]
	if sim5.sling.is_empty():
		sim5.advance(1.3, false)
	sim5.sling.age = float(sim5.sling.period) * .2
	check(not sim5.release_sling(), "slingshot: not before half a lap")
	sim5.sling.age = float(sim5.sling.period) * .6
	check(sim5.release_sling(), "slingshot: let go early after half a lap")
	# The breaker breaks its target apart.
	var f6: Array = fight_with(6, 14.0)
	check(f6[3].size() >= 3, "resonance breaker: pulses keep coming")
	# Heavy armour: the guns judged on their own blow.
	var s = RunState.new()
	s.start(2)
	s.rule = "armor"
	s.modules = []
	check(not RM.armor_short(s, 5), "slingshot: full three laps go through the city's armour (%.0f)" % (float(D.WEAPONS[5].dmg) * RM.armor_hit(5)))
	check(not RM.armor_short(s, 6), "resonance breaker: its break goes through (%.0f), the pulses would not" % (float(D.WEAPONS[6].dmg) * RM.armor_hit(6)))
	check(not RM.armor_short(s, 2) and not RM.armor_short(s, 9), "driver 48 and fold 40 x1.5 go through")
	s.round_index = 2
	check(RM.armor_short(s, 6) == (float(D.WEAPONS[6].dmg) * 13.0 * RM.armor_hit(6) < 378.0), "the inner planets: judged with the scale's power")
	# On sale.
	s = RunState.new()
	s.start(3)
	var cards: Array = s.weapon_cards()
	check([2, 5, 6, 9].all(func(i): return cards.any(func(c): return str(c.type) == "weapon" and int(c.idx) == i)), "the shop can offer all four")
	print("RUN462G done, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
