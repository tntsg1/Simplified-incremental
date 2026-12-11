extends RefCounted
# Expedition (TODO 463-②, design/肉鸽跑团模式.md section 14): what carries over from run to run.
# The expedition's own save (user://expedition_profile.json, apart from the campaign's): points
# earned at the end of each run (RunState.meta_points), small capped perks bought with them, and
# the cards a new player starts without — each opened by doing something with what one already
# has ("用 X 做到 Y"), checked when a run ends. Locked cards never come up at the supply stop, in a
# crate or at the jump (RunState.locked).
#
# Under a test or a bot (a --script run) nothing is read or written: the profile lives in memory,
# everything unlocked and no perks, unless the test sets one up (use_memory).

const D = preload("res://scripts/run/run_data.gd")
const FILE := "user://expedition_profile.json"
const VERSION := 2   # TODO 480: 2 adds the difficulty rung, the fleets, the gold marks and the last choice

# Locked at first: the four chapter guns, eight of the harder chips (rules, economy, adjacency),
# and half the planetary guns. Each with the one line the locked card shows (and nothing else).
# TODO 525: these tables are read in the game's language: each NAME_ZH keeps the Chinese (the key),
# the table of the same name is its translated copy, rebuilt by relocalize() when the language changes.
static var LOCKS = D.localized(LOCKS_ZH)
static var PERKS = D.localized(PERKS_ZH)

const LOCKS_ZH := [
	{"id": "w2", "cond": "单局内使用导弹炮赢得 4 场战斗"},
	{"id": "w6", "cond": "使用天基动能棒造成 200 以上的单发伤害"},
	{"id": "w5", "cond": "使用引力井击败城市的巨型威胁"},
	{"id": "w9", "cond": "使用一门 Lv5 的炮赢得一场战斗"},
	{"id": "m_parallel", "cond": "单局内使用霰弹炮赢得 6 场战斗"},
	{"id": "m_capacitor", "cond": "单局内持有至少 25 战备点"},
	{"id": "m_devour", "cond": "单局内在补给站出售 3 个芯片"},
	{"id": "m_lone", "cond": "单局内仅使用一门炮赢得 5 场战斗"},
	{"id": "m_relay", "cond": "安装满 5 个芯片并赢得一场战斗"},
	{"id": "m_resonator", "cond": "使用回响芯片击败城市的巨型威胁"},
	{"id": "m_gravshot", "cond": "同时装备导弹炮和引力井，赢得 6 场战斗"},
	{"id": "m_actuary", "cond": "单局内持有至少 45 战备点"},
	{"id": "b1:2", "cond": "装备天体炮，在地球轨道赢得 3 场战斗"},
	{"id": "b2:1", "cond": "装备两门天体炮，击败地球轨道的巨型威胁"},
	{"id": "b2:3", "cond": "装备天体炮，在内太阳系赢得 3 场战斗"},
	{"id": "b2:4", "cond": "装备两门天体炮并完成整场远征"},
]

# Perks: small, capped; price by the level being bought.
const PERKS_ZH := [
	{"id": "cash", "name": "开局补给", "text": "开局战备点 +%d", "step": 1, "max": 3, "price": [20, 35, 50]},
	{"id": "core", "name": "加固核心", "text": "核心生命值上限 +%d", "step": 10, "max": 3, "price": [20, 35, 50]},
	{"id": "refresh", "name": "备用货单", "text": "每个补给站的前 %d 次刷新免费", "step": 1, "max": 2, "price": [30, 50]},
	{"id": "slot", "name": "扩展插槽", "text": "", "step": 1, "max": 2, "price": [40, 60]},
	{"id": "rewind", "name": "时间余量", "text": "回溯次数 +%d", "step": 1, "max": 2, "price": [30, 50]},
]

static var data: Dictionary = {}
static var loaded: bool = false
static var memory: bool = false      # never read or write the file (tests, bots)

static func harness() -> bool:
	# A test or a bot runs with --script: it must never touch the player's save.
	var args: PackedStringArray = OS.get_cmdline_args()
	return "--script" in args or "-s" in args

static func fresh(all_open: bool = false) -> Dictionary:
	return {"version": VERSION, "points": 0, "earned": 0, "runs": 0, "perks": {}, "unlocked": all_unlocks() if all_open else [], "best": 0,
		"rung_open": 0, "fleets": ["standard"], "gold": {"g": {}, "m": {}, "b": {}}, "gold_fleet": {}, "last": {"fleet": "standard", "rung": 0}}

static func migrate(d: Dictionary) -> void:
	# An older file keeps everything it had; the version-2 fields read as a fresh profile's.
	var base: Dictionary = fresh()
	for k in ["rung_open", "fleets", "gold", "gold_fleet", "last"]:
		if not d.has(k) or typeof(d[k]) != typeof(base[k]):
			d[k] = base[k]
	d["version"] = VERSION

static func all_unlocks() -> Array:
	return LOCKS.map(func(l): return str(l.id))

static func ensure() -> void:
	if loaded:
		return
	loaded = true
	if harness():
		memory = true
		data = fresh(true)
		return
	data = fresh()
	if FileAccess.file_exists(FILE):
		var f := FileAccess.open(FILE, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				for k in parsed:
					data[k] = parsed[k]
				migrate(data)

static func use_memory(d: Dictionary) -> void:
	# Tests: a profile of their own, never saved.
	loaded = true
	memory = true
	data = fresh()
	for k in d:
		data[k] = d[k]
	migrate(data)

static func setting(key: String, default_value):
	# TODO 478: a player's setting kept with the profile (the fight's speed), apart from the points.
	ensure()
	var s = data.get("settings", {})
	return s.get(key, default_value) if s is Dictionary else default_value

static func set_setting(key: String, value) -> void:
	ensure()
	var s = data.get("settings", {})
	if not s is Dictionary:
		s = {}
	s[key] = value
	data["settings"] = s
	save()

static func save() -> void:
	if memory:
		return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))

# --- what is locked ---

static func locked_ids() -> Array:
	ensure()
	var open: Array = data.get("unlocked", [])
	return all_unlocks().filter(func(id): return not id in open)

static func is_locked(id: String) -> bool:
	return id in locked_ids()

static func cond_of(id: String) -> String:
	for l in LOCKS:
		if str(l.id) == id:
			return str(l.cond)
	return ""

static func card_of(id: String) -> Dictionary:
	# The card a lock stands for (as RunCard draws it).
	if id.begins_with("w"):
		return {"type": "weapon", "idx": int(id.substr(1))}
	if id.begins_with("m_"):
		return {"type": "module", "id": id.substr(2)}
	var p: PackedStringArray = id.substr(1).split(":")
	return {"type": "body", "stage": int(p[0]), "slot": int(p[1])}

static func met(id: String, run) -> bool:
	# Whether the run just ended did what the lock asks.
	var st: Dictionary = run.stats
	var held: Dictionary = st.get("wins_held", {})
	var bosses: Array = st.get("bosses_with", [])
	match id:
		"w2":
			return int(held.get(0, held.get("0", 0))) >= 4
		"w6":
			return float(st.get("best_by", {}).get(1, st.get("best_by", {}).get("1", 0.0))) >= 200.0
		"w5":
			return bosses.any(func(b): return int(b.round) == 0 and 3 in Array(b.weapons))
		"w9":
			return int(st.get("lv5_wins", 0)) >= 1
		"m_parallel":
			return int(held.get(4, held.get("4", 0))) >= 6
		"m_capacitor":
			return int(st.get("peak_money", 0)) >= 25
		"m_devour":
			return int(st.get("sold", 0)) >= 3
		"m_lone":
			return int(st.get("solo_wins", 0)) >= 5
		"m_relay":
			return int(st.get("full_wins", 0)) >= 1
		"m_resonator":
			return bosses.any(func(b): return int(b.round) == 0 and "echo" in Array(b.modules))
		"m_gravshot":
			return int(st.get("wm_wins", 0)) >= 6
		"m_actuary":
			return int(st.get("peak_money", 0)) >= 45
		"b1:2":
			return int(st.get("orbit_body_wins", 0)) >= 3
		"b2:1":
			return bosses.any(func(b): return int(b.round) == 1 and int(b.bodies) >= 2)
		"b2:3":
			return int(st.get("inner_body_wins", 0)) >= 3
		"b2:4":
			return bool(run.won) and run.bodies.size() >= 2
	return false

# --- the fleets (TODO 480, design 3.6): the standard one open, each other opened by a run ---

static func fleets_open() -> Array:
	# The fleets this profile can set out with, in the page's order (only the ones this build has).
	ensure()
	var open: Array = data.get("fleets", ["standard"])
	return D.FLEET_ORDER.filter(func(f): return (f == "standard" or f in open) and f in D.FLEETS_READY)

static func fleet_met(id: String, run) -> bool:
	# Whether the run just ended did what opens that fleet.
	var st: Dictionary = run.stats
	var bosses: Array = st.get("bosses_with", [])
	match id:
		"slim":
			return bosses.any(func(b): return int(b.round) == 0 and Array(b.weapons).size() == 1)
		"market":
			return int(st.get("refreshes", 0)) >= 8 and int(st.get("scales_cleared", 0)) >= 1
		"celestial":
			return bosses.any(func(b): return int(b.round) == 1 and int(b.bodies) >= 1)
		"snowball":
			return int(st.get("grow_max", 0)) >= 3 and int(st.get("scales_cleared", 0)) >= 1
	return false

# --- the gold marks (design section 5) ---

static func gold_cat(key: String) -> Array:
	# "g:0" -> ["g", "0"]; "m:warhead" -> ["m", "warhead"]; "b:1:0" -> ["b", "1:0"]
	var i: int = key.find(":")
	return [key.substr(0, i), key.substr(i + 1)]

static func note_gold(run) -> Array:
	# The pieces the run wore through a whole scale and still wore at the end: their best rung, overall and
	# for the fleet. Returns the keys whose mark rose.
	var raised: Array = []
	var gold: Dictionary = data.get("gold", {"g": {}, "m": {}, "b": {}})
	var by_fleet: Dictionary = data.get("gold_fleet", {})
	var mine: Dictionary = by_fleet.get(str(run.fleet), {"g": {}, "m": {}, "b": {}})
	var lv: int = int(run.rung)
	for key in run.gold_earned():
		var ci: Array = gold_cat(str(key))
		for book in [gold, mine]:
			if not book.has(ci[0]):
				book[ci[0]] = {}
		var before: int = int(gold[ci[0]].get(ci[1], -1))
		if lv > before:
			gold[ci[0]][ci[1]] = lv
			raised.append(key)
		mine[ci[0]][ci[1]] = maxi(int(mine[ci[0]].get(ci[1], -1)), lv)
	by_fleet[str(run.fleet)] = mine
	data.gold = gold
	data.gold_fleet = by_fleet
	return raised

static func gold_of(cat: String, id: String, fleet_id: String = "") -> int:
	# The best rung a piece was worn to the end at (-1: never), overall or for one fleet.
	ensure()
	var book: Dictionary = data.get("gold", {}) if fleet_id == "" else data.get("gold_fleet", {}).get(fleet_id, {})
	return int(book.get(cat, {}).get(id, -1))

static func rung_open() -> int:
	ensure()
	return int(data.get("rung_open", 0))

static func set_last(fleet_id: String, rung_level: int) -> void:
	ensure()
	data["last"] = {"fleet": fleet_id, "rung": rung_level}
	save()

# --- perks ---

static func perk(id: String) -> int:
	ensure()
	return int(data.get("perks", {}).get(id, 0))

static func perk_def(id: String) -> Dictionary:
	for p in PERKS:
		if str(p.id) == id:
			return p
	return {}

static func price(id: String) -> int:
	# The next level's price, -1 once capped.
	var p: Dictionary = perk_def(id)
	var lv: int = perk(id)
	return -1 if p.is_empty() or lv >= int(p.max) else int(p.price[lv])

static func perk_text(id: String, lv: int) -> String:
	var p: Dictionary = perk_def(id)
	if id == "slot":
		return D.t("从第二个尺度起，模块槽 +1") if lv <= 1 else D.t("开局模块槽 +1")
	return str(p.text) % (int(p.step) * maxi(1, lv))

static func buy(id: String) -> bool:
	var cost: int = price(id)
	if cost < 0 or int(data.points) < cost:
		return false
	data.points = int(data.points) - cost
	var perks: Dictionary = data.get("perks", {})
	perks[id] = perk(id) + 1
	data.perks = perks
	save()
	return true

static func perks() -> Dictionary:
	ensure()
	return data.get("perks", {}).duplicate()

# --- the end of a run ---

static func bank(run) -> Dictionary:
	# Once per run: the points it earned, and the locks it opened. {"points", "unlocks"}
	ensure()
	if bool(run.banked):
		return {"points": 0, "unlocks": []}
	run.banked = true
	var pts: int = int(run.meta_points())
	data.points = int(data.get("points", 0)) + pts
	data.earned = int(data.get("earned", 0)) + pts
	data.runs = int(data.get("runs", 0)) + 1
	var opened: Array = []
	var open: Array = data.get("unlocked", [])
	for id in locked_ids():
		if met(id, run):
			open.append(id)
			opened.append(id)
	data.unlocked = open
	# (TODO 480: the fleets the run opened; only the ones this build has can open)
	var fleets: Array = data.get("fleets", ["standard"])
	var new_fleets: Array = []
	for f in D.FLEETS_READY:
		if not f in fleets and fleet_met(str(f), run):
			fleets.append(f)
			new_fleets.append(f)
	data.fleets = fleets
	# (TODO 480: a run won opens the next rung, and marks in gold what it wore through a whole scale)
	var marks: Array = []
	var new_rung: int = -1
	if bool(run.won):
		if int(run.rung) + 1 > int(data.get("rung_open", 0)) and int(run.rung) < 4:
			data.rung_open = int(run.rung) + 1
			new_rung = int(data.rung_open)
		marks = note_gold(run)
	save()
	return {"points": pts, "unlocks": opened, "fleets": new_fleets, "gold": marks, "rung": new_rung}

static func relocalize() -> void:
	# TODO 525: the tables above in the language now set.
	LOCKS = D.localized(LOCKS_ZH)
	PERKS = D.localized(PERKS_ZH)
