extends SceneTree
# TODO 462 (art): candidate classic shapes for the chapter guns, side by side at play size, on the
# city dusk and in space. Windowed (--position 5000,5000); the save is never touched. Args: <out>
var looks := [[8, 2], [5, 0], [5, 1], [7, 4], [0, 0], [0, 1], [0, 2], [5, 4]]

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.6)
	main.open_expedition()
	await wait(.5)
	var game = main.expedition.get_child(0)
	var field = game.field
	var c := Control.new()
	c.size = Vector2(1600, 900)
	var bg := ColorRect.new()
	bg.color = Color(.04, .04, .05)
	bg.size = c.size
	c.add_child(bg)
	var pad := Node2D.new()
	c.add_child(pad)
	pad.draw.connect(func():
		var f = field
		for i in looks.size():
			var lk: Array = looks[i]
			var spec: Dictionary = f.sim.BODIES[lk[0]][lk[1]]
			var at := Vector2(110 + (i % 8) * 190, 150 + int(i / 8) * 260)
			var radius: float = (float(spec.size) + 7.0) * 1.5
			f.pen = pad.get_canvas_item()
			f.draw_form(str(spec.form), at, radius, 0.0, lk[1], false, Vector2.UP, 1.0, 28.5 / radius, 2, "%d:%d" % [lk[0], lk[1]])
			f.draw_form(str(spec.form), at + Vector2(0, 260), radius, 0.0, lk[1], true, Vector2.UP, 1.0, 28.5 / radius, 2, "%d:%d" % [lk[0], lk[1]])
			f.draw_form(str(spec.form), at + Vector2(0, 520), radius, 0.0, lk[1], false, Vector2.UP, 1.0, 12.8 / radius, 2, "%d:%d" % [lk[0], lk[1]])
			f.pen = RID()
			pad.draw_string(ThemeDB.fallback_font, at + Vector2(-60, 80), "%d,%d %s" % [lk[0], lk[1], spec.form], HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color.WHITE))
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	layer.add_child(c)
	pad.queue_redraw()
	await wait(.8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/form_gallery.png")
	print("SHOT gallery")
	quit()
