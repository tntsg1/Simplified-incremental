extends Control
# The duel (双人对战): Core Siege's arrow strings turned on another player. Two defense cores face
# each other across one field, the left one on WASD, the right one on the arrows (or the computer).
# Each side is dealt two supports at a time from its loadout and keys one's fixed string to call it
# down on the other core; the intercept stands in a slot of its own, always there, keyed against
# whatever is coming in. The air wing shares its sorties and flies home to rearm when they are spent;
# while it is away only the other supports are dealt. Clean strings climb the overload, a wrong key
# drops a tier. Best of three rounds (or seven, or eleven). design/双人对战.md has the rules as agreed.

const BASE := Vector2(1600, 900)
const AMBER := Color("ffc94d")
const ICE := Color("6fd3ff")
const INK := Color("eeeeea")
const DIM := Color(1, 1, 1, .42)
const HOT := Color("ff6a3d")
const BG := Color("070707")
const CORE_X: Array[float] = [300.0, 1300.0]
const CORE_Y := 640.0
const GROUND := 716.0
const WING_Y := 560.0  # where each side's air wing circles, over its own core
const RUN_Y := 400.0  # the air wing's attack run: level, fast and straight across the other half
const RUN_SPEED := 1250.0
const WING_ACCEL := 1500.0  # px/s/s: it builds speed into the run, it does not glide
const GRAVITY := 1500.0
const BOMB_DRAG := 1.6  # per second: a finned bomb sheds the plane's speed and settles to its terminal fall
const HEAVY_DRAG := 2.6  # the heavy one, retarded harder: a slower, longer fall to read and stop
const DRONE_SPEED := 640.0
const DRONE_TURN := 3.0  # radians a second: a drone banks round in arcs, it cannot turn on the spot
const PAD_REST := GROUND - 27.0  # the air wing sitting on its pad, engine pods down
const TAKEOFF_LEAD := 1.6  # seconds of the rearm still to run when it lifts off, so it is up as the rearm ends
const LOAD_START := .08
const LOAD_STEP := .28  # each munition's share of the time on the pad
const WING_SCALE := 1.25
# The air wing in profile (x forward, y up): a flat lifting body, swept fins, a swivelling engine pod under it.
const HULL: Array[Vector2] = [Vector2(27, 0), Vector2(18, 3), Vector2(6, 6.2), Vector2(-6, 7.4), Vector2(-17, 6.4), Vector2(-25, 3.2), Vector2(-27, .5), Vector2(-25, -2.2), Vector2(-14, -4.2), Vector2(4, -4.2), Vector2(17, -2.4)]
const FIN: Array[Vector2] = [Vector2(-12, 6.8), Vector2(-21, 14.5), Vector2(-25.5, 14.5), Vector2(-21, 5.5)]
const POD_PIVOT := Vector2(-10.0, -4.8)
const MUNITION_AT: Array[Vector2] = [Vector2(13.0, -4.6), Vector2(8.0, -5.2), Vector2(3.0, -5.7)]
const RIG_Y := 236.0  # each side's firing console, between its keys and the middle
const GATE := 34.0  # how far the left's stick throws before the gate stops it
const RIG_SCALE: Array[float] = [1.3, 1.15]  # the consoles drawn larger than their own units
const DETENTS: Array[float] = [12.0, 23.0]  # the two teeth in each slot it knocks over on the way out
const ROW_Y: Array[float] = [438.0, 528.0]  # the lobby's two option rows
const START_Y := 616.0
const TURRET_DEPLOY := 1.0
const DROP_TIME := .42  # a deployment's pod falling from the sky before it slams in
const TS := 1.35  # the turret's size
const TURRET_HEAD: Array[Vector2] = [Vector2(-9, 6), Vector2(8, 6), Vector2(13, 2), Vector2(13, -3), Vector2(8, -6), Vector2(-9, -6), Vector2(-12, -2), Vector2(-12, 2)]
const CARD_Y: Array[float] = [158.0, 246.0]
const SLOT_Y := 336.0
const KEY_GAP := 40.0
const KEY_SCALE := .82
const CORE_HP := 2500.0
const TIER_DAMAGE: Array[float] = [1.0, 1.15, 1.3, 1.5, 1.7]  # the last only for a side far behind
const TIER_STEP := 2  # clean strings to a tier
const WING_SORTIES := 3
const WING_REARM := 15.0
const WRONG_WAIT := .35
const DEAL_WAIT := .25
const COUNTDOWN := 3.0
const ROUND_GAP := 4.2
const EMP_LOCK := 2.0
const TURRET_LIFE := 14.0
const TURRET_HP := 6
const INTERCEPT_CD := 4.0
const FLAK_CD := 8.0
const MATCHES: Array[int] = [3, 7, 11]
const BEHIND := 600.0  # this far down on the core and a side gets its comeback
const BIG_HIT := 60.0  # a hit this heavy breaks off the string they are keying
# The computer: keys a second, how often a key goes wrong, how long it takes to see a threat coming.
const BOTS := {"easy": {"speed": 2.6, "err": .09, "react": 1.0, "guard": .55}, "normal": {"speed": 4.0, "err": .05, "react": .6, "guard": .8}, "hard": {"speed": 6.0, "err": .02, "react": .32, "guard": .95}}
const BOT_LEVELS: Array[String] = ["easy", "normal", "hard"]
const UP := 0
const DOWN := 1
const LEFT := 2
const RIGHT := 3

# The twenty agreed supports, each with its fixed string. No string is the start of another (the
# duel test checks). Down starts the intercepts, and the railgun (the user's own string).
const SUPPORTS := {
	"strafe": {"kind": "wing", "code": [UP, RIGHT, RIGHT], "name": ["扫射", "Strafing run"], "line": ["沿直线机炮扫过，专拆对方部署物", "Cannon fire along a line, tears up what they set down"]},
	"carpet": {"kind": "wing", "code": [UP, RIGHT, DOWN, RIGHT], "name": ["地毯轰炸", "Carpet bombing"], "line": ["一排炸弹横着铺过对方核心", "A row of bombs laid across their core"]},
	"heavy": {"kind": "wing", "code": [UP, RIGHT, DOWN, DOWN, DOWN], "name": ["重磅炸弹", "Heavy bomb"], "line": ["单点巨额伤害，落得慢，容易被拦截", "One huge hit, slow to fall, easy to intercept"]},
	"cluster": {"kind": "wing", "code": [UP, RIGHT, LEFT, LEFT, UP], "name": ["集束炸弹", "Cluster bomb"], "line": ["在对方上空炸开，一大片小爆炸", "Bursts over them into a field of small blasts"]},
	"rockets": {"kind": "wing", "code": [UP, LEFT, RIGHT, UP], "name": ["火箭巢", "Rocket pods"], "line": ["一串火箭，专打对方炮台", "A salvo of rockets that hunts their turrets"]},
	"napalm": {"kind": "wing", "code": [UP, LEFT, LEFT, DOWN, RIGHT], "name": ["燃烧弹", "Napalm"], "line": ["落地留下火区，持续烧", "Leaves the ground burning round their core"]},
	"precision": {"kind": "orbital", "code": [RIGHT, RIGHT, UP], "cd": 8.0, "name": ["精确炮击", "Precision strike"], "line": ["单发，延时 2 秒，伤害高", "One shell after 2 s, hits hard"]},
	"gatling": {"kind": "orbital", "code": [RIGHT, DOWN, LEFT, UP, UP], "cd": 10.0, "name": ["加特林弹幕", "Gatling barrage"], "line": ["连续小弹压制", "A stream of small shells"]},
	"walking": {"kind": "orbital", "code": [RIGHT, DOWN, RIGHT, DOWN, RIGHT, UP], "cd": 12.0, "name": ["游走弹幕", "Walking barrage"], "line": ["从对方前沿一路推到核心", "Walks in from their front to their core"]},
	"emp": {"kind": "orbital", "code": [RIGHT, LEFT, RIGHT, LEFT], "cd": 16.0, "name": ["电磁脉冲", "EMP"], "line": ["不掉血，让对方 2 秒输不了指令", "No damage: they cannot key for 2 s"]},
	"laser": {"kind": "orbital", "code": [RIGHT, UP, RIGHT, UP, LEFT, LEFT], "cd": 22.0, "name": ["轨道激光", "Orbital laser"], "line": ["光束追着对方核心烧几秒，冷却最长", "A beam that walks onto their core and burns"]},
	"railgun": {"kind": "orbital", "code": [DOWN, UP, LEFT, DOWN, UP, RIGHT, DOWN, UP], "cd": 20.0, "name": ["轨道重炮", "Orbital railgun"], "line": ["全游戏最大的一发，预警也最长", "The biggest hit there is, the longest warning"]},
	"turret": {"kind": "deploy", "code": [LEFT, DOWN, RIGHT], "cd": 14.0, "name": ["机枪炮台", "Machine-gun turret"], "line": ["放在己方前沿，持续打对方部署物和核心", "Set on your front, keeps firing at theirs"]},
	"drones": {"kind": "deploy", "code": [LEFT, UP, LEFT, UP, RIGHT], "cd": 10.0, "name": ["无人机巢", "Drone hive"], "line": ["放出几架小无人机飞过去自爆", "A few small drones fly over and blow up"]},
	"mortar": {"kind": "deploy", "code": [LEFT, DOWN, LEFT, UP], "cd": 14.0, "name": ["迫击炮台", "Mortar"], "line": ["定时往对面抛炮弹", "Lobs a shell over at them every two seconds"]},
	"arc": {"kind": "deploy", "code": [LEFT, RIGHT, LEFT, DOWN], "cd": 12.0, "name": ["电弧塔", "Arc tower"], "line": ["电击靠近的对方无人机、火箭和扫射机", "Shocks their drones, rockets and strafing plane"]},
	"jam": {"kind": "jam", "code": [LEFT, LEFT, RIGHT, RIGHT], "cd": 14.0, "name": ["指令干扰", "Code jammer"], "line": ["打乱对方当前两条指令", "Scrambles their two strings"]},
	"blackout": {"kind": "jam", "code": [LEFT, LEFT, UP, DOWN], "cd": 16.0, "name": ["信号屏蔽", "Signal blackout"], "line": ["对方下一次轨道打击没有预警，落点还会偏", "Their next orbital strike shows no warning and drifts off"]},
	"intercept": {"kind": "guard", "code": [DOWN, UP, DOWN], "name": ["拦截弹", "Interceptor"], "line": ["打掉一个正飞过来的炸弹或炮弹", "Shoots down one bomb or shell coming in"]},
	"flak": {"kind": "guard", "code": [DOWN, UP, UP, DOWN], "name": ["防空齐射", "Flak volley"], "line": ["打下对方空袭机，逼它提前回去装填", "Downs their air wing: it has to rearm"]},
}
# The prototype's loadout, the same on both sides: eight dealt two at a time. Walking barrage and
# the EMP stand by for a swap (swap_loadout).
const LOADOUT: Array[String] = ["strafe", "carpet", "heavy", "precision", "gatling", "turret", "drones", "jam"]
const SPARE: Array[String] = ["walking", "emp"]
# The eighteen to choose eight from, laid out in the picking grid: two rows of air wing, two of
# orbital, then the deployed and the jammers.
const CHOICES: Array[String] = ["strafe", "carpet", "cluster", "heavy", "rockets", "napalm", "precision", "gatling", "walking", "laser", "railgun", "emp", "turret", "mortar", "drones", "arc", "jam", "blackout"]
const PICKS := 8
const PICK_GO := 3.0  # both sides ready: the match starts this long after, unless someone changes a pick
const CELL := Vector2(226.0, 62.0)
const CELL_GAP := 8.0
const GRID_Y := 236.0
# The codex's list: every support, numbered, in the picking order, the two intercepts last.
const CODEX: Array[String] = ["strafe", "carpet", "cluster", "heavy", "rockets", "napalm", "precision", "gatling", "walking", "laser", "railgun", "emp", "turret", "mortar", "drones", "arc", "jam", "blackout", "intercept", "flak"]
# What each does in numbers (at the lowest overload) and how the other side answers it.
const CODEX_NOTES := {
	"strafe": ["18 发机炮，每发约 2.6，专拆部署物", "防空齐射打下飞机；电弧塔会电它", "18 cannon rounds, ~2.6 each, tears up deployments", "Flak downs the plane; an arc tower shocks it"],
	"carpet": ["6 枚炸弹，每枚 18", "飞来时防空齐射；落下时拦截弹打掉一枚", "6 bombs, 18 each", "Flak on the way in; an interceptor takes one bomb"],
	"cluster": ["炸开成 14 颗子弹，每颗 12", "飞来时防空齐射；炸开前拦截弹打掉母弹；电弧塔电子弹", "Bursts into 14 bomblets, 12 each", "Flak on the way in; intercept the canister before it bursts; an arc tower shocks bomblets"],
	"heavy": ["一发 500，会打断对方输入", "落得慢，拦截弹最好打", "One bomb, 500, breaks their keying", "Slow to fall: the easiest thing to intercept"],
	"rockets": ["6 枚火箭，每枚 14，追部署物", "防空齐射打下飞机；电弧塔电火箭", "6 rockets, 14 each, hunting deployments", "Flak downs the plane; an arc tower shocks rockets"],
	"napalm": ["3 罐，每罐 12，留火区每秒 7 烧 6 秒", "防空齐射打下飞机；拦截弹打掉一罐", "3 canisters, 12 each, fire 7 a second for 6 s", "Flak downs the plane; intercept a canister"],
	"precision": ["2 秒预警，一发 380", "看到预警输拦截弹", "2 s warning, one shell of 380", "Key the interceptor when the warning shows"],
	"gatling": ["12 发，每发 9", "拦截弹可以整串打断", "12 shells, 9 each", "An interceptor stops the rest of the stream"],
	"walking": ["7 发从前沿推到核心，每发 16", "拦截弹可以整串打断", "7 shells walked from front to core, 16 each", "An interceptor stops the rest"],
	"laser": ["瞄准 1 秒，光束烧 3.5 秒，每秒 115", "拦截弹打掉光束", "1 s ranging, a beam for 3.5 s, 115 a second", "An interceptor cuts the beam"],
	"railgun": ["3.5 秒预警，一发 600", "预警最长，看到就输拦截弹", "3.5 s warning, one shell of 600", "The longest warning: intercept it"],
	"emp": ["不掉血，对方 2 秒输不了指令", "拦截弹打掉", "No damage: their keys locked for 2 s", "Intercept it"],
	"turret": ["14 秒，每 0.45 秒一发，先打无人机", "扫射、火箭巢专拆", "14 s, a round every 0.45 s, drones first", "Strafing and rocket pods tear it up"],
	"mortar": ["16 秒，每 2 秒抛一发，每发 22", "炮弹在天上时拦截弹打掉；扫射拆炮台", "16 s, a shell every 2 s, 22 each", "Intercept shells in the air; strafe the mortar"],
	"drones": ["4 架，每架 22", "拦截弹一次打掉整组；机枪炮台和电弧塔会打", "4 drones, 22 each", "One interceptor takes the whole flight; turrets and arc towers shoot them"],
	"arc": ["14 秒，电无人机、火箭、子弹和低空扫射机", "火箭巢、扫射拆掉它", "14 s, shocks drones, rockets, bomblets and a strafing plane", "Rocket pods and strafing take it down"],
	"jam": ["打乱对方当前两条指令", "被干扰的牌变红，只能按新指令输", "Scrambles their two strings", "A jammed card turns red: key its new string"],
	"blackout": ["对方下一次轨道打击没有预警，还会打偏", "被屏蔽的一方：下一发轨道打击会偏", "Their next orbital strike shows no warning and drifts", "Blacked out: your next orbital strike drifts"],
	"intercept": ["常驻，冷却 4 秒；打掉一个炸弹、炮弹、光束或整组无人机", "成功后对方过载 -1，自己冷却 -3 秒", "Always there, 4 s cooldown: stops a bomb, shell, beam or a whole flight", "A stop drops their overload and cools you 3 s sooner"],
	"flak": ["常驻，冷却 8 秒；打下正在攻击的空袭机", "成功后对方过载 -1，自己冷却 -3 秒", "Always there, 8 s cooldown: downs their wing on its run", "A stop drops their overload and cools you 3 s sooner"],
}

var game: Control
var stage: Node2D
var glow: Node2D
var smoke_layer: Node2D  # smoke and dust, drawn through duel_smoke.gdshader
var fire_layer: Node2D  # flames, drawn through duel_fire.gdshader
var key_nodes: Array = []  # per side: [card 0, card 1, slot]
var state: String = "lobby"  # lobby, count, live, gap, over
var paused: bool = false
var clock: float = 0.0
var state_t: float = 0.0
var time_scale: float = 1.0  # tests run it faster
var rng := RandomNumberGenerator.new()
var players: Array[Dictionary] = []
var threats: Array[Dictionary] = []  # everything in the air or counting down at one core
var turrets: Array[Dictionary] = []
var booms: Array[Dictionary] = []
var tracers: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var sparks: Array[Dictionary] = []  # {pos, vel, age, life, side}
var smokes: Array[Dictionary] = []  # {pos, vel, age, life, r, dark}
var scorches: Array[Dictionary] = []  # burnt ground: {pos, age, life, r}
var pillars: Array[Dictionary] = []  # an orbital shell's column of light: {x, y, age, life, w, side}
var fireballs: Array[Dictionary] = []  # a blast's burning core: {pos, vel, age, life, r}
var mushrooms: Array[Dictionary] = []  # the cloud a heavy blast lifts: {x, y, age, life, r, side}
var waves: Array[Dictionary] = []  # a heavy blast's shock running out along the ground: {x, age, life, r, side}
var fires: Array[Dictionary] = []  # napalm burning on the ground: {x, side, owner, age, life, r, dps, tick}
var arcs: Array[Dictionary] = []  # an arc tower's bolts: {from, to, age, life, seed, side}
var pending: Array[Dictionary] = []  # threats born inside the threat loop, added after it
var bomb_heard: float = -1.0
var scars: Array[Dictionary] = []  # ground the orbital laser has melted: {x, age, life, side}
var ruin: Array[Dictionary] = []  # what the fighting leaves for the rest of the match: craters, pocks, glass, wrecks, scrap
const RUIN_CAP := 140
# The order a core's ring edges break off in as it is worn down: the outer ring first, then the next.
const SHED_ORDER: Array[Vector2i] = [Vector2i(3, 0), Vector2i(3, 3), Vector2i(3, 1), Vector2i(3, 4), Vector2i(3, 2), Vector2i(3, 5), Vector2i(2, 1), Vector2i(2, 4), Vector2i(2, 0), Vector2i(2, 3), Vector2i(2, 5), Vector2i(2, 2), Vector2i(1, 2), Vector2i(1, 5), Vector2i(1, 0), Vector2i(1, 3)]
const PLATES_OFF: Array = [[1, 4], [0, 3]]  # the armour plates broken off at half and at a quarter
var lights: Array[Dictionary] = []  # a blast lighting what is round it: {pos, r, col, age, life}
var backdrop: Dictionary = {}  # the far field: stars, a ridge, a skyline, clouds, the two orbital stations
var station_flash: Array[float] = [0.0, 0.0]
var vignette: Texture2D
var cam_z: float = 0.0  # the camera's push in (0 none)
var cam_v: float = 0.0
var cam_f := Vector2(800, 520)  # what it pushes in on, in field units
var cam_target := Vector2(800, 520)
var slow_t: float = 0.0  # the killing blow's slow motion still to run, in real seconds
var beat: float = 0.0
var confetti: Array[Dictionary] = []  # the winner's shower: {pos, vel, age, life, col, rot, spin}
var show_t: float = 0.0  # since a round or the match was won
var fw_t: float = 0.0
var booed: bool = false
var stamped: bool = false
var taunt: String = ""
# Said over the beaten side when the match is lost (placeholder lines: the user's copy replaces them).
const TAUNTS := [["垃圾东西 就你也敢以下犯上？", "Trash. You dare defy me?"], ["面对我，你才是挑战者", "Facing me, you are the challenger"], ["你在我面前就是一粒蜉蝣见青天", "A mayfly gazing up at the sky"], ["你见我就是井底之蛙见明月", "A frog in a well, gazing at the moon"], ["和我比，你还差得远了", "You are nowhere near my level"], ["GG", "GG"], ["太简单了", "Too easy"]]  # the user's own lines (final copy)
var notes: Array[Dictionary] = []  # short calls over a side: {side, text, age, life, col}
var slugs: Array[Dictionary] = []  # turret rounds in flight: {from, to, age, life, side, hit}
var flash: float = 0.0  # the field whiting out under an orbital hit
var picked: Array = [[], []]  # each side's choices on the picking screen
var last_pick: Array = [[], []]  # what each side took last time, filled in when they come back
var pick_cursor: Array[int] = [0, 0]
var pick_go: float = -1.0  # counting down to the match once both are ready
var pick_shake: Array[float] = [0.0, 0.0]
var pick_t: float = 0.0
var codex_pick: int = 0
var codex_t: float = 0.0  # since the shown attack was last let go
var codex_step: int = 0  # how far a two-part demonstration has got
var pause_k: float = 0.0  # the pause screen coming up (1) and going (0)
var go_t: float = 99.0  # since the fight began, for its call
var hover: String = ""  # what the mouse is over on the duel's own screens
var mouse := Vector2(-1000, -1000)  # the mouse, in field units
var screen_mouse := Vector2(-9999, -9999)  # where the last mouse event put it, on this screen
var slide: Array[float] = [0.0, 0.0]  # each lobby row's underline, sliding to its pick
var slide_w: Array[float] = [0.0, 0.0]
var start_lit: float = 0.0
var focus: Array[float] = [0.0, 0.0]  # how lit each half of the lobby's field is under the mouse
var ripple_t: float = 0.0
var parallax := Vector2.ZERO
var base_pos := Vector2.ZERO
var hit_heard: float = -1.0  # when a round's hit was last heard: a burst is heard as hits, not a roar
var stars: Array[Dictionary] = []  # a round's strike: {pos, age, life, ang, size, side}
var floats: Array[Dictionary] = []  # the big hits' damage, rising off the core: {pos, value, age, life, side}
var soft: Texture2D  # a soft round glow for flashes and engines
var loadout: Array[String] = LOADOUT.duplicate()
var round_no: int = 0
var best_of: int = 3
var round_winner: int = -1
var match_winner: int = -1
var shake: float = 0.0
var serial: int = 0
# The lobby: who the right-hand side is, and how many rounds.
var lobby_row: int = 0
var opponent: int = 0  # 0 a second player, 1-3 the computer (easy, normal, hard)
var length_pick: int = 0
var stats: Dictionary = {"fired": [0, 0], "intercepted": [0, 0], "downed": [0, 0]}

func setup(owner_game: Control) -> void:
	game = owner_game
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5, .5)
	tex.fill_to = Vector2(1.0, .5)
	tex.width = 128
	tex.height = 128
	soft = tex
	var vg := Gradient.new()
	vg.offsets = PackedFloat32Array([0.0, .72, 1.0])
	vg.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	var vt := GradientTexture2D.new()
	vt.gradient = vg
	vt.fill = GradientTexture2D.FILL_RADIAL
	vt.fill_from = Vector2(.5, .5)
	vt.fill_to = Vector2(1.0, .5)
	vt.width = 256
	vt.height = 256
	vignette = vt
	build_backdrop()
	stage = Node2D.new()
	stage.draw.connect(draw_stage)
	add_child(stage)
	glow = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	glow.draw.connect(draw_glow)
	smoke_layer = Node2D.new()
	var smoke_mat := ShaderMaterial.new()
	smoke_mat.shader = preload("res://assets/duel_smoke.gdshader")
	smoke_layer.material = smoke_mat
	smoke_layer.draw.connect(draw_smoke)
	stage.add_child(smoke_layer)
	stage.add_child(glow)
	fire_layer = Node2D.new()
	var fire_mat := ShaderMaterial.new()
	fire_mat.shader = preload("res://assets/duel_fire.gdshader")
	fire_layer.material = fire_mat
	fire_layer.draw.connect(draw_fire)
	stage.add_child(fire_layer)
	for side in range(2):
		var row: Array = []
		for i in range(3):
			row.append(keys_node(side))
		key_nodes.append(row)
	var top := Node2D.new()
	top.draw.connect(draw_top)
	top.name = "Top"
	stage.add_child(top)
	resized.connect(arrange)
	arrange()
	new_players()

func build_backdrop() -> void:
	# The far field, laid out once: stars, a mountain ridge, an industrial skyline with its aircraft
	# lights, long thin clouds, and the two orbital stations the strikes come down from.
	var r := RandomNumberGenerator.new()
	r.seed = 4471
	var stars: Array = []
	for i in range(140):
		stars.append([Vector2(r.randf_range(-200, BASE.x + 200), r.randf_range(-40, 470)), r.randf_range(.6, 1.8), r.randf() * TAU, r.randf_range(.08, .35)])
	var ridge := PackedVector2Array()
	var x: float = -300.0
	while x < BASE.x + 300.0:
		ridge.append(Vector2(x, 560.0 + 40.0 * sin(x * .006) + 22.0 * sin(x * .017 + 1.3) + r.randf_range(-10, 10)))
		x += r.randf_range(22, 46)
	var skyline: Array = []
	x = -250.0
	while x < BASE.x + 250.0:
		var w: float = r.randf_range(18, 60)
		var h: float = r.randf_range(26, 120) * (1.0 - .6 * exp(-pow((x - BASE.x * .5) / 260.0, 2.0)))
		skyline.append({"x": x, "w": w, "h": h, "mast": r.randf() < .3, "phase": r.randf() * TAU})
		x += w + r.randf_range(4, 30)
	var clouds: Array = []
	for i in range(7):
		clouds.append({"x": r.randf_range(0, BASE.x), "y": r.randf_range(150, 330), "w": r.randf_range(240, 520), "speed": r.randf_range(4, 12) * (1.0 if i % 2 == 0 else -1.0)})
	backdrop = {"stars": stars, "ridge": ridge, "skyline": skyline, "clouds": clouds}

func layer_xf(ci: CanvasItem, depth: float, jolt: Vector2) -> void:
	# Draw a layer of the far field at its depth (0 pinned far away, 1 on the field itself): it takes
	# that share of the camera's push, the lobby's drift and the field's shake.
	var a: float = (1.0 + cam_z * depth) / (1.0 + cam_z)
	var b: Vector2 = cam_f * cam_z * (1.0 - depth) / (1.0 + cam_z) - parallax * (1.0 - depth) / (k() * (1.0 + cam_z))
	ci.draw_set_transform(b + jolt * depth, 0.0, Vector2.ONE * a)

func draw_backdrop(ci: CanvasItem, jolt: Vector2) -> void:
	# The stars, barely there, twinkling.
	layer_xf(ci, .05, jolt)
	for st in backdrop.stars:
		var tw: float = .6 + .4 * sin(clock * 1.7 + float(st[2]))
		ci.draw_circle(Vector2(st[0]), float(st[1]), Color(1, 1, 1, float(st[3]) * tw))
	# The two orbital stations, far up over each half: they flare as they fire.
	for side in range(2):
		var at := Vector2(CORE_X[side] + (120.0 if side == 0 else -120.0) + sin(clock * .07 + side) * 30.0, 104.0)
		var col: Color = tone(side)
		var fl: float = station_flash[side]
		ci.draw_line(at + Vector2(-34, 0), at + Vector2(34, 0), Color(col, .35 + .5 * fl), 1.4)
		for sgn in [-1.0, 1.0]:
			ci.draw_rect(Rect2(at + Vector2(sgn * 34.0 - (14.0 if sgn > 0 else 0.0), -5.0), Vector2(14, 10)), Color(col, .18 + .4 * fl), false, 1.0)
		ci.draw_circle(at, 5.0, Color(.08, .08, .08))
		ci.draw_arc(at, 5.0, 0.0, TAU, 12, Color(col, .5 + .5 * fl), 1.2, true)
		ci.draw_line(at + Vector2(0, 5), at + Vector2(0, 14), Color(col, .4 + .6 * fl), 1.2)
	# Long thin clouds drifting.
	layer_xf(ci, .12, jolt)
	for c in backdrop.clouds:
		var cx: float = fposmod(float(c.x) + clock * float(c.speed), BASE.x + 800.0) - 400.0
		ci.draw_texture_rect(soft, Rect2(Vector2(cx - float(c.w) * .5, float(c.y) - 14.0), Vector2(float(c.w), 28.0)), false, Color(.7, .7, .75, .045))
	# The far ridge.
	layer_xf(ci, .25, jolt)
	var ridge: PackedVector2Array = backdrop.ridge
	var fill := ridge.duplicate()
	fill.append(Vector2(BASE.x + 300.0, GROUND + 200.0))
	fill.append(Vector2(-300.0, GROUND + 200.0))
	ci.draw_colored_polygon(fill, Color(.055, .055, .06))
	ci.draw_polyline(ridge, Color(1, 1, 1, .07), 1.2, true)
	# The skyline nearer in, its masts blinking red for aircraft.
	layer_xf(ci, .5, jolt)
	for b in backdrop.skyline:
		var bx: float = b.x
		var bw: float = b.w
		var bh: float = b.h
		ci.draw_rect(Rect2(Vector2(bx, GROUND - bh), Vector2(bw, bh + 200.0)), Color(.04, .04, .045))
		ci.draw_line(Vector2(bx, GROUND - bh), Vector2(bx + bw, GROUND - bh), Color(1, 1, 1, .06), 1.0)
		for wy in range(int(bh / 14.0)):
			if fposmod(sin(bx * 3.1 + wy * 7.7) * 437.5, 1.0) < .18:
				ci.draw_rect(Rect2(Vector2(bx + bw * .3, GROUND - bh + 8.0 + wy * 14.0), Vector2(3, 2)), Color(1, .85, .6, .25))
		if bool(b.mast):
			var top := Vector2(bx + bw * .5, GROUND - bh - 26.0)
			ci.draw_line(Vector2(top.x, GROUND - bh), top, Color(1, 1, 1, .1), 1.0)
			var blink: float = 1.0 if fposmod(clock * .8 + float(b.phase), 1.0) < .12 else .15
			ci.draw_circle(top, 1.8, Color(1, .2, .15, .8 * blink))
	ci.draw_set_transform(jolt)

func punch(at: Vector2, amount: float) -> void:
	# A heavy hit kicks the camera in on it.
	cam_v += amount * 3.0
	cam_target = at

func keys_node(side: int) -> Node2D:
	var node := Node2D.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/machine_fx.gdshader")
	mat.set_shader_parameter("mode", 2)
	mat.set_shader_parameter("cold", float(side))
	node.material = mat
	node.draw.connect(func(): node.draw_rect(Rect2(-210.0, -60.0, 420.0, 120.0), Color.WHITE))
	node.scale = Vector2.ONE * KEY_SCALE
	node.visible = false
	stage.add_child(node)
	return node

func k() -> float:
	return minf(size.x / BASE.x, size.y / BASE.y)

func arrange() -> void:
	if stage == null:
		return
	var s: float = k()
	stage.scale = Vector2.ONE * s
	base_pos = (size - BASE * s) * .5
	stage.position = base_pos + parallax

func words(zh: String, en: String) -> String:
	return game.words(zh, en)

func tone(side: int) -> Color:
	return AMBER if side == 0 else ICE

func name_of(id: String) -> String:
	return words(str(SUPPORTS[id].name[0]), str(SUPPORTS[id].name[1]))

# --- the match ---

func new_players() -> void:
	players.clear()
	for side in range(2):
		players.append({"side": side, "hp": CORE_HP, "shown_hp": CORE_HP, "tier": 0, "streak": 0, "typed": [], "cards": ["", ""], "jammed": [[], []], "deal_t": [0.0, 0.0], "cd": {}, "sorties": WING_SORTIES, "rearm": 0.0, "wing": {"pos": Vector2(CORE_X[side], WING_Y - 60.0), "vel": Vector2.ZERO, "phase": "circle", "t": 0.0, "angle": rng.randf() * TAU, "queue": [], "payload": {}, "drop_t": 0.0, "dropped": 0, "trail": [], "down": false, "face": 1.0 if side == 0 else -1.0, "yaw": 1.0 if side == 0 else -1.0, "pitch": 0.0, "pod": 0.0, "thrust": .4, "loaded": WING_SORTIES, "pad_from": 0.0, "lift": 1.0}, "lock": 0.0, "wrong_t": 0.0, "shake": 0.0, "press": 0.0, "hit_flash": 0.0, "guard_cd": {"intercept": 0.0, "flak": 0.0}, "wins": 0, "bot": {}, "fizzle": 0.0, "rig": new_rig(), "hits": [], "flinch": 0.0, "flinch_dir": Vector2.ZERO, "loadout": LOADOUT.duplicate(), "blinded": false, "static_t": 0.0, "behind": false, "behind_used": false, "free_guard": false, "white": 0.0, "squash": 0.0, "squash_v": 0.0, "cast": 0.0, "white_t": 0.0, "crawl_t": 0.0, "shed": 0, "stage": 0})

func new_rig() -> Dictionary:
	# The firing console's moving parts: the left's stick and breech, the right's dial.
	return {"stick": Vector2.ZERO, "stick_v": Vector2.ZERO, "throw": Vector2.ZERO, "hold": 0.0, "jolt": 0.0, "jolt_dir": Vector2.ZERO, "stop": Vector2.ZERO, "stop_t": 0.0, "ang": -PI * .5, "spin": 0.0, "goal": -PI * .5, "sense": 0.0, "home": 0.0, "rounds": [], "bolt": 0.0, "ring": 0.0, "armed": false, "collar": -PI * .5, "collar_goal": -PI * .5, "collar_v": 0.0, "wait": 0.0, "passed": 0, "notch_t": 0.0, "flaps": [0.0, 0.0, 0.0, 0.0], "key_y": 0.0, "key_v": 0.0}

func set_bot(side: int, level: String) -> void:
	if level == "":
		players[side].bot = {}
		return
	var b: Dictionary = BOTS[level].duplicate()
	b["level"] = level
	b["plan"] = []
	b["next"] = .6
	players[side].bot = b

func start_match() -> void:
	for side in range(2):
		players[side].wins = 0
	best_of = MATCHES[length_pick]
	set_bot(1, "" if opponent == 0 else BOT_LEVELS[opponent - 1])
	for side in range(2):
		if (players[side].loadout as Array).size() != PICKS:
			players[side].loadout = LOADOUT.duplicate()
	round_no = 0
	match_winner = -1
	focus = [0.0, 0.0]
	stats = {"fired": [0, 0], "intercepted": [0, 0], "downed": [0, 0]}
	ruin.clear()
	start_round()

func start_round() -> void:
	confetti.clear()
	show_t = 0.0
	round_no += 1
	round_winner = -1
	threats.clear()
	turrets.clear()
	booms.clear()
	tracers.clear()
	debris.clear()
	sparks.clear()
	smokes.clear()
	scorches.clear()
	pillars.clear()
	fireballs.clear()
	mushrooms.clear()
	waves.clear()
	slugs.clear()
	lights.clear()
	fires.clear()
	arcs.clear()
	notes.clear()
	scars.clear()
	pending.clear()
	stars.clear()
	floats.clear()
	flash = 0.0
	for m in ruin:
		# Last round's wrecks have burnt out; what it left goes dark under this round's.
		m.burn = 0.0
		m.heat = 0.0
	for p in players:
		p.hp = CORE_HP
		p.shown_hp = CORE_HP
		p.shed = 0
		p.stage = 0
		p.tier = 0
		p.streak = 0
		p.typed = []
		p.cards = ["", ""]
		p.jammed = [[], []]
		p.deal_t = [0.0, .15]
		p.cd = {}
		p.sorties = WING_SORTIES
		p.rearm = 0.0
		p.wing.phase = "circle"
		p.wing.queue = []
		p.wing.down = false
		p.wing.pos = Vector2(CORE_X[p.side], WING_Y - 60.0)
		p.wing.vel = Vector2.ZERO
		p.wing.payload = {}
		p.wing.trail = []
		p.wing.face = 1.0 if int(p.side) == 0 else -1.0
		p.wing.yaw = p.wing.face
		p.wing.pitch = 0.0
		p.wing.pod = 0.0
		p.wing.loaded = WING_SORTIES
		p.wing.lift = 1.0
		p.rig = new_rig()
		p.hits = []
		p.flinch = 0.0
		p.blinded = false
		p.static_t = 0.0
		p.behind = false
		p.behind_used = false
		p.free_guard = false
		p.lock = 0.0
		p.wrong_t = 0.0
		p.guard_cd = {"intercept": 0.0, "flak": 0.0}
		if not p.bot.is_empty():
			p.bot.plan = []
			p.bot.next = .8
	state = "count"
	state_t = COUNTDOWN
	game.audio.ui("ui_open")

func music_key() -> String:
	# The lobby keeps the title's music; the fight has its own, and the deciding round a harder one.
	if state in ["lobby", "pick"] or players.is_empty() or is_queued_for_deletion():
		return ""
	var last: int = wins_needed() - 1
	if int(players[0].wins) == last and int(players[1].wins) == last:
		return "music/boss_fury"
	return "music/orbital"

func wins_needed() -> int:
	return best_of / 2 + 1

func end_round(winner: int) -> void:
	if state != "live":
		return
	round_winner = winner
	players[winner].wins += 1
	var loser: Dictionary = players[1 - winner]
	for i in range(5):
		boom(Vector2(CORE_X[loser.side], CORE_Y) + Vector2(rng.randf_range(-60, 60), rng.randf_range(-50, 30)), 70.0 + 30.0 * i, .9 + .15 * i, 1 - winner)
	shake = 1.0
	slow_t = .9
	cam_v += .6
	sound("core_blast", 0.0, 1 - winner)
	# The win is celebrated: the crowd goes up for the winner, and the beaten side gets no mercy.
	show_t = 0.0
	fw_t = .2
	booed = false
	stamped = false
	var pick: Array = TAUNTS[rng.randi() % TAUNTS.size()]
	taunt = words(str(pick[0]), str(pick[1]))
	if int(players[winner].wins) >= wins_needed():
		match_winner = winner
		state = "over"
		state_t = 0.0
		game.audio.ui("victory")
		sound("duel_crowd", 0.0, -1)
		sound("duel_applause", -3.0, -1)
	else:
		state = "gap"
		state_t = ROUND_GAP
		sound("duel_crowd", -6.0, -1, 1.05)

func side_name(side: int) -> String:
	return words("黄方", "Yellow") if side == 0 else words("蓝方", "Blue")

func run_show(delta: float) -> void:
	# The celebration: fireworks and confetti over the winner, the loser's core sputtering, the stamp
	# slammed onto them and the crowd's jeer.
	show_t += delta
	var w: int = round_winner
	var big: bool = state == "over"
	var cx: float = CORE_X[w]
	fw_t -= delta
	if fw_t <= 0.0 and (big and show_t < 6.0 or not big and show_t < 1.6):
		fw_t = rng.randf_range(.22, .45) if big else .5
		var at := Vector2(cx + rng.randf_range(-320, 320), rng.randf_range(110, 330))
		var cols: Array = [tone(w), Color.WHITE, HOT, tone(w).lerp(Color.WHITE, .5)]
		var col: Color = cols[rng.randi() % cols.size()]
		boom(at, 40.0, .4, w)
		for i in range(46):
			sparks.append({"pos": at, "vel": Vector2.from_angle(TAU * i / 46.0 + rng.randf_range(-.05, .05)) * rng.randf_range(220, 360), "age": 0.0, "life": rng.randf_range(.7, 1.1), "side": w})
		if rng.randf() < .6:
			sound("ending_firework", -10.0, w, rng.randf_range(.9, 1.15))
	var rate: float = (34.0 if show_t < 4.5 else 8.0) if big else (14.0 if show_t < 1.8 else 0.0)
	for i in range(int(rate * delta) + (1 if rng.randf() < fposmod(rate * delta, 1.0) else 0)):
		var cols2: Array = [tone(w), Color.WHITE, tone(w).lerp(Color.WHITE, .5), HOT]
		confetti.append({"pos": Vector2(cx + rng.randf_range(-380, 380), -20.0), "vel": Vector2(rng.randf_range(-40, 40), rng.randf_range(80, 170)), "age": 0.0, "life": 4.0, "col": cols2[rng.randi() % cols2.size()], "rot": rng.randf() * TAU, "spin": rng.randf_range(-8, 8)})
	for c in confetti:
		c.age = float(c.age) + delta
		c.rot = float(c.rot) + float(c.spin) * delta
		c.pos = Vector2(c.pos) + (Vector2(c.vel) + Vector2(sin(float(c.age) * 5.0 + float(c.spin)) * 50.0, 0.0)) * delta
	confetti.assign(confetti.filter(func(c): return float(c.age) < float(c.life) and float(c.pos.y) < GROUND))
	# The beaten core: it smokes and spits sparks.
	var lc := Vector2(CORE_X[1 - w], CORE_Y)
	if rng.randf() < delta * 10.0:
		smokes.append({"pos": lc + Vector2(rng.randf_range(-30, 30), -20.0), "vel": Vector2(rng.randf_range(-15, 15), -rng.randf_range(40, 90)), "age": 0.0, "life": 2.0, "r": rng.randf_range(14, 24), "dark": true})
	if rng.randf() < delta * 6.0:
		for i in range(5):
			sparks.append({"pos": lc, "vel": Vector2.from_angle(rng.randf_range(PI * 1.1, PI * 1.9)) * rng.randf_range(120, 300), "age": 0.0, "life": .4, "side": 1 - w})
	var stamp_at: float = .9 if big else .55
	if not stamped and show_t >= stamp_at:
		stamped = true
		shake = maxf(shake, .7 if big else .35)
		sound("duel_stick_in", 0.0, 1 - w, .8)
	if big and not booed and show_t >= 1.1:
		booed = true
		sound("duel_boo", 0.0, 1 - w)

# --- typing ---

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var code: int = event.keycode
	if code == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if state == "lobby":
		lobby_key(code)
		return
	if state == "pick":
		pick_key(code)
		return
	if state == "codex":
		codex_key(code)
		return
	if code == KEY_ESCAPE:
		if state == "over":
			leave()
		elif paused:
			leave()
		else:
			paused = true
			game.audio.ui("ui_open")
		return
	if paused:
		if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			paused = false
			game.audio.ui("ui_close")
		return
	if state == "over":
		if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			start_match()
		return
	var side: int = -1
	var way: int = -1
	match code:
		KEY_W: side = 0; way = UP
		KEY_S: side = 0; way = DOWN
		KEY_A: side = 0; way = LEFT
		KEY_D: side = 0; way = RIGHT
		KEY_UP: side = 1; way = UP
		KEY_DOWN: side = 1; way = DOWN
		KEY_LEFT: side = 1; way = LEFT
		KEY_RIGHT: side = 1; way = RIGHT
	if side < 0 or not players[side].bot.is_empty():
		return
	key(side, way)

func lobby_key(code: int) -> void:
	match code:
		KEY_W, KEY_UP:
			lobby_row = (lobby_row + 2) % 3
			game.audio.ui("ui_click")
		KEY_S, KEY_DOWN:
			lobby_row = (lobby_row + 1) % 3
			game.audio.ui("ui_click")
		KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
			var step: int = -1 if code in [KEY_A, KEY_LEFT] else 1
			if lobby_row == 0:
				opponent = posmod(opponent + step, 4)
			elif lobby_row == 1:
				length_pick = posmod(length_pick + step, MATCHES.size())
			game.audio.ui("ui_click")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			open_pick()
		KEY_TAB, KEY_C:
			open_codex()
		KEY_ESCAPE:
			leave()

func open_codex() -> void:
	# The codex: every attack played out on the field, one at a time, over and over; nobody's core
	# takes damage.
	state = "codex"
	paused = false
	best_of = 3
	set_bot(1, "")
	for side in range(2):
		players[side].loadout = LOADOUT.duplicate()
	start_round()
	state = "codex"
	codex_show(codex_pick)
	game.audio.ui("ui_open")

func codex_show(i: int) -> void:
	codex_pick = posmod(i, CODEX.size())
	codex_t = 0.0
	codex_step = 0
	threats.clear()
	pending.clear()
	fires.clear()
	# A clean field for each one shown: nothing left over from the last.
	for list in [mushrooms, smokes, fireballs, scorches, waves, pillars, sparks, slugs, arcs, floats, notes, booms, tracers, debris, stars, ruin]:
		list.clear()
	flash = 0.0
	for tu in turrets:
		tu.life = 0.0
	for p in players:
		p.lock = 0.0
		p.blinded = false
		p.jammed = [[], []]
		p.sorties = WING_SORTIES
		p.rearm = 0.0
		# The wing back on station with nothing aboard, so the new one is what flies.
		var w: Dictionary = p.wing
		w.queue = []
		w.payload = {}
		w.phase = "circle"
		w.down = false
		w.pos = Vector2(CORE_X[p.side], WING_Y - 60.0)
		w.vel = Vector2.ZERO
		w.trail = []
	codex_go()

func codex_go() -> void:
	# Let the shown attack go from the left at the right; the defences are shown on the right
	# stopping it, and the blackout shown making the right's own strike drift.
	var id: String = CODEX[codex_pick]
	var left: Dictionary = players[0]
	var right: Dictionary = players[1]
	codex_t = 0.0
	codex_step = 0
	left.sorties = WING_SORTIES
	left.rearm = 0.0
	match id:
		"intercept":
			launch(left, "precision")
		"flak":
			launch(left, "heavy")
		"blackout":
			launch(left, "blackout")
		_:
			launch(left, id)
	right.sorties = WING_SORTIES

func run_codex(delta: float) -> void:
	codex_t += delta
	var id: String = CODEX[codex_pick]
	var left: Dictionary = players[0]
	var right: Dictionary = players[1]
	for p in players:
		p.hp = CORE_HP
		p.shown_hp = CORE_HP
		p.lock = maxf(0.0, float(p.lock) - delta)
		p.wrong_t = 0.0
		p.cd = {}
		run_deal(p, delta)
	if id == "intercept" and codex_step == 0 and codex_t > 1.1:
		codex_step = 1
		right.guard_cd = {"intercept": 0.0, "flak": 0.0}
		guard(right)
	if id == "flak" and codex_step == 0 and inbound(left):
		codex_step = 1
		right.guard_cd = {"intercept": 0.0, "flak": 0.0}
		guard(right)
	if id == "blackout" and codex_step == 0 and codex_t > 1.6:
		codex_step = 1
		launch(right, "precision")
	# Again once it has played out: the field quiet, or long enough.
	var busy: bool = not threats.is_empty() or not fires.is_empty() or str(left.wing.phase) not in ["circle"]
	var deployed: bool = SUPPORTS[id].kind == "deploy" and id != "drones"
	var again: float = 9.0 if deployed else 2.0
	if (not busy and codex_t > again) or codex_t > 16.0:
		if deployed:
			for tu in turrets:
				tu.life = 0.0
		if str(left.wing.phase) in ["circle", "approach", "land", "pad", "takeoff", "enter"] or SUPPORTS[id].kind != "wing":
			if str(left.wing.phase) != "circle":
				left.wing.phase = "circle"
				left.wing.pos = Vector2(CORE_X[0], WING_Y - 60.0)
				left.wing.vel = Vector2.ZERO
				left.wing.down = false
			codex_go()

func codex_key(code: int) -> void:
	match code:
		KEY_W, KEY_UP:
			codex_show(codex_pick - 1)
			game.audio.ui("ui_click")
		KEY_S, KEY_DOWN:
			codex_show(codex_pick + 1)
			game.audio.ui("ui_click")
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			codex_show(codex_pick)
			game.audio.ui("ui_click")
		KEY_ESCAPE, KEY_TAB, KEY_C:
			close_codex()

func close_codex() -> void:
	threats.clear()
	fires.clear()
	for tu in turrets:
		tu.life = 0.0
	state = "lobby"
	game.audio.ui("ui_close")

func codex_row(i: int) -> Rect2:
	return Rect2(Vector2(28.0, 132.0 + i * 31.0), Vector2(250.0, 29.0))

func open_pick() -> void:
	# Before the match each side picks the eight supports it takes in; the computer picks at once.
	state = "pick"
	pick_t = 0.0
	pick_go = -1.0
	best_of = MATCHES[length_pick]
	set_bot(1, "" if opponent == 0 else BOT_LEVELS[opponent - 1])
	for side in range(2):
		picked[side] = (last_pick[side] as Array).duplicate()
		pick_cursor[side] = 0
		if not players[side].bot.is_empty():
			picked[side] = bot_pick()
	game.audio.ui("ui_open")

func bot_pick() -> Array:
	# A balanced eight: three of the air wing, three orbital, one set down, one jammer.
	var out: Array = []
	for group in [[["strafe", "carpet", "cluster", "heavy", "rockets", "napalm"], 3], [["precision", "gatling", "walking", "laser", "railgun", "emp"], 3], [["turret", "mortar", "drones", "arc"], 1], [["jam", "blackout"], 1]]:
		var pool: Array = (group[0] as Array).duplicate()
		pool.shuffle()
		out.append_array(pool.slice(0, int(group[1])))
	return out

func pick_key(code: int) -> void:
	var moves := {KEY_W: [0, Vector2i(0, -1)], KEY_S: [0, Vector2i(0, 1)], KEY_A: [0, Vector2i(-1, 0)], KEY_D: [0, Vector2i(1, 0)], KEY_UP: [1, Vector2i(0, -1)], KEY_DOWN: [1, Vector2i(0, 1)], KEY_LEFT: [1, Vector2i(-1, 0)], KEY_RIGHT: [1, Vector2i(1, 0)]}
	if code == KEY_ESCAPE:
		state = "lobby"
		game.audio.ui("ui_close")
		return
	if moves.has(code):
		var side: int = moves[code][0]
		if not players[side].bot.is_empty():
			return
		var step: Vector2i = moves[code][1]
		var cell := Vector2i(pick_cursor[side] % 3, pick_cursor[side] / 3) + step
		pick_cursor[side] = posmod(cell.y, 6) * 3 + posmod(cell.x, 3)
		game.audio.ui("ui_click")
		return
	if code == KEY_SPACE:
		toggle_pick(0, pick_cursor[0])
	elif code in [KEY_ENTER, KEY_KP_ENTER]:
		toggle_pick(1 if players[1].bot.is_empty() else 0, pick_cursor[1] if players[1].bot.is_empty() else pick_cursor[0])

func toggle_pick(side: int, index: int) -> void:
	if not players[side].bot.is_empty():
		return
	var id: String = CHOICES[index]
	var mine: Array = picked[side]
	if mine.has(id):
		mine.erase(id)
		sound("card_miss", -10.0, side, 1.3)
	elif mine.size() < PICKS:
		mine.append(id)
		sound("card_pick", -4.0, side)
	else:
		pick_shake[side] = 1.0
		game.audio.ui("ui_deny")
		return
	pick_go = -1.0

func run_pick(delta: float) -> void:
	pick_t += delta
	for side in range(2):
		pick_shake[side] = maxf(0.0, pick_shake[side] - delta * 4.0)
	var ready: bool = (picked[0] as Array).size() == PICKS and (picked[1] as Array).size() == PICKS
	if not ready:
		pick_go = -1.0
		return
	if pick_go < 0.0:
		pick_go = PICK_GO
	pick_go -= delta
	if pick_go <= 0.0:
		for side in range(2):
			players[side].loadout = (picked[side] as Array).duplicate()
			last_pick[side] = (picked[side] as Array).duplicate()
		start_match()

func pick_cell(side: int, index: int) -> Rect2:
	var cx: float = 400.0 if side == 0 else 1200.0
	var x0: float = cx - (CELL.x * 3.0 + CELL_GAP * 2.0) * .5
	return Rect2(Vector2(x0 + (index % 3) * (CELL.x + CELL_GAP), GRID_Y + (index / 3) * (CELL.y + CELL_GAP)), CELL)

func leave() -> void:
	game.leave_duel()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		screen_mouse = event.position
		mouse = top_point(screen_mouse)
		hover = ""
		for item in menu_items():
			if Rect2(item[1]).has_point(mouse):
				hover = str(item[0])
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hover != "":
		act(hover)
		accept_event()

func act(id: String) -> void:
	# A click on one of the duel's own screens: the same as its key.
	if id.begins_with("card"):
		var side: int = int(id.substr(4, 1))
		var index: int = int(id.substr(6))
		if players[side].bot.is_empty():
			pick_cursor[side] = index
			toggle_pick(side, index)
		return
	if id.begins_with("entry"):
		codex_show(int(id.substr(5)))
		game.audio.ui("ui_click")
		return
	if id == "uncodex":
		close_codex()
		return
	if id == "replay":
		codex_show(codex_pick)
		game.audio.ui("ui_click")
		return
	if id == "codex":
		open_codex()
		return
	if id == "unpick":
		state = "lobby"
		game.audio.ui("ui_close")
		return
	if id.begins_with("opt"):
		var row: int = int(id.substr(3, 1))
		var i: int = int(id.substr(5))
		if row == 0:
			opponent = i
		else:
			length_pick = i
		lobby_row = row
		game.audio.ui("ui_click")
		return
	match id:
		"start":
			open_pick()
		"again":
			start_match()
		"back", "quit":
			leave()
		"resume":
			paused = false
			game.audio.ui("ui_close")

func text_w(s: String, px: int) -> float:
	return game.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

func option_names(row: int) -> Array:
	if row == 0:
		return [words("第二位玩家", "Second player"), words("电脑 · 简单", "Computer · easy"), words("电脑 · 普通", "Computer · normal"), words("电脑 · 困难", "Computer · hard")]
	var out: Array = []
	for n in MATCHES:
		out.append(words("%d 局 %d 胜", "Best of %d") % [n, n / 2 + 1] if game.language.begins_with("zh") else words("%d 局 %d 胜", "Best of %d") % n)
	return out

func lobby_items() -> Array:
	# The lobby's clickable things, laid out from their words' widths: [id, rect, words].
	var items: Array = []
	for row in range(2):
		var names: Array = option_names(row)
		var widths: Array = []
		var total: float = 18.0 * (names.size() - 1)
		for n in names:
			var w: float = text_w(str(n), 19) + 30.0
			widths.append(w)
			total += w
		var x: float = BASE.x * .5 - total * .5
		for i in range(names.size()):
			items.append(["opt%d_%d" % [row, i], Rect2(x, ROW_Y[row] - 30.0, widths[i], 44.0), str(names[i])])
			x += float(widths[i]) + 18.0
	items.append(["start", Rect2(BASE.x * .5 - 140.0, START_Y - 40.0, 280.0, 58.0), ""])
	var back: String = words("<  返回", "<  Back")
	items.append(["back", Rect2(52.0, 42.0, text_w(back, 16) + 24.0, 36.0), back])
	var book: String = words("攻击图鉴  >", "Attack codex  >")
	var w: float = text_w(book, 16) + 24.0
	items.append(["codex", Rect2(BASE.x - 52.0 - w, 42.0, w, 36.0), book])
	return items

func menu_items() -> Array:
	if state == "lobby":
		return lobby_items()
	if state == "codex":
		var rows: Array = []
		for i in range(CODEX.size()):
			rows.append(["entry%d" % i, codex_row(i), ""])
		var back: String = words("<  返回", "<  Back")
		rows.append(["uncodex", Rect2(28.0, 42.0, text_w(back, 16) + 24.0, 36.0), back])
		rows.append(["replay", Rect2(320.0, 386.0, 170.0, 40.0), words("再放一次  回车", "Again  Enter")])
		return rows
	if state == "pick":
		var items: Array = []
		for side in range(2):
			for i in range(CHOICES.size()):
				items.append(["card%d_%d" % [side, i], pick_cell(side, i), ""])
		var back: String = words("<  返回", "<  Back")
		items.append(["unpick", Rect2(52.0, 42.0, text_w(back, 16) + 24.0, 36.0), back])
		return items
	var cx: float = BASE.x * .5
	if paused:
		return [["resume", Rect2(cx - 200.0, 452.0, 180.0, 44.0), words("继续  回车", "Resume  Enter")], ["quit", Rect2(cx + 20.0, 452.0, 200.0, 44.0), words("退出对战  Esc", "Leave  Esc")]]
	if state == "over":
		return [["again", Rect2(cx - 200.0, 512.0, 180.0, 44.0), words("再来一局  回车", "Again  Enter")], ["back", Rect2(cx + 20.0, 512.0, 180.0, 44.0), words("返回  Esc", "Back  Esc")]]
	return []

func run_camera(delta: float) -> void:
	# The camera: it kicks in on heavy hits, closes in slowly while a core is nearly gone, and pushes in
	# on the beaten core through the killing blow. The HUD stays put under it.
	var low: int = -1
	if state == "live" and players.size() == 2:
		for p in players:
			if float(p.hp) < CORE_HP * .2:
				low = int(p.side)
	var goal: float = 0.0
	if slow_t > 0.0 and round_winner >= 0:
		goal = .16
		cam_target = Vector2(CORE_X[1 - round_winner], CORE_Y - 40.0)
	elif low >= 0:
		goal = .04
		cam_target = Vector2(CORE_X[low], CORE_Y - 60.0)
	cam_v += ((goal - cam_z) * 90.0 - cam_v * 14.0) * delta
	cam_z = clampf(cam_z + cam_v * delta, -.04, .3)
	cam_f = cam_f.lerp(cam_target, minf(1.0, delta * 6.0))
	var s: float = k()
	stage.scale = Vector2.ONE * s * (1.0 + cam_z)
	stage.position = base_pos + parallax - cam_f * s * cam_z
	var top: Node2D = stage.get_node("Top")
	top.scale = Vector2.ONE / (1.0 + cam_z)
	top.position = cam_f * cam_z / (1.0 + cam_z)
	beat += delta

func hud_xf(p: Vector2) -> Vector2:
	# A point of the HUD, in field units, where the field's push puts it back.
	return p / (1.0 + cam_z) + cam_f * cam_z / (1.0 + cam_z)

func top_point(screen: Vector2) -> Vector2:
	# The mouse in the HUD's own units.
	var local: Vector2 = (screen - stage.position) / maxf(.001, stage.scale.x)
	return (local - cam_f * cam_z / (1.0 + cam_z)) * (1.0 + cam_z)

func run_lobby(delta: float) -> void:
	# The field behind the lobby lives: the wings circle, the half under the mouse lights up, a core's
	# shield answers the mouse coming close, and the rows' underlines slide to their picks.
	var inside: bool = Rect2(Vector2.ZERO, BASE).has_point(mouse)
	for p in players:
		run_wing(p, delta)
		var side: int = p.side
		var want: float = 1.0 if inside and (mouse.x < BASE.x * .5) == (side == 0) else 0.0
		focus[side] = move_toward(focus[side], want, delta * 3.0)
		for h in p.hits:
			h.age = float(h.age) + delta
		(p.hits as Array).assign((p.hits as Array).filter(func(h): return float(h.age) < .45))
	ripple_t -= delta
	if ripple_t <= 0.0:
		for p in players:
			var core := Vector2(CORE_X[p.side], CORE_Y)
			var d: float = mouse.distance_to(core)
			if d < 170.0:
				(p.hits as Array).append({"ang": (mouse - core).angle(), "age": 0.0, "k": clampf(1.2 - d / 170.0, .25, .8), "edge": true})
				ripple_t = .12
	for item in lobby_items():
		var id: String = item[0]
		if not id.begins_with("opt"):
			continue
		var row: int = int(id.substr(3, 1))
		if int(id.substr(5)) != (opponent if row == 0 else length_pick):
			continue
		var rect: Rect2 = item[1]
		if slide_w[row] <= 0.0:
			slide[row] = rect.position.x + 15.0
			slide_w[row] = rect.size.x - 30.0
		slide[row] = lerpf(slide[row], rect.position.x + 15.0, minf(1.0, delta * 14.0))
		slide_w[row] = lerpf(slide_w[row], rect.size.x - 30.0, minf(1.0, delta * 14.0))
	if hover.begins_with("opt"):
		lobby_row = int(hover.substr(3, 1))
	elif hover == "start":
		lobby_row = 2
	start_lit = move_toward(start_lit, 1.0 if hover == "start" or lobby_row == 2 else 0.0, delta * 6.0)

func draw_button(ci: CanvasItem, item: Array, appear: float = 1.0) -> void:
	# A text button on the duel's screens: no frame, it rises into place, lights and underlines under
	# the mouse.
	var rect: Rect2 = item[1]
	var on: bool = hover == str(item[0])
	var mid: float = rect.get_center().x
	var e: float = smoothstep(0.0, 1.0, appear)
	var dy: float = 14.0 * (1.0 - e)
	text(ci, Vector2(mid, rect.position.y + 29.0 + dy), str(item[2]), 18, Color(AMBER.lerp(Color.WHITE, .3), e) if on else Color(AMBER, .7 * e))
	var half: float = ((rect.size.x * .5 - 18.0) if on else 14.0) * e
	ci.draw_line(Vector2(mid - half, rect.end.y - 4.0 + dy), Vector2(mid + half, rect.end.y - 4.0 + dy), Color(AMBER, (.9 if on else .35) * e), 1.5)
	if on:
		ci.draw_texture_rect(soft, Rect2(Vector2(mid - rect.size.x * .5, rect.position.y + 6.0 + dy), Vector2(rect.size.x, rect.size.y - 6.0)), false, Color(AMBER, .1))

func draw_stamp(ci: CanvasItem, side: int, said: String, px: int, at_t: float) -> void:
	# A red stamp slammed down over the beaten core: huge as it falls, then sitting crooked on it.
	if show_t < at_t:
		return
	var k: float = clampf((show_t - at_t) / .16, 0.0, 1.0)
	var size: float = 2.4 - 1.4 * ease_out(k)
	var at := Vector2(CORE_X[side], 500.0)
	ci.draw_set_transform(at, -.16, Vector2.ONE * size)
	var w: float = text_w(said, px) + 40.0
	var h: float = px * 1.25
	var red := Color(1, .25, .2, .92 * k)
	ci.draw_rect(Rect2(Vector2(-w * .5, -h * .5), Vector2(w, h)), red, false, 5.0)
	ci.draw_rect(Rect2(Vector2(-w * .5 + 8.0, -h * .5 + 8.0), Vector2(w - 16.0, h - 16.0)), Color(red, .6 * k), false, 2.0)
	text(ci, Vector2(0.0, px * .36), said, px, red)
	ci.draw_set_transform(Vector2.ZERO)

func text_at_scale(ci: CanvasItem, centre: Vector2, s: String, px: int, col: Color, k: float) -> void:
	# Words drawn grown about their middle: for the calls that punch in and settle.
	ci.draw_set_transform(centre, 0.0, Vector2.ONE * k)
	text(ci, Vector2(0.0, px * .36), s, px, col)
	ci.draw_set_transform(Vector2.ZERO)

func ease_out(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - c) * (1.0 - c) * (1.0 - c)

func code_of(p: Dictionary, which: int) -> Array:
	# 0, 1: the two cards (scrambled while jammed); 2: the intercept slot.
	if which == 2:
		return SUPPORTS[slot_of(p)].code
	if str(p.cards[which]) == "":
		return []
	return p.jammed[which] if not (p.jammed[which] as Array).is_empty() else SUPPORTS[p.cards[which]].code

func slot_of(p: Dictionary) -> String:
	# The intercept slot shows what is wanted now: flak while their air wing is on its way over.
	return "flak" if inbound(players[1 - int(p.side)]) else "intercept"

func inbound(owner: Dictionary) -> bool:
	# Its air wing on the attack run and not yet past the core it is going for.
	var w: Dictionary = owner.wing
	if str(w.phase) != "run" or bool(w.down):
		return false
	var dir: float = 1.0 if int(owner.side) == 0 else -1.0
	return (target_x(1 - int(owner.side)) + dir * 60.0 - float(w.pos.x)) * dir > 0.0

func slot_ready(p: Dictionary) -> bool:
	return float(p.guard_cd[slot_of(p)]) <= 0.0

func can_key(p: Dictionary) -> bool:
	return state == "live" and not paused and float(p.lock) <= 0.0 and float(p.wrong_t) <= 0.0

func key(side: int, way: int) -> void:
	var p: Dictionary = players[side]
	if not can_key(p):
		return
	var typed: Array = (p.typed as Array).duplicate()
	typed.append(way)
	var done_which: int = -1
	var any: bool = false
	for which in range(3):
		if which == 2 and not slot_ready(p):
			continue
		if cooling(p, which) > 0.0:
			continue
		var c: Array = code_of(p, which)
		if c.size() < typed.size() or c.slice(0, typed.size()) != typed:
			continue
		any = true
		if c.size() == typed.size():
			done_which = which
	if not any:
		wrong(p)
		return
	p.typed = typed
	p.press = 1.0
	sound("code_key", -7.0, side, 1.0 + .06 * typed.size())
	p.rig.key_v = 340.0
	rig_press(p, way, done_which >= 0)
	if done_which >= 0:
		p.typed = []
		if done_which == 2:
			guard(p)
		else:
			call_card(p, done_which)

func wrong(p: Dictionary) -> void:
	p.typed = []
	p.shake = 1.0
	rig_wrong(p)
	p.wrong_t = WRONG_WAIT
	p.streak = 0
	if int(p.tier) > 0:
		p.tier = int(p.tier) - 1
	sound("card_miss", -4.0, p.side)
	if not p.bot.is_empty():
		p.bot.plan = []

func call_card(p: Dictionary, which: int) -> void:
	var id: String = p.cards[which]
	var spec: Dictionary = SUPPORTS[id]
	p.cards[which] = ""
	p.jammed[which] = []
	p.deal_t[which] = DEAL_WAIT
	p.streak = int(p.streak) + 1
	if int(p.streak) >= TIER_STEP and int(p.tier) < max_tier(p):
		p.tier = int(p.tier) + 1
		p.streak = 0
		sound("overload_up_%d" % mini(3, int(p.tier)), -4.0, p.side)
	if spec.has("cd"):
		p.cd[id] = float(spec.cd)
	stats.fired[p.side] += 1
	sound("card_pick", -3.0, p.side)
	# The call goes up: a pulse out of the caster's core, a column of light to the sky, a kick.
	p.cast = 1.0
	p.squash_v = float(p.squash_v) + 3.0
	shake = maxf(shake, .14)
	launch(p, id)

func power(p: Dictionary) -> float:
	return TIER_DAMAGE[int(p.tier)]

func max_tier(p: Dictionary) -> int:
	return 4 if bool(p.behind) else 3

func note(side: int, said: String, col: Color) -> void:
	notes.append({"side": side, "text": said, "age": 0.0, "life": 1.8, "col": col})

func check_behind(p: Dictionary) -> void:
	# Far down on the core: the overload may climb one tier higher, and one intercept comes free and
	# at once. Once a round; the higher ceiling lasts while they stay well behind.
	var foe: Dictionary = players[1 - int(p.side)]
	var gap: float = float(foe.hp) - float(p.hp)
	if not bool(p.behind_used) and gap >= BEHIND:
		p.behind = true
		p.behind_used = true
		p.free_guard = true
		p.guard_cd = {"intercept": 0.0, "flak": 0.0}
		note(int(p.side), words("落后补给 · 过载上限 +1 · 一次免冷却拦截", "Comeback · overload cap +1 · a free intercept"), tone(int(p.side)))
		sound("upgrade_core", -6.0, int(p.side))
	elif bool(p.behind) and gap < BEHIND * .5:
		p.behind = false
		p.tier = mini(int(p.tier), 3)

func reward_guard(p: Dictionary) -> void:
	# A clean stop pays: their overload drops a tier, and every card of ours cools three seconds sooner.
	var foe: Dictionary = players[1 - int(p.side)]
	if int(foe.tier) > 0:
		foe.tier = int(foe.tier) - 1
		foe.streak = 0
	for id in (p.cd as Dictionary).keys():
		p.cd[id] = maxf(0.0, float(p.cd[id]) - 3.0)
	note(int(p.side), words("拦截成功 · 对方过载 -1 · 冷却 -3 秒", "Stopped · their overload -1 · cooldowns -3 s"), tone(int(p.side)))

# --- dealing ---

func eligible(p: Dictionary, id: String) -> bool:
	if float(p.cd.get(id, 0.0)) > 0.0:
		return false
	if str(SUPPORTS[id].kind) == "wing":
		# The air wing away rearming (or shot down): only the other supports are dealt.
		return eligible_wing(p)
	return true

func eligible_wing(p: Dictionary) -> bool:
	return int(p.sorties) > 0 and float(p.rearm) <= 0.0 and not bool(p.wing.down)

func cooling(p: Dictionary, which: int) -> float:
	return float(p.cd.get(str(p.cards[which]), 0.0)) if which < 2 and str(p.cards[which]) != "" else 0.0

func run_deal(p: Dictionary, delta: float) -> void:
	for which in range(2):
		var id: String = p.cards[which]
		if id != "" and not eligible(p, id) and float(p.cd.get(id, 0.0)) <= 0.0:
			# A wing card in hand when the wing goes home: it leaves, and so does any keying toward it.
			p.cards[which] = ""
			p.jammed[which] = []
			p.deal_t[which] = DEAL_WAIT
			if not (p.typed as Array).is_empty():
				p.typed = []
		if str(p.cards[which]) != "":
			continue
		p.deal_t[which] = float(p.deal_t[which]) - delta
		if float(p.deal_t[which]) > 0.0:
			continue
		var pool: Array[String] = []
		for option in p.loadout:
			if option != str(p.cards[1 - which]) and eligible(p, option):
				pool.append(option)
		if pool.is_empty():
			# Nothing ready: the one that cools soonest comes up with its countdown, so a hand is never empty.
			var soonest: String = ""
			for option in p.loadout:
				if option == str(p.cards[1 - which]) or (str(SUPPORTS[option].kind) == "wing" and not eligible_wing(p)):
					continue
				if soonest == "" or float(p.cd.get(option, 0.0)) < float(p.cd.get(soonest, 0.0)):
					soonest = option
			if soonest == "":
				continue
			pool.append(soonest)
		p.cards[which] = pool[rng.randi() % pool.size()]
		# Keying already under way keeps only if it still fits a string up.
		if not (p.typed as Array).is_empty():
			var fits: bool = false
			for w in range(3):
				var c: Array = code_of(p, w)
				if c.size() >= (p.typed as Array).size() and c.slice(0, (p.typed as Array).size()) == p.typed:
					fits = true
			if not fits:
				p.typed = []

# --- the supports ---

func target_x(side: int) -> float:
	return CORE_X[side]

func front_x(side: int) -> float:
	# Each side's front: towards the middle of the field.
	return CORE_X[side] + (180.0 if side == 0 else -180.0)

func launch(p: Dictionary, id: String) -> void:
	var side: int = p.side
	var foe: int = 1 - side
	var m: float = power(p)
	# Their signal blacked out: this orbital strike goes with no warning to see, and drifts off its mark.
	var hidden: bool = bool(p.blinded) and str(SUPPORTS[id].kind) == "orbital"
	if str(SUPPORTS[id].kind) == "orbital":
		station_flash[side] = 1.0
	var before: int = threats.size()
	if hidden:
		p.blinded = false
	match id:
		"strafe", "carpet", "heavy", "cluster", "rockets", "napalm":
			p.sorties = int(p.sorties) - 1
			var w: Dictionary = p.wing
			(w.queue as Array).append({"id": id, "power": m})
			if str(w.phase) == "circle":
				begin_run(p)
			sound("ending_whoosh", -6.0, side)
		"precision":
			add_threat({"kind": "shell", "owner": side, "side": foe, "at": Vector2(target_x(foe) + rng.randf_range(-12, 12), CORE_Y), "warn": 2.0, "fall": .1, "dmg": 380.0 * m, "r": 90.0})
			sound("orbit_launch", -4.0, side)
		"gatling":
			add_threat({"kind": "barrage", "owner": side, "side": foe, "at": Vector2(target_x(foe), GROUND), "warn": 1.1, "shots": 48, "every": .034, "dmg": 3.5 * m, "r": 150.0})
			sound("orbit_launch", -4.0, side)
		"walking":
			add_threat({"kind": "walk", "owner": side, "side": foe, "at": Vector2(front_x(foe), GROUND), "warn": 1.2, "shots": 8, "every": .26, "dmg": 16.0 * m, "r": 70.0})
			sound("orbit_launch", -4.0, side)
		"emp":
			add_threat({"kind": "emp", "owner": side, "side": foe, "at": Vector2(target_x(foe), CORE_Y), "warn": 1.2, "fall": .25, "dmg": 0.0, "r": 160.0})
			sound("phantom_zap", -4.0, side)
		"turret", "mortar", "arc":
			deploy(side, id, m)
		"laser":
			add_threat({"kind": "laser", "owner": side, "side": foe, "warn": 1.0, "burn": 3.5, "x": front_x(foe), "at": Vector2(front_x(foe), CORE_Y), "dmg": 115.0 * 3.5 * m, "dps": 115.0 * m, "r": 60.0, "shift": 0.0})
			sound("duel_lock_on", 0.0, side)
		"railgun":
			add_threat({"kind": "shell", "owner": side, "side": foe, "at": Vector2(target_x(foe) + rng.randf_range(-10, 10), CORE_Y), "warn": 3.5, "fall": .12, "dmg": 600.0 * m, "r": 140.0, "rail": true})
			sound("duel_rail_charge", 0.0, side)
		"blackout":
			var q: Dictionary = players[foe]
			q.blinded = true
			q.static_t = 1.2
			sound("phantom_zap", -2.0, foe, .8)
		"drones":
			var group: int = next_id()
			var ahead: float = 1.0 if side == 0 else -1.0
			for i in range(4):
				# Thrown up out of the hive, then they bank over and come in on their own lines.
				add_threat({"kind": "drone", "owner": side, "side": foe, "group": group, "pos": Vector2(CORE_X[side] + rng.randf_range(-24, 24), CORE_Y - 46.0), "vel": Vector2(ahead * rng.randf_range(60, 160), -rng.randf_range(420, 520)), "delay": .2 * i, "at": Vector2(target_x(foe) + rng.randf_range(-34, 34), CORE_Y - rng.randf_range(0, 28)), "dmg": 22.0 * m, "r": 40.0, "trail": [], "blink": rng.randf() * TAU})
			sound("hive_launch", -3.0, side)
		"jam":
			var q: Dictionary = players[foe]
			for which in range(2):
				if str(q.cards[which]) != "":
					q.jammed[which] = scramble(SUPPORTS[q.cards[which]].code.size())
			q.typed = []
			q.shake = .6
			if not q.bot.is_empty():
				q.bot.plan = []
			sound("seal_tear", -4.0, foe)
	if hidden:
		var drift: float = rng.randf_range(90.0, 140.0) * (1.0 if rng.randf() < .5 else -1.0)
		for i in range(before, threats.size()):
			var t: Dictionary = threats[i]
			t.hidden = true
			t.shift = drift
			if t.has("at"):
				t.at = Vector2(t.at) + Vector2(drift, 0.0)

func deploy(side: int, id: String, m: float) -> void:
	# Set down on their own half: the gun at the front, the arc tower close in, the mortar forward.
	var type: String = {"turret": "gun", "mortar": "mortar", "arc": "arc"}[id]
	var dir: float = 1.0 if side == 0 else -1.0
	var x: float = {"gun": front_x(side), "mortar": CORE_X[side] + dir * 310.0, "arc": CORE_X[side] + dir * 112.0}[type]
	for t in turrets:
		if int(t.side) == side and str(t.get("type", "gun")) == type:
			t.life = 0.0
	var life: float = {"gun": TURRET_LIFE, "mortar": 16.0, "arc": 14.0}[type]
	turrets.append({"side": side, "type": type, "pos": Vector2(x, GROUND - 14.0), "hp": TURRET_HP, "life": life, "full": life, "fire": {"gun": .25, "mortar": .8, "arc": .2}[type], "aim": PI if side == 1 else 0.0, "rise": 0.0, "power": m, "recoil": 0.0, "flash": 0.0, "barrel": 0, "shots": 0, "drop": DROP_TIME, "beat": 0})
	sound("ending_whoosh", -6.0, side, 1.3)

func rocket_mark(foe: int, n: int) -> Vector2:
	# Rockets hunt what they have set down, one after another; with nothing set down, the core.
	var marks: Array = turrets.filter(func(tu): return int(tu.side) == foe and float(tu.life) > 0.0 and int(tu.hp) > 0)
	if not marks.is_empty():
		var tu: Dictionary = marks[n % marks.size()]
		return Vector2(float(tu.pos.x), GROUND - 22.0)
	return Vector2(CORE_X[foe] + rng.randf_range(-40, 40), CORE_Y + rng.randf_range(-20, 20))

func scramble(n: int) -> Array:
	# A jammed string: as long as the real one, never starting with the intercepts' down key.
	var out: Array = [[UP, LEFT, RIGHT][rng.randi() % 3]]
	for i in range(n - 1):
		out.append(rng.randi() % 4)
	return out

func next_id() -> int:
	serial += 1
	return serial

func add_threat(t: Dictionary) -> void:
	t["id"] = next_id()
	t["age"] = 0.0
	t["done"] = false
	threats.append(t)

func guard(p: Dictionary) -> void:
	var side: int = p.side
	var which: String = slot_of(p)
	p.guard_cd[which] = INTERCEPT_CD if which == "intercept" else FLAK_CD
	if bool(p.free_guard):
		p.guard_cd[which] = 0.0
		p.free_guard = false
	var home := Vector2(CORE_X[side], CORE_Y - 30.0)
	if which == "flak":
		var foe: Dictionary = players[1 - side]
		var w: Dictionary = foe.wing
		if inbound(foe):
			down_wing(foe)
			tracers.append({"from": home, "to": w.pos, "age": 0.0, "life": .35, "side": side, "wide": 3.0})
			stats.downed[side] += 1
			sound("shield_break", -2.0, side)
			reward_guard(p)
		else:
			fizzle(p)
		return
	var best: Dictionary = {}
	var best_score: float = -INF
	for t in threats:
		if bool(t.done) or int(t.side) != side or str(t.kind) == "fire":
			continue
		var score: float = float(t.dmg) + (60.0 if str(t.kind) == "emp" else 0.0)
		if score > best_score:
			best_score = score
			best = t
	if best.is_empty():
		fizzle(p)
		return
	var at: Vector2 = threat_pos(best)
	tracers.append({"from": home, "to": at, "age": 0.0, "life": .3, "side": side, "wide": 2.2})
	boom(at, 46.0, .45, side)
	stats.intercepted[side] += 1
	sound("deflect", -2.0, side)
	reward_guard(p)
	if str(best.kind) == "drone":
		# The interceptor's burst takes the whole flight it was fired at.
		for t in threats:
			if str(t.kind) == "drone" and int(t.get("group", -1)) == int(best.group) and not bool(t.done):
				t.done = true
				boom(threat_pos(t), 26.0, .35, side)
	else:
		best.done = true

func fizzle(p: Dictionary) -> void:
	# Keyed with nothing to stop: it goes up anyway, and the slot cools for nothing.
	p.fizzle = 1.0
	tracers.append({"from": Vector2(CORE_X[p.side], CORE_Y - 30.0), "to": Vector2(CORE_X[p.side] + (120.0 if p.side == 0 else -120.0), 120.0), "age": 0.0, "life": .4, "side": p.side, "wide": 1.4})
	sound("card_miss", -8.0, p.side, .8)

func down_wing(owner: Dictionary) -> void:
	# Hit by flak: it breaks up and falls, its bombs with it; the rearm starts at once.
	var w: Dictionary = owner.wing
	w.down = true
	w.queue = []
	w.payload = {}
	owner.sorties = 0
	owner.rearm = WING_REARM
	explode(Vector2(w.pos), 46.0, 1 - int(owner.side), false)
	w.phase = "down"
	w.t = 0.0

func threat_pos(t: Dictionary) -> Vector2:
	match str(t.kind):
		"shell", "emp":
			var fall: float = clampf((float(t.age) - float(t.warn)) / float(t.fall), 0.0, 1.0)
			return Vector2(t.at.x, lerpf(-40.0, float(t.at.y), fall * fall)) if float(t.age) > float(t.warn) else Vector2(t.at.x, 40.0)
		"bomb", "drone", "rocket", "lob":
			return Vector2(t.pos)
		_:
			return Vector2(t.at.x, 60.0)

# --- wear and ruin ---

func ring_turn(p: Dictionary, j: int) -> float:
	return clock * (.35 if j % 2 == 0 else -.28) * (1.0 + float(p.tier) * .3)

func edge_gone(p: Dictionary, ring: int, edge: int) -> bool:
	var at: int = SHED_ORDER.find(Vector2i(ring, posmod(edge - 2 * int(p.side), 6)))
	return at >= 0 and at < int(p.shed)

func wear(p: Dictionary) -> void:
	# The core coming apart as it is worn down: its rings shed their edges one by one, each thrown off with
	# sparks; at half and at a quarter armour plates break off its middle and show the works inside.
	var life: float = float(p.hp) / CORE_HP
	var want: int = clampi(int(ceil((.92 - life) / .8 * SHED_ORDER.size())), 0, SHED_ORDER.size())
	var c := Vector2(CORE_X[p.side], CORE_Y)
	var heard: bool = false
	while int(p.shed) < want:
		var o: Vector2i = SHED_ORDER[int(p.shed)]
		p.shed = int(p.shed) + 1
		var e: int = (o.y + 2 * int(p.side)) % 6
		var pts: PackedVector2Array = hexagon(c, 30.0 + o.x * 18.0, ring_turn(p, o.x))
		var a: Vector2 = pts[e]
		var b: Vector2 = pts[(e + 1) % 6]
		var mid: Vector2 = (a + b) * .5
		var out: Vector2 = (mid - c).normalized()
		for piece in range(2):
			# The edge snaps in two as it goes.
			var at: Vector2 = a.lerp(b, .27 + .46 * piece)
			debris.append({"pos": at, "vel": out.rotated(rng.randf_range(-.4, .4)) * rng.randf_range(140, 300) + Vector2(0, -rng.randf_range(140, 280)), "age": 0.0, "life": 4.0, "side": int(p.side), "plate": true, "rot": (b - a).angle(), "spin": rng.randf_range(-10, 10), "len": a.distance_to(b) * .4, "wide": 2.4})
		for i in range(7):
			sparks.append({"pos": mid, "vel": out.rotated(rng.randf_range(-.8, .8)) * rng.randf_range(200, 480), "age": 0.0, "life": rng.randf_range(.2, .45), "side": int(p.side)})
		if not heard:
			heard = true
			sound("duel_crack", -10.0, int(p.side), rng.randf_range(1.25, 1.5))
	var stage: int = 2 if life < .25 else (1 if life < .5 else 0)
	while int(p.stage) < stage:
		p.stage = int(p.stage) + 1
		var plates: PackedVector2Array = hexagon(c, 22.0, 0.0)
		for k in PLATES_OFF[int(p.stage) - 1]:
			var a: Vector2 = plates[k]
			var b: Vector2 = plates[(k + 1) % 6]
			var mid: Vector2 = (a + b + c) / 3.0
			var out: Vector2 = (mid - c).normalized()
			debris.append({"pos": mid, "vel": out * rng.randf_range(220, 380) + Vector2(0, -rng.randf_range(260, 420)), "age": 0.0, "life": 4.0, "side": int(p.side), "plate": true, "rot": (b - a).angle(), "spin": rng.randf_range(-12, 12), "len": 20.0, "wide": 5.0})
		for i in range(26):
			sparks.append({"pos": c, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(220, 620), "age": 0.0, "life": rng.randf_range(.25, .6), "side": int(p.side)})
		for i in range(4):
			smokes.append({"pos": c + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 6)), "vel": Vector2(rng.randf_range(-40, 40), -rng.randf_range(50, 110)), "age": 0.0, "life": rng.randf_range(1.2, 2.0), "r": rng.randf_range(12, 20), "dark": true})
		lights.append({"pos": c, "r": 220.0, "col": tone(int(p.side)).lerp(Color.WHITE, .3), "age": 0.0, "life": .5})
		shake = maxf(shake, .35)
		sound("shield_break", -5.0, int(p.side), .8 if int(p.stage) == 1 else .65)

func leak(p: Dictionary, dt: float) -> void:
	# A core past half sparks and smokes from where it has broken open; past a quarter it burns and arcs.
	var life: float = float(p.hp) / CORE_HP
	if life >= .5 or state in ["lobby", "pick", "codex"]:
		return
	var c := Vector2(CORE_X[p.side], CORE_Y)
	var worse: float = 1.0 - life / .5
	if rng.randf() < dt * (2.5 + 7.0 * worse):
		var at: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 62)
		for i in range(rng.randi_range(2, 5)):
			sparks.append({"pos": at, "vel": Vector2(rng.randf_range(-130, 130), -rng.randf_range(40, 220)), "age": 0.0, "life": rng.randf_range(.25, .6), "side": int(p.side)})
	if rng.randf() < dt * (1.5 + 3.5 * worse):
		smokes.append({"pos": c + Vector2(rng.randf_range(-16, 16), -16.0), "vel": Vector2(rng.randf_range(-10, 10), -rng.randf_range(40, 85)), "age": 0.0, "life": rng.randf_range(1.4, 2.6), "r": rng.randf_range(8, 15), "dark": true})
	if life < .25 and rng.randf() < dt * 5.0:
		arcs.append({"from": c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(18, 34), "to": c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(44, 74), "age": 0.0, "life": .09, "seed": rng.randi(), "side": int(p.side)})

func add_ruin(m: Dictionary) -> void:
	m.round = round_no
	m.age = 0.0
	m.going = false
	m.fade = 1.0
	if not m.has("burn"):
		m.burn = 0.0
	if not m.has("heat"):
		m.heat = 0.0
	ruin.append(m)
	var live: Array = ruin.filter(func(x): return not bool(x.going))
	if live.size() > RUIN_CAP:
		# Too much on the field: the oldest goes, a pock mark before anything bigger.
		var pocks: Array = live.filter(func(x): return str(x.kind) == "pock")
		var old: Dictionary = pocks[0] if pocks.size() > 20 else live[0]
		old.going = true

func add_crater(x: float, r: float) -> void:
	# A blast in the ground leaves a crater; another on top of it widens it.
	for m in ruin:
		if str(m.kind) == "crater" and not bool(m.going) and absf(float(m.x) - x) < maxf(float(m.r), r) * .45:
			m.r = minf(maxf(float(m.r), r) + r * .1, 130.0)
			m.heat = 1.0
			m.round = round_no
			return
	add_ruin({"kind": "crater", "x": x, "r": r, "heat": 1.0, "seed": rng.randf()})

func add_pock(x: float) -> void:
	for m in ruin:
		if str(m.kind) in ["pock", "crater"] and not bool(m.going) and absf(float(m.x) - x) < (8.0 if str(m.kind) == "pock" else float(m.r) * .8):
			return
	add_ruin({"kind": "pock", "x": x, "r": rng.randf_range(4.0, 7.0), "seed": rng.randf()})

func add_glass(x: float) -> void:
	# The laser's track, cooled to a glassy streak in the ground.
	for m in ruin:
		if str(m.kind) == "glass" and absf(float(m.x) - x) < 7.0:
			m.round = round_no
			return
	add_ruin({"kind": "glass", "x": x})

func run_ruin(dt: float) -> void:
	for m in ruin:
		m.age = float(m.age) + dt
		m.heat = maxf(0.0, float(m.heat) - dt * .3)
		if bool(m.going):
			m.fade = float(m.fade) - dt * .8
		if float(m.burn) > 0.0:
			m.burn = maxf(0.0, float(m.burn) - dt)
			# A wreck burning: black smoke pouring off it.
			if rng.randf() < dt * 5.0:
				smokes.append({"pos": Vector2(float(m.x) + rng.randf_range(-18, 18), GROUND - 16.0), "vel": Vector2(rng.randf_range(-12, 12), -rng.randf_range(50, 100)), "age": 0.0, "life": rng.randf_range(1.6, 2.6), "r": rng.randf_range(12, 20), "dark": true})
		elif str(m.kind) in ["wing", "husk"] and rng.randf() < dt * .5:
			# Burnt out, it still smoulders.
			smokes.append({"pos": Vector2(float(m.x) + rng.randf_range(-12, 12), GROUND - 10.0), "vel": Vector2(rng.randf_range(-6, 6), -rng.randf_range(20, 40)), "age": 0.0, "life": rng.randf_range(1.6, 2.4), "r": rng.randf_range(6, 10), "dark": false})
	ruin.assign(ruin.filter(func(m): return not bool(m.going) or float(m.fade) > 0.0))

func ruin_dim(m: Dictionary) -> float:
	# This round's damage at full strength; earlier rounds' gone dark under it.
	var ago: int = round_no - int(m.round)
	var k: float = 1.0 if ago <= 0 else maxf(.5, .78 - .1 * float(ago - 1))
	return k * clampf(float(m.fade), 0.0, 1.0)

func draw_ruin(ci: CanvasItem, jolt: Vector2) -> void:
	# Ground first (craters, pocks, the laser's glass), then what lies on it (scrap, wrecks).
	for m in ruin:
		var k: float = ruin_dim(m)
		var x: float = m.x
		match str(m.kind):
			"crater":
				var r: float = m.r
				var depth: float = r * .3
				# Soot blown out round it, the bowl dug into the ground, and the dirt thrown up at its lips.
				ci.draw_set_transform(jolt + Vector2(x, GROUND), 0.0, Vector2(1.0, .07))
				ci.draw_circle(Vector2.ZERO, r * 1.7, Color(0, 0, 0, .45 * k))
				ci.draw_set_transform(jolt)
				var bowl := PackedVector2Array()
				for i in range(13):
					var u: float = i / 12.0 * 2.0 - 1.0
					bowl.append(Vector2(x + u * r, GROUND + depth * (1.0 - u * u) * (1.0 + .12 * sin(float(m.seed) * 20.0 + i))))
				var fill := bowl.duplicate()
				fill.reverse()
				ci.draw_colored_polygon(fill, Color(0, 0, 0, .9 * k))
				ci.draw_polyline(bowl, Color(.45, .42, .38, .6 * k), 1.4, true)
				for way in [-1.0, 1.0]:
					var lip: float = x + way * r
					ci.draw_colored_polygon(PackedVector2Array([Vector2(lip - way * r * .12, GROUND + 1.0), Vector2(lip + way * r * .05, GROUND - r * .1 - 2.0), Vector2(lip + way * r * .38, GROUND + 1.0)]), Color(.13, .125, .12, k))
					ci.draw_line(Vector2(lip - way * r * .12, GROUND), Vector2(lip + way * r * .05, GROUND - r * .1 - 2.0), Color(1, 1, 1, .22 * k), 1.0, true)
				if float(m.heat) > 0.0:
					var h: float = float(m.heat) * float(m.heat)
					var hot := PackedVector2Array()
					for i in range(3, 10):
						hot.append(bowl[i] + Vector2(0, -1.5))
					ci.draw_polyline(hot, Color(1, .5, .18, .8 * h), 2.0, true)
			"pock":
				ci.draw_set_transform(jolt + Vector2(x, GROUND + 1.0), 0.0, Vector2(1.0, .4))
				ci.draw_circle(Vector2.ZERO, float(m.r), Color(0, 0, 0, .75 * k))
				ci.draw_set_transform(jolt)
			"glass":
				ci.draw_line(Vector2(x - 4.5, GROUND + 1.0), Vector2(x + 4.5, GROUND + 1.0), Color(.16, .18, .22, .95 * k), 4.0)
				ci.draw_line(Vector2(x - 4.5, GROUND - .5), Vector2(x + 4.5, GROUND - .5), Color(.7, .85, 1.0, .18 * k), 1.0)
	for m in ruin:
		var k: float = ruin_dim(m)
		var x: float = m.x
		var dark: Color = tone(int(m.get("side", 0))).darkened(.55)
		match str(m.kind):
			"scrap":
				var f := Vector2.from_angle(float(m.rot)) * float(m.len) * .5
				var at := Vector2(x, GROUND - float(m.wide) * .5)
				ci.draw_line(at - f, at + f, Color(dark, .8 * k), float(m.wide))
				ci.draw_line(at - f + Vector2(0, -float(m.wide) * .5), at + f + Vector2(0, -float(m.wide) * .5), Color(1, 1, 1, .1 * k), 1.0)
			"wing":
				# A downed airframe, nose dug into its crater, its tail fin torn off and lying beside it.
				var face: float = m.face
				ci.draw_set_transform(jolt + Vector2(x, GROUND - 5.0), float(m.ang) * face, Vector2(face, 1.0) * WING_SCALE)
				var hull := PackedVector2Array(HULL)
				ci.draw_colored_polygon(hull, Color(.045, .045, .05, k))
				hull.append(hull[0])
				ci.draw_polyline(hull, Color(dark, .9 * k), 1.3, true)
				ci.draw_line(Vector2(-6, -4.2), Vector2(-2, 7.2), Color(0, 0, 0, k), 1.6)
				ci.draw_line(Vector2(-17, 6.4), Vector2(-21, 9.5), Color(dark, .7 * k), 1.0)
				ci.draw_line(Vector2(-25, 3.2), Vector2(-30, 5.0), Color(dark, .7 * k), 1.0)
				ci.draw_set_transform(jolt + Vector2(x - face * 46.0, GROUND - 1.0), (PI - .3) * face, Vector2(face, 1.0) * WING_SCALE * .9)
				var fin := PackedVector2Array(FIN)
				ci.draw_colored_polygon(fin, Color(.05, .05, .055, k))
				fin.append(fin[0])
				ci.draw_polyline(fin, Color(dark, .8 * k), 1.2, true)
				ci.draw_set_transform(jolt)
			"husk":
				# A deployment shot to pieces: its base plate, a stump, the barrel snapped off and lying by it.
				var face: float = m.face
				var base := PackedVector2Array([Vector2(x - 22, GROUND), Vector2(x + 22, GROUND), Vector2(x + 16, GROUND - 9), Vector2(x - 16, GROUND - 9)])
				ci.draw_colored_polygon(base, Color(.05, .05, .055, k))
				base.append(base[0])
				ci.draw_polyline(base, Color(dark, .9 * k), 1.3, true)
				var stump := PackedVector2Array([Vector2(x - 6, GROUND - 9), Vector2(x - 6, GROUND - 21), Vector2(x - 2, GROUND - 17), Vector2(x + 1, GROUND - 23), Vector2(x + 6, GROUND - 18), Vector2(x + 6, GROUND - 9)])
				ci.draw_colored_polygon(stump, Color(.05, .05, .055, k))
				ci.draw_polyline(stump, Color(dark, .9 * k), 1.2, true)
				ci.draw_line(Vector2(x + face * 10.0, GROUND - 3.0), Vector2(x + face * 40.0, GROUND - 1.0), Color(.05, .05, .055, k), 5.0)
				ci.draw_line(Vector2(x + face * 10.0, GROUND - 5.5), Vector2(x + face * 40.0, GROUND - 3.5), Color(dark, .8 * k), 1.0)

# --- the frame ---

func _process(delta: float) -> void:
	# The killing blow in slow motion: a fifth of the speed, easing back over its last moments.
	var slow: float = 1.0
	if slow_t > 0.0:
		slow_t = maxf(0.0, slow_t - delta)
		slow = .2 if slow_t > .35 else lerpf(1.0, .2, slow_t / .35)
	var dt: float = delta * time_scale * slow
	clock += dt
	shake = maxf(0.0, shake - dt * 2.5)
	flash = maxf(0.0, flash - dt * 2.2)
	pause_k = move_toward(pause_k, 1.0 if paused else 0.0, delta * 6.0)
	go_t += delta
	if not paused:
		for p in players:
			run_rig(p, dt)
	var drift: Vector2 = (screen_mouse - size * .5) / maxf(1.0, size.x) * -18.0 if state == "lobby" and Rect2(Vector2.ZERO, size).has_point(screen_mouse) else Vector2.ZERO
	parallax = parallax.lerp(drift, minf(1.0, delta * 4.0))
	run_camera(delta)
	mouse = top_point(screen_mouse)
	for i in range(2):
		station_flash[i] = maxf(0.0, station_flash[i] - delta * 2.5)
	hover = ""
	for item in menu_items():
		if Rect2(item[1]).has_point(mouse):
			hover = str(item[0])
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hover != "" else Control.CURSOR_ARROW
	if not paused:
		match state:
			"lobby":
				run_lobby(delta)
			"pick":
				run_lobby(delta)
				run_pick(delta)
			"codex":
				run_codex(dt)
				run_world(dt)
			"count":
				state_t -= dt
				if state_t <= 0.0:
					state = "live"
					go_t = 0.0
					sound("boss_alarm", -6.0, -1)
			"gap":
				state_t -= dt
				run_show(delta)
				run_world(dt)
				if state_t <= 0.0:
					start_round()
			"over":
				state_t += dt
				run_show(delta)
				run_world(dt)
			"live":
				for p in players:
					run_player(p, dt)
				run_world(dt)
	game.audio.menu_music = music_key()
	for side in range(2):
		show_keys(side)
	stage.queue_redraw()
	glow.queue_redraw()
	smoke_layer.queue_redraw()
	fire_layer.queue_redraw()
	stage.get_node("Top").queue_redraw()

func run_player(p: Dictionary, dt: float) -> void:
	p.lock = maxf(0.0, float(p.lock) - dt)
	p.wrong_t = maxf(0.0, float(p.wrong_t) - dt)
	p.shake = maxf(0.0, float(p.shake) - dt * 3.0)
	p.press = maxf(0.0, float(p.press) - dt * 5.0)
	p.fizzle = maxf(0.0, float(p.fizzle) - dt * 2.0)
	for id in (p.cd as Dictionary).keys():
		p.cd[id] = maxf(0.0, float(p.cd[id]) - dt)
	for g in ["intercept", "flak"]:
		p.guard_cd[g] = maxf(0.0, float(p.guard_cd[g]) - dt)
	if float(p.rearm) > 0.0:
		p.rearm = maxf(0.0, float(p.rearm) - dt)
		if float(p.rearm) <= 0.0:
			# Rearmed: the munitions are on and it is lifting off its pad (see run_wing).
			p.sorties = WING_SORTIES
			if str(p.wing.phase) == "gone":
				p.wing.down = true
				p.wing.t = 99.0
	run_deal(p, dt)
	if not p.bot.is_empty():
		run_bot(p, dt)

func run_world(dt: float) -> void:
	for p in players:
		p.hit_flash = maxf(0.0, float(p.hit_flash) - dt * 3.0)
		p.white = maxf(0.0, float(p.white) - dt * 5.0)
		p.white_t = maxf(0.0, float(p.white_t) - dt)
		p.cast = maxf(0.0, float(p.cast) - dt * 2.4)
		p.squash_v = float(p.squash_v) + (-float(p.squash) * 700.0 - float(p.squash_v) * 16.0) * dt
		p.squash = clampf(float(p.squash) + float(p.squash_v) * dt, -.25, .25)
		p.flinch = maxf(0.0, float(p.flinch) - dt * 6.0)
		for h in p.hits:
			h.age = float(h.age) + dt
		(p.hits as Array).assign((p.hits as Array).filter(func(h): return float(h.age) < .45))
		p.shown_hp = move_toward(float(p.shown_hp), float(p.hp), dt * 260.0)
		wear(p)
		leak(p, dt)
		run_wing(p, dt)
	for t in threats:
		if bool(t.done):
			continue
		t.age = float(t.age) + dt
		run_threat(t)
	threats.assign(threats.filter(func(t): return not bool(t.done)))
	for t in pending:
		add_threat(t)
	pending.clear()
	for f in fires:
		# Napalm burning: it eats at the core in reach, smokes, and gutters out.
		f.age = float(f.age) + dt
		f.tick = float(f.tick) - dt
		if float(f.tick) <= 0.0:
			f.tick = .25
			if absf(float(f.x) - CORE_X[int(f.side)]) < float(f.r) + 40.0:
				hurt(int(f.side), float(f.dps) * .25, Vector2(float(f.x), CORE_Y + 20.0))
		if rng.randf() < dt * 7.0:
			smokes.append({"pos": Vector2(float(f.x) + rng.randf_range(-1, 1) * float(f.r) * .7, GROUND - 14.0), "vel": Vector2(rng.randf_range(-12, 12), -rng.randf_range(40, 80)), "age": 0.0, "life": rng.randf_range(1.2, 2.0), "r": rng.randf_range(10, 18), "dark": true})
	fires.assign(fires.filter(func(f): return float(f.age) < float(f.life)))
	for n in notes:
		n.age = float(n.age) + dt
	notes.assign(notes.filter(func(n): return float(n.age) < float(n.life)))
	for sc in scars:
		sc.age = float(sc.age) + dt
	scars.assign(scars.filter(func(sc): return float(sc.age) < float(sc.life)))
	for p in players:
		if float(p.lock) > 0.0:
			# Locked by the pulse: bolts crawl over the core and across the keys for as long as it lasts.
			p.crawl_t = float(p.crawl_t) - dt
			if float(p.crawl_t) <= 0.0:
				p.crawl_t = .06
				var c := Vector2(CORE_X[p.side], CORE_Y)
				arcs.append({"from": c + Vector2.from_angle(rng.randf() * TAU) * 24.0, "to": c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(70, 130), "age": 0.0, "life": .12, "seed": rng.randi(), "side": 1 - int(p.side)})
				var kx: float = CORE_X[p.side] + rng.randf_range(-170, 170)
				arcs.append({"from": Vector2(kx, rng.randf_range(160, 350)), "to": Vector2(kx + rng.randf_range(-90, 90), rng.randf_range(160, 350)), "age": 0.0, "life": .1, "seed": rng.randi(), "side": 1 - int(p.side)})
	for a in arcs:
		a.age = float(a.age) + dt
	arcs.assign(arcs.filter(func(a): return float(a.age) < float(a.life)))
	for p in players:
		p.static_t = maxf(0.0, float(p.static_t) - dt)
	run_turrets(dt)
	for b in booms:
		b.age = float(b.age) + dt
	booms.assign(booms.filter(func(b): return float(b.age) < float(b.life)))
	for tr in tracers:
		tr.age = float(tr.age) + dt
	tracers.assign(tracers.filter(func(tr): return float(tr.age) < float(tr.life)))
	for d in debris:
		d.age = float(d.age) + dt
		d.vel = Vector2(d.vel) + Vector2(0.0, 520.0) * dt
		d.pos = Vector2(d.pos) + Vector2(d.vel) * dt
		if bool(d.get("plate", false)):
			# A piece of a core's ring or armour, tumbling down to lie where it lands.
			d.rot = float(d.rot) + float(d.spin) * dt
			if float(d.pos.y) >= GROUND - 2.0 and float(d.vel.y) > 0.0:
				d.age = float(d.life)
				add_ruin({"kind": "scrap", "x": float(d.pos.x), "side": int(d.side), "len": float(d.len), "rot": rng.randf_range(-.18, .18), "wide": float(d.get("wide", 2.4))})
	run_ruin(dt)
	debris.assign(debris.filter(func(d): return float(d.age) < float(d.life) and float(d.pos.y) < GROUND + 10.0))
	for sp in sparks:
		sp.age = float(sp.age) + dt
		sp.vel = (Vector2(sp.vel) + Vector2(0.0, 900.0) * dt) * (1.0 - 1.6 * dt)
		sp.pos = Vector2(sp.pos) + Vector2(sp.vel) * dt
	sparks.assign(sparks.filter(func(sp): return float(sp.age) < float(sp.life) and float(sp.pos.y) < GROUND + 4.0))
	for sm in smokes:
		sm.age = float(sm.age) + dt
		sm.vel = Vector2(sm.vel) * (1.0 - .9 * dt)
		sm.pos = Vector2(sm.pos) + Vector2(sm.vel) * dt
	smokes.assign(smokes.filter(func(sm): return float(sm.age) < float(sm.life)))
	for sc in scorches:
		sc.age = float(sc.age) + dt
	scorches.assign(scorches.filter(func(sc): return float(sc.age) < float(sc.life)))
	for pl in pillars:
		pl.age = float(pl.age) + dt
	pillars.assign(pillars.filter(func(pl): return float(pl.age) < float(pl.life)))
	for fb in fireballs:
		fb.age = float(fb.age) + dt
		fb.vel = Vector2(fb.vel) * (1.0 - 3.0 * dt) + Vector2(0.0, -90.0) * dt
		fb.pos = Vector2(fb.pos) + Vector2(fb.vel) * dt
	fireballs.assign(fireballs.filter(func(fb): return float(fb.age) < float(fb.life)))
	for m in mushrooms:
		m.age = float(m.age) + dt
	mushrooms.assign(mushrooms.filter(func(m): return float(m.age) < float(m.life)))
	for l in lights:
		l.age = float(l.age) + dt
	lights.assign(lights.filter(func(l): return float(l.age) < float(l.life)))
	for wv in waves:
		wv.age = float(wv.age) + dt
	waves.assign(waves.filter(func(wv): return float(wv.age) < float(wv.life)))
	for sl in slugs:
		sl.age = float(sl.age) + dt
		if float(sl.age) >= float(sl.life) and not bool(sl.hit):
			# The round arrives, and only now does what it hits feel it.
			sl.hit = true
			var to: Vector2 = sl.to
			var foe: int = 1 - int(sl.side)
			hit_fx(to, int(sl.side), foe, (to - Vector2(sl.from)).normalized(), float(sl.get("strong", .4)))
			if str(sl.get("kind", "")) == "shell":
				sound("duel_bomb", -9.0, foe, rng.randf_range(1.0, 1.15))
			elif clock - hit_heard > .05:
				hit_heard = clock
				sound("duel_hit", -6.0, foe, rng.randf_range(.92, 1.1))
			if sl.has("dmg"):
				impact({"side": foe, "owner": int(sl.side)}, to, float(sl.dmg), float(sl.r), str(sl.kind))
			elif sl.has("harm"):
				hurt(foe, float(sl.harm), to)
			else:
				boom(to, 16.0, .22, int(sl.side))
	slugs.assign(slugs.filter(func(sl): return float(sl.age) < float(sl.life) + .25))
	for st in stars:
		st.age = float(st.age) + dt
	stars.assign(stars.filter(func(st): return float(st.age) < float(st.life)))
	for fl in floats:
		fl.age = float(fl.age) + dt
	floats.assign(floats.filter(func(fl): return float(fl.age) < float(fl.life)))
	for sm in smokes:
		if not sm.has("seed"):
			sm.seed = rng.randf()
	for fb in fireballs:
		if not fb.has("seed"):
			fb.seed = rng.randf()

func steer(w: Dictionary, goal: Vector2, top: float, accel: float, dt: float) -> void:
	# Fly towards a point: speed builds and bleeds off at a real rate, so turns come round in arcs.
	var to: Vector2 = goal - Vector2(w.pos)
	var desired: Vector2 = to.normalized() * minf(top, to.length() * 2.6) if to.length() > 1.0 else Vector2.ZERO
	w.vel = Vector2(w.vel).move_toward(desired, accel * dt)
	w.pos = Vector2(w.pos) + Vector2(w.vel) * dt

func begin_run(p: Dictionary) -> void:
	var w: Dictionary = p.wing
	sound("duel_pass", -2.0, int(p.side), rng.randf_range(.96, 1.04))
	w.phase = "run"
	w.t = 0.0
	w.payload = (w.queue as Array).pop_front()
	w.drop_t = 0.0
	w.dropped = 0
	w.boomed = false
	w.brrt = false

func pad_x(side: int) -> float:
	# The air wing's pad, out behind its core: where it lands to rearm.
	return CORE_X[side] + (-150.0 if side == 0 else 150.0)

func load_progress(p: Dictionary) -> float:
	# How far the loading on the pad has got: none at touchdown, all of it by liftoff.
	var w: Dictionary = p.wing
	return clampf(1.0 - (float(p.rearm) - TAKEOFF_LEAD) / maxf(.01, float(w.pad_from) - TAKEOFF_LEAD), 0.0, 1.0)

func pad_dust(side: int, k: float, dt: float) -> void:
	# The engine pods blasting the deck: dust driven out flat both ways.
	if rng.randf() > k * dt * 40.0:
		return
	var way: float = -1.0 if rng.randf() < .5 else 1.0
	smokes.append({"pos": Vector2(pad_x(side) + way * rng.randf_range(10.0, 50.0), GROUND - 4.0), "vel": Vector2(way * rng.randf_range(140.0, 260.0) * k, -rng.randf_range(10.0, 40.0)), "age": 0.0, "life": .9, "r": rng.randf_range(10.0, 18.0), "dark": false})

func run_wing(p: Dictionary, dt: float) -> void:
	var w: Dictionary = p.wing
	var side: int = p.side
	var dir: float = 1.0 if side == 0 else -1.0
	var home := Vector2(CORE_X[side], WING_Y - 60.0)
	var pad := Vector2(pad_x(side), PAD_REST)
	var hover: bool = false
	w.t = float(w.t) + dt
	w.firing = maxf(0.0, float(w.get("firing", 0.0)) - dt)
	match str(w.phase):
		"circle":
			w.angle = float(w.angle) + dt * 1.1
			steer(w, home + Vector2(cos(float(w.angle)) * 90.0, sin(float(w.angle)) * 26.0), 260.0, 700.0, dt)
			if not (w.queue as Array).is_empty():
				begin_run(p)
			elif float(p.rearm) <= 0.0 and int(p.sorties) <= 0:
				# The last sortie flown: down onto its pad to rearm.
				p.rearm = WING_REARM
				w.phase = "approach"
				w.t = 0.0
		"run":
			# The attack run: it accelerates into its line and goes straight over, never stopping; a
			# strafing run climbs, rolls in and dives down onto them, guns going, and pulls out past the core.
			var diving: bool = not (w.payload as Dictionary).is_empty() and str(w.payload.id) == "strafe"
			var lead: float = 200.0 if diving else 280.0
			var ahead := Vector2(float(w.pos.x) + dir * lead, run_alt(p, float(w.pos.x) + dir * lead))
			var desired: Vector2 = (ahead - Vector2(w.pos)).normalized() * (1000.0 if diving else RUN_SPEED)
			w.vel = Vector2(w.vel).move_toward(desired, (WING_ACCEL * 1.9 if diving else WING_ACCEL) * dt)
			w.pos = Vector2(w.pos) + Vector2(w.vel) * dt
			if not bool(w.get("boomed", false)) and Vector2(w.vel).length() > RUN_SPEED * .92:
				# Through its top speed: a vapour cone snaps off it and the sky cracks.
				w.boomed = true
				boom(Vector2(w.pos), 70.0, .4, side)
				for i in range(6):
					smokes.append({"pos": Vector2(w.pos) - Vector2(w.vel).normalized() * rng.randf_range(10, 40), "vel": Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30)), "age": 0.0, "life": .5, "r": rng.randf_range(10, 18), "dark": false})
				shake = maxf(shake, .18)
				sound("duel_pass", -10.0, side, 1.5)
			run_payload(p, dt)
			if float(w.pos.x) * dir > (BASE.x + 140.0 if side == 0 else 140.0):
				# Off the far edge: it comes round out of sight and back in from behind its own core.
				w.phase = "away"
				w.t = 0.0
				w.payload = {}
		"away":
			if float(w.t) > 1.1:
				w.pos = Vector2(CORE_X[side] - dir * 420.0, 150.0)
				w.vel = Vector2(dir * 760.0, 120.0)
				w.trail = []
				if not (w.queue as Array).is_empty():
					begin_run(p)
				else:
					w.phase = "enter"
					w.t = 0.0
		"enter":
			steer(w, home, 760.0, 1100.0, dt)
			if Vector2(w.pos).distance_to(home) < 40.0:
				w.phase = "circle"
				w.angle = (Vector2(w.pos) - home).angle()
		"approach":
			# Home to the pad: it slows into the hover, the pods swinging down to hold it up.
			var over := Vector2(pad.x, pad.y - 120.0)
			steer(w, over, 420.0, 760.0, dt)
			hover = Vector2(w.vel).length() < 170.0
			if Vector2(w.pos).distance_to(over) < 16.0 and Vector2(w.vel).length() < 90.0:
				w.phase = "land"
				w.t = 0.0
		"land":
			hover = true
			var v: Vector2 = w.vel
			v.x = (pad.x - float(w.pos.x)) * 5.0
			v.y = move_toward(v.y, clampf((pad.y - float(w.pos.y)) * 2.2, 26.0, 150.0), 500.0 * dt)
			w.vel = v
			w.pos = Vector2(w.pos) + v * dt
			pad_dust(side, clampf(1.0 - (pad.y - float(w.pos.y)) / 140.0, 0.0, 1.0), dt)
			if float(w.pos.y) >= pad.y - .5:
				w.pos = pad
				w.vel = Vector2.ZERO
				w.phase = "pad"
				w.t = 0.0
				w.pad_from = maxf(float(p.rearm), TAKEOFF_LEAD + .01)
				w.loaded = 0
				sound("duel_touchdown", 0.0, side)
		"pad":
			# On the deck: the loader arm swings each munition from the rack up under it, the fuel line in.
			hover = true
			w.vel = Vector2.ZERO
			var q: float = load_progress(p)
			var now: int = 0
			for i in range(WING_SORTIES):
				if q >= LOAD_START + LOAD_STEP * (i + .8):
					now = i + 1
			if now > int(w.loaded):
				w.loaded = now
				var at: Vector2 = wing_point(w, MUNITION_AT[now - 1])
				for j in range(6):
					sparks.append({"pos": at, "vel": Vector2(rng.randf_range(-160, 160), -rng.randf_range(60, 220)), "age": 0.0, "life": rng.randf_range(.15, .35), "side": side})
				sound("duel_load", -2.0, side)
			if float(p.rearm) <= TAKEOFF_LEAD:
				w.loaded = WING_SORTIES
				w.phase = "takeoff"
				w.t = 0.0
				sound("duel_liftoff", -2.0, side)
		"takeoff":
			# Straight up off the pad on full thrust; clear of it, the pods swing back and it goes for home.
			if float(w.pos.y) > pad.y - 150.0:
				hover = true
				w.vel = Vector2(w.vel).move_toward(Vector2(0.0, -260.0), 900.0 * dt)
				w.pos = Vector2(w.pos) + Vector2(w.vel) * dt
				pad_dust(side, clampf(1.0 - (pad.y - float(w.pos.y)) / 120.0, 0.0, 1.0), dt)
			else:
				w.phase = "enter"
				w.t = 0.0
		"down":
			# Broken up, it falls under its own speed, trailing smoke, and goes in.
			w.vel = (Vector2(w.vel) + Vector2(0.0, GRAVITY * .7) * dt) * (1.0 - .3 * dt)
			w.pos = Vector2(w.pos) + Vector2(w.vel) * dt
			if rng.randf() < .6:
				smokes.append({"pos": Vector2(w.pos), "vel": Vector2(rng.randf_range(-20, 20), -30.0), "age": 0.0, "life": 1.2, "r": 14.0, "dark": true})
			if float(w.pos.y) >= GROUND - 4.0:
				explode(Vector2(w.pos.x, GROUND - 4.0), 60.0, side, false)
				sound("duel_bomb", 0.0, side, .85)
				add_ruin({"kind": "wing", "x": float(w.pos.x), "side": side, "face": signf(float(w.vel.x)) if absf(float(w.vel.x)) > 1.0 else float(w.face), "ang": rng.randf_range(.3, .55), "burn": 12.0, "seed": rng.randf()})
				w.phase = "gone"
				w.t = 0.0
		"gone":
			# Shot down: once the wreck is cleared a new airframe comes up on the pad's lift.
			if bool(w.down) and float(w.t) > 2.0:
				w.phase = "lift"
				w.t = 0.0
				w.down = false
				w.pos = pad + Vector2(0.0, 30.0)
				w.vel = Vector2.ZERO
				w.loaded = 0
				w.lift = 0.0
				w.trail = []
				sound("lever_notch", -6.0, side, .7)
		"lift":
			hover = true
			w.lift = minf(1.0, float(w.t) / 1.4)
			w.pos = pad + Vector2(0.0, 30.0 * (1.0 - smoothstep(0.0, 1.0, float(w.lift))))
			if float(w.lift) >= 1.0:
				w.phase = "pad"
				w.t = 0.0
				w.pad_from = maxf(float(p.rearm), TAKEOFF_LEAD + .01)
	attitude(w, side, hover, dt)
	if str(w.phase) in ["run", "enter", "down", "circle", "approach"]:
		var trail: Array = w.trail
		trail.append(Vector2(w.pos))
		while trail.size() > (16 if str(w.phase) == "run" else 8):
			trail.pop_front()

func attitude(w: Dictionary, side: int, hover: bool, dt: float) -> void:
	# Which way it faces, its pitch and its engine pods: it yaws round to turn, pitches with its climb,
	# and swings the pods down to hover on them.
	var dir: float = 1.0 if side == 0 else -1.0
	var vel: Vector2 = w.vel
	var phase: String = w.phase
	var face: float = float(w.face)
	if hover:
		face = dir
	elif absf(vel.x) > 80.0 and phase != "down":
		face = signf(vel.x)
	w.face = face
	w.yaw = move_toward(float(w.yaw), face, dt * 4.0)
	var pitch_goal: float = 0.0
	if phase == "down":
		pitch_goal = clampf(atan2(-vel.y, absf(vel.x)), -1.2, 1.2)
	elif not hover and vel.length() > 80.0:
		pitch_goal = clampf(atan2(-vel.y, absf(vel.x)), -.7, .7)
	w.pitch = move_toward(float(w.pitch), pitch_goal, dt * 3.0)
	w.pod = move_toward(float(w.pod), PI * .5 if hover else 0.0, dt * 3.2)
	var thrust: float = {"run": 1.0, "enter": .8, "circle": .45, "approach": .55, "land": .75, "takeoff": 1.0}.get(phase, 0.0)
	w.thrust = move_toward(float(w.thrust), thrust, dt * 4.0)

func wing_point(w: Dictionary, l: Vector2) -> Vector2:
	# A point on the airframe (x forward, y up, in its own units) out in the field; a yaw through the
	# turn narrows it to edge-on and back.
	var th: float = w.pitch
	var off: Vector2 = (Vector2(cos(th), -sin(th)) * l.x + Vector2(-sin(th), -cos(th)) * l.y) * WING_SCALE
	var yaw: float = w.yaw
	off.x *= yaw if absf(yaw) > .15 else (.15 if yaw >= 0.0 else -.15)
	return Vector2(w.pos) + off

func pod_axis(w: Dictionary) -> Vector2:
	# The engine pod's thrust line in the airframe's own frame: aft in flight, straight down to hover.
	return Vector2(-cos(float(w.pod)), -sin(float(w.pod)))

func run_alt(p: Dictionary, x: float) -> float:
	# How high the run flies at x: level for the bombers; for the strafe, high on the way in, a long
	# steep dive onto their front and core, a pull-out past it.
	var w: Dictionary = p.wing
	if (w.payload as Dictionary).is_empty() or str(w.payload.id) != "strafe":
		return RUN_Y
	var side: int = p.side
	var dir: float = 1.0 if side == 0 else -1.0
	var foe: int = 1 - side
	var start: float = front_x(foe) - dir * 420.0
	var bottom: float = target_x(foe) - dir * 30.0
	var k: float = (x - start) * dir / ((bottom - start) * dir)
	if k < 0.0:
		return 130.0
	if k <= 1.0:
		return lerpf(130.0, 560.0, k)
	return lerpf(540.0, 240.0, minf(1.0, (k - 1.0) * 1.4))

func dive_k(p: Dictionary) -> float:
	var side: int = p.side
	var dir: float = 1.0 if side == 0 else -1.0
	var foe: int = 1 - side
	var start: float = front_x(foe) - dir * 420.0
	var bottom: float = target_x(foe) - dir * 30.0
	return (float(p.wing.pos.x) - start) * dir / ((bottom - start) * dir)

func fall_travel(vel: Vector2, height: float, drag: float) -> float:
	# How far ahead a bomb let go now comes down: the same integration the bomb itself flies by.
	var x: float = 0.0
	var y: float = 0.0
	var v: Vector2 = vel
	var step: float = 1.0 / 120.0
	for i in range(720):
		v = (v + Vector2(0.0, GRAVITY) * step) * (1.0 - drag * step)
		x += v.x * step
		y += v.y * step
		if y >= height:
			break
	return x

func run_payload(p: Dictionary, dt: float) -> void:
	var w: Dictionary = p.wing
	var pay: Dictionary = w.payload
	if pay.is_empty():
		return
	var side: int = p.side
	var foe: int = 1 - side
	var dir: float = 1.0 if side == 0 else -1.0
	var m: float = float(pay.power)
	var pos: Vector2 = w.pos
	match str(pay.id):
		"strafe":
			# Diving: the cannon tears a line of hits down the ground ahead of the nose and across the core.
			var k: float = dive_k(p)
			if k < .12:
				return
			if not bool(w.get("brrt", false)):
				w.brrt = true
				sound("duel_brrt", 0.0, side, rng.randf_range(.97, 1.03))
			var f: Vector2 = Vector2(w.vel).normalized()
			if k > 1.08 or int(w.dropped) >= 56:
				w.payload = {}
				return
			if f.y < .08:
				return
			w.firing = .08
			shake = maxf(shake, .13)
			w.drop_t = float(w.drop_t) - dt
			while float(w.drop_t) <= 0.0 and int(w.dropped) < 56:
				w.drop_t = float(w.drop_t) + 1.0 / 44.0
				w.dropped = int(w.dropped) + 1
				var gun: Vector2 = f.rotated(.42 * dir)
				var reach: float = (GROUND - 6.0 - pos.y) / maxf(.2, gun.y)
				var at: Vector2 = pos + gun * reach + Vector2(rng.randf_range(-18, 18), rng.randf_range(-6, 0))
				var muzzle: Vector2 = wing_point(w, Vector2(27, -1))
				slugs.append({"from": muzzle, "to": at, "age": 0.0, "life": muzzle.distance_to(at) / 4200.0, "side": side, "hit": false, "dmg": 2.4 * m, "r": 30.0, "kind": "round", "strong": .7, "bullet": true})
		"cluster":
			# One canister, let go so that it opens high over their core.
			var over: float = pos.x + fall_travel(Vector2(w.vel) * .9, CORE_Y - 110.0 - pos.y, BOMB_DRAG)
			if (over - (target_x(foe) - dir * 110.0)) * dir < 0.0:
				return
			add_threat({"kind": "bomb", "owner": side, "side": foe, "pos": pos + Vector2(0.0, 8.0), "vel": Vector2(w.vel) * .9 + Vector2(0.0, 30.0), "drag": BOMB_DRAG, "dmg": 9.0 * 32.0 * m, "r": 60.0, "cluster": true, "power": m})
			sound("drop_arrive", -8.0, side, .9)
			w.payload = {}
		"napalm":
			# Three canisters laid across their core: each catches where it lands and burns.
			var lands: float = pos.x + fall_travel(Vector2(w.vel) * .9, GROUND - pos.y, BOMB_DRAG)
			if int(w.dropped) == 0 and (lands - (target_x(foe) - dir * 70.0)) * dir < 0.0:
				return
			w.drop_t = float(w.drop_t) - dt
			if float(w.drop_t) > 0.0:
				return
			w.drop_t = .09
			w.dropped = int(w.dropped) + 1
			add_threat({"kind": "bomb", "owner": side, "side": foe, "pos": pos + Vector2(0.0, 8.0), "vel": Vector2(w.vel) * .9 + Vector2(0.0, 30.0), "drag": BOMB_DRAG, "dmg": 12.0 * m, "r": 50.0, "napalm": true, "power": m})
			sound("drop_arrive", -10.0, side, 1.0)
			if int(w.dropped) >= 3:
				w.payload = {}
		"rockets":
			# A ripple of a dozen rockets off the rails while still short of their front.
			if (pos.x - (front_x(foe) - dir * 440.0)) * dir < 0.0:
				return
			w.drop_t = float(w.drop_t) - dt
			if float(w.drop_t) > 0.0:
				return
			w.drop_t = .045
			w.dropped = int(w.dropped) + 1
			add_threat({"kind": "rocket", "owner": side, "side": foe, "pos": pos + Vector2(0.0, 6.0), "vel": Vector2(w.vel) * .55 + Vector2(rng.randf_range(-40, 40), rng.randf_range(40, 140)), "at": rocket_mark(foe, int(w.dropped)) + Vector2(rng.randf_range(-24, 24), 0.0), "dmg": 9.0 * m, "r": 40.0, "trail": []})
			if int(w.dropped) % 2 == 1:
				sound("duel_rocket", -6.0, side, rng.randf_range(.95, 1.12))
			shake = maxf(shake, .08)
			if int(w.dropped) >= 12:
				w.payload = {}
		"carpet":
			# The bomb run: a dozen bombs walked down the ground across their whole half, fast and hard.
			var vel: Vector2 = Vector2(w.vel) * .6 + Vector2(0.0, 260.0)
			var lands: float = pos.x + fall_travel(vel, GROUND - pos.y, 1.0)
			if int(w.dropped) == 0 and (lands - (target_x(foe) - dir * 330.0)) * dir < 0.0:
				return
			w.drop_t = float(w.drop_t) - dt
			if float(w.drop_t) > 0.0:
				return
			w.drop_t = 58.0 / maxf(400.0, absf(float(w.vel.x)) * .6)
			w.dropped = int(w.dropped) + 1
			add_threat({"kind": "bomb", "owner": side, "side": foe, "pos": pos + Vector2(0.0, 8.0), "vel": vel, "drag": 1.0, "dmg": 16.0 * m, "r": 66.0, "column": true})
			if int(w.dropped) % 3 == 1:
				sound("drop_arrive", -10.0, side, 1.1)
			if int(w.dropped) >= 12:
				w.payload = {}
		"heavy":
			# The one-ton bomb: let go fast and steep so it drives straight into the ground at their core.
			var vel: Vector2 = Vector2(w.vel) * .5 + Vector2(0.0, 650.0)
			var lands: float = pos.x + fall_travel(vel, GROUND - pos.y, .4)
			if (lands - target_x(foe)) * dir < 0.0:
				return
			add_threat({"kind": "bomb", "owner": side, "side": foe, "pos": pos + Vector2(0.0, 10.0), "vel": vel, "drag": .4, "dmg": 500.0 * m, "r": 170.0, "heavy": true})
			sound("drop_arrive", -4.0, side, .7)
			w.payload = {}

func run_threat(t: Dictionary) -> void:
	var side: int = t.side
	var dt: float = get_process_delta_time() * time_scale
	match str(t.kind):
		"shell":
			var k: float = float(t.age) / float(t.warn)
			if k < 1.0:
				# The designator walks on and locks; the ground starts to shake under it.
				if not bool(t.get("locked", false)) and k >= .3:
					t.locked = true
					boom(Vector2(t.at), 40.0, .3, int(t.owner))
					sound("duel_lock_on", 0.0, side)
				if not bool(t.get("howl", false)) and k >= .6:
					t.howl = true
					sound("duel_incoming", 0.0, side)
				if not bool(t.get("cracked", false)) and float(t.age) >= float(t.warn) - .12:
					t.cracked = true
					sound("duel_crack", 0.0, side)
				if k > .7:
					shake = maxf(shake, (k - .7) * 1.1)
				if rng.randf() < k * 40.0 * dt:
					smokes.append({"pos": Vector2(float(t.at.x) + rng.randf_range(-160, 160), GROUND - 2.0), "vel": Vector2(rng.randf_range(-10, 10), -rng.randf_range(20, 60)), "age": 0.0, "life": rng.randf_range(.6, 1.2), "r": rng.randf_range(4, 9), "dark": false})
			if float(t.age) >= float(t.warn) + float(t.fall):
				t.done = true
				var rail: bool = bool(t.get("rail", false))
				waves.append({"x": float(t.at.x), "age": 0.0, "life": .8, "r": 520.0 if rail else 360.0, "side": int(t.owner)})
				if rail:
					waves.append({"x": float(t.at.x), "age": -.2, "life": 1.3, "r": 1000.0, "side": int(t.owner)})
					sound("duel_ton", -6.0, side, 1.1)
				pillars.append({"x": float(t.at.x), "y": float(t.at.y), "age": 0.0, "life": 1.2 if rail else .9, "w": 210.0 if rail else 130.0, "side": int(t.owner)})
				pillars.append({"x": float(t.at.x), "y": float(t.at.y), "age": 0.0, "life": 3.0 if rail else 2.2, "w": 26.0 if rail else 16.0, "side": int(t.owner)})
				flash = maxf(flash, 1.0 if rail else .9)
				shake = maxf(shake, 1.5 if rail else 1.1)
				impact(t, Vector2(t.at), float(t.dmg), float(t.r), "big")
				sound("duel_orbital", 0.0, side)
				sound("quake_boom", -8.0, side)
		"emp":
			if float(t.age) >= float(t.warn) + float(t.fall):
				t.done = true
				var q: Dictionary = players[side]
				q.lock = EMP_LOCK
				q.typed = []
				if not q.bot.is_empty():
					q.bot.plan = []
				pillars.append({"x": float(t.at.x), "y": float(t.at.y), "age": 0.0, "life": .5, "w": 40.0, "side": int(t.owner)})
				boom(Vector2(t.at), 190.0, .9, int(t.owner))
				# The pulse lets go: bolts forking out across their half, a storm of sparks.
				var at := Vector2(t.at)
				for i in range(16):
					var reach: float = rng.randf_range(140.0, 360.0)
					arcs.append({"from": at, "to": at + Vector2.from_angle(rng.randf() * TAU) * reach, "age": 0.0, "life": rng.randf_range(.3, .6), "seed": rng.randi(), "side": int(t.owner), "fork": true})
				for i in range(90):
					sparks.append({"pos": at, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260, 900), "age": 0.0, "life": rng.randf_range(.2, .7), "side": int(t.owner)})
				flash = maxf(flash, .45)
				shake = maxf(shake, .7)
				sound("duel_emp", 0.0, side)
		"barrage", "walk":
			var fired: int = int(t.get("fired", 0))
			var due: int = int(floor((float(t.age) - float(t.warn)) / float(t.every))) + 1 if float(t.age) >= float(t.warn) else 0
			if fired == 0 and due > 0:
				sound("duel_minigun" if str(t.kind) == "barrage" else "duel_whistle", 0.0 if str(t.kind) == "barrage" else -4.0, side)
			while fired < mini(due, int(t.shots)):
				var at: Vector2
				if str(t.kind) == "walk":
					# Shells walked in from their front to the core, each a heavy hit in the ground.
					at = Vector2(lerpf(front_x(side), target_x(side), fired / maxf(1.0, float(t.shots) - 1.0)) + float(t.get("shift", 0.0)) + rng.randf_range(-14, 14), GROUND - 4.0)
					var sky := Vector2(at.x + rng.randf_range(-60, 60), -40.0)
					slugs.append({"from": sky, "to": at, "age": 0.0, "life": sky.distance_to(at) / 5200.0, "side": int(t.owner), "hit": false, "dmg": float(t.dmg), "r": 70.0, "kind": "column", "strong": 1.0, "heavy": true})
				else:
					# The orbital gatling: a rain of tracer rounds raked back and forth across them.
					var sweep: float = sin(fired * .33) * float(t.r)
					at = Vector2(float(t.at.x) + float(t.get("shift", 0.0)) + sweep + rng.randf_range(-20, 20), GROUND - 4.0)
					var sky := Vector2(at.x - 220.0 + rng.randf_range(-30, 30), -40.0)
					slugs.append({"from": sky, "to": at, "age": 0.0, "life": sky.distance_to(at) / 6500.0, "side": int(t.owner), "hit": false, "dmg": float(t.dmg), "r": 26.0, "kind": "round", "strong": .5, "bullet": true})
				fired += 1
			t.fired = fired
			if fired >= int(t.shots):
				t.done = true
		"bomb":
			if bool(t.get("stuck", false)):
				# Driven into the ground, its fuse running: blink, beep, then the biggest blast there is.
				t.fuse = float(t.fuse) - dt
				var beeps: int = int(t.beeps)
				if beeps < 3 and float(t.fuse) < .75 - .22 * beeps:
					t.beeps = beeps + 1
					sound("duel_beep", -2.0, side, 1.0 + .25 * beeps)
				if float(t.fuse) <= 0.0:
					t.done = true
					ton(t)
				return
			# Dropped with the plane's speed: it sheds it and falls on a curve, as a finned bomb does.
			t.vel = (Vector2(t.vel) + Vector2(0.0, GRAVITY) * dt) * (1.0 - float(t.drag) * dt)
			t.pos = Vector2(t.pos) + Vector2(t.vel) * dt
			if bool(t.get("cluster", false)) and float(t.pos.y) >= CORE_Y - 110.0:
				# The canister opens high: thirty-odd bomblets thrown out over their whole half.
				t.done = true
				for i in range(32):
					pending.append({"kind": "bomb", "owner": int(t.owner), "side": side, "pos": Vector2(t.pos) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12)), "vel": Vector2(float(t.vel.x) * .25 + rng.randf_range(-560, 560), rng.randf_range(-140, 120)), "drag": .8, "dmg": 9.0 * float(t.power), "r": 46.0, "mini": true})
				boom(Vector2(t.pos), 70.0, .3, int(t.owner))
				for i in range(30):
					sparks.append({"pos": Vector2(t.pos), "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(260, 560), "age": 0.0, "life": rng.randf_range(.15, .35), "side": int(t.owner)})
				shake = maxf(shake, .25)
				sound("duel_burst", 0.0, side)
				return
			if float(t.pos.y) >= GROUND - 4.0:
				var heavy: bool = bool(t.get("heavy", false))
				if heavy:
					# The ton goes in nose first and stays, tail up, for everyone to see.
					t.stuck = true
					t.fuse = .8
					t.beeps = 0
					t.angle = Vector2(t.vel).angle()
					t.pos = Vector2(float(t.pos.x), GROUND + 6.0)
					t.vel = Vector2.ZERO
					shake = maxf(shake, .45)
					for i in range(16):
						debris.append({"pos": Vector2(t.pos.x, GROUND - 4.0), "vel": Vector2(rng.randf_range(-220, 220), -rng.randf_range(160, 420)), "age": 0.0, "life": 1.2, "side": side, "dirt": true})
					for i in range(6):
						smokes.append({"pos": Vector2(float(t.pos.x) + rng.randf_range(-20, 20), GROUND - 6.0), "vel": Vector2(rng.randf_range(-90, 90), -rng.randf_range(20, 70)), "age": 0.0, "life": 1.0, "r": 14.0, "dark": false})
					scorches.append({"pos": Vector2(float(t.pos.x), GROUND), "age": 0.0, "life": 6.0, "r": 30.0})
					sound("duel_stick_in", 0.0, side)
					return
				t.done = true
				var at := Vector2(float(t.pos.x), GROUND - 4.0)
				if bool(t.get("napalm", false)):
					impact(t, at, float(t.dmg), float(t.r), "shell")
					fires.append({"x": float(t.pos.x), "side": side, "owner": int(t.owner), "age": 0.0, "life": 6.0, "r": 70.0, "dps": 7.0 * float(t.power), "tick": .1, "seed": rng.randf()})
					sound("duel_napalm", -3.0, side, rng.randf_range(.95, 1.05))
				elif bool(t.get("mini", false)):
					impact(t, at, float(t.dmg), float(t.r), "ripple")
					shake = maxf(shake, .14)
					if clock - bomb_heard > .035:
						bomb_heard = clock
						sound("duel_bomb", -7.0, side, rng.randf_range(1.1, 1.35))
				else:
					impact(t, at, float(t.dmg), float(t.r), "column")
					shake = maxf(shake, .24)
					if clock - bomb_heard > .045:
						bomb_heard = clock
						sound("duel_bomb", -2.0, side, rng.randf_range(.88, 1.02))
		"rocket":
			# A short drop off the rail, then it lights and turns hard onto its mark.
			var pos: Vector2 = t.pos
			var vel: Vector2 = t.vel
			if float(t.age) < .12:
				vel += Vector2(0.0, 900.0) * dt
			else:
				var to: Vector2 = Vector2(t.at) - pos
				vel = Vector2.from_angle(rotate_toward(vel.angle(), to.angle(), 6.0 * dt)) * minf(1300.0, vel.length() + 2400.0 * dt)
			t.vel = vel
			t.pos = pos + vel * dt
			var trail: Array = t.trail
			trail.append(Vector2(t.pos))
			while trail.size() > 10:
				trail.pop_front()
			if rng.randf() < .7:
				smokes.append({"pos": Vector2(t.pos), "vel": Vector2(rng.randf_range(-12, 12), -18.0), "age": 0.0, "life": .9, "r": 7.0, "dark": false})
			if Vector2(t.pos).distance_to(Vector2(t.at)) < 22.0 or float(t.pos.y) > GROUND - 4.0:
				t.done = true
				impact(t, Vector2(float(t.pos.x), minf(float(t.pos.y), GROUND - 4.0)), float(t.dmg), float(t.r), "column")
				for tu in turrets:
					if int(tu.side) == side and Vector2(tu.pos).distance_to(Vector2(t.pos)) < 50.0:
						tu.hp = int(tu.hp) - 1
				shake = maxf(shake, .2)
				if clock - bomb_heard > .04:
					bomb_heard = clock
					sound("duel_bomb", -4.0, side, rng.randf_range(1.15, 1.3))
		"lob":
			# A mortar shell on its arc.
			t.vel = Vector2(t.vel) + Vector2(0.0, float(t.g)) * dt
			t.pos = Vector2(t.pos) + Vector2(t.vel) * dt
			var trail: Array = t.trail
			trail.append(Vector2(t.pos))
			while trail.size() > 12:
				trail.pop_front()
			if float(t.vel.y) > 0.0 and not bool(t.get("whistled", false)):
				t.whistled = true
				sound("duel_whistle", -8.0, side, rng.randf_range(.95, 1.1))
			if float(t.vel.y) > 0.0 and float(t.pos.y) >= GROUND - 4.0:
				t.done = true
				impact(t, Vector2(float(t.pos.x), GROUND - 4.0), float(t.dmg), float(t.r), "column")
				shake = maxf(shake, .3)
				sound("duel_bomb", -2.0, side, rng.randf_range(.92, 1.02))
		"laser":
			var warn: float = t.warn
			if float(t.age) >= warn:
				if not bool(t.get("lit", false)):
					t.lit = true
					flash = maxf(flash, .35)
					sound("duel_laser2", 0.0, side)
				# Burning: it walks in from their front onto the core and holds on it, wavering.
				var goal: float = CORE_X[side] + float(t.shift) + sin(clock * 3.1 + float(t.id)) * 26.0
				t.x = move_toward(float(t.x), goal, 190.0 * dt)
				t.at = Vector2(float(t.x), CORE_Y)
				if absf(float(t.x) - CORE_X[side]) < 70.0:
					hurt(side, float(t.dps) * dt, Vector2(float(t.x), CORE_Y - 40.0))
				shake = maxf(shake, .3 + .1 * sin(clock * 23.0))
				# Where it touches: a fountain of sparks and fire, the ground melting into a glowing scar.
				if rng.randf() < dt * 40.0:
					fireballs.append({"pos": Vector2(float(t.x) + rng.randf_range(-18, 18), GROUND - 10.0), "vel": Vector2(rng.randf_range(-60, 60), -rng.randf_range(90, 220)), "age": 0.0, "life": rng.randf_range(.35, .65), "r": rng.randf_range(18, 32), "seed": rng.randf()})
				for i in range(int(dt * 160.0) + 1):
					sparks.append({"pos": Vector2(float(t.x), GROUND - 6.0), "vel": Vector2.from_angle(rng.randf_range(PI * 1.08, PI * 1.92)) * rng.randf_range(260, 720), "age": 0.0, "life": rng.randf_range(.2, .5), "side": int(t.owner)})
				if rng.randf() < dt * 10.0:
					smokes.append({"pos": Vector2(float(t.x), GROUND - 20.0), "vel": Vector2(rng.randf_range(-20, 20), -rng.randf_range(90, 160)), "age": 0.0, "life": 1.8, "r": 22.0, "dark": true})
				if scars.is_empty() or absf(float(scars[-1].x) - float(t.x)) > 4.0:
					scars.append({"x": float(t.x), "age": 0.0, "life": 4.0, "side": int(t.owner)})
					add_glass(float(t.x))
				if rng.randf() < dt * 12.0:
					scorches.append({"pos": Vector2(float(t.x), GROUND), "age": 0.0, "life": 4.0, "r": 22.0})
				t.dmg = float(t.dps) * maxf(0.0, warn + float(t.burn) - float(t.age))
				if float(t.age) >= warn + float(t.burn):
					t.done = true
		"drone":
			if float(t.age) < float(t.delay):
				return
			if not bool(t.get("out", false)):
				# Out of the hive: a puff, a spark or two, a small kick.
				t.out = true
				shake = maxf(shake, .07)
				for i in range(3):
					smokes.append({"pos": Vector2(t.pos), "vel": Vector2(rng.randf_range(-40, 40), rng.randf_range(10, 50)), "age": 0.0, "life": .6, "r": 8.0, "dark": false})
				sparks.append({"pos": Vector2(t.pos), "vel": Vector2(rng.randf_range(-120, 120), rng.randf_range(60, 180)), "age": 0.0, "life": .2, "side": int(t.owner)})
			var pos: Vector2 = t.pos
			var vel: Vector2 = t.vel
			var flown: float = float(t.age) - float(t.delay)
			if flown < .35:
				# Thrown clear of the hive first: it climbs and slows before it noses over.
				vel = (vel + Vector2(0.0, 600.0) * dt) * (1.0 - .8 * dt)
			else:
				var to: Vector2 = Vector2(t.at) - pos
				var dist: float = to.length()
				var turn: float = DRONE_TURN * (1.0 + 2.0 * clampf(1.0 - dist / 420.0, 0.0, 1.0))
				var heading: float = rotate_toward(vel.angle(), to.angle(), turn * dt)
				var speed: float = minf(DRONE_SPEED, vel.length() + 520.0 * dt)
				vel = Vector2.from_angle(heading) * speed
			t.vel = vel
			t.pos = pos + vel * dt
			var trail: Array = t.trail
			trail.append(Vector2(t.pos))
			while trail.size() > 12:
				trail.pop_front()
			if Vector2(t.pos).distance_to(Vector2(t.at)) < 24.0 or float(t.pos.y) > CORE_Y + 24.0:
				t.done = true
				impact(t, Vector2(t.pos), float(t.dmg), float(t.r), "shell")
				sound("duel_drone_hit", -4.0, side)

func ton(t: Dictionary) -> void:
	# The one-ton bomb: the field whites out, the ground heaves, a fireball the size of the half rolls up
	# into a towering cloud, and the shock runs out to the edges.
	var side: int = t.side
	var at := Vector2(float(t.pos.x), GROUND - 6.0)
	flash = maxf(flash, 1.0)
	shake = maxf(shake, 1.7)
	impact(t, at, float(t.dmg), float(t.r), "huge")
	sound("duel_ton", 0.0, side)

func impact(t: Dictionary, at: Vector2, dmg: float, r: float, kind: String) -> void:
	var side: int = t.side
	explode(at, r, int(t.owner), kind == "big" or kind == "huge", kind == "round", kind)
	# What it lands on: their turret in reach, and the core if the blast reaches it.
	for tu in turrets:
		if int(tu.side) == side and Vector2(tu.pos).distance_to(at) < r + 24.0:
			tu.hp = int(tu.hp) - (3 if dmg > 40.0 else 1)
	var core := Vector2(CORE_X[side], CORE_Y)
	var reach: float = r + 46.0
	# On the ground what counts is how far along from the core it went off.
	var d: float = absf(at.x - core.x) if at.y > CORE_Y + 30.0 else at.distance_to(core)
	if d < reach and dmg > 0.0:
		hurt(side, dmg * (1.0 if d < reach * .5 else .6), at)
		if dmg >= 100.0:
			shake = maxf(shake, .8)

func explode(at: Vector2, r: float, side: int, big: bool, small: bool = false, kind: String = "") -> void:
	if not small:
		lights.append({"pos": at, "r": r * (6.0 if big else 3.6), "col": Color(1, .62, .3), "age": 0.0, "life": 1.0 if big else .5})
		if big:
			punch(at, 1.0 if kind == "huge" else .5)
	# A blast: the flash and its shockwave, a burning core, sparks thrown up, smoke and dust rolling off,
	# the ground scorched; the heaviest lift a mushroom cloud and drive a shock out along the ground.
	boom(at, r * (1.3 if big else 1.0), .35 + r / (240.0 if big else 400.0), side)
	var count: int = 4 if small else int(r * (.5 if big else .3)) + 4
	for i in range(count):
		var a: float = rng.randf_range(PI * 1.05, PI * 1.95) if not small else rng.randf_range(PI, TAU)
		sparks.append({"pos": at, "vel": Vector2.from_angle(a) * rng.randf_range(160.0, 220.0 + r * (7.0 if big else 4.0)), "age": 0.0, "life": rng.randf_range(.25, .7 if big else .45), "side": side})
	if small:
		smokes.append({"pos": at, "vel": Vector2(rng.randf_range(-20, 20), -40.0), "age": 0.0, "life": .6, "r": 8.0, "dark": false})
		if at.y > GROUND - 30.0:
			# A round into the ground: a spurt of dirt and a puff of dust.
			for i in range(3):
				debris.append({"pos": at, "vel": Vector2(rng.randf_range(-90, 90), -rng.randf_range(160, 320)), "age": 0.0, "life": .8, "side": side, "dirt": true})
			add_pock(at.x)
			smokes.append({"pos": at + Vector2(0, -6), "vel": Vector2(rng.randf_range(-30, 30), -60.0), "age": 0.0, "life": .8, "r": 12.0, "dark": false})
		return
	fireballs.append({"pos": at + Vector2(0.0, -r * .1), "vel": Vector2(0.0, -r * .6), "age": 0.0, "life": .9 if big else .55, "r": r * (1.1 if big else .8), "seed": rng.randf()})
	for i in range(5 if big else 3):
		fireballs.append({"pos": at + Vector2(rng.randf_range(-.25, .25), rng.randf_range(-.3, 0.0)) * r, "vel": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.4, -.3)) * r * (2.2 if big else 1.6), "age": 0.0, "life": rng.randf_range(.45, 1.0 if big else .7), "r": r * rng.randf_range(.35, .55) * (1.3 if big else 1.0)})
	for i in range(int(r * .06) + (6 if big else 2)):
		smokes.append({"pos": at + Vector2(rng.randf_range(-r, r) * .4, rng.randf_range(-r, 0) * .3), "vel": Vector2(rng.randf_range(-50, 50), rng.randf_range(-110, -30)), "age": 0.0, "life": rng.randf_range(1.0, 2.4 if big else 1.6), "r": rng.randf_range(.22, .4) * r, "dark": true})
	if at.y > GROUND - 140.0:
		# Dust thrown out low along the ground.
		for i in range(10 if big else 4):
			var way: float = -1.0 if i % 2 == 0 else 1.0
			smokes.append({"pos": Vector2(at.x + way * rng.randf_range(0.0, r * .3), GROUND - 6.0), "vel": Vector2(way * rng.randf_range(90.0, 220.0) * (1.8 if big else 1.0), -rng.randf_range(5.0, 30.0)), "age": 0.0, "life": rng.randf_range(.9, 1.8), "r": r * rng.randf_range(.18, .3), "dark": false})
	scorches.append({"pos": Vector2(at.x, GROUND), "age": 0.0, "life": 6.0 if big else 3.5, "r": r * (.9 if big else .6)})
	if at.y > GROUND - 40.0:
		add_crater(at.x, r * ((.95 if kind == "huge" else .75) if big else .55))
	if kind == "column" or kind == "ripple":
		# A ground hit: fire thrown straight up in a column, dirt flung out of the crater.
		var tall: float = 1.0 if kind == "column" else .6
		for i in range(4):
			fireballs.append({"pos": at + Vector2(rng.randf_range(-.15, .15) * r, -r * .2 * i), "vel": Vector2(rng.randf_range(-30, 30), -rng.randf_range(260, 520) * tall), "age": 0.0, "life": rng.randf_range(.4, .7), "r": r * rng.randf_range(.35, .5), "seed": rng.randf()})
		for i in range(int(6 * tall) + 2):
			debris.append({"pos": at, "vel": Vector2(rng.randf_range(-200, 200), -rng.randf_range(220, 520) * tall), "age": 0.0, "life": 1.2, "side": side, "dirt": true})
	if big:
		var huge: bool = kind == "huge"
		for i in range(36 if huge else 8):
			debris.append({"pos": at, "vel": Vector2(rng.randf_range(-420, 420), rng.randf_range(-820, -200)) * (1.0 if huge else .7), "age": 0.0, "life": 2.2 if huge else 1.6, "side": side, "dirt": huge and i % 2 == 0, "big": huge})
		mushrooms.append({"x": at.x, "y": GROUND, "age": 0.0, "life": 9.0 if huge else 6.5, "r": r, "side": side})
		waves.append({"x": at.x, "age": 0.0, "life": 1.0, "r": r * 3.4, "side": side})
		if huge:
			# The ton: a fireball the size of the half, a second shock, a dirt column thrown up.
			fireballs.append({"pos": at + Vector2(0.0, -r * .4), "vel": Vector2(0.0, -r * .9), "age": 0.0, "life": 1.5, "r": r * 1.6, "seed": rng.randf()})
			for i in range(10):
				fireballs.append({"pos": at + Vector2(rng.randf_range(-1, 1) * r * .6, -rng.randf_range(0, 1) * r * .6), "vel": Vector2(rng.randf_range(-1, 1) * r * 2.0, -rng.randf_range(.5, 2.4) * r), "age": 0.0, "life": rng.randf_range(.8, 1.4), "r": r * rng.randf_range(.4, .7), "seed": rng.randf()})
			waves.append({"x": at.x, "age": -.15, "life": 1.4, "r": r * 6.0, "side": side})
			for i in range(18):
				smokes.append({"pos": at + Vector2(rng.randf_range(-r, r) * .5, 0.0), "vel": Vector2(rng.randf_range(-60, 60), -rng.randf_range(220, 480)), "age": 0.0, "life": rng.randf_range(2.0, 3.4), "r": r * rng.randf_range(.25, .4), "dark": true})
		shake = maxf(shake, 1.6 if huge else .8)

func hurt(side: int, amount: float, at: Vector2 = Vector2.INF) -> void:
	if state != "live" and state != "codex":
		return
	var p: Dictionary = players[side]
	if state == "live":
		p.hp = maxf(0.0, float(p.hp) - amount)
		check_behind(p)
	p.hit_flash = 1.0
	# The core itself takes it: it flashes white, is crushed in and springs back, a ring is thrown off
	# its middle; a big hit shows its number.
	var k: float = clampf(amount / 25.0, .35, 1.0)
	var core := Vector2(CORE_X[side], CORE_Y)
	var way: Vector2 = (at if at != Vector2.INF else core + Vector2(0.0, -60.0)) - core
	if way.length() < 1.0:
		way = Vector2.UP
	if (p.hits as Array).size() < 6:
		(p.hits as Array).append({"ang": way.angle(), "age": 0.0, "k": k})
	p.white = maxf(float(p.white), .45 + .55 * k)
	p.white_t = .1
	p.squash_v = float(p.squash_v) - (3.0 + 5.0 * k)
	p.flinch = maxf(float(p.flinch), k * .5)
	p.flinch_dir = -way.normalized()
	if amount >= BIG_HIT and not (p.typed as Array).is_empty():
		# A big hit breaks off the string they were keying.
		p.typed = []
		p.shake = .8
		p.wrong_t = maxf(float(p.wrong_t), .3)
		if not p.bot.is_empty():
			p.bot.plan = []
		rig_wrong(p)
		note(side, words("被打断！", "Broken off!"), HOT)
	if amount >= 40.0:
		floats.append({"pos": core + Vector2(rng.randf_range(-30, 30), -120.0), "value": int(round(amount)), "age": 0.0, "life": 1.3, "side": 1 - side})
	if float(p.hp) <= 0.0:
		end_round(1 - side)

func hit_fx(at: Vector2, side: int, foe: int, way: Vector2, strong: float) -> void:
	# A round striking home: a hard white star, sparks glancing off the surface, a puff, a pock mark.
	stars.append({"pos": at, "age": 0.0, "life": .1 + .07 * strong, "ang": rng.randf() * TAU, "size": 12.0 + 18.0 * strong, "side": side})
	var core := Vector2(CORE_X[foe], CORE_Y)
	var normal: Vector2 = (at - core).normalized() if at.distance_to(core) < 110.0 else Vector2.UP
	var off: Vector2 = way.bounce(normal) if way.dot(normal) < 0.0 else normal
	for i in range(int(5 + 6 * strong)):
		sparks.append({"pos": at, "vel": off.rotated(rng.randf_range(-.7, .7)) * rng.randf_range(300, 750), "age": 0.0, "life": rng.randf_range(.08, .24), "side": side})
	smokes.append({"pos": at, "vel": normal * 40.0, "age": 0.0, "life": .5, "r": 5.0 + 7.0 * strong, "dark": false})
	if at.y > GROUND - 90.0 and normal == Vector2.UP:
		scorches.append({"pos": Vector2(at.x, GROUND), "age": 0.0, "life": 2.5, "r": 5.0 + 5.0 * strong})

func boom(at: Vector2, r: float, life: float, side: int) -> void:
	booms.append({"pos": at, "r": r, "age": 0.0, "life": life, "side": side})

func turret_pivot(tu: Dictionary) -> Vector2:
	# Where the head sits: down in the housing as it deploys, up on its mast once it is set.
	var up: float = smoothstep(.25, .7, float(tu.rise))
	var head_up: float = smoothstep(.55, .85, float(tu.rise))
	return Vector2(float(tu.pos.x), GROUND - (16.0 + 14.0 * head_up - (1.0 - up) * 16.0) * TS)

func turret_point(tu: Dictionary, l: Vector2) -> Vector2:
	# A point on the turret's head (x along the barrels, y up) out in the field; it kicks back as it fires.
	var f := Vector2.from_angle(float(tu.aim))
	var u := f.orthogonal()
	if u.y > 0.0:
		u = -u
	return turret_pivot(tu) - f * float(tu.recoil) * 1.5 + (f * l.x + u * l.y) * 1.25 * TS

func run_turrets(dt: float) -> void:
	for tu in turrets:
		tu.life = float(tu.life) - dt
		if float(tu.get("drop", 0.0)) > 0.0:
			tu.drop = float(tu.drop) - dt
			if float(tu.drop) <= 0.0:
				land_pod(tu)
			continue
		var was: float = tu.rise
		tu.rise = minf(1.0, float(tu.rise) + dt / TURRET_DEPLOY)
		unfold_beats(tu, was, float(tu.rise))
		tu.recoil = maxf(0.0, float(tu.recoil) - dt * 7.0)
		tu.flash = maxf(0.0, float(tu.flash) - dt * 9.0)
		if (state != "live" and state != "codex") or float(tu.rise) < 1.0:
			continue
		tu.fire = float(tu.fire) - dt
		if float(tu.fire) > 0.0:
			continue
		if str(tu.get("type", "gun")) == "mortar":
			fire_mortar(tu)
			continue
		if str(tu.get("type", "gun")) == "arc":
			fire_arc(tu)
			continue
		tu.fire = .45
		var side: int = tu.side
		# Their drones coming at us first, then their turret, then their core.
		var aim_at: Vector2 = Vector2.INF
		var harm: float = 0.0
		for t in threats:
			if str(t.kind) == "drone" and int(t.side) == side and not bool(t.done) and float(t.age) > float(t.delay):
				aim_at = threat_pos(t)
				t.done = true
				break
		if aim_at == Vector2.INF:
			for other in turrets:
				if int(other.side) != side and float(other.life) > 0.0 and int(other.hp) > 0:
					aim_at = turret_pivot(other)
					other.hp = int(other.hp) - 1
					break
		if aim_at == Vector2.INF:
			aim_at = Vector2(CORE_X[1 - side], CORE_Y) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12))
			harm = 4.0 * float(tu.power)
		tu.aim = (aim_at - turret_pivot(tu)).angle()
		tu.barrel = 1 - int(tu.barrel)
		tu.recoil = 1.0
		tu.flash = 1.0
		tu.shots = int(tu.shots) + 1
		# A coilgun slug, fast but not instant, and the spent case kicked out of the breech.
		var muzzle: Vector2 = turret_point(tu, Vector2(37.0, 2.2 if int(tu.barrel) == 0 else -2.2))
		var slug := {"from": muzzle, "to": aim_at, "age": 0.0, "life": maxf(.04, muzzle.distance_to(aim_at) / 3400.0), "side": side, "hit": false, "strong": .6}
		if harm > 0.0:
			slug["harm"] = harm
		slugs.append(slug)
		debris.append({"pos": turret_point(tu, Vector2(-4.0, 5.0)), "vel": Vector2(-cos(float(tu.aim)) * rng.randf_range(50, 110), -rng.randf_range(180, 260)), "age": 0.0, "life": 1.0, "side": side})
		sound("duel_coilgun", -3.0, side, rng.randf_range(.96, 1.05))
	for tu in turrets:
		if int(tu.hp) <= 0 and float(tu.life) > 0.0:
			tu.life = 0.0
			explode(Vector2(tu.pos.x, GROUND - 20.0), 40.0, 1 - int(tu.side), false)
			add_ruin({"kind": "husk", "x": float(tu.pos.x), "side": int(tu.side), "face": 1.0 if int(tu.side) == 0 else -1.0, "burn": 7.0, "seed": rng.randf()})
			sound("duel_bomb", -5.0, int(tu.side), 1.1)
	turrets.assign(turrets.filter(func(tu): return float(tu.life) > 0.0))

func land_pod(tu: Dictionary) -> void:
	# The pod slams in: the screen jumps, dust rings out along the ground, sparks fly off the plates.
	var side: int = tu.side
	var at := Vector2(float(tu.pos.x), GROUND - 4.0)
	shake = maxf(shake, .5)
	boom(at, 34.0, .3, side)
	waves.append({"x": at.x, "age": 0.0, "life": .55, "r": 150.0, "side": side})
	for i in range(14):
		sparks.append({"pos": at, "vel": Vector2.from_angle(rng.randf_range(PI * 1.05, PI * 1.95)) * rng.randf_range(180, 460), "age": 0.0, "life": rng.randf_range(.2, .45), "side": side})
	for i in range(8):
		var way: float = -1.0 if i % 2 == 0 else 1.0
		smokes.append({"pos": at + Vector2(way * rng.randf_range(4, 20), 0.0), "vel": Vector2(way * rng.randf_range(120, 240), -rng.randf_range(10, 40)), "age": 0.0, "life": rng.randf_range(.7, 1.2), "r": rng.randf_range(10, 16), "dark": false})
	scorches.append({"pos": Vector2(at.x, GROUND), "age": 0.0, "life": 5.0, "r": 26.0})
	sound("duel_touchdown", 0.0, side, .85)
	sound("duel_deploy", -2.0, side)

func unfold_beats(tu: Dictionary, was: float, now: float) -> void:
	# Unfolding on the beat: its legs bite into the ground, then its head locks up, each a small kick.
	var side: int = tu.side
	var g := Vector2(float(tu.pos.x), GROUND)
	if int(tu.beat) == 0 and now >= .4:
		tu.beat = 1
		shake = maxf(shake, .16)
		for sgn in [-1.0, 1.0]:
			smokes.append({"pos": g + Vector2(sgn * 26.0, -2.0), "vel": Vector2(sgn * 80.0, -20.0), "age": 0.0, "life": .6, "r": 8.0, "dark": false})
			sparks.append({"pos": g + Vector2(sgn * 26.0, -2.0), "vel": Vector2(sgn * 160.0, -200.0), "age": 0.0, "life": .25, "side": side})
		sound("duel_stick", -8.0, side, .8)
	if int(tu.beat) == 1 and now >= .88:
		tu.beat = 2
		shake = maxf(shake, .1)
		tu.flash = 1.0
		sound("duel_round", -2.0, side, .8)

func mortar_muzzle(tu: Dictionary) -> Vector2:
	var dir: float = 1.0 if int(tu.side) == 0 else -1.0
	var up: float = smoothstep(.3, .9, float(tu.rise))
	return Vector2(float(tu.pos.x), GROUND) + (Vector2(-dir * 6.0, -14.0) + Vector2(dir * .5, -.87) * (36.0 * up - float(tu.recoil) * 6.0)) * TS

func fire_mortar(tu: Dictionary) -> void:
	# A shell thumped up on a high arc to come down on their core a second and a half later.
	tu.fire = 2.0
	tu.recoil = 1.0
	tu.flash = 1.0
	var side: int = tu.side
	var from: Vector2 = mortar_muzzle(tu)
	var goal := Vector2(CORE_X[1 - side] + rng.randf_range(-30, 30), CORE_Y)
	var flight: float = 1.5
	var g: float = GRAVITY * .55
	var vel := Vector2((goal.x - from.x) / flight, (goal.y - from.y - .5 * g * flight * flight) / flight)
	add_threat({"kind": "lob", "owner": side, "side": 1 - side, "pos": from, "vel": vel, "g": g, "dmg": 22.0 * float(tu.power), "r": 52.0, "trail": []})
	for i in range(4):
		smokes.append({"pos": from, "vel": Vector2(rng.randf_range(-30, 30), -rng.randf_range(30, 70)), "age": 0.0, "life": .9, "r": 9.0, "dark": false})
	sound("duel_mortar", -3.0, side, rng.randf_range(.96, 1.04))

func arc_top(tu: Dictionary) -> Vector2:
	return Vector2(float(tu.pos.x), GROUND - (12.0 + 64.0 * smoothstep(.2, .9, float(tu.rise))) * TS)

func fire_arc(tu: Dictionary) -> void:
	# The arc tower lashes out at what comes near: their drones, rockets, bomblets, shells, and a
	# strafing plane low over it.
	var side: int = tu.side
	var top: Vector2 = arc_top(tu)
	var best: Dictionary = {}
	var best_d: float = 270.0
	for t in threats:
		if int(t.side) != side or bool(t.done) or not (str(t.kind) in ["drone", "rocket"] or bool(t.get("mini", false))):
			continue
		if str(t.kind) == "drone" and float(t.age) < float(t.delay):
			continue
		var d: float = threat_pos(t).distance_to(top)
		if d < best_d:
			best_d = d
			best = t
	tu.fire = .1
	var foe: Dictionary = players[1 - side]
	var w: Dictionary = foe.wing
	if best.is_empty() and str(w.phase) == "run" and not (w.payload as Dictionary).is_empty() and str(w.payload.id) == "strafe" and Vector2(w.pos).distance_to(top) < 240.0:
		arcs.append({"from": top, "to": Vector2(w.pos), "age": 0.0, "life": .22, "seed": rng.randi(), "side": side})
		down_wing(foe)
		stats.downed[side] += 1
		tu.fire = .5
		sound("duel_zap", -2.0, side)
		return
	if best.is_empty():
		return
	var at: Vector2 = threat_pos(best)
	arcs.append({"from": top, "to": at, "age": 0.0, "life": .18, "seed": rng.randi(), "side": side})
	best.done = true
	boom(at, 24.0, .25, side)
	tu.fire = .45
	tu.flash = 1.0
	sound("duel_zap", -5.0, side, rng.randf_range(.95, 1.1))

# --- the firing consoles ---

func rig_at(side: int) -> Vector2:
	return Vector2(CORE_X[side] + (265.0 if side == 0 else -265.0), RIG_Y)

func rig_origin(p: Dictionary) -> Vector2:
	# The console, shaken by its last hit.
	var r: Dictionary = p.rig
	var j: float = float(r.jolt)
	return rig_at(int(p.side)) + Vector2(r.jolt_dir) * j * 4.0 + Vector2(sin(clock * 90.0), cos(clock * 77.0)) * j * 1.5

func rig_world(side: int, local: Vector2) -> Vector2:
	# A point on a console (in its own units, from its middle) out in the field.
	return rig_at(side) + local * RIG_SCALE[side]

func breech_at() -> Vector2:
	return rig_world(0, Vector2(0.0, 108.0))

func way_vec(way: int) -> Vector2:
	return [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][way]

func rig_press(p: Dictionary, way: int, complete: bool) -> void:
	# Every key moves something heavy: the left throws its stick into the gate and loads a round, the
	# right whips its dial round to the stop. The key itself takes effect at once.
	var r: Dictionary = p.rig
	var v: Vector2 = way_vec(way)
	if int(p.side) == 0:
		# The lock collar turns its gap to the slot first, then the stick is let go down it.
		var turn: bool = absf(angle_difference(float(r.collar_goal), v.angle())) > .1
		r.collar_goal = v.angle()
		r.wait = .025 if turn else 0.0
		r.throw = v
		r.stick_v = Vector2.ZERO
		r.hold = 0.0
		r.passed = 0
		if turn:
			sound("duel_collar", -4.0, 0, rng.randf_range(.95, 1.05))
		(r.rounds as Array).append({"t": 0.0})
	else:
		var goal: float = v.angle()
		var off: float = angle_difference(float(r.ang), goal)
		if absf(off) < .05:
			# Already on that stop: it is wound back a little and thrown at it again.
			r.ang = goal - (signf(float(r.sense)) if float(r.sense) != 0.0 else 1.0) * .5
			off = angle_difference(float(r.ang), goal)
		r.goal = goal
		r.sense = signf(off)
		r.spin = float(r.sense) * 6.0
		r.home = 0.0
	if complete:
		r.armed = true

func rig_wrong(p: Dictionary) -> void:
	# A wrong key: the left's rounds are thrown out of the breech, the right's dial slips back to zero.
	var r: Dictionary = p.rig
	r.jolt = 1.0
	r.jolt_dir = Vector2.from_angle(rng.randf() * TAU)
	r.armed = false
	if int(p.side) == 0:
		r.throw = Vector2.ZERO
		r.hold = 0.0
	else:
		r.home = .12
	sound("duel_eject" if int(p.side) == 0 else "lever_slip", -2.0 if int(p.side) == 0 else -6.0, int(p.side))

func slam(p: Dictionary, where: Vector2, v: Vector2) -> void:
	# It hits the stop: the console jumps, sparks come off the stop.
	var r: Dictionary = p.rig
	r.jolt = 1.0
	r.jolt_dir = v
	r.stop = v
	r.stop_t = 1.0
	for i in range(7):
		sparks.append({"pos": where, "vel": Vector2.from_angle(v.angle() + PI + rng.randf_range(-1.3, 1.3)) * rng.randf_range(120, 320), "age": 0.0, "life": rng.randf_range(.15, .35), "side": int(p.side)})
	if int(p.side) == 0:
		sound("duel_stick", -3.0, 0, rng.randf_range(.97, 1.05))
	else:
		sound("duel_dial", -3.0, 1, rng.randf_range(.97, 1.05))

func run_rig(p: Dictionary, dt: float) -> void:
	# Stiff springs: stepped finely so a long frame (or a sped-up test) cannot blow them up.
	var steps: int = maxi(1, ceili(dt * 240.0))
	for i in range(steps):
		rig_step(p, dt / steps)

func rig_step(p: Dictionary, dt: float) -> void:
	var r: Dictionary = p.rig
	var side: int = p.side
	r.jolt = maxf(0.0, float(r.jolt) - dt * 7.0)
	r.stop_t = maxf(0.0, float(r.stop_t) - dt * 5.0)
	r.bolt = maxf(0.0, float(r.bolt) - dt * 3.0)
	r.ring = maxf(0.0, float(r.ring) - dt * 2.5)
	r.notch_t = maxf(0.0, float(r.notch_t) - dt * 6.0)
	# The struck keys ride down on a stiff spring and bounce back up past their seat.
	r.key_v = float(r.key_v) + (-float(r.key_y) * 1500.0 - float(r.key_v) * 22.0) * dt
	r.key_y = float(r.key_y) + float(r.key_v) * dt
	if side == 0:
		var stick: Vector2 = r.stick
		var sv: Vector2 = r.stick_v
		var thrown: Vector2 = r.throw
		var cerr: float = angle_difference(float(r.collar), float(r.collar_goal))
		r.collar_v = float(r.collar_v) + (cerr * 4000.0 - float(r.collar_v) * 90.0) * dt
		r.collar = float(r.collar) + float(r.collar_v) * dt
		if thrown != Vector2.ZERO and float(r.wait) > 0.0:
			r.wait = float(r.wait) - dt
		elif thrown != Vector2.ZERO:
			# Thrown: it drives down the slot, knocks over the slot's two detents, and slams into the stop.
			if sv.dot(thrown) < 600.0:
				sv = thrown * 600.0
			sv += thrown * 14000.0 * dt
			stick += sv * dt
			var across: Vector2 = thrown.orthogonal()
			stick -= across * stick.dot(across) * minf(1.0, dt * 30.0)
			var gone: float = stick.dot(thrown)
			if int(r.passed) < DETENTS.size() and gone >= DETENTS[int(r.passed)]:
				r.passed = int(r.passed) + 1
				sv *= .72
				r.notch_t = 1.0
				for sgn in [-1.0, 1.0]:
					sparks.append({"pos": rig_world(0, thrown * gone + across * 7.0 * sgn), "vel": (across * sgn * 220.0 - thrown * 60.0).rotated(rng.randf_range(-.5, .5)), "age": 0.0, "life": .15, "side": 0})
				sound("duel_notch", -3.0, 0, rng.randf_range(.95, 1.08) + .08 * int(r.passed))
			if gone >= GATE:
				stick = thrown * GATE
				sv = -thrown * 90.0
				r.throw = Vector2.ZERO
				r.hold = .05
				slam(p, rig_world(0, thrown * (GATE + 6.0)), thrown)
		else:
			# Let go: held a moment against the stop, then the spring hauls it back to the middle.
			r.hold = maxf(0.0, float(r.hold) - dt)
			if float(r.hold) <= 0.0:
				sv += (-stick * 700.0 - sv * 32.0) * dt
			else:
				sv *= maxf(0.0, 1.0 - 10.0 * dt)
			stick += sv * dt
		r.stick = stick
		r.stick_v = sv
		# Each slot's sprung flap: pushed aside by the stick going through, snapping shut behind it.
		var flaps: Array = r.flaps
		var dirs: Array = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		for i in range(4):
			var goal: float = 1.0 if stick.dot(dirs[i]) > 5.0 else 0.0
			var was: float = flaps[i]
			flaps[i] = move_toward(was, goal, dt * (30.0 if goal > was else 14.0))
			if was > .3 and float(flaps[i]) <= .3 and goal == 0.0:
				sound("duel_flap", -4.0, 0, rng.randf_range(.95, 1.1))
		# Rounds slide down into the breech; the bolt slams home behind the last of a finished string.
		var rounds: Array = r.rounds
		for i in range(rounds.size()):
			var rd: Dictionary = rounds[i]
			if float(rd.t) < 1.0:
				rd.t = minf(1.0, float(rd.t) + dt * 14.0)
				if float(rd.t) >= 1.0:
					sound("duel_round", -2.0, 0, 1.0 + .03 * i)
		if bool(r.armed):
			if rounds.is_empty() or float(rounds[-1].t) >= 1.0:
				fire_breech(p)
		elif rounds.size() > (p.typed as Array).size():
			eject(p, rounds.size() - (p.typed as Array).size())
	else:
		var ang: float = r.ang
		var spin: float = r.spin
		if float(r.sense) != 0.0:
			# Whipped round under its own weight until it hits the stop, and bounces off it.
			spin += float(r.sense) * 900.0 * dt
			ang += spin * dt
			var left: float = angle_difference(ang, float(r.goal))
			if signf(left) != float(r.sense) or absf(left) < .002:
				ang = float(r.goal)
				spin = -spin * .16
				r.sense = 0.0
				var v := Vector2.from_angle(float(r.goal))
				slam(p, rig_world(1, Vector2(0.0, 20.0) + v * 64.0), v)
				if bool(r.armed):
					# The string done: the lock rings home and the dial is wound back to zero.
					r.armed = false
					r.ring = 1.0
					r.home = .14
					sound("duel_lock", -2.0, 1)
		else:
			var err: float = angle_difference(float(r.goal), ang)
			spin += (-500.0 * err - 36.0 * spin) * dt
			ang += spin * dt
			if float(r.home) > 0.0:
				r.home = float(r.home) - dt
				if float(r.home) <= 0.0:
					r.goal = -PI * .5
					var off: float = angle_difference(ang, float(r.goal))
					if absf(off) > .05:
						r.sense = signf(off)
						spin = float(r.sense) * 4.0
						sound("duel_ratchet", -2.0, 1)
		r.ang = ang
		r.spin = spin

func fire_breech(p: Dictionary) -> void:
	# The bolt slams home, the string's rounds go and their cases are thrown out.
	var r: Dictionary = p.rig
	var rounds: Array = r.rounds
	var ch: Vector2 = breech_at()
	r.armed = false
	r.bolt = 1.0
	r.jolt = 1.0
	r.jolt_dir = Vector2.RIGHT
	for i in range(rounds.size()):
		debris.append({"pos": rig_world(0, Vector2(-53.0 + i * 15.0, 102.0)), "vel": Vector2(rng.randf_range(20, 140), -rng.randf_range(200, 320)), "age": 0.0, "life": 1.2, "side": 0})
	rounds.clear()
	boom(rig_world(0, Vector2(96.0, 108.0)), 22.0, .25, 0)
	sound("duel_breech", -2.0, 0)

func eject(p: Dictionary, n: int) -> void:
	# Thrown out unfired: the rounds of a broken string pop out of the breech.
	var rounds: Array = p.rig.rounds
	var ch: Vector2 = breech_at()
	for i in range(n):
		var k: int = rounds.size() - 1
		debris.append({"pos": rig_world(0, Vector2(-53.0 + k * 15.0, 102.0)), "vel": Vector2(rng.randf_range(-120, 120), -rng.randf_range(180, 300)), "age": 0.0, "life": 1.2, "side": 0})
		rounds.pop_back()

# --- the computer ---

func run_bot(p: Dictionary, dt: float) -> void:
	var b: Dictionary = p.bot
	b.next = float(b.next) - dt
	if float(b.next) > 0.0 or not can_key(p):
		return
	var plan: Array = b.plan
	if plan.is_empty():
		plan = choose(p)
		b.plan = plan
		if plan.is_empty():
			b.next = .2
			return
	var way: int = int(plan.pop_front())
	if rng.randf() < float(b.err):
		way = (way + 1 + rng.randi() % 3) % 4
	key(p.side, way)
	b.next = rng.randf_range(.75, 1.3) / float(b.speed)

func choose(p: Dictionary) -> Array:
	var b: Dictionary = p.bot
	# Something on its way in, seen for long enough: key the intercept slot.
	if slot_ready(p) and rng.randf() < float(b.guard):
		var foe: Dictionary = players[1 - int(p.side)]
		var wanted: bool = slot_of(p) == "flak" and float(foe.wing.t) > float(b.react) * .5
		for t in threats:
			if int(t.side) == int(p.side) and not bool(t.get("hidden", false)) and not bool(t.done) and float(t.age) > float(b.react) and (float(t.dmg) >= 40.0 or str(t.kind) in ["emp", "drone"]):
				wanted = true
		if wanted:
			return SUPPORTS[slot_of(p)].code.duplicate()
	var options: Array[int] = []
	for which in range(2):
		if str(p.cards[which]) != "" and cooling(p, which) <= 0.0:
			options.append(which)
	if options.is_empty():
		return []
	return code_of(p, options[rng.randi() % options.size()]).duplicate()

# --- sounds ---

func sound(key_name: String, volume: float, side: int, pitch: float = 1.0) -> void:
	var pan: float = -1.0 if side < 0 else (.18 if side == 0 else .82)
	game.audio.sfx(key_name, game.audio.LEVEL.ui + volume, pitch, true, pan)

# --- drawing ---

func show_keys(side: int) -> void:
	var p: Dictionary = players[side] if players.size() > side else {}
	var live: bool = (state in ["live", "count"] or (state == "codex" and side == 1)) and not p.is_empty()
	for which in range(3):
		var node: Node2D = key_nodes[side][which]
		var c: Array = code_of(p, which) if live else []
		node.visible = live and not c.is_empty() and not paused
		if not node.visible:
			continue
		var typed: Array = p.typed
		var fits: bool = typed.size() <= c.size() and c.slice(0, typed.size()) == typed
		var ready: bool = (which < 2 and cooling(p, which) <= 0.0) or (which == 2 and slot_ready(p))
		var mat: ShaderMaterial = node.material
		var ways := PackedVector2Array()
		for way in c:
			ways.append([Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT][int(way)])
		node.position = hud_xf(Vector2(CORE_X[side], CARD_Y[which] if which < 2 else SLOT_Y) + Vector2(0.0, 18.0 + (float(p.rig.key_y) * .6 if fits else 0.0)))
		node.scale = Vector2.ONE * KEY_SCALE / (1.0 + cam_z)
		mat.set_shader_parameter("stamp", float(side))
		mat.set_shader_parameter("time", clock)
		mat.set_shader_parameter("ways", ways)
		mat.set_shader_parameter("code_length", c.size())
		mat.set_shader_parameter("done", typed.size() if fits else 0)
		mat.set_shader_parameter("press", float(p.press) if fits else 0.0)
		mat.set_shader_parameter("wrong", float(p.shake))
		mat.set_shader_parameter("gap", KEY_GAP / KEY_SCALE)
		mat.set_shader_parameter("gold", 0.0)
		mat.set_shader_parameter("red", 1.0 if which < 2 and not (p.jammed[which] as Array).is_empty() else 0.0)
		var fade: float = 1.0 if fits or typed.is_empty() else .35
		if not ready or state != "live" or float(p.lock) > 0.0:
			fade = .3
		mat.set_shader_parameter("keys_fade", fade)

func text(ci: CanvasItem, at: Vector2, s: String, px: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER, width: float = -1.0) -> void:
	var w: float = game.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x: float = at.x - (w * .5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	ci.draw_string(game.font, Vector2(x, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, width, px, col)

func hexagon(c: Vector2, r: float, turn: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		pts.append(c + Vector2.from_angle(turn + TAU * i / 6.0) * r)
	return pts

func draw_stage() -> void:
	var ci: CanvasItem = stage
	var jolt := Vector2(sin(clock * 61.0), cos(clock * 47.0)) * shake * 7.0
	ci.draw_set_transform(jolt)
	ci.draw_rect(Rect2(Vector2(-400, -300), BASE + Vector2(800, 600)), BG)
	# Each half takes its side's colour, faintly, fading out towards the middle.
	for side in range(2):
		var edge: float = 0.0 if side == 0 else BASE.x
		var mid: float = BASE.x * .5
		var faint := Color(tone(side), .05)
		var clear := Color(tone(side), 0.0)
		ci.draw_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(mid, 0), Vector2(mid, GROUND), Vector2(edge, GROUND)]), PackedColorArray([faint, clear, clear, faint]))
		ci.draw_polygon(PackedVector2Array([Vector2(CORE_X[side] - 260, GROUND), Vector2(CORE_X[side] + 260, GROUND), Vector2(CORE_X[side] + 180, GROUND + 60), Vector2(CORE_X[side] - 180, GROUND + 60)]), PackedColorArray([Color(tone(side), .07), Color(tone(side), .07), clear, clear]))
	draw_backdrop(ci, jolt)
	# The field: a faint grid, the ground with some depth to it, and the no man's land between the fronts.
	for i in range(17):
		var x: float = 100.0 * i
		ci.draw_line(Vector2(x, 0), Vector2(x, GROUND), Color(1, 1, 1, .012), 1.0)
	for j in range(7):
		ci.draw_line(Vector2(0, 100.0 * j), Vector2(BASE.x, 100.0 * j), Color(1, 1, 1, .012), 1.0)
	ci.draw_polygon(PackedVector2Array([Vector2(-400, GROUND), Vector2(BASE.x + 400, GROUND), Vector2(BASE.x + 400, GROUND + 300), Vector2(-400, GROUND + 300)]), PackedColorArray([Color(.07, .07, .075), Color(.07, .07, .075), Color(.02, .02, .02), Color(.02, .02, .02)]))
	for i in range(40):
		# Rubble along the surface.
		var rx: float = fposmod(i * 97.3, BASE.x + 200.0) - 100.0
		var rw: float = 6.0 + fposmod(i * 13.7, 18.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(rx, GROUND + 1), Vector2(rx + rw * .3, GROUND - 3.0 - fposmod(i * 5.1, 4.0)), Vector2(rx + rw, GROUND + 1)]), Color(.1, .1, .11))
	ci.draw_line(Vector2(-400, GROUND), Vector2(BASE.x + 400, GROUND), Color(1, 1, 1, .25), 1.5)
	for x in range(int(front_x(0)) + 40, int(front_x(1)) - 40, 14):
		ci.draw_line(Vector2(x, GROUND + 8), Vector2(x + 6, GROUND + 8), Color(1, 1, 1, .12), 1.0)
	ci.draw_line(Vector2(BASE.x * .5, 120), Vector2(BASE.x * .5, GROUND), Color(1, 1, 1, .06), 1.0)
	if players.is_empty():
		return
	draw_ruin(ci, jolt)
	for sc in scorches:
		var u: float = float(sc.age) / float(sc.life)
		var rr: float = float(sc.r)
		ci.draw_set_transform(jolt + Vector2(sc.pos), 0.0, Vector2(1.0, .22))
		ci.draw_circle(Vector2.ZERO, rr, Color(0, 0, 0, .55 * (1.0 - u)))
		ci.draw_arc(Vector2.ZERO, rr * .8, 0.0, TAU, 32, Color(HOT, .25 * (1.0 - u) * (1.0 - u)), 3.0, true)
	ci.draw_set_transform(jolt)
	for side in range(2):
		draw_pad(ci, players[side])
	for side in range(2):
		draw_core(ci, side)
	if state not in ["lobby", "pick", "codex"]:
		for side in range(2):
			draw_rig(ci, players[side])
	for tu in turrets:
		if float(tu.get("drop", 0.0)) > 0.0:
			draw_pod(ci, tu)
			continue
		match str(tu.get("type", "gun")):
			"mortar":
				draw_mortar(ci, tu)
			"arc":
				draw_arc_tower(ci, tu)
			_:
				draw_turret(ci, tu)
	for t in threats:
		draw_threat(ci, t)
	for side in range(2):
		draw_wing(ci, players[side])
	for d in debris:
		var a: float = 1.0 - float(d.age) / float(d.life)
		if bool(d.get("plate", false)):
			var f := Vector2.from_angle(float(d.rot)) * float(d.len) * .5
			ci.draw_line(Vector2(d.pos) - f, Vector2(d.pos) + f, Color(tone(int(d.side)).lerp(Color.WHITE, .2), .9), float(d.wide), true)
			continue
		var size: float = 7.0 if bool(d.get("big", false)) else 4.0
		var colr: Color = Color(.32, .28, .24, a) if bool(d.get("dirt", false)) else Color(INK.lerp(tone(int(d.side)), .5), a)
		ci.draw_rect(Rect2(Vector2(d.pos) - Vector2.ONE * size * .5, Vector2.ONE * size), colr)
	for c in confetti:
		var f := Vector2.from_angle(float(c.rot))
		var flip: float = absf(sin(float(c.rot) * 1.7))
		var pts := PackedVector2Array([Vector2(c.pos) + f * 5.0 + f.orthogonal() * 2.5 * flip, Vector2(c.pos) - f * 5.0 + f.orthogonal() * 2.5 * flip, Vector2(c.pos) - f * 5.0 - f.orthogonal() * 2.5 * flip, Vector2(c.pos) + f * 5.0 - f.orthogonal() * 2.5 * flip])
		ci.draw_colored_polygon(pts, Color(c.col, 1.0 - smoothstep(.75, 1.0, float(c.age) / float(c.life))))
	if state in ["gap", "over"] and round_winner >= 0:
		# The beaten half drawn back into the dark.
		var lose: int = 1 - round_winner
		var dim: float = (.5 if state == "over" else .28) * ease_out(minf(1.0, show_t / .8))
		ci.draw_rect(Rect2(Vector2(0.0 if lose == 0 else BASE.x * .5, -300.0), Vector2(BASE.x * .5, BASE.y + 600.0)), Color(0, 0, 0, dim))
	# An orbital round on its way: the sky over the half it is aimed at goes dark.
	for t in threats:
		if str(t.kind) == "shell" and float(t.age) < float(t.warn) + float(t.fall):
			var k: float = clampf(float(t.age) / float(t.warn), 0.0, 1.0)
			var x0: float = 0.0 if int(t.side) == 0 else BASE.x * .5
			ci.draw_rect(Rect2(Vector2(x0, -300.0), Vector2(BASE.x * .5, GROUND + 300.0)), Color(0, 0, 0, .45 * k * k))
	if state == "lobby":
		for side in range(2):
			var dim: float = .3 * float(focus[1 - side])
			if dim > .01:
				ci.draw_rect(Rect2(Vector2(0.0 if side == 0 else BASE.x * .5, -300.0), Vector2(BASE.x * .5, BASE.y + 600.0)), Color(0, 0, 0, dim))
	ci.draw_set_transform(Vector2.ZERO)

func draw_core(ci: CanvasItem, side: int) -> void:
	var p: Dictionary = players[side]
	var c := Vector2(CORE_X[side], CORE_Y) + Vector2(p.flinch_dir) * float(p.flinch) * 4.0
	var squash: float = 1.0 + float(p.squash)
	var white: float = p.white
	var grey: float = 0.0
	if state in ["gap", "over"] and round_winner >= 0:
		var e: float = ease_out(minf(1.0, show_t / .8))
		var big: bool = state == "over"
		if side == round_winner:
			# Shown off: lifted, swelled, its rings racing.
			c += Vector2(0.0, -(46.0 if big else 20.0) * e)
			squash *= 1.0 + ((.4 if big else .16) + .05 * sin(clock * 4.0)) * e
		else:
			# Beaten: sunk, gone grey, guttering.
			c += Vector2(0.0, (24.0 if big else 6.0) * e)
			grey = (.85 if big else .5) * e
			if rng.randf() < .15 * e:
				white = 0.0
				squash *= .96
	if float(p.white_t) > 0.0 and float(p.white_t) < .1 and not (float(p.white_t) > .04 and float(p.white_t) < .06):
		# Struck: for a few frames the whole core is a solid white silhouette, and it blinks once.
		for j in range(4):
			draw_ring(ci, p, c, j, squash, Color.WHITE, 3.0 if j == 0 else 2.4, false)
		ci.draw_colored_polygon(hexagon(c, 30.0 * squash, 0.0), Color.WHITE)
		ci.draw_line(c + Vector2(0, 30), Vector2(c.x, GROUND), Color.WHITE, 3.0)
		return
	var col: Color = tone(side).lerp(Color(.3, .3, .3), grey)
	var life: float = float(p.hp) / CORE_HP
	var hit: float = float(p.hit_flash)
	# Past a quarter it gutters: now and then the whole thing browns out for a frame or two.
	var lit: float = 1.0
	if life < .25 and fposmod(sin(floorf(clock * 24.0) * 12.9898 + side) * 43758.5453, 1.0) < .16 + .3 * (1.0 - life / .25):
		lit = .35
	ci.draw_line(c + Vector2(0, 30), Vector2(c.x, GROUND), Color(col, .35), 2.0)
	for j in range(4):
		draw_ring(ci, p, c, j, squash, Color(col.lerp(Color.WHITE, hit), (.55 - j * .1) * (.5 + .5 * life) * lit), 2.0 if j == 0 else 1.3, true)
	var body: Color = Color(col.lerp(HOT, 1.0 - life).lerp(Color.WHITE, white), (.9 + .1 * white) * lit)
	if int(p.stage) == 0:
		ci.draw_colored_polygon(hexagon(c, 22.0 * squash, 0.0), body)
		ci.draw_colored_polygon(hexagon(c, 10.0 * squash, 0.0), Color(1, 1, 1, .7 + .3 * hit))
	else:
		# Broken open: behind the plates still on it, the works turning — a toothed wheel, the feeds
		# running out from it, the hub flickering.
		var hexa: PackedVector2Array = hexagon(c, 22.0 * squash, 0.0)
		ci.draw_colored_polygon(hexa, Color(.03, .03, .035, 1.0))
		ci.draw_colored_polygon(hexa, Color(col, .14 * lit))
		var gear := PackedVector2Array()
		for i in range(24):
			var a: float = clock * 2.2 + TAU * i / 24.0
			gear.append(c + Vector2.from_angle(a) * (16.5 if i % 3 == 0 else 13.0) * squash)
		gear.append(gear[0])
		ci.draw_polyline(gear, Color(col.lerp(Color.WHITE, .35), .95 * lit), 2.0, true)
		for i in range(3):
			var a2: float = TAU * i / 3.0 + .5
			var pulse: float = .4 + .6 * absf(sin(clock * 5.0 + i * 2.1))
			ci.draw_line(c + Vector2.from_angle(a2) * 5.0, c + Vector2.from_angle(a2) * 20.0 * squash, Color(col.lerp(Color.WHITE, .4), .9 * pulse * lit), 2.2, true)
		ci.draw_circle(c, 4.5 * squash, Color(1, 1, 1, (.5 + .5 * absf(sin(clock * 9.0))) * lit))
		var off: Array = PLATES_OFF[0] + (PLATES_OFF[1] if int(p.stage) >= 2 else [])
		for k in range(6):
			if k in off:
				continue
			ci.draw_colored_polygon(PackedVector2Array([c, hexa[k], hexa[(k + 1) % 6]]), body)
			ci.draw_line(hexa[k], hexa[(k + 1) % 6], Color(1, 1, 1, .25 * lit), 1.0, true)
		for k in off:
			# The torn edges of the plates gone.
			ci.draw_line(c.lerp(hexa[k], .55), hexa[k], Color(HOT, .55 * lit), 1.0, true)
	# Cracks open across it as it is worn down.
	var cracks: int = int((1.0 - life) * 7.0)
	for i in range(cracks):
		var a: float = i * 2.39 + side
		ci.draw_line(c + Vector2.from_angle(a) * 8.0, c + Vector2.from_angle(a + .3) * (26.0 + i * 5.0), Color(BG, .9), 1.6, true)
	if float(p.lock) > 0.0:
		for i in range(5):
			var a: float = clock * 9.0 + i * 1.3
			ci.draw_arc(c, 58.0 + i * 4.0, a, a + .6, 6, Color(ICE if side == 0 else AMBER, .5), 1.2, true)

func draw_ring(ci: CanvasItem, p: Dictionary, c: Vector2, j: int, squash: float, colr: Color, width: float, torn: bool) -> void:
	# One of a core's rings, drawn edge by edge: the edges it has shed are gaps, and an edge left hanging
	# beside a gap sags at its loose end and flickers.
	var pts: PackedVector2Array = hexagon(c, (30.0 + j * 18.0) * squash, ring_turn(p, j))
	for e in range(6):
		if edge_gone(p, j, e):
			continue
		var a: Vector2 = pts[e]
		var b: Vector2 = pts[(e + 1) % 6]
		var cc: Color = colr
		if torn:
			var before: bool = edge_gone(p, j, (e + 5) % 6)
			var after: bool = edge_gone(p, j, (e + 1) % 6)
			if before or after:
				var sag: Vector2 = Vector2(0.0, 3.0 + 1.5 * sin(clock * 7.0 + e))
				if before:
					a += sag
				if after:
					b += sag
				cc = Color(colr, colr.a * (.55 + .45 * absf(sin(clock * 13.0 + e * 1.7 + j))))
		ci.draw_line(a, b, cc, width, true)

func draw_turret(ci: CanvasItem, tu: Dictionary) -> void:
	# A coilgun emplacement: it digs its legs in, rises on its mast and runs its twin barrels out.
	var col: Color = tone(int(tu.side))
	var rise: float = tu.rise
	var g := Vector2(float(tu.pos.x), GROUND)
	var legs: float = smoothstep(0.0, .4, rise)
	var up: float = smoothstep(.25, .7, rise)
	var ext: float = smoothstep(.8, 1.0, rise)
	var sink: float = (1.0 - up) * 16.0
	var seen: float = smoothstep(0.0, .2, rise)
	var dark := Color(.08, .08, .08, seen)
	var edge := Color(col, .9 * seen)
	var left: float = clampf(float(tu.life) / TURRET_LIFE, 0.0, 1.0)
	ci.draw_line(g + TS * Vector2(-14, 8), g + TS * Vector2(-14 + 28 * left, 8), Color(col, .6), 2.0)
	for sgn in [-1.0, 1.0]:
		var hinge := g + TS * Vector2(sgn * 12.0, -9.0 + sink)
		var a: float = lerp_angle(-PI * .5, .5 if sgn > 0.0 else PI - .5, legs)
		var foot: Vector2 = hinge + Vector2.from_angle(a) * 17.0 * TS
		ci.draw_line(hinge, foot, Color(.2, .2, .2, seen), 4.0, true)
		ci.draw_line(hinge, foot, Color(col, .6 * seen), 1.2, true)
		if legs > .9:
			ci.draw_line(foot + Vector2(-4, 0), foot + Vector2(4, 0), edge, 2.0)
	var housing := PackedVector2Array([g + TS * Vector2(-18, -2 + sink), g + TS * Vector2(18, -2 + sink), g + TS * Vector2(13, -17 + sink), g + TS * Vector2(-13, -17 + sink)])
	ci.draw_colored_polygon(housing, dark)
	housing.append(housing[0])
	ci.draw_polyline(housing, edge, 1.4, true)
	ci.draw_line(g + TS * Vector2(-14, -9 + sink), g + TS * Vector2(14, -9 + sink), Color(col, .35 * seen), 1.0)
	var pivot: Vector2 = turret_pivot(tu)
	ci.draw_line(g + TS * Vector2(0, -17 + sink), pivot, Color(.2, .2, .2, seen), 5.0)
	ci.draw_line(g + TS * Vector2(-2.5, -17 + sink), pivot + Vector2(-2.5, 0), Color(col, .4 * seen), 1.0)
	ci.draw_line(g + TS * Vector2(2.5, -17 + sink), pivot + Vector2(2.5, 0), Color(col, .4 * seen), 1.0)
	# The drum behind, the twin coil barrels in front, the sensor eye on top.
	var drum: Vector2 = turret_point(tu, Vector2(-12.0, 1.0))
	ci.draw_circle(drum, 8.0, dark)
	ci.draw_arc(drum, 8.0, 0.0, TAU, 20, Color(col, .6 * seen), 1.2, true)
	for i in range(3):
		var a: float = float(tu.shots) * .7 + i * TAU / 3.0
		ci.draw_line(drum, drum + Vector2.from_angle(a) * 6.0, Color(col, .5 * seen), 1.0, true)
	for i in range(2):
		var y: float = 2.2 if i == 0 else -2.2
		var back: float = float(tu.recoil) * 6.0 if int(tu.barrel) == i else 0.0
		var end: float = 13.0 + 24.0 * ext - back
		ci.draw_line(turret_point(tu, Vector2(12, y)), turret_point(tu, Vector2(end, y)), Color(.75, .75, .72, seen), 2.4, true)
		var cx: float = 16.0
		while cx < end - 3.0:
			ci.draw_line(turret_point(tu, Vector2(cx, y - 2.0)), turret_point(tu, Vector2(cx, y + 2.0)), Color(col, .8 * seen), 1.0, true)
			cx += 4.5
		ci.draw_line(turret_point(tu, Vector2(end, y - 1.8)), turret_point(tu, Vector2(end, y + 1.8)), Color(INK, seen), 2.0)
	var head := PackedVector2Array()
	for l in TURRET_HEAD:
		head.append(turret_point(tu, l))
	ci.draw_colored_polygon(head, dark)
	head.append(head[0])
	ci.draw_polyline(head, edge, 1.5, true)
	ci.draw_line(turret_point(tu, Vector2(-8, 0)), turret_point(tu, Vector2(9, 0)), Color(col, .3 * seen), 1.0, true)
	ci.draw_circle(turret_point(tu, Vector2(6, 3.2)), 2.2, Color(col.lerp(Color.WHITE, .5), seen))

func pod_at(tu: Dictionary) -> Vector2:
	var k: float = 1.0 - float(tu.drop) / DROP_TIME
	return Vector2(float(tu.pos.x), lerpf(-80.0, GROUND - 16.0, k * k))

func draw_pod(ci: CanvasItem, tu: Dictionary) -> void:
	# A drop pod coming down hard: a blunt capsule, fins, its side's stripe.
	var col: Color = tone(int(tu.side))
	var at: Vector2 = pod_at(tu)
	var body := PackedVector2Array([at + Vector2(-9, -22), at + Vector2(9, -22), at + Vector2(12, 8), at + Vector2(0, 16), at + Vector2(-12, 8)])
	ci.draw_colored_polygon(body, Color(.09, .09, .09))
	body.append(body[0])
	ci.draw_polyline(body, Color(col), 1.4, true)
	ci.draw_line(at + Vector2(-10, -4), at + Vector2(10, -4), Color(col, .8), 2.0)
	for sgn in [-1.0, 1.0]:
		ci.draw_line(at + Vector2(sgn * 9, -20), at + Vector2(sgn * 15, -28), Color(col, .8), 1.4, true)

func draw_mortar(ci: CanvasItem, tu: Dictionary) -> void:
	# A squat mortar: a base plate dug in, a bipod, the tube raised at sixty degrees towards them.
	var col: Color = tone(int(tu.side))
	var dir: float = 1.0 if int(tu.side) == 0 else -1.0
	var rise: float = tu.rise
	var seen: float = smoothstep(0.0, .2, rise)
	var g := Vector2(float(tu.pos.x), GROUND)
	var dark := Color(.08, .08, .08, seen)
	var edge := Color(col, .9 * seen)
	var left: float = clampf(float(tu.life) / float(tu.get("full", 16.0)), 0.0, 1.0)
	ci.draw_line(g + Vector2(-14, 8), g + Vector2(-14 + 28 * left, 8), Color(col, .6), 2.0)
	var plate := PackedVector2Array([g + TS * Vector2(-22, 0), g + TS * Vector2(22, 0), g + TS * Vector2(16, -8), g + TS * Vector2(-16, -8)])
	ci.draw_colored_polygon(plate, dark)
	plate.append(plate[0])
	ci.draw_polyline(plate, edge, 1.4, true)
	var muzzle: Vector2 = mortar_muzzle(tu)
	var breech: Vector2 = g + TS * Vector2(-dir * 6.0, -14.0)
	var mid: Vector2 = breech.lerp(muzzle, .55)
	ci.draw_line(mid, g + TS * Vector2(dir * 16.0, 0.0), Color(.2, .2, .2, seen), 3.0, true)
	ci.draw_line(mid, g + TS * Vector2(dir * 16.0, 0.0), Color(col, .5 * seen), 1.0, true)
	ci.draw_line(breech, muzzle, Color(.14, .14, .14, seen), 8.0 * TS, true)
	ci.draw_line(breech, muzzle, edge, 1.4, true)
	var across: Vector2 = (muzzle - breech).normalized().orthogonal() * 5.0 * TS
	for k in [.3, .62, 1.0]:
		var at: Vector2 = breech.lerp(muzzle, k)
		ci.draw_line(at + across, at - across, Color(col, .7 * seen), 1.4)
	ci.draw_circle(breech, 4.0 * TS, dark)
	ci.draw_arc(breech, 4.0 * TS, 0.0, TAU, 14, edge, 1.2, true)

func draw_arc_tower(ci: CanvasItem, tu: Dictionary) -> void:
	# A tesla mast: a footing, a coil wound up the mast, the torus on top it lashes out from.
	var col: Color = tone(int(tu.side))
	var rise: float = tu.rise
	var seen: float = smoothstep(0.0, .2, rise)
	var g := Vector2(float(tu.pos.x), GROUND)
	var dark := Color(.08, .08, .08, seen)
	var edge := Color(col, .9 * seen)
	var top: Vector2 = arc_top(tu)
	var left: float = clampf(float(tu.life) / float(tu.get("full", 14.0)), 0.0, 1.0)
	ci.draw_line(g + Vector2(-14, 8), g + Vector2(-14 + 28 * left, 8), Color(col, .6), 2.0)
	var foot := PackedVector2Array([g + TS * Vector2(-16, 0), g + TS * Vector2(16, 0), g + TS * Vector2(9, -10), g + TS * Vector2(-9, -10)])
	ci.draw_colored_polygon(foot, dark)
	foot.append(foot[0])
	ci.draw_polyline(foot, edge, 1.4, true)
	var base: Vector2 = g + TS * Vector2(0, -10)
	ci.draw_line(base, top, Color(.15, .15, .15, seen), 6.0 * TS, true)
	var coil := PackedVector2Array()
	for i in range(17):
		var k: float = i / 16.0
		coil.append(base.lerp(top + Vector2(0, 8), k) + Vector2((4.5 if i % 2 == 0 else -4.5) * TS, 0.0))
	ci.draw_polyline(coil, Color(col, .75 * seen), 1.2, true)
	var ring := PackedVector2Array()
	for i in range(25):
		var a: float = TAU * i / 24.0
		ring.append(top + Vector2(cos(a) * 13.0, sin(a) * 4.5) * TS)
	ci.draw_polyline(ring, Color(.2, .2, .2, seen), 5.0, true)
	ci.draw_polyline(ring, edge, 1.4, true)

func draw_threat(ci: CanvasItem, t: Dictionary) -> void:
	var col: Color = tone(int(t.owner))
	match str(t.kind):
		"rocket":
			var pos: Vector2 = t.pos
			var f := Vector2(t.vel).normalized()
			var s := f.orthogonal()
			ci.draw_line(pos - f * 9.0, pos + f * 7.0, Color(INK), 3.0, true)
			ci.draw_line(pos - f * 9.0, pos - f * 13.0 + s * 3.5, Color(col), 1.4, true)
			ci.draw_line(pos - f * 9.0, pos - f * 13.0 - s * 3.5, Color(col), 1.4, true)
		"lob":
			var f := Vector2(t.vel).normalized()
			var sd := f.orthogonal()
			var pos: Vector2 = t.pos
			ci.draw_colored_polygon(PackedVector2Array([pos + f * 8.0, pos + sd * 4.0, pos - f * 6.0 + sd * 4.0, pos - f * 6.0 - sd * 4.0, pos - sd * 4.0]), Color(INK))
			ci.draw_line(pos - f * 6.0, pos - f * 11.0 + sd * 5.0, Color(col), 1.6, true)
			ci.draw_line(pos - f * 6.0, pos - f * 11.0 - sd * 5.0, Color(col), 1.6, true)
		"shell", "emp", "barrage", "walk":
			var warn: float = float(t.warn)
			if float(t.age) < warn and not bool(t.get("hidden", false)):
				# The warning on the ground: a reticle closing in, brackets turning, the seconds left.
				var k: float = float(t.age) / warn
				var at := Vector2(t.at)
				var r: float = (float(t.r) if str(t.kind) != "walk" else 60.0) * (1.5 - .5 * k)
				var blink: float = .5 + .5 * sin(clock * (10.0 + 16.0 * k))
				ci.draw_arc(at, r, 0.0, TAU, 56, Color(HOT, .3 + .4 * blink), 1.4, true)
				ci.draw_arc(at, r * .55, 0.0, TAU, 40, Color(HOT, .2 + .2 * blink), 1.0, true)
				for i in range(4):
					var a: float = i * PI * .5 + clock * 1.6
					ci.draw_arc(at, r + 9.0, a - .22, a + .22, 8, Color(HOT, .85), 2.4, true)
				text(ci, at + Vector2(0, -r - 18.0), "%.1f" % (warn - float(t.age)), 15, Color(HOT, .95))
		"bomb":
			var pos: Vector2 = t.pos
			var heavy: bool = bool(t.get("heavy", false))
			if bool(t.get("stuck", false)):
				# Half buried, nose down, its tail and fins standing out of the ground.
				var f := Vector2.from_angle(float(t.angle))
				var sd := f.orthogonal()
				var tail: Vector2 = pos - f * 30.0
				ci.draw_colored_polygon(PackedVector2Array([pos + sd * 7.0, tail + sd * 8.0, tail - f * 6.0, tail - sd * 8.0, pos - sd * 7.0]), Color(INK))
				ci.draw_line(tail, tail - f * 18.0 + sd * 13.0, Color(col), 3.0, true)
				ci.draw_line(tail, tail - f * 18.0 - sd * 13.0, Color(col), 3.0, true)
				ci.draw_line(pos + sd * 7.5 - f * 10.0, pos - sd * 7.5 - f * 10.0, Color(HOT), 3.0, true)
				ci.draw_rect(Rect2(Vector2(pos.x - 26.0, GROUND - 2.0), Vector2(52.0, 10.0)), Color(.05, .05, .05))
				return
			var big: float = 2.6 if heavy else (1.45 if bool(t.get("cluster", false)) else (.55 if bool(t.get("mini", false)) else 1.0))
			var f := Vector2(t.vel).normalized()
			var s := f.orthogonal()
			# A finned bomb along its line of flight: the body, a nose, the tail fins spread.
			var body := PackedVector2Array([pos + f * 9.0 * big, pos + f * 4.0 * big + s * 3.0 * big, pos - f * 6.0 * big + s * 3.0 * big, pos - f * 6.0 * big - s * 3.0 * big, pos + f * 4.0 * big - s * 3.0 * big])
			ci.draw_colored_polygon(body, Color(HOT) if bool(t.get("napalm", false)) else Color(INK))
			if bool(t.get("cluster", false)):
				for k in [-1.0, 2.0]:
					ci.draw_line(pos + f * k * big + s * 3.0 * big, pos + f * k * big - s * 3.0 * big, Color(col), 1.4, true)
			ci.draw_line(pos - f * 6.0 * big, pos - f * 11.0 * big + s * 5.0 * big, Color(col), 1.6 * big, true)
			ci.draw_line(pos - f * 6.0 * big, pos - f * 11.0 * big - s * 5.0 * big, Color(col), 1.6 * big, true)
			if heavy:
				ci.draw_line(pos + s * 3.2 * big, pos - s * 3.2 * big, Color(HOT), 2.0, true)
		"drone":
			if float(t.age) < float(t.delay):
				return
			draw_drone(ci, t, col)

func draw_drone(ci: CanvasItem, t: Dictionary, col: Color) -> void:
	# A loitering munition: slim body, swept mid wings, a cross tail, the warhead glowing in its nose.
	var pos: Vector2 = t.pos
	var f := Vector2(t.vel).normalized() * 1.4
	var s := f.orthogonal()
	var trail: Array = t.trail
	for i in range(1, trail.size()):
		ci.draw_line(Vector2(trail[i - 1]), Vector2(trail[i]), Color(.6, .6, .6, .25 * float(i) / trail.size()), 2.0, true)
	var wing := PackedVector2Array([pos + f * 2.0 + s * 2.0, pos - f * 5.0 + s * 9.0, pos - f * 7.0 + s * 8.0, pos - f * 3.0 + s * 2.0])
	var wing2 := PackedVector2Array([pos + f * 2.0 - s * 2.0, pos - f * 5.0 - s * 9.0, pos - f * 7.0 - s * 8.0, pos - f * 3.0 - s * 2.0])
	ci.draw_colored_polygon(wing, Color(col, .85))
	ci.draw_colored_polygon(wing2, Color(col, .85))
	var body := PackedVector2Array([pos + f * 12.0, pos + f * 8.0 + s * 2.4, pos - f * 9.0 + s * 2.4, pos - f * 11.0, pos - f * 9.0 - s * 2.4, pos + f * 8.0 - s * 2.4])
	ci.draw_colored_polygon(body, Color(.11, .11, .11))
	body.append(body[0])
	ci.draw_polyline(body, Color(col), 1.3, true)
	ci.draw_line(pos - f * 9.0, pos - f * 13.0 + s * 4.0, Color(col), 1.4, true)
	ci.draw_line(pos - f * 9.0, pos - f * 13.0 - s * 4.0, Color(col), 1.4, true)
	ci.draw_circle(pos + f * 9.5, 1.8, Color(1, 1, 1, .6 + .4 * sin(clock * 14.0 + float(t.blink))))

func draw_wing(ci: CanvasItem, p: Dictionary) -> void:
	# The air wing in profile: a flat lifting body with swept fins, its engine pod swivelling under it and
	# the munitions it still carries slung beneath.
	var w: Dictionary = p.wing
	if str(w.phase) in ["gone", "away"]:
		return
	var side: int = p.side
	var col: Color = tone(side)
	var alpha: float = float(w.lift) if str(w.phase) == "lift" else 1.0
	var body := Color(.08, .08, .08, alpha)
	var edge := Color(col, alpha)
	var hull := airframe(w, HULL)
	var fin := airframe(w, FIN)
	if str(w.phase) == "down":
		ci.draw_colored_polygon(fin, Color(.1, .1, .1))
		ci.draw_colored_polygon(hull, Color(.1, .1, .1))
		return
	ci.draw_colored_polygon(fin, body)
	fin.append(fin[0])
	ci.draw_polyline(fin, Color(col, .8 * alpha), 1.2, true)
	var count: int = int(w.loaded) if str(w.phase) in ["pad", "takeoff", "lift"] else int(p.sorties)
	for i in range(mini(count, WING_SORTIES)):
		var c: Vector2 = MUNITION_AT[i]
		ci.draw_colored_polygon(airframe(w, [c + Vector2(3.2, 0), c + Vector2(2, 1.3), c + Vector2(-3, 1.3), c + Vector2(-3, -1.3), c + Vector2(2, -1.3)]), Color(col, .9 * alpha))
	ci.draw_colored_polygon(hull, body)
	hull.append(hull[0])
	ci.draw_polyline(hull, edge, 1.6, true)
	ci.draw_line(wing_point(w, Vector2(-22, 1.2)), wing_point(w, Vector2(20, .3)), Color(col, .3 * alpha), 1.0, true)
	ci.draw_line(wing_point(w, Vector2(17, 3.1)), wing_point(w, Vector2(7, 5.6)), Color(1, 1, 1, .85 * alpha), 2.0, true)
	var n: Vector2 = pod_axis(w)
	var a: Vector2 = n.orthogonal()
	var pod := airframe(w, [POD_PIVOT - n * 7.5, POD_PIVOT - n * 6.0 + a * 1.9, POD_PIVOT + n * 8.0 + a * 2.2, POD_PIVOT + n * 10.0 + a * 2.9, POD_PIVOT + n * 10.0 - a * 2.9, POD_PIVOT + n * 8.0 - a * 2.2, POD_PIVOT - n * 6.0 - a * 1.9])
	ci.draw_colored_polygon(pod, Color(.13, .13, .13, alpha))
	pod.append(pod[0])
	ci.draw_polyline(pod, edge, 1.3, true)
	ci.draw_circle(wing_point(w, POD_PIVOT), 1.6, Color(col, alpha))

func airframe(w: Dictionary, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for l in pts:
		out.append(wing_point(w, l))
	return out

func draw_munition(ci: CanvasItem, c: Vector2, dir: float, col: Color, s: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(dir * 3.2 * s, 0), c + Vector2(dir * 2.0 * s, -1.3 * s), c + Vector2(-dir * 3.0 * s, -1.3 * s), c + Vector2(-dir * 3.0 * s, 1.3 * s), c + Vector2(dir * 2.0 * s, 1.3 * s)]), col)

func rack_slot(side: int, i: int) -> Vector2:
	var dir: float = 1.0 if side == 0 else -1.0
	return Vector2(pad_x(side) - dir * 84.0, GROUND - 10.0 - 14.0 * i)

func rack_taken(p: Dictionary) -> int:
	# Munitions the loader has lifted off the rack so far this rearm.
	if str(p.wing.phase) != "pad":
		return 0 if str(p.wing.phase) == "lift" else WING_SORTIES
	var q: float = load_progress(p)
	var n: int = 0
	for i in range(WING_SORTIES):
		if q >= LOAD_START + LOAD_STEP * (i + .35):
			n = i + 1
	return n

func swing(a: Vector2, b: Vector2, k: float) -> Vector2:
	var e: float = smoothstep(0.0, 1.0, k)
	return a.lerp(b, e) + Vector2(0.0, -sin(e * PI) * 26.0)

func arm_pose(p: Dictionary) -> Dictionary:
	# Where the loader's hand is: at rest by the gantry, or fetching munitions from the rack to the wing.
	var side: int = p.side
	var dir: float = 1.0 if side == 0 else -1.0
	var rest := Vector2(pad_x(side) - dir * 30.0, GROUND - 64.0)
	var w: Dictionary = p.wing
	if str(w.phase) != "pad":
		return {"hand": rest, "carry": false}
	var q: float = load_progress(p)
	for i in range(WING_SORTIES):
		var s: float = (q - LOAD_START - LOAD_STEP * i) / LOAD_STEP
		if s < 0.0 or s >= 1.0:
			continue
		var rack: Vector2 = rack_slot(side, WING_SORTIES - 1 - i) + Vector2(0.0, -5.0)
		var mount: Vector2 = wing_point(w, MUNITION_AT[i]) + Vector2(0.0, -4.0)
		if s < .35:
			return {"hand": swing(rest, rack, s / .35), "carry": false}
		if s < .75:
			return {"hand": swing(rack, mount, (s - .35) / .4), "carry": true}
		if s < .8:
			return {"hand": mount, "carry": true}
		if s < .85:
			return {"hand": mount, "carry": false}
		return {"hand": swing(mount, rest, (s - .85) / .15), "carry": false}
	return {"hand": rest, "carry": false}

func hose(a: Vector2, b: Vector2, sag: float) -> PackedVector2Array:
	var mid: Vector2 = (a + b) * .5 + Vector2(0.0, sag)
	var pts := PackedVector2Array()
	for i in range(13):
		var t: float = i / 12.0
		pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	return pts

func fueling(p: Dictionary) -> bool:
	if str(p.wing.phase) != "pad":
		return false
	var q: float = load_progress(p)
	return q > .03 and q < .95

func draw_pad(ci: CanvasItem, p: Dictionary) -> void:
	# Out behind the core: the air wing's pad, its gantry and loader arm, munitions racked beside it.
	var side: int = p.side
	var dir: float = 1.0 if side == 0 else -1.0
	var col: Color = tone(side)
	var w: Dictionary = p.wing
	var px: float = pad_x(side)
	var tx: float = px - dir * 62.0
	var dark := Color(.07, .07, .07)
	var top: float = GROUND - 120.0
	ci.draw_line(Vector2(tx - 6, GROUND), Vector2(tx - 6, top), Color(col, .45), 1.6)
	ci.draw_line(Vector2(tx + 6, GROUND), Vector2(tx + 6, top), Color(col, .45), 1.6)
	for i in range(6):
		var y0: float = GROUND - i * 20.0
		ci.draw_line(Vector2(tx - 6, y0), Vector2(tx + 6, y0 - 20.0), Color(col, .25), 1.0)
		ci.draw_line(Vector2(tx - 6, y0 - 20.0), Vector2(tx + 6, y0 - 20.0), Color(col, .2), 1.0)
	ci.draw_rect(Rect2(Vector2(tx - 10, top - 8), Vector2(20, 8)), dark)
	ci.draw_rect(Rect2(Vector2(tx - 10, top - 8), Vector2(20, 8)), Color(col, .6), false, 1.2)
	# The rack: one munition gone for each the arm has lifted.
	var rx: float = rack_slot(side, 0).x
	ci.draw_line(Vector2(rx - 9, GROUND), Vector2(rx - 9, GROUND - 46), Color(col, .35), 1.2)
	ci.draw_line(Vector2(rx + 9, GROUND), Vector2(rx + 9, GROUND - 46), Color(col, .35), 1.2)
	for i in range(3):
		ci.draw_line(Vector2(rx - 9, GROUND - 4 - 14 * i), Vector2(rx + 9, GROUND - 4 - 14 * i), Color(col, .2), 1.0)
	var stock: int = WING_SORTIES - rack_taken(p) if str(w.phase) in ["pad", "lift"] else WING_SORTIES
	for i in range(stock):
		draw_munition(ci, rack_slot(side, i), dir, Color(col, .9), 1.6)
	# The fuel line, coupled while it is down.
	if fueling(p):
		var line := hose(Vector2(tx + dir * 6.0, GROUND - 40.0), wing_point(w, Vector2(-16, -1)), 26.0)
		ci.draw_polyline(line, Color(.2, .2, .2), 3.5, true)
		ci.draw_polyline(line, Color(col, .45), 1.0, true)
	# The deck, its landing ring, the lift doors in the middle.
	var deck := PackedVector2Array([Vector2(px - 58, GROUND), Vector2(px + 58, GROUND), Vector2(px + 50, GROUND - 8), Vector2(px - 50, GROUND - 8)])
	ci.draw_colored_polygon(deck, dark)
	deck.append(deck[0])
	ci.draw_polyline(deck, Color(col, .55), 1.4, true)
	var open: float = 0.0
	if str(w.phase) == "lift":
		open = 1.0 - smoothstep(.75, 1.0, float(w.lift))
	elif str(w.phase) == "gone" and bool(w.down):
		open = smoothstep(1.4, 2.0, float(w.t))
	if open > 0.0:
		ci.draw_rect(Rect2(Vector2(px - open * 20.0, GROUND - 9.0), Vector2(open * 40.0, 4.0)), Color(0, 0, 0))
	ci.draw_line(Vector2(px - 26 - open * 20, GROUND - 8), Vector2(px - open * 20, GROUND - 8), Color(col, .8), 2.0)
	ci.draw_line(Vector2(px + open * 20, GROUND - 8), Vector2(px + 26 + open * 20, GROUND - 8), Color(col, .8), 2.0)
	# The loader arm: two links off the gantry head, the hand carrying a munition when it has one.
	var pose: Dictionary = arm_pose(p)
	var shoulder := Vector2(tx, top - 4.0)
	var reach: Vector2 = Vector2(pose.hand) - shoulder
	var d: float = clampf(reach.length(), 8.0, 143.0)
	var base: float = reach.angle()
	var bend: float = acos(clampf(d / 144.0, -1.0, 1.0))
	var elbow: Vector2 = shoulder + Vector2.from_angle(base - dir * bend) * 72.0
	var hand: Vector2 = shoulder + reach.normalized() * d
	for link in [[shoulder, elbow], [elbow, hand]]:
		ci.draw_line(link[0], link[1], Color(.16, .16, .16), 6.0, true)
		ci.draw_line(link[0], link[1], Color(col, .6), 1.4, true)
	for joint in [shoulder, elbow]:
		ci.draw_circle(joint, 4.5, dark)
		ci.draw_arc(joint, 4.5, 0.0, TAU, 14, Color(col, .7), 1.2, true)
	ci.draw_line(hand, hand + Vector2(-4, 6), Color(col, .8), 1.6, true)
	ci.draw_line(hand, hand + Vector2(4, 6), Color(col, .8), 1.6, true)
	if bool(pose.carry):
		draw_munition(ci, hand + Vector2(0.0, 6.0), dir, Color(col, .95), WING_SCALE)

func rig_frame(ci: CanvasItem, side: int, c: Vector2) -> Vector2:
	# Draw a console at its own size around its middle: the frame's scale pivots on c.
	var jolt := Vector2(sin(clock * 61.0), cos(clock * 47.0)) * shake * 7.0
	var k: float = RIG_SCALE[side]
	ci.draw_set_transform(jolt + rig_at(side) * (1.0 - k), 0.0, Vector2.ONE * k)
	return jolt

func draw_rig(ci: CanvasItem, p: Dictionary) -> void:
	var col: Color = tone(int(p.side))
	var dark := Color(.06, .06, .06)
	var jolt: Vector2 = rig_frame(ci, int(p.side), rig_origin(p))
	if int(p.side) == 0:
		draw_stick(ci, p, rig_origin(p), col, dark)
	else:
		draw_dial(ci, p, rig_origin(p) + Vector2(0.0, 20.0), col, dark)
	ci.draw_set_transform(jolt)

func draw_stick(ci: CanvasItem, p: Dictionary, c: Vector2, col: Color, dark: Color) -> void:
	# The left's console: a heavy stick in a staged gate, and the breech it loads.
	var r: Dictionary = p.rig
	var plate := PackedVector2Array()
	for i in range(8):
		plate.append(c + Vector2.from_angle(PI / 8.0 + TAU * i / 8.0) * 54.0)
	ci.draw_colored_polygon(plate, dark)
	plate.append(plate[0])
	ci.draw_polyline(plate, Color(col, .4), 1.5, true)
	for i in range(4):
		ci.draw_circle(c + Vector2.from_angle(PI * .25 + PI * .5 * i) * 42.0, 2.6, Color(col, .35))
	for i in range(24):
		var a0: float = TAU * i / 24.0
		ci.draw_line(c + Vector2.from_angle(a0) * (46.0 if i % 3 == 0 else 48.0), c + Vector2.from_angle(a0) * 50.0, Color(col, .22), 1.0)
	var reach: float = GATE + 8.0
	var hw: float = 7.0
	var dirs: Array = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	# The gate: four slots cut through the plate, each with two detent teeth, a sprung flap at its
	# mouth and a stop at its end.
	ci.draw_circle(c, 17.0, Color(0, 0, 0))
	for i in range(4):
		var v: Vector2 = dirs[i]
		var a: Vector2 = v.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([c + a * hw, c + v * reach + a * hw, c + v * (reach + 3.0), c + v * reach - a * hw, c - a * hw]), Color(0, 0, 0))
		ci.draw_line(c + v * 15.0 + a * hw, c + v * reach + a * hw, Color(col, .3), 1.2)
		ci.draw_line(c + v * 15.0 - a * hw, c + v * reach - a * hw, Color(col, .3), 1.2)
		var here: bool = Vector2(r.throw) == v or (Vector2(r.stop) == v and float(r.stop_t) > 0.0)
		for k in range(DETENTS.size()):
			var lit: float = float(r.notch_t) if here and int(r.passed) == k + 1 else 0.0
			for sgn in [-1.0, 1.0]:
				var base: Vector2 = c + v * DETENTS[k] + a * hw * sgn
				ci.draw_colored_polygon(PackedVector2Array([base + v * 3.0, base - v * 3.0, base - a * 3.4 * sgn]), Color(col.lerp(Color.WHITE, lit), .55 + .45 * lit))
		var stop_lit: float = float(r.stop_t) if Vector2(r.stop) == v else 0.0
		var e: Vector2 = c + v * (reach - 2.0)
		ci.draw_line(e + a * 8.0, e - a * 8.0, Color(col.lerp(Color.WHITE, stop_lit), .45 + .55 * stop_lit), 3.0)
		var open: float = float(r.flaps[i])
		var hinge: Vector2 = c + v * 18.0 + a * hw
		ci.draw_line(hinge, hinge + (-a).lerp(v, open).normalized() * (hw * 2.0 - 1.0), Color(col, .8), 2.0)
		ci.draw_circle(hinge, 1.6, Color(col, .9))
	# The lock collar round the boot: it turns its gap to the slot before the stick may go.
	var collar: float = r.collar
	ci.draw_arc(c, 21.0, collar + .42, collar + TAU - .42, 40, Color(col, .65), 4.0, true)
	for sgn in [-1.0, 1.0]:
		ci.draw_line(c + Vector2.from_angle(collar + .42 * sgn) * 17.0, c + Vector2.from_angle(collar + .42 * sgn) * 25.0, Color(col), 2.0)
	ci.draw_circle(c + Vector2.from_angle(collar + PI) * 21.0, 2.2, Color(col.lerp(Color.WHITE, .4), .9))
	var knob: Vector2 = c + Vector2(r.stick)
	ci.draw_circle(c, 15.0, Color(.1, .1, .1))
	ci.draw_arc(c, 15.0, 0.0, TAU, 24, Color(col, .3), 1.0, true)
	ci.draw_arc(c, 10.0, 0.0, TAU, 20, Color(col, .2), 1.0, true)
	ci.draw_line(c, knob, Color(.2, .2, .2), 8.0, true)
	ci.draw_line(c, knob, Color(col, .5), 2.0, true)
	ci.draw_circle(knob, 13.0, Color(.12, .12, .12))
	ci.draw_arc(knob, 13.0, 0.0, TAU, 28, Color(col), 2.0, true)
	ci.draw_circle(knob + Vector2(-3.5, -3.5), 4.0, Color(1, 1, 1, .18))
	# The breech: a round down into it for every key, the bolt to slam home on the last.
	var ch: Vector2 = c + Vector2(0.0, 108.0)
	ci.draw_rect(Rect2(ch + Vector2(-66, -13), Vector2(132, 26)), dark)
	ci.draw_rect(Rect2(ch + Vector2(-66, -13), Vector2(132, 26)), Color(col, .35), false, 1.2)
	for i in range(8):
		ci.draw_line(ch + Vector2(-56 + i * 15, 10), ch + Vector2(-50 + i * 15, 10), Color(col, .2), 1.0)
	var rounds: Array = r.rounds
	for i in range(mini(rounds.size(), 8)):
		var t: float = float(rounds[i].t)
		var x: float = ch.x - 53.0 + i * 15.0
		var y: float = ch.y - (1.0 - t) * 26.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, y + 9), Vector2(x + 4, y + 9), Vector2(x + 4, y - 4), Vector2(x, y - 10), Vector2(x - 4, y - 4)]), Color(col, .1 + .85 * t))
		ci.draw_line(Vector2(x - 4, y + 5), Vector2(x + 4, y + 5), Color(.1, .1, .1), 1.5)
	var bolt_x: float = ch.x + 66.0 + (1.0 - float(r.bolt)) * 12.0
	ci.draw_rect(Rect2(Vector2(bolt_x, ch.y - 15), Vector2(14, 30)), Color(.12, .12, .12))
	ci.draw_rect(Rect2(Vector2(bolt_x, ch.y - 15), Vector2(14, 30)), Color(col, .7), false, 1.4)
	ci.draw_line(Vector2(bolt_x + 7, ch.y - 15), Vector2(bolt_x + 7, ch.y - 26), Color(col, .7), 2.0)
	ci.draw_circle(Vector2(bolt_x + 7, ch.y - 27), 2.5, Color(col, .8))

func draw_dial(ci: CanvasItem, p: Dictionary, c: Vector2, col: Color, dark: Color) -> void:
	# The right's console: a heavy dial in a fixed bezel with four stops.
	var r: Dictionary = p.rig
	var ang: float = r.ang
	ci.draw_circle(c, 68.0, dark)
	ci.draw_arc(c, 68.0, 0.0, TAU, 64, Color(col, .4), 1.5, true)
	ci.draw_arc(c, 58.0, 0.0, TAU, 64, Color(col, .2), 1.0, true)
	for i in range(24):
		var a: float = TAU * i / 24.0
		ci.draw_line(c + Vector2.from_angle(a) * 61.0, c + Vector2.from_angle(a) * 65.0, Color(1, 1, 1, .12), 1.0)
	for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var lit: float = float(r.stop_t) if Vector2(r.stop) == v else 0.0
		var a: float = v.angle()
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a - .09) * 57.0, c + Vector2.from_angle(a + .09) * 57.0, c + Vector2.from_angle(a + .07) * 67.0, c + Vector2.from_angle(a - .07) * 67.0]), Color(col.lerp(Color.WHITE, lit), .5 + .5 * lit))
		var tip: Vector2 = c + v * 84.0
		ci.draw_colored_polygon(PackedVector2Array([tip, tip - v * 8.0 + v.orthogonal() * 6.0, tip - v * 8.0 - v.orthogonal() * 6.0]), Color(col, .45 + .55 * lit))
	ci.draw_circle(c, 54.0, Color(.09, .09, .09))
	for i in range(40):
		var a: float = ang + TAU * i / 40.0
		ci.draw_line(c + Vector2.from_angle(a) * 50.0, c + Vector2.from_angle(a) * 54.0, Color(1, 1, 1, .2), 1.2)
	ci.draw_arc(c, 38.0, 0.0, TAU, 48, Color(col, .25), 1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(ang) * 52.0, c + Vector2.from_angle(ang + .2) * 18.0, c + Vector2.from_angle(ang + PI) * 10.0, c + Vector2.from_angle(ang - .2) * 18.0]), col)
	ci.draw_circle(c, 14.0, Color(.13, .13, .13))
	ci.draw_arc(c, 14.0, 0.0, TAU, 24, Color(col, .5), 1.2, true)
	for i in range(6):
		ci.draw_circle(c + Vector2.from_angle(ang + TAU * i / 6.0) * 9.0, 1.6, Color(col, .6))

func cloud_blobs(m: Dictionary) -> Array:
	# A heavy blast's cloud as billows: [where, size, how much of the fire's glow it holds, seed].
	# The cap rises fast and rolls over on itself, the stem feeds it, a skirt of cloud rings the stem.
	var t: float = m.age
	var r: float = m.r
	var x: float = m.x
	var ground: float = m.y
	var rise: float = 1.0 - exp(-t * 1.6)
	var top: float = ground - r * (.3 + 2.5 * rise)
	var cap: float = r * (.4 + 1.0 * (1.0 - exp(-t * 1.8)))
	var blobs: Array = []
	for j in range(13):
		var h: float = j / 12.0
		var wide: float = r * (.18 + .12 * h) * (.75 + .35 * rise) * (1.0 + .14 * sin(t * 3.0 + j * 1.7))
		blobs.append([Vector2(x + sin(t * 1.3 + j) * r * .05, lerpf(ground - 8.0, top + cap * .3, h)), wide, 1.0 - h * .4, .07 * j])
	for i in range(30):
		# An outer ring of billows turning over, an inner ring turning faster.
		var outer: bool = i < 20
		var ring: float = .86 if outer else .45
		var a: float = TAU * i / (20.0 if outer else 10.0) + t * (1.2 if outer else 2.0)
		var front: float = .5 + .5 * sin(a)
		var lump: float = .8 + .4 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		blobs.append([Vector2(x + cos(a) * cap * ring, top + sin(a) * cap * .28 * ring - (cap * .14 if not outer else 0.0)), cap * (.26 + .12 * front) * lump, .95 * front, .3 + .021 * i])
	for i in range(7):
		var o: float = (i - 3) / 3.0
		blobs.append([Vector2(x + o * cap * .6, top - cap * (.32 - .14 * absf(o))), cap * .4, .25, .95 + .007 * i])
	if t > .25 and t < 4.0:
		# The skirt: a ring of cloud standing round the stem a little way up.
		var sk: float = minf(1.0, (t - .25) * 2.0)
		var sy: float = lerpf(ground - 8.0, top, .42)
		for i in range(10):
			var a: float = TAU * i / 10.0 + t * .5
			blobs.append([Vector2(x + cos(a) * r * .65 * sk, sy + sin(a) * r * .08), r * .2 * sk, .3, .5 + .03 * i])
	return blobs

func cloud_fade(m: Dictionary) -> float:
	var t: float = m.age
	return (1.0 - smoothstep(.55, 1.0, t / float(m.life))) * minf(1.0, t * 5.0)

func draw_smoke() -> void:
	# Smoke, dust and the heavy blasts' clouds: each billow's shape and light come from the shader.
	if players.is_empty():
		return
	var ci: CanvasItem = smoke_layer
	var jolt := Vector2(sin(clock * 61.0), cos(clock * 47.0)) * shake * 7.0
	ci.draw_set_transform(jolt)
	for sm in smokes:
		var u: float = float(sm.age) / float(sm.life)
		var rr: float = float(sm.r) * (.6 + 1.1 * u) * 1.3
		var shade: float = .2 if bool(sm.dark) else .5
		ci.draw_texture_rect(soft, Rect2(Vector2(sm.pos) - Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, Color(shade, float(sm.get("seed", 0.0)), .6, .6 * (1.0 - u) * minf(1.0, u * 6.0)))
	for m in mushrooms:
		var fade: float = cloud_fade(m)
		for b in cloud_blobs(m):
			var c: Vector2 = b[0]
			var size: float = float(b[1]) * 1.3
			ci.draw_texture_rect(soft, Rect2(c - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(lerpf(.2, .34, float(b[2])), float(b[3]), 1.0, .9 * fade))
	ci.draw_set_transform(Vector2.ZERO)

func draw_fire() -> void:
	# The flames: each blast's fireballs, and the glow still burning inside a rising cloud.
	var ci: CanvasItem = fire_layer
	var jolt := Vector2(sin(clock * 61.0), cos(clock * 47.0)) * shake * 7.0
	ci.draw_set_transform(jolt)
	for fb in fireballs:
		var u: float = float(fb.age) / float(fb.life)
		var rr: float = float(fb.r) * (.8 + .9 * u) * 1.3
		ci.draw_texture_rect(soft, Rect2(Vector2(fb.pos) - Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, Color(u, float(fb.get("seed", 0.0)), 1.0, 1.0))
	for f in fires:
		# Napalm: a row of flames along the ground, each one flaring up, dying back and catching again.
		var fade: float = minf(1.0, (float(f.life) - float(f.age)) * .8) * minf(1.0, float(f.age) * 4.0)
		var r: float = f.r
		for i in range(7):
			var phase: float = fposmod(clock * .9 + i * .37 + float(f.seed), 1.0)
			var x: float = float(f.x) + (i / 6.0 - .5) * r * 1.7
			var size: float = (26.0 + 12.0 * sin(i * 1.7 + clock * 3.0)) * fade * (1.0 - .35 * absf(i / 6.0 - .5) * 2.0)
			ci.draw_texture_rect(soft, Rect2(Vector2(x, GROUND - 6.0 - size * .7) - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(.12 + .5 * phase, fposmod(float(f.seed) + i * .13, 1.0), 1.0, .95 * fade))
	for m in ruin:
		if float(m.burn) <= 0.0:
			continue
		var fade: float = minf(1.0, float(m.burn) / 3.0) * minf(1.0, float(m.age) * 3.0)
		var span: float = 50.0 if str(m.kind) == "wing" else 30.0
		for i in range(4):
			var phase: float = fposmod(clock * 1.1 + i * .41 + float(m.seed), 1.0)
			var x: float = float(m.x) + (i / 3.0 - .5) * span - (float(m.face) * 14.0 if str(m.kind) == "wing" else 0.0)
			var size: float = (16.0 + 8.0 * sin(i * 1.9 + clock * 3.4)) * fade
			ci.draw_texture_rect(soft, Rect2(Vector2(x, GROUND - 12.0 - size * .7) - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(.15 + .5 * phase, fposmod(float(m.seed) + i * .17, 1.0), 1.0, .9 * fade))
	if not players.is_empty() and state not in ["lobby", "pick", "codex"]:
		for p in players:
			var life: float = float(p.hp) / CORE_HP
			if life >= .25:
				continue
			# Fire licking off the top of a core about to go.
			var c := Vector2(CORE_X[p.side], CORE_Y)
			var worse: float = 1.0 - life / .25
			for i in range(3):
				var phase: float = fposmod(clock * 1.4 + i * .33, 1.0)
				var size: float = (10.0 + 9.0 * worse) * (.7 + .3 * sin(clock * 6.0 + i * 2.0))
				ci.draw_texture_rect(soft, Rect2(c + Vector2((i - 1) * 12.0, -22.0 - size * .6) - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(.1 + .55 * phase, fposmod(i * .29 + float(p.side) * .5, 1.0), 1.0, .85))
	for m in mushrooms:
		var heat: float = exp(-float(m.age) * (.75 if float(m.r) >= 150.0 else 1.1))
		var fade: float = cloud_fade(m)
		for b in cloud_blobs(m):
			var g: float = heat * float(b[2]) * fade
			if g < .03:
				continue
			var c: Vector2 = b[0]
			var size: float = float(b[1]) * 1.1
			ci.draw_texture_rect(soft, Rect2(c - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(clampf(1.0 - heat, 0.0, .95), float(b[3]), .45, g))
	ci.draw_set_transform(Vector2.ZERO)

func draw_glow() -> void:
	var ci: CanvasItem = glow
	var jolt := Vector2(sin(clock * 61.0), cos(clock * 47.0)) * shake * 7.0
	ci.draw_set_transform(jolt)
	for l in lights:
		# A blast's light thrown round it, and spread along the ground it is near.
		var u: float = float(l.age) / float(l.life)
		var a: float = (1.0 - u) * (1.0 - u)
		var r: float = l.r
		var at: Vector2 = l.pos
		ci.draw_texture_rect(soft, Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, Color(l.col, .2 * a))
		if at.y > GROUND - 280.0:
			ci.draw_set_transform(jolt + Vector2(at.x, GROUND), 0.0, Vector2(1.0, .2))
			ci.draw_texture_rect(soft, Rect2(-Vector2.ONE * r * 1.3, Vector2.ONE * r * 2.6), false, Color(l.col, .45 * a * clampf(1.0 - (GROUND - at.y) / 280.0, 0.0, 1.0)))
			ci.draw_set_transform(jolt)
	for m in ruin:
		var g: float = maxf(float(m.heat) * float(m.heat) * .5, minf(1.0, float(m.burn) / 3.0) * .35)
		if g <= .01:
			continue
		var rr: float = (float(m.r) * 1.6) if m.has("r") else 70.0
		ci.draw_set_transform(jolt + Vector2(float(m.x), GROUND - 4.0), 0.0, Vector2(1.0, .45))
		ci.draw_texture_rect(soft, Rect2(-Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, Color(1, .45, .15, g))
		ci.draw_set_transform(jolt)
	if not players.is_empty():
		for p in players:
			# Each core lighting the ground under it.
			ci.draw_set_transform(jolt + Vector2(CORE_X[p.side], GROUND), 0.0, Vector2(1.0, .16))
			ci.draw_texture_rect(soft, Rect2(-Vector2.ONE * 230.0, Vector2.ONE * 460.0), false, Color(tone(int(p.side)), .14))
			ci.draw_set_transform(jolt)
	# Orbital targeting: a beam from the sky onto the reticle, brightening as the shell comes.
	for t in threats:
		if str(t.kind) in ["shell", "emp", "barrage", "walk"] and float(t.age) < float(t.warn) and bool(t.get("hidden", false)):
			continue
		if str(t.kind) == "laser":
			draw_laser(ci, t)
		elif str(t.kind) == "bomb" and bool(t.get("stuck", false)):
			var blink: float = 1.0 if fposmod(float(t.fuse) * (6.0 + 10.0 * (1.0 - float(t.fuse))), 1.0) < .5 else .15
			ci.draw_texture_rect(soft, Rect2(Vector2(t.pos) - Vector2.from_angle(float(t.angle)) * 40.0 - Vector2(16, 16), Vector2(32, 32)), false, Color(1, .2, .1, blink))
		elif str(t.kind) == "rocket":
			var trail: Array = t.trail
			for i in range(1, trail.size()):
				ci.draw_line(Vector2(trail[i - 1]), Vector2(trail[i]), Color(1, .75, .4, .6 * float(i) / trail.size()), 2.0, true)
			if float(t.age) >= .12:
				var f := Vector2(t.vel).normalized()
				ci.draw_texture_rect(soft, Rect2(Vector2(t.pos) - f * 12.0 - Vector2(10, 10), Vector2(20, 20)), false, Color(1, .8, .5, .95))
		elif str(t.kind) == "lob":
			if float(t.vel.y) > 0.0:
				# Coming down: a ring closing on where it will land.
				var land_x: float = float(t.pos.x) + float(t.vel.x) * maxf(0.0, (GROUND - float(t.pos.y)) / maxf(1.0, float(t.vel.y)))
				var close: float = clampf(1.0 - (GROUND - float(t.pos.y)) / 500.0, 0.0, 1.0)
				ci.draw_arc(Vector2(land_x, GROUND - 4.0), 60.0 * (1.0 - close) + 14.0, 0.0, TAU, 28, Color(HOT, .3 + .6 * close), 2.0, true)
			var trail: Array = t.trail
			for i in range(1, trail.size()):
				ci.draw_line(Vector2(trail[i - 1]), Vector2(trail[i]), Color(tone(int(t.owner)).lerp(Color.WHITE, .4), .45 * float(i) / trail.size()), 2.0, true)
			ci.draw_texture_rect(soft, Rect2(Vector2(t.pos) - Vector2(9, 9), Vector2(18, 18)), false, Color(1, .85, .6, .8))
		elif str(t.kind) in ["shell", "emp", "barrage", "walk"] and float(t.age) < float(t.warn):
			var k: float = float(t.age) / float(t.warn)
			var at := Vector2(t.at)
			var flick: float = .6 + .4 * sin(clock * 30.0)
			var orbital: bool = str(t.kind) == "shell"
			var bx: float = at.x
			if orbital and k < .3:
				# The designator walking onto the mark before it locks.
				var sweep: float = 1.0 - k / .3
				bx += sweep * sweep * 300.0 * (1.0 if int(t.id) % 2 == 0 else -1.0)
			ci.draw_line(Vector2(bx, -40.0), Vector2(bx, at.y), Color(HOT, (.08 + .22 * k) * flick), 2.0 + (9.0 if orbital else 5.0) * k, true)
			ci.draw_line(Vector2(bx, -40.0), Vector2(bx, at.y), Color(1, .85, .7, .25 + .5 * k), 1.0, true)
			ci.draw_texture_rect(soft, Rect2(at - Vector2(30, 30) * (1.0 + k), Vector2(60, 60) * (1.0 + k)), false, Color(HOT, .25 + .35 * k))
			if orbital and bool(t.get("rail", false)):
				# The railgun: a great ring of sights turning in the sky over them, closing as it charges.
				var top := Vector2(at.x, 70.0)
				for i in range(3):
					var rr: float = (220.0 - 60.0 * i) * (1.2 - .5 * k)
					var turn: float = clock * (.6 + .4 * i) * (1.0 if i % 2 == 0 else -1.0)
					for j in range(6):
						var a0: float = turn + TAU * j / 6.0
						ci.draw_arc(top, rr, a0, a0 + .7, 12, Color(HOT, (.25 + .5 * k)), 3.0 - i * .6, true)
				ci.draw_line(top, Vector2(at.x, at.y), Color(HOT, .2 + .5 * k * k), 4.0 + 26.0 * k * k, true)
				ci.draw_texture_rect(soft, Rect2(top - Vector2.ONE * (40.0 + 120.0 * k), Vector2.ONE * (80.0 + 240.0 * k)), false, Color(1, .6, .4, .3 + .5 * k))
			if orbital:
				# The ground heating under the mark, and the round itself high up and coming: a star
				# that swells and trails.
				ci.draw_texture_rect(soft, Rect2(Vector2(at.x, GROUND) - Vector2(200, 60) * (.5 + k), Vector2(400, 120) * (.5 + k)), false, Color(HOT, .22 * k))
				if k > .45:
					var kk: float = (k - .45) / .55
					var star := Vector2(at.x, lerpf(-10.0, 90.0, kk * kk))
					ci.draw_line(star, star - Vector2(0.0, 60.0 + 200.0 * kk), Color(tone(int(t.owner)).lerp(Color.WHITE, .5), .35 * kk), 3.0 + 6.0 * kk, true)
					ci.draw_texture_rect(soft, Rect2(star - Vector2.ONE * (6.0 + 22.0 * kk), Vector2.ONE * (12.0 + 44.0 * kk)), false, Color(1, 1, 1, .5 + .5 * kk))
		elif str(t.kind) in ["shell", "emp"]:
			# The round coming down: a white-hot head in its plasma, the shock swept back off it, a thick
			# ion streak behind.
			var pos: Vector2 = threat_pos(t)
			var colr: Color = tone(int(t.owner)).lerp(Color.WHITE, .5)
			var sc: float = (1.6 if bool(t.get("rail", false)) else 1.0) if str(t.kind) == "shell" else .6
			# Coming down near the speed of a bolt: the whole column from orbit lit at once.
			ci.draw_line(Vector2(pos.x, -40.0), pos, Color(colr, .5), 40.0 * sc, true)
			ci.draw_line(Vector2(pos.x, -40.0), pos, Color(1, 1, 1, .9), 8.0 * sc, true)
			for j in range(3):
				ci.draw_line(pos + Vector2(0, -320.0 * sc + j * 70.0), pos, Color(colr, .16 + j * .2), (30.0 - j * 10.0) * sc, true)
			ci.draw_line(pos + Vector2(0, 8), pos + Vector2(-36, -50) * sc, Color(1, 1, 1, .6), 2.0, true)
			ci.draw_line(pos + Vector2(0, 8), pos + Vector2(36, -50) * sc, Color(1, 1, 1, .6), 2.0, true)
			ci.draw_texture_rect(soft, Rect2(pos - Vector2.ONE * 80.0 * sc, Vector2.ONE * 160.0 * sc), false, Color(colr, .6))
			ci.draw_texture_rect(soft, Rect2(pos - Vector2.ONE * 30.0 * sc, Vector2.ONE * 60.0 * sc), false, Color(1, 1, 1, 1))
		elif str(t.kind) == "drone" and float(t.age) >= float(t.delay):
			var f := Vector2(t.vel).normalized()
			ci.draw_texture_rect(soft, Rect2(Vector2(t.pos) - f * 12.0 - Vector2(9, 9), Vector2(18, 18)), false, Color(tone(int(t.owner)), .8))
		elif str(t.kind) == "bomb" and bool(t.get("heavy", false)):
			ci.draw_texture_rect(soft, Rect2(Vector2(t.pos) - Vector2(16, 16), Vector2(32, 32)), false, Color(HOT, .35 + .25 * sin(clock * 20.0)))
	for pl in pillars:
		# The column of light an orbital shell leaves on the way down.
		var u: float = float(pl.age) / float(pl.life)
		var wide: float = float(pl.w) * (1.0 - .6 * u)
		var colr: Color = tone(int(pl.side)).lerp(Color.WHITE, .55)
		ci.draw_rect(Rect2(Vector2(float(pl.x) - wide * .5, -40.0), Vector2(wide, float(pl.y) + 40.0)), Color(colr, .22 * (1.0 - u)))
		ci.draw_rect(Rect2(Vector2(float(pl.x) - wide * .15, -40.0), Vector2(wide * .3, float(pl.y) + 40.0)), Color(1, 1, 1, .5 * (1.0 - u) * (1.0 - u)))
	if state in ["gap", "over"] and round_winner >= 0:
		# Spotlights swinging onto the winner and a halo of rings turning round it.
		var w: int = round_winner
		var e: float = ease_out(minf(1.0, show_t / .8))
		var big: bool = state == "over"
		var wc := Vector2(CORE_X[w], CORE_Y - (46.0 if big else 20.0) * e)
		var tint: Color = tone(w).lerp(Color.WHITE, .5)
		for sgn in [-1.0, 1.0]:
			var top := Vector2(wc.x + sgn * (300.0 + 60.0 * sin(clock * .9 + sgn)), -40.0)
			var swing: float = sin(clock * 1.3 + sgn * 2.0) * 50.0
			ci.draw_colored_polygon(PackedVector2Array([top, wc + Vector2(swing - 80.0, 30.0), wc + Vector2(swing + 80.0, 30.0)]), Color(tint, .08 * e))
		for i in range(3):
			var rr: float = (110.0 + 30.0 * i) * (1.0 + (.4 if big else .16) * e)
			var turn: float = clock * (1.4 - .4 * i) * (1.0 if i % 2 == 0 else -1.0)
			for j in range(4):
				ci.draw_arc(wc, rr, turn + j * PI * .5, turn + j * PI * .5 + .9, 14, Color(tint, .6 * e), 2.0, true)
		ci.draw_texture_rect(soft, Rect2(wc - Vector2.ONE * 220.0, Vector2.ONE * 440.0), false, Color(tone(w), .3 * e))
	for m in mushrooms:
		var t: float = m.age
		if t > .08 and t < 1.6:
			# The condensation ring the shock leaves round the stem.
			var k: float = (t - .08) / 1.52
			var r: float = m.r
			ci.draw_set_transform(jolt + Vector2(float(m.x), float(m.y) - r * 1.1), 0.0, Vector2(1.0, .22))
			ci.draw_arc(Vector2.ZERO, r * (.5 + 1.6 * k), 0.0, TAU, 40, Color(1, 1, 1, .35 * (1.0 - k)), 3.0, true)
			ci.draw_set_transform(jolt)
	for wv in waves:
		# The shock running out along the ground, the dust wall it pushes lit by the blast.
		var u: float = float(wv.age) / float(wv.life)
		var rr: float = float(wv.r) * sqrt(u)
		ci.draw_set_transform(jolt + Vector2(float(wv.x), GROUND), 0.0, Vector2(1.0, .16))
		ci.draw_arc(Vector2.ZERO, rr, 0.0, TAU, 64, Color(tone(int(wv.side)).lerp(Color.WHITE, .6), .8 * (1.0 - u)), 5.0 * (1.0 - u) + 1.0, true)
		ci.draw_set_transform(jolt)
		for sgn in [-1.0, 1.0]:
			ci.draw_texture_rect(soft, Rect2(Vector2(float(wv.x) + sgn * rr, GROUND - 12.0) - Vector2.ONE * (20.0 + 30.0 * (1.0 - u)), Vector2.ONE * (40.0 + 60.0 * (1.0 - u))), false, Color(1, .9, .8, .15 * (1.0 - u)))
	for fb in fireballs:
		# The light the fire throws round itself; the flames are drawn on the fire layer.
		var u: float = float(fb.age) / float(fb.life)
		var rr: float = float(fb.r) * 2.2
		ci.draw_texture_rect(soft, Rect2(Vector2(fb.pos) - Vector2.ONE * rr, Vector2.ONE * rr * 2.0), false, Color(1, .55, .2, .22 * (1.0 - u) * (1.0 - u)))
	for b in booms:
		var u: float = float(b.age) / float(b.life)
		var colb: Color = tone(int(b.side)).lerp(Color.WHITE, .45)
		var rr: float = float(b.r)
		var flash: float = (1.0 - u) * (1.0 - u)
		ci.draw_texture_rect(soft, Rect2(Vector2(b.pos) - Vector2.ONE * rr * 1.6, Vector2.ONE * rr * 3.2), false, Color(colb, .7 * flash))
		ci.draw_texture_rect(soft, Rect2(Vector2(b.pos) - Vector2.ONE * rr * .5, Vector2.ONE * rr), false, Color(1, 1, 1, flash))
		ci.draw_arc(Vector2(b.pos), rr * (.3 + 1.2 * u), 0.0, TAU, 48, Color(colb, .9 * (1.0 - u)), 3.0 * (1.0 - u) + 1.0, true)
	for sp in sparks:
		var u: float = float(sp.age) / float(sp.life)
		var v: Vector2 = sp.vel
		ci.draw_line(Vector2(sp.pos), Vector2(sp.pos) - v * .03, Color(Color.WHITE.lerp(tone(int(sp.side)), u), 1.0 - u), 1.6, true)
	for tr in tracers:
		var u: float = float(tr.age) / float(tr.life)
		ci.draw_line(Vector2(tr.from), Vector2(tr.to), Color(tone(int(tr.side)).lerp(Color.WHITE, .5), (1.0 - u) * .9), float(tr.wide), true)
	for sl in slugs:
		# A coilgun slug: a hot head, its streak, and a faint ionised line left hanging behind it.
		var col: Color = tone(int(sl.side)).lerp(Color.WHITE, .3)
		var from: Vector2 = sl.from
		var to: Vector2 = sl.to
		var u: float = minf(1.0, float(sl.age) / float(sl.life))
		var head: Vector2 = from.lerp(to, u)
		var way: Vector2 = (to - from).normalized()
		var after: float = maxf(0.0, (float(sl.age) - float(sl.life)) / .25)
		ci.draw_line(from, head, Color(col, .12 * (1.0 - after)), 1.0, true)
		if not bool(sl.hit) and bool(sl.get("bullet", false)):
			# A tracer round: a thin hot line, long and fast.
			var reach_b: float = minf(90.0, from.distance_to(head))
			ci.draw_line(head - way * reach_b, head, Color(col, .7), 3.0, true)
			ci.draw_line(head - way * reach_b * .5, head, Color(1, 1, 1, 1), 1.4, true)
			continue
		if not bool(sl.hit):
			var heavy: float = 1.6 if bool(sl.get("heavy", false)) else 1.0
			var reach: float = minf(70.0 * heavy, from.distance_to(head))
			ci.draw_set_transform(jolt + head, way.angle(), Vector2.ONE)
			for j in range(5):
				var k: float = j / 4.0
				var seg: float = reach * .34
				ci.draw_texture_rect(soft, Rect2(Vector2(-reach * k - seg * .5, -(4.5 - 3.0 * k) * heavy), Vector2(seg, (9.0 - 6.0 * k) * heavy)), false, Color(col, .9 * (1.0 - k * .8)))
			ci.draw_texture_rect(soft, Rect2(Vector2(-14.0 * heavy, -1.8 * heavy), Vector2(18.0 * heavy, 3.6 * heavy)), false, Color(1, 1, 1, 1))
			ci.draw_set_transform(jolt)
			ci.draw_texture_rect(soft, Rect2(head - Vector2(8, 8) * heavy, Vector2(16, 16) * heavy), false, Color(1, 1, 1, .85))
	for st in stars:
		# The strike: a hard white star of rays, quickly gone.
		var u: float = float(st.age) / float(st.life)
		var col: Color = tone(int(st.side)).lerp(Color.WHITE, .5 + .5 * (1.0 - u))
		var size: float = float(st.size) * (1.0 - .4 * u)
		for i in range(6):
			var a: float = float(st.ang) + i * TAU / 6.0
			var reach: float = size * (1.0 if i % 2 == 0 else .5)
			ci.draw_line(Vector2(st.pos), Vector2(st.pos) + Vector2.from_angle(a) * reach, Color(col, 1.0 - u), 2.0 * (1.0 - u) + .8, true)
		ci.draw_texture_rect(soft, Rect2(Vector2(st.pos) - Vector2.ONE * size, Vector2.ONE * size * 2.0), false, Color(col, .8 * (1.0 - u)))
	for sc in scars:
		# The ground the laser melted, glowing as it cools.
		var u: float = float(sc.age) / float(sc.life)
		var heat: float = (1.0 - u) * (1.0 - u)
		ci.draw_line(Vector2(float(sc.x) - 3.0, GROUND - 1.0), Vector2(float(sc.x) + 3.0, GROUND - 1.0), Color(1, .45 + .4 * heat, .15, .9 * heat), 5.0)
	for f in fires:
		# The light napalm throws round itself.
		var fade: float = minf(1.0, (float(f.life) - float(f.age)) * .8) * minf(1.0, float(f.age) * 4.0)
		ci.draw_texture_rect(soft, Rect2(Vector2(float(f.x), GROUND - 20.0) - Vector2(float(f.r) * 1.6, 50.0), Vector2(float(f.r) * 3.2, 100.0)), false, Color(1, .5, .15, .35 * fade))
	for a in arcs:
		# An arc tower's bolt: a jagged line that jumps about while it lasts.
		var u: float = float(a.age) / float(a.life)
		var from: Vector2 = a.from
		var to: Vector2 = a.to
		var across: Vector2 = (to - from).normalized().orthogonal()
		var bolt := PackedVector2Array()
		var flick: int = int(clock * 40.0)
		for i in range(10):
			var k: float = i / 9.0
			var jag: float = 0.0 if i == 0 or i == 9 else (fposmod(sin(float(int(a.seed) + i * 7 + flick * 13)) * 43758.5453, 1.0) - .5) * 26.0
			bolt.append(from.lerp(to, k) + across * jag)
		var colz: Color = tone(int(a.side)).lerp(Color.WHITE, .5)
		ci.draw_polyline(bolt, Color(colz, .6 * (1.0 - u)), 5.0, true)
		ci.draw_polyline(bolt, Color(1, 1, 1, 1.0 - u), 1.6, true)
		if bool(a.get("fork", false)):
			# A forking bolt: two branches split off it partway along.
			for b in range(2):
				var root: Vector2 = bolt[3 + b * 3]
				var aim: float = (to - from).angle() + (.6 if b == 0 else -.6)
				var tip: Vector2 = root + Vector2.from_angle(aim) * from.distance_to(to) * .4
				var branch := PackedVector2Array()
				for i in range(5):
					var k2: float = i / 4.0
					branch.append(root.lerp(tip, k2) + Vector2.from_angle(aim).orthogonal() * (0.0 if i == 0 else (fposmod(sin(float(int(a.seed) + b * 31 + i * 5 + flick * 7)) * 9137.1, 1.0) - .5) * 18.0))
				ci.draw_polyline(branch, Color(colz, .5 * (1.0 - u)), 3.0, true)
				ci.draw_polyline(branch, Color(1, 1, 1, .8 * (1.0 - u)), 1.0, true)
		ci.draw_texture_rect(soft, Rect2(to - Vector2(18, 18), Vector2(36, 36)), false, Color(colz, 1.0 - u))
	for tu in turrets:
		var col: Color = tone(int(tu.side)).lerp(Color.WHITE, .4)
		if float(tu.get("drop", 0.0)) > 0.0:
			# The pod's re-entry streak and the light of its retro burn as it nears the ground.
			var at: Vector2 = pod_at(tu)
			var k: float = 1.0 - float(tu.drop) / DROP_TIME
			ci.draw_line(at + Vector2(0, -22), at + Vector2(0, -22 - 200.0 * k), Color(col, .35), 8.0, true)
			ci.draw_line(at + Vector2(0, -22), at + Vector2(0, -22 - 120.0 * k), Color(1, 1, 1, .6), 2.0, true)
			ci.draw_texture_rect(soft, Rect2(at + Vector2(0, 18) - Vector2(18, 18) * (1.0 + k), Vector2(36, 36) * (1.0 + k)), false, Color(1, .8, .5, .5 + .4 * k))
			continue
		if str(tu.get("type", "gun")) == "arc" and float(tu.rise) >= 1.0:
			# Its field: the dome of air it guards against drones, rockets, bomblets and a low strafing pass.
			var top_f: Vector2 = arc_top(tu)
			var lit_f: float = .22 + .2 * float(tu.flash)
			for i in range(16):
				var a0: float = PI + PI * i / 16.0 + fposmod(clock * .25, PI / 8.0)
				ci.draw_arc(top_f, 270.0, a0, a0 + PI / 32.0, 4, Color(col, lit_f), 1.6, true)
		if str(tu.get("type", "gun")) == "arc":
			var top: Vector2 = arc_top(tu)
			ci.draw_texture_rect(soft, Rect2(top - Vector2(24, 14), Vector2(48, 28)), false, Color(col, (.35 + .25 * sin(clock * 9.0)) * float(tu.rise) + .6 * float(tu.flash)))
			continue
		if str(tu.get("type", "gun")) == "mortar":
			if float(tu.flash) > 0.0:
				ci.draw_texture_rect(soft, Rect2(mortar_muzzle(tu) - Vector2.ONE * 26.0 * float(tu.flash), Vector2.ONE * 52.0 * float(tu.flash)), false, Color(1, .85, .6, float(tu.flash)))
			continue
		ci.draw_texture_rect(soft, Rect2(turret_point(tu, Vector2(6, 3.2)) - Vector2(6, 6), Vector2(12, 12)), false, Color(col, .6 * float(tu.rise)))
		if float(tu.flash) > 0.0:
			# The muzzle: a star of flame off the brake, forward spike longest.
			var fl: float = tu.flash
			var muzzle: Vector2 = turret_point(tu, Vector2(39.0, 2.2 if int(tu.barrel) == 0 else -2.2))
			for i in range(4):
				var a: float = float(tu.aim) + i * PI * .5
				ci.draw_line(muzzle, muzzle + Vector2.from_angle(a) * (18.0 if i == 0 else 7.0) * fl, Color(1, .95, .85, fl), 2.0, true)
			ci.draw_texture_rect(soft, Rect2(muzzle - Vector2.ONE * 16.0 * fl, Vector2.ONE * 32.0 * fl), false, Color(col, fl))
	for p in players:
		var w: Dictionary = p.wing
		if str(w.phase) in ["run", "enter", "circle", "approach"]:
			# The wing's contrail.
			var trail: Array = w.trail
			for i in range(1, trail.size()):
				ci.draw_line(Vector2(trail[i - 1]), Vector2(trail[i]), Color(tone(int(p.side)), .35 * float(i) / trail.size()), 2.0, true)
		draw_exhaust(ci, p)
		draw_pad_glow(ci, p)
		if state not in ["lobby", "pick", "codex"]:
			draw_rig_glow(ci, p)
		if float(p.hit_flash) > 0.0:
			ci.draw_texture_rect(soft, Rect2(Vector2(CORE_X[p.side], CORE_Y) - Vector2(110, 110), Vector2(220, 220)), false, Color(HOT, float(p.hit_flash) * .45))
		var core := Vector2(CORE_X[p.side], CORE_Y) + Vector2(p.flinch_dir) * float(p.flinch) * 7.0
		var lit: Color = tone(int(p.side)).lerp(Color.WHITE, .6)
		if float(p.cast) > 0.0:
			var cu: float = 1.0 - float(p.cast)
			var cc := Vector2(CORE_X[p.side], CORE_Y)
			var tint: Color = tone(int(p.side)).lerp(Color.WHITE, .4)
			ci.draw_arc(cc, 30.0 + 150.0 * ease_out(cu), 0.0, TAU, 56, Color(tint, .8 * float(p.cast)), 3.0 * float(p.cast) + 1.0, true)
			ci.draw_line(cc + Vector2(0, -30), Vector2(cc.x, -40.0), Color(tint, .5 * float(p.cast) * float(p.cast)), 10.0 * float(p.cast), true)
			ci.draw_line(cc + Vector2(0, -30), Vector2(cc.x, -40.0), Color(1, 1, 1, .8 * float(p.cast) * float(p.cast)), 2.0, true)
		if float(p.white) > 0.0:
			# The core whited out by the hit.
			ci.draw_texture_rect(soft, Rect2(Vector2(CORE_X[p.side], CORE_Y) - Vector2.ONE * 90.0, Vector2.ONE * 180.0), false, Color(1, 1, 1, .85 * float(p.white)))
		for h in p.hits:
			var u: float = float(h.age) / .45
			var k: float = h.k
			if not bool(h.get("edge", false)):
				# A hit: a ring thrown out of the core's middle.
				var c0 := Vector2(CORE_X[p.side], CORE_Y)
				ci.draw_arc(c0, 22.0 + 110.0 * ease_out(u), 0.0, TAU, 48, Color(lit, (1.0 - u) * k), 4.0 * (1.0 - u) + 1.0, true)
				continue
			# The lobby: the shield's cells light round the point the mouse comes close to.
			var a0: float = h.ang
			var span: float = .35 + .5 * u
			ci.draw_arc(core, 84.0 + 16.0 * u, a0 - span, a0 + span, 18, Color(lit, (1.0 - u) * k), 3.0 * (1.0 - u) + 1.0, true)
			for j in range(-2, 3):
				var cell: PackedVector2Array = hexagon(core + Vector2.from_angle(a0 + j * .2) * 80.0, 8.0, a0)
				cell.append(cell[0])
				ci.draw_polyline(cell, Color(lit, (1.0 - u) * k * (1.0 - absf(j) * .3)), 1.4, true)
			ci.draw_texture_rect(soft, Rect2(core + Vector2.from_angle(a0) * 82.0 - Vector2.ONE * 26.0 * k, Vector2.ONE * 52.0 * k), false, Color(lit, .7 * (1.0 - u) * k))
		ci.draw_texture_rect(soft, Rect2(Vector2(CORE_X[p.side], CORE_Y) - Vector2.ONE * (60.0 + 10.0 * float(p.tier)), Vector2.ONE * (120.0 + 20.0 * float(p.tier))), false, Color(tone(int(p.side)), .12 + .08 * float(p.tier)))
		if state == "lobby" and float(focus[p.side]) > 0.0:
			ci.draw_texture_rect(soft, Rect2(Vector2(CORE_X[p.side], CORE_Y) - Vector2.ONE * 170.0, Vector2.ONE * 340.0), false, Color(tone(int(p.side)), .22 * float(focus[p.side])))
	if flash > 0.0:
		ci.draw_rect(Rect2(Vector2(-400, -300), BASE + Vector2(800, 600)), Color(1, .95, .88, .4 * flash))
	ci.draw_set_transform(Vector2.ZERO)

func draw_laser(ci: CanvasItem, t: Dictionary) -> void:
	# The orbital laser: rings closing on the mark from the sky while it ranges, then a plasma column
	# held down onto the field, a lens burning up in orbit, the ground erupting where it touches.
	var x: float = t.x
	var col: Color = tone(int(t.owner)).lerp(Color.WHITE, .45)
	if float(t.age) < float(t.warn):
		if bool(t.get("hidden", false)):
			return
		var k: float = float(t.age) / float(t.warn)
		var flick: float = .5 + .5 * sin(clock * 50.0)
		ci.draw_line(Vector2(x, -40.0), Vector2(x, GROUND), Color(HOT, (.15 + .4 * k) * flick), 1.5 + 4.0 * k, true)
		for i in range(3):
			var ring: float = fposmod(k * 2.0 + i / 3.0, 1.0)
			ci.draw_arc(Vector2(x, GROUND - 6.0), 140.0 * (1.0 - ring) + 10.0, 0.0, TAU, 40, Color(HOT, .7 * ring), 2.0, true)
		ci.draw_texture_rect(soft, Rect2(Vector2(x, 20.0) - Vector2.ONE * (10.0 + 30.0 * k), Vector2.ONE * (20.0 + 60.0 * k)), false, Color(1, 1, 1, .4 + .6 * k))
		return
	var burn: float = (float(t.age) - float(t.warn)) / float(t.burn)
	var swell: float = minf(1.0, burn * 10.0) * minf(1.0, (1.0 - burn) * 6.0)
	var pulse: float = 1.0 + .18 * sin(clock * 41.0) + .08 * sin(clock * 97.0)
	for layer in [[110.0, .1], [64.0, .18], [32.0, .4], [14.0, .85], [5.0, 1.0]]:
		var wide: float = float(layer[0]) * pulse * swell
		ci.draw_line(Vector2(x, -40.0), Vector2(x, GROUND - 4.0), Color(col if float(layer[0]) > 20.0 else Color.WHITE, float(layer[1]) * swell), wide, true)
	for i in range(6):
		# Energy running down the column.
		var y: float = fposmod(clock * 1600.0 + i * 140.0, GROUND + 40.0) - 40.0
		ci.draw_texture_rect(soft, Rect2(Vector2(x, y) - Vector2(18, 40), Vector2(36, 80)), false, Color(1, 1, 1, .35 * swell))
	ci.draw_texture_rect(soft, Rect2(Vector2(x, 6.0) - Vector2(90, 40) * swell, Vector2(180, 80) * swell), false, Color(1, 1, 1, .9 * swell))
	ci.draw_arc(Vector2(x, 10.0), 50.0 + 10.0 * sin(clock * 9.0), clock * 4.0, clock * 4.0 + 4.5, 32, Color(col, .7 * swell), 3.0, true)
	ci.draw_texture_rect(soft, Rect2(Vector2(x, GROUND - 8.0) - Vector2(140, 70) * swell * pulse, Vector2(280, 140) * swell * pulse), false, Color(1, .9, .75, .95 * swell))
	ci.draw_texture_rect(soft, Rect2(Vector2(x, GROUND - 8.0) - Vector2(320, 110) * swell, Vector2(640, 220) * swell), false, Color(col, .3 * swell))
	ci.draw_texture_rect(soft, Rect2(Vector2(x, 380.0) - Vector2(420, 420) * swell, Vector2(840, 840) * swell), false, Color(col, .12 * swell))

func draw_exhaust(ci: CanvasItem, p: Dictionary) -> void:
	# The engine pod's plasma: a hot throat, a plume with standing shock diamonds down it.
	var w: Dictionary = p.wing
	if float(w.get("firing", 0.0)) > 0.0:
		var nose: Vector2 = wing_point(w, Vector2(30, -1))
		var fl: float = .6 + .4 * sin(clock * 90.0)
		ci.draw_texture_rect(soft, Rect2(nose - Vector2(22, 22) * fl, Vector2(44, 44) * fl), false, Color(1, .9, .6, .95))
		var f: Vector2 = Vector2(w.vel).normalized()
		ci.draw_line(nose, nose + f * 26.0 * fl, Color(1, .95, .8, .9), 3.0, true)
	if str(w.phase) in ["gone", "away", "down"]:
		return
	var thrust: float = w.thrust
	var n: Vector2 = pod_axis(w)
	var throat: Vector2 = wing_point(w, POD_PIVOT + n * 9.5)
	var way: Vector2 = (wing_point(w, POD_PIVOT + n * 12.0) - throat).normalized()
	var col: Color = tone(int(p.side)).lerp(Color.WHITE, .35)
	var alpha: float = float(w.lift) if str(w.phase) == "lift" else 1.0
	var reach: float = (6.0 + 46.0 * thrust) * WING_SCALE * (.9 + .1 * sin(clock * 47.0 + float(p.side)))
	ci.draw_texture_rect(soft, Rect2(throat - Vector2.ONE * 10.0, Vector2.ONE * 20.0), false, Color(col, (.35 + .6 * thrust) * alpha))
	if thrust < .05:
		return
	ci.draw_line(throat, throat + way * reach, Color(col, .35 * thrust * alpha), 7.0 * WING_SCALE, true)
	ci.draw_line(throat, throat + way * reach * .6, Color(1, 1, 1, .75 * thrust * alpha), 2.4, true)
	for i in range(3):
		var at: Vector2 = throat + way * reach * (.22 + .2 * i)
		ci.draw_texture_rect(soft, Rect2(at - Vector2.ONE * 4.0, Vector2.ONE * 8.0), false, Color(1, 1, 1, (.7 - .18 * i) * thrust * alpha))

func draw_pad_glow(ci: CanvasItem, p: Dictionary) -> void:
	# The pad's deck lights, chasing in while it lands; the fuel running down the line.
	var side: int = p.side
	var w: Dictionary = p.wing
	var col: Color = tone(side).lerp(Color.WHITE, .3)
	var px: float = pad_x(side)
	var landing: bool = str(w.phase) in ["approach", "land", "lift", "takeoff"] or (state == "lobby" and float(focus[side]) > .5)
	var lamps: Array[float] = [-44.0, -20.0, 20.0, 44.0]
	for i in range(4):
		var step: int = 0 if absf(lamps[i]) > 30.0 else 1
		var lit: float = (1.0 if int(clock * 6.0) % 2 == step else .25) if landing else .25 + .15 * sin(clock * 2.0 + i)
		ci.draw_texture_rect(soft, Rect2(Vector2(px + lamps[i], GROUND - 9.0) - Vector2(6, 6), Vector2(12, 12)), false, Color(col, lit))
	if fueling(p):
		var dir: float = 1.0 if side == 0 else -1.0
		var line := hose(Vector2(px - dir * 62.0 + dir * 6.0, GROUND - 40.0), wing_point(w, Vector2(-16, -1)), 26.0)
		for j in range(4):
			var at: float = fmod(clock * 1.4 + j * .25, 1.0) * 12.0
			var i: int = int(at)
			var spot: Vector2 = line[i].lerp(line[mini(i + 1, 12)], at - i)
			ci.draw_texture_rect(soft, Rect2(spot - Vector2(4, 4), Vector2(8, 8)), false, Color(col, .8))

func draw_rig_glow(ci: CanvasItem, p: Dictionary) -> void:
	var jolt: Vector2 = rig_frame(ci, int(p.side), rig_origin(p))
	draw_rig_glow_parts(ci, p)
	ci.draw_set_transform(jolt)

func draw_rig_glow_parts(ci: CanvasItem, p: Dictionary) -> void:
	var r: Dictionary = p.rig
	var col: Color = tone(int(p.side)).lerp(Color.WHITE, .35)
	var c: Vector2 = rig_origin(p)
	if int(p.side) == 0:
		ci.draw_texture_rect(soft, Rect2(c + Vector2(r.stick) - Vector2(14, 14), Vector2(28, 28)), false, Color(col, .25))
		if float(r.stop_t) > 0.0:
			var e: Vector2 = c + Vector2(r.stop) * (GATE + 6.0)
			ci.draw_texture_rect(soft, Rect2(e - Vector2.ONE * 20.0 * float(r.stop_t), Vector2.ONE * 40.0 * float(r.stop_t)), false, Color(col, .9 * float(r.stop_t)))
		var ch: Vector2 = c + Vector2(0.0, 108.0)
		var rounds: Array = r.rounds
		for i in range(mini(rounds.size(), 8)):
			if float(rounds[i].t) >= 1.0:
				ci.draw_texture_rect(soft, Rect2(Vector2(ch.x - 53.0 + i * 15.0, ch.y - 4.0) - Vector2(7, 7), Vector2(14, 14)), false, Color(col, .3))
		if float(r.bolt) > 0.0:
			var b: float = r.bolt
			ci.draw_texture_rect(soft, Rect2(ch + Vector2(96, 0) - Vector2.ONE * 30.0 * b, Vector2.ONE * 60.0 * b), false, Color(col, b))
	else:
		c += Vector2(0.0, 20.0)
		ci.draw_texture_rect(soft, Rect2(c + Vector2.from_angle(float(r.ang)) * 46.0 - Vector2(9, 9), Vector2(18, 18)), false, Color(col, .5))
		if float(r.stop_t) > 0.0:
			var e: Vector2 = c + Vector2(r.stop) * 62.0
			ci.draw_texture_rect(soft, Rect2(e - Vector2.ONE * 22.0 * float(r.stop_t), Vector2.ONE * 44.0 * float(r.stop_t)), false, Color(col, .9 * float(r.stop_t)))
		if float(r.ring) > 0.0:
			ci.draw_arc(c, 68.0, 0.0, TAU, 64, Color(col, float(r.ring)), 3.0, true)
			ci.draw_texture_rect(soft, Rect2(c - Vector2.ONE * 80.0 * float(r.ring), Vector2.ONE * 160.0 * float(r.ring)), false, Color(col, .25 * float(r.ring)))

func draw_top() -> void:
	var ci: CanvasItem = stage.get_node("Top")
	if state == "lobby":
		draw_lobby(ci)
		return
	if state == "pick":
		draw_pick(ci)
		return
	if state == "codex":
		draw_side(ci, players[1])
		draw_codex(ci)
		return
	var low: bool = state == "live" and players.size() == 2 and minf(float(players[0].hp), float(players[1].hp)) < CORE_HP * .2
	if low:
		var ph: float = fposmod(beat, .95)
		var pulse: float = maxf(exp(-ph * 9.0), .7 * exp(-maxf(0.0, ph - .2) * 9.0) * (1.0 if ph > .2 else 0.0))
		ci.draw_texture_rect(vignette, Rect2(Vector2(-60, -60), BASE + Vector2(120, 120)), false, Color(.4, 0, 0, .22 + .28 * pulse))
	for side in range(2):
		draw_side(ci, players[side])
	for fl in floats:
		# A big hit's damage: it pops up large, rises and fades.
		var u: float = float(fl.age) / float(fl.life)
		var pop: float = 1.0 + .5 * maxf(0.0, 1.0 - u * 6.0)
		var col: Color = Color.WHITE.lerp(HOT, minf(1.0, u * 3.0))
		text(ci, Vector2(fl.pos) + Vector2(0.0, -46.0 * u), "-%d" % int(fl.value), int(34.0 * pop), Color(col, 1.0 - smoothstep(.6, 1.0, u)))
	var mid := Vector2(BASE.x * .5, 64.0)
	text(ci, mid, words("第 %d 局", "Round %d") % round_no, 18, INK)
	text(ci, mid + Vector2(0, 24), words("%d 局 %d 胜", "Best of %d") % [best_of, wins_needed()] if game.language.begins_with("zh") else words("%d 局 %d 胜", "Best of %d") % best_of, 12, DIM)
	var cx: float = BASE.x * .5
	if state == "count":
		# The count: each number punches in big and settles, a ring thrown off it as it lands.
		var n: int = int(ceil(state_t))
		var e: float = clampf(float(n) - state_t, 0.0, 1.0)
		var alpha: float = minf(1.0, e * 8.0) * (1.0 - smoothstep(.78, 1.0, e))
		ci.draw_arc(Vector2(cx, 450), 70.0 + 240.0 * ease_out(e), 0.0, TAU, 64, Color(AMBER, .5 * (1.0 - e)), 2.0, true)
		ci.draw_texture_rect(soft, Rect2(Vector2(cx, 450) - Vector2(110, 110), Vector2(220, 220)), false, Color(AMBER, .12 * alpha))
		text_at_scale(ci, Vector2(cx, 450), str(n), 96, Color(INK, .95 * alpha), 1.0 + .7 * pow(1.0 - e, 3.0))
		var hint: float = minf(1.0, (COUNTDOWN - state_t) * 2.0)
		text(ci, Vector2(cx, 540), words("左：WASD    右：方向键", "Left: WASD    Right: arrow keys"), 16, Color(INK, .45 * hint))
	elif state == "live" and go_t < .9:
		# The fight begins: its call slams in and the lines either side shoot out to the edges.
		var e: float = go_t / .9
		var alpha: float = 1.0 - smoothstep(.45, 1.0, e)
		text_at_scale(ci, Vector2(cx, 450), words("开  战", "F I G H T"), 72, Color(AMBER.lerp(Color.WHITE, .4 * (1.0 - e)), alpha), 1.0 + .5 * pow(1.0 - minf(1.0, e * 3.0), 3.0))
		var reach: float = 120.0 + 700.0 * ease_out(e * 1.4)
		for sgn in [-1.0, 1.0]:
			ci.draw_line(Vector2(cx + sgn * 130.0, 440.0), Vector2(cx + sgn * reach, 440.0), Color(AMBER, .8 * alpha), 2.0)
	elif state == "gap":
		# A round taken: a band in the winner's colour wipes across from their side and their words ride in on it.
		var k: float = ease_out((ROUND_GAP - state_t) / .45)
		var w: int = round_winner
		var col: Color = tone(w)
		var from_x: float = 0.0 if w == 0 else BASE.x
		var to_x: float = lerpf(from_x, BASE.x - from_x, k)
		ci.draw_rect(Rect2(Vector2(minf(from_x, to_x), 392.0), Vector2(absf(to_x - from_x), 120.0)), Color(col, .1))
		ci.draw_line(Vector2(to_x, 392.0), Vector2(to_x, 512.0), Color(col, .9 * (1.0 - k) + .1), 3.0)
		var slide: float = (1.0 - k) * (-420.0 if w == 0 else 420.0)
		text_at_scale(ci, Vector2(cx + slide, 440), side_name(w) + words("胜！", " wins!"), 56, Color(col.lerp(Color.WHITE, .25), k), 1.0 + .3 * (1.0 - k))
		var pop: float = 1.0 + .4 * pow(1.0 - clampf((ROUND_GAP - state_t - .35) / .3, 0.0, 1.0), 3.0)
		text_at_scale(ci, Vector2(cx, 492), words("第 %d 局  ·  %d : %d", "Round %d  ·  %d : %d") % [round_no, int(players[0].wins), int(players[1].wins)], 22, Color(INK, k), pop)
		draw_stamp(ci, 1 - w, words("败", "BEATEN"), 70, .55)
	elif state == "over":
		# The match won: the field drawn back, the winner's words drop in with their glow, the score
		# pops, the tallies count up, then the choices rise into place.
		var t: float = state_t
		ci.draw_rect(Rect2(Vector2(-400, -300), BASE + Vector2(800, 600)), Color(0, 0, 0, minf(.35, t * .5)))
		var col: Color = tone(match_winner)
		var drop: float = ease_out(t / .5)
		ci.draw_texture_rect(soft, Rect2(Vector2(cx - 330, 300), Vector2(660, 150)), false, Color(col, .22 * drop * (.8 + .2 * sin(clock * 3.0))))
		text_at_scale(ci, Vector2(cx, 372.0 - 30.0 * (1.0 - drop)), side_name(match_winner) + words("胜！", " wins!"), 76, Color(col.lerp(Color.WHITE, .25), drop), 1.0 + .35 * (1.0 - drop))
		draw_stamp(ci, 1 - match_winner, words("完败", "CRUSHED"), 92, .9)
		if show_t > 1.4:
			var tk: float = ease_out((show_t - 1.4) / .4)
			text_at_scale(ci, Vector2(CORE_X[1 - match_winner], 600.0), taunt, 26, Color(col.lerp(Color.WHITE, .3), tk), 1.0 + .3 * (1.0 - tk))
		ci.draw_line(Vector2(cx - 260.0 * drop, 404.0), Vector2(cx + 260.0 * drop, 404.0), Color(col, .7 * drop), 1.5)
		var sc: float = clampf((t - .35) / .25, 0.0, 1.0)
		text_at_scale(ci, Vector2(cx, 436), "%d : %d" % [int(players[0].wins), int(players[1].wins)], 28, Color(INK, sc), 1.0 + .5 * pow(1.0 - sc, 3.0))
		var tally: float = clampf((t - .6) / .8, 0.0, 1.0)
		var nums: Array = []
		for pair in [stats.fired, stats.intercepted, stats.downed]:
			nums.append(int(round(float(pair[0]) * tally)))
			nums.append(int(round(float(pair[1]) * tally)))
		var line: String = words("呼叫 %d / %d · 拦截 %d / %d · 击落空袭机 %d / %d", "Called %d / %d · intercepted %d / %d · wings downed %d / %d") % nums
		text(ci, Vector2(cx, 478), line, 15, Color(INK, .45 * minf(1.0, (t - .6) * 3.0)))
		var items: Array = menu_items()
		for i in range(items.size()):
			draw_button(ci, items[i], clampf((t - 1.2 - .12 * i) / .3, 0.0, 1.0))
	if pause_k > 0.0:
		# Paused: the field drawn back behind a dark veil, the word settles in, a rule grows under
		# it, the score of the match, and the two choices rise into place one after the other.
		var e: float = ease_out(pause_k)
		ci.draw_rect(Rect2(Vector2(-400, -300), BASE + Vector2(800, 600)), Color(0, 0, 0, .68 * e))
		var sweep: float = fposmod(clock * .35, 1.0)
		ci.draw_rect(Rect2(Vector2(-400, -300 + (BASE.y + 600) * sweep), Vector2(BASE.x + 800, 2)), Color(1, 1, 1, .035 * e))
		text_at_scale(ci, Vector2(cx, 404), words("已暂停", "Paused"), 48, Color(INK, e), 1.08 - .08 * e)
		ci.draw_line(Vector2(cx - 220.0 * e, 432.0), Vector2(cx + 220.0 * e, 432.0), Color(AMBER, .5 * e), 1.2)
		text(ci, Vector2(cx, 360), words("第 %d 局 · %d : %d", "Round %d · %d : %d") % [round_no, int(players[0].wins), int(players[1].wins)], 14, Color(INK, .45 * e))
		if paused:
			var items: Array = menu_items()
			for i in range(items.size()):
				draw_button(ci, items[i], clampf(pause_k * 1.6 - .25 - .2 * i, 0.0, 1.0))

func draw_side(ci: CanvasItem, p: Dictionary) -> void:
	var side: int = p.side
	var col: Color = tone(side)
	var cx: float = CORE_X[side]
	# The core's health across the top of its half, the rounds won beside it.
	var x0: float = 60.0 if side == 0 else 960.0
	var bar_w: float = 580.0
	var life: float = float(p.hp) / CORE_HP
	var shown: float = float(p.shown_hp) / CORE_HP
	ci.draw_rect(Rect2(Vector2(x0, 50), Vector2(bar_w, 6)), Color(1, 1, 1, .08))
	var from_x: float = x0 if side == 0 else x0 + bar_w * (1.0 - shown)
	ci.draw_rect(Rect2(Vector2(from_x, 50), Vector2(bar_w * shown, 6)), Color(HOT, .6))
	from_x = x0 if side == 0 else x0 + bar_w * (1.0 - life)
	ci.draw_rect(Rect2(Vector2(from_x, 50), Vector2(bar_w * life, 6)), col)
	var who: String
	if not p.bot.is_empty():
		who = words("电脑 · ", "Computer · ") + {"easy": words("简单", "easy"), "normal": words("普通", "normal"), "hard": words("困难", "hard")}[str(p.bot.level)]
	else:
		who = words("黄方 · WASD", "Yellow · WASD") if side == 0 else words("蓝方 · 方向键", "Blue · arrows")
	text(ci, Vector2(x0 if side == 0 else x0 + bar_w, 40), who, 15, col, HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	text(ci, Vector2(x0 + bar_w if side == 0 else x0, 40), "%d" % int(ceil(float(p.hp))), 15, INK, HORIZONTAL_ALIGNMENT_RIGHT if side == 0 else HORIZONTAL_ALIGNMENT_LEFT)
	for i in range(wins_needed()):
		var at := Vector2((x0 + 8.0 + i * 16.0) if side == 0 else (x0 + bar_w - 8.0 - i * 16.0), 72.0)
		if i < int(p.wins):
			ci.draw_circle(at, 4.0, col)
		else:
			ci.draw_arc(at, 4.0, 0.0, TAU, 16, Color(col, .5), 1.2, true)
	if state not in ["live", "count", "codex"]:
		return
	# The two cards and the intercept slot, each named over its keys.
	for which in range(3):
		var y: float = CARD_Y[which] if which < 2 else SLOT_Y
		var id: String = str(p.cards[which]) if which < 2 else slot_of(p)
		if id == "":
			text(ci, Vector2(cx, y + 24.0), "· · ·", 16, Color(1, 1, 1, .2))
			continue
		var spec: Dictionary = SUPPORTS[id]
		var label: String = name_of(id)
		var tag: String = {"wing": words("空袭", "AIR"), "orbital": words("轨道", "ORBITAL"), "deploy": words("部署", "DEPLOY"), "jam": words("干扰", "JAM"), "guard": words("拦截", "GUARD")}[str(spec.kind)]
		var head_col: Color = col if which < 2 else Color(INK, .85)
		if which < 2 and not (p.jammed[which] as Array).is_empty():
			label += words(" · 被干扰", " · jammed")
			head_col = HOT
		text(ci, Vector2(cx, y - 10.0), tag + "  " + label, 15, head_col)
		if which == 2 and not slot_ready(p):
			text(ci, Vector2(cx, y + 58.0), words("冷却 %.1f 秒", "Cooling %.1fs") % float(p.guard_cd[id]), 12, DIM)
		elif cooling(p, which) > 0.0:
			text(ci, Vector2(cx, y + 58.0), words("冷却 %.1f 秒", "Cooling %.1fs") % cooling(p, which), 12, DIM)
	# The overload tier and the air wing's state, under the slot.
	var info_y: float = SLOT_Y + 78.0
	var bars: int = max_tier(p)
	for i in range(bars):
		var at := Vector2(cx - 12.0 * (bars - 1) + i * 24.0, info_y)
		ci.draw_rect(Rect2(at - Vector2(8, 3), Vector2(16, 6)), Color(HOT if i == 3 else col, .9) if i < int(p.tier) else Color(1, 1, 1, .12 if i < 3 else .25))
	var said: Array = notes.filter(func(n): return int(n.side) == side)
	if not said.is_empty():
		var n: Dictionary = said[-1]
		var u: float = float(n.age) / float(n.life)
		var pop: float = 1.0 + .3 * pow(1.0 - minf(1.0, u * 6.0), 3.0)
		text_at_scale(ci, Vector2(cx, 112.0 - 8.0 * u), str(n.text), 17, Color(n.col, 1.0 - smoothstep(.7, 1.0, u)), pop)
	var wing_line: String
	if bool(p.wing.down):
		wing_line = words("空袭机被击落 · 装填 %d 秒", "Air wing down · rearming %ds") % int(ceil(float(p.rearm)))
	elif float(p.rearm) > 0.0:
		wing_line = words("空袭机装填中 · %d 秒", "Air wing rearming · %ds") % int(ceil(float(p.rearm)))
	else:
		wing_line = words("空袭机 %d / %d", "Air wing %d / %d") % [int(p.sorties), WING_SORTIES]
	text(ci, Vector2(cx, info_y + 24.0), wing_line, 13, DIM)
	if float(p.lock) > 0.0:
		text(ci, Vector2(cx, info_y + 56.0), words("电磁脉冲 · 输入被封锁 %.1f 秒", "EMP · keys locked %.1fs") % float(p.lock), 16, HOT)
	elif bool(p.blinded):
		text(ci, Vector2(cx, info_y + 56.0), words("信号被屏蔽 · 下一次轨道打击会打偏", "Signal blacked out · next orbital strike drifts"), 15, Color(HOT, .9))
	if float(p.static_t) > 0.0:
		# The blackout hitting: their half breaks up in static for a moment.
		var half_x: float = 0.0 if side == 0 else BASE.x * .5
		var st: float = p.static_t
		for i in range(26):
			var y: float = fposmod(sin(float(i * 31 + int(clock * 30.0) * 7)) * 43758.5453, 1.0) * BASE.y
			var w: float = 40.0 + fposmod(sin(float(i * 17 + int(clock * 24.0))) * 9137.1, 1.0) * 360.0
			ci.draw_rect(Rect2(Vector2(half_x + fposmod(sin(float(i * 13 + int(clock * 20.0))) * 2711.7, 1.0) * (BASE.x * .5 - w), y), Vector2(w, 2.0)), Color(1, 1, 1, .25 * minf(1.0, st)))

func draw_arrows(ci: CanvasItem, at: Vector2, code: Array, col: Color, size: float) -> void:
	# A string's keys as small solid arrows, in a row from at.
	for i in range(code.size()):
		var c: Vector2 = at + Vector2(i * size * 1.25, 0.0)
		var v: Vector2 = way_vec(int(code[i]))
		var a: Vector2 = v.orthogonal()
		ci.draw_colored_polygon(PackedVector2Array([c + v * size * .5, c - v * size * .1 + a * size * .45, c - v * size * .1 - a * size * .45]), col)
		ci.draw_line(c - v * size * .1, c - v * size * .5, col, size * .22)

func draw_pick(ci: CanvasItem) -> void:
	# Picking: each side's eighteen in three columns, its eight lit in its colour, its cursor riding
	# the grid; the line of what the card under the cursor does beneath.
	var cx: float = BASE.x * .5
	var come: float = smoothstep(0.0, .35, pick_t)
	ci.draw_rect(Rect2(Vector2(-400, -300), BASE + Vector2(800, 600)), Color(0, 0, 0, .82 * come))
	text(ci, Vector2(cx, 112.0 - 10.0 * (1.0 - come)), words("选择出战支援", "Choose your supports"), 30, Color(INK, come))
	text(ci, Vector2(cx, 146.0), words("各选 8 种 · 拦截弹和防空齐射常驻，不用选", "Eight each · interceptor and flak are always there"), 14, Color(INK, .45 * come))
	var kinds := {"wing": words("空袭", "AIR"), "orbital": words("轨道", "ORBITAL"), "deploy": words("部署", "DEPLOY"), "jam": words("干扰", "JAM")}
	for side in range(2):
		var p: Dictionary = players[side]
		var col: Color = tone(side)
		var bot: bool = not p.bot.is_empty()
		var mine: Array = picked[side]
		var pcx: float = 400.0 if side == 0 else 1200.0
		var lag: float = smoothstep(0.0, .4, pick_t - .06 * side)
		var shake_x: float = sin(pick_shake[side] * 40.0) * pick_shake[side] * 6.0
		var who: String = words("黄方", "Yellow") if side == 0 else (words("蓝方", "Blue") if not bot else words("蓝方 · 电脑", "Blue · computer"))
		text(ci, Vector2(pcx, 200.0), who, 18, Color(col, lag))
		var count_col: Color = col if mine.size() == PICKS else Color(INK, .7)
		text(ci, Vector2(pcx + shake_x, 224.0), words("已选 %d / %d", "%d / %d picked") % [mine.size(), PICKS], 14, Color(count_col, lag))
		for i in range(CHOICES.size()):
			var id: String = CHOICES[i]
			var rect: Rect2 = pick_cell(side, i)
			var t: float = smoothstep(0.0, 1.0, clampf((pick_t - .02 * i - .08 * side) * 5.0, 0.0, 1.0))
			rect.position.y += 14.0 * (1.0 - t)
			var on: bool = mine.has(id)
			var cursor: bool = pick_cursor[side] == i and not bot
			var hovered: bool = hover == "card%d_%d" % [side, i]
			var spec: Dictionary = SUPPORTS[id]
			if on:
				ci.draw_texture_rect(soft, Rect2(rect.position + Vector2(-10, -4), rect.size + Vector2(20, 8)), false, Color(col, .16 * t))
				ci.draw_rect(Rect2(rect.position + Vector2(0, 6), Vector2(3, rect.size.y - 12)), Color(col, t))
			if cursor or hovered:
				var pulse: float = .6 + .4 * sin(clock * 8.0)
				ci.draw_line(rect.position + Vector2(10, rect.size.y - 3), rect.position + Vector2(rect.size.x - 10, rect.size.y - 3), Color(INK if not on else col, .7 * pulse * t), 1.6)
			var name_col: Color = col if on else (INK if cursor or hovered else Color(INK, .55))
			text(ci, rect.position + Vector2(14, 26), name_of(id), 17, Color(name_col, t), HORIZONTAL_ALIGNMENT_LEFT)
			text(ci, rect.position + Vector2(rect.size.x - 12, 25), str(kinds[str(spec.kind)]), 11, Color(INK, .35 * t), HORIZONTAL_ALIGNMENT_RIGHT)
			draw_arrows(ci, rect.position + Vector2(20, 45), spec.code, Color(col if on else INK, (.85 if on else .4) * t), 9.0)
		var under: String = CHOICES[pick_cursor[side]] if not bot else ""
		if hover.begins_with("card%d_" % side):
			under = CHOICES[int(hover.substr(6))]
		if under != "":
			text(ci, Vector2(pcx, 692.0), words(str(SUPPORTS[under].line[0]), str(SUPPORTS[under].line[1])), 14, Color(INK, .6 * lag))
		var keys: String = words("WASD 移动 · 空格 选 / 取消", "WASD move · Space pick") if side == 0 else words("方向键 移动 · 回车 选 / 取消", "Arrows move · Enter pick")
		if bot:
			keys = words("电脑已选好", "The computer has picked")
		text(ci, Vector2(pcx, 722.0), keys, 13, Color(col, .6 * lag))
	if pick_go >= 0.0:
		var go: float = 1.0 - pick_go / PICK_GO
		text(ci, Vector2(cx, 790.0), words("两方就绪 · %d 秒后开战", "Both ready · fighting in %d") % int(ceil(pick_go)), 20, Color(AMBER, .8 + .2 * sin(clock * 10.0)))
		ci.draw_line(Vector2(cx - 160.0, 806.0), Vector2(cx - 160.0 + 320.0 * go, 806.0), Color(AMBER, .9), 2.0)
	else:
		text(ci, Vector2(cx, 790.0), words("鼠标点卡也能选 · 两方都选满 8 种就开战 · Esc 返回", "Click cards too · both at eight and it begins · Esc back"), 13, DIM)
	var back: String = words("<  返回", "<  Back")
	text(ci, Vector2(64.0, 67.0), back, 16, Color(INK, .9) if hover == "unpick" else Color(INK, .45), HORIZONTAL_ALIGNMENT_LEFT)

func draw_codex(ci: CanvasItem) -> void:
	# The codex: the numbered list down the left, and over the left's half the card of the one shown:
	# its name, its string, what it does in numbers, how it is answered. It plays out on the field.
	var kinds := {"wing": words("空袭", "AIR"), "orbital": words("轨道", "ORBITAL"), "deploy": words("部署", "DEPLOY"), "jam": words("干扰", "JAM"), "guard": words("拦截", "GUARD")}
	ci.draw_texture_rect(soft, Rect2(Vector2(-260.0, 40.0), Vector2(1100.0, 820.0)), false, Color(0, 0, 0, .72))
	var back: String = words("<  返回", "<  Back")
	text(ci, Vector2(40.0, 67.0), back, 16, Color(INK, .9) if hover == "uncodex" else Color(INK, .45), HORIZONTAL_ALIGNMENT_LEFT)
	text(ci, Vector2(40.0, 112.0), words("攻 击 图 鉴", "A T T A C K   C O D E X"), 15, Color(AMBER, .9), HORIZONTAL_ALIGNMENT_LEFT)
	for i in range(CODEX.size()):
		var id: String = CODEX[i]
		var rect: Rect2 = codex_row(i)
		var on: bool = i == codex_pick
		var hovered: bool = hover == "entry%d" % i
		if on:
			ci.draw_texture_rect(soft, Rect2(rect.position + Vector2(-8, -2), rect.size + Vector2(16, 4)), false, Color(AMBER, .16))
			ci.draw_rect(Rect2(rect.position + Vector2(0, 5), Vector2(3, rect.size.y - 10)), AMBER)
		var col: Color = AMBER if on else (INK if hovered else Color(INK, .5))
		text(ci, rect.position + Vector2(12.0, 21.0), "%02d" % (i + 1), 13, Color(col, .7), HORIZONTAL_ALIGNMENT_LEFT)
		text(ci, rect.position + Vector2(44.0, 21.0), name_of(id), 16, col, HORIZONTAL_ALIGNMENT_LEFT)
		text(ci, rect.position + Vector2(rect.size.x - 6.0, 20.0), str(kinds[str(SUPPORTS[id].kind)]), 11, Color(INK, .3), HORIZONTAL_ALIGNMENT_RIGHT)
	# The card of the one shown.
	var id: String = CODEX[codex_pick]
	var spec: Dictionary = SUPPORTS[id]
	var x0: float = 320.0
	var notes_of: Array = CODEX_NOTES[id]   # (TODO 525: read through words(), so every language gets its own)
	text(ci, Vector2(x0, 150.0), "#%02d" % (codex_pick + 1), 18, Color(AMBER, .7), HORIZONTAL_ALIGNMENT_LEFT)
	text(ci, Vector2(x0, 196.0), name_of(id), 34, INK, HORIZONTAL_ALIGNMENT_LEFT)
	var tag: String = str(kinds[str(spec.kind)])
	if spec.has("cd"):
		tag += words("  ·  冷却 %d 秒", "  ·  %d s cooldown") % int(spec.cd)
	elif str(spec.kind) == "wing":
		tag += words("  ·  用空袭机的出击次数", "  ·  uses an air-wing sortie")
	text(ci, Vector2(x0, 226.0), tag, 14, Color(INK, .5), HORIZONTAL_ALIGNMENT_LEFT)
	draw_arrows(ci, Vector2(x0 + 10.0, 256.0), spec.code, AMBER, 18.0)
	text(ci, Vector2(x0, 302.0), words(str(spec.line[0]), str(spec.line[1])), 15, Color(INK, .8), HORIZONTAL_ALIGNMENT_LEFT)
	text(ci, Vector2(x0, 330.0), words(str(notes_of[0]), str(notes_of[2])), 14, Color(AMBER, .8), HORIZONTAL_ALIGNMENT_LEFT)
	text(ci, Vector2(x0, 356.0), words("怎么防：", "Answer: ") + words(str(notes_of[1]), str(notes_of[3])), 14, Color(ICE, .8), HORIZONTAL_ALIGNMENT_LEFT)
	for item in menu_items():
		if str(item[0]) == "replay":
			draw_button(ci, item)
	text(ci, Vector2(x0, 470.0), words("黄方放出，打蓝方核心；核心不掉血", "Yellow lets it go at Blue's core; no core takes damage"), 13, DIM, HORIZONTAL_ALIGNMENT_LEFT)
	text(ci, Vector2(x0, 494.0), words("上下 选择 · 回车 再放 · 鼠标可点 · Esc 返回", "Up/down choose · Enter again · click · Esc back"), 13, DIM, HORIZONTAL_ALIGNMENT_LEFT)

func draw_lobby(ci: CanvasItem) -> void:
	var cx: float = BASE.x * .5
	# A soft dark pool behind the menu so it reads over the live field; no frame.
	ci.draw_texture_rect(soft, Rect2(Vector2(cx - 560.0, 130.0), Vector2(1120.0, 640.0)), false, Color(0, 0, 0, .6))
	text(ci, Vector2(cx, 214), words("双 人 对 战", "D U E L"), 20, AMBER)
	text(ci, Vector2(cx, 286), words("核心攻防战", "Core Siege"), 58, INK)
	text(ci, Vector2(cx, 324), words("左 WASD · 右方向键 · 输入指令呼叫支援，打爆对方核心", "Left WASD · right arrows · key strings to call supports, break their core"), 15, DIM)
	var heads: Array = [words("对  手", "OPPONENT"), words("局  数", "ROUNDS")]
	for row in range(2):
		text(ci, Vector2(cx, ROW_Y[row] - 44.0), heads[row], 13, Color(AMBER, .9) if lobby_row == row else Color(INK, .38))
	for item in lobby_items():
		var id: String = item[0]
		var rect: Rect2 = item[1]
		if id.begins_with("opt"):
			var row: int = int(id.substr(3, 1))
			var picked: bool = int(id.substr(5)) == (opponent if row == 0 else length_pick)
			var on: bool = hover == id
			if picked:
				ci.draw_texture_rect(soft, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), false, Color(AMBER, .12))
			text(ci, Vector2(rect.get_center().x, rect.position.y + 29.0), str(item[2]), 19, AMBER if picked else (INK if on else Color(INK, .42)))
			if on and not picked:
				ci.draw_line(Vector2(rect.get_center().x - 10.0, rect.end.y - 4.0), Vector2(rect.get_center().x + 10.0, rect.end.y - 4.0), Color(INK, .5), 1.5)
		elif id == "back":
			var on: bool = hover == id
			text(ci, rect.position + Vector2(12.0, 25.0), str(item[2]), 16, Color(INK, .9) if on else Color(INK, .45), HORIZONTAL_ALIGNMENT_LEFT)
		elif id == "codex":
			var on: bool = hover == id
			text(ci, rect.position + Vector2(rect.size.x - 12.0, 25.0), str(item[2]), 16, Color(AMBER, 1.0) if on else Color(AMBER, .65), HORIZONTAL_ALIGNMENT_RIGHT)
	for row in range(2):
		# The pick's underline, sliding along the row as the pick changes.
		var y: float = ROW_Y[row] + 10.0
		ci.draw_line(Vector2(slide[row], y), Vector2(slide[row] + slide_w[row], y), AMBER, 2.0)
		ci.draw_texture_rect(soft, Rect2(Vector2(slide[row] - 6.0, y - 6.0), Vector2(slide_w[row] + 12.0, 12.0)), false, Color(AMBER, .35))
	# Start: the lines either side reach out and the arrows close in while it is the one in hand.
	var lit: float = start_lit
	var sy: float = START_Y
	text(ci, Vector2(cx, sy), words("开  始", "S T A R T"), 30, Color(AMBER.lerp(Color.WHITE, .35 * lit), .7 + .3 * lit))
	for sgn in [-1.0, 1.0]:
		var inner: float = cx + sgn * 80.0
		var outer: float = inner + sgn * (26.0 + 44.0 * lit)
		ci.draw_line(Vector2(inner, sy - 10.0), Vector2(outer, sy - 10.0), Color(AMBER, .3 + .6 * lit), 2.0)
		var tip: float = outer + sgn * (6.0 + 3.0 * sin(clock * 7.0) * lit)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(tip - sgn * 9.0, sy - 10.0), Vector2(tip, sy - 15.0), Vector2(tip, sy - 5.0)]), Color(AMBER, .3 + .6 * lit))
	if lit > 0.0:
		ci.draw_texture_rect(soft, Rect2(Vector2(cx - 120.0, sy - 40.0), Vector2(240.0, 50.0)), false, Color(AMBER, .1 * lit))
	if opponent > 0:
		text(ci, Vector2(cx, 664), words("你在左边，用 WASD；电脑在右边", "You are on the left with WASD; the computer takes the right"), 15, Color(AMBER, .8))
	text(ci, Vector2(cx, 702), words("鼠标点选 · 上下 选择 · 左右 切换 · 回车 开始 · Tab 攻击图鉴 · Esc 返回", "Click to pick · up/down choose · left/right change · Enter start · Tab codex · Esc back"), 14, DIM)
	# Each side's name under its ground, lit with its half.
	for side in range(2):
		var f: float = focus[side]
		var who: String = words("黄方 · WASD", "Yellow · WASD")
		var gear: String = words("重型操纵杆 · 弹膛装填", "Heavy stick · breech")
		if side == 1:
			who = words("蓝方 · 方向键", "Blue · arrow keys") if opponent == 0 else words("蓝方 · 电脑", "Blue · computer")
			gear = words("重型转盘 · 键帽冲压", "Heavy dial · struck keys")
		text(ci, Vector2(CORE_X[side], 772), who, 17, Color(tone(side), .45 + .55 * f))
		text(ci, Vector2(CORE_X[side], 798), gear, 13, Color(INK, .22 + .45 * f))
