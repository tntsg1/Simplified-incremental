extends SceneTree
# One weapon in the practice room, keyed and fired, with stills at set moments after it goes off. Saves stay off.
# Usage: -- out_prefix form tier seconds,seconds,... [boss or -] [build]
var game: Control
var siege: Node2D

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var form: String = args[1]
	var tier: int = int(args[2])
	var times: Array = Array(args[3].split(",")).map(func(s): return float(s))
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.start_siege_practice()
	siege = game.siege
	siege.practice_rows["form:" + form].pressed.emit()
	await frames(360)
	if args.size() > 4 and args[4] != "-":
		siege.summon(args[4], 5)
		await frames(300)
	while not (siege.can_type() and siege.picked < 0 and siege.phase == "rest"):
		await process_frame
	siege.set_tier(tier)
	var build: bool = args.size() > 5 and args[5] == "build"
	siege.key(int(siege.cards[0].code[0]))
	while siege.picked >= 0 and siege.code_at < siege.code.size():
		await frames(5)
		if build:
			# Each part on its way in, then a beat later.
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%s_build%d.png" % [out, form, siege.code_at])
			await frames(10)
		siege.key(int(siege.code[siege.code_at]))
	if siege.bonus_open:
		for way in siege.bonus_code.duplicate():
			siege.key(int(way))
			await frames(2)
	while siege.phase != "fire":
		await process_frame
	var started: int = Engine.get_process_frames()
	for at in times:
		var worst: float = 0.0
		while Engine.get_process_frames() - started < int(at * 60.0):
			var before: int = Time.get_ticks_usec()
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
		print("WORST %s up to %.2f: %.1f ms a frame" % [form, at, worst])
		await RenderingServer.frame_post_draw
		print("FRAME %s %.2f process %.1f ms" % [form, at, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
		root.get_texture().get_image().save_png("%s_%s_%.2f.png" % [out, form, at])
	print("SHOTS done kills=%d" % int(game.sim.kills))
	quit()
