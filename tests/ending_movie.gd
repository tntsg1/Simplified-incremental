extends SceneTree
# Renders the ending as a film with Godot's Movie Maker (run with --write-movie): the last
# seconds of the chapter 10 colossus fight, its fall, then the whole ending with a scripted
# cursor parting the stardust, gathering it and launching fireworks, and the Honor Archive
# with every chapter stamp looked at. Saves, meta and achievements stay off.
# Usage: --write-movie <file.avi> --resolution 1920x1080 --script res://tests/ending_movie.gd
const Campaign = preload("res://scripts/campaign.gd")
var game: Control
var frame: int = 0

func _initialize() -> void:
	call_deferred("run")

func step() -> void:
	frame += 1
	await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.audio.set_enabled(true)
	game.protocol_ui.ensure_meta()
	# Chapter 10's standard start, as a campaign (not a replay): its fall plays the ending.
	var starts: Array = game.chapter_starts()
	var sim = game.sim
	game.close_modal()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	sim.challenge = -1
	sim.restore(starts[9])
	sim.proto.reset(game.protocol_ui.meta.run_nodes(), 0)
	game.menu = ""
	game.ui.show()
	game.field.reset_growth()
	sim.paused = false
	sim.automation = true
	# A campaign's worth of record (bot-measured chapter times; chapter 10 logs itself).
	var times: Array = [276.4, 473.6, 459.8, 465.0, 490.6, 493.1, 478.9, 473.6, 624.1]
	var elapsed: float = 0.0
	var kills: int = 0
	sim.chapter_log.clear()
	for k in range(9):
		var killed: int = int(1800.0 * pow(6.5, k))
		sim.chapter_log.append({"stage": k, "seconds": times[k], "kills": killed, "retries": 1 if k == 8 else 0, "weapon": k, "damage": pow(10.0, 7.0 + k * 4.2), "boss_seconds": 28.0 + k * 3.5})
		elapsed += times[k]
		kills += killed
	sim.elapsed = elapsed + 380.0
	sim.kills = kills + 4200000000000
	sim.attempts = 1
	sim.mark_chapter()
	sim.chapter_mark["elapsed"] = elapsed
	sim.chapter_mark["kills"] = kills
	sim.chapter_mark["attempts"] = 1
	game.cine_mode = "wave"
	sim.start_boss()
	game.arrive_in_battle()
	# The colossus falls after a few seconds of the full arsenal.
	for i in range(int(6.8 * 60)):
		sim.health = 100.0
		await step()
	var boss: Dictionary = sim.boss_actor()
	if not boss.is_empty():
		boss.hp = 1.0
	while not game.cinema.ending_active() and frame < 60 * 20:
		sim.health = 100.0
		await step()
	var scene = game.cinema.ending_scene
	game.ending_skip.modulate.a = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261102
	var next_click: float = 6.2
	while float(game.cinema.t) < 81.0:
		var te: float = float(game.cinema.t)
		var size: Vector2 = scene.size
		var c: Vector2 = size * Vector2(.62, .46)
		var aim: Vector2
		if te < 5.0:
			# The cursor drifts in under the title.
			aim = size * Vector2(.22, .8).lerp(Vector2(.48, .56), smoothstep(0.0, 5.0, te))
		elif te < 65.0:
			# Each chapter: circle the colossus, sweep the dust, then wander the sky.
			var u: float = fmod(te - 5.0, 6.0)
			var a: float = te * 1.3
			var r: float = lerpf(260.0, 120.0, smoothstep(0.0, 1.4, u)) if u < 1.6 else 300.0 + 60.0 * sin(te * .7)
			aim = c + Vector2(cos(a) * r, sin(a * 1.3) * r * .62)
			scene.holding = u > 3.9 and u < 4.6 and int((te - 5.0) / 6.0) % 2 == 0
			if te >= next_click and u > 2.2 and u < 4.4:
				scene.launch(aim + Vector2(rng.randf_range(-120, 120), rng.randf_range(-160, -40)), false)
				next_click = te + rng.randf_range(.45, .8)
		elif te < 72.0:
			# The finale: fireworks over the city, fast.
			scene.holding = false
			aim = size * Vector2(.5 + .32 * sin(te * 1.6), .3 + .1 * cos(te * 2.3))
			if te >= next_click:
				scene.launch(aim, false)
				next_click = te + rng.randf_range(.22, .4)
		else:
			# The archive: look at each chapter's stamp, then settle on Main menu.
			var u2: float = te - 72.0
			var box: Rect2 = scene.archive_rect(scene.unit(), 1.0)
			var x0: float = box.position.x + 44.0 * scene.unit()
			var stepw: float = (box.size.x - 88.0 * scene.unit()) / 10.0
			var sy: float = box.position.y + 52.0 * scene.unit() + 324.0 * scene.unit()
			if u2 < 2.2:
				aim = Vector2(box.get_center().x, box.position.y + 140.0 * scene.unit())
			elif u2 < 7.2:
				var k: int = clampi(int((u2 - 2.2) / .5), 0, 9)
				aim = Vector2(x0 + stepw * (k + .5), sy)
			else:
				aim = scene.buttons[0].get_global_rect().get_center() if not scene.buttons.is_empty() else box.get_center()
		var cur: Vector2 = scene.mouse_override if scene.mouse_override.x >= 0.0 else aim
		scene.mouse_override = cur.lerp(aim, .12)
		game.ending_skip.modulate.a = 0.0
		await step()
	print("MOVIE frames=", frame)
	quit()
