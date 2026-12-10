extends SceneTree

# TODO 484: the city's colossus (scale 0) never draws 迎击护甲 (brace) or 分裂护盾 (split); every other
# scale draws the whole pool. The second rule (rung 4) keeps to the same pool.

const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunSave = preload("res://scripts/run/run_save.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN484C ", "ok " if ok else "FAIL ", what)

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	check(D.rule_pool(0).size() == D.RULE_POOL.size() - 2 and not "brace" in D.rule_pool(0) and not "split" in D.rule_pool(0), "the city's pool: six rules, no brace, no split")
	check(D.rule_pool(1) == D.RULE_POOL and D.rule_pool(9) == D.RULE_POOL, "every other scale: the whole pool")
	var city_bad: int = 0
	var city_seen: Dictionary = {}
	var later: Dictionary = {}
	var second_bad: int = 0
	for k in 400:
		var s = RunState.new()
		s.start(484000 + k, "standard", 4 if k % 2 == 0 else 0)
		city_seen[s.rule] = true
		if s.rule in D.CITY_RULES_OFF or s.rule2 in D.CITY_RULES_OFF:
			city_bad += 1
		if s.rule2 != "" and (s.rule2 == s.rule or D.rules_clash(s.rule, s.rule2)):
			second_bad += 1
		s.round_index = 1
		s.roll_rule()
		later[s.rule] = true
	check(city_bad == 0, "400 runs: the city never draws brace or split, first or second rule (%d)" % city_bad)
	check(city_seen.size() == 6, "the city draws all six others (%s)" % str(city_seen.keys()))
	check(later.has("brace") and later.has("split"), "scale 1 still draws brace and split")
	check(second_bad == 0, "the second rule: never the first, never a clash")
	print("RUN484C failures=", failures)
	quit(1 if failures > 0 else 0)
