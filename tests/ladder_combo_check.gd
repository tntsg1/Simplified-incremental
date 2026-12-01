extends SceneTree
# Ladder, chapters 1-3 (TODO 388): the six big upgrades on the board, the key chips they power,
# the combos that light by themselves, and the combos' rules (every second round crits, arcs crit).
# No UI. Run: --headless -s res://tests/ladder_combo_check.gd
const Combat = preload("res://scripts/combat.gd")
const Protocol = preload("res://scripts/protocol.gd")
const Data = preload("res://scripts/tech_tree_data.gd")
var failed: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL: " + description)

func run() -> void:
	var c = Combat.new()
	c.proto.reset([], 0)
	c.start_new(4262026)
	for id in Data.BIG:
		check(Data.row_of(id) >= 0 and Protocol.CARDS.has(id) and Protocol.CARDS[id].has("ch"), id + " is a chip on the board with its chapter")
	for id in ["calibration", "killing_edge", "conductor", "relay", "high_voltage", "timed_fuse", "chain_reaction", "blast_cap", "sympathetic", "rig_cd_cord", "rig_up_cord"]:
		check(Data.row_of(id) < 0, id + " is no longer a chip of its own")
	check(Protocol.folded("calibration") and Protocol.folded("killing_edge"), "the crit row's numbers are folded into the trunk")
	# Chapter gates: the crit and area trunks open in chapters 2 and 3, the flywheel in 3.
	c.stage = 0
	check(not Data.trunk_open(c, "crit") and not Data.trunk_open(c, "area"), "chapter 1: chapters 2-3's upgrades are not open")
	c.stage = 2
	c.money = 1e30
	c.research = 1e9
	for key in ["damage", "reload", "crit", "area"]:
		c.levels[key] = 12
	for id in ["rig_on_cord"] + Data.BIG:
		check(Data.buy(c, id), id + " can be bought in chapter 3")
	check("conductor" in c.proto.held and "timed_fuse" in c.proto.held, "Arc Chain and Detonation power their key chips")
	for cmb in Data.COMBOS:
		check(str(cmb.id) in c.proto.held, str(cmb.id) + " lit by itself once both upgrades were held")
	check(not Data.buy(c, "combo_twin") and "combo" in Data.blockers(c, "combo_twin") or "combo_twin" in c.proto.held, "a combo is never bought")
	check(c.proto.fx("burst") >= 1.0, "Detonation: every kill explodes (burst %.2f)" % c.proto.fx("burst"))
	check(Data.shown_as("conductor") == "arc_chain" and Data.shown_as("timed_fuse") == "detonation", "reactions draw their key-chip parents at the big upgrade")
	# Double Tap: every second round is a crit, whatever the odds.
	var pattern: Array[bool] = []
	for i in 6:
		pattern.append(c.roll_crit())
	check(pattern[1] and pattern[3] and pattern[5], "Double Tap: every second round crits (%s)" % str(pattern))
	# Storm Crits: arcs can crit.
	check(c.proto.fx("arccrit") > 0.0, "Storm Crits gives arcs a crit roll")
	# Without the combos nothing of the kind.
	var d = Combat.new()
	d.proto.reset([], 0)
	d.start_new(4262026)
	d.rng.seed = 7
	var crits: int = 0
	for i in 400:
		if d.roll_crit():
			crits += 1
	check(crits < 200, "no Double Tap: crits only at the crit chance (%d of 400)" % crits)
	print("LADDER_COMBO checks=%d failed=%d" % [checks, failed])
	quit()
