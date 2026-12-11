extends Control
# Expedition (TODO 447, reworked for 452 and 457): the fight's Defense Circuit strip along the
# bottom of the screen, in the same circuit language as the supply stop (user 12-05: the ground
# under the guns looked empty). Left, a socket per module slot: the modules held stand in theirs
# as chips, the free ones show as dark empty sockets (what the next stop can fill). Right, a socket
# per gun place, the guns' chips in them, each wired up to its gun on the rooftops: current runs up
# the wire as the gun fires. An active module's chip carries its key and its cooldown; a click on
# it fires it too.
# TODO 457 (design/模块重做.md, Q4 B): a gold bus runs along the top of the board from the module
# chips to the gun chips. When a shot's damage is worked out, the chips that changed it light up
# in order, left to right, as a spark of current runs along the bus to the gun that fired it (out
# in space, where the guns have no long wires, it ends on the gun's chip). Each chip says its
# number over its head at most every MERGE seconds — everything it added in between summed into
# one "+48", its factor as "×2.0" — never on the hit itself. A counting chip shows its count as
# lit pins; a growing one shows what it is worth now ("+24", "×1.50").
const D = preload("res://scripts/run/run_data.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
const GLOW = preload("res://assets/glow.svg")
const RunModules = preload("res://scripts/run/run_modules.gd")
const INK := Color("ededed")
const FAINT := Color("5e5e5e")
const PALE := Color(1, .9, .66)   # a chip's "+N" and its words (its "×N" in full gold)
const GOLD := Color("ffc94d")
const CARD := Vector2(134, 48)
const WCARD := Vector2(146, 48)
const BCARD := Vector2(124, 48)   # a planetary gun's chip (TODO 461)
const GAP := 10.0
const TOP := 42.0        # sockets' top inside the strip
const FACE_Y := TOP - 8.0  # a chip's face, standing on its socket
const BUS_Y := 25.0      # the bus along the board's top
const MERGE := .3        # a chip says its number at most this often
const PULSE_GAP := .3    # one run of current per gun at most this often
const PULSE_MAX := 6     # sparks on the board at once
const SPEED := 2300.0    # the spark's speed, px/s
const TRAIL := 170.0     # its tail
const POP_LIFE := .8
const SOUND_GAP := .085

var run = null
var audio = null
var font: Font
var rim: Color = Color(.72, .5, .9)
var game = null          # run_main.gd (casting, the field, the run's own fx)
var cards: Dictionary = {}   # module id -> RunCard
var wcards: Dictionary = {}  # weapon index -> RunCard
var sockets: Array = []      # {r: Rect2, live: bool, kind: "module"/"weapon"}
var mod_x: Dictionary = {}   # module id -> its socket's centre x
var gun_x: Dictionary = {}   # weapon index -> its chip's centre x
var gun_lane: Dictionary = {}  # weapon index -> its wire's lane
var chain: int = 0
var chain_quiet: float = 9.0
var clock: float = 0.0
var top: Control             # over the chips: keys, cooldowns, lamps, sparks, the numbers
# What the chips have done since they last spoke: id -> {add, mult, n, text, due}.
var pend: Dictionary = {}
var last_pop: Dictionary = {}    # id -> clock of its last word
var fed: Dictionary = {}         # id -> clock of its last number
var frame_feed: Dictionary = {}  # weapon index -> [ids] that changed one of its shots this frame
var last_pulse: Dictionary = {}  # weapon index -> clock of its last spark
var pulses: Array = []           # {pts, len, d, gun, landed}
var sparks: Array = []           # {p, age}: where a spark landed
var pops: Array = []             # {id, text, col, age}
var lamp: Dictionary = {}        # module id -> 0..1, its light
var glamp: Dictionary = {}       # weapon index -> 0..1, the current arriving
var tick_flash: Dictionary = {}  # module id -> 0..1, a count just moved
var last_sound: float = -9.0
var hold_modules: int = -1       # TODO 518: the count shown while a lost chip is still breaking (-1: the real one)

func setup(r, a, use_font: Font, rim_col: Color = Color(.72, .5, .9), g = null) -> void:
	run = r
	audio = a
	font = use_font
	rim = rim_col
	game = g
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rebuild()

func space() -> bool:
	return game != null and game.sim != null and int(game.sim.stage) != 0

func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	cards.clear()
	wcards.clear()
	sockets.clear()
	mod_x.clear()
	gun_x.clear()
	gun_lane.clear()
	size = Vector2(1600, 98)
	# The right side first: guns, and left of them the planetary sockets (TODO 461); the module
	# chips narrow if they need the room.
	var ws0: int = run.weapon_slots()
	var gx0: float = 1570.0 - ws0 * WCARD.x - (ws0 - 1) * GAP
	var nb: int = run.body_slots() if run.round_index >= 1 or not run.bodies.is_empty() else 0
	var bx0: float = gx0 - 14.0 - nb * (BCARD.x + GAP) + GAP
	var right: float = (bx0 if nb > 0 else gx0) - 16.0
	var cw := Vector2(clampf((right - 30.0) / maxi(1, run.module_slots()) - GAP, 96.0, CARD.x), CARD.y)
	# Modules, left.
	var skills: Array = run.skills()
	for i in run.module_slots():
		var at := Vector2(30.0 + i * (cw.x + GAP), TOP)
		var live: bool = i < run.modules.size()
		sockets.append({"r": Rect2(at, cw), "live": live, "kind": "module", "id": str(run.modules[i]) if live else ""})
		if not live:
			continue
		var id: String = str(run.modules[i])
		var c = chip({"type": "module", "id": id}, at, cw)
		cards[id] = c
		mod_x[id] = at.x + cw.x * .5
		if id in skills:
			if game != null:
				var k: int = skills.find(id)
				c.on_click = func(): game.cast_slot(k)
		else:
			# What it is worth now and how far its count has come, on its face (moves with it).
			var deco := Control.new()
			deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
			deco.draw.connect(draw_deco.bind(deco, id, c))
			c.add_child(deco)
			if c.top_layer != null:
				c.move_child(deco, c.top_layer.get_index())
			c.set_meta("deco", deco)
	# Guns, right.
	var ws: int = run.weapon_slots()
	var x0: float = 1570.0 - ws * WCARD.x - (ws - 1) * GAP
	# (each gun's chip sits in the same left-to-right order as the guns on the rooftops: no
	# crossing wires)
	var order: Array = range(run.weapons.size())
	if game != null:
		order.sort_custom(func(a, b): return game.sim.weapon_origin(int(run.weapons[a].idx)).x < game.sim.weapon_origin(int(run.weapons[b].idx)).x)
	for j in ws:
		var at2 := Vector2(x0 + j * (WCARD.x + GAP), TOP)
		var live2: bool = j < run.weapons.size()
		sockets.append({"r": Rect2(at2, WCARD), "live": live2, "kind": "weapon", "w": order[j] if live2 else -1, "lane": j})
		if not live2:
			continue
		var w: Dictionary = run.weapons[order[j]]
		wcards[int(w.idx)] = chip({"type": "weapon", "idx": int(w.idx), "level": int(w.level)}, at2, WCARD)
		gun_x[int(w.idx)] = at2.x + WCARD.x * .5
		gun_lane[int(w.idx)] = j
	# The planetary guns: a chip each; current runs to it as to a gun (its "gun" is body_gun()).
	for j in nb:
		var at3 := Vector2(bx0 + j * (BCARD.x + GAP), TOP)
		var live3: bool = j < run.bodies.size()
		var gid: int = -1
		if live3:
			var b: Dictionary = run.bodies[j]
			gid = 100 + int(b.stage) * 10 + int(b.slot)
			wcards[gid] = chip({"type": "body", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)}, at3, BCARD)
			gun_x[gid] = at3.x + BCARD.x * .5
		sockets.append({"r": Rect2(at3, BCARD), "live": live3, "kind": "body", "gid": gid})
	divider_x = (gx0 + bx0 + nb * (BCARD.x + GAP) - GAP) * .5 if nb > 0 else -1.0
	top = Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.size = size
	top.draw.connect(draw_top)
	add_child(top)

func chip(card: Dictionary, at: Vector2, sz: Vector2):
	var c = RunCard.new()
	add_child(c)
	c.setup(card, font, rim, false)
	c.resize(sz)
	c.held = true
	c.position = at
	c.set_meta("rest_y", at.y)
	c.born = 1.0
	return c

func lane_y(lane: int) -> float:
	return 6.0 + 5.0 * float(lane)  # (each gun's wire its own lane, over the bus)

# --- what the engine says ---

func display_of(id: String) -> Dictionary:
	return RunModules.display(run, id)

func pending(id: String) -> Dictionary:
	if not pend.has(id):
		pend[id] = {"add": 0.0, "mult": 1.0, "n": 0, "text": "", "due": -1.0}
	return pend[id]

func schedule(id: String, delay: float) -> void:
	# It speaks when the current reaches it, but never sooner than MERGE after its last word.
	var p: Dictionary = pending(id)
	if float(p.due) < 0.0:
		p.due = maxf(float(last_pop.get(id, -9.0)) + MERGE, clock + delay)

func feed(id: String, gun: int, op: String, v: float) -> void:
	# A chip changed a shot's number (run_combat module_feed): add it up for its next word, and
	# note the shot so the current can run to its gun this frame.
	if not cards.has(id):
		return
	fed[id] = clock
	var p: Dictionary = pending(id)
	if op in ["×", "x", "*"]:
		p.mult = maxf(float(p.mult), v)
	elif op == "+":
		p.add = float(p.add) + v
	else:
		return
	p.n = int(p.n) + 1
	if gun >= 0 and wcards.has(gun):
		var list: Array = frame_feed.get(gun, [])
		if not id in list:
			list.append(id)
		frame_feed[gun] = list
	else:
		schedule(id, 0.0)

func progress(id: String) -> void:
	# A counting chip moved one pin (run_combat module_progress).
	if cards.has(id):
		tick_flash[id] = 1.0

func fire(id: String, text: String) -> void:
	# A chip did its thing off the shot's sum (a kill's blast, an active module): it lights and says
	# so. (A number it also fed comes through feed: said once.)
	if not cards.has(id):
		return
	if (text.begins_with("+") or text.begins_with("×")) and clock - float(fed.get(id, -9.0)) < 1.0:
		return
	var p: Dictionary = pending(id)
	p.text = text
	schedule(id, 0.0)

func launch(gun: int, ids: Array) -> bool:
	# The current for one shot: up from the leftmost chip that changed it, along the bus past the
	# others in order, to the gun's chip and (in the city) up its wire to the gun.
	var x0: float = INF
	for id in ids:
		x0 = minf(x0, float(mod_x.get(id, INF)))
	if x0 == INF or not gun_x.has(gun):
		return false
	var xg: float = float(gun_x[gun])
	var pts := PackedVector2Array([Vector2(x0, FACE_Y), Vector2(x0, BUS_Y), Vector2(xg, BUS_Y)])
	var from: Vector2 = Vector2.INF if space() else gun_point(gun)
	if from != Vector2.INF:
		var ly: float = lane_y(int(gun_lane.get(gun, 0)))
		pts.append(Vector2(xg, ly))
		pts.append(Vector2(from.x, ly))
		pts.append(from)
	else:
		pts.append(Vector2(xg, FACE_Y))
	var total: float = 0.0
	for k in range(1, pts.size()):
		total += pts[k - 1].distance_to(pts[k])
	pulses.append({"pts": pts, "len": total, "d": 0.0, "gun": gun, "landed": false})
	last_pulse[gun] = clock
	for id in ids:
		schedule(str(id), (FACE_Y - BUS_Y + float(mod_x.get(id, x0)) - x0) / SPEED)
	return true

func pop(id: String) -> void:
	var p: Dictionary = pend[id]
	pend.erase(id)
	if not cards.has(id) or not is_instance_valid(cards[id]):
		return
	last_pop[id] = clock
	var text: String = ""
	var col: Color = PALE
	if float(p.add) > 0.0:
		text = "+" + number_text(float(p.add))
	if float(p.mult) > 1.0:
		text = (text + "  " if text != "" else "") + "×" + mult_text(float(p.mult))
		col = GOLD
	if text == "":
		text = str(p.text)
		col = PALE
	cards[id].juice("", Color(-1, 0, 0), .07 if col == GOLD else .055)
	lamp[id] = 1.0
	if text != "":
		for q in pops:
			if str(q.id) == id:
				q.age = maxf(float(q.age), POP_LIFE * .9)  # (the chip's last word gives way at once)
		pops.append({"id": id, "text": text, "col": col, "age": 0.0})
	chain = chain + 1 if chain_quiet < 1.2 else 0
	chain_quiet = 0.0
	if audio != null and clock - last_sound >= SOUND_GAP:
		last_sound = clock
		# Up the scale while the chain runs (0.8 + 0.2 x progress, from 0.3 in 0.08 steps).
		var pitch: float = .8 + .2 * minf(2.2, .3 + .08 * chain)
		audio.sfx("bonus_hit" if str(D.MODULES.get(id, {}).get("kind", "")) != "econ" else "coin", -12.0, pitch, false)

func number_text(v: float) -> String:
	return D.num_text(v)

func mult_text(v: float) -> String:
	var s: String = "%.2f" % v
	if s.ends_with("0"):
		s = s.left(s.length() - 1)
	return s

# --- frame ---

var divider_x: float = -1.0   # between the planetary sockets and the guns (TODO 461)
var veil: float = 1.0   # 1 shown, low while a threat is over or near the strip (TODO 454)

func _process(delta: float) -> void:
	clock += delta
	chain_quiet += delta
	# A threat over the strip or about to cross it: the strip steps back to a ghost so nothing
	# hides behind it, and comes back once the way is clear.
	var near: bool = false
	if game != null and is_instance_valid(game.field) and game.sim != null and game.phase == "fight":
		var to_me: Transform2D = get_global_transform_with_canvas().affine_inverse() * game.field.get_global_transform_with_canvas()
		var zone := Rect2(Vector2(-40, -70), size + Vector2(80, 70))
		for e in game.sim.enemies:
			if zone.has_point(to_me * Vector2(e.pos)):
				near = true
				break
		if not near and int(game.sim.stage) != 0:
			# (out in space the guns ride round the core: one passing under the strip shows too)
			for w in run.weapons:
				if zone.has_point(to_me * game.sim.weapon_origin(int(w.idx)) + Vector2(0, 64)):
					near = true
					break
	veil = move_toward(veil, .28 if near else 1.0, delta * (5.0 if near else 2.0))
	modulate.a = veil
	# This frame's shots: one spark per gun at most every PULSE_GAP; the rest only add up.
	for gun in frame_feed:
		var ids: Array = frame_feed[gun]
		var sent: bool = false
		if clock - float(last_pulse.get(gun, -9.0)) >= PULSE_GAP and pulses.size() < PULSE_MAX:
			sent = launch(int(gun), ids)
		if not sent:
			for id in ids:
				schedule(str(id), 0.0)
	frame_feed.clear()
	for pu in pulses:
		pu.d = float(pu.d) + SPEED * delta
		if not bool(pu.landed) and float(pu.d) >= float(pu.len):
			pu.landed = true
			glamp[int(pu.gun)] = 1.0
			var pts: PackedVector2Array = pu.pts
			if sparks.size() < 12:
				sparks.append({"p": pts[pts.size() - 1], "age": 0.0})
	pulses = pulses.filter(func(pu): return float(pu.d) < float(pu.len) + TRAIL)
	for s in sparks:
		s.age = float(s.age) + delta
	sparks = sparks.filter(func(s): return float(s.age) < .32)
	for id in pend.keys():
		var due: float = float(pend[id].due)
		if due >= 0.0 and clock >= due:
			pop(str(id))
	for q in pops:
		q.age = float(q.age) + delta
	pops = pops.filter(func(q): return float(q.age) < POP_LIFE)
	for dict in [lamp, glamp, tick_flash]:
		for k in dict.keys():
			dict[k] = float(dict[k]) - delta * 2.6
			if float(dict[k]) <= 0.0:
				dict.erase(k)
	queue_redraw()
	if is_instance_valid(top):
		top.queue_redraw()
	for id in cards:
		var c = cards[id]
		if is_instance_valid(c) and c.has_meta("deco"):
			c.get_meta("deco").queue_redraw()

func gun_point(index: int) -> Vector2:
	# Where the gun's wire starts: under its name plate on the rooftop, in this strip's space.
	if game == null or not is_instance_valid(game.fx):
		return Vector2.INF
	var fx = game.fx
	var p: Vector2 = game.sim.weapon_origin(index)
	var screen: Vector2 = fx.get_global_transform_with_canvas() * p
	return get_global_transform_with_canvas().affine_inverse() * screen + Vector2(0, 62)

func fire_light(idx: int) -> float:
	if game != null and is_instance_valid(game.fx):
		return clampf(float(game.fx.fire_flash.get(idx, 0.0)) / .12, 0.0, 1.0)
	return 0.0

func _draw() -> void:
	# The strip: a dark board under the ground line, a faint solder grid, its top edge lit.
	draw_rect(Rect2(Vector2(0, 14), Vector2(size.x, size.y)), Color(.02, .02, .024, .6))
	draw_rect(Rect2(Vector2(0, 14), Vector2(size.x, 1)), Color(rim, .18))
	var y: float = 26.0
	while y < size.y:
		var x: float = 12.0
		while x < size.x:
			draw_rect(Rect2(Vector2(x, y), Vector2(1.4, 1.4)), Color(1, 1, 1, .04))
			x += 22.0
		y += 22.0
	var nm: int = run.modules.size() if hold_modules < 0 else hold_modules
	var hush: float = 1.0
	for q in pops:
		if run.modules.size() > 0 and str(q.id) == str(run.modules[0]):
			hush = 0.0  # (the first chip's words rise over the label)
	draw_string(font, Vector2(32, 27), D.t("模块 %d/%d") % [nm, run.module_slots()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .88 * hush))
	draw_string(font, Vector2(1400, 27), D.t("炮位 %d/%d") % [run.weapons.size(), run.weapon_slots()], HORIZONTAL_ALIGNMENT_RIGHT, 170, 15, Color(INK, .88))
	# The wires from each gun on the rooftops down to its chip; current runs up while it fires.
	for so in sockets:
		if str(so.kind) != "weapon" or not bool(so.live) or space():
			continue  # (out in space the guns ring the core: no long wires across the field)
		var w: Dictionary = run.weapons[int(so.w)]
		var from: Vector2 = gun_point(int(w.idx))
		if from == Vector2.INF:
			continue
		var r: Rect2 = so.r
		var to := Vector2(r.get_center().x, r.position.y - 10.0)
		var ly: float = lane_y(int(so.lane))
		var pts := PackedVector2Array([from, Vector2(from.x, ly), Vector2(to.x, ly), to])
		var flash: float = fire_light(int(w.idx))
		draw_polyline(pts, Color(GOLD, .3 + .4 * flash), 1.6, true)
		var total: float = 0.0
		for k in range(1, pts.size()):
			total += pts[k - 1].distance_to(pts[k])
		var d: float = total - fmod(clock * 260.0 + int(w.idx) * 61.0, total)
		var acc: float = 0.0
		for k in range(1, pts.size()):
			var seg: float = pts[k - 1].distance_to(pts[k])
			if seg > 0.0 and d >= acc and d <= acc + seg:
				var p: Vector2 = pts[k - 1].lerp(pts[k], (d - acc) / seg)
				RunCard.dot(self, p, 2.0 + 1.5 * flash, Color(GOLD, .45 + .5 * flash))
			acc += seg
		RunCard.dot(self, from, 2.4, Color(GOLD, .5))
	# The sockets: a recess with pins; an empty one shows it is free.
	for so in sockets:
		var r: Rect2 = Rect2(so.r).grow(6.0)
		r.position.y -= 8.0
		r.size.y += 8.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, .45 if bool(so.live) else .22)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, r)
		draw_line(r.position + Vector2(10, .5), Vector2(r.end.x - 10, r.position.y + .5), Color(0, 0, 0, .6), 1.0)  # (a recess, shaded at its top: no frame)
		for k in 6:
			var px: float = r.position.x + 16.0 + k * (r.size.x - 32.0) / 5.0
			draw_rect(Rect2(Vector2(px - 2.5, r.end.y - 1), Vector2(5, 3)), Color(1, 1, 1, .09))
		if not bool(so.live):
			draw_string(font, Vector2(r.position.x, r.get_center().y + 5.0), {"module": D.t("空槽"), "body": D.t("天体炮位")}.get(str(so.kind), D.t("空炮位")), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(1, 1, 1, .6))
	if divider_x > 0.0:
		draw_line(Vector2(divider_x, TOP - 6.0), Vector2(divider_x, TOP + 44.0), Color(1, 1, 1, .14), 1.0)
		draw_string(font, Vector2(divider_x - 200.0, 27), D.t("天体炮 %d/%d") % [run.bodies.size(), run.body_slots()], HORIZONTAL_ALIGNMENT_RIGHT, 190, 15, Color(INK, .88))
		if int(run.round_index) == 0 and not run.bodies.is_empty():
			# (TODO 480: the celestial fleet's gun in the city)
			draw_string(font, Vector2(divider_x - 200.0, 9), D.t("轨道支援"), HORIZONTAL_ALIGNMENT_RIGHT, 190, 12, Color(GOLD, .7))
	draw_bus()

func draw_bus() -> void:
	# The bus: one gold trace along the board's top from the first module chip to the last gun
	# chip, a leg down to every chip; each module's via lights as the chip speaks.
	if mod_x.is_empty() or gun_x.is_empty():
		return
	var xa: float = INF
	for id in mod_x:
		xa = minf(xa, float(mod_x[id]))
	var xb: float = -INF
	for g in gun_x:
		xb = maxf(xb, float(gun_x[g]))
	draw_line(Vector2(xa, BUS_Y), Vector2(xb, BUS_Y), Color(GOLD, .46), 1.6, true)
	for id in mod_x:
		var x: float = float(mod_x[id])
		var l: float = float(lamp.get(id, 0.0))
		draw_line(Vector2(x, BUS_Y), Vector2(x, FACE_Y), Color(GOLD, .3 + .7 * l), 1.4 + l, true)
		if l > 0.0:
			draw_texture_rect(GLOW, Rect2(Vector2(x, BUS_Y) - Vector2(16, 16), Vector2(32, 32)), false, Color(GOLD, .8 * l))
		RunCard.dot(self, Vector2(x, BUS_Y), 2.6 + 1.2 * l, Color(GOLD, .4 + .6 * l))
	for g in gun_x:
		var x2: float = float(gun_x[g])
		var l2: float = float(glamp.get(g, 0.0))
		if space():
			draw_line(Vector2(x2, BUS_Y), Vector2(x2, FACE_Y), Color(GOLD, .3 + .7 * l2), 1.4 + l2, true)
		if l2 > 0.0:
			draw_texture_rect(GLOW, Rect2(Vector2(x2, BUS_Y) - Vector2(16, 16), Vector2(32, 32)), false, Color(GOLD, .8 * l2))
		RunCard.dot(self, Vector2(x2, BUS_Y), 2.6 + 1.2 * l2, Color(GOLD, .4 + .6 * l2))

func point_at(pts: PackedVector2Array, d: float) -> Vector2:
	var acc: float = 0.0
	for k in range(1, pts.size()):
		var seg: float = pts[k - 1].distance_to(pts[k])
		if d <= acc + seg:
			return pts[k - 1].lerp(pts[k], clampf((d - acc) / maxf(seg, .001), 0.0, 1.0))
		acc += seg
	return pts[pts.size() - 1]

func draw_pulse(pu: Dictionary) -> void:
	# A spark of current: a bright head with a glow, and one unbroken tail that thins and fades
	# behind it (round the wire's corners too).
	var pts: PackedVector2Array = pu.pts
	var total: float = float(pu.len)
	var head: float = minf(float(pu.d), total)
	var tail0: float = maxf(0.0, float(pu.d) - TRAIL)
	if head <= tail0:
		return
	var line := PackedVector2Array()
	var cols := PackedColorArray()
	var steps: int = 18
	for k in steps + 1:
		var f: float = float(k) / steps
		line.append(point_at(pts, lerpf(tail0, head, f)))
		cols.append(Color(1, .88, .55, .85 * f * f))
	top.draw_polyline_colors(line, cols, 2.2, true)
	if float(pu.d) <= total:
		var hp: Vector2 = point_at(pts, head)
		top.draw_texture_rect(GLOW, Rect2(hp - Vector2(18, 18), Vector2(36, 36)), false, Color(GOLD, .85))
		RunCard.dot(top, hp, 5.0, Color(1, .98, .9))

func draw_top() -> void:
	# Over the chips: the sparks, each gun chip's lamp (lit as it fires or as current arrives), an
	# active module's key and cooldown, and the chips' words. (A module chip's lamp is on its face.)
	for pu in pulses:
		draw_pulse(pu)
	for s in sparks:
		var k: float = float(s.age) / .32
		var sp: Vector2 = Vector2(s.p) + Vector2(0, 6)  # (under the gun's name, never across it)
		if k < .4:
			top.draw_texture_rect(GLOW, Rect2(sp - Vector2(16, 16), Vector2(32, 32)), false, Color(GOLD, .7 * (1.0 - k / .4)))
		top.draw_arc(sp, 3.0 + 6.0 * (1.0 - pow(1.0 - k, 2.0)), 0, TAU, 20, Color(GOLD, .6 * (1.0 - k)), 1.8, true)
	for so in sockets:
		var r: Rect2 = so.r
		var lp := Vector2(r.end.x - 12.0, r.position.y - 6.0)
		if str(so.kind) == "weapon":
			if bool(so.live):
				var w: Dictionary = run.weapons[int(so.w)]
				var flash: float = maxf(fire_light(int(w.idx)), float(glamp.get(int(w.idx), 0.0)))
				var gl: float = float(glamp.get(int(w.idx), 0.0))
				if gl > 0.0:
					top.draw_texture_rect(GLOW, Rect2(lp - Vector2(22, 22), Vector2(44, 44)), false, Color(GOLD, .55 * gl))
				RunCard.dot(top, lp, 6.0, Color(GOLD, .1 + .3 * flash))
				RunCard.dot(top, lp, 2.6, Color(GOLD, .55 + .45 * flash))
			else:
				RunCard.dot(top, lp, 2.6, Color(1, 1, 1, .12))
		elif str(so.kind) == "body" and bool(so.live):
			var gl2: float = float(glamp.get(int(so.gid), 0.0))
			if gl2 > 0.0:
				top.draw_texture_rect(GLOW, Rect2(lp - Vector2(22, 22), Vector2(44, 44)), false, Color(GOLD, .55 * gl2))
			RunCard.dot(top, lp, 2.6, Color(GOLD, .55 + .45 * gl2))
	if game != null and game.sim != null and (not game.sim.short_off.is_empty() or not game.sim.short_warn.is_empty()):
		# The short-circuit rule (TODO 460): a chip about to lose power flickers; one cut off goes dark.
		for id in cards:
			var c = cards[id]
			if not is_instance_valid(c):
				continue
			var face := Rect2(c.position + Vector2(0, -c.chip_h()), c.size)
			if game.sim.short_off.has(id):
				top.draw_rect(face, Color(0, 0, 0, .68))
				top.draw_string(font, Vector2(face.position.x, face.get_center().y + 6.0), D.t("断电"), HORIZONTAL_ALIGNMENT_CENTER, face.size.x, 16, Color(INK, .7))
			elif game.sim.short_warn.has(id):
				var fl: float = .5 + .5 * sin(clock * 38.0)
				top.draw_rect(face, Color(0, 0, 0, .5 * fl))
	if game != null:
		var skills: Array = run.skills()
		for k in skills.size():
			var id: String = skills[k]
			if not cards.has(id) or not is_instance_valid(cards[id]):
				continue
			var c = cards[id]
			var r2 := Rect2(c.position + Vector2(0, -8), c.size)
			var cd: float = float(game.sim.run_cd.get(id, 0.0))
			var key: String = "Q" if k == 0 else "E"
			var kr := Rect2(Vector2(r2.end.x - 22.0, r2.position.y - 14.0), Vector2(26, 22))
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.bg_color = Color(GOLD, .95) if cd <= 0.0 else Color(.12, .12, .13, .95)
			top.draw_style_box(sb, kr)
			top.draw_string(font, kr.position + Vector2(0, 15), key, HORIZONTAL_ALIGNMENT_CENTER, kr.size.x, 13, Color("141414") if cd <= 0.0 else Color(INK, .6))
			if cd > 0.0:
				# Cooling down: the chip under a dark veil that draws back as it recovers.
				var full: float = maxf(1.0, float(D.SKILL_COOLDOWN.get(id, 30.0)))
				var share: float = clampf(cd / full, 0.0, 1.0)
				top.draw_rect(Rect2(r2.position, Vector2(r2.size.x * share, r2.size.y)), Color(0, 0, 0, .55))
				top.draw_string(font, Vector2(r2.position.x, r2.get_center().y + 8.0), "%d" % ceili(cd), HORIZONTAL_ALIGNMENT_CENTER, r2.size.x, 22, Color(INK, .9))
	draw_pops()

func draw_pops() -> void:
	# A chip's word over its head: it pops big, rises a little and fades (its last word gives way
	# to a new one).
	for q in pops:
		var id: String = str(q.id)
		if not mod_x.has(id):
			continue
		var t: float = float(q.age) / POP_LIFE
		var rise: float = 9.0 * (1.0 - pow(1.0 - minf(1.0, t * 1.6), 3.0))
		var fz: int = int(19.0 * (1.0 + .45 * maxf(0.0, 1.0 - float(q.age) * 7.0)))
		var a: float = 1.0 - smoothstep(.62, 1.0, t)
		var txt: String = str(q.text)
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fz).x
		# (over the chip's name, left of its readout plate, and above it)
		var at := Vector2(float(mod_x[id]) - 20.0 - tw * .5, FACE_Y - 23.0 - rise)
		var col: Color = q.col
		# A thin lead from the words down to the chip's via on the bus: whose number it is.
		top.draw_line(Vector2(float(mod_x[id]), BUS_Y - 2.0), Vector2(at.x + tw * .5, at.y + 3.0), Color(GOLD, .45 * a), 1.0, true)
		# A soft dark bed under the words (no box): the bus and the wires never cut through them.
		top.draw_texture_rect(GLOW, Rect2(at + Vector2(-16, -fz - 4), Vector2(tw + 36, fz + 16)), false, Color(0, 0, 0, .72 * a))
		top.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, 6, Color(0, 0, 0, .92 * a))
		top.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, Color(col.lerp(Color.WHITE, .3 * maxf(0.0, 1.0 - float(q.age) * 5.0)), a))

func draw_deco(deco: Control, id: String, c) -> void:
	# The chip's readout, a small dark plate on its top edge, right (moves and jumps with it): its
	# lamp, what it is worth now (gold) and its count as pins lit one by one (the next to light
	# breathes; a pin just lit flares). A chip with nothing to read keeps only its lamp. (Its foot
	# right is the rarity's, run_card.gd.)
	var disp: Dictionary = display_of(id)
	var now: String = str(disp.get("now", ""))
	var prog: Array = disp.get("progress", [])
	var l: float = float(lamp.get(id, 0.0))
	var talking: bool = pops.any(func(q): return str(q.id) == id and float(q.age) < POP_LIFE * .8)
	var h: float = c.chip_h()
	var right: float = c.size.x - 8.0
	if now == "" and prog.size() < 2:
		var cp := Vector2(c.size.x - 12.0, 2.0 - h)
		if l > 0.0:
			deco.draw_texture_rect(GLOW, Rect2(cp - Vector2(20, 20), Vector2(40, 40)), false, Color(GOLD, .6 * l))
		RunCard.dot(deco, cp, 2.4, Color(GOLD, .3 + .7 * l) if l > 0.0 else Color(1, 1, 1, .14))
		return
	var got: int = 0
	var n: int = 0
	var fl: float = float(tick_flash.get(id, 0.0))
	var pins_w: float = 0.0
	if prog.size() >= 2:
		got = int(prog[0])
		n = maxi(1, int(prog[1]))
		pins_w = (n * 6.0 - 2.0) if n <= 8 else 34.0
	var lbl: String = now if n <= 8 else (now + (" " if now != "" else "") + "%d/%d" % [got, n])
	var nw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x if lbl != "" else 0.0
	var inner: float = nw + pins_w + (6.0 if nw > 0.0 and pins_w > 0.0 else 0.0)
	var plate := Rect2(Vector2(right - inner - 19.0, -h - 8.0), Vector2(inner + 19.0, 17.0))
	if l > 0.0:
		deco.draw_texture_rect(GLOW, plate.grow(10.0), false, Color(GOLD, .35 * l))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(4)
	sb.bg_color = Color(.04, .035, .025, 1.0).lerp(Color(.2, .15, .06, 1.0), l)
	deco.draw_style_box(sb, plate)
	var lp := Vector2(plate.position.x + 6.5, plate.get_center().y)
	RunCard.dot(deco, lp, 2.2, Color(GOLD, .35 + .65 * l) if l > 0.0 else Color(1, 1, 1, .2))
	var x: float = plate.position.x + 13.0
	var mid: float = plate.get_center().y
	if pins_w > 0.0:
		if n <= 8:
			for k in n:
				var r := Rect2(Vector2(x + k * 6.0, mid - 4.5), Vector2(4.0, 9.0))
				if k < got:
					var hot: bool = k == got - 1 and fl > 0.0
					if hot:
						deco.draw_texture_rect(GLOW, r.grow(9.0), false, Color(GOLD, .7 * fl))
					deco.draw_rect(r, GOLD.lerp(Color.WHITE, .5 * fl) if hot else GOLD)
				elif k == got:
					var br: float = .5 + .5 * sin(clock * 6.0)
					deco.draw_rect(r, Color(GOLD, .25 + .25 * br))
				else:
					deco.draw_rect(r, Color(1, 1, 1, .25))
		else:
			# A long count: a thin gauge (the numbers ride beside it).
			var gr := Rect2(Vector2(x, mid - 1.5), Vector2(34.0, 3.0))
			deco.draw_rect(gr, Color(1, 1, 1, .12))
			deco.draw_rect(Rect2(gr.position, Vector2(34.0 * clampf(float(got) / n, 0.0, 1.0), 3.0)), GOLD.lerp(Color.WHITE, .5 * fl))
		x += pins_w + 6.0
	if lbl != "":
		# (while the chip says its number over its head, the plate's copy hides: one reading)
		deco.draw_string(font, Vector2(x, mid + 5.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(GOLD, 0.0) if talking else GOLD)
