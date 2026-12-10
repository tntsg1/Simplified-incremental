extends SceneTree
# TODO 468: the colossus's new moves, photographed in the real fight: each scale's new move forced
# in its wind-up (a shot near the end of it) and, for the ones that go on, a shot while it burns.
# Windowed (--position 5000,5000); the save and the profile are never touched; no pointer moves.
# Args: <out dir> <first scale> <last scale>
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const Combat = preload("res://scripts/combat.gd")
var out: String = ""
var fails: int = 0

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name_key + ".png")
	print("SHOT ", name_key)

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RUN468MS ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	var first: int = int(args[1])
	var last: int = int(args[2])
	RunSave.use_memory()
	RunProfile.use_memory({})
	var main = load("res://scenes/main.tscn").instantiate()
	main.store.enabled = false
	main.tutorials_on = false
	root.add_child(main)
	await wait(1.2)
	main.show_title()
	await wait(.6)
	main.open_expedition()
	await wait(.5)
	var game = main.expedition.get_child(0)
	game.seed_value = 31
	game.new_run()
	game.run.weapons = [{"idx": 0, "level": 3}, {"idx": 4, "level": 2}, {"idx": 1, "level": 2}]
	game.run.modules = ["warhead", "scope", "focus", "full", "echo"]
	game.run.money = 40
	for s in range(first, last + 1):
		if not D.BOSS_MOVES.has(s):
			continue
		game.run.round_index = s
		game.run.open_round()
		game.run.rule = "tax"
		game.sim.stage = s
		if is_instance_valid(game.chart):
			game.chart.queue_free()
			game.chart = null
		game.sim.sync_loadout()
		game.run.step = D.PATH_LAYERS.size()
		game.run.chosen = game.run.path.size() - 1
		game.play_node()
		await wait(2.0)
		var sim = game.sim
		sim.skill_clock = 1.0e6
		var kind: String = str(D.BOSS_MOVES[s][1])
		var boss: Dictionary = sim.boss_actor()
		sim.skill = {"kind": kind, "phase": "windup", "age": 0.0, "hp": float(boss.hp)}
		var wind: float = float(Combat.SKILL_WINDUP[kind])
		await wait(wind * .8)
		check(not sim.skill.is_empty() and str(sim.skill.kind) == kind, "scale %d: %s winds up" % [s, kind])
		await shot("move_%d_%s_windup" % [s, kind])
		if kind in ["mirror_nave", "time_dilation", "circuit_cut", "suppress_pulse", "barrage", "slab_drop"]:
			await wait(wind * .2 + (.9 if kind in ["barrage"] else (1.6 if kind in ["slab_drop"] else 1.0)))
			await shot("move_%d_%s_burn" % [s, kind])
		await wait(.5)
	print("RUN468MS fails=%d" % fails)
	quit()
