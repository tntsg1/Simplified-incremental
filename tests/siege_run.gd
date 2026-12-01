extends SceneTree
# Core Siege played whole by a bot with a human's hand: a key every KEY_GAP frames, a wrong key now and
# then, most bonus keys made, red strings answered at the same pace, the fitting card taken when one
# fits. Logs each wave and each enemy core, and how the run ends. Saves stay off.
# Usage: --script res://tests/siege_run.gd -- [key_gap_frames] [miss_chance] [seed]
var game: Control
var siege: Node2D
var sim: RefCounted
var key_gap: int = 14
var miss: float = .06
var wave_seen: int = 0
var wave_clock: float = 0.0
var boss_clock: float = 0.0
var boss_was_up: bool = false
var counters: int = 0
var interrupts: int = 0

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

var press_beat: float = 0.0

func press(way: int) -> void:
	if siege.ending != "":
		return
	if Time.get_ticks_msec() - press_beat > 3000.0 and int(sim.wave) >= 6:
		press_beat = Time.get_ticks_msec()
		print("PRESS t=%.0f wave=%d mode=%s phase=%s form=%s picked=%d at=%d/%d picking=%s ending=%s counter=%s boss=%s hitstop=%.2f paused=%s menu=%s health=%.0f live=%s" % [float(sim.elapsed), int(sim.wave), sim.mode, siege.phase, siege.form, siege.picked, siege.code_at, siege.code.size(), siege.picking, siege.ending, siege.boss.counter_open(), siege.boss.state, game.hitstop, sim.paused, game.menu, float(sim.health), siege.live()])
	# A human hand: now and then the wrong way.
	if randf() < miss:
		way = (way + 1 + randi() % 3) % 4
	siege.key(way)
	await frames(key_gap)

func log_wave() -> void:
	print("WAVE %d  time %.1fs  health %.0f  tier %d  kills %d  hand %d" % [wave_seen, float(sim.elapsed) - wave_clock, float(sim.health), siege.tier, int(sim.kills), siege.pool.size()])
	wave_clock = float(sim.elapsed)

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		key_gap = int(args[0])
	if args.size() > 1:
		miss = float(args[1])
	if args.size() > 2:
		seed(int(args[2]))
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.protocol_ui.ensure_meta()
	game.protocol_ui.meta.afterglow = 0  # no revive: the run stands on the hand alone
	game.start_siege()
	siege = game.siege
	sim = game.sim
	wave_seen = int(sim.wave)
	wave_clock = float(sim.elapsed)
	var guard: int = 0
	var beat: float = 100.0
	while siege.on and guard < 60 * 60 * 25:
		guard += 1
		if guard % 300 == 0 and int(sim.wave) >= 3:
			var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead))
			var close: Array = alive.filter(func(e): return Vector2(e.pos).distance_to(siege.core()) < 300.0)
			print("TICK wave=%d health=%.0f alive=%d close=%d elites=%d phase=%s form=%s tier=%d" % [int(sim.wave), float(sim.health), alive.size(), close.size(), alive.filter(func(e): return bool(e.elite)).size(), siege.phase, siege.form, siege.tier])
		if float(sim.health) < beat - .5 and OS.has_environment("SIEGE_DROPS"):
			print("DROP %.0f -> %.0f wave=%d boss=%s counter=%s tier=%d" % [beat, float(sim.health), int(sim.wave), siege.boss.state, siege.boss.counter_open(), siege.tier])
		beat = float(sim.health)
		if int(sim.wave) != wave_seen:
			log_wave()
			wave_seen = int(sim.wave)
		var up: bool = siege.boss.up()
		if up and not boss_was_up:
			boss_clock = float(sim.elapsed)
			counters = 0  # each enemy core counted on its own
			interrupts = 0
			print("BOSS %s arrives at wave %d" % [siege.boss.kind, int(sim.wave)])
		if not up and boss_was_up:
			print("BOSS down after %.1fs  counters %d  interrupted %d  health %.0f" % [float(sim.elapsed) - boss_clock, counters, interrupts, float(sim.health)])
		boss_was_up = up
		if siege.ending != "":
			await frames(30)
			print("END %s  wave %d  health %.0f  bosses %d  top tier %d  bonus %d/%d  time %.0fs" % ["won" if siege.won else "lost", int(sim.wave), float(sim.health), siege.bosses_down, siege.top_tier, siege.bonus_hits, siege.bonus_tries, float(sim.elapsed)])
			for line in siege.end_lines:
				print("  ", line[0])
			break
		if siege.picking:
			await frames(40)
			# The fitting card: a new attack first, else what mends a hurt core, else any.
			var take: int = 0
			for k in range(siege.offer.size()):
				if str(siege.offer[k].kind) == "mend" and float(sim.health) < 60.0:
					take = k
			print("PICK %s" % str(siege.offer[take]))
			siege.key([2, 0, 3][take])
			await frames(30)
			continue
		if siege.boss.counter_open():
			counters += 1
			var keys: Array = siege.boss.counter.duplicate()
			await frames(key_gap)
			while siege.boss.counter_open() and siege.boss.counter_at < siege.boss.counter.size():
				await press(int(siege.boss.counter[siege.boss.counter_at]))
			if siege.boss.state == "breach":
				interrupts += 1
			continue
		if siege.can_type():
			await frames(key_gap)
			if not siege.can_type() or siege.boss.counter_open() or siege.picking or siege.ending != "":
				continue
			if siege.picked < 0 and siege.bonus_open:
				# The gold row: most hands take it; a slip costs only the bonus.
				for i in range(siege.bonus_code.size()):
					if not siege.bonus_open or siege.picked >= 0:
						break
					await press(int(siege.bonus_code[siege.bonus_at]))
				continue
			# A player glances at the field: a hard one close calls for a single-target card, a crowd for a blast.
			var k: int = randi() % 2
			var want_single: bool = siege.hard_near()
			for n in range(2):
				var single: bool = siege.SINGLE.has(str(siege.cards[n].form))
				if single == want_single:
					k = n
			if siege.picked < 0:
				await press(int(siege.cards[k].code[0]))
			while siege.picked >= 0 and siege.code_at < siege.code.size() and not siege.boss.counter_open() and not siege.picking and siege.ending == "":
				await press(int(siege.code[siege.code_at]))
			continue
		await process_frame
	print("RUN_DONE")
	quit(0)
