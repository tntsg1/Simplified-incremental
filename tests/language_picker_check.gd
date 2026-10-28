extends SceneTree
# The language control opens a list of every language (each in its own script, the current one
# ticked); picking one switches to it and the settings page keeps its scroll position.
# Windowed run; saves and preferences stay off. Usage: -- [shot.png]
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("LANG_PICKER_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func settings_scroll() -> ScrollContainer:
	for sc in game.title_screen.find_children("*", "ScrollContainer", true, false):
		if (sc as Control).is_visible_in_tree():
			return sc
	return null

func run() -> void:
	var shot: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.apply_language("zh")
	game.show_title()
	await frames(20)
	game.title_screen.open_view("settings", false)
	await frames(20)
	var sc: ScrollContainer = settings_scroll()
	check(sc != null, "settings page scrolls")
	sc.scroll_vertical = 100000
	await frames(5)
	var depth: int = sc.scroll_vertical
	check(depth > 100, "settings page scrolled down (%d)" % depth)
	var tag: Button = game.title_screen.find_child("LanguageTag", true, false)
	check(tag != null, "language control on the settings page")
	tag.grab_focus()
	tag.pressed.emit()
	await frames(5)
	var popup: PopupMenu = game.find_child("LanguageMenu", true, false)
	check(popup != null and popup.visible, "pressing it opens the language list")
	if popup != null:
		check(popup.item_count == game.available_languages().size(), "every language listed (%d)" % popup.item_count)
		var ticked: Array = []
		for i in range(popup.item_count):
			if popup.get_item_text(i).ends_with("✓"): ticked.append(popup.get_item_text(i))
		check(ticked == ["简体中文   ✓"], "only the current language ticked: %s" % str(ticked))
		check(popup.size.x >= tag.size.x - 2, "the list is as wide as the control (%d vs %d)" % [popup.size.x, tag.size.x])
		check(game.language == "zh", "opening the list changes nothing")
		if shot != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shot)
		var en_index: int = game.available_languages().find("en")
		popup.id_pressed.emit(en_index)
		popup.hide()
	await frames(10)
	check(game.language == "en", "picking English switches to English (now %s)" % game.language)
	var again: ScrollContainer = settings_scroll()
	check(again != null, "still on the settings page after the switch")
	if again != null:
		check(absi(again.scroll_vertical - depth) <= 4, "scroll kept: %d -> %d" % [depth, again.scroll_vertical])
	game.apply_language("zh")
	print("LANG_PICKER checks=", checks, " failures=", failures)
	quit(failures)
