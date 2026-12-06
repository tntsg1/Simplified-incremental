extends RefCounted
# Expedition (TODO 444): one run's state and rules, apart from the fight itself (run_combat.gd).
# The route (TODO 445): each scale's ten places lie on a path across the zone chart — one, then
# four forks of two, then one, then the colossus. Every fight won pays, gives its bonus, opens the
# shop, and the next fork's two places open.
# Pure logic: no nodes, so tests drive it directly.
const D = preload("res://scripts/run/run_data.gd")
const RunModules = preload("res://scripts/run/run_modules.gd")

var rng := RandomNumberGenerator.new()
var round_index: int = 0          # 0-based; the prototype runs D.ROUNDS of them
var path: Array = []               # {zone, step, kind, trait, tag, state}; state: upcoming/done/missed
var step: int = 0                  # the route step to play next (PATH_LAYERS.size() = the colossus)
var chosen: int = -1               # the path node being played, or -1 while choosing
var rule: String = ""              # this scale's boss rule
var hp: float = D.CORE_MAX
var money: int = D.START_MONEY
var weapons: Array = []            # {idx, level}
var bodies: Array = []             # planetary guns {stage, slot, level} (TODO 461)
var modules: Array = []            # ids, in the strip's order (left to right: the order a shot runs through them)
var mod_state: Dictionary = {}     # module id -> {grow, count, sell, mark} (TODO 457; run_modules.gd)
var shop: Array = []               # {slot, card, locked, sold}: the SHOP_ITEMS cards on offer
var packs: Array = []              # {id, sold}: the two supply crates
var order_offer: Dictionary = {}   # {id, sold}: this scale's standing order on offer
var orders: Array = []             # standing orders bought (kept for the run)
var repaired: bool = false         # one repair per supply stop
var core_max: float = D.CORE_MAX
var refresh_cost: int = D.REFRESH_BASE
var coupon: bool = false           # the coupon tag: the next shop's first buy is free
var over: bool = false
var rewinds: int = D.REWINDS        # lost fights the run can still take back
var won: bool = false
var last_pay: Dictionary = {}      # what the last fight paid: {base, clean, interest}
var stats := {"fights": 0, "bosses": 0, "kills": 0, "damage": {}, "best_hit": 0.0, "money_earned": 0}

func start(seed_value: int) -> void:
	rng.seed = seed_value
	round_index = 0
	hp = D.CORE_MAX
	money = D.START_MONEY
	weapons = [{"idx": 0, "level": 1}]
	modules = []
	bodies = []
	mod_state = {}
	shop = []
	packs = []
	orders = []
	order_offer = {}
	core_max = D.CORE_MAX
	coupon = false
	over = false
	won = false
	last_pay = {}
	stats = {"fights": 0, "bosses": 0, "kills": 0, "damage": {}, "best_hit": 0.0, "money_earned": 0}
	open_round()

# --- the scale's route ---

func open_round() -> void:
	# Sweep the chart round its centre from a random bearing: each step lies next to the last,
	# so the route's lines run round the chart instead of across it (and never through Earth).
	var chart: Array = D.CHART[mini(round_index, D.CHART.size() - 1)]
	var from: float = rng.randf() * TAU
	var sweep := func(i: int) -> float:
		var v: Vector2 = chart[i]
		return fposmod(atan2(v.y, v.x) - from, TAU) if v.length() > .3 else -1.0
	var order: Array = range(D.ZONES)
	order.sort_custom(func(x, y): return float(sweep.call(x)) < float(sweep.call(y)))
	var traits: Array = D.TRAITS.keys()
	var tags: Array = []
	path = []
	var k: int = 0
	for st in D.PATH_LAYERS.size():
		var n: int = int(D.PATH_LAYERS[st])
		var elite_at: int = -1
		if n == 2 and rng.randf() < D.ELITE_FORK:
			elite_at = rng.randi() % 2
		elif n == 1 and st > 0:
			elite_at = 0  # the last place before the colossus is always an elite
		for j in n:
			var kind: String = "big" if j == elite_at else "small"
			if tags.is_empty():
				tags = D.TAG_POOL.duplicate()
				shuffle(tags)
			var tag: String = ""
			if kind == "big" or rng.randf() < D.PLAIN_TAG:
				tag = str(tags.pop_back())
			path.append({"zone": int(order[k]), "step": st, "kind": kind, "trait": traits[rng.randi() % traits.size()], "tag": tag, "state": "upcoming"})
			k += 1
	path.append({"zone": D.ZONES, "step": D.PATH_LAYERS.size(), "kind": "boss", "trait": "mixed", "tag": "", "state": "upcoming"})
	step = 0
	chosen = -1
	rule = D.RULE_POOL[rng.randi() % D.RULE_POOL.size()]
	# A standing order not yet held goes on offer for this scale.
	var free_orders: Array = D.ORDER_POOL.filter(func(o): return not o in orders)
	order_offer = {"id": free_orders[rng.randi() % free_orders.size()], "sold": false} if not free_orders.is_empty() else {}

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
	# Every place of the next step (each step is a fork: the route joins them all).
	var out: Array = []
	for j in path.size():
		if int(path[j].step) == int(path[i].step) + 1:
			out.append(j)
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

func rules() -> Array:
	return [rule]

func round_mult() -> float:
	return float(D.ROUND_HP[mini(round_index, D.ROUND_HP.size() - 1)])

func boss_mult() -> float:
	return round_mult() * pow(step_growth(), D.BOSS_STEP) * float(D.BLINDS.boss.hp) * float(D.BOSS_ROUND[mini(round_index, D.BOSS_ROUND.size() - 1)])

func step_growth() -> float:
	return float(D.STEP_GROWTH[mini(round_index, D.STEP_GROWTH.size() - 1)])

func enemy_mult(blind: Dictionary = {}) -> float:
	var b: Dictionary = blind if not blind.is_empty() else current()
	# TODO 460: the scale's base x STEP_GROWTH per step along its route x the fight's kind (plain 1,
	# elite 1.5): beyond what levelling the guns (x1.45 a level) keeps up with; only the chips'
	# multipliers do.
	return round_mult() * pow(step_growth(), int(b.get("step", 0))) * float(D.BLINDS[str(b.get("kind", "small"))].hp)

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

func fight_won(clean: bool, crashed: bool = false, kills: int = 0) -> void:
	# Pay for the fight and give its bonus, then move on; every fight won opens the shop (the
	# caller shows it). The other place of the fork is passed by.
	var b: Dictionary = current()
	if b.is_empty():
		return
	b.state = "done"
	for n in path:
		if int(n.step) == int(b.step) and str(n.state) == "upcoming":
			n.state = "missed"
	var kind: String = str(b.kind)
	stats.fights += 1
	var base: int = blind_cash(kind)
	if kind == "boss":
		stats.bosses += 1
		if crashed:
			base = int(base / 2)
	var bonus: int = D.CLEAN_CASH if clean else 0
	var bounty: int = mini(D.KILL_CAP, int(kills / D.KILL_STEP))
	earn(base + bonus + bounty)
	var gain: int = interest()
	earn(gain)
	on_fight_end(clean)
	var tag: String = str(b.get("tag", ""))
	var before_tag: int = money
	if tag != "":
		apply_tag(tag)
	last_pay = {"base": base, "clean": bonus, "interest": gain, "kind": kind, "zone": int(b.zone), "step": int(b.step), "crashed": crashed, "tag": tag,
		"kills": kills, "bounty": bounty, "tag_cash": money - before_tag}
	step += 1
	chosen = -1
	if kind == "boss":
		round_index += 1
		if round_index >= D.ROUNDS:
			over = true
			won = true
			return
	roll_shop()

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

func earn(amount: int) -> void:
	money += amount
	stats.money_earned = int(stats.money_earned) + amount

func interest() -> int:
	var cap: int = (D.INTEREST_CAP_BONDS if has("bonds") else D.INTEREST_CAP) + (2 if "interest" in orders else 0)
	return mini(cap, int(money / D.INTEREST_STEP))

func heal(amount: float) -> void:
	hp = minf(core_max, hp + amount)

# --- cards ---

func weapon_cards() -> Array:
	var out: Array = []
	for idx in D.WEAPON_POOL:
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
	if round_index >= 1 and round_index < D.BODY_COUNT.size() and bodies.size() < D.BODY_SLOTS:
		for k in int(D.BODY_COUNT[round_index]):
			if body_level(round_index, k) == 0:
				out.append({"type": "body", "stage": round_index, "slot": k})
	for b in bodies:
		if int(b.level) < D.BODY_MAX:
			out.append({"type": "body_up", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)})
	return out

func leap_bodies() -> Array:
	# The jump's reward: three of the new scale's bodies to pick one from, free.
	var out: Array = []
	if round_index < 1 or round_index >= D.BODY_COUNT.size():
		return out
	for k in int(D.BODY_COUNT[round_index]):
		if body_level(round_index, k) == 0:
			out.append({"type": "body", "stage": round_index, "slot": k})
	shuffle(out)
	return out.slice(0, mini(3, out.size()))

func module_cards() -> Array:
	var out: Array = []
	for id in D.MODULE_POOL:
		if not has(id):
			out.append({"type": "module", "id": id})
	return out

func card_weight(card: Dictionary) -> float:
	# A module's share of its rarity's odds (common 60 / uncommon 32 / rare 8, split among the
	# modules of that rarity); a gun or an upgrade weighs as much as a common module.
	var tiers: Array = [0, 0, 0]
	for id in D.MODULE_POOL:
		tiers[int(D.MODULES[id].rarity)] += 1
	var common: float = float(D.RARITY_WEIGHT[0]) / maxf(1.0, tiers[0])
	if str(card.get("type", "")) != "module":
		return common
	var r: int = int(D.MODULES[str(card.id)].rarity)
	return float(D.RARITY_WEIGHT[r]) / maxf(1.0, tiers[r])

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

func on_fight_end(clean: bool) -> void:
	# A fight won: the streak grows (a leak already cleared it), the capacitor's price rises.
	if has("streak"):
		var st: Dictionary = RunModules.state(self, "streak")
		st.grow = (float(st.grow) + D.STREAK_STEP) if clean else 0.0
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
	if id != "scrap" and has("scrap"):
		var st: Dictionary = RunModules.state(self, "scrap")
		st.grow = float(st.grow) + D.SCRAP_STEP
	mod_state.erase(id)

func on_refresh() -> void:
	pass  # (no chip of the first batch grows on a refresh; the hook is kept for the next)

func weapon_slots() -> int:
	return D.WEAPON_SLOTS + (1 if "slot_gun" in orders else 0)

func module_slots() -> int:
	return D.MODULE_SLOTS + (1 if "slot_chip" in orders else 0)

func needs_slot(card: Dictionary) -> bool:
	# A new weapon or module with every slot full: the player picks one to replace.
	match str(card.type):
		"weapon":
			return weapons.size() >= weapon_slots()
		"module":
			return modules.size() >= module_slots()
		"body":
			return bodies.size() >= D.BODY_SLOTS
	return false

func apply_card(card: Dictionary, replace: int = -1) -> bool:
	match str(card.type):
		"weapon":
			if owns_weapon(int(card.idx)):
				return false
			if weapons.size() >= weapon_slots():
				if replace < 0 or replace >= weapons.size():
					return false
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
		"body":
			if body_level(int(card.stage), int(card.slot)) > 0:
				return false
			if bodies.size() >= D.BODY_SLOTS:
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
			return D.upgrade_price(weapon_level(int(card.idx)))
		"body":
			return int(D.BODY_PRICE[clampi(int(card.stage), 0, D.BODY_PRICE.size() - 1)])
		"body_up":
			return D.upgrade_price(body_level(int(card.stage), int(card.slot)))
	return 0

func price_now(card: Dictionary) -> int:
	if coupon:
		return 0
	return maxi(1, card_price(card) - (1 if "discount" in orders else 0))

func refresh_base() -> int:
	return 1 if "reroll" in orders else D.REFRESH_BASE

func roll_shop(keep_cost := false) -> void:
	# SHOP_ITEMS cards (new guns, modules, upgrades of guns held, mixed), two crates, and the
	# scale's standing order; locked cards stay while they can still be bought.
	var kept: Array = []
	for s0 in shop:
		if bool(s0.locked) and not bool(s0.sold) and still_valid(s0.card):
			kept.append(s0)
	var stock: Array = weighted(weapon_cards() + module_cards() + body_cards())
	shop = []
	for slot in D.SHOP_ITEMS:
		var old: Array = kept.filter(func(x): return int(x.slot) == slot)
		if not old.is_empty():
			shop.append(old[0])
			continue
		var card: Dictionary = {}
		while not stock.is_empty() and card.is_empty():
			var c: Dictionary = stock.pop_front()
			if not shop.any(func(x): return x.card.hash() == c.hash()):
				card = c
		shop.append({"slot": slot, "card": card, "locked": false, "sold": card.is_empty()})
	if not keep_cost:
		packs = [{"id": "weapon", "sold": false}, {"id": "module", "sold": false}]
		repaired = false
		refresh_cost = refresh_base()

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
			return body_level(int(card.stage), int(card.slot)) == 0 and bodies.size() < D.BODY_SLOTS
		"body_up":
			var bl: int = body_level(int(card.stage), int(card.slot))
			return bl > 0 and bl < D.BODY_MAX
	return true

func refresh_shop() -> bool:
	if money < refresh_cost:
		return false
	money -= refresh_cost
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
	money -= price
	coupon = false
	s.sold = true
	s.locked = false
	return true

func toggle_lock(slot: int) -> void:
	if slot >= 0 and slot < shop.size() and not bool(shop[slot].sold):
		shop[slot].locked = not bool(shop[slot].locked)

func pack_price(id: String) -> int:
	return maxi(1, int(D.PACKS[id].price) - (1 if "discount" in orders else 0))

func buy_pack(i: int) -> Array:
	# Pay for a crate and open it: the three cards to choose from (none if it can't be bought).
	if i < 0 or i >= packs.size() or bool(packs[i].sold):
		return []
	var id: String = str(packs[i].id)
	var price: int = 0 if coupon else pack_price(id)
	if money < price:
		return []
	var pool: Array = weapon_cards() if id == "weapon" else module_cards()
	if pool.is_empty():
		return []
	money -= price
	coupon = false
	packs[i].sold = true
	pool = weighted(pool)
	return pool.slice(0, mini(3, pool.size()))

func order_price() -> int:
	return int(D.ORDERS[str(order_offer.id)].price) if not order_offer.is_empty() else 0

func buy_order() -> bool:
	if order_offer.is_empty() or bool(order_offer.sold) or money < order_price():
		return false
	money -= order_price()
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
	money -= repair_price()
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
	"shop", "packs", "order_offer", "orders", "repaired", "core_max", "refresh_cost", "coupon", "over", "rewinds", "won",
	"last_pay", "stats"]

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
	return round_index * 10 + int(stats.fights) * 2 + (20 if won else 0)
