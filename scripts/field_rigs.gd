extends Node2D
# The machines out on the battlefield: the same controls as the test bench (core_forge.gd in its rig
# mode, every one drawn at the lever's size), each brought up where the rules in machines.gd say,
# worked by the mouse, and sent away again. It stays in the field's own layer, like the lever, so
# the tube glass and its filter pass over it. All this runs in real time, so game speed never
# lightens it, and a hand on a machine stops its window, as on the lever.
const Machines = preload("res://scripts/machines.gd")
const Forge = preload("res://scripts/core_forge.gd")
const Cannon = preload("res://scripts/core_cannon.gd")
const SIZE := {"cord": .43, "hammer": .5, "knife": .5, "cover": .6}
const HALF := 250.0  # how far one spreads from its middle, for placing it
const CORE_CLEAR := 300.0
const APART := 420.0  # from the lever and from another machine
const REVEAL := .3
const LINGER := .55  # a finished machine stays to be seen before it goes
const ARM_LINGER := .15  # a launcher does not hold up its ultimate
const HOLD_SIZE := .22  # the flywheel, kept turning by the core
const HOLD_SPOT := Vector2(-128.0, 112.0)  # from the core
const KNIFE_TRIES := 40
const ARM_SIZE := .36  # the launcher at the moment it leaves the ultimate's keycap
const ARM_BIG := .72  # and on its panel
const ARM_PANEL := Vector2(500.0, 430.0)
const ARM_TOP := 92.0  # from the screen's top edge, clear of the HUD
const ARM_SIDE := 40.0
const ARM_HEAD := 22.0  # the keycap's own name stays at the panel's top, so the machine sits this far below the middle
const ARM_TURN := {"button3": PI * .5}  # three buttons in a row
# The middle of each machine, in its own place, so it sits square on the panel.
const ARM_MID := {"launch": Vector2(90.0, -60.0), "slow": Vector2(0.0, -40.0), "plug": Vector2(0.0, 38.0), "bleed": Vector2(0.0, 10.0), "button3": Vector2(-50.0, 0.0), "pump": Vector2(-135.0, 0.0), "coord": Vector2(-20.0, 30.0), "slide": Vector2(0.0, -10.0)}
const SLASH_LIFE := .95
const SLASH_RUN := .09  # how long the blade takes to cross the field
const SLASH_GAP := 72.0  # how far the two halves of the picture part
const SLASH_CLOSE := .62  # when the crack slams shut
const ERASE_LIFE := .5  # how long what it took takes to go in
const BLAST_LIFE := .7
const MOTE_LIFE := .34
const SHARD_TARGETS := 40
const CRACKS := 15
const PIN_HOLD := .16  # how long the flash stands at full before it fades
const PIN_FLASH := .5
const MARK_LIFE := .32
const SHOCK_LIFE := .8

var game: Control
var sim: RefCounted
var field: Node2D
var up: Array[Dictionary] = []  # {type, rig, left, reveal, phase, clock}: phase work, linger, hold, leave
var fx: Node2D
var cannon: Node2D  # the core's ring gun, for a caught neutrino (core_cannon.gd)
var picture: Node2D  # assets/rig_fx.gdshader, over everything on the field
var back_copy: BackBufferCopy
var sliced: Dictionary = {}  # from, way, age
var pinned: Dictionary = {}  # at, age, cracks
var shocks: Array[Array] = []  # [at, age]
var marks_at: Array[Array] = []  # [at, age]
var erased: Array[Array] = []  # [at, foot on the crack, radius, age]
var blasts: Array[Array] = []  # [at, age]
var motes: Array[Array] = []  # [from, to, delay, age]
var flying: Array[Array] = []  # sparks: [position, velocity, life]
var shards: Array[Array] = []  # [position, velocity, angle, spin, size, life]
var told: Dictionary = {}  # machines whose chip has been announced this session

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	field = game.field
	back_copy = BackBufferCopy.new()
	back_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	back_copy.visible = false
	add_child(back_copy)
	picture = Node2D.new()
	var bend := ShaderMaterial.new()
	bend.shader = preload("res://assets/rig_fx.gdshader")
	picture.material = bend
	picture.visible = false
	picture.draw.connect(func(): picture.draw_rect(Rect2(-12000.0, -12000.0, 24000.0, 24000.0), Color.WHITE))
	add_child(picture)
	cannon = Cannon.new()
	add_child(cannon)
	cannon.setup(self)
	fx = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = add
	fx.draw.connect(draw_fx)
	add_child(fx)

func live() -> bool:
	return game.menu == "" and not sim.paused and sim.mode in ["wave", "boss"] and sim.execute_t <= 0.0

func core() -> Vector2:
	return sim.defense_position()

func entry_of(type: String) -> Dictionary:
	for u in up:
		if str(u.type) == type:
			return u
	return {}

# --- where it stands ---

func field_box() -> Rect2:
	# Clear of the HUD, the dock and the screen's curved edge.
	var lo: Vector2 = (Vector2(60.0, 124.0) - game.field_origin) / game.field_zoom + Vector2(HALF, HALF)
	var hi: Vector2 = (Vector2(game.size.x - 60.0, game.size.y - 104.0) - game.field_origin) / game.field_zoom - Vector2(HALF, HALF)
	return Rect2(lo, (hi - lo).max(Vector2.ONE))

func clearance(at: Vector2) -> float:
	var score: float = at.distance_to(core()) - CORE_CLEAR
	score = minf(score, at.distance_to((arm_spot() - game.field_origin) / game.field_zoom) - APART)  # where the launcher opens
	if float(sim.overload_charge) >= 1.0:
		score = minf(score, at.distance_to(game.lever.spot) - APART)
	for u in up:
		if str(u.phase) != "hold":
			score = minf(score, at.distance_to(u.rig.position) - APART)
	return score

func free_spot() -> Vector2:
	var box: Rect2 = field_box()
	var best: Vector2 = box.get_center()
	var far: float = -INF
	for i in range(48):
		var p := Vector2(randf_range(box.position.x, box.end.x), randf_range(box.position.y, box.end.y))
		var score: float = clearance(p)
		if score > far:
			far = score
			best = p
		if score >= 0.0:
			break
	return best

func knife_stand() -> Dictionary:
	# A clear place first, then the turn whose line crosses the most: the blade closes along local down.
	var box: Rect2 = field_box()
	var best := {"at": box.get_center(), "turn": 0.0}
	var most: float = -INF
	for i in range(KNIFE_TRIES):
		var p := Vector2(randf_range(box.position.x, box.end.x), randf_range(box.position.y, box.end.y))
		var turn: float = randf() * TAU
		var score: float = float(line_count(p, Vector2.DOWN.rotated(turn))) * 4.0 + minf(0.0, clearance(p)) * .1
		if score > most:
			most = score
			best = {"at": p, "turn": turn}
	return best

func line_count(from: Vector2, way: Vector2) -> int:
	var n: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and Machines.on_line(e, from, way, Machines.slash_half(sim)):
			n += 1
	return n

# --- each frame ---

func _process(delta: float) -> void:
	age_fx(delta)
	var showing: bool = live()
	for u in up.duplicate():
		if not showing:
			u.rig.release()
		u.rig.visible = showing
		var arm_gone: bool = bool(u.arm) and sim.mode not in ["wave", "boss"]
		if str(u.phase) == "work" and (arm_gone or (not bool(u.arm) and not str(u.type) in sim.machine_up)):
			drop(u)
	if not showing:
		return
	tell_new()
	for type in sim.machine_up:
		if entry_of(type).is_empty():
			bring_up(type)
	for u in up.duplicate():
		run(u, delta)
	fx.queue_redraw()

func tell_new() -> void:
	# A chapter opens a machine's chip: once, say so.
	var Data = preload("res://scripts/tech_tree_data.gd")
	for key in Data.RIG_STAGE:
		var chip: String = "rig_on_" + str(key)
		if int(sim.stage) >= int(Data.RIG_STAGE[key]) and not told.has(key) and not Data.owned(sim, chip) and not sim.siege:
			told[key] = true
			var name_of: Dictionary = Data.Protocol.CARDS[chip]
			game.show_notice(game.words("新机关已解锁：%s · 前往「防线升级」进行接入", "New machine ready: %s · open the upgrades") % game.words(str(name_of.n[0]), str(name_of.n[1])))
			return

func make_rig(type: String, parent: Node) -> Node2D:
	var rig: Node2D = Forge.new()
	rig.rig = true
	parent.add_child(rig)
	if parent == self:
		move_child(rig, 0)
	rig.setup(game)
	rig.start_rig(type)
	rig.visible = true
	rig.rig_guide = Machines.uses(sim, type) < Machines.GUIDE_USES
	return rig

func bring_up(type: String) -> void:
	var rig: Node2D = make_rig(type, self)
	var stand: Dictionary = knife_stand() if type == "knife" else {"at": free_spot(), "turn": (free_spot() - core()).angle()}
	rig.position = stand.at
	rig.rotation = float(stand.turn)
	if type != "knife":
		rig.rotation = (Vector2(stand.at) - core()).angle()
	up.append({"type": type, "rig": rig, "left": float(Machines.WINDOW[type]), "reveal": 0.0, "phase": "work", "clock": 0.0, "struck": false, "arm": false, "size": float(SIZE[type]), "aim": Vector2.INF})
	game.audio.mech("lever_pop", 0.0)

# --- the ultimate's launcher: every ultimate goes through one (main.gd ask_ultimate) ---

func armed() -> bool:
	for u in up:
		if bool(u.arm) and str(u.phase) == "work":
			return true
	return false


static func random_prime_labels() -> Array:
	var digits := [2, 3, 5, 7]
	digits.shuffle()
	return digits.slice(0, 3)


func arm(point: Vector2) -> void:
	# The ultimate's own keycap turns into its launcher: it lives on the dock, over the keycap.
	var type: String = Machines.launch_of(sim.ultimate_kind())
	var rig: Node2D = make_rig(type, game.dock)
	if type == "button3" and sim.ultimate_kind() == "prime":
		rig.ops[0]["prime_labels"] = random_prime_labels()
	rig.rotation = float(ARM_TURN.get(type, 0.0))
	var entry := {"type": type, "rig": rig, "left": float(Machines.WINDOW[type]), "reveal": 0.0, "phase": "work", "clock": 0.0, "struck": false, "arm": true, "size": ARM_SIZE, "aim": point, "spot": arm_spot()}
	fit_arm(entry)
	up.append(entry)
	game.audio.mech("panel_fly", 0.0)
	game.audio.mech("lever_pop", -2.0, .8)

func arm_spot() -> Vector2:
	# The screen's top right corner, out of the way of the fight.
	var half: Vector2 = ARM_PANEL * .5
	return Vector2(game.size.x - half.x - ARM_SIDE, ARM_TOP + half.y)

func fit_arm(u: Dictionary) -> void:
	# The keycap itself flies off the dock and grows into the panel (action_dock.gd draw_launcher),
	# carrying the machine with it, and goes home the same way.
	var tile: Dictionary = game.dock.tile_of("ult")
	var from: Vector2 = Rect2(tile.rect).get_center() if tile.has("rect") else Vector2(u.spot)
	var out: float = 1.0 - pow(1.0 - float(u.reveal), 3.0)
	var mid: Vector2 = Vector2(ARM_MID.get(u.type, Vector2.ZERO)).rotated(u.rig.rotation) * ARM_BIG
	u.rig.position = from.lerp(Vector2(u.spot) + Vector2(0.0, ARM_HEAD) - mid, out)
	u.size = lerpf(ARM_SIZE, ARM_BIG, out)

func arm_out() -> float:
	# How far the keycap has gone towards being the panel: 0 at home on the dock.
	var most: float = 0.0
	for u in up:
		if bool(u.arm):
			most = maxf(most, 1.0 - pow(1.0 - float(u.reveal), 3.0))
	return most

func arm_rect(home: Rect2) -> Rect2:
	var out: float = arm_out()
	var panel := Rect2(arm_spot() - ARM_PANEL * .5, ARM_PANEL)
	return Rect2(home.position.lerp(panel.position, out), home.size.lerp(panel.size, out))

func over_plate(screen: Vector2) -> bool:
	for u in up:
		if bool(u.arm) and Rect2(Vector2(u.spot) - ARM_PANEL * .5, ARM_PANEL).has_point(screen - game.dock.global_position):
			return true
	return false

func arm_line() -> String:
	match Machines.launch_of(sim.ultimate_kind()):
		"launch":
			return game.words("转动钥匙，按下红钮释放 · Q 或右键取消", "Turn the key, press the button · Q or right-click cancels")
		"seal":
			return game.words("撕开封条释放 · Q 或右键取消", "Tear the seal off · Q or right-click cancels")
		"slow":
			return game.words("把推杆拉到头释放 · Q 或右键取消", "Haul the lever all the way over · Q or right-click cancels")
		"plug":
			return game.words("把插头拖到插座释放 · Q 或右键取消", "Drag the plug to the socket · Q or right-click cancels")
		"sling":
			return game.words("把水滴往后拉满，松手弹射 · Q 或右键取消", "Draw the droplet back, let go · Q or right-click cancels")
		"bleed":
			return game.words("把三个气栓往上拔出来，放气释放 · Q 或右键取消", "Draw all three plugs up and out · Q or right-click cancels")
		"button3":
			return game.words("点击按钮或按下显示的数字键 · Q 或右键取消", "Click the buttons or press their numbers · Q or right-click cancels")
		"pump":
			return game.words("把活塞往下压两次，压进油箱释放 · Q 或右键取消", "Ram the piston down twice · Q or right-click cancels")
		"slide":
			return game.words("鼠标上下滑动，往下才受力，越滑越快 · Q 或右键取消", "Slide up and down: only down drives it · Q or right-click cancels")
		"coord":
			return game.words("拖动两个滑条设定坐标，点会自己开过去 · Q 或右键取消", "Set both sliders to the numbers · Q or right-click cancels")
	return game.words("打开保险盖，长按红色按钮释放 · Q / 右键取消", "Throw the cover, hold the button · Q or right-click cancels")

func disarm() -> void:
	for u in up:
		if bool(u.arm) and str(u.phase) == "work":
			u.rig.release()
			game.audio.mech("panel_fly", -4.0, 1.25)
			game.audio.mech("lever_slip", -4.0)
			leave(u)

func run(u: Dictionary, delta: float) -> void:
	var rig: Node2D = u.rig
	var o: Dictionary = rig.ops[0]
	var type: String = u.type
	u.clock = float(u.clock) + delta
	if bool(u.arm):
		fit_arm(u)
	match str(u.phase):
		"work":
			u.reveal = minf(1.0, float(u.reveal) + delta / REVEAL)
			if bool(u.arm) and rig.held and float(o.lid) >= 1.0:
				rig.auto = true  # pressed once, it goes home under its own spring
			if not rig.held and not in_motion(type, o) and not rig.auto and not (bool(u.arm) and (game.dock.hover_id == "ult" or over_plate(rig.to_global(rig.mouse)))):
				u.left = float(u.left) - delta
			rig.rig_left = maxf(0.0, float(u.left)) / float(Machines.WINDOW[type])
			if type == "knife" and bool(o.taut) and not bool(u.struck):
				u.struck = true
				land_slash(rig)
			if rig.phase == "rig_done":
				finished(u, rig, o)
			elif float(u.left) <= 0.0 and not rig.held and not rig.auto:
				if not bool(u.arm) and int(sim.auto_ops) >= 1:
					auto_work(u, rig, o)
					return
				if not bool(u.arm):
					Machines.missed(sim, type)
				game.audio.mech("lever_slip", 0.0)
				game.audio.mech("lever_notch", -5.0, .8)
				leave(u)
		"linger":
			if float(u.clock) >= (ARM_LINGER if bool(u.arm) else LINGER):
				leave(u)
		"hold":
			# Kept turning by the core until the speed is spent.
			var goal: Vector2 = core() + HOLD_SPOT
			rig.position = rig.position.lerp(goal, 1.0 - exp(-delta * 7.0))
			rig.rotation = lerp_angle(rig.rotation, 0.0, 1.0 - exp(-delta * 7.0))
			rig.scale = rig.scale.lerp(Vector2.ONE * HOLD_SIZE, 1.0 - exp(-delta * 7.0))
			if float(sim.fly_t) <= 0.0:
				game.audio.mech("lever_slip", -6.0)
				leave(u)
		"leave":
			u.reveal = maxf(0.0, float(u.reveal) - delta / REVEAL)
			if float(u.reveal) <= 0.0:
				drop(u)
				return
	var shown: float = float(u.reveal)
	var ease_k: float = 1.0 - pow(1.0 - shown, 3.0)
	if str(u.phase) != "hold":
		rig.scale = Vector2.ONE * float(u.size) * lerpf(.82, 1.0, ease_k)
	var fade: float = clampf(ease_k * 2.0 - 1.0, 0.0, 1.0) if bool(u.arm) else ease_k  # on the way out it is still only the keycap
	rig.mat.set_shader_parameter("fade", fade)
	rig.rig_fade = fade
	rig.marks.modulate.a = fade

func gear_amount() -> float:
	var most: float = 0.0
	for u in up:
		most = maxf(most, u.rig.gear_amount)
	return most

func jet_amount() -> float:
	var most: float = 0.0
	for u in up:
		most = maxf(most, u.rig.jet_amount)
	return most

func spin_amount() -> float:
	var most: float = 0.0
	for u in up:
		most = maxf(most, u.rig.spin_amount)
	return most

func hum() -> float:
	return .4 if float(sim.fly_t) > 0.0 and live() else 0.0

func in_motion(type: String, o: Dictionary) -> bool:
	# A blow on its way down, or a cut already through, is not cut off by the clock.
	return (type == "hammer" and float(o.lift_v) > .5) or (type == "knife" and bool(o.cut))

func finished(u: Dictionary, rig: Node2D, o: Dictionary) -> void:
	var type: String = u.type
	u.phase = "linger"
	u.clock = 0.0
	if bool(u.arm):
		sim.machine_used[type] = Machines.uses(sim, type) + 1
		punch(.9, .4)
		game.audio.mech("lever_slam", -1.0, .66)  # the ultimate's own sound has the floor
		game.audio.mech("launch_go", 2.0)
		game.fire_ultimate_at(u.aim)
		return
	Machines.worked(sim, type)
	game.dock.flash("rig_" + type)
	# By hand: the full effect, and the machine says so (a charge ring closing on it, a harder kick).
	field.add_feedback("power_up", rig.position, 0, 30.0, 1.0)
	game.audio.mech("latch_click", -2.0, 1.2)
	match type:
		"cord":
			Machines.spin_up(sim)
			u.phase = "hold"
			punch(.45, .2)
		"hammer":
			land_quake(rig, Machines.stun_for(sim, float(o.fell)))

func auto_work(u: Dictionary, rig: Node2D, o: Dictionary) -> void:
	# Its window ran out with no hand on it: it goes off by itself at AUTO_POWER (TODO 379).
	var type: String = u.type
	u.phase = "linger"
	u.clock = 0.0
	Machines.worked(sim, type)
	sim.machine_power = sim.AUTO_POWER
	field.add_wave(rig.position, 28.0, .8)
	game.audio.mech("lever_notch", -3.0, 1.0)
	match type:
		"cord":
			Machines.spin_up(sim)
			u.phase = "hold"
			punch(.2, .1)
		"hammer":
			land_quake(rig, Machines.stun_for(sim, .5) * sim.AUTO_POWER)
		"knife":
			if not bool(u.struck):
				u.struck = true
				land_slash(rig)
	sim.machine_power = 1.0

func leave(u: Dictionary) -> void:
	u.phase = "leave"
	u.clock = 0.0

func drop(u: Dictionary) -> void:
	u.rig.queue_free()
	up.erase(u)

func punch(amount: float, shake_more: float) -> void:
	field.punch = maxf(field.punch, amount)
	field.trauma = minf(.8, field.trauma + shake_more)

# --- what they do, seen ---

func land_quake(rig: Node2D, seconds: float) -> void:
	Machines.quake(sim, seconds)
	pinned = {"at": rig.position, "age": 0.0, "cracks": crack_map(rig.position)}
	field.add_wave(rig.position, 60.0, 1.3)
	punch(1.0, .5)
	game.hitstop = maxf(game.hitstop, .14)
	game.audio.mech("quake_boom", 5.0)
	game.audio.mech("lever_thunk", 0.0, .6)

func crack_map(at: Vector2) -> Array[PackedVector2Array]:
	# Branching fractures running out from the blow to the edge of the field.
	var out: Array[PackedVector2Array] = []
	var reach: float = field_reach()
	for i in range(CRACKS):
		walk_crack(out, at, i * TAU / CRACKS + randf_range(-.14, .14), reach * randf_range(.6, 1.0), 2)
	return out

func walk_crack(out: Array[PackedVector2Array], from: Vector2, heading: float, length: float, forks: int) -> void:
	var line := PackedVector2Array([from])
	var at: Vector2 = from
	var run: float = 0.0
	var way: float = heading
	while run < length:
		var step_len: float = randf_range(60.0, 150.0)
		way = heading + randf_range(-.55, .55)
		at += Vector2.from_angle(way) * step_len
		run += step_len
		line.append(at)
		if forks > 0 and randf() < .3:
			walk_crack(out, at, way + randf_range(.5, 1.0) * (1.0 if randf() < .5 else -1.0), (length - run) * .55, forks - 1)
	if line.size() >= 2:
		out.append(line)

func end_pin() -> void:
	game.audio.mech("lever_slip", -4.0, .8)
	pinned = {}

func land_slash(rig: Node2D) -> void:
	var way: Vector2 = Vector2.DOWN.rotated(rig.rotation)
	var from: Vector2 = rig.position
	var hit_count: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and Machines.on_line(e, from, way, Machines.slash_half(sim)) and hit_count < SHARD_TARGETS:
			hit_count += 1
			erase_seen(Vector2(e.pos), from + way * (Vector2(e.pos) - from).dot(way), float(e.get("radius", 20.0)))
	Machines.slash(sim, from, way)
	sliced = {"from": from, "way": way, "age": 0.0, "closed": false}
	spray(from, way)
	punch(1.0, .6)
	game.hitstop = maxf(game.hitstop, .12)
	game.audio.mech("slash_rip", 5.0)
	game.audio.mech("lever_slip", 0.0, .62)
	if hit_count > 0:
		game.audio.mech("slash_hit", 3.0)

func erase_seen(at: Vector2, foot: Vector2, radius: float) -> void:
	# What the crack takes goes into it: pulled in, drawn out to nothing, and every grain after it.
	erased.append([at, foot, radius, 0.0])
	marks_at.append([at, 0.0])
	shatter(at, 5, radius)
	for i in range(8 if field.reduced_effects else 22):
		motes.append([at + Vector2.from_angle(randf() * TAU) * radius * randf_range(.3, 1.5), foot, randf_range(0.0, .16), 0.0])

func close_cut() -> void:
	# The crack slams shut on what it took.
	sliced.closed = true
	spray(sliced.from, sliced.way)
	field.add_wave(sliced.from, 40.0, 1.0)
	punch(.8, .35)
	game.audio.mech("lever_thunk", 2.0, .66)
	game.audio.mech("slash_hit", 1.0, .7)

func spray(from: Vector2, way: Vector2) -> void:
	# Molten metal thrown off both lips of the cut along its whole length.
	var reach: float = field_reach()
	var count: int = 70 if field.reduced_effects else 240
	for i in range(count):
		var side: Vector2 = way.orthogonal() * (1.0 if randf() < .5 else -1.0)
		var at: Vector2 = from + way * randf_range(-reach, reach)
		flying.append([at, side * randf_range(200.0, 1500.0) + way * randf_range(-500.0, 500.0), randf_range(.25, .8)])

func shatter(at: Vector2, count: int, spread: float) -> void:
	for i in range(count):
		var d: Vector2 = Vector2.from_angle(randf() * TAU)
		shards.append([at + d * spread * .5, d * randf_range(160.0, 620.0), randf() * TAU, randf_range(-14.0, 14.0), randf_range(5.0, 15.0), randf_range(.4, .8)])

func age_fx(delta: float) -> void:
	for s in shocks:
		s[1] = float(s[1]) + delta
	shocks = shocks.filter(func(s): return float(s[1]) < SHOCK_LIFE)
	for m in marks_at:
		m[1] = float(m[1]) + delta
	marks_at = marks_at.filter(func(m): return float(m[1]) < MARK_LIFE)
	for b in blasts:
		b[1] = float(b[1]) + delta
	blasts = blasts.filter(func(b): return float(b[1]) < BLAST_LIFE)
	for e in erased:
		e[3] = float(e[3]) + delta
	erased = erased.filter(func(e): return float(e[3]) < ERASE_LIFE)
	for m in motes:
		m[3] = float(m[3]) + delta
	motes = motes.filter(func(m): return float(m[3]) < float(m[2]) + MOTE_LIFE)
	if not sliced.is_empty():
		sliced.age = float(sliced.age) + delta
		if float(sliced.age) >= SLASH_CLOSE and not bool(sliced.closed):
			close_cut()
		if float(sliced.age) >= SLASH_LIFE:
			sliced = {}
	if not pinned.is_empty():
		pinned.age = float(pinned.age) + delta
		if float(sim.quake_t) <= 0.0 and float(pinned.age) > .3:
			end_pin()
	for i in range(flying.size() - 1, -1, -1):
		var f: Array = flying[i]
		f[0] += f[1] * delta
		f[1] *= 1.0 - 3.2 * delta
		f[2] = float(f[2]) - delta
		if float(f[2]) <= 0.0:
			flying.remove_at(i)
	for i in range(shards.size() - 1, -1, -1):
		var b: Array = shards[i]
		b[0] += b[1] * delta
		b[1] *= 1.0 - 2.4 * delta
		b[2] = float(b[2]) + float(b[3]) * delta
		b[5] = float(b[5]) - delta
		if float(b[5]) <= 0.0:
			shards.remove_at(i)
	stage_picture()

func field_reach() -> float:
	return game.size.length() / game.field_zoom * 1.2

func pin_level() -> float:
	if pinned.is_empty():
		return 0.0
	# One flash: it cracks, and the field just stays pinned.
	return minf(float(pinned.age) / .06, 1.0) * (1.0 - smoothstep(PIN_HOLD, PIN_FLASH, float(pinned.age)))

func stage_picture() -> void:
	# The whole picture only bends while there is something to bend it.
	var shock_age: float = float(pinned.age) if not pinned.is_empty() else (float(shocks[-1][1]) if not shocks.is_empty() else -1.0)
	var bending: bool = not sliced.is_empty() or (not pinned.is_empty() and float(pinned.age) < SHOCK_LIFE) or not shocks.is_empty()
	picture.visible = bending and not field.reduced_effects
	back_copy.visible = picture.visible
	if not picture.visible:
		return
	var m: ShaderMaterial = picture.material
	var reach: float = field_reach()
	m.set_shader_parameter("zoom", field.global_scale.x)
	if sliced.is_empty():
		m.set_shader_parameter("cut_reach", 0.0)
	else:
		var age: float = sliced.age
		m.set_shader_parameter("cut_from", sliced.from)
		m.set_shader_parameter("cut_way", sliced.way)
		m.set_shader_parameter("cut_reach", reach * minf(age / SLASH_RUN, 1.0) + 300.0)
		m.set_shader_parameter("cut_gap", SLASH_GAP * smoothstep(0.0, .1, age) * (1.0 - smoothstep(.2, SLASH_LIFE - .1, age)))
		m.set_shader_parameter("cut_heat", exp(-age * 3.0))
	var t: float = shock_age / SHOCK_LIFE
	var at: Vector2 = pinned.at if not pinned.is_empty() else (shocks[-1][0] if not shocks.is_empty() else Vector2.ZERO)
	m.set_shader_parameter("shock_at", at)
	m.set_shader_parameter("shock_r", reach * (1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)))
	m.set_shader_parameter("shock_amp", 70.0 * pow(1.0 - clampf(t, 0.0, 1.0), 2.0) if shock_age >= 0.0 else 0.0)
	m.set_shader_parameter("pin", pin_level())

var burst_power: float = 1.0  # the next core burst's share (the code left to type itself: AUTO_POWER)

func core_burst() -> void:
	# The caught neutrino goes off in the core.
	var at: Vector2 = core()
	sim.machine_power = burst_power
	Machines.core_burst(sim)
	sim.machine_power = 1.0
	burst_power = 1.0
	blasts.append([at, 0.0])
	field.core_pulse = 1.0
	field.add_wave(at, 50.0, 1.2)
	punch(1.0, .5)
	game.hitstop = maxf(game.hitstop, .1)
	game.audio.mech("core_blast", 5.0)
	game.audio.mech("lever_thunk", 0.0, .66)
	for i in range(60 if field.reduced_effects else 200):
		var d: Vector2 = Vector2.from_angle(randf() * TAU)
		flying.append([at + d * 40.0, d * randf_range(300.0, 1500.0), randf_range(.3, .8)])

func draw_blasts() -> void:
	for b in blasts:
		var t: float = float(b[1]) / BLAST_LIFE
		var r: float = Machines.BURST_RADIUS * (1.0 - pow(1.0 - t, 3.0))
		var a: float = (1.0 - t) * (1.0 - t)
		fx.draw_circle(b[0], r, Color(field.ACCENT, .22 * a))
		fx.draw_circle(b[0], r * .45, Color(1.0, .96, .86, .5 * a))
		fx.draw_arc(b[0], r, 0.0, TAU, 96, Color(1.0, .96, .86, a), 26.0 * a + 2.0, true)
		fx.draw_arc(b[0], r * .78, 0.0, TAU, 96, Color(field.ACCENT, a * .7), 9.0 * a + 1.0, true)
		for i in range(16):
			var d: Vector2 = Vector2.from_angle(i * TAU / 16.0 + t)
			fx.draw_line(Vector2(b[0]) + d * r * .35, Vector2(b[0]) + d * r * (1.0 + .18 * (1.0 - t)), Color(1.0, .92, .72, a * .8), 4.0 * a + 1.0, true)

func draw_fx() -> void:
	draw_blasts()
	draw_cut()
	draw_erased()
	draw_pin()
	for s in shocks:
		var t: float = float(s[1]) / SHOCK_LIFE
		var radius: float = field_reach() * (1.0 - pow(1.0 - t, 3.0))
		var a: float = (1.0 - t) * (1.0 - t)
		fx.draw_arc(s[0], radius, 0.0, TAU, 96, Color(field.ACCENT, a), 34.0 * a + 2.0, true)
		fx.draw_arc(s[0], radius * .8, 0.0, TAU, 96, Color(1.0, .96, .86, a * .5), 10.0 * a + 1.0, true)
	for f in flying:
		var a: float = clampf(float(f[2]) / .25, 0.0, 1.0)
		fx.draw_line(f[0], f[0] - Vector2(f[1]) * .03, Color(1.0, .78, .36, a), 2.4, true)
	for b in shards:
		var a: float = clampf(float(b[5]) / .3, 0.0, 1.0)
		var size_px: float = b[4]
		var d: Vector2 = Vector2.from_angle(b[2]) * size_px
		var c: Vector2 = b[0]
		fx.draw_colored_polygon(PackedVector2Array([c + d, c + d.orthogonal() * .55, c - d * .8]), Color(1.0, .9, .7, a))

func draw_cut() -> void:
	if sliced.is_empty():
		return
	# The bare stroke, before the cut opens, and the scar it leaves.
	var age: float = sliced.age
	var k: float = 1.0 - age / SLASH_LIFE
	var from: Vector2 = sliced.from
	var way: Vector2 = sliced.way
	var run: float = field_reach() * minf(age / SLASH_RUN, 1.0)
	var side: Vector2 = way.orthogonal()
	if field.reduced_effects:
		fx.draw_line(from - way * run, from + way * run, Color(field.ACCENT, k), 8.0 * k + 1.0, true)
	for i in range(2):
		# Two afterimages of the blade, falling away from the cut.
		var off: Vector2 = side * (1.0 if i == 0 else -1.0) * age * 420.0
		fx.draw_line(from + off - way * run, from + off + way * run, Color(field.ACCENT, .4 * k * k), 3.0, true)
	for m in marks_at:
		# A short cross-cut on each thing the blade went through.
		var t: float = float(m[1]) / MARK_LIFE
		var d: Vector2 = side * (40.0 + t * 90.0)
		fx.draw_line(Vector2(m[0]) - d, Vector2(m[0]) + d, Color(1.0, .96, .86, 1.0 - t), 6.0 * (1.0 - t) + 1.0, true)

func draw_erased() -> void:
	for e in erased:
		var t: float = float(e[3]) / ERASE_LIFE
		var pull: float = t * t * t
		var at: Vector2 = Vector2(e[0]).lerp(e[1], pull)
		var r: float = float(e[2]) * (1.5 - 1.3 * pull)
		var a: float = 1.0 - t * t
		# A ring closing on it, its body stretched thin toward the crack, then a flare where it went in.
		fx.draw_arc(at, r * (2.6 - 2.0 * t), 0.0, TAU, 32, Color(1.0, .96, .86, a), 3.0, true)
		fx.draw_circle(at, r * .8, Color(1.0, .9, .7, a))
		fx.draw_line(at, e[1], Color(field.ACCENT, a * .8), r * .7 + 2.0, true)
		fx.draw_line(at, e[1], Color(1.0, .96, .86, a), 3.0, true)
		if t > .6:
			var flare: float = (t - .6) / .4
			var across: Vector2 = (Vector2(e[1]) - Vector2(e[0])).normalized().orthogonal() * (20.0 + 90.0 * flare)
			fx.draw_line(Vector2(e[1]) - across, Vector2(e[1]) + across, Color(1.0, .96, .86, 1.0 - flare), 5.0, true)
	for m in motes:
		var u: float = (float(m[3]) - float(m[2])) / MOTE_LIFE
		if u <= 0.0:
			continue
		var head: Vector2 = Vector2(m[0]).lerp(m[1], u * u * u)
		var tail: Vector2 = Vector2(m[0]).lerp(m[1], pow(maxf(0.0, u - .12), 3.0))
		fx.draw_line(tail, head, Color(1.0, .86, .55, 1.0 - u * .4), 2.4, true)

func draw_pin() -> void:
	if pinned.is_empty() or pin_level() <= 0.0:
		return
	var level: float = pin_level()
	var spread: float = minf(float(pinned.age) / .12, 1.0)
	for line in pinned.cracks:
		var last: int = maxi(2, ceili(line.size() * spread))
		var run: PackedVector2Array = line.slice(0, last)
		fx.draw_polyline(run, Color(field.ACCENT, .28 * level), 7.0, true)
		fx.draw_polyline(run, Color(1.0, .92, .72, .9 * level), 2.0, true)

# --- the hand ---

# Keyboard operates the same three labelled buttons as the mouse. Only the
# active prime launcher consumes these keys, leaving battle skills unchanged otherwise.
func prime_key(key: int) -> bool:
	if key not in [KEY_2, KEY_3, KEY_5, KEY_7, KEY_KP_2, KEY_KP_3, KEY_KP_5, KEY_KP_7] or not live():
		return false
	for u in up:
		if not bool(u.arm) or str(u.type) != "button3" or str(u.phase) != "work":
			continue
		var rig: Node2D = u.rig
		if rig.phase != "work" or rig.ops.is_empty():
			return true
		var digit := 2 if key in [KEY_2, KEY_KP_2] else 3 if key in [KEY_3, KEY_KP_3] else 5 if key in [KEY_5, KEY_KP_5] else 7
		var o: Dictionary = rig.ops[0]
		var index: int = (o.get("prime_labels", [2, 3, 5]) as Array).find(digit)
		if index < 0:
			return true
		if not bool(o.wanted[index]):
			o.push[index] = 1.0
			o.wanted[index] = true
			rig.clunk()
			game.audio.mech("lever_thunk", -2.0, .9 + index * .08)
		return true
	return false


func press(screen: Vector2) -> bool:
	if not live():
		return false
	var on_plate: bool = over_plate(screen)  # the launcher's panel covers what is under it
	for i in range(up.size() - 1, -1, -1):
		var rig: Node2D = up[i].rig
		if str(up[i].phase) != "work" or float(up[i].reveal) < .6 or (on_plate and not bool(up[i].arm)):
			continue
		rig.press(screen)
		if rig.held:
			return true
	return false

func drag(screen: Vector2) -> void:
	for u in up:
		u.rig.drag(screen)

func release() -> void:
	for u in up:
		u.rig.release()
