extends Control
# The network on the battlefield (TODO 399 step 2): a small energy ring under the chapter's name —
# three arcs for firepower / research / autonomy, the energy in the middle — that opens the
# network view when clicked. When a colossus falls, the field draws itself in to the core and a
# node flies from there into the ring (play_join).

const Catalog = preload("res://scripts/catalog.gd")
const DoctrineView = preload("res://scripts/doctrine_view.gd")
const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)
const DIM := Color(.55, .55, .53)
const SPLIT_COLORS: Array[Color] = [Color("ffc94d"), Color(.62, .84, 1.0), Color(.74, .95, .72)]
const R := 29.0
const JOIN := 2.4  # seconds: draw in (0-1.1), node flight (1.1-1.7), ring takes it (1.7-2.4)

var game: Control
var ring_at := Vector2(112, 172)
var join_t: float = -1.0
var join_from := Vector2.ZERO
var join_stage: int = -1
var pulse: float = 0.0
var shown_energy: float = 0.0
var ask_t: float = 0.0
# The next goal (6.3, design v2 rule 5): one line under the ring, the nearest thing worth saving for.
var goal: Dictionary = {}
var goal_t: float = 0.0
var goal_rect := Rect2()
var last_money: float = -1.0
var last_research: float = -1.0
var money_rate: float = 0.0
var hud_tiers: Array = []   # 6.4: breakthroughs seen on the field
var research_rate: float = 0.0

func setup(g: Control) -> void:
	game = g
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_preset(Control.PRESET_FULL_RECT)

func play_join(stage_index: int, from_screen: Vector2) -> void:
	join_t = 0.0
	join_from = from_screen
	join_stage = stage_index

func has_ring() -> bool:
	var sim = game.sim
	return not sim.nodes.is_empty() and not sim.siege and not is_instance_valid(game.civ_view) and sim.mode in ["wave", "boss", "intermission", "transition", "gate"]

func over_ring(p: Vector2) -> bool:
	return has_ring() and p.distance_to(ring_at) < R + 14.0

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size  # the whole screen, whatever the parent's layout
	if join_t >= 0.0:
		join_t += delta
		if join_t >= .9 and join_t - delta < .9:
			# The ring meets the core: a beat of stillness and a punch.
			game.field.hitstop_request = maxf(game.field.hitstop_request, .14)
			game.field.punch = maxf(game.field.punch, 1.2)
			game.audio.sfx("kill_big", 0.0, .8, true)
		if join_t >= 1.7 and pulse <= 0.0 and join_t - delta < 1.7:
			pulse = 1.0
			game.audio.sfx("upgrade", 0.0, 1.2, true)
		if join_t >= JOIN:
			join_t = -1.0
	pulse = maxf(0.0, pulse - delta * 1.6)
	# A campaign continued from an older save (chapter 2 or later, no protocol yet): ask once the fight is up.
	var sim = game.sim
	if game.protocol_prompt and sim.protocol == "" and Civ.protocol_open(sim) and sim.mode in ["wave", "intermission"] and not sim.paused and game.menu == "" and not is_instance_valid(game.doctrine_view) and not is_instance_valid(game.civ_view):
		ask_t += delta
		if ask_t > 1.2:
			ask_t = 0.0
			game.open_doctrine_view()
	else:
		ask_t = 0.0
	shown_energy = lerpf(shown_energy, Civ.energy(game.sim), 1.0 - exp(-delta * 4.0))
	# Income, smoothed over ~10 s from what arrives (spending does not count against it).
	if sim.mode in ["wave", "boss"] and not sim.paused and delta > 0.0:
		if last_money >= 0.0:
			money_rate = lerpf(money_rate, maxf(0.0, sim.money - last_money) / delta, 1.0 - exp(-delta / 10.0))
			research_rate = lerpf(research_rate, maxf(0.0, sim.research - last_research) / delta, 1.0 - exp(-delta / 10.0))
		last_money = sim.money
		last_research = sim.research
	goal_t -= delta
	if goal_t <= 0.0:
		goal_t = .5
		goal = pick_goal()
		var now: Array = [Civ.split_tier(sim, 0), Civ.split_tier(sim, 1), Civ.split_tier(sim, 2)]
		if hud_tiers.size() == 3 and sim.mode in ["wave", "boss", "intermission"] and not is_instance_valid(game.civ_view):
			var names: Array = [game.words("火力", "Firepower"), game.words("研究", "Research"), game.words("自治", "Autonomy")]
			for i in range(2):
				if int(now[i]) > int(hud_tiers[i]):
					pulse = 1.0
					game.show_notice(game.words("%s突破 · 第 %d 级", "%s breakthrough · step %d") % [names[i], int(now[i])])
					game.audio.sfx("upgrade", -2.0, 1.2, true)
		hud_tiers = now
	queue_redraw()

func pick_goal() -> Dictionary:
	# Every candidate: an open big upgrade, the cheapest specialisation to buy, each node's next
	# breakthrough. The one reached soonest at the current income wins; one ready now wins outright.
	var sim = game.sim
	if sim.siege or not sim.mode in ["wave", "boss", "intermission"]:
		return {}
	var Data = preload("res://scripts/tech_tree_data.gd")
	var Protocol = preload("res://scripts/protocol.gd")
	var best: Dictionary = {}
	var best_t: float = INF
	var cands: Array = []
	for id in Data.BIG:
		if Data.owned(sim, id) or not Data.blockers(sim, id).is_empty() or not Protocol.CARDS.has(id):
			continue
		var card: Dictionary = Protocol.CARDS[id]
		cands.append({"kind": "big", "research": Data.uses_research(id), "price": Data.price(sim, id), "name": game.words("大升级 · ", "Big upgrade · ") + game.words(str(card.n[0]), str(card.n[1]))})
	if sim.protocol != "":
		var sid: String = ""
		var sp: float = INF
		for id in Civ.specs_of(sim.protocol):
			if Civ.spec_ready(sim, id) and Civ.spec_price(sim, id) < sp:
				sp = Civ.spec_price(sim, id)
				sid = id
		if sid != "":
			cands.append({"kind": "spec", "research": true, "price": sp, "name": game.words("专精 · ", "Specialisation · ") + game.words(str(Civ.SPECS[sid].n[0]), str(Civ.SPECS[sid].n[1]))})
	for key in sim.nodes:
		var s: int = int(key)
		var lv: int = Civ.node_level(sim, s)
		var m: int = Civ.next_milestone(lv)
		if m <= 0:
			continue
		var cost: float = 0.0
		for l in range(lv, m):
			cost += Civ.node_anchor(sim) * Civ.NODE_COST * pow(Civ.NODE_COST_GROW, l)
		var title: String = TranslationServer.translate(str(sim.catalog.stages[s].title))
		cands.append({"kind": "node", "research": false, "price": cost, "name": game.words("%s节点 Lv.%d · 能源 ×2", "%s node Lv.%d · energy ×2") % [title, m]})
	for g in cands:
		var have: float = sim.research if bool(g.research) else sim.money
		var short: float = float(g.price) - have
		var rate: float = research_rate if bool(g.research) else money_rate
		var t: float = 0.0 if short <= 0.0 else short / maxf(rate, 1e-9)
		if t < best_t:
			best_t = t
			best = g
			best["short"] = short
	# The city has no other permanent goal before its first big upgrades. If the next one is
	# blocked only by a trunk level, show that requirement instead of leaving the HUD blank.
	if best.is_empty() and int(sim.stage) == 0:
		for id in ["twin_mount", "hi_ex"]:
			if Data.owned(sim, id) or Data.blockers(sim, id) != ["level"]:
				continue
			var row: int = Data.row_of(id)
			var key: String = str(Data.ROWS[row].trunk)
			var index: int = Data.upgrade_index(sim, key)
			if index < 0:
				continue
			var card: Dictionary = Protocol.CARDS[id]
			return {"kind": "big", "research": true, "short": 1.0, "requirement": game.words("%s 升至 Lv.%d", "%s to Lv.%d") % [TranslationServer.translate(sim.catalog.upgrades[index].title), Data.need_level(id)], "name": game.words("解锁 · ", "Unlock · ") + game.words(str(card.n[0]), str(card.n[1]))}
	return best

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if over_ring(event.position):
			game.open_civ_view()
			accept_event()
		elif goal_rect.has_point(event.position) and not goal.is_empty():
			# The goal takes you to where it is bought.
			match str(goal.kind):
				"big":
					game.open_shop()
				"spec":
					game.open_doctrine_view()
				"node":
					game.open_civ_view()
			accept_event()

func _has_point(p: Vector2) -> bool:
	return over_ring(p) or (not goal.is_empty() and goal_rect.has_point(p))

func draw_goal(font: Font, at: Vector2) -> void:
	goal_rect = Rect2()
	if goal.is_empty() or join_t >= 0.0 or is_instance_valid(game.civ_view) or is_instance_valid(game.doctrine_view):
		return
	var sim = game.sim
	var short: float = float(goal.get("short", 0.0))
	var lead: String
	if goal.has("requirement"):
		lead = str(goal.requirement)
	elif short <= 0.0:
		lead = game.words("可以买了", "Ready")
	elif bool(goal.research):
		lead = game.words("再 %s 科研", "%s research to go") % Catalog.number(short)
	else:
		lead = game.words("再 $%s", "$%s to go") % Catalog.number(short)
	var head: String = game.words("下一个目标", "NEXT GOAL")
	var gname: String = str(goal.name)
	var hot: bool = goal_rect.has_point(get_local_mouse_position())
	var lw: float = font.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var nw: float = font.get_string_size(gname, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(font, at, head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, .5))
	var ready: bool = short <= 0.0
	var beat: float = .75 + .25 * sin(sim.elapsed * 4.0) if ready else 1.0
	draw_string(font, at + Vector2(0, 24), lead, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(ACCENT, beat))
	draw_string(font, at + Vector2(lw + 10.0, 24), gname, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(INK, .95 if hot else .8))
	goal_rect = Rect2(at + Vector2(-6, -16), Vector2(lw + nw + 22.0, 50.0))
	if hot:
		draw_line(at + Vector2(0, 31), at + Vector2(lw + 10.0 + nw, 31), Color(ACCENT, .6), 1.2, true)

func _draw() -> void:
	var font: Font = game.font
	if join_t >= 0.0:
		draw_join(font)
	draw_goal(font, ring_at + Vector2(-R, 128.0) if has_ring() else Vector2(ring_at.x - R, ring_at.y - 20.0))
	if not has_ring() and join_t < 0.0:
		return
	var sim = game.sim
	var hot: bool = over_ring(get_local_mouse_position())
	var c: Vector2 = ring_at
	var beat: float = .5 + .5 * sin(game.sim.elapsed * TAU * .5)
	var r: float = R * (1.0 + .25 * pulse)
	draw_circle(c, r + 9.0, Color(0, 0, 0, .55))
	draw_circle(c, r + 12.0 + 2.0 * beat, Color(ACCENT, .05 + .04 * beat))
	if pulse > 0.0:
		draw_arc(c, r + 12.0 + 26.0 * (1.0 - pulse), 0, TAU, 48, Color(ACCENT, .75 * pulse), 2.4, true)
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, .12), 5.0, true)
	var sp: Array = Civ.split(sim)
	var a0: float = -PI * .5
	for i in range(3):
		var share: float = float(sp[i])
		if share <= 0.001:
			continue
		var a1: float = a0 + TAU * share
		draw_arc(c, r, a0 + (.05 if share < .999 else 0.0), a1 - (.05 if share < .999 else 0.0), 40, Color(SPLIT_COLORS[i], 1.0), 5.0, true)
		a0 = a1
	if hot:
		draw_arc(c, r + 7.0, 0, TAU, 48, Color(INK, .7), 1.4, true)
	if join_t >= 1.7:
		var k3: float = (join_t - 1.7) / (JOIN - 1.7)
		draw_string(font, c + Vector2(-60, -r - 14.0 - 30.0 * k3), "+" + Catalog.number(Civ.node_yield(join_stage, 1)), HORIZONTAL_ALIGNMENT_CENTER, 120, 30, Color(ACCENT, 1.0 - k3 * k3))
	draw_string(font, c + Vector2(-40, 9), Catalog.number(shown_energy), HORIZONTAL_ALIGNMENT_CENTER, 80, 26, Color(INK, 1.0))
	draw_string(font, c + Vector2(r + 18.0, 2), "×%.2f" % Civ.fire_mult(sim), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(ACCENT, 1.0))
	if sim.protocol != "":
		var pname: String = game.words(str(Civ.PROTOCOLS[sim.protocol].n[0]), str(Civ.PROTOCOLS[sim.protocol].n[1]))
		# The run's identity, a row under the ring: the protocol's mark, then its name in gold.
		var lx: float = c.x - r
		var ly: float = c.y + r + 46.0
		draw_set_transform(Vector2(lx + 12.0, ly - 7.0), 0.0, Vector2.ONE * .26)
		DoctrineView.glyph(self, sim.protocol, Vector2.ZERO, ACCENT)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_string(font, Vector2(lx + 32.0, ly), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ACCENT, 1.0))
		draw_string(font, Vector2(lx + 36.0 + font.get_string_size(pname, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, ly), game.words("主协议", "protocol"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .65))
	var hint: float = .5 + .5 * sin(game.sim.elapsed * 1.6)
	if not sim.split_seen and int(sim.stage) >= Civ.SPLIT_OPEN and not sim.siege:
		# Chapter 4, until the network is opened once: the split is open, and threat sort now runs
		# on autonomy energy (step 4/5).
		var gold: float = .6 + .4 * sin(game.sim.elapsed * 4.0)
		draw_string(font, c + Vector2(r + 18.0, 26), game.words("能源分配已开放 · 点击调整", "Energy split open · click to set"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(ACCENT, gold))
		draw_string(font, c + Vector2(r + 18.0, 48), game.words("威胁排序从本章起要靠自治能源", "Threat sort now runs on autonomy energy"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, .6))
		draw_arc(c, r + 16.0 + 6.0 * gold, 0, TAU, 48, Color(ACCENT, .5 * gold), 1.6, true)
	else:
		draw_string(font, c + Vector2(r + 18.0, 26), game.words("能源 · 点击打开文明网络", "energy · click: network") if hot else game.words("能源 · 文明网络", "energy · network"), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(INK, .95 if hot else .5 + .2 * hint))

func draw_join(font: Font) -> void:
	# 0-1.1 s: the whole field draws in to the core. The ring speeds up as it closes, flashes at the
	# core, then two echo rings bounce back out; gold streaks fall inward with it.
	var t: float = join_t
	var screen: Vector2 = size
	var far: float = screen.length() * .46  # starts inside the glass edge, not on it
	var shade: float = clampf(t / .3, 0.0, 1.0) * (1.0 - clampf((t - 1.4) / .5, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, screen), Color(0, 0, 0, .5 * shade))
	if t < .9:
		var k: float = t / .9
		var e: float = k * k * k  # accelerates inward
		var r: float = lerpf(far, 4.0, e)
		# Everything outside the ring goes dark as it closes: the world is drawn in with it.
		var outer: float = far * 1.4
		draw_arc(join_from, (r + outer) * .5, 0, TAU, 128, Color(0, 0, 0, .88 * sqrt(k)), outer - r, false)
		draw_arc(join_from, r + 14.0, 0, TAU, 128, Color(ACCENT, .18), 26.0, true)
		draw_arc(join_from, r + 5.0, 0, TAU, 128, Color(ACCENT, .35), 8.0, true)
		draw_arc(join_from, r, 0, TAU, 128, Color(1, .92, .7, .85 + .15 * e), 3.5 + 3.0 * e, true)
		for i in range(40):
			var ang: float = i * TAU / 40.0 + i * .37
			var d0: float = r * (1.0 + .3 * fmod(i * .61, 1.0))
			var d1: float = maxf(0.0, d0 - 60.0 - 220.0 * e)
			draw_line(join_from + Vector2.from_angle(ang) * d0, join_from + Vector2.from_angle(ang) * d1, Color(ACCENT, .35 + .45 * e), 1.8, true)
		draw_circle(join_from, 4.0 + 14.0 * e, Color(ACCENT, .3 + .5 * e))
	elif t < 1.7:
		# Contact: a white flash, echo rings out, the core holds a bright bead.
		var k: float = (t - .9) / .8
		var flash: float = maxf(0.0, 1.0 - k * 5.0)
		# The dark lifts behind the first echo ring as it goes back out.
		var reveal: float = 20.0 + far * 1.2 * (1.0 - pow(1.0 - clampf(k * 1.4, 0.0, 1.0), 2.0))
		var outer2: float = far * 1.4
		if reveal < outer2:
			draw_arc(join_from, (reveal + outer2) * .5, 0, TAU, 128, Color(0, 0, 0, .88 * (1.0 - k)), outer2 - reveal, false)
		draw_rect(Rect2(Vector2.ZERO, screen), Color(1, .97, .9, .75 * flash * flash))
		for j in range(3):
			var q: float = clampf(k * 1.4 - j * .18, 0.0, 1.0)
			if q > 0.0 and q < 1.0:
				var er: float = 20.0 + far * 1.2 * (1.0 - pow(1.0 - q, 2.0))
				draw_arc(join_from, er, 0, TAU, 128, Color(ACCENT, .25 * (1.0 - q)), 18.0, true)
				draw_arc(join_from, er, 0, TAU, 128, Color(1, .92, .7, .9 * (1.0 - q)), 4.0 - j, true)
		# The payoff on the core itself: a white burst and a spray of gold motes, the new node popping.
		var pop: float = 1.0 - pow(1.0 - clampf(k * 3.0, 0.0, 1.0), 3.0)
		draw_circle(join_from, 70.0 * pop, Color(1, .97, .88, .5 * (1.0 - k)))
		draw_circle(join_from, 34.0 * (1.0 - k * .5), Color(ACCENT, .5 * (1.0 - k)))
		for i in range(32):
			var ang: float = i * TAU / 32.0 + i * .53
			var d: float = (40.0 + 260.0 * fmod(i * .37, 1.0)) * pop
			draw_circle(join_from + Vector2.from_angle(ang) * d, 3.0 * (1.0 - k) + .5, Color(ACCENT, .9 * (1.0 - k)))
		draw_circle(join_from, 12.0, Color(1, .97, .88, 1.0 - clampf((k - .6) * 2.5, 0.0, 1.0)))
	# The caption: below the core, after the ring lands, on a soft dark halo.
	var ca: float = clampf((t - .8) / .3, 0.0, 1.0) * (1.0 - clampf((t - 2.0) / .4, 0.0, 1.0))
	if ca > 0.0 and join_stage >= 0:
		var title: String = TranslationServer.translate(str(game.sim.catalog.stages[join_stage].title))
		var line: String = game.words("%s · 收入文明网络", "%s · joins the network") % title
		var sub: String = game.words("能源 +%s / 秒", "Energy +%s / s") % Catalog.number(Civ.node_yield(join_stage, 1))
		var at: Vector2 = join_from + Vector2(0, 110)
		for i in range(6):
			draw_circle(at + Vector2(0, 14), 300.0 - i * 40.0, Color(0, 0, 0, .16 * ca))
		var spread: float = 1.0 + .06 * (1.0 - ca)
		draw_string(font, at + Vector2(-400 * spread, 0), line, HORIZONTAL_ALIGNMENT_CENTER, 800 * spread, 40, Color(INK, ca))
		draw_string(font, at + Vector2(-300, 50), sub, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(ACCENT, ca))
	if t >= 1.1 and t < 1.7:
		# The node flies from the core into the ring on the field, a gold trail behind it.
		var k2: float = (t - 1.1) / .6
		var e2: float = 1.0 - pow(1.0 - k2, 3.0)
		var mid: Vector2 = join_from.lerp(ring_at, .5) + Vector2(0, -160)
		# A comet: a tapered glowing tail along the arc, a white head that lands in the ring.
		var prev: Vector2 = Vector2.INF
		for j in range(30):
			var q: float = maxf(0.0, e2 - j * .018)
			var p: Vector2 = join_from.lerp(mid, q).lerp(mid.lerp(ring_at, q), q)
			if prev != Vector2.INF:
				var f: float = 1.0 - j / 30.0
				draw_line(prev, p, Color(ACCENT, .22 * f), 34.0 * f, true)
				draw_line(prev, p, Color(ACCENT, .6 * f), 14.0 * f, true)
				draw_line(prev, p, Color(1, .95, .8, f), 5.0 * f, true)
				if j % 3 == 1:
					draw_circle(p + Vector2(sin(j * 7.1), cos(j * 5.3)) * 14.0 * (1.0 - f), 2.5 * f, Color(ACCENT, .9 * f))
			prev = p
		var head: Vector2 = join_from.lerp(mid, e2).lerp(mid.lerp(ring_at, e2), e2)
		draw_circle(head, 26.0, Color(ACCENT, .25))
		draw_circle(head, 15.0, Color(ACCENT, .55))
		draw_circle(head, 8.0, Color(1, 1, 1, 1))
