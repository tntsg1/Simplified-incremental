extends SceneTree
# TODO 461 polish: the moon and the station as planetary guns standing in the supply stop's strip (the
# fight strip draws the same chips). Windowed (--position 5000,5000); the save is never touched.
# Args: <out dir> [round index: 1 Earth orbit (default), 2 the inner planets]
var out: String = ""

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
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
	game.seed_value = 11
	game.new_run()
	var r = game.run
	var args: PackedStringArray = OS.get_cmdline_user_args()
	r.round_index = int(args[1]) if args.size() > 1 else 1
	r.bodies = [{"stage": 1, "slot": 0, "level": 3}, {"stage": 1, "slot": 1, "level": 1}]
	r.money = 23
	r.last_pay = {"base": 4, "clean": 1, "interest": 3, "kind": "big", "zone": 2, "crashed": false, "tag": "cash"}
	r.roll_shop()
	game.sim.sync_loadout()
	game.set_phase("shop")
	await wait(3.2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/strip_moon_station.png")
	print("SHOT strip_moon_station")
	# And in the fight: the same two guns on the field and in the strip.
	game.set_phase("map")
	await wait(2.0)
	var until: int = Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < until and game.phase != "fight":
		if is_instance_valid(game.chart) and game.run.chosen < 0:
			game.chart.choose_slot(0)
		await wait(.2)
	await wait(7.0)   # (the assembly brackets that gather round a new gun are gone by then)
	print("BODY_BUILD ", game.field.body_build, " flash ", game.field.body_flash.size())
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/fight_moon_station_r%d.png" % int(r.round_index))
	print("SHOT fight_moon_station")
	quit()
