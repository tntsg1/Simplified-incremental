extends "res://scripts/zone_map.gd"
# Expedition (TODO 445): the classic zone chart, as the expedition's route. Each scale's ten places
# lie on a path — one, four forks of two, one, then the colossus — drawn on the chart with lines and
# numbered by step. The two lit places of the next fork are the choice: click one (or 1 / 2) and the
# camera dives into it, as the classic chart does when it hands back to the battle.
# The 3D chart itself (layers, markers, the zoom across scales) is zone_map.gd's, untouched.
const D = preload("res://scripts/run/run_data.gd")
const BOSS_INK := Color(1, .52, .44)

var run = null                 # run_state.gd
var font: Font
var test_mouse: Vector2 = Vector2.INF   # screenshots: the pointer here (the real mouse never moves)

func setup_run(g: Control, from_zoom: float = -1.0) -> void:
	game = g
	field = g.field
	sim = g.sim
	run = g.run
	font = g.get_theme_default_font()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	build()
	goal_zoom = float(scale_now())
	# A new scale opens out of the one just held (the jump outward); otherwise out of the core.
	zoom = from_zoom if from_zoom >= 0.0 else goal_zoom - .7
	yaw = goal_yaw + .9
	pitch = 1.1
	if game.audio != null:
		game.audio.ui("ui_open")
		game.audio.sfx("upgrade", -10.0, .5, true)

func pointer() -> Vector2:
	return test_mouse if test_mouse != Vector2.INF else get_local_mouse_position()

func pick(at: Vector2 = Vector2(-1, -1)) -> void:
	super(at if at.x >= 0.0 else pointer())

func scale_now() -> int:
	return clampi(int(run.round_index), 0, D.ROUNDS - 1)

func shown() -> int:
	# The scales held, the one being played and the next (a look ahead), within the run's three.
	return mini(scale_now() + 2, D.ROUNDS)

# --- the route ---

func node_at(zone: int) -> int:
	for i in run.path.size():
		if int(run.path[i].zone) == zone:
			return i
	return -1

func zone_state(s: int, w: int) -> String:
	if s < scale_now():
		return "held"
	if s > scale_now():
		return "locked"
	var i: int = node_at(w - 1)
	if i < 0:
		return "off"
	if i == int(run.chosen):
		return "here"
	match str(run.path[i].state):
		"done":
			return "held"
		"missed":
			return "missed"
	return "open" if i in run.choices() and int(run.chosen) < 0 else "locked"

func here_index() -> int:
	var c: Dictionary = run.current()
	return int(c.zone) if not c.is_empty() else 0

func screen_of(zone: int) -> Vector2:
	var p: Vector3 = anchor_world(scale_now(), zone)
	if cam.is_position_behind(p):
		return Vector2.INF
	return cam.unproject_position(p)

func ordered_choices() -> Array:
	# The open places, left to right on screen (keys 1 and 2 follow what the eye sees).
	var out: Array = run.choices()
	out.sort_custom(func(a, b): return screen_of(int(run.path[a].zone)).x < screen_of(int(run.path[b].zone)).x)
	return out

func choose_slot(k: int) -> void:
	var c: Array = ordered_choices()
	if k >= 0 and k < c.size():
		go(int(c[k]))

func go(i: int) -> void:
	if leaving >= 0.0 or int(run.chosen) >= 0 or clock < .5:
		return
	if run.choose(i):
		close()
	elif game.audio != null:
		game.audio.ui("ui_deny")

func click() -> void:
	if hover_zone < 0 or focus() != scale_now():
		goal_zoom = roundf(zoom)
		if focus() != scale_now():
			goal_zoom = float(scale_now())   # a click away from the route brings the chart back to it
		return
	var i: int = node_at(hover_zone)
	if i >= 0 and i in run.choices():
		go(i)
	elif game.audio != null:
		game.audio.ui("ui_deny")

func close() -> void:
	# Only a chosen place is dived into; the chart has no other way out.
	if int(run.chosen) < 0:
		return
	if leaving < 0.0:
		leaving = 0.0
		goal_zoom = float(scale_now()) - .8
		if game.audio != null:
			game.audio.sfx("upgrade", -12.0, .7, true)

func place_name(s: int, i: int) -> String:
	if i >= 10:
		return TranslationServer.translate(str(sim.catalog.stages[s].boss_title)).split(" · ")[0]
	return D.pair(PLACES[s][i])   # (TODO 525: the place in the player's language)

func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(self) or layers.is_empty() or leaving >= CLOSE:
		return
	# The route's places still ahead stand out from the chart (a quiet white, the colossus red);
	# the place passed by at each fork fades back into the chart.
	var s: int = scale_now()
	if s >= layers.size():
		return
	var fade: float = layer_fade(s)
	var L: Dictionary = layers[s]
	# The chart steps back behind the route: its lines and lights a notch quieter than in the
	# classic chart (the markers keep theirs, set below or by zone_map).
	var marker_mats: Array = []
	for mk in L.markers:
		marker_mats.append((mk as MeshInstance3D).material_override)
	for pair in L.mats:
		if not pair[0] in marker_mats:
			(pair[0] as StandardMaterial3D).albedo_color.a *= (.75 if s == 0 else .48)
	for zi in range(L.markers.size()):
		var st: String = zone_state(s, zi + 1)
		var mk: MeshInstance3D = L.markers[zi]
		var hot: float = float(hover_t.get("z%d_%d" % [s, zi], 0.0))
		if st == "locked":
			var boss: bool = zi >= 10
			(mk.material_override as StandardMaterial3D).albedo_color = Color(BOSS_INK if boss else INK, (.55 if boss else .34) * fade)
			mk.scale = Vector3.ONE * ((.9 if boss else .55) + .8 * hot)
		elif st == "missed":
			(mk.material_override as StandardMaterial3D).albedo_color = Color(DIM, .1 * fade)
			mk.scale = Vector3.ONE * .35

# --- the overlay: lines, step numbers, the two choices ---

func draw_overlay() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 1.0 or h < 1.0:
		return  # not laid out yet (its first frames): no size to place anything by
	var out: float = ease_out(leaving / CLOSE) if leaving >= 0.0 else 0.0
	var a0: float = ease_out((clock - .5) / .5) * (1.0 - clampf(out * 2.5, 0.0, 1.0))
	if clock < .5:
		var ib: float = 1.0 - clock / .5
		overlay.draw_texture_rect(field.GlowTexture, Rect2(Vector2(w, h) * .5 - Vector2.ONE * w * (.15 + .6 * (1.0 - ib)), Vector2.ONE * w * (.3 + 1.2 * (1.0 - ib))), false, Color(1, .92, .75, .85 * ib * ib))
	if leaving >= 0.0:
		var bloom: float = smoothstep(.45, .85, out) * (1.0 - smoothstep(.9, 1.0, out))
		overlay.draw_texture_rect(field.GlowTexture, Rect2(Vector2(w, h) * .5 - Vector2.ONE * w * .7, Vector2.ONE * w * 1.4), false, Color(1, .92, .75, .9 * bloom))
	var s: int = scale_now()
	var settle: float = clampf(1.0 - absf(zoom - s) / .3, 0.0, 1.0) * a0
	if settle > 0.0 and s < layers.size():
		draw_route(settle)
		draw_stake_marks()
		draw_labels(settle)
	draw_header(a0)

func draw_stake_marks() -> void:
	# TODO 517: the stake's marks round the places that can be chosen (run_stakes.gd draws them).
	var st = game.get("stakes")
	if st == null or not is_instance_valid(st) or int(run.chosen) >= 0:
		return
	var pts: Array = []
	for i in run.choices():
		var sp: Vector2 = screen_of(int(run.path[int(i)].zone))
		if sp.x < INF:
			pts.append(sp)
	st.stake_marks(overlay, pts)

func edge_kind(i: int, j: int) -> String:
	var si: String = str(run.path[i].state)
	var sj: String = str(run.path[j].state)
	if si == "missed" or sj == "missed":
		return "dead"
	if si == "done" and (sj == "done" or j == int(run.chosen)):
		return "trail"
	if si == "done" and j in run.choices():
		return "live"
	return "ahead"

func route_edges() -> Array:
	# [points, kind, to-boss, near] for every drawn edge: a gentle arc bowed away from the chart's
	# centre (so the route runs round the city or the planet, not across it), its ends pulled back
	# off the markers. near: within the next two steps (the rest of the way is only sketched).
	var out: Array = []
	var root3: Node3D = layers[scale_now()].root
	var centre: Vector2 = cam.unproject_position(root3.global_position) if not cam.is_position_behind(root3.global_position) else size * .5
	for i in run.path.size():
		var a: Vector2 = screen_of(int(run.path[i].zone))
		if a == Vector2.INF:
			continue
		for j in run.next_of(i):
			var b: Vector2 = screen_of(int(run.path[j].zone))
			if b == Vector2.INF or a.distance_to(b) < 30.0:
				continue
			var mid: Vector2 = (a + b) * .5
			var perp: Vector2 = (b - a).orthogonal().normalized()
			if (mid + perp - centre).length() < (mid - perp - centre).length():
				perp = -perp
			var ctrl: Vector2 = mid + perp * a.distance_to(b) * .16
			var pts := PackedVector2Array()
			for k in range(25):
				var t: float = k / 24.0
				pts.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
			pts = trim(pts, 13.0)
			var near: bool = int(run.path[i].step) <= run.step
			out.append([pts, edge_kind(i, j), str(run.path[j].kind) == "boss", near, j, i])
	return out

static func trim(pts: PackedVector2Array, by: float) -> PackedVector2Array:
	# Pull both ends of a polyline back by a length (off the markers).
	var out := PackedVector2Array()
	var total: float = 0.0
	for k in range(1, pts.size()):
		total += pts[k - 1].distance_to(pts[k])
	var run_len: float = 0.0
	for k in range(pts.size()):
		if k > 0:
			run_len += pts[k - 1].distance_to(pts[k])
		if run_len >= by and run_len <= total - by:
			out.append(pts[k])
	return out

func along(pts: PackedVector2Array, col: Color, width: float, on: float, period: float, phase: float, fade_in: bool = false) -> void:
	# Dashes along a polyline.
	if pts.size() < 2:
		return
	var total: float = 0.0
	for k in range(1, pts.size()):
		total += pts[k - 1].distance_to(pts[k])
	var t: float = fmod(phase, period) - period
	while t < total:
		var q0: float = clampf(t, 0.0, total)
		var q1: float = clampf(t + on, 0.0, total)
		if q1 > q0:
			var c: Color = col
			if fade_in:
				c.a *= .55 + .45 * q1 / total
			overlay.draw_polyline(sub_line(pts, q0, q1), c, width, true)
		t += period

static func sub_line(pts: PackedVector2Array, q0: float, q1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var acc: float = 0.0
	for k in range(1, pts.size()):
		var a: Vector2 = pts[k - 1]
		var b: Vector2 = pts[k]
		var l: float = a.distance_to(b)
		if l <= 0.0:
			continue
		var s0: float = clampf((q0 - acc) / l, 0.0, 1.0)
		var s1: float = clampf((q1 - acc) / l, 0.0, 1.0)
		if s1 > s0:
			if out.is_empty():
				out.append(a.lerp(b, s0))
			out.append(a.lerp(b, s1))
		acc += l
		if acc >= q1:
			break
	if out.size() == 1:
		out.append(out[0])
	return out

func other_choice_dim(j: int) -> float:
	# With one choice under the pointer, everything of the other choice steps back.
	if hover_zone < 0 or not node_at(hover_zone) in run.choices():
		return 1.0
	return 1.0 if int(run.path[j].zone) == hover_zone else .5

func draw_route(settle: float) -> void:
	var edges: Array = route_edges()
	var vis: Dictionary = run.seen_ahead()   # (TODO 478: the next three steps along the lines show their kinds)
	# First a dark corridor under the way walked and the way on, and a dark pool under each
	# place still in play, so the gold reads over the city's lights.
	for e in edges:
		if str(e[1]) in ["trail", "live"] and (e[0] as PackedVector2Array).size() > 1:
			overlay.draw_polyline(e[0], Color(0, 0, 0, .42 * settle), 18.0, true)
	for i in run.path.size():
		if str(run.path[i].state) == "missed":
			continue
		var sp: Vector2 = screen_of(int(run.path[i].zone))
		if sp != Vector2.INF:
			overlay.draw_texture_rect(field.GlowTexture, Rect2(sp - Vector2.ONE * 34.0, Vector2.ONE * 68.0), false, Color(0, 0, 0, .7 * settle))
	for e in edges:
		var pts: PackedVector2Array = e[0]
		if pts.size() < 2:
			continue
		var boss: bool = e[2]
		match str(e[1]):
			"trail":
				# The way walked: solid gold.
				overlay.draw_polyline(pts, Color(ACCENT, .15 * settle), 7.0, true)
				overlay.draw_polyline(pts, Color(ACCENT, .9 * settle), 2.1, true)
			"live":
				# The way on: dashes running toward the choice.
				var od: float = other_choice_dim(int(e[4]))
				overlay.draw_polyline(pts, Color(ACCENT, .12 * settle * od), 6.0, true)
				along(pts, Color(ACCENT, settle * od), 2.2, 10.0, 18.0, clock * 46.0, true)
			"ahead":
				# (TODO 478) the lines of the next three steps are sketched in white; the rest is not drawn
				if vis.has(int(e[4])) and (vis.has(int(e[5])) or str(run.path[int(e[5])].state) == "done"):
					along(pts, Color(BOSS_INK if boss else INK, .42 * settle), 1.3, 6.0, 11.0, 0.0)
				continue
				# The way further on: white dashes for the next two steps, then barely a trace
				# (the colossus's last leg a muted red).
				if bool(e[3]):
					# A dark keel under the near dashes keeps them apart from the chart's own lines.
					var space: bool = scale_now() > 0  # among orbits the way needs one notch more
					overlay.draw_polyline(pts, Color(0, 0, 0, .65 * settle), 4.5 if space else 4.0, true)
					along(pts, Color(BOSS_INK if boss else INK, (.72 if space else .6) * settle), 2.2 if space else 2.0, 6.0, 11.0, 0.0)
				else:
					along(pts, Color(BOSS_INK if boss else INK, (.35 if boss else .09) * settle), 1.2 if boss else 1.0, 6.0, 11.0, 0.0)
			"dead":
				overlay.draw_polyline(pts, Color(INK, .05 * settle), 1.0, true)
	# The colossus, until it opens: a slow red breath on its place.
	var bi: int = run.path.size() - 1
	if bi >= 0 and str(run.path[bi].state) == "upcoming" and not bi in run.choices():
		var bp: Vector2 = screen_of(int(run.path[bi].zone))
		if bp != Vector2.INF:
			var br: float = .5 + .5 * sin(clock * TAU / 2.5)
			var rr: float = 30.0 * (1.0 + .15 * br)
			overlay.draw_texture_rect(field.GlowTexture, Rect2(bp - Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, Color(BOSS_INK, (.28 + .14 * br) * settle))
			overlay.draw_arc(bp, 11.0 + 2.0 * br, 0, TAU, 36, Color(BOSS_INK, .75 * settle), 1.5, true)
	# The places open now: a warm glow under the gold ring (the eye lands here first).
	for i in run.choices():
		var op: Vector2 = screen_of(int(run.path[i].zone))
		if op != Vector2.INF and int(run.chosen) < 0:
			var ob: float = .5 + .5 * sin(clock * 3.0)
			var od2: float = other_choice_dim(i)
			if run.choices().size() == 1:
				# The one way on: a dark pad under it, so it is the brightest thing on the chart.
				overlay.draw_texture_rect(field.GlowTexture, Rect2(op - Vector2.ONE * 60.0, Vector2.ONE * 120.0), false, Color(0, 0, 0, .85 * settle))
			overlay.draw_texture_rect(field.GlowTexture, Rect2(op - Vector2.ONE * 30.0, Vector2.ONE * 60.0), false, Color(ACCENT, (.22 + .1 * ob) * settle * od2))
			if str(run.path[i].kind) == "boss":
				overlay.draw_arc(op, 25.0 + 2.0 * ob, 0, TAU, 40, Color(BOSS_INK, .8 * settle), 1.6, true)
	# Every place still ahead wears a small ring (the chart's own bodies, like the Moon, too).
	for i in run.path.size():
		if str(run.path[i].state) != "upcoming" or i in run.choices() or str(run.path[i].kind) == "boss":
			continue
		var rp: Vector2 = screen_of(int(run.path[i].zone))
		if run.path[i].has("next") and not vis.has(i):
			# (further than three steps off: only a faint point, its kind not shown)
			if rp != Vector2.INF:
				overlay.draw_circle(rp, 2.2, Color(INK, .22 * settle), true, -1.0, true)
			continue
		for j in range(i):
			# Two places almost on top of each other (Mars and Phobos): set the rings apart.
			var other: Vector2 = screen_of(int(run.path[j].zone))
			if other != Vector2.INF and rp != Vector2.INF and other.distance_to(rp) < 14.0:
				rp += (rp - other).normalized() * (16.0 - other.distance_to(rp)) if other.distance_to(rp) > .5 else Vector2(16, 0)
		if rp != Vector2.INF:
			var elite: bool = str(run.path[i].kind) == "big"
			overlay.draw_arc(rp, 7.0, 0, TAU, 28, Color(ACCENT if elite else INK, .6 * settle), 1.3, true)
			if str(run.path[i].tag) != "":
				overlay.draw_circle(rp + Vector2(9.0, -9.0), 2.6, Color(ACCENT, .95 * settle), true, -1.0, true)   # (a reward waits there)
	# The places held: a small gold stud where the walked line turns.
	for i in run.path.size():
		if str(run.path[i].state) != "done":
			continue
		var sp: Vector2 = screen_of(int(run.path[i].zone))
		if sp != Vector2.INF:
			overlay.draw_circle(sp, 4.0, Color(ACCENT, .95 * settle), true, -1.0, true)

func info_lines(i: int) -> Array:
	# [text, color] lines under a place's name: its kind and threat, what winning it gives.
	var nd: Dictionary = run.path[i]
	var out: Array = []
	if str(nd.kind) == "boss":
		for rid in run.all_rules():
			var r: Dictionary = D.RULES[rid]
			if run.waived() == str(rid):
				# (TODO 480: the waiver chip lets the colossus off a rule, and it comes in stronger)
				out.append([D.t("◆ %s（已豁免）· Boss 生命值 +30%%") % r.name, DIM])
			else:
				out.append([D.t("◆ %s：%s") % [r.name, D.rule_text(str(rid), scale_now())], BOSS_INK])
		out.append([D.t("奖励 ✦ %d") % run.blind_cash("boss"), ACCENT])
		return out
	var elite: bool = str(nd.kind) == "big"
	var trait_name: String = str(D.TRAITS[nd.trait].name) + ((" + " + str(D.TRAITS[nd.trait2].name)) if nd.has("trait2") else "")
	out.append(["%s · %s" % [D.t("精英战") if elite else D.t("普通战"), trait_name], ACCENT if elite else INK])
	if bool(nd.get("elite_plus", false)):
		out.append([D.t("强化敌群：生命值 +25%，数量 +20%，奖励 +2 战备点"), ACCENT])   # (TODO 480: rung 3)
	var pay: String = D.t("奖励 ✦ %d") % run.blind_cash(str(nd.kind))
	if str(nd.tag) != "":
		pay += "  +  %s" % D.TAGS[nd.tag].name
	out.append([pay, ACCENT])
	return out

func draw_labels(settle: float) -> void:
	var s: int = scale_now()
	var w: float = size.x
	var h: float = size.y
	var order: Array = []
	var keys: Array = ordered_choices()
	for i in run.path.size():
		var zone: int = int(run.path[i].zone)
		var sp: Vector2 = screen_of(zone)
		if sp == Vector2.INF or sp.x < -50 or sp.x > w + 50 or sp.y < -50 or sp.y > h + 50:
			continue
		var st: String = zone_state(s, zone + 1)
		var full: bool = st in ["open", "here"] or zone == hover_zone or str(run.path[i].kind) == "boss"
		var pri: int = 0 if st in ["open", "here"] else (1 if zone == hover_zone else (2 if str(run.path[i].kind) == "boss" else 3))
		order.append([pri, i, sp, st, full])
	order.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
	# Keep clear of the HUD: the title, the core and points, the prompt, the loadout row.
	var k: float = minf(w / D_VW, h / D_VH)
	var mouse_at: Vector2 = pointer()
	var taken: Array = [Rect2(mouse_at - Vector2(10, 6), Vector2(30, 34)), Rect2(0, 0, 560.0 * k, 130.0 * k), Rect2(w - 440.0 * k, 0, 440.0 * k, 110.0 * k), Rect2(0, h - 100.0 * k, w, 100.0 * k)]
	for item in order:
		var i: int = item[1]
		var sp: Vector2 = item[2]
		var st: String = item[3]
		var full: bool = item[4]
		var nd: Dictionary = run.path[i]
		var zone: int = int(nd.zone)
		var boss: bool = str(nd.kind) == "boss"
		var hot: float = float(hover_t.get("z%d_%d" % [s, zone], 0.0))
		var col: Color = ACCENT if st in ["open", "here"] else (BOSS_INK if boss else (INK if st == "held" else DIM))
		var halo := Color(0, 0, 0, .78 * settle)
		var stepn: String = D.t("终点") if boss else D.t("第 %d 关") % (int(nd.step) + 1)
		if not full and st == "missed":
			continue  # the place passed by at a fork: no number (it is off the route now)
		if bool(nd.get("elite_plus", false)) and st != "missed":
			# (TODO 480, rung 3: a strengthened place, a small gold triangle over it)
			var tri: Vector2 = sp + Vector2(0, -17)
			overlay.draw_colored_polygon(PackedVector2Array([tri + Vector2(0, -6), tri + Vector2(5.5, 4), tri + Vector2(-5.5, 4)]), Color(ACCENT, .9 * settle))
		if not full:
			# The rest of the route: just its step, by the marker (the lines carry the order).
			var tag: String = str(int(nd.step) + 1)
			var tp: Vector2 = sp + Vector2(9, -8)
			var tb := Rect2(tp + Vector2(-2, -13), Vector2(18, 17))
			var clash: bool = false
			for r in taken:
				if Rect2(r).intersects(tb):
					clash = true
					break
			if clash:
				continue
			taken.append(tb)
			overlay.draw_circle(tp + Vector2(4, -5), 10.0, Color(0, 0, 0, .5 * settle), true, -1.0, true)
			var ta: float = (.3 if st == "missed" else (.9 if st == "held" else .8)) * settle
			overlay.draw_string_outline(font, tp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, halo)
			overlay.draw_string(font, tp, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(ACCENT if st == "held" else (INK if st != "missed" else DIM), ta))
			continue
		var key: String = ""
		if st == "open" and keys.size() > 1:
			key = "[%d]" % (keys.find(i) + 1)
		var pname: String = place_name(s, zone)
		var fs: int = 17 + int(3.0 * hot) + (2 if st == "open" else 0)
		var head: String = stepn + "  "
		var hw: float = font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var nw: float = font.get_string_size(pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var kw: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + (8.0 if key != "" else 0.0)
		var lines: Array = info_lines(i) if (st in ["open", "here"] or zone == hover_zone or boss) else []
		if boss and not (st in ["open", "here"] or zone == hover_zone):
			var rnames: Array = []
			for rid in run.all_rules():
				rnames.append(str(D.RULES[rid].name) + (D.t("（已豁免）") if run.waived() == str(rid) else ""))
			lines = [["◆ " + " + ".join(rnames) + D.t("（悬停看规则）"), BOSS_INK]]
		# With a choice under the pointer, the other choice steps back.
		var dim: float = 1.0
		var hover_open: bool = hover_zone >= 0 and node_at(hover_zone) in run.choices()
		if st == "open" and hover_open and zone != hover_zone:
			dim = .5
		var bw: float = hw + nw + kw
		for ln in lines:
			bw = maxf(bw, font.get_string_size(str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		var bh: float = 24.0 + 20.0 * lines.size()
		var placed: bool = false
		var box := Rect2()
		var lp := Vector2.ZERO
		for off in [Vector2(20, -20), Vector2(-20, -20), Vector2(20, 30), Vector2(-20, 30), Vector2(20, -20 - bh), Vector2(-20, -20 - bh)]:
			var anchor: Vector2 = sp + off
			var x0: float = anchor.x if off.x > 0.0 else anchor.x - bw
			box = Rect2(Vector2(x0, anchor.y - 17.0), Vector2(bw, bh)).grow(4.0)
			var clash2: bool = false
			for r in taken:
				if Rect2(r).intersects(box):
					clash2 = true
					break
			if not clash2:
				placed = true
				lp = Vector2(x0, anchor.y)
				break
		if not placed:
			if st != "open":
				continue
			lp = sp + Vector2(20, -20)  # a choice always gets its words
			box = Rect2(Vector2(lp.x, lp.y - 17.0), Vector2(bw, bh))
		taken.append(box)
		var sd: float = settle
		if box.has_point(mouse_at) and zone != hover_zone:
			dim *= .5  # under the pointer: step aside
		settle *= dim
		# A soft dark pool behind the words (no panel): the city's lights never swallow them.
		overlay.draw_texture_rect(field.GlowTexture, box.grow(40.0), false, Color(0, 0, 0, .9 * settle))
		var lead_to: Vector2 = Vector2(lp.x - 4.0 if lp.x > sp.x else lp.x + bw + 4.0, lp.y - 4.0)
		overlay.draw_line(sp + (lead_to - sp).normalized() * 9.0, lead_to, Color(col, (.5 + .4 * hot) * settle), 1.0, true)
		var x: float = lp.x
		if key != "":
			overlay.draw_string_outline(font, Vector2(x, lp.y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, halo)
			overlay.draw_string(font, Vector2(x, lp.y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT, settle))
			x += kw
		overlay.draw_string_outline(font, Vector2(x, lp.y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, halo)
		overlay.draw_string(font, Vector2(x, lp.y), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col, .85 * settle))
		x += hw
		overlay.draw_string_outline(font, Vector2(x, lp.y), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, halo)
		overlay.draw_string(font, Vector2(x, lp.y), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col if st != "held" else INK, (.85 + .15 * hot) * settle))
		var y: float = lp.y + 21.0
		for ln in lines:
			overlay.draw_string_outline(font, Vector2(lp.x, y), str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, halo)
			overlay.draw_string(font, Vector2(lp.x, y), str(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ln[1], .9 * settle))
			y += 20.0
		if st == "open":
			# The choice breathes: a ring on its marker.
			var q: float = fmod(clock * .8, 1.0)
			var ring_k: float = 1.15 if zone == hover_zone else (1.25 if keys.size() <= 1 else 1.0)
			overlay.draw_arc(sp, (15.0 + 2.0 * sin(clock * 3.4)) * ring_k, 0, TAU, 40, Color(ACCENT, .9 * settle), 1.8 if keys.size() <= 1 else 1.6, true)
			var big_ring: float = 1.15 if zone == hover_zone else (1.3 if keys.size() == 1 else 1.0)
			overlay.draw_arc(sp, (15.0 + 26.0 * q) * big_ring, 0, TAU, 40, Color(ACCENT, .5 * (1.0 - q) * settle), 1.2, true)
			if zone == hover_zone:
				overlay.draw_arc(sp, 19.0, 0, TAU, 40, Color(ACCENT, .9 * settle), 2.0, true)
		settle = sd

func draw_header(a0: float) -> void:
	var w: float = size.x
	var h: float = size.y
	var f: int = focus()
	var k: float = minf(w / D_VW, h / D_VH)
	var x: float = 44.0 * k + maxf(0.0, (w - D_VW * k) * .5)
	var y: float = 54.0 * k + maxf(0.0, (h - D_VH * k) * .5)
	overlay.draw_string(font, Vector2(x, y), D.t("远征 · ") + D.SCALE_NAMES[scale_now()], HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * k), Color(INK, .95 * a0))
	var done: int = 0
	for nd in run.path:
		if str(nd.state) == "done":
			done += 1
	var sub: String = D.t("第 %d / %d 个尺度 · 已守住 %d / 7 关 · 视野跨度 %s") % [scale_now() + 1, D.ROUNDS, done, D.pair(SPANS[mini(f, SPANS.size() - 1)])]
	overlay.draw_string(font, Vector2(x + 2.0, y + 32.0 * k), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * k), Color(INK, .55 * a0))
	# The key to the rings, small and quiet.
	var lx: float = x + 8.0
	var ly2: float = y + 58.0 * k
	for item in [[INK, D.t("普通战")], [ACCENT, D.t("精英战")], [BOSS_INK, D.t("终点")]]:
		overlay.draw_arc(Vector2(lx, ly2 - 4.0 * k), 5.0 * k, 0, TAU, 20, Color(item[0], .7 * a0), 1.2, true)
		overlay.draw_string(font, Vector2(lx + 10.0 * k, ly2), str(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k), Color(INK, .45 * a0))
		lx += (24.0 + font.get_string_size(str(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * k)).x / k) * k
	# The prompt, bottom centre: words in white, keys in gold.
	var parts: Array = []
	if int(run.chosen) >= 0:
		parts = []
	elif f != scale_now():
		parts = [[D.t("向上滚动鼠标滚轮，返回当前尺度"), false]]
	elif run.choices().size() > 1:
		parts = [[(D.t("三选一") if run.choices().size() > 2 else D.t("二选一")) + D.t("：点击亮起的地点出征  "), false], ["[1]  [2]  [3]" if run.choices().size() > 2 else "[1]  [2]", true], [(D.t("   ·   滚动鼠标滚轮查看下一个尺度   ·   拖动旋转") if scale_now() < D.ROUNDS - 1 else D.t("   ·   拖动旋转")), false]]
	elif not run.choices().is_empty():
		parts = [[D.t("点击亮起的地点出发  "), false], ["[Enter]", true], [(D.t("   ·   滚动鼠标滚轮查看下一个尺度   ·   拖动旋转") if scale_now() < D.ROUNDS - 1 else D.t("   ·   拖动旋转")), false]]
	if not parts.is_empty():
		var fs: int = int(16 * k)
		var pw: float = 0.0
		for part in parts:
			pw += font.get_string_size(str(part[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# Bottom right, on the loadout row's line: clear of the chart.
		var pp := Vector2(w - 44.0 * k - maxf(0.0, (w - D_VW * k) * .5) - pw, h - 28.0 * k - maxf(0.0, (h - D_VH * k) * .5))
		overlay.draw_texture_rect(field.GlowTexture, Rect2(pp + Vector2(-60.0, -40.0 * k), Vector2(pw + 120.0, 60.0 * k)), false, Color(0, 0, 0, .9 * a0))
		for part in parts:
			var tx: String = str(part[0])
			overlay.draw_string_outline(font, pp, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, .8 * a0))
			overlay.draw_string(font, pp, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ACCENT, .95 * a0) if bool(part[1]) else Color(INK, .7 * a0))
			pp.x += font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# The scale ladder, right edge: the run's three scales.
	for si in range(D.ROUNDS):
		var ly: float = h * .5 + (si - (D.ROUNDS - 1) * .5) * 30.0
		var on: float = clampf(1.0 - absf(zoom - si), 0.0, 1.0) if si < shown() else 0.0
		var col2: Color = ACCENT if si <= scale_now() else DIM
		if on > .5:
			overlay.draw_texture_rect(field.GlowTexture, Rect2(Vector2(w - 82.0, ly - 16.0), Vector2(56.0, 32.0)), false, Color(1, .85, .5, .35 * on * a0))
		overlay.draw_line(Vector2(w - 62.0 - 12.0 * on, ly), Vector2(w - 44.0, ly), Color(ACCENT if on > .5 else col2, (.6 + .4 * on) * a0), 2.0 + on, true)
		var tt: String = D.SCALE_NAMES[si]
		var tw: float = font.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		overlay.draw_string(font, Vector2(w - 78.0 - tw, ly + 5.0), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col2, (.4 + .6 * on) * a0))

const D_VW := 1600.0
const D_VH := 900.0
