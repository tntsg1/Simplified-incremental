extends RefCounted
# Expedition (TODO 466): a run kept between sittings. Its own file, user://expedition_run.json,
# apart from the campaign's save and apart from the carry-over (run_profile.gd). The whole RunState
# goes in (RunState.to_save: the route, the money, the guns and chips in their order, the shop on
# offer and its random state, the run's own statistics), with the place it was left at: the route
# chart, the planetary gun pick, or the supply stop. A fight is never kept: leave in one and the
# next sitting begins from the stop before it, the same route, the same shelves.
#
# Under a test or a bot (a --script run) nothing is read or written: the file's text lives in a
# static string (use_memory), exactly as run_profile.gd does it. The player's save is never opened.
#
# The file is a small JSON with a version; the run itself is one var_to_str text inside it (so the
# ints stay ints and the int keys of the statistics stay int keys). A file that is not valid, from
# another version, or that does not fit a run is discarded with a line saying so, never loaded.

const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const FILE := "user://expedition_run.json"
const VERSION := 1
const PLACES := ["map", "pick", "shop"]    # where a run can be left and resumed

static var memory: bool = false
static var memory_text: String = ""
static var notice: String = ""             # what to tell the player about a file just discarded

static func harness() -> bool:
	# A test or a bot runs with --script: it must never touch the player's save.
	var args: PackedStringArray = OS.get_cmdline_args()
	return "--script" in args or "-s" in args

static func use_memory(text: String = "") -> void:
	# Tests: a file of their own, in memory, never on disk.
	memory = true
	memory_text = text
	notice = ""

static func in_memory() -> bool:
	if not memory and harness():
		memory = true
	return memory

# --- the file ---

static func read_text() -> String:
	if in_memory():
		return memory_text
	if not FileAccess.file_exists(FILE):
		return ""
	var f := FileAccess.open(FILE, FileAccess.READ)
	return f.get_as_text() if f != null else ""

static func write_text(text: String) -> bool:
	if in_memory():
		memory_text = text
		return true
	# (written beside it and moved over, so a crash mid-write leaves the last good file)
	var tmp: String = FILE + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
	return DirAccess.rename_absolute(tmp, FILE) == OK

static func exists() -> bool:
	return read_text() != ""

static func clear() -> void:
	if in_memory():
		memory_text = ""
		return
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)

# --- keeping and reading a run ---

static func pack(run, place: String, pick: Array) -> String:
	var body: Dictionary = {"run": run.to_save(), "place": place, "pick": pick.duplicate(true)}
	return JSON.stringify({"version": VERSION, "place": place, "data": var_to_str(body)})

static func store(run, place: String, pick: Array = []) -> bool:
	# Called at every node that is not a fight (route chart, planetary gun pick, supply stop).
	if run == null or bool(run.over) or not place in PLACES:
		return false
	return write_text(pack(run, place, pick))

static func fits(d: Dictionary) -> bool:
	# Whether a parsed run is a run this version can continue: each field has the type a fresh run's
	# has, and the things it names exist.
	var fresh = RunState.new()
	for k in RunState.SAVE_KEYS:
		if not d.has(k):
			continue   # (a field added since: the fresh run's own stands)
		var a = d[k]
		var b = fresh.get(k)
		if typeof(a) != typeof(b):
			return false
	var scale_i: int = int(d.get("round_index", 0))
	if scale_i < 0 or scale_i >= D.ROUNDS:
		return false
	var weapons = d.get("weapons", [])
	if not weapons is Array or weapons.is_empty():
		return false
	for w in weapons:
		if not w is Dictionary or not D.WEAPONS.has(int(w.get("idx", -1))) or int(w.get("level", 0)) < 1 or int(w.get("level", 0)) > D.MAX_LEVEL:
			return false
	var path = d.get("path", [])
	if not path is Array or path.is_empty():
		return false
	for n in path:
		if not n is Dictionary or not n.has("step") or not n.has("kind") or not n.has("state"):
			return false
	if int(d.get("step", 0)) < 0 or int(d.get("step", 0)) > D.PATH_LAYERS.size() + 1:
		return false
	if not d.get("modules", []) is Array or not d.get("bodies", []) is Array:
		return false
	return true

static func parse(text: String) -> Dictionary:
	# {"ok": true, "run": the saved run, "place", "pick"} or {"ok": false, "why": the line for the player}.
	if text.strip_edges() == "":
		return {"ok": false, "why": ""}
	var outer = JSON.parse_string(text)
	if not outer is Dictionary or not outer.has("data"):
		return {"ok": false, "why": D.t("远征存档已损坏，已丢弃")}
	if int(outer.get("version", 0)) != VERSION:
		return {"ok": false, "why": D.t("远征存档版本不兼容，已丢弃")}
	var body = str_to_var(str(outer.data))
	if not body is Dictionary or not body.get("run") is Dictionary or not str(body.get("place", "")) in PLACES:
		return {"ok": false, "why": D.t("远征存档已损坏，已丢弃")}
	if not fits(body.run):
		return {"ok": false, "why": D.t("远征存档已损坏，已丢弃")}
	var pick = body.get("pick", [])
	return {"ok": true, "run": body.run, "place": str(body.place), "pick": pick if pick is Array else []}

static func load_saved() -> Dictionary:
	# Reads the file; a bad one is removed and `notice` says so. {"ok": false, "why": ""} when there is none.
	var got: Dictionary = parse(read_text())
	if not bool(got.ok) and str(got.why) != "":
		notice = str(got.why)
		clear()
	return got

static func summary(got: Dictionary) -> Dictionary:
	# What the entry shows of a kept run: {"scale", "stop", "money", "hp", "core", "place"}.
	var r: Dictionary = got.run
	var scale_i: int = clampi(int(r.get("round_index", 0)), 0, D.ROUNDS - 1)
	return {"scale": str(D.SCALE_NAMES[scale_i]), "stop": clampi(int(r.get("step", 0)) + 1, 1, D.PATH_LAYERS.size() + 1), "of": D.PATH_LAYERS.size() + 1,
		"between": int(r.get("step", 0)) > D.PATH_LAYERS.size(), "money": int(r.get("money", 0)), "hp": int(round(float(r.get("hp", 0.0)))), "core": int(round(float(r.get("core_max", D.CORE_MAX)))), "place": str(got.place)}
