extends SceneTree
# Chapters 7-10 balance, fast: the logic_check bot (same autobuy, no weak points, no overload)
# plays from the start of chapter 7 and reports its failures per chapter. The chapter 7 start
# is the bot's own, saved once per seed by a full run ("save"), so tuning loops take minutes.
# Usage: -s res://tests/late_balance_probe.gd -- save|probe <dir> [seed...]
const Combat = preload("res://scripts/combat.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = args[0]
	var dir: String = args[1]
	var seeds: Array[int] = []
	for i in range(2, args.size()):
		seeds.append(int(args[i]))
	if seeds.is_empty():
		seeds = [4262026, 9294, 71491]
	var all: Array[int] = [0, 0, 0, 0]
	# Tuning trials: SG_LATE_HP / SG_LATE_BOSS = four comma-separated multipliers for chapters 7-10.
	for pair in [["SG_LATE_HP", "LATE_HP"], ["SG_LATE_BOSS", "LATE_BOSS"]]:
		var env: String = OS.get_environment(pair[0])
		if env != "":
			var arr: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
			for v in env.split(","):
				arr.append(float(v))
			if pair[1] == "LATE_HP":
				Combat.LATE_HP = arr
			else:
				Combat.LATE_BOSS = arr
			print("TRIAL ", pair[1], "=", arr)
	for seed_value in seeds:
		var path: String = "%s/late_start_%d.json" % [dir, seed_value]
		var c = Combat.new()
		c.start_new(seed_value)
		if mode == "save8":
			# From the chapter 7 start to the chapter 9 start (chapters 7-8 as tuned now).
			c.restore(JSON.parse_string(FileAccess.get_file_as_string(path)))
			drive(c, 8, {})
			var f8 := FileAccess.open(path.replace("late_start", "late8_start"), FileAccess.WRITE)
			f8.store_string(JSON.stringify(c.snapshot()))
			f8.close()
			print("SAVED8 stage=", c.stage, " t=", snappedf(c.elapsed, .1))
			continue
		if mode == "probe8":
			path = path.replace("late_start", "late8_start")
		if mode == "save":
			drive(c, 6, {})
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_string(JSON.stringify(c.snapshot()))
			f.close()
			print("SAVED ", path, " t=", snappedf(c.elapsed, .1))
			continue
		c.restore(JSON.parse_string(FileAccess.get_file_as_string(path)))
		var fails: Dictionary = {}
		var t0: float = c.elapsed
		drive(c, 99, fails)
		var row: Array = []
		for s in range(6, 10):
			row.append(int(fails.get(s, 0)))
			all[s - 6] += int(fails.get(s, 0))
		print("LATE seed=", seed_value, " mode=", c.mode, " fails ch7-10=", row, " minutes=", snappedf((c.elapsed - t0) / 60.0, .1))
	if mode != "save":
		print("LATE_TOTAL per chapter (sum over seeds) ch7-10=", all, " average=", [all[0] / float(seeds.size()), all[1] / float(seeds.size()), all[2] / float(seeds.size()), all[3] / float(seeds.size())])
	quit()

var no_specials: bool = OS.get_environment("SG_NO_SPECIALS") != ""

func drive(c: RefCounted, stop_stage: int, fails: Dictionary) -> void:
	for tick in range(1800000):
		if tick % 120 == 0:
			autobuy(c)
		c.manual_held = not c.automation
		if not c.automation:
			var clicked: Dictionary = c.target_for_weapon()
			if not clicked.is_empty():
				c.priority_id = int(clicked.id)
		if c.stage >= stop_stage and c.mode == "wave":
			return
		if no_specials:
			c.special_clock = 999.0
		if c.mode == "failed":
			print("FAIL stage=", c.stage, " wave=", c.wave, " leaks=", c.leaks)
			fails[c.stage] = int(fails.get(c.stage, 0)) + 1
			if int(fails[c.stage]) >= 8:
				return
			c.retry()
		if c.mode == "victory":
			return
		c.advance(1.0 / 60, false)

func autobuy(c: RefCounted) -> void:
	# Same as tests/logic_check.gd.
	if c.automation_available():
		c.buy_automation()
	if c.stage > 0 and not c.owned[c.stage] and not c.buy_weapon():
		return
	for slot in range(c.BODIES[c.stage].size()):
		if not c.body_converted_at(c.stage, slot) and c.money >= c.body_cost():
			c.convert_body(slot)
	var reserve: float = 200 if c.stage == 0 and not c.automation and c.wave >= 5 else 0
	for purchase in range(60):
		var best: int = -1
		var score: float = 0
		for i in range(c.catalog.upgrades.size()):
			var u: Resource = c.catalog.upgrades[i]
			if c.stage < int(u.unlock_stage) or bool(u.retired):
				continue
			var cost: float = c.upgrade_cost(i)
			if cost > c.money - reserve:
				continue
			var level: int = c.levels[u.key]
			var weight: float = 0
			match u.key:
				"damage": weight = 1.0
				"reload": weight = 1.25 if level < 30 else .8
				"speed": weight = .2 if level < 3 + c.stage * 4 else 0
				"crit": weight = .23 if level < 25 else .06
				"area": weight = .65 if level < c.stage * 12 else .12
				"pierce": weight = .24 if level < c.stage * 6 else .08
				"targets": weight = .3 if level < 30 else .12
				"turrets": weight = .9
			if weight / cost > score:
				score = weight / cost
				best = i
		if best < 0:
			break
		c.buy_upgrade(best)
