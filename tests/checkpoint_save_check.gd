extends SceneTree
var failed: int=0
var checks: int=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failed+=1; push_error(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game=preload("res://scenes/main.tscn").instantiate()
	game.store.enabled=false
	root.add_child(game)
	await process_frame
	game.tutorials_on=false
	game.ui_motion=false
	game.store.path="user://checkpoint_test_%d.json"%OS.get_process_id()
	game.store.enabled=true
	game.start_game(0)
	game.sim.paused=true
	game.sim.money=10
	game.sim.checkpoint.emit()
	game.sim.money=20
	game.sim.checkpoint.emit()
	check(game.store.task_id==-1 and game.checkpoint_save_requested,"checkpoints are coalesced before capturing")
	await process_frame
	await process_frame
	game.store.finish_pending()
	check(not game.checkpoint_save_requested,"frame boundary consumes checkpoint request")
	check(float(game.store.read_game().get("money",-1))==20,"paused purchase saves latest complete state")
	game.sim.money=30
	game.sim.checkpoint.emit()
	var store=game.store
	game.queue_free()
	await process_frame
	await process_frame
	check(float(store.read_game().get("money",-1))==30,"exit captures unprocessed checkpoint and drains worker")
	for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path+suffix))
	print("CHECKPOINT_SAVE checks=",checks," failures=",failed)
	quit(0 if failed==0 else 1)
