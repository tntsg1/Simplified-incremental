extends SceneTree
# Celestial codex (TODO 352): every chapter's converted bodies at 0, 1, 2 and 3 stars, cropped
# one by one, plus a manifest for tools/body_codex_sheet.py to lay out.
# Saves off, the real mouse untouched. Run windowed off-screen:
#   --path . --position 5000,5000 -s res://tests/body_codex_shots.gd -- <out dir> [stage,stage,...]
var game: Control
const HALF := 95  # crop half-size, screen px

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func spread(sim, stage: int) -> void:
	# Orbits turn with game time: pick the moment the chapter's bodies stand furthest apart.
	var best_t: float = sim.elapsed
	var best: float = -1.0
	for i in range(240):
		sim.elapsed = i * 7.0
		var near: float = INF
		for a in range(sim.BODIES[stage].size()):
			for b in range(a + 1, sim.BODIES[stage].size()):
				near = minf(near, sim.body_position(stage, a).distance_to(sim.body_position(stage, b)))
		if near > best:
			best = near
			best_t = sim.elapsed
	sim.elapsed = best_t

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	root.add_child(game)
	await frames(3)
	var manifest: Array = []
	var only: Array = []
	if OS.get_cmdline_user_args().size() > 1:
		for part in OS.get_cmdline_user_args()[1].split(","):
			only.append(int(part))
	for stage in range(10):
		if not only.is_empty() and not stage in only:
			continue
		game.start_challenge(stage)
		await frames(10)
		var sim = game.sim
		sim.money = 1e300
		for k in range(sim.BODIES[stage].size()):
			if not sim.body_converted_at(stage, k):
				sim.bodies[stage] |= 1 << k
				sim.body_converted.emit(stage, k)
		for n in range(4):
			for k in range(sim.BODIES[stage].size()):
				sim.body_stars["%d:%d" % [stage, k]] = n
			sim.clear_battle()
			sim.paused = false
			await frames(n * 0 + 150 if n == 0 else 20)  # the build animation, once
			sim.clear_battle()
			if n == 0:
				spread(sim, stage)
			sim.paused = true
			game.ui.hide()
			# Only the bodies: no scene, no guns, no numbers, so each gun reads on its own.
			game.field.skip = PackedStringArray(["scene", "weapons", "money", "combo", "banner", "numbers"])
			await frames(4)
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			for k in range(sim.BODIES[stage].size()):
				var at: Vector2 = game.cockpit.glass_unmap(game.field.get_global_transform_with_canvas() * sim.body_position(stage, k))
				# Small bodies (the rooftops) get a closer crop, so their parts read at sheet size.
				var screen_r: float = (float(sim.BODIES[stage][k].size) + 7.0) * 1.5 * game.field.get_global_transform_with_canvas().get_scale().x
				var half: int = 48 if stage == 0 else int(clampf(screen_r * 3.4, 46.0, float(HALF)))  # the rooftops are tiny
				var r := Rect2i(Vector2i(at) - Vector2i(half, half), Vector2i(half * 2, half * 2))
				var canvas := Image.create(half * 2, half * 2, false, img.get_format())
				canvas.fill(Color(0, 0, 0))
				var src := r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
				if src.size.x > 0 and src.size.y > 0:
					canvas.blit_rect(img, src, src.position - r.position)
				var file := "s%d_k%d_star%d.png" % [stage, k, n]
				canvas.save_png(out + "/" + file)
				if n == 0:
					var spec: Dictionary = sim.BODIES[stage][k]
					manifest.append({"stage": stage, "slot": k, "name": str(spec.name), "weapon": str(spec.weapon), "attack": str(spec.get("attack", "shell")), "chapter": TranslationServer.translate(sim.stage_data().title)})
			game.ui.show()
			game.field.skip = PackedStringArray()
		print("CODEX chapter ", stage + 1, " bodies ", sim.BODIES[stage].size())
	var f := FileAccess.open(out + "/manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()
	print("CODEX done ", manifest.size())
	quit()
