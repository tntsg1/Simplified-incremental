extends SceneTree
# Upgrade panel stutter hunt (TODO 346-4): time open_shop() and the frames after it, per chapter,
# first open and a repeat open. Saves off. Run: --path . --position 5000,5000 -s res://tests/shop_open_probe.gd
var game: Control

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func measure(tag: String) -> void:
	var t0 := Time.get_ticks_usec()
	game.open_shop()
	var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var worst := 0.0
	var total := 0.0
	var last := Time.get_ticks_usec()
	for i in range(40):
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		worst = maxf(worst, ms)
		if i < 10:
			total += ms
	print("SHOP ", tag, " open_call=%.1fms first10=%.1fms worst_frame=%.1fms" % [open_ms, total, worst])
	game.close_modal()
	await frames(20)

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	for stage in [0, 1, 2, 5, 9]:
		game.start_challenge(stage)
		await frames(90)
		await measure("ch%d first" % (stage + 1))
		await measure("ch%d again" % (stage + 1))
	quit()
