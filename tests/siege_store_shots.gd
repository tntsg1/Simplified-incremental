extends SceneTree
# Store screenshots of Core Siege: the same human-paced play as siege_demo.gd, a dense field, no
# first-time hints, and a frame saved every few frames while a string is typed and fired.
# Usage: --resolution 1920x1080 -s res://tests/siege_store_shots.gd -- out_prefix language form,form
const KEY_GAP := 9
var game: Control
var siege: Node2D
var out: String
var shot_n: int = 0

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = "%s_%02d_%s.png" % [out, shot_n, tag]
	shot_n += 1
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func play(k: int, kind: String) -> void:
	siege.key(int(siege.cards[k].code[0]))
	await frames(KEY_GAP)
	while siege.picked >= 0 and siege.code_at < siege.code.size():
		siege.key(int(siege.code[siege.code_at]))
		await frames(KEY_GAP - 1)
		await shot("%s_key%d" % [kind, siege.code_at])
	for i in range(10):
		await frames(5)
		await shot("%s_fire%d" % [kind, i])

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.apply_language(args[1], false)
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.start_siege()
	siege = game.siege
	game.protocol_ui.meta.siege_tips = ["bonus", "counter", "elite", "pick", "tier"]
	game.sim.siege_extra = 34
	var forms: Array = Array(args[2].split(","))
	siege.pool = siege.ORDER.duplicate()
	siege.queue = forms.duplicate()
	await frames(200)
	for kind in forms:
		while not (siege.can_type() and siege.picked < 0):
			await process_frame
		await frames(24)
		var k: int = 0
		for n in range(siege.cards.size()):
			if str(siege.cards[n].form) == kind:
				k = n
		await play(k, kind)
	quit(0)
