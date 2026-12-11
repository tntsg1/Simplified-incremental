extends SceneTree
# TODO 525: the expedition's key screens in one language, for checking text fit by eye:
# - prep;
# - star chart with the stake table;
# - supply depot, with a card hovered;
# - fight HUD;
# - cashout;
# - codex;
# - feedback page.
# Also lists every Label / Button text on each screen that still holds Chinese ("LEFT" lines; Simplified
# Chinese only for zh_TW, where a character OpenCC would change counts, so zh_TW lists Chinese for review).
# The language is written to the preferences before the game starts, as a player's choice would be.
# Windowed (--position 5000,5000), 1920x1080; run it with a temporary APPDATA: no real save is touched.
# Args: <out dir> <language>
var out: String = ""
var lang: String = "en"
var game = null
var main = null
var left: int = 0
const CJK := "[\\x{4e00}-\\x{9fff}]"

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out + "/" + lang + "_" + name_key + ".png")
	print("SHOT ", lang, "_", name_key)
	scan(root, name_key)

func scan(n: Node, where: String) -> void:
	# Text set on Controls (the drawn text is checked through the catalogue by tools/check_run_i18n.py).
	var re := RegEx.new()
	re.compile(CJK)
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	var text: String = ""
	if n is Label:
		text = (n as Label).text
	elif n is Button:
		text = (n as Button).text
	elif n is RichTextLabel:
		text = (n as RichTextLabel).get_parsed_text()
	elif n is LineEdit:
		text = ""   # the player's own words
	if text != "" and re.search(text) != null and lang not in ["ja", "zh_TW"] and not text.contains("中文") and not text.contains("繁體"):
		left += 1
		print("LEFT ", lang, " ", where, " ", n.get_path(), " | ", text.replace("\n", " / ").substr(0, 90))
	for c in n.get_children():
		scan(c, where)

func point(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	root.push_input(ev)
	load("res://scripts/run/run_card.gd").test_mouse = at
	if game != null and is_instance_valid(game.pointer_frame):
		game.pointer_frame.test_point = at

func find_script(n: Node, tail: String):
	if n.get_script() != null and str(n.get_script().resource_path).ends_with(tail):
		return n
	for c in n.get_children():
		var f = find_script(c, tail)
		if f != null:
			return f
	return null

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	lang = args[1] if args.size() > 1 else "en"
	DirAccess.make_dir_recursive_absolute(out)
	var prefs := ConfigFile.new()
	prefs.load("user://skyguard_preferences.cfg")
	prefs.set_value("ui", "language", lang)
	prefs.save("user://skyguard_preferences.cfg")
	load("res://scripts/run/run_save.gd").use_memory()
	load("res://scripts/run/run_profile.gd").use_memory({"fleets": ["standard", "slim", "market", "celestial"], "last": {"fleet": "slim", "rung": 0}})
	main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	print("LANGUAGE ", TranslationServer.get_locale())
	main.show_title()
	await wait(.6)
	await shot("00_title")
	main.open_expedition()
	await wait(1.5)
	game = main.expedition.get_child(0)
	if game.phase == "prep":
		await wait(2.5)
		await shot("01_prep")
	game.seed_value = 11
	game.new_run()
	var r = game.run
	r.weapons = [{"idx": 0, "level": 3}, {"idx": 1, "level": 1}]
	r.modules = ["chain", "focus", "warhead"]
	r.money = 23
	game.sim.sync_loadout()
	game.set_phase("map")
	await wait(2.5)
	await shot("02_chart_stakes")
	# The supply depot, with the first offer hovered.
	r.last_pay = {"base": 4, "clean": 1, "interest": 3, "kind": "big", "zone": 2, "crashed": false, "tag": "cash"}
	r.roll_shop()
	point(Vector2(1500, 880))
	game.set_phase("shop")
	await wait(3.2)
	await shot("03_shop")
	var shop = find_script(game, "run_shop.gd")
	if shop != null:
		for c in shop.panel.get_children():
			if c.get_script() != null and str(c.get_script().resource_path).ends_with("run_card.gd"):
				var at: Vector2 = c.get_global_rect().get_center() + Vector2(20, 30)
				for i in 10:
					point(at + Vector2(i, 0))
					await process_frame
				await wait(.6)
				await shot("04_shop_card")
				break
	point(Vector2(1500, 880))
	game.leave_shop()
	await wait(1.0)
	# A fight: take the first place on the chart.
	game.set_phase("map")
	await wait(1.5)
	var until: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		if is_instance_valid(game.chart) and game.run.chosen < 0:
			game.chart.choose_slot(0)
		await wait(.2)
	await wait(3.0)
	await shot("05_fight")
	# The cashout after a won fight.
	r.fight_won(true, false, 30)
	game.set_phase("cashout")
	await wait(4.8)
	await shot("06_cashout")
	# The codex.
	game.set_phase("codex")
	await wait(1.2)
	await shot("07_codex")
	# The feedback page over the expedition.
	var hub = root.get_node_or_null("FeedbackHub")
	if hub != null:
		hub.open(true)
		await wait(.8)
		await shot("08_feedback")
		if is_instance_valid(hub.panel):
			hub.panel.queue_free()
	print("LANG_SHOTS_RESULT lang=%s left=%d" % [lang, left])
	quit(0)
