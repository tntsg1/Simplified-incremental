extends RefCounted
# Rendering thread choice (2026-11-13, user chose plan A).
# The game ships with Godot's separate render thread (project.godot thread_model=2): on a crowded
# field it runs about twice as fast as the safe thread (p50 ~18 ms vs ~30 ms, GTX 1080, chapter 8),
# but Godot marks it experimental. So there is a way back:
#   - Settings > Picture > "Compatibility rendering" writes OVERRIDE, which project.godot loads at
#     start (application/config/project_settings_override) and which puts the safe thread back.
#   - A marker file is written at start and removed on a clean exit. If it is still there at the next
#     start, the last run ended abnormally: compatibility rendering is switched on by itself and the
#     player is told once. Tests and the web build never touch either file.

const SaveStore = preload("res://scripts/save_store.gd")

const OVERRIDE := "user://render_override.cfg"
const MARK := "user://render_running.flag"
const SAFE := 1
const SEPARATE := 2

static func active() -> bool:
	return not OS.has_feature("web") and not SaveStore.test_run()

static func compat_on() -> bool:
	return FileAccess.file_exists(OVERRIDE)

static func running_model() -> int:
	return int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", SAFE))

static func set_compat(on: bool) -> void:
	if not active():
		return
	if on:
		var f := FileAccess.open(OVERRIDE, FileAccess.WRITE)
		if f != null:
			f.store_string("[rendering]\n\ndriver/threads/thread_model=%d\n" % SAFE)
			f.close()
	elif compat_on():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OVERRIDE))

# Call once at start. Returns true when this start switched compatibility on because the last run
# did not exit cleanly (show the player a notice).
static func on_start() -> bool:
	if not active():
		return false
	var fell_back := false
	if FileAccess.file_exists(MARK) and running_model() == SEPARATE and not compat_on():
		set_compat(true)
		fell_back = true
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f != null:
		f.store_string(Time.get_datetime_string_from_system())
		f.close()
	return fell_back

static func on_clean_exit() -> void:
	if active() and FileAccess.file_exists(MARK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MARK))
