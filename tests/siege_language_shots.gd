extends SceneTree
# Core Siege in another language: the first hint with the two cards, the pick, and the chapter
# select on the core, to see the words are there and fit. Saves and preferences stay untouched.
# Usage: -- out_prefix language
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
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.apply_language(args[1], false)
	game.saved = {}
	game.protocol_ui.ensure_meta()
	var meta = game.protocol_ui.meta
	meta.reached = 4
	meta.siege_wave = 7
	meta.siege_tips = []
	game.show_title()
	await frames(60)
	game.open_chapter_select()
	await frames(200)
	var select: Control = null
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/chapter_select.gd"):
			select = child
	select.go(select.CORE)
	await frames(90)
	await shot("%s_%s_select.png" % [out, args[1]])
	select.enter_core()
	game.dev_god = true
	await frames(150)
	await shot("%s_%s_hint.png" % [out, args[1]])
	game.sim.wave = 3
	game.siege.open_pick()
	# The longest names on offer, to see they fit.
	game.siege.offer = [{"kind": "weapon", "form": "orbit"}, {"kind": "less", "form": "orbit"}, {"kind": "focus", "form": "phantom"}]
	await frames(40)
	await shot("%s_%s_pick.png" % [out, args[1]])
	print("SHOTS done")
	quit()
