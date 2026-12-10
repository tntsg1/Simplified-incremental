extends SceneTree
# TODO 460: a whole expedition played by a bot, one scale per call (headless, sim only, no UI), to
# tune the difficulty (design/远征难度.md section 3.5). Three players:
#   blank   buys guns and upgrades only, never a module
#   random  buys whatever it can afford at random, its chips in a random order
#   builder picks one build line (seed % 6) and gathers it, "+" chips before "×" chips
# Args: <kind> <seed> <scale 0..2> <state in ("-" for a new run)> <state out>
# (TODO 462: each line's guns now lead with a chapter gun where it fits the line)
# Prints one line: BOT|kind|seed|scale|result|core|rewinds|money|guns|modules|line
const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const RM = preload("res://scripts/run/run_modules.gd")

# Each line: its core chips (worth buying at once) and the ones that only pay once a core chip is in.
const LINES := {
	"single": {"core": ["focus", "opener", "scope"], "chips": ["opener", "scope", "focus", "lone"], "guns": [6, 1, 0], "max_guns": 2},
	"echo": {"core": ["echo"], "chips": ["echo", "resonator", "parallel", "warhead"], "guns": [2, 4, 0], "max_guns": 3},
	"gravity": {"core": ["lens", "chain"], "chips": ["gravshot", "lens", "aftershock", "chain"], "guns": [3, 9, 0], "max_guns": 3},
	"snowball": {"core": ["bounty", "streak", "scrap"], "chips": ["bounty", "scrap", "streak", "warhead"], "guns": [5, 0, 4], "max_guns": 3},
	"money": {"core": ["actuary"], "chips": ["actuary", "bonds", "capacitor", "warhead"], "guns": [0, 2, 1], "max_guns": 3},
	"devour": {"core": ["devour"], "chips": ["relay", "devour", "warhead", "full"], "guns": [6, 0, 1], "max_guns": 3},
}
const LINE_ORDER := ["single", "echo", "gravity", "snowball", "money", "devour"]
const GENERIC := ["warhead", "full", "overclock", "focus", "gambler", "dice"]
const ENGINES := ["breeder", "profit", "compound", "overflow"]   # (TODO 478: worth buying at once)
const ADDS := ["warhead", "scope", "bounty", "scrap", "devour"]   # "+N": they go first

var kind: String
var seed_value: int
var line: String = ""
var rng := RandomNumberGenerator.new()
var s
var sim

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	kind = a[0]
	seed_value = int(a[1])
	var scale: int = int(a[2])
	var src: String = a[3]
	var dst: String = a[4]
	rng.seed = seed_value * 7919 + scale
	line = LINE_ORDER[seed_value % LINE_ORDER.size()] if kind == "builder" else ""
	s = RunState.new()
	if src == "-":
		s.start(seed_value)
		# TODO 463-②: the carry-over the run starts with. BOT_POOL=initial: a new player's pool (the
		# cards that start locked stay out); BOT_PERKS=max: every perk at its cap. Default: all open,
		# no perks.
		var locks: Array = RunProfile.all_unlocks() if OS.get_environment("BOT_POOL") == "initial" else []
		var perks: Dictionary = {}
		if OS.get_environment("BOT_PERKS") == "max":
			for pd in RunProfile.PERKS:
				perks[str(pd.id)] = int(pd.max)
		s.apply_profile(locks, perks)
	else:
		s.from_save(str_to_var(FileAccess.get_file_as_string(src)))
		if s.round_over():
			s.open_round()   # (the stop between the scales was shopped at the end of the last call)
	sim = RunCombat.new()
	sim.setup_run(s)
	var fights: int = 0
	while not s.over and int(s.round_index) == scale:
		var ch: Array = s.choices()
		if ch.is_empty():
			break
		s.choose(int(ch[rng.randi() % ch.size()]))
		var node: Dictionary = s.current()
		var hp0: float = float(s.hp)
		var res: Array = play(str(node.kind) == "boss", node)
		fights += 1
		if not bool(res[0]):
			s.over = true
			s.won = false
			break
		s.fight_won(float(s.hp) >= hp0 - .01, bool(res[1]), int(sim.fight_kills))
		if s.over:
			break
		if s.round_over():
			# The jump's free planetary gun (TODO 461): the builder takes the one of its scale it
			# likes best (the latest scale's), the others the first offered.
			var offer: Array = s.leap_bodies()
			if not offer.is_empty():
				var rep: int = 0 if s.needs_slot(offer[0]) else -1
				s.apply_card(offer[0], rep)
		shop()
	var result: String = "won" if (s.over and s.won) else ("dead" if s.over else "alive")
	var f := FileAccess.open(dst, FileAccess.WRITE)
	f.store_string(var_to_str(s.to_save()))
	f.close()
	var guns: Array = []
	for w in s.weapons:
		guns.append("%d:%d" % [int(w.idx), int(w.level)])
	print("BOT|%s|%d|%d|%s|%.0f|%d|%d|%s|%s|%s|%d" % [kind, seed_value, scale, result, float(s.hp), int(s.rewinds), int(s.money), ",".join(guns), ",".join(s.modules), line, fights])
	quit()

func play(boss: bool, node: Dictionary) -> Array:
	var out: Array = []
	var cb := func(won: bool, crashed: bool): out.append_array([won, crashed])
	sim.fight_over.connect(cb)
	if boss:
		sim.start_boss_fight()
	else:
		sim.start_fight(node)
	var t: float = 0.0
	var boss_low: float = INF
	var tries: int = 0
	var last_hp: float = -1.0
	var others: int = 0
	var peak: int = 0
	while out.is_empty() and t < 400.0:
		if boss:
			var b: Dictionary = sim.boss_actor()
			if not b.is_empty() and sim.priority_id < 0:
				sim.priority_id = int(b.id)   # (the player keeps the colossus picked)
			if not b.is_empty():
				if float(b.hp) > last_hp + 1.0:
					tries += 1
				last_hp = float(b.hp)
				boss_low = minf(boss_low, float(b.hp))
				others = maxi(others, sim.enemies.size() - 1)
		sim.advance(1.0 / 60.0, false)
		t += 1.0 / 60.0
		peak = maxi(peak, sim.living_count())
	sim.fight_over.disconnect(cb)
	var dealt: float = 0.0
	for w in sim.fight_damage:
		dealt += float(sim.fight_damage[w])
	if OS.get_environment("BOT_TRACE") != "":
		print("FIGHT|%s|scale %d|peak %d|step %d|%s|t=%.0f|dealt=%.0f|dps=%.0f|core=%.0f|rew=%d|maxhp=%.0f|%s" % [str(node.kind), int(s.round_index), peak, int(node.step), str(out), t, dealt, dealt / maxf(1.0, t), float(sim.health), int(s.rewinds), sim.boss_max_hp() if boss else sim.hp_scale() * 100.0, (s.rule + " low=%.0f tries=%d crowd=%d" % [boss_low, tries, others]) if boss else ""])
	if out.is_empty():
		return [false, false]
	return out

# --- the supply stop ---

func shop() -> void:
	if float(s.hp) < 55.0 and s.money >= s.repair_price():
		s.buy_repair()
	match kind:
		"blank":
			shop_blank()
		"random":
			shop_random()
		"builder":
			shop_builder()

func pack_at(id: String) -> int:
	# The shelf's pack of that kind that can still be bought (TODO 474: the packs are random now).
	for i in s.packs.size():
		if str(s.packs[i].id) == id and not bool(s.packs[i].sold):
			return i
	return -1

func affordable_slots(pred: Callable) -> Array:
	var out: Array = []
	for i in s.shop.size():
		var it: Dictionary = s.shop[i]
		if bool(it.sold) or it.card.is_empty():
			continue
		if s.price_now(it.card) <= s.money and pred.call(it.card):
			out.append(i)
	return out

func shop_blank() -> void:
	for round in 6:
		var guns: Array = affordable_slots(func(c): return str(c.type) in ["weapon", "body"] and not s.needs_slot(c))
		var ups: Array = affordable_slots(func(c): return str(c.type) in ["upgrade", "body_up"])
		if not guns.is_empty():
			s.buy(int(guns[0]))
		elif not ups.is_empty():
			s.buy(int(ups[0]))
		elif pack_at("weapon") >= 0 and s.money >= s.pack_price("weapon") + 2:
			var cards: Array = s.buy_pack(pack_at("weapon"))
			for c in cards:
				if str(c.type) == "upgrade" or (str(c.type) == "weapon" and not s.needs_slot(c)):
					s.apply_card(c)
					break
			s.close_pack()
		elif s.money >= s.refresh_cost + 5:
			s.refresh_shop()
		else:
			break

func shop_random() -> void:
	for round in 8:
		var acts: Array = []
		for i in affordable_slots(func(c): return not s.needs_slot(c)):
			acts.append(["buy", i])
		for i in s.packs.size():
			if not bool(s.packs[i].sold) and s.money >= s.pack_price(str(s.packs[i].id)):
				acts.append(["pack", i])
		if s.money >= s.refresh_cost + 3:
			acts.append(["refresh", 0])
		acts.append(["stop", 0])
		var act: Array = acts[rng.randi() % acts.size()]
		match str(act[0]):
			"buy":
				s.buy(int(act[1]))
			"pack":
				var cards: Array = s.buy_pack(int(act[1]))
				cards = cards.filter(func(c): return not s.needs_slot(c))
				if not cards.is_empty():
					s.apply_card(cards[rng.randi() % cards.size()])
				s.close_pack()
			"refresh":
				s.refresh_shop()
			"stop":
				break
	# (no thought for the order: the chips stand as they came, shuffled)
	s.shuffle(s.modules)

func line_chips() -> Array:
	return LINES[line].chips

func want_module(id: String) -> int:
	# 3 a core chip of the line (or a support chip once a core one is in), 2 a general one, 1 a
	# support chip still waiting for its core, 0 not wanted.
	var spec: Dictionary = LINES[line]
	if id in spec.core:
		return 3
	if id in spec.chips:
		return 3 if spec.core.any(func(m): return s.has(m)) else 1
	if id in ["warhead", "full"] or id in ENGINES:
		return 3
	if id in GENERIC:
		return 2
	return 0

func shop_builder() -> void:
	var spec: Dictionary = LINES[line]
	for round in 10:
		var best: int = -1
		var best_score: int = 0
		for i in s.shop.size():
			var it: Dictionary = s.shop[i]
			if bool(it.sold) or it.card.is_empty() or s.price_now(it.card) > s.money:
				continue
			var c: Dictionary = it.card
			var sc: int = 0
			match str(c.type):
				"module":
					sc = want_module(str(c.id)) * 10 if want_module(str(c.id)) >= 2 else 0
					if sc > 0 and s.needs_slot(c):
						sc = 25 if want_module(str(c.id)) == 3 and replace_slot() >= 0 else 0
				"weapon":
					# (a second gun early comes before anything; the line's own guns first)
					if s.weapons.size() < int(spec.max_guns) and not s.needs_slot(c):
						sc = (36 if s.weapons.size() < 2 else 28) - (spec.guns.find(int(c.idx)) if int(c.idx) in spec.guns else 6)
				"upgrade":
					# (the guns up to Lv3 matter as much as the chips; beyond, less)
					sc = (31 if s.weapon_level(int(c.idx)) < 3 else 12) + (4 if int(c.idx) in spec.guns else 0)
				"body":
					sc = 27 if not s.needs_slot(c) else 0
				"body_up":
					sc = 15
			if sc > best_score:
				best_score = sc
				best = i
		if best >= 0:
			var c2: Dictionary = s.shop[best].card
			if str(c2.type) == "module" and s.needs_slot(c2):
				s.buy(best, replace_slot())
			else:
				s.buy(best)
			continue
		# A module crate when the line still lacks chips.
		var missing: int = line_chips().filter(func(m): return not s.has(m)).size()
		if missing > 0 and pack_at("module") >= 0 and s.money >= s.pack_price("module"):
			var cards: Array = s.buy_pack(pack_at("module"))
			cards.sort_custom(func(x, y): return want_module(str(x.id)) > want_module(str(y.id)))
			if not cards.is_empty() and want_module(str(cards[0].id)) > 0:
				var rep: int = replace_slot() if s.needs_slot(cards[0]) else -1
				if not s.needs_slot(cards[0]) or rep >= 0:
					s.apply_card(cards[0], rep)
			s.close_pack()
			continue
		if missing > 0 and s.money >= s.refresh_cost + 6:
			s.refresh_shop()
			continue
		break
	order_chips()

func replace_slot() -> int:
	# The chip to give up for one of the line: a chip outside the line and the general ones first.
	for i in s.modules.size():
		if want_module(str(s.modules[i])) == 0:
			return i
	for i in s.modules.size():
		if want_module(str(s.modules[i])) == 2:
			return i
	return -1

func order_chips() -> void:
	# "+" first, then the relay just left of what it copies, then the "×" chips; rules at the end.
	var rank := func(id: String) -> int:
		if id in ADDS:
			return 0
		if id == "relay":
			return 0
		var k: String = str(D.MODULES.get(id, {}).get("kind", ""))
		if k in ["mult", "count", "grow"]:
			return 2
		return 3
	var mods: Array = s.modules.duplicate()
	mods.sort_custom(func(x, y): return int(rank.call(str(x))) < int(rank.call(str(y))))
	if "relay" in mods and "devour" in mods:
		mods.erase("relay")
		mods.insert(mods.find("devour"), "relay")
	s.modules = mods
