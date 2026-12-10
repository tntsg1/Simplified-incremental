extends Node2D
# Core Siege: a level with no guns but the core. Two strings of arrows come up over it, each one an
# attack; the first key picks which, each right key after slams one more part of that attack's own
# hardware onto the core, a wrong one throws them all back off and the pick is open again, and the
# last key fires it. One card is always dealt to fit the field. Clean strings climb the overload,
# three tiers of it; a wrong key drops a tier. After each string, two gold keys inside a second
# make the shot a bonus; they are only a chance, the shot goes off at once either way. The next two
# strings come up as soon as a string is done: a hand faster than the weapon keys the next one while
# it fires, and that one waits its turn, built and fired the moment the core is free (one at most).
# The gold keys sit in a row under the two strings; their first key is a third way, so taking them
# or going straight on to a string is the player's choice. Every form is its own machine with one part to a key. A part not yet on
# stands as a faint outline; only the ring gun keeps core_cannon.gd's loose segments.
const LOOSE := 34.0
const STIFF := 1400.0
const DAMP := 30.0
const OPEN_TIME := .2
const REST := .22  # between one attack folding away and the next string
const CODE_OVER := 250.0
const CODE_GAP := 46.0
const SLAM := 70.0  # how far a part comes in from when its key goes down
const GHOST := .3  # the outline of what is still to come
const FORMS := {"ring": 5, "lance": 5, "blades": 3, "swarm": 4, "gravity": 6, "orbit": 7, "ram": 4, "spike": 5, "net": 5, "phantom": 6, "prism": 5, "rewind": 6, "chakram": 5, "needles": 6, "fissure": 5, "flame": 5, "crawler": 5}
const ORDER := ["ring", "lance", "blades", "swarm", "gravity", "orbit", "ram", "spike", "net", "phantom", "prism", "rewind", "chakram", "needles", "fissure", "flame", "crawler"]
const CHARGE := {"ring": .35, "lance": .34, "ram": .7, "swarm": .32, "gravity": .22, "prism": .7, "spike": .45, "needles": .5, "flame": .35, "chakram": .5}
const FIRE := {"ring": .5, "lance": .55, "blades": 1.0, "swarm": 1.5, "gravity": 1.9, "orbit": 1.5, "ram": 1.05, "spike": 1.6, "net": .85, "phantom": .45, "prism": 1.4, "rewind": 1.7, "chakram": 1.3, "needles": 2.3, "fissure": 1.3, "flame": 1.8, "crawler": .8}
const START := ["ring", "swarm", "gravity", "lance", "spike", "ram"]  # the hand a siege opens with
const SINGLE := ["lance", "ram", "spike", "phantom", "chakram"]  # what finishes a hard one; the rest are blasts
const CARD_SIDE := 200.0  # how far either string stands off the middle
const NEAR_HARD := 450.0  # a hard one this close to the core calls for a single-target card
const CROWD := 25  # this many small ones call for a blast
const GUARD_REACH := 150.0  # the core's own shock, for what gets right up to it
const GUARD_GAP := 3.0
const TIER_STEP := 2  # clean strings to a tier
const TIER_HARD := [.3, .45, .6, .75]  # what a blast takes off a hard one, by tier: the single-target attacks finish them
const TIER_MUFFLE := [.55, .35, .15, 0.0]  # how closed the music is, by tier
const TIER_RING := 76.0
const BONUS_TIME := 1.5
const BONUS_KEYS := 2
const SHOW_SLOW := .6  # seconds the field runs at a fifth of its speed after each string fires
const GOLD_BELOW := 72.0  # how far under the strings the gold keys sit
const FOLD_TIME := .14
const PERKS := ["less", "focus", "hunter", "quick", "steady", "bonus_time", "guard", "mend"]  # what a card can give besides a new attack
const PICK_SIDE := 430.0
const PICK_KEYS := {2: 0, 0: 1, 3: 2}  # left, up, right: the three cards
const CHAKRAM_HOPS := [5, 9]
const NEEDLE_SPEED := 1300.0
const FISSURE_LENGTH := 720.0
const FLAME_REACH := 470.0
const FLAME_HALF := .42  # half the cone
const FLAME_SWEEP := .9
const PATCH_LIFE := 3.5
const CRAWLERS := [8, 16]
const CHAKRAM_SPEED := 1050.0
const CHAKRAM_LOOK := 1.3  # drawn this size in flight
const CHAKRAM_PULL := 4200.0  # how hard it is hauled round onto its next mark: a heavy thing turns wide
const FISSURE_GRAIN := 18.0
const FISSURE_SPEED := 1500.0  # how fast a crack runs out
const SCAR_LIFE := 2.4  # a crack cools and settles over this long once it has run
const SCORCH_LIFE := 2.5
const GLASS_LIFE := 1.0  # a shard of space, out and back into its rift
const FLAME_NOZZLE := 250.0  # the plasma torch's emitter, off the core
const PLASMA_FOLD := .42  # the torch takes itself apart this long, the others fold in FOLD_TIME
const CYAN := Color(.45, .9, 1.0)
const LOTUS_PETALS := 8
const LOTUS_BLOOM := .3
const LOTUS_HOLD := .25
const GATLING := .52  # of the needle storm's run spent hosing, before the lotus
const CRAWL_SPEED := 290.0
const CRAWL_TURN := 6.5
const CRAWL_GRAVITY := 1700.0
const CRAWL_POUNCE := 130.0
const LEGS := [.6, 1.5, 2.45, -.6, -1.5, -2.45]  # a spider mine's legs off its heading: left front to back, right front to back
const LEG_SET := [0, 1, 0, 1, 0, 1]  # which three step together
const FULL_EXTRA := {"ring": .5, "orbit": .9, "spike": .5, "prism": 1.1, "rewind": 2.0}  # seconds a full form runs on
const FULL_SPIKES := 3
const SPIKE_GAP := .22  # seconds between a full volley's spikes
const REWIND_HOLD := 2.0  # a full rewind stops the field this long before it snaps
const LINES := {"ring": "释放环形冲击波，清除核心周围的敌人。", "lance": "发射高能激光，贯穿直线上的敌人，可一击击败精英。", "blades": "飞刃绕核心高速旋转，切割沿途敌人。", "swarm": "一次发射 28 枚小型追踪导弹，自动锁定敌人。", "gravity": "制造一个小型黑洞，将附近的敌人吸入中心后引爆。", "orbit": "呼叫轰炸支援，向战场连续投下 7 发重型炮弹。",
	"ram": "核心携带反物质钻头向前冲刺，贯穿沿途敌人，可一击击败精英。", "spike": "从高空落下一枚巨型钢钉，直接贯穿高防御敌人。", "net": "展开一张巨大的切割网，向中心收缩并切割网内敌人。", "phantom": "生成 6 座自动炮台，持续 10 秒，优先攻击精英敌人。", "prism": "发射 7 道高能光束，呈扇形扫过半个屏幕。", "rewind": "让全场敌人倒退，回溯结束时再发动一次重击。",
	"chakram": "释放高速旋转的光轮，在精英敌人之间连续弹射 5 次。", "needles": "展开环形机炮，向四周连续喷射钢针，形成覆盖全场的螺旋弹幕。", "fissure": "从核心向外撕开 5 道时空裂缝，沿途不断迸射空间碎片。", "flame": "喷射等离子束，横扫前方扇形区域，灼烧天体并留下电离云。", "crawler": "释放 8 枚自动追踪雷，跳向附近的敌群并引爆。"}
const TIPS := {"pick": "按下其中一串的第一个方向键，即可选择该武器。完成整串输入后自动开火。", "bonus": "金色箭头可以跳过。及时完成输入，可以提高本次攻击的伤害。", "tier": "连续正确输入可以提升过载等级。达到第 3 档后，武器将切换为满档形态。",
	"counter": "在敌人完成蓄力前输入全部红色箭头，即可打断它的攻击。", "elite": "精英敌人受到的范围伤害只有 30%。使用单体攻击可以一击击败。"}
const TIP_TIME := 4.5
const HEAT_STEP := 25.0  # seconds held at full overload for each step the field grows fiercer
const NAMES := {"ring": "环形炮", "lance": "激光炮", "blades": "星环飞刃", "swarm": "蜂巢集束导弹", "gravity": "引力坍缩井", "orbit": "高维度轰炸请求", "ram": "反物质湮灭钻头", "spike": "判罚之钉", "net": "维度折叠逻辑网", "phantom": "量子不确定性炮台", "prism": "弦震荡透镜", "rewind": "逆熵", "chakram": "永恒光轮", "needles": "佛怒钢莲", "fissure": "撕裂宇宙膜", "flame": "星炬", "crawler": "自动机"}
const LANCE_WIDE := 62.0  # half the beam
const LANCE_MUZZLE := 462.0
const LANCE_TRACK := .3  # seconds between looks for the thickest line
const LANCE_REACH := 1500.0
const LANCE_TRIES := 36
const LANCE_SHOCK := 240.0  # how far either side of the beam its shock clears
const HARD_PULL := 4  # a hard one counts this many when picking a line
const BLADE_OUT := 280.0
const BLADE_SPIN := 15.0
const BLADE_REACH := 74.0
const HEX := 23.0  # one cell of the hive, centre to corner
const HIVE_AT := 172.0
const HIVE_CELLS := 7
const BEE_RING := 330.0  # where the swarm circles before it goes
const SWARM_BLAST := 92.0
const ORBIT_RING := 150.0
const ORBIT_GAP := .12
const ORBIT_FALL := .5
const DRILL_RUN := 440.0
const DRILL_HIT := .26  # how far through the fire the run ends in the wall
const DRILL_WIDE := 92.0
const DRILL_TIP := 430.0
const DRILL_BLAST := 300.0
const VIEW_TOP := 150.0  # screen pixels taken by the bars, kept clear of what goes out on the field
const VIEW_BOTTOM := 200.0
const WELL_RANGE := 640.0
const WELL_REACH := 470.0
const WELL_BLAST := 340.0
const WELL_FALL := .72  # how far through the fire it collapses
const SPIKE_LEAN := .95  # the launcher leans this far off straight up, clear of the arrows
const SPIKE_LOCK := .62  # how far through the fire it comes down
const SPIKE_FALL := .07  # of the fire, from the top of the screen to the ground
const SPIKE_TIP := 420.0
const SPIKE_BLAST := 160.0  # what the spike itself flattens where it lands
const SPIKE_RING := 380.0  # how far the shock off the landing runs
const NAIL_LIFE := 3.0
const NET_OUT := 430.0
const NET_IN := 60.0
const PHANTOM_LIFE := 10.0
const PHANTOM_GAP := .22
const PHANTOM_DOCK := 132.0
const PHANTOM_OUT := 330.0
const PHANTOM_RANGE := 760.0
const PHANTOM_POP := 140.0
const PHANTOM_SPLASH := 80.0
const PRISM_RAYS := 7
const PRISM_SPREAD := .3  # half the fan
const PRISM_SWEEP := 1.1  # how far the fan turns either side of the aim
const PRISM_WIDE := 30.0
const PRISM_EXIT := 300.0
const REWIND_SHARE := .45  # of an enemy's whole path, each second, while the clock runs back
const REWIND_SNAP := .92  # how far through the fire time snaps forward again
const BOOM_LIFE := .45
const SHOT_LIFE := .14
const SPARK_LIFE := .35

var game: Control
var sim: RefCounted
var field: Node2D
var rigs: Node2D
var light: Node2D
var code_fx: Node2D
var on: bool = false
var form: String = ""
var phase: String = ""  # work, charge, fire, fold, rest
var clock: float = 0.0
var code: Array = []
var code_at: int = 0
var code_press: float = 0.0
var code_shake: float = 0.0
var unfold: float = 0.0
var angle: float = 0.0
var aim: float = 0.0
var aim_goal: float = 0.0
var aim_clock: float = 0.0
var seat: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var seat_v: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var seated: Array[bool] = [false, false, false, false, false, false, false]
var landed: Array[bool] = [false, false, false, false, false, false, false]
var flash: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var parts: Dictionary = {}  # form: [{fills, edge, edges?, lines, strip, mid}], one to a key
var cut: Dictionary = {}  # what this pass has already been through
var struck: bool = false
var queue: Array = []  # forms to come first, for the tests
var missiles: Array[Dictionary] = []  # the swarm's bees: {kind, pos, vel, wait, t, trail, goal, target, ...}
var strikes: Array[Dictionary] = []  # {pos, t, hit}
var booms: Array[Dictionary] = []  # {pos, r, age}
var pods: Array[Dictionary] = []  # {pos, from, land, life, due, kick, face}
var shots: Array[Dictionary] = []  # {from, to, age}
var sparks: Array[Dictionary] = []  # {pos, vel, age, life}
var drops: Array[Dictionary] = []  # spikes on their way down: {prey, at, tilt, lock, struck}
var encore: int = 0  # runs still to come in this shot (the full drill goes twice)
var wells: Array = []  # where the black is: one, two when full
var snap_heard: bool = false
var chakram: Dictionary = {}  # the ring in flight: {pos, from, targets, hop, t, back}
var needles: Array[Dictionary] = []  # {pos, vel, life}
var fissures: Array[Dictionary] = []  # {way, points, grow, columns: [{pos, at, done}]}
var flames: Array[Dictionary] = []  # flame puffs: {pos, vel, age, life, size}
var patches: Array[Dictionary] = []  # burning ground: {pos, life, burnt}
var crawlers: Array[Dictionary] = []  # {pos, goal, target, t, life, child}
var needle_clock: float = 0.0
var smoke: Array[Dictionary] = []  # {pos, vel, age, life, size, dark}
var rubble: Array[Dictionary] = []  # clods thrown up: {pos, vel, z, vz, rot, spin, age, shape}
var scorches: Array[Dictionary] = []  # {pos, age, r}
var bursts: Array[Dictionary] = []  # flashes: {pos, age, r, life}
var slashes: Array[Dictionary] = []  # the chakram's cuts: {pos, angle, age, life}
var muzzles: Array[Dictionary] = []  # the gatling's flashes and the needles' sparks: {pos, angle, age}
var casings: Array[Dictionary] = []  # {pos, vel, z, vz, rot, spin, age}
var lotus: Array[Dictionary] = []  # needles opening round the core: {off, angle, layer, delay, fired}
var lotus_clock: float = 0.0
var lotus_opened: bool = false
var lotus_aim: float = 0.0
var lotus_layers: int = 1
var barrel_kick: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var next_barrel: int = 0
var shots_fired: int = 0
var needle_heat: float = 0.0
var arcs: Array[Dictionary] = []  # plasma lightning: {a, b, age, life, seed}
var nails: Array[Dictionary] = []  # {pos, tilt, age}: spent spikes left standing where they went in
var spin: float = 0.0  # the drill's flutes
var spin_rate: float = 0.0
var drill_run: float = DRILL_RUN
var drill_tip: Vector2 = Vector2.ZERO
var tugged: Dictionary = {}  # enemy id: true, while the well has it off its line
var rewound: Dictionary = {}  # enemy id: where it stood when the clock turned back
var claims: Dictionary = {}  # enemy id: bees on their way to it
var quiet: float = 0.0  # until a small hit may sound again
var ray_prev: Array = []  # each prism ray's way last frame, so a fast sweep misses nothing
var card_fx: Node2D  # the second string's keys; code_fx shows the first
var gold_fx: Node2D  # the gold row under them
var bed: Node2D  # over the effects, under the keys: the hints and the gold row's dark bed
var pool: Array = []  # what can be dealt
var cards: Array = []  # the two strings up: {form, code}
var picked: int = -1  # which one the first key took, -1 while both are open
var card_fade: float = 0.0  # the string not taken, going
var last_form: String = ""
var tier: int = 0
var streak: int = 0  # clean strings since the tier last changed
var clean: bool = true  # no wrong key in this string
var tier_flash: Array[float] = [0.0, 0.0, 0.0]
var broke: int = -1  # the segment that last broke
var break_flash: float = 0.0
var shot_tier: int = 0  # the tier this shot went off at
var bonus: bool = false  # this shot has its bonus
var bonus_code: Array = []
var bonus_at: int = 0
var bonus_open: bool = false  # the gold keys are up, under the next strings
var bonus_clock: float = 0.0
var bonus_for: String = ""  # core (the shot on the core) or queued (the one waiting)
var typing_form: String = ""  # the attack whose string is being keyed
var on_core: bool = false  # the string being keyed builds on the core (it was free when picked)
var queued: Dictionary = {}  # a string done while the core was busy: {form, bonus}
var auto_fire: bool = false  # a queued attack just snapped on: it fires as soon as it is all there
var guard_clock: float = 0.0
var seen_wave: int = 0
var fire_len: float = 1.0  # this shot's length, longer for some full forms
var icons: Dictionary = {}  # form: {poses, scale, middle}, the small picture over its string
var pick_layer: Node2D  # the pick of three, over everything
var boss: Node2D  # the enemy cores (siege_boss.gd)
var hit_from: Vector2 = Vector2.INF  # where the blast now landing went off, for which side of an enemy core it hits
var shot_id: int = 0  # counts shots, so a blast's many pieces hurt an enemy core once
var bosses_down: int = 0
var ending: String = ""  # fallen (the revive offered), result
var won: bool = false
var revived: bool = false
var end_clock: float = 0.0
var end_lines: Array = []  # the result's lines: [text, colour]
var started_at: float = 0.0
var kills_at: int = 0
var top_tier: int = 0
var bonus_tries: int = 0
var bonus_hits: int = 0
var run_glow: int = 0
var tip: String = ""  # the hint up now, shown once ever
var tip_clock: float = 0.0
var full_held: float = 0.0  # seconds at full overload without a slip
var picking: bool = false
var offer: Array = []  # the three cards: {kind, form?}
var chosen: int = -1
# The pick by mouse (TODO 373): the card under the cursor lifts and its arrow lights; a click takes
# it, the same as its arrow key. Taking a card plays PICK_LEN: the other two break apart, the
# chosen one flies onto the core and slams home (PICK_HIT) with a flash, rings and a jolt.
const PICK_LEN := 1.25
const PICK_FLY := .14
const PICK_HIT := .58
var pick_hover: int = -1
var pick_hover_t: Array[float] = [0.0, 0.0, 0.0]
var pick_hit_done: bool = false
var pick_mouse: Vector2 = Vector2(-99999, -99999)  # tests: stands in for the cursor
var pick_clock: float = 0.0
var fewer: Dictionary = {}  # form: keys taken off its string
var focus: Dictionary = {}  # form: how much further it reaches
var hard_bonus: float = 0.0
var tier_step: int = TIER_STEP
var steady: bool = false
var bonus_time: float = BONUS_TIME
var guard_reach: float = GUARD_REACH
var guard_gap: float = GUARD_GAP
var practice: bool = false  # the practice room: one weapon locked, the controls down the left, no end
var practice_form: String = "ring"
var practice_god: bool = true
var practice_flow: int = 1  # enemies: 0 none, 1 usual, 2 a flood
var practice_panel: Control
var practice_rows: Dictionary = {}  # id: Button
var practice_shown: String = ""  # what the panel last showed picked, so it only repaints on a change

func setup(owner_game: Control) -> void:
	game = owner_game
	sim = game.sim
	field = game.field
	rigs = game.rigs
	light = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = add
	light.draw.connect(draw_light)
	add_child(light)
	bed = Node2D.new()
	bed.draw.connect(func():
		draw_cards()
		draw_gold_bed()
		draw_tip())
	add_child(bed)
	code_fx = keys_node()
	card_fx = keys_node()
	gold_fx = keys_node()
	gold_fx.scale = Vector2.ONE * 1.15
	boss = preload("res://scripts/siege_boss.gd").new()
	add_child(boss)
	boss.setup(self)
	pick_layer = Node2D.new()
	pick_layer.draw.connect(func():
		draw_pick()
		draw_end())
	add_child(pick_layer)
	visible = false
	build_parts()
	for f in ORDER:
		icons[f] = icon_of(f)

func keys_node() -> Node2D:
	var node := Node2D.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/machine_fx.gdshader")
	mat.set_shader_parameter("mode", 2)
	node.material = mat
	node.draw.connect(func(): node.draw_rect(Rect2(-210.0, -60.0, 420.0, 120.0), Color.WHITE))
	add_child(node)
	node.visible = false
	return node

# --- each form's own hardware ---

func closed(points: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = points.duplicate()
	out.append(points[0])
	return out

func plate(points: Array, lines: Array = []) -> Dictionary:
	var body := PackedVector2Array(points)
	var middle := Vector2.ZERO
	for point in points:
		middle += point
	return {"fills": [body], "edge": closed(body), "lines": lines, "strip": PackedVector2Array([body[0], body[1]]), "mid": middle / points.size()}

func section(x0: float, x1: float, h0: float, h1: float, bevel: float, ribs: int) -> Dictionary:
	# A length of barrel along +x.
	var lines: Array = []
	for k in range(ribs):
		var x: float = lerpf(x0 + 12.0, x1 - 12.0, (k + .5) / ribs)
		var h: float = lerpf(h0, h1, (x - x0) / (x1 - x0)) - 7.0
		lines.append(PackedVector2Array([Vector2(x, -h), Vector2(x, h)]))
	var part: Dictionary = plate([Vector2(x0, -h0 + bevel), Vector2(x0 + bevel, -h0), Vector2(x1 - bevel, -h1), Vector2(x1, -h1 + bevel), Vector2(x1, h1 - bevel), Vector2(x1 - bevel, h1), Vector2(x0 + bevel, h0), Vector2(x0, h0 - bevel)], lines)
	part.strip = PackedVector2Array([Vector2(x0 + 6.0, 0.0), Vector2(x1 - 6.0, 0.0)])
	return part

func blade() -> Dictionary:
	# A sickle, swept back from its root at the hub. Too thin and curved to fill whole: it goes in slices.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in range(13):
		var t: float = k / 12.0
		var at: float = t * 1.9
		var r: float = lerpf(66.0, 300.0, pow(t, .8))
		outer.append(Vector2.from_angle(at) * r)
		inner.append(Vector2.from_angle(at - .18 * (1.0 - t)) * (r - 78.0 * sin(minf(t * 1.25, 1.0) * PI * .5) * (1.0 - t * t) - 6.0))
	var fills: Array = []
	for k in range(12):
		fills.append(PackedVector2Array([outer[k], outer[k + 1], inner[k + 1], inner[k]]))
	var body := PackedVector2Array(outer)
	inner.reverse()
	body.append_array(inner)
	return {"fills": fills, "edge": closed(body), "lines": [], "strip": outer, "mid": outer[8]}

func ring_of(points: int, radius: float, from: float, to: float, at: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(points + 1):
		out.append(at + Vector2.from_angle(lerpf(from, to, float(k) / points)) * radius)
	return out

func hexagon(at: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(6):
		out.append(at + Vector2.from_angle(k * TAU / 6.0) * radius)
	return out

func pod(radius: float) -> Dictionary:
	# A phase turret: a hex body, a ring for the mount, two barrels.
	var part: Dictionary = plate(Array(hexagon(Vector2.ZERO, radius)), [closed(hexagon(Vector2.ZERO, radius * .55))])
	part.strip = ring_of(12, radius * .28, 0.0, TAU)
	part.mid = Vector2.ZERO
	for side in [-1.0, 1.0]:
		part.lines.append(PackedVector2Array([Vector2(radius * .45, side * 7.0), Vector2(radius * 1.65, side * 7.0)]))
	return part

func net_pod(radius: float) -> Dictionary:
	var body: PackedVector2Array = ring_of(5, radius, 0.0, TAU * 5.0 / 6.0)
	var part: Dictionary = plate(Array(body), [closed(ring_of(5, radius * .55, 0.0, TAU * 5.0 / 6.0))])
	part.strip = closed(ring_of(5, radius * .3, 0.0, TAU * 5.0 / 6.0))
	part.mid = Vector2.ZERO
	return part

func hive() -> Dictionary:
	# Seven cells, one in the middle and six round it: one comb of the hive.
	var fills: Array = []
	var edges: Array = []
	var lines: Array = []
	var cells: Array = []
	for k in range(HIVE_CELLS):
		var at := Vector2(HIVE_AT, 0.0)
		if k > 0:
			at += Vector2.from_angle(PI / 6.0 + (k - 1) * TAU / 6.0) * HEX * sqrt(3.0)
		cells.append(at)
		var cell: PackedVector2Array = hexagon(at, HEX - 2.5)
		fills.append(cell)
		edges.append(closed(cell))
		lines.append(closed(hexagon(at, HEX * .46)))
	return {"fills": fills, "edge": edges[0], "edges": edges, "lines": lines, "strip": closed(hexagon(cells[0], HEX * .46)), "mid": cells[0], "cells": cells}

func drill() -> Array:
	# Motor, gear collar, fluted shaft, carbide tip: the drill, from the core out.
	var motor: Dictionary = section(62.0, 152.0, 50.0, 44.0, 12.0, 0)
	for k in range(4):
		var x: float = 80.0 + k * 16.0
		motor.lines.append(PackedVector2Array([Vector2(x, -32.0), Vector2(x + 8.0, -16.0)]))
		motor.lines.append(PackedVector2Array([Vector2(x, 32.0), Vector2(x + 8.0, 16.0)]))
	var fills: Array = [PackedVector2Array([Vector2(152.0, -52.0), Vector2(190.0, -52.0), Vector2(190.0, 52.0), Vector2(152.0, 52.0)])]
	var edge := PackedVector2Array([Vector2(152.0, 52.0), Vector2(152.0, -52.0)])
	var under := PackedVector2Array()
	for k in range(4):
		var x: float = 155.0 + k * 9.0
		fills.append(PackedVector2Array([Vector2(x, -52.0), Vector2(x + 1.5, -62.0), Vector2(x + 5.5, -62.0), Vector2(x + 7.0, -52.0)]))
		fills.append(PackedVector2Array([Vector2(x, 52.0), Vector2(x + 1.5, 62.0), Vector2(x + 5.5, 62.0), Vector2(x + 7.0, 52.0)]))
		edge.append_array(PackedVector2Array([Vector2(x, -52.0), Vector2(x + 1.5, -62.0), Vector2(x + 5.5, -62.0), Vector2(x + 7.0, -52.0)]))
		under.append_array(PackedVector2Array([Vector2(x, 52.0), Vector2(x + 1.5, 62.0), Vector2(x + 5.5, 62.0), Vector2(x + 7.0, 52.0)]))
	edge.append_array(PackedVector2Array([Vector2(190.0, -52.0), Vector2(190.0, 52.0)]))
	under.reverse()
	edge.append_array(under)
	edge.append(Vector2(152.0, 52.0))
	var gear := {"fills": fills, "edge": edge, "lines": [PackedVector2Array([Vector2(171.0, -40.0), Vector2(171.0, 40.0)])], "strip": PackedVector2Array([Vector2(156.0, 0.0), Vector2(186.0, 0.0)]), "mid": Vector2(171.0, 0.0)}
	var shaft: Dictionary = section(190.0, 340.0, 28.0, 22.0, 4.0, 0)
	var tip: Dictionary = plate([Vector2(340.0, -26.0), Vector2(394.0, -12.0), Vector2(DRILL_TIP, 0.0), Vector2(394.0, 12.0), Vector2(340.0, 26.0)], [PackedVector2Array([Vector2(352.0, -20.0), Vector2(412.0, -5.0)]), PackedVector2Array([Vector2(352.0, 20.0), Vector2(412.0, 5.0)])])
	tip.strip = PackedVector2Array([Vector2(346.0, 0.0), Vector2(DRILL_TIP - 10.0, 0.0)])
	return [motor, gear, shaft, tip]

func spike_parts() -> Array:
	# Cradle, lower coil, the spike's finned body, its head, upper coil: a launcher, from the core up.
	var cradle: Dictionary = {"fills": [], "edges": [], "lines": [], "mid": Vector2(80.0, 0.0)}
	for rail in [PackedVector2Array([Vector2(60.0, -42.0), Vector2(330.0, -42.0), Vector2(330.0, -30.0), Vector2(60.0, -30.0)]), PackedVector2Array([Vector2(60.0, 30.0), Vector2(330.0, 30.0), Vector2(330.0, 42.0), Vector2(60.0, 42.0)]), PackedVector2Array([Vector2(60.0, -42.0), Vector2(98.0, -42.0), Vector2(98.0, 42.0), Vector2(60.0, 42.0)])]:
		cradle.fills.append(rail)
		cradle.edges.append(closed(rail))
	for k in range(5):
		cradle.lines.append(ring_of(6, 2.5, 0.0, TAU, Vector2(130.0 + k * 45.0, -36.0)))
		cradle.lines.append(ring_of(6, 2.5, 0.0, TAU, Vector2(130.0 + k * 45.0, 36.0)))
	cradle.edge = cradle.edges[0]
	cradle.strip = PackedVector2Array([Vector2(66.0, 0.0), Vector2(92.0, 0.0)])
	var coils: Array = []
	for x in [140.0, 236.0]:
		var coil: Dictionary = plate([Vector2(x, -54.0), Vector2(x + 28.0, -54.0), Vector2(x + 28.0, 54.0), Vector2(x, 54.0)])
		for k in range(4):
			coil.lines.append(PackedVector2Array([Vector2(x + 5.0 + k * 6.0, -48.0), Vector2(x + 5.0 + k * 6.0, 48.0)]))
		coil.strip = PackedVector2Array([Vector2(x + 14.0, -46.0), Vector2(x + 14.0, 46.0)])
		coils.append(coil)
	var shaft := PackedVector2Array([Vector2(80.0, -14.0), Vector2(300.0, -14.0), Vector2(300.0, 14.0), Vector2(80.0, 14.0)])
	var fin_a := PackedVector2Array([Vector2(80.0, -14.0), Vector2(80.0, -34.0), Vector2(132.0, -14.0)])
	var fin_b := PackedVector2Array([Vector2(80.0, 14.0), Vector2(132.0, 14.0), Vector2(80.0, 34.0)])
	var body := {"fills": [shaft, fin_a, fin_b], "edge": closed(PackedVector2Array([Vector2(80.0, -34.0), Vector2(132.0, -14.0), Vector2(300.0, -14.0), Vector2(300.0, 14.0), Vector2(132.0, 14.0), Vector2(80.0, 34.0)])), "lines": [], "strip": PackedVector2Array([Vector2(92.0, 0.0), Vector2(292.0, 0.0)]), "mid": Vector2(190.0, 0.0)}
	for x in [170.0, 210.0, 250.0]:
		body.lines.append(PackedVector2Array([Vector2(x, -14.0), Vector2(x, 14.0)]))
	var head: Dictionary = plate([Vector2(300.0, -19.0), Vector2(332.0, -19.0), Vector2(SPIKE_TIP, 0.0), Vector2(332.0, 19.0), Vector2(300.0, 19.0)], [PackedVector2Array([Vector2(332.0, -19.0), Vector2(400.0, -4.0)]), PackedVector2Array([Vector2(332.0, 19.0), Vector2(400.0, 4.0)])])
	head.strip = PackedVector2Array([Vector2(306.0, 0.0), Vector2(SPIKE_TIP - 12.0, 0.0)])
	return [cradle, coils[0], body, head, coils[1]]

func arc_piece(from: float, to: float, r0: float, r1: float) -> Dictionary:
	var outer: PackedVector2Array = ring_of(6, r1, from, to)
	var inner: PackedVector2Array = ring_of(6, r0, from, to)
	var fills: Array = []
	var lines: Array = []
	for k in range(6):
		fills.append(PackedVector2Array([outer[k], outer[k + 1], inner[k + 1], inner[k]]))
		lines.append(PackedVector2Array([outer[k], outer[k].lerp(inner[k], .3)]))
	var body := PackedVector2Array(outer)
	inner.reverse()
	body.append_array(inner)
	return {"fills": fills, "edge": closed(body), "lines": lines, "strip": ring_of(6, (r0 + r1) * .5, from, to), "mid": Vector2.from_angle((from + to) * .5) * (r0 + r1) * .5}

func build_parts() -> void:
	# Breech, capacitor, focusing coil, barrel, muzzle: a laser cannon, from the core outward.
	parts.lance = [section(44.0, 122.0, 78.0, 66.0, 10.0, 2), section(122.0, 226.0, 58.0, 58.0, 8.0, 5), section(226.0, 286.0, 84.0, 84.0, 12.0, 3), section(286.0, 416.0, 34.0, 30.0, 4.0, 6), section(416.0, 462.0, 34.0, 56.0, 6.0, 1)]
	parts.blades = [blade(), blade(), blade()]
	var gun: Node2D = rigs.cannon
	var segment := {"fills": [gun.body], "edge": gun.edge, "lines": gun.slots, "strip": gun.strip, "mid": Vector2(120.0, 0.0)}
	parts.ring = [segment, segment, segment, segment, segment]
	parts.swarm = [hive(), hive(), hive(), hive()]
	parts.gravity = []
	parts.orbit = []
	parts.rewind = []
	parts.net = []
	parts.phantom = []
	for i in range(6):
		parts.gravity.append(section(84.0, 214.0, 30.0, 11.0, 5.0, 4))
		parts.rewind.append(arc_piece(.06, TAU / 6.0 - .06, 186.0, 246.0))
		parts.phantom.append(pod(30.0))
	for i in range(5):
		parts.net.append(net_pod(36.0))
	for i in range(7):
		var shell: Dictionary = plate([Vector2(92.0, -26.0), Vector2(178.0, -26.0), Vector2(236.0, 0.0), Vector2(178.0, 26.0), Vector2(92.0, 26.0)], [PackedVector2Array([Vector2(112.0, -26.0), Vector2(112.0, 26.0)]), PackedVector2Array([Vector2(160.0, -26.0), Vector2(160.0, 26.0)])])
		shell.strip = PackedVector2Array([Vector2(112.0, 0.0), Vector2(216.0, 0.0)])
		parts.orbit.append(shell)
	parts.ram = drill()
	parts.spike = spike_parts()
	parts.chakram = []
	parts.needles = []
	parts.fissure = []
	parts.crawler = []
	for i in range(5):
		parts.chakram.append(chakram_arc(i))
		var stake: Dictionary = plate([Vector2(60.0, -11.0), Vector2(170.0, -7.0), Vector2(232.0, 0.0), Vector2(170.0, 7.0), Vector2(60.0, 11.0)], [PackedVector2Array([Vector2(84.0, -10.0), Vector2(84.0, 10.0)]), PackedVector2Array([Vector2(112.0, -9.0), Vector2(112.0, 9.0)])])
		stake.strip = PackedVector2Array([Vector2(70.0, 0.0), Vector2(220.0, 0.0)])
		parts.fissure.append(stake)
		parts.crawler.append(crawler_pod())
	for i in range(6):
		var barrel: Dictionary = section(70.0, 168.0, 11.0, 9.0, 3.0, 2)
		barrel.lines.append(ring_of(8, 6.0, 0.0, TAU, Vector2(168.0, 0.0)))
		parts.needles.append(barrel)
	parts.flame = flame_parts()
	var corner_a := Vector2(84.0, -128.0)
	var corner_b := Vector2(84.0, 128.0)
	var corner_c := Vector2(300.0, 0.0)
	var round_prism: Array = [corner_a, corner_b, corner_b.lerp(corner_c, .5), corner_c, corner_c.lerp(corner_a, .5)]
	var heart := Vector2(156.0, 0.0)
	parts.prism = []
	for i in range(5):
		parts.prism.append(plate([heart, round_prism[i], round_prism[(i + 1) % 5]]))

func icon_pose(f: String, i: int) -> Transform2D:
	# Each form put together on its own, pointing right, for the card.
	match f:
		"ring":
			return Transform2D(i * TAU / 5.0, Vector2.ZERO)
		"blades":
			return Transform2D(i * TAU / 3.0, Vector2.ZERO)
		"swarm":
			return Transform2D(PI * .25 + i * PI * .5, Vector2.ZERO)
		"gravity", "rewind":
			return Transform2D(i * TAU / 6.0, Vector2.ZERO)
		"orbit":
			return Transform2D(i * TAU / 7.0, Vector2.ZERO)
		"spike":
			return Transform2D(-PI * .5, Vector2.ZERO)
		"needles":
			return Transform2D(i * TAU / 6.0, Vector2.ZERO)
		"fissure", "crawler":
			return Transform2D(i * TAU / 5.0, Vector2.ZERO)
		"net":
			var at: float = i * TAU / 5.0 - PI * .5
			return Transform2D(at, Vector2.from_angle(at) * NET_OUT)
		"phantom":
			var at: float = i * TAU / 6.0
			return Transform2D(at, Vector2.from_angle(at) * PHANTOM_DOCK)
	return Transform2D.IDENTITY

func icon_of(f: String) -> Dictionary:
	var poses: Array = []
	var box := Rect2()
	for i in range(parts[f].size()):
		var pose: Transform2D = icon_pose(f, i)
		poses.append(pose)
		for edge in edges_of(parts[f][i]):
			for point in edge:
				var at: Vector2 = pose * Vector2(point)
				box = Rect2(at, Vector2.ZERO) if box.size == Vector2.ZERO and box.position == Vector2.ZERO else box.expand(at)
	return {"poses": poses, "scale": 44.0 / maxf(box.size.x, box.size.y), "middle": box.get_center()}

func chakram_arc(i: int) -> Dictionary:
	# A fifth of the ring with its tooth: five of them make the chakram, centred on its own middle.
	var from: float = i * TAU / 5.0 + .05
	var to: float = (i + 1) * TAU / 5.0 - .05
	var outer: PackedVector2Array = ring_of(5, 78.0, from, to)
	var inner: PackedVector2Array = ring_of(5, 52.0, from, to)
	var fills: Array = []
	for k in range(5):
		fills.append(PackedVector2Array([outer[k], outer[k + 1], inner[k + 1], inner[k]]))
	var tooth := PackedVector2Array([Vector2.from_angle(to - .22) * 78.0, Vector2.from_angle(to + .02) * 104.0, Vector2.from_angle(to) * 78.0])
	fills.append(tooth)
	var body := PackedVector2Array(outer)
	body.append(Vector2.from_angle(to + .02) * 104.0)
	inner.reverse()
	body.append_array(inner)
	return {"fills": fills, "edge": closed(body), "lines": [], "strip": ring_of(5, 65.0, from, to), "mid": Vector2.from_angle((from + to) * .5) * 65.0}

func crawler_pod() -> Dictionary:
	# A spider mine sitting in its cradle, legs folded under, facing out.
	var at := Vector2(118.0, 0.0)
	var shell: PackedVector2Array = mine_shell(16.0, at)
	var part: Dictionary = {"fills": [shell], "edge": closed(shell), "lines": [PackedVector2Array([at + Vector2(-16.0, 0.0), at + Vector2(5.0, 0.0)])], "mid": at}
	for k in range(6):
		var leg: float = float(LEGS[k])
		var hip: Vector2 = at + Vector2.from_angle(leg * .75) * 12.0
		var foot: Vector2 = at + Vector2.from_angle(leg * .9) * 25.0
		var middle: Vector2 = (hip + foot) * .5
		part.lines.append(PackedVector2Array([hip, middle + (middle - at).normalized() * 6.0, foot]))
	part.strip = ring_of(10, 4.0, 0.0, TAU, at + Vector2(-4.0, 0.0))
	return part

func flame_parts() -> Array:
	# The plasma torch, from the core out: a reactor with its barrel, three magnetic coils that ride the barrel, and the emitter fork.
	var housing := PackedVector2Array([Vector2(46.0, -22.0), Vector2(58.0, -32.0), Vector2(104.0, -32.0), Vector2(114.0, -22.0), Vector2(114.0, 22.0), Vector2(104.0, 32.0), Vector2(58.0, 32.0), Vector2(46.0, 22.0)])
	var barrel := PackedVector2Array([Vector2(114.0, -5.0), Vector2(232.0, -5.0), Vector2(232.0, 5.0), Vector2(114.0, 5.0)])
	var reactor: Dictionary = {"fills": [housing, barrel], "edge": closed(housing), "edges": [closed(housing), closed(barrel)],
		"lines": [PackedVector2Array([Vector2(66.0, -32.0), Vector2(66.0, 32.0)]), PackedVector2Array([Vector2(96.0, -32.0), Vector2(96.0, 32.0)])],
		"strip": ring_of(12, 9.0, 0.0, TAU, Vector2(81.0, 0.0)), "mid": Vector2(81.0, 0.0)}
	var out: Array = [reactor]
	for k in range(3):
		var x: float = 142.0 + k * 30.0
		var coil: Dictionary = section(x - 7.0, x + 7.0, 34.0 - k * 3.0, 34.0 - k * 3.0, 6.0, 1)
		coil.strip = PackedVector2Array([Vector2(x, -26.0 + k * 3.0), Vector2(x, 26.0 - k * 3.0)])
		coil.mid = Vector2(x, 0.0)
		out.append(coil)
	var upper := PackedVector2Array([Vector2(230.0, -9.0), Vector2(262.0, -27.0), Vector2(268.0, -21.0), Vector2(240.0, -3.0)])
	var lower := PackedVector2Array([Vector2(230.0, 9.0), Vector2(262.0, 27.0), Vector2(268.0, 21.0), Vector2(240.0, 3.0)])
	var lens: PackedVector2Array = hexagon(Vector2(240.0, 0.0), 6.0)
	out.append({"fills": [upper, lower, lens], "edge": closed(upper), "edges": [closed(upper), closed(lower), closed(lens)], "lines": [],
		"strip": ring_of(8, 3.0, 0.0, TAU, Vector2(240.0, 0.0)), "mid": Vector2(246.0, 0.0)})
	return out

func edges_of(part: Dictionary) -> Array:
	return part.get("edges", [part.edge])

func begin() -> void:
	on = true
	visible = true
	practice = false
	drop_practice_panel()
	unfold = 0.0
	phase = "rest"
	clock = 0.0
	missiles.clear()
	strikes.clear()
	booms.clear()
	chakram = {}
	needles.clear()
	fissures.clear()
	flames.clear()
	patches.clear()
	crawlers.clear()
	smoke.clear()
	rubble.clear()
	scorches.clear()
	bursts.clear()
	slashes.clear()
	muzzles.clear()
	casings.clear()
	lotus.clear()
	arcs.clear()
	pods.clear()
	shots.clear()
	sparks.clear()
	nails.clear()
	pool = START.duplicate()
	cards.clear()
	queued = {}
	auto_fire = false
	bonus_open = false
	picked = -1
	last_form = ""
	tier = 0
	streak = 0
	broke = -1
	guard_clock = 0.0
	seen_wave = sim.wave
	picking = false
	bosses_down = 0
	ending = ""
	won = false
	revived = false
	started_at = float(sim.elapsed)
	kills_at = int(sim.kills)
	top_tier = 0
	full_held = 0.0
	bonus_tries = 0
	bonus_hits = 0
	run_glow = 0
	boss.begin()
	fewer.clear()
	focus.clear()
	hard_bonus = 0.0
	tier_step = TIER_STEP
	steady = false
	bonus_time = BONUS_TIME
	guard_reach = GUARD_REACH
	guard_gap = GUARD_GAP
	field.skip = PackedStringArray(["scene", "weapons", "bodies"])
	game.dock.visible = false

func stop() -> void:
	on = false
	visible = false
	phase = ""
	form = ""
	code = []
	code_fx.visible = false
	card_fx.visible = false
	gold_fx.visible = false
	picking = false
	ending = ""
	pick_layer.queue_redraw()
	boss.clear()
	game.audio.siege_muffle = 0.0
	game.audio.burn(0.0)
	game.audio.rapid(0.0)
	field.core_open = 0.0
	field.skip = PackedStringArray()
	game.dock.visible = true
	# What hide_hud() took away comes back for the campaign (the auto button, hint and rate label
	# main.gd sets itself every frame).
	for node in [game.money_label, game.speed_button, game.ui.get_node_or_null("Bottom/ShopButton")]:
		if node != null:
			node.visible = true
	for e in sim.enemies:
		e.erase("tug")
	tugged.clear()
	practice = false
	drop_practice_panel()

# --- the practice room: any weapon, any tier, any enemy core, called up from the left ---

const PRACTICE_FLOOD := [0, 10, 40]  # more kept alive on the field, by enemy setting

func begin_practice() -> void:
	practice = true
	sim.siege_hold = true
	pool = ORDER.duplicate()
	tip = ""
	build_practice_panel()
	set_flow(practice_flow)
	if can_type() and picked < 0:
		deal_next()

func build_practice_panel() -> void:
	drop_practice_panel()
	practice_rows.clear()
	practice_shown = ""
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	columns.position = Vector2(28.0, 90.0)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.ui.add_child(columns)
	practice_panel = columns
	var left := practice_column(columns)
	practice_heading(left, "武器")
	for f in ORDER:
		practice_button(left, "form:" + f, "%s · %d" % [TranslationServer.translate(str(NAMES[f])), int(FORMS[f])], func(): lock_form(f))
	var right := practice_column(columns)
	practice_heading(right, "过载")
	var tiers := HBoxContainer.new()
	right.add_child(tiers)
	for n in range(4):
		practice_button(tiers, "tier:%d" % n, str(n), func(): set_tier(n))
	practice_heading(right, "核心")
	practice_button(right, "god", "", toggle_god)
	practice_heading(right, "敌人")
	var flows := HBoxContainer.new()
	right.add_child(flows)
	for n in range(3):
		practice_button(flows, "flow:%d" % n, ["无", "正常", "大量"][n], func(): set_flow(n))
	practice_heading(right, "敌方核心")
	for k in boss.KINDS:
		var line := HBoxContainer.new()
		right.add_child(line)
		var name := Label.new()
		name.text = TranslationServer.translate(str(boss.NAMES[k]))
		name.custom_minimum_size = Vector2(96.0, 0.0)
		name.add_theme_font_size_override("font_size", 18)
		name.add_theme_color_override("font_color", Color(field.INK, .55))
		line.add_child(name)
		for wave in [5, 10]:
			practice_button(line, "boss:%s:%d" % [k, wave], TranslationServer.translate("第 %d 波") % wave, func(): summon(k, wave))
	practice_button(right, "boss_off", "撤下敌方核心", func(): boss.clear())
	practice_heading(right, "")
	practice_button(right, "leave", "退出练习场", func():
		game.stop_siege()
		game.show_title())
	refresh_practice()

func practice_column(parent: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(column)
	return column

func practice_heading(parent: Control, text: String) -> void:
	var heading := Label.new()
	heading.text = TranslationServer.translate(text) if text != "" else ""
	heading.custom_minimum_size = Vector2(0.0, 34.0)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	heading.add_theme_font_size_override("font_size", 14)
	heading.add_theme_color_override("font_color", Color(field.INK, .35))
	parent.add_child(heading)

func practice_button(parent: Control, id: String, text: String, act: Callable) -> Button:
	# Just the words, no plate: the picked one in gold. It never takes focus, so the arrows stay the core's.
	var b := Button.new()
	b.text = TranslationServer.translate(text)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_hover_color", field.INK)
	b.pressed.connect(func():
		act.call()
		game.audio.mech("card_pick", -8.0, 1.2)
		refresh_practice())
	parent.add_child(b)
	practice_rows[id] = b
	return b

func drop_practice_panel() -> void:
	if is_instance_valid(practice_panel):
		practice_panel.queue_free()
	practice_panel = null
	practice_rows.clear()

func refresh_practice() -> void:
	if not is_instance_valid(practice_panel):
		return
	practice_panel.visible = game.menu == "" and ending == ""
	var boss_id: String = "boss:%s:%d" % [boss.kind, 10 if boss.final else 5] if boss.up() else ""
	var shown: String = "%s|%d|%s|%d|%s" % [practice_form, tier, practice_god, practice_flow, boss_id]
	if shown == practice_shown:
		return
	practice_shown = shown
	practice_rows.god.text = TranslationServer.translate("无敌：开" if practice_god else "无敌：关")
	for id in practice_rows:
		var on_now: bool = id in ["form:" + practice_form, "tier:%d" % tier, "flow:%d" % practice_flow, boss_id] or (id == "god" and practice_god)
		var b: Button = practice_rows[id]
		b.add_theme_color_override("font_color", field.ACCENT if on_now else Color(field.INK, .6))

func lock_form(f: String) -> void:
	practice_form = f
	if can_type() and picked < 0:
		deal_next()

func set_tier(n: int) -> void:
	tier = n
	streak = 0
	if n > 0:
		tier_flash[n - 1] = 1.0
		field.core_pulse = 1.0
		game.audio.mech("overload_up_%d" % n, -2.0, 1.0)

func toggle_god() -> void:
	practice_god = not practice_god

func set_flow(n: int) -> void:
	practice_flow = n
	sim.siege_extra = int(PRACTICE_FLOOD[n])
	if n == 0:
		sim.spawn_left = 0
		for e in sim.enemies:
			if not bool(e.dead) and not e.has("siege_boss"):
				e.dead = true

func summon(k: String, wave: int) -> void:
	boss.clear()
	boss.lineup = [k, k]
	boss.spawn(wave)

func run_practice(delta: float) -> void:
	# The wave never ends here; what comes is what the enemy setting says.
	sim.siege_hold = true
	if practice_god:
		sim.health = 100.0
	sim.siege_wave_health = float(sim.health)
	if practice_flow == 0:
		sim.spawn_left = 0
	else:
		sim.spawn_left = maxi(int(sim.spawn_left), 60)
		if practice_flow == 2:
			sim.spawn_clock -= delta
	refresh_practice()

func stand_up() -> void:
	# No end in the practice room: the core is back on its feet at once.
	sim.siege_fallen = false
	sim.paused = false
	sim.health = 100.0
	sim.siege_wave_health = 100.0
	for e in sim.enemies:
		if not bool(e.dead) and not e.has("siege_boss") and Vector2(e.pos).distance_to(core()) <= 560.0:
			e.dead = true
	booms.append({"pos": core(), "r": 560.0, "age": 0.0})
	heavy(.6, 1.4)
	game.show_notice(TranslationServer.translate("核心已摧毁 · 练习模式自动重置"))

func hide_hud() -> void:
	# Only the wave and the core's health are left up: no money, no shop, no speed, no turrets.
	for node in [game.money_label, game.rate_label, game.hint, game.hud_auto_button, game.speed_button, game.ui.get_node_or_null("Bottom/ShopButton")]:
		if node != null:
			node.visible = false

func core() -> Vector2:
	return sim.defense_position()

func live() -> bool:
	return on and game.menu == "" and not sim.paused and sim.mode in ["wave", "boss"]

# --- the arrows ---

func keys_of(f: String) -> int:
	return maxi(3, int(FORMS[f]) - int(fewer.get(f, 0)))

func string_of(f: String) -> Array:
	var out: Array = []
	for i in range(keys_of(f)):
		out.append(randi() % 4)
	return out

func hard_near() -> bool:
	for e in sim.enemies:
		if not bool(e.dead) and hard(e) and Vector2(e.pos).distance_to(core()) <= NEAR_HARD:
			return true
	return false

func crowd() -> int:
	var count: int = 0
	for e in sim.enemies:
		if not bool(e.dead) and not hard(e):
			count += 1
	return count

func deal() -> void:
	# One card fits the field, the other is anything else; never the same twice running.
	if practice:
		# The practice room deals its locked weapon twice, two different strings.
		var one: Array = string_of(practice_form)
		var two: Array = string_of(practice_form)
		while int(two[0]) == int(one[0]):
			two[0] = randi() % 4
		cards = [{"form": practice_form, "code": one}, {"form": practice_form, "code": two}]
		return
	var open: Array = pool.filter(func(f): return f != last_form)
	var fit: Array = []
	if hard_near():
		fit = open.filter(func(f): return SINGLE.has(f))
	elif crowd() > CROWD:
		fit = open.filter(func(f): return not SINGLE.has(f))
	var queued: bool = not queue.is_empty()
	var first: String = str(queue.pop_front()) if queued else ""
	if first == "":
		var from: Array = fit if not fit.is_empty() else open
		first = str(from[randi() % from.size()])
	var rest: Array = open.filter(func(f): return f != first)
	if rest.is_empty():
		rest = ORDER.filter(func(f): return f != first)
	var second: String = str(rest[randi() % rest.size()])
	var a: Array = string_of(first)
	var b: Array = string_of(second)
	while int(b[0]) == int(a[0]):
		b[0] = randi() % 4
	cards = [{"form": first, "code": a}, {"form": second, "code": b}]
	if not queued and randf() < .5:
		cards.reverse()

func can_type() -> bool:
	return cards.size() == 2 and queued.is_empty()

func deal_next() -> void:
	# The next two strings, and under them the gold keys for the string just done.
	deal()
	picked = -1
	typing_form = ""
	on_core = false
	code = []
	code_at = 0
	card_fade = 0.0
	if bonus_open:
		var taken: Array = [int(cards[0].code[0]), int(cards[1].code[0])]
		var first: int = randi() % 4
		while taken.has(first):
			first = (first + 1) % 4
		bonus_code[0] = first
	game.audio.mech("lever_notch", -4.0, 1.0)

func core_reset() -> void:
	# The core takes on a new attack: its parts start as outlines.
	phase = "work"
	clock = 0.0
	unfold = 0.0
	angle = randf() * TAU
	aim = best_aim()
	aim_goal = aim
	aim_clock = 0.0
	spin_rate = 2.0
	for i in range(seat.size()):
		seated[i] = false
		landed[i] = false
		seat[i] = 0.0
		seat_v[i] = 0.0
		flash[i] = 0.0
	field.core_pulse = 1.0
	field.trauma = minf(.8, field.trauma + .05)

func key(way: int) -> void:
	if ending != "":
		end_key(way)
		return
	if picking:
		pick_key(way)
		return
	if not live():
		return
	if boss.counter_open():
		boss.counter_key(way)
		return
	if not can_type():
		return
	if picked < 0:
		if bonus_open and way == int(bonus_code[bonus_at]):
			bonus_key(way)
			return
		for k in range(cards.size()):
			if way == int(cards[k].code[0]):
				close_bonus()
				pick(k)
				return
		# Neither string nor the gold row starts that way: a nudge, nothing lost.
		if bonus_open and bonus_at > 0:
			close_bonus()
		code_shake = 1.0
		game.audio.mech("card_miss", -4.0, 1.0)
		return
	if way == int(code[code_at]):
		advance()
	else:
		code_at = 0
		code_shake = 1.0
		code_press = 0.0
		if on_core:
			for i in range(seat.size()):
				if seated[i] or seat[i] > .1:
					seat_v[i] = -11.0
				seated[i] = false
				landed[i] = false
		# Back to the pick: the same two strings, either one.
		picked = -1
		lose_tier()
		field.trauma = minf(.8, field.trauma + .14)
		game.audio.mech("code_wrong", 0.0)   # (TODO 521: the same wrong key as the core lever's code)

func pick(k: int) -> void:
	if tip == "pick":
		tip_clock = maxf(tip_clock, TIP_TIME - .6)
	picked = k
	typing_form = str(cards[k].form)
	code = cards[k].code
	code_at = 0
	clean = true
	card_fade = 1.0
	# A free core takes the parts on as they are keyed; a busy one leaves them for when it is free.
	on_core = phase in ["rest", "work"]
	if on_core:
		form = typing_form
		core_reset()
	game.audio.mech("card_pick", -2.0, 1.0)
	advance()

func advance() -> void:
	code_at += 1
	code_press = 1.0
	game.audio.mech("code_key", -3.0, 1.0 + code_at * .05)
	if on_core:
		seated[code_at - 1] = true
	if code_at < code.size():
		return
	if clean:
		gain()
	last_form = typing_form
	if on_core:
		# A string cut short by a card: its last key brings the rest of the parts on too.
		for i in range(code_at, parts[form].size()):
			seated[i] = true
		open_bonus("core")
		charge()
	else:
		# The core is still busy: this one waits, and goes the moment it is free.
		queued = {"form": typing_form, "bonus": false}
		open_bonus("queued")
		game.audio.mech("lever_thunk", -6.0, 1.3)
	deal_next()

# --- the overload and the bonus ---

func gain() -> void:
	streak += 1
	if tier >= 3:
		streak = 0
		return
	if streak >= tier_step:
		streak = 0
		tier += 1
		hint("tier")
		tier_flash[tier - 1] = 1.0
		field.core_pulse = 1.0
		heavy(.2, .6)
		game.audio.mech("overload_up_%d" % tier, 0.0, 1.0)

func lose_tier() -> void:
	clean = false
	streak = 0
	if tier <= 0 or steady:
		return
	tier -= 1
	broke = tier
	break_flash = 1.0
	var middle: float = -PI * .5 + (broke + .5) * TAU / 3.0
	for k in range(8):
		var at: float = middle + randf_range(-.8, .8)
		spray(heart_at() + Vector2.from_angle(at) * TIER_RING, 3, Vector2.from_angle(at), 420.0, .6)
	game.audio.mech("overload_break", 0.0, 1.0)

func hard_share() -> float:
	return minf(1.0, (float(TIER_HARD[shot_tier]) + hard_bonus) * (2.0 if bonus else 1.0))

func grow() -> float:
	# How much bigger each tier, the bonus, and a focus card make what this shot reaches.
	return (1.0 + .25 * mini(shot_tier, 2)) * (1.5 if bonus else 1.0) * (1.0 + float(focus.get(form, 0.0)))

func full() -> bool:
	return shot_tier >= 3

func open_bonus(target: String) -> void:
	# The shot does not wait for these: two gold keys under the next strings, a chance to make it more.
	hint("bonus")
	bonus_tries += 1
	bonus_open = true
	bonus_for = target
	bonus_clock = 0.0
	if target == "core":
		bonus = false
	bonus_at = 0
	bonus_code = [randi() % 4, randi() % 4]
	game.audio.mech("bonus_appear", -2.0, 1.0)

func bonus_key(way: int) -> void:
	if way == int(bonus_code[bonus_at]):
		bonus_at += 1
		code_press = 1.0
		game.audio.mech("code_key", -2.0, 1.5 + bonus_at * .1)
		if bonus_at >= BONUS_KEYS:
			# Made: that shot reaches further and bites harder, and a gold shock goes out now.
			bonus_open = false
			bonus_hits += 1
			if bonus_for == "queued" and not queued.is_empty():
				queued.bonus = true
			else:
				bonus = true
				sim.siege_hard = hard_share()
			gain()
			blast(core(), 260.0)
			booms[booms.size() - 1].r = 140.0  # a small ring to look at: the keys above it stay clear
			spray(core(), 40, Vector2.ZERO, 900.0)
			heavy(.3, 1.0)
			game.audio.mech("bonus_hit", 2.0, 1.0)
	else:
		close_bonus()

func close_bonus() -> void:
	if not bonus_open:
		return
	bonus_open = false
	game.audio.mech("bonus_miss", -4.0, 1.0)

func run_bonus(delta: float) -> void:
	# The chance lasts its time, or until the next strings come up.
	if not bonus_open:
		return
	bonus_clock += delta
	if bonus_clock >= bonus_time:
		close_bonus()

func adopt() -> void:
	# The core came free in the middle of a string: what has been keyed goes on now, the rest key by key.
	on_core = true
	form = typing_form
	core_reset()
	for i in range(code_at):
		seated[i] = true

func start_queued() -> void:
	# The core is free: the waiting attack snaps on whole and fires.
	form = str(queued.form)
	var gold: bool = bool(queued.bonus)
	queued = {}
	core_reset()
	unfold = 1.0
	for i in range(parts[form].size()):
		seated[i] = true
		seat[i] = .35
	bonus = gold
	if bonus_for == "queued":
		bonus_for = "core"
	auto_fire = true
	if cards.size() < 2:
		deal_next()

# --- the core's own guard ---

func run_guard(delta: float) -> void:
	guard_clock = maxf(0.0, guard_clock - delta)
	if guard_clock > 0.0:
		return
	var close: bool = false
	for e in sim.enemies:
		if not bool(e.dead) and not hard(e) and Vector2(e.pos).distance_to(core()) <= guard_reach + float(e.get("radius", 20.0)):
			close = true
			break
	if not close:
		return
	guard_clock = guard_gap
	for e in sim.enemies.duplicate():
		if not bool(e.dead) and not hard(e) and Vector2(e.pos).distance_to(core()) <= guard_reach * 1.3 + float(e.get("radius", 20.0)):
			bite(e)
	booms.append({"pos": core(), "r": guard_reach * 1.3, "age": 0.0})
	spray(core(), 24, Vector2.ZERO, 600.0)
	field.add_wave(core(), 24.0, .7)
	heavy(.2, .5)
	game.audio.mech("core_guard", 0.0, 1.0)

# --- the pick of three between waves ---

func open_pick() -> void:
	# The fight stops; three cards, left, up and right.
	offer = deal_offer()
	if offer.is_empty():
		return
	picking = true
	chosen = -1
	pick_clock = 0.0
	sim.paused = true
	code_fx.visible = false
	card_fx.visible = false
	gold_fx.visible = false
	game.audio.mech("bonus_appear", 0.0, .8)

func deal_offer() -> Array:
	var out: Array = []
	var locked: Array = ORDER.filter(func(f): return not pool.has(f))
	if not locked.is_empty():
		out.append({"kind": "weapon", "form": locked[randi() % locked.size()]})
	var kinds: Array = []
	for kind in PERKS:
		if kind == "less" and not pool.any(func(f): return keys_of(f) > 3):
			continue
		if (kind == "quick" and tier_step < TIER_STEP) or (kind == "steady" and steady) or (kind == "mend" and float(sim.health) >= 100.0):
			continue
		kinds.append(kind)
	kinds.shuffle()
	if kinds.has("mend") and float(sim.health) < 60.0:
		# A hurt core always has its repair on offer.
		kinds.erase("mend")
		kinds.push_front("mend")
	for kind in kinds:
		if out.size() >= 3:
			break
		var card: Dictionary = {"kind": kind}
		if kind == "less":
			var short: Array = pool.filter(func(f): return keys_of(f) > 3)
			card.form = short[randi() % short.size()]
		elif kind == "focus":
			card.form = pool[randi() % pool.size()]
		out.append(card)
	return out

func pick_key(way: int) -> void:
	if not PICK_KEYS.has(way):
		return
	choose(int(PICK_KEYS[way]))

func choose(k: int) -> void:
	if chosen >= 0 or pick_clock < .5 or k < 0 or k >= offer.size():
		return
	chosen = k
	pick_clock = 0.0
	pick_hit_done = false
	take(offer[k])
	game.audio.mech("card_pick", 0.0, .9)
	game.audio.mech("panel_fly", -6.0, 1.2)

func pick_card_at(k: int) -> Vector2:
	return core() + Vector2((k - 1) * PICK_SIDE, -20.0)

func card_under(point: Vector2) -> int:
	for k in range(offer.size()):
		var at: Vector2 = pick_card_at(k)
		if Rect2(at + Vector2(-PICK_SIDE * .5 + 18.0, -190.0), Vector2(PICK_SIDE - 36.0, 370.0)).has_point(point):
			return k
	return -1

func _unhandled_input(event: InputEvent) -> void:
	if not on or not picking or chosen >= 0:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var k: int = card_under(pick_layer.get_local_mouse_position())
		if k >= 0:
			choose(k)
			get_viewport().set_input_as_handled()

func take(card: Dictionary) -> void:
	var f: String = str(card.get("form", ""))
	match str(card.kind):
		"weapon":
			pool.append(f)
		"less":
			fewer[f] = int(fewer.get(f, 0)) + 1
		"focus":
			focus[f] = float(focus.get(f, 0.0)) + .3
		"hunter":
			hard_bonus += .15
		"quick":
			tier_step = 1
		"steady":
			steady = true
		"bonus_time":
			bonus_time += .5
		"guard":
			guard_reach *= 1.25
			guard_gap = maxf(1.5, guard_gap - 1.0)
		"mend":
			mend(30.0)

func hint(key: String) -> void:
	# A short line the first time something comes up, never again after.
	var meta = game.protocol_ui.meta
	if practice or meta == null or key in meta.siege_tips or tip != "":
		return
	meta.siege_tips.append(key)
	game.protocol_ui.persist()
	tip = key
	tip_clock = 0.0

func mend(amount: float) -> void:
	# Health back, and this wave's limit on what breaks through moves up with it.
	var before: float = float(sim.health)
	sim.health = minf(100.0, before + amount)
	sim.siege_wave_health = float(sim.siege_wave_health) + (float(sim.health) - before)

func boss_down(was_final: bool) -> void:
	# An enemy core falls: its afterglow now, some health back, the run's end if it was the last.
	bosses_down += 1
	mend(20.0)
	if not practice:
		pay()

func pay() -> void:
	var glow: int = sim.proto.siege_afterglow()
	run_glow += glow
	sim.afterglow_gained.emit(glow, "siege")

# --- the end of a run: a revive on offer, then the result ---

func open_end(kind: String) -> void:
	ending = kind
	end_clock = 0.0
	sim.paused = true
	code_fx.visible = false
	card_fx.visible = false
	gold_fx.visible = false
	game.audio.burn(0.0)
	if kind == "result":
		record()

func can_revive() -> bool:
	game.protocol_ui.ensure_meta()
	return not revived and int(game.protocol_ui.meta.afterglow) >= sim.proto.SIEGE_AFTERGLOW

func end_key(way: int) -> void:
	if end_clock < .4:
		return
	match ending:
		"fallen":
			if way == 2 and can_revive():
				revive()
			elif way == 3:
				open_end("result")
		"result":
			if way == 2:
				game.start_siege()
			elif way == 3:
				game.stop_siege()
				game.show_title()

func revive() -> void:
	# Afterglow buys the core back: half its health, the near ones swept off, the overload kept.
	var meta = game.protocol_ui.meta
	meta.afterglow -= sim.proto.SIEGE_AFTERGLOW
	game.protocol_ui.persist()
	revived = true
	ending = ""
	sim.siege_fallen = false
	sim.health = 50.0
	sim.siege_wave_health = 50.0
	sim.paused = false
	for e in sim.enemies:
		if not bool(e.dead) and not e.has("siege_boss") and Vector2(e.pos).distance_to(core()) <= 560.0:
			e.dead = true
	booms.append({"pos": core(), "r": 560.0, "age": 0.0})
	spray(core(), 90, Vector2.ZERO, 1200.0)
	field.add_wave(core(), 80.0, 1.2)
	heavy(.8, 1.8)
	game.audio.mech("overload_up_3", 2.0, 1.0)

func win() -> void:
	won = true
	pay()
	game.audio.mech("bonus_hit", 4.0, .9)
	open_end("result")

func record() -> void:
	# The run's numbers, and the best ones kept with the star chart.
	var meta = game.protocol_ui.meta
	var seconds: float = float(sim.elapsed) - started_at
	var reached: int = 11 if won else int(sim.wave)
	var best_wave: bool = reached > int(meta.siege_wave)
	var best_time: bool = won and (float(meta.siege_time) <= 0.0 or seconds < float(meta.siege_time))
	meta.siege_wave = maxi(int(meta.siege_wave), reached)
	if best_time:
		meta.siege_time = seconds
	game.protocol_ui.persist()
	var ink: Color = field.INK
	var gold: Color = field.ACCENT
	end_lines = [
		[TranslationServer.translate("止步于第 %d 波") % mini(int(sim.wave), 10) + (TranslationServer.translate(" · 最高纪录") if best_wave else ""), gold if best_wave else ink],
		[TranslationServer.translate("通关耗时 %d:%02d") % [int(seconds) / 60, int(seconds) % 60] + (TranslationServer.translate(" · 个人最佳") if best_time else ""), gold if best_time else ink],
		[TranslationServer.translate("累计击毁：%s") % sim.Catalog.number(int(sim.kills) - kills_at), ink],
		[(TranslationServer.translate("打倒敌方核心 %d / 2").replace("/ 2", "/ 1") if sim.playtest() else TranslationServer.translate("打倒敌方核心 %d / 2")) % bosses_down, ink],
		[TranslationServer.translate("最高过载 %d 档") % top_tier, ink],
		[TranslationServer.translate("加码命中 %d / %d") % [bonus_hits, bonus_tries], ink],
		[TranslationServer.translate("本局余晖 +%d") % run_glow, gold]]

func draw_end() -> void:
	if ending == "":
		return
	var c: CanvasItem = pick_layer
	var show: float = smoothstep(0.0, .3, end_clock)
	var middle: Vector2 = core()
	c.draw_rect(Rect2(middle - Vector2(3000.0, 2000.0), Vector2(6000.0, 4000.0)), Color(field.BG, .94 * show))
	var left_text: String
	var right_text: String
	var left_on: bool = true
	if ending == "fallen":
		centred(c, TranslationServer.translate("核心被击毁"), middle + Vector2(0.0, -150.0), 40, Color(1.0, .35, .25, show))
		var meta = game.protocol_ui.meta
		left_on = can_revive()
		left_text = TranslationServer.translate("复活 · 花 %d 余晖（现有 %d）") % [sim.proto.SIEGE_AFTERGLOW, int(meta.afterglow)] if not revived else TranslationServer.translate("复活 · 本局已用过")
		right_text = TranslationServer.translate("结算")
	else:
		centred(c, TranslationServer.translate("核心攻防战 · 通关") if won else TranslationServer.translate("核心攻防战 · 结束"), middle + Vector2(0.0, -260.0), 40, Color(field.ACCENT if won else field.INK, show))
		for i in range(end_lines.size()):
			var line: Array = end_lines[i]
			centred(c, str(line[0]), middle + Vector2(0.0, -180.0 + i * 40.0), 22, Color(line[1], show))
		left_text = TranslationServer.translate("再来一局")
		right_text = TranslationServer.translate("返回主菜单")
	var y: float = 150.0 if ending == "result" else 30.0
	key_glyph(c, middle + Vector2(-260.0, y), Vector2.LEFT, Color(field.ACCENT if left_on else field.DIM, show))
	centred(c, left_text, middle + Vector2(-260.0, y + 52.0), 20, Color(field.INK if left_on else field.DIM, show))
	key_glyph(c, middle + Vector2(260.0, y), Vector2.RIGHT, Color(field.ACCENT, show))
	centred(c, right_text, middle + Vector2(260.0, y + 52.0), 20, Color(field.INK, show))

func run_pick(delta: float) -> void:
	pick_clock += delta
	var was: int = pick_hover
	var mouse: Vector2 = pick_mouse if pick_mouse.x > -9999.0 else pick_layer.get_local_mouse_position()
	pick_hover = card_under(mouse) if chosen < 0 and pick_clock >= .25 else -1
	if pick_hover >= 0 and pick_hover != was:
		game.audio.mech("ui_click", -10.0, 1.3)
	for k in range(3):
		pick_hover_t[k] = move_toward(pick_hover_t[k], 1.0 if k == pick_hover else 0.0, delta * 8.0)
	if chosen >= 0 and not pick_hit_done and pick_clock >= PICK_HIT:
		# The card lands on the core.
		pick_hit_done = true
		field.trauma = minf(.9, field.trauma + .35)
		field.core_pulse = 1.0
		game.audio.mech("lever_slam", -2.0, .9)
		game.audio.mech("bonus_hit", -3.0, .8)
	if chosen >= 0 and pick_clock >= PICK_LEN:
		picking = false
		sim.paused = false
	pick_layer.queue_redraw()

func card_title(card: Dictionary) -> String:
	var f: String = str(card.get("form", ""))
	var name: String = TranslationServer.translate(str(NAMES[f])) if f != "" else ""
	match str(card.kind):
		"weapon":
			return name
		"less":
			return TranslationServer.translate("%s · 指令压缩") % name
		"focus":
			return TranslationServer.translate("%s · 火力扩展") % name
		"hunter":
			return TranslationServer.translate("精英特攻")
		"quick":
			return TranslationServer.translate("过载提速")
		"steady":
			return TranslationServer.translate("失误保护")
		"bonus_time":
			return TranslationServer.translate("加码宽限")
		"guard":
			return TranslationServer.translate("应急火力升级")
	return TranslationServer.translate("紧急维修")

func card_line(card: Dictionary) -> String:
	var f: String = str(card.get("form", ""))
	match str(card.kind):
		"weapon":
			return TranslationServer.translate("方向键 ×%d｜%s") % [keys_of(f), TranslationServer.translate(str(LINES[f]))]
		"less":
			return TranslationServer.translate("该武器只需按 %d 键，原本需要 %d 键。") % [maxi(3, keys_of(f) - 1), keys_of(f)]
		"focus":
			return TranslationServer.translate("该武器的攻击覆盖范围扩大 30%。")
		"hunter":
			return TranslationServer.translate("范围攻击对精英额外造成 15% 伤害。")
		"quick":
			return TranslationServer.translate("完整输入一串箭头，即可提升一档过载。")
		"steady":
			return TranslationServer.translate("按错方向键也不会降低过载等级。")
		"bonus_time":
			return TranslationServer.translate("金色箭头的输入时间增加 0.5 秒。")
		"guard":
			return TranslationServer.translate("保底冲击波覆盖范围扩大，触发间隔减少 1 秒。")
	return TranslationServer.translate("立即恢复核心 30% 的耐久。")

func charge() -> void:
	phase = "charge"
	clock = 0.0
	code = []
	last_form = form
	shot_tier = tier
	match form:
		"spike":
			drops.clear()
			var marks: Array = hardest_few(FULL_SPIKES if full() else 1)
			if marks.is_empty():
				marks = [{}]
			for i in range(marks.size()):
				var mark: Dictionary = marks[i]
				drops.append({"prey": mark, "at": Vector2(mark.pos) if not mark.is_empty() else on_field(thickest(), 120.0), "tilt": randf_range(-.14, .14),
					"lock": SPIKE_LOCK * float(FIRE.spike) + i * SPIKE_GAP, "struck": false})
			game.audio.mech("prism_charge", -2.0, .7)
		"ram":
			drill_run = run_room()
			game.audio.mech("drill_spin", 0.0, 1.0)
		"swarm":
			game.audio.mech("hive_buzz", -2.0, 1.0)
		"prism":
			game.audio.mech("prism_charge", 0.0, 1.0)
		"gravity":
			wells = [well_spot()]
			if full():
				wells.append(second_well(wells[0]))
			game.audio.mech("body_infall", -2.0, 1.0)

# --- each frame ---

func _process(delta: float) -> void:
	if not on:
		return
	if not sim.siege:
		stop()
		return
	hide_hud()
	if ending != "":
		end_clock += minf(delta, 1.0 / 30.0)
		field.skip = PackedStringArray(["scene", "weapons", "bodies", "money", "combo", "banner", "numbers"])
		pick_layer.queue_redraw()
		queue_redraw()
		light.queue_redraw()
		bed.queue_redraw()
		return
	if sim.siege_fallen and practice:
		stand_up()
	if sim.siege_fallen:
		open_end("fallen")
		return
	if int(sim.wave) >= 10 and boss.spawned.has(10) and boss.e.is_empty() and int(sim.spawn_left) == 0 and not sim.enemies.any(func(e): return not bool(e.dead)):
		win()
		return
	top_tier = maxi(top_tier, tier)
	if tip != "":
		tip_clock += minf(delta, 1.0 / 30.0)
		if tip_clock >= TIP_TIME:
			tip = ""
	if can_type() and picked < 0:
		hint("pick")
	if boss.counter_open():
		hint("counter")
	elif can_type() and hard_near():
		hint("elite")
	# The field hides its own extras while a card or the end is up.
	field.skip = PackedStringArray(["scene", "weapons", "bodies", "money", "combo"] + (["banner", "numbers"] if picking or ending != "" else []))
	if picking:
		run_pick(minf(delta, 1.0 / 30.0))
		queue_redraw()
		light.queue_redraw()
		bed.queue_redraw()
		return
	if sim.wave != seen_wave and sim.mode == "wave":
		seen_wave = sim.wave
		open_pick()
		return
	if practice:
		refresh_practice()
	if not live():
		code_fx.visible = false
		return
	delta = minf(delta, 1.0 / 30.0)
	if practice:
		run_practice(delta)
	if game.hitstop > 0.0:
		# The hit holds the machine with the field.
		queue_redraw()
		light.queue_redraw()
		return
	clock += delta
	quiet = maxf(0.0, quiet - delta)
	code_press = maxf(0.0, code_press - delta * 6.0)
	code_shake = maxf(0.0, code_shake - delta * 4.0)
	card_fade = maxf(0.0, card_fade - delta * 7.0)
	break_flash = maxf(0.0, break_flash - delta * 2.5)
	for k in range(3):
		tier_flash[k] = maxf(0.0, tier_flash[k] - delta * 2.0)
	game.audio.siege_muffle = move_toward(game.audio.siege_muffle, float(TIER_MUFFLE[tier]), delta * .8)
	# Held at full without a slip, the field grows fiercer by the minute: a sure hand meets more.
	full_held = full_held + delta if tier >= 3 else 0.0
	sim.siege_heat = mini(3, int(full_held / HEAT_STEP))
	sim.siege_tier = tier
	game.audio.burn(1.0 if tier >= 3 else 0.0)
	run_guard(delta)
	if tier >= 3 and randf() < delta * 30.0:
		# Full: the ring burns.
		var flame: float = randf() * TAU
		spray(heart_at() + Vector2.from_angle(flame) * TIER_RING, 1, Vector2.from_angle(flame), 160.0, .4)
	for i in range(seat.size()):
		seat_v[i] += ((1.0 if seated[i] else 0.0) - seat[i]) * STIFF * delta
		seat_v[i] *= exp(-DAMP * delta)
		seat[i] += seat_v[i] * delta
		flash[i] = maxf(0.0, flash[i] - delta * 3.2)
		if seated[i] and not landed[i] and seat[i] >= 1.0:
			land(i)
	spin += spin_rate * delta
	match phase:
		"rest":
			field.core_open = maxf(0.0, field.core_open - delta * 5.0)
			if not queued.is_empty():
				start_queued()
			elif picked >= 0 and not on_core:
				adopt()
			elif cards.size() < 2 and clock >= REST:
				deal_next()
		"work":
			if auto_fire and landed.count(true) >= parts[form].size():
				auto_fire = false
				charge()
				return
			unfold = minf(1.0, unfold + delta / OPEN_TIME)
			field.core_open = unfold
			angle += .2 * delta
			# The gun swings onto the thickest line as it is built.
			aim_clock -= delta
			if aim_clock <= 0.0:
				aim_clock = LANCE_TRACK
				aim_goal = best_aim()
			aim = lerp_angle(aim, aim_goal, 1.0 - exp(-delta * 3.0))
		"charge":
			aim = lerp_angle(aim, aim_goal, 1.0 - exp(-delta * 9.0))
			run_charge(delta)
		"fire":
			run_fire(delta)
		"fold":
			unfold = maxf(0.0, unfold - delta / (PLASMA_FOLD if form == "flame" else FOLD_TIME))
			if form == "flame" and unfold > .4:
				# The coils vent their heat as they come off.
				if randf() < delta * 40.0:
					var k: int = 1 + randi() % 3
					var coil: Vector2 = transform_of(k) * Vector2(parts.flame[k].mid)
					puff(coil, .5, false)
				if randf() < delta * 10.0:
					zap(transform_of(0) * Vector2(114.0, 0.0), transform_of(4) * Vector2(232.0, 0.0), .1)
			field.core_open = unfold
			spin_rate = maxf(2.0, spin_rate * exp(-delta * 4.0))
			if unfold <= 0.0:
				phase = "rest"
				clock = 0.0
				if not queued.is_empty():
					start_queued()
				elif picked >= 0 and not on_core:
					adopt()
	run_bonus(delta)
	run_missiles(delta)
	run_needles(delta)
	run_lotus(delta)
	run_casings(delta)
	run_fissures(delta)
	run_flames(delta)
	run_crawlers(delta)
	run_effects(delta)
	run_strikes(delta)
	run_pods(delta)
	settle(delta)
	show_code()
	queue_redraw()
	light.queue_redraw()
	bed.queue_redraw()

func settle(delta: float) -> void:
	for i in range(booms.size() - 1, -1, -1):
		booms[i].age = float(booms[i].age) + delta
		if float(booms[i].age) >= BOOM_LIFE:
			booms.remove_at(i)
	for i in range(shots.size() - 1, -1, -1):
		shots[i].age = float(shots[i].age) + delta
		if float(shots[i].age) >= SHOT_LIFE:
			shots.remove_at(i)
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.age = float(s.age) + delta
		if float(s.age) >= float(s.life):
			sparks.remove_at(i)
			continue
		s.pos = Vector2(s.pos) + Vector2(s.vel) * delta
		s.vel = Vector2(s.vel) * exp(-delta * 4.0)
	for i in range(nails.size() - 1, -1, -1):
		var n: Dictionary = nails[i]
		n.age = float(n.age) + delta
		if float(n.age) >= NAIL_LIFE:
			nails.remove_at(i)
		elif randf() < delta * 14.0 and sparks.size() < 500:
			# Smoke off the hot metal.
			sparks.append({"pos": Vector2(n.pos) + Vector2(randf_range(-10.0, 10.0), -randf_range(0.0, 200.0)), "vel": Vector2(randf_range(-20.0, 20.0), -70.0), "age": 0.0, "life": .8})
	# What the well let go of drifts back onto its line.
	var holding: bool = form == "gravity" and phase == "fire" and not struck
	for id in tugged.keys():
		var e: Dictionary = sim.find_enemy(int(id))
		if e.is_empty() or bool(e.dead):
			tugged.erase(id)
			continue
		if holding:
			continue
		e.tug = Vector2(e.get("tug", Vector2.ZERO)) * exp(-delta * 5.0)
		if Vector2(e.tug).length() < 1.0:
			e.erase("tug")
			tugged.erase(id)

func card_at(k: int) -> Vector2:
	# Side by side while both are open; the one taken slides to the middle.
	var middle: Vector2 = core() + Vector2(0.0, -CODE_OVER)
	var side: Vector2 = middle + Vector2(CARD_SIDE * (-1.0 if k == 0 else 1.0), 0.0)
	return side.lerp(middle, 1.0 - card_fade) if picked == k else side

func card_alpha(k: int) -> float:
	return 1.0 if picked < 0 or picked == k else card_fade

func show_code() -> void:
	if boss.counter_open():
		# The enemy core's red string, alone in the middle: the strings wait.
		card_fx.visible = false
		gold_fx.visible = false
		code_fx.visible = true
		code_fx.scale = Vector2.ONE * 1.25
		set_keys(code_fx, boss.counter, boss.counter_at, core() + Vector2(0.0, -CODE_OVER), 1.0, 0.0, boss.counter_shake)
		var mat: ShaderMaterial = code_fx.material
		mat.set_shader_parameter("red", 1.0)
		mat.set_shader_parameter("press", boss.counter_press)
		return
	(code_fx.material as ShaderMaterial).set_shader_parameter("red", 0.0)
	var up: bool = can_type()
	code_fx.visible = up
	card_fx.visible = up and card_alpha(1) > 0.0
	gold_fx.visible = up and bonus_open and picked < 0
	code_fx.scale = Vector2.ONE
	if not up:
		return
	for k in range(2):
		var node: Node2D = code_fx if k == 0 else card_fx
		var taken: bool = picked == k
		set_keys(node, cards[k].code, code_at if taken else 0, card_at(k), card_alpha(k), 0.0, code_shake if picked < 0 or taken else 0.0)
	if gold_fx.visible:
		set_keys(gold_fx, bonus_code, bonus_at, core() + Vector2(0.0, -CODE_OVER + GOLD_BELOW), 1.0, 1.0, 0.0)

func set_keys(node: Node2D, keys: Array, done_count: int, at: Vector2, alpha: float, gold: float, shake: float) -> void:
	var ways := PackedVector2Array()
	for way in keys:
		ways.append([Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][int(way)])
	var mat: ShaderMaterial = node.material
	node.position = at
	mat.set_shader_parameter("time", Time.get_ticks_msec() * .001)
	mat.set_shader_parameter("ways", ways)
	mat.set_shader_parameter("code_length", keys.size())
	mat.set_shader_parameter("done", done_count)
	mat.set_shader_parameter("press", code_press if done_count > 0 else 0.0)
	mat.set_shader_parameter("wrong", shake)
	mat.set_shader_parameter("gap", CODE_GAP)
	mat.set_shader_parameter("gold", gold)
	mat.set_shader_parameter("keys_fade", alpha)

func land(i: int) -> void:
	landed[i] = true
	flash[i] = 1.0
	if form == "flame" and i >= 1 and i <= 3:
		# A coil locks on and takes its charge: lightning across it.
		var place: Transform2D = transform_of(i)
		var x: float = parts.flame[i].mid.x
		zap(place * Vector2(x, -32.0), place * Vector2(x, 32.0), .14)
		zap(place * Vector2(x, -32.0), place * Vector2(x - 20.0, 0.0), .1)
	var n: int = landed.count(true)
	field.core_pulse = 1.0
	field.trauma = minf(.8, field.trauma + .05 + .035 * n)
	field.punch = maxf(field.punch, .2 + .1 * n)
	field.add_wave(transform_of(i) * Vector2(parts[form][i].mid), 10.0, .45)
	# Sparks off the joint as it seats, more with every piece in.
	spray(transform_of(i) * Vector2(parts[form][i].mid), 5 + 2 * n, Vector2.ZERO, 360.0 + 50.0 * n)
	if n == parts[form].size():
		# The last piece in: the whole weapon locks with a harder kick, a beat's stop and a ring off the core.
		heavy(.18, .6)
		stall(.03)
		field.add_wave(core(), 30.0, .6)
		spray(core(), 18, Vector2.ZERO, 640.0)
		game.audio.mech("lever_slam", -4.0, 1.0)
	game.audio.mech("lever_thunk", -5.0 + n, .95 + .07 * n)
	game.audio.mech("lever_notch", -3.0 + n, 1.0 + .06 * n)

func run_charge(delta: float) -> void:
	var t: float = minf(clock / float(CHARGE.get(form, .2)), 1.0)
	field.core_pulse = maxf(field.core_pulse, t)
	field.trauma = minf(.4, field.trauma + delta * 1.1)
	angle += (.4 + t * t * t * 15.0) * delta
	if form == "needles":
		spin_rate = lerpf(2.0, 40.0, t * t)
	if form == "chakram":
		# The wheel winds up on the core before it is thrown, heavy and slow to start.
		spin_rate = lerpf(2.0, 56.0, t * t)
		field.trauma = minf(.5, field.trauma + delta * 1.4)
	if form == "ram":
		# Spinning up: the flutes blur and the tip throws sparks.
		spin_rate = lerpf(2.0, 46.0, t * t)
		spray(drill_tip_at(), 2, Vector2.from_angle(aim), 420.0 + 300.0 * t, 1.2)
	if t >= 1.0:
		release()

func release(again: bool = false) -> void:
	phase = "fire"
	clock = 0.0
	shot_id += 1
	cut.clear()
	struck = false
	snap_heard = false
	sim.siege_hard = hard_share()
	fire_len = float(FIRE[form]) + (float(FULL_EXTRA.get(form, 0.0)) if full() else 0.0)
	if not again:
		encore = 1 if form == "ram" and full() else 0
		# A string fired: the threats crawl for a moment so the shot can be watched (TODO 347).
		game.slowmo = maxf(game.slowmo, SHOW_SLOW)
	if form == "chakram":
		fire_len = .7 + CHAKRAM_HOPS[1 if full() else 0] * .22
	for i in range(parts[form].size()):
		flash[i] = 1.0
	match form:
		"chakram":
			throw_chakram()
			heavy(.45, 1.3)
			stall(.05)
			field.add_wave(core() + Vector2.from_angle(aim) * 210.0, 50.0, .8)
			game.audio.mech("blades_spin", 2.0, .75)
			game.audio.mech("sling_whip", 0.0, .6)
		"needles":
			needle_clock = 0.0
			next_barrel = 0
			shots_fired = 0
			lotus.clear()
			lotus_opened = false
			heavy(.2, .5)
			game.audio.mech("hive_launch", 0.0, 1.5)
		"fissure":
			crack_open()
			heavy(.6, 1.4)
			stall(.08)
			game.audio.mech("quake_boom", 4.0, .9)
			game.audio.mech("drill_boom", 0.0, .8)
		"flame":
			heavy(.2, .6)
			game.audio.mech("body_flare", 2.0, .8)
		"crawler":
			release_crawlers()
			heavy(.2, .5)
			game.audio.mech("hive_launch", 0.0, .7)
		"ring":
			rigs.core_burst()
			if boss.up() and Vector2(boss.e.pos).distance_to(core()) <= 640.0:
				boss.hit_area()
		"lance":
			for e in in_line(aim, LANCE_WIDE * grow() + lance_spread()):
				bite(e)
			stall(.06)
			heavy(.5, 1.2)
			game.audio.mech("lance_fire", 4.0, 1.0)
			game.audio.mech("lever_slam", -4.0, 1.2)
		"blades":
			heavy(.3, .8)
			game.audio.mech("blades_spin", 3.0, 1.0)
		"swarm":
			launch_swarm()
			heavy(.25, .6)
			game.audio.mech("hive_buzz", 2.0, 1.15)
		"gravity":
			heavy(.3, .8)
			for at in wells:
				field.add_wave(at, 30.0, .8)
			game.audio.mech("body_gravity", 3.0, .9)
		"orbit":
			call_orbit()
			heavy(.3, .7)
			game.audio.mech("orbit_launch", 3.0, 1.0)
		"ram":
			drill_tip = drill_tip_at()
			heavy(.4, 1.0)
			game.audio.mech("sling_whip", 3.0, .7)
		"spike":
			var up: Vector2 = Vector2.from_angle(spike_lean())
			spray(core() + up * 80.0, 30, -up, 520.0, .5)
			field.add_wave(core(), 30.0, .8)
			heavy(.5, 1.2)
			stall(.05)
			game.audio.mech("launch_go", 4.0, .8)
			game.audio.mech("sling_whip", 3.0, .6)
		"net":
			heavy(.2, .6)
			game.audio.mech("slash_rip", 2.0, .8)
		"phantom":
			deploy(9 if full() else 6, (15.0 if full() else PHANTOM_LIFE) * (1.0 + float(focus.get("phantom", 0.0))))
			heavy(.2, .6)
			game.audio.mech("launch_go", 0.0, 1.4)
		"prism":
			ray_prev = ray_angles(0.0)
			heavy(.5, 1.2)
			stall(.06)
			game.audio.mech("prism_beam", 2.0, 1.0)
			game.audio.mech("core_blast", -2.0, 1.4)
		"rewind":
			rewound.clear()
			for e in sim.enemies:
				if not bool(e.dead) and not bool(e.boss) and not e.has("siege_boss"):
					rewound[e.id] = Vector2(e.pos)
			heavy(.3, .8)
			field.add_wave(core(), 50.0, .9)
			game.audio.mech("rewind_ticks", 0.0, 1.0)

func heavy(trauma: float, punch: float) -> void:
	field.trauma = minf(.9, field.trauma + trauma)
	field.punch = maxf(field.punch, punch)

func stall(seconds: float) -> void:
	game.hitstop = maxf(game.hitstop, seconds)

func noise(key: String, volume: float, pitch: float) -> void:
	# Small hits come thick: one at a time is enough to hear.
	if quiet > 0.0:
		return
	quiet = .05
	game.audio.mech(key, volume, pitch)

func spray(at: Vector2, count: int, way: Vector2 = Vector2.ZERO, speed: float = 520.0, wide: float = PI) -> void:
	for k in range(count):
		if sparks.size() >= 500:
			return
		var heading: float = randf() * TAU if way == Vector2.ZERO else way.angle() + randf_range(-wide, wide)
		sparks.append({"pos": at, "vel": Vector2.from_angle(heading) * speed * randf_range(.4, 1.2), "age": 0.0, "life": SPARK_LIFE * randf_range(.6, 1.3)})

func run_fire(delta: float) -> void:
	var t: float = minf(clock / fire_len, 1.0)
	match form:
		"chakram":
			fly_chakram(delta)
			if not chakram.is_empty():
				clock = minf(clock, fire_len - .02)  # the shot is not over until it is caught
		"needles":
			var hosing: float = fire_len * GATLING
			if clock < hosing:
				# The gatling: it winds up from a stutter to a roar, then the barrels run down.
				spin_rate = 40.0
				var f: float = clock / hosing
				needle_clock += delta * lerpf(60.0, 240.0, smoothstep(0.0, .45, f)) * (1.0 - smoothstep(.9, 1.0, f))
				while needle_clock >= 1.0:
					needle_clock -= 1.0
					fire_barrel()
				game.audio.rapid(1.0)
			else:
				game.audio.rapid(0.0)
				spin_rate = move_toward(spin_rate, 4.0, delta * 90.0)
				if not lotus_opened:
					lotus_opened = true
					open_lotus()
		"fissure":
			pass
		"flame":
			burn(t, delta)
		"ring":
			if full() and clock >= .35 and not struck:
				# Full: a second burst, wider than the first.
				struck = true
				blast(core(), 380.0)
				booms.append({"pos": core(), "r": 700.0, "age": 0.0})
				spray(core(), 90, Vector2.ZERO, 1300.0)
				field.add_wave(core(), 70.0, 1.2)
				heavy(.7, 1.6)
				stall(.1)
				game.audio.mech("core_blast", 5.0, .8)
		"lance":
			if t >= .12 and not struck:
				# The shock off either side of the beam: what it missed by a little goes too.
				struck = true
				for e in in_line(aim, LANCE_SHOCK * grow() + lance_spread()):
					if not bool(e.dead):
						wash(e)
						spray(e.pos, 4, Vector2.ZERO, 380.0)
				for k in range(6):
					field.add_wave(core() + Vector2.from_angle(aim) * (LANCE_MUZZLE + k * 180.0), 22.0, .7)
				game.audio.mech("quake_boom", -2.0, 1.4)
		"blades":
			angle += BLADE_SPIN * delta
			sweep_ring(blade_out(t), BLADE_REACH)
			if full():
				sweep_ring(blade_out_far(t), BLADE_REACH * 1.25, "far")
		"prism":
			run_prism(t)
		"swarm":
			field.trauma = minf(.3, field.trauma + delta * .6 * (1.0 - t))
		"gravity":
			angle += (1.5 + t * 14.0) * delta
			if t < WELL_FALL:
				pull_in(delta, smoothstep(.02, .45, t))
				if fmod(clock, .16) < delta:
					for at in wells:
						field.add_wave(at, 14.0, .5)
			elif t >= WELL_FALL + .05 and not struck:
				struck = true
				for at in wells:
					blast(at, WELL_BLAST)
					booms.append({"pos": at, "r": WELL_BLAST * 1.7, "age": 0.0})
					spray(at, 80, Vector2.ZERO, 1100.0)
					field.add_wave(at, 70.0, 1.0)
				if wells.size() > 1:
					# Full: the two go off along the line between them.
					for n in range(1, 5):
						var at: Vector2 = Vector2(wells[0]).lerp(wells[1], n / 5.0)
						blast(at, 150.0)
						spray(at, 20, Vector2.ZERO, 700.0)
				heavy(.7, 1.7)
				stall(.15)
				game.audio.mech("quake_boom", 5.0, .8)
				game.audio.mech("drill_boom", 2.0, .7)
		"ram":
			run_drill(t, delta)
		"spike":
			run_spike()
		"net":
			sweep_ring(net_out(t), 60.0)
			if full():
				sweep_ring(net_out_far(t), 60.0, "far")
		"rewind":
			var back_until: float = REWIND_SNAP * float(FIRE.rewind)
			var snap_at: float = back_until + (REWIND_HOLD if full() else 0.0)
			if not snap_heard and clock >= snap_at - back_until:
				# The snap's own sound runs in to its blow: it starts so the blow lands on the snap.
				snap_heard = true
				game.audio.mech("rewind_snap", 2.0, 1.0)
			if clock < back_until:
				angle -= (6.0 + 12.0 * sin(clock / back_until * PI)) * delta
				var back: float = REWIND_SHARE * delta * smoothstep(0.0, .25, clock)
				for e in sim.enemies:
					if not bool(e.dead) and not bool(e.boss) and not e.has("siege_boss"):
						e.age = maxf(0.0, float(e.age) - float(e.lifetime) * back)
			elif clock < snap_at:
				# Full: the field stands still.
				for e in sim.enemies:
					if not bool(e.dead) and not bool(e.boss) and not e.has("siege_boss"):
						e.age = maxf(0.0, float(e.age) - delta)
			elif not struck:
				struck = true
				for id in rewound.keys():
					var e: Dictionary = sim.find_enemy(int(id))
					if not e.is_empty() and not bool(e.dead):
						spray(e.pos, 5)
						wash(e)
				booms.append({"pos": core(), "r": 900.0, "age": 0.0})
				field.add_wave(core(), 90.0, 1.0)
				heavy(.6, 1.4)
				stall(.12)
	if clock >= fire_len:
		done()

# --- the five added: the chakram, the needle storm, the fissure, the flame, the crawlers ---

# The chakram flies with weight: it is pulled round onto each mark, carries its speed through, glances off and turns for the next.

func throw_chakram() -> void:
	# Its marks: the hardest ones, nearest first from where it is, as many hops as it has.
	var hops: int = CHAKRAM_HOPS[1 if full() else 0]
	var from: Vector2 = core() + Vector2.from_angle(aim) * 210.0
	var pool_left: Array = hardest_few(hops)
	var marks: Array = []
	var at: Vector2 = from
	while marks.size() < hops and not pool_left.is_empty():
		var best: int = 0
		for k in range(pool_left.size()):
			if Vector2(pool_left[k].pos).distance_to(at) < Vector2(pool_left[best].pos).distance_to(at):
				best = k
		marks.append(int(pool_left[best].id))
		at = pool_left[best].pos
		pool_left.remove_at(best)
	chakram = {"pos": from, "vel": Vector2.from_angle(aim) * CHAKRAM_SPEED * .85, "marks": marks, "hop": 0, "t": 0.0, "hop_t": 0.0, "back": false,
		"trail": PackedVector2Array(), "spin": spin * .3, "spin_rate": 17.0, "bite": 0.0}

func fly_chakram(delta: float) -> void:
	# A great heavy wheel: it is slow to turn, swings wide onto each mark, bites in and grinds, and is hauled off to the next.
	if chakram.is_empty():
		return
	chakram.t = float(chakram.t) + delta
	chakram.spin = float(chakram.spin) + float(chakram.spin_rate) * delta
	chakram.spin_rate = move_toward(float(chakram.spin_rate), 13.0, delta * 3.0)
	var trail: PackedVector2Array = chakram.trail
	trail.append(chakram.pos)
	if trail.size() > 26:
		trail.remove_at(0)
	chakram.trail = trail
	if float(chakram.bite) > 0.0:
		# Biting into a mark: it stays there grinding, sparks pouring off.
		chakram.bite = float(chakram.bite) - delta
		spray(Vector2(chakram.pos) + Vector2.from_angle(randf() * TAU) * 60.0, 2, Vector2(chakram.vel).normalized(), 700.0, .6)
		field.trauma = minf(.6, field.trauma + delta * 2.0)
		return
	chakram.hop_t = float(chakram.hop_t) + delta
	var pos: Vector2 = chakram.pos
	var vel: Vector2 = chakram.vel
	var marks: Array = chakram.marks
	var target: Dictionary = {}
	if not bool(chakram.back) and int(chakram.hop) >= marks.size():
		# Nothing was marked when it was thrown (an empty field): it comes straight home.
		chakram.back = true
	if not bool(chakram.back):
		target = sim.find_enemy(int(marks[int(chakram.hop)]))
		if target.is_empty() or bool(target.dead):
			# Gone already: on to whatever is hardest near.
			target = nearest_hard(pos, 1200.0)
			if target.is_empty():
				chakram.back = true
			else:
				marks[int(chakram.hop)] = int(target.id)
	var goal: Vector2 = core() + Vector2.from_angle(aim) * 210.0 if bool(chakram.back) else Vector2(target.pos)
	var to: Vector2 = goal - pos
	var dist: float = to.length()
	var top: float = CHAKRAM_SPEED
	if bool(chakram.back):
		top = minf(top, 260.0 + dist * 3.0)
	var pull: float = CHAKRAM_PULL * (1.0 + 2.0 * clampf(1.0 - dist / 260.0, 0.0, 1.0))
	if float(chakram.hop_t) > .9:
		pull *= 3.0  # swung round too long: it is hauled down onto its line
	vel = vel.move_toward(to.normalized() * top, pull * delta)
	pos += vel * delta
	chakram.pos = pos
	chakram.vel = vel
	if randf() < delta * 30.0:
		var rim: float = randf() * TAU
		spray(pos + Vector2.from_angle(rim) * 90.0, 1, Vector2.from_angle(rim + PI * .5), 420.0, .3)
	for e in sim.enemies:
		if not bool(e.dead) and not hard(e) and not cut.has(e.id) and Vector2(e.pos).distance_to(pos) <= 70.0 + float(e.get("radius", 20.0)):
			# What is in its way is simply ground under.
			cut[e.id] = true
			hit_from = pos - vel.normalized() * 40.0
			wash(e)
			hit_from = Vector2.INF
			spray(e.pos, 4, vel.normalized(), 500.0, .5)
	if bool(chakram.back):
		if dist <= 30.0 or float(chakram.t) > 7.0:
			# Home: it drops onto the core with all its weight.
			var dock: Vector2 = core() + Vector2.from_angle(aim) * 210.0
			chakram = {}
			field.core_pulse = 1.0
			heavy(.35, 1.1)
			stall(.05)
			field.add_wave(dock, 40.0, .8)
			spray(dock, 20, Vector2.ZERO, 560.0)
			bursts.append({"pos": dock, "age": 0.0, "r": 90.0, "life": .35})
			game.audio.mech("lever_slam", 0.0, .8)
			game.audio.mech("latch_click", -4.0, .7)
		return
	if dist <= 54.0 + float(target.get("radius", 20.0)):
		var hit_at: Vector2 = target.pos
		hit_from = pos - vel.normalized() * 60.0
		bite(target)
		hit_from = Vector2.INF
		if full():
			blast(hit_at, 110.0, false)
			bursts.append({"pos": hit_at, "age": 0.0, "r": 130.0, "life": .45})
		var across: float = vel.angle() + PI * .5 + randf_range(-.4, .4)
		slashes.append({"pos": hit_at, "angle": across, "age": 0.0, "life": .35})
		spray(hit_at, 34, vel.normalized(), 900.0, .8)
		bursts.append({"pos": hit_at, "age": 0.0, "r": 80.0, "life": .3})
		field.add_wave(hit_at, 50.0, .9)
		stall(.08)
		heavy(.3, 1.0)
		noise("slash_hit", 2.0, randf_range(.6, .75))
		game.audio.mech("drill_hit", -2.0, .7)
		# It bites and grinds a moment, losing most of its way, then glances off what is left.
		chakram.bite = .1
		chakram.pos = hit_at - vel.normalized() * 40.0
		var away: Vector2 = (pos - hit_at).normalized()
		if away == Vector2.ZERO:
			away = -vel.normalized()
		chakram.vel = (vel.bounce(away) if vel.dot(away) < 0.0 else vel) * .35
		chakram.spin_rate = maxf(8.0, float(chakram.spin_rate) - 3.0)
		chakram.hop = int(chakram.hop) + 1
		chakram.hop_t = 0.0
		if int(chakram.hop) >= marks.size():
			chakram.back = true
			chakram.t = 0.0

# The needle storm: a gatling ring that spins up and hoses the field, then every needle it has left opens round the core as a lotus and goes at once.

func fire_barrel() -> void:
	var i: int = next_barrel
	next_barrel = (next_barrel + 1) % 6
	for k in ([i, (i + 3) % 6] if full() else [i]):
		var rot: float = spin * .25 + k * TAU / 6.0
		var tip: Vector2 = core() + Vector2.from_angle(rot) * 172.0
		shoot_needle(tip, rot + randf_range(-.035, .035), 1 if shots_fired % 4 == 0 else 0)
		barrel_kick[k] = 1.0
		muzzles.append({"pos": tip, "angle": rot, "age": 0.0})
		if casings.size() < 160:
			var side: Vector2 = Vector2.from_angle(rot + PI * .5)
			casings.append({"pos": core() + Vector2.from_angle(rot) * 118.0, "vel": side * randf_range(160.0, 320.0) + Vector2.from_angle(rot) * 50.0,
				"z": 6.0, "vz": randf_range(120.0, 240.0), "rot": randf() * TAU, "spin": randf_range(-24.0, 24.0), "age": 0.0})
	shots_fired += 1
	needle_heat = minf(1.0, needle_heat + .006)

func shoot_needle(at: Vector2, at_angle: float, kind: int) -> void:
	# kind 0 a needle, 1 a gold tracer, 2 a lotus needle: faster, longer, through three.
	if needles.size() >= 900:
		return
	var speed: float = NEEDLE_SPEED * (1.4 if kind == 2 else randf_range(.95, 1.05))
	needles.append({"pos": at, "vel": Vector2.from_angle(at_angle) * speed, "life": 1.0 if kind == 2 else .9, "kind": kind, "pierce": 3 if kind == 2 else 1, "hit": {}})

func run_needles(delta: float) -> void:
	for i in range(needles.size() - 1, -1, -1):
		var n: Dictionary = needles[i]
		n.life = float(n.life) - delta
		n.pos = Vector2(n.pos) + Vector2(n.vel) * delta
		var gone: bool = float(n.life) <= 0.0 or not view().grow(200.0).has_point(n.pos)
		if not gone:
			for e in sim.enemies:
				if not bool(e.dead) and not n.hit.has(e.id) and Vector2(e.pos).distance_to(n.pos) <= 12.0 + float(e.get("radius", 20.0)):
					n.hit[e.id] = true
					hit_from = Vector2(n.pos) - Vector2(n.vel) * .05
					wash(e)
					hit_from = Vector2.INF
					spray(n.pos, 2, Vector2(n.vel).normalized(), 340.0, .6)
					if muzzles.size() < 80:
						muzzles.append({"pos": n.pos, "angle": Vector2(n.vel).angle() + PI, "age": .02, "hit": true})
					n.pierce = int(n.pierce) - 1
					if int(n.pierce) <= 0:
						gone = true
						break
		if gone:
			needles.remove_at(i)

func open_lotus() -> void:
	# Eight petals of needles round the core (two rings of them, full), opening, held, then all at once.
	lotus.clear()
	lotus_clock = 0.0
	lotus_aim = aim
	lotus_layers = 2 if full() else 1
	for layer in range(lotus_layers):
		for p in range(LOTUS_PETALS):
			for side in [-1.0, 1.0]:
				for k in range(6):
					var s: float = (k + 1) / 7.0
					var at: Vector2 = petal_point(layer, p, side, s)
					var ahead: Vector2 = petal_point(layer, p, side, s + .02)
					lotus.append({"off": at, "angle": (ahead - at).angle(), "layer": layer, "delay": s * .14 + layer * .1, "fired": false})
			var base: float = petal_base(layer, p)
			for k in range(3):
				var s: float = (k + 2) / 6.0
				lotus.append({"off": Vector2.from_angle(base) * petal_reach(layer, s), "angle": base, "layer": layer, "delay": s * .14 + layer * .1, "fired": false})
	game.audio.mech("prism_charge", 2.0, 1.25)

func petal_base(layer: int, p: int) -> float:
	return lotus_aim + p * TAU / LOTUS_PETALS + layer * TAU / (LOTUS_PETALS * 2.0)

func petal_reach(layer: int, s: float) -> float:
	return (100.0 + 240.0 * s) * (1.0 + .3 * layer)

func petal_point(layer: int, p: int, side: float, s: float) -> Vector2:
	# A point on one edge of a petal, s from its root (0) to its tip (1), off the core.
	return Vector2.from_angle(petal_base(layer, p) + side * .32 * sin(PI * s)) * petal_reach(layer, s)

func lotus_turn() -> float:
	return lotus_clock * .7

func lotus_open(n: Dictionary) -> float:
	# Each needle swings out from the core with a little overshoot.
	var f: float = clampf((lotus_clock - float(n.delay)) / LOTUS_BLOOM, 0.0, 1.0)
	return 1.0 + 2.7 * pow(f - 1.0, 3.0) + 1.7 * pow(f - 1.0, 2.0)

func lotus_at(n: Dictionary) -> Vector2:
	return core() + Vector2(n.off).rotated(lotus_turn()) * lotus_open(n)

func lotus_fire_at(layer: int) -> float:
	return LOTUS_BLOOM + .14 + LOTUS_HOLD + layer * .16

func lotus_charge(layer: int) -> float:
	return clampf((lotus_clock - LOTUS_BLOOM) / (lotus_fire_at(layer) - LOTUS_BLOOM), 0.0, 1.0)

func run_lotus(delta: float) -> void:
	if lotus.is_empty():
		return
	lotus_clock += delta
	var loosed: Array = []
	for n in lotus:
		if not bool(n.fired) and lotus_clock >= lotus_fire_at(int(n.layer)):
			n.fired = true
			shoot_needle(lotus_at(n), float(n.angle) + lotus_turn(), 2)
			if not loosed.has(int(n.layer)):
				loosed.append(int(n.layer))
	for layer in loosed:
		# Ten thousand at once.
		heavy(.5, 1.3)
		stall(.06)
		field.add_wave(core(), 70.0, 1.0)
		bursts.append({"pos": core(), "age": 0.0, "r": 240.0, "life": .3})
		game.audio.mech("prism_beam", 3.0, 1.3)
		game.audio.mech("hive_launch", 0.0, 1.6)
	if lotus.all(func(n): return bool(n.fired)):
		lotus.clear()

func run_casings(delta: float) -> void:
	for i in range(casings.size() - 1, -1, -1):
		var c: Dictionary = casings[i]
		c.age = float(c.age) + delta
		if float(c.age) >= 1.3:
			casings.remove_at(i)
			continue
		c.vz = float(c.vz) - 1500.0 * delta
		c.z = float(c.z) + float(c.vz) * delta
		if float(c.z) <= 0.0:
			c.z = 0.0
			c.vz = -float(c.vz) * .35 if absf(float(c.vz)) > 90.0 else 0.0
			c.vel = Vector2(c.vel) * .55
			c.spin = float(c.spin) * .5
		c.pos = Vector2(c.pos) + Vector2(c.vel) * delta
		c.vel = Vector2(c.vel) * exp(-delta * 1.5)
		c.rot = float(c.rot) + float(c.spin) * delta

# The fissure: space itself tears along five lines from the stakes; the rifts open as they run onto a starry abyss, and shatter outward along the way.

func crack_open() -> void:
	var branches: int = 1 if full() else 0
	for i in range(5):
		var way: float = aim + i * TAU / 5.0
		add_crack(core() + Vector2.from_angle(way) * 150.0, way, FISSURE_LENGTH * grow(), 0.0, branches, 1.0)
	for k in range(9):
		# The ground round the stakes shatters in short cracks.
		var at: float = randf() * TAU
		add_crack(core() + Vector2.from_angle(at) * randf_range(125.0, 160.0), at + randf_range(-.4, .4), randf_range(70.0, 130.0), randf_range(0.0, .05), 0, .4)
	for k in range(8):
		# Splinters of space round the stakes.
		var at: Vector2 = core() + Vector2.from_angle(randf() * TAU) * randf_range(130.0, 230.0)
		splinter(at, (at - core()).normalized() * randf_range(200.0, 420.0), 1.0)
	while fissures.size() > 40:
		fissures.pop_front()

func add_crack(from: Vector2, way: float, length: float, late: float, branches: int, thick: float) -> void:
	var points := PackedVector2Array([from])
	var dist: Array = [0.0]
	var at: Vector2 = from
	var heading: float = way
	var room: Rect2 = (get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()).grow(-10.0)
	var walked: float = 0.0
	var branched: bool = false
	while walked < length:
		heading += randf_range(-.6, .6)
		heading = lerp_angle(heading, way, .3)
		at += Vector2.from_angle(heading) * FISSURE_GRAIN
		walked += FISSURE_GRAIN
		if not room.has_point(at):
			break
		points.append(at)
		dist.append(walked)
		if branches > 0 and not branched and walked >= length * .42:
			branched = true
			for side in [-1.0, 1.0]:
				add_crack(at, heading + side * .75, length * .5, late + walked / FISSURE_SPEED, 0, .6)
	if points.size() < 3:
		return
	# Its two jagged lips, wide at the root and narrowing to the tip.
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var normals: Array = []
	for i in range(points.size()):
		var along: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var n: Vector2 = along.orthogonal()
		normals.append(n)
		var d: float = float(dist[i]) / walked
		var w: float = 0.0 if i == points.size() - 1 else thick * 34.0 * (1.0 - d * .75) * minf(1.0, .45 + d * 8.0)
		left.append(points[i] + n * w * randf_range(.45, 1.45))
		right.append(points[i] - n * w * randf_range(.45, 1.45))
	# Hairline cracks running off the lips.
	var hairs: Array = []
	for i in range(1, points.size() - 1, 2):
		if randf() < .55:
			var side: float = -1.0 if randf() < .5 else 1.0
			var start: Vector2 = left[i] if side > 0.0 else right[i]
			var go: float = (Vector2(normals[i]) * side).angle() + randf_range(-.7, .7)
			var hair := PackedVector2Array([start])
			var tip: Vector2 = start
			for k in range(randi_range(2, 4)):
				go += randf_range(-.6, .6)
				tip += Vector2.from_angle(go) * randf_range(9.0, 20.0) * thick
				hair.append(tip)
			hairs.append({"d": float(dist[i]), "points": hair})
	var stars: Array = []
	for i in range(points.size() - 1):
		# What shows through the rift: a few far stars at each stretch.
		for k in range(randi_range(1, 2)):
			stars.append({"i": i, "f": randf(), "off": randf_range(-.8, .8), "size": randf_range(.6, 1.6), "tw": randf_range(2.0, 6.0), "seed": randf() * TAU})
	var columns: Array = []
	for i in range(3, points.size(), 3):
		columns.append({"pos": points[i], "d": float(dist[i]), "done": false})
	fissures.append({"points": points, "dist": dist, "left": left, "right": right, "hairs": hairs, "columns": columns, "stars": stars, "late": late, "age": 0.0,
		"total": walked, "thick": thick, "heaved": 0})

func crack_front(c: Dictionary) -> float:
	return clampf((float(c.age) - float(c.late)) * FISSURE_SPEED, 0.0, float(c.total))

func crack_open_at(c: Dictionary, d: float) -> float:
	# How far the lips have parted where the front went by d.
	return smoothstep(0.0, .16, float(c.age) - float(c.late) - d / FISSURE_SPEED)

func crack_cooled(c: Dictionary) -> float:
	# Seconds since the whole crack had run.
	return float(c.age) - float(c.late) - float(c.total) / FISSURE_SPEED - .5

func run_fissures(delta: float) -> void:
	for i in range(fissures.size() - 1, -1, -1):
		var c: Dictionary = fissures[i]
		c.age = float(c.age) + delta
		if crack_cooled(c) >= SCAR_LIFE:
			fissures.remove_at(i)
			continue
		var front: float = crack_front(c)
		var dist: Array = c.dist
		var points: PackedVector2Array = c.points
		# Clods thrown off the lips as the front tears through.
		while int(c.heaved) < dist.size() and float(dist[int(c.heaved)]) <= front:
			var k: int = int(c.heaved)
			c.heaved = k + 1
			if randf() < .18:
				var lip: Vector2 = Vector2(c.left[k]) if randf() < .5 else Vector2(c.right[k])
				splinter(lip, (lip - points[k]).normalized() * randf_range(120.0, 320.0), float(c.thick))
		if front > 0.0 and front < float(c.total):
			var tip: Vector2 = crack_point(c, front)
			if randf() < delta * 60.0:
				spray(tip, 1, Vector2.ZERO, 380.0)
		for col in c.columns:
			if not bool(col.done) and front >= float(col.d):
				col.done = true
				erupt(col.pos, float(c.thick))

func crack_point(c: Dictionary, d: float) -> Vector2:
	var dist: Array = c.dist
	var points: PackedVector2Array = c.points
	for i in range(1, points.size()):
		if float(dist[i]) >= d:
			var f: float = (d - float(dist[i - 1])) / maxf(1.0, float(dist[i]) - float(dist[i - 1]))
			return points[i - 1].lerp(points[i], f)
	return points[points.size() - 1]

func erupt(at: Vector2, thick: float) -> void:
	# The rift bursts here: a cold flash, and space shatters out of it.
	blast(at, 72.0 * thick, false)
	for k in range(int(3 * thick) + 1):
		splinter(at, Vector2.from_angle(randf() * TAU) * randf_range(260.0, 560.0) * thick, thick * 1.3)
	spray(at, int(10 * thick), Vector2.ZERO, 620.0)
	bursts.append({"pos": at, "age": 0.0, "r": 55.0 * thick, "life": .25, "cold": true})
	noise("hit_rock", -4.0, randf_range(1.2, 1.5))

func splinter(at: Vector2, push: Vector2, size: float) -> void:
	# A shard of broken space: out it flies, turning, then the rift pulls it back in.
	if rubble.size() >= 260:
		return
	var shape := PackedVector2Array()
	var radius: float = randf_range(5.0, 11.0) * size
	var lean: float = randf() * TAU
	for k in range(3):
		shape.append(Vector2.from_angle(lean + k * TAU / 3.0 + randf_range(-.4, .4)) * radius * (1.6 if k == 0 else randf_range(.5, .9)))
	rubble.append({"pos": at, "home": at, "vel": push, "z": 0.0, "vz": 0.0, "rot": randf() * TAU, "spin": randf_range(-12.0, 12.0), "age": 0.0, "shape": shape, "glass": true})

# The plasma torch: a magnetically held stream of plasma, white at the emitter going to cyan, blue and violet; lightning crawls along it,
# what it touches glows molten, and it leaves clouds of ionised gas crackling where it passed.

func burn(t: float, delta: float) -> void:
	var ways: Array = [aim + flame_turn()]
	if full():
		ways.append(aim + flame_turn() + PI)
	var reach: float = FLAME_REACH * grow()
	for way in ways:
		var dir: Vector2 = Vector2.from_angle(way)
		var emitter: Vector2 = core() + dir * FLAME_NOZZLE
		for k in range(8):
			if flames.size() >= 700:
				break
			var spread: float = randf_range(-FLAME_HALF, FLAME_HALF) * randf_range(.15, 1.0)
			flames.append({"pos": emitter + dir * randf_range(0.0, 12.0), "vel": Vector2.from_angle(way + spread) * randf_range(.9, 1.2) * reach * 2.6,
				"age": 0.0, "life": randf_range(.2, .32), "size": randf_range(6.0, 10.0), "kind": 0, "seed": randf() * TAU})
		if clock < .25 and flames.size() < 700:
			# It strikes with a bloom: a burst of plasma swelling out wide before the stream steadies.
			for k in range(4):
				flames.append({"pos": emitter, "vel": Vector2.from_angle(way + randf_range(-FLAME_HALF, FLAME_HALF) * 1.6) * randf_range(.3, .6) * reach * 2.2,
					"age": 0.0, "life": randf_range(.35, .5), "size": randf_range(12.0, 18.0), "kind": 0, "seed": randf() * TAU})
		if randf() < delta * 22.0:
			# Lightning crawling along the stream.
			zap(emitter, emitter + Vector2.from_angle(way + randf_range(-.18, .18)) * reach * randf_range(.35, .85), .09)
		if randf() < delta * 10.0:
			patches.append(new_patch(emitter + Vector2.from_angle(way + randf_range(-FLAME_HALF, FLAME_HALF) * .8) * randf_range(60.0, reach - 40.0)))
		hit_from = emitter
		for e in sim.enemies.duplicate():
			if bool(e.dead) or cut.has(e.id):
				continue
			var r: float = float(e.get("radius", 20.0))
			var off: Vector2 = Vector2(e.pos) - core()
			var from_core: float = off.length()
			if from_core > FLAME_NOZZLE + reach + r:
				continue
			var caught: bool
			if from_core <= FLAME_NOZZLE + 30.0:
				# Inside the torch's own length: the charged barrel and the stream's root sweep it.
				caught = absf(wrapf(off.angle() - way, -PI, PI)) * maxf(from_core, 1.0) <= 70.0 + r
			else:
				var out: Vector2 = Vector2(e.pos) - emitter
				caught = absf(wrapf(out.angle() - way, -PI, PI)) <= FLAME_HALF + r / maxf(out.length(), 40.0)
			if caught:
				cut[e.id] = true
				wash(e)
				ignite(e.pos)
				if randf() < .35:
					zap(emitter + dir * minf(from_core - FLAME_NOZZLE, reach) * .5, e.pos, .1)
		hit_from = Vector2.INF
	if randf() < delta * 10.0:
		noise("bleed_jet", -8.0, randf_range(1.3, 1.6))

func new_patch(at: Vector2) -> Dictionary:
	# A cloud of ionised gas, crackling, with motes going round in it.
	var motes: Array = []
	for k in range(randi_range(3, 5)):
		motes.append({"r": randf_range(10.0, 30.0), "ph": randf() * TAU, "rate": randf_range(-3.0, 3.0)})
	return {"pos": at, "life": PATCH_LIFE, "burnt": {}, "motes": motes, "age": 0.0}

func ignite(at: Vector2) -> void:
	# What the stream touches glows molten for a moment.
	bursts.append({"pos": at, "age": 0.0, "r": 34.0, "life": .3})
	spray(at, 4, Vector2.ZERO, 360.0)

func zap(from: Vector2, to: Vector2, life: float) -> void:
	if arcs.size() < 60:
		arcs.append({"a": from, "b": to, "age": 0.0, "life": life, "seed": randi()})

func run_flames(delta: float) -> void:
	for i in range(flames.size() - 1, -1, -1):
		var f: Dictionary = flames[i]
		f.age = float(f.age) + delta
		if float(f.age) >= float(f.life):
			flames.remove_at(i)
			continue
		var vel: Vector2 = f.vel
		if int(f.kind) == 0:
			# Held by its field the stream stays tight, only shivering across its line.
			vel += vel.orthogonal().normalized() * sin(float(f.age) * 34.0 + float(f.seed)) * 420.0 * delta
			vel *= exp(-delta * 1.8)
		else:
			vel += Vector2.from_angle(float(f.seed) + float(f.age) * 6.0) * 80.0 * delta
		f.vel = vel
		f.pos = Vector2(f.pos) + vel * delta
	for i in range(arcs.size() - 1, -1, -1):
		arcs[i].age = float(arcs[i].age) + delta
		if float(arcs[i].age) >= float(arcs[i].life):
			arcs.remove_at(i)
	for i in range(patches.size() - 1, -1, -1):
		var p: Dictionary = patches[i]
		p.life = float(p.life) - delta
		p.age = float(p.age) + delta
		if float(p.life) <= 0.0:
			patches.remove_at(i)
			continue
		var burnt: Dictionary = p.burnt
		hit_from = p.pos
		for e in sim.enemies.duplicate():
			if not bool(e.dead) and not burnt.has(e.id) and Vector2(e.pos).distance_to(p.pos) <= 46.0 + float(e.get("radius", 20.0)):
				burnt[e.id] = true
				wash(e)
				ignite(e.pos)
				zap(p.pos, e.pos, .1)
		hit_from = Vector2.INF
		if randf() < delta * 2.5:
			# A crackle inside the cloud.
			zap(Vector2(p.pos) + Vector2.from_angle(randf() * TAU) * 26.0, Vector2(p.pos) + Vector2.from_angle(randf() * TAU) * 26.0, .08)
		if randf() < delta * 5.0 and flames.size() < 700:
			flames.append({"pos": Vector2(p.pos) + Vector2(randf_range(-20.0, 20.0), randf_range(-14.0, 14.0)), "vel": Vector2.from_angle(randf() * TAU) * randf_range(20.0, 60.0),
				"age": 0.0, "life": randf_range(.5, .9), "size": randf_range(1.4, 2.4), "kind": 1, "seed": randf() * TAU})

# Smoke, clods, flashes and scorch: what the five leave behind.

func puff(at: Vector2, size: float, dark: bool) -> void:
	if smoke.size() >= 220:
		return
	smoke.append({"pos": at, "vel": Vector2(randf_range(-30.0, 30.0), -randf_range(30.0, 80.0)), "age": 0.0, "life": randf_range(.9, 1.5), "size": size * randf_range(20.0, 30.0), "dark": dark})

func heave(at: Vector2, push: Vector2, size: float) -> void:
	# A clod of ground thrown up, falling back with a bounce.
	if rubble.size() >= 260:
		return
	var shape := PackedVector2Array()
	var corners: int = randi_range(4, 6)
	var radius: float = randf_range(4.0, 9.0) * size
	for k in range(corners):
		shape.append(Vector2.from_angle(k * TAU / corners + randf_range(-.3, .3)) * radius * randf_range(.6, 1.0))
	rubble.append({"pos": at, "vel": push + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 160.0), "z": 0.0, "vz": randf_range(260.0, 620.0) * minf(size, 1.4),
		"rot": randf() * TAU, "spin": randf_range(-10.0, 10.0), "age": 0.0, "shape": shape})

func run_effects(delta: float) -> void:
	for i in range(smoke.size() - 1, -1, -1):
		var s: Dictionary = smoke[i]
		s.age = float(s.age) + delta
		if float(s.age) >= float(s.life):
			smoke.remove_at(i)
			continue
		s.pos = Vector2(s.pos) + Vector2(s.vel) * delta
		s.vel = Vector2(s.vel) * exp(-delta * .8)
	for i in range(rubble.size() - 1, -1, -1):
		var r: Dictionary = rubble[i]
		r.age = float(r.age) + delta
		if float(r.age) >= 1.6:
			rubble.remove_at(i)
			continue
		if r.has("glass"):
			if float(r.age) >= GLASS_LIFE:
				rubble.remove_at(i)
				continue
			r.vel = Vector2(r.vel) * exp(-delta * 4.0)
			if float(r.age) > .35:
				r.vel = Vector2(r.vel) + (Vector2(r.home) - Vector2(r.pos)) * 14.0 * delta
			r.pos = Vector2(r.pos) + Vector2(r.vel) * delta
			r.rot = float(r.rot) + float(r.spin) * delta
			continue
		r.vz = float(r.vz) - 2000.0 * delta
		r.z = float(r.z) + float(r.vz) * delta
		if float(r.z) <= 0.0:
			r.z = 0.0
			r.vz = -float(r.vz) * .3 if absf(float(r.vz)) > 160.0 else 0.0
			r.vel = Vector2(r.vel) * .4
			r.spin = float(r.spin) * .4
		r.pos = Vector2(r.pos) + Vector2(r.vel) * delta
		r.rot = float(r.rot) + float(r.spin) * delta
	for list in [bursts, slashes, muzzles]:
		for i in range(list.size() - 1, -1, -1):
			list[i].age = float(list[i].age) + delta
			if float(list[i].age) >= float(list[i].get("life", .06)):
				list.remove_at(i)
	for i in range(scorches.size() - 1, -1, -1):
		scorches[i].age = float(scorches[i].age) + delta
		if float(scorches[i].age) >= SCORCH_LIFE:
			scorches.remove_at(i)
	while scorches.size() > 60:
		scorches.pop_front()
	for k in range(6):
		barrel_kick[k] = maxf(0.0, barrel_kick[k] - delta * 16.0)
	if not (form == "needles" and phase == "fire"):
		needle_heat = maxf(0.0, needle_heat - delta * .7)

# The crawlers: spider mines. They hop out of their cradles, scuttle on six legs that step in turn, and leap the last stretch onto what they are after.

func new_crawler(at: Vector2, face: float, child: bool) -> Dictionary:
	var c: Dictionary = {"pos": at, "vel": Vector2.ZERO, "face": face, "z": 0.0, "vz": 0.0, "state": "hop", "wait": 0.0, "t": randf(), "life": 3.5 if child else 6.5,
		"child": child, "goal": at, "target": -1, "feet": [], "from": [], "to": [], "step": [], "blink": 0.0}
	for k in range(6):
		var rest: Vector2 = crawler_rest(c, k)
		c.feet.append(rest)
		c.from.append(rest)
		c.to.append(rest)
		c.step.append(-1.0)
	return c

func crawler_size(c: Dictionary) -> float:
	return 11.0 if bool(c.child) else 16.0

func crawler_rest(c: Dictionary, k: int) -> Vector2:
	# Where leg k's foot sits when the body is square over it.
	return Vector2(c.pos) + Vector2.from_angle(float(c.face) + float(LEGS[k])) * crawler_size(c) * 1.8

func release_crawlers() -> void:
	claims.clear()
	var count: int = CRAWLERS[1 if full() else 0]
	for i in range(count):
		var pod_at: float = angle * .3 + (i % 5) * TAU / 5.0 + (i / 5) * .3
		var c: Dictionary = new_crawler(core() + Vector2.from_angle(pod_at) * 118.0, pod_at, false)
		c.wait = (i % 5) * .05 + (i / 5) * .18
		c.vel = Vector2.from_angle(pod_at) * randf_range(220.0, 300.0)
		c.vz = randf_range(300.0, 380.0)
		claim(c)
		crawlers.append(c)

func run_crawlers(delta: float) -> void:
	for i in range(crawlers.size() - 1, -1, -1):
		var c: Dictionary = crawlers[i]
		c.t = float(c.t) + delta
		if float(c.wait) > 0.0:
			c.wait = float(c.wait) - delta
			continue
		c.life = float(c.life) - delta
		var target: Dictionary = sim.find_enemy(int(c.target)) if int(c.target) >= 0 else {}
		if not target.is_empty() and not bool(target.dead):
			c.goal = Vector2(target.pos)
		elif int(c.target) >= 0 or Vector2(c.pos).distance_to(c.goal) < 30.0:
			claim(c)
		var to: Vector2 = Vector2(c.goal) - Vector2(c.pos)
		var dist: float = to.length()
		# The light on its back blinks faster the closer it gets.
		var rate: float = 2.0 + 12.0 * (1.0 - clampf(dist / 500.0, 0.0, 1.0))
		c.blink = 1.0 if fmod(float(c.t) * rate, 1.0) < .3 else 0.0
		match str(c.state):
			"hop", "pounce":
				c.vz = float(c.vz) - (CRAWL_GRAVITY * (1.4 if str(c.state) == "pounce" else 1.0)) * delta
				c.z = float(c.z) + float(c.vz) * delta
				if str(c.state) == "pounce" and not target.is_empty() and not bool(target.dead):
					# It steers a little in the air onto where its mark has gone.
					var g: float = CRAWL_GRAVITY * 1.4
					var left: float = (float(c.vz) + sqrt(maxf(0.0, float(c.vz) * float(c.vz) + 2.0 * g * float(c.z)))) / g
					c.vel = Vector2(c.vel).lerp(to / maxf(left, .05), 1.0 - exp(-5.0 * delta))
				c.pos = Vector2(c.pos) + Vector2(c.vel) * delta
				if str(c.state) == "hop":
					c.vel = Vector2(c.vel) * exp(-delta * 1.2)
					c.face = rotate_toward(float(c.face), to.angle(), 4.0 * delta)
				for k in range(6):
					c.feet[k] = crawler_rest(c, k)
					c.step[k] = -1.0
				if float(c.z) <= 0.0:
					c.z = 0.0
					if str(c.state) == "pounce":
						crawler_boom(i)
						continue
					c.state = "walk"
					puff(c.pos, .5, false)
					noise("latch_click", -10.0, randf_range(1.2, 1.5))
			"walk":
				var want: float = to.angle()
				c.face = rotate_toward(float(c.face), want, CRAWL_TURN * delta)
				var off_line: float = absf(angle_difference(float(c.face), want))
				var speed: float = CRAWL_SPEED * (1.15 if bool(c.child) else 1.0) * (1.0 - .55 * minf(1.0, off_line / 1.2))
				c.vel = Vector2(c.vel).lerp(Vector2.from_angle(float(c.face)) * speed, 1.0 - exp(-7.0 * delta))
				c.pos = Vector2(c.pos) + Vector2(c.vel) * delta
				step_legs(c, delta)
				if dist <= CRAWL_POUNCE and not target.is_empty() and not bool(target.dead):
					c.state = "pounce"
					c.vz = 430.0
					c.vel = to / (2.0 * 430.0 / (CRAWL_GRAVITY * 1.4))
					game.audio.mech("sling_whip", -8.0, randf_range(1.4, 1.7))
		if float(c.life) <= 0.0:
			crawler_boom(i)

func step_legs(c: Dictionary, delta: float) -> void:
	# Two sets of three, in turn: a set stays planted until the body has carried on past it, then all three swing ahead together.
	var speed: float = Vector2(c.vel).length()
	var step_time: float = clampf(18.0 / maxf(speed, 1.0), .05, .1)
	var moving: bool = false
	for k in range(6):
		if float(c.step[k]) >= 0.0:
			moving = true
			c.step[k] = float(c.step[k]) + delta / step_time
			var f: float = minf(1.0, float(c.step[k]))
			c.feet[k] = Vector2(c.from[k]).lerp(c.to[k], f * f * (3.0 - 2.0 * f))
			if float(c.step[k]) >= 1.0:
				c.step[k] = -1.0
				c.feet[k] = c.to[k]
	if moving:
		return
	var worst: Array = [0.0, 0.0]
	for k in range(6):
		worst[LEG_SET[k]] = maxf(float(worst[LEG_SET[k]]), Vector2(c.feet[k]).distance_to(crawler_rest(c, k)))
	var go: int = 0 if float(worst[0]) >= float(worst[1]) else 1
	if float(worst[go]) < crawler_size(c) * .5:
		return
	for k in range(6):
		if LEG_SET[k] == go:
			c.step[k] = 0.0
			c.from[k] = c.feet[k]
			c.to[k] = crawler_rest(c, k) + Vector2(c.vel) * step_time * 1.4

func crawler_boom(i: int) -> void:
	var c: Dictionary = crawlers[i]
	crawlers.remove_at(i)
	var at: Vector2 = c.pos
	var child: bool = bool(c.child)
	blast(at, 70.0 if child else 115.0, false)
	bursts.append({"pos": at, "age": 0.0, "r": 120.0 if child else 190.0, "life": .45})
	scorches.append({"pos": at, "age": 0.0, "r": 46.0 if child else 70.0})
	spray(at, 26, Vector2.ZERO, 760.0)
	field.add_wave(at, 30.0, .7)
	for k in range(7):
		heave(at, Vector2.ZERO, 1.1)
	puff(at, 1.4, true)
	puff(at, 1.1, true)
	heavy(.08, .3)
	noise("hive_pop", -2.0, randf_range(.7, .9))
	if full() and not child:
		for side in [-1.0, 1.0]:
			var way: float = randf() * TAU
			var small: Dictionary = new_crawler(at, way, true)
			small.vel = Vector2.from_angle(way) * 240.0
			small.vz = 330.0
			claim(small)
			crawlers.append(small)

func done() -> void:
	if encore > 0:
		# Full drill: back at the core, it turns for the next line and goes again.
		encore -= 1
		aim = best_aim()
		aim_goal = aim
		drill_run = run_room()
		release(true)
		heavy(.3, .8)
		game.audio.mech("drill_spin", -2.0, 1.3)
		return
	phase = "fold"
	clock = 0.0
	unfold = 1.0
	drops.clear()

# --- what each one does ---

func blade_out(t: float) -> float:
	return 200.0 + BLADE_OUT * sin(t * PI)

func net_out(t: float) -> float:
	return lerpf(NET_OUT, NET_IN, t * t)

func net_out_far(t: float) -> float:
	return lerpf(NET_OUT * 1.55, NET_IN * 2.0, t * t)

func blade_out_far(t: float) -> float:
	return 300.0 + (BLADE_OUT + 200.0) * sin(t * PI)

func lance_spread() -> float:
	# Full: three beams side by side, this far apart.
	return LANCE_WIDE * 2.2 if full() else 0.0

func best_aim() -> float:
	# The way with the most in line.
	var best: float = randf() * TAU
	var most: int = 0
	for k in range(LANCE_TRIES):
		var a: float = TAU * k / LANCE_TRIES
		var count: int = 0
		for e in in_line(a, LANCE_WIDE):
			count += 10 if e.has("siege_boss") else (HARD_PULL if hard(e) else 1)
		if count > most:
			most = count
			best = a
	return best

func in_line(a: float, wide: float) -> Array:
	var way: Vector2 = Vector2.from_angle(a)
	var out: Array = []
	for e in sim.enemies:
		if bool(e.dead):
			continue
		var off: Vector2 = Vector2(e.pos) - core()
		if off.dot(way) > 0.0 and absf(off.dot(way.orthogonal())) <= wide + float(e.get("radius", 20.0)):
			out.append(e)
	return out

func sweep_ring(out_at: float, reach: float, tag: String = "") -> void:
	reach *= grow()
	for e in sim.enemies.duplicate():
		var mark: String = tag + str(e.id)
		if bool(e.dead) or cut.has(mark):
			continue
		if absf(Vector2(e.pos).distance_to(core()) - out_at) <= reach + float(e.get("radius", 20.0)):
			cut[mark] = true
			wash(e)
			game.audio.mech("slash_hit", -6.0, randf_range(.9, 1.2))

func bite(e: Dictionary) -> void:
	if e.has("siege_boss"):
		boss.hit_single(hit_from)
		return
	if warded(e):
		return
	e["shield"] = 0.0
	sim.apply_damage(e, (float(e.hp) + (int(e.members) - 1) * float(e.unit_hp) + 1.0) * 6.0, int(e.members), 0)

func hard(e: Dictionary) -> bool:
	return bool(e.boss) or bool(e.get("elite", false))

func warded(e: Dictionary) -> bool:
	# The eye's shield takes one hit for whatever it is on.
	if not e.has("ward"):
		return false
	e.erase("ward")
	spray(e.pos, 10, Vector2.ZERO, 420.0)
	return true

func wash(e: Dictionary) -> void:
	# What a blast does: the small ones go, a hard one loses a share.
	if e.has("siege_boss"):
		boss.hit_area(hit_from)
		return
	if warded(e):
		return
	if hard(e):
		e["shield"] = 0.0
		nick(e, hard_share())
	else:
		bite(e)

func nick(e: Dictionary, share: float) -> void:
	sim.apply_damage(e, (float(e.hp) + (int(e.members) - 1) * float(e.unit_hp)) * share, int(e.members), 0)

func blast(at: Vector2, radius: float, ring: bool = true) -> void:
	radius *= grow()
	hit_from = at
	for e in sim.enemies.duplicate():
		if not bool(e.dead) and Vector2(e.pos).distance_to(at) <= radius + float(e.get("radius", 20.0)):
			wash(e)
	hit_from = Vector2.INF
	if ring:
		booms.append({"pos": at, "r": radius, "age": 0.0})
	field.add_wave(at, radius * .12, .6)

func nearest(at: Vector2, reach: float) -> Dictionary:
	var best: Dictionary = {}
	for e in sim.enemies:
		if bool(e.dead):
			continue
		var off: float = Vector2(e.pos).distance_to(at)
		if off < reach:
			reach = off
			best = e
	return best

func nearest_hard(at: Vector2, reach: float) -> Dictionary:
	# A hard one in range before anything else.
	var best: Dictionary = {}
	var close: float = reach
	for e in sim.enemies:
		if not bool(e.dead) and hard(e) and Vector2(e.pos).distance_to(at) < close:
			close = Vector2(e.pos).distance_to(at)
			best = e
	return best if not best.is_empty() else nearest(at, reach)

func hardest_few(count: int) -> Array:
	# The hardest and biggest on screen, a few of them, best first.
	var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead) and seen(e.pos))
	alive.sort_custom(func(a, b): return float(a.get("radius", 20.0)) + (1000.0 if hard(a) else 0.0) > float(b.get("radius", 20.0)) + (1000.0 if hard(b) else 0.0))
	return alive.slice(0, count)

func hardest() -> Dictionary:
	# The hardest and biggest on the screen.
	var best: Dictionary = {}
	var most: float = -1.0
	for e in sim.enemies:
		if bool(e.dead) or not seen(e.pos):
			continue
		var weight: float = float(e.get("radius", 20.0)) + (1000.0 if hard(e) else 0.0)
		if weight > most:
			most = weight
			best = e
	return best

func thickest() -> Vector2:
	# Where a shell does the most: the enemy with the most round it, tried a few at a time.
	var best: Vector2 = core() + Vector2.from_angle(randf() * TAU) * 300.0
	var most: int = -1
	var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead))
	for k in range(mini(alive.size(), 14)):
		var at: Vector2 = alive[randi() % alive.size()].pos
		var count: int = 0
		for e in alive:
			if Vector2(e.pos).distance_to(at) <= ORBIT_RING:
				count += 1
		if count > most:
			most = count
			best = at
	return best

# The hive: every cell lets one bee go; the swarm rounds the core once, then each one picks its own.

func launch_swarm() -> void:
	claims.clear()
	for wave_of in range(2 if full() else 1):
		launch_bees(wave_of * .3)

func launch_bees(late: float) -> void:
	for c in range(4):
		var place: Transform2D = transform_of(c)
		var cells: Array = parts.swarm[c].cells
		for k in range(HIVE_CELLS):
			var at: Vector2 = place * Vector2(cells[k])
			var out: Vector2 = (at - core()).normalized()
			missiles.append({"kind": "bee", "pos": at, "vel": out.rotated(randf_range(-.5, .5)) * randf_range(380.0, 520.0), "wait": cell_wait(c, k) + late, "t": 0.0, "trail": PackedVector2Array(),
				"mode": "rise", "ang": (at - core()).angle(), "rad": BEE_RING + randf_range(-40.0, 70.0), "circle": .5 + c * .06 + randf() * .25,
				"speed": 700.0, "target": -1, "goal": at + out * 500.0, "first": k == 0})

func cell_wait(c: int, k: int) -> float:
	return c * .07 + k * .045

func claim(m: Dictionary) -> void:
	# The nearest one not already taken by two others.
	var best: Dictionary = {}
	var reach: float = 1600.0
	for e in sim.enemies:
		if bool(e.dead) or int(claims.get(e.id, 0)) >= 2:
			continue
		var off: float = Vector2(e.pos).distance_to(m.pos)
		if off < reach:
			reach = off
			best = e
	if best.is_empty():
		best = nearest(m.pos, 1600.0)
	if best.is_empty():
		m.target = -1
		m.goal = Vector2(m.pos) + Vector2(m.vel).normalized() * 400.0
		return
	m.target = int(best.id)
	m.goal = Vector2(best.pos)
	claims[best.id] = int(claims.get(best.id, 0)) + 1

func run_missiles(delta: float) -> void:
	for i in range(missiles.size() - 1, -1, -1):
		var m: Dictionary = missiles[i]
		m.wait = float(m.wait) - delta
		if float(m.wait) > 0.0:
			continue
		if not m.has("out"):
			m.out = true
			if bool(m.get("first", false)):
				game.audio.mech("hive_launch", -3.0, randf_range(.9, 1.15))
		m.t = float(m.t) + delta
		var pos: Vector2 = m.pos
		var vel: Vector2 = m.vel
		match str(m.mode):
			"rise":
				vel *= exp(-delta * 3.0)
				if float(m.t) >= .14:
					m.mode = "circle"
			"circle":
				m.ang = float(m.ang) + 3.4 * delta
				var ring_at: Vector2 = core() + Vector2.from_angle(float(m.ang)) * float(m.rad)
				vel = vel.lerp((ring_at - pos) * 7.0, 1.0 - exp(-delta * 9.0)).limit_length(1100.0)
				if float(m.t) >= float(m.circle):
					m.mode = "dive"
					claim(m)
			"dive":
				var target: Dictionary = sim.find_enemy(int(m.target)) if int(m.target) >= 0 else {}
				if not target.is_empty() and not bool(target.dead):
					m.goal = Vector2(target.pos)
				m.speed = minf(1900.0, float(m.speed) + delta * 3200.0)
				vel = vel.lerp((Vector2(m.goal) - pos).normalized() * float(m.speed), 1.0 - exp(-delta * 8.0))
		pos += vel * delta
		m.pos = pos
		m.vel = vel
		var trail: PackedVector2Array = m.trail
		trail.append(pos)
		if trail.size() > 10:
			trail.remove_at(0)
		m.trail = trail
		if (str(m.mode) == "dive" and pos.distance_to(Vector2(m.goal)) <= vel.length() * delta + 16.0) or float(m.t) > 4.0:
			var child: bool = bool(m.get("child", false))
			blast(pos, SWARM_BLAST * (.65 if child else 1.0))
			spray(pos, 7, Vector2.ZERO, 420.0)
			noise("hive_pop", -6.0, randf_range(.85, 1.2))
			missiles.remove_at(i)
			if full() and not child:
				# Full: two sparks fly off each one and go on to the next.
				for side in [-1.0, 1.0]:
					var spark: Dictionary = {"kind": "bee", "pos": pos, "vel": vel.normalized().rotated(side * 1.2) * 600.0, "wait": 0.0, "t": 0.0, "trail": PackedVector2Array(), "mode": "dive", "speed": 900.0, "target": -1, "goal": pos, "child": true}
					claim(spark)
					missiles.append(spark)

# The drill: winds back, runs out through the line, ends in a blow, and comes home.

func run_room() -> float:
	# As far as the tip can go and still be on the field.
	var way: Vector2 = Vector2.from_angle(aim)
	var room: Rect2 = view().grow(-40.0)
	var off: Vector2 = core() - room.position
	var far: Vector2 = room.end - core()
	var reach_x: float = (far.x if way.x > 0.0 else off.x) / maxf(absf(way.x), .001)
	var reach_y: float = (far.y if way.y > 0.0 else off.y) / maxf(absf(way.y), .001)
	return clampf(minf(reach_x, reach_y) - DRILL_TIP, 100.0, DRILL_RUN)

func drill_offset() -> Vector2:
	var way: Vector2 = Vector2.from_angle(aim)
	match phase:
		"charge":
			var c: float = minf(clock / float(CHARGE.ram), 1.0)
			return -way * 34.0 * smoothstep(0.0, 1.0, c) + way.orthogonal() * sin(clock * 95.0) * 3.0 * c
		"fire":
			var t: float = minf(clock / fire_len, 1.0)
			var out: float = drill_run * (1.0 - smoothstep(.5, 1.0, t))
			var buzz: float = 0.0
			if t < DRILL_HIT:
				out = lerpf(-34.0, drill_run, pow(t / DRILL_HIT, 2.0))
			elif t < .5:
				buzz = 4.0
			return way * out + way.orthogonal() * sin(clock * 95.0) * buzz
	return Vector2.ZERO

func drill_tip_at() -> Vector2:
	return heart_at() + Vector2.from_angle(aim) * DRILL_TIP

func run_drill(t: float, delta: float) -> void:
	var tip: Vector2 = drill_tip_at()
	var heart: Vector2 = heart_at()
	for e in sim.enemies.duplicate():
		if bool(e.dead) or cut.has(e.id):
			continue
		var at: Vector2 = e.pos
		var reach: float = DRILL_WIDE * grow() + float(e.get("radius", 20.0))
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, heart, tip)
		var swept: Vector2 = Geometry2D.get_closest_point_to_segment(at, drill_tip, tip)
		if at.distance_to(near) <= reach or at.distance_to(swept) <= reach:
			cut[e.id] = true
			bite(e)
			stall(.03)
			var side: float = 1.0 if (at - heart).cross(tip - heart) < 0.0 else -1.0
			spray(at, 12, Vector2.from_angle(aim).orthogonal() * side, 680.0, .7)
			field.add_wave(at, 8.0, .35)
			noise("drill_hit", -3.0, randf_range(.9, 1.15))
	drill_tip = tip
	if t < .5:
		spin_rate = 46.0
	if t >= DRILL_HIT and not struck:
		struck = true
		blast(tip, DRILL_BLAST)
		booms.append({"pos": tip, "r": DRILL_BLAST * 1.6, "age": 0.0})
		spray(tip, 50, Vector2.from_angle(aim), 950.0, 1.0)
		heavy(.6, 1.5)
		stall(.12)
		game.audio.mech("drill_boom", 4.0, 1.0)
		game.audio.mech("quake_boom", -2.0, 1.2)
	if t > DRILL_HIT and t < .5:
		# Grinding into what is left: the sparks come back off it.
		spray(tip, 3, -Vector2.from_angle(aim), 560.0, .9)
		field.trauma = minf(.6, field.trauma + delta * 2.0)

# The well: thrown out onto the thickest of them, it drags them in and goes off.

func well_spot() -> Vector2:
	var at: Vector2 = thickest()
	var off: Vector2 = at - core()
	if off.length() > WELL_RANGE:
		at = core() + off.normalized() * WELL_RANGE
	if off.length() < 220.0:
		at = core() + Vector2.from_angle(off.angle()) * 220.0
	return on_field(at, 120.0)

func view() -> Rect2:
	# What is on screen, in the field's own units, clear of the bars top and bottom.
	var screen: Rect2 = get_viewport_rect()
	screen = Rect2(screen.position + Vector2(0.0, VIEW_TOP), screen.size - Vector2(0.0, VIEW_TOP + VIEW_BOTTOM))
	return get_global_transform_with_canvas().affine_inverse() * screen

func on_field(at: Vector2, margin: float) -> Vector2:
	var room: Rect2 = view().grow(-margin)
	return Vector2(clampf(at.x, room.position.x, room.end.x), clampf(at.y, room.position.y, room.end.y))

func seen(at: Vector2) -> bool:
	return on_field(at, 60.0).distance_to(at) < 1.0

func well_size(t: float) -> float:
	if t < WELL_FALL:
		return 18.0 + 46.0 * smoothstep(.02, .45, t)
	if t < WELL_FALL + .05:
		return lerpf(64.0, 0.0, (t - WELL_FALL) / .05)
	return 0.0

func second_well(first: Vector2) -> Vector2:
	# The other thick place, well away from the first.
	var best: Vector2 = on_field(core() + (core() - first), 120.0)
	var most: int = -1
	var alive: Array = sim.enemies.filter(func(e): return not bool(e.dead) and Vector2(e.pos).distance_to(first) > 380.0)
	for k in range(mini(alive.size(), 14)):
		var at: Vector2 = alive[randi() % alive.size()].pos
		var count: int = 0
		for e in alive:
			if Vector2(e.pos).distance_to(at) <= ORBIT_RING:
				count += 1
		if count > most:
			most = count
			best = on_field(at, 120.0)
	return best

func pull_in(delta: float, power: float) -> void:
	for e in sim.enemies:
		if bool(e.dead) or bool(e.boss) or e.has("siege_boss"):
			continue
		var tug: Vector2 = e.get("tug", Vector2.ZERO)
		var line: Vector2 = Vector2(e.pos) - tug  # where it would be
		var well: Vector2 = wells[0]
		for at in wells:
			if line.distance_to(at) < line.distance_to(well):
				well = at
		var off: float = line.distance_to(well)
		if off > WELL_REACH * grow():
			continue
		var close: float = 1.0 - off / (WELL_REACH * grow())
		var goal: Vector2 = (well - line) * (.45 + .55 * close)
		e.tug = tug.lerp(goal, 1.0 - exp(-delta * 5.0 * power))
		e.age = maxf(0.0, float(e.age) - delta)
		tugged[e.id] = true

# The prism: light gathers in it, comes out a fan of seven, and the fan sweeps from one side to the other.

func prism_turn() -> float:
	match phase:
		"charge":
			return -PRISM_SWEEP * smoothstep(0.0, 1.0, minf(clock / float(CHARGE.prism), 1.0))
		"fire":
			var t: float = minf(clock / fire_len, 1.0)
			if full():
				return PRISM_SWEEP * ((smoothstep(.04, .46, t) - smoothstep(.54, .92, t)) * 2.0 - 1.0)
			return PRISM_SWEEP * (smoothstep(.06, .82, t) * 2.0 - 1.0)
	return 0.0

func prism_back(t: float) -> bool:
	return full() and t > .5

func prism_end() -> float:
	return .95 if full() else .9

func prism_exit() -> Vector2:
	return core() + Vector2.from_angle(aim + prism_turn()) * PRISM_EXIT

func ray_angles(t: float) -> Array:
	var spread: float = PRISM_SPREAD * (1.0 - smoothstep(prism_end() - .08, 1.0, t))
	var out: Array = []
	for k in range(PRISM_RAYS):
		out.append(aim + prism_turn() + lerpf(-spread, spread, float(k) / (PRISM_RAYS - 1)))
	return out

func run_prism(t: float) -> void:
	var rays: Array = ray_angles(t)
	if t >= .04 and t < prism_end():
		var exit: Vector2 = prism_exit()
		for e in sim.enemies.duplicate():
			if bool(e.dead):
				continue
			var off: Vector2 = Vector2(e.pos) - exit
			var far: float = off.length()
			if far < 20.0:
				continue
			var wide: float = (PRISM_WIDE * grow() + float(e.get("radius", 20.0))) / far
			for k in range(PRISM_RAYS):
				var hit: String = "%d:%d:%d" % [int(e.id), k, 1 if prism_back(t) else 0]
				if cut.has(hit) or bool(e.dead):
					continue
				var from: float = float(ray_prev[k])
				var span: float = wrapf(float(rays[k]) - from, -PI, PI)
				var at: float = wrapf(off.angle() - from, -PI, PI)
				if at >= minf(0.0, span) - wide and at <= maxf(0.0, span) + wide:
					cut[hit] = true
					wash(e)
					spray(e.pos, 6, Vector2.from_angle(float(rays[k])), 520.0, .6)
					booms.append({"pos": Vector2(e.pos), "r": 34.0, "age": .15})
					noise("kill_energy", -6.0, randf_range(1.0, 1.3))
	if t >= prism_end() and not struck:
		# The fan goes out in motes along its length.
		struck = true
		var exit_at: Vector2 = prism_exit()
		for k in range(PRISM_RAYS):
			for n in range(6):
				spray(exit_at + Vector2.from_angle(float(rays[k])) * (80.0 + n * 150.0), 2, Vector2.ZERO, 120.0)
	ray_prev = rays

func call_orbit() -> void:
	var count: int = 14 if full() else 7
	for k in range(count):
		var last: bool = full() and k == count - 1
		strikes.append({"pos": thickest(), "t": -ORBIT_FALL - k * ORBIT_GAP - (.25 if last else 0.0), "hit": false, "r": ORBIT_RING * (2.2 if last else 1.0)})

func run_strikes(delta: float) -> void:
	for i in range(strikes.size() - 1, -1, -1):
		var s: Dictionary = strikes[i]
		s.t = float(s.t) + delta
		if float(s.t) >= 0.0 and not bool(s.hit):
			s.hit = true
			blast(s.pos, float(s.r))
			heavy(.2, .6)
			game.audio.mech("hammer_blow", 3.0, .75)
			game.audio.mech("quake_boom", -3.0, 1.2)
		if float(s.t) >= .3:
			strikes.remove_at(i)

# The spike: shot up off the screen, it comes back down on the hardest one there and drives a shock out round it.

func spike_lean() -> float:
	# Up and to the side the fighting is on, so the arrows stay clear.
	return -PI * .5 + (SPIKE_LEAN if cos(aim) >= 0.0 else -SPIKE_LEAN)

func spike_gone(i: int) -> bool:
	# The spike's own two parts leave with it; the launcher stays. The chakram flies whole.
	if form == "chakram":
		return phase == "fold" or (phase == "fire" and not chakram.is_empty())
	if form == "crawler":
		return phase in ["fire", "fold"]  # out of their cradles and away
	return form == "spike" and (i == 2 or i == 3) and (phase == "fold" or (phase == "fire" and clock > .22))

func spike_fall() -> float:
	return SPIKE_FALL * float(FIRE.spike)

func run_spike() -> void:
	for n in range(drops.size()):
		var d: Dictionary = drops[n]
		var lock: float = float(d.lock)
		var mark: Dictionary = d.prey
		if clock < lock - spike_fall() and not mark.is_empty():
			if bool(mark.dead):
				var others: Array = hardest_few(FULL_SPIKES + 1).filter(func(e): return not drops.any(func(o): return o.prey == e))
				d.prey = others[0] if not others.is_empty() else {}
			else:
				d.at = Vector2(mark.pos)
		var at: Vector2 = d.at
		if clock >= lock and not bool(d.struck):
			d.struck = true
			mark = d.prey
			if not mark.is_empty() and not bool(mark.dead) and Vector2(mark.pos).distance_to(at) < 80.0:
				bite(mark)
			blast(at, SPIKE_BLAST)
			nails.append({"pos": at, "tilt": float(d.tilt), "age": 0.0})
			booms.append({"pos": at, "r": SPIKE_RING * 1.2, "age": 0.0})
			spray(at, 80, Vector2.ZERO, 1000.0)
			field.add_wave(at, 60.0, 1.0)
			heavy(.8, 1.8)
			stall(.16)
			game.audio.mech("drill_boom", 5.0, .8 + n * .06)
			game.audio.mech("quake_boom", 4.0, .9)
			game.audio.mech("hammer_blow", 2.0, .7)
		if bool(d.struck):
			# The shock runs out along the ground and takes what it reaches.
			var out: float = spike_ring(clock - lock)
			for e in sim.enemies.duplicate():
				var hit: String = "%d:%d" % [n, int(e.id)]
				if bool(e.dead) or cut.has(hit):
					continue
				if Vector2(e.pos).distance_to(at) <= out + float(e.get("radius", 20.0)):
					cut[hit] = true
					wash(e)
					spray(e.pos, 5, (Vector2(e.pos) - at).normalized(), 520.0, .5)

func spike_ring(since: float) -> float:
	return SPIKE_RING * grow() * (1.0 - pow(1.0 - clampf(since / .32, 0.0, 1.0), 2.0))

# The phase turrets: thrown off the core onto the field, ten seconds of fire, then they go off.

func deploy(count: int, life: float) -> void:
	for i in range(count):
		var to: Vector2 = on_field(core() + Vector2.from_angle(angle + i * TAU / count + randf_range(-.2, .2)) * randf_range(PHANTOM_OUT, PHANTOM_OUT + 120.0), 90.0)
		to.y = maxf(to.y, core().y - CODE_OVER + 130.0)  # clear of the strings over the core
		pods.append({"pos": to, "from": transform_of(i % 6).origin, "land": -i * .06, "life": life, "due": .35 + i * .04, "kick": 0.0, "face": (to - core()).angle()})

func pod_at(p: Dictionary) -> Vector2:
	var land: float = clampf(float(p.land), 0.0, 1.0)
	var flight: Vector2 = Vector2(p.from).lerp(p.pos, 1.0 - pow(1.0 - land, 3.0))
	return flight

func run_pods(delta: float) -> void:
	for i in range(pods.size() - 1, -1, -1):
		var p: Dictionary = pods[i]
		p.life = float(p.life) - delta
		p.kick = maxf(0.0, float(p.kick) - delta * 7.0)
		if float(p.life) <= 0.0:
			blast(p.pos, PHANTOM_POP)
			spray(p.pos, 22, Vector2.ZERO, 700.0)
			noise("hive_pop", 0.0, .7)
			pods.remove_at(i)
			continue
		if float(p.land) < 1.0:
			p.land = float(p.land) + delta / .3
			if float(p.land) >= 1.0:
				booms.append({"pos": p.pos, "r": 70.0, "age": 0.0})
				spray(p.pos, 14, Vector2.ZERO, 500.0)
				field.add_wave(p.pos, 16.0, .6)
				field.trauma = minf(.6, field.trauma + .08)
				game.audio.mech("lever_thunk", -2.0, 1.1 + i * .04)
			continue
		var e: Dictionary = nearest_hard(p.pos, PHANTOM_RANGE)
		if not e.is_empty():
			p.face = lerp_angle(float(p.face), (Vector2(e.pos) - Vector2(p.pos)).angle(), 1.0 - exp(-delta * 14.0))
		p.due = float(p.due) - delta
		if float(p.due) <= 0.0:
			p.due = PHANTOM_GAP
			if not e.is_empty():
				var muzzle: Vector2 = Vector2(p.pos) + Vector2.from_angle(float(p.face)) * 50.0
				shots.append({"from": muzzle, "to": Vector2(e.pos), "age": 0.0})
				spray(e.pos, 6, (Vector2(e.pos) - muzzle).normalized(), 520.0, .8)
				var landed_at: Vector2 = e.pos
				if e.has("siege_boss"):
					boss.hit_phantom(p.pos)
				else:
					bite(e)
				for other in sim.enemies.duplicate():
					if not bool(other.dead) and Vector2(other.pos).distance_to(landed_at) <= PHANTOM_SPLASH + float(other.get("radius", 20.0)):
						wash(other)
				p.kick = 1.0
				noise("phantom_zap", -6.0, randf_range(.9, 1.2))

# --- where each part stands ---

func flame_turn() -> float:
	if phase != "fire" or form != "flame":
		return 0.0
	var t: float = minf(clock / fire_len, 1.0)
	return FLAME_SWEEP * (smoothstep(.0, 1.0, t) * 2.0 - 1.0)

func home_of(i: int, drawn: float) -> Transform2D:
	var pull: float = clampf(drawn, 0.0, 1.0)
	var way: Vector2 = Vector2.from_angle(aim)
	var t: float = minf(clock / fire_len, 1.0) if phase == "fire" else 0.0
	match form:
		"chakram":
			return Transform2D(spin * .3, core() + way * 210.0)
		"needles":
			var turn: float = spin * .25 + i * TAU / 6.0
			return Transform2D(turn, core() - Vector2.from_angle(turn) * 12.0 * barrel_kick[i])
		"fissure":
			var sink: float = smoothstep(0.0, .12, t) if phase == "fire" else 0.0
			return Transform2D(aim + i * TAU / 5.0, Vector2(1.0 - .35 * sink, 1.0 - .35 * sink), 0.0, core())
		"flame":
			return Transform2D(aim + flame_turn(), core())
		"crawler":
			var at: float = angle * .3 + i * TAU / 5.0
			return Transform2D(at, core())
		"lance":
			var kick: float = -40.0 * maxf(0.0, 1.0 - t * 2.0) if phase == "fire" else 0.0
			return Transform2D(aim, core() + way * kick)
		"blades":
			# Folded on the hub, each one snaps out on its hinge.
			var at: float = angle + i * TAU / 3.0
			var out: float = BLADE_OUT * sin(t * PI)
			var size_now: float = lerpf(.35, 1.0, pull)
			return Transform2D(at + (1.0 - pull) * 1.8, Vector2(size_now, size_now), 0.0, core() + Vector2.from_angle(at) * out)
		"swarm":
			var at: float = PI * .25 + i * PI * .5
			var shake: float = 0.0
			if phase == "charge":
				shake = 2.5
			elif phase == "fire":
				shake = 3.0 * (1.0 - smoothstep(.3, .6, t))
			return Transform2D(at, core() + Vector2.from_angle(at) * sin(clock * 80.0 + i * 1.7) * shake)
		"gravity":
			return Transform2D(angle + i * TAU / 6.0, core())
		"orbit":
			var at: float = angle * .2 + i * TAU / 7.0
			var gone: float = maxf(0.0, t * fire_len - i * .07)
			return Transform2D(at, core() + Vector2.from_angle(at) * gone * gone * 2600.0)
		"ram":
			return Transform2D(aim, core() + drill_offset())
		"spike":
			var lean: float = spike_lean()
			var up: Vector2 = Vector2.from_angle(lean)
			var at: Vector2 = core()
			if phase == "charge":
				var c: float = minf(clock / float(CHARGE.spike), 1.0)
				at += up.orthogonal() * sin(clock * 80.0) * 3.0 * c
			var gone: float = clock if phase == "fire" else 0.0
			if i == 2 or i == 3:
				if phase == "charge":
					at -= up * 14.0 * minf(clock / float(CHARGE.spike), 1.0)
				at += up * 3000.0 * pow(minf(gone / .22, 1.0), 2.0)
			elif phase == "fire":
				at -= up * 26.0 * maxf(0.0, 1.0 - gone / .24)
			return Transform2D(lean, at)
		"net":
			var at: float = i * TAU / 5.0 - PI * .5 + angle * .1
			return Transform2D(at, core() + Vector2.from_angle(at) * net_out(t))
		"phantom":
			var at: float = angle + i * TAU / 6.0
			return Transform2D(at, core() + Vector2.from_angle(at) * PHANTOM_DOCK)
		"prism":
			return Transform2D(aim + prism_turn(), core())
		"rewind":
			return Transform2D(angle + i * TAU / 6.0, core())
	return Transform2D.IDENTITY

func plasma_stow(i: int) -> float:
	# Taking the torch apart: the fork closes first, the coils slide off in turn, the reactor goes back in last.
	if phase != "fold":
		return 0.0
	var start: float = [.55, .32, .22, .12, 0.0][i]
	return smoothstep(0.0, 1.0, clampf((1.0 - unfold - start) / .42, 0.0, 1.0))

func plasma_place(i: int, drawn: float) -> Transform2D:
	var home: Transform2D = home_of(i, drawn)
	var go: float = maxf(clampf(1.0 - drawn, -.2, 1.0), plasma_stow(i))
	var mid: Vector2 = parts.flame[i].mid
	var local := Transform2D.IDENTITY
	match i:
		0:
			# The reactor comes out of the core along the barrel's line.
			local = Transform2D(0.0, Vector2(-95.0 * go, 0.0)) * Transform2D(0.0, mid) * Transform2D(0.0, Vector2(1.0 - .5 * maxf(go, 0.0), 1.0), 0.0, Vector2.ZERO) * Transform2D(0.0, -mid)
		1, 2, 3:
			# A coil swings in edge-on from the side, flips square onto the barrel and slides home.
			var side: float = 1.0 if i % 2 == 1 else -1.0
			local = Transform2D(0.0, Vector2(0.0, side * 120.0 * go)) * Transform2D(0.0, mid) * Transform2D(side * 1.4 * go, Vector2(1.0, 1.0 - .55 * maxf(go, 0.0)), 0.0, Vector2.ZERO) * Transform2D(0.0, -mid)
		4:
			# The fork comes up the barrel closed and opens its prongs.
			local = Transform2D(0.0, Vector2(50.0 * maxf(go, 0.0), 0.0)) * Transform2D(0.0, mid) * Transform2D(0.0, Vector2(1.0, maxf(.08, 1.0 - go)), 0.0, Vector2.ZERO) * Transform2D(0.0, -mid)
	return home * local

func transform_of(i: int) -> Transform2D:
	var drawn: float = clampf(seat[i], -.4, 1.3)
	if form == "flame":
		return plasma_place(i, drawn)
	if form == "ring":
		var at: float = angle + i * TAU / 5.0
		return Transform2D(at + (1.0 - drawn) * .42, core() + Vector2.from_angle(at) * (1.0 - drawn) * LOOSE)
	# Every part drives home the same way: in along its own length, hard.
	var place: Transform2D = home_of(i, drawn)
	place.origin += place.x.normalized() * (1.0 - drawn) * SLAM
	return place

func opened() -> float:
	if phase == "fold":
		if form == "flame":
			return 1.0 - smoothstep(.85, 1.0, 1.0 - unfold)  # it takes itself apart in view
		return unfold
	if phase in ["work", "bonus", "charge", "fire"]:
		return smoothstep(.1, .8, unfold)
	return 0.0

func _draw() -> void:
	draw_arena()
	for p in pods:
		draw_pod(p)
	draw_well()
	draw_tier()
	for n in nails:
		draw_spike(n.pos, float(n.tilt), 1.0 - smoothstep(NAIL_LIFE - 1.0, NAIL_LIFE, float(n.age)))
	draw_ground()
	for c in crawlers:
		draw_crawler(c)
	draw_bits()
	draw_chakram()
	if form == "spike" and phase == "fire":
		for d in drops:
			var lock: float = float(d.lock)
			if clock >= lock - spike_fall() and clock < lock:
				draw_spike(Vector2(d.at) - Vector2.from_angle(PI * .5 + float(d.tilt)) * 1400.0 * (lock - clock) / spike_fall(), float(d.tilt), 1.0)
	var a: float = opened()
	if a <= 0.0 or not parts.has(form):
		return
	var set_of: Array = parts[form]
	for i in range(set_of.size()):
		var part: Dictionary = set_of[i]
		var home: float = clampf(seat[i], 0.0, 1.0)
		if form != "ring" and not seated[i] and home < .04:
			if picked < 0:
				continue
			draw_set_transform_matrix(home_of(i, 1.0))
			for edge in edges_of(part):
				draw_polyline(edge, Color(field.DIM, GHOST * a), 1.0, true)
			continue
		if (form == "phantom" and phase == "fire") or spike_gone(i):
			continue
		draw_set_transform_matrix(transform_of(i))
		for fill in part.fills:
			draw_colored_polygon(fill, Color(field.BG, (.72 + .24 * home) * a))
		for edge in edges_of(part):
			draw_polyline(edge, Color(field.GREY.lerp(field.INK, home), (.55 + .45 * home) * a), 1.6, true)
		for slot in part.lines:
			draw_polyline(slot, Color(field.DIM, a), 1.2, true)
		draw_polyline(part.strip, Color(field.DIM, a), 2.0, true)
	if form == "flame" and full():
		# Full: a second torch, the first turned about the core, so the second stream has somewhere to come from.
		var flip: Transform2D = Transform2D(PI, core()) * Transform2D(0.0, -core())
		for i in range(set_of.size()):
			if not seated[i] and seat[i] < .04:
				continue
			var part: Dictionary = set_of[i]
			draw_set_transform_matrix(flip * transform_of(i))
			for fill in part.fills:
				draw_colored_polygon(fill, Color(field.BG, .95 * a))
			for edge in edges_of(part):
				draw_polyline(edge, Color(field.INK, a), 1.6, true)
			draw_polyline(part.strip, Color(CYAN, a * .8), 2.4, true)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if form == "blades" and phase == "fire" and full():
		# Full: three more blades on the outside, turning the other way.
		var t: float = minf(clock / fire_len, 1.0)
		for k in range(3):
			var at: float = -angle + k * TAU / 3.0 + PI / 3.0
			draw_set_transform_matrix(Transform2D(at, Vector2(1.25, -1.25), 0.0, core() + Vector2.from_angle(at) * (BLADE_OUT + 200.0) * sin(t * PI)))
			for fill in parts.blades[0].fills:
				draw_colored_polygon(fill, Color(field.BG, .95 * a))
			draw_polyline(parts.blades[0].edge, Color(field.INK, a), 1.6, true)
			draw_polyline(parts.blades[0].strip, Color(field.ACCENT, a), 2.0, true)
	if form == "ram" and seat[2] > .5:
		# The flutes run up the shaft as it turns.
		draw_set_transform_matrix(transform_of(2))
		for k in range(8):
			var x: float = 192.0 + fposmod(k * 19.0 - spin * 24.0, 152.0)
			if x + 14.0 > 338.0:
				continue
			var h: float = 26.0 - (x - 190.0) * .04
			draw_line(Vector2(x, -h), Vector2(x + 14.0, h), Color(field.INK, .8 * a), 1.6, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func tier_arc(k: int) -> Vector2:
	# Where segment k of the overload ring starts and ends.
	var from: float = -PI * .5 + k * TAU / 3.0 + .09
	return Vector2(from, from + TAU / 3.0 - .18)

func draw_tier() -> void:
	var at: Vector2 = heart_at()
	for k in range(3):
		var arc: Vector2 = tier_arc(k)
		draw_arc(at, TIER_RING, arc.x, arc.y, 24, Color(field.DIM, .7), 3.0, true)

func draw_cards() -> void:
	# Over each string, a small picture of the attack and its name.
	if not can_type() or boss.counter_open() or picking or ending != "":
		return
	for k in range(2):
		var alpha: float = card_alpha(k)
		if alpha <= 0.0:
			continue
		var f: String = str(cards[k].form)
		var name: String = TranslationServer.translate(str(NAMES[f]))
		# A long name (German, Russian) shrinks so the two never run into each other.
		var size: int = 22
		while size > 13 and field.font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 54.0 > CARD_SIDE * 2.0 - 30.0:
			size -= 1
		var width: float = field.font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 54.0
		var at: Vector2 = card_at(k) + Vector2(-width * .5, -54.0)
		bed.draw_texture_rect(field.GlowTexture, Rect2(at + Vector2(-30.0, -46.0), Vector2(width + 60.0, 70.0)), false, Color(field.BG, .85 * alpha))
		draw_icon(f, at + Vector2(22.0, -8.0), alpha, bed)
		bed.draw_string(field.font, at + Vector2(54.0, 0.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(field.INK, alpha))

func draw_icon(f: String, at: Vector2, alpha: float, canvas: CanvasItem = null, big: float = 1.0) -> void:
	if canvas == null:
		canvas = self
	var icon: Dictionary = icons[f]
	var size: float = float(icon.scale) * big
	var place: Transform2D = Transform2D(0.0, Vector2(size, size), 0.0, at) * Transform2D(0.0, -Vector2(icon.middle))
	for i in range(parts[f].size()):
		canvas.draw_set_transform_matrix(place * Transform2D(icon.poses[i]))
		for fill in parts[f][i].fills:
			canvas.draw_colored_polygon(fill, Color(field.BG, alpha))
		for edge in edges_of(parts[f][i]):
			canvas.draw_polyline(edge, Color(field.INK, alpha), -1.0)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_pick() -> void:
	if not picking:
		return
	var c: CanvasItem = pick_layer
	var middle: Vector2 = core()
	var t: float = pick_clock
	var show: float = smoothstep(0.0, .25, t) if chosen < 0 else 1.0
	# The dark veil opens once the card is on its way, so the core it lands on is seen.
	var veil: float = .97 * show if chosen < 0 else .97 * (1.0 - smoothstep(PICK_FLY, PICK_HIT, t) * .55) * (1.0 - smoothstep(PICK_HIT + .2, PICK_LEN, t))
	c.draw_rect(Rect2(middle - Vector2(3000.0, 2000.0), Vector2(6000.0, 4000.0)), Color(field.BG, veil))
	var head_a: float = show if chosen < 0 else 1.0 - smoothstep(0.0, .15, t)
	var head: String = TranslationServer.translate("第 %d 波结束 · 选一个升级") % maxi(1, sim.wave - 1)
	centred(c, head, middle + Vector2(0.0, -290.0), 30, Color(field.INK, head_a))
	if chosen < 0:
		centred(c, TranslationServer.translate("方向键或鼠标点击选择"), middle + Vector2(0.0, -255.0), 15, Color(field.DIM, head_a))
	for k in range(offer.size()):
		var card: Dictionary = offer[k]
		var at: Vector2 = pick_card_at(k)
		if chosen < 0:
			var lift: float = pick_hover_t[k]
			var calm: float = 1.0 - .3 * (1.0 - lift) * (1.0 if pick_hover >= 0 else 0.0)
			draw_card(c, card, k, at + Vector2(0.0, -12.0 * lift), show * calm, lift)
		elif k != chosen:
			draw_shatter(c, card, k, at, t)
		else:
			draw_flight(c, card, k, at, t, middle)
	if chosen >= 0 and t >= PICK_HIT:
		draw_landing(c, offer[chosen], middle, t - PICK_HIT)

func draw_card(c: CanvasItem, card: Dictionary, k: int, at: Vector2, alpha: float, lift: float) -> void:
	# The key that takes it, then its picture, its name and what it does.
	var way: Vector2 = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT][k]
	if lift > 0.0:
		c.draw_texture_rect(field.GlowTexture, Rect2(at + Vector2(-170.0, -210.0), Vector2(340.0, 340.0)), false, Color(1.0, .92, .7, .16 * lift * alpha))
	key_glyph(c, at + Vector2(0.0, -150.0), way, Color(field.ACCENT.lerp(Color.WHITE, .35 * lift), alpha))
	draw_card_face(c, card, at, alpha, 1.0 + .06 * lift)
	var title: String = card_title(card)
	var title_size: int = 26
	var title_width: float = PICK_SIDE - 40.0
	# Long names (German, Russian) shrink to stay within their card, then break onto two lines.
	while title_size > 19 and field.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > title_width:
		title_size -= 1
	var title_color: Color = Color(field.INK if card.kind != "weapon" else field.ACCENT, alpha)
	var drop: float = 0.0
	if field.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > title_width:
		c.draw_multiline_string(field.font, at + Vector2(-title_width * .5, 58.0), title, HORIZONTAL_ALIGNMENT_CENTER, title_width, title_size, 3, title_color)
		drop = field.font.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, title_width, title_size, 3).y - field.font.get_height(title_size)
	else:
		centred(c, title, at + Vector2(0.0, 58.0), title_size, title_color)
	centred_wrap(c, card_line(card), at + Vector2(0.0, 96.0 + drop), 17, PICK_SIDE - 70.0, Color(field.GREY, alpha))
	if lift > 0.0:
		# Under the hovered card, a hairline that says it is the one a click takes.
		var w: float = 90.0 * lift
		c.draw_line(at + Vector2(-w, 168.0), at + Vector2(w, 168.0), Color(field.ACCENT, .8 * lift * alpha), 1.5, true)

func draw_card_face(c: CanvasItem, card: Dictionary, at: Vector2, alpha: float, size: float) -> void:
	if card.has("form"):
		draw_icon(str(card.form), at + Vector2(0.0, -40.0), alpha, c, 2.3 * size)
	else:
		c.draw_set_transform(at + Vector2(0.0, -40.0), 0.0, Vector2.ONE * size)
		perk_glyph(c, str(card.kind), Vector2.ZERO, Color(field.INK, alpha))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_shatter(c: CanvasItem, card: Dictionary, k: int, at: Vector2, t: float) -> void:
	# The cards not taken break into shards that fly apart and go out.
	var q: float = clampf(t / .5, 0.0, 1.0)
	if q >= 1.0:
		return
	var fade: float = 1.0 - q
	if t < .06:
		draw_card(c, card, k, at, 1.0 - t / .06, 0.0)
	var out: float = 1.0 - pow(1.0 - q, 2.0)
	for j in range(16):
		var a: float = j * 2.399 + k * 1.3
		var d: Vector2 = Vector2.from_angle(a)
		var origin: Vector2 = at + Vector2(sin(j * 3.7) * 120.0, cos(j * 2.3) * 140.0 - 20.0)
		var p: Vector2 = origin + d * out * (90.0 + 60.0 * (j % 4)) + Vector2(0.0, 160.0 * q * q)
		var s: float = 6.0 + 5.0 * (j % 3)
		var spin: float = a + q * (6.0 + j % 5)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(spin) * s, p + Vector2.from_angle(spin + 2.3) * s * .6, p + Vector2.from_angle(spin - 2.1) * s * .8]), Color(field.INK if j % 3 else field.GREY, .8 * fade))

func draw_flight(c: CanvasItem, card: Dictionary, k: int, at: Vector2, t: float, middle: Vector2) -> void:
	if t < PICK_FLY:
		# It flares where it is first.
		var f: float = t / PICK_FLY
		c.draw_texture_rect(field.GlowTexture, Rect2(at + Vector2(-180.0, -220.0), Vector2(360.0, 360.0)), false, Color(1.0, .92, .7, .5 * (1.0 - f)))
		draw_card(c, card, k, at + Vector2(0.0, -12.0 - 10.0 * f), 1.0, 1.0)
		return
	if t >= PICK_HIT:
		return
	# Then along an arc onto the core, shrinking, a white trail behind it.
	var u: float = (t - PICK_FLY) / (PICK_HIT - PICK_FLY)
	var e: float = u * u * (3.0 - 2.0 * u)
	var from: Vector2 = at + Vector2(0.0, -40.0)
	var lift: Vector2 = (from + middle) * .5 + Vector2(0.0, -180.0)
	var pos: Vector2 = from.lerp(lift, e).lerp(lift.lerp(middle, e), e)
	for j in range(8):
		var back: float = maxf(0.0, e - j * .035)
		var tp: Vector2 = from.lerp(lift, back).lerp(lift.lerp(middle, back), back)
		c.draw_circle(tp, 7.0 * (1.0 - j / 8.0), Color(1, 1, 1, .5 * (1.0 - j / 8.0)))
	c.draw_texture_rect(field.GlowTexture, Rect2(pos - Vector2.ONE * 90.0, Vector2.ONE * 180.0), false, Color(1.0, .92, .7, .45))
	var size: float = lerpf(1.1, .55, e)
	if card.has("form"):
		draw_icon(str(card.form), pos, 1.0, c, 2.3 * size)
	else:
		c.draw_set_transform(pos, e * TAU, Vector2.ONE * size)
		perk_glyph(c, str(card.kind), Vector2.ZERO, Color(field.INK, 1.0))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_landing(c: CanvasItem, card: Dictionary, middle: Vector2, v: float) -> void:
	# On the core: a white flash, the piece slammed home with a little overshoot, two rings and
	# sparks running out across the field.
	var left: float = PICK_LEN - PICK_HIT
	var fade: float = 1.0 - clampf(v / left, 0.0, 1.0)
	if v < .25:
		var f: float = 1.0 - v / .25
		c.draw_texture_rect(field.GlowTexture, Rect2(middle - Vector2.ONE * 260.0, Vector2.ONE * 520.0), false, Color(1, 1, 1, .85 * f))
		c.draw_circle(middle, 70.0 + 60.0 * (1.0 - f), Color(1, 1, 1, .35 * f * f))
	var slam: float = .55 * (1.0 + .45 * exp(-v * 10.0) * cos(v * 26.0))
	if card.has("form"):
		draw_icon(str(card.form), middle, fade, c, 2.3 * slam)
	else:
		c.draw_set_transform(middle, 0.0, Vector2.ONE * slam)
		perk_glyph(c, str(card.kind), Vector2.ZERO, Color(field.INK, fade))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
	for j in range(2):
		var q: float = clampf((v - j * .1) / .55, 0.0, 1.0)
		if q > 0.0 and q < 1.0:
			var out: float = 1.0 - pow(1.0 - q, 3.0)
			c.draw_arc(middle, 60.0 + (j * 120.0 + 260.0) * out, 0.0, TAU, 96, Color(field.ACCENT if j == 0 else field.INK, .9 * (1.0 - q)), 3.0 * (1.0 - q) + .8, true)
	var s: float = clampf(v / .45, 0.0, 1.0)
	if s < 1.0:
		for j in range(18):
			var d: Vector2 = Vector2.from_angle(j * TAU / 18.0 + .2)
			var a0: float = 70.0 + 300.0 * (1.0 - pow(1.0 - s, 2.0))
			c.draw_line(middle + d * a0, middle + d * (a0 + 60.0 * (1.0 - s)), Color(1, 1, 1, 1.0 - s), 2.0, true)

func centred_wrap(c: CanvasItem, text: String, at: Vector2, size: int, width: float, color: Color) -> void:
	# A card's line, centred and broken onto up to three lines within the card.
	c.draw_multiline_string(field.font, at - Vector2(width * .5, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 3, color)

func centred(c: CanvasItem, text: String, at: Vector2, size: int, color: Color) -> void:
	var width: float = field.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(field.font, at - Vector2(width * .5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func key_glyph(c: CanvasItem, at: Vector2, way: Vector2, color: Color) -> void:
	var side: Vector2 = way.orthogonal()
	var arrow := PackedVector2Array([at + way * 22.0, at + side * 18.0, at + side * 7.0 - way * 0.0, at + side * 7.0 - way * 20.0, at - side * 7.0 - way * 20.0, at - side * 7.0, at - side * 18.0])
	c.draw_colored_polygon(arrow, color)

func perk_glyph(c: CanvasItem, kind: String, at: Vector2, color: Color) -> void:
	# A plain mark for each card that is not an attack of its own.
	match kind:
		"hunter":
			c.draw_arc(at, 34.0, 0.0, TAU, 40, color, 2.0, true)
			for k in range(4):
				var way: Vector2 = Vector2.from_angle(k * PI * .5)
				c.draw_line(at + way * 18.0, at + way * 48.0, color, 2.0, true)
			c.draw_circle(at, 5.0, color)
		"quick":
			for k in range(2):
				var y: float = 10.0 - k * 24.0
				c.draw_polyline(PackedVector2Array([at + Vector2(-30.0, y + 16.0), at + Vector2(0.0, y - 10.0), at + Vector2(30.0, y + 16.0)]), color, 4.0, true)
		"steady":
			c.draw_arc(at, 36.0, PI * 1.1, PI * 1.9, 24, color, 4.0, true)
			c.draw_line(at + Vector2(-36.0, 14.0), at + Vector2(36.0, 14.0), color, 4.0, true)
			c.draw_line(at + Vector2(0.0, 14.0), at + Vector2(0.0, -30.0), color, 2.0, true)
		"bonus_time":
			c.draw_arc(at, 34.0, -PI * .5, PI * 1.2, 40, Color(field.ACCENT, color.a), 4.0, true)
			c.draw_line(at, at + Vector2(0.0, -24.0), color, 3.0, true)
			c.draw_line(at, at + Vector2(16.0, 6.0), color, 3.0, true)
		"guard":
			for k in range(3):
				c.draw_arc(at, 14.0 + k * 14.0, 0.0, TAU, 40, color, 2.0, true)
		_:
			c.draw_line(at + Vector2(-26.0, 0.0), at + Vector2(26.0, 0.0), Color(field.ACCENT, color.a), 8.0, true)
			c.draw_line(at + Vector2(0.0, -26.0), at + Vector2(0.0, 26.0), Color(field.ACCENT, color.a), 8.0, true)

func draw_spike(tip: Vector2, tilt: float, a: float) -> void:
	# The spike point down, its tip at the given place.
	if a <= 0.0:
		return
	var down: float = PI * .5 + tilt
	draw_set_transform_matrix(Transform2D(down, tip - Vector2.from_angle(down) * SPIKE_TIP))
	for k in [2, 3]:
		var part: Dictionary = parts.spike[k]
		for fill in part.fills:
			draw_colored_polygon(fill, Color(field.BG, .95 * a))
		draw_polyline(part.edge, Color(field.INK, a), 1.8, true)
		for slot in part.lines:
			draw_polyline(slot, Color(field.DIM, a), 1.2, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_pod(p: Dictionary) -> void:
	var part: Dictionary = parts.phantom[0]
	var land: float = clampf(float(p.land), 0.0, 1.0)
	var fade: float = minf(1.0, float(p.life) * 3.0)
	if float(p.life) < 1.2:
		fade *= .55 + .45 * signf(sin(float(p.life) * 70.0))
	var size_now: float = lerpf(.5, 1.0, land)
	var at: Vector2 = pod_at(p) - Vector2.from_angle(float(p.face)) * 8.0 * float(p.kick)
	draw_set_transform(at, float(p.face), Vector2(size_now, size_now))
	for fill in part.fills:
		draw_colored_polygon(fill, Color(field.BG, .95 * fade))
	draw_polyline(part.edge, Color(field.INK, fade), 1.8, true)
	for slot in part.lines:
		draw_polyline(slot, Color(field.GREY, fade), 2.4, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_well() -> void:
	if form != "gravity" or phase != "fire":
		return
	# The black out on the field: what falls in is gone from sight.
	var size_now: float = well_size(minf(clock / fire_len, 1.0))
	if size_now > 0.0:
		for at in wells:
			draw_circle(at, size_now, Color(0.0, 0.0, 0.0, 1.0))

func heart_at() -> Vector2:
	if form == "ram":
		return core() + drill_offset()
	return core()

func draw_arena() -> void:
	var center: Vector2 = core()
	for k in range(1, 6):
		draw_arc(center, 90.0 * k, 0.0, TAU, 96, Color(field.DIM, .34 - k * .04), 1.0, true)
	for k in range(12):
		var way: Vector2 = Vector2.from_angle(TAU * k / 12.0)
		draw_line(center + way * 90.0, center + way * 460.0, Color(field.DIM, .14), 1.0, true)
	# The heart, out in the open with its shells off.
	var heart: Vector2 = heart_at()
	draw_circle(heart, 58.0, Color(field.BG, .9))
	draw_arc(heart, 58.0, 0.0, TAU, 48, Color(field.GREY, .8), 1.6, true)
	draw_circle(heart, 14.0 + field.core_pulse * 5.0, Color(1.0, .96, .86))

func glow(at: Vector2, radius: float, alpha: float) -> void:
	# Big flashes are held down so the keys and the field stay readable; less again for reduced effects.
	if radius > 250.0:
		alpha *= .55
	if field.reduced_effects:
		alpha *= .5
	if alpha <= 0.0:
		return
	light.draw_texture_rect(field.GlowTexture, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(1.0, .94, .78, alpha))

func trail_colors(count: int, alpha: float) -> PackedColorArray:
	var colors := PackedColorArray()
	for k in range(count):
		colors.append(Color(field.ACCENT, alpha * float(k + 1) / count))
	return colors

func draw_light() -> void:
	var a: float = opened()
	var center: Vector2 = core()
	draw_tier_light()
	if form == "needles" and phase == "charge":
		glow(core(), 120.0 + 80.0 * minf(clock / float(CHARGE.needles), 1.0), .6)
	draw_fire_light(center)
	for m in missiles:
		if float(m.wait) > 0.0:
			continue
		var trail: PackedVector2Array = m.trail
		if trail.size() >= 2:
			light.draw_polyline_colors(trail, trail_colors(trail.size(), .9), 3.0, true)
		var pos: Vector2 = m.pos
		var way: Vector2 = Vector2(m.vel).normalized()
		light.draw_colored_polygon(PackedVector2Array([pos + way * 9.0, pos + way.orthogonal() * 3.5, pos - way * 5.0, pos - way.orthogonal() * 3.5]), Color(1.0, .96, .86))
		glow(pos, 22.0, .55)
	for s in strikes:
		var t: float = float(s.t)
		if t < 0.0:
			# The mark it will land on, closing.
			var closing: float = clampf(-t / ORBIT_FALL, 0.0, 1.0)
			light.draw_arc(s.pos, float(s.r) * (.4 + closing), 0.0, TAU, 40, Color(field.ACCENT, .7), 2.0, true)
		else:
			var fall: float = 1.0 - t / .3
			var big: float = float(s.r) / ORBIT_RING
			light.draw_line(Vector2(s.pos) - Vector2(0.0, 900.0), s.pos, Color(1.0, .96, .86, fall), 34.0 * fall * big, true)
	for b in booms:
		var t: float = float(b.age) / BOOM_LIFE
		light.draw_arc(b.pos, float(b.r) * (.5 + .5 * t), 0.0, TAU, 48, Color(field.ACCENT, 1.0 - t), 8.0 * (1.0 - t), true)
		glow(b.pos, float(b.r) * .9, (1.0 - t) * .8)
	for s in shots:
		var fall: float = 1.0 - float(s.age) / SHOT_LIFE
		light.draw_line(s.from, s.to, Color(field.ACCENT, .45 * fall), 16.0 * fall, true)
		light.draw_line(s.from, s.to, Color(1.0, .96, .86, fall), 4.0 * fall, true)
		glow(s.from, 46.0, fall)
		glow(s.to, 70.0, fall)
		light.draw_arc(s.to, 12.0 + 40.0 * (1.0 - fall), 0.0, TAU, 24, Color(field.ACCENT, fall), 3.0 * fall, true)
	for s in sparks:
		var left: float = 1.0 - float(s.age) / float(s.life)
		light.draw_line(s.pos, Vector2(s.pos) - Vector2(s.vel) * .03, Color(1.0, lerpf(.7, .96, left), lerpf(.4, .86, left), left), 2.0, true)
	for p in pods:
		draw_pod_light(p)
	for n in nails:
		glow(n.pos, 70.0, maxf(0.0, 1.0 - float(n.age) / 1.5))
	if a <= 0.0 or not parts.has(form):
		return
	var set_of: Array = parts[form]
	for i in range(set_of.size()):
		var part: Dictionary = set_of[i]
		if form != "ring" and not seated[i] and seat[i] < .04:
			continue
		if (form == "phantom" and phase == "fire") or spike_gone(i):
			continue
		light.draw_set_transform_matrix(transform_of(i))
		if flash[i] > 0.0:
			for fill in part.fills:
				light.draw_colored_polygon(fill, Color(field.ACCENT, flash[i] * .55 * a))
			for edge in edges_of(part):
				light.draw_polyline(edge, Color(1.0, .96, .86, flash[i] * a), 2.4, true)
		if landed[i]:
			var tint: Color = field.ACCENT
			if form == "flame":
				# The torch's coils: cyan, pulsing down the barrel while it fires, cooling to red as it comes apart.
				var pulse: float = .7 + .3 * sin(clock * 30.0 - i * 1.6) if phase == "fire" else 1.0
				tint = Color(CYAN, pulse).lerp(Color(1.0, .35, .15), plasma_stow(i) * .9 + (1.0 - unfold) * .3 if phase == "fold" else 0.0)
			light.draw_polyline(part.strip, Color(tint, a * tint.a), 2.8, true)
	light.draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_form_light(a)

func draw_form_light(a: float) -> void:
	match form:
		"swarm":
			if phase != "charge" and phase != "fire":
				return
			# Each cell lights as its bee readies, and flares as it goes.
			for c in range(4):
				var place: Transform2D = transform_of(c)
				var cells: Array = parts.swarm[c].cells
				for k in range(HIVE_CELLS):
					var at: Vector2 = place * Vector2(cells[k])
					var since: float = clock - cell_wait(c, k) if phase == "fire" else -1.0
					var mouth: PackedVector2Array = hexagon(at, HEX * .46)
					if since < 0.0:
						var ready: float = minf(clock / float(CHARGE.swarm), 1.0) if phase == "charge" else 1.0
						light.draw_colored_polygon(mouth, Color(field.ACCENT, (.25 + .3 * sin(clock * 30.0 + k)) * ready * a))
					else:
						var go: float = maxf(0.0, 1.0 - since * 4.0)
						light.draw_colored_polygon(hexagon(at, HEX * .8), Color(1.0, .96, .86, go * a))
						glow(at, 50.0, go * a)
		"ram":
			if seat[3] < .5:
				return
			var tip: Vector2 = drill_tip_at()
			var hot: float = clampf((spin_rate - 2.0) / 44.0, 0.0, 1.0)
			glow(tip, 40.0 + 60.0 * hot, hot * a)
			if phase == "fire":
				var t: float = minf(clock / fire_len, 1.0)
				if t < DRILL_HIT + .05:
					# Speed lines left behind on the run.
					var way: Vector2 = Vector2.from_angle(aim)
					var heart: Vector2 = heart_at()
					for k in range(5):
						var side: Vector2 = way.orthogonal() * (k - 2.0) * 22.0
						light.draw_line(heart + side - way * 70.0, heart + side - way * (180.0 + 60.0 * (k % 2)), Color(field.ACCENT, .5), 3.0, true)
		"spike":
			draw_spike_light(a)
		"prism":
			if phase != "charge" or seat[4] < .5:
				return
			var c: float = minf(clock / float(CHARGE.prism), 1.0)
			var middle: Vector2 = core() + Vector2.from_angle(aim + prism_turn()) * 156.0
			for k in range(36):
				var f: float = fposmod(clock * 1.8 + k * .0277, 1.0)
				var at: Vector2 = middle + Vector2.from_angle(k * 2.4 + f * 2.0) * 300.0 * (1.0 - f)
				light.draw_circle(at, 2.0 + 2.0 * f, Color(1.0, .96, .86, f * a))
			glow(middle, 60.0 + 80.0 * c, c * a)
			for i in range(parts.prism.size()):
				light.draw_set_transform_matrix(transform_of(i))
				for fill in parts.prism[i].fills:
					light.draw_colored_polygon(fill, Color(field.ACCENT, .4 * c * a))
			light.draw_set_transform_matrix(Transform2D.IDENTITY)
		"gravity":
			if phase != "fire":
				return
			var t: float = minf(clock / fire_len, 1.0)
			if t >= WELL_FALL:
				return
			for i in range(6):
				var tip: Vector2 = transform_of(i) * Vector2(214.0, 0.0)
				var flicker: float = .6 + .4 * sin(clock * 40.0 + i * 1.3)
				var to: Vector2 = wells[i % wells.size()]
				light.draw_line(tip, to, Color(field.ACCENT, .35 * flicker * a), 8.0, true)
				light.draw_line(tip, to, Color(1.0, .96, .86, .7 * flicker * a), 2.0, true)
				glow(tip, 34.0, flicker * a)

func draw_gold_bed() -> void:
	if not (bonus_open and can_type() and picked < 0) or boss.counter_open():
		return
	var at: Vector2 = core() + Vector2(0.0, -CODE_OVER + GOLD_BELOW)
	bed.draw_texture_rect(field.GlowTexture, Rect2(at - Vector2(150.0, 70.0), Vector2(300.0, 140.0)), false, Color(field.BG, .92))

func draw_tip() -> void:
	if tip == "" or picking or ending != "" or boss.counter_open():
		return
	var show: float = smoothstep(0.0, .3, tip_clock) * (1.0 - smoothstep(TIP_TIME - .6, TIP_TIME, tip_clock))
	# Low on the field, clear of the hardware round the core, on a dark bed of its own.
	var at := Vector2(core().x, view().end.y - 70.0)
	bed.draw_texture_rect(field.GlowTexture, Rect2(at - Vector2(330.0, 50.0), Vector2(660.0, 70.0)), false, Color(field.BG, .9 * show))
	centred(bed, TranslationServer.translate(str(TIPS[tip])), at, 22, Color(field.ACCENT, show))

func draw_tier_light() -> void:
	var at: Vector2 = heart_at()
	for k in range(3):
		var arc: Vector2 = tier_arc(k)
		if k < tier:
			var burn: float = .7 + .3 * sin(clock * 20.0 + k * 2.0) if tier >= 3 else 1.0
			light.draw_arc(at, TIER_RING, arc.x, arc.y, 24, Color(field.ACCENT, burn), 5.0 + 5.0 * tier_flash[k], true)
			if tier_flash[k] > 0.0:
				glow(at + Vector2.from_angle((arc.x + arc.y) * .5) * TIER_RING, 90.0, tier_flash[k])
		elif k == tier and streak > 0:
			# Halfway to the next one: it breathes.
			light.draw_arc(at, TIER_RING, arc.x, arc.y, 24, Color(field.ACCENT, .2 + .15 * sin(clock * 8.0)), 3.0, true)
		if k == broke and break_flash > 0.0:
			light.draw_arc(at, TIER_RING + 18.0 * (1.0 - break_flash), arc.x, arc.y, 24, Color(1.0, .55, .3, break_flash), 4.0, true)
	if tier >= 3:
		glow(at, 130.0 + 12.0 * sin(clock * 12.0), .35)
	if boss.counter_open():
		# The enemy core's time running out under its red keys, and warning marks either side of them.
		var red_left: float = clampf(1.0 - boss.clock / boss.COUNTER_TIME, 0.0, 1.0)
		var red_at: Vector2 = core() + Vector2(0.0, -CODE_OVER + 50.0)
		light.draw_line(red_at - Vector2(140.0 * red_left, 0.0), red_at + Vector2(140.0 * red_left, 0.0), Color(1.0, .3, .22, .95), 4.0, true)
		var span: float = CODE_GAP * (boss.counter.size() - 1) * .5 * 1.25 + 60.0
		var pulse: float = .6 + .4 * sin(clock * 14.0)
		for side in [-1.0, 1.0]:
			var mark: Vector2 = core() + Vector2(side * span, -CODE_OVER)
			light.draw_colored_polygon(PackedVector2Array([mark + Vector2(0.0, -22.0), mark + Vector2(side * 16.0, 0.0), mark + Vector2(0.0, 22.0), mark + Vector2(-side * 6.0, 0.0)]), Color(1.0, .3, .22, pulse))
	if bonus_open and can_type() and picked < 0:
		# The time running out under the gold keys.
		var left: float = clampf(1.0 - bonus_clock / bonus_time, 0.0, 1.0)
		var line_at: Vector2 = core() + Vector2(0.0, -CODE_OVER + GOLD_BELOW + 34.0)
		light.draw_line(line_at - Vector2(60.0 * left, 0.0), line_at + Vector2(60.0 * left, 0.0), Color(field.ACCENT, .9), 3.0, true)

func draw_spike_light(a: float) -> void:
	if phase == "charge":
		# The coils fill as they charge.
		var c: float = minf(clock / float(CHARGE.spike), 1.0)
		for i in [1, 4]:
			if seat[i] < .5:
				continue
			light.draw_set_transform_matrix(transform_of(i))
			for fill in parts.spike[i].fills:
				light.draw_colored_polygon(fill, Color(field.ACCENT, .6 * c * a))
		light.draw_set_transform_matrix(Transform2D.IDENTITY)
	if phase != "charge" and phase != "fire":
		return
	var since: float = clock if phase == "fire" else -1.0
	if since >= .03 and since < .48:
		# Away up the rails, a white streak off the top.
		var up: Vector2 = Vector2.from_angle(spike_lean())
		var gone: float = 1.0 - (since - .03) / .45
		light.draw_line(core() + up * 300.0, core() + up * 2200.0, Color(1.0, .96, .86, gone), 20.0 * gone, true)
	for d in drops:
		var at: Vector2 = d.at
		var lock: float = float(d.lock)
		if since < lock:
			# The lock: brackets closing on it, and a line down from the sky going bright.
			var close: float = smoothstep(0.0, lock - .08, maxf(since, 0.0))
			var r: float = lerpf(130.0, 36.0, close)
			var turn: float = clock * 3.0
			for k in range(4):
				var from: float = turn + k * PI * .5
				light.draw_arc(at, r, from - .35, from + .35, 12, Color(field.ACCENT, .9), 3.0, true)
				var way: Vector2 = Vector2.from_angle(from)
				light.draw_line(at + way * (r + 6.0), at + way * (r + 26.0), Color(1.0, .96, .86, .9), 2.0, true)
			light.draw_line(at - Vector2(0.0, 1400.0), at, Color(field.ACCENT, .1 + .5 * close), 2.0 + 4.0 * close, true)
			if since >= lock - spike_fall():
				var tip: Vector2 = at - Vector2.from_angle(PI * .5 + float(d.tilt)) * 1400.0 * (lock - since) / spike_fall()
				light.draw_line(tip - Vector2(0.0, 900.0), tip, Color(1.0, .96, .86, .9), 26.0, true)
				glow(tip, 90.0, 1.0)
		else:
			var after: float = (since - lock) / .35
			if after < 1.0:
				glow(at, 420.0, 1.0 - after)
			var fade: float = 1.0 - clampf((since - lock) / .56, 0.0, 1.0)
			var out: float = spike_ring(since - lock)
			light.draw_arc(at, out, 0.0, TAU, 96, Color(field.ACCENT, .8 * fade), 16.0 * fade, true)
			light.draw_arc(at, out, 0.0, TAU, 96, Color(1.0, .96, .86, fade), 4.0 * fade, true)

func draw_pod_light(p: Dictionary) -> void:
	var land: float = clampf(float(p.land), 0.0, 1.0)
	var at: Vector2 = pod_at(p)
	var fade: float = minf(1.0, float(p.life) * 3.0)
	if float(p.land) < 1.0:
		# In flight, a streak back to where it came off.
		light.draw_line(p.from, at, Color(field.ACCENT, .5 * land), 6.0, true)
		glow(at, 40.0, .8)
		return
	var part: Dictionary = parts.phantom[0]
	var wobble: float = 3.0 + 2.0 * sin(clock * 9.0 + float(p.face))
	for side in [-1.0, 1.0]:
		# Its phase shadows, a step either side of it.
		light.draw_set_transform(at + Vector2.from_angle(float(p.face)).orthogonal() * side * wobble, float(p.face), Vector2.ONE)
		light.draw_polyline(part.edge, Color(field.ACCENT, .45 * fade), 1.4, true)
	light.draw_set_transform_matrix(Transform2D.IDENTITY)
	for k in range(3):
		var from: float = clock * 2.4 + k * TAU / 3.0
		light.draw_arc(at, 50.0, from, from + 1.2, 16, Color(field.ACCENT, .6 * fade), 2.0, true)
	# The tether home, with phase running out along it.
	var center: Vector2 = core()
	light.draw_line(center, at, Color(field.ACCENT, .1 * fade), 2.0, true)
	for k in range(4):
		var along: float = fposmod(clock * 1.4 + k * .25, 1.0)
		light.draw_circle(center.lerp(at, along), 3.0, Color(1.0, .96, .86, .7 * fade * sin(along * PI)))
	if float(p.kick) > 0.0:
		glow(at + Vector2.from_angle(float(p.face)) * 50.0, 60.0, float(p.kick))

func draw_added_light() -> void:
	# The five added attacks' light: they outlive their own shot, so they draw whatever is up.
	if not chakram.is_empty():
		# A heavy thing's wake: broad, short and soft, not a thin beam.
		var trail: PackedVector2Array = chakram.trail.slice(maxi(0, chakram.trail.size() - 12))
		trail.append(chakram.pos)
		for k in range(1, trail.size()):
			var f: float = float(k) / (trail.size() - 1)
			light.draw_line(trail[k - 1], trail[k], Color(field.ACCENT, .18 * f), 150.0 * f, true)
			light.draw_line(trail[k - 1], trail[k], Color(1.0, .8, .45, .3 * f), 60.0 * f, true)
		glow(chakram.pos, 60.0, .3)
		light.draw_arc(chakram.pos, 92.0 * CHAKRAM_LOOK, 0.0, TAU, 48, Color(field.ACCENT, .4), 2.5, true)
	for s in slashes:
		var k: float = float(s.age) / float(s.life)
		var dir: Vector2 = Vector2.from_angle(float(s.angle))
		var length: float = 190.0 * (.55 + .45 * k)
		light.draw_line(Vector2(s.pos) - dir * length * .5, Vector2(s.pos) + dir * length * .5, Color(field.ACCENT, 1.0 - k), 14.0 * (1.0 - k), true)
		light.draw_line(Vector2(s.pos) - dir * length * .45, Vector2(s.pos) + dir * length * .45, Color(1.0, 1.0, .95, 1.0 - k), 3.0 * (1.0 - k), true)
		glow(s.pos, 70.0 * (1.0 - k), .8 * (1.0 - k))
	if form == "needles" and opened() > 0.0 and needle_heat > 0.0:
		# The barrels glow with how long they have been going.
		for k in range(6):
			var dir: Vector2 = Vector2.from_angle(spin * .25 + k * TAU / 6.0)
			var back: Vector2 = core() - dir * 12.0 * barrel_kick[k]
			light.draw_line(back + dir * 112.0, back + dir * 168.0, Color(1.0, .42, .12, .6 * needle_heat), 9.0, true)
			glow(back + dir * 168.0, 26.0, .5 * needle_heat)
	for m in muzzles:
		var k: float = float(m.age) / float(m.get("life", .06))
		var dir: Vector2 = Vector2.from_angle(float(m.angle))
		if m.has("hit"):
			light.draw_line(Vector2(m.pos) - dir * 10.0, Vector2(m.pos) + dir * 10.0, Color(1.0, .9, .7, 1.0 - k), 3.0, true)
			glow(m.pos, 22.0, 1.0 - k)
			continue
		light.draw_line(m.pos, Vector2(m.pos) + dir * (54.0 * (1.0 - k) + 12.0), Color(1.0, .86, .5, 1.0 - k), 10.0 * (1.0 - k) + 2.0, true)
		for side in [-.7, .7]:
			light.draw_line(m.pos, Vector2(m.pos) + dir.rotated(side) * 20.0 * (1.0 - k), Color(1.0, .8, .45, .8 * (1.0 - k)), 3.0, true)
		glow(m.pos, 50.0, 1.0 - k)
	for n in needles:
		var pos: Vector2 = n.pos
		var vel: Vector2 = n.vel
		match int(n.kind):
			0:
				light.draw_line(pos - vel * .022, pos, Color(1.0, .9, .7, .85), 2.0, true)
			1:
				light.draw_line(pos - vel * .045, pos, Color(field.ACCENT, .9), 4.5, true)
				light.draw_line(pos - vel * .015, pos, Color(1.0, 1.0, .95, 1.0), 1.6, true)
			_:
				light.draw_line(pos - vel * .07, pos, Color(field.ACCENT, .7), 6.0, true)
				light.draw_line(pos - vel * .03, pos, Color(1.0, .98, .9, 1.0), 2.2, true)
	if not lotus.is_empty():
		draw_petals()
	var counted: int = 0
	for n in lotus:
		if bool(n.fired):
			continue
		counted += 1
		var charge: float = lotus_charge(int(n.layer))
		var o: float = clampf(lotus_open(n), 0.0, 1.0)
		var at: Vector2 = lotus_at(n)
		var dir: Vector2 = Vector2.from_angle(float(n.angle) + lotus_turn())
		light.draw_line(at - dir * 18.0, at + dir * 13.0, Color(field.ACCENT, (.2 + .6 * charge) * o), 2.0 + 3.0 * charge, true)
		if counted % 3 == 0:
			glow(at, 14.0 + 14.0 * charge, (.12 + .3 * charge) * o)
	if not lotus.is_empty():
		var charge: float = lotus_charge(0)
		glow(core(), 110.0 + 90.0 * charge, .2 + .3 * charge)
	for c in fissures:
		draw_magma(c)
	if form == "flame" and phase == "fire":
		draw_jet()
	elif form == "flame" and phase in ["work", "charge"] and opened() > .8 and landed[4]:
		# The emitter idling: a small cyan spark held between the prongs.
		var tip: Vector2 = core() + Vector2.from_angle(aim) * 240.0
		light.draw_texture_rect(field.GlowTexture, Rect2(tip - Vector2.ONE * 24.0, Vector2.ONE * 48.0), false, Color(CYAN, .6 + .2 * sin(clock * 40.0)))
	for p in patches:
		var lit: float = minf(1.0, float(p.age) * 5.0) * minf(1.0, float(p.life) / .8)
		var breath: float = .8 + .2 * sin(clock * 5.0 + float(p.pos.x))
		light.draw_texture_rect(field.GlowTexture, Rect2(Vector2(p.pos) - Vector2.ONE * 58.0, Vector2.ONE * 116.0), false, Color(.3, .6, 1.0, .32 * lit * breath))
		light.draw_texture_rect(field.GlowTexture, Rect2(Vector2(p.pos) - Vector2.ONE * 26.0, Vector2.ONE * 52.0), false, Color(.6, .5, 1.0, .25 * lit))
		for m in p.motes:
			var at: float = float(m.ph) + clock * float(m.rate)
			light.draw_circle(Vector2(p.pos) + Vector2(cos(at), sin(at) * .6) * float(m.r), 1.8, Color(.8, .95, 1.0, .9 * lit))
	for c in arcs:
		draw_arc_bolt(c)
	for f in flames:
		var k: float = float(f.age) / float(f.life)
		if int(f.kind) == 1:
			light.draw_circle(f.pos, float(f.size) * (1.0 - k * .5), Color(.7, .92, 1.0, 1.0 - k))
			continue
		var size: float = float(f.size) * (1.0 + 2.4 * k)
		var tint: Color
		if k < .15:
			tint = Color(1.0, 1.0, 1.0).lerp(CYAN, k / .15)
		elif k < .5:
			tint = CYAN.lerp(Color(.25, .45, 1.0), (k - .15) / .35)
		else:
			tint = Color(.25, .45, 1.0).lerp(Color(.55, .25, 1.0), (k - .5) / .5)
		tint.a = pow(1.0 - k, 1.3) * .55
		var vel: Vector2 = f.vel
		light.draw_set_transform(f.pos, vel.angle(), Vector2(1.0 + minf(2.4, vel.length() / 420.0), 1.0))
		light.draw_texture_rect(field.GlowTexture, Rect2(-Vector2.ONE * size, Vector2.ONE * size * 2.0), false, tint)
	light.draw_set_transform_matrix(Transform2D.IDENTITY)
	for c in crawlers:
		var body: Vector2 = Vector2(c.pos) - Vector2(0.0, float(c.z)) + Vector2.from_angle(float(c.face)) * -crawler_size(c) * .25
		glow(body, 34.0 if str(c.state) == "pounce" else 26.0, (.25 + .65 * float(c.blink)) * (.35 if in_strings(c.pos) else 1.0))
	for b in bursts:
		var k: float = float(b.age) / float(b.life)
		var r: float = float(b.r)
		if b.has("cold"):
			# The rift's bursts stay cold: a blue-white flash and a thin ring, no gold.
			light.draw_texture_rect(field.GlowTexture, Rect2(Vector2(b.pos) - Vector2.ONE * r * 1.2, Vector2.ONE * r * 2.4), false, Color(.6, .7, 1.0, .5 * (1.0 - k)))
			light.draw_arc(b.pos, r * (.35 + .9 * k), 0.0, TAU, 40, Color(.8, .85, 1.0, (1.0 - k) * (1.0 - k)), 2.0, true)
			continue
		glow(b.pos, r * (1.0 + .6 * k), .7 * (1.0 - k) * (1.0 - k))
		light.draw_circle(b.pos, r * .16 * (1.0 - k), Color(1.0, .97, .88, 1.0 - k))
		light.draw_arc(b.pos, r * (.35 + .9 * k), 0.0, TAU, 48, Color(field.ACCENT, (1.0 - k) * (1.0 - k)), 3.5 * (1.0 - k) + 1.0, true)

func draw_petals() -> void:
	# Each petal's outline in light, opening with its needles and brightening as the volley gathers.
	var turn: float = lotus_turn()
	for layer in range(lotus_layers):
		if lotus_clock >= lotus_fire_at(layer):
			continue
		var charge: float = lotus_charge(layer)
		for p in range(LOTUS_PETALS):
			var outline := PackedVector2Array()
			for side in [-1.0, 1.0]:
				for k in range(13):
					var s: float = k / 12.0 if side < 0.0 else 1.0 - k / 12.0
					var o: float = clampf(lotus_open({"delay": s * .14 + layer * .1}), 0.0, 1.2)
					outline.append(core() + petal_point(layer, p, side, s).rotated(turn) * o)
			light.draw_polyline(outline, Color(field.ACCENT, .18 + .5 * charge), 1.5 + 1.5 * charge, true)

func draw_jet() -> void:
	# The stream's body: a white-hot core line shivering down its length inside a cyan sheath, the emitter blazing.
	var ways: Array = [aim + flame_turn()]
	if full():
		ways.append(aim + flame_turn() + PI)
	var none := PackedVector2Array()
	for way in ways:
		var dir: Vector2 = Vector2.from_angle(way)
		var side: Vector2 = dir.orthogonal()
		var emitter: Vector2 = core() + dir * FLAME_NOZZLE
		var length: float = FLAME_REACH * grow() * (.72 + .05 * sin(clock * 41.0) + .03 * sin(clock * 27.0 + 1.0))
		var line := PackedVector2Array()
		for k in range(14):
			var f: float = k / 13.0
			line.append(emitter + dir * length * f + side * sin(clock * 50.0 - f * 9.0) * 5.0 * f)
		light.draw_polyline(line, Color(.3, .55, 1.0, .25), 40.0, true)
		light.draw_polyline(line, Color(CYAN, .55), 15.0, true)
		light.draw_polyline(line, Color(1.0, 1.0, 1.0, .9), 4.5, true)
		var wide: float = tan(FLAME_HALF) * length * .4
		var middle: Vector2 = emitter + dir * length * .45
		var hot := Color(.85, .97, 1.0, .5)
		var warm := Color(.35, .7, 1.0, .22)
		var gone := Color(.4, .3, 1.0, 0.0)
		for edge in [1.0, -1.0]:
			var out: Vector2 = middle + side * wide * edge
			light.draw_primitive(PackedVector2Array([emitter, middle, out]), PackedColorArray([hot, warm, gone]), none)
			light.draw_primitive(PackedVector2Array([middle, emitter + dir * length, out]), PackedColorArray([warm, gone, gone]), none)
		light.draw_texture_rect(field.GlowTexture, Rect2(emitter - Vector2.ONE * 70.0, Vector2.ONE * 140.0), false, Color(CYAN, .8))
		glow(emitter, 30.0, .9)

func draw_arc_bolt(c: Dictionary) -> void:
	# A jagged lightning line, redrawn fresh each time so it flickers.
	var k: float = float(c.age) / float(c.life)
	var from: Vector2 = c.a
	var to: Vector2 = c.b
	var length: float = from.distance_to(to)
	var side: Vector2 = (to - from).normalized().orthogonal()
	var bolt := PackedVector2Array([from])
	var steps: int = clampi(int(length / 18.0), 3, 14)
	for s in range(1, steps):
		var f: float = float(s) / steps
		bolt.append(from.lerp(to, f) + side * randf_range(-1.0, 1.0) * minf(22.0, length * .12) * sin(PI * f))
	bolt.append(to)
	light.draw_polyline(bolt, Color(CYAN, .5 * (1.0 - k)), 5.0, true)
	light.draw_polyline(bolt, Color(.92, .98, 1.0, 1.0 - k), 1.6, true)

func tongue(base: Vector2, h: float, w: float, sway: float, hot: bool) -> void:
	# One lick of flame standing up off the ground, leaning as it sways.
	if h < 2.0 or w < 1.0:
		return
	var lean := Vector2(h * sway, 0.0)
	var points := PackedVector2Array([base + Vector2(-w * .5, 0.0), base + Vector2(-w * .55, -h * .28) + lean * .15, base + Vector2(-w * .3, -h * .62) + lean * .5,
		base + Vector2(0.0, -h) + lean, base + Vector2(w * .3, -h * .62) + lean * .5, base + Vector2(w * .55, -h * .28) + lean * .15, base + Vector2(w * .5, 0.0), base + Vector2(0.0, w * .2)])
	var low: Color = Color(1.0, .95, .75, .95) if hot else Color(1.0, .7, .3, .8)
	var middle: Color = Color(1.0, .8, .4, .7) if hot else Color(1.0, .45, .12, .6)
	var top: Color = Color(1.0, .6, .2, 0.0) if hot else Color(.85, .2, .05, 0.0)
	light.draw_polygon(points, PackedColorArray([low, middle, middle, top, middle, middle, low, low]))

func draw_magma(c: Dictionary) -> void:
	# The rift's light: its torn edges burn cold white, a deep blue haze hangs in the abyss, the tearing point blazes.
	var front: float = crack_front(c)
	if front <= 0.0:
		return
	var cool: float = crack_cooled(c)
	var lit: float = 1.0 - smoothstep(0.0, SCAR_LIFE * .8, cool)
	if lit <= 0.0:
		return
	var lips: Array = crack_lips(c)
	var middle: PackedVector2Array = lips[0]
	var lips_l: PackedVector2Array = lips[1]
	var lips_r: PackedVector2Array = lips[2]
	if middle.size() < 2:
		return
	var flicker: float = .85 + .15 * sin(clock * 21.0 + float(c.total))
	for lip in [lips_l, lips_r]:
		light.draw_polyline(lip, Color(field.ACCENT, .2 * lit * flicker), 6.0, true)
		light.draw_polyline(lip, Color(.92, .95, 1.0, .7 * lit * flicker), 1.4, true)
	for i in range(0, middle.size(), 3):
		var w: float = lips_l[i].distance_to(lips_r[i])
		if w > 4.0:
			light.draw_texture_rect(field.GlowTexture, Rect2(middle[i] - Vector2.ONE * w, Vector2.ONE * w * 2.0), false, Color(.32, .3, 1.0, .3 * lit))
	if front < float(c.total):
		var tip: Vector2 = crack_point(c, front)
		glow(tip, 34.0 * float(c.thick), .55)
		light.draw_circle(tip, 3.0 * float(c.thick), Color(.9, .95, 1.0, .85))
	elif cool < .25:
		# Done running: one flash all along it.
		light.draw_polyline(middle, Color(.85, .9, 1.0, (1.0 - cool / .25) * .35), 3.0, true)

func draw_ground() -> void:
	# Underneath: scorch where things burnt or blew, then the open cracks.
	for s in scorches:
		var fade: float = 1.0 - smoothstep(SCORCH_LIFE * .5, SCORCH_LIFE, float(s.age))
		var r: float = float(s.r)
		draw_texture_rect(field.GlowTexture, Rect2(Vector2(s.pos) - Vector2.ONE * r * 1.3, Vector2.ONE * r * 2.6), false, Color(0.0, 0.0, 0.0, .6 * fade))
	for p in patches:
		draw_texture_rect(field.GlowTexture, Rect2(Vector2(p.pos) - Vector2.ONE * 48.0, Vector2.ONE * 96.0), false, Color(0.0, 0.0, 0.0, .5 * minf(1.0, float(p.age) * 4.0)))
	for c in fissures:
		draw_chasm(c)

func crack_lips(c: Dictionary) -> Array:
	# The open part of a crack: its middle line and its two lips, as far as the front has run.
	var front: float = crack_front(c)
	var close: float = 1.0 - .5 * smoothstep(0.0, SCAR_LIFE, crack_cooled(c))  # the lips settle back as it cools
	var points: PackedVector2Array = c.points
	var dist: Array = c.dist
	var left: PackedVector2Array = c.left
	var right: PackedVector2Array = c.right
	var middle := PackedVector2Array()
	var lips_l := PackedVector2Array()
	var lips_r := PackedVector2Array()
	for i in range(points.size()):
		if float(dist[i]) > front:
			var tip: Vector2 = crack_point(c, front)
			middle.append(tip)
			lips_l.append(tip)
			lips_r.append(tip)
			break
		var o: float = crack_open_at(c, float(dist[i])) * close
		middle.append(points[i])
		lips_l.append(points[i].lerp(left[i], o))
		lips_r.append(points[i].lerp(right[i], o))
	return [middle, lips_l, lips_r]

func draw_chasm(c: Dictionary) -> void:
	var front: float = crack_front(c)
	if front <= 0.0:
		return
	var fade: float = 1.0 - smoothstep(SCAR_LIFE * .55, SCAR_LIFE, crack_cooled(c))
	var lips: Array = crack_lips(c)
	var lips_l: PackedVector2Array = lips[1]
	var lips_r: PackedVector2Array = lips[2]
	var dark := Color(0.0, 0.0, .015, fade)
	var shade := PackedColorArray([dark, dark, dark, dark])
	for i in range(lips_l.size() - 1):
		draw_primitive(PackedVector2Array([lips_l[i], lips_l[i + 1], lips_r[i + 1], lips_r[i]]), shade, PackedVector2Array())
	# Far stars down in it, drifting slowly as if a long way off.
	var middle: PackedVector2Array = lips[0]
	for star in c.stars:
		var i: int = int(star.i)
		if i >= middle.size() - 1:
			continue
		var off: float = float(star.off) + sin(clock * .4 + float(star.seed)) * .12
		var at: Vector2 = middle[i].lerp(middle[i + 1], float(star.f))
		at = at.lerp(lips_l[i] if off < 0.0 else lips_r[i], absf(off) * .8)
		var twinkle: float = .55 + .45 * sin(clock * float(star.tw) + float(star.seed))
		draw_circle(at, float(star.size), Color(.85, .9, 1.0, twinkle * fade))
	for h in c.hairs:
		if float(h.d) <= front:
			draw_polyline(h.points, Color(field.INK, .5 * fade * clampf((front - float(h.d)) / 80.0, 0.0, 1.0)), 1.0, true)

func draw_bits() -> void:
	# Clods, spent cases and smoke, over the field.
	for r in rubble:
		if r.has("glass"):
			var gone: float = 1.0 - smoothstep(GLASS_LIFE * .6, GLASS_LIFE, float(r.age))
			draw_set_transform(r.pos, float(r.rot), Vector2.ONE * gone)
			draw_colored_polygon(r.shape, Color(0.0, 0.0, .02, .95))
			draw_polyline(closed(r.shape), Color(field.INK, gone), 1.3, true)
			continue
		var fade: float = 1.0 - smoothstep(1.1, 1.6, float(r.age))
		var z: float = float(r.z)
		draw_circle(Vector2(r.pos) + Vector2(0.0, 3.0), 5.0 * (1.0 - minf(z / 300.0, .6)), Color(0.0, 0.0, 0.0, .35 * fade))
		draw_set_transform(Vector2(r.pos) - Vector2(0.0, z), float(r.rot), Vector2.ONE)
		draw_colored_polygon(r.shape, Color(field.BG.lightened(.1), fade))
		draw_polyline(closed(r.shape), Color(field.GREY, fade), 1.2, true)
	for c in casings:
		var fade: float = 1.0 - smoothstep(.9, 1.3, float(c.age))
		draw_set_transform(Vector2(c.pos) - Vector2(0.0, float(c.z)), float(c.rot), Vector2.ONE)
		draw_rect(Rect2(-4.0, -1.5, 8.0, 3.0), Color(.85, .66, .3, fade))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for n in lotus:
		if bool(n.fired):
			continue
		var o: float = clampf(lotus_open(n), 0.0, 1.0)
		var at: Vector2 = lotus_at(n)
		var dir: Vector2 = Vector2.from_angle(float(n.angle) + lotus_turn())
		draw_line(at - dir * 16.0, at + dir * 9.0, Color(field.INK, o), 2.0, true)
		draw_line(at + dir * 9.0, at + dir * 15.0, Color(field.INK, o), 1.0, true)
	for s in smoke:
		var k: float = float(s.age) / float(s.life)
		var a: float = minf(1.0, k * 6.0) * (1.0 - k)
		var size: float = float(s.size) * (1.0 + 1.5 * k)
		var tint: Color = Color(.05, .05, .05, .26 * a) if bool(s.dark) else Color(.5, .47, .42, .12 * a)
		draw_texture_rect(field.GlowTexture, Rect2(Vector2(s.pos) - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, tint)

func draw_chakram() -> void:
	if chakram.is_empty():
		return
	var trail: PackedVector2Array = chakram.trail
	var turn: float = float(chakram.spin)
	# Afterimages along its path, then its own spin smeared.
	for back in [12, 6]:
		if trail.size() > back:
			draw_set_transform(trail[trail.size() - back], turn - back * .05, Vector2.ONE * CHAKRAM_LOOK)
			for part in parts.chakram:
				draw_polyline(part.edge, Color(field.INK, .12 if back == 12 else .25), 1.4, true)
	for smear in [2, 1]:
		draw_set_transform(chakram.pos, turn - smear * .09, Vector2.ONE * CHAKRAM_LOOK)
		for part in parts.chakram:
			draw_polyline(part.edge, Color(field.GREY, .35 / smear), 1.4, true)
	draw_set_transform(chakram.pos, turn, Vector2.ONE * CHAKRAM_LOOK)
	# Solid metal: a thick bronze band with a lit edge on one side and shadow on the other, not a ring of light.
	draw_arc(Vector2.ZERO, 65.0, 0.0, TAU, 64, Color(.3, .23, .1, 1.0), 26.0, true)
	draw_arc(Vector2.ZERO, 74.0, -turn - 2.4, -turn - .4, 24, Color(1.0, .86, .5, .55), 5.0, true)
	draw_arc(Vector2.ZERO, 56.0, -turn + .8, -turn + 2.6, 24, Color(0.0, 0.0, 0.0, .45), 6.0, true)
	for part in parts.chakram:
		draw_polyline(part.edge, Color(1.0, .9, .6, 1.0), 3.0, true)
	for k in range(5):
		# The hub and its spokes.
		var a: float = k * TAU / 5.0 + .3
		draw_line(Vector2.from_angle(a) * 14.0, Vector2.from_angle(a) * 52.0, Color(field.GREY, 1.0), 2.4, true)
	draw_circle(Vector2.ZERO, 15.0, Color(field.BG, 1.0))
	draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 20, Color(field.INK, 1.0), 1.6, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func mine_shell(size: float, at: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	# The spider mine's back, a little pointed at the front.
	var shell := PackedVector2Array()
	for k in range(16):
		var a: float = k * TAU / 16.0
		shell.append(at + Vector2(cos(a) * size * 1.15 * (1.0 + .12 * maxf(0.0, cos(a))), sin(a) * size * .9))
	return shell

func in_strings(at: Vector2) -> bool:
	# The band over the core where the arrow strings stand.
	var top: float = core().y - CODE_OVER
	return absf(at.x - core().x) < 560.0 and at.y > top - 90.0 and at.y < top + GOLD_BELOW + 50.0

func draw_crawler(c: Dictionary) -> void:
	var size: float = crawler_size(c)
	var fade: float = .35 if in_strings(c.pos) else 1.0
	var lift: float = float(c.z)
	var body: Vector2 = Vector2(c.pos) - Vector2(0.0, lift)
	var air: float = 1.0 + lift / 280.0
	var face: float = float(c.face)
	draw_set_transform(c.pos, 0.0, Vector2(1.0, .55))
	draw_circle(Vector2.ZERO, size * 1.5 * (1.0 - minf(lift / 400.0, .4)), Color(0.0, 0.0, 0.0, .35 * fade))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var walking: bool = str(c.state) == "walk"
	for k in range(6):
		var leg: float = float(LEGS[k])
		var hip: Vector2 = body + Vector2.from_angle(face + leg * .75) * size * .75 * air
		var foot: Vector2
		if walking:
			foot = c.feet[k]
		else:
			# In the air the legs pull in, reaching forward for a pounce.
			foot = body + Vector2.from_angle(face + leg * (.85 if str(c.state) == "hop" else .55)) * size * 1.6 * air
		var raised: float = sin(PI * clampf(float(c.step[k]), 0.0, 1.0)) if float(c.step[k]) >= 0.0 else 0.0
		var middle: Vector2 = (hip + foot) * .5
		var knee: Vector2 = middle + (middle - body).normalized() * size * (.55 + .45 * raised)
		draw_line(hip, knee, Color(field.GREY, fade), 2.6, true)
		draw_line(knee, foot, Color(field.INK, fade), 1.5, true)
		draw_circle(knee, 1.9, Color(field.INK, fade))
	draw_set_transform(body, face, Vector2.ONE * air)
	var shell: PackedVector2Array = mine_shell(size)
	draw_colored_polygon(shell, Color(field.BG, fade))
	draw_polyline(closed(shell), Color(field.INK, fade), 1.6, true)
	draw_line(Vector2(-size * 1.0, 0.0), Vector2(size * .3, 0.0), Color(field.DIM, fade), 1.0, true)
	draw_arc(Vector2(-size * .3, 0.0), size * .62, PI * .62, PI * 1.38, 10, Color(field.DIM, fade), 1.0, true)
	draw_arc(Vector2(size * .15, 0.0), size * .8, -.95, .95, 10, Color(field.GREY, fade), 1.2, true)
	draw_circle(Vector2(size * .98, 0.0), 2.0, Color(field.INK, fade))
	draw_circle(Vector2(-size * .25, 0.0), size * .22, Color(field.ACCENT, (.3 + .7 * float(c.blink)) * fade))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_fire_light(center: Vector2) -> void:
	draw_added_light()
	if phase != "fire":
		return
	var t: float = minf(clock / fire_len, 1.0)
	var way: Vector2 = Vector2.from_angle(aim)
	match form:
		"lance":
			var fall: float = 1.0 - t * t
			var from: Vector2 = center + way * LANCE_MUZZLE
			var to: Vector2 = center + way * LANCE_REACH
			for k in ([-1.0, 0.0, 1.0] if full() else [0.0]):
				var off: Vector2 = way.orthogonal() * lance_spread() * k
				light.draw_line(from + off, to + off, Color(field.ACCENT, .5 * fall), LANCE_WIDE * 2.0 * grow() * fall, true)
				light.draw_line(from + off, to + off, Color(1.0, .96, .86, fall), LANCE_WIDE * .7 * grow() * fall, true)
				glow(from + off, 110.0, fall)
			if t >= .12:
				var out: float = smoothstep(.12, .6, t)
				var side: Vector2 = way.orthogonal() * (lerpf(LANCE_WIDE, LANCE_SHOCK, out) * grow() + lance_spread())
				for k in [-1.0, 1.0]:
					light.draw_line(from + side * k, to + side * k, Color(field.ACCENT, .7 * (1.0 - out)), 10.0 * (1.0 - out) + 2.0, true)
		"blades":
			light.draw_arc(center, blade_out(t), 0.0, TAU, 72, Color(field.ACCENT, .1), BLADE_REACH, true)
			if full():
				light.draw_arc(center, blade_out_far(t), 0.0, TAU, 96, Color(field.ACCENT, .12), BLADE_REACH * 1.25, true)
		"gravity":
			for at in wells:
				draw_well_light(t, at)
		"net":
			var corners := PackedVector2Array()
			for i in range(5):
				corners.append(home_of(i, 1.0).origin)
			corners.append(corners[0])
			light.draw_polyline(corners, Color(field.ACCENT, .6), 10.0, true)
			light.draw_polyline(corners, Color(1.0, .96, .86), 3.0, true)
			if full():
				# The outer net, turning the other way.
				var far := PackedVector2Array()
				for i in range(6):
					far.append(center + Vector2.from_angle(-(i % 5) * TAU / 5.0 + PI * .5 - clock * 2.0) * net_out_far(t))
				light.draw_polyline(far, Color(field.ACCENT, .6), 10.0, true)
				light.draw_polyline(far, Color(1.0, .96, .86), 3.0, true)
				for point in far:
					glow(point, 40.0, .8)
		"prism":
			draw_prism_light(t)
		"rewind":
			draw_rewind_light(center, t)

func draw_prism_light(t: float) -> void:
	var exit: Vector2 = prism_exit()
	var turn: float = aim + prism_turn()
	var on_now: float = smoothstep(0.0, .04, t) * (1.0 - smoothstep(.88, 1.0, t))
	var inner: Vector2 = core() + Vector2.from_angle(turn) * 156.0
	# White in from the core, a burst where it enters the glass.
	light.draw_line(core(), inner, Color(1.0, .96, .86, on_now), 24.0, true)
	glow(inner, 90.0, on_now)
	glow(exit, 160.0, maxf(on_now * .6, 1.0 - t / .1))
	var rays: Array = ray_angles(t)
	# What the sweep has just burnt through, fading behind it.
	var behind: float = 1.0 if prism_back(t) else -1.0
	var trail_edge: float = float(rays[PRISM_RAYS - 1 if prism_back(t) else 0])
	var fan := PackedVector2Array([exit])
	var colors := PackedColorArray([Color(field.ACCENT, .25 * on_now)])
	for s in range(13):
		fan.append(exit + Vector2.from_angle(trail_edge + behind * s * .03) * LANCE_REACH)
		colors.append(Color(field.ACCENT, .22 * (1.0 - s / 12.0) * on_now))
	light.draw_polygon(fan, colors)
	for k in range(PRISM_RAYS):
		var to: Vector2 = exit + Vector2.from_angle(float(rays[k])) * LANCE_REACH
		var middle: float = 1.0 - absf(k - 3.0) / 4.0
		light.draw_line(exit, to, Color(field.ACCENT, .45 * on_now), (16.0 + 10.0 * middle) * on_now, true)
		light.draw_line(exit, to, Color(1.0, .96, .86, on_now), (3.0 + 3.0 * middle) * on_now, true)

func draw_well_light(t: float, well: Vector2) -> void:
	var size_now: float = well_size(t)
	if t < WELL_FALL + .05:
		var held: float = smoothstep(.02, .3, t)
		# The ring of light just outside the black, and the disc of what is going in.
		light.draw_arc(well, size_now * 1.1, 0.0, TAU, 48, Color(1.0, .96, .86, .9 * held), 3.0, true)
		glow(well, size_now * 2.8, .5 * held)
		light.draw_set_transform(well, -.35, Vector2(1.0, .38))
		for k in range(5):
			var r: float = size_now * (1.6 + k * .45)
			var from: float = -clock * (7.0 - k) + k * 1.7
			light.draw_arc(Vector2.ZERO, r, from, from + 2.4 + k * .3, 32, Color(field.ACCENT, (.75 - k * .12) * held), 7.0 - k, true)
			light.draw_arc(Vector2.ZERO, r, from + PI, from + PI + 1.6, 24, Color(1.0, .96, .86, (.5 - k * .08) * held), 2.0, true)
		light.draw_set_transform_matrix(Transform2D.IDENTITY)
		# Streaks spiralling in from the edge of its reach.
		for k in range(28):
			var f: float = fposmod(clock * .9 + k * .137, 1.0)
			var r: float = WELL_REACH * (1.0 - f) + size_now
			var at: float = k * 2.399 + f * 5.0
			var from_at: Vector2 = well + Vector2.from_angle(at) * r
			var to_at: Vector2 = well + Vector2.from_angle(at + .3) * r * .86
			light.draw_line(from_at, to_at, Color(field.ACCENT, .6 * f * held), 2.0, true)
		light.draw_arc(well, WELL_REACH * (1.0 - .25 * held), 0.0, TAU, 96, Color(field.ACCENT, .18 * held), 2.0, true)
	else:
		var after: float = (t - WELL_FALL - .05) / .25
		if after < 1.0:
			glow(well, 520.0, 1.0 - after)

func draw_rewind_light(center: Vector2, t: float) -> void:
	var show: float = smoothstep(0.0, .08, t) * (1.0 - smoothstep(.9, 1.0, t))
	var back_until: float = REWIND_SNAP * float(FIRE.rewind)
	var snap_at: float = back_until + (REWIND_HOLD if full() else 0.0)
	var running: float = minf(clock, back_until)  # the hands stop while the field stands still
	# The whole field goes warm while the clock runs back, and white while it stands still.
	light.draw_rect(Rect2(center - Vector2(2000.0, 1200.0), Vector2(4000.0, 2400.0)), Color(field.ACCENT, .05 * show))
	if clock >= back_until and clock < snap_at:
		var held: float = 1.0 - (clock - back_until) / .25
		light.draw_rect(Rect2(center - Vector2(2000.0, 1200.0), Vector2(4000.0, 2400.0)), Color(1.0, .96, .86, .07 + .25 * maxf(held, 0.0)))
	var turn: float = -running * .9
	for k in range(3):
		var r: float = [330.0, 560.0, 820.0][k]
		light.draw_arc(center, r, 0.0, TAU, 128, Color(field.ACCENT, (.45 - k * .12) * show), 2.0, true)
	for k in range(60):
		var at: float = turn + k * TAU / 60.0
		var major: bool = k % 5 == 0
		var inner: float = 560.0 - (40.0 if major else 14.0)
		light.draw_line(center + Vector2.from_angle(at) * inner, center + Vector2.from_angle(at) * 560.0, Color(1.0, .96, .86, (.85 if major else .35) * show), 3.0 if major else 1.5, true)
	for k in range(12):
		var at: float = -turn * 1.5 + k * TAU / 12.0
		light.draw_line(center + Vector2.from_angle(at) * 300.0, center + Vector2.from_angle(at) * 330.0, Color(field.ACCENT, .8 * show), 4.0, true)
	# The hand sweeps back, dragging a fan of light behind it.
	var hand: float = -running * 9.0
	var fan := PackedVector2Array([center])
	var colors := PackedColorArray([Color(field.ACCENT, 0.0)])
	for s in range(17):
		fan.append(center + Vector2.from_angle(hand + s * .06) * 900.0)
		colors.append(Color(field.ACCENT, .3 * (1.0 - s / 16.0) * show))
	light.draw_polygon(fan, colors)
	light.draw_line(center, center + Vector2.from_angle(hand) * 900.0, Color(1.0, .96, .86, show), 5.0, true)
	light.draw_line(center, center + Vector2.from_angle(hand * .25) * 400.0, Color(field.ACCENT, show), 10.0, true)
	# Every one of them dragged back along its own way in, with where it was left behind.
	for id in rewound.keys():
		var e: Dictionary = sim.find_enemy(int(id))
		if e.is_empty() or bool(e.dead):
			continue
		var from: Vector2 = rewound[id]
		var now: Vector2 = e.pos
		var size_now: float = float(e.get("radius", 20.0))
		light.draw_line(from, now, Color(field.ACCENT, .5 * show), 2.0, true)
		light.draw_arc(from, size_now, 0.0, TAU, 20, Color(1.0, .96, .86, .4 * show), 1.5, true)
		var back: Vector2 = (now - from).normalized()
		if (now - from).length() > 30.0:
			for f in [.35, .7]:
				var at: Vector2 = from.lerp(now, f)
				light.draw_line(at, at - back.rotated(.6) * 10.0, Color(field.ACCENT, .8 * show), 2.0, true)
				light.draw_line(at, at - back.rotated(-.6) * 10.0, Color(field.ACCENT, .8 * show), 2.0, true)
		light.draw_arc(now, size_now + 12.0, -running * 6.0, -running * 6.0 + 4.4, 20, Color(field.ACCENT, .8 * show), 2.0, true)
	if clock >= snap_at:
		glow(center, 900.0, maxf(0.0, 1.0 - (clock - snap_at) / .1))
