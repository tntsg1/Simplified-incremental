extends SceneTree
# TODO 417 step 1: zones within a chapter. With auto push off a held wave runs again; on, the next
# comes. A wave is open once the one before was held; earlier chapters are open whole; travel goes
# there; the record survives a save. Headless.
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("ZONE ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var c := Combat.new()
	c.start_new(9)
	c.stage = 2
	c.wave = 3
	c.zone_max = {"2": 3}
	c.mode = "intermission"
	c.mode_time = 999.0
	c.auto_push = false
	c.Campaign.advance_phase(c)
	check(c.wave == 3 and c.mode == "wave", "auto push off: wave 3 runs again")
	c.mode = "intermission"
	c.mode_time = 999.0
	c.auto_push = true
	c.Campaign.advance_phase(c)
	check(c.wave == 4 and c.mode == "wave", "auto push on: on to wave 4")
	check(c.zone_open(2, 4) and not c.zone_open(2, 5), "held up to 3: wave 4 open, wave 5 not")
	check(c.zone_open(1, 11) and not c.zone_open(3, 1), "an earlier chapter is open whole; a later one is not")
	check(c.travel_wave(2) and c.wave == 2 and c.mode == "wave", "travel back to wave 2")
	check(not c.travel_wave(7), "cannot travel to a wave not yet open")
	c.zone_max = {"2": 10}
	check(c.travel_wave(11) and c.mode == "boss", "wave 10 held: the colossus is open")
	c.mode = "intermission"
	c.wave = 10
	c.mode_time = 999.0
	c.auto_push = false
	c.Campaign.advance_phase(c)
	check(c.mode == "wave" and c.wave == 10, "farming wave 10 does not start the colossus")
	# Across scales: back to chapter 2, the furthest reached stays open; an old colossus pays and
	# the zone runs on; then home again.
	c.stage = 3
	c.wave = 6
	c.zone_max = {"3": 5}
	c.mode = "wave"
	check(c.travel_zone(1, 4) and c.stage == 1 and c.wave == 4 and c.home() == 3, "jump back to chapter 2 wave 4; the furthest reached is still chapter 4")
	check(c.zone_open(3, 6) and not c.zone_open(3, 7) and c.zone_open(2, 11), "from there: chapter 4 up to wave 6, chapter 3 whole")
	c.travel_zone(1, 11)
	var cash: float = c.money
	c.finish_boss()
	check(c.stage == 1 and c.mode == "intermission" and c.money > cash, "an earlier colossus down: its bounty, no jump forward")
	check(c.travel_zone(3, 6) and c.stage == 3 and c.wave == 6, "and home to chapter 4 wave 6")
	var data: Dictionary = {"civ": Civ.save(c)}
	c.zone_max = {}
	c.auto_push = true
	Civ.load_from(c, data)
	check(int(c.zone_max.get("3", 0)) == 5 and not c.auto_push, "zones survive a save; no auto push for players")
	print("ZONE failures=%d" % failures)
	quit()
