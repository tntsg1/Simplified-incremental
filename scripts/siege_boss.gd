extends Node2D
# Core Siege's enemy cores: three of them, red, built like the player's own core but nothing like it to
# look at. Each run deals two, one to wave 5 and the stronger one to wave 10. It walks in from a side
# and holds off the core; every so often it builds a weapon onto itself, piece by piece, and a red
# string comes up. Every right key tears a piece off; finish the string inside the time and the weapon
# never fires, the core is open (it takes double) and it is pushed back. If the weapon is finished
# first, it fires on the core. Wave 10's comes with both its moves and a second phase at half health.
# It rides the field as an entry in sim.enemies (siege_boss) so every attack finds it, but what it
# takes is counted here, by share of its health: core_siege.gd sends the hits.
const KINDS := ["fortress", "rings", "eye"]
const NAMES := {"fortress": "棘刺堡垒", "rings": "三环防御阵列", "eye": "独眼监视者"}
const MOVES := {"fortress": ["beam", "spikes"], "rings": ["salvo", "barrage"], "eye": ["laser", "gaze"]}
const RED := Color(1.0, .3, .22)
const RADIUS := 112.0
const LOOK := 1.3  # drawn this much bigger than its shapes are laid out
const STAND := 330.0  # how close to the core it comes before it holds
const WALK := 60.0  # seconds to walk in from the edge
const PUSH := .2  # of its walk, taken back by each interruption
const ENTRY := .6  # of its walk it covers fast, coming on screen, before it slows
const ENTRY_TIME := 3.0
const COUNTER_TIME := 4.0
const COUNTER_KEYS := [5, 6]  # wave 5's, wave 10's
const IDLE := [8.5, 5.0]  # seconds between weapons: first phase, second
const BREACH := 5.0
const STRIKE := 20.0  # of the core's health, when a weapon gets off
const LONG_FIGHT := 100.0  # seconds: past this, a slower hand gets longer openings and more room
const LONG_BREACH := 8.0
const MIN_FIGHT := 85.0  # seconds a fight is paced for: a faster hand still has to work this long
const FINAL_HP := 1.4  # wave 10's is this much tougher
const SINGLE_HIT := .025  # of its health, from a single-target attack's main blow
const AREA_HIT := .0075  # from a blast, once a shot
const PHANTOM_HIT := .00012  # from each phase turret round
const WARD_TIME := 8.0
const WARD_REACH := 360.0
const FIRE_TIME := 1.1

var siege: Node2D
var sim: RefCounted
var field: Node2D
var game: Control
var light: Node2D
var lineup: Array = []  # the two this run: wave 5's, then wave 10's
var e: Dictionary = {}  # its entry among the enemies, empty when none is up
var kind: String = ""
var final: bool = false
var state: String = ""  # walk, charge, fire, breach, dying
var clock: float = 0.0
var wait: float = 0.0  # until the next weapon
var move: String = ""
var moves_made: int = 0
var counter: Array = []
var counter_at: int = 0
var counter_shake: float = 0.0
var counter_press: float = 0.0
var torn: Array = []  # pieces knocked off, flying: {pos, vel, spin, age, part}
var breach: float = 0.0
var second: bool = false  # wave 10's second phase
var spin: float = 0.0
var hit_flash: float = 0.0
var area_shot: int = -1
var spawned: Dictionary = {}  # wave: true
var max_hp: float = 1000.0
var aim_at: Vector2 = Vector2.ZERO  # where the fired weapon is going
var tick_clock: float = 0.0
var walk: float = 0.0  # how far along its way in, in seconds of its walk
var fight: float = 0.0  # seconds since it arrived
var at: Vector2 = Vector2.ZERO  # where it stands; kept after it falls, when its entry goes back to the pool
var knock: Vector2 = Vector2.ZERO  # its body shoved off where it stands by the last blows, springing back
var knock_v: Vector2 = Vector2.ZERO
var ghost: float = 1.0  # the health bar's white trail: what was just taken, before it drains
var ghost_hold: float = 0.0
var bar_shake: float = 0.0
var impacts: Array[Dictionary] = []  # {pos, age, big}: where blows landed on it
var cracks: Array = []  # lines across its body, more as it breaks
var broken: int = 0  # how many of its armour thresholds have gone
var shards: Array[Dictionary] = []  # armour flying off: {pos, vel, spin, turn, age, size}

func setup(owner_siege: Node2D) -> void:
	siege = owner_siege
	sim = siege.sim
	field = siege.field
	game = siege.game
	light = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = add
	light.draw.connect(draw_light)
	add_child(light)

func begin() -> void:
	var order: Array = KINDS.duplicate()
	order.shuffle()
	lineup = [order[0], order[1]]
	spawned.clear()
	clear()

func run_hits(delta: float) -> void:
	# Its body springs back from blows; the bar's trail drains; flares and armour fade.
	knock_v += -knock * 140.0 * delta
	knock_v *= exp(-11.0 * delta)
	knock += knock_v * delta
	bar_shake = maxf(0.0, bar_shake - delta * 4.0)
	var left: float = clampf(float(e.hp) / max_hp, 0.0, 1.0) if up() else 0.0
	if ghost_hold > 0.0:
		ghost_hold -= delta
	else:
		ghost = move_toward(ghost, left, delta * .7)
	for i in range(impacts.size() - 1, -1, -1):
		impacts[i].age = float(impacts[i].age) + delta
		if float(impacts[i].age) >= .35:
			impacts.remove_at(i)
	for i in range(shards.size() - 1, -1, -1):
		var b: Dictionary = shards[i]
		b.age = float(b.age) + delta
		b.vel = Vector2(b.vel) * exp(-delta * 1.2) + Vector2(0.0, 200.0) * delta
		b.pos = Vector2(b.pos) + Vector2(b.vel) * delta
		b.turn = float(b.turn) + float(b.spin) * delta
		if float(b.age) >= 1.4:
			shards.remove_at(i)
	if up() and left < .5 and randf() < delta * 18.0:
		# Broken past half: it leaks sparks and smoke.
		var from: Vector2 = at + knock + Vector2.from_angle(randf() * TAU) * RADIUS * .6
		siege.spray(from, 1, Vector2.UP, 160.0, .7)

func clear() -> void:
	if not e.is_empty() and not bool(e.dead):
		e.dead = true
	e = {}
	state = ""
	counter = []
	torn.clear()
	breach = 0.0
	knock = Vector2.ZERO
	knock_v = Vector2.ZERO
	ghost = 1.0
	impacts.clear()
	cracks.clear()
	shards.clear()
	broken = 0
	sim.siege_hold = siege.practice  # the practice room's wave never moves on

func up() -> bool:
	return not e.is_empty() and not bool(e.dead) and state != "dying"

func counter_open() -> bool:
	return state == "charge" and not counter.is_empty()

# --- arrival ---

func spawn(wave: int) -> void:
	spawned[wave] = true
	final = wave >= 10
	kind = str(lineup[1 if final else 0])
	second = false
	moves_made = 0
	max_hp = 1000.0 * (FINAL_HP if final else 1.0)
	var room: Rect2 = siege.view()
	var core: Vector2 = siege.core()
	var side: float = -1.0 if randf() < .5 else 1.0
	var start := Vector2(core.x + side * (room.size.x * .5 + 160.0), core.y + randf_range(-90.0, 60.0))
	var end: Vector2 = core + (start - core).normalized() * STAND
	sim.serial += 1
	e = {"id": sim.serial, "pos": start, "start": start, "end": end, "age": 0.0, "lifetime": WALK, "members": 1, "initial_members": 1, "unit_hp": max_hp, "hp": max_hp,
		"kind": "elite_ship", "elite": true, "seed": randi_range(1, 99999), "reserved": 0.0, "radius": RADIUS, "boss": false, "dead": false,
		"arch": "swarm", "mat": "metal", "title": NAMES[kind], "base_hp": max_hp, "art": "siege_boss", "siege_boss": true}
	sim.enemies.append(e)
	sim.enemies_by_id[int(e.id)] = e
	# Half the usual flood comes with it.
	sim.spawn_left = int(sim.spawn_left / 2)
	state = "walk"
	clock = 0.0
	walk = 0.0
	fight = 0.0
	wait = IDLE[0] * .7 + ENTRY_TIME
	sim.siege_hold = true
	field.trauma = minf(.8, field.trauma + .3)
	game.audio.mech("boss_alarm", 2.0, 1.0)
	game.toast_time = 0.0  # nothing left over on screen as it comes

# --- each frame ---

func _process(delta: float) -> void:
	if not siege.on:
		return
	if siege.picking or not siege.live() or game.hitstop > 0.0:
		queue_redraw()
		light.queue_redraw()
		return
	delta = minf(delta, 1.0 / 30.0)
	for wave in ([10] if sim.playtest() else [5, 10]):
		if int(sim.wave) == wave and not spawned.has(wave) and not siege.practice:
			spawn(wave)
	sim.siege_hold = up() or int(sim.wave) >= 10 or siege.practice
	run_torn(delta)
	counter_shake = maxf(0.0, counter_shake - delta * 4.0)
	counter_press = maxf(0.0, counter_press - delta * 6.0)
	hit_flash = maxf(0.0, hit_flash - delta * 4.0)
	run_hits(delta)
	if not e.is_empty() and bool(e.dead):
		# It fell: let go of its entry at once, the field reuses dead ones for what comes next.
		die()
	if e.is_empty() and state != "dying":
		queue_redraw()
		light.queue_redraw()
		return
	spin += delta * (2.4 if state == "charge" else .6)
	clock += delta
	fight += delta
	if not e.is_empty():
		# It comes on screen fast, then creeps, then holds: its own walk sets the entry's age.
		walk += delta * (WALK * ENTRY / ENTRY_TIME if walk < WALK * ENTRY else 1.0)
		walk = minf(walk, WALK - 2.0)  # well short of its end: an entry that reaches its end breaches and is gone
		e.age = walk
		at = e.pos
	match state:
		"walk":
			wait -= delta
			if wait <= 0.0 and siege.picked < 0:
				charge()
		"charge":
			# While its red string is up the field holds back: it is a duel, not a trap.
			for other in sim.enemies:
				if not bool(other.dead) and not other.has("siege_boss"):
					other.age = maxf(0.0, float(other.age) - delta * .5)
			tick_clock -= delta
			if tick_clock <= 0.0:
				tick_clock = .5
				game.audio.mech("boss_tick", -4.0, 1.0 + clock * .1)
			if clock >= COUNTER_TIME:
				fire()
		"fire":
			if clock >= FIRE_TIME:
				state = "walk"
				clock = 0.0
				wait = idle()
		"breach":
			breach = maxf(0.0, breach - delta)
			if breach <= 0.0:
				state = "walk"
				clock = 0.0
				wait = idle()
		"dying":
			if clock >= 1.6:
				state = ""
	if final and not second and up() and float(e.hp) <= max_hp * .5 and state in ["walk", "breach"]:
		# Half gone: it changes, faster, both its weapons in turn.
		second = true
		hit_flash = 1.0
		siege.heavy(.6, 1.4)
		field.add_wave(at, 60.0, 1.0)
		game.audio.mech("boss_enrage", 3.0, 1.0)
	queue_redraw()
	light.queue_redraw()

func idle() -> float:
	# A long fight gives a slower hand more room between weapons.
	return float(IDLE[1 if second else 0]) * (1.0 - .12 * int(sim.siege_heat)) + (2.0 if fight > LONG_FIGHT else 0.0)

func charge() -> void:
	var list: Array = MOVES[kind]
	move = str(list[moves_made % list.size()]) if final else str(list[0])
	moves_made += 1
	state = "charge"
	clock = 0.0
	tick_clock = 0.0
	counter = []
	for i in range(int(COUNTER_KEYS[1 if final else 0])):
		counter.append(randi() % 4)
	counter_at = 0
	aim_at = siege.core()
	game.audio.mech("boss_windup", 2.0, 1.0)

func counter_key(way: int) -> void:
	if way == int(counter[counter_at]):
		counter_at += 1
		counter_press = 1.0
		game.audio.mech("code_key", -2.0, .8 + counter_at * .06)
		tear(counter_at - 1)
		if counter_at >= counter.size():
			interrupt()
	else:
		# Wrong: a shake and the time it cost, nothing else; the string stays where it was.
		counter_shake = 1.0
		game.audio.mech("card_miss", -2.0, .8)

func tear(i: int) -> void:
	# The key just landed takes a piece off its weapon: it flies.
	var place: Transform2D = part_place(i)
	var out: Vector2 = (place.origin - at).normalized()
	if out == Vector2.ZERO:
		out = Vector2.from_angle(randf() * TAU)
	torn.append({"place": place, "vel": out * randf_range(380.0, 560.0) + Vector2(0.0, -120.0), "spin": randf_range(-9.0, 9.0), "age": 0.0, "part": i})
	siege.spray(place.origin, 10, out, 520.0, .8)
	field.trauma = minf(.8, field.trauma + .08)
	game.audio.mech("lever_thunk", -2.0, 1.2)

func interrupt() -> void:
	# The whole weapon off it: open, and shoved back.
	counter = []
	state = "breach"
	clock = 0.0
	breach = LONG_BREACH if fight > LONG_FIGHT else BREACH
	hit_flash = 1.0
	walk = maxf(WALK * ENTRY, walk - WALK * PUSH)
	e.age = walk
	siege.spray(at, 50, Vector2.ZERO, 900.0)
	siege.booms.append({"pos": at, "r": 220.0, "age": 0.0})
	field.add_wave(at, 50.0, 1.0)
	siege.heavy(.6, 1.5)
	siege.stall(.12)
	game.audio.mech("boss_broken", 4.0, 1.0)
	game.audio.mech("overload_break", 0.0, .8)

func fire() -> void:
	# Built before the string was done: it goes off.
	counter = []
	state = "fire"
	clock = 0.0
	aim_at = siege.core()
	siege.heavy(.7, 1.6)
	match move:
		"beam", "laser":
			game.audio.mech("boss_siege_beam", 4.0, 1.0 if move == "beam" else 1.3)
		"spikes", "salvo":
			game.audio.mech("boss_meteor_rain", 3.0, 1.0 if move == "salvo" else 1.2)
		"barrage":
			game.audio.mech("boss_corona", 3.0, 1.0)
		"gaze":
			game.audio.mech("boss_tidal_shield", 3.0, 1.0)
	if move == "gaze":
		ward()
	else:
		strike()

func strike() -> void:
	# A struggling hand (low overload) is struck softer, as with what breaks through (combat.gd SIEGE_MERCY).
	sim.health = maxf(0.0, float(sim.health) - STRIKE * float(sim.SIEGE_MERCY[clampi(siege.tier, 0, 3)]))
	field.add_wave(siege.core(), 60.0, 1.2)
	siege.booms.append({"pos": siege.core(), "r": 240.0, "age": 0.0})
	siege.stall(.15)
	game.audio.mech("quake_boom", 4.0, .8)
	if float(sim.health) <= 0.0:
		sim.fail_stage()

func ward() -> void:
	# Its gaze falls on the thickest of them: each there takes one hit on a shield before it can be hurt.
	var at: Vector2 = siege.thickest()
	aim_at = at
	for other in sim.enemies:
		if not bool(other.dead) and not other.has("siege_boss") and Vector2(other.pos).distance_to(at) <= WARD_REACH:
			other["ward"] = WARD_TIME

func die() -> void:
	at = e.pos
	e = {}
	state = "dying"
	clock = 0.0
	counter = []
	siege.booms.append({"pos": at, "r": 420.0, "age": 0.0})
	siege.spray(at, 120, Vector2.ZERO, 1300.0)
	field.add_wave(at, 90.0, 1.3)
	siege.heavy(.9, 2.0)
	siege.stall(.2)
	game.audio.mech("boss_death", 5.0, 1.0)
	siege.boss_down(final)

func run_torn(delta: float) -> void:
	for i in range(torn.size() - 1, -1, -1):
		var t: Dictionary = torn[i]
		t.age = float(t.age) + delta
		t.vel = Vector2(t.vel) * exp(-delta * 1.5)
		var place: Transform2D = t.place
		place.origin += Vector2(t.vel) * delta
		place = place.rotated_local(float(t.spin) * delta)
		t.place = place
		if float(t.age) >= .9:
			torn.remove_at(i)
	for other in sim.enemies:
		if other.has("ward"):
			other.ward = float(other.ward) - delta
			if float(other.ward) <= 0.0:
				other.erase("ward")

# --- what it takes ---

func hurt(share: float, from: Vector2 = Vector2.INF, big: bool = false) -> void:
	if not up():
		return
	var amount: float = max_hp * share * (2.0 if state == "breach" else 1.0) * (1.5 if siege.bonus else 1.0)
	if final:
		amount /= FINAL_HP
	amount /= 1.0 + .45 * int(sim.siege_heat)  # a sure hand at full meets a tougher core
	if fight > LONG_FIGHT:
		# A long fight wears it down faster, more the longer it goes, so a slow hand is not left grinding.
		amount *= 1.6 + 1.6 * (fight - LONG_FIGHT) / 30.0
	# Ahead of its pace (a fight should run about this long), it holds: the blows land, but take less.
	var pace_left: float = 1.0 - fight / (MIN_FIGHT * (1.25 if final else 1.0))
	if float(e.hp) / max_hp < pace_left:
		amount *= .4
	var before: float = float(e.hp) / max_hp
	sim.apply_damage(e, amount, 1, 0)
	feel(from, big)
	if before > 0.0 and ghost_hold <= 0.0:
		ghost = maxf(ghost, before)
	ghost_hold = .35
	var left: float = maxf(0.0, float(e.hp)) / max_hp
	for k in range(3):
		if broken <= k and left <= [.75, .5, .25][k]:
			break_armour()

func feel(from: Vector2, big: bool) -> void:
	# The blow lands where it came from: that side flashes and is shoved, sparks fly off it.
	if from == Vector2.INF:
		from = siege.core()
	var way: Vector2 = (at - from).normalized()
	if way == Vector2.ZERO:
		way = Vector2.RIGHT
	var open: float = 2.0 if state == "breach" else 1.0
	var contact: Vector2 = at + knock - way * RADIUS * .75
	knock_v += way * (260.0 if big else 70.0) * open
	hit_flash = maxf(hit_flash, 1.0 if big else .55)
	impacts.append({"pos": contact, "age": 0.0, "big": big})
	if impacts.size() > 12:
		impacts.remove_at(0)
	siege.spray(contact, int((24 if big else 7) * open), -way, 640.0 if big else 420.0, .9)
	if big:
		bar_shake = 1.0
		siege.stall(.08 if state == "breach" else .05)
		siege.heavy(.25 * open, .6 * open)
		field.add_wave(contact, 18.0, .6)
		game.audio.mech("hammer_blow", 2.0, randf_range(.85, 1.0))
		game.audio.mech("drill_hit", -2.0, randf_range(.7, .85))
	else:
		siege.noise("hit_ship", -2.0, randf_range(.8, 1.0))

func break_armour() -> void:
	# A quarter of it gone: a piece of armour blows off, and it cracks further.
	broken += 1
	siege.booms.append({"pos": at, "r": 240.0, "age": 0.0})
	siege.spray(at, 70, Vector2.ZERO, 1100.0)
	field.add_wave(at, 50.0, 1.0)
	siege.heavy(.6, 1.4)
	siege.stall(.12)
	hit_flash = 1.0
	game.audio.mech("drill_boom", 3.0, .9 + broken * .05)
	game.audio.mech("overload_break", 0.0, .7)
	for k in range(5):
		var out: Vector2 = Vector2.from_angle(randf() * TAU)
		shards.append({"pos": at + out * RADIUS * .7, "vel": out * randf_range(300.0, 600.0) + Vector2(0.0, -200.0), "spin": randf_range(-8.0, 8.0), "turn": randf() * TAU, "age": 0.0, "size": randf_range(14.0, 26.0)})
	for k in range(3):
		# A crack: a broken line from near the middle out to the edge.
		var a: float = randf() * TAU
		var line := PackedVector2Array([Vector2.from_angle(a) * 10.0])
		for n in range(1, 5):
			line.append(Vector2.from_angle(a + randf_range(-.35, .35)) * (10.0 + n * 18.0))
		cracks.append(line)

func hit_single(from: Vector2 = Vector2.INF) -> void:
	hurt(SINGLE_HIT, from, true)

func hit_area(from: Vector2 = Vector2.INF) -> void:
	# A blast counts once a shot, however many pieces of it land.
	if area_shot == siege.shot_id:
		return
	area_shot = siege.shot_id
	hurt(AREA_HIT * float(siege.hard_share()) / .3, from, false)

func hit_phantom(from: Vector2 = Vector2.INF) -> void:
	hurt(PHANTOM_HIT, from, false)

# --- its look ---

func facing() -> float:
	return (siege.core() - at).angle()

func part_count() -> int:
	return int(COUNTER_KEYS[1 if final else 0])

func built() -> int:
	# Pieces of its weapon on: they go on with the time; the keys tear them off from the first.
	if state != "charge":
		return 0
	return mini(part_count(), int(clock / COUNTER_TIME * (part_count() + .6)))

func part_place(i: int) -> Transform2D:
	# Laid out at its body's own size, then grown with the body.
	var laid: Transform2D = part_laid(i)
	return Transform2D(laid.get_rotation(), Vector2.ONE * LOOK, 0.0, at + (laid.origin - at) * LOOK)

func part_laid(i: int) -> Transform2D:
	# Where piece i of the weapon being built sits, around the body.
	var face: float = facing()
	var n: int = part_count()
	match move:
		"beam":
			return Transform2D(face, at + Vector2.from_angle(face) * (70.0 + i * 34.0))
		"spikes":
			var a: float = face + (i - (n - 1) * .5) * .55
			return Transform2D(a, at + Vector2.from_angle(a) * 112.0)
		"salvo":
			return Transform2D(face, at + Vector2.from_angle(face) * (40.0 + i * 22.0))
		"barrage":
			var a: float = spin * .5 + i * TAU / n
			return Transform2D(a, at + Vector2.from_angle(a) * 104.0)
		"laser":
			var side: float = 1.0 if i % 2 == 0 else -1.0
			return Transform2D(face + side * PI * .5, at + Vector2.from_angle(face + side * PI * .5) * (30.0 + (i / 2) * 9.0))
		"gaze":
			return Transform2D(face, at + Vector2.from_angle(face) * (60.0 + i * 16.0))
	return Transform2D(face, at)

func part_shape(i: int) -> PackedVector2Array:
	match move:
		"beam":
			return PackedVector2Array([Vector2(0.0, -20.0 + i * 1.5), Vector2(30.0, -18.0 + i * 1.5), Vector2(30.0, 18.0 - i * 1.5), Vector2(0.0, 20.0 - i * 1.5)])
		"spikes":
			return PackedVector2Array([Vector2(-10.0, -9.0), Vector2(34.0, 0.0), Vector2(-10.0, 9.0)])
		"salvo":
			return PackedVector2Array([Vector2(0.0, -12.0), Vector2(16.0, -12.0), Vector2(16.0, 12.0), Vector2(0.0, 12.0)])
		"barrage":
			return PackedVector2Array([Vector2(-8.0, -12.0), Vector2(14.0, 0.0), Vector2(-8.0, 12.0), Vector2(-14.0, 0.0)])
		"laser":
			return PackedVector2Array([Vector2(-52.0, 0.0), Vector2(-20.0, -10.0), Vector2(20.0, -10.0), Vector2(52.0, 0.0), Vector2(20.0, -4.0), Vector2(-20.0, -4.0)])
		"gaze":
			var arc := PackedVector2Array()
			for k in range(7):
				arc.append(Vector2.from_angle(-.7 + k * 1.4 / 6.0) * (34.0 + i * 4.0) - Vector2(34.0 + i * 4.0, 0.0))
			return arc
	return PackedVector2Array()

func closed(points: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = points.duplicate()
	out.append(points[0])
	return out

func _draw() -> void:
	if e.is_empty() and state != "dying":
		return
	var fade: float = 1.0 - smoothstep(.2, 1.4, clock) if state == "dying" else 1.0
	if fade <= 0.0:
		return
	var edge := Color(RED.lerp(Color.WHITE, hit_flash * .8), fade)
	var dim := Color(RED.darkened(.45), fade)
	draw_set_transform(at + knock, facing(), Vector2.ONE * LOOK)
	match kind:
		"fortress":
			draw_fortress(edge, dim)
		"rings":
			draw_rings(edge, dim)
		"eye":
			draw_eye(edge, dim)
	# Its cracks, more for every armour piece gone.
	for line in cracks:
		draw_polyline(line, Color(1.0, .75, .6, .85 * fade), 1.6, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for b in shards:
		var piece := PackedVector2Array()
		for k in range(4):
			piece.append(Vector2(b.pos) + Vector2.from_angle(float(b.turn) + k * PI * .5 + (.4 if k % 2 == 0 else 0.0)) * float(b.size) * (1.0 if k % 2 == 0 else .55))
		draw_colored_polygon(piece, Color(field.BG, 1.0 - float(b.age) / 1.4))
		draw_polyline(closed(piece), Color(RED, 1.0 - float(b.age) / 1.4), 1.4, true)
	# The weapon going on, piece by piece; what the keys have torn off is gone from it.
	for i in range(counter_at, built()):
		var place: Transform2D = part_place(i)
		draw_set_transform_matrix(place)
		var shape: PackedVector2Array = part_shape(i)
		if move != "gaze":
			draw_colored_polygon(shape, Color(field.BG, .95 * fade))
			draw_polyline(closed(shape), edge, 1.8, true)
		else:
			draw_polyline(shape, edge, 3.0, true)
	for t in torn:
		draw_set_transform_matrix(t.place)
		draw_polyline(closed(part_shape(int(t.part))) if move != "gaze" else part_shape(int(t.part)), Color(RED, 1.0 - float(t.age) / .9), 1.6, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# Its health, round it, and its name over it.
	if up():
		var left: float = clampf(float(e.hp) / max_hp, 0.0, 1.0)
		draw_arc(at, RADIUS + 30.0, -PI * .5, -PI * .5 + TAU * left, 64, Color(RED, .9), 4.0, true)
		draw_arc(at, RADIUS + 30.0, -PI * .5 + TAU * left, -PI * .5 + TAU, 48, Color(RED.darkened(.7), .6), 2.0, true)
		var title: String = TranslationServer.translate(str(NAMES[kind]))
		if second:
			title += TranslationServer.translate(" · 二阶段")
		# And a plain bar along the bottom of the field: how much is left, and where its second phase starts.
		var room: Rect2 = siege.view()
		var bar := Rect2(Vector2(room.get_center().x - 240.0 + sin(clock * 70.0) * 6.0 * bar_shake, room.end.y + 74.0), Vector2(480.0, 10.0))
		draw_rect(bar, Color(RED.darkened(.75), .8))
		# What the last blows took, white, before it drains away.
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * left, 0.0), Vector2(bar.size.x * maxf(0.0, ghost - left), bar.size.y)), Color(1.0, .95, .9, .9))
		var lit: Color = Color(1.0, .85, .6) if state == "breach" and fmod(clock, .3) < .15 else RED
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), Color(lit, .95))
		if final:
			draw_line(bar.position + Vector2(bar.size.x * .5, -5.0), bar.position + Vector2(bar.size.x * .5, 13.0), Color(1.0, .9, .8, .9), 2.0)
		siege.centred(self, TranslationServer.translate("敌方主核心 · ") + title, bar.position + Vector2(bar.size.x * .5, -14.0), 19, Color(RED, .95))
	for other in sim.enemies:
		if other.has("ward") and not bool(other.dead):
			var r: float = float(other.get("radius", 20.0)) + 10.0
			var ring := PackedVector2Array()
			for k in range(7):
				ring.append(Vector2(other.pos) + Vector2.from_angle(k * TAU / 6.0 + spin) * r)
			draw_polyline(ring, Color(RED, .8), 1.6, true)

func draw_fortress(edge: Color, dim: Color) -> void:
	# A six-sided keep with a crown of spikes; charging, its armour opens out round a red gun.
	var open: float = smoothstep(0.0, 1.0, clock / COUNTER_TIME) if state == "charge" else (1.0 if state == "breach" else 0.0)
	var turn: float = spin * .15
	var hexagon := PackedVector2Array()
	for k in range(6):
		hexagon.append(Vector2.from_angle(turn + k * TAU / 6.0) * 74.0)
	for k in range(6):
		var a: float = turn + k * TAU / 6.0
		var tip: Vector2 = Vector2.from_angle(a) * (112.0 + 10.0 * open)
		var spike := PackedVector2Array([Vector2.from_angle(a - .2) * 70.0, tip, Vector2.from_angle(a + .2) * 70.0])
		draw_colored_polygon(spike, Color(field.BG, edge.a))
		draw_polyline(closed(spike), edge, 1.6, true)
	draw_colored_polygon(hexagon, Color(field.BG, edge.a))
	draw_polyline(closed(hexagon), edge, 2.0, true)
	for k in range(6):
		# The armour plates, lifting off the middle.
		var a: float = turn + (k + .5) * TAU / 6.0
		var out: Vector2 = Vector2.from_angle(a) * (14.0 + 22.0 * open)
		var plate := PackedVector2Array([out + Vector2.from_angle(a - .5) * 20.0, out + Vector2.from_angle(a - .25) * 46.0, out + Vector2.from_angle(a + .25) * 46.0, out + Vector2.from_angle(a + .5) * 20.0])
		draw_polyline(closed(plate), dim if open < .5 else edge, 1.4, true)
	draw_circle(Vector2.ZERO, 12.0 + 10.0 * open, Color(RED, edge.a))

func draw_rings(edge: Color, dim: Color) -> void:
	# Three rings turning against each other, each with a gap; charging, the gaps come into line on the core.
	var line_up: float = smoothstep(0.0, 1.0, clock / COUNTER_TIME) if state == "charge" and move == "salvo" else 0.0
	for k in range(3):
		var r: float = 44.0 + k * 24.0
		var turn: float = spin * [1.0, -1.4, .7][k] + k * 2.1
		var gap: float = lerp_angle(turn, 0.0, line_up)
		draw_arc(Vector2.ZERO, r, gap + .45, gap + TAU - .45, 48, edge, 5.0 - k, true)
		for n in range(6):
			var mark: float = gap + .45 + (n + .5) * (TAU - .9) / 6.0
			draw_line(Vector2.from_angle(mark) * (r - 6.0), Vector2.from_angle(mark) * (r + 6.0), dim, 1.4, true)
	draw_circle(Vector2.ZERO, 16.0, Color(RED, edge.a))
	draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, edge, 1.4, true)

func draw_eye(edge: Color, dim: Color) -> void:
	# An eye on the core; its lids close as it charges, the iris looking straight at it.
	var shut: float = smoothstep(0.0, 1.0, clock / COUNTER_TIME) if state == "charge" and move == "laser" else 0.0
	var lid := PackedVector2Array()
	var low := PackedVector2Array()
	for k in range(17):
		var x: float = lerpf(-96.0, 96.0, k / 16.0)
		var h: float = 52.0 * (1.0 - pow(x / 96.0, 2.0)) * (1.0 - .8 * shut)
		lid.append(Vector2(x, -h))
		low.append(Vector2(x, h))
	var white: PackedVector2Array = lid.duplicate()
	low.reverse()
	white.append_array(low)
	draw_colored_polygon(white, Color(field.BG, edge.a))
	draw_polyline(closed(white), edge, 2.0, true)
	draw_arc(Vector2(20.0, 0.0), 34.0 * (1.0 - .6 * shut), 0.0, TAU, 32, edge, 2.0, true)
	draw_circle(Vector2(26.0, 0.0), 13.0 * (1.0 - .5 * shut) + 4.0 * shut, Color(RED, edge.a))
	for side in [-1.0, 1.0]:
		draw_arc(Vector2.ZERO, 118.0, side * .6 - .5, side * .6 + .5, 16, dim, 1.6, true)

func draw_light() -> void:
	if e.is_empty() and state != "dying":
		return
	var core: Vector2 = siege.core()
	if state == "charge":
		var heat: float = clock / COUNTER_TIME
		light.draw_texture_rect(field.GlowTexture, Rect2(at - Vector2.ONE * (60.0 + 120.0 * heat), Vector2.ONE * (120.0 + 240.0 * heat)), false, Color(1.0, .35, .25, .3 + .5 * heat))
		if move != "gaze":
			# Where it will land: a red line to the core, thickening, and a mark closing on the core.
			light.draw_line(at, at.lerp(core, heat), Color(RED, .35 + .4 * heat), 3.0 + 9.0 * heat * (.7 + .3 * sin(clock * 18.0)), true)
			var r: float = lerpf(160.0, 70.0, heat)
			for k in range(4):
				var a: float = k * PI * .5 + clock * 2.0
				light.draw_arc(core, r, a - .3, a + .3, 10, Color(RED, .5 + .5 * heat), 4.0, true)
	if state == "breach":
		light.draw_texture_rect(field.GlowTexture, Rect2(at - Vector2.ONE * 150.0, Vector2.ONE * 300.0), false, Color(1.0, .85, .6, .35 + .2 * sin(clock * 20.0)))
		siege.centred(light, TranslationServer.translate("防御失效 · 受到双倍伤害"), at + Vector2(0.0, RADIUS + 62.0), 22, Color(1.0, .9, .6, .95))
	if state == "fire":
		var fall: float = 1.0 - clock / FIRE_TIME
		match move:
			"beam", "laser":
				var wide: float = (60.0 if move == "beam" else 26.0) * fall
				var swing: float = sin(clock * 6.0) * .25 if move == "laser" else 0.0
				var to: Vector2 = at + (aim_at - at).rotated(swing) * 1.4
				light.draw_line(at, to, Color(RED, .6 * fall), wide * 2.0, true)
				light.draw_line(at, to, Color(1.0, .85, .75, fall), wide * .5, true)
			"spikes", "salvo":
				for k in range(part_count()):
					var f: float = clampf(clock * 3.0 - k * .15, 0.0, 1.0)
					var p: Vector2 = at.lerp(aim_at + Vector2.from_angle(k * 1.3) * 40.0, f)
					light.draw_circle(p, 8.0, Color(1.0, .5, .4, fall))
					light.draw_line(p, p - (aim_at - at).normalized() * 50.0, Color(RED, fall), 4.0, true)
			"barrage":
				for k in range(3):
					light.draw_arc(at, 120.0 + clock * 900.0 - k * 90.0, 0.0, TAU, 96, Color(RED, .8 * fall), 6.0, true)
			"gaze":
				light.draw_line(at, aim_at, Color(RED, .5 * fall), 18.0, true)
				light.draw_arc(aim_at, WARD_REACH * (1.0 - .3 * fall), 0.0, TAU, 96, Color(RED, .6 * fall), 4.0, true)
	if hit_flash > 0.0:
		light.draw_texture_rect(field.GlowTexture, Rect2(at + knock - Vector2.ONE * 130.0, Vector2.ONE * 260.0), false, Color(1.0, .7, .6, hit_flash * .55))
	for hit in impacts:
		# Where each blow landed: a white flare and a ring opening off its side.
		var t: float = float(hit.age) / .35
		var big: bool = bool(hit.big)
		var gold: bool = state == "breach"
		light.draw_texture_rect(field.GlowTexture, Rect2(Vector2(hit.pos) - Vector2.ONE * (80.0 if big else 40.0), Vector2.ONE * (160.0 if big else 80.0)), false, Color(1.0, .9 if gold else .8, .7, (1.0 - t) * (.9 if big else .6)))
		light.draw_arc(hit.pos, (20.0 if big else 10.0) + t * (70.0 if big else 30.0), 0.0, TAU, 24, Color(1.0, .85 if gold else .5, .4, 1.0 - t), (5.0 if big else 2.5) * (1.0 - t), true)
