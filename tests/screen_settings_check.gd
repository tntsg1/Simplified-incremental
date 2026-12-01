extends SceneTree
# Screen-effect settings: the three presets set every tube trait, Off leaves the screen flat
# (clicks map straight through), moving one trait reads as Custom, the pause button cycles the
# presets. Saves a shot of the Settings page and of the battle at each preset. Saves and
# preferences stay off (store disabled, test runs protect the real files). Usage: -- <prefix>
var game: Control
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("SCREEN_FAIL ", message)

func _initialize() -> void:
	call_deferred("run")

func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func cast() -> float:
	# Mean red-minus-blue over the frame: a yellow cast reads positive.
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var total: float = 0.0
	var n: int = 0
	for y in range(40, img.get_height() - 40, 23):
		for x in range(40, img.get_width() - 40, 23):
			var px: Color = img.get_pixel(x, y)
			total += px.r - px.b
			n += 1
	return total / maxf(1.0, n)

func frames(n: int) -> void:
	for i in range(n):
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	var keep: Dictionary = game.cockpit.fx.duplicate()
	game.show_title()
	await frames(30)
	var c = game.cockpit
	c.apply_preset("max")
	check(c.preset_name() == "max" and float(c.fx.bend) == 1.0, "Full sets every trait to full")
	c.apply_preset("soft")
	check(c.preset_name() == "soft" and float(c.fx.bend) < 1.0 and float(c.fx.scan) < 1.0, "Soft lowers the traits")
	c.apply_preset("off")
	check(c.preset_name() == "off", "Off is recognised")
	check(c.tone_name() == "mono", "Off also takes the filter back to the original black and white")
	var corner := Vector2(60, 60)
	check(c.glass_map(corner).distance_to(corner) < .01, "Off leaves the screen flat (no bend at the corner)")
	c.fx.scan = .3
	check(c.preset_name() == "custom", "moving one trait reads as Custom")
	c.apply_preset("max")
	check(c.glass_map(corner).distance_to(corner) > 5.0, "Full bends the corner again")
	# The Settings page.
	game.title_screen.open_view("settings", false)
	await frames(20)
	if out != "":
		await shot(out + "_page.png")
	game.title_screen.dismiss_view()
	await frames(20)
	# The battle at each preset.
	game.start_game()
	if is_instance_valid(game.title_screen):
		game.title_screen.hide()
	game.menu = ""
	game.ui.show()
	await frames(60)
	for preset in ["max", "soft", "off"]:
		c.apply_preset(preset)
		await frames(10)
		if out != "":
			await shot("%s_%s.png" % [out, preset])
	# The colour filter: Full keeps the chapter's warm tones, Off and the original filter are
	# neutral (no yellow cast), greyscale has no colour at all.
	c.apply_preset("max")
	await frames(90)
	var warm_cast: float = await cast()
	c.apply_preset("off")
	await frames(90)
	var off_cast: float = await cast()
	c.apply_preset("max")
	c.apply_tone("mono")
	await frames(90)
	var mono_cast: float = await cast()
	if out != "":
		await shot(out + "_mono.png")
	c.apply_tone("gray")
	await frames(30)
	var gray_cast: float = await cast()
	if out != "":
		await shot(out + "_gray.png")
	print("SCREEN cast full=%.4f off=%.4f mono=%.4f gray=%.4f" % [warm_cast, off_cast, mono_cast, gray_cast])
	check(warm_cast > .004, "the chapter tones are warm on Earth")
	check(off_cast < .0025 and mono_cast < .0025, "Off and the original filter leave no yellow cast")
	check(gray_cast < .001, "greyscale has no colour")
	c.apply_tone("chapter")
	# The pause menu's button cycles Full -> Soft -> Off -> Full.
	c.apply_preset("max")
	var order: Array[String] = []
	for i in range(3):
		game.open_pause(true)
		await frames(5)
		var pressed: bool = false
		for b in game.modal.find_children("*", "Button", true, false):
			if str(b.text).begins_with(game.words("屏幕效果：", "Screen effects: ")):
				b.pressed.emit()
				pressed = true
				break
		check(pressed, "the pause menu has the screen-effects button")
		await frames(5)
		order.append(c.preset_name())
	check(order == ["soft", "off", "max"], "the pause button cycles the presets (%s)" % str(order))
	c.apply_tone("chapter")
	var tones: Array[String] = []
	for i in range(3):
		game.open_pause(true)
		await frames(5)
		for b in game.modal.find_children("*", "Button", true, false):
			if str(b.text).begins_with(game.words("当前滤镜：", "Filter: ")):
				b.pressed.emit()
				break
		await frames(5)
		tones.append(c.tone_name())
	check(tones == ["mono", "gray", "chapter"], "the pause filter button cycles the filters (%s)" % str(tones))
	c.fx = keep
	print("SCREEN checks=", checks, " failures=", failures)
	quit(failures)
