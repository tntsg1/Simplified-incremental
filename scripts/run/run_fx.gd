extends Node2D
# Expedition (TODO 447): what the fight shows of the build. A child of the battlefield (its space):
# - every gun the run owns, standing apart, each looking its level — bigger, more barrels or
#   rings, the gold rising from a white outline at level 1 to a gold glow at level 5;
# - a number on every hit, bigger for bigger hits, gold when the build multiplied it (the numbers
#   of one target merge for a moment instead of piling up; the modules' own words ride over their
#   chips in the strip, run_chips.gd);
# - a burst on every kill, and the chain module's shockwave.
# The classic turret glyphs are switched off for the expedition (field.skip "weapons").
const D = preload("res://scripts/run/run_data.gd")
const ZoneBackdrop = preload("res://scripts/zone_backdrop.gd")
const INK := Color("ededed")
const DIM := Color("8a8a8a")
const GOLD := Color("ffc94d")
const HOT := Color(1, .62, .4)
const BG := Color("101010")
const GLOW = preload("res://assets/glow.svg")
const GunArt = preload("res://scripts/run/run_gun_art.gd")

func clk() -> float:
	return icon_clock if not icon.is_empty() or field == null else float(field.clock)

var field = null
var sim = null
var run = null
var font: Font
var numbers: Array = []   # {pos, value, mult, age, drift}
var hit_peak: float = 1.0  # the biggest hit lately (TODO 478): a number is big or huge by its share of it
const NUMBER_CAP := 40     # numbers on screen at once (TODO 478: was 70)
const BURST_CAP := 30
var bursts: Array = []    # {pos, age, big, gold}
var waves: Array = []     # {pos, age}
var folds: Array = []     # the fold engine's strikes: {pos, sent, age} (TODO 462)
var fire_flash: Dictionary = {}  # weapon index -> seconds of muzzle light left
var shown: bool = true
# Icon mode (cards, run_card.gd): draw only one thing at the origin — {"weapon": idx, "level": n}
# or {"module": id} — in the same silhouette language as the field.
var icon: Dictionary = {}
var icon_clock: float = 0.0
var icon_rim: Color = Color(.72, .5, .9)
var muzzle: Dictionary = {}         # weapon index -> where its shots leave (set as it is drawn)
var known_levels: Dictionary = {}   # weapon index -> level at the last fight (to show an upgrade)
var level_ups: Dictionary = {}      # weapon index -> {from, to, age}
var tracers: Array = []            # {from, to, age}: a shot's bright line, gun to target
var part_flash: Dictionary = {}     # module id -> seconds of light left on its part, on every gun
var hand_pops: Array = []           # TODO 480: the hand's bonus paid: {pos, age, kind}

func fight_started() -> void:
	# Guns raised in the shop since the last fight pop and say so as the fight opens.
	for w in run.weapons:
		var idx: int = int(w.idx)
		var lv: int = int(w.level)
		var before: int = int(known_levels.get(idx, 0))
		if before > 0 and lv > before:
			level_ups[idx] = {"from": before, "to": lv, "age": -.35}
		elif before == 0 and not known_levels.is_empty():
			level_ups[idx] = {"from": 0, "to": lv, "age": -.35}
		known_levels[idx] = lv

func setup(f, s, r, use_font: Font) -> void:
	field = f
	sim = s
	run = r
	font = use_font
	known_levels.clear()
	level_ups.clear()

func on_screen(at: Vector2) -> Vector2:
	# Threats are often hit as they come over the top edge: keep their numbers in view.
	var top: float = float(sim.spawn_rect.position.y) + 74.0
	return Vector2(at.x, maxf(at.y, top))

func on_hit(at_in: Vector2, amount: float, mult: float, weapon: int, killed: bool) -> void:
	if not shown:
		return
	var at: Vector2 = on_screen(at_in)
	hit_peak = maxf(hit_peak * .9985, amount)
	# One target's numbers merge for a beat: a stack reads as one growing number.
	for n in numbers:
		if float(n.age) < .7 and Vector2(n.get("at", n.pos)).distance_to(at) < 50.0:
			n.value = float(n.value) + amount
			n.last = amount
			n.hits = int(n.get("hits", 1)) + 1
			n.mult = maxf(float(n.mult), mult)
			n.age = minf(float(n.age), .15)
			n.pop = 1.0
			break
	if numbers.size() < NUMBER_CAP and not numbers.any(func(n): return float(n.age) < .7 and Vector2(n.get("at", n.pos)).distance_to(at) < 50.0):
		numbers.append({"pos": at + Vector2(randf_range(-8, 8), -70), "at": at, "value": amount, "mult": mult, "age": 0.0, "drift": randf_range(-12, 12), "pop": 1.0})
	if killed and bursts.size() < BURST_CAP:
		bursts.append({"pos": at, "age": 0.0, "big": amount > 120.0 or mult > 1.8, "gold": mult > 1.4, "seed": randi()})
	if weapon >= 0:
		fire_flash[weapon] = .12

func on_module(id: String, _text: String, at: Vector2) -> void:
	part_flash[id] = .3
	if id == "chain" and waves.size() < 16:
		waves.append({"pos": at, "age": 0.0})

func on_hand(kind: String, at: Vector2) -> void:
	# The picked target shot down paid its bonus: a "+1" rises (a point), or the crack rings out.
	if hand_pops.size() < 8:
		hand_pops.append({"pos": at, "age": 0.0, "kind": kind})

func on_strike(kind: String, _index: int, origin: Vector2, _destination: Vector2, points: PackedVector2Array, _critical: bool) -> void:
	# The fold engine's strike (combat.gd fold_space): where space folded, and where each threat
	# was sent back to, in the run's gold.
	if kind == "fold" and folds.size() < 6:
		folds.append({"pos": origin, "sent": points, "age": 0.0})

func on_fired(weapon: int, from: Vector2, to: Vector2, _critical: bool) -> void:
	fire_flash[weapon] = .1
	var body: int = int(sim.body_of.get(weapon, -1))
	if body >= 0 and field.has_method("on_body_fired"):
		field.on_body_fired(0, body, from, to, false)  # the rooftop gun turns, kicks and flashes
	if weapon == 5 or weapon == 9:
		return  # (the slingshot's mass and the fold draw their own way: no straight tracer)
	if shown and tracers.size() < 24 and to.distance_to(from) > 20.0:
		tracers.append({"weapon": weapon, "to": to, "age": 0.0})

func _process(delta: float) -> void:
	if not icon.is_empty():
		icon_clock += delta
		queue_redraw()
		return
	for n in numbers:
		n.age = float(n.age) + delta
		n.pop = maxf(0.0, float(n.pop) - delta * 5.0)
	numbers = numbers.filter(func(n): return float(n.age) < 1.1)
	for b in bursts:
		b.age = float(b.age) + delta
	bursts = bursts.filter(func(b): return float(b.age) < .6)
	for w in waves:
		w.age = float(w.age) + delta
	waves = waves.filter(func(w): return float(w.age) < .55)
	for fd in folds:
		fd.age = float(fd.age) + delta
	folds = folds.filter(func(fd): return float(fd.age) < .7)
	for k in level_ups.keys():
		level_ups[k].age = float(level_ups[k].age) + delta
		if float(level_ups[k].age) > 1.6:
			level_ups.erase(k)
	for tr in tracers:
		tr.age = float(tr.age) + delta
	tracers = tracers.filter(func(tr): return float(tr.age) < .4)
	for hp in hand_pops:
		hp.age = float(hp.age) + delta
	hand_pops = hand_pops.filter(func(hp): return float(hp.age) < 1.0)
	for k in part_flash.keys():
		part_flash[k] = float(part_flash[k]) - delta
		if float(part_flash[k]) <= 0.0:
			part_flash.erase(k)
	for k in fire_flash.keys():
		fire_flash[k] = float(fire_flash[k]) - delta
		if float(fire_flash[k]) <= 0.0:
			fire_flash.erase(k)
	queue_redraw()

func _draw() -> void:
	if not icon.is_empty():
		draw_icon()
		return
	if run == null:
		return
	if shown:
		pass  # (the guns stand on the skyline's own rooftops, as in the classic mode: no extra towers)
		draw_battery()
		for w in run.weapons:
			draw_turret(int(w.idx), int(w.level))
		draw_chapter_fx()
		draw_moves()
		draw_hand()
	# The shots: each a bright line from the gun to where it hits and a flash with sparks there. (TODO 520: gathered
	# by kind and drawn together, a few draw calls for every shot on the screen.)
	var wide := PackedVector2Array()
	var wide_c := PackedColorArray()
	var core := PackedVector2Array()
	var core_c := PackedColorArray()
	var tip := PackedVector2Array()
	var tip_c := PackedColorArray()
	var spark := PackedVector2Array()
	var spark_c := PackedColorArray()
	var flashes: Array = []
	for tr in tracers:
		# A shot: a bright line from the gun to where it hits, a flash there, both gone in 0.18 s.
		# The line lives 0.3 s (fading from its tail), the hit flash and sparks 0.4 s.
		var age: float = float(tr.age)
		var from: Vector2 = muzzle.get(int(tr.weapon), sim.weapon_origin(int(tr.weapon)))
		var to: Vector2 = tr.to
		var head: Vector2 = from.lerp(to, minf(1.0, age / .06))
		var la: float = clampf(1.0 - age / .3, 0.0, 1.0)
		if la > 0.0:
			var tail: Vector2 = from.lerp(to, clampf((age - .1) / .2, 0.0, 1.0))
			# Bright at the gun end, fading over its last 30% (the hit is the star, not the line).
			var knee: Vector2 = tail.lerp(head, .7)
			wide.append_array([tail, knee])
			wide_c.append(Color(1, .8, .45, .25 * la))
			core.append_array([tail, knee])
			core_c.append(Color(1, .97, .9, .9 * la))
			tip.append_array([knee, head])
			tip_c.append(Color(1, .97, .9, .4 * la))
		if age > .05:
			var hf: float = clampf(1.0 - (age - .05) / .35, 0.0, 1.0)
			flashes.append([to, hf])
			var seed_r := RandomNumberGenerator.new()
			seed_r.seed = int(to.x * 13.0 + to.y * 7.0)
			for k in 7:
				var d := Vector2.from_angle(seed_r.randf() * TAU)
				var q0: Vector2 = to + d * (6.0 + 26.0 * (1.0 - hf))
				spark.append_array([q0, q0 + d * 5.0 * hf])
				spark_c.append(Color(1, .9, .6, .9 * hf))
	if not wide.is_empty():
		draw_multiline_colors(wide, wide_c, 5.0, true)
		draw_multiline_colors(core, core_c, 2.0, true)
		draw_multiline_colors(tip, tip_c, 1.4, true)
	for f in flashes:
		draw_texture_rect(GLOW, Rect2(Vector2(f[0]) - Vector2.ONE * 30.0, Vector2.ONE * 60.0), false, Color(1, .88, .6, .75 * float(f[1])))
	if not spark.is_empty():
		draw_multiline_colors(spark, spark_c, 1.5, true)
	for wv in waves:
		# The chain's shockwave: a thick gold ring rolling out.
		var t: float = float(wv.age) / .55
		var e: float = 1.0 - pow(1.0 - t, 3.0)
		draw_arc(wv.pos, 10.0 + 150.0 * e, 0, TAU, 64, Color(GOLD, .8 * (1.0 - t)), 3.4 * (1.0 - t) + .8, true)
		draw_arc(wv.pos, 6.0 + 110.0 * e, 0, TAU, 64, Color(1, .95, .8, .35 * (1.0 - t)), 1.2, true)
		draw_texture_rect(GLOW, Rect2(Vector2(wv.pos) - Vector2.ONE * 60.0 * (1.0 - t * .5), Vector2.ONE * 120.0 * (1.0 - t * .5)), false, Color(1, .85, .5, .45 * (1.0 - t)))
	for b in bursts:
		draw_burst(b)
	# The hit numbers, by layer: the glows of the huge ones, every dark edge, every number, then the small "+N"s.
	# (TODO 520: a number's edge and its digits come from different glyph pages: drawn number by number they
	# split into a draw call each; by layer, a handful for all of them.)
	var laid: Array = []
	for n in numbers:
		laid.append(number_layout(n))
	for L in laid:
		if bool(L.huge):
			draw_texture_rect(GLOW, Rect2(Vector2(L.pos) + Vector2(-float(L.w) * .5 - 30.0, -int(L.size) * .9 - 20.0), Vector2(float(L.w) + 60.0, int(L.size) * 1.6 + 40.0)), false, Color(1, .85, .45, .5 * float(L.a)))
	for L in laid:
		draw_string_outline(font, Vector2(L.pos) - Vector2(float(L.w) * .5, 0), str(L.txt), HORIZONTAL_ALIGNMENT_LEFT, -1, int(L.size), 9, Color(0, 0, 0, .9 * float(L.a)))
	for L in laid:
		draw_string(font, Vector2(L.pos) - Vector2(float(L.w) * .5, 0), str(L.txt), HORIZONTAL_ALIGNMENT_LEFT, -1, int(L.size), Color(L.col, float(L.a)))
	for L in laid:
		if str(L.add) != "":
			draw_string_outline(font, Vector2(L.pos) + Vector2(float(L.w) * .5 + 3.0, -int(L.size) * .55), str(L.add), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, .85 * float(L.a)))
	for L in laid:
		if str(L.add) != "":
			draw_string(font, Vector2(L.pos) + Vector2(float(L.w) * .5 + 3.0, -int(L.size) * .55), str(L.add), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(GOLD, float(L.a)))

# --- the hand's bonuses (TODO 480, design 6): thin gold marks, no panels ---

func draw_hand() -> void:
	if sim == null or not sim.mode in ["wave", "boss"] or run == null:
		return
	var now: float = float(sim.elapsed)
	var t: float = clk()
	var cash_open: bool = int(sim.hand_cash) < int(D.HAND.cash_max)
	var plain: float = float(sim.plain_hp())
	for e in sim.enemies:
		if bool(e.dead) or bool(e.boss):
			continue
		var at: Vector2 = Vector2(e.pos)
		var r: float = float(e.get("radius", 12.0)) + 9.0
		var picked: bool = int(e.id) == int(sim.priority_id)
		if cash_open and float(e.unit_hp) * float(e.initial_members) >= float(D.HAND.big) * plain:
			# A big one: a thin breathing ring (solid once it is picked).
			if picked:
				draw_arc(at, r, 0, TAU, 40, Color(GOLD, .85), 1.6, true)
			else:
				var b: float = .5 + .5 * sin(t * 3.2 + float(e.id))
				draw_arc(at, r + 2.0 * b, 0, TAU, 40, Color(GOLD, .25 + .3 * b), 1.0, true)
		if float(e.get("crack_until", -1.0)) > now:
			# Cracked: two thin gold lines across it.
			var left: float = clampf((float(e.crack_until) - now) / float(D.HAND.crack_time), 0.0, 1.0)
			var a: float = .35 + .5 * left
			var s: float = r * .8
			draw_line(at + Vector2(-s, -s * .35), at + Vector2(s * .2, s * .1), Color(GOLD, a), 1.2, true)
			draw_line(at + Vector2(s * .2, s * .1), at + Vector2(-s * .1, s * .7), Color(GOLD, a), 1.2, true)
			draw_line(at + Vector2(s * .7, -s * .6), at + Vector2(s * .1, -s * .05), Color(GOLD, a * .8), 1.0, true)
	for hp in hand_pops:
		var k: float = float(hp.age)
		var fade: float = clampf(1.0 - k, 0.0, 1.0)
		if str(hp.kind) == "cash":
			var p: Vector2 = Vector2(hp.pos) + Vector2(0, -24.0 - 40.0 * k)
			if font != null:
				draw_string_outline(font, p - Vector2(14, 0), "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, .8 * fade))
				draw_string(font, p - Vector2(14, 0), "+1", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(GOLD, fade))
		else:
			var e2: float = 1.0 - pow(1.0 - minf(1.0, k / .6), 3.0)
			draw_arc(Vector2(hp.pos), 8.0 + float(D.HAND.crack_reach) * e2, 0, TAU, 48, Color(GOLD, .7 * fade), 1.4, true)

# --- the colossus's moves (TODO 468): thin white and gold warnings, in the field's own space ---

func draw_moves() -> void:
	if sim == null or sim.mode != "boss":
		return
	var core: Vector2 = sim.defense_position()
	var boss: Dictionary = sim.boss_actor()
	# A gun the pulse has jammed: a gold ring that runs down.
	for w in sim.suppress_until:
		var at: Vector2 = sim.weapon_origin(int(w))
		var left: float = clampf((float(sim.suppress_until[w]) - float(sim.elapsed)) / 6.0, 0.0, 1.0)
		draw_arc(at, 30.0, -PI * .5, -PI * .5 + TAU * left, 32, Color(GOLD, .9), 2.0, true)
		draw_string(font, at + Vector2(-30, 52), D.t("停火"), HORIZONTAL_ALIGNMENT_CENTER, 60, 13, Color(GOLD, .9))
	if float(sim.mirror_until) > float(sim.elapsed) and not boss.is_empty():
		draw_string(font, Vector2(core.x - 200.0, core.y + 70.0), D.t("此时攻击 Boss，伤害将反弹至核心"), HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(GOLD, .95))
	if float(sim.dilate_until) > float(sim.elapsed):
		for j in 5:
			draw_arc(core, 70.0 + j * 22.0, 0, TAU, 64, Color(INK, .16), 1.0, true)
		draw_string(font, Vector2(core.x - 100.0, core.y + 70.0), D.t("主炮射速 −%d%%") % int(round(100.0 * (1.0 - 1.0 / float(sim.dilate_k)))), HORIZONTAL_ALIGNMENT_CENTER, 200, 16, Color(GOLD, .95))
	var sk: Dictionary = sim.skill
	if sk.is_empty() or boss.is_empty():
		return
	var kind: String = str(sk.kind)
	var windup: bool = str(sk.phase) == "windup"
	if not windup:
		return
	var k: float = clampf(float(sk.age) / float(sim.boss_skill_windup(kind)), 0.0, 1.0)
	var bp: Vector2 = boss.pos
	var a: float = .25 + .6 * k
	match kind:
		"slab_drop":
			var xs: Array = sk.get("xs", [])
			for i in mini(xs.size(), 2 if sim.enraged else 1):
				var x: float = float(xs[i])
				var land := Vector2(x * .85 + core.x * .15, core.y)
				draw_line(Vector2(x, sim.spawn_rect.position.y), land, Color(INK, a * .8), 1.0, true)
				draw_arc(land, 70.0 - 50.0 * k, 0, TAU, 32, Color(GOLD, a), 1.6, true)
		"suppress_pulse":
			var guns: Array = sk.get("guns", [])
			for i in mini(guns.size(), 2 if sim.enraged else 1):
				var at: Vector2 = sim.weapon_origin(int(guns[i]))
				draw_line(bp, at, Color(INK, a * .7), 1.0, true)
				draw_arc(at, 64.0 - 36.0 * k, 0, TAU, 32, Color(GOLD, a), 1.6, true)
		"barrage":
			var spots: Array = sk.get("spots", [])
			for i in mini(spots.size(), 7 if sim.enraged else 5):
				var at2: Vector2 = spots[i]
				var blink: float = .5 + .5 * sin(clk() * 10.0 + i)
				_dashed(bp, at2, Color(INK, a * .6))
				draw_arc(at2, 12.0, 0, TAU, 20, Color(GOLD, a * blink), 1.6, true)
		"tail_sweep":
			var pts := PackedVector2Array()
			for q in 13:
				var u: float = float(q) / 12.0
				var x2: float = lerpf(sim.spawn_rect.position.x + 120.0, sim.spawn_rect.end.x - 120.0, 1.0 - u if bool(sk.get("flip", false)) else u)
				pts.append(Vector2(x2, sim.spawn_rect.position.y + 14.0 + 50.0 * sin(u * PI)))
			draw_polyline(pts, Color(GOLD, a), 1.0 + k, true)
		"ring_quake":
			for q in 12:
				var ang: float = TAU * float(q) / 12.0
				var pt: Vector2 = core + Vector2(cos(ang) * 320.0, sin(ang) * 190.0 - 60.0)
				draw_circle(pt, 3.0, Color(GOLD, a))
				var nx: Vector2 = core + Vector2(cos(ang + TAU / 12.0) * 320.0, sin(ang + TAU / 12.0) * 190.0 - 60.0)
				_dashed(pt, nx, Color(INK, a * .5))
		"mirror_nave":
			var r: float = float(boss.radius)
			for j in 2:
				draw_arc(bp, r * (1.35 + j * .3), clk() * (1.0 if j == 0 else -1.0), clk() * (1.0 if j == 0 else -1.0) + 4.2, 48, Color(GOLD if j == 0 else INK, a), 1.6, true)
			draw_string(font, Vector2(core.x - 200.0, core.y + 70.0), D.t("此时攻击 Boss，伤害将反弹至核心"), HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(GOLD, a))
		"time_dilation":
			for j in 6:
				draw_arc(bp, float(boss.radius) * (1.2 + j * .25) * (1.0 + 1.2 * (1.0 - k)), 0, TAU, 64, Color(INK, .18 + .2 * k), 1.0, true)
		"echo_collapse":
			for j in 4:
				draw_arc(core, (60.0 + j * 40.0) * (1.0 + 2.0 * (1.0 - k)), 0, TAU, 64, Color(GOLD if j % 2 == 0 else INK, a * .8), 1.2, true)
			if not sim.last_moves.is_empty():
				draw_string(font, Vector2(bp.x - 100.0, bp.y - float(boss.radius) - 30.0), D.t("重播：") + D.t(str(sim.SKILL_NAMES.get(str(sim.last_moves.back()), ""))), HORIZONTAL_ALIGNMENT_CENTER, 200, 14, Color(INK, .8))

func _dashed(from: Vector2, to: Vector2, col: Color) -> void:
	var n: int = maxi(2, int(from.distance_to(to) / 14.0))
	for i in range(0, n, 2):
		draw_line(from.lerp(to, float(i) / n), from.lerp(to, minf(1.0, (i + 1.0) / n)), col, 1.0, true)

# --- the guns ---

func draw_rooftops() -> void:
	# The building each classic rooftop gun stands on, up from the ground line to under the gun, in
	# the skyline's own language (near-black, the district's light on its top edge, a few windows).
	if int(sim.stage) != 0:
		return
	var rim: Color = rim_colour()
	for w in run.weapons:
		var k: int = int(sim.body_of.get(int(w.idx), -1))
		if k < 0:
			continue
		var at: Vector2 = sim.body_position(0, k)
		var r: float = (float(sim.BODIES[0][k].size) + 7.0) * 1.5 * float(field.body_scale_mult)
		var top: float = at.y + r * .5
		var hw: float = r * 1.05
		var ground: float = 600.0
		draw_rect(Rect2(Vector2(at.x - hw, top), Vector2(hw * 2.0, ground - top)), SHADE)
		draw_line(Vector2(at.x - hw, top), Vector2(at.x + hw, top), Color(rim, .6), 1.2)
		draw_line(Vector2(at.x - hw, top), Vector2(at.x - hw, ground), Color(rim, .25), 1.0)
		draw_line(Vector2(at.x + hw, top), Vector2(at.x + hw, ground), Color(rim, .25), 1.0)
		var wy: float = top + 12.0
		var row: int = 0
		while wy < ground - 8.0:
			for c in 4:
				if (c * 5 + row * 3 + k) % 3 != 0:
					lamp(Vector2(at.x - hw * .6 + c * hw * .4, wy), .45)
			wy += 14.0
			row += 1

func draw_chapter_fx() -> void:
	# The chapter guns' own projectiles are the campaign's (combat.gd slugs, sling); here they only
	# get the run's gold light so they read at play size (TODO 462): the slingshot's mass and the
	# orbit it gathers speed on, the driver's slug with its wake.
	for fd in folds:
		# Space drawn in: a gold ring closing on the fold's heart, a line out to each threat sent back.
		var ft: float = float(fd.age) / .7
		var fa: float = 1.0 - ft
		var rr: float = lerpf(float(sim.FOLD_RADIUS) * 1.7, float(sim.FOLD_RADIUS) * .35, ease(ft, .5))
		draw_texture_rect(GLOW, Rect2(Vector2(fd.pos) - Vector2.ONE * rr * 1.3, Vector2.ONE * rr * 2.6), false, Color(GOLD, .22 * fa))
		draw_arc(fd.pos, rr, 0.0, TAU, 64, Color(GOLD, .85 * fa), 2.5, true)
		draw_arc(fd.pos, rr * .62, 0.0, TAU, 48, Color(1, .96, .85, .5 * fa), 1.2, true)
		for q in fd.sent:
			draw_line(fd.pos, q, Color(GOLD, .55 * fa), 1.6, true)
			draw_circle(q, 3.0, Color(1, .96, .85, .9 * fa))
	if not sim.sling.is_empty():
		var c: Vector2 = sim.defense_position()
		var laps: float = float(sim.sling_laps())
		var k: float = clampf(laps / float(sim.SLING_LAPS), 0.0, 1.0)
		var p: Vector2 = sim.sling_point()
		var a: float = laps * TAU - PI * .5
		draw_arc(c, sim.SLING_RADIUS, 0.0, TAU, 96, Color(GOLD, .08 + .1 * k), 1.0, true)
		draw_arc(c, sim.SLING_RADIUS, a - .4 - 1.2 * k, a, 32, Color(GOLD, .25 + .45 * k), 2.0 + 2.5 * k, true)
		draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * (24.0 + 16.0 * k), Vector2.ONE * (48.0 + 32.0 * k)), false, Color(GOLD, .5 + .35 * k))
		draw_circle(p, 5.0 + 3.0 * k, Color(1, .96, .85))
		for j in int(floor(minf(laps, float(sim.SLING_LAPS)))):
			draw_circle(p + Vector2(-9.0 + j * 9.0, 16.0 + 6.0 * k), 2.2, GOLD)   # (a pip a lap gathered)
	for s in sim.slugs:
		var head: Vector2 = s.pos
		var tail: Vector2 = head - Vector2(s.dir) * minf(120.0, float(s.travelled))
		draw_line(tail, head, Color(GOLD, .3), 7.0, true)
		draw_line(tail.lerp(head, .45), head, Color(1, .97, .9, .95), 2.4, true)
		draw_texture_rect(GLOW, Rect2(head - Vector2.ONE * 18.0, Vector2.ONE * 36.0), false, Color(1, .86, .55, .75))

func draw_battery() -> void:
	# The guns as one battery: a faint gold band on the ground under the row (city) or a ring
	# round the core (out in space). A free gun place shows as a faint dashed plinth.
	if run.weapons.is_empty() or int(sim.stage) == 0:
		return  # (in the city the guns stand on the classic rooftops: no ground row, no empty plinths)
	if int(sim.stage) == 0:
		for slot in range(run.weapons.size(), run.weapon_slots()):
			var gp := Vector2(500.0 + [-170.0, 170.0, 380.0, -380.0][mini(slot, 3)], 536.0 + 26.0)
			var pts := PackedVector2Array([Vector2(gp.x - 34, gp.y), Vector2(gp.x - 24, gp.y - 14), Vector2(gp.x + 24, gp.y - 14), Vector2(gp.x + 34, gp.y)])
			for k in 3:
				var a0: Vector2 = pts[k]
				var a1: Vector2 = pts[k + 1]
				var n: int = int(a0.distance_to(a1) / 7.0)
				for j in range(n):
					if j % 2 == 0:
						draw_line(a0.lerp(a1, float(j) / n), a0.lerp(a1, float(j + 1) / n), Color(INK, .35), 1.2, true)
			var hint: String = D.t("空炮位")
			var hw: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(font, Vector2(gp.x - hw * .5, gp.y + 22.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, .45))
	var pts: Array = run.weapons.map(func(w): return sim.weapon_origin(int(w.idx)))
	if int(sim.stage) == 0:
		var x0: float = Vector2(pts[0]).x - 50.0
		var x1: float = Vector2(pts[pts.size() - 1]).x + 50.0
		var y: float = Vector2(pts[0]).y + 30.0
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(GOLD, .22), 1.2, true)
		draw_texture_rect(GLOW, Rect2(Vector2(x0, y - 18.0), Vector2(x1 - x0, 36.0)), false, Color(GOLD, .06))
	else:
		var c: Vector2 = sim.defense_position()
		draw_arc(c, 92.0, 0, TAU, 64, Color(GOLD, .16), 1.0, true)

# Classic bodies a gun may wear when the three rooftops are taken, in order of preference
# (stage, slot): its own thematic ones first (the well: Jupiter and Saturn, the campaign's gravity guns).
const SPARE_LOOKS := {3: [[3, 0], [3, 1]], 1: [[1, 2], [1, 0], [1, 1]], 4: [[1, 1], [2, 0], [1, 2]], 0: [[1, 0], [2, 1], [1, 1]]}

func classic_look(index: int) -> Vector2i:
	# Which classic body this gun is drawn as: the rooftop it would stand on if no other gun in the
	# run wears that silhouette, else the next one in line, so no two guns look alike (TODO 459).
	if D.GUN_LOOK.has(index):
		return D.GUN_LOOK[index]   # its own chapter's shape, the same on the roof and out in space
	var taken: Array = []
	for w in run.weapons:
		var wi: int = int(w.idx)
		if wi != index and int(sim.body_of.get(wi, -1)) >= 0:
			taken.append(str(sim.BODIES[0][int(sim.body_of[wi])].form))
	var options: Array = []
	for k in sim.BODY_PREF.get(index, [0]):
		options.append([0, int(k)])
	options.append_array(SPARE_LOOKS.get(index, [[1, 0], [1, 1], [1, 2]]))
	for o in options:
		if not str(sim.BODIES[int(o[0])][int(o[1])].form) in taken:
			return Vector2i(int(o[0]), int(o[1]))
	return Vector2i(int(options[0][0]), int(options[0][1]))

func draw_classic_gun(index: int, level: int, p: Vector2, aim: float, flash: float, pop: float) -> void:
	# The campaign's own drawing (battlefield draw_bodies -> draw_form) of a classic body, at the
	# size the carried rooftop guns have out in space. Nothing is redrawn here.
	var look: Vector2i = classic_look(index)
	var spec: Dictionary = sim.BODIES[look.x][look.y]
	var radius: float = (float(spec.size) + 7.0) * 1.5
	var carried: float = float(field.body_visual_radius(0, 0, int(sim.stage)))   # what a rooftop gun measures out here
	var scale: float = carried / radius * float(field.body_scale_mult) * pop
	if D.GUN_LOOK.has(index):
		# A chapter gun (TODO 462): its own outline in the campaign's gun line (run_gun_art.gd), at
		# the reach and line weight the rooftop guns beside it have at this size.
		GunArt.draw(self, index, p, radius * scale, aim, flash)
		return
	field.pen = get_canvas_item()
	field.draw_form(str(spec.form), p, radius, flash, look.y, false, Vector2.from_angle(aim), 1.0, scale, clampi(level - 1, 0, 3), "%d:%d" % [look.x, look.y])
	field.pen = RID()

func level_gold(level: int) -> float:
	return clampf((level - 1) / 4.0, 0.0, 1.0)

func draw_turret(index: int, level: int) -> void:
	var p: Vector2 = sim.weapon_origin(index)
	var aim: float = float(field.aims[index]) if index < field.aims.size() else -PI * .5
	var dir := Vector2.from_angle(aim)
	var kick: float = float(field.recoil[index]) if index < field.recoil.size() else 0.0
	var s: float = 1.0
	var up: Dictionary = level_ups.get(index, {})
	if not up.is_empty() and float(up.age) >= 0.0:
		# Raised since the last fight: a pop (1 -> 1.25 -> 1) as the fight opens.
		var ut: float = clampf(float(up.age) / .5, 0.0, 1.0)
		s *= 1.0 + .25 * sin(ut * PI)
	var flash: float = clampf(float(fire_flash.get(index, 0.0)) / .12, 0.0, 1.0)
	# The classic turret, generation by level (turret_art.gd: Mk I-V), wearing a visible part for
	# each module the run holds (TODO 447: what was bought shows on the guns themselves).
	var body: int = int(sim.body_of.get(index, -1))
	if D.GUN_LOOK.has(index):
		# A chapter gun (TODO 462) wears its own classic shape: on its roof in the city, round the
		# core out in space.
		draw_classic_gun(index, level, p, aim, flash, s)
	elif body >= 0:
		pass  # the classic rooftop arsenal draws this gun (battlefield draw_bodies), stars = level - 1
	elif int(sim.stage) == 0:
		# In the city the guns stand as the skyline does: cut out of the dusk, near-black, their
		# top edges caught by the district's light, a few warm lamps lit (zone_backdrop.gd).
		draw_emplacement(index, level, p, aim, flash, s)
	else:
		# Out in space a gun with no rooftop of its own (the fourth) is drawn as the campaign draws its
		# converted rooftop guns, not with the old turret glyph (TODO 459).
		draw_classic_gun(index, level, p, aim, flash, s)
	# The level: five pips under the gun, the held ones lit. On a classic rooftop they hang on the
	# building's face, under its lit roof edge, clear of the gun and its orbits.
	var pip_y: float = 34.0 if int(sim.stage) == 0 else R * 2.1 + 6.0
	if body >= 0 and int(sim.stage) == 0:
		pip_y = (float(sim.BODIES[0][body].size) + 7.0) * 1.5 * float(field.body_scale_mult) * .5 + 20.0 + sim.body_position(0, body).y - p.y
	var tag_y: float = pip_y + 18.0
	for j in range(D.MAX_LEVEL):
		var at: Vector2 = p + Vector2((j - 2) * 13.0, pip_y)
		if j < level:
			draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false, Color(GOLD, .55))
			draw_circle(at, 4.0, GOLD)
		else:
			draw_arc(at, 3.6, 0, TAU, 12, Color(INK, .35), 1.2, true)
	var tag: String = "%s  Lv%d" % [D.weapon_name(index), level]
	var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string_outline(font, p + Vector2(-tw * .5, tag_y), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, .7))
	draw_string(font, p + Vector2(-tw * .5, tag_y), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, .88))
	if not up.is_empty() and float(up.age) >= 0.0:
		var ua: float = float(up.age)
		var a: float = 1.0 - smoothstep(1.1, 1.6, ua)
		var ring: float = clampf(ua / .6, 0.0, 1.0)
		var base_c := Vector2(p.x, p.y + 26.0)
		draw_set_transform(base_c, 0.0, Vector2(1.0, .3))
		draw_arc(Vector2.ZERO, 30.0 + 70.0 * (1.0 - pow(1.0 - ring, 3.0)), 0, TAU, 48, Color(GOLD, .85 * (1.0 - ring)), 3.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var say: String = (D.t("新装备") if int(up.from) == 0 else "Lv%d → Lv%d" % [int(up.from), int(up.to)])
		var sw: float = font.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var sy: float = p.y - (150.0 if int(sim.stage) == 0 else R * 3.0) - 20.0 * minf(1.0, ua / .4)
		draw_texture_rect(GLOW, Rect2(Vector2(p.x - sw * .9, sy - 44.0), Vector2(sw * 1.8, 64.0)), false, Color(0, 0, 0, .9 * a))
		draw_texture_rect(GLOW, Rect2(Vector2(p.x - sw * .7, sy - 34.0), Vector2(sw * 1.4, 44.0)), false, Color(GOLD, .14 * a))
		draw_string_outline(font, Vector2(p.x - sw * .5, sy), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(0, 0, 0, .85 * a))
		draw_string(font, Vector2(p.x - sw * .5, sy), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(GOLD, a))


const R := 24.0   # the turret mount's radius on the field
const SHADE := Color(.034, .034, .04)
const LAMP := Color(1, .85, .55)
const FUSE := Color(1, .36, .24)
const ARC := Color(.8, .9, 1)

func rim_colour() -> Color:
	if not icon.is_empty():
		return icon_rim
	var look: Array = ZoneBackdrop.look(0, int(sim.wave))
	return Color(look[4]) if look.size() > 4 else Color(.72, .5, .9)

func cut(pts: PackedVector2Array, rim: Color, rim_a: float = .6) -> void:
	# A shape cut out of the light: near-black, its outline caught by the dusk.
	draw_colored_polygon(pts, SHADE)
	var edge: PackedVector2Array = pts.duplicate()
	edge.append(pts[0])
	draw_polyline(edge, Color(rim, rim_a), 1.2, true)

func lamp(at: Vector2, a: float = .7, col: Color = LAMP) -> void:
	draw_rect(Rect2(at - Vector2(1.0, 1.5), Vector2(2.0, 3.0)), Color(col, a))

func part_glow(at: Vector2, id: String, r: float) -> void:
	var f: float = clampf(float(part_flash.get(id, 0.0)) / .3, 0.0, 1.0)
	if f > 0.0:
		draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * r * 1.6, Vector2.ONE * r * 3.2), false, Color(1, .9, .6, .8 * f))

func rot_box(pivot: Vector2, ang: float, back: float, front: float, half: float) -> PackedVector2Array:
	var u := Vector2.from_angle(ang)
	var v := u.orthogonal()
	return PackedVector2Array([pivot - u * back - v * half, pivot + u * front - v * half, pivot + u * front + v * half, pivot - u * back + v * half])

func draw_emplacement(index: int, level: int, p: Vector2, aim_in: float, flash: float, pop: float) -> void:
	# The district's light on the outline; from level 4 the gun's own warmth takes over the edge.
	var rim: Color = rim_colour().lerp(Color(1, .8, .45), clampf((level - 1) * .3, 0.0, .9))
	var s: float = (1.7 + .2 * (level - 1)) * pop
	var gy: float = p.y + 26.0
	if level >= D.MAX_LEVEL:
		# The best gun on the field breathes a gold ring round itself (every 2.5 s).
		var br: float = .5 + .5 * sin(clk() * TAU / 2.5)
		draw_arc(Vector2(p.x, gy - 30.0 * s), 24.0 * s * (1.0 + .08 * br), 0, TAU, 64, Color(GOLD, .3 + .3 * br), 2.0, true)
		draw_texture_rect(GLOW, Rect2(Vector2(p.x, gy - 24.0 * s) - Vector2.ONE * 36.0 * s, Vector2.ONE * 72.0 * s), false, Color(GOLD, .07 + .06 * br))
	var aim: float = clampf(wrapf(aim_in, -PI * 1.5, PI * .5), -PI * .88, -PI * .12)  # barrels point skyward
	var u := Vector2.from_angle(aim)
	var mods: Array = icon.get("mods", []) if not icon.is_empty() else run.modules
	# A warm pool on the ground under it, wider with the level (the lamps' spill, not a halo).
	draw_texture_rect(GLOW, Rect2(Vector2(p.x - 60.0 * s, gy - 22.0), Vector2(120.0 * s, 44.0)), false, Color(LAMP, .05 + .025 * level))
	# The plinth: a sloped bunker, wider with the level, a lamp lit for every level.
	var pw: float = 30.0 * s
	cut(PackedVector2Array([Vector2(p.x - pw, gy), Vector2(p.x - pw * .72, gy - 11.0 * s), Vector2(p.x + pw * .72, gy - 11.0 * s), Vector2(p.x + pw, gy)]), rim, .5)
	for j in range(level):
		lamp(Vector2(p.x - (level - 1) * 4.0 + j * 8.0, gy - 5.5 * s), .55 + .1 * level)
	if level >= 3:
		draw_line(Vector2(p.x - pw, gy), Vector2(p.x + pw, gy), Color(GOLD, .35 + .15 * (level - 3)), 1.6, true)
	var top: float = gy - 11.0 * s
	var tip: Vector2 = p
	if "chain" in mods:
		# Detonation charges: two crates on the plinth's shoulders, warning stripes in the lamp light.
		for side in [-1.0, 1.0]:
			var cx: float = p.x + side * pw * .86
			part_glow(Vector2(cx, gy - 5.0), "chain", 14.0)
			var crate := PackedVector2Array([Vector2(cx - 6.0, gy), Vector2(cx - 6.0, gy - 10.0), Vector2(cx + 6.0, gy - 10.0), Vector2(cx + 6.0, gy)])
			cut(crate, rim, .45)
			for k in 2:
				draw_line(Vector2(cx - 5.0 + k * 5.0, gy - 1.0), Vector2(cx - 1.0 + k * 5.0, gy - 9.0), Color(1, .7, .3, .55), 1.4, true)
	match index:
		0:  # missile battery: a housing, its launch rack raised toward the target, a tube per level
			cut(PackedVector2Array([Vector2(p.x - 17.0 * s, top), Vector2(p.x - 14.0 * s, top - 14.0 * s), Vector2(p.x + 14.0 * s, top - 14.0 * s), Vector2(p.x + 17.0 * s, top)]), rim)
			# The rack on a hinge: a bundle of launch tubes (one per level), their mouths lit.
			var pivot := Vector2(p.x, top - 13.0 * s)
			var tube: float = 3.4 * s
			var half: float = tube * level * .5 + 1.0
			var v2: Vector2 = u.orthogonal()
			cut(rot_box(pivot, aim, 6.0 * s, 9.0 * s, half + 2.5), rim, .55)  # the cradle
			for j in range(level):
				var off: float = (j + .5 - level * .5) * tube
				var t0: Vector2 = pivot + v2 * off - u * 4.0 * s
				cut(rot_box(t0, aim, 0.0, 28.0 * s, tube * .5 - .3), rim, .7)
				draw_circle(t0 + u * 28.0 * s, tube * .32, Color(LAMP, .35 + .6 * flash))
			draw_circle(pivot, 2.6 * s, SHADE)
			draw_arc(pivot, 2.6 * s, 0, TAU, 12, Color(rim, .7), 1.0, true)
			tip = pivot + u * 30.0 * s
		4:  # shard cannon: a squat dome, a fan of short heavy barrels (one more each level)
			var dome := PackedVector2Array()
			for k in range(13):
				dome.append(Vector2(p.x, top) + Vector2.from_angle(PI + k * PI / 12.0) * Vector2(19.0 * s, 15.0 * s))
			var n: int = 1 + level
			var pivot2 := Vector2(p.x, top - 8.0 * s)
			for j in range(n):
				var off2: float = (j - (n - 1) * .5) * .16
				cut(rot_box(pivot2, aim + off2, 0.0, 24.0 * s, 2.6 * s), rim, .65)
			cut(dome, rim)
			lamp(Vector2(p.x, top - 6.0 * s), .8)
			tip = pivot2 + u * 26.0 * s
		1:  # orbital rod uplink: a lattice mast, taller and braced at every level, a beacon on top
			var hgt: float = (30.0 + 12.0 * level) * s
			var foot_l := Vector2(p.x - 9.0 * s, top)
			var foot_r := Vector2(p.x + 9.0 * s, top)
			var head := Vector2(p.x, top - hgt)
			draw_line(foot_l, head + Vector2(-2, 0), Color(rim, .6), 2.0, true)
			draw_line(foot_r, head + Vector2(2, 0), Color(rim, .6), 2.0, true)
			for j in range(level + 1):
				var t0: float = float(j) / (level + 1)
				var t1: float = float(j + 1) / (level + 1)
				var l0: Vector2 = foot_l.lerp(head, t0)
				var r0: Vector2 = foot_r.lerp(head, t0)
				var l1: Vector2 = foot_l.lerp(head, t1)
				var r1: Vector2 = foot_r.lerp(head, t1)
				draw_line(l0, r1, Color(rim, .35), 1.0, true)
				draw_line(r0, l1, Color(rim, .35), 1.0, true)
				draw_line(l0, r0, Color(rim, .45), 1.0, true)
			# The dish, turned to the target.
			var dish := PackedVector2Array()
			for k in range(9):
				dish.append(head + u * 3.0 * s + u.orthogonal().rotated(0.0) * ((k - 4) * 2.2 * s) - u * pow(absf(k - 4) * .9, 2.0) * .6 * s)
			draw_polyline(dish, Color(rim, .85), 2.0, true)
			var blink: float = 1.0 if fmod(clk(), 1.4) < .5 else .3
			draw_circle(head, 2.4 * s, Color(FUSE, blink))
			draw_texture_rect(GLOW, Rect2(head - Vector2.ONE * 10.0, Vector2.ONE * 20.0), false, Color(FUSE, .25 * blink))
			tip = head + u * 8.0
		3:  # gravity well: an upright ring on a pedestal, its centre faintly bent, a mote per level
			var c := Vector2(p.x, top - (18.0 + 2.0 * level) * s)
			var rr: float = (14.0 + 2.5 * level) * s
			cut(PackedVector2Array([Vector2(p.x - 7.0 * s, top), Vector2(p.x - 4.0 * s, c.y + rr * .7), Vector2(p.x + 4.0 * s, c.y + rr * .7), Vector2(p.x + 7.0 * s, top)]), rim, .5)
			var pulse: float = .5 + .5 * sin(clk() * 2.6)
			draw_texture_rect(GLOW, Rect2(c - Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, Color(rim.lerp(Color.WHITE, .3), .12 + .1 * pulse + .3 * flash))
			draw_arc(c, rr, 0, TAU, 40, Color(SHADE, 1.0), 6.0 * s, true)
			draw_arc(c, rr + 3.0 * s, 0, TAU, 40, Color(rim, .6), 1.2, true)
			draw_arc(c, rr - 3.0 * s, 0, TAU, 40, Color(rim, .35), 1.0, true)
			for j in range(level):
				var a0: float = clk() * 1.4 + j * TAU / level
				draw_circle(c + Vector2.from_angle(a0) * rr, 1.6, Color(LAMP, .8))
			tip = c
		_:
			cut(rot_box(Vector2(p.x, top - 6.0), aim, 4.0, 22.0, 4.0), rim)
	# Parts the run's modules hang on every gun.
	if "warhead" in mods and index != 3:
		# A drum magazine on the flank, a fuse lamp blinking.
		var dc := Vector2(p.x + 20.0 * s, top - 7.0 * s)
		part_glow(dc, "warhead", 16.0 * s)
		draw_circle(dc, 6.5 * s, SHADE)
		draw_arc(dc, 6.5 * s, 0, TAU, 20, Color(rim, .6), 1.2, true)
		draw_circle(dc, 1.8, Color(FUSE, 1.0 if fmod(clk(), 1.0) < .55 else .35))
	if "focus" in mods:
		# An optic on top, its red laser reaching ahead toward the target.
		var o0: Vector2 = tip - u * 10.0 * s + u.orthogonal() * 6.0 * s
		part_glow(o0, "focus", 14.0 * s)
		cut(rot_box(o0, aim, 4.0 * s, 8.0 * s, 2.2 * s), rim, .7)
		var lz: Vector2 = o0 + u * 8.0 * s
		for k in range(8):
			draw_line(lz + u * 30.0 * k, lz + u * 30.0 * (k + 1), Color(FUSE, .22 * (1.0 - k / 8.0)), 4.0, true)
			draw_line(lz + u * 30.0 * k, lz + u * 30.0 * (k + 1), Color(1, .55, .45, .75 * (1.0 - k / 8.0)), 1.6, true)
		draw_circle(lz, 1.6, FUSE)
	if "overclock" in mods:
		# Coils round the barrel root, a spark now and then.
		part_glow(tip - u * 12.0 * s, "overclock", 16.0 * s)
		for k in 3:
			var cc: Vector2 = tip - u * (16.0 - k * 4.0) * s
			draw_arc(cc, 3.2 * s, 0, TAU, 12, Color(ARC, .6), 1.2, true)
		if fmod(clk() * 3.0, 1.0) < .25:
			draw_line(tip, tip + u.rotated(.6) * 7.0, Color(ARC, .8), 1.2, true)
	muzzle[index] = tip
	# Standing by: the muzzle lamp breathes, so a quiet field still looks manned.
	var idle: float = .5 + .5 * sin(clk() * TAU / .9 + index)
	draw_texture_rect(GLOW, Rect2(tip - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false, Color(LAMP, (.18 + .12 * level / 5.0) * (.5 + .5 * idle)))
	if flash > 0.0:
		draw_texture_rect(GLOW, Rect2(tip - Vector2.ONE * 16.0, Vector2.ONE * 32.0), false, Color(LAMP, .7 * flash))
		draw_circle(tip, 2.5 * flash + 1.0, Color(1, .97, .9, flash))
const MODULE_PART := {"warhead": "hi_ex", "chain": "detonation", "focus": "deadly_crit", "overclock": "arc_chain"}

func parts_for(index: int) -> Array:
	var out: Array = []
	if index == 4:
		out.append("twin_mount")  # the shard cannon: its two barrels tell it apart
	for m in run.modules:
		if MODULE_PART.has(m):
			out.append(MODULE_PART[m])
	return out

func poly_body(c: Vector2, r: float, sides: int, rot: float, edge: Color) -> void:
	var pts := PackedVector2Array()
	for k in range(sides):
		pts.append(c + Vector2.from_angle(rot + k * TAU / sides) * r)
	draw_colored_polygon(pts, BG)
	pts.append(pts[0])
	draw_polyline(pts, edge, 1.8, true)

# --- hits and kills ---

func number_layout(n: Dictionary) -> Dictionary:
	# Where and how a hit number is drawn (draw_number's sums, kept to draw all of them layer by layer).
	var t: float = float(n.age) / 1.1
	var v: float = float(n.value)
	var mult: float = float(n.mult)
	var size: int = int(clampf(18.0 + 5.0 * log(maxf(1.0, v)) / log(10.0) + (8.0 if mult > 1.4 else 0.0), 20.0, 40.0))
	var pop: float = float(n.pop)
	var rel: float = clampf(v / maxf(1.0, hit_peak), 0.0, 1.0)
	var huge: bool = rel >= .5 and v >= 100.0
	size = int(size * (1.0 + .45 * rel) * (1.0 + .35 * pop))
	var a: float = 1.0 - smoothstep(.6, 1.0, t)
	var pos: Vector2 = Vector2(n.pos) + Vector2(float(n.drift) * t, -30.0 * (1.0 - pow(1.0 - t, 2.0)))
	var col: Color = INK if mult < 1.05 else (Color(1, .9, .62) if mult < 1.8 else GOLD)
	if huge:
		col = GOLD
	var txt: String = D.num_text(v) if v >= 10.0 else str(int(round(v)))
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var add: String = ("+" + D.num_text(float(n.last))) if int(n.get("hits", 1)) > 1 else ""
	return {"size": size, "huge": huge, "a": a, "pos": pos, "col": col, "txt": txt, "w": w, "add": add}

func draw_number(n: Dictionary) -> void:
	var t: float = float(n.age) / 1.1
	var v: float = float(n.value)
	var mult: float = float(n.mult)
	var size: int = int(clampf(18.0 + 5.0 * log(maxf(1.0, v)) / log(10.0) + (8.0 if mult > 1.4 else 0.0), 20.0, 40.0))
	var pop: float = float(n.pop)
	# (TODO 478: three sizes by its share of the lately biggest hit: a huge one is bigger, gold and lit)
	var rel: float = clampf(v / maxf(1.0, hit_peak), 0.0, 1.0)
	var huge: bool = rel >= .5 and v >= 100.0
	size = int(size * (1.0 + .45 * rel) * (1.0 + .35 * pop))
	var a: float = 1.0 - smoothstep(.6, 1.0, t)
	var pos: Vector2 = Vector2(n.pos) + Vector2(float(n.drift) * t, -30.0 * (1.0 - pow(1.0 - t, 2.0)))
	var col: Color = INK if mult < 1.05 else (Color(1, .9, .62) if mult < 1.8 else GOLD)
	if huge:
		col = GOLD
	var txt: String = D.num_text(v) if v >= 10.0 else str(int(round(v)))
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if huge:
		draw_texture_rect(GLOW, Rect2(pos + Vector2(-w * .5 - 30.0, -size * .9 - 20.0), Vector2(w + 60.0, size * 1.6 + 40.0)), false, Color(1, .85, .45, .5 * a))
	# A thick dark edge: the digits stay in front of every ring and line under them.
	draw_string_outline(font, pos - Vector2(w * .5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 9, Color(0, 0, 0, .9 * a))
	draw_string(font, pos - Vector2(w * .5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a))
	var right: float = w * .5 + 3.0
	# (TODO 457: which chip multiplied it is said over that chip in the strip, merged; the hit keeps
	# only its gold.)
	if int(n.get("hits", 1)) > 1:
		# A running total: the last blow added rides small and gold at its top right.
		var add: String = "+" + D.num_text(float(n.last))
		draw_string_outline(font, pos + Vector2(right, -size * .55), add, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, .85 * a))
		draw_string(font, pos + Vector2(right, -size * .55), add, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(GOLD, a))

func draw_burst(b: Dictionary) -> void:
	# A kill: a white flash, a ring thrown out (gold when the build multiplied the blow), shards.
	var t: float = float(b.age) / .6
	var e: float = 1.0 - pow(1.0 - t, 3.0)
	var big: bool = b.big
	var col: Color = GOLD if b.gold else Color(1, .95, .85)
	var r: float = (70.0 if not big else 100.0) * (.2 + .8 * e)
	if t < .3:
		var f: float = 1.0 - t / .3
		draw_texture_rect(GLOW, Rect2(Vector2(b.pos) - Vector2.ONE * r * 1.3, Vector2.ONE * r * 2.6), false, Color(1, .95, .85, .55 * f))
		draw_circle(b.pos, r * .45 * f, Color(1, 1, 1, .8 * f))
	# Outer ring white, inner gold: one blast in two tones.
	draw_arc(b.pos, r, 0, TAU, 48, Color(1, .97, .92, .75 * (1.0 - t)), 2.2 * (1.0 - t) + .6, true)
	draw_arc(b.pos, r * .56, 0, TAU, 40, Color(GOLD if b.gold else Color(1, .85, .55), .85 * (1.0 - t)), 2.6 * (1.0 - t) + .6, true)
	var rs := RandomNumberGenerator.new()
	rs.seed = int(b.seed)
	for k in range(12 if big else 9):
		var d := Vector2.from_angle(rs.randf() * TAU)
		var reach: float = rs.randf_range(40.0, 80.0) * (1.4 if big else 1.0)
		var p0: Vector2 = Vector2(b.pos) + d * reach * e
		var bright: float = 1.0 - reach / (112.0 if big else 80.0) * .6
		draw_line(p0, p0 + d * 7.0 * (1.0 - t), Color(col, .95 * (1.0 - t) * bright), 2.0, true)

# --- icon mode (cards) ---

func draw_icon() -> void:
	if icon.has("weapon"):
		var lv: int = int(icon.get("level", 1))
		# Stand the emplacement so its plinth sits on the card's ground line at y = 0.
		draw_emplacement(int(icon.weapon), lv, Vector2(0, -26.0), -PI * .62, 0.0, float(icon.get("scale", 1.0)))
	elif icon.has("module"):
		draw_module_icon(str(icon.module), Vector2.ZERO, float(icon.get("scale", 1.0)), icon_rim)

func draw_module_icon(id: String, c: Vector2, s: float, rim: Color) -> void:
	# Each module as the part it hangs on the guns (or its own small machine), cut out of the
	# dusk like everything on the field: near-black, a rim of the district's light, warm lamps.
	var t: float = clk()
	match id:
		"warhead":  # a drum magazine and a fat shell standing by it, fuse lit
			draw_circle(c + Vector2(-14, -22) * s, 16.0 * s, SHADE)
			draw_arc(c + Vector2(-14, -22) * s, 16.0 * s, 0, TAU, 32, Color(rim, .7), 1.4, true)
			for k in 6:
				draw_circle(c + Vector2(-14, -22) * s + Vector2.from_angle(k * TAU / 6.0 + t * .4) * 9.0 * s, 2.6 * s, Color(rim, .45))
			var shell := PackedVector2Array([c + Vector2(10, 0) * s, c + Vector2(10, -30) * s, c + Vector2(17, -42) * s, c + Vector2(24, -30) * s, c + Vector2(24, 0) * s])
			cut(shell, rim, .75)
			draw_line(c + Vector2(10, -12) * s, c + Vector2(24, -12) * s, Color(1, .7, .3, .6), 1.6, true)
			draw_circle(c + Vector2(17, -42) * s, 2.4 * s, Color(FUSE, 1.0 if fmod(t, 1.0) < .55 else .35))
		"overclock":  # a barrel run through three coils, a spark at the muzzle
			cut(rot_box(c + Vector2(-26, -14) * s, -.35, 0.0, 56.0 * s, 4.0 * s), rim, .75)
			var u := Vector2.from_angle(-.35)
			for k in 3:
				var cc: Vector2 = c + Vector2(-26, -14) * s + u * (14.0 + k * 9.0) * s
				draw_arc(cc, 8.0 * s, 0, TAU, 20, Color(ARC, .75), 1.6, true)
			var tip: Vector2 = c + Vector2(-26, -14) * s + u * 56.0 * s
			if fmod(t * 2.0, 1.0) < .5:
				draw_polyline(PackedVector2Array([tip, tip + Vector2(6, -6) * s, tip + Vector2(2, -10) * s, tip + Vector2(9, -16) * s]), Color(ARC, .9), 1.4, true)
			draw_texture_rect(GLOW, Rect2(tip - Vector2.ONE * 12.0 * s, Vector2.ONE * 24.0 * s), false, Color(ARC, .35))
		"focus":  # a long scope, its red laser reaching out, a lens dot
			cut(rot_box(c + Vector2(-26, -10) * s, -.5, 0.0, 34.0 * s, 6.0 * s), rim, .75)
			cut(rot_box(c + Vector2(-26, -10) * s, -.5, 0.0, 8.0 * s, 9.0 * s), rim, .6)
			var u2 := Vector2.from_angle(-.5)
			var lz: Vector2 = c + Vector2(-26, -10) * s + u2 * 34.0 * s
			for k in 5:
				draw_line(lz + u2 * 9.0 * k * s, lz + u2 * 9.0 * (k + 1) * s, Color(FUSE, .8 * (1.0 - k / 5.0)), 1.8, true)
			draw_circle(lz, 3.0 * s, FUSE)
			draw_texture_rect(GLOW, Rect2(lz - Vector2.ONE * 10.0 * s, Vector2.ONE * 20.0 * s), false, Color(FUSE, .5))
		"lone":  # one gun alone on its plinth, under a single lamp's cone
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -52) * s, c + Vector2(-22, 0) * s, c + Vector2(22, 0) * s]), Color(LAMP, .08))
			cut(PackedVector2Array([c + Vector2(-20, 0) * s, c + Vector2(-14, -8) * s, c + Vector2(14, -8) * s, c + Vector2(20, 0) * s]), rim, .6)
			cut(rot_box(c + Vector2(0, -12) * s, -PI * .5, 4.0 * s, 30.0 * s, 4.0 * s), rim, .75)
			draw_circle(c + Vector2(0, -52) * s, 3.0 * s, LAMP)
			lamp(c + Vector2(0, -4) * s, .9)
		"chain":  # two charge crates, warning stripes, a burst between them
			for side in [-1.0, 1.0]:
				var cx: float = c.x + side * 16.0 * s
				cut(PackedVector2Array([Vector2(cx - 12 * s, c.y), Vector2(cx - 12 * s, c.y - 22 * s), Vector2(cx + 12 * s, c.y - 22 * s), Vector2(cx + 12 * s, c.y)]), rim, .65)
				for k in 3:
					draw_line(Vector2(cx - 10 * s + k * 8 * s, c.y - 2 * s), Vector2(cx - 4 * s + k * 8 * s, c.y - 20 * s), Color(1, .7, .3, .55), 1.6, true)
			var bc: Vector2 = c + Vector2(0, -38) * s
			var pulse: float = .5 + .5 * sin(t * 4.0)
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				draw_line(bc + d * 5.0 * s, bc + d * (11.0 + 4.0 * pulse) * s, Color(1, .75, .4, .85), 1.6, true)
			draw_texture_rect(GLOW, Rect2(bc - Vector2.ONE * 16.0 * s, Vector2.ONE * 32.0 * s), false, Color(1, .7, .35, .35 + .2 * pulse))
		"lens":  # an upright ring bending the light that passes through it
			var rc: Vector2 = c + Vector2(0, -26) * s
			draw_arc(rc, 20.0 * s, 0, TAU, 40, SHADE, 6.0 * s, true)
			draw_arc(rc, 23.0 * s, 0, TAU, 40, Color(rim, .7), 1.3, true)
			for k in 3:
				var y: float = (k - 1) * 9.0 * s
				var pts := PackedVector2Array()
				for j in 13:
					var x: float = (j - 6) * 6.0 * s
					var bend: float = 1.0 - clampf(absf(x) / (24.0 * s), 0.0, 1.0)
					pts.append(rc + Vector2(x, y * (1.0 - .7 * bend)))
				draw_polyline(pts, Color(rim.lerp(Color.WHITE, .4), .5), 1.2, true)
			draw_circle(rc, 2.4 * s, Color(LAMP, .9))
		"bonds":  # a stack of war-bond coins, one standing lit
			for k in 4:
				var cy: float = c.y - k * 6.0 * s
				draw_set_transform(Vector2(c.x - 8 * s, cy), 0.0, Vector2(1.0, .35))
				draw_circle(Vector2.ZERO, 14.0 * s, SHADE)
				draw_arc(Vector2.ZERO, 14.0 * s, 0, TAU, 28, Color(GOLD, .6), 1.4, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(c + Vector2(16, -26) * s, 12.0 * s, SHADE)
			draw_arc(c + Vector2(16, -26) * s, 12.0 * s, 0, TAU, 28, GOLD, 1.6, true)
			draw_texture_rect(GLOW, Rect2(c + Vector2(16, -26) * s - Vector2.ONE * 18.0 * s, Vector2.ONE * 36.0 * s), false, Color(GOLD, .3))
			lamp(c + Vector2(16, -26) * s, 1.0, GOLD)
		"salvage":  # a salvage arm lifting a wreck plate into its bin, a return chevron
			var bn: Vector2 = c + Vector2(-8, 0) * s
			cut(PackedVector2Array([bn + Vector2(-20, 0) * s, bn + Vector2(-24, -22) * s, bn + Vector2(24, -22) * s, bn + Vector2(20, 0) * s]), rim, .65)
			for k in 3:
				lamp(bn + Vector2(-10 + k * 10, -8) * s, .7)
			var base2: Vector2 = c + Vector2(26, 0) * s
			var elbow: Vector2 = base2 + Vector2(-4, -40) * s
			var hand: Vector2 = elbow + Vector2(-26, -8) * s
			cut(rot_box(base2, (elbow - base2).angle(), 0.0, (elbow - base2).length(), 3.2 * s), rim, .7)
			cut(rot_box(elbow, (hand - elbow).angle(), 0.0, (hand - elbow).length(), 2.6 * s), rim, .7)
			draw_circle(elbow, 3.6 * s, SHADE)
			draw_arc(elbow, 3.6 * s, 0, TAU, 12, Color(rim, .7), 1.2, true)
			var plate := PackedVector2Array([hand + Vector2(-14, 2) * s, hand + Vector2(6, -6) * s, hand + Vector2(10, 4) * s, hand + Vector2(-8, 12) * s])
			cut(plate, rim, .55)
			draw_line(hand + Vector2(-10, 4) * s, hand + Vector2(4, -2) * s, Color(1, .7, .4, .5), 1.2, true)
			draw_polyline(PackedVector2Array([bn + Vector2(-6, -34) * s, bn + Vector2(2, -40) * s, bn + Vector2(10, -34) * s]), Color(.72, .88, .6, .9), 2.2, true)
		"dash":  # the core jumping: a hexagon with its streaks behind it
			var hc: Vector2 = c + Vector2(8, -24) * s
			var hex := PackedVector2Array()
			for k in 6:
				hex.append(hc + Vector2.from_angle(k * TAU / 6.0) * 12.0 * s)
			cut(hex, rim, .8)
			draw_circle(hc, 4.0 * s, Color(.62, .82, 1, .9))
			for k in 4:
				var y: float = hc.y + (k - 1.5) * 6.0 * s
				draw_line(Vector2(hc.x - 18 * s - k * 4 * s, y), Vector2(hc.x - 46 * s, y), Color(.62, .82, 1, .5 - k * .08), 1.4, true)
			draw_texture_rect(GLOW, Rect2(hc - Vector2.ONE * 22.0 * s, Vector2.ONE * 44.0 * s), false, Color(.62, .82, 1, .25))
		"salvo":  # three rounds leaving together, trails behind
			for k in 3:
				var bx: float = c.x + (k - 1) * 14.0 * s
				var by: float = c.y - 20.0 * s - (14.0 if k == 1 else 0.0) * s
				cut(PackedVector2Array([Vector2(bx - 4 * s, by), Vector2(bx, by - 12 * s), Vector2(bx + 4 * s, by), Vector2(bx + 4 * s, by + 8 * s), Vector2(bx - 4 * s, by + 8 * s)]), rim, .75)
				draw_line(Vector2(bx, by + 10 * s), Vector2(bx, by + 26 * s), Color(LAMP, .5), 2.0, true)
				draw_circle(Vector2(bx, by + 10 * s), 2.0 * s, Color(LAMP, .9))
		"repair":  # a field-repair rig: a wrench over a lit cross
			var rc2: Vector2 = c + Vector2(0, -24) * s
			cut(PackedVector2Array([rc2 + Vector2(-5, -18) * s, rc2 + Vector2(5, -18) * s, rc2 + Vector2(5, 18) * s, rc2 + Vector2(-5, 18) * s]), rim, .6)
			cut(PackedVector2Array([rc2 + Vector2(-18, -5) * s, rc2 + Vector2(18, -5) * s, rc2 + Vector2(18, 5) * s, rc2 + Vector2(-18, 5) * s]), rim, .6)
			draw_texture_rect(GLOW, Rect2(rc2 - Vector2.ONE * 22.0 * s, Vector2.ONE * 44.0 * s), false, Color(1, .5, .45, .35))
			draw_rect(Rect2(rc2 - Vector2(3, 3) * s, Vector2(6, 6) * s), Color(1, .55, .5, .95))
		"pack_weapon", "pack_module", "pack_rare":  # TODO 486: the pack's line crystal (run_pack_art.gd), standing on the ground line
			preload("res://scripts/run/run_pack_art.gd").draw(self, id, c + Vector2(0, -36) * s, 32.0 * s, 0.0, false, 1.0, SHADE)
		"order":  # a standing order: a sealed dispatch with a gold seal
			var oc2: Vector2 = c + Vector2(0, -26) * s
			cut(PackedVector2Array([oc2 + Vector2(-22, -26) * s, oc2 + Vector2(22, -26) * s, oc2 + Vector2(22, 26) * s, oc2 + Vector2(-22, 26) * s]), rim, .6)
			for k in 4:
				draw_line(oc2 + Vector2(-14, -16 + k * 8) * s, oc2 + Vector2(14, -16 + k * 8) * s, Color(rim, .35), 1.0, true)
			draw_circle(oc2 + Vector2(10, 16) * s, 8.0 * s, Color(GOLD, .9))
			draw_texture_rect(GLOW, Rect2(oc2 + Vector2(10, 16) * s - Vector2.ONE * 18.0 * s, Vector2.ONE * 36.0 * s), false, Color(GOLD, .3))
		_:
			draw_circle(c + Vector2(0, -20) * s, 12.0 * s, SHADE)
			draw_arc(c + Vector2(0, -20) * s, 12.0 * s, 0, TAU, 24, Color(rim, .7), 1.4, true)
