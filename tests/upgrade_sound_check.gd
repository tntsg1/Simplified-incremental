extends SceneTree
# Upgrade sounds in the Defense Circuit: each branch plays its own sound, on the clear lead bus,
# not on the field's bus that the open circuit muffles (that is why the new sounds were not
# heard: their bright click was filtered away at 700 Hz). Windowed run.
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("UPGRADE_SOUND_FAIL ", message)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func playing_upgrade() -> Array:
	var found: Array = []
	for player in game.audio.voices + game.audio.priority_voices:
		if player.playing and str(player.get_meta("key", "")).begins_with("upgrade"):
			found.append([str(player.get_meta("key", "")), str(player.bus)])
	return found

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	var sim = game.sim
	sim.money = 1e14
	game.close_modal()
	await wait(.5)
	game.open_shop()
	await wait(1.0)
	check(game.audio.muffle > .9, "the open circuit muffles the field's bus")
	for pair in [["T:damage", "upgrade_damage"], ["T:crit", "upgrade_crit"], ["T:reload", "upgrade_reload"]]:
		if pair[0] == "T:crit":
			game.play_upgrade("crit")  # locked at the start of a campaign; play its sound directly
		else:
			game.tech_tree.try_buy(pair[0])
		await process_frame
		var heard: Array = playing_upgrade()
		print("UPGRADE_SOUND ", pair[0], " ", heard)
		var ok: bool = false
		for h in heard:
			ok = ok or (h[0] == pair[1] and h[1] == "Skyguard Lead")
		check(ok, "%s plays %s on the clear lead bus (%s)" % [pair[0], pair[1], str(heard)])
		await wait(.6)
	print("UPGRADE_SOUND checks=", checks, " failures=", failures)
	quit(failures)
