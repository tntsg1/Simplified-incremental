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
	await frames(30)
	var popup: Control = game.find_child("LanguageMenu", true, false)
	check(popup != null and popup.is_visible_in_tree(), "pressing it opens the language list")
	if popup != null:
		check(popup.get_window() == game.get_window(), "the list is drawn in the game window, under the cockpit glass")
		var layer_of := func(n: Node) -> Node:
			while n != null and not n is CanvasLayer: n = n.get_parent()
			return n
		check(layer_of.call(popup) == layer_of.call(tag), "the list shares the page's layer")
		var items: Array = popup.find_children("Choice*", "Button", true, false)
		check(items.size() == game.available_languages().size(), "every language listed (%d)" % items.size())
		var ticked: Array = []
		for b in items:
			if (b as Button).text.ends_with("✓"): ticked.append((b as Button).text)
		check(ticked == ["简体中文   ✓"], "only the current language ticked: %s" % str(ticked))
		var panel: Control = popup.get_child(0)
		check(panel.size.x >= tag.size.x - 2, "the list is as wide as the control (%d vs %d)" % [panel.size.x, tag.size.x])
		check((items[0] as Button).has_meta("fx"), "the choices are the game's own buttons (hover motion)")
		check(game.language == "zh", "opening the list changes nothing")
		if shot != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shot)
		var en_index: int = game.available_languages().find("en")
		(items[en_index] as Button).pressed.emit()
	await frames(30)
	check(game.language == "en", "picking English switches to English (now %s)" % game.language)
	var again: ScrollContainer = settings_scroll()
	check(again != null, "still on the settings page after the switch")
	if again != null:
		check(absi(again.scroll_vertical - depth) <= 4, "scroll kept: %d -> %d" % [depth, again.scroll_vertical])
	# The pause menu's language control drops the same list.
	game.apply_language("zh")
	game.title_screen.dismiss_view()
	await frames(10)
	game.start_game()
	if is_instance_valid(game.title_screen): game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	game.close_modal()
	await frames(10)
	game.open_pause(true)  # Defense Settings, where the pause menu keeps its language control
	await frames(10)
	if is_instance_valid(game.language_button) and game.language_button.is_visible_in_tree():
		game.language_button.grab_focus()
		game.language_button.pressed.emit()
		await frames(30)
		var pause_list: Control = game.find_child("LanguageMenu", true, false)
		check(pause_list != null and pause_list.is_visible_in_tree(), "the pause menu opens the same list")
		if pause_list != null:
			var jp: Button = pause_list.find_child("Choice%d" % game.available_languages().find("ja"), true, false)
			jp.pressed.emit()
			await frames(30)
			check(game.language == "ja", "picking 日本語 in the pause menu switches (now %s)" % game.language)
	else:
		check(false, "pause menu has a language control")
	game.apply_language("zh")
	print("LANG_PICKER checks=", checks, " failures=", failures)
	quit(failures)
