extends SceneTree
# A film of the attack codex, each attack played once through, for the user to judge. Run under
# Godot's movie maker (--write-movie ... --fixed-fps 30). Saves stay off.
# Usage: -- [id ...]
var game: Control

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_duel()
	await frames(5)
	var duel: Control = game.duel
	duel.open_codex()
	var seconds := {"strafe": 4.5, "carpet": 4.5, "cluster": 4.5, "heavy": 6.0, "rockets": 4.0, "napalm": 4.5, "precision": 4.5, "gatling": 4.0, "walking": 4.5, "laser": 5.5, "railgun": 6.5, "emp": 4.0, "turret": 5.0, "mortar": 6.0, "drones": 4.0, "arc": 5.0, "jam": 2.5, "blackout": 4.0, "intercept": 3.5, "flak": 4.0}
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = duel.CODEX
	for id in ids:
		duel.codex_show(duel.CODEX.find(id))
		await frames(int(float(seconds[id]) * 30.0))
	quit()
