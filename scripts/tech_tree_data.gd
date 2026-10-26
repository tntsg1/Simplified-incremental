extends RefCounted
# The Defense Circuit: the in-run tech tree that replaced the upgrade shop.
# A command core feeds eight trunk chips (the repeatable numeric upgrades, keyed by
# upgrade key). Each trunk powers a row of mechanic chips (protocol cards, protocol.gd
# CARDS); a chip needs its trunk at a level and the chip before it in its row. Reaction
# chips bridge two or three rows. Peripheral chips sit on the core.

const Protocol = preload("res://scripts/protocol.gd")

# Rows top to bottom: trunk upgrade key and its chips as [card id, trunk level needed].
const ROWS: Array = [
	{"trunk": "damage", "chips": [["high_explosive", 5], ["armor_piercer", 15], ["cull_line", 22], ["execution", 30], ["headhunter", 40], ["glass_cannon", 50]]},
	{"trunk": "reload", "chips": [["quick_load", 5], ["belt_feed", 15], ["reinforced", 20], ["volley", 25], ["shield_array", 30], ["overclock", 40]]},
	{"trunk": "crit", "chips": [["calibration", 3], ["killing_edge", 10], ["conductor", 18], ["relay", 25], ["high_voltage", 32], ["static_field", 40]]},
	{"trunk": "area", "chips": [["wide_fuse", 3], ["timed_fuse", 10], ["chain_reaction", 18], ["blast_cap", 26], ["sympathetic", 34]]},
	{"trunk": "pierce", "chips": [["ignite", 3], ["fuel", 10], ["napalm", 16], ["searing", 22], ["wildfire", 30]]},
	{"trunk": "targets", "chips": [["chill_wave", 3], ["deep_freeze", 8], ["brittle", 14], ["permafrost", 20], ["shatter", 28]]},
	{"trunk": "turrets", "chips": [["turret_mesh", 3], ["resonance", 8], ["charge_cell", 12], ["capacitor", 18], ["surge_core", 26], ["opening_salvo", 34]]},
]
# Reaction chips: the chips (anywhere on the board) that must all be lit first.
const BRIDGES: Array = [
	{"id": "thermal_shock", "from": ["ignite", "chill_wave"]},
	{"id": "magma_core", "from": ["ignite", "timed_fuse"]},
	{"id": "overload_core", "from": ["ignite", "conductor"]},
	{"id": "superconductor", "from": ["chill_wave", "conductor"]},
	{"id": "catalyst", "from": ["ignite", "chill_wave", "conductor"]},
]
# Peripherals on the core: economy cards bought straight off the core.
const CORE_CHIPS: Array[String] = ["war_bonds", "bulk_order"]

# Price of a mechanic chip, in units of its trunk's next level price.
const CHIP_PRICE := 3.0
const CHIP_STEP := 1.5     # each chip further along its row costs this many units more
const KEY_PRICE := 2.0     # an archetype key chip (opens a status) costs this much more
const BRIDGE_PRICE := 10.0 # reaction chips, in units of the dearest parent trunk
const CORE_PRICE := 6.0    # core peripherals, in units of the warhead trunk

static func row_of(id: String) -> int:
	for r in range(ROWS.size()):
		for chip in ROWS[r].chips:
			if str(chip[0]) == id:
				return r
	return -1

static func slot_of(id: String) -> int:
	var r: int = row_of(id)
	if r < 0:
		return -1
	for i in range(ROWS[r].chips.size()):
		if str(ROWS[r].chips[i][0]) == id:
			return i
	return -1

static func bridge(id: String) -> Dictionary:
	for b in BRIDGES:
		if str(b.id) == id:
			return b
	return {}

static func all_chips() -> Array[String]:
	var out: Array[String] = []
	out.append_array(CORE_CHIPS)
	for row in ROWS:
		for chip in row.chips:
			out.append(str(chip[0]))
	for b in BRIDGES:
		out.append(str(b.id))
	return out

static func upgrade_index(sim, key: String) -> int:
	for i in range(sim.catalog.upgrades.size()):
		if str(sim.catalog.upgrades[i].key) == key:
			return i
	return -1

static func trunk_open(sim, key: String) -> bool:
	var i: int = upgrade_index(sim, key)
	return i >= 0 and sim.stage >= int(sim.catalog.upgrades[i].unlock_stage) and not bool(sim.catalog.upgrades[i].retired)

static func owned(sim, id: String) -> bool:
	return id in sim.proto.held

static func need_level(id: String) -> int:
	var r: int = row_of(id)
	return 0 if r < 0 else int(ROWS[r].chips[slot_of(id)][1])

static func blockers(sim, id: String) -> Array[String]:
	# What still stands between the player and this chip, in plain words (empty = it can be bought).
	var out: Array[String] = []
	var r: int = row_of(id)
	if r >= 0:
		var key: String = str(ROWS[r].trunk)
		if not trunk_open(sim, key):
			out.append("trunk_locked")
			return out
		if int(sim.levels.get(key, 0)) < need_level(id):
			out.append("level")
		var s: int = slot_of(id)
		if s > 0 and not owned(sim, str(ROWS[r].chips[s - 1][0])):
			out.append("previous")
	elif not bridge(id).is_empty():
		for parent in bridge(id).from:
			if not owned(sim, str(parent)):
				out.append("parents")
				break
	return out

static func price(sim, id: String) -> float:
	var r: int = row_of(id)
	if r >= 0:
		var units: float = CHIP_PRICE + CHIP_STEP * slot_of(id)
		if bool(Protocol.CARDS.get(id, {}).get("key", false)):
			units += KEY_PRICE
		return sim.upgrade_cost(upgrade_index(sim, str(ROWS[r].trunk))) * units * sim.proto.mult("chipcost")
	if not bridge(id).is_empty():
		var dearest: float = 0.0
		for parent in bridge(id).from:
			var pr: int = row_of(str(parent))
			dearest = maxf(dearest, sim.upgrade_cost(upgrade_index(sim, str(ROWS[pr].trunk))))
		return dearest * BRIDGE_PRICE * sim.proto.mult("chipcost")
	return sim.upgrade_cost(upgrade_index(sim, "damage")) * CORE_PRICE

static func buy(sim, id: String) -> bool:
	if owned(sim, id) or not Protocol.CARDS.has(id) or not blockers(sim, id).is_empty():
		return false
	var cost: float = price(sim, id)
	if sim.money + 0.00001 < cost:
		return false
	sim.money = maxf(0.0, sim.money - cost)
	sim.proto.held.append(id)
	sim.proto.cache.clear()
	sim.checkpoint.emit()
	return true
