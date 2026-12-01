extends SceneTree
# A short film of the duel for the user: the lobby, then two computers (normal against normal)
# fighting it out. Run under Godot's movie maker (--write-movie ... --fixed-fps 30). Saves stay off.
# Usage: -- seconds
var game: Control

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	var seconds: float = float(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 45.0
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.reached = 3
	game.start_duel()
	var duel: Control = game.duel
	duel.opponent = 2
	await frames(45)
	duel.lobby_row = 0
	await frames(25)
	for p in duel.players:
		p.loadout = duel.bot_pick()
	duel.start_match()
	duel.set_bot(0, "normal")
	var total: int = int(seconds * 30.0)
	for i in range(total):
		await process_frame
		if duel.state == "over" and duel.state_t > 4.0:
			break
	quit()
