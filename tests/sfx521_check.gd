extends SceneTree
# TODO 521: the sounds rebuilt from recordings are in the table, load at their lengths, and play where they belong:
# a wrong key on the core's code plays code_wrong (no menu deny), the last blow plays last_blow (no lever pair).
# Saves stay off.
const Machines = preload("res://scripts/machines.gd")
var game: Control
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", what)

func frames(sim: RefCounted, count: int) -> void:
	for i in range(count):
		sim.health = 100.0
		sim.special_clock = 999.0
		sim.skill_clock = 99.0
		await process_frame

func setup(stage: int, boss: bool = false) -> RefCounted:
	var sim = game.sim
	sim.clear_battle()
	sim.stage = stage
	sim.wave = 4
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= stage
	sim.levels.damage = 40
	if boss:
		sim.start_boss()
	else:
		sim.mode = "wave"
		sim.spawn_left = 100000
	game.close_modal()
	game.field.reset_growth()
	sim.special_clock = 999.0
	var Data = preload("res://scripts/tech_tree_data.gd")
	for id in sim.proto.held.duplicate():
		if str(id).begins_with("rig_"):
			sim.proto.held.erase(id)
	for key in Data.RIG_STAGE:
		if stage >= int(Data.RIG_STAGE[key]):
			sim.proto.held.append("rig_on_" + str(key))
	sim.proto.cache.clear()
	sim.neutrino_clock = 9999.0
	sim.neutrino_up = false
	sim.overload_charge = 0.0
	sim.overload_cd = 30.0
	sim.machine_cd = {}
	sim.machine_used = {}
	sim.machine_charge = {"cord": 0.0, "hammer": 0.0, "knife": 0.0, "cover": 0.0}
	for type in Machines.TYPES:
		sim.machine_cd[type] = 999.0
	await frames(sim, 2)
	return sim

func playing(keys: Array) -> Array:
	# Which of these keys a voice has just started.
	var out: Array = []
	var audio = game.audio
	for player in audio.voices + audio.priority_voices:
		var key: String = str(player.get_meta("key", ""))
		if player.playing and keys.has(key) and not out.has(key):
			out.append(key)
	return out

func silence() -> void:
	for player in game.audio.voices + game.audio.priority_voices:
		player.stop()
		player.set_meta("key", "")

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
	game.auto_ops = 0
	game.ui.show()
	AudioServer.set_bus_mute(0, true)
	game.audio.enabled = true
	game.audio.effects_level = 1.0
	await process_frame

	var lengths: Dictionary = {"code_wrong": [.4, .6], "last_blow": [2.3, 2.6], "ult_droplet_boom": [.4, .6]}
	for key in lengths:
		check(int(game.audio.SFX.get(key, 0)) == 1, key + " is in the sound table")
		var stream: AudioStream = game.audio.get_stream("sfx/%s_0" % key)
		var seconds: float = stream.get_length() if stream != null else 0.0
		check(seconds >= float(lengths[key][0]) and seconds <= float(lengths[key][1]), key + " loads at its length (%.2f s)" % seconds)

	# The neutrino's code on the core lever: a wrong key.
	var sim: RefCounted = await setup(8)
	await frames(sim, 170)
	var lever: Node2D = game.lever
	sim.neutrino_clock = .01
	await frames(sim, 3)
	check(lever.code_open(), "the core's code comes up")
	if not lever.code_open():
		print("SFX521_RESULT checks=%d failures=%d" % [checks, failures])
		quit(1)
		return
	await frames(sim, 20)
	silence()
	lever.key((int(lever.code[0]) + 1) % 4)
	var heard: Array = playing(["code_wrong", "lever_slip", "ui_deny"])
	check(lever.code_at == 0, "a wrong key starts it over")
	check(heard == ["code_wrong"], "a wrong key plays code_wrong alone (%s)" % str(heard))

	# The colossus's last blow.
	sim = await setup(8, true)
	await frames(sim, 30)
	silence()
	game.land_last_blow()
	heard = playing(["last_blow", "lever_thunk", "lever_slam"])
	check(heard == ["last_blow"], "the last blow plays last_blow alone (%s)" % str(heard))

	print("SFX521_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
