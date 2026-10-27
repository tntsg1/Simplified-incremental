extends SceneTree
# Leaving the star chart glides: the chart recedes and fades while the title eases back in
# underneath, overlapping, with no frame that jumps. Records both frame by frame and saves a
# mid-transition shot. Saves stay off; the system cursor is never moved. Usage: -- <out.png>
var game: Control
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("EXIT_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func chart() -> Control:
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			return child
	return null

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.show_title()
	for i in range(40):
		await process_frame
	game.open_star_chart()
	for i in range(120):
		await process_frame
	var c: Control = chart()
	c.close()
	var title: Control = game.title_screen
	var t0: int = Time.get_ticks_usec()
	var rows: Array = []
	var shot_done: bool = false
	for i in range(70):
		await process_frame
		var t: float = (Time.get_ticks_usec() - t0) / 1e6
		var ca: float = c.modulate.a if is_instance_valid(c) and c.is_inside_tree() else 0.0
		rows.append([t, ca, title.modulate.a if title.visible else 0.0, title.scale.x])
		if not shot_done and t > .27 and out != "":
			shot_done = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out)
	var jump: float = 0.0
	var jump_at: String = ""
	var overlap: bool = false
	for i in range(1, rows.size()):
		var dt: float = maxf(.001, rows[i][0] - rows[i - 1][0])
		# Per 1/60 s, how far either layer's opacity moved.
		var step: float = maxf(absf(rows[i][1] - rows[i - 1][1]), absf(rows[i][2] - rows[i - 1][2])) / (dt * 60.0)
		if step > jump:
			jump = step
			jump_at = "%s -> %s" % [str(rows[i - 1]), str(rows[i])]
		if rows[i][1] > .25 and rows[i][2] > .25:
			overlap = true
	var line: PackedStringArray = []
	for i in range(0, rows.size(), 6):
		line.append("%.2fs chart %.2f title %.2f@%.2f" % rows[i])
	print("EXIT ", " | ".join(line))
	check(jump < .1, "no frame jumps (largest change %.3f per 1/60 s at %s)" % [jump, jump_at])
	check(overlap, "the chart and the title overlap while it pulls away")
	check(float(rows[rows.size() - 1][2]) > .97 and absf(float(rows[rows.size() - 1][3]) - 1.0) < .01, "the title ends settled")
	print("EXIT checks=", checks, " failures=", failures)
	quit(failures)
