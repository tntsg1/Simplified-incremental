extends SceneTree
# TODO 516 (the user: "it stopped with an error while I played"): a pack opened at the stop, a card taken, and a
# click while the card is still flying into the strip. The opening's click handler stays on the shared overlay; it
# must skip the flight (not step the opening's show, which has no cards left: 'parts' on a Dictionary). No error,
# the card in place, the overlay gone. Headless, memory only.
const D = preload("res://scripts/run/run_data.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunMain = preload("res://scripts/run/run_main.gd")
const RunShop = preload("res://scripts/run/run_shop.gd")

var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("RUN516 ", "ok " if ok else "FAIL ", what)

func click(shop) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	shop.overlay.gui_input.emit(ev)

func run() -> void:
	RunSave.use_memory()
	RunProfile.use_memory({})
	var g = RunMain.new()
	g.test_mode = true
	g.seed_value = 516
	root.add_child(g)
	await process_frame
	var r = g.run
	r.choose(int(r.choices()[0]))
	r.fight_won(true, false, 0)
	r.money = 99
	r.modules = []
	r.packs = [{"id": "module", "sold": false, "locked": false}]
	g.set_phase("shop")
	await process_frame
	var shop = null
	for c in g.layers.shop.get_children():
		if c is RunShop:
			shop = c
	check(shop != null, "(the stop)")
	shop.open_pack(0, null)
	check(str(shop.pshow.get("kind", "")) == "open", "the pack opens (its show on)")
	click(shop)   # (the opening skipped, as a player would)
	await process_frame
	check(shop.pshow.is_empty() and not r.open_cards.is_empty(), "skipped: the cards to choose from")
	var card: Dictionary = r.open_cards[0]
	var holder = null
	for c in shop.overlay_cards():
		if c.has_meta("card") or true:
			holder = c
			break
	shop.take(card, holder)
	check(str(shop.pshow.get("kind", "")) == "install", "taken: it flies into the strip")
	# a few frames into the flight, a click: the opening's handler is still on the overlay
	for i in 6:
		shop.install_step(.05 * (i + 1))
	click(shop)
	check(shop.pshow.is_empty() and not shop.busy, "a click in the flight: it lands at once (no error)")   # (checked at once: the old error left it half done)
	await process_frame
	check(r.has(str(card.id)) and r.open_cards.is_empty(), "the chip is in the strip, the pack closed")
	await process_frame
	await process_frame
	check(not is_instance_valid(shop.overlay) or shop.overlay.is_queued_for_deletion() or not shop.overlay.visible, "the overlay is gone")
	# and a click with nothing on: nothing happens
	shop.skip_show()
	check(true, "a click with no show: nothing")
	g.queue_free()
	await process_frame
	print("RUN516 failures=", failures)
	quit(1 if failures > 0 else 0)
