extends SceneTree
# Star-up storyboard (TODO 370): one current-chapter gun raised to 1, 2 and 3 stars, frames held
# at fixed moments of the animation and cropped round the gun. Args: <out dir> <stage> <slot>
const TIMES: Array[float] = [0.12, 0.32, 0.5, 0.6, 0.75, 1.05]
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var stage: int = int(args[1])
	var slot: int = int(args[2])
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(stage)
	var sim = game.sim
	sim.automation = false
	sim.bodies[stage] |= 1 << slot
	sim.clear_battle()
	sim.paused = true
	for i in 240: await process_frame
	var field = game.field
	var key: int = stage * 16 + slot
	var centre: Vector2 = field.get_global_transform_with_canvas() * sim.body_position(stage, slot)
	var scale: float = float(root.get_texture().get_image().get_width()) / float(root.get_visible_rect().size.x)
	for star in [1, 2, 3]:
		sim.body_stars["%d:%d" % [stage, slot]] = star
		field.on_body_starred(stage, slot, star)
		for t in (TIMES + ([1.6] if star == 3 else [])):
			field.star_ups[key].t = t
			await process_frame
			field.star_ups[key].t = t
			field.queue_redraw()
			field.glow.queue_redraw()
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			var c: Vector2 = centre * scale
			var half: int = int(110 * scale)
			var w: int = half * 2 + int(200 * scale)
			var crop: Image = img.get_region(Rect2i(int(c.x) - half, int(c.y) - half, w, half * 2))
			crop.save_png("%s/s%d_t%03d.png" % [out, star, int(t * 100)])
		field.star_ups.erase(key)
	print("SHOTS done centre=", centre)
	quit()
