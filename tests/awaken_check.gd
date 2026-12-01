extends SceneTree
# Third-star awakenings (TODO 358), chapters 1-2 so far. Each one only at three stars, only on
# its own body. Pure sim, saves untouched. Run: --headless --path . -s res://tests/awaken_check.gd
const Combat = preload("res://scripts/combat.gd")
const BodyArsenal = preload("res://scripts/body_arsenal.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("AWAKE_FAIL ", message)

func fresh(stage: int) -> Combat:
	var c := Combat.new()
	c.start_new(4262026)
	c.stage = stage
	c.mode = "wave"
	for i in range(30):
		c.spawn_enemy(1)
	return c

func arm(c: Combat, s: int, k: int, stars: int) -> void:
	c.bodies[s] |= 1 << k
	c.body_stars["%d:%d" % [s, k]] = stars

func fire(c: Combat, s: int, k: int) -> void:
	c.in_step = true
	c.fire_body_once(s, k, c.enemies[0])
	c.in_step = false

func run() -> void:
	# 0:0 Relay Lock: its missiles swerve without the usual limit.
	var a := fresh(0)
	arm(a, 0, 0, 3)
	fire(a, 0, 0)
	check(a.shots.size() > 0 and a.shots.all(func(p): return bool(p.get("relay", false))), "west rooftop's missiles carry the relay lock")
	var p: Dictionary = a.shots[0]
	p.turns = 99
	check(not a.retarget_shot(p).is_empty(), "a relay missile still swerves after the usual limit")
	var a2 := fresh(0)
	arm(a2, 0, 0, 2)
	fire(a2, 0, 0)
	check(not a2.shots.any(func(q): return bool(q.get("relay", false))), "no relay below three stars")
	# 0:1 City Alarm: the salvo sounds it.
	var b := fresh(0)
	arm(b, 0, 1, 3)
	fire(b, 0, 1)
	check(b.city_alarm_t > 2.9, "the tower's salvo sounds the city alarm")
	# 0:2 Bedrock Resonance: its quake pins what it hits.
	var q := fresh(0)
	arm(q, 0, 2, 3)
	fire(q, 0, 2)
	var quake: Array = q.wells.filter(func(w): return str(w.kind) == "quake")
	check(quake.size() == 1 and float(quake[0].pin) > 0.0, "east rooftop's quake pins")
	# 1:0 Spring Tide and 1:1 Kessler: on their own bodies only.
	check(fresh(1).awake(1, 0) == false, "not awake without stars")
	var t := fresh(1)
	arm(t, 1, 0, 3)
	check(t.awake(1, 0) and not t.awake(1, 3), "the Moon wakes at three stars; a body with no awakening never does")
	# 1:1 Kessler Cascade: a kill keeps the ring up longer, never past twice.
	var k := fresh(1)
	arm(k, 1, 1, 3)
	fire(k, 1, 1)
	var ring: Dictionary = k.arsenal.filter(func(x): return str(x.kind) == "kessler")[0]
	var e: Dictionary = k.enemies[1]
	e.pos = Vector2(ring.pos) + Vector2(float(ring.radius), 0)
	e.hp = 0.001
	e.members = 1
	k.build_grid()
	ring.age = 1.0
	BodyArsenal.kessler(k, ring)
	check(float(ring.dur) > 4.0 and float(ring.dur) <= 8.0, "a shredded threat keeps the debris ring up longer (%.2f)" % float(ring.dur))
	# 1:2 Induction Net: what the pulse locks takes more from every gun.
	var n := fresh(1)
	arm(n, 1, 2, 3)
	fire(n, 1, 2)
	var pulse: Dictionary = n.arsenal.filter(func(x): return str(x.kind) == "induction")[0]
	pulse.age = 1.0
	n.build_grid()
	BodyArsenal.induction(n, pulse)
	check(n.enemies.any(func(x): return x.has("ind_t")), "the pulse marks the threats it locks")
	var marked: Dictionary = n.enemies.filter(func(x): return x.has("ind_t") and not bool(x.dead))[0]
	marked.hp = 1e12
	var plain: Dictionary = n.enemies.filter(func(x): return not x.has("ind_t") and not bool(x.dead))[0]
	plain.hp = 1e12
	var hit_marked: float = n.apply_damage(marked, 100.0, 1, 0)
	var hit_plain: float = n.apply_damage(plain, 100.0, 1, 0)
	check(hit_marked > hit_plain * 1.2, "a marked threat takes about a quarter more (%.1f vs %.1f)" % [hit_marked, hit_plain])
	# Chapter 3. Mercury (2:0) is checked where its bomblets land; Venus (2:1) corrodes.
	var v := fresh(2)
	arm(v, 2, 1, 3)
	var shielded: Dictionary = v.enemies[0]
	shielded.shield = 100.0
	v.corrode(shielded)
	check(float(shielded.shield) == 50.0 and shielded.has("acid_t"), "Venus's acid halves the shield and softens the armour")
	# Mars (2:2): every fifth shower brings Phobos.
	var m := fresh(2)
	arm(m, 2, 2, 3)
	for i in range(5):
		fire(m, 2, 2)
	check(m.wells.filter(func(w): return bool(w.get("phobos", false))).size() == 1, "the fifth shower brings Phobos down")
	# Vesta (2:3): the mining boost is a kill reward multiplier.
	var ve := fresh(2)
	arm(ve, 2, 3, 3)
	var plain_kill: float = ve.member_reward()
	ve.mining_boost = 1.2
	var e1: Dictionary = ve.enemies[2]
	e1.members = 1
	var money0: float = ve.money
	ve.apply_damage(e1, 1e30, 1, 2)
	ve.mining_boost = 1.0
	check(ve.money - money0 >= plain_kill * 1.19, "Vesta's kills pay a fifth more")
	# Dyson sphere (2:4): the coronal flare strikes every threat.
	var d := fresh(2)
	arm(d, 2, 4, 3)
	var hp_before: float = 0.0
	for x in d.enemies: hp_before += float(x.hp) + float(x.members) * float(x.unit_hp)
	d.coronal_flare()
	var hp_after: float = 0.0
	for x in d.enemies: hp_after += float(x.hp) + float(x.members) * float(x.unit_hp)
	check(hp_after < hp_before, "the coronal flare damages the field")
	# Chapter 4. Jupiter (3:0): its wells carry the Great Red Spot.
	var j := fresh(3)
	arm(j, 3, 0, 3)
	fire(j, 3, 0)
	check(bool(j.wells[0].get("spot", false)), "Jupiter's well carries the Great Red Spot")
	# Saturn (3:1): the Cassini gap cuts a weak threat down.
	var sa := fresh(3)
	arm(sa, 3, 1, 3)
	var weak: Dictionary = sa.enemies[3]
	weak.members = 1
	weak.hp = float(weak.unit_hp) * .1
	var at: Vector2 = sa.body_position(3, 1)
	weak.pos = at + Vector2.from_angle(sa.elapsed * .8) * 100.0
	sa.cassini(at, 240.0, 3)
	check(bool(weak.dead), "a weak threat in the Cassini gap is cut down")
	# Pluto (3:4): wrapped threats stay slower.
	var pl := fresh(3)
	var slow_e: Dictionary = pl.enemies[4]
	var pace0: float = pl.enemy_rate(slow_e)
	slow_e.bola_lock = true
	check(pl.enemy_rate(slow_e) < pace0 * .85, "a bola-locked threat moves slower")
	# Chapter 5. Voyager (4:0): a marked threat bursts as it dies.
	var gr := fresh(4)
	var victim: Dictionary = gr.enemies[0]
	var nearby: Dictionary = gr.enemies[1]
	nearby.pos = Vector2(victim.pos) + Vector2(30, 0)
	nearby.hp = 1e12
	var hp_near: float = float(nearby.hp)
	gr.golden_marks[int(victim.id)] = 500.0
	victim.dead = true
	gr.golden_bursts()
	check(float(nearby.hp) < hp_near and gr.golden_marks.is_empty(), "a golden-marked threat bursts on the ones beside it")
	# Sedna (4:1): its quake freezes.
	var se := fresh(4)
	arm(se, 4, 1, 3)
	fire(se, 4, 1)
	check(bool(se.wells.filter(func(w): return str(w.kind) == "quake")[0].get("freeze", false)), "Sedna's quake freezes")
	# Hale-Bopp (4:2): each meteor drags a burning tail.
	var hb := fresh(4)
	arm(hb, 4, 2, 3)
	fire(hb, 4, 2)
	check(hb.wells.filter(func(w): return bool(w.get("tail", false))).size() >= 6, "each of the comet's meteors leaves a tail")
	# Oort nuclei (4:4): over many casts some extra nuclei come in from off-screen.
	var oo := fresh(4)
	arm(oo, 4, 4, 3)
	for i in range(40):
		fire(oo, 4, 4)
	check(oo.shots.any(func(p): return bool(p.get("called", false))), "the Oort array calls in extra nuclei")
	# Chapter 6. Barnard (5:2): its missiles carry proper motion.
	var ba := fresh(5)
	arm(ba, 5, 2, 3)
	fire(ba, 5, 2)
	check(ba.shots.size() > 0 and ba.shots.all(func(p): return bool(p.get("proper", false))), "Barnard's missiles carry proper motion")
	# Vega (5:3): gather pulls a threat's whole line toward the net.
	var vg := fresh(5)
	var g: Dictionary = vg.enemies[0]
	var spot: Vector2 = Vector2(g.pos) + Vector2(100, 0)
	vg.gather(g, spot, .8)
	check(Vector2(g.pos).distance_to(spot) < 25.0, "the Magpie Bridge gathers threats to the net")
	# Arcturus (5:4): guns near its shocks fire faster.
	var ar := fresh(5)
	arm(ar, 5, 4, 3)
	arm(ar, 5, 0, 0)
	ar.enemies[0].pos = ar.body_position(5, 0)
	fire(ar, 5, 4)
	check(ar.halo_rate(5, 0) > 1.0 or ar.halo_rate(5, 4) > 1.0, "Arcturus's halo speeds a gun near the shocks")
	# Chapter 7. Betelgeuse (6:0): the tenth quake goes supernova.
	var bt := fresh(6)
	arm(bt, 6, 0, 3)
	for i in range(10):
		fire(bt, 6, 0)
	check(bt.wells.any(func(w): return str(w.kind) == "quake" and float(w.radius) >= 270.0), "the tenth quake goes supernova")
	# The Crab (6:1): a perfect train doubles the next.
	var cr := fresh(6)
	arm(cr, 6, 1, 3)
	cr.pulse_bonus = true
	fire(cr, 6, 1)
	var train: Array = cr.arsenal.filter(func(x): return str(x.kind) == "pulsetrain")
	check(train.size() == 1 and not cr.pulse_bonus, "a perfect train's bonus is spent on the next one")
	# LMC (6:3): its shower carries a pull.
	var lm := fresh(6)
	arm(lm, 6, 3, 3)
	fire(lm, 6, 3)
	check(lm.wells.any(func(w): return float(w.get("pull", 0.0)) > 0.0), "the Magellanic shower pulls")
	# SMC (6:4) and Andromeda (7:0): their missiles carry their marks.
	var sm := fresh(6)
	arm(sm, 6, 4, 3)
	fire(sm, 6, 4)
	check(sm.shots.all(func(p): return bool(p.get("stream", false))), "the SMC's missiles leave star streams")
	# Sgr A* (6:5): an ordinary threat at the heart is gone.
	var bh := fresh(6)
	arm(bh, 6, 5, 3)
	fire(bh, 6, 5)
	var heart: Dictionary = bh.enemies[0]
	heart.pos = Vector2(bh.wells[0].pos)
	heart.elite = false
	bh.update_wells(.25)
	check(bool(heart.dead), "the event horizon takes an ordinary threat at the heart")
	# Chapter 8. Triangulum (7:1): three directions.
	var tr := fresh(7)
	arm(tr, 7, 1, 3)
	var strikes := [0]
	tr.body_strike.connect(func(_a, _b, _c, _d, _e, _f, _g): strikes[0] += 1)
	fire(tr, 7, 1)
	check(strikes[0] >= 3, "the wavefront goes three ways")
	# Coma (7:3): the dark matter halo makes threats take more.
	var co := fresh(7)
	var exposed: Dictionary = co.enemies[0]
	exposed.hp = 1e12
	var normal_e: Dictionary = co.enemies[1]
	normal_e.hp = 1e12
	exposed.dm_t = 5.0
	check(co.apply_damage(exposed, 100.0, 1, 0) > co.apply_damage(normal_e, 100.0, 1, 0) * 1.3, "the dark matter halo leaves threats exposed")
	# Great Attractor (7:4): every threat is pulled toward the new well.
	var ga := fresh(7)
	arm(ga, 7, 4, 3)
	var far: Dictionary = ga.enemies[5]
	var before_d: float = Vector2(far.pos).distance_to(ga.enemies[0].pos)
	fire(ga, 7, 4)
	check(Vector2(far.pos).distance_to(ga.wells[0].pos) < before_d + 1.0, "the Great Attractor pulls the field in")
	# Laniakea (7:5): its quakes carry the cosmic flow.
	var la := fresh(7)
	arm(la, 7, 5, 3)
	fire(la, 7, 5)
	check(bool(la.wells.filter(func(w): return str(w.kind) == "quake")[0].get("flow", false)), "Laniakea's quakes push threats back")
	# Chapter 9. Sloan wall (8:0): a longer wall, and held threats take more.
	var sw := fresh(8)
	arm(sw, 8, 0, 3)
	fire(sw, 8, 0)
	var wl: Array = sw.arsenal.filter(func(x): return str(x.kind) == "wall")
	check(wl.size() == 1 and float(wl[0].dur) > 4.0, "the reinforced wall stands longer")
	var held: Dictionary = sw.enemies[0]
	held.hp = 1e12
	var free_e: Dictionary = sw.enemies[1]
	free_e.hp = 1e12
	held.wall_t = .5
	check(sw.apply_damage(held, 100.0, 1, 0) > sw.apply_damage(free_e, 100.0, 1, 0) * 1.2, "a threat at the wall takes more")
	# Cold spot (8:4) and the ninth dimension (9:4) mark their wells.
	var cs := fresh(8)
	arm(cs, 8, 4, 3)
	fire(cs, 8, 4)
	check(bool(cs.wells[0].get("supervoid", false)), "the cold spot's well is a supervoid")
	var sv: Dictionary = cs.enemies[0]
	sv.pos = Vector2(cs.wells[0].pos)
	sv.shield = 50.0
	cs.update_wells(.25)
	check(float(sv.shield) == 0.0, "the supervoid strips shields")
	var nd := fresh(9)
	arm(nd, 9, 4, 3)
	fire(nd, 9, 4)
	var cur: Dictionary = nd.enemies[0]
	cur.elite = false
	cur.age = 50.0
	cur.lifetime = 999.0
	cur.pos = Vector2(nd.wells[0].pos)
	nd.update_wells(.25)
	check(float(cur.age) == 0.0, "the curled dimension sends a threat back to its start")
	# Bootes void (8:5): its meteors mark their kills not to split.
	var bv := fresh(8)
	arm(bv, 8, 5, 3)
	fire(bv, 8, 5)
	check(bv.wells.filter(func(w): return str(w.kind) == "meteor").all(func(w): return bool(w.get("void", false))), "the void's meteors carry nothingness")
	# CMB (8:3): the ring sets off the four corners.
	var cm := fresh(8)
	arm(cm, 8, 3, 3)
	var bursts := [0]
	cm.shell_burst.connect(func(_a, _b, _c, _d): bursts[0] += 1)
	fire(cm, 8, 3)
	check(bursts[0] >= 4, "isotropy blasts the four corners")
	# Chapter 10. Eighth dimension (9:3): the wavefront comes back twice.
	var ed := fresh(9)
	arm(ed, 9, 3, 3)
	fire(ed, 9, 3)
	check(ed.star_echoes.size() >= 2, "the string's wave queues its rebounds")
	print("AWAKE checks=", checks, " failures=", failures)
	quit()
