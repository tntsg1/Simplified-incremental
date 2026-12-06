extends SceneTree
# Scale-jump refactor step 1 (TODO 399): research and the civilization network — what pays research,
# nodes and their energy, the firepower share, big upgrades paid in research, saves round-trip.
# Run: --headless -s res://tests/civ_check.gd
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("CIV ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var Data = preload("res://scripts/tech_tree_data.gd")
	var c = Combat.new()
	c.start_new(4262026)
	check(c.research == 0.0 and c.nodes.is_empty(), "a new campaign starts with no research and no nodes")
	check(is_equal_approx(Civ.fire_mult(c), 1.0), "no network, no firepower bonus")
	var base_dmg: float = c.damage_multiplier()
	Civ.chapter_cleared(c)
	check(Civ.node_level(c, 0) == 1 and is_equal_approx(c.research, Civ.R_BOSS), "clearing chapter 1 pays research and adds its node")
	check(is_equal_approx(Civ.energy(c), 1.0) and Civ.fire_mult(c) > 1.2, "the city node yields 1 energy, all of it firepower (x%.2f)" % Civ.fire_mult(c))
	var chain = Combat.new()
	chain.start_new(1)
	chain.nodes = {"0": 1, "1": 1}
	check(is_equal_approx(Civ.node_support(chain, 0), 1.1) and is_equal_approx(Civ.energy(chain), 3.1), "the earth node supports the city without changing its saved level")
	chain.nodes["1"] = 3
	check(is_equal_approx(Civ.node_support(chain, 0), 1.2) and Civ.node_level(chain, 0) == 1, "expanding the later node improves support without granting free levels")
	var chain_copy = Combat.new()
	chain_copy.start_new(1)
	check(chain_copy.restore(JSON.parse_string(JSON.stringify(chain.snapshot()))) and is_equal_approx(Civ.energy(chain_copy), Civ.energy(chain)), "node support survives a save without separate state")
	check(c.damage_multiplier() > base_dmg * 1.2, "firepower reaches the damage multiplier")
	check(is_equal_approx(Civ.research_rate(c), 0.0), "before chapter 4 nothing goes to research")
	c.stage = 3
	c.energy_split = [1.0, 1.0, 0.0]
	check(Civ.research_rate(c) > 0.0 and Civ.fire_mult(c) < 1.25 + 0.001, "from chapter 4 the split sends energy to research")
	c.stage = 0
	# A big upgrade is paid in research, never money.
	for key in ["damage", "reload", "crit", "turrets"]:
		c.levels[key] = 12
	check(Data.blockers(c, "twin_mount").is_empty(), "twin mount is open (trunks levelled)")
	c.money = 1e30
	c.research = 1.0
	check(not Data.buy(c, "twin_mount"), "a big upgrade cannot be bought with money alone")
	c.research = 10.0
	var money_before: float = c.money
	var ok: bool = Data.buy(c, "twin_mount")
	check(ok and is_equal_approx(c.research, 10.0 - Data.price(c, "twin_mount")) and c.money == money_before, "it takes its price in research and no money")
	# Node expansion costs money and raises the yield.
	c.money = 1e30
	var e0: float = Civ.energy(c)
	check(Civ.expand(c, 0) and Civ.node_level(c, 0) == 2 and Civ.energy(c) > e0, "a node can be expanded with money")
	check(not Civ.expand(c, 5), "a chapter not cleared has no node to expand")
	# Elites, the pack and the colossus.
	var r0: float = c.research
	Civ.on_kill(c, {"elite": true})
	Civ.on_kill(c, {"peak": true, "elite": true})
	Civ.on_kill(c, {"elite": true, "vanguard": "x", "peak": true})
	check(is_equal_approx(c.research - r0, Civ.R_ELITE + Civ.R_PACK), "elites and the wave-4 pack pay; the vanguard pays on its own")
	c.siege = true
	r0 = c.research
	Civ.earn(c, 5.0)
	check(c.research == r0 and is_equal_approx(Civ.fire_mult(c), 1.0), "Core Siege: no research, no network")
	c.siege = false
	# Saves round-trip.
	c.energy_split = [.5, .3, .2]
	var data: Dictionary = JSON.parse_string(JSON.stringify(c.snapshot()))
	var d = Combat.new()
	d.start_new(1)
	check(d.restore(data), "the save restores")
	check(is_equal_approx(d.research, c.research) and Civ.node_level(d, 0) == 2 and is_equal_approx(float(d.energy_split[2]), .2), "research, nodes and the split come back")
	var old: Dictionary = data.duplicate(true)
	old.erase("civ")
	var e = Combat.new()
	e.start_new(1)
	check(e.restore(old) and e.research == 0.0 and e.nodes.is_empty(), "a save from before the refactor loads with none")
	Civ.challenge_start(e, 3)
	check(Civ.node_level(e, 2) == 1 and Civ.node_level(e, 3) == 0 and e.research == Civ.START_RESEARCH[3], "a replayed chapter 4 starts with three nodes and its research")
	# The main protocol.
	var f = Combat.new()
	f.start_new(2)
	check(not Civ.choose(f, "arc"), "no protocol in chapter 1")
	f.stage = 1
	f.mode = "wave"
	check(Civ.choose(f, "arc") and f.protocol == "arc", "chapter 2: the first protocol can be taken even mid-wave")
	check(not Civ.choose(f, "blast"), "after that, not mid-wave")
	check(is_equal_approx(Data.price(f, "arc_chain"), Data.BIG_RESEARCH.arc_chain * .7), "the chosen line's core big upgrade costs 30% less research")
	f.research = 100.0
	check(not Civ.buy_spec(f, "arc_conduct_2"), "stage II waits for chapter 4")
	check(Civ.buy_spec(f, "arc_conduct_1") and Civ.buy_spec(f, "arc_ion_1"), "two branches' stage I can be bought")
	check(f.proto.fx("hops") >= 2.0 and f.proto.fx("shocked") >= .25, "their effects reach the protocol table")
	check(not Civ.buy_spec(f, "blast_chain_1"), "another protocol's specialisation cannot be bought")
	f.mode = "intermission"
	var before: float = f.research
	check(Civ.choose(f, "blast") and is_equal_approx(f.research, before + 7.5) and f.specs.is_empty(), "changing at a break refunds the specialisations in full")
	check(f.proto.fx("hops") < 2.0, "and their effects leave")
	Civ.buy_spec(f, "blast_chain_1")
	var g = Combat.new()
	g.start_new(3)
	check(g.restore(JSON.parse_string(JSON.stringify(f.snapshot()))) and g.protocol == "blast" and g.specs == ["blast_chain_1"] and g.proto.fx("burstdmg") >= .8, "protocol and specialisations survive a save")
	print("CIV checks=%d failures=%d" % [checks, failures])
	quit()
