extends RefCounted
# Expedition (TODO 444): one run's state and rules, apart from the fight itself (run_combat.gd).
# The route (TODO 445): each scale's ten places lie on a path across the zone chart — one, then
# four forks of two, then one, then the colossus. Every fight won pays, gives its bonus, opens the
# shop, and the next fork's two places open.
# Pure logic: no nodes, so tests drive it directly.
const D = preload("res://scripts/run/run_data.gd")
const RunModules = preload("res://scripts/run/run_modules.gd")
const Classic = preload("res://scripts/combat.gd")

var rng := RandomNumberGenerator.new()
var round_index: int = 0          # 0-based; the prototype runs D.ROUNDS of them
var path: Array = []               # {zone, step, kind, trait, tag, state}; state: upcoming/done/missed
var step: int = 0                  # the route step to play next (PATH_LAYERS.size() = the colossus)
var chosen: int = -1               # the path node being played, or -1 while choosing
var rule: String = ""              # this scale's boss rule
var rule_rolled_for: int = -1      # TODO 477: the scale the rule was drawn for (it is drawn when the scale before is won)
var hp: float = D.CORE_MAX
var money: int = D.START_MONEY
var weapons: Array = []            # {idx, level}
var bodies: Array = []             # planetary guns {stage, slot, level} (TODO 461)
var modules: Array = []            # ids, in the strip's order (left to right: the order a shot runs through them)
var mod_state: Dictionary = {}     # module id -> {grow, count, sell, mark} (TODO 457; run_modules.gd)
var shop: Array = []               # {slot, card, locked, sold}: the SHOP_ITEMS cards on offer
var packs: Array = []              # {id, sold, locked}: the packs on this stop's shelf (TODO 474: one or two, random)
var market: Dictionary = {}        # TODO 474: this stop's word from the market: {kind, ...} (none, deal, surge, gift)
var open_pack: String = ""         # a pack torn open and not yet chosen from (kept with the run)
var free_pack_used: bool = false   # TODO 478: the run's first pack is free, once
var open_cards: Array = []         # ... and the cards it showed
var order_offer: Dictionary = {}   # {id, sold}: this scale's standing order on offer
var orders: Array = []             # standing orders bought (kept for the run)
var repaired: bool = false         # one repair per supply stop
var dismantled: bool = false       # one offered gun broken up per supply stop (TODO 462)
var core_max: float = D.CORE_MAX
var refresh_cost: int = D.REFRESH_BASE
var coupon: bool = false           # the coupon tag: the next shop's first buy is free
var over: bool = false
var rewinds: int = D.REWINDS        # lost fights the run can still take back
var won: bool = false
var last_pay: Dictionary = {}      # what the last fight paid: {base, clean, interest}
var stats := {"fights": 0, "bosses": 0, "kills": 0, "damage": {}, "best_hit": 0.0, "money_earned": 0}
# The carry-over (TODO 463-②, run_profile.gd): what this run starts without, the perks it starts
# with, whether its end has been banked, the free refreshes left at this stop.
var locked: Array = []
var perks: Dictionary = {}
var banked: bool = false
var free_refresh: int = 0
# TODO 480 (batch 0): the fleet the run set out with (D.FLEETS), the difficulty rung, the colossus's second
# rule (rung 4) and the one the waiver cancels. All read as the plain run's when missing from an old file.
var fleet: String = "standard"
var rung: int = 0
var rule2: String = ""
var waiver_mark: String = ""
# TODO 517: the stake (押注) set for the fights ahead (none / small / big are kept; 全押 is for one fight), the stake of
# the fight being played, the scale 全押 was last used in, 大注's rare packs given in each scale.
var stake_next: String = "none"
var stake: String = "none"
var allin_scale: int = -1
var rare_scale: Dictionary = {}
# TODO 519: what is on the table: the points pushed up (小注 half of them, 全押 all, taken from the counter when the
# fight begins and paid back with the win), and the chip 大注 risks (drawn when 大注 is set, so the player sees it).
var stake_pot: int = 0
var stake_chip: String = ""
# (TODO 500's pressure, replaced by the stake: the two fields stay so old code reads 0)
# the fight being played (that plus what was added in it), a pack the last fight dropped (opened at the stop).
var pressure_next: int = 0
var pressure: int = 0
var pack_drop: String = ""
var pack_free: bool = false        # the open pack was a drop (nothing paid for it)

func start(seed_value: int, fleet_id: String = "standard", rung_level: int = 0) -> void:
	rng.seed = seed_value
	fleet = fleet_id if D.FLEETS.has(fleet_id) else "standard"
	rung = clampi(rung_level, 0, 4)
	rule2 = ""
	waiver_mark = ""
	round_index = 0
	rule_rolled_for = -1
	free_pack_used = false
	hp = D.CORE_MAX
	var fd: Dictionary = fleet_def()
	money = D.START_MONEY if int(fd.start_money) < 0 else int(fd.start_money)
	free_refresh = int(fd.get("free_refresh", 0))   # (the market fleet's; the perk's are added by apply_profile)
	weapons = [{"idx": 0, "level": 1}]
	modules = []
	bodies = []
	mod_state = {}
	if str(fd.get("start_body", "")) == "random1":
		# (the celestial fleet: one of the first scale's planetary guns, drawn by the run)
		var first: Array = D.body_slots(1)
		bodies.append({"stage": 1, "slot": int(first[rng.randi() % first.size()]), "level": 1})
	for m in fd.start_modules:
		modules.append(str(m))
		if str(m) == "scrap" and fd.has("scrap_start"):
			RunModules.state(self, "scrap").grow = float(fd.scrap_start)
	shop = []
	packs = []
	orders = []
	order_offer = {}
	core_max = D.CORE_MAX
	coupon = false
	over = false
	won = false
	last_pay = {}
	stats = {"fights": 0, "bosses": 0, "kills": 0, "damage": {}, "best_hit": 0.0, "money_earned": 0,
		# (what the locks ask about: wins by gun held, by setup, the colossi beaten and with what)
		"wins_held": {}, "best_by": {}, "peak_money": money, "sold": 0, "solo_wins": 0, "full_wins": 0,
		"lv5_wins": 0, "wm_wins": 0, "orbit_body_wins": 0, "inner_body_wins": 0, "bosses_with": [],
		# (TODO 480: what the new locks and the gold marks ask about)
		"refreshes": 0, "scales_cleared": 0, "lost": 0, "worn": {}, "worn_last_node": ""}
	open_round()

func apply_profile(lock_ids: Array, perk_levels: Dictionary) -> void:
	# The carry-over, right after start(): the cards still locked, and the perks bought.
	locked = lock_ids.duplicate()
	perks = perk_levels.duplicate()
	money += int(perks.get("cash", 0))
	stats.peak_money = money
	core_max += 10.0 * int(perks.get("core", 0))
	hp = core_max
	rewinds += int(perks.get("rewind", 0))
	free_refresh = int(perks.get("refresh", 0)) + int(fleet_def().get("free_refresh", 0))
	# (the first stop's shelf was rolled before the locks were known: rolled again)
	if not shop.is_empty():
		roll_shop()

func note_win(kind: String) -> void:
	# A fight won (before the route moves on): what the locks will ask about at the end.
	var held: Dictionary = stats.get("wins_held", {})
	for w in weapons:
		held[int(w.idx)] = int(held.get(int(w.idx), 0)) + 1
	stats.wins_held = held
	if weapons.size() == 1:
		stats.solo_wins = int(stats.get("solo_wins", 0)) + 1
	if modules.size() >= 5:
		stats.full_wins = int(stats.get("full_wins", 0)) + 1
	var growing: int = modules.filter(func(m): return D.GROWTH.has(str(m))).size()
	stats["grow_max"] = maxi(int(stats.get("grow_max", 0)), growing)   # (TODO 480: three growth chips at once opens the snowball fleet)
	if weapons.any(func(w): return int(w.level) >= D.MAX_LEVEL):
		stats.lv5_wins = int(stats.get("lv5_wins", 0)) + 1
	if owns_weapon(0) and owns_weapon(3):
		stats.wm_wins = int(stats.get("wm_wins", 0)) + 1
	if not bodies.is_empty():
		if round_index == 1:
			stats.orbit_body_wins = int(stats.get("orbit_body_wins", 0)) + 1
		elif round_index == 2:
			stats.inner_body_wins = int(stats.get("inner_body_wins", 0)) + 1
	if kind == "boss":
		var bw: Array = stats.get("bosses_with", [])
		bw.append({"round": round_index, "weapons": weapons.map(func(w): return int(w.idx)), "modules": modules.duplicate(), "bodies": bodies.size()})
		stats.bosses_with = bw

# --- the scale's route ---

func open_round() -> void:
	# TODO 478: the route is drawn from one of the shapes in D.ROUTES (see build_path); the colossus's
	# rule and the scale's standing order as ever.
	build_path()
	step = 0
	chosen = -1
	if rule_rolled_for != round_index:
		roll_rule()
	# A standing order not yet held goes on offer for this scale.
	var banned: Array = fleet_def().get("orders_banned", [])
	var free_orders: Array = D.ORDER_POOL.filter(func(o): return not o in orders and not o in banned and not (o == "slot_body" and round_index < 1))
	order_offer = {}
	if not free_orders.is_empty():
		# (by weight: the planetary gun socket half as likely as the rest)
		var total: float = 0.0
		for o in free_orders:
			total += float(D.ORDER_WEIGHT.get(o, 1.0))
		var roll: float = rng.randf() * total
		var pick: String = str(free_orders[free_orders.size() - 1])
		for o in free_orders:
			roll -= float(D.ORDER_WEIGHT.get(o, 1.0))
			if roll <= 0.0:
				pick = str(o)
				break
		order_offer = {"id": pick, "sold": false}

func route_lists(widths: Array, nexts: Array) -> Array:
	# Every way from the first place to the last, as lists of the places' numbers (layer by layer).
	var base: Array = []
	var n: int = 0
	for w in widths:
		base.append(n)
		n += int(w)
	var out: Array = []
	var walk := func(self_fn: Callable, layer: int, at: int, trail: Array) -> void:
		var here: Array = trail + [int(base[layer]) + at]
		if layer == widths.size() - 1:
			out.append(here)
			return
		for j in nexts[layer][at]:
			self_fn.call(self_fn, layer + 1, int(j), here)
	walk.call(walk, 0, 0, [])
	return out

func build_path() -> void:
	var tpl: Dictionary = D.ROUTES[rng.randi() % D.ROUTES.size()]
	var widths: Array = tpl.widths
	var nexts: Array = tpl.next
	var layers: int = widths.size()
	var base: Array = []
	var count: int = 0
	for w in widths:
		base.append(count)
		count += int(w)
	var layer_of: Array = []
	for li in layers:
		for k in int(widths[li]):
			layer_of.append(li)
	var routes: Array = route_lists(widths, nexts)
	# Two routes as unlike as the shape allows: the steady one and the risky one.
	var best: Array = []
	var best_gap: int = -1
	for a in routes.size():
		for b in range(a + 1, routes.size()):
			var gap: int = 0
			for g in routes[a]:
				if not g in routes[b]:
					gap += 1
			if gap > best_gap or (gap == best_gap and rng.randf() < .5):
				best_gap = gap
				best = [a, b]
	var risky_route: Array = routes[best[rng.randi() % 2]]
	var steady_route: Array = routes[best[0]] if routes[best[0]] != risky_route else routes[best[1]]
	var feel: Array = []
	for g in count:
		if g in risky_route and g in steady_route:
			feel.append("shared")
		elif g in risky_route:
			feel.append("risky")
		elif g in steady_route:
			feel.append("steady")
		else:
			feel.append("mixed")
	var traits: Array = D.TRAITS.keys()
	var kinds: Array = []
	var gets_tag: Array = []
	for attempt in D.ROUTE_TRIES + 1:
		kinds = []
		gets_tag = []
		var inner_risky: Array = []
		for g in count:
			if feel[g] == "risky" and layer_of[g] > 0 and layer_of[g] < layers - 1:
				inner_risky.append(g)
		var elites_wanted: Array = []
		var pool: Array = inner_risky.duplicate()
		shuffle(pool)
		for q in int(ceil(inner_risky.size() / 2.0)):
			elites_wanted.append(pool[q])
		for g in count:
			var kind: String = "small"
			var tagged: bool = false
			if layer_of[g] == layers - 1:
				kind = "big"       # (the last place before the colossus is always an elite)
				tagged = true
			elif layer_of[g] == 0:
				tagged = rng.randf() < D.PLAIN_TAG
			else:
				match str(feel[g]):
					"risky":
						kind = "big" if g in elites_wanted else "small"
						tagged = kind == "big" or rng.randf() < D.RISKY_TAG
					"steady":
						tagged = rng.randf() < D.STEADY_TAG
					"shared":
						tagged = rng.randf() < D.PLAIN_TAG
					_:
						kind = "big" if rng.randf() < D.MIXED_ELITE else "small"
						tagged = kind == "big" or rng.randf() < D.PLAIN_TAG
			kinds.append(kind)
			gets_tag.append(tagged)
		if rung >= 3 and layers > 4:
			# (rung 3: the place every way meets, 4.1, is strengthened: a plain fight with a reward, never an elite)
			var meet: int = int(base[4])
			kinds[meet] = "small"
			gets_tag[meet] = true
		if route_weight(risky_route, kinds, gets_tag, layers, layer_of) - route_weight(steady_route, kinds, gets_tag, layers, layer_of) >= 2:
			break
		if attempt == D.ROUTE_TRIES:
			# (never found: a plain place of the risky way becomes a rich elite)
			for g in inner_risky:
				if kinds[g] != "big":
					kinds[g] = "big"
					gets_tag[g] = true
					break
	var plus: Dictionary = mark_elite_plus(count, layers, base, layer_of, feel, kinds, risky_route) if rung >= 3 else {}
	var anchors: Array = assign_anchors(widths, nexts, base, layers)
	var tags: Array = []
	path = []
	for g in count:
		var tag: String = ""
		if gets_tag[g]:
			if tags.is_empty():
				tags = D.TAG_POOL.duplicate()
				shuffle(tags)
			tag = str(tags.pop_back())
		var li: int = layer_of[g]
		var at: int = g - int(base[li])
		var nx: Array = []
		if li < layers - 1:
			for j in nexts[li][at]:
				nx.append(int(base[li + 1]) + int(j))
		else:
			nx.append(count)   # (the colossus)
		path.append({"zone": int(anchors[g]), "step": li, "kind": kinds[g], "trait": traits[rng.randi() % traits.size()], "tag": tag, "state": "upcoming", "next": nx, "feel": str(feel[g])})
		if round_index == 0 and li < 3 and str(path[g].trait) == "rain":
			path[g]["trait"] = "mixed"   # (TODO 510: the city's first places never come as a meteor rain: x1.6 too many for the starting guns)
		if plus.has(g):
			path[g]["elite_plus"] = true
		if rung >= 2 and kinds[g] == "big":
			# (rung 2: an elite fight carries both of the threats' traits)
			var two: Array = ["rain", "iron"]
			shuffle(two)
			path[g]["trait"] = two[0]
			path[g]["trait2"] = two[1]
	path.append({"zone": D.ZONES, "step": layers, "kind": "boss", "trait": "mixed", "tag": "", "state": "upcoming", "next": []})

func mark_elite_plus(count: int, layers: int, base: Array, layer_of: Array, feel: Array, kinds: Array, risky_route: Array) -> Dictionary:
	# Rung 3 (design section 4): the strengthened places. 4.1 always (every way passes it); one more on the risky
	# way, its own plain fight (else its first place that is not shared); on the mixed ways, 50% one of their own.
	var out: Dictionary = {}
	out[int(base[4])] = true
	var risky_own: Array = []
	for g in count:
		if str(feel[g]) == "risky" and kinds[g] == "small" and layer_of[g] > 0 and layer_of[g] < layers - 1 and g != int(base[4]):
			risky_own.append(g)
	if not risky_own.is_empty():
		out[int(risky_own[rng.randi() % risky_own.size()])] = true
	else:
		for g in risky_route:
			if str(feel[g]) != "shared" and layer_of[g] < layers - 1 and g != int(base[4]):
				out[int(g)] = true
				break
	var mixed_own: Array = []
	for g in count:
		if str(feel[g]) == "mixed" and kinds[g] == "small" and layer_of[g] < layers - 1 and not out.has(g):
			mixed_own.append(g)
	if not mixed_own.is_empty() and rng.randf() < D.MIXED_PLUS:
		out[int(mixed_own[rng.randi() % mixed_own.size()])] = true
	return out

func route_weight(route: Array, kinds: Array, gets_tag: Array, layers: int, layer_of: Array) -> int:
	# How rich and how dangerous a way is: its elites and its rewards (the last, fixed elite not counted).
	var w: int = 0
	for g in route:
		if layer_of[g] >= layers - 1:
			continue
		w += (1 if kinds[g] == "big" else 0) + (1 if gets_tag[g] else 0)
	return w

func assign_anchors(widths: Array, nexts: Array, base: Array, layers: int) -> Array:
	# The chart's ten places for the route's ten: the first on the one at the chart's heart, the rest
	# tried in ANCHOR_TRIES random orders, the one whose lines cross least (then shortest) kept.
	var chart: Array = D.CHART[mini(round_index, D.CHART.size() - 1)]
	var centre: int = 0
	for i in chart.size():
		if Vector2(chart[i]).length() <= .3:
			centre = i
			break
	var rest: Array = range(chart.size()).filter(func(i): return i != centre)
	var edges: Array = []
	for li in layers - 1:
		for at in int(widths[li]):
			for j in nexts[li][at]:
				edges.append([int(base[li]) + at, int(base[li + 1]) + int(j)])
	var tried: Array = []
	for attempt in D.ANCHOR_TRIES:
		var order: Array = rest.duplicate()
		shuffle(order)
		var pick: Array = [centre] + order
		tried.append([anchor_cost(pick, edges, chart), pick])
	tried.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	# (the five best orders are each bettered by swapping two places at a time while that helps)
	var best: Array = []
	var best_cost: float = INF
	for start in mini(5, tried.size()):
		var cur: Array = tried[start][1]
		var cur_cost: float = float(tried[start][0])
		var improved: bool = true
		var passes: int = 0
		while improved and passes < 12:
			improved = false
			passes += 1
			for a in range(1, cur.size()):
				for b in range(a + 1, cur.size()):
					var trial: Array = cur.duplicate()
					var tmp = trial[a]
					trial[a] = trial[b]
					trial[b] = tmp
					var c: float = anchor_cost(trial, edges, chart)
					if c < cur_cost - .0001:
						cur_cost = c
						cur = trial
						improved = true
		if cur_cost < best_cost:
			best_cost = cur_cost
			best = cur
	return best

func anchor_cost(pick: Array, edges: Array, chart: Array) -> float:
	var cross: int = 0
	var length: float = 0.0
	for a in edges.size():
		var p1: Vector2 = chart[pick[edges[a][0]]]
		var p2: Vector2 = chart[pick[edges[a][1]]]
		length += p1.distance_to(p2)
		for b in range(a + 1, edges.size()):
			if edges[a][0] == edges[b][0] or edges[a][1] == edges[b][1] or edges[a][0] == edges[b][1] or edges[a][1] == edges[b][0]:
				continue
			if segments_cross(p1, p2, chart[pick[edges[b][0]]], chart[pick[edges[b][1]]]):
				cross += 1
	return cross * 1000.0 + length

static func segments_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var o1: float = (b - a).cross(c - a)
	var o2: float = (b - a).cross(d - a)
	var o3: float = (d - c).cross(a - c)
	var o4: float = (d - c).cross(b - c)
	return o1 * o2 < 0.0 and o3 * o4 < 0.0

func route_crossings() -> int:
	# (tests) how many of the route's lines cross on the chart.
	var n: int = 0
	var chart: Array = D.CHART[mini(round_index, D.CHART.size() - 1)]
	var es: Array = []
	for i in path.size() - 1:
		for j in path[i].get("next", []):
			if int(j) < path.size() - 1:
				es.append([i, int(j)])
	for a in es.size():
		for b in range(a + 1, es.size()):
			if es[a][0] == es[b][0] or es[a][1] == es[b][1] or es[a][0] == es[b][1] or es[a][1] == es[b][0]:
				continue
			if segments_cross(chart[int(path[es[a][0]].zone)], chart[int(path[es[a][1]].zone)], chart[int(path[es[b][0]].zone)], chart[int(path[es[b][1]].zone)]):
				n += 1
	return n

func roll_rule() -> void:
	var pool: Array = D.rule_pool(round_index)
	rule = str(pool[rng.randi() % pool.size()])
	rule_rolled_for = round_index
	rule2 = ""
	waiver_mark = ""
	if rung >= 4:
		# (TODO 480: a second rule, never one that leaves no answer with the first)
		var others: Array = pool.filter(func(r): return r != rule and not D.rules_clash(rule, str(r)))
		rule2 = str(others[rng.randi() % others.size()])

func choices() -> Array:
	# The path nodes open to pick now.
	var out: Array = []
	for i in path.size():
		if int(path[i].step) == step and str(path[i].state) == "upcoming":
			out.append(i)
	return out

func choose(i: int) -> bool:
	if not i in choices():
		return false
	chosen = i
	on_fight_start()
	return true

func next_of(i: int) -> Array:
	# The places this one leads on to (TODO 478: a route with real branches); a route from an old file has
	# none written, and then it is as it was: every place of the next step.
	var written = path[i].get("next")
	if written is Array and (not written.is_empty() or str(path[i].kind) == "boss"):
		return written.duplicate()
	var out: Array = []
	for j in path.size():
		if int(path[j].step) == int(path[i].step) + 1:
			out.append(j)
	return out

func seen_ahead() -> Dictionary:
	# {place: steps from the open ones (0..)} for the places whose kinds the chart shows: the next
	# D.SEE_AHEAD steps along the lines from where the run stands.
	var out: Dictionary = {}
	var front: Array = []
	if chosen >= 0:
		front = next_of(chosen)
	else:
		front = choices()
	var depth: int = 0
	while not front.is_empty() and depth < D.SEE_AHEAD:
		var nxt: Array = []
		for i in front:
			if not out.has(int(i)):
				out[int(i)] = depth
				for j in next_of(int(i)):
					nxt.append(int(j))
		front = nxt
		depth += 1
	return out

func round_over() -> bool:
	return step > D.PATH_LAYERS.size()

func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

func current() -> Dictionary:
	return path[chosen] if chosen >= 0 and chosen < path.size() else {}

func all_rules() -> Array:
	# Every rule the colossus of this scale carries (rung 4 gives it a second), cancelled or not.
	var out: Array = []
	if rule != "":
		out.append(rule)
	if rule2 != "" and rule2 != rule:
		out.append(rule2)
	return out

func waived() -> String:
	# The rule the waiver chip cancels (held): the one marked (rung 4 lets the player pick), else the first.
	if not has("waiver"):
		return ""
	var all: Array = all_rules()
	if all.is_empty():
		return ""
	return waiver_mark if waiver_mark in all else str(all[0])

func rules() -> Array:
	# The rules in force: all of them, less the one the waiver cancels.
	var w: String = waived()
	var out: Array = []
	for r in all_rules():
		if str(r) != w or w == "":
			out.append(r)
	return out if not out.is_empty() else [""]

func round_mult() -> float:
	return float(D.ROUND_HP[mini(round_index, D.ROUND_HP.size() - 1)])

func boss_mult() -> float:
	# (the waiver's price: the colossus it lets off a rule has +30% health, judged as the fight begins)
	var waiver_k: float = float(D.ENGINE.waiver.boss_hp) if waived() != "" else 1.0
	return round_mult() * pow(step_growth(), D.BOSS_STEP) * float(D.BLINDS.boss.hp) * float(D.BOSS_ROUND[mini(round_index, D.BOSS_ROUND.size() - 1)]) * waiver_k

func step_growth() -> float:
	return float(D.STEP_GROWTH[mini(round_index, D.STEP_GROWTH.size() - 1)])

func enemy_mult(blind: Dictionary = {}) -> float:
	var b: Dictionary = blind if not blind.is_empty() else current()
	# TODO 460: the scale's base x STEP_GROWTH per step along its route x the fight's kind (plain 1,
	# elite 1.5): beyond what levelling the guns (x1.45 a level) keeps up with; only the chips'
	# multipliers do.
	return round_mult() * pow(step_growth(), int(b.get("step", 0))) * float(D.BLINDS[str(b.get("kind", "small"))].hp) * early_hp()

func early_hp() -> float:
	# The snowball fleet's price: its first fights' threats are tougher (+30% for the first 3).
	var fd: Dictionary = fleet_def()
	return float(fd.get("early_hp", 1.0)) if int(stats.get("fights", 0)) < int(fd.get("early_fights", 0)) else 1.0

func blind_cash(kind: String) -> int:
	return int(D.BLINDS[kind].cash) + round_index

# --- loadout ---

func has(id: String) -> bool:
	return id in modules

func weapon_level(idx: int) -> int:
	for w in weapons:
		if int(w.idx) == idx:
			return int(w.level)
	return 0

func owns_weapon(idx: int) -> bool:
	return weapon_level(idx) > 0

func skills() -> Array:
	var out: Array = []
	for m in modules:
		if str(D.MODULES.get(m, {}).get("kind", "")) == "skill":
			out.append(m)
	return out

# --- playing ---

func close_node(b: Dictionary) -> void:
	# The place is behind the run: the other place of its fork, and those no way from it reaches, are passed by.
	b.state = "done"
	for n in path:
		if int(n.step) == int(b.step) and str(n.state) == "upcoming":
			n.state = "missed"
	if b.has("next"):
		# (the places no way from this one reaches are passed by)
		var reach: Dictionary = {}
		var front: Array = [chosen]
		while not front.is_empty():
			var at: int = int(front.pop_back())
			for j in next_of(at):
				if not reach.has(int(j)):
					reach[int(j)] = true
					front.append(int(j))
		for qi in path.size():
			if str(path[qi].state) == "upcoming" and not reach.has(qi) and int(path[qi].step) > int(b.step) and path[qi].has("next"):
				path[qi].state = "missed"

func fight_won(clean: bool, crashed: bool = false, kills: int = 0) -> void:
	# Pay for the fight and give its bonus, then move on; every fight won opens the shop (the
	# caller shows it). The other place of the fork is passed by.
	var b: Dictionary = current()
	if b.is_empty():
		return
	close_node(b)
	var kind: String = str(b.kind)
	stats.fights += 1
	note_win(kind)
	note_gear_win()
	var base: int = blind_cash(kind)
	if kind == "boss":
		stats.bosses += 1
		if crashed:
			base = int(base / 2)
	var bonus: int = D.CLEAN_CASH if clean else 0
	var bounty: int = mini(D.KILL_CAP, int(kills / D.KILL_STEP))
	var turned: int = RunModules.convert_points(self, bounty)   # (TODO 480: the convert chip turns them into a shot for good)
	var plus_cash: int = D.PLUS_CASH if bool(b.get("elite_plus", false)) else 0   # (rung 3: a strengthened place pays more)
	var own: int = base + bonus + bounty - turned + plus_cash
	money += stake_pot   # (TODO 519: the points on the table come back)
	stake_pot = 0
	var pressed: int = stake_cash(own)   # (TODO 517: the stake's pay: the fight's own points x2 / x2 / x3)
	earn(own + pressed)
	var gain: int = interest()
	earn(gain)
	on_fight_end(clean)
	var tag: String = str(b.get("tag", ""))
	var before_tag: int = money
	if tag != "":
		apply_tag(tag)
	last_pay = {"base": base, "clean": bonus, "interest": gain, "kind": kind, "zone": int(b.zone), "step": int(b.step), "crashed": crashed, "tag": tag,
		"kills": kills, "bounty": bounty, "tag_cash": money - before_tag, "jackpot": jackpot_won, "scale": round_index,
		"converted": turned, "convert_each": int(D.ENGINE.convert.per), "plus": plus_cash, "stake": stake, "stake_cash": pressed, "own": own}
	var drop: String = stake_prize(int(b.step), kind)
	if drop == "rare_cash":
		earn(D.RARE_CASH)
		last_pay["stake_cash"] = pressed + D.RARE_CASH
		last_pay["rare_full"] = true
		drop = ""
	note_stake(true)
	step += 1
	chosen = -1
	if kind == "boss":
		round_index += 1
		stats["scales_cleared"] = int(stats.get("scales_cleared", 0)) + 1
		last_snowball = on_scale_cleared()
		last_pay["snowball"] = last_snowball
		if round_index >= D.ROUNDS:
			over = true
			won = true
			return
		roll_rule()   # (TODO 477: the next scale's rule is known at the stop before it, so the stop can answer it)
	roll_shop()
	if drop != "":
		grant_pack(drop)
	last_pay["drop"] = pack_drop

# --- the stake (TODO 517) ---

func stake_def(id: String = "") -> Dictionary:
	return D.STAKES.get(stake if id == "" else id, D.STAKES.none)

func pressure_hp(_level: int = -1) -> float:
	# The threats' health under the fight's stake (the fight reads this: x1.5 / x2.25 / x3.4).
	return float(stake_def().hp)

func pressure_count(_level: int = -1) -> float:
	# Their number: +20% / +40% / +60%.
	return 1.0 + float(stake_def().count)

func stake_cash(own: int) -> int:
	# What the stake adds to the fight's own points when it is won (x1.5 half as much again, x2 as much again ...).
	return int(round(own * (float(stake_def().cash) - 1.0)))

func stake_prize_open(step_i: int = -1, kind: String = "") -> bool:
	# Whether a stake can win its pack here: the scale's last places and its colossus (TODO 517 b).
	var st: int = step if step_i < 0 else step_i
	return kind == "boss" or st >= D.STAKE_PRIZE_FROM or st >= D.PATH_LAYERS.size()

func stake_prize(step_i: int = -1, kind: String = "") -> String:
	# What a won stake drops: 大注 a rare pack (one a scale, then its worth in points), 全押 the highest rarity's three;
	# both only in the scale's last places and at its colossus (before them a stake wins points only).
	if not stake_prize_open(step_i, kind):
		return ""
	match str(stake_def().win):
		"rare":
			var given: int = int(rare_scale.get(str(round_index), 0))
			if given >= D.RARE_PER_SCALE:
				return "rare_cash"
			rare_scale[str(round_index)] = given + 1
			return "rare"
		"legend":
			return "legend"
	return ""

func allin_open() -> bool:
	# 全押 once a scale (a colossus too).
	return allin_scale != round_index

func set_stake_next(id: String) -> bool:
	if not D.STAKES.has(id) or (id == "all" and not allin_open()):
		return false
	stake_next = id
	ready_stake_chip()
	return true

func pot_preview(id: String = "") -> int:
	# The points a stake puts on the table: 小注 half of what is held, 全押 all of it (大注 risks a chip instead).
	match (stake_next if id == "" else id):
		"small":
			return int(money / 2)
		"all":
			return money
	return 0

func ready_stake_chip() -> void:
	# 大注's chip at risk, drawn once while 大注 is set (kept if it is still held).
	if stake_next != "big" or modules.is_empty():
		if stake_next != "big":
			stake_chip = ""
		return
	if stake_chip == "" or not stake_chip in modules:
		stake_chip = str(modules[rng.randi() % modules.size()])

func step_stake(d: int) -> bool:
	# The chart's F / Shift+F: one stake up or down (全押 skipped when spent this scale).
	var order: Array = D.STAKE_ORDER.filter(func(id): return id != "all" or allin_open())
	var i: int = order.find(stake_next)
	var j: int = clampi(i + d, 0, order.size() - 1)
	if j == i:
		return false
	stake_next = str(order[j])
	ready_stake_chip()
	return true

func begin_stake() -> void:
	# A fight begins at the stake set for it. 全押 is spent for the scale and never stays set.
	stake = stake_next if D.STAKES.has(stake_next) else "none"
	stake_pot = pot_preview(stake)
	money -= stake_pot   # (on the table: back with the win, gone with the loss)
	if stake == "big":
		ready_stake_chip()
	if stake == "all":
		allin_scale = round_index
		stake_next = "none"

func note_stake(won_it: bool) -> void:
	# The record: fights staked, by stake and how they went. The fight's stake is spent.
	if stake != "none":
		var key: String = "stake_%s_%s" % [stake, "won" if won_it else "lost"]
		stats[key] = int(stats.get(key, 0)) + 1
	stake = "none"

func stake_loss() -> Dictionary:
	# A staked fight lost with a rewind left (the rewind spent as ever): 小注 half the points, 大注 a chip at random
	# (half the points when there is none). {kind, cash, chip}. 全押 ends the run (run_combat, not here).
	var out: Dictionary = {"kind": str(stake_def().loss), "cash": 0, "chip": ""}
	match out.kind:
		"half_cash":
			out.cash = stake_pot   # (TODO 519: the half on the table is gone)
			stats["lost"] = int(stats.get("lost", 0)) + stake_pot
		"chip":
			if modules.is_empty():
				out.cash = lose_money(int(money / 2))
			else:
				var chip: String = stake_chip if stake_chip in modules else str(modules[rng.randi() % modules.size()])
				out.chip = chip
				modules.erase(chip)
				mod_state.erase(chip)
				stake_chip = ""
	stake_pot = 0
	note_stake(false)
	return out

func grant_pack(id: String) -> void:
	# A pack the fight dropped: torn open for free at the stop (the shop's own opening plays it).
	var pool: Array = pack_pool(id)
	if pool.is_empty() and id in ["rare", "legend"]:
		id = "module"
		pool = pack_pool(id)
	if pool.is_empty():
		return
	pool = weighted(pool)
	open_pack = id
	open_cards = pool.slice(0, mini(int(D.PACKS[id].n), pool.size())).duplicate(true)
	pack_drop = id
	pack_free = true

func boss_to_stop() -> void:
	# The colossus is still standing (TODO 500 / 503): back to a supply stop with a new shelf, the colossus the
	# next fight again (chosen on the chart).
	chosen = -1
	roll_shop()

func boss_retreat(start_hp: float) -> void:
	retreat(start_hp)

func retreat(start_hp: float) -> void:
	# TODO 503: a colossus fight lost (its countdown, or the core) with a rewind left: the rewind is spent (by the
	# fight) and time runs back to before it, the core as it was; not the same fight again but the stop before
	# it, to change the build. With no rewind left the run is lost as ever.
	# TODO 507: a place on the route the same way (its fork open again at the chart).
	var b: Dictionary = current()
	var boss: bool = str(b.get("kind", "")) == "boss"
	hp = start_hp
	var key: String = "boss_retreats" if boss else "fight_retreats"
	stats[key] = int(stats.get(key, 0)) + 1
	last_pay = {"boss_retreat": boss, "fight_retreat": not boss, "kind": str(b.get("kind", "small")), "zone": int(b.get("zone", 0)), "step": int(b.get("step", 0)), "scale": round_index,
		"base": 0, "clean": 0, "interest": 0, "tag": "", "rewinds_left": rewinds}
	boss_to_stop()

# --- the gold marks (TODO 480, design section 5): what was worn through a whole scale ---

func gear_keys() -> Array:
	# What is worn now, as the codex names it: g:gun, m:chip, b:scale:slot.
	var out: Array = []
	for w in weapons:
		out.append("g:%d" % int(w.idx))
	for m in modules:
		out.append("m:" + str(m))
	for bd in bodies:
		out.append("b:%d:%d" % [int(bd.stage), int(bd.slot)])
	return out

func note_gear_win() -> void:
	# A fight won (counted once a place: worn_last_node): each piece worn has one more win in a row in this scale;
	# seven (six places and the colossus) is a whole scale, and that stays. A gap (a fight it missed) starts again.
	var node_id: String = "%d:%d" % [round_index, chosen]
	if str(stats.get("worn_last_node", "")) == node_id:
		return
	stats["worn_last_node"] = node_id
	var worn: Dictionary = stats.get("worn", {})
	var n: int = int(stats.fights)
	for k in gear_keys():
		var w: Dictionary = worn.get(k, {"scale": -1, "wins": 0, "full": false, "last": -9})
		if int(w.scale) != round_index or int(w.last) != n - 1:
			w["scale"] = round_index
			w["wins"] = 0
		w["wins"] = int(w.wins) + 1
		w["last"] = n
		if int(w.wins) >= D.PATH_LAYERS.size() + 1:
			w["full"] = true
		worn[k] = w
	stats["worn"] = worn

func gold_earned() -> Array:
	# At the end of a run won: the pieces that wore through a whole scale and are worn still.
	var worn: Dictionary = stats.get("worn", {})
	var now: Array = gear_keys()
	return now.filter(func(k): return worn.has(k) and bool(worn[k].get("full", false)))

var last_snowball: int = 0   # the growth chips the snowball fleet bumped as the last scale was cleared

func on_scale_cleared() -> int:
	# The snowball fleet: every growth chip held grows its store by 10% (design 3.5; a count or a scale's
	# quota is not a store: the teardown's count and the convert chip's quota stay as they are, A=1).
	if fleet != "snowball":
		return 0
	var n: int = 0
	for id in modules:
		if D.GROWTH.has(str(id)) and RunModules.snowball_bump(self, str(id)):
			n += 1
	return n

func apply_tag(tag: String) -> void:
	match tag:
		"coupon":
			coupon = true
		"cash":
			earn(8)
		"repair":
			heal(D.REPAIR_AMOUNT)
		"module":
			var pool: Array = weighted(module_cards())
			if modules.size() < module_slots() and not pool.is_empty():
				modules.append(str(pool[0].id))
			else:
				earn(6)
		"upgrade":
			var open: Array = weapons.filter(func(w): return int(w.level) < D.MAX_LEVEL)
			if not open.is_empty():
				var w: Dictionary = open[rng.randi() % open.size()]
				w.level = int(w.level) + 1

func lose_money(n: int) -> int:
	# Points taken away, not spent (TODO 480): the reserve engine's tithe, the pledge's three, the golden maw. Not
	# counted as spending and never feeds the profit furnace. Returns what was really taken.
	var lost: int = clampi(n, 0, maxi(0, money))
	money -= lost
	stats["lost"] = int(stats.get("lost", 0)) + lost
	return lost

func pay(amount: int) -> void:
	# Money leaving (a purchase, a refresh, a repair): the profit furnace counts every point spent.
	money -= amount
	stats["spent"] = int(stats.get("spent", 0)) + amount
	if has("profit") and amount > 0:
		var st: Dictionary = RunModules.state(self, "profit")
		st.grow = float(st.get("grow", 0.0)) + float(D.ENGINE.profit.step) * amount

func earn(amount: int) -> void:
	money += amount
	stats.money_earned = int(stats.money_earned) + amount
	stats.peak_money = maxi(int(stats.get("peak_money", 0)), money)

func interest() -> int:
	if round_index == 0:
		return 0   # (TODO 478: the city pays no interest)
	var cap: int = (D.INTEREST_CAP_BONDS if has("bonds") else D.INTEREST_CAP) + (2 if "interest" in orders else 0) - (1 if rung >= 1 else 0)
	return mini(cap, int(money / D.INTEREST_STEP))

func heal(amount: float) -> void:
	hp = minf(core_max, hp + amount)

# --- cards ---

func weapon_cards() -> Array:
	var out: Array = []
	for idx in D.WEAPON_POOL:
		if "w%d" % int(idx) in locked:
			continue
		var lv: int = weapon_level(int(idx))
		if lv == 0:
			out.append({"type": "weapon", "idx": int(idx)})
		elif lv < D.MAX_LEVEL:
			out.append({"type": "upgrade", "idx": int(idx)})
	return out

# --- planetary guns (TODO 461) ---

func body_level(stage_i: int, slot: int) -> int:
	for b in bodies:
		if int(b.stage) == stage_i and int(b.slot) == slot:
			return int(b.level)
	return 0

func body_cards() -> Array:
	# This scale's bodies not held (while a socket is free), and a star more for the ones held.
	var out: Array = []
	if round_index >= 1 and round_index < D.BODY_PICK.size() and bodies.size() < body_slots():
		for k in D.body_slots(round_index):
			if body_level(round_index, k) == 0 and not "b%d:%d" % [round_index, k] in locked:
				out.append({"type": "body", "stage": round_index, "slot": k})
	for b in bodies:
		if int(b.level) < D.BODY_MAX:
			out.append({"type": "body_up", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)})
	return out

func leap_bodies() -> Array:
	# The jump's reward: three of the new scale's bodies to pick one from, free.
	var out: Array = []
	if round_index < 1 or round_index >= D.BODY_PICK.size():
		return out
	for k in D.body_slots(round_index):
		if body_level(round_index, k) == 0 and not "b%d:%d" % [round_index, k] in locked:
			out.append({"type": "body", "stage": round_index, "slot": k})
	shuffle(out)
	var pick: Array = out.slice(0, mini(3, out.size()))
	# (TODO 480: at least one of the three is of a kind already held, when the scale has one)
	var held: Dictionary = RunModules.body_kinds(self)
	if not held.is_empty() and not pick.any(func(c): return held.has(RunModules.body_kind(int(c.stage), int(c.slot)))):
		var same: Array = out.filter(func(c): return held.has(RunModules.body_kind(int(c.stage), int(c.slot))))
		if not same.is_empty() and not pick.is_empty():
			pick[pick.size() - 1] = same[rng.randi() % same.size()]
	return pick

func module_cards() -> Array:
	var out: Array = []
	for id in D.MODULE_POOL:
		if not has(id) and not "m_" + str(id) in locked:
			out.append({"type": "module", "id": id})
	return out

func card_weight(card: Dictionary) -> float:
	# A module's share of its rarity's odds (common 60 / uncommon 32 / rare 8, split among the
	# modules of that rarity); a gun or an upgrade weighs as much as a common module.
	var tiers: Array = [0, 0, 0, 0]
	for id in D.MODULE_POOL:
		tiers[int(D.MODULES[id].rarity)] += 1
	var common: float = float(D.RARITY_WEIGHT[0]) / maxf(1.0, tiers[0])
	if str(card.get("type", "")) != "module":
		return common
	var r: int = int(D.MODULES[str(card.id)].rarity)
	var gw: float = float(fleet_def().get("growth_weight", 1.0)) if D.GROWTH.has(str(card.id)) else 1.0   # (the snowball fleet: x2)
	return float(D.RARITY_WEIGHT[r]) / maxf(1.0, tiers[r]) * gw

func weighted(cards: Array) -> Array:
	# The cards in a random order where heavier ones tend to come first (each draw by weight).
	var keyed: Array = []
	for c in cards:
		keyed.append([pow(rng.randf(), 1.0 / maxf(.001, card_weight(c))), c])
	keyed.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	return keyed.map(func(k): return k[1])

func move_module(from: int, to: int) -> bool:
	# The strip's order is the order a shot runs through the chips: moved at the supply stop.
	if from < 0 or from >= modules.size() or to < 0 or to >= modules.size() or from == to:
		return false
	var id = modules[from]
	modules.remove_at(from)
	modules.insert(to, id)
	return true

# --- the chips' own events (TODO 457) ---

func on_fight_start() -> void:
	# A fight on the route is chosen: the devourer eats its right neighbour, the bounty marks a
	# kind, the counts start again.
	var i: int = modules.find("devour")
	if i >= 0 and i + 1 < modules.size():
		var eaten: String = str(modules[i + 1])
		RunModules.state(self, "devour").grow = RunModules.grow(self, "devour") + 2.0 * RunModules.sell_price(self, eaten)
		modules.remove_at(i + 1)
		mod_state.erase(eaten)
	if has("bounty"):
		RunModules.state(self, "bounty").mark = ["swarm", "armored"][rng.randi() % 2]
	if has("opener"):
		RunModules.state(self, "opener").count = D.OPENER_SHOTS
	if has("echo"):
		RunModules.state(self, "echo").count = 0
	if has("reserve"):
		# (the reserve engine: 10% of the points in hand, taken, not spent)
		last_tithe = lose_money(int(floor(money * float(D.ENGINE.reserve.tithe))))
	if has("pledge"):
		RunModules.state(self, "pledge").count = 0
	if has("charge"):
		RunModules.state(self, "charge")["stacks"] = 0

var jackpot_won: int = 0
var last_tithe: int = 0

func on_fight_end(clean: bool) -> void:
	# A fight won: the streak grows (a leak already cleared it), the capacitor's price rises.
	jackpot_won = 0
	if has("compound"):
		var cst: Dictionary = RunModules.state(self, "compound")
		cst.grow = (1.0 + float(cst.get("grow", 0.0))) * float(D.ENGINE.compound.rate) - 1.0
	if has("jackpot") and RunModules.pity_roll(self, "jackpot", rng):
		jackpot_won = int(D.GAMBLE.jackpot.cash)
		earn(jackpot_won)
	if has("streak"):
		var st: Dictionary = RunModules.state(self, "streak")
		st.grow = minf(D.STREAK_MAX, float(st.grow) + D.STREAK_STEP) if clean else 0.0
	if has("capacitor"):
		var st2: Dictionary = RunModules.state(self, "capacitor")
		st2.sell = int(st2.sell) + 1
	if has("opener"):
		RunModules.state(self, "opener").count = D.OPENER_SHOTS

func on_leak() -> void:
	# A threat got through (run_combat.gd): the streak is lost at once.
	if has("streak"):
		RunModules.state(self, "streak").grow = 0.0

func on_kill(arch: String) -> void:
	# A threat shot down (run_combat.gd): the bounty pays on its marked kind.
	if has("bounty") and arch != "" and str(RunModules.state(self, "bounty").mark) == arch:
		var st: Dictionary = RunModules.state(self, "bounty")
		st.grow = float(st.grow) + D.BOUNTY_STEP

func on_sell(id: String) -> void:
	# A chip sold at the supply stop: the scrap armour grows.
	stats.sold = int(stats.get("sold", 0)) + 1
	if id != "scrap" and has("scrap"):
		var st: Dictionary = RunModules.state(self, "scrap")
		st.grow = float(st.grow) + D.SCRAP_STEP
	mod_state.erase(id)

func on_refresh() -> void:
	pass  # (no chip of the first batch grows on a refresh; the hook is kept for the next)

func fleet_def() -> Dictionary:
	return D.FLEETS.get(fleet, D.FLEETS.standard)

func weapon_slots() -> int:
	return int(fleet_def().weapon_slots) + (1 if "slot_gun" in orders else 0)

func body_slots() -> int:
	return int(fleet_def().body_slots) + (1 if "slot_body" in orders else 0)

func lone_slots() -> int:
	# The gun places the lone gun counts empty against (the slim fleet's one place still reads three).
	return int(fleet_def().lone_slots) + (1 if "slot_gun" in orders else 0) - weapons.size()

func module_slots() -> int:
	# (the slot perk: from the second scale at level 1, from the start at level 2)
	var perk: int = int(perks.get("slot", 0))
	var extra: int = 1 if perk >= 2 or (perk == 1 and round_index >= 1) else 0
	return int(fleet_def().module_slots) + (1 if "slot_chip" in orders else 0) + extra

func needs_slot(card: Dictionary) -> bool:
	# A new weapon or module with every slot full: the player picks one to replace.
	match str(card.type):
		"weapon":
			return weapons.size() >= weapon_slots()
		"module":
			return modules.size() >= module_slots()
		"body":
			return bodies.size() >= body_slots()
	return false

func apply_card(card: Dictionary, replace: int = -1) -> bool:
	match str(card.type):
		"weapon":
			if owns_weapon(int(card.idx)):
				return false
			if weapons.size() >= weapon_slots():
				if replace < 0 or replace >= weapons.size():
					return false
				money += weapon_sell_value(replace)   # (the gun it takes the place of is broken up for its sale price)
				weapons.remove_at(replace)
			weapons.append({"idx": int(card.idx), "level": 1})
		"upgrade":
			for w in weapons:
				if int(w.idx) == int(card.idx) and int(w.level) < D.MAX_LEVEL:
					w.level = int(w.level) + 1
					return true
			return false
		"module":
			if has(str(card.id)):
				return false
			if modules.size() >= module_slots():
				if replace < 0 or replace >= modules.size():
					return false
				modules.remove_at(replace)
			modules.append(str(card.id))
			if str(card.id) == "compound":
				# (picked up late: credited with half the fights already won, then growing every fight)
				RunModules.state(self, "compound").grow = pow(float(D.ENGINE.compound.rate), floor(float(stats.fights) * float(D.ENGINE.compound.back_fill))) - 1.0
		"body":
			if body_level(int(card.stage), int(card.slot)) > 0:
				return false
			if bodies.size() >= body_slots():
				if replace < 0 or replace >= bodies.size():
					return false
				bodies.remove_at(replace)
			bodies.append({"stage": int(card.stage), "slot": int(card.slot), "level": 1})
		"body_up":
			for b in bodies:
				if int(b.stage) == int(card.stage) and int(b.slot) == int(card.slot) and int(b.level) < D.BODY_MAX:
					b.level = int(b.level) + 1
					return true
			return false
		"repair":
			heal(D.REPAIR_AMOUNT)
	return true

# --- shop, after every fight won ---

func card_price(card: Dictionary) -> int:
	match str(card.type):
		"weapon":
			return D.weapon_price(int(card.idx))
		"module":
			return D.module_price(str(card.id))
		"repair":
			return D.REPAIR_PRICE
		"upgrade":
			return int(D.upgrade_price(weapon_level(int(card.idx))) * float(fleet_def().get("upgrade_mult", 1.0)))
		"body":
			# (an earlier scale's gun on the shelf costs what this scale's would)
			var ps: int = int(round_index) if bool(card.get("old", false)) else int(card.stage)
			return int(D.BODY_PRICE[clampi(ps, 0, D.BODY_PRICE.size() - 1)])
		"body_up":
			return D.upgrade_price(body_level(int(card.stage), int(card.slot)))
	return 0

func price_now(card: Dictionary) -> int:
	if coupon:
		return 0
	var p: int = card_price(card) - (1 if "discount" in orders else 0)
	if bool(card.get("deal", false)):
		p = int(ceil(card_price(card) * .5)) - (1 if "discount" in orders else 0)   # (the market's half price)
	elif str(market.get("kind", "")) == "surge" and str(market.get("type", "")) == card_class(card):
		p += D.MARKET_SURGE
	return maxi(1, p)

func card_class(card: Dictionary) -> String:
	# The market's two kinds of goods: guns (and their stars) and chips.
	match str(card.get("type", "")):
		"weapon", "upgrade", "body", "body_up":
			return "gun"
		"module":
			return "chip"
	return ""

func refresh_base() -> int:
	return 1 if "reroll" in orders else D.REFRESH_BASE

func roll_shop(keep_cost := false) -> void:
	# SHOP_ITEMS cards (new guns, modules, upgrades of guns held, mixed), two crates, and the
	# scale's standing order; locked cards stay while they can still be bought.
	var kept: Array = []
	for s0 in shop:
		if bool(s0.locked) and not bool(s0.sold) and still_valid(s0.card):
			s0.card.erase("deal")   # (a market word is for one stop: a kept card gets a fresh price)
			kept.append(s0)
	var kept_packs: Array = packs.filter(func(pk): return bool(pk.get("locked", false)) and not bool(pk.sold) and pack_pool(str(pk.id)).size() > 0)
	var stock: Array = weighted(weapon_cards() + module_cards() + body_cards())
	# TODO 477: one place on the shelf always answers this scale's colossus rule (a locked one that
	# does already counts; one that answered another rule is an ordinary card now).
	var crule: String = counter_rule()
	for x in kept:
		if str(x.card.get("counter", "")) != crule:
			x.card.erase("counter")
	var cslot: int = -1
	if crule != "" and not kept.any(func(x): return str(x.card.get("counter", "")) == crule):
		for slot in D.SHOP_ITEMS:
			if kept.filter(func(x): return int(x.slot) == slot).is_empty():
				cslot = slot
				break
	shop = []
	for slot in D.SHOP_ITEMS:
		var old: Array = kept.filter(func(x): return int(x.slot) == slot)
		if not old.is_empty():
			shop.append(old[0])
			continue
		var card: Dictionary = {}
		if slot == cslot:
			var answers: Array = weighted(counter_pool(crule))
			while not answers.is_empty() and card.is_empty():
				var a: Dictionary = answers.pop_front()
				if not kept.any(func(x): return card_key(x.card) == card_key(a)):
					card = a.duplicate()
					card["counter"] = crule
		while not stock.is_empty() and card.is_empty():
			var c: Dictionary = stock.pop_front()
			if not shop.any(func(x): return card_key(x.card) == card_key(c)) and not kept.any(func(x): return card_key(x.card) == card_key(c)):
				card = c
		shop.append({"slot": slot, "card": card, "locked": false, "sold": card.is_empty()})
	if not keep_cost:
		old_body_goods(kept)
	roll_packs(kept_packs)
	if not keep_cost:
		roll_market()
	elif str(market.get("kind", "")) == "deal" and not bool(market.get("used", false)):
		var ds: int = int(market.get("slot", -1))
		if ds >= 0 and ds < shop.size() and not bool(shop[ds].sold) and not shop[ds].card.is_empty():
			shop[ds].card["deal"] = true   # (the cut price stays on that shelf place through a refresh)
	if not keep_cost:
		repaired = false
		dismantled = false
		refresh_cost = refresh_base()
		free_refresh = int(perks.get("refresh", 0)) + int(fleet_def().get("free_refresh", 0))

func old_body_goods(kept: Array) -> void:
	# TODO 480 (design 2.1): at a stop past the city, 12% of the time one new card on the shelf is a
	# planetary gun of an earlier scale (or this one), not held, at this scale's price.
	if round_index < 1 or rng.randf() >= D.OLD_BODY:
		return
	var pool: Array = []
	for s in range(1, mini(round_index, D.BODY_PICK.size() - 1) + 1):
		for k in D.body_slots(s):
			if body_level(s, int(k)) == 0 and not "b%d:%d" % [s, int(k)] in locked:
				pool.append({"type": "body", "stage": s, "slot": int(k), "old": true})
	var places: Array = []
	for i in shop.size():
		if not kept.has(shop[i]) and str(shop[i].card.get("counter", "")) == "":
			places.append(i)
	pool = pool.filter(func(c): return not shop.any(func(x): return card_key(x.card) == card_key(c)))
	if pool.is_empty() or places.is_empty():
		return
	var at: int = int(places[rng.randi() % places.size()])
	shop[at].card = pool[rng.randi() % pool.size()]
	shop[at].sold = false

func card_key(card: Dictionary) -> String:
	# What a card is, whatever the shop has written on it (a price word, the answer mark).
	return "%s|%s|%s|%s|%s" % [str(card.get("type", "")), str(card.get("idx", "")), str(card.get("id", "")), str(card.get("stage", "")), str(card.get("slot", ""))]

func counter_rule() -> String:
	# The colossus rule the stop's answering card is for: this scale's, or (at the stop between two
	# scales) the next one's, drawn as the colossus fell. A run from an old file waits for its scale to open.
	# (TODO 480: the first rule still in force: with two rules and the waiver on the first, the second)
	var first: String = str(rules()[0])
	if first == "":
		return ""
	return first if (rule_rolled_for == round_index or not round_over()) else ""

func counter_pool(rule_id: String) -> Array:
	# The cards on offer that answer that rule: its guns (new, or a star more), its chips, its planetary guns.
	var spec: Dictionary = D.COUNTERS.get(rule_id, {})
	var out: Array = []
	for c in weapon_cards():
		if int(c.idx) in spec.get("weapons", []):
			out.append(c)
	for c in module_cards():
		if str(c.id) in spec.get("modules", []) and D.MODULES.has(str(c.id)):
			out.append(c)
	for c in body_cards():
		if body_answers(str(spec.get("bodies", "")), c):
			out.append(c)
	return out

func body_answers(kind: String, card: Dictionary) -> bool:
	if kind == "" or not str(card.get("type", "")) in ["body", "body_up"]:
		return false
	if kind == "all":
		return true
	var stage_i: int = int(card.stage)
	var slot_i: int = int(card.slot)
	if stage_i < 0 or stage_i >= Classic.BODIES.size() or slot_i >= Classic.BODIES[stage_i].size():
		return false
	var attack: String = str(Classic.BODIES[stage_i][slot_i].attack)
	var every: int = int(Classic.ATTACK_EVERY.get(attack, 1))
	match kind:
		"heavy":
			return every >= 3
		"fast":
			return every <= 2
		"area":
			return attack in D.COUNTER_AREA
	return false

func still_valid(card: Dictionary) -> bool:
	# A locked card stays only while it can still be bought (not owned since, not maxed).
	match str(card.type):
		"weapon":
			return not owns_weapon(int(card.idx))
		"module":
			return not has(str(card.id))
		"upgrade":
			var lv: int = weapon_level(int(card.idx))
			return lv > 0 and lv < D.MAX_LEVEL
		"body":
			return body_level(int(card.stage), int(card.slot)) == 0 and (bodies.size() < body_slots() or bool(card.get("old", false)))
		"body_up":
			var bl: int = body_level(int(card.stage), int(card.slot))
			return bl > 0 and bl < D.BODY_MAX
	return true

func refresh_cost_now() -> int:
	# What a refresh costs in points now: the base, less one for each planetary gun with the depot chip (1 at least).
	if has("depot"):
		return maxi(1, refresh_cost - bodies.size())
	return refresh_cost

func refresh_price() -> int:
	return 0 if free_refresh > 0 else refresh_cost_now()

func refresh_shop() -> bool:
	if free_refresh > 0:
		free_refresh -= 1   # (the refresh perk, the market fleet: this stop's first ones are free, and do not raise the price)
		stats["refreshes"] = int(stats.get("refreshes", 0)) + 1
		roll_shop(true)
		on_refresh()
		return true
	var cost: int = refresh_cost_now()
	if money < cost:
		return false
	stats["refreshes"] = int(stats.get("refreshes", 0)) + 1
	pay(cost)
	refresh_cost += 0 if "reroll" in orders else 1
	roll_shop(true)
	on_refresh()
	return true

func buy(slot: int, replace: int = -1) -> bool:
	if slot < 0 or slot >= shop.size():
		return false
	var s: Dictionary = shop[slot]
	if bool(s.sold) or s.card.is_empty():
		return false
	var price: int = price_now(s.card)
	if money < price:
		return false
	if not apply_card(s.card, replace):
		return false
	pay(price)
	coupon = false
	if bool(s.card.get("deal", false)):
		market["used"] = true
	s.sold = true
	s.locked = false
	return true

func lock_limit() -> int:
	return D.LOCK_LIMIT + int(perks.get("lock", 0))

func locks_held() -> int:
	var n: int = 0
	for s in shop:
		if bool(s.locked) and not bool(s.sold):
			n += 1
	for pk in packs:
		if bool(pk.get("locked", false)) and not bool(pk.sold):
			n += 1
	return n

func release_lock_for_new() -> void:
	# One lock more than the limit lets go the first one held (the lock moves).
	while locks_held() >= lock_limit():
		var freed: bool = false
		for s in shop:
			if bool(s.locked):
				s.locked = false
				freed = true
				break
		if not freed:
			for pk in packs:
				if bool(pk.get("locked", false)):
					pk.locked = false
					freed = true
					break
		if not freed:
			break

func toggle_lock(slot: int) -> void:
	if slot >= 0 and slot < shop.size() and not bool(shop[slot].sold):
		if not bool(shop[slot].locked):
			release_lock_for_new()
		shop[slot].locked = not bool(shop[slot].locked)

func toggle_lock_pack(i: int) -> void:
	if i >= 0 and i < packs.size() and not bool(packs[i].sold):
		if not bool(packs[i].get("locked", false)):
			release_lock_for_new()
		packs[i]["locked"] = not bool(packs[i].get("locked", false))

func pack_price(id: String) -> int:
	var p: int = int(D.PACKS[id].price)
	if bool(fleet_def().get("pack_half", false)):
		p = int(p / 2)   # (the market fleet: half price, rounded down)
	return maxi(1, p - (1 if "discount" in orders else 0))

func pack_cost(id: String) -> int:
	# What a pack costs now: nothing for the run's first, or with a coupon.
	return 0 if (not free_pack_used or coupon) else pack_price(id)

func pack_pool(id: String) -> Array:
	# What a pack could show right now: no gun or chip already held (a gun held shows as its star).
	match id:
		"weapon":
			return weapon_cards()
		"module":
			return module_cards()
		"rare":
			return module_cards().filter(func(c): return int(D.MODULES[str(c.id)].rarity) >= 2)
		"legend":
			# (TODO 517: 全押 won: the highest rarity left to take, the next one down to make up three)
			var all: Array = module_cards()
			var top: int = -1
			for c in all:
				top = maxi(top, int(D.MODULES[str(c.id)].rarity))
			var best: Array = all.filter(func(c): return int(D.MODULES[str(c.id)].rarity) == top)
			if best.size() < int(D.PACKS.legend.n):
				best += all.filter(func(c): return int(D.MODULES[str(c.id)].rarity) == top - 1)
			return best
	return []

func roll_packs(kept_packs: Array) -> void:
	# One pack on the shelf, two at PACK_TWO; a locked one stays and counts. Kinds by weight, never
	# the same twice, never one with nothing to show.
	var want: int = 2 if rng.randf() < D.PACK_TWO else 1
	var out: Array = kept_packs.duplicate()
	var have: Array = out.map(func(pk): return str(pk.id))
	while out.size() < want:
		var ids: Array = []
		var total: float = 0.0
		for id in D.PACKS:
			if not id in have and float(D.PACKS[id].weight) > 0.0 and pack_pool(str(id)).size() > 0:   # (TODO 517: a prize pack is never on a shelf)
				ids.append(str(id))
				total += float(D.PACKS[id].weight)
		if ids.is_empty():
			break
		var r: float = rng.randf() * total
		var pick: String = ids[ids.size() - 1]
		for id in ids:
			r -= float(D.PACKS[id].weight)
			if r <= 0.0:
				pick = id
				break
		out.append({"id": pick, "sold": false, "locked": false})
		have.append(pick)
	packs = out

func card_name(card: Dictionary) -> String:
	match str(card.get("type", "")):
		"weapon":
			return D.weapon_name(int(card.idx))
		"upgrade":
			return D.t("%s 升级") % D.weapon_name(int(card.idx))
		"module":
			return str(D.MODULES[str(card.id)].name)
		"body":
			return str(D.BODY_NAMES.get("%d:%d" % [int(card.stage), int(card.slot)], D.t("天体炮")))
		"body_up":
			return str(D.BODY_NAMES.get("%d:%d" % [int(card.stage), int(card.slot)], D.t("天体炮"))) + D.t(" 升星")
	return ""

func roll_market() -> void:
	# The market's one word for this stop (or none): a half price on a card, two points more on a kind,
	# a few points given.
	var kinds: Array = D.MARKET.keys()
	var total: float = 0.0
	for k in kinds:
		total += float(D.MARKET[k].weight)
	var r: float = rng.randf() * total
	var kind: String = "none"
	for k in kinds:
		r -= float(D.MARKET[k].weight)
		if r <= 0.0:
			kind = str(k)
			break
	market = {"kind": "none"}
	match kind:
		"deal":
			var open: Array = []
			for i in shop.size():
				if not bool(shop[i].sold) and not shop[i].card.is_empty():
					open.append(i)
			if not open.is_empty():
				var slot: int = int(open[rng.randi() % open.size()])
				shop[slot].card["deal"] = true
				market = {"kind": "deal", "slot": slot, "name": card_name(shop[slot].card), "used": false}
		"surge":
			var t: String = ["gun", "chip"][rng.randi() % 2]
			market = {"kind": "surge", "type": t, "name": D.t("炮") if t == "gun" else D.t("芯片")}
		"gift":
			earn(D.MARKET_GIFT)
			market = {"kind": "gift", "cash": D.MARKET_GIFT}
			if not last_pay.is_empty():
				last_pay["market_cash"] = D.MARKET_GIFT   # (the cash-out counts it in)

func market_text() -> String:
	match str(market.get("kind", "none")):
		"deal":
			return str(D.MARKET.deal.text) % str(market.get("name", ""))
		"surge":
			return str(D.MARKET.surge.text) % str(market.get("name", ""))
		"gift":
			return str(D.MARKET.gift.text) % int(market.get("cash", 0))
	return ""

func buy_pack(i: int) -> Array:
	# Pay for a pack and tear it open: the cards to choose from (none if it can't be bought). The pack
	# is spent the moment it is paid for: not choosing gives no money back.
	if i < 0 or i >= packs.size() or bool(packs[i].sold) or not open_cards.is_empty():
		return []
	var id: String = str(packs[i].id)
	var price: int = pack_cost(id)
	if money < price:
		return []
	var pool: Array = pack_pool(id)
	if pool.is_empty():
		return []
	pay(price)
	if not free_pack_used:
		free_pack_used = true   # (the run's first pack: free, and a coupon is kept for something else)
	else:
		coupon = false
	packs[i].sold = true
	packs[i]["locked"] = false
	pool = weighted(pool)
	var choices: Array = pool.slice(0, mini(int(D.PACKS[id].n), pool.size()))
	open_pack = id
	open_cards = choices.duplicate(true)
	pack_free = false
	return choices

func close_pack() -> void:
	open_pack = ""
	open_cards = []
	pack_free = false

func order_price() -> int:
	return int(D.ORDERS[str(order_offer.id)].price) if not order_offer.is_empty() else 0

func buy_order() -> bool:
	if order_offer.is_empty() or bool(order_offer.sold) or money < order_price():
		return false
	pay(order_price())
	order_offer.sold = true
	var id: String = str(order_offer.id)
	orders.append(id)
	if id == "armor":
		core_max += 25.0
		hp = core_max
	if id == "reroll":
		refresh_cost = mini(refresh_cost, 1)
	return true

func repair_price() -> int:
	return maxi(1, D.REPAIR_PRICE - (1 if "discount" in orders else 0))

func buy_repair() -> bool:
	if repaired or money < repair_price() or hp >= core_max:
		return false
	pay(repair_price())
	repaired = true
	heal(D.REPAIR_AMOUNT)
	return true

func sell_value(card: Dictionary) -> int:
	if str(card.get("type", "")) == "module":
		return RunModules.sell_price(self, str(card.id))
	return int(card_price(card) / 2)

func weapon_sell_value(i: int) -> int:
	var w: Dictionary = weapons[i]
	return sell_value({"type": "weapon", "idx": int(w.idx)}) + (int(w.level) - 1) * 2

func can_dismantle(slot: int) -> bool:
	# A gun on offer with every gun slot full can be broken up for its sale price instead of
	# bought (TODO 462): once per supply stop, so the refreshes never turn into a mint.
	if dismantled or slot < 0 or slot >= shop.size():
		return false
	var s: Dictionary = shop[slot]
	return not bool(s.sold) and not s.card.is_empty() and str(s.card.type) == "weapon" and weapons.size() >= weapon_slots()

func dismantle(slot: int) -> bool:
	if not can_dismantle(slot):
		return false
	var s: Dictionary = shop[slot]
	money += sell_value(s.card)
	s.sold = true
	s.locked = false
	dismantled = true
	if has("teardown"):
		RunModules.on_teardown(self)
	return true

func sell_weapon(i: int) -> bool:
	if i < 0 or i >= weapons.size() or weapons.size() <= 1:
		return false  # the core keeps at least one gun
	money += weapon_sell_value(i)
	weapons.remove_at(i)
	return true

func sell_module(i: int) -> bool:
	if i < 0 or i >= modules.size():
		return false
	var id: String = str(modules[i])
	money += sell_value({"type": "module", "id": id})
	modules.remove_at(i)
	on_sell(id)
	return true

# --- keeping a run (TODO 457: the chips' state goes with it) ---

const SAVE_KEYS := ["round_index", "path", "step", "chosen", "rule", "hp", "money", "weapons", "bodies", "modules", "mod_state",
	"shop", "packs", "market", "open_pack", "open_cards", "free_pack_used", "order_offer", "orders", "repaired", "dismantled", "locked", "perks", "banked", "free_refresh", "core_max", "refresh_cost", "coupon", "over", "rewinds", "won",
	"last_pay", "stats", "rule_rolled_for", "fleet", "rung", "rule2", "waiver_mark", "stake_next", "stake", "allin_scale", "rare_scale", "stake_pot", "stake_chip", "pack_drop", "pack_free"]

func to_save() -> Dictionary:
	var out: Dictionary = {"seed": int(rng.seed), "rng_state": int(rng.state)}
	for k in SAVE_KEYS:
		var v = get(k)
		out[k] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	return out

func from_save(d: Dictionary) -> void:
	rng.seed = int(d.get("seed", 0))
	rng.state = int(d.get("rng_state", rng.state))
	for k in SAVE_KEYS:
		if d.has(k):
			var v = d[k]
			set(k, v.duplicate(true) if (v is Array or v is Dictionary) else v)
	migrate()

func migrate() -> void:
	# Modules taken out of the game (salvage): each one held is sold back at its old price.
	for i in range(modules.size() - 1, -1, -1):
		var id: String = str(modules[i])
		if D.RETIRED.has(id) or not D.MODULES.has(id):
			money += int(D.RETIRED.get(id, 1))
			modules.remove_at(i)
			mod_state.erase(id)

# --- the end ---

func meta_points() -> int:
	# Shown at the end of a run; spent in the next step (局外成长, not in this prototype).
	var pts: int = D.META_BASE + D.META_PER_SCALE * round_index + int(D.META_PER_FIGHT * int(stats.fights)) + (D.META_WIN if won else 0)
	return int(pts * (1.0 + D.RUNG_META * rung)) if won else pts   # (TODO 480: a run won at rung N, x (1 + 0.1 N))
