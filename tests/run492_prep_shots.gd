extends SceneTree
# TODO 492: the 出征准备 page with the flagships in 3D — shots (at rest, a card hovered, one locked) and the
# frame rate there (while the ships bake, then settled, then moving the live view from card to card).
# Windowed (--position 5000,5000); the save and the profile live in memory; no pointer moves. Args: <out dir>
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const Fleet3D = preload("res://scripts/run/run_fleet_3d.gd")
var out: String = ""
var fails: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RUN492 ", "ok " if ok else "FAIL ", what)

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func measure(label: String, seconds: float, each: Callable = Callable()) -> void:
	# frames over the span: the mean rate, the slowest frame
	var n: int = 0
	var worst: float = 0.0
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	while Time.get_ticks_usec() - t0 < int(seconds * 1e6):
		await process_frame
		var now: int = Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		n += 1
		if each.is_valid():
			each.call(n)
	var fps: float = n / ((last - t0) / 1e6)
	print("FPS %s: %.1f fps, slowest frame %.1f ms (%d frames)" % [label, fps, worst, n])
	if label != "baking":
		check(fps >= 57.0, "%s holds 60 fps (%.1f)" % [label, fps])

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	RunSave.use_memory()
	RunProfile.use_memory({"fleets": ["standard", "slim", "market", "celestial"], "last": {"fleet": "slim", "rung": 0}})
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	for i in 40:
		await process_frame
	main.show_title()
	for i in 20:
		await process_frame
	main.open_expedition()
	var game = main.expedition.get_child(0)
	await measure("baking", 1.2)
	check(game.phase == "prep", "four fleets open: the 出征准备 page (%s)" % game.phase)
	var deck = game.layers["prep"].find_children("*", "Node", true, false).filter(func(n): return n.has_method("draw_card"))
	check(deck.size() == 1, "the page runs one deck of 3D ships")
	await measure("settled", 3.0)
	for id in ["standard", "slim", "market", "celestial", "snowball"]:
		check(Fleet3D.frames.get(id, []).size() == Fleet3D.N, "%s baked into %d frames" % [id, Fleet3D.N])
	await shot("a_prep_slim_picked")
	var d = deck[0]
	var ids := ["standard", "market", "celestial", "slim"]
	await measure("hover moving", 4.0, func(n):
		if n % 50 == 0:
			d.hover_test = ids[(n / 50) % ids.size()])
	d.hover_test = "celestial"
	for i in 60:
		await process_frame
	await shot("b_celestial_hovered")
	d.hover_test = ""
	game.prep_fleet = "market"
	game.set_phase("prep")
	for i in 70:
		await process_frame
	await shot("c_market_picked")
	game.prep_fleet = "standard"
	game.set_phase("prep")
	for i in 70:
		await process_frame
	await shot("d_standard_picked")
	print("RUN492 done, %d failures" % fails)
	quit(1 if fails > 0 else 0)
