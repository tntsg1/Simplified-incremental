extends Node
const L = preload("res://scripts/run/run_data.gd")   # (TODO 525: L.t / L.localized)
# In-game feedback (TODO 491, 2026-12-08; the user chose a a a + the defaults; taken from 零压's demo_feedback.gd).
# This node is the autoload FeedbackHub: F8 opens the feedback page anywhere (the game pauses under it and goes on
# when it closes); the Esc menus of the classic game and the expedition open it too. What goes up, to the Worker
# skyguard-feedback (server/feedback/): the words and a kind, the frame from just before the page opened (a JPG of
# 300 KB at most, the player may leave it out), the log's last 200 lines with the version, the system and the
# graphics card, which mode it was, and in an expedition the run's save as it stands (read, never written). Each
# start registers this computer (POST /hello, a hash of its id) and sends what was kept when the network was down
# (user://feedback_outbox). A test or a bot (a --script run) never reaches the network on its own and never reads
# the player's run (RunSave keeps that in memory under a harness); tests point it at a local `wrangler dev`.
const RunSave = preload("res://scripts/run/run_save.gd")
const FeedbackPanel = preload("res://scripts/feedback/feedback_panel.gd")

const URL := "https://skyguard-fb.stellarascensiongame.com"
const OUTBOX := "user://feedback_outbox"
const LOG := "user://logs/godot.log"
const LOG_LINES := 200
const MAX_TEXT := 2000
const MAX_SHOT := 300 * 1024
const MAX_SAVE := 512 * 1024
# TODO 525: these tables are read in the game's language: each NAME_ZH keeps the Chinese (the key),
# the table of the same name is its translated copy, rebuilt by relocalize() when the language changes.
static var KINDS = L.localized(KINDS_ZH)

const KINDS_ZH := [["bug", "Bug"], ["play", "玩法"], ["balance", "数值平衡"], ["art", "美术"], ["other", "其他"]]

static var url_override := ""          # tests: a local `wrangler dev`
static var outbox := OUTBOX            # tests: a folder of their own
static var machine_override := ""      # tests: a made-up computer
static var log_override := ""          # tests: a log of their own
static var last_flush := {}            # {"sent": n, "left": n} after the last flush
static var seen_path := "user://feedback_seen.cfg"   # tests: a file of their own

signal news_changed                    # a reply came, or the player has now seen them (the menu dots redraw)

var panel: Control = null
var layer: CanvasLayer = null
var shot: Image = null                 # the frame from before the page (or the menu it was opened from) came up
var shot_at: int = -1
var was_paused := false
var registered := false
var mine_items: Array = []             # this computer's feedback as the server knows it (/mine), newest first
var mine_heard := false                # the list has come back at least once
var has_news := false                  # a state or a reply the player has not looked at yet (the gold dots)

static func hub():
	var ml = Engine.get_main_loop()
	return ml.root.get_node_or_null("FeedbackHub") if ml is SceneTree else null

static func harness() -> bool:
	var args: PackedStringArray = OS.get_cmdline_args()
	return "--script" in args or "-s" in args

# --- the hooks the menus call (one line each) ---

static func grab_frame() -> void:
	# The Esc menus call this before they draw themselves: the picture is the game, not the menu.
	var h = hub()
	if h != null:
		h.grab()

static func open_from_menu() -> void:
	var h = hub()
	if h != null:
		h.open(true)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not harness():
		start_up.call_deferred()

func start_up() -> void:
	# registered, then whatever the network missed last time goes up
	if await hello():
		await flush()
		await fetch_mine()

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F8:
		get_viewport().set_input_as_handled()
		if is_instance_valid(panel):
			panel.close()
		else:
			open(false)

func grab() -> void:
	var vp := get_viewport()
	if vp == null or vp.get_texture() == null:
		return
	shot = vp.get_texture().get_image()
	shot_at = Time.get_ticks_msec()

func open(from_menu: bool) -> void:
	if is_instance_valid(panel):
		return
	# F8: this very frame; from a menu: the frame from before the menu came up (if it is recent)
	if not from_menu or shot == null or Time.get_ticks_msec() - shot_at > 30 * 60 * 1000:
		grab()
	was_paused = get_tree().paused
	get_tree().paused = true
	layer = CanvasLayer.new()
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	panel = FeedbackPanel.new()
	panel.setup(self, shot, mode(), RunSave.read_text() != "" and mode() == "expedition")
	layer.add_child(panel)

func closed() -> void:
	# the page went away: the game goes on as it was
	if is_instance_valid(layer):
		layer.queue_free()
	layer = null
	panel = null
	shot = null
	get_tree().paused = was_paused

# --- 我的反馈 (TODO 491 回执): what became of each one, a gold dot while there is something not seen ---

func fetch_mine() -> bool:
	if not registered:
		await hello()
	var d: Dictionary = await request("/mine", {"machine": machine()})
	if not d.get("ok", false):
		return false
	mine_items = d.get("items", [])
	mine_heard = true
	has_news = unseen() > 0
	news_changed.emit()
	return true

static func seen_map() -> ConfigFile:
	var cf := ConfigFile.new()
	cf.load(seen_path)
	return cf

func unseen() -> int:
	# handled, fixed or answered since the player last looked
	var cf := seen_map()
	var n := 0
	for it in mine_items:
		var changed: bool = str(it.get("state", "open")) != "open" or str(it.get("reply", "")) != ""
		if changed and int(it.get("updated_at", 0)) > int(cf.get_value("seen", str(int(it.id)), 0)):
			n += 1
	return n

func mark_seen() -> void:
	var cf := seen_map()
	for it in mine_items:
		cf.set_value("seen", str(int(it.id)), int(it.get("updated_at", 0)))
	cf.save(seen_path)
	has_news = false
	news_changed.emit()

static func badge(b: Control) -> Control:
	# the menus' 反馈 button: a small gold dot on its corner while a reply waits (gone once looked at)
	var h = hub()
	if h == null or b == null:
		return b
	var dot := Control.new()
	dot.name = "FeedbackDot"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.position = Vector2(-18, 6)
	dot.size = Vector2(12, 12)
	dot.draw.connect(func():
		if is_instance_valid(h) and h.has_news:
			dot.draw_circle(Vector2(6, 6), 6.0, Color(1, .79, .3, .25))
			dot.draw_circle(Vector2(6, 6), 3.6, Color("ffc94d")))
	h.news_changed.connect(dot.queue_redraw)
	b.add_child(dot)
	return b

# --- what goes with it ---

static func version() -> String:
	var v: String = str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else "dev"

static func machine() -> String:
	if machine_override != "":
		return machine_override
	return OS.get_unique_id().sha256_text().substr(0, 32)

func main_node():
	# the game's main node (main.gd): the current scene, or (a test adds it by hand) a child of the root
	var s = get_tree().current_scene
	if s != null and s.get("sim") != null:
		return s
	for c in get_tree().root.get_children():
		if c != self and c.get("sim") != null and c.get("city_tactics") != null:
			return c
	return null

func run_main():
	var m = main_node()
	if m == null:
		return null
	var ex = m.get("expedition")
	if ex is CanvasLayer and is_instance_valid(ex) and ex.visible and ex.get_child_count() > 0:
		return ex.get_child(0)
	return null

func mode() -> String:
	if run_main() != null:
		return "expedition"
	var m = main_node()
	if m == null:
		return "title"
	return "title" if str(m.sim.mode) == "title" else "classic"

func where() -> String:
	# where in the game it was: the chapter and wave, or the scale and the screen of the run
	var rm = run_main()
	if rm != null and rm.get("run") != null:
		return L.t("尺度 %d · %s") % [int(rm.run.round_index), str(rm.get("phase"))]
	var m = main_node()
	if m != null and str(m.sim.mode) != "title":
		return L.t("第 %d 章 · 第 %d 波 · %s") % [int(m.sim.stage) + 1, int(m.sim.wave), str(m.sim.mode)]
	return ""

static func system() -> Dictionary:
	return {"os": "%s %s" % [OS.get_name(), OS.get_version()], "gpu": "%s %s · %s" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name(), str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))]}

static func jpg(img: Image) -> PackedByteArray:
	# the picture as a JPG no bigger than MAX_SHOT: plainer, then smaller, until it fits
	if img == null or img.is_empty():
		return PackedByteArray()
	var im := img.duplicate() as Image
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGB8)
	if im.get_width() > 1600:
		im.resize(1600, int(round(im.get_height() * 1600.0 / im.get_width())), Image.INTERPOLATE_BILINEAR)
	for i in 8:
		for q in [0.8, 0.65, 0.5, 0.38]:
			var b := im.save_jpg_to_buffer(q)
			if b.size() <= MAX_SHOT and b.size() > 0:
				return b
		im.resize(maxi(64, im.get_width() * 3 / 4), maxi(36, im.get_height() * 3 / 4), Image.INTERPOLATE_BILINEAR)
	return PackedByteArray()

static func log_tail(m: String, at: String) -> String:
	# a few lines on what this is, then the log's last LOG_LINES lines
	var s := system()
	var head := "天穹防线 %s · Godot %s · %s · %s\n%s\n%s\n模式 %s · %s\n----\n" % [version(), Engine.get_version_info().string, TranslationServer.get_locale(), Time.get_datetime_string_from_system(), s.os, s.gpu, m, at]
	var path: String = log_override if log_override != "" else LOG
	if not FileAccess.file_exists(path):
		return head + "（没有日志文件）\n"
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).strip_edges(false, true).split("\n")
	var from: int = maxi(0, lines.size() - LOG_LINES)
	return head + "\n".join(lines.slice(from))

func payload(kind: String, text: String, with_shot: bool, with_save: bool) -> Dictionary:
	var m: String = mode()
	var at: String = where()
	var s := system()
	var b := jpg(shot) if with_shot else PackedByteArray()
	var save: String = RunSave.read_text() if with_save and m == "expedition" else ""
	return {"machine": machine(), "kind": kind, "text": text.strip_edges().substr(0, MAX_TEXT), "version": version(), "mode": m, "where": at,
		"os": s.os, "gpu": s.gpu, "made_at": Time.get_datetime_string_from_system(true),
		"shot": Marshalls.raw_to_base64(b) if b.size() > 0 else "", "log": log_tail(m, at), "save": save if save.length() <= MAX_SAVE else ""}

# --- the network ---

func request(path: String, body: Dictionary) -> Dictionary:
	# {"ok": true, …} or {"ok": false, "error": …}; "offline" when there is no answer at all
	var http := HTTPRequest.new()
	http.timeout = 25.0
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(http)
	var base: String = url_override if url_override != "" else URL
	var err := http.request(base + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {"ok": false, "error": "offline"}
	var r: Array = await http.request_completed
	http.queue_free()
	if int(r[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "offline"}
	var d = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not d is Dictionary:
		return {"ok": false, "error": "http_%d" % int(r[1])}
	return d

func hello() -> bool:
	var d: Dictionary = await request("/hello", {"machine": machine(), "version": version()})
	registered = bool(d.get("ok", false))
	return registered

func post(p: Dictionary) -> Dictionary:
	if not registered:
		await hello()
	var d: Dictionary = await request("/feedback", p)
	if str(d.get("error", "")) == "unknown_machine" and await hello():
		d = await request("/feedback", p)
	return d

static func keep(p: Dictionary) -> String:
	# not sent: kept here, it goes up on the next start
	DirAccess.make_dir_recursive_absolute(outbox)
	var path := outbox.path_join("fb_%d_%d.json" % [int(Time.get_unix_time_from_system()), randi() % 100000])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(p))
	f.close()
	return path

static func waiting() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(outbox):
		return out
	for f in DirAccess.get_files_at(outbox):
		if f.ends_with(".json"):
			out.append(outbox.path_join(f))
	out.sort()
	return out

func flush() -> void:
	# what waits goes up, oldest first; it stops at the first one that does not (the network is still out, or the
	# rate); one the server will never take (empty, too long, a bad picture) is dropped
	var sent := 0
	for path in waiting():
		var p = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not p is Dictionary:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			continue
		p.machine = machine()
		var d: Dictionary = await post(p)
		var e := str(d.get("error", ""))
		if d.get("ok", false) or e in ["empty", "too_long", "invalid_shot", "shot_too_large", "too_large", "save_too_large", "invalid"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			sent += 1 if d.get("ok", false) else 0
		else:
			break
	last_flush = {"sent": sent, "left": waiting().size()}
	if sent > 0 or int(last_flush.left) > 0:
		print("feedback outbox: %d sent, %d left" % [sent, int(last_flush.left)])

static func relocalize() -> void:
	# TODO 525: the tables above in the language now set.
	KINDS = L.localized(KINDS_ZH)
