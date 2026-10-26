extends SceneTree
# Glare probe: share of field pixels brighter than 0.8 luminance, averaged over 12 frames.
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	var stage: int = int(OS.get_cmdline_user_args()[0])
	sim.stage = stage
	sim.wave = 6
	sim.automation = true
	for i in range(stage + 1):
		sim.owned[i] = true
		sim.bodies[i] = (1 << sim.BODIES[i].size()) - 1
	sim.levels.damage = 10 + stage * 22
	sim.levels.reload = 10 + stage * 13
	sim.levels.area = stage * 5
	sim.levels.turrets = mini(48, 6 + stage * 5)
	sim.money = 1e30
	sim.start_wave()
	game.close_modal()
	var glare := 0.0
	var mean := 0.0
	for shot in range(12):
		for f in range(30):
			sim.health = 100.0
			await process_frame
		await RenderingServer.frame_post_draw
		var im: Image = root.get_texture().get_image()
		var hot := 0
		var total := 0
		var lum := 0.0
		for y in range(130, 780, 6):
			for x in range(0, 1600, 6):
				var c: Color = im.get_pixel(x, y)
				var l: float = c.r * .299 + c.g * .587 + c.b * .114
				lum += l
				total += 1
				if l > .8:
					hot += 1
		glare += float(hot) / total
		mean += lum / total
	print("GLARE stage=%d hot=%.2f%% mean=%.3f" % [stage, glare / 12.0 * 100.0, mean / 12.0])
	quit()
