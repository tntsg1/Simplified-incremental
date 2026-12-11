extends RefCounted
# Expedition (TODO 457, design/模块重做.md sections 3 and 8): what the module chips do to a shot,
# shared by the fight (run_combat.gd), the strip (run_chips.gd) and the supply stop (run_card.gd /
# run_shop.gd). Static only: no state of its own; a chip's own state lives in run.mod_state[id].
#
# A shot's damage runs through the chips in run.modules' order (the strip, left to right): each
# chip that works on a shot adds to the number as it stands ("+N") or multiplies it ("×N"), so
# 26 → +10 → ×2 = 72 but 26 → ×2 → +10 = 62. A chip whose condition does not hold is skipped (and
# left out of the steps). The relay copies the chip to its right (never another relay).
#
# The gun is always its weapon index (run.weapons[i].idx, the fight's weapon index), never its
# place in the list.
const D = preload("res://scripts/run/run_data.gd")
const Classic = preload("res://scripts/combat.gd")   # the classic guns' own figures (sling, fatigue)
const COUNTING := ["echo", "opener"]   # chips that show a count as pins
const CONDITIONAL := ["scope", "opener", "focus", "lens", "gambler", "lottery", "charge"]  # their effect depends on the shot
const PITY := ["gambler", "roulette", "lottery", "fuse", "dice", "jackpot"]   # TODO 474: the chips that gamble, each with its floor

static func state(run, id: String) -> Dictionary:
	# The chip's own state in this run (made on first look).
	if not run.mod_state.has(id):
		run.mod_state[id] = {"grow": 0.0, "count": 0, "sell": 0, "mark": ""}
	return run.mod_state[id]

static func pity_roll(run, id: String, rng: RandomNumberGenerator) -> bool:
	# One roll of a gambling chip: it lands on its chance, or at once when it has missed `n` times in a
	# row (the floor); the misses are the chip's own count, kept with the run.
	var g: Dictionary = D.GAMBLE[id]
	var st: Dictionary = state(run, id)
	if int(st.get("miss", 0)) >= int(g.n) or rng.randf() < float(g.get("p", 1.0)):
		st["miss"] = 0
		return true
	st["miss"] = int(st.get("miss", 0)) + 1
	return false

static func miss_count(run, id: String) -> int:
	return int(run.mod_state[id].get("miss", 0)) if run.mod_state.has(id) else 0

static func grow(run, id: String) -> float:
	return float(run.mod_state[id].get("grow", 0.0)) if run.mod_state.has(id) else 0.0

static func echo_every(run) -> int:
	return D.ECHO_EVERY - (1 if run.has("resonator") else 0)

static func base_damage(run, gun: int) -> float:
	var lv: int = maxi(1, int(run.weapon_level(gun)))
	return float(D.WEAPONS.get(gun, D.WEAPONS[0]).dmg) * D.level_mult(lv)

# --- one chip on one shot ---

static func effect(run, id: String, ctx: Dictionary) -> Dictionary:
	# {"op": "+"/"×", "v": n} when the chip works on this shot, {} when it does not. ctx: focused
	# (the target is the one the player picked), gripped (held by a gravity well), focus_stacks
	# (this gun's hits in a row on it), opener (this gun still in its first shots), preview (the
	# supply stop's general target: conditions are taken as met and marked).
	var pv: bool = bool(ctx.get("preview", false))
	match id:
		"warhead":
			return {"op": "+", "v": D.WARHEAD}
		"scope":
			if pv or bool(ctx.get("focused", false)):
				return {"op": "+", "v": D.SCOPE}
		"opener":
			if pv or bool(ctx.get("opener", false)):
				return {"op": "×", "v": D.OPENER_MULT}
		"focus":
			var n: int = 5 if pv else int(ctx.get("focus_stacks", 0))
			if n >= 1:
				return {"op": "×", "v": minf(D.FOCUS_MAX, pow(D.FOCUS_STEP, n))}
		"lone":
			var empty: int = int(run.lone_slots())
			if empty > 0:
				return {"op": "×", "v": pow(D.LONE_STEP, empty)}
		"full":
			return {"op": "×", "v": 1.0 + D.FULL_STEP * run.modules.size()}
		"lens":
			if pv or bool(ctx.get("gripped", false)):
				return {"op": "×", "v": D.LENS_MULT}
		"streak":
			var g: float = grow(run, id)
			if g > 0.0:
				return {"op": "×", "v": 1.0 + g}
		"bounty", "scrap", "devour", "convert":
			var g2: float = grow(run, id)
			if g2 > 0.0:
				return {"op": "+", "v": g2}
		"breeder", "compound", "teardown":
			var gb: float = grow(run, id)
			if gb > 0.0:
				return {"op": "×", "v": 1.0 + gb}
		"gambler":
			if bool(ctx.get("gambler", false)):
				return {"op": "×", "v": float(D.GAMBLE.gambler.mult)}
			if pv:
				return {"op": "×", "v": float(D.GAMBLE.gambler.mult)}   # (the supply stop: the best case, marked conditional)
		"lottery":
			if float(ctx.get("lottery", 1.0)) > 1.0:
				return {"op": "×", "v": float(ctx.lottery)}
			if pv:
				return {"op": "×", "v": float(D.GAMBLE.lottery.jackpot)}
		"actuary":
			var k: int = int(run.money / D.ACTUARY_PER)
			if k > 0:
				return {"op": "×", "v": 1.0 + D.ACTUARY_STEP * k}
		"kin":
			var km: float = kin_mult(run)
			if km > 1.0:
				return {"op": "×", "v": km}
		"charge":
			if pv or bool(ctx.get("charge", false)):
				return {"op": "×", "v": float(D.ENGINE.charge.mult)}
	return {}

# --- the planetary guns' kinds (TODO 480 batch 2, design 2.1 / 2.4) ---

static func body_kind(stage_i: int, slot: int) -> String:
	return str(D.BODY_CAT.get("%d:%d" % [stage_i, slot], ""))

static func body_kinds(run) -> Dictionary:
	# kind -> how many of the planetary guns held are of it.
	var out: Dictionary = {}
	for b in run.bodies:
		var k: String = body_kind(int(b.stage), int(b.slot))
		if k != "":
			out[k] = int(out.get(k, 0)) + 1
	return out

static func kin_mult(run) -> float:
	# The kin chip: by the most of one kind held (1 of each of 2-3 guns: x1.15; 2: x1.6; 3: x2.2).
	var kinds: Dictionary = body_kinds(run)
	var most: int = 0
	for k in kinds:
		most = maxi(most, int(kinds[k]))
	var e: Dictionary = D.ENGINE.kin
	if most >= 3:
		return float(e.three)
	if most == 2:
		return float(e.two)
	if most == 1 and run.bodies.size() >= 2:
		return float(e.one)
	return 1.0

static func lineage_has(run, kind: String) -> bool:
	return run.has("lineage") and body_kinds(run).has(kind)

static func lineage_parts(run, ctx: Dictionary, pv: bool) -> Array:
	# The lineage chip's steps on a shot, in a fixed order (+ before x): one for each kind held that touches
	# the shot. In the preview the colossus's and the first shots' are marked by their own condition key.
	var kinds: Dictionary = body_kinds(run)
	var out: Array = []
	for kind in ["rock", "star", "dense", "cosmos"]:
		if not kinds.has(kind):
			continue
		var l: Dictionary = D.LINEAGE[kind]
		var key: String = "lineage_boss" if bool(l.get("boss", false)) else ("lineage_first" if l.has("first") else "")
		if key == "":
			out.append({"op": str(l.op), "v": float(l.v), "kind": kind})
		elif pv:
			out.append({"op": str(l.op), "v": float(l.v), "kind": kind, "cond_key": key})
		elif bool(ctx.get("boss" if key == "lineage_boss" else "lineage_first", false)):
			out.append({"op": str(l.op), "v": float(l.v), "kind": kind})
	return out

static func effects_of(run, id: String, ctx: Dictionary, pv: bool) -> Array:
	# A chip's steps on a shot (most chips: one, or none; the lineage chip: one for each kind).
	if id == "lineage":
		return lineage_parts(run, ctx, pv)
	if id == "charge" and pv and str(plan_static(run, []).get("charge_left", "")) != "":
		return []   # (it feeds the counting chip on its left: no x1.15 of its own to show)
	var ef: Dictionary = effect(run, id, ctx)
	return [] if ef.is_empty() else [ef]

# --- the chip plan and the one pipeline (TODO 480, design 2.3: the preview, the hit, the fire rate and
# the relay's copy all read the same plan) ---

const ADDITIVE := ["warhead", "scrap", "bounty", "devour", "convert"]   # the chips the swap chip can turn into fire rate
static var _static_plans: Dictionary = {}

static func plan_static(run, off: Array) -> Dictionary:
	# What only the strip's order and the cut-off chips decide: which chip the swap chip turns, and what
	# the relay copies. Cached by that order (no revision counter to keep: a different order is a different key).
	var mods: Array = run.modules
	var sorted_off: Array = off.duplicate()
	sorted_off.sort()
	var key: String = ",".join(PackedStringArray(mods.map(func(m): return str(m)))) + "#" + ",".join(PackedStringArray(sorted_off.map(func(m): return str(m))))
	if _static_plans.has(key):
		return _static_plans[key]
	var reserve_on: bool = "reserve" in mods and not "reserve" in off
	var lineage_on: bool = "lineage" in mods and not "lineage" in off
	var charge_left: String = ""   # the counting chip the charge chip feeds ("" = its own stacks)
	var ci: int = mods.find("charge")
	if ci >= 1 and not "charge" in off and str(mods[ci - 1]) in COUNTING and not str(mods[ci - 1]) in off:
		charge_left = str(mods[ci - 1])
	var relay_of: Dictionary = {}      # relay index -> the index it copies
	var swap_left: Dictionary = {}     # swap index -> the index it turns (only the ones that can)
	for i in mods.size():
		var id: String = str(mods[i])
		if id == "relay" and not id in off and i + 1 < mods.size() and str(mods[i + 1]) != "relay" and not str(mods[i + 1]) in off:
			relay_of[i] = i + 1
		elif id == "swap" and not id in off and i >= 1:
			var left: String = str(mods[i - 1])
			if left in ADDITIVE and not left in off:
				swap_left[i] = i - 1
	var out: Dictionary = {"relay_of": relay_of, "swap_left": swap_left, "reserve_on": reserve_on, "lineage_on": lineage_on, "charge_left": charge_left}
	if _static_plans.size() > 96:
		_static_plans.clear()
	_static_plans[key] = out
	return out

static func plan_dynamic(run, st: Dictionary) -> Dictionary:
	# What the money, the grown chips and the bodies decide, worked out each time (cheap): the added shot
	# each swap chip turns into fire rate, and the rate the chips together give. The rate's sources multiply.
	var converted: Dictionary = {}
	var swap_raw: float = 0.0
	for k in st.swap_left:
		var i: int = int(st.swap_left[k])
		var ef: Dictionary = effect(run, str(run.modules[i]), {})
		if ef.is_empty() or str(ef.op) != "+" or float(ef.v) <= 0.0:
			continue
		converted[i] = float(ef.v)
		swap_raw += float(ef.v) / float(D.ENGINE.swap.per) * float(D.ENGINE.swap.step)
	var rate_swap: float = minf(D.SWAP_CAP, swap_raw)
	var rate_reserve: float = reserve_rate(run) if bool(st.get("reserve_on", false)) else 0.0
	var rate_lineage: float = float(D.LINEAGE.giant.rate) if bool(st.get("lineage_on", false)) and body_kinds(run).has("giant") else 0.0
	# (each source capped on its own, then multiplied: the reserve's +60%, the swap's +150%, the outer planets' +20%)
	var rate: float = (1.0 + rate_reserve) * (1.0 + rate_swap) * (1.0 + rate_lineage) - 1.0
	return {"converted": converted, "rate": rate, "swap_rate": rate_swap, "reserve_rate": rate_reserve, "lineage_rate": rate_lineage}

static func reserve_rate(run) -> float:
	# The reserve engine: +10% fire rate for each 10 points in hand, up to +60%.
	var e: Dictionary = D.ENGINE.reserve
	return float(e.step) * mini(int(e.max), int(maxi(0, int(run.money)) / int(e.per)))

static func on_teardown(run) -> bool:
	# A gun broken up at the supply stop, the teardown chip held: x1.06 for good, seven times at most.
	var st: Dictionary = state(run, "teardown")
	if int(st.get("count", 0)) >= int(D.ENGINE.teardown.max):
		return false
	st.grow = (1.0 + float(st.get("grow", 0.0))) * float(D.ENGINE.teardown.rate) - 1.0
	st.count = int(st.get("count", 0)) + 1
	return true

static func convert_points(run, bounty: int) -> int:
	# The cash-out's bounty points, the convert chip held: each one, while this scale's quota (30) is not
	# full, becomes +6 a shot for good; the rest are paid as ever. Returns how many points were turned.
	if not run.has("convert") or bounty <= 0:
		return 0
	var st: Dictionary = state(run, "convert")
	if int(st.get("scale_idx", -1)) != int(run.round_index):
		st["scale_idx"] = int(run.round_index)
		st["scale_gain"] = 0.0
	var per: float = float(D.ENGINE.convert.per)
	var turned: int = 0
	for _p in bounty:
		if float(st.get("scale_gain", 0.0)) + per > float(D.ENGINE.convert.quota) + 1e-6:
			break
		st["scale_gain"] = float(st.get("scale_gain", 0.0)) + per
		st.grow = float(st.get("grow", 0.0)) + per
		turned += 1
	return turned

static func snowball_bump(run, id: String) -> bool:
	# The snowball fleet, a scale cleared: the chip's store x1.1 (the added shot, the multiplier's bonus part, the
	# fire rate). The streak keeps its top; a count or a quota is left alone. True when there was a store to grow.
	if not D.GROWTH.has(id):
		return false
	var st: Dictionary = state(run, id)
	var g: float = float(st.get("grow", 0.0))
	var ng: float = g * D.SNOWBALL
	if id == "streak":
		ng = minf(D.STREAK_MAX, ng)
	st.grow = ng
	return g > 0.0

static func convert_gain_now(run) -> float:
	# This scale's turned so far (a new scale starts at 0 though the chip has not been told yet).
	if not run.mod_state.has("convert"):
		return 0.0
	var st: Dictionary = run.mod_state.convert
	return float(st.get("scale_gain", 0.0)) if int(st.get("scale_idx", -1)) == int(run.round_index) else 0.0

static func plan(run, off: Array = []) -> Dictionary:
	var st: Dictionary = plan_static(run, off)
	var dyn: Dictionary = plan_dynamic(run, st)
	dyn["relay_of"] = st.relay_of
	dyn["swaps"] = st.swap_left.keys()
	dyn["charge_left"] = st.get("charge_left", "")
	return dyn

static func fire_rate(run, off: Array = []) -> float:
	# The fire rate the chips' plan adds, as the factor the gap is divided by (1 = none).
	return 1.0 + float(plan(run, off).rate)

static func resolve(run, base: float, ctx: Dictionary, mode: String = "hit", met: Array = []) -> Dictionary:
	# The one pipeline: the base, then each chip in the strip's order. mode "hit": the shot as fired (a
	# conditional chip works only when it holds). mode "preview": the supply stop's general target (a
	# conditional chip is marked "cond", and moves the number only when it is in `met`). Both read one plan.
	var cur: float = base
	var steps: Array = []
	var mods: Array = run.modules
	var off: Array = ctx.get("off", [])   # chips cut off (the short-circuit boss rule)
	var pv: bool = mode == "preview"
	var pl: Dictionary = plan(run, off)
	var perm_prod: float = 1.0
	var ectx: Dictionary = ctx.duplicate()
	if pv:
		ectx = {"preview": true}
	for i in mods.size():
		var id: String = str(mods[i])
		if id in off:
			continue
		if pl.converted.has(i):
			# (the swap chip turns this one's added shot into fire rate: it adds nothing to the shot)
			steps.append({"id": id, "op": D.t("→ 射速"), "v": float(pl.converted[i]), "after": cur, "to_rate": true})
			continue
		var source: String = id
		if id == "relay":
			if not pl.relay_of.has(i):
				continue
			source = str(mods[int(pl.relay_of[i])])
		for ef in effects_of(run, source, ectx, pv):
			var v: float = float(ef.v)
			var op: String = str(ef.op)
			var capped: bool = false
			if op != "+" and source in D.PERM_MULT:
				# The permanent growth multipliers' product is guarded (a guard against overflow, not a balance).
				var room: float = D.PERM_CAP / maxf(1.0, perm_prod)
				if v > room:
					v = maxf(1.0, room)
					capped = true
				perm_prod *= v
			var key: String = str(ef.get("cond_key", ""))
			var cond: bool = pv and ((source in CONDITIONAL and not source in met) or (key != "" and not key in met))
			var nxt: float = cur
			if not cond:
				nxt = cur + v if op == "+" else cur * v
				if not is_finite(nxt):
					continue   # (a number that is not a number never gets into the shot)
				nxt = minf(nxt, D.DMG_CAP)
			var step: Dictionary = {"id": id, "op": op, "v": v, "after": nxt}
			if cond:
				step["cond"] = true
			if capped:
				step["capped"] = true
			if ef.has("kind"):
				step["kind"] = str(ef.kind)
			if id == "relay":
				step["copy"] = source
			cur = nxt
			steps.append(step)
	return {"value": cur, "steps": steps, "rate": float(pl.rate), "plan": pl}

static func run_through(run, base: float, ctx: Dictionary) -> Dictionary:
	return resolve(run, base, ctx, "hit")

# --- the interface (design section 8) ---

static func pipeline(sim, gun: int, e: Dictionary, base: float, ctx: Dictionary) -> Dictionary:
	# One shot of `gun` on threat `e`, worth `base` before the chips: {"value", "steps"}. The fight
	# passes focus_stacks / opener in ctx; whether the target is picked or held by a well is read
	# off the fight here.
	var c: Dictionary = ctx.duplicate()
	if not e.is_empty():
		c["focused"] = int(e.get("id", -2)) == int(sim.priority_id)
		c["gripped"] = float(e.get("lens_until", -1.0)) > float(sim.elapsed)
		c["boss"] = bool(e.get("boss", false))
	if sim.get("short_off") is Dictionary and not sim.short_off.is_empty():
		c["off"] = sim.short_off.keys()
	return run_through(sim.run, base, c)

static func preview(run, gun: int, base: float = -1.0, met: Array = []) -> Array:
	# The supply stop's formula for a gun against a general target: the base, then each chip in
	# order. A conditional chip is marked "cond" and does not move the number (its best case is in
	# v), unless it is in `met` (taken as holding). base: a planetary gun's own hit (the fight's
	# body_hit_base); a gun's is read off its level.
	var start: float = base if base >= 0.0 else base_damage(run, gun)
	var out: Array = [{"id": "base", "op": "=", "v": start, "after": start}]
	var res: Dictionary = resolve(run, start, {}, "preview", met)
	out.append_array(res.steps)
	var cur: float = float(res.value)
	# The scale's power (TODO 461): the whole hit, chips and all, x the scale the run stands in.
	var power: float = float(D.SCALE_POWER[clampi(int(run.round_index), 0, D.SCALE_POWER.size() - 1)])
	if power > 1.0:
		cur *= power
		out.append({"id": "scale", "op": "×", "v": power, "after": cur})
	return out

# Heavy armour (TODO 462): against the colossus one target is all there is, so the focus chip runs
# full and the scope holds when the player picks it; the lens and the opener are left out.
const BOSS_MET := ["focus", "scope", "lineage_boss"]

static func armor_short(run, gun: int, base: float = -1.0) -> bool:
	# Whether this gun's one hit, the chips in their order now, glances off this scale's heavy
	# armour. Only while the scale's colossus is still ahead and carries that rule.
	if run.round_over() or not "armor" in run.rules():
		return false
	var steps: Array = preview(run, gun, base, BOSS_MET)
	var floor_v: float = float(D.ARMOR_FLOOR[clampi(int(run.round_index), 0, D.ARMOR_FLOOR.size() - 1)])
	return float(steps[steps.size() - 1].after) * armor_hit(gun) < floor_v

static func armor_hit(gun: int) -> float:
	# How the gun's shot (the formula's number) lands on the colossus as one blow (TODO 462): the
	# slingshot at its full three laps (it lets go on its own then), the breaker by its break (its
	# pulses alone glance off, but every pulse still adds fatigue), the fold's heavier blow on what
	# it cannot move. The rest strike with the shot itself.
	match gun:
		5:
			var volleys: float = maxf(1.0, Classic.SLING_LAPS * Classic.SLING_PERIOD / float(D.WEAPONS[5].interval))
			return volleys * (1.0 + Classic.SLING_GAIN * Classic.SLING_LAPS)
		6:
			return Classic.FATIGUE_BREAK / float(Classic.PULSE_COUNT)
		9:
			return 1.5
	return 1.0

static func mult_text(v: float) -> String:
	if v >= 1000.0:
		return "×" + D.num_text(v)
	var s: String = "%.2f" % v
	if s.ends_with("0"):
		s = s.left(s.length() - 1)
	return "×" + s

static func display(run, id: String) -> Dictionary:
	# What the chip shows on its face: {"now": "×1.50" / "+24" / "", "progress": [have, total] / []}.
	var out: Dictionary = {"now": "", "progress": []}
	if id in PITY:
		# (the floor: misses so far of the misses it can take, as pins)
		out.progress = [miss_count(run, id), int(D.GAMBLE[id].n)]
	match id:
		"opener":
			# (lit pins: the first shots still to come in this fight)
			out.progress = [int(state(run, id).count) if run.mod_state.has(id) else D.OPENER_SHOTS, D.OPENER_SHOTS]
		"echo":
			out.progress = [int(state(run, id).count) if run.mod_state.has(id) else 0, echo_every(run)]
		"streak", "breeder", "compound":
			out.now = mult_text(1.0 + grow(run, id))
		"teardown":
			out.now = mult_text(1.0 + grow(run, id)) + " · %d/%d" % [int(state(run, id).count) if run.mod_state.has(id) else 0, int(D.ENGINE.teardown.max)]
		"convert":
			out.now = D.t("本尺度 %d/%d · 累计 +%d") % [int(round(convert_gain_now(run))), int(D.ENGINE.convert.quota), int(round(grow(run, id)))]
		"reserve":
			out.now = D.t("射速 +%d%%") % int(round(100.0 * reserve_rate(run)))
		"swap":
			var sw: Dictionary = plan(run)
			out.now = (D.t("射速 +%d%%") % int(round(100.0 * float(sw.swap_rate)))) if not sw.converted.is_empty() else D.t("左侧需安装加法芯片")
		"depot":
			out.now = D.t("刷新费用 -%d") % run.bodies.size()
		"pledge":
			out.progress = [int(state(run, id).count) if run.mod_state.has(id) else 0, int(D.ENGINE.pledge.max)]
		"lineage":
			out.now = D.t("%d 类") % body_kinds(run).size()
		"kin":
			out.now = mult_text(kin_mult(run))
		"charge":
			var tgt: String = str(plan(run).get("charge_left", ""))
			if tgt != "":
				out.now = "→ " + str(D.MODULES[tgt].name)
			else:
				out.progress = [int(state(run, id).get("stacks", 0)) if run.mod_state.has(id) else 0, int(D.ENGINE.charge.stacks)]
		"profit":
			out.now = D.t("射速 +%d%%") % int(round(100.0 * grow(run, id)))
		"bounty", "scrap", "devour":
			out.now = "+%d" % int(round(grow(run, id)))
		"lone", "full", "actuary":
			var ef: Dictionary = effect(run, id, {})
			out.now = mult_text(float(ef.v)) if not ef.is_empty() else "×1.0"
		"capacitor":
			out.now = D.t("售价 %d") % sell_price(run, id)
	return out

static func sell_price(run, id: String) -> int:
	if D.RETIRED.has(id):
		return int(D.RETIRED[id])
	if not D.MODULES.has(id):
		return 1
	var half: int = maxi(1, int(int(D.MODULES[id].price) / 2))
	return half + (int(run.mod_state[id].get("sell", 0)) if run.mod_state.has(id) else 0)
