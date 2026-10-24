extends SceneTree
# Frames from the star chart: the intro, the settled chart, and a purchase from comet to ignition.
# Saves stay off (store disabled, blank meta). Never moves the OS pointer.
# Usage (run with --resolution 1600x900 --position 5000,5000): -- <out_dir> [language]
var game: Control
var out := ""

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		if game.get("pointer_frame") != null:
			game.pointer_frame.visible = false
		await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("CHART_SHOT ", name)

func chart() -> Control:
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			return child
	return null

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	if args.size() > 1:
		game.apply_language(args[1])
	var ui = game.protocol_ui
	ui.ensure_meta()
	ui.meta.apply({"afterglow": 46, "nodes": ["core", "f_dmg1", "f_crit", "e_cash", "p_reroll", "p_legend", "u_charge"], "doom_unlocked": 3, "victories": 2})
	game.show_title()
	await frames(60)
	game.open_star_chart()
	var c: Control = chart()
	# Drive the clock by hand so frames land at the same moments on any machine.
	c.set_process(false)
	for t in [0.25, 0.55, 0.9]:
		while c.intro < t:
			c._process(1.0 / 60.0)
		await frames(1)
		await shot("intro_%d" % int(t * 100))
	for i in range(200):
		c._process(1.0 / 60.0)
	await frames(1)
	await shot("settled")
	c.selected = "f_dmg2"
	for i in range(30):
		c._process(1.0 / 60.0)
	c.try_buy("f_dmg2")
	for pair in [[10, "comet"], [14, "ignite"], [8, "burst"], [30, "after"]]:
		for i in range(int(pair[0])):
			c._process(1.0 / 60.0)
		await frames(1)
		await shot(str(pair[1]))
	c.selected = "a_glow2"
	for i in range(40):
		c._process(1.0 / 60.0)
	c.try_buy("a_glow2")
	for i in range(12):
		c._process(1.0 / 60.0)
	await frames(1)
	await shot("deny")
	# Behaviour checks: the spend is immediate, the star ignites when the comet lands, keys move the lock.
	var fails: int = 0
	if not "f_dmg2" in ui.meta.nodes or ui.meta.afterglow != 30 or c.arriving.size() != 0:
		fails += 1
		print("CHART_FAIL purchase state ", ui.meta.afterglow, " ", c.arriving)
	if "a_glow2" in ui.meta.nodes:
		fails += 1
		print("CHART_FAIL bought a locked star")
	c.selected = "core"
	c.step(Vector2.UP)
	if c.selected != "a_glow1":
		fails += 1
		print("CHART_FAIL step up gave ", c.selected)
	c.step(Vector2.LEFT)
	if branch_of(c.selected) != "f":
		fails += 1
		print("CHART_FAIL step left gave ", c.selected)
	c.close()
	for i in range(30):
		c._process(1.0 / 60.0)
	await frames(2)
	if chart() != null:
		fails += 1
		print("CHART_FAIL chart did not close")
	print("CHART_CHECK failures ", fails)
	quit()

func branch_of(id: String) -> String:
	return id.substr(0, 1)
