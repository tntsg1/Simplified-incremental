extends SceneTree
# TODO 480 batch 4 (design/远征长线内容.md section 8): the bot v2. One scale per call (headless, the sim
# only), the run kept between calls in a file, so no call runs long. Eight decision modules, each its own
# function (8.1), all reading one shared estimate (bot_power: the build's damage a second against what the
# fight asks for). Every random of the bot (its misclicks, its delay) is its own stream from the seed.
# The profile and the save are never touched (RunProfile in memory).
#
# Args: <seed> <scale> <state in ("-" = a new run)> <state out> <options>
#   options: "key=value;..." fleet=standard|slim|market|celestial|snowball  rung=0..4  force=<chip id>
#            hand=1|0  off=<module name to switch off, e.g. route,bodies,buy,order,rules,fight,sell,dir>
# Prints: BOT2|seed|scale|alive/dead/won|... each call; at the run's end one BOT2JSON|{...} line (section 8.3).
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")

const ECON := ["bonds", "capacitor", "jackpot", "dice", "reserve", "depot", "convert", "pledge"]   # (worth money, not damage now)
const ECON_VALUE := .025       # their Δpower, taken as this (a point or two a fight)
const THETA := .012            # Δpower a point of price must buy at least
const BIAS := 1.15             # the build direction's chips (8.1 item 8)
const BOSS_W := .4             # the colossus's share of a stop's value
const BOSS_W_NEXT := .7        # ... at the stop right before it (TODO 484: the first-boss wall)
const BOSS_W_RETRY := .9       # ... at the stop a colossus sent the run back to (TODO 503: build for it)
const PRESS_MARGIN := 1.6     # TODO 500, pressure: a route fight is pressed while power / need / the level's weight stays over this
const PRESS_BOSS := 1.35       # ... the colossus while its kill (x1.5 a level) still takes under the window / this
const PRESS_CORE := .45        # ... and never with the core under this share (a collapse costs a fifth)
const PRESS_MAX := 8
const PART_BOSS := .5          # scope and focus on the colossus: half their bonus, taken geometrically
                               # (the escorts draw the guns off: the mark is not always on it, the stacks reset)
const DIRS := {
	"plain": ["warhead", "overclock", "scope", "opener", "focus", "full", "lone", "gambler", "roulette"],
	"econ": ["reserve", "actuary", "bonds", "profit", "pledge", "capacitor", "jackpot", "dice", "depot"],
	"growth": ["scrap", "bounty", "devour", "convert", "breeder", "compound", "teardown", "streak", "profit"],
	"bond": ["kin", "lineage", "charge", "swap", "relay", "echo", "resonator"],
}

var seed_value: int
var opts: Dictionary = {}
var rng := RandomNumberGenerator.new()      # the bot's own stream (misclicks, delays, ties)
var s
var sim
var off: Array = []
var power_cache: Dictionary = {}
var order_cache: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func bot() -> Dictionary:
	# The bot's own record, kept with the run (stats are in the save).
	if not s.stats.has("bot"):
		s.stats["bot"] = {"feel": {}, "plus_passed": 0, "plus_avoided": 0, "build_at": -1, "dir": "", "low": 0,
			"income": 0, "lost": 0, "fight_t": 0.0, "fights": 0, "boss_timeouts": 0, "boss_rewinds": 0, "logical": 0, "volleys": 0,
			"pledged": 0, "sold": 0, "deaths_at": -1, "death_kind": "", "forced": "", "dir_bias": 0,
			"press_cash": 0, "press_drops": 0, "press_raised": 0}
	return s.stats.bot

func run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	seed_value = int(a[0])
	var scale: int = int(a[1])
	var src: String = a[2]
	var dst: String = a[3]
	for kv in (a[4] if a.size() > 4 else "").split(";", false):
		var p: PackedStringArray = kv.split("=")
		if p.size() == 2:
			opts[p[0]] = p[1]
	off = str(opts.get("off", "")).split(",", false)
	RunSave.use_memory()
	RunProfile.use_memory({})
	rng.seed = seed_value * 7919 + scale * 104729 + 17
	s = RunState.new()
	if src == "-":
		s.start(seed_value, str(opts.get("fleet", "standard")), int(opts.get("rung", 0)))
		s.apply_profile([], {})
		var forced: String = str(opts.get("force", ""))
		if forced != "" and D.MODULES.has(forced) and not s.has(forced):
			if s.modules.size() >= s.module_slots():
				s.modules.remove_at(s.modules.size() - 1)
			s.modules.append(forced)
			bot().forced = forced
		bot()
	else:
		s.from_save(str_to_var(FileAccess.get_file_as_string(src)))
		if s.round_over():
			s.open_round()
	sim = RunCombat.new()
	sim.setup_run(s)
	while not s.over and int(s.round_index) == scale:
		var ch: Array = s.choices()
		if ch.is_empty():
			break
		s.choose(choose_route(ch))
		var node: Dictionary = s.current()
		s.stake_next = pick_stake(node)   # (TODO 517: the stake for this fight, by the power over its need)
		var hp0: float = float(s.hp)
		var money0: int = s.money
		var pr_before: float = power_ratio()
		var res: Array = play(str(node.kind) == "boss", node)
		if OS.get_environment("BOT_TRACE") != "":
			print("TRACE|scale %d step %d %s plus=%s|pr=%.2f dps=%.0f need=%.0f|won=%s core=%.0f money=%d|%s|%s" % [scale, int(node.step), str(node.kind), str(node.get("elite_plus", false)), pr_before, est_dps(), need(scale, mini(int(node.step), D.PATH_LAYERS.size() - 1), str(node.kind) if str(node.kind) != "boss" else "small"), str(res), float(sim.health), s.money, ",".join(s.modules), str(s.weapons)])
		note_fight(scale, node, str(res[0]) if res.size() == 1 else ("won" if bool(res[0]) else "lost"))
		if res.size() == 1:
			# (TODO 500: a pressed fight collapsed; TODO 503: a colossus sent the run back to the stop, a rewind spent:
			# the run goes on from the stop; a colossus is fought again)
			stop()
			continue
		if not bool(res[0]):
			s.over = true
			s.won = false
			bot().deaths_at = scale
			bot().death_kind = str(node.kind)   # (TODO 507: lost on the route or to the colossus)
			break
		s.fight_won(float(s.hp) >= hp0 - .01, bool(res[1]), int(sim.fight_kills))
		bot().income = int(bot().income) + maxi(0, s.money - money0)
		bot().press_cash = int(bot().press_cash) + int(s.last_pay.get("stake_cash", 0))
		if str(s.last_pay.get("drop", "")) != "":
			bot().press_drops = int(bot().press_drops) + 1
			take_drop()
		note_build()
		if s.over:
			break
		if s.round_over():
			pick_body(s.leap_bodies())
		stop()
	var result: String = "won" if (s.over and s.won) else ("dead" if s.over else "alive")
	if result == "alive" and opts.has("upto") and int(s.round_index) > int(opts.upto):
		result = "upto"   # (TODO 510: the run measured only so far: the scales asked for are through)
	var f := FileAccess.open(dst, FileAccess.WRITE)
	f.store_string(var_to_str(s.to_save()))
	f.close()
	print("BOT2|%d|%d|%s|%.0f|%d|%s" % [seed_value, scale, result, float(s.hp), int(s.money), ",".join(s.modules)])
	if result != "alive":
		print("BOT2JSON|" + JSON.stringify(summary(result)))
	quit()

# --- 0. the shared estimate ---

func est_dps() -> float:
	# The build's damage a second: each gun's shot through the chips (the scale's power in), by its rate
	# (the volley past the floor counted), its reach; the planetary guns by their beat.
	var key: String = "%s|%s|%s|%d|%d" % [",".join(PackedStringArray(s.modules.map(func(m): return str(m)))), str(s.weapons), str(s.bodies), int(s.money / 10), int(s.round_index)]
	if power_cache.has(key):
		return float(power_cache[key])
	sim.sync_loadout()
	var total: float = 0.0
	for w in s.weapons:
		var idx: int = int(w.idx)
		var steps: Array = RM.preview(s, idx)
		var per: float = float(steps[steps.size() - 1].after)
		var raw: float = maxf(.002, float(sim.shot_interval_raw(idx)))
		total += per / raw * sqrt(float(D.WEAPONS[idx].cover))
	for b in s.bodies:
		var hit: float = float(sim.body_hit_base(int(b.stage), int(b.slot))) * float(sim.scale_power())
		total += hit / 3.0   # (a beat every few tenths, shared: about a third of its hit a second)
	if not is_finite(total):
		total = D.DMG_CAP
	power_cache[key] = total
	return total

func est_boss_dps() -> float:
	# Against the colossus: one target (no reach), the chips as they hold on it, and the rules in force (bracing
	# eats each gun's first shots, heavy armour a light shot's three quarters, the guards' shield 70%).
	var key: String = "B|%s|%s|%s|%d|%d|%s" % [",".join(PackedStringArray(s.modules.map(func(m): return str(m)))), str(s.weapons), str(s.bodies), int(s.money / 10), int(s.round_index), str(s.rules())]
	if power_cache.has(key):
		return float(power_cache[key])
	sim.sync_loadout()
	var rules: Array = s.rules()
	var total: float = 0.0
	for w in s.weapons:
		var idx: int = int(w.idx)
		var per: float = boss_shot(idx)
		var rate: float = 1.0 / maxf(.002, float(sim.shot_interval_raw(idx)))
		if "brace" in rules:
			rate = maxf(0.0, rate - .3)
		if "armor" in rules and RM.armor_short(s, idx):
			per *= .25
		total += per * rate
	for b in s.bodies:
		total += float(sim.body_hit_base(int(b.stage), int(b.slot))) * float(sim.scale_power()) / 6.0
	if "split" in rules:
		total *= .6
	total /= float(D.ENGINE.waiver.boss_hp) if s.waived() != "" else 1.0   # (the waiver's +30% health, as a slower kill)
	if not is_finite(total):
		total = D.DMG_CAP
	power_cache[key] = total
	return total

func boss_shot(idx: int) -> float:
	# A shot on the colossus: the boss-only steps met; scope and focus only in part (PART_BOSS).
	var met: Array = RM.BOSS_MET.filter(func(m): return not str(m) in ["scope", "focus"])
	var none: float = last_after(RM.preview(s, idx, -1.0, met))
	var k: float = 1.0
	for m in ["scope", "focus"]:
		if s.has(m) and none > 0.0:
			k *= pow(maxf(1.0, last_after(RM.preview(s, idx, -1.0, met + [m])) / none), PART_BOSS)
	return none * k

func last_after(steps: Array) -> float:
	return float(steps[steps.size() - 1].after)

func boss_next() -> bool:
	for i in s.choices():
		if str(s.path[int(i)].kind) == "boss":
			return true
	return false

func est_value() -> float:
	# What the shop weighs: the route's fights and the colossus at the end of the scale (more of it
	# at the stop right before it).
	var retry: bool = bool(s.last_pay.get("boss_retreat", false)) or (bool(s.last_pay.get("collapsed", false)) and str(s.last_pay.get("kind", "")) == "boss")
	var w: float = (BOSS_W_RETRY if retry else BOSS_W_NEXT) if boss_next() else BOSS_W
	return (1.0 - w) * est_dps() + w * est_boss_dps()

func need(scale_i: int, step_i: int, kind: String = "small") -> float:
	# What a fight asks: its threats' health over the time to clear them (the spawn window, halved).
	var keep_stage: int = sim.stage
	var keep_blind: Dictionary = sim.blind
	sim.stage = scale_i
	sim.blind = {"kind": kind, "step": step_i, "trait": "mixed"}
	var n: float = float(sim.wave_size())
	var hp: float = float(sim.plain_hp())
	sim.stage = keep_stage
	sim.blind = keep_blind
	return maxf(1.0, n * hp / (D.FIGHT_SECONDS * .5))

func power_ratio() -> float:
	var st: int = mini(int(s.step), D.PATH_LAYERS.size() - 1)
	return est_dps() / need(int(s.round_index), st)

func maturity() -> float:
	var live: int = s.modules.filter(func(m): return marginal(str(m)) > .02).size()
	return minf(float(live) / maxf(1.0, float(s.module_slots())), power_ratio())

func note_build() -> void:
	if int(bot().build_at) < 0 and power_ratio() >= 1.0 and s.modules.size() >= 3:
		bot().build_at = int(s.stats.fights)

# --- 1. the route ---

func way_score(i: int, depth: int) -> Array:
	# [reward, risk] of the best way from place i over the next `depth` steps (the chart shows them).
	var nd: Dictionary = s.path[i]
	var rew: float = (1.0 if str(nd.tag) != "" else 0.0) + (1.0 if str(nd.kind) == "big" else 0.0) + (1.0 if bool(nd.get("elite_plus", false)) else 0.0)
	var risk: float = (1.0 if str(nd.kind) == "big" else 0.0) + (.7 if bool(nd.get("elite_plus", false)) else 0.0)
	if depth <= 1 or str(nd.kind) == "boss":
		return [rew, risk]
	var best: Array = [0.0, 0.0]
	var best_v: float = -INF
	for j in s.next_of(i):
		var sub: Array = way_score(int(j), depth - 1)
		var v: float = float(sub[0]) - float(sub[1])
		if v > best_v:
			best_v = v
			best = sub
	return [rew + float(best[0]), risk + float(best[1])]

func novice() -> bool:
	# TODO 510: a new player: no targets picked, no skills, the way and the buys at random, nothing sold or ordered.
	return str(opts.get("novice", "0")) == "1"

func note_fight(scale_i: int, node: Dictionary, what: String) -> void:
	# Every fight's outcome, in order: [scale, step, kind, won / lost / retreat / collapsed].
	var lg: Array = bot().get("log", [])
	lg.append([scale_i, int(node.get("step", 0)), str(node.get("kind", "")), what])
	bot()["log"] = lg

func choose_route(ch: Array) -> int:
	if novice():
		return int(ch[rng.randi() % ch.size()])
	if ch.size() == 1 or "route" in off:
		return int(ch[rng.randi() % ch.size()]) if "route" in off else int(ch[0])
	var pr: float = power_ratio()
	var hp_share: float = float(s.hp) / maxf(1.0, float(s.core_max))
	var best: int = int(ch[0])
	var best_v: float = -INF
	for i in ch:
		var sc: Array = way_score(int(i), 3)
		var v: float
		if pr < .9 or hp_share < .45:
			v = -float(sc[1]) + .01 * float(sc[0])          # the safest
		elif pr >= 1.3 and maturity() >= .6:
			v = float(sc[0]) - .01 * float(sc[1])           # the richest
		else:
			v = float(sc[0]) - float(sc[1]) * (1.0 + 2.0 * (1.0 - hp_share))
		if v > best_v:
			best_v = v
			best = int(i)
	var feel: String = str(s.path[best].get("feel", "shared"))
	bot().feel[feel] = int(bot().feel.get(feel, 0)) + 1
	if bool(s.path[best].get("elite_plus", false)):
		bot().plus_passed = int(bot().plus_passed) + 1
	elif ch.any(func(i): return bool(s.path[int(i)].get("elite_plus", false))):
		bot().plus_avoided = int(bot().plus_avoided) + 1
	return best

# --- 2. the planetary guns ---

func body_score(c: Dictionary) -> float:
	var kind: String = RM.body_kind(int(c.stage), int(c.slot))
	var held: Dictionary = RM.body_kinds(s)
	var sc: float = 0.0
	if held.has(kind):
		sc += 3.0
	if s.has("kin") and held.has(kind):
		sc += 3.0
	if s.has("lineage") and not held.has(kind):
		sc += 2.0
	if s.has("charge") and str(RM.plan(s).get("charge_left", "")) != "":
		sc += 1.0
	if s.body_answers(str(D.COUNTERS.get(str(s.rules()[0]), {}).get("bodies", "")), c):
		sc += 2.0
	var cover: float = 0.0
	for w in s.weapons:
		cover += float(D.WEAPONS[int(w.idx)].cover)
	cover /= maxf(1.0, float(s.weapons.size()))
	var area: bool = s.body_answers("area", c)
	sc += (1.0 if not area else -1.0) if cover >= 3.0 else (1.0 if area else -1.0)
	return sc + float(c.stage) * .5   # (a later scale's gun hits harder)

func pick_body(offer: Array) -> void:
	if offer.is_empty():
		return
	if novice():
		var pick: Dictionary = offer[rng.randi() % offer.size()]
		if not s.needs_slot(pick):
			s.apply_card(pick)
		return
	if "bodies" in off:
		var rep0: int = 0 if s.needs_slot(offer[0]) else -1
		s.apply_card(offer[0], rep0)
		return
	offer.sort_custom(func(x, y): return body_score(x) > body_score(y))
	var c: Dictionary = offer[0]
	if not s.needs_slot(c):
		s.apply_card(c)
		return
	var worst: int = -1
	var worst_v: float = INF
	for i in s.bodies.size():
		var v: float = body_score(s.bodies[i])
		if v < worst_v:
			worst_v = v
			worst = i
	if body_score(c) >= worst_v + 2.0:
		s.apply_card(c, worst)

# --- 3. buying, 5. the colossus's rules, 7. selling, 8. the direction: the supply stop ---

func with_modules(mods: Array) -> float:
	var keep: Array = s.modules
	s.modules = mods
	var v: float = est_value()
	s.modules = keep
	return v

func marginal(id: String) -> float:
	# What the strip loses without this chip (a share of its damage).
	var now: float = est_value()
	var without: Array = s.modules.duplicate()
	without.erase(id)
	return 1.0 - with_modules(without) / maxf(1e-9, now)

func hub(id: String) -> bool:
	var i: int = s.modules.find(id)
	if i < 0:
		return false
	for k in [i - 1, i + 1]:
		if k >= 0 and k < s.modules.size() and str(s.modules[k]) in ["relay", "swap", "charge"]:
			return true
	return id in ["relay", "swap", "charge"]

func gain_of(card: Dictionary) -> Array:
	# [Δpower share, the slot to replace or -1]. The shelf's card through the build as it would stand.
	var now: float = maxf(1e-9, est_value())
	match str(card.type):
		"module":
			var id: String = str(card.id)
			var bias: float = BIAS if id in DIRS.get(str(bot().dir), []) else 1.0
			if id == "waiver" and power_ratio() < 1.0:
				return [0.0, -1]   # (TODO 484: no waiver while the build is short: the +30% health is the wall)
			if id in ECON:
				return [ECON_VALUE * bias, worst_chip() if s.needs_slot(card) else -1]
			if not s.needs_slot(card):
				var mods: Array = best_order(s.modules + [id])
				return [(with_modules(mods) / now - 1.0) * bias, -1]
			var w: int = worst_chip()
			if w < 0:
				return [0.0, -1]
			var swapped: Array = s.modules.duplicate()
			swapped[w] = id
			return [(with_modules(best_order(swapped)) / now - 1.0) * bias, w]
		"weapon":
			if s.needs_slot(card):
				return [0.0, -1]
			var keep: Array = s.weapons
			s.weapons = keep + [{"idx": int(card.idx), "level": 1}]
			var v: float = est_value()
			s.weapons = keep
			return [v / now - 1.0, -1]
		"upgrade":
			var keep2: Array = s.weapons.duplicate(true)
			for w2 in s.weapons:
				if int(w2.idx) == int(card.idx):
					w2.level = int(w2.level) + 1
			var v2: float = est_value()
			s.weapons = keep2
			return [v2 / now - 1.0, -1]
		"body", "body_up":
			var keep3: Array = s.bodies.duplicate(true)
			if str(card.type) == "body":
				if s.needs_slot(card):
					return [0.0, -1]
				s.bodies = keep3 + [{"stage": int(card.stage), "slot": int(card.slot), "level": 1}]
			else:
				for b in s.bodies:
					if int(b.stage) == int(card.stage) and int(b.slot) == int(card.slot):
						b.level = int(b.level) + 1
			var v3: float = est_value()
			s.bodies = keep3
			return [v3 / now - 1.0 + (.05 * body_score(card) if str(card.type) == "body" else 0.0), -1]
	return [0.0, -1]

func worst_chip() -> int:
	var worst: int = -1
	var worst_v: float = INF
	for i in s.modules.size():
		var id: String = str(s.modules[i])
		if hub(id) or (id == "convert") or D.MODULES.get(id, {}).get("kind", "") == "skill":
			continue
		var v: float = marginal(id) + (ECON_VALUE if id in ECON else 0.0)
		if v < worst_v:
			worst_v = v
			worst = i
	return worst

func rule_bonus(card: Dictionary) -> float:
	# 5: a card that answers a rule in force that the build would be stuck on.
	if "rules" in off:
		return 0.0
	var bonus: float = 0.0
	for r in s.rules():
		if str(r) == "":
			continue
		var stuck: bool = r != "armor" or s.weapons.any(func(w): return RM.armor_short(s, int(w.idx)))
		if stuck and (str(card.get("counter", "")) == str(r) or answers(str(r), card)):
			bonus += .15
	return bonus

func answers(rule_id: String, card: Dictionary) -> bool:
	var spec: Dictionary = D.COUNTERS.get(rule_id, {})
	match str(card.type):
		"weapon", "upgrade":
			return int(card.idx) in spec.get("weapons", [])
		"module":
			return str(card.id) in spec.get("modules", [])
		"body", "body_up":
			return s.body_answers(str(spec.get("bodies", "")), card)
	return false

func theta() -> float:
	return THETA

func keep_money() -> int:
	# Hold the interest's next step (from the second scale on), unless the buy is big.
	return 0 if int(s.round_index) == 0 else mini(15, D.INTEREST_STEP * 3)

func stop() -> void:
	if float(s.hp) < .55 * float(s.core_max) and s.money >= s.repair_price():
		s.buy_repair()
	if novice():
		novice_stop()
		return
	pick_direction()
	waiver_pick()
	if not "sell" in off:
		sell_dead()
	for round in 12:
		var best: int = -1
		var best_v: float = 0.0
		var best_rep: int = -1
		for i in s.shop.size():
			var it: Dictionary = s.shop[i]
			if bool(it.sold) or it.card.is_empty():
				continue
			var price: int = s.price_now(it.card)
			if price > s.money:
				continue
			var g: Array = gain_of(it.card) if not "buy" in off else [rng.randf() * .1, -1]
			var v: float = (float(g[0]) + rule_bonus(it.card)) / maxf(1.0, float(price))
			if s.money - price < keep_money() and float(g[0]) < .25:
				continue
			if v > best_v and v >= theta():
				best_v = v
				best = i
				best_rep = int(g[1])
		if best >= 0:
			var c: Dictionary = s.shop[best].card
			if s.needs_slot(c) and best_rep < 0:
				break
			s.buy(best, best_rep)
			power_cache.clear()
			continue
		# teardown: break up a gun on offer when it pays
		if s.has("teardown"):
			for i in s.shop.size():
				if s.can_dismantle(i):
					s.dismantle(i)
					break
		if s.order_offer.size() > 0 and not bool(s.order_offer.sold) and s.money - s.order_price() >= keep_money() and str(s.order_offer.id) in ["slot_chip", "slot_gun", "slot_body", "interest"]:
			s.buy_order()
			continue
		var pk: int = best_pack()
		if pk >= 0:
			var cards: Array = s.buy_pack(pk)
			var top: Dictionary = {}
			var top_v: float = 0.0
			var top_rep: int = -1
			for c2 in cards:
				var g2: Array = gain_of(c2)
				if float(g2[0]) > top_v and (not s.needs_slot(c2) or int(g2[1]) >= 0):
					top_v = float(g2[0])
					top = c2
					top_rep = int(g2[1])
			if not top.is_empty():
				s.apply_card(top, top_rep if s.needs_slot(top) else -1)
				power_cache.clear()
			s.close_pack()
			continue
		if s.money >= s.refresh_price() + 12 and round < 6:
			s.refresh_shop()
			continue
		break
	if not "order" in off:
		s.modules = best_order(s.modules)
	else:
		s.shuffle(s.modules)
	power_cache.clear()
	sim.sync_loadout()

func best_pack() -> int:
	for i in s.packs.size():
		if bool(s.packs[i].sold):
			continue
		var cost: int = s.pack_cost(str(s.packs[i].id))
		if cost <= s.money - keep_money() and (cost == 0 or s.money >= cost + 4):
			return i
	return -1

func sell_dead() -> void:
	# 7: a chip that adds next to nothing and holds nothing together goes (its slot for something better).
	for id in s.modules.duplicate():
		var sid: String = str(id)
		if sid in ECON or hub(sid) or D.MODULES.get(sid, {}).get("kind", "") in ["skill", "rule", "count", "kill", "gamble"]:
			continue
		if D.GROWTH.has(sid):
			continue
		if marginal(sid) <= 0.0 and s.modules.size() >= s.module_slots():
			s.sell_module(s.modules.find(sid))
			bot().sold = int(bot().sold) + 1
			power_cache.clear()

func waiver_pick() -> void:
	# 5: the waiver lets off the rule the build is most stuck on (armour if it glances; else the second).
	# Held while the build is short (power ratio under 1), it goes: the +30% health costs more than the rule.
	if s.has("waiver") and power_ratio() < 1.0 and not "rules" in off:
		s.sell_module(s.modules.find("waiver"))
		bot().sold = int(bot().sold) + 1
		power_cache.clear()
		return
	if not s.has("waiver") or s.all_rules().size() < 2 or "rules" in off:
		return
	# (judged with the armour in force: the other rule marked for the moment)
	var keep: String = s.waiver_mark
	var others: Array = s.all_rules().filter(func(r): return str(r) != "armor")
	s.waiver_mark = str(others[0]) if not others.is_empty() else ""
	var short: bool = s.weapons.any(func(w): return RM.armor_short(s, int(w.idx)))
	s.waiver_mark = keep
	if "armor" in s.all_rules() and short:
		s.waiver_mark = "armor"
	elif "brace" in s.all_rules():
		s.waiver_mark = "brace"

func pick_direction() -> void:
	# 8: at the second and third stops, the template the chips held lean to; then +15% for its chips.
	if "dir" in off:
		return
	var stops: int = int(s.stats.fights)
	if str(bot().dir) != "" and not (power_ratio() < .8 and int(bot().low) >= 2):
		bot().low = (int(bot().low) + 1) if power_ratio() < .8 else 0
		return
	if stops < 2 and str(bot().dir) == "":
		return
	var best: String = "plain"
	var best_n: int = -1
	for d in DIRS:
		var n: int = s.modules.filter(func(m): return str(m) in DIRS[d]).size() + (1 if d == "bond" and not s.bodies.is_empty() else 0)
		if n > best_n:
			best_n = n
			best = str(d)
	bot().dir = best
	bot().low = 0

# --- 4. the order ---

func blocks(mods: Array) -> Array:
	# The strip as units that cannot be split: relay + the chip it copies (its best multiplier), an added chip +
	# swap, a counting chip + charge; the rest one chip a unit.
	var pool: Array = mods.duplicate()
	var units: Array = []
	if "swap" in pool:
		var add: String = ""
		for c in ["warhead", "scrap", "bounty", "devour", "convert"]:
			if c in pool:
				add = c
				break
		if add != "":
			pool.erase(add)
			pool.erase("swap")
			units.append([add, "swap"])
	if "charge" in pool:
		var cnt: String = "opener" if "opener" in pool else ("echo" if "echo" in pool else "")
		if cnt != "":
			pool.erase(cnt)
			pool.erase("charge")
			units.append([cnt, "charge"])
	if "relay" in pool:
		var tgt: String = ""
		var best_v: float = 1.0
		for c in pool:
			if str(c) in ["relay", "swap", "charge"]:
				continue
			var ef: Dictionary = RM.effect(s, str(c), {"preview": true})
			if not ef.is_empty() and str(ef.op) == "×" and float(ef.v) > best_v:
				best_v = float(ef.v)
				tgt = str(c)
		pool.erase("relay")
		if tgt != "":
			pool.erase(tgt)
			units.append(["relay", tgt])
		else:
			units.append(["relay"])
	for c in pool:
		units.append([c])
	return units

func unit_rank(u: Array) -> int:
	var id: String = str(u[0])
	if id in ["warhead", "scope", "bounty", "scrap", "devour", "convert", "lineage"]:
		return 0
	var k: String = str(D.MODULES.get(id, {}).get("kind", ""))
	return 1 if k in ["mult", "count", "grow", "gamble", "body"] else 2

func best_order(mods: Array) -> Array:
	var key: String = ",".join(PackedStringArray(mods.map(func(m): return str(m)))) + "|" + str(RM.body_kinds(s).keys()) + "|%d|%d" % [int(s.money / 10), int(s.round_index)]
	if order_cache.has(key):
		return order_cache[key].duplicate()
	var units: Array = blocks(mods)
	units.sort_custom(func(x, y): return unit_rank(x) < unit_rank(y))
	var best: Array = flat(units)
	var best_v: float = with_modules(best)
	if units.size() <= 5:
		for perm in perms(units.size()):
			var cand: Array = []
			for i in perm:
				cand.append(units[int(i)])
			var arr: Array = flat(cand)
			var v: float = with_modules(arr)
			if v > best_v * 1.000001:
				best_v = v
				best = arr
	else:
		var cur: Array = units.duplicate()
		var improved: bool = true
		var guard: int = 0
		while improved and guard < 6:
			improved = false
			guard += 1
			for i in range(cur.size() - 1):
				var trial: Array = cur.duplicate()
				var t = trial[i]
				trial[i] = trial[i + 1]
				trial[i + 1] = t
				var v2: float = with_modules(flat(trial))
				if v2 > best_v * 1.000001:
					best_v = v2
					cur = trial
					best = flat(trial)
					improved = true
	order_cache[key] = best.duplicate()
	return best

func flat(units: Array) -> Array:
	var out: Array = []
	for u in units:
		out.append_array(u)
	return out

func perms(n: int) -> Array:
	var out: Array = []
	var rec := func(self_fn: Callable, cur: Array, left: Array) -> void:
		if left.is_empty():
			out.append(cur)
			return
		for i in left.size():
			var nl: Array = left.duplicate()
			nl.remove_at(i)
			self_fn.call(self_fn, cur + [left[i]], nl)
	rec.call(rec, [], range(n))
	return out

# --- 6. the fight: the hand and the skills ---

func play(boss: bool, node: Dictionary) -> Array:
	var out: Array = []
	var cb := func(won: bool, crashed: bool): out.append_array([won, crashed])
	var cb3 := func(_boss: bool, _left: int): out.append("retreat")
	sim.fight_over.connect(cb)
	sim.retreated.connect(cb3)
	if boss:
		sim.start_boss_fight()
	else:
		sim.start_fight(node)
	var t: float = 0.0
	var next_look: float = 1.0
	var pending: int = -2
	var pending_at: float = 0.0
	var hp_log: Array = []
	var hand: bool = str(opts.get("hand", "1")) != "0" and not "fight" in off
	var rew0: int = int(s.rewinds)
	while out.is_empty() and t < 400.0:
		if t >= next_look:
			next_look += 1.0
			if (hand or boss) and not novice():
				pending = pick_target(boss, hand)
				pending_at = t + .4
			if not "fight" in off and not novice():
				use_skills(hp_log, t)
		if pending != -2 and t >= pending_at:
			if find(pending) and rng.randf() >= .1:
				sim.priority_id = pending
			elif rng.randf() < .1:
				var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead))
				if not alive.is_empty():
					sim.priority_id = int(alive[rng.randi() % alive.size()].id)   # (a misclick)
			pending = -2
		hp_log.append([t, float(sim.health)])
		if hp_log.size() > 150:
			hp_log.pop_front()
		sim.advance(1.0 / 60.0, false)
		t += 1.0 / 60.0
	sim.fight_over.disconnect(cb)
	sim.retreated.disconnect(cb3)
	bot().fight_t = float(bot().fight_t) + t
	bot().fights = int(bot().fights) + 1
	bot().logical = int(bot().logical) + int(sim.volley_log.get("logical", 0))
	bot().volleys = int(bot().volleys) + int(sim.volley_log.get("volleys", 0))
	if boss and out.is_empty():
		bot().boss_timeouts = int(bot().boss_timeouts) + 1
	if boss:
		bot().boss_rewinds = int(bot().boss_rewinds) + maxi(0, rew0 - int(s.rewinds))   # (a window run out: a rewind)
	if out.is_empty():
		return [false, false]
	return out

func novice_stop() -> void:
	# A new player at the stop: up to two things they can pay for, picked at random, put where there is room
	# (nothing replaced, nothing sold, no packs, no orders, no order of the chips thought about).
	for k in 2:
		var can: Array = []
		for i in s.shop.size():
			var it: Dictionary = s.shop[i]
			if bool(it.sold) or it.card.is_empty() or s.price_now(it.card) > s.money or s.needs_slot(it.card):
				continue
			can.append(i)
		if can.is_empty():
			return
		s.buy(int(can[rng.randi() % can.size()]))
		power_cache.clear()

# --- the stake (TODO 517) ---

const ALLIN_TRY := .35   # how often a build with room enough for 全押 takes it (once a scale at most, as the rule says)

func stake_weight(id: String) -> float:
	# What a stake asks of the build: their health by its factor, their number too.
	return float(D.STAKES[id].hp) * (1.0 + float(D.STAKES[id].count))

func press_on() -> bool:
	return str(opts.get("press", "1")) != "0" and not "press" in off

func pick_stake(node: Dictionary) -> String:
	# The highest stake the build carries with room: a route fight by its power over the need, the colossus by its
	# kill time against the window; 全押 now and then when even that has room. Nothing with the core low.
	if not press_on() or float(s.hp) < PRESS_CORE * float(s.core_max):
		return "none"
	var room: Callable
	if str(node.kind) == "boss":
		var hp: float = D.BOSS_HP * float(s.boss_mult())
		var dps: float = maxf(1.0, est_boss_dps())
		room = func(id: String) -> bool: return hp * float(D.STAKES[id].hp) / dps * PRESS_BOSS <= D.BOSS_WINDOW
	else:
		var pr: float = est_dps() / need(int(s.round_index), mini(int(node.step), D.PATH_LAYERS.size() - 1), str(node.kind))
		room = func(id: String) -> bool: return pr / stake_weight(id) >= PRESS_MARGIN
	if s.allin_open() and room.call("all") and rng.randf() < ALLIN_TRY:
		return "all"
	for id in ["big", "small"]:
		if room.call(id):
			return id
	return "none"

func take_drop() -> void:
	# The pack a pressed fight dropped: the best card in it (as a bought pack's), then it is closed.
	var top: Dictionary = {}
	var top_v: float = 0.0
	var top_rep: int = -1
	for c in s.open_cards:
		var g: Array = gain_of(c)
		if float(g[0]) > top_v and (not s.needs_slot(c) or int(g[1]) >= 0):
			top_v = float(g[0])
			top = c
			top_rep = int(g[1])
	if not top.is_empty():
		s.apply_card(top, top_rep if s.needs_slot(top) else -1)
		power_cache.clear()
	s.close_pack()
	s.pack_drop = ""

func find(id: int) -> bool:
	for e in sim.enemies:
		if int(e.id) == id and not bool(e.dead):
			return true
	return false

func pick_target(boss: bool, hand: bool) -> int:
	# The boss; then a big one under the hand's 2.5x (while its points last); an armoured one (the crack);
	# then the nearest to the core.
	var b: Dictionary = sim.boss_actor() if boss else {}
	if not b.is_empty():
		return int(b.id)
	if not hand:
		return -2
	var best: int = -2
	var best_v: float = -INF
	var core: Vector2 = sim.defense_position()
	for e in sim.enemies:
		if bool(e.dead) or bool(e.boss):
			continue
		var v: float = -Vector2(e.pos).distance_to(core) / 100.0
		if sim.hand_big(e) and int(sim.hand_cash) < int(D.HAND.cash_max):
			v += 10.0
		elif str(e.get("arch", "")) == "armored" or bool(e.elite):
			v += 5.0
		if v > best_v:
			best_v = v
			best = int(e.id)
	return best

func use_skills(hp_log: Array, t: float) -> void:
	if s.has("dash") and sim.run_skill_ready("dash"):
		var dropped: bool = not hp_log.is_empty() and float(hp_log[0][1]) - float(sim.health) > .5 and t - float(hp_log[0][0]) <= 2.5
		var near: int = 0
		for e in sim.enemies:
			if not bool(e.dead) and Vector2(e.pos).distance_to(sim.defense_position()) < 150.0:
				near += 1
		if dropped or near >= 6:
			sim.cast_run_skill("dash")
	if s.has("salvo") and sim.run_skill_ready("salvo"):
		if sim.enemies.any(func(e): return not bool(e.dead) and (bool(e.elite) or bool(e.boss))):
			sim.cast_run_skill("salvo")

# --- the record (8.3) ---

func summary(result: String) -> Dictionary:
	var dmg: float = 0.0
	for w in s.stats.damage:
		dmg += float(s.stats.damage[w])
	var b: Dictionary = bot()
	return {"seed": seed_value, "fleet": s.fleet, "rung": s.rung, "force": str(b.forced), "hand": str(opts.get("hand", "1")), "off": ",".join(off),
		"won": result == "won", "scale": int(s.round_index), "fights": int(s.stats.fights), "death_scale": int(b.deaths_at),
		"build_at": int(b.build_at), "income": int(b.income), "peak_money": int(s.stats.get("peak_money", 0)), "lost": int(s.stats.get("lost", 0)),
		"spent": int(s.stats.get("spent", 0)), "modules": s.modules, "bodies": s.bodies.size(), "guns": s.weapons.map(func(w): return int(w.idx)),
		"feel": b.feel, "plus_passed": int(b.plus_passed), "plus_avoided": int(b.plus_avoided), "hand_pay": int(s.stats.get("hand_pay", 0)),
		"hand_cracks": int(s.stats.get("hand_cracks", 0)), "pledged": int(s.stats.get("pledged", 0)), "dir": str(b.dir), "sold": int(b.sold),
		"fight_t": float(b.fight_t) / maxf(1.0, float(b.fights)), "boss_timeouts": int(b.boss_timeouts), "boss_rewinds": int(b.boss_rewinds),
		"stakes": s.stats.keys().filter(func(k): return str(k).begins_with("stake_")).reduce(func(acc, k): acc[k] = int(s.stats[k]); return acc, {}),
		"allin_lost": bool(s.stats.get("allin_lost", false)),
		"collapses": int(s.stats.get("collapses", 0)), "boss_collapses": int(s.stats.get("boss_collapses", 0)), "boss_retreats": int(s.stats.get("boss_retreats", 0)), "fight_retreats": int(s.stats.get("fight_retreats", 0)), "death_kind": str(b.get("death_kind", "")), "press_cash": int(b.press_cash),
		"press_drops": int(b.press_drops), "press_raised": int(b.press_raised), "log": b.get("log", []), "novice": novice(),
		"volley_share": float(b.logical) / maxf(1.0, float(b.volleys)), "meta": int(s.meta_points()), "damage": dmg}
