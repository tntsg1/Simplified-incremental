extends SceneTree
# The eight-constellation star chart's rules: supernova levels stack and climb in price,
# completing a constellation adds its bonus, keystones and head starts land in the run,
# chip / body discounts and the afterglow bonuses apply, old saves load. Saves stay off.
const Protocol = preload("res://scripts/protocol.gd")
const Campaign = preload("res://scripts/campaign.gd")
const Data = preload("res://scripts/tech_tree_data.gd")
var game: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
		print("META_FAIL ", message)

func branch(b: String) -> Array:
	return Protocol.branch_ids(b)

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	var ui = game.protocol_ui
	ui.ensure_meta()
	var meta = ui.meta
	var sim = game.sim

	# Size and shape.
	var shown: int = 0
	for id in Protocol.NODES:
		if Protocol.node_shown(id) and id != "core":
			shown += 1
	check(shown >= 100, "the chart has at least 100 stars (%d)" % shown)
	for b in ["f", "e", "u", "a", "t", "b", "c", "d"]:
		check(branch(b).size() == 14, "constellation %s has 13 stars and a keystone" % b)
		check(Protocol.NODES.has(b + "_nova"), "constellation %s ends in a supernova" % b)
	for id in Protocol.NODES:
		for need in Protocol.NODES[id].req:
			check(Protocol.NODES.has(str(need)), "%s requires a real star" % id)

	# Old saves keep their stars; unknown ids drop.
	meta.apply({"afterglow": 5, "nodes": ["core", "f_dmg1", "e_cash", "gone_star"]})
	check("f_dmg1" in meta.nodes and "e_cash" in meta.nodes and not "gone_star" in meta.nodes, "an old save loads its stars")

	# Supernova: repeatable, price climbs, levels stack in the run, survive a save round trip.
	var all_f: Array = ["core"] + branch("f")
	meta.apply({"afterglow": 100000, "nodes": all_f})
	var base: int = meta.cost("f_nova")
	check(meta.buy("f_nova") and meta.buy("f_nova") and meta.buy("f_nova"), "a supernova can be lit again and again")
	check(meta.level("f_nova") == 3, "three supernova levels")
	check(meta.cost("f_nova") == int(round(base * pow(Protocol.NOVA_GROWTH, 3))), "the supernova price climbs")
	check(meta.run_nodes().count("f_nova") == 3, "the run folds in every supernova level")
	var round_trip = load("res://scripts/meta_store.gd").new()
	round_trip.apply(JSON.parse_string(JSON.stringify(meta.payload())))
	check(round_trip.level("f_nova") == 3, "supernova levels survive a save")
	check(not meta.can_buy("e_nova"), "a supernova waits for its keystone")

	# Completion bonus: firepower complete adds +20% damage on top of its stars.
	sim.proto.reset(meta.run_nodes(), 0)
	var with_all: float = sim.proto.mult("dmg")
	var missing: Array = all_f.duplicate()
	missing.erase("f_key")
	sim.proto.reset(missing, 0)
	var without_key: float = sim.proto.mult("dmg")
	check(Protocol.branch_complete(all_f, "f") and not Protocol.branch_complete(missing, "f"), "completion needs every star")
	check(with_all > without_key * 1.2 * 1.08, "completing firepower adds its bonus (%.3f vs %.3f)" % [with_all, without_key])

	# Keystones and head starts land in the campaign.
	var lit: Array = ["core"] + branch("c") + branch("b") + branch("u")
	meta.apply({"afterglow": 0, "nodes": lit})
	sim.proto.reset(meta.run_nodes(), 0)
	sim.start_new()
	check("ignite" in sim.proto.held and "chill_wave" in sim.proto.held and "conductor" in sim.proto.held, "Prewired starts the run with its three chips")
	check(int(sim.levels.reload) >= 10, "Primed Feed starts Reload up (%d)" % int(sim.levels.reload))
	check(int(sim.levels.get("crit", 0)) == 0, "Critical waits for its chapter")
	check(is_equal_approx(sim.ult_charge, 1.0), "Full Draw starts the ultimate full")
	check(sim.body_converted_at(0, 0), "Sky Drop converts the first celestial body")
	sim.mode = "transition"
	sim.mode_time = 99.0
	Campaign.advance_phase(sim)
	check(sim.stage == 1 and int(sim.levels.get("crit", 0)) >= 8, "Critical opens at its head start (%d)" % int(sim.levels.get("crit", 0)))
	check(sim.body_converted_at(1, 0), "Sky Drop converts each chapter's first body")

	# Discounts.
	var full_price: float = 0.0
	sim.proto.reset(["core"], 0)
	full_price = Data.price(sim, "fuel")
	var body_full: float = sim.body_cost()
	sim.proto.reset(meta.run_nodes(), 0)
	check(Data.price(sim, "fuel") < full_price * 0.7, "Circuit stars cut chip prices")
	check(sim.body_cost() < body_full * 0.65, "Orbital Lease cuts body prices")

	# Afterglow bonuses.
	sim.proto.reset(["core"], 3)
	var boss_plain: int = sim.proto.afterglow_for_boss(4)
	var win_plain: int = sim.proto.afterglow_for_victory()
	meta.apply({"afterglow": 0, "nodes": ["core"] + branch("a")})
	sim.proto.reset(meta.run_nodes(), 3)
	check(sim.proto.afterglow_for_boss(4) > boss_plain * 3, "Afterglow stars multiply boss afterglow (%d vs %d)" % [sim.proto.afterglow_for_boss(4), boss_plain])
	check(sim.proto.afterglow_for_victory() > win_plain * 2, "Morning Star raises victory afterglow")

	# Total price: about a dozen campaigns.
	var total: int = 0
	for id in Protocol.NODES:
		if Protocol.node_shown(id) and not bool(Protocol.NODES[id].get("nova", false)):
			total += int(Protocol.NODES[id].c)
	check(total > 3500 and total < 5500, "the chart costs about twelve campaigns (%d)" % total)
	print("STAR_META checks=", checks, " failures=", failures)
	quit()
