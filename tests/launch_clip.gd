extends "res://tests/store_clip.gd"
# Launch-trailer footage, recorded with Movie Maker like the store clips (see tools/launch_clips.py).
# Own scenarios:  peak:<stage>:<wave>:<power>[:<warm frames>]  - a configured late-game screen (power scales the defense down)
#                 fresh                                        - a brand new campaign, one silo, the player clicking targets
#                 growth                                       - a new campaign played for real: fight, open the circuit, buy, fight on
# Any scenario of store_clip.gd (city, bodies, weapons, boss, jump, ult:<kind>, circuit, late, bossfight, ending) also works.
# Usage: --script res://tests/launch_clip.gd -- <scenario> <seconds> [language]

func _initialize() -> void:
	call_deferred("run")

var mult: int = 1            # SG_FPS=60 -> every wait of the 30 fps scenarios is doubled (same game time, 60 frames a second)
var hide_hud: bool = false   # scenario suffix :nohud

func frames(n: int) -> void:
	# Footage is cut under the trailer's own score: keep the game's music bus muted, its effects stay.
	var idx: int = AudioServer.get_bus_index("Skyguard Music")
	if idx >= 0:
		AudioServer.set_bus_mute(idx, true)
	if hide_hud and game != null and is_instance_valid(game.ui):
		for i in range(n * mult):
			game.ui.hide()
			await super.frames(1)
		return
	await super.frames(n * mult)

func aim_best() -> void:
	# What a player's click does: pick the nearest incoming threat and hold fire on it.
	var sim = game.sim
	if sim.enemies.is_empty() or sim.automation:
		return
	var best: int = -1
	var best_d: float = 1e20
	var core: Vector2 = sim.defense_position()
	for i in range(sim.enemies.size()):
		var d: float = Vector2(sim.enemies[i].pos).distance_to(core)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		if sim.select_target(Vector2(sim.enemies[best].pos)) >= 0:
			sim.manual_held = true
			sim.manual_queued = true

func fight(n: int) -> void:
	for i in range(n):
		if i % 6 == 0:
			aim_best()
		await frames(1)

func shop_round(grant: float, buys: int) -> int:
	# Open the Defense Circuit, glide over it and buy `buys` nodes with the money earned (topped up by `grant`).
	var sim = game.sim
	sim.money += grant
	game.open_shop()
	var tree: Control = game.tech_tree
	var mid: Vector2 = tree.at(Vector2(570, 480))
	tree.mouse_override = mid
	await frames(80)
	var bought: int = 0
	var used: int = 80
	for id in tree.order:
		if bought >= buys:
			break
		if tree.state(id) == 2 and not str(id).begins_with("T:") and not id in ["deploy", "auto"]:
			tree.mouse_override = tree.project(tree.node_center(id))
			tree.close_up(id)
			await frames(20)
			tree.try_buy(id)
			await frames(34)
			used += 54
			bought += 1
	tree.release_close()
	await frames(20)
	game.close_modal()
	await frames(30)
	return used + 50

func shop_clip(sim: RefCounted, p: PackedStringArray, seconds: float) -> void:
	# shop:<grant>:<buys>:<fight seconds>. The recorded clip STARTS with the Defense Circuit already fully
	# open (the dive and emerge happen before CLIP_START), so a cut to it lands on the finished screen;
	# then nodes are bought one after another, and the circuit folds back into the battle.
	await fight(int(float(p[3]) * 30.0))
	sim.money += float(p[1])
	game.open_shop()
	var tree: Control = game.tech_tree
	tree.mouse_override = tree.at(Vector2(570, 480))
	await frames(120)
	print("CLIP_START ", Engine.get_frames_drawn())
	# The whole board stays in view (no camera push into a node): hold it, then buy node after node.
	await frames(36)
	var used: int = 36
	var bought: int = 0
	for id in tree.order:
		if bought >= int(p[2]):
			break
		if tree.state(id) == 2 and not str(id).begins_with("T:") and not id in ["deploy", "auto"]:
			tree.mouse_override = tree.project(tree.node_center(id))
			await frames(10)
			tree.try_buy(id)
			await frames(34)
			used += 44
			bought += 1
	tree.release_close()
	await frames(18)
	game.close_modal()
	used += 18
	await frames(maxi(30, int(seconds * 30.0) - used))
	print("BOUGHT ", bought)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scenario: String = args[0]
	var fps_env: String = OS.get_environment("SG_FPS")
	if fps_env != "":
		mult = maxi(1, int(fps_env) / 30)
	if scenario.ends_with(":nohud"):
		hide_hud = true
		scenario = scenario.trim_suffix(":nohud")
	if not (scenario.begins_with("ult2:") or scenario.begins_with("boss:") or scenario.begins_with("peak:") or scenario.begins_with("fresh") or scenario == "growth" or scenario == "title" or scenario.begins_with("shop")):
		await super.run()
		return
	var seconds: float = float(args[1]) if args.size() > 1 else 8.0
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	if args.size() > 2:
		game.apply_language(args[2])
	if scenario == "title":
		# The title screen as a player first sees it (no campaign started).
		game.show_title()
		await frames(75)
		print("CLIP_START ", Engine.get_frames_drawn())
		await frames(int(seconds * 30.0))
		print("CLIP_END ", Engine.get_frames_drawn(), " title")
		quit()
		return
	game.start_game()
	game.close_modal()
	game.wave_reports = false
	var sim = game.sim
	sim.paused = false
	if scenario.begins_with("peak:"):
		var p: PackedStringArray = scenario.split(":")
		setup(int(p[1]), int(p[2]), float(p[3]))
		await frames(int(p[4]) if p.size() > 4 else 150)
		print("CLIP_START ", Engine.get_frames_drawn())
		await frames(int(seconds * 30.0))
	elif scenario.begins_with("fresh"):
		if scenario.length() > 5:
			# fresh<N>: the same new campaign, joined at wave N so the threats keep coming.
			sim.wave = int(scenario.substr(5))
			sim.clear_battle()
			sim.start_wave()
			sim.grace = 0.0
		await frames(45)
		print("CLIP_START ", Engine.get_frames_drawn())
		await fight(int(seconds * 30.0))
	elif scenario.begins_with("ult2:"):
		# ult2:<kind>: the ultimate is charged and released one second into the clip, so the wind-up the game
		# itself plays is part of the shot (director mode: real ultimate, real art, only the timing is chosen).
		setup(sim.ULT_KINDS.find(scenario.split(":")[1]), 6)
		await frames(150)
		print("CLIP_START ", Engine.get_frames_drawn())
		await frames(30)
		sim.ult_charge = 1.0
		game.fire_ultimate_at(Vector2.INF)
		if scenario.split(":").size() > 2 and scenario.split(":")[2] == "slow":
			game.slowmo = 0.5  # the game's own hit-slow (0.2x time) for half a second at the release
		await frames(maxi(30, int(seconds * 30.0) - 30))
	elif scenario.begins_with("boss:"):
		# boss:<stage>: that chapter's boss, skill wind-up, weak points, then the core overload.
		setup(int(scenario.split(":")[1]), 10)
		sim.start_boss()
		await frames(150)
		print("CLIP_START ", Engine.get_frames_drawn())
		var struck: int = 0
		for i in range(int(seconds * 30.0)):
			if i == 12:
				sim.skill_clock = 0.0
			if i == 20:
				sim.weak = {}
				sim.weak_clock = 0.0
			if i >= 44 and struck < 3 and (i - 44) % 13 == 0:
				for pt in LateGame.weak_points(sim):
					if not bool(pt[1]):
						LateGame.hit_weak(sim, Vector2(pt[0]))
						struck += 1
						break
			if i == 110:
				sim.overload_charge = 1.0
				game.fire_overload()
			await frames(1)
	elif scenario.begins_with("shop"):
		await frames(30)
		await shop_clip(sim, scenario.split(":"), seconds)
	elif scenario == "growth":
		await frames(30)
		print("CLIP_START ", Engine.get_frames_drawn())
		var total: int = int(seconds * 30.0)
		var spent: int = 0
		var rounds: Array = [[7.0, 60.0, 2], [6.0, 900.0, 3], [6.0, 40000.0, 3]]
		for r in rounds:
			await fight(int(float(r[0]) * 30.0))
			spent += int(float(r[0]) * 30.0)
			var used: int = await shop_round(float(r[1]), int(r[2]))
			spent += used
			if r == rounds[0]:
				sim.automation = true
		sim.levels.reload = maxi(int(sim.levels.reload), 20)
		sim.levels.damage = maxi(int(sim.levels.damage), 30)
		await frames(maxi(30, total - spent))
	print("CLIP_END ", Engine.get_frames_drawn(), " mode=", sim.mode, " enemies=", sim.enemies.size(), " money=", sim.money, " wave=", sim.wave, " reload=", sim.levels.reload, " damage=", sim.levels.damage, " auto=", sim.automation)
	quit()
