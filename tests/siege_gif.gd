extends SceneTree
# Core Siege, played through once at a human pace for a video: every form in turn, picked from the two
# strings, keys a beat apart, the gold bonus keys taken.
# Usage: --write-movie build/lever/siege.avi --script res://tests/siege_demo.gd -- [form,form,...]
const KEY_GAP := 9  # frames between keys
var game: Control
var siege: Node2D

func _init() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func play(k: int) -> void:
	siege.key(int(siege.cards[k].code[0]))
	await frames(KEY_GAP)
	while siege.picked >= 0 and siege.code_at < siege.code.size():
		siege.key(int(siege.code[siege.code_at]))
		await frames(KEY_GAP)
	await frames(6)
	# The gold row under the next strings.
	while siege.bonus_open and siege.picked < 0:
		siege.key(int(siege.bonus_code[siege.bonus_at]))
		await frames(KEY_GAP)

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.apply_language("en", false)
	game.saved = {}
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	await frames(4)
	game.start_siege()
	siege = game.siege
	var forms: Array = siege.ORDER.duplicate()
	if OS.get_cmdline_user_args().size() > 0:
		forms = Array(OS.get_cmdline_user_args()[0].split(","))
	game.protocol_ui.meta.siege_tips = ["bonus", "counter", "elite", "pick", "tier"]
	game.sim.siege_extra = 34
	siege.pool = siege.ORDER.duplicate()
	siege.queue = forms.duplicate()
	await frames(200)
	for kind in forms:
		while not (siege.can_type() and siege.picked < 0):
			await process_frame
		await frames(24)
		var k: int = 0
		for n in range(siege.cards.size()):
			if str(siege.cards[n].form) == kind:
				k = n
		await play(k)
		print("DEMO ", kind, " tier ", siege.shot_tier)
	await frames(90)
	quit(0)
