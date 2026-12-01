extends SceneTree
# Stills of the title's core as Core Siege's door and the chapter select with its ruler and core mark.
# The pointer is never moved: the core's hover is held by hand. Saves stay off.
# Usage: -- out_prefix
var game: Control

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	var meta = game.protocol_ui.meta
	meta.reached = 4
	meta.siege_wave = 7
	game.show_title()
	await frames(90)
	var title = game.title_screen
	title.refresh()
	await frames(30)
	title.set_process(false)
	title.core_hover = 1.0
	title.queue_redraw()
	await frames(2)
	await shot(out + "_title_core.png")
	title.set_process(true)
	game.open_chapter_select()
	await frames(240)
	var select: Control = null
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd"):
			select = child
	select.go(2)
	await frames(90)
	await shot(out + "_select_ch3.png")
	select.go(select.CORE)
	await frames(90)
	await shot(out + "_select_core.png")
	print("SHOTS done")
	quit()
