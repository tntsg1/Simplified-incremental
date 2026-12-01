extends RefCounted
# Permanent progress outside any campaign: afterglow, the star chart, unlocked doom
# levels and best results. Lives next to the campaign save (same Steam profile folder,
# same Auto-Cloud) and is never written while the campaign store is disabled (tests).

const FILE: String = "skyguard_meta_v1.json"
const Protocol = preload("res://scripts/protocol.gd")

var afterglow: int = 0
var earned_total: int = 0
var nodes: Array[String] = ["core"]
var novas: Dictionary = {}  # supernova id -> times lit (repeatable stars at each constellation's tip)
var doom_unlocked: int = 0
var best_doom_cleared: int = -1
var victories: int = 0
var runs: int = 0
var reached: int = 0  # furthest chapter any campaign has entered (chapter select unlocks)
var siege_wave: int = 0  # Core Siege: the furthest wave reached, 11 for a clear
var siege_time: float = 0.0  # Core Siege: the fastest clear in seconds, 0 for none
var siege_tips: Array = []  # Core Siege: the hints already shown once
var siege_told: bool = false  # Core Siege: its opening has been announced
var siege_seen: bool = false  # Core Siege: entered at least once (its "new" mark goes)
var path: String = ""

func path_for(save_path: String) -> String:
	return save_path.get_base_dir().path_join(FILE) if save_path.get_base_dir() != "" else "user://" + FILE

func load_from(save_path: String) -> void:
	path = path_for(save_path)
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(candidate))
		if parsed is Dictionary:
			apply(parsed)
			return
	apply({})

func apply(data: Dictionary) -> void:
	afterglow = maxi(0, int(data.get("afterglow", 0)))
	earned_total = maxi(afterglow, int(data.get("earned_total", 0)))
	nodes.assign(["core"])
	for id in data.get("nodes", []):
		if Protocol.NODES.has(str(id)) and not str(id) in nodes:
			nodes.append(str(id))
	doom_unlocked = clampi(int(data.get("doom_unlocked", 0)), 0, Protocol.MAX_DOOM)
	best_doom_cleared = clampi(int(data.get("best_doom_cleared", -1)), -1, Protocol.MAX_DOOM)
	victories = maxi(0, int(data.get("victories", 0)))
	runs = maxi(0, int(data.get("runs", 0)))
	reached = clampi(int(data.get("reached", 0)), 0, 9)
	siege_wave = clampi(int(data.get("siege_wave", 0)), 0, 11)
	siege_time = maxf(0.0, float(data.get("siege_time", 0.0)))
	siege_told = bool(data.get("siege_told", false))
	siege_seen = bool(data.get("siege_seen", siege_wave > 0))
	siege_tips.clear()
	for tip in data.get("siege_tips", []):
		siege_tips.append(str(tip))
	novas.clear()
	var saved_novas: Variant = data.get("novas", {})
	if saved_novas is Dictionary:
		for id in saved_novas:
			if Protocol.NODES.has(str(id)) and bool(Protocol.NODES[str(id)].get("nova", false)):
				novas[str(id)] = maxi(0, int(saved_novas[id]))

func payload() -> Dictionary:
	return {"game": "skyguard-meta", "version": 1, "afterglow": afterglow, "earned_total": earned_total, "nodes": nodes.duplicate(), "doom_unlocked": doom_unlocked, "best_doom_cleared": best_doom_cleared, "victories": victories, "runs": runs, "reached": reached, "siege_wave": siege_wave, "siege_time": siege_time, "siege_tips": siege_tips.duplicate(), "siege_told": siege_told, "siege_seen": siege_seen, "novas": novas.duplicate()}

func save(enabled: bool) -> bool:
	if not enabled or path == "" or preload("res://scripts/save_store.gd").protected(path):
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload()))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func gain(amount: int) -> void:
	afterglow += maxi(0, amount)
	earned_total += maxi(0, amount)

func is_nova(id: String) -> bool:
	return Protocol.NODES.has(id) and bool(Protocol.NODES[id].get("nova", false))

func level(id: String) -> int:
	return int(novas.get(id, 0))

func cost(id: String) -> int:
	# A supernova climbs in price every time it is lit.
	if is_nova(id):
		return int(round(float(Protocol.NODES[id].c) * pow(Protocol.NOVA_GROWTH, level(id))))
	return int(Protocol.NODES[id].c)

func run_nodes() -> Array[String]:
	# What a campaign folds in: every lit star, each supernova once per level.
	var out: Array[String] = nodes.duplicate()
	for id in novas:
		for i in range(int(novas[id])):
			out.append(str(id))
	return out

func can_buy(id: String) -> bool:
	if not Protocol.NODES.has(id) or (id in nodes and not is_nova(id)):
		return false
	for need in Protocol.NODES[id].req:
		if not str(need) in nodes:
			return false
	return afterglow >= cost(id)

func reachable(id: String) -> bool:
	for need in Protocol.NODES[id].req:
		if not str(need) in nodes:
			return false
	return true

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	afterglow -= cost(id)
	if is_nova(id):
		novas[id] = level(id) + 1
	else:
		nodes.append(id)
	return true

func record_victory(doom: int) -> void:
	victories += 1
	best_doom_cleared = maxi(best_doom_cleared, doom)
	doom_unlocked = clampi(maxi(doom_unlocked, doom + 1), 0, Protocol.MAX_DOOM)
