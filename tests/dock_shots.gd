extends SceneTree
# The battle action dock: tucked (cursor up in the field), swelling under the cursor with its
# card (overload ready, a skill cooling, the ultimate charging). The cursor is simulated
# (mouse_override), never moved. Saves stay off. Usage: -- <out_prefix>
const Protocol = preload("res://scripts/protocol.gd")
var game: Control

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func frames(n: int) -> void:
	for i in range(n):
		game.sim.health = 100.0
		game.sim.special_clock = 999.0
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	var sim = game.sim
	sim.stage = 6
	sim.wave = 3
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= 6
	sim.mode = "wave"
	sim.spawn_left = 100000
	game.close_modal()
	game.field.reset_growth()
	# Three build keystones open three skills.
	sim.roguelite = true
	if sim.roguelite:
		var want: Array = ["burn", "frost", "shock"]
		for id in Protocol.CARDS:
			var tag: String = str(Protocol.CARDS[id].t)
			if tag in want and bool(Protocol.CARDS[id].get("key", false)):
				sim.proto.held.append(id)
				want.erase(tag)
		sim.proto.cache.clear()
	sim.skill_cd["frost"] = 14.0
	sim.overload_charge = 1.0
	sim.ult_charge = .64
	game.layout()
	var dock = game.dock
	dock.mouse_override = Vector2(800, 330)
	await frames(150)
	await shot(out + "_a_tucked.png")
	var t: Dictionary = {}
	for tile in dock.tiles:
		if str(tile.id) == "overload":
			t = tile
	if not t.is_empty():
		dock.mouse_override = Rect2(t.rect).get_center()
	await frames(40)
	print("HOVER ", dock.hover_id, " card ", dock.card_a)
	await shot(out + "_b_overload.png")
	for tile in dock.tiles:
		if str(tile.id) == "frost":
			dock.mouse_override = Rect2(tile.rect).get_center() + Vector2(18, 0)
	await frames(40)
	await shot(out + "_c_skill.png")
	for tile in dock.tiles:
		if str(tile.id) == "ult":
			dock.mouse_override = Rect2(tile.rect).get_center()
	# A real hover too (an event pushed into the window, the system cursor stays put): the stock
	# button hover pour must not paint over the keycap.
	var motion := InputEventMouseMotion.new()
	motion.position = dock.mouse_override
	motion.global_position = dock.mouse_override
	root.push_input(motion)
	await frames(40)
	var fx_left: int = 0
	for child in game.ult_button.get_children():
		if child.get_class() == "BackBufferCopy" or child.has_method("pour_ease"):
			fx_left += 1
	print("ULT hovered=", game.ult_button.is_hovered(), " fx_layers=", fx_left)
	await shot(out + "_d_ult.png")
	var away := InputEventMouseMotion.new()
	away.position = Vector2(800, 300)
	away.global_position = away.position
	root.push_input(away)
	# Sweep the cursor along the bar: tilt, top-edge light, trail and rippling grid.
	for i in range(24):
		dock.mouse_override = Vector2(lerpf(1300, 900, i / 23.0), 845 + 10 * sin(i * .7))
		await frames(1)
	await shot(out + "_e_sweep.png")
	game.bar_fx.ripple(1000.0)
	await frames(12)
	await shot(out + "_f_wave.png")
	# Kills send charge sparks into the charging ultimate.
	dock.mouse_override = Vector2(800, 300)
	for i in range(36):
		dock.on_kill(Vector2(200 + (i * 137) % 600, 150 + (i * 59) % 300), 0, 1, false, "rock")
		await frames(1)
	await shot(out + "_g_sparks.png")
	print("BAR tilt=", game.bar_fx.tilt, " trail=", game.bar_fx.trail.size(), " sparks=", dock.sparks.size())
	print("DOCK tiles=", dock.tiles.size(), " open=", dock.open)
	quit()
