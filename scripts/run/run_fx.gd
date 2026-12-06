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

func clk() -> float:
	return icon_clock if not icon.is_empty() or field == null else float(field.clock)

var field = null
var sim = null
var run = null
var font: Font
var numbers: Array = []   # {pos, value, mult, age, drift}
var bursts: Array = []    # {pos, age, big, gold}
var waves: Array = []     # {pos, age}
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
	if numbers.size() < 70 and not numbers.any(func(n): return float(n.age) < .7 and Vector2(n.get("at", n.pos)).distance_to(at) < 50.0):
		numbers.append({"pos": at + Vector2(randf_range(-8, 8), -70), "at": at, "value": amount, "mult": mult, "age": 0.0, "drift": randf_range(-12, 12), "pop": 1.0})
	if killed and bursts.size() < 40:
		bursts.append({"pos": at, "age": 0.0, "big": amount > 120.0 or mult > 1.8, "gold": mult > 1.4, "seed": randi()})
	if weapon >= 0:
		fire_flash[weapon] = .12

func on_module(id: String, _text: String, at: Vector2) -> void:
	part_flash[id] = .3
	if id == "chain" and waves.size() < 16:
		waves.append({"pos": at, "age": 0.0})

func on_fired(weapon: int, from: Vector2, to: Vector2, _critical: bool) -> void:
	fire_flash[weapon] = .1
	var body: int = int(sim.body_of.get(weapon, -1))
	if body >= 0 and field.has_method("on_body_fired"):
		field.on_body_fired(0, body, from, to, false)  # the rooftop gun turns, kicks and flashes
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
	for k in level_ups.keys():
		level_ups[k].age = float(level_ups[k].age) + delta
		if float(level_ups[k].age) > 1.6:
			level_ups.erase(k)
	for tr in tracers:
		tr.age = float(tr.age) + delta
	tracers = tracers.filter(func(tr): return float(tr.age) < .4)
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
			draw_line(tail, knee, Color(1, .8, .45, .25 * la), 5.0, true)
			draw_line(tail, knee, Color(1, .97, .9, .9 * la), 2.0, true)
			draw_line(knee, head, Color(1, .97, .9, .4 * la), 1.4, true)
		if age > .05:
			var hf: float = clampf(1.0 - (age - .05) / .35, 0.0, 1.0)
			draw_texture_rect(GLOW, Rect2(to - Vector2.ONE * 30.0, Vector2.ONE * 60.0), false, Color(1, .88, .6, .75 * hf))
			var seed_r := RandomNumberGenerator.new()
			seed_r.seed = int(to.x * 13.0 + to.y * 7.0)
			for k in 7:
				var d := Vector2.from_angle(seed_r.randf() * TAU)
				var q0: Vector2 = to + d * (6.0 + 26.0 * (1.0 - hf))
				draw_line(q0, q0 + d * 5.0 * hf, Color(1, .9, .6, .9 * hf), 1.5, true)
	for wv in waves:
		# The chain's shockwave: a thick gold ring rolling out.
		var t: float = float(wv.age) / .55
		var e: float = 1.0 - pow(1.0 - t, 3.0)
		draw_arc(wv.pos, 10.0 + 150.0 * e, 0, TAU, 64, Color(GOLD, .8 * (1.0 - t)), 3.4 * (1.0 - t) + .8, true)
		draw_arc(wv.pos, 6.0 + 110.0 * e, 0, TAU, 64, Color(1, .95, .8, .35 * (1.0 - t)), 1.2, true)
		draw_texture_rect(GLOW, Rect2(Vector2(wv.pos) - Vector2.ONE * 60.0 * (1.0 - t * .5), Vector2.ONE * 120.0 * (1.0 - t * .5)), false, Color(1, .85, .5, .45 * (1.0 - t)))
	for b in bursts:
		draw_burst(b)
	for n in numbers:
		draw_number(n)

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
			var hint: String = "空炮位"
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
	if body >= 0:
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
		var say: String = ("新装备" if int(up.from) == 0 else "Lv%d → Lv%d" % [int(up.from), int(up.to)])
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

func draw_number(n: Dictionary) -> void:
	var t: float = float(n.age) / 1.1
	var v: float = float(n.value)
	var mult: float = float(n.mult)
	var size: int = int(clampf(18.0 + 5.0 * log(maxf(1.0, v)) / log(10.0) + (8.0 if mult > 1.4 else 0.0), 20.0, 40.0))
	var pop: float = float(n.pop)
	size = int(size * (1.0 + .35 * pop))
	var a: float = 1.0 - smoothstep(.6, 1.0, t)
	var pos: Vector2 = Vector2(n.pos) + Vector2(float(n.drift) * t, -30.0 * (1.0 - pow(1.0 - t, 2.0)))
	var col: Color = INK if mult < 1.05 else (Color(1, .9, .62) if mult < 1.8 else GOLD)
	var txt: String = sim.Catalog.number(v) if v >= 10.0 else str(int(round(v)))
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# A thick dark edge: the digits stay in front of every ring and line under them.
	draw_string_outline(font, pos - Vector2(w * .5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 9, Color(0, 0, 0, .9 * a))
	draw_string(font, pos - Vector2(w * .5, 0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, a))
	var right: float = w * .5 + 3.0
	# (TODO 457: which chip multiplied it is said over that chip in the strip, merged; the hit keeps
	# only its gold.)
	if int(n.get("hits", 1)) > 1:
		# A running total: the last blow added rides small and gold at its top right.
		var add: String = "+" + sim.Catalog.number(float(n.last))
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
		"pack_weapon", "pack_module":  # a supply crate, its lid ajar, light inside; a stencil of what it holds
			var bc2: Vector2 = c + Vector2(0, -2) * s
			cut(PackedVector2Array([bc2 + Vector2(-28, 0) * s, bc2 + Vector2(-28, -30) * s, bc2 + Vector2(28, -30) * s, bc2 + Vector2(28, 0) * s]), rim, .65)
			cut(PackedVector2Array([bc2 + Vector2(-30, -32) * s, bc2 + Vector2(26, -44) * s, bc2 + Vector2(28, -38) * s, bc2 + Vector2(-28, -30) * s]), rim, .65)
			draw_colored_polygon(PackedVector2Array([bc2 + Vector2(-26, -31) * s, bc2 + Vector2(26, -31) * s, bc2 + Vector2(10, -70) * s, bc2 + Vector2(-14, -70) * s]), Color(1, .88, .6, .1))
			draw_line(bc2 + Vector2(-26, -31) * s, bc2 + Vector2(26, -31) * s, Color(1, .88, .6, .8), 1.6, true)
			if id == "pack_weapon":
				cut(rot_box(bc2 + Vector2(-8, -12) * s, -.5, 0.0, 18.0 * s, 2.4 * s), Color(1, .85, .55), .8)
			else:
				draw_rect(Rect2(bc2 + Vector2(-8, -20) * s, Vector2(16, 12) * s), Color(1, .85, .55, .25))
				draw_rect(Rect2(bc2 + Vector2(-8, -20) * s, Vector2(16, 12) * s), Color(1, .85, .55, .8), false, 1.2)
			for k in 3:
				lamp(bc2 + Vector2(-18 + k * 6, -6) * s, .7)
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
