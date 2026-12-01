extends SceneTree
# Core Siege's enemy cores: each of the three walks in, builds a weapon, is torn open by its red string
# or gets its shot off, splits at half on wave 10, and pays afterglow when it falls. Saves stay off.
# Usage: -- [out_prefix]
var game: Control
var siege: Node2D
var boss: Node2D
var sim: RefCounted
var out: String = ""
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + what)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func shot(name: String) -> void:
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + name + ".png")

func clear_pick() -> void:
	while siege.picking:
		if siege.pick_clock >= .6 and siege.chosen < 0:
			siege.key(2)
		await process_frame

func bring(kind: String, wave: int) -> void:
	# Put this one on the field at this wave.
	boss.clear()
	boss.lineup = [kind, kind]
	siege.seen_wave = wave
	sim.wave = wave
	sim.spawn_left = maxi(int(sim.spawn_left), 40)
	boss.spawned.clear()
	boss.spawn(wave)
	await frames(3)
	await clear_pick()

func run() -> void:
	out = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.start_siege()
	siege = game.siege
	boss = siege.boss
	sim = game.sim
	game.dev_god = true  # nobody is playing: the flood must not end the run
	await frames(120)
	await clear_pick()
	for kind in ["fortress", "rings", "eye"]:
		await bring(kind, 5)
		check(boss.up() and boss.kind == kind and sim.enemies.has(boss.e) and sim.siege_hold, kind + " walks in, on the field, and holds the wave")
		await frames(90)
		await shot("_" + kind + "_walk")
		boss.wait = 0.0
		while not boss.counter_open():
			await clear_pick()
			await process_frame
		check(boss.counter.size() == 5, kind + " charges with a five-key string")
		await frames(int(boss.COUNTER_TIME * 60.0 * .7))
		await shot("_" + kind + "_charge")
		var age_before: float = float(boss.e.age)
		for way in boss.counter.duplicate():
			boss.counter_key(int(way))
			await frames(3)
		check(boss.state == "breach" and float(boss.e.age) < age_before, kind + " is torn open and pushed back by its string")
		await frames(20)
		await shot("_" + kind + "_breach")
		while boss.state == "breach":
			await process_frame
		boss.wait = 0.0
		while not boss.counter_open():
			await clear_pick()
			await process_frame
		# Only its own shot may hurt the core while this is measured.
		for other in sim.enemies:
			if not other.has("siege_boss"):
				other.dead = true
		sim.spawn_left = 0
		game.dev_god = false
		sim.health = 100.0
		var health: float = float(sim.health)
		while boss.state == "charge":
			await process_frame
		await frames(20)
		await shot("_" + kind + "_fire")
		if boss.move == "gaze":
			check(sim.enemies.any(func(e): return e.has("ward")), kind + " left alone puts its shield on the thick of them")
		else:
			var blow: float = boss.STRIKE * float(sim.SIEGE_MERCY[clampi(siege.tier, 0, 3)])
			check(float(sim.health) <= health - blow + .01, kind + " left alone strikes the core (softer for a struggling hand)")
		game.dev_god = true
		sim.health = 100.0
	# How long one takes: single-target blows only, none of them in the open.
	await bring("fortress", 5)
	await frames(200)
	# What a blow looks like: a flash on the side it came from, a shove, sparks, the bar's white trail.
	boss.hit_single()
	await frames(3)
	await shot("_hit_single")
	boss.e.hp = boss.max_hp * .76
	boss.hit_single()
	await frames(6)
	await shot("_hit_armour")
	check(boss.broken == 1 and boss.shards.size() > 0, "a quarter gone, a piece of armour blows off")
	boss.e.hp = boss.max_hp
	boss.broken = 0
	boss.cracks.clear()
	var blows: int = 0
	boss.fight = boss.MIN_FIGHT  # on its pace, so the hold for a fight going too fast is not in play
	while boss.up() and blows < 60:
		boss.hit_single()
		blows += 1
	print("BOSS wave 5 single blows ", blows)
	check(blows >= 32 and blows <= 48, "wave 5's falls to about forty single-target blows, none in the open")
	await frames(10)
	check(siege.bosses_down == 1 and not sim.siege_hold or int(sim.wave) < 10, "it falls, counts, and lets the wave go on")
	await bring("eye", 10)
	check(boss.final and boss.counter.size() == 0 and boss.max_hp > 1000.0, "wave 10's is the tougher one")
	boss.e.hp = boss.max_hp * .49
	await frames(10)
	check(boss.second, "half gone, it goes to its second phase")
	boss.wait = 0.0
	while not boss.counter_open():
		await clear_pick()
		await process_frame
	check(boss.counter.size() == 6, "wave 10's strings are six keys")
	await frames(60)
	await shot("_final_charge")
	print("BOSS_RESULT checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
