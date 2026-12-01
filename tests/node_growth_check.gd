extends SceneTree
# TODO 399 v2 step 6.1: node growth. Milestones (5/10/25/50/100) double a node's yield; at level 10
# each node gains its one ability (city funds, earth research, inner bodies' rate, outer firepower,
# oort autonomy needs, observable ultimate); expanding gets dearer faster than the yield grows; the
# card shows the next breakthrough. Windowed (--position 5000,5000). Args: <out dir>
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("NODE_GROWTH ", "ok " if ok else "FAIL ", what)

func wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	check(absf(Civ.node_yield(0, 5) / Civ.node_yield(0, 4) - 2.5) < .001, "level 5 doubles: ×1.25 for the level, ×2 for the milestone")
	check(absf(Civ.node_yield(0, 6) / Civ.node_yield(0, 5) - 1.25) < .001, "an ordinary level is ×1.25")
	check(Civ.next_milestone(3) == 5 and Civ.next_milestone(5) == 10 and Civ.next_milestone(10) == 25 and Civ.next_milestone(100) == 0, "next breakthrough: 5, 10, 25 ... none after 100")
	var game = load("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	game.tutorials_on = false
	game.wave_reports = false
	root.add_child(game)
	for i in 3: await process_frame
	game.start_challenge(9)
	var sim = game.sim
	await wait(.4)
	var cash: float = sim.proto.mult("cash")
	var ult: float = sim.proto.mult("ult")
	var body: float = sim.proto.mult("bodyrate")
	sim.energy_split = [.5, .3, .2]
	var fire: float = Civ.fire_mult(sim)
	var rate: float = Civ.research_rate(sim) / Civ.energy(sim)
	var c0: float = Civ.node_cost(sim, 0)
	sim.money = 1e40
	for k in range(9):
		for s in [0, 1, 2, 3, 4, 8]:
			Civ.expand(sim, s)
	check(Civ.node_level(sim, 0) == 10 and Civ.has_ability(sim, 0), "nine expansions take the city to level 10, its ability on")
	check(Civ.node_cost(sim, 0) / c0 > Civ.node_yield(0, 10) / Civ.node_yield(0, 1) * .1, "the price climbs with it (×1.45 a level)")
	check(absf(sim.proto.mult("cash") / cash - 1.2) < .02, "city: funds +20%")
	check(absf(sim.proto.mult("ult") / ult - 1.2) < .02, "observable universe: ultimate charges 20% faster")
	check(sim.proto.mult("bodyrate") > body + .1, "inner solar system: bodies fire faster")
	check(absf(Civ.research_boost(sim) - 1.2) < .001 and rate > 0.0, "earth: research +20%")
	check(absf(Civ.module_need(sim, "autowave") - 2.1) < .001, "oort cloud: autonomy needs −30%")
	sim.nodes["3"] = 9
	var fire9: float = Civ.fire_mult(sim)
	sim.nodes["3"] = 10
	check(Civ.fire_mult(sim) > fire9 and fire9 > fire, "outer solar system: the firepower share counts more")
	var data: Dictionary = {"civ": Civ.save(sim)}
	sim.nodes = {}
	Civ.sync(sim)
	Civ.load_from(sim, data)
	check(absf(sim.proto.mult("cash") / cash - 1.2) < .02, "abilities come back with a save")
	# The card, a node short of its next breakthrough.
	sim.nodes["0"] = 8
	Civ.sync(sim)
	game.open_civ_view()
	await wait(1.6)
	game.civ_view.picked = 0
	await wait(.3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/node_card.png")
	print("NODE_GROWTH failures=%d" % failures)
	quit()
