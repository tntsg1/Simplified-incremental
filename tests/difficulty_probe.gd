extends SceneTree
# Whole-campaign difficulty probe for the "strong player" (the user's own style): spends the
# moment it can (Circuit chips cheapest first, then trunks by the balanced route), fires the
# ultimate when charged, no overload or weak points. Reports per chapter: failures (and where),
# minutes, how much of the wave the threats got deep (8-9 should be a crush), the share of the
# Circuit's open chips lit at the chapter's end, and the money left over in trunk prices.
# Usage: -s res://tests/difficulty_probe.gd -- <doom> <none|user> <seed> [last_chapter] [strong|weak]
#   weak = a less sharp player: no ultimate, and at most one Circuit chip every 20 s.
#   nodes "user" = the star chart of the user's profile (34 nodes, copied into USER_NODES).
# Chapter-by-chapter tuning: SG_FROM = a snapshot to start from (instead of a new campaign),
# SG_SAVE = a path prefix; the run saves <prefix>_<chapter>.json as each chapter begins.
const Combat = preload("res://scripts/combat.gd")
const Route = preload("res://tests/purchase_route.gd")
const Data = preload("res://scripts/tech_tree_data.gd")
const Protocol = preload("res://scripts/protocol.gd")

const USER_NODES: Array = ["core", "e_cash", "e_auto", "e_eco", "e_cost", "e_turret", "u_charge", "p_reroll", "f_dmg1", "f_crit", "a_glow1", "f_dmg2", "f_start", "f_dmg3", "a_glow2", "u_warm", "u_time", "t_cal1", "t_post", "d_armor1", "u_first", "u_warm2", "u_refund", "u_charge3", "u_time3", "d_weaken1", "b_grav1", "a_lens", "a_dust", "a_wreck", "a_dawn", "a_echo", "a_wreck2", "c_print1"]

var c
var fails: Dictionary = {}      # stage -> [where...]
var deep: Dictionary = {}       # "stage:wave" -> [deep samples, samples, health lost]
var report: Array = []
var weak: bool = false
var chip_wait: float = 0.0
var low: Dictionary = {}        # "stage:wave" -> lowest defense health in that wave
var boss_t0: float = -1.0       # when the current colossus attempt began
var boss_frac: float = 1.0      # its health share, sampled through the fight
var boss_left: float = 0.0      # the most health it kept at a failed attempt

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var doom: int = int(args[0]) if args.size() > 0 else 0
	var nodes: String = args[1] if args.size() > 1 else "none"
	var seed_value: int = int(args[2]) if args.size() > 2 else 4262026
	var last: int = int(args[3]) - 1 if args.size() > 3 else 9
	weak = args.size() > 4 and args[4] == "weak"
	# Tuning trials: SG_TABLE = a difficulty table file (same shape as data/difficulty.json).
	if OS.get_environment("SG_TABLE") != "":
		Combat.load_difficulty(OS.get_environment("SG_TABLE"))
		print("TRIAL table=", OS.get_environment("SG_TABLE"))
	c = Combat.new()
	var owned_nodes: Array = USER_NODES.duplicate() if nodes == "user" else ["core"]
	c.proto.reset(owned_nodes, doom)
	c.start_new(seed_value)
	var from: String = OS.get_environment("SG_FROM")
	if from != "":
		if not c.restore(JSON.parse_string(FileAccess.get_file_as_string(from))):
			print("PROBE_BAD_SNAPSHOT ", from)
			quit(1)
			return
	var save_prefix: String = OS.get_environment("SG_SAVE")
	var saved_stage: int = c.stage if from != "" else -1
	var stopping: bool = false
	var chapter_t0: float = c.elapsed
	var last_mode: String = c.mode
	var last_health: float = c.health
	var fight_mode: String = c.mode
	for tick in range(30000000):
		if tick % 60 == 0 and c.mode in ["wave", "boss", "intermission"]:
			spend()
		c.manual_held = not c.automation
		if not c.automation:
			var t: Dictionary = c.target_for_weapon()
			if not t.is_empty():
				c.priority_id = int(t.id)
		if c.ultimate_ready() and not weak:
			c.fire_ultimate()
		if save_prefix != "" and c.mode == "wave" and c.stage != saved_stage:
			saved_stage = c.stage
			var f := FileAccess.open("%s_%d.json" % [save_prefix, c.stage + 1], FileAccess.WRITE)
			f.store_string(JSON.stringify(c.snapshot()))
			f.close()
			if stopping:
				break  # the next chapter's opening snapshot is saved
		if c.mode == "boss":
			if boss_t0 < 0.0:
				boss_t0 = c.elapsed
			var b: Dictionary = c.boss_actor()
			if not b.is_empty():
				boss_frac = float(b.hp) / maxf(1.0, c.boss_max_hp())
		if c.mode == "failed":
			var where: String = "B" if fight_mode == "boss" else str(c.wave)
			if where == "B":
				boss_left = maxf(boss_left, boss_frac)
				boss_t0 = -1.0
			if not fails.has(c.stage):
				fails[c.stage] = []
			fails[c.stage].append(where)
			c.retry()
		# After four failures in a chapter the bot is carried through it (no breach damage, the
		# colossus falls), so the failures still count and the chapters after it are measured.
		if fails.get(c.stage, []).size() >= 4 and c.mode in ["wave", "boss"]:
			c.health = 100.0
			if c.mode == "boss":
				var boss: Dictionary = c.boss_actor()
				if not boss.is_empty() and float(boss.age) > float(boss.lifetime) * .9:
					boss.hp = minf(float(boss.hp), 1.0)
		if tick % 6 == 0 and c.mode == "wave":
			sample()
		if c.mode in ["wave", "boss"]:
			var lk: String = "%d:%s" % [c.stage, "B" if c.mode == "boss" else str(c.wave)]
			# A carried wave says nothing about its toughness: -1.
			low[lk] = -1.0 if fails.get(c.stage, []).size() >= 4 else minf(float(low.get(lk, 100.0)), c.health)
		if c.mode == "wave" and c.health < last_health:
			var key: String = "%d:%d" % [c.stage, c.wave]
			if deep.has(key):
				deep[key][2] += last_health - c.health
		last_health = c.health
		if c.mode in ["wave", "boss"]:
			fight_mode = c.mode
		c.advance(1.0 / 60, false)
		if last_mode == "boss" and c.mode in ["transition", "victory"]:
			chapter_done(c.stage if c.mode == "victory" else c.stage, (c.elapsed - chapter_t0) / 60.0)
			chapter_t0 = c.elapsed
			if c.mode == "victory":
				break
			if c.chapter_log.size() > 0 and int(c.chapter_log[-1].stage) >= last:
				if save_prefix == "":
					break
				stopping = true
		last_mode = c.mode
		if c.mode == "victory":
			break
	print("PROBE_DONE doom=%d nodes=%s seed=%d minutes=%.1f" % [doom, nodes, seed_value, c.elapsed / 60.0])
	quit()

func sample() -> void:
	# How deep the threats get: a sample is "deep" when any non-boss threat is past half its run.
	var key: String = "%d:%d" % [c.stage, c.wave]
	if not deep.has(key):
		deep[key] = [0, 0, 0.0]
	var worst: float = 0.0
	for e in c.enemies:
		if not bool(e.dead) and not bool(e.get("boss", false)):
			worst = maxf(worst, float(e.age) / maxf(.01, float(e.lifetime)))
	deep[key][1] += 1
	if worst > .5:
		deep[key][0] += 1

func chapter_done(stage_index: int, minutes: float) -> void:
	# The chapter just finished is the one before the transition moved on.
	var s: int = int(c.chapter_log[-1].stage) if c.chapter_log.size() > 0 else stage_index
	var lit: int = 0
	var open: int = 0
	for id in Data.all_chips():
		if available(id):
			open += 1
			if Data.owned(c, id):
				lit += 1
	var waves: Array = []
	var lows: Array = []
	var lowest: float = 100.0
	for w in range(1, 11):
		var d: Array = deep.get("%d:%d" % [s, w], [0, 1, 0.0])
		waves.append("%d%%%s" % [int(100.0 * d[0] / maxf(1, d[1])), "!" if float(d[2]) > 0.0 else ""])
	for w in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "B"]:
		var h: float = float(low.get("%d:%s" % [s, w], 100.0))
		lows.append(str(int(h)))
		lowest = minf(lowest, h)
	var cheapest: float = INF
	for i in range(c.catalog.upgrades.size()):
		var u: Resource = c.catalog.upgrades[i]
		if c.stage >= int(u.unlock_stage) and not bool(u.retired):
			cheapest = minf(cheapest, c.upgrade_cost(i))
	var f: Array = fails.get(s, [])
	# The colossus's share of its window, in the attempt that downed it.
	var boss_ratio: float = (c.elapsed - boss_t0) / maxf(1.0, float(c.catalog.stages[s].boss_window)) if boss_t0 >= 0.0 else 0.0
	print("CH %2d fails=%d %s min=%.1f chips=%d/%d left=%.1f deep=%s low=%d [%s] boss=%.2f bleft=%.2f breaks=%s" % [s + 1, f.size(), str(f), minutes, lit, open, log(maxf(1.0, c.money / maxf(1.0, cheapest))) / log(10.0), " ".join(waves), int(lowest), " ".join(lows), boss_ratio, boss_left, "%d/%d" % [int(c.chapter_log[-1].get("breaks", 0)), int(c.chapter_log[-1].get("bigs", 0))] if c.chapter_log.size() > 0 else "-"])
	boss_t0 = -1.0
	boss_left = 0.0

func available(id: String) -> bool:
	# A chip counts once its trunk (or its parents' trunks) has opened.
	var r: int = Data.row_of(id)
	if r >= 0:
		return Data.trunk_open(c, str(Data.ROWS[r].trunk))
	var b: Dictionary = Data.bridge(id)
	if not b.is_empty():
		for parent in b.from:
			if not Data.trunk_open(c, str(Data.ROWS[Data.row_of(str(parent))].trunk)):
				return false
		return true
	return true

func spend() -> void:
	# Chips first, cheapest first (the user lights the Circuit as soon as it can), then trunks.
	# The weaker player lights one chip every 20 s at most.
	chip_wait -= 1.0
	for round in range(1 if weak else 40):
		if weak and chip_wait > 0.0:
			break
		var best: String = ""
		var best_price: float = INF
		for id in Data.all_chips():
			if Data.owned(c, id) or not Protocol.CARDS.has(id) or not Data.blockers(c, id).is_empty():
				continue
			var p: float = Data.price(c, id)
			if p <= c.money and p < best_price:
				best = id
				best_price = p
		if best == "" or not Data.buy(c, best):
			break
		chip_wait = 20.0
	Route.buy(c, "balanced")
