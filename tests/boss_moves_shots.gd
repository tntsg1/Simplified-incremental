extends SceneTree
# Screenshots of a signature colossus (NOMAD by default): the tidal bulge winding up, the torn
# crust in flight, a break and its opening, the second form. Windowed run; saves and
# preferences stay off. Usage: -- <snapshot.json> <out_prefix> [stage]
var game: Control
var hold: float = .9  # the boss is kept at least this healthy so the scenes can be staged

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame
		keep()

func keep() -> void:
	var sim = game.sim
	if sim == null or sim.boss_actor().is_empty():
		return
	sim.boss_actor().hp = maxf(float(sim.boss_actor().hp), sim.boss_max_hp() * hold)
	sim.health = maxf(sim.health, 60.0)

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[1]
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.apply_language("zh")
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	game.close_modal()
	await frames(10)
	var sim = game.sim
	sim.restore(JSON.parse_string(FileAccess.get_file_as_string(args[0])))
	sim.stage = int(args[2]) if args.size() > 2 else 1
	sim.start_boss()
	await frames(240)  # past the entrance card
	# 1. The bulge winding up.
	sim.skill_clock = 0.01
	while sim.skill.is_empty() or not sim.BossMoves.is_big(str(sim.skill.kind)):
		if sim.skill.is_empty():
			sim.skill_clock = minf(sim.skill_clock, .01)
		await frames(1)
	await frames(100)
	await shot(out + "_1_windup.png")
	# 2. Torn crust in flight.
	while str(sim.skill.get("phase", "")) == "windup":
		await frames(1)
	for i in range(6):
		await frames(5)
		var alive: Array = []
		for e in sim.enemies:
			if e.has("crust") and not bool(e.dead): alive.append("%d,%d hp=%.2f" % [int(e.pos.x), int(e.pos.y), float(e.hp) / maxf(1.0, float(e.unit_hp))])
		print("CRUST t+%d: %s" % [(i + 1) * 5, " | ".join(alive)])
	await shot(out + "_2_thrown.png")
	await frames(150)
	# 3. A break: click the bulge and fill its meter.
	sim.skill_clock = 0.01
	while sim.skill.is_empty() or not sim.BossMoves.is_big(str(sim.skill.kind)):
		if sim.skill.is_empty():
			sim.skill_clock = minf(sim.skill_clock, .01)
		await frames(1)
	await frames(40)
	sim.BossMoves.select_part(sim, sim.BossMoves.part_point(sim, sim.boss_actor()))
	await frames(30)
	# Every round at the boss now flies at the glowing part.
	var at_part: int = 0
	var at_boss: int = 0
	var q: Vector2 = sim.BossMoves.part_point(sim, sim.boss_actor())
	for p in sim.shots:
		if int(p.target) == int(sim.boss_actor().id):
			at_boss += 1
			if Vector2(p.end).distance_to(q) < 12.0: at_part += 1
	print("FOCUS shots_at_boss=%d at_part=%d" % [at_boss, at_part])
	await shot(out + "_3_focused.png")
	sim.skill["part_dealt"] = sim.boss_max_hp()
	await frames(40)
	await shot(out + "_4_opening.png")
	# 4. The second form.
	await frames(200)
	hold = .4
	sim.boss_actor().hp = sim.boss_max_hp() * .45
	await frames(14)
	await shot(out + "_5_phase.png")
	sim.skill = {}
	sim.skill_clock = 0.01
	while sim.skill.is_empty() or not sim.BossMoves.is_big(str(sim.skill.kind)):
		if sim.skill.is_empty():
			sim.skill_clock = minf(sim.skill_clock, .01)
		await frames(1)
	await frames(110)
	await shot(out + "_6_core_windup.png")
	while str(sim.skill.get("phase", "")) == "windup":
		await frames(1)
	await frames(50)
	await shot(out + "_7_three_waves.png")
	quit()
