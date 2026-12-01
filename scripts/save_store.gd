extends RefCounted

const PATH: String = "user://skyguard_save_v1.json"
var legacy_path: String = PATH
var profile_root := "user://steam"
var path: String = PATH
var enabled: bool = true

var task_id: int = -1
var pending_payload: Dictionary = {}
var pending_path: String = ""
var last_write_ok: bool = true
var last_error: String = ""
signal save_failed(file_path: String, reason: String)
var active_path: String = ""

# Scripted test runs (godot --script / -s) must never write the player's real files,
# whatever a test sets enabled or path to: the real save, preferences and star chart.
const REAL_FILES: Array[String] = ["user://skyguard_save_v1.json", "user://skyguard_preferences.cfg", "user://skyguard_meta_v1.json", "user://skyguard_achievements_v1.json"]

static func test_run() -> bool:
	var args: PackedStringArray = OS.get_cmdline_args()
	return args.has("--script") or args.has("-s")

static func protected(file_path: String) -> bool:
	return test_run() and (file_path in REAL_FILES or file_path.begins_with("user://steam"))

func save_game(sim: RefCounted, settings: Dictionary) -> bool:
	# A chapter replay is a separate challenge: it never touches the campaign save.
	if not enabled or sim.mode == "title" or int(sim.challenge) >= 0:
		return false
	finish_pending()
	var ok: bool=write(build(sim, settings))
	if not ok: save_failed.emit(path,last_error)
	return ok

# Snapshot on the main thread; encode JSON and write files on a worker.
# Requests arriving during a write replace the queued snapshot with the latest one.
func save_game_async(sim: RefCounted, settings: Dictionary) -> void:
	# A chapter replay is a separate challenge: it never touches the campaign save.
	if not enabled or sim.mode == "title" or int(sim.challenge) >= 0:
		return
	if OS.has_feature("web"):
		if not write(build(sim, settings)): save_failed.emit(path,last_error)
		return
	pending_payload = build(sim, settings)
	pending_path = path
	poll()

func poll() -> void:
	if task_id >= 0:
		if not WorkerThreadPool.is_task_completed(task_id): return
		WorkerThreadPool.wait_for_task_completion(task_id)
		task_id = -1
		if not last_write_ok: save_failed.emit(active_path,last_error)
	if not pending_payload.is_empty():
		var payload: Dictionary=pending_payload
		active_path=pending_path
		pending_payload={}
		task_id=WorkerThreadPool.add_task(write.bind(payload,active_path))

func finish_pending() -> void:
	while task_id >= 0 or not pending_payload.is_empty():
		if task_id >= 0:
			WorkerThreadPool.wait_for_task_completion(task_id)
			task_id=-1
			if not last_write_ok: save_failed.emit(active_path,last_error)
		poll()

func build(sim: RefCounted, settings: Dictionary) -> Dictionary:
	var payload: Dictionary = sim.snapshot()
	payload["settings"] = settings.duplicate(true)
	return payload

func write(payload: Dictionary, target: String = "") -> bool:
	var destination: String=path if target=="" else target
	last_write_ok=false
	last_error=""
	if protected(destination):
		last_error="Protected test path"
		return false
	var file := FileAccess.open(destination + ".tmp", FileAccess.WRITE)
	if file == null:
		last_error="Cannot open save: %s" % error_string(FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(payload,"",true,true))
	file.flush()
	var stored: Error=file.get_error()
	file.close()
	if stored!=OK:
		last_error="Cannot write save: %s" % error_string(stored)
		return false
	if FileAccess.file_exists(destination):
		# A corrupt primary must not replace the last readable backup.
		var previous:=JSON.new()
		if previous.parse(FileAccess.get_file_as_string(destination))==OK and previous.data is Dictionary and previous.data.get("game","")=="skyguard":
			var backup_error: Error=DirAccess.copy_absolute(destination,destination+".bak")
			if backup_error!=OK:
				last_error="Cannot back up save: %s" % error_string(backup_error)
				return false
	var renamed: Error=DirAccess.rename_absolute(destination+".tmp",destination)
	last_write_ok=renamed==OK
	if not last_write_ok: last_error="Cannot replace save: %s" % error_string(renamed)
	return last_write_ok

func read_game() -> Dictionary:
	finish_pending()
	for candidate in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var parser:=JSON.new()
			if parser.parse(FileAccess.get_file_as_string(candidate))!=OK:
				continue
			var parsed: Variant = parser.data
			if parsed is Dictionary:
				var validator = preload("res://scripts/combat.gd").new()
				if validator.restore(parsed):
					return parsed
	return {}

# Per-account Auto-Cloud path. Never replace a cloud-downloaded save with legacy data.
func select_steam_profile(steam_id: String) -> bool:
	if not enabled or path != legacy_path: return true
	if not steam_id.is_valid_int() or steam_id.length() != 17: return false
	var folder := profile_root+"/"+steam_id
	if DirAccess.make_dir_recursive_absolute(folder) != OK: return false
	var target := folder+"/skyguard_save_v1.json"
	var marker := profile_root+"/legacy_owner.txt"
	var owner := FileAccess.get_file_as_string(marker) if FileAccess.file_exists(marker) else ""
	if owner == "":
		var file := FileAccess.open(marker,FileAccess.WRITE)
		if file == null: return false
		file.store_string(steam_id)
		file.close()
		owner = steam_id
	if owner == steam_id and not FileAccess.file_exists(target) and not FileAccess.file_exists(target+".bak"):
		var legacy := read_game()
		if not legacy.is_empty():
			path = target
			if not write(legacy): path = legacy_path; return false
			var old_achievements := "user://skyguard_achievements_v1.json"
			var new_achievements := folder+"/skyguard_achievements_v1.json"
			if legacy_path == PATH and FileAccess.file_exists(old_achievements) and not FileAccess.file_exists(new_achievements): DirAccess.copy_absolute(old_achievements,new_achievements)
	path = target
	return true
