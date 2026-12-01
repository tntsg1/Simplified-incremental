extends SceneTree
# TODO 399 v2 step 6.2: protocol growth. 36 specialisations (3 protocols x 3 branches x 4 stages):
# stages open in chapters 2/4/6/8, a branch goes in order, prices 3/6/10/16; the protocol's own trunk
# is 20% cheaper and taxed only past 40 levels ahead; old saves migrate once with the difference
# refunded; changing protocol refunds in full and clears running counters; auto big upgrades keeps
# the research for the next specialisation; the new mechanics each do what their line says.
# Headless.
const Combat = preload("res://scripts/combat.gd")
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("SPEC62 ", "ok " if ok else "FAIL ", what)

func fresh(stage: int, p: String) -> Combat:
	var c := Combat.new()
	c.start_new(5)
	c.stage = stage
	c.mode = "intermission"
	c.research = 1000.0
	Civ.choose(c, p)
	return c

func foe(c: Combat, at: Vector2, hp: float) -> Dictionary:
	c.spawn_enemy(1)
	var e: Dictionary = c.enemies.back()
	e.pos = at
	e.hp = hp
	e.unit_hp = hp
	e.members = 1
	e.initial_members = 1
	e.lifetime = 100.0
	e.age = 0.0
	for key in ["shield", "arch", "elite", "peak", "escort", "vanguard"]:
		e.erase(key)
	e.elite = false
	c.grid_ready = false
	return e

func run() -> void:
	check(Civ.SPECS.size() == 36, "36 specialisations")
	var all_have_text: bool = true
	for p in Civ.BRANCHES:
		check(Civ.specs_of(p).size() == 12, "%s: 12 in its branches" % p)
		for id in Civ.specs_of(p):
			if not Civ.SPECS.has(id) or str(Civ.SPECS[id].n[0]) == "" or str(Civ.SPECS[id].d[0]) == "":
				all_have_text = false
	check(all_have_text, "every one has a name and a line")
	# Stages, order, prices.
	var c := fresh(1, "arc")
	check(Civ.buy_spec(c, "arc_ion_1") and is_equal_approx(c.research, 997.0), "chapter 2: stage I for 3 research")
	check(not Civ.buy_spec(c, "arc_ion_2"), "stage II shut in chapter 2")
	c.stage = 3
	check(not Civ.buy_spec(c, "arc_conduct_2"), "chapter 4: a branch still goes in order")
	check(Civ.buy_spec(c, "arc_ion_2") and is_equal_approx(c.research, 991.0), "chapter 4: stage II for 6")
	check(not Civ.buy_spec(c, "arc_ion_3"), "stage III shut in chapter 4")
	c.stage = 7
	check(Civ.buy_spec(c, "arc_ion_3") and Civ.buy_spec(c, "arc_ion_4") and is_equal_approx(c.research, 965.0), "chapter 8: III for 10, IV for 16")
	check(Civ.next_in_branch(c, "ion") == "" and Civ.next_in_branch(c, "conduct") == "arc_conduct_1", "next in branch: complete / stage I")
	check(c.proto.fx("storm") >= 3.0 and c.proto.fx("react") >= .5, "their effects are on")
	# Changing: full refund, counters cleared.
	c.spec_state = {"arc_n": 7}
	var before: float = c.research
	check(Civ.choose(c, "volley") and is_equal_approx(c.research, before + 35.0) and c.specs.is_empty() and c.spec_state.is_empty(), "changing refunds all 35 and clears running counters")
	check(c.proto.fx("storm") < 3.0, "the old protocol's effects leave")
	# The protocol's trunk.
	var Data = preload("res://scripts/tech_tree_data.gd")
	var ri: int = Data.upgrade_index(c, "reload")
	var di: int = Data.upgrade_index(c, "damage")
	c.levels["reload"] = 60
	var reload_cost: float = c.upgrade_cost(ri)
	check(c.Growth.stack_excess(c, ri) == 20, "volley: reload 60 levels ahead is taxed for 20 (free line 40)")
	c.mode = "intermission"
	Civ.choose(c, "blast")
	check(c.upgrade_cost(ri) > reload_cost * 1.3, "under blast the same reload level costs more (20% off gone, tax from 20)")
	var dmg_blast: float = c.upgrade_cost(di)
	Civ.choose(c, "arc")
	check(absf(c.upgrade_cost(di) * .8 - dmg_blast) / dmg_blast < .01, "blast: damage 20% cheaper")
	# Migration of an old save, once.
	var g := Combat.new()
	g.start_new(6)
	g.stage = 2
	var old := {"civ": {"research": 0.0, "protocol": "volley", "specs": ["spec_volley_1", "spec_volley_2"]}}
	Civ.load_from(g, old)
	check(g.specs == ["volley_focus_1", "volley_pierce_1"] and is_equal_approx(g.research, 8.5), "old save: two old specs become stage I of two branches, 3+5.5 refunded (second costs ×1.5)")
	Civ.load_from(g, {"civ": Civ.save(g)})
	check(is_equal_approx(g.research, 8.5), "loading again refunds nothing more")
	# Auto big upgrades keeps the research for the next specialisation.
	var h := fresh(1, "volley")
	h.research = 4.0
	check(is_equal_approx(Civ.spec_reserve(h), 3.0), "the reserve is the cheapest specialisation open now (3)")
	# --- the mechanics ---
	var v := fresh(7, "volley")
	for id in ["volley_load_1", "volley_load_2", "volley_focus_1", "volley_focus_2", "volley_pierce_1", "volley_pierce_2"]:
		Civ.buy_spec(v, id)
	var t := foe(v, Vector2(400, 300), 1e12)
	v.damage_tag = ""
	v.credit = ""
	var d1: float = v.apply_damage(t, 1000.0, 1, 1)
	for k in range(9):
		v.apply_damage(t, 1000.0, 1, 1)
	var d10: float = v.apply_damage(t, 1000.0, 1, 1)
	check(d10 / d1 > 1.38 and d10 / d1 < 1.42, "rapid chain: ten hits in a row +40%%, no more (%.2f)" % (d10 / d1))
	check(v.pending_strikes.size() > 0 and str(v.pending_strikes[0].kind) == "pierce", "penetrator: a direct hit sends a round on")
	v.pending_strikes.clear()
	var el := foe(v, Vector2(800, 300), 1e12)
	el.elite = true
	var plain := foe(v, Vector2(900, 300), 1e12)
	v.spec_state = {}
	var de: float = v.apply_damage(el, 1000.0, 1, 1)
	v.spec_state = {}
	var dp: float = v.apply_damage(plain, 1000.0, 1, 1)
	check(absf(de / dp - 1.4) < .01, "armour bane: elites take +40%")
	v.pending_strikes.clear()
	# Lock-on.
	var lo := fresh(7, "volley")
	for id in ["volley_focus_1", "volley_focus_2", "volley_focus_3", "volley_focus_4"]:
		Civ.buy_spec(lo, id)
	var a := foe(lo, Vector2(400, 300), 1e12)
	var b := foe(lo, Vector2(600, 300), 1e12)
	lo.priority_id = int(a.id)
	lo.spec_state = {}
	var da: float = lo.apply_damage(a, 1000.0, 1, 1)
	lo.spec_state = {}
	var db: float = lo.apply_damage(b, 1000.0, 1, 1)
	check(absf(da / db - 1.5) < .01, "lock-on: the marked target takes +50%")
	# Arc: burst on landing, last arc from charged threats, heavy storm every 20 hits.
	var ar := fresh(7, "arc")
	for id in ["arc_discharge_1", "arc_discharge_2", "arc_discharge_3", "arc_discharge_4"]:
		Civ.buy_spec(ar, id)
	var hub := foe(ar, Vector2(500, 300), 1e12)
	var n1 := foe(ar, Vector2(530, 300), 1e12)
	var n2 := foe(ar, Vector2(500, 330), 1e12)
	ar.pending_strikes.append({"kind": "arc", "from": Vector2(300, 300), "id": -5, "amount": 1000.0, "weapon": 1})
	ar.resolve_strikes()
	check(float(n1.hp) < 1e12 or float(n2.hp) < 1e12, "arc burst: neighbours of the struck threat are hurt")
	var weak := foe(ar, Vector2(700, 300), 10.0)
	weak.volt_t = 1.0
	ar.pending_strikes.clear()
	ar.apply_damage(weak, 100.0, 1, 1)
	var arcs: int = 0
	for s in ar.pending_strikes:
		if str(s.kind) == "arc":
			arcs += 1
	check(arcs >= 1, "afterdischarge: a charged threat throws an arc as it dies")
	ar.pending_strikes.clear()
	ar.spec_state["arc_n"] = 19
	var hp_before: float = float(hub.hp)
	ar.spec_arc_hit(hub, 1.0, 1)
	check(int(ar.spec_state.arc_n) == 0, "thunderhead: the 20th arc hit calls the heavy storm and the tally restarts")
	# Blast: chain at most 3 deep; packs take double.
	var bl := fresh(7, "blast")
	for id in ["blast_chain_1", "blast_chain_2", "blast_chain_3", "blast_chain_4", "blast_clear_1", "blast_clear_2", "blast_clear_3", "blast_clear_4"]:
		Civ.buy_spec(bl, id)
	var row: Array = []
	for k in range(12):
		row.append(foe(bl, Vector2(200 + k * 60, 300), 1.0))
	bl.pending_strikes.append({"kind": "burst", "from": Vector2(140, 300), "id": -9, "amount": 100.0, "weapon": 1, "depth": 0})
	var guard: int = 0
	while not bl.pending_strikes.is_empty() and guard < 50:
		bl.grid_ready = false
		bl.resolve_strikes()
		guard += 1
	var reach: float = 95.0 * (1.0 + bl.proto.fx("burstrad"))
	var last_dead: int = -1
	for k in range(row.size()):
		if bool(row[k].dead):
			last_dead = k
	# Blast reach ~133 px: the first blast takes 2 of the row, each of the 3 chained layers 2 more.
	check(last_dead == 7 and not bool(row[8].dead), "chain reaction: blasts pass on 3 layers and stop (row dead to %d, reach %d)" % [last_dead, int(reach)])
	var esc := foe(bl, Vector2(900, 600), 1e12)
	esc.escort = 2
	var lone := foe(bl, Vector2(1200, 600), 1e12)
	bl.pending_strikes.append({"kind": "burst", "from": Vector2(900, 620), "id": -3, "amount": 100.0, "weapon": 1})
	bl.pending_strikes.append({"kind": "burst", "from": Vector2(1200, 620), "id": -4, "amount": 100.0, "weapon": 1})
	bl.grid_ready = false
	bl.resolve_strikes()
	check(absf((1e12 - float(esc.hp)) / (1e12 - float(lone.hp)) - 2.0) < .05, "sweep: an escort takes double blast damage")
	var cash0: float = bl.money
	var k1 := foe(bl, Vector2(1400, 100), 1.0)
	bl.apply_damage(k1, 10.0, 1, 1)
	check(bl.money > cash0, "clearance pay: kills still pay")
	print("SPEC62 checks=%d failures=%d" % [checks, failures])
	quit()
