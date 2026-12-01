extends SceneTree
# Stills of the attack codex: each entry at its telling moments as it plays out. Saves stay off.
# Usage: -- out_prefix [id ...]
var game: Control
var duel: Control
var out: String = ""

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name_part: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "_" + name_part + ".png")
	print("SHOT ", name_part)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_duel()
	await frames(10)
	duel = game.duel
	duel.open_codex()
	# The frames, counted from letting it go, at which each entry is caught.
	var moments := {"strafe": [55, 75], "carpet": [80, 100], "cluster": [70, 95], "heavy": [70, 112, 150], "rockets": [70, 90], "napalm": [110], "precision": [118, 126, 150], "gatling": [80, 110], "walking": [100, 130], "laser": [40, 110], "railgun": [150, 212, 240], "emp": [86, 110], "turret": [100], "mortar": [130, 160], "drones": [70], "arc": [130], "jam": [20], "blackout": [30], "intercept": [75], "flak": [85]}
	var only: Array = Array(args.slice(1))
	for i in range(duel.CODEX.size()):
		var id: String = duel.CODEX[i]
		if not only.is_empty() and not only.has(id):
			continue
		duel.codex_show(i)
		var gone: int = 0
		for at in moments[id]:
			await frames(int(at) - gone)
			gone = int(at)
			await shot("%02d_%s_%d" % [i + 1, id, gone])
	quit()
