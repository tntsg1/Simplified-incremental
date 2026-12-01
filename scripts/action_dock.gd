extends Control
# The battle action dock, bottom centre: build skills [1-5], core overload [E] and the ultimate
# [Q] as one row of keycaps. Each keycap carries its charge as a rising fill and a sweep round
# its rim, glows when ready and shows its hotkey. Near the cursor the row swells like a dock
# (a smooth wave, never a jump) and the keycap under it raises a card that says what it does
# and what state it is in. With the cursor away from the bottom the row tucks down and the
# bottom bar fades, so the battlefield reads; hotkeys keep working all the while.
# Around it (with bar_fx.gd, which paints the bar itself): kills send sparks of charge flying into
# the keycap they fill, hovering the overload lights every gun it will drive and hovering the
# ultimate marks where it will land, and a soft sheen follows the cursor across any bar button.
# The keycaps are the game's own Buttons (main.gd keeps their logic and text); the dock only
# places them and paints them, so clicks, keys and tests behave exactly as before.

const TILE := Vector2(58.0, 58.0)
const ULT_W := 184.0
const GAP := 10.0
const MAG := 0.14         # extra size right under the cursor
const MAG_REACH := 78.0   # px: how far the swell spreads to neighbours
const NEAR_BAND := 120.0  # px above the row where the swell fades in
const OPEN_BAND := 230.0  # px from the bottom edge where the dock is expanded
const ACCENT := Color("ffc94d")
const INK := Color("ededed")
const DIM := Color("6c6c6c")

var game: Control
var open: float = 1.0          # 1 expanded, 0 tucked away
var baseline: float = 0.0      # bottom edge of the keycaps (local px)
var right_limit: float = 1e9   # left edge of the system buttons
var left_limit: float = 0.0
var rest_left: float = 0.0     # where the row starts at rest (hint text stops before it)
var mouse_override := Vector2(-1, -1)
var tiles: Array[Dictionary] = []
var scale_of: Dictionary = {}  # id -> eased scale
var pulse: Dictionary = {}     # id -> 1..0 after use
var deny: Dictionary = {}      # id -> 1..0 after a refused press
var was_ready: Dictionary = {}
var hover_id: String = ""
var card_id: String = ""
var card_a: float = 0.0
var clock: float = 0.0
var bar_fx: Control                 # bar_fx.gd: tilt, light and waves of the bar under the dock
var sparks: Array[Dictionary] = []  # charge flying from a kill into a keycap
var kill_points: Array[Vector2] = []  # recent kills (field px), newest last
var kill_fresh: int = 0
var spark_budget: float = 0.0
var absorb: Dictionary = {}         # id -> 1..0 as a spark lands
var aim_point := Vector2.INF        # where the ultimate would land (field px), refreshed while hovered
var aim_clock: float = 0.0
var sheen: GradientTexture2D
const SPARK_RATE := 9.0             # sparks per second at most
const SPARK_CAP := 28
const FIELD_WIDE: Array[String] = ["photoid", "prime", "lightspeed", "pi", "droplet", "fourier", "mandelbrot", "strings"]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, .16))
	g.set_color(1, Color(1, 1, 1, 0))
	sheen = GradientTexture2D.new()
	sheen.gradient = g
	sheen.fill = GradientTexture2D.FILL_RADIAL
	sheen.fill_from = Vector2(.5, .5)
	sheen.fill_to = Vector2(1.0, .5)
	sheen.width = 160
	sheen.height = 160

func on_kill(point: Vector2, _weapon: int, _members: int, _boss: bool, _kind: String) -> void:
	# Kills arrive by the thousand: keep only a few recent spots to launch charge sparks from.
	kill_fresh += 1
	if kill_points.size() >= 8:
		kill_points.remove_at(0)
	kill_points.append(point)

func field_to_local(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (game.field.get_global_transform_with_canvas() * point)

func tile_of(id: String) -> Dictionary:
	for t in tiles:
		if str(t.id) == id:
			return t
	return {}

func adopt(b: Button) -> void:
	# A keycap: the Button keeps its text (for logic, tests and screen readers) but draws nothing.
	if b.get_parent() != self:
		if b.get_parent() != null:
			b.get_parent().remove_child(b)
		add_child(b)
	var empty := StyleBoxEmpty.new()
	for key in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(key, empty)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, Color(0, 0, 0, 0))
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = ""
	b.clip_contents = false
	# The stock hover pour (ui_fx FxLayer + its screen copy) re-shows itself every frame and would
	# paint over the keycap: drop it; the dock does its own hover. Charge fills just stay hidden.
	if b.has_meta("fx"):
		var fx: Node = b.get_meta("fx")
		b.remove_meta("fx")
		b.set_meta("frame", true)  # the arrow still frames it
		if fx.buffer != null:
			fx.buffer.queue_free()
		fx.queue_free()
	b.scale = Vector2.ONE
	for child in b.get_children():
		if child is CanvasItem:
			child.visible = false

func flash(id: String) -> void:
	pulse[id] = 1.0
	var t: Dictionary = tile_of(id)
	if bar_fx != null and t.has("rect"):
		bar_fx.ripple(Rect2(t.rect).get_center().x)

func refuse(id: String) -> void:
	deny[id] = 1.0

func pointer() -> Vector2:
	# Where the cursor points through the curved glass (the dock sits behind it).
	if mouse_override.x >= 0.0:
		return mouse_override
	var m: Vector2 = get_local_mouse_position()
	return game.cockpit.glass_map(m) if is_instance_valid(game.cockpit) else m

func collect() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sim = game.sim
	var open_skills: Array[String] = sim.skills_open()
	for i in range(open_skills.size()):
		var tag: String = open_skills[i]
		var b: Button = game.skill_buttons.get(tag)
		if b != null and b.visible:
			out.append({"id": tag, "b": b, "kind": "skill", "key": str(i + 1), "w": TILE.x})
	if is_instance_valid(game.overload_button) and game.overload_button.visible:
		out.append({"id": "overload", "b": game.overload_button, "kind": "overload", "key": "E", "w": TILE.x})
	var Machines = sim.LateGame.Machines
	for type in Machines.TYPES:
		var b: Button = game.rig_buttons[type]
		b.visible = game.menu == "" and sim.mode in ["wave", "boss"] and (Machines.open(sim, type) or type in sim.machine_up)
		if b.visible:
			out.append({"id": "rig_" + type, "b": b, "kind": "rig", "type": type, "key": "", "w": TILE.x})
	if is_instance_valid(game.call_button):
		game.call_button.visible = game.menu == "" and sim.can_call_wave()
		if game.call_button.visible:
			out.append({"id": "call", "b": game.call_button, "kind": "call", "key": game.words("空格", "SPC"), "w": TILE.x})
	if is_instance_valid(game.ult_button) and game.ult_button.visible:
		out.append({"id": "ult", "b": game.ult_button, "kind": "ult", "key": "Q", "w": ULT_W})
	return out

func rest_width(n_tiles: Array[Dictionary], k: float) -> float:
	var total: float = 0.0
	for t in n_tiles:
		total += float(t.w) * k
	return total + GAP * maxi(0, n_tiles.size() - 1)

func _process(delta: float) -> void:
	if game == null or not visible:
		return
	clock += delta
	tiles = collect()
	var m: Vector2 = pointer()
	# Expanded while the cursor is near the bottom, a skill is being aimed, or something just fired.
	var want: float = 1.0 if m.y > size.y - OPEN_BAND or game.skill_aim != "" or game.rigs.armed() else 0.0
	for id in pulse:
		if float(pulse[id]) > .4:
			want = 1.0
	open = lerpf(open, want, 1.0 - exp(-(9.0 if want > open else 4.0) * delta))
	var rest: float = lerpf(.82, 1.0, open)
	# Centre the row on the screen, but keep it clear of the system buttons (with room to swell).
	var width_rest: float = rest_width(tiles, rest)
	var cx: float = minf(size.x * .5, right_limit - 24.0 - width_rest * .5 - 40.0)
	cx = maxf(cx, left_limit + width_rest * .5 + 40.0)
	rest_left = cx - rest_width(tiles, 1.0) * .5
	# The swell: each keycap grows with the cursor's distance from its rest position.
	var top_rest: float = baseline - TILE.y * rest
	var prox: float = clampf(1.0 - (top_rest - m.y) / NEAR_BAND, 0.0, 1.0) if m.y <= size.y + 4.0 else 0.0
	var x: float = cx - width_rest * .5
	for t in tiles:
		var w: float = float(t.w) * rest
		var c: float = x + w * .5
		var dx: float = maxf(0.0, absf(m.x - c) - (float(t.w) - TILE.x) * .5 * rest)
		var goal: float = rest * (1.0 + MAG * open * prox * exp(-pow(dx / MAG_REACH, 2.0)))
		var now: float = float(scale_of.get(t.id, rest))
		scale_of[t.id] = lerpf(now, goal, 1.0 - exp(-14.0 * delta))
		x += w + GAP
	# Lay the row out at the eased sizes, growing upwards. Like a dock, the spot under the cursor
	# stays under the cursor (the row grows outwards from it); away from the row it grows from
	# its centre.
	var total: float = GAP * maxi(0, tiles.size() - 1)
	for t in tiles:
		total += float(t.w) * float(scale_of[t.id])
	x = cx - total * .5
	if prox > 0.0 and not tiles.is_empty():
		var start_rest: float = cx - width_rest * .5
		var mx: float = clampf(m.x, start_rest, start_rest + width_rest)
		var walk: float = start_rest
		var grown: float = 0.0
		for i in range(tiles.size()):
			var w_rest: float = float(tiles[i].w) * rest
			var w_now: float = float(tiles[i].w) * float(scale_of[tiles[i].id])
			if mx <= walk + w_rest:
				grown += (mx - walk) / w_rest * w_now
				break
			walk += w_rest
			grown += w_now
			if i < tiles.size() - 1:
				if mx <= walk + GAP:
					grown += mx - walk
					break
				walk += GAP
				grown += GAP
		x = lerpf(x, mx - grown, prox * open)
	if bar_fx != null:
		x += bar_fx.lean()
	hover_id = ""
	for t in tiles:
		var s: float = float(scale_of[t.id])
		var sz := Vector2(float(t.w) * s, TILE.y * s)
		var shake: float = sin(clock * 70.0) * 5.0 * float(deny.get(t.id, 0.0))
		var r := Rect2(Vector2(x + shake, baseline - sz.y), sz)
		t["rect"] = r
		var b: Button = t.b
		b.position = r.position
		b.size = r.size
		if b.is_hovered() or (mouse_override.x >= 0.0 and r.has_point(m)):
			hover_id = str(t.id)
		x += sz.x + GAP
	# A keycap that has just become ready gives one bright beat.
	for t in tiles:
		var ready: bool = state(t).ready
		if ready and not bool(was_ready.get(t.id, true)):
			pulse[t.id] = maxf(float(pulse.get(t.id, 0.0)), .7)
		was_ready[t.id] = ready
	for d in [pulse, deny, absorb]:
		for id in d.keys():
			d[id] = float(d[id]) - delta * (3.0 if is_same(d, deny) else (1.6 if is_same(d, pulse) else 4.0))
			if float(d[id]) <= 0.0:
				d.erase(id)
	update_sparks(delta)
	if hover_id == "ult":
		aim_clock -= delta
		if aim_clock <= 0.0:
			aim_clock = .3
			aim_point = Vector2.INF if game.sim.ultimate_kind() in FIELD_WIDE else game.sim.densest_point()
	else:
		aim_clock = 0.0
	if hover_id != "":
		card_id = hover_id
	card_a = lerpf(card_a, 1.0 if hover_id != "" else 0.0, 1.0 - exp(-(16.0 if hover_id != "" else 10.0) * delta))
	queue_redraw()

func spark_target() -> String:
	# Sparks feed whatever is still charging: the ultimate first, then the overload.
	var sim = game.sim
	if not tile_of("ult").is_empty() and not sim.ultimate_ready() and sim.ult.is_empty():
		return "ult"
	if not tile_of("overload").is_empty() and float(sim.overload_t) <= 0.0 and float(sim.overload_cd) <= 0.0 and float(sim.overload_charge) < 1.0:
		return "overload"
	for t in tiles:
		if str(t.kind) == "rig":
			var st: Dictionary = state(t)
			if not bool(st.ready) and not bool(st.active) and float(st.cool) <= 0.0:
				return str(t.id)
	return ""

func update_sparks(delta: float) -> void:
	var target: String = spark_target()
	if kill_fresh > 0 and target != "" and not kill_points.is_empty() and game.sim.mode in ["wave", "boss"]:
		spark_budget = minf(2.0, spark_budget + delta * SPARK_RATE)
	kill_fresh = 0
	while spark_budget >= 1.0 and sparks.size() < SPARK_CAP and target != "":
		spark_budget -= 1.0
		var from: Vector2 = field_to_local(kill_points[randi() % kill_points.size()])
		if not Rect2(Vector2.ZERO, size).has_point(from):
			continue
		sparks.append({"from": from, "id": target, "age": 0.0, "dur": randf_range(.7, 1.0), "side": randf_range(-1.0, 1.0)})
	for i in range(sparks.size() - 1, -1, -1):
		var sp: Dictionary = sparks[i]
		sp.age = float(sp.age) + delta
		if float(sp.age) >= float(sp.dur):
			absorb[sp.id] = 1.0
			sparks.remove_at(i)
		elif tile_of(str(sp.id)).is_empty():
			sparks.remove_at(i)

func spark_at(sp: Dictionary, u: float) -> Vector2:
	var t: Dictionary = tile_of(str(sp.id))
	var to: Vector2 = Rect2(t.rect).get_center() if t.has("rect") else Vector2(size.x * .5, baseline)
	var from: Vector2 = sp.from
	var ctrl: Vector2 = (from + to) * .5 + Vector2(float(sp.side) * 140.0, -150.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	return from.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)

func draw_sparks() -> void:
	for sp in sparks:
		var u: float = float(sp.age) / float(sp.dur)
		var a: float = clampf(u / .15, 0.0, 1.0)
		var pts := PackedVector2Array()
		var cs := PackedColorArray()
		for k in range(5):
			var uk: float = maxf(0.0, u - .05 * (4 - k))
			pts.append(spark_at(sp, uk))
			cs.append(Color(ACCENT, a * .55 * k / 4.0))
		draw_polyline_colors(pts, cs, 1.6, true)
		draw_circle(pts[4], 2.4, Color(ACCENT.lerp(Color.WHITE, .5), a))

func draw_preview() -> void:
	# Hovering a keycap shows what it will touch on the field.
	if card_a < .02:
		return
	var a: float = card_a
	var t: Dictionary = tile_of(card_id)
	if not t.has("rect"):
		return
	var from: Vector2 = Vector2(Rect2(t.rect).get_center().x, Rect2(t.rect).position.y)
	var sim = game.sim
	if card_id == "overload":
		for i in range(sim.STAGE_COUNT):
			if not sim.owned[i]:
				continue
			var at: Vector2 = field_to_local(sim.weapon_origin(i))
			var ctrl: Vector2 = (from + at) * .5 + Vector2(0, -90)
			var pts := PackedVector2Array()
			for k in range(17):
				var e: float = k / 16.0
				pts.append(from.lerp(ctrl, e).lerp(ctrl.lerp(at, e), e))
			# A dashed line whose dashes flow up from the keycap to each gun.
			var flow: int = int(clock * 6.0)
			for k in range(16):
				if (k - flow) % 4 < 2:
					draw_line(pts[k], pts[k + 1], Color(ACCENT, .45 * a), 1.4, true)
			var r: float = 15.0 + 3.0 * sin(clock * 6.0 + i)
			draw_arc(at, r, 0, TAU, 28, Color(ACCENT, .85 * a), 2.0, true)
			draw_arc(at, r + 6.0, clock * 2.0, clock * 2.0 + 1.6, 12, Color(ACCENT, .5 * a), 1.4, true)
	elif card_id == "ult":
		if aim_point == Vector2.INF:
			# Field-wide strikes: rings sweep out from the core.
			var core: Vector2 = field_to_local(sim.defense_position())
			for k in range(3):
				var f: float = fposmod(clock * .6 + k / 3.0, 1.0)
				draw_arc(core, 60.0 + f * 520.0, 0, TAU, 96, Color(ACCENT, (1.0 - f) * .5 * a), 2.0, true)
		else:
			var at: Vector2 = field_to_local(aim_point)
			var spin: float = clock * 1.4
			for k in range(4):
				var a0: float = spin + k * PI * .5
				draw_arc(at, 46.0, a0, a0 + .9, 12, Color(ACCENT, .9 * a), 2.2, true)
			var f2: float = fposmod(clock * 1.2, 1.0)
			draw_arc(at, 20.0 + f2 * 70.0, 0, TAU, 48, Color(ACCENT, (1.0 - f2) * .6 * a), 1.6, true)
			draw_circle(at, 3.0, Color(ACCENT, a))
			draw_line(from, at, Color(ACCENT, .25 * a), 1.0, true)

func draw_sheen() -> void:
	# A soft light under the cursor on whichever bar button it is over.
	var m: Vector2 = pointer()
	var rects: Array[Rect2] = []
	for t in tiles:
		rects.append(t.rect)
	if bar_fx != null:
		for b in bar_fx.magnets:
			if is_instance_valid(b) and b.visible:
				rects.append(Rect2(b.get_global_rect().position - get_global_rect().position, b.size))
	for r in rects:
		if r.has_point(m):
			var half: Vector2 = Vector2(sheen.width, sheen.height) * .5
			draw_texture_rect_region(sheen, r, Rect2(r.position - (m - half), r.size))

# --- what each keycap shows ---

func state(t: Dictionary) -> Dictionary:
	# {ready, active, k (0..1 charge or time left), line (short state text), cool (seconds left)}
	var sim = game.sim
	match str(t.kind):
		"skill":
			var tag: String = t.id
			var cd: float = float(sim.skill_cd.get(tag, 0.0))
			var full: float = float(sim.SKILLS[tag].cd)
			var aiming: bool = game.skill_aim == tag
			if aiming:
				return {"ready": true, "active": true, "k": 1.0, "line": game.words("点击战场指定释放位置 · 右键取消", "Click the field · right-click cancels"), "cool": 0.0}
			if cd > 0.0:
				return {"ready": false, "active": false, "k": 1.0 - cd / full, "line": game.words("冷却剩余 %d 秒", "Cooling %ds") % ceili(cd), "cool": cd}
			return {"ready": true, "active": false, "k": 1.0, "line": game.words("就绪 · 按 %s", "Ready · press %s") % str(t.key), "cool": 0.0}
		"overload":
			var LateGame = sim.LateGame
			if float(sim.overload_t) > 0.0:
				return {"ready": false, "active": true, "k": float(sim.overload_t) / LateGame.overload_time(sim), "line": game.words("核心过载 · 剩余 %.1f s", "Overloading %.1fs") % float(sim.overload_t), "cool": 0.0}
			if float(sim.overload_cd) > 0.0:
				return {"ready": false, "active": false, "k": 1.0 - float(sim.overload_cd) / (LateGame.Machines.MISS_WAIT if float(sim.overload_charge) >= 1.0 else LateGame.overload_cooldown(sim)), "line": game.words("冷却剩余 %d 秒", "Cooling %ds") % ceili(float(sim.overload_cd)), "cool": float(sim.overload_cd)}
			if LateGame.overload_ready(sim):
				return {"ready": true, "active": false, "k": 1.0, "line": game.words("就绪 · 拖动拉杆或按 E", "Ready · drag the lever or press E"), "cool": 0.0}
			return {"ready": false, "active": false, "k": float(sim.overload_charge), "line": game.words("充能 %d%% · 交战与击毁目标可获得充能", "Charging %d%% · fighting and kills charge it") % int(float(sim.overload_charge) * 100.0), "cool": 0.0}
		"rig":
			return rig_state(str(t.type))
		"call":
			return {"ready": true, "active": false, "k": 1.0, "line": game.words("按空格，本波剩余敌人立即来袭 · 本波收入照付", "Space: the rest of the wave comes in now · its income is paid"), "cool": 0.0}
		_:
			if game.rigs.armed():
				return {"ready": true, "active": true, "k": 1.0, "line": game.rigs.arm_line(), "cool": 0.0}
			if not sim.ult.is_empty() and not sim.ult_unlimited:
				return {"ready": false, "active": true, "k": 1.0, "line": game.words("打击执行中", "Striking"), "cool": 0.0}
			if sim.ultimate_ready():
				return {"ready": true, "active": false, "k": 1.0, "line": game.words("就绪 · 按 Q 启动", "Ready · Q to launch"), "cool": 0.0}
			return {"ready": false, "active": false, "k": float(sim.ult_charge), "line": game.words("充能 %d%% · 随战斗时间及击毁目标持续充能", "Charging %d%% · battle time and kills charge it") % int(float(sim.ult_charge) * 100.0), "cool": 0.0}

func rig_state(type: String) -> Dictionary:
	var sim = game.sim
	var Machines = sim.LateGame.Machines
	if type == "cord" and float(sim.fly_t) > 0.0:
		return {"ready": false, "active": true, "k": float(sim.fly_t) / Machines.FLY_TIME, "line": game.words("高速运转 · 剩余 %.1f s · 射速 +%d%%", "Spinning %.1fs · fire rate +%d%%") % [float(sim.fly_t), roundi((Machines.fire_rate(sim) - 1.0) * 100.0)], "cool": 0.0}
	if type == "hammer" and float(sim.quake_t) > 0.0:
		return {"ready": false, "active": true, "k": float(sim.quake_t) / float(sim.quake_full), "line": game.words("定身中 %.1fs", "Pinned %.1fs") % float(sim.quake_t), "cool": 0.0}
	if type in sim.machine_up:
		var u: Dictionary = game.rigs.entry_of(type)
		var left: float = float(u.get("left", 0.0))
		return {"ready": true, "active": false, "k": 1.0, "line": game.words("已弹出 · 在战场上操作 · 还剩 %.1fs", "Up · work it on the field · %.1fs left") % left, "cool": 0.0}
	var cd: float = float(sim.machine_cd.get(type, 0.0))
	if cd > 0.0:
		return {"ready": false, "active": false, "k": 1.0 - cd / (Machines.MISS_WAIT if float(sim.machine_charge.get(type, 0.0)) >= 1.0 else Machines.every(sim, type) * .5), "line": game.words("冷却剩余 %d 秒", "Cooling %ds") % ceili(cd), "cool": cd}
	var charge: float = float(sim.machine_charge.get(type, 0.0))
	return {"ready": false, "active": false, "k": charge, "line": game.words("充能 %d%% · 交战与击毁目标可获得充能", "Charging %d%% · fighting and kills charge it") % int(charge * 100.0), "cool": 0.0}

func title_of(t: Dictionary) -> String:
	match str(t.kind):
		"rig":
			match str(t.type):
				"cord": return game.words("手动飞轮", "Pull-Start Flywheel")
				"hammer": return game.words("重锤", "Wedge Hammer")
			return game.words("铡刀", "Guillotine")
		"skill":
			return game.protocol_ui.t(game.sim.SKILLS[t.id].n)
		"overload":
			return game.words("核心过载", "Core Overload")
		"call":
			return game.words("提前叫波", "Call the Wave")
		_:
			return game.sim.ultimate_name()

func text_of(t: Dictionary) -> String:
	var Machines = game.sim.LateGame.Machines
	match str(t.kind):
		"rig":
			var type: String = t.type
			var every: int = roundi(Machines.every(game.sim, type))
			match type:
				"cord":
					return game.words("拉动绳索，将飞轮加速至目标转速。激活后持续 %d 秒，所有武器射速提升 %d%%。约每 %d 秒可发动一次。", "Pull it up to speed: it holds for %d s and every gun fires %d%% faster. About every %d s.") % [roundi(Machines.FLY_TIME), roundi((Machines.FLY_RATE + Machines.power(game.sim, type)) * 100.0), every]
				"hammer":
					return game.words("重锤将楔子完全打入，释放全场冲击波，击退敌人并使其定身 %.1f–%.1f 秒。重锤举升越高，定身时间越长。Boss 被定身期间，其倒计时暂停。约每 %d 秒发动一次。", "Drive the wedge home: the last blow knocks everything back and pins it for %.1f to %.1f s, longer from higher; a pinned colossus's countdown waits. About every %d s.") % [Machines.STUN_MIN, Machines.STUN_MAX + Machines.power(game.sim, type), every]
			return game.words("铡刀落下，沿落刀方向展开大裂隙。裂隙可直接消灭接触的普通敌人（看着眼熟？），使 Boss 损失 %d%% 生命值。约每 %d 秒触发一次。", "Press the blade through the cable: it cracks the field open. All the crack touches is removed; a colossus loses %d%% of its life. About every %d s.") % [roundi(Machines.SLASH_BOSS * 100.0), every]
		"skill":
			return game.protocol_ui.t(game.sim.SKILLS[t.id].d)
		"overload":
			return game.words("%d 秒内所有武器射速提升 100%%，并附带击穿护盾效果。冷却时间 %d 秒。", "Every gun fires twice as fast for %d s, and bastion shields burst. Then %d s to cool.") % [roundi(game.sim.LateGame.overload_time(game.sim)), roundi(game.sim.LateGame.overload_cooldown(game.sim))]
		"call":
			return game.words("觉得这一波太轻松？本波还没出现的敌人立即全部来袭，这一波本来能赚到的收入立刻到账，打完就进入休息。", "Too easy? Everything still to come this wave comes in at once; the income the wave would have paid is paid now, and the break follows when it is cleared.")
		_:
			return game.words("本章终极打击 · 对巨型威胁造成固定比例伤害，连续命中时伤害逐次衰减", "This chapter's doomsday strike. Against a colossus it takes a fixed share, less with each further hit.")

# --- painting ---

func _draw() -> void:
	if tiles.is_empty():
		return
	var font: Font = game.font
	# One plate groups the row.
	var first: Rect2 = tiles[0].rect
	var last: Rect2 = tiles[tiles.size() - 1].rect
	var plate := Rect2(Vector2(first.position.x - 10.0, baseline - TILE.y * lerpf(.82, 1.0, open) - 10.0), Vector2(last.end.x - first.position.x + 20.0, TILE.y * lerpf(.82, 1.0, open) + 20.0))
	var pb := StyleBoxFlat.new()
	pb.bg_color = Color(.035, .035, .035, .55 + .35 * open)
	pb.border_color = Color(.24, .24, .24, .35 + .45 * open)
	pb.set_border_width_all(1)
	pb.set_corner_radius_all(12)
	draw_style_box(pb, plate)
	draw_preview()
	for t in tiles:
		draw_tile(t, font)
	draw_sheen()
	draw_sparks()
	var flown: bool = game.rigs.arm_out() > 0.0
	if card_a > .02:
		for t in tiles:
			if str(t.id) == card_id and not (flown and str(t.kind) == "ult"):
				draw_card(t, font)
	if flown:
		draw_launcher(font)

func draw_slot(r: Rect2, font: Font) -> void:
	# Where the ultimate's keycap stood while it is away. A click here sends it back.
	var box := StyleBoxFlat.new()
	box.bg_color = Color(.035, .035, .035, .7)
	box.border_color = Color("3c3c3c")
	box.set_border_width_all(1)
	box.set_corner_radius_all(int(9.0 * r.size.y / TILE.y))
	draw_style_box(box, r)
	draw_string(font, Vector2(r.position.x, r.get_center().y + 5.0), game.words("Q 取消", "Q cancels"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, DIM)

func draw_launcher(font: Font) -> void:
	# The ultimate's keycap, off the dock: at 0 it is the keycap to the pixel, at 1 the panel.
	var home: Dictionary = tile_of("ult")
	if not home.has("rect"):
		return
	var out: float = game.rigs.arm_out()
	var from: Rect2 = home.rect
	var r: Rect2 = game.rigs.arm_rect(from)
	var s: float = lerpf(from.size.y / TILE.y, 1.0, out)
	var beat: float = .5 + .5 * sin(clock * 4.0)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(9.0 * s + 5.0 * out))
	box.bg_color = Color("2a2110").lerp(Color(.035, .04, .055, .96), out)
	box.border_color = ACCENT.lerp(Color.WHITE, .25 * beat)
	box.set_border_width_all(2)
	box.shadow_color = Color(ACCENT, .18 + .2 * beat)
	box.shadow_size = int(8.0 * s)
	draw_style_box(box, r)
	var c := Vector2(r.position.x + 30.0 * s, r.position.y + TILE.y * .5 * s)
	var room: float = r.size.x - 64.0 * s
	glyph("ult", c, 13.0 * s, ACCENT.lerp(Color.WHITE, .35))
	draw_string(font, Vector2(r.position.x + 52.0 * s, c.y - 2.0 * s), title_of(home), HORIZONTAL_ALIGNMENT_LEFT, room, int(15.0 * s), Color(INK, .95))
	var sub: String = game.words("就绪", "READY") if out < .85 else game.rigs.arm_line()
	draw_string(font, Vector2(r.position.x + 52.0 * s, c.y + 15.0 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, room, int(12.0 * s), ACCENT)

func draw_tile(t: Dictionary, font: Font) -> void:
	var r: Rect2 = t.rect
	if str(t.kind) == "ult" and game.rigs.arm_out() > 0.0:
		draw_slot(r, font)
		return
	var s: float = r.size.y / TILE.y
	var st: Dictionary = state(t)
	var hovered: bool = str(t.id) == hover_id
	var beat: float = .5 + .5 * sin(clock * 4.0)
	var p: float = float(pulse.get(t.id, 0.0))
	var no: float = float(deny.get(t.id, 0.0))
	var took: float = float(absorb.get(t.id, 0.0))
	if bar_fx != null:
		took = maxf(took, bar_fx.wave_light(r.get_center().x) * .8)
	var amber: bool = bool(st.ready) or bool(st.active)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(9.0 * s))
	box.bg_color = Color("191919") if not bool(st.active) else Color("2a2110")
	var edge: Color = Color("3c3c3c")
	if amber:
		edge = ACCENT.lerp(Color.WHITE, .25 * beat) if bool(st.ready) else ACCENT
	if hovered:
		edge = INK if not amber else ACCENT.lerp(Color.WHITE, .5)
	if no > 0.0:
		edge = edge.lerp(Color("ff5a48"), no)
	box.border_color = edge
	box.set_border_width_all(2 if hovered or amber else 1)
	if amber:
		# Ready or running: the keycap breathes a soft amber light.
		box.shadow_color = Color(ACCENT, (.18 + .2 * beat) * (1.0 if bool(st.ready) else .7) + .4 * p)
		box.shadow_size = int((8.0 + 6.0 * p) * s)
	if took > 0.0 and not amber:
		box.shadow_color = Color(ACCENT, .35 * took)
		box.shadow_size = int(6.0 * s)
	draw_style_box(box, r)
	var inner: Rect2 = r.grow(-3.0 * s)
	if took > 0.0:
		draw_rect(inner, Color(ACCENT, .1 * took))
	var k: float = clampf(float(st.k), 0.0, 1.0)
	if not bool(st.ready) or bool(st.active):
		# Charge rises from the bottom; a running effect drains from the top.
		var h: float = inner.size.y * k
		draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - h), Vector2(inner.size.x, h)), Color(ACCENT if bool(st.active) else INK, .2 if bool(st.active) else .07))
	rim(r.grow(-1.0), k if not bool(st.ready) else 1.0, Color(ACCENT if amber else INK, .95 if amber else .55), 2.0 * s)
	if p > 0.0:
		# The beat of a use: a white wash and a ring that leaves the keycap.
		draw_rect(inner, Color(1, 1, 1, .35 * p * p))
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Color(ACCENT, p)
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(int(12.0 * s))
		draw_style_box(ring, r.grow((1.0 - p) * 18.0 * s))
	# Icon (and, on the wide ultimate, its name and charge).
	var icon_col: Color = (ACCENT.lerp(Color.WHITE, .35) if amber else Color(INK, .8 if float(st.cool) <= 0.0 else .35))
	if str(t.kind) == "ult":
		var c := Vector2(r.position.x + 30.0 * s, r.get_center().y)
		glyph(str(t.kind), c, 13.0 * s, icon_col)
		var name: String = title_of(t)
		var px: int = int(15.0 * s)
		var room: float = r.size.x - 64.0 * s
		while px > 9 and font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 1
		draw_string(font, Vector2(r.position.x + 52.0 * s, r.get_center().y - 2.0 * s), name, HORIZONTAL_ALIGNMENT_LEFT, room, px, Color(INK, .95))
		var sub: String = game.words("就绪", "READY") if bool(st.ready) else (game.words("打击执行中", "STRIKING") if bool(st.active) else "%d%%" % int(k * 100.0))
		draw_string(font, Vector2(r.position.x + 52.0 * s, r.get_center().y + 15.0 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, room, int(12.0 * s), ACCENT if amber else DIM)
	else:
		glyph(str(t.id) if str(t.kind) in ["skill", "rig", "call"] else "overload", r.get_center() - Vector2(0, 3.0 * s), 14.0 * s, icon_col)
		if float(st.cool) > 0.0:
			var num: String = "%d" % ceili(float(st.cool))
			var fs: int = int(16.0 * s)
			var nw: float = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, r.get_center() + Vector2(-nw * .5, fs * .35), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	# Hotkey chip, bottom right; the machines have none, they are worked by hand.
	var key: String = str(t.key)
	if key == "":
		return
	var ks: int = int(11.0 * s)
	var kw: float = maxf(15.0 * s, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, ks).x + 8.0 * s)
	var chip := Rect2(r.end - Vector2(kw + 4.0 * s, 18.0 * s), Vector2(kw, 14.0 * s))
	var cb := StyleBoxFlat.new()
	cb.set_corner_radius_all(int(3.0 * s))
	cb.bg_color = Color(ACCENT, .9) if p > .3 else Color("0e0e0e")
	cb.border_color = Color(ACCENT if amber else DIM, .9)
	cb.set_border_width_all(1)
	draw_style_box(cb, chip)
	var kx: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, ks).x
	draw_string(font, Vector2(chip.get_center().x - kx * .5, chip.end.y - 3.0 * s), key, HORIZONTAL_ALIGNMENT_LEFT, -1, ks, Color("111111") if p > .3 else (ACCENT if amber else INK))

func rim(r: Rect2, k: float, col: Color, width: float) -> void:
	# A sweep round the keycap's rim, clockwise from the top centre, for fraction k.
	if k <= 0.001:
		return
	var pts: PackedVector2Array = [Vector2(r.get_center().x, r.position.y), Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position, Vector2(r.get_center().x, r.position.y)]
	var total: float = 2.0 * (r.size.x + r.size.y)
	var left: float = total * k
	var out: PackedVector2Array = [pts[0]]
	for i in range(1, pts.size()):
		var seg: float = pts[i - 1].distance_to(pts[i])
		if left >= seg:
			out.append(pts[i])
			left -= seg
		else:
			out.append(pts[i - 1].lerp(pts[i], left / seg))
			break
	if out.size() >= 2:
		draw_polyline(out, col, width, true)

func draw_card(t: Dictionary, font: Font) -> void:
	# What the keycap does and where it stands, raised over it.
	var r: Rect2 = t.rect
	var st: Dictionary = state(t)
	var a: float = card_a
	var w: float = 300.0
	var title: String = title_of(t)
	var body: String = text_of(t)
	var body_h: float = font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 13).y
	var h: float = 34.0 + body_h + 30.0
	var x: float = clampf(r.get_center().x - w * .5, 12.0, size.x - w - 12.0)
	var y: float = r.position.y - h - 14.0 - (1.0 - a) * 10.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(.07, .07, .07, .96 * a)
	box.border_color = Color(ACCENT if bool(st.ready) or bool(st.active) else Color("5a5a5a"), a)
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.shadow_color = Color(0, 0, 0, .5 * a)
	box.shadow_size = 12
	draw_style_box(box, Rect2(x, y, w, h))
	# A small pointer down to the keycap.
	var tip := Vector2(clampf(r.get_center().x, x + 16.0, x + w - 16.0), y + h)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, 0), tip + Vector2(7, 0), tip + Vector2(0, 7)]), Color(.07, .07, .07, .96 * a))
	draw_string(font, Vector2(x + 14.0, y + 24.0), title, HORIZONTAL_ALIGNMENT_LEFT, w - 70.0, 16, Color(INK, a))
	var key: String = "[%s]" % str(t.key) if str(t.key) != "" else ""
	var kw: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(x + w - 14.0 - kw, y + 24.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT, a))
	draw_multiline_string(font, Vector2(x + 14.0, y + 48.0), body, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 13, -1, Color(Color("b8b8b8"), a))
	draw_string(font, Vector2(x + 14.0, y + h - 12.0), str(st.line), HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 13, Color(ACCENT if bool(st.ready) or bool(st.active) else DIM, a))

func glyph(kind: String, c: Vector2, r: float, col: Color) -> void:
	var w: float = maxf(1.4, r * .16)
	match kind:
		"burn":
			var outer := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * .3, -r * .45), c + Vector2(r * .6, r * .1), c + Vector2(r * .5, r * .62), c + Vector2(0, r * .9), c + Vector2(-r * .5, r * .62), c + Vector2(-r * .6, r * .15), c + Vector2(-r * .3, -r * .2), c + Vector2(-r * .12, -r * .55)])
			draw_colored_polygon(outer, Color(col, col.a * .85))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * .2), c + Vector2(r * .28, r * .3), c + Vector2(0, r * .72), c + Vector2(-r * .28, r * .3)]), Color(1, .96, .85, col.a))
		"frost":
			for j in range(3):
				var d: Vector2 = Vector2.from_angle(j * PI / 3.0 + PI * .5)
				draw_line(c - d * r, c + d * r, col, w, true)
				for sgn in [-1.0, 1.0]:
					var at: Vector2 = c + d * r * .6 * sgn
					draw_line(at, at + (d * sgn * .5 + d.orthogonal() * .45).normalized() * r * .32, col, w * .8, true)
					draw_line(at, at + (d * sgn * .5 - d.orthogonal() * .45).normalized() * r * .32, col, w * .8, true)
		"shock":
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * .25, -r), c + Vector2(-r * .45, r * .1), c + Vector2(r * .02, r * .1), c + Vector2(-r * .25, r), c + Vector2(r * .5, -r * .15), c + Vector2(r * .02, -r * .15)]), col)
		"blast":
			draw_circle(c, r * .3, col)
			for j in range(8):
				var d: Vector2 = Vector2.from_angle(j * TAU / 8.0 + .2)
				draw_line(c + d * r * .5, c + d * r * (1.0 if j % 2 == 0 else .78), col, w, true)
		"cull":
			draw_arc(c, r * .7, 0, TAU, 24, col, w, true)
			for j in range(4):
				var d: Vector2 = Vector2.from_angle(j * PI * .5)
				draw_line(c + d * r * .35, c + d * r, col, w, true)
			draw_circle(c, r * .14, col)
		"rig_cord":
			# The flywheel and its rope.
			draw_arc(c + Vector2(-r * .15, -r * .15), r * .68, 0, TAU, 24, col, w * 1.3, true)
			draw_circle(c + Vector2(-r * .15, -r * .15), r * .16, col)
			draw_line(c + Vector2(r * .53, -r * .15), c + Vector2(r * .53, r * .95), col, w, true)
			draw_circle(c + Vector2(r * .53, r * .95), r * .14, col)
		"rig_hammer":
			# A heavy head on its shaft.
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * .85, -r * .85), c + Vector2(r * .85, -r * .85), c + Vector2(r * .85, -r * .15), c + Vector2(-r * .85, -r * .15)]), col)
			draw_line(c + Vector2(0, -r * .15), c + Vector2(0, r), col, w * 2.0, true)
		"rig_knife":
			# The blade on its hinge, coming down.
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * .8, -r * .75), c + Vector2(-r * .35, -r), c + Vector2(r * .95, r * .3), c + Vector2(r * .3, r * .75)]), col)
			draw_circle(c + Vector2(-r * .62, -r * .62), r * .13, Color(.1, .1, .1, col.a))
			draw_line(c + Vector2(-r, r * .85), c + Vector2(r, r * .85), col, w, true)
		"call":
			# Fast-forward: two solid chevrons pointing on, with a bar.
			for j in range(2):
				var x0: float = -r * .85 + j * r * .78
				draw_colored_polygon(PackedVector2Array([c + Vector2(x0, -r * .7), c + Vector2(x0 + r * .78, 0), c + Vector2(x0, r * .7)]), col)
			draw_line(c + Vector2(r * .82, -r * .7), c + Vector2(r * .82, r * .7), col, w * 1.4, true)
		"overload":
			# A core with two chevrons climbing out of it.
			draw_arc(c + Vector2(0, r * .35), r * .42, 0, TAU, 20, col, w, true)
			draw_circle(c + Vector2(0, r * .35), r * .16, col)
			for j in range(2):
				var y: float = -r * (.2 + .42 * j)
				draw_polyline(PackedVector2Array([c + Vector2(-r * .55, y + r * .3), c + Vector2(0, y - r * .05), c + Vector2(r * .55, y + r * .3)]), col, w, true)
		_:
			# The ultimate: an eight-point star burst.
			var pts := PackedVector2Array()
			for j in range(16):
				pts.append(c + Vector2.from_angle(j * TAU / 16.0 - PI * .5) * r * (1.0 if j % 2 == 0 else .42))
			draw_colored_polygon(pts, Color(col, col.a * .9))
