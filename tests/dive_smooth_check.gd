extends SceneTree
# Opening the Defense Circuit from the battle: the camera glides into the core (slow start,
# soft landing) instead of lunging, the HUD fades rather than vanishes, and the curved glass
# stays on (the circuit sits behind it too, so nothing flips flat). Records the
# zoom frame by frame. Saves stay off; the system cursor is never moved.
var game: Control
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("DIVE_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func zoom() -> float:
	return game.field.scale.x / game.field_zoom

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	game.ui.modulate.a = 1.0
	for i in range(90):
		await process_frame
	var z0: float = zoom()
	game.open_shop()
	var zs: Array[float] = []
	var hud: Array[float] = []
	var glass: Array[float] = []
	var ts: Array[float] = []
	var t0: int = Time.get_ticks_usec()
	for i in range(80):
		await process_frame
		ts.append((Time.get_ticks_usec() - t0) / 1e6)
		zs.append(zoom())
		hud.append(game.ui.modulate.a if game.ui.visible else 0.0)
		glass.append(float(game.cockpit.amount))
	# Sample by real time (the test window may run below 60 fps).
	var at := func(arr: Array[float], sec: float) -> float:
		for i in range(ts.size()):
			if ts[i] >= sec:
				return arr[i]
		return arr[arr.size() - 1]
	var first: float = at.call(zs, .12) / z0
	var biggest: float = 0.0
	for i in range(1, zs.size()):
		biggest = maxf(biggest, zs[i] / zs[i - 1])
	print("DIVE zoom: ", ", ".join(zs.slice(0, 80, 8).map(func(v): return "%.2f" % (v / z0))))
	print("DIVE hud: ", ", ".join(hud.slice(0, 40, 4).map(func(v): return "%.2f" % v)), "  glass: ", ", ".join(glass.slice(0, 40, 4).map(func(v): return "%.2f" % v)))
	check(first < 1.06, "the first 0.12 s start slowly (x%.3f)" % first)
	check(at.call(zs, .5) / z0 > 1.3 and at.call(zs, .5) / z0 < 2.2, "halfway it is gliding (x%.2f at 0.5 s)" % (at.call(zs, .5) / z0))
	check(biggest < 1.05, "no frame jumps (largest step x%.3f)" % biggest)
	check(at.call(hud, .08) > .6 and at.call(hud, .6) < .05, "the HUD fades out (%.2f at 0.08 s -> %.2f at 0.6 s)" % [at.call(hud, .08), at.call(hud, .6)])
	check(at.call(glass, .6) > .95 and at.call(glass, 1.2) > .95, "the glass stays: the circuit is behind it too (%.2f, %.2f)" % [at.call(glass, .6), at.call(glass, 1.2)])
	print("DIVE fps≈%.0f" % (80.0 / ts[ts.size() - 1]))
	print("DIVE checks=", checks, " failures=", failures)
	quit(failures)
