extends SceneTree
# Close-ups of single effects placed by hand: the Jupiter gravity well (chapter 4) and the
# Sun's coronal flare landing (chapter 3). The battle is frozen around them. Saves stay off.
# Usage: -- <out_prefix>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func crop(path: String, center: Vector2, half: Vector2) -> void:
	await RenderingServer.frame_post_draw
	var im: Image = root.get_texture().get_image()
	var c: Vector2 = game.field.get_global_transform() * center
	var r := Rect2i(Vector2i(c - half), Vector2i(half * 2.0))
	im.get_region(r).save_png(path)

func setup(stage: int) -> void:
	var sim = game.sim
	sim.stage = stage
	sim.wave = 6
	sim.automation = false
	for i in range(stage + 1):
		sim.owned[i] = false
	sim.levels.turrets = 0
	sim.start_wave()
	game.close_modal()

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	setup(3)
	for i in range(90):
		sim.health = 100.0
		await process_frame
	var at := Vector2(620, 260)
	sim.wells.clear()
	sim.wells.append({"kind": "gravity", "pos": at, "age": 0.0, "dur": 99.0, "radius": 115.0, "tick": 0.0, "step": 99.0, "damage": 0.0, "coverage": 1, "weapon": 3, "stage": 3, "slot": 0})
	for i in range(40):
		sim.health = 100.0
		sim.wells[0].age = minf(float(sim.wells[0].age), .6)
		await process_frame
	await crop(out + "_well.png", at, Vector2(170, 150))
	sim.wells.clear()
	setup(2)
	for i in range(30):
		await process_frame
	var spot := Vector2(640, 250)
	for pair in [[.7, "a"], [.95, "b"], [1.4, "c"]]:
		sim.arsenal.clear()
		sim.arsenal.append({"kind": "flare", "w": 2, "slot": 0, "cap": 1, "amount": 0.0, "crit": false, "from": Vector2(500, 325), "tid": -1, "to": spot, "seed": 7, "hits": {}, "ctrl": Vector2(560, 120), "dur": 2.3, "fly": .62, "pos": spot, "tick": 99.0, "landed": true, "age": float(pair[0])})
		sim.paused = true
		for i in range(3):
			await process_frame
		await crop(out + "_flare_" + str(pair[1]) + ".png", spot, Vector2(150, 130))
	quit()
