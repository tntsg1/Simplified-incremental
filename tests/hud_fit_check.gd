extends SceneTree
# Every language: on the title menu, the Settings page, chapter select, the battle HUD, the pause
# menu and its settings, each visible button's words fit inside it (measured in its own font at
# its own size), and the bar's speed / upgrade / pause buttons never overlap. Windowed run;
# saves and preferences stay off. Usage: -- [out_prefix]  (also saves a battle shot per language)
var game: Control
var checks := 0
var failures := 0
const LANGS: Array[String] = ["zh", "en", "ja", "ko", "zh_TW", "fr", "de", "es", "pt_BR", "ru", "ar"]

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("HUD_FIT_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func fits(where: String, lang: String, root_node: Node) -> void:
	for b in root_node.find_children("*", "Button", true, false):
		var button: Button = b
		if not button.is_visible_in_tree() or button.text.strip_edges() == "" or button.clip_text or button.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		if button.size.x < 4.0 or button.get_theme_color("font_color").a < .01:
			continue  # dock keycaps draw their own (fitted) words; the Button's own text is invisible
		var f: Font = button.get_theme_font("font")
		var px: int = button.get_theme_font_size("font_size")
		var need: float = f.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		check(need <= button.size.x - 6.0, "%s %s: \"%s\" needs %d px in a %d px button" % [lang, where, button.text, int(need), int(button.size.x)])

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	var keep: String = game.language
	for lang in LANGS:
		game.apply_language(lang)
		await frames(5)
		game.show_title()
		await frames(20)
		fits("title", lang, game.title_screen)
		game.title_screen.open_view("settings", false)
		await frames(20)
		fits("settings", lang, game.title_screen)
		game.title_screen.dismiss_view()
		await frames(10)
		game.start_game()
		if is_instance_valid(game.title_screen):
			game.title_screen.hide()
		game.menu = ""
		game.ui.show()
		game.close_modal()
		await frames(20)
		fits("battle", lang, game.ui)
		var bottom: Control = game.ui.get_node("Bottom")
		var row: Array = [game.speed_button, bottom.get_node("ShopButton"), bottom.get_node("PauseButton")]
		for i in range(row.size() - 1):
			check((row[i] as Control).get_rect().end.x <= (row[i + 1] as Control).position.x + .5, "%s battle: \"%s\" overlaps \"%s\"" % [lang, row[i].text, row[i + 1].text])
		if out != "":
			await frames(150)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%s.png" % [out, lang])
		game.open_pause(true)
		await frames(10)
		fits("pause", lang, game.modal)
		for b in game.modal.find_children("*", "Button", true, false):
			if str(b.text).contains(game.words("设置", "Settings")) or str(b.text).contains(TranslationServer.translate("设置")):
				b.pressed.emit()
				break
		await frames(10)
		if is_instance_valid(game.modal):
			fits("pause settings", lang, game.modal)
		game.close_modal()
		await frames(5)
	print("HUD_FIT checks=", checks, " failures=", failures)
	quit(failures)
