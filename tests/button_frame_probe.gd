extends SceneTree
# Does the arrow split into a frame on every button? On each screen, hovers every visible,
# enabled Button and reports which ones framed, which have no frame effect at all (no "fx"),
# and which have it but did not frame. Real mouse untouched (test_cursor / test_point).
# Run windowed off-screen: --path . --position 5000,5000 -s res://tests/button_frame_probe.gd
var game: Control

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func aim(at: Vector2) -> void:
	game.test_cursor = at
	game.pointer_frame.test_point = at
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)

func collect(n: Node, out: Array) -> void:
	if n is BaseButton and n.is_visible_in_tree() and not n.disabled:
		out.append(n)
	for c in n.get_children():
		collect(c, out)

func label_of(b: BaseButton) -> String:
	var t: String = b.text if b is Button else ""
	return (t if t != "" else str(b.name)).replace("\n", " ").left(14)

func survey(screen: String) -> void:
	await frames(40)
	var list: Array = []
	collect(game, list)
	var framed: Array = []
	var no_fx: Array = []
	var failed: Array = []
	for b in list:
		var r: Rect2 = game.cockpit.bent_rect(b.get_global_rect())
		if r.size.x < 4 or not Rect2(Vector2.ZERO, Vector2(1600, 900)).has_point(r.get_center()):
			continue
		aim(r.get_center())
		await frames(14)
		var top = root.gui_get_hovered_control()
		var mine: bool = top == b or (top != null and b.is_ancestor_of(top))
		if not mine:
			continue  # covered by something else here (another panel on top)
		if game.pointer_frame.button_mix > .9:
			framed.append(label_of(b))
		elif not b.has_meta("fx"):
			no_fx.append(label_of(b) + ":" + b.get_class())
		else:
			failed.append(label_of(b))
	print("SURVEY ", screen, " framed=", framed.size(), " no_fx=", no_fx, " fx_but_no_frame=", failed)

func shot(path: String, at: Vector2, half: Vector2) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var r := Rect2i(Vector2i(at - half), Vector2i(half * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png(OUT + path)

const OUT := "user://frame_"

func shot_named(text: String, name: String) -> void:
	var list: Array = []
	collect(game, list)
	for b in list:
		if b is Button and b.text.begins_with(text):
			var r: Rect2 = game.cockpit.bent_rect(b.get_global_rect())
			aim(r.get_center() + Vector2(10, 2))
			await frames(30)
			await shot(name + ".png", r.get_center(), r.size * .5 + Vector2(40, 30))
			return

func shot_key() -> void:
	var b: Button = game.ult_button
	var r: Rect2 = game.cockpit.bent_rect(b.get_global_rect())
	aim(r.get_center() + Vector2(6, 2))
	await frames(30)
	await shot("dock_key.png", r.get_center(), r.size * .5 + Vector2(60, 40))

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(2)
	game.show_title()
	await survey("title")
	game.start_challenge(2)
	game.sim.automation = false
	game.sim.ult_unlimited = true  # the ultimate key is enabled (a dock key without the stock pour)
	await frames(30)
	await survey("battle_hud")
	await shot_key()
	game.sim.paused = true
	game.open_pause()
	await survey("pause")
	game.close_modal()
	game.open_shop()
	await survey("circuit")
	game.close_modal()
	game.open_star_chart()
	await survey("star_chart")
	game.close_modal()
	game.open_chapter_select()
	await survey("chapter_select")
	await shot_named("开始战役", "nameplate")
	quit()
