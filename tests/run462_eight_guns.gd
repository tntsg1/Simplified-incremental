extends SceneTree
# TODO 462 (art): all eight expedition guns side by side — the four rooftop/classic ones as the
# field draws them (battlefield draw_form) and the four chapter guns (run_gun_art.gd) — at the city
# size and the space size, on the city's dusk and on space black. Windowed (--position 5000,5000);
# the save is never touched. Args: <out dir> <file name>
const D = preload("res://scripts/run/run_data.gd")
const GunArt = preload("res://scripts/run/run_gun_art.gd")
const OLD := {0: Vector2i(0, 1), 4: Vector2i(0, 0), 1: Vector2i(0, 2), 3: Vector2i(3, 0)}

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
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
	var mult: float = float(field.body_scale_mult)
	var c := Control.new()
	c.size = Vector2(1600, 900)
	var pad := Node2D.new()
	c.add_child(pad)
	var font: Font = ThemeDB.fallback_font
	pad.draw.connect(func():
		pad.draw_rect(Rect2(0, 0, 1600, 450), Color(.09, .075, .11))
		pad.draw_rect(Rect2(0, 450, 1600, 450), Color(.03, .03, .035))
		var order: Array = [0, 4, 1, 3, 2, 5, 6, 9]
		for row in 2:
			var reach: float = (28.5 if row == 0 else float(field.body_visual_radius(0, 0, 1))) * mult
			for i in order.size():
				var g: int = order[i]
				var at := Vector2(110 + i * 190, 210 + row * 450)
				if OLD.has(g):
					var lk: Vector2i = OLD[g]
					var spec: Dictionary = field.sim.BODIES[lk.x][lk.y]
					var radius: float = (float(spec.size) + 7.0) * 1.5
					field.pen = pad.get_canvas_item()
					field.draw_form(str(spec.form), at, radius, 0.0, lk.y, false, Vector2.UP, 1.0, reach / radius, 2, "%d:%d" % [lk.x, lk.y])
					field.pen = RID()
				else:
					GunArt.draw(pad, g, at, reach, -PI * .5)
				pad.draw_string(font, at + Vector2(-80, 90), D.weapon_name(g), HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(.9, .9, .88))
			pad.draw_string(font, Vector2(30, 40 + row * 450), "城市尺寸" if row == 0 else "太空尺寸", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, .79, .3)))
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	layer.add_child(c)
	pad.queue_redraw()
	await wait(.8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0] + "/" + a[1])
	print("SHOT ", a[1])
	quit()
