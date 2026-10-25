extends SceneTree
# Chapter select: opens from the title, browses the zoom axis, and captures each scale
# plus mid-flight frames. Usage: -- <out_dir>
var game: Control

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	await wait(.5)
	game.open_chapter_select()
	await process_frame
	var cs: Control = null
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd"):
			cs = child
	print("OPENED ", cs != null)
	cs.campaign_stage = 3
	cs.campaign_wave = 6
	cs.furthest = 6
	for i in range(10):
		cs.target = i
		cs.view = float(i)
		cs.velocity = 0.0
		await wait(.9 if i == 0 else .35)
		await shot("%s/scale_%d.png" % [out, i])
	for mid in [0.5, 2.5, 5.5, 7.5]:
		cs.target = int(mid + .5)
		cs.view = mid
		cs.velocity = 0.0
		await process_frame
		cs.view = mid
		await shot("%s/mid_%s.png" % [out, str(mid)])
	print("CHAPTER_SELECT done")
	quit()
