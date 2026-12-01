extends SceneTree
# Firing clips for the celestial codex (TODO 362): every body at 0-3 stars fires on a small knot of
# sturdy threats set just in front of it, alone (no other guns), recorded as cropped frames that
# tools/body_codex_anim.py turns into animated WebP. Saves off; the real mouse is never touched.
#   --path . --position 5000,5000 -s res://tests/body_anim_shots.gd -- <out dir> [stage,stage,...]
var game: Control
const SECONDS := 2.4
const EVERY := 5     # keep one frame in five (12 fps)
const CROP := 380    # crop size on screen
const OUT_SIZE := 240

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var only: Array = []
	if args.size() > 1:
		for part in args[1].split(","):
			only.append(int(part))
	var bodies_only: Array = []  # optional "stage:slot,..." to record just those bodies
	if args.size() > 2:
		bodies_only = Array(args[2].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.wave_reports = false
	root.add_child(game)
	await frames(3)
	var sim = game.sim
	for stage in range(10):
		if not only.is_empty() and not stage in only:
			continue
		game.start_challenge(stage)
		await frames(100)  # past the chapter's opening flash
		for k in range(sim.BODIES[stage].size()):
			if not bodies_only.is_empty() and not ("%d:%d" % [stage, k]) in bodies_only:
				continue
			for n in range(4):
				await clip(stage, k, n, out)
		print("ANIM chapter ", stage + 1, " done")
	print("ANIM done")
	quit()

func clip(stage: int, k: int, n: int, out: String) -> void:
	var sim = game.sim
	# This body alone: no other bodies, no turrets, no automated main guns.
	for s in range(sim.bodies.size()):
		sim.bodies[s] = 0
	sim.bodies[stage] = 1 << k
	sim.body_stars.clear()
	sim.body_stars["%d:%d" % [stage, k]] = n
	sim.levels.turrets = 0
	sim.automation = false
	sim.manual_held = false
	sim.clear_battle()
	sim.star_echoes.clear()
	sim.spawn_left = 0
	sim.mode = "wave"
	sim.paused = false
	sim.money = 1e300
	# A knot of sturdy threats a little in front of the body, toward the middle of the field.
	var at: Vector2 = sim.body_position(stage, k)
	var mid := Vector2(500, 325)
	var dir: Vector2 = (mid - at).normalized() if at.distance_to(mid) > 20.0 else Vector2.RIGHT
	var spot: Vector2 = at + dir * 160.0
	var tough: float = sim.body_shot_damage() * 400.0
	for i in range(6):
		sim.spawn_enemy(1)
		var e: Dictionary = sim.enemies.back()
		var off: Vector2 = Vector2.from_angle(i * 2.399) * (34.0 + i * 12.0)
		e.start = spot + off - dir * 6.0
		e.end = spot + off + dir * 6.0
		e.pos = e.start
		e.age = 0.0
		e.lifetime = 999.0
		e.members = 1
		e.unit_hp = tough
		e.hp = tough
	game.ui.hide()
	game.field.skip = PackedStringArray(["money", "combo", "banner", "numbers"])
	await frames(2)
	sim.in_step = true
	sim.fire_body_once(stage, k, sim.enemies[0])
	sim.in_step = false
	var dir_out: String = "%s/s%d_k%d_n%d" % [out, stage, k, n]
	DirAccess.make_dir_recursive_absolute(dir_out)
	var total: int = int(SECONDS * 60.0)
	var saved: int = 0
	for f in range(total):
		await process_frame
		if f % EVERY != 0:
			continue
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		var screen_at: Vector2 = game.cockpit.glass_unmap(game.field.get_global_transform_with_canvas() * at.lerp(spot, .45))
		var r := Rect2i(Vector2i(screen_at) - Vector2i(CROP / 2, CROP / 2), Vector2i(CROP, CROP))
		var canvas := Image.create(CROP, CROP, false, img.get_format())
		canvas.fill(Color(0, 0, 0))
		var src := r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if src.size.x > 0 and src.size.y > 0:
			canvas.blit_rect(img, src, src.position - r.position)
		canvas.resize(OUT_SIZE, OUT_SIZE, Image.INTERPOLATE_BILINEAR)
		canvas.save_png("%s/%03d.png" % [dir_out, saved])
		saved += 1
	game.field.skip = PackedStringArray()
	game.ui.show()
