extends SceneTree
# The gold bonus row (TODO 346): the next key filled gold, the waiting ones dark with a thin gold edge.
# Saves off. Run: --path . --position 5000,5000 -s res://tests/gold_keys_shot.gd -- <out.png>
var game: Control
func _initialize() -> void:
	call_deferred("run")
func frames(n: int) -> void:
	for i in n: await process_frame
func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await frames(3)
	game.start_siege()
	var siege = game.siege
	for i in 60 * 60:
		await process_frame
		if siege.picking:
			while siege.pick_clock < .6: await process_frame
			siege.key(2)
			while siege.picking: await process_frame
		if siege.bonus_open and siege.bonus_at == 0:
			break
		if siege.can_type() and not siege.bonus_open and not siege.boss.counter_open():
			if siege.picked < 0:
				siege.key(int(siege.cards[0].code[0]))
			elif siege.code_at < siege.code.size():
				siege.key(int(siege.code[siege.code_at]))
			await frames(3)
	await frames(10)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var at: Vector2 = siege.get_global_transform_with_canvas() * (siege.core() + Vector2(0.0, -siege.CODE_OVER + siege.GOLD_BELOW))
	at = game.cockpit.glass_unmap(at) if game.cockpit.has_method("glass_unmap") else at
	var r := Rect2i(Vector2i(at) - Vector2i(260, 140), Vector2i(520, 220)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var err := img.get_region(r).save_png(OS.get_cmdline_user_args()[0])
	print("GOLD_SAVE ", err, " ", r)
	print("GOLD_SHOT bonus_open=", siege.bonus_open, " keys=", siege.bonus_code, " at=", at)
	quit()
