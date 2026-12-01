extends SceneTree
# A gun coming online always shows its rings, however full the field's effects are (TODO 376).
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("VITAL ", "ok   " if ok else "FAIL ", what)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(5)
	var field = game.field
	var sim = game.sim
	sim.paused = true
	for i in 200:
		field.add_feedback("spark", Vector2(500, 300), 0, 10.0, 30.0)
	field.crowd_slow = true
	var full: int = field.feedback.size()
	field.add_feedback("spark", Vector2(500, 300), 0, 10.0, 30.0)
	check(field.feedback.size() == full, "an ordinary hit effect is still capped (%d)" % full)
	sim.money = 1e300
	sim.convert_body(0)
	check(field.feedback.any(func(f): return str(f.kind) == "convert"), "the conversion's rings are added on a full field")
	print("VITAL failures=", fails)
	quit()
