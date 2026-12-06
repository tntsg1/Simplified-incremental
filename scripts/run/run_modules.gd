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
const COUNTING := ["echo", "opener"]   # chips that show a count as pins
const CONDITIONAL := ["scope", "opener", "focus", "lens"]  # their effect depends on the shot

static func state(run, id: String) -> Dictionary:
	# The chip's own state in this run (made on first look).
	if not run.mod_state.has(id):
		run.mod_state[id] = {"grow": 0.0, "count": 0, "sell": 0, "mark": ""}
	return run.mod_state[id]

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
			var empty: int = int(run.weapon_slots()) - run.weapons.size()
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
		"bounty", "scrap", "devour":
			var g2: float = grow(run, id)
			if g2 > 0.0:
				return {"op": "+", "v": g2}
		"actuary":
			var k: int = int(run.money / D.ACTUARY_PER)
			if k > 0:
				return {"op": "×", "v": 1.0 + D.ACTUARY_STEP * k}
	return {}

static func run_through(run, base: float, ctx: Dictionary) -> Dictionary:
	var cur: float = base
	var steps: Array = []
	var mods: Array = run.modules
	var off: Array = ctx.get("off", [])   # chips cut off (the short-circuit boss rule)
	for i in mods.size():
		var id: String = str(mods[i])
		if id in off:
			continue
		var source: String = id
		if id == "relay":
			if i + 1 >= mods.size() or str(mods[i + 1]) == "relay" or str(mods[i + 1]) in off:
				continue
			source = str(mods[i + 1])
		var ef: Dictionary = effect(run, source, ctx)
		if ef.is_empty():
			continue
		var v: float = float(ef.v)
		if str(ef.op) == "+":
			cur += v
		else:
			cur *= v
		var step: Dictionary = {"id": id, "op": str(ef.op), "v": v, "after": cur}
		if id == "relay":
			step["copy"] = source
		steps.append(step)
	return {"value": cur, "steps": steps}

# --- the interface (design section 8) ---

static func pipeline(sim, gun: int, e: Dictionary, base: float, ctx: Dictionary) -> Dictionary:
	# One shot of `gun` on threat `e`, worth `base` before the chips: {"value", "steps"}. The fight
	# passes focus_stacks / opener in ctx; whether the target is picked or held by a well is read
	# off the fight here.
	var c: Dictionary = ctx.duplicate()
	if not e.is_empty():
		c["focused"] = int(e.get("id", -2)) == int(sim.priority_id)
		c["gripped"] = float(e.get("lens_until", -1.0)) > float(sim.elapsed)
	if sim.get("short_off") is Dictionary and not sim.short_off.is_empty():
		c["off"] = sim.short_off.keys()
	return run_through(sim.run, base, c)

static func preview(run, gun: int) -> Array:
	# The supply stop's formula for a gun against a general target: the base, then each chip in
	# order. A conditional chip is marked "cond" and does not move the number (its best case is in v).
	var cur: float = base_damage(run, gun)
	var out: Array = [{"id": "base", "op": "=", "v": cur, "after": cur}]
	var mods: Array = run.modules
	for i in mods.size():
		var id: String = str(mods[i])
		var source: String = id
		if id == "relay":
			if i + 1 >= mods.size() or str(mods[i + 1]) == "relay":
				continue
			source = str(mods[i + 1])
		var ef: Dictionary = effect(run, source, {"preview": true})
		if ef.is_empty():
			continue
		var cond: bool = source in CONDITIONAL
		var v: float = float(ef.v)
		if not cond:
			cur = cur + v if str(ef.op) == "+" else cur * v
		var step: Dictionary = {"id": id, "op": str(ef.op), "v": v, "after": cur}
		if cond:
			step["cond"] = true
		if id == "relay":
			step["copy"] = source
		out.append(step)
	# The scale's power (TODO 461): the whole hit, chips and all, x the scale the run stands in.
	var power: float = float(D.SCALE_POWER[clampi(int(run.round_index), 0, D.SCALE_POWER.size() - 1)])
	if power > 1.0:
		cur *= power
		out.append({"id": "scale", "op": "×", "v": power, "after": cur})
	return out

static func mult_text(v: float) -> String:
	var s: String = "%.2f" % v
	if s.ends_with("0"):
		s = s.left(s.length() - 1)
	return "×" + s

static func display(run, id: String) -> Dictionary:
	# What the chip shows on its face: {"now": "×1.50" / "+24" / "", "progress": [have, total] / []}.
	var out: Dictionary = {"now": "", "progress": []}
	match id:
		"opener":
			# (lit pins: the first shots still to come in this fight)
			out.progress = [int(state(run, id).count) if run.mod_state.has(id) else D.OPENER_SHOTS, D.OPENER_SHOTS]
		"echo":
			out.progress = [int(state(run, id).count) if run.mod_state.has(id) else 0, echo_every(run)]
		"streak":
			out.now = mult_text(1.0 + grow(run, id))
		"bounty", "scrap", "devour":
			out.now = "+%d" % int(round(grow(run, id)))
		"lone", "full", "actuary":
			var ef: Dictionary = effect(run, id, {})
			out.now = mult_text(float(ef.v)) if not ef.is_empty() else "×1.0"
		"capacitor":
			out.now = "卖 %d" % sell_price(run, id)
	return out

static func sell_price(run, id: String) -> int:
	if D.RETIRED.has(id):
		return int(D.RETIRED[id])
	if not D.MODULES.has(id):
		return 1
	var half: int = maxi(1, int(int(D.MODULES[id].price) / 2))
	return half + (int(run.mod_state[id].get("sell", 0)) if run.mod_state.has(id) else 0)
