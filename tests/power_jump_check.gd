extends SceneTree
# Back from the circuit (TODO 381): one gold "火力 a → b（+n%）" line over the core when the build
# got stronger, a flash on the turrets, nothing when nothing was bought. Saves off.
# Run: --headless --path . -s res://tests/power_jump_check.gd -- [shot.png] (a shot needs a window)
const Catalog = preload("res://scripts/catalog.gd")
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("POWER_FAIL ", message)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func jumps() -> Array:
	return get_nodes_in_group("power_jump")

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	game.saved = {}
	game.start_game()
	var sim = game.sim
	for i in range(3):
		sim.owned[i] = true
	sim.stage = 2
	sim.wave = 3
	sim.automation = true
	sim.levels.turrets = 4
	sim.money = 1e14
	sim.start_wave()
	game.close_modal()
	await wait(.5)
	check(jumps().is_empty(), "no line before any circuit visit")
	# B: open and close without buying -> nothing floats.
	game.open_shop()
	await wait(.3)
	check(is_instance_valid(game.tech_tree), "the circuit opens")
	game.close_modal()
	await wait(1.0)
	check(jumps().is_empty(), "B: nothing bought, nothing floats")
	check(game.power_base < 0.0, "B: the baseline is cleared")
	# A: open, buy one trunk, close -> exactly one line with the real before/after.
	var before: float = sim.nominal_dps()
	game.open_shop()
	await wait(.3)
	game.tech_tree.try_buy("T:damage")
	await frames(3)
	var after: float = sim.nominal_dps()
	check(after > before * 1.01, "a damage trunk raises nominal dps (%s -> %s)" % [before, after])
	game.close_modal()
	await frames(2)
	var list: Array = jumps()
	check(list.size() == 1, "A: exactly one line (got %d)" % list.size())
	if list.size() == 1:
		var text: String = str(list[0].get_meta("line", ""))
		var pct: int = int(roundf((after / before - 1.0) * 100.0))
		var want: String = "火力 " + Catalog.number(before) + " → " + Catalog.number(after) + "（+" + str(pct) + "%）"
		print("POWER_TEXT ", text)
		check(text == want, "A: text matches before/after/percent (want %s)" % want)
		check(text.contains("+" + str(pct) + "%"), "A: percentage right")
	await wait(.68)
	var flashed: bool = game.field.turret_flash.size() > 0
	for t in game.field.turret_flash:
		if t <= 0.0:
			flashed = false
	check(flashed, "every turret flashes (%d turrets)" % game.field.turret_flash.size())
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		await wait(.05)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0])
	await wait(1.8)
	check(jumps().is_empty(), "A: the line fades out and goes")
	# A second visit with a second purchase floats again, once, from the new baseline.
	before = sim.nominal_dps()
	game.open_shop()
	await wait(.3)
	game.tech_tree.try_buy("T:reload")
	game.tech_tree.try_buy("T:crit")
	game.close_modal()
	await frames(2)
	check(jumps().size() == 1, "two purchases in one visit float once")
	print("POWER checks=", checks, " failures=", failures, " turrets=", game.field.turret_flash.size())
	quit()
