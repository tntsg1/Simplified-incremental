extends SceneTree
# Store-page clips, recorded with Godot's Movie Maker (--write-movie, fixed fps) so every
# frame renders whatever the frame time. Waits count frames, never wall-clock time.
# Never moves the OS pointer: the in-game pointer and its reticle are hidden instead.
# Usage: --write-movie <out.avi> --fixed-fps 30 --resolution 1280x720 --position 5000,5000
#        --script res://tests/store_clip.gd -- <scenario> <seconds> [language]
#   scenarios: city | bodies | weapons | boss | jump | ult:<kind> | circuit | stars | late | ending | bossfight
const LateGame = preload("res://scripts/late_game.gd")
const Data = preload("res://scripts/tech_tree_data.gd")
const Protocol = preload("res://scripts/protocol.gd")
var game: Control

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		game.sim.health = 100.0
		game.field.hover = Vector2(-9999, -9999)
		if game.get("pointer_frame") != null:
			game.pointer_frame.visible = false
		await process_frame

func setup(stage: int, wave: int, power: float = 1.0) -> void:
	# power scales the defense down for showcase shots: threats must live long enough to read.
	var sim = game.sim
	sim.stage = stage
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = i <= stage
	sim.levels.damage = int((10 + stage * 22) * power)
	sim.levels.reload = int((10 + stage * 13) * power)
	sim.levels.crit = int((5 + stage * 3) * power)
	sim.levels.area = int(stage * 5 * power)
	sim.levels.pierce = int(maxi(0, stage - 2) * 4 * power)
	sim.levels.targets = int(maxi(0, stage - 3) * 3 * power)
	sim.levels.turrets = mini(48, int((8 + stage * 5) * power))
	sim.automation = true
	sim.money = 2400.0 * pow(10.0, stage * 2.4)
	for s in range(sim.STAGE_COUNT):
		sim.bodies[s] = (1 << sim.BODIES[s].size()) - 1 if s <= stage else 0
	sim.clear_battle()
	sim.wave = wave
	sim.start_wave()
	sim.grace = 0.0
	game.field.reset_growth()
	game.close_modal()

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scenario: String = args[0]
	var seconds: float = float(args[1]) if args.size() > 1 else 8.0
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	if args.size() > 2:
		# Store pages show each language its own interface; saves and preferences stay off.
		game.apply_language(args[2])
	game.start_game()
	game.close_modal()
	var sim = game.sim
	var warm: int = 90
	if scenario in ["circuit", "stars", "late", "ending", "bossfight"]:
		match scenario:
			"bossfight":
				await bossfight(sim, seconds)
			"circuit":
				await circuit(sim, seconds)
			"stars":
				await stars(sim, seconds)
			"late":
				await late(sim, seconds)
			"ending":
				await ending(sim, seconds)
		quit()
		return
	match scenario:
		"city":
			setup(0, 8, .25)
		"bodies":
			setup(2, 8, .55)
		"weapons":
			setup(6, 8, .6)
		"boss":
			setup(7, 10)
			sim.start_boss()
			warm = 150
		"jump":
			setup(2, 10)
			sim.start_boss()
		_:
			if scenario.begins_with("ult:"):
				var kind: String = scenario.substr(4)
				setup(sim.ULT_KINDS.find(kind), 6)
	await frames(warm)
	print("CLIP_START ", Engine.get_frames_drawn())
	if scenario.begins_with("ult:"):
		sim.ult_charge = 1.0
		game.fire_ultimate_at(Vector2.INF)
	if scenario == "jump":
		# Finish the boss: its death, the stamp and the full jump cinematic follow.
		var boss: Dictionary = sim.boss_actor()
		if not boss.is_empty():
			boss.hp = 1.0
	await frames(int(seconds * 30.0))
	print("CLIP_END ", Engine.get_frames_drawn(), " mode=", sim.mode, " enemies=", sim.enemies.size(), " left=", sim.spawn_left, " paused=", sim.paused, " grace=", sim.grace)
	quit()

func glide(target: Object, from: Vector2, to: Vector2, n: int) -> void:
	for i in range(n):
		target.mouse_override = from.lerp(to, smoothstep(0.0, 1.0, float(i) / float(n - 1)))
		await frames(1)

func circuit(sim: RefCounted, seconds: float) -> void:
	# The Defense Circuit mid-campaign: some rows lit, the camera surveying, then three chips bought.
	setup(4, 6)
	sim.money = 1e30
	for row in Data.ROWS:
		for pair in row.chips.slice(0, 2):
			Data.buy(sim, str(pair[0]))
	sim.paused = true
	game.open_shop()
	var tree: Control = game.tech_tree
	var a: Vector2 = tree.at(Vector2(570, 480))
	var b: Vector2 = tree.at(Vector2(300, 300))
	var c: Vector2 = tree.at(Vector2(860, 660))
	tree.mouse_override = a
	await frames(75)
	print("CLIP_START ", Engine.get_frames_drawn())
	await glide(tree, a, b, 45)
	await glide(tree, b, c, 60)
	var bought: int = 0
	for id in tree.order:
		if bought >= 3:
			break
		if tree.state(id) == 2 and not str(id).begins_with("T:") and not id in ["deploy", "auto"]:
			tree.mouse_override = tree.project(tree.node_center(id))
			tree.close_up(id)
			await frames(22)
			tree.try_buy(id)
			await frames(38)
			bought += 1
	tree.release_close()
	await frames(maxi(30, int(seconds * 30.0) - 105 - bought * 60))
	print("CLIP_END ", Engine.get_frames_drawn(), " bought=", bought)

func stars(sim: RefCounted, seconds: float) -> void:
	# The star chart with the inner rings lit and afterglow to spend: a pan, then new stars.
	var meta = game.protocol_ui.meta
	game.protocol_ui.ensure_meta()
	var lit: Array = ["core"]
	for id in Protocol.NODES:
		if int(Protocol.NODES[id].r) <= 2 and not bool(Protocol.NODES[id].get("nova", false)):
			lit.append(id)
	meta.apply({"afterglow": 99999, "nodes": lit, "doom_unlocked": 3, "victories": 3, "runs": 7})
	game.show_title()
	await frames(20)
	game.open_star_chart()
	var chart: Control
	for child in game.get_children():
		if child.get_script() == preload("res://scripts/star_chart.gd"):
			chart = child
	var mid: Vector2 = chart.at(chart.MAP.get_center())
	chart.mouse_override = mid
	await frames(70)
	print("CLIP_START ", Engine.get_frames_drawn())
	await glide(chart, mid, mid + Vector2(-260, -120), 50)
	var bought: int = 0
	for id in Protocol.NODES:
		if bought >= 4:
			break
		if int(Protocol.NODES[id].r) == 3 and meta.can_buy(id):
			chart.try_buy(id)
			bought += 1
			await frames(24)
	await glide(chart, chart.mouse_override, mid + Vector2(240, 90), 60)
	await frames(maxi(30, int(seconds * 30.0) - 110 - bought * 24))
	print("CLIP_END ", Engine.get_frames_drawn(), " bought=", bought)

func late(sim: RefCounted, seconds: float) -> void:
	# Chapter 8: a bastion dome and jammers over a full swarm, then the core overload breaks it.
	setup(7, 6, .7)
	sim.special_clock = 999.0
	await frames(120)
	var b: Dictionary = LateGame.spawn_special(sim, "bastion")
	b.age = float(b.lifetime) * LateGame.HOVER_AT * .7
	for k in range(2):
		LateGame.spawn_special(sim, "runner")
	print("CLIP_START ", Engine.get_frames_drawn())
	for i in range(int(seconds * 30.0)):
		sim.special_clock = 999.0
		if i == 100:
			sim.overload_charge = 1.0
			game.fire_overload()
		await frames(1)
	print("CLIP_END ", Engine.get_frames_drawn(), " mode=", sim.mode)

func bossfight(sim: RefCounted, seconds: float) -> void:
	# Chapter 8 colossus: it winds up a skill, the three weak points open and are struck one by
	# one, the skill breaks and the boss reels; the core overload then doubles the punishment.
	setup(7, 10)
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
			var points: Array = LateGame.weak_points(sim)
			for p in points:
				if not bool(p[1]):
					LateGame.hit_weak(sim, Vector2(p[0]))
					struck += 1
					break
		if i == 110:
			sim.overload_charge = 1.0
			game.fire_overload()
		await frames(1)
	print("CLIP_END ", Engine.get_frames_drawn(), " struck=", struck, " stun=", sim.boss_stun, " mode=", sim.mode)

func ending(sim: RefCounted, seconds: float) -> void:
	# The final colossus falls; the clip is the universe at its widest falling back into one
	# point and bursting again (no skip key in shot).
	sim.stage = sim.LAST_STAGE
	sim.wave = 10
	sim.automation = true
	for i in range(sim.STAGE_COUNT):
		sim.owned[i] = true
	sim.levels.damage = 400
	sim.start_boss()
	sim.enemies[0].hp = 1.0
	sim.mark_chapter()
	game.cine_mode = "boss"
	for i in range(600):
		await frames(1)
		game.ending_skip.self_modulate.a = 0.0
		game.ending_skip.modulate.a = 0.0
		if game.cinema.ending_active() and float(game.cinema.t) >= 6.2:
			break
	print("CLIP_START ", Engine.get_frames_drawn())
	for i in range(int(seconds * 30.0)):
		game.ending_skip.self_modulate.a = 0.0
		game.ending_skip.modulate.a = 0.0
		await frames(1)
	print("CLIP_END ", Engine.get_frames_drawn(), " t=", game.cinema.t)
