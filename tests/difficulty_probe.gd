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
#   SG_BIG = a factor on the big upgrades' price; SG_TRACE = print money and levels at every wave start.
#   The bot saves for an open big upgrade (twin_mount, hi_ex) and buys it first; a KILL line gives shots-to-kill.
const Combat = preload("res://scripts/combat.gd")
const Route = preload("res://tests/purchase_route.gd")
const Data = preload("res://scripts/tech_tree_data.gd")
const Protocol = preload("res://scripts/protocol.gd")

const USER_NODES: Array = ["core", "e_cash", "e_auto", "e_eco", "e_cost", "e_turret", "u_charge", "p_reroll", "f_dmg1", "f_crit", "a_glow1", "f_dmg2", "f_start", "f_dmg3", "a_glow2", "u_warm", "u_time", "t_cal1", "t_post", "d_armor1", "u_first", "u_warm2", "u_refund", "u_charge3", "u_time3", "d_weaken1", "b_grav1", "a_lens", "a_dust", "a_wreck", "a_dawn", "a_echo", "a_wreck2", "c_print1"]

var c
var fails: Dictionary = {}      # stage -> [where...]
var deep: Dictionary = {}       # "stage:wave" -> [deep samples, samples, health lost]
var kill_seen: Dictionary = {}  # threat id -> true once counted
var kills: Dictionary = {}      # "stage:wave" -> [sum of shots-to-kill, samples]: plain threats' toughness against the lead gun
var report: Array = []
var weak: bool = false
var chip_wait: float = 0.0
var low: Dictionary = {}        # "stage:wave" -> lowest defense health in that wave
var trace_wave: int = -1        # SG_TRACE: last wave printed
var boss_t0: float = -1.0       # when the current colossus attempt began
var boss_frac: float = 1.0      # its health share, sampled through the fight
var boss_left: float = 0.0      # the most health it kept at a failed attempt
# 6.3: time to kill, research flow, node growth, and the waves around each big upgrade.
var born: Dictionary = {}       # threat id -> [elapsed first seen, "stage:wave"]
var ttk: Dictionary = {}        # "stage:wave" -> [sum of seconds alive, count]
var big_at: Dictionary = {}     # stage -> [waves a big upgrade was bought in]
var r_earned: float = 0.0
var r_spent_big: float = 0.0
var r_spent_spec: float = 0.0
var r_last: float = 0.0
var r_idle: float = 0.0
var peak_seen: Dictionary = {}
var peak_born: Dictionary = {}   # peak threat id -> [first seen, "pack"/"van", stage]
var peak_life: Dictionary = {}   # "stage:kind" -> [sum seconds alive, count]
var peak_logged: Dictionary = {}         # seconds the research sat at or above the cheapest open specialisation

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var doom: int = int(args[0]) if args.size() > 0 else 0
	var nodes: String = args[1] if args.size() > 1 else "none"
	var seed_value: int = int(args[2]) if args.size() > 2 else 4262026
	var last: int = int(args[3]) - 1 if args.size() > 3 else 9
	weak = args.size() > 4 and args[4] == "weak"
	if OS.get_environment("SG_BIG") != "":
		Data.big_scale = float(OS.get_environment("SG_BIG"))
		print("TRIAL big price x", Data.big_scale)
	if OS.get_environment("SG_PEAK") != "":
		Combat.PEAK_SCALE = float(OS.get_environment("SG_PEAK"))
		print("TRIAL peak=", Combat.PEAK_SCALE)
	# Tuning trials: SG_TABLE = a difficulty table file (same shape as data/difficulty.json).
	if OS.get_environment("SG_TABLE") != "":
		Combat.load_difficulty(OS.get_environment("SG_TABLE"))
		print("TRIAL table=", OS.get_environment("SG_TABLE"))
	c = Combat.new()
	var owned_nodes: Array = USER_NODES.duplicate() if nodes == "user" else ["core"]
	c.proto.reset(owned_nodes, doom)
	c.start_new(seed_value)
	# SG_VAN_ULT=1: the ultimate is ready the moment a vanguard comes, and is fired at it (TODO 396).
	if OS.get_environment("SG_VAN_ULT") != "":
		c.peak_came.connect(func(kind, _from): if kind == "vanguard": c.ult_charge = 1.0)
	c.node_added.connect(func(st): print("NODE ch%d joins the network (energy %.1f)" % [st + 1, Civ.energy(c)]))
	c.vanguard_down.connect(func(_at, _bounty): print("VAN_DOWN ch%d at %.1f s into wave 7 · damage by source this wave: %s" % [c.stage + 1, c.wave_elapsed, str(c.wave_damage)]))
	if OS.get_environment("SG_NOSTACK") != "":
		c.Growth.stack_on = false
		print("STACK tax off (comparison build)")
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
	c.auto_push = true  # the bot pushes on as the old campaign did (players choose on the map)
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
		if OS.get_environment("SG_TRACE") != "" and c.mode == "wave" and c.wave != trace_wave:
			trace_wave = c.wave
			print("TRACE ch%d wave %d at %.0f s: money %.1f levels %s" % [c.stage + 1, c.wave, c.elapsed, c.money, str(c.levels)])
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
	# 6.3 calibration: as each peak threat appears, the player's nominal DPS against the wave's
	# plain-threat reference (100 x hp_scale): what a fixed peak curve has to match.
	for e in c.enemies:
		if e.has("peak") and not bool(e.dead) and not peak_seen.has(int(e.id)):
			peak_seen[int(e.id)] = true
			peak_born[int(e.id)] = [c.elapsed, "van" if e.has("vanguard") else "pack", c.stage]
			if not peak_logged.has(key):
				peak_logged[key] = true
				print("PEAK ch", c.stage + 1, " w", c.wave, " ", "van" if e.has("vanguard") else "pack", " hp ", float(e.base_hp), " ref ", 100.0 * c.hp_scale(), " dps ", c.nominal_dps(), " dps/ref ", c.nominal_dps() / (100.0 * c.hp_scale()))
	var peak_alive: Dictionary = {}
	for e in c.enemies:
		if e.has("peak") and not bool(e.dead):
			peak_alive[int(e.id)] = true
	for id in peak_born.keys():
		if not peak_alive.has(id):
			var pb: Array = peak_born[id]
			var pk: String = "%d:%s" % [int(pb[2]), pb[1]]
			if not peak_life.has(pk):
				peak_life[pk] = [0.0, 0]
			peak_life[pk][0] += c.elapsed - float(pb[0])
			peak_life[pk][1] += 1
			peak_born.erase(id)
	# Time to kill: plain threats, first seen to gone.
	var alive: Dictionary = {}
	for e in c.enemies:
		if bool(e.dead) or bool(e.get("boss", false)) or e.has("peak") or str(e.get("kind", "")) == "escort":
			continue
		alive[int(e.id)] = true
		if not born.has(int(e.id)):
			born[int(e.id)] = [c.elapsed, key]
	for id in born.keys():
		if not alive.has(id):
			var b: Array = born[id]
			if not ttk.has(b[1]):
				ttk[b[1]] = [0.0, 0]
			ttk[b[1]][0] += c.elapsed - float(b[0])
			ttk[b[1]][1] += 1
			born.erase(id)
	# Research: earned (rises not from a refund), and how long it sat unspent with a spec open.
	if c.research > r_last + 0.000001:
		r_earned += c.research - r_last
	r_last = c.research
	if c.protocol != "" and Civ.spec_reserve(c) > 0.0 and c.research >= Civ.spec_reserve(c):
		r_idle += 0.1

	# Shots to kill (best owned gun, one member): how many plain shots a normal threat takes this wave.
	var shot: float = 1.0
	for i in range(c.STAGE_COUNT):
		if c.owned[i]:
			shot = maxf(shot, c.shot_damage(i))
	if not kills.has(key):
		kills[key] = [0.0, 0]
	# Each threat counts once, in the wave it came in (stragglers from a peak wave stay out of the
	# next one), against the gun as it was then; the colossus's retinue stays out.
	for e in c.enemies:
		if kill_seen.has(int(e.id)) or bool(e.dead):
			continue
		kill_seen[int(e.id)] = true
		if not bool(e.get("boss", false)) and not bool(e.get("elite", false)) and not e.has("peak") and str(e.get("kind", "")) != "escort":
			kills[key][0] += float(e.unit_hp) / shot
			kills[key][1] += 1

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
			cheapest = minf(cheapest, c.upgrade_cost(i, c.Growth.LEVEL_STEP))
	var f: Array = fails.get(s, [])
	# The colossus's share of its window, in the attempt that downed it.
	var boss_ratio: float = (c.elapsed - boss_t0) / maxf(1.0, float(c.catalog.stages[s].boss_window)) if boss_t0 >= 0.0 else 0.0
	print("CH %2d fails=%d %s min=%.1f chips=%d/%d left=%.1f deep=%s low=%d [%s] boss=%.2f bleft=%.2f breaks=%s" % [s + 1, f.size(), str(f), minutes, lit, open, log(maxf(1.0, c.money / maxf(1.0, cheapest))) / log(10.0), " ".join(waves), int(lowest), " ".join(lows), boss_ratio, boss_left, "%d/%d" % [int(c.chapter_log[-1].get("breaks", 0)), int(c.chapter_log[-1].get("bigs", 0))] if c.chapter_log.size() > 0 else "-"])
	var shots: Array = []
	for w in range(1, 11):
		var k: Array = kills.get("%d:%d" % [s, w], [0.0, 0])
		shots.append("%.4f" % (float(k[0]) / float(k[1])) if int(k[1]) > 0 else "-")
	print("KILL %2d shots-to-kill by wave [%s]" % [s + 1, " ".join(shots)])
	var tt: Array = []
	for w in range(1, 11):
		var k2: Array = ttk.get("%d:%d" % [s, w], [0.0, 0])
		tt.append("%.1f" % (float(k2[0]) / float(k2[1])) if int(k2[1]) > 0 else "-")
	print("TTK %2d seconds-to-kill by wave [%s]" % [s + 1, " ".join(tt)])
	# Each big upgrade: mean TTK of the two waves after it over the two before (crush < 1).
	var crush: Array = []
	for w in big_at.get(s, []):
		var before: Array = []
		var after: Array = []
		for d in [1, 2]:
			var kb: Array = ttk.get("%d:%d" % [s, int(w) - d], [0.0, 0])
			var ka: Array = ttk.get("%d:%d" % [s, int(w) + d], [0.0, 0])
			if int(kb[1]) > 0:
				before.append(float(kb[0]) / float(kb[1]))
			if int(ka[1]) > 0:
				after.append(float(ka[0]) / float(ka[1]))
		if not before.is_empty() and not after.is_empty():
			var mb: float = 0.0
			var ma: float = 0.0
			for x in before:
				mb += x
			for x in after:
				ma += x
			crush.append("w%d:%.2f" % [int(w), (ma / after.size()) / (mb / before.size())])
	var lv: Array = []
	for key in c.nodes:
		lv.append("%s:%d" % [key, int(c.nodes[key])])
	var pl: Array = []
	for kind in ["pack", "van"]:
		var v: Array = peak_life.get("%d:%s" % [s, kind], [0.0, 0])
		pl.append("%s %.1fs" % [kind, float(v[0]) / float(v[1])] if int(v[1]) > 0 else kind + " -")
	print("LEVELS %2d %s" % [s + 1, str(c.levels)])
	print("PEAKT %2d alive (to death or leak) %s" % [s + 1, " ".join(pl)])
	print("ECON %2d research earned %.1f big %.1f spec %.1f held %.1f idle %.0fs | specs %d | nodes %s energy %.1f | crush %s" % [s + 1, r_earned, r_spent_big, r_spent_spec, c.research, r_idle, c.specs.size(), " ".join(lv), Civ.energy(c), " ".join(crush)])
	r_earned = 0.0
	r_spent_big = 0.0
	r_spent_spec = 0.0
	r_idle = 0.0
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
			# A big upgrade (ladder, TODO 381) is what a player saves for: it goes first once it is affordable.
			var rank: float = p * (0.001 if Protocol.CARDS[id].has("units") else 1.0)
			if p <= Data.wallet(c, id) and rank < best_price:
				best = id
				best_price = rank
		var research_before: float = c.research
		if best == "" or not Data.buy(c, best):
			break
		r_spent_big += research_before - c.research
		r_last = c.research
		if Data.uses_research(best):
			if not big_at.has(c.stage):
				big_at[c.stage] = []
			big_at[c.stage].append(c.wave)
		if Protocol.CARDS[best].has("units"):
			print("BIG %s bought: chapter %d wave %d at %.0f s" % [best, c.stage + 1, c.wave, c.elapsed])
		chip_wait = 20.0
	# The main protocol (TODO 399): taken as chapter 2 opens (SG_PROTOCOL, default arc); its
	# specialisations bought in order once no big upgrade is waiting for the research.
	if Civ.protocol_open(c) and c.protocol == "":
		var pick: String = OS.get_environment("SG_PROTOCOL") if OS.get_environment("SG_PROTOCOL") != "" else "arc"
		if Civ.choose(c, pick):
			print("PROTOCOL %s taken: chapter %d" % [pick, c.stage + 1])
	var big_waiting: bool = false
	for id in Data.BIG:
		if not Data.owned(c, id) and Data.blockers(c, id).is_empty():
			big_waiting = true
	if not big_waiting and c.protocol != "":
		# One branch first (6.3): the bot buys a branch's next stage, then the next branch, cheapest first.
		for round in range(3):
			var pick_id: String = ""
			var pick_price: float = INF
			for id in Civ.specs_of(c.protocol):
				if Civ.spec_ready(c, id) and Civ.spec_price(c, id) < pick_price and not id in OS.get_environment("SG_SKIPSPEC").split(","):
					pick_price = Civ.spec_price(c, id)
					pick_id = id
			if pick_id == "" or c.research < pick_price:
				break
			var rb: float = c.research
			if Civ.buy_spec(c, pick_id):
				r_spent_spec += rb - c.research
				r_last = c.research
				print("SPEC %s bought: chapter %d wave %d for %.1f" % [pick_id, c.stage + 1, c.wave, pick_price])
	# The network (6.3): send 25% to research and 15% to autonomy once the split opens; expand the
	# cheapest node while it costs at most 15% of the money in hand.
	if int(c.stage) >= Civ.SPLIT_OPEN and c.energy_split == [1.0, 0.0, 0.0]:
		c.energy_split = [.6, .25, .15]
	for n in range(4):
		var best_node: int = -1
		var best_cost: float = INF
		for key in c.nodes:
			var nc: float = Civ.node_cost(c, int(key))
			if nc < best_cost:
				best_cost = nc
				best_node = int(key)
		if best_node < 0 or best_cost > c.money * .15 or not Civ.expand(c, best_node):
			break
	# A player saves for an open big upgrade (ladder, TODO 381) instead of pouring everything into trunks.
	for id in Data.BIG:
		if not Data.owned(c, id) and Data.blockers(c, id).is_empty() and not Data.uses_research(id):
			return
	Route.buy(c, OS.get_environment("SG_ROUTE") if OS.get_environment("SG_ROUTE") != "" else "balanced")
