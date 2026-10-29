extends SceneTree

func _initialize() -> void:
	var field = preload("res://scripts/battlefield.gd").new()
	var checks := 0
	for radius in [0.8, 12.0, 30.0, 75.0, 200.0]:
		var center := Vector2(230.0, 320.0)
		field.seg_points.clear()
		field.seg_colors.clear()
		field.arc_segments(center, radius, 0.0, TAU, Color.RED)
		var steps: int = clampi(int(radius * .35), 8, 40)
		if field.seg_points.size() != steps * 2 or field.seg_colors.size() != steps:
			push_error("Incorrect ring batch sizes")
			quit(1)
			return
		for i in range(steps):
			var a: Vector2 = center + Vector2.from_angle(i * TAU / steps) * radius
			var b: Vector2 = center + Vector2.from_angle((i + 1) * TAU / steps) * radius
			if field.seg_points[i * 2].distance_to(a) > .001 or field.seg_points[i * 2 + 1].distance_to(b) > .001 or field.seg_colors[i] != Color.RED:
				push_error("Ring segment mismatch")
				quit(1)
				return
			checks += 1
	field.free()
	print("RING_BATCH checks=", checks, " failures=0")
	quit()
