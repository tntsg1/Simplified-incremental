extends RefCounted
# Permanent progress outside any campaign: afterglow, the star chart, unlocked doom
# levels and best results. Lives next to the campaign save (same Steam profile folder,
# same Auto-Cloud) and is never written while the campaign store is disabled (tests).

const FILE: String = "skyguard_meta_v1.json"
const Protocol = preload("res://scripts/protocol.gd")

var afterglow: int = 0
var earned_total: int = 0
var nodes: Array[String] = ["core"]
var doom_unlocked: int = 0
var best_doom_cleared: int = -1
var victories: int = 0
var runs: int = 0
var reached: int = 0  # furthest chapter any campaign has entered (chapter select unlocks)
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

func payload() -> Dictionary:
	return {"game": "skyguard-meta", "version": 1, "afterglow": afterglow, "earned_total": earned_total, "nodes": nodes.duplicate(), "doom_unlocked": doom_unlocked, "best_doom_cleared": best_doom_cleared, "victories": victories, "runs": runs, "reached": reached}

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

func can_buy(id: String) -> bool:
	if not Protocol.NODES.has(id) or id in nodes:
		return false
	for need in Protocol.NODES[id].req:
		if not str(need) in nodes:
			return false
	return afterglow >= int(Protocol.NODES[id].c)

func reachable(id: String) -> bool:
	for need in Protocol.NODES[id].req:
		if not str(need) in nodes:
			return false
	return true

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	afterglow -= int(Protocol.NODES[id].c)
	nodes.append(id)
	return true

func record_victory(doom: int) -> void:
	victories += 1
	best_doom_cleared = maxi(best_doom_cleared, doom)
	doom_unlocked = clampi(maxi(doom_unlocked, doom + 1), 0, Protocol.MAX_DOOM)
