extends RefCounted
const BodyFireModes = preload("res://scripts/body_fire_modes.gd")
const BattleSnapshot = preload("res://scripts/battle_snapshot.gd")
const Protocol = preload("res://scripts/protocol.gd")
const BodyArsenal = preload("res://scripts/body_arsenal.gd")
const LateGame = preload("res://scripts/late_game.gd")
# Last Light Protocol: cards held this run, star chart, doom level (see docs/LAST_LIGHT_PROTOCOL.md).
var proto = Protocol.new()
var roguelite: bool = Protocol.ROGUELITE  # see Protocol.ROGUELITE
# Chain reactions and arcs from protocol cards, resolved next frame with a budget.
var pending_strikes: Array[Dictionary] = []
signal draft_ready(reason: String)
signal fork_ready
signal speed_clear(bonus: float, saved: float)
signal wave_event(id: String)
signal status_fx(kind: String, from: Vector2, to: Vector2)
signal afterglow_gained(amount: int, reason: String)
var body_modes = BodyFireModes.new()
const CityBoss = preload("res://scripts/city_boss.gd")
const BossMoves = preload("res://scripts/boss_moves.gd")
var city_aim_point: Vector2 = Vector2.INF
var city_aim_held: bool = false
var city_mode: int = 0
var city_mode_next: int = 0

const Guidance = preload("res://scripts/projectile_guidance.gd")

signal members_removed(point: Vector2, weapon: int, members: int, kind: String)
signal pierced(origin: Vector2, destination: Vector2, weapon: int)

signal notice(message: String)
signal wave_closed(report: Dictionary)  # a wave ended: what killed what, for the wave report card (TODO 348)
signal checkpoint
signal stage_entered
signal fired(index: int, origin: Vector2, destination: Vector2, critical: bool)
signal turret_fired(slot: int, origin: Vector2, destination: Vector2, critical: bool)
signal body_fired(body_stage: int, slot: int, origin: Vector2, destination: Vector2, critical: bool)
signal body_converted(body_stage: int, slot: int)
signal body_starred(body_stage: int, slot: int, stars: int)
signal shell_burst(point: Vector2, radius: float, body_stage: int, critical: bool)
# Instant body attacks (beam / rail / chain / ring): the visual gets every point it touched.
signal body_strike(kind: String, body_stage: int, slot: int, origin: Vector2, destination: Vector2, points: PackedVector2Array, critical: bool)
signal ultimate_fired(kind: String, point: Vector2)
signal ultimate_impact(kind: String, point: Vector2)
signal prime_strike(prime: int, points: PackedVector2Array)
signal flattened(point: Vector2, radius: float, sides: int, heading: float, members: int)
signal ultimate_loot(point: Vector2, members: int, flight: float)
# New doomsday weapons report their real geometry so the visuals follow the sim.
signal droplet_pass(points: PackedVector2Array)
signal droplet_shatter(point: Vector2, radius: float, pieces: int, boss: bool)
signal droplet_arrive(point: Vector2)
# Fourier: the tour through every frozen threat (core first) and each hit along it.
signal fourier_tour(points: PackedVector2Array, fractions: PackedFloat32Array)
signal fourier_hit(point: Vector2, index: int, total: int)
signal string_snap(points: PackedVector2Array)
# Chapter weapons with their own attack geometry report what they touched.
signal weapon_strike(kind: String, index: int, origin: Vector2, destination: Vector2, points: PackedVector2Array, critical: bool)
signal retargeted(old_target: int, new_target: int)
signal focused(target_id: int)
signal hit(point: Vector2, weapon: int, amount: float, critical: bool, boss: bool, kind: String)
signal destroyed(point: Vector2, weapon: int, members: int, boss: bool, kind: String)
signal shield_broken(point: Vector2, radius: float)
signal enemy_split(point: Vector2, pieces: int)
signal minion_launched(point: Vector2)
signal arch_introduced(arch: String, title: String, id: int)

const Growth = preload("res://scripts/growth.gd")
const Campaign = preload("res://scripts/campaign.gd")
const Catalog = preload("res://scripts/catalog.gd")
# Rewards grow slower than enemy HP, so upgrades must outpace each wave (sawtooth growth).
const REWARD_HP_EXPONENT: float = 0.4
# Turrets are real shooters: each fires on its own staggered beat. Together they
# deal 5% of the whole arsenal's firepower per turret bought.
# Rounds fly at one fixed, fast speed (the old speed upgrade added nothing real).
const PROJECTILE_SPEED: float = 850.0
const TURRET_PERIOD: float = 0.25
const TURRET_SLOTS: int = 48
const TURRET_RINGS: Array[int] = [12, 16, 20]
# Celestial conversion: bodies drawn in each scale's scene can be clicked and
# turned into weapons. Each converted body fires on its own beat for a fixed
# share of the arsenal and keeps firing (from orbit round the core) in later scales.
const BODY_PERIOD: float = 0.4
const BODY_SHARE: float = 0.12
# One inherited orbit per chapter, in the clear bands between existing scene
# orbits. Late chapters keep enough circumference for the full inherited fleet.
const BODY_ORBIT_RADII: Array[float] = [0.0, 280.0, 245.0, 176.0, 215.0, 240.0, 208.0, 290.0, 290.0, 290.0]
const BODY_PRICE_GROWTH: float = 2.2
# Stars (TODO 348): a converted body can be raised three times; each star multiplies its own damage.
const STAR_MAX: int = 3
const STAR_GAIN: float = 1.5
const STAR_RATE: float = 1.4  # the second star: 40% faster
const STAR_PRICE: Array[float] = [3.0, 9.0, 27.0]  # in units of this chapter's first conversion
const SALVO_EVERY: float = 8.0  # the circuit's top body chip: every body fires together this often
# Celestial cannons lob slow heavy shells that burst over a whole area —
# their job is suppression: every threat in the blast takes the hit.
const BODY_SPEED: float = 520.0
const BODY_SPLASH: float = 95.0
const BODY_SPLASH_SHARE: float = 0.6
const BODY_SPLASH_LIMIT: int = 24
# Every celestial cannon has its own way of attacking. Slow, heavy attacks fire
# on fewer beats with the damage of the skipped beats folded in.
const ATTACK_EVERY: Dictionary = {"shell": 1, "swarm": 2, "beam": 1, "rail": 2, "chain": 1, "cluster": 2, "gravity": 5, "ring": 3, "wave": 2, "quake": 3, "meteor": 3, "prism": 2, "salvo": 2, "tide": 2, "kessler": 3, "induction": 2, "flare": 3, "crystal": 2, "vortex": 3, "bola": 2, "record": 2, "magnify": 3, "trisolar": 3, "hound": 2, "loom": 3, "pulsetrain": 2, "infall": 3, "darkmine": 3, "wall": 3, "quasar": 3, "chrono": 3, "ghost": 3, "goo": 3}
const SWARM_SPEED: float = 620.0
const SWARM_COUNT: int = 5
# Doomsday weapons, one per scale. Charged by time and by kills, fired by hand.
const ULT_KINDS: Array[String] = ["nuke", "photoid", "droplet", "foil", "fourier", "prime", "mandelbrot", "lightspeed", "pi", "strings"]
const ULT_NAMES: Array[String] = ["核弹打击", "光粒打击", "水滴", "一向弦", "傅里叶分解", "质数打击", "曼德博分形", "降低光速", "改写 π", "维度震荡"]
const ULT_TIME: float = 55.0
const ULT_PER_KILL: float = 0.0016
const ULT_KILL_RATE_CAP: float = 0.03
const ULT_BOSS_SHARE: float = 0.2
# Each further ultimate landing on the same colossus does this much of the last one, so all
# of them together take at most ULT_BOSS_SHARE / (1 - ULT_BOSS_FADE) (half) of its health.
const ULT_BOSS_FADE: float = 0.6
var fixed_boss_hit: bool = false  # an ultimate's share: no damage multipliers apply
# Chapters 7-10 (see late_game.gd): core overload, the new threats, colossus weak points.
signal late_event(kind: String, point: Vector2)
var overload_charge: float = 0.0
var overload_t: float = 0.0
var overload_cd: float = 0.0
var lever_wait: float = 0.0
var lever_busy: bool = false
var machine_cd: Dictionary = {}  # type -> seconds of cooldown left (machines.gd)
var machine_charge: Dictionary = {}  # type -> 0..1
var machine_used: Dictionary = {}  # type -> times worked
var machine_up: Array[String] = []  # out on the field, oldest first
var fly_t: float = 0.0
var quake_t: float = 0.0
var quake_full: float = 1.0
var machines_all: bool = false  # developer mode: a bought machine works in any chapter
var neutrino_up: bool = false  # the core has caught one: the code is up (core_lever.gd)
var neutrino_clock: float = 12.0
var knock_cd: float = 0.0
var execute_on: bool = false  # main.gd: the last blow is the player's in real play
var execute_t: float = 0.0
var execute_fire: bool = false
var gate_on: bool = false  # main.gd: the jump waits for the throttle in real play
var gate_wait: bool = false
var late_kills: int = 0
var fire_clock: float = 0.0  # turret and body beats; runs double during an overload
var special_clock: float = 6.0
var jammed: Dictionary = {}  # weapon index -> jammer id
var bastions: PackedVector2Array = []  # shields up this tick
var weak: Dictionary = {}
var weak_clock: float = 6.0
var boss_stun: float = 0.0
# Each weapon has a readable wind-up before it lands (impact times below).
const ULT_DURATION: Dictionary = {"nuke": 3.8, "photoid": 3.8, "droplet": 5.4, "foil": 6.6, "fourier": 6.8, "prime": 4.4, "mandelbrot": 5.6, "lightspeed": 7.4, "pi": 4.2, "strings": 6.6}
const NUKE_IMPACT: float = 1.5
const PHOTOID_IMPACT: float = 2.2
const PI_IMPACT: float = 2.0
const LIGHT_DOMAIN_SEAL: float = 4.6
const LIGHTSPEED_IMPACT: float = 6.0
# One-vector foil: a square sheet that opens slowly once the card has settled.
const FOIL_OPEN: float = 1.8
const FOIL_GROW: float = 3.4
const PRIMES: Array[int] = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
const NUKE_RADIUS: float = 300.0
# Droplet: in a single instant it threads every threat on the field, time holds
# for a heartbeat, then everything it passed through shatters into small bodies.
const DROPLET_PASS: float = 1.15
# The pass itself is visible: the drop tears through every stop in TRAVEL seconds,
# everything hangs for DROPLET_HOLD, then the stops detonate in path order.
const DROPLET_HOLD: float = 0.35
const DROPLET_CASCADE: float = 0.35
const DROPLET_SHATTER: float = 1.6
const DROPLET_FRAGMENT_CAP: int = 150
const FRAGMENT_REWARD: float = 0.3
# Enemy archetypes: one behaviour each, re-skinned per scale (ROSTER).
const ARCHES: Array[String] = ["swarm", "dart", "armored", "splitter", "shielded", "mother"]
const ARCH_HP: Dictionary = {"swarm": 1.0, "dart": 0.7, "armored": 1.8, "splitter": 0.8, "shielded": 1.0, "mother": 2.0}
# HP an archetype brings beyond its body: split children, shield, launched minions.
const ARCH_EXTRA: Dictionary = {"swarm": 0.0, "dart": 0.0, "armored": 0.0, "splitter": 0.35, "shielded": 0.5, "mother": 0.4}
const ARCH_LIFE: Dictionary = {"swarm": 1.0, "dart": 0.5, "armored": 1.55, "splitter": 1.0, "shielded": 1.05, "mother": 1.5}
const SPECIAL_SHARE: Array[float] = [0.25, 0.25, 0.25, 0.35, 0.35, 0.35, 0.45, 0.45, 0.45, 0.45]
const CHILD_REWARD: float = 0.5
const MOTHER_GAP: float = 3.0
const MOTHER_LAUNCHES: int = 4
# Per chapter: archetype -> [name, material]. Materials pick the sound and the kind.
const ROSTER: Array = [
	{"swarm": ["陨石碎屑", "rock"], "armored": ["铁陨石", "rock"]},
	{"swarm": ["太空垃圾", "metal"], "dart": ["侦察无人机", "metal"], "armored": ["失联卫星", "metal"]},
	{"swarm": ["小行星碎片", "rock"], "dart": ["外星高速截击机", "metal"], "armored": ["金属小行星", "rock"], "splitter": ["碎石堆小行星", "rock"]},
	{"swarm": ["环带冰晶碎片", "rock"], "dart": ["高速截击机编队", "metal"], "armored": ["外星重装战舰", "metal"], "splitter": ["双核彗星", "rock"], "shielded": ["等离子护盾舰", "metal"]},
	{"swarm": ["彗核集群", "rock"], "dart": ["长尾彗星", "rock"], "armored": ["巨型彗核", "rock"], "splitter": ["冰晶团", "rock"], "shielded": ["冰壳战舰", "metal"], "mother": ["彗星母巢", "rock"]},
	{"swarm": ["等离子团", "energy"], "dart": ["耀斑弹", "energy"], "armored": ["褐矮星", "energy"], "splitter": ["双星", "energy"], "shielded": ["日冕护盾舰", "metal"], "mother": ["星际方舟", "metal"]},
	{"swarm": ["星团流", "energy"], "dart": ["脉冲星碎片", "energy"], "armored": ["中子星", "energy"], "splitter": ["球状星团", "energy"], "shielded": ["磁层防御舰", "metal"], "mother": ["星系级母舰", "metal"]},
	{"swarm": ["矮星系", "energy"], "dart": ["相对论喷流", "energy"], "armored": ["椭圆星系", "energy"], "splitter": ["星系并合体", "energy"], "shielded": ["暗物质晕", "exotic"], "mother": ["星系团核心", "energy"]},
	{"swarm": ["类星体光点", "exotic"], "dart": ["伽马射线暴", "exotic"], "armored": ["宇宙长城段", "exotic"], "splitter": ["宇宙网节点", "exotic"], "shielded": ["暗能量泡", "exotic"], "mother": ["原初黑洞", "exotic"]},
	{"swarm": ["量子泡沫", "exotic"], "dart": ["快子", "exotic"], "armored": ["宇宙弦结", "exotic"], "splitter": ["婴儿宇宙", "exotic"], "shielded": ["膜泡", "exotic"], "mother": ["异宇宙裂隙", "exotic"]},
]
# The archetype each chapter introduces (shown once with a HUD tag).
const NEW_ARCH: Array[String] = ["armored", "dart", "splitter", "shielded", "mother", "", "", "", "", ""]
# Fourier: the swarm freezes into a signal; a chain of epicycles draws one closed
# curve through every threat, and each one bursts as the tip passes through it.
const FOURIER_SAMPLE: float = 0.55
const FOURIER_TRACE: float = 1.2
const FOURIER_TOUR_CAP: int = 220
# Mandelbrot: the set's boundary blooms out of the core and swallows the field.
const MANDEL_START: float = 0.9
const MANDEL_COVER: float = 3.5
# Dimensional resonance: threats are reduced to vibrating strings, driven to
# resonance by the shaking extra dimensions, then all snap at once.
const STRINGS_REVEAL: float = 1.3
const STRINGS_IMPACT: float = 4.4
const ULT_LOOT_DELAY: float = 1.0
const ULT_LOOT_FLIGHT: float = 1.8
# Campaign length: every per-stage table below has one entry per chapter.
const STAGE_COUNT: int = 10
const LAST_STAGE: int = STAGE_COUNT - 1
# The Steam Playtest (export feature "playtest", or --playtest by hand) is a cut-down build: the
# campaign ends after chapter 3, Core Siege has one enemy core (wave 10's), the duel is in (TODO 397),
# and its saves live apart from the full game's (user://steam_playtest).
const PLAYTEST_LAST: int = 2
static var playtest_forced: bool = false  # tests turn the Playtest on without the export feature

static func playtest() -> bool:
	return playtest_forced or OS.has_feature("playtest") or "--playtest" in OS.get_cmdline_user_args()

func final_stage() -> int:
	# The chapter whose boss ends the campaign.
	return PLAYTEST_LAST if playtest() else LAST_STAGE
const BODIES: Array = [
	[{"name": "西区摩天楼", "attack": "swarm", "form": "twin", "style": 0, "weapon": "楼顶防御炮台", "at": Vector2(150, 470), "size": 12.0}, {"name": "中央塔", "attack": "salvo", "form": "pods", "style": 0, "weapon": "塔顶导弹阵列", "at": Vector2(330, 455), "size": 12.0}, {"name": "东区高楼群", "attack": "quake", "form": "twin", "style": 1, "weapon": "楼顶防御炮台", "at": Vector2(860, 470), "size": 12.0}],
	[{"name": "月球", "attack": "tide", "form": "crescent", "style": 1, "weapon": "月轨主炮", "orbit": 247.0, "angle": -0.13, "speed": 0.05, "size": 13.0}, {"name": "近地空间站", "attack": "kessler", "form": "panels", "style": 1, "weapon": "轨道炮站", "orbit": 190.0, "angle": 2.1, "speed": 0.11, "size": 8.0}, {"name": "同步轨道卫星", "attack": "induction", "form": "dish", "style": 3, "weapon": "感应卫星", "orbit": 190.0, "angle": 4.3, "speed": 0.11, "size": 8.0}],
	[{"name": "水星", "attack": "cluster", "form": "tri", "style": 0, "weapon": "水星轨道炮", "orbit": 70.0, "angle": 0.2, "speed": 0.03, "size": 6.0}, {"name": "金星", "attack": "wave", "form": "penta", "style": 2, "weapon": "金星炮", "orbit": 118.0, "angle": 1.92, "speed": 0.018, "size": 8.0}, {"name": "火星", "attack": "meteor", "form": "star4", "style": 4, "weapon": "火星轨道炮", "orbit": 215.0, "angle": 3.64, "speed": 0.012, "size": 8.0}, {"name": "灶神星", "attack": "swarm", "form": "potato", "style": 1, "weapon": "小行星带防御阵列", "orbit": 272.0, "angle": 5.0, "speed": 0.008, "size": 7.0}, {"name": "太阳", "attack": "flare", "form": "dyson", "style": 3, "weapon": "戴森球", "orbit": 0.0, "angle": 0.0, "speed": 0.0, "size": 42.0, "disc": false}],
	[{"name": "木星", "attack": "gravity", "form": "octa", "style": 1, "weapon": "木星重炮", "orbit": 92.0, "angle": 5.36, "speed": 0.02, "size": 13.0}, {"name": "土星", "attack": "ring", "form": "ringed", "style": 2, "weapon": "土星环轨道炮", "orbit": 148.0, "angle": 0.8, "speed": 0.014, "size": 11.0}, {"name": "天王星", "attack": "crystal", "form": "tilted", "style": 5, "weapon": "天王星炮", "orbit": 205.0, "angle": 2.6, "speed": 0.009, "size": 9.0}, {"name": "海王星", "attack": "vortex", "form": "trident", "style": 3, "weapon": "海王星轨道炮", "orbit": 255.0, "angle": 4.1, "speed": 0.007, "size": 9.0}, {"name": "冥王星", "attack": "bola", "form": "binary", "style": 0, "weapon": "冥王星—冥卫一双星炮", "orbit": 296.0, "angle": 1.5, "speed": 0.005, "size": 6.0}],
	[{"name": "旅行者 1 号", "note": "165 AU", "attack": "record", "form": "probe", "style": 2, "weapon": "旅行者信标", "orbit": 150.0, "angle": -0.55, "speed": 0.004, "size": 7.0}, {"name": "塞德娜", "note": "937 AU", "attack": "quake", "form": "sedna", "style": 4, "weapon": "塞德娜冰核炮", "orbit": 232.0, "angle": 3.9, "speed": 0.006, "size": 7.0}, {"name": "海尔－波普彗星", "note": "370 AU", "attack": "meteor", "form": "comet", "style": 1, "weapon": "彗尾炮", "orbit": 284.0, "angle": 0.6, "speed": 0.01, "size": 8.0}, {"name": "太阳引力透镜", "note": "550 AU", "attack": "magnify", "form": "lens", "style": 3, "weapon": "引力透镜炮", "orbit": 182.0, "angle": 2.45, "speed": 0.003, "size": 9.0}, {"name": "奥尔特彗核群", "note": "~50,000 AU", "attack": "cluster", "form": "ice", "style": 5, "weapon": "彗核炮阵列", "orbit": 258.0, "angle": 5.3, "speed": 0.004, "size": 8.0}],
	[{"name": "半人马座 α", "note": "4.37 ly", "attack": "trisolar", "form": "trinary", "style": 3, "weapon": "三体星炮", "orbit": 112.0, "angle": -0.7, "speed": 0.004, "size": 9.0}, {"name": "天狼星", "note": "8.6 ly", "attack": "hound", "form": "star5", "style": 3, "weapon": "天狼星炮", "orbit": 168.0, "angle": 2.2, "speed": 0.003, "size": 8.0}, {"name": "巴纳德星", "note": "5.96 ly", "attack": "swarm", "form": "star4", "style": 0, "weapon": "巴纳德星轨道炮", "orbit": 138.0, "angle": 1.0, "speed": 0.0035, "size": 6.0}, {"name": "织女星", "note": "25 ly", "attack": "loom", "form": "star7", "style": 2, "weapon": "织女星炮", "orbit": 250.0, "angle": 4.2, "speed": 0.002, "size": 7.0}, {"name": "大角星", "note": "36.7 ly", "attack": "quake", "form": "star8", "style": 5, "weapon": "大角星炮", "orbit": 288.0, "angle": 3.1, "speed": 0.0018, "size": 8.0}],
	[{"name": "参宿四", "note": "548 ly", "attack": "quake", "form": "star6", "style": 4, "weapon": "红巨星炮", "orbit": 230.0, "angle": 1.7, "speed": 0.015, "size": 9.0}, {"name": "蟹状星云脉冲星", "note": "6,500 ly", "attack": "pulsetrain", "form": "pulsar", "style": 2, "weapon": "蟹云脉冲炮", "orbit": 172.0, "angle": 3.6, "speed": 0.017, "size": 7.0}, {"name": "半人马座 ω", "note": "17,000 ly", "attack": "cluster", "form": "globular", "style": 1, "weapon": "球状星团炮", "orbit": 262.0, "angle": 5.4, "speed": 0.011, "size": 9.0}, {"name": "大麦哲伦云", "note": "160,000 ly", "attack": "meteor", "form": "spiral", "style": 3, "weapon": "麦哲伦阵列", "orbit": 305.0, "angle": 0.35, "speed": 0.006, "size": 14.0, "disc": false}, {"name": "小麦哲伦云", "note": "200,000 ly", "attack": "swarm", "form": "spiral", "style": 0, "weapon": "麦哲伦副阵", "orbit": 296.0, "angle": 0.95, "speed": 0.006, "size": 11.0, "disc": false}, {"name": "银心黑洞", "note": "26,000 ly", "attack": "gravity", "form": "hole", "style": 5, "weapon": "黑洞引擎", "orbit": 0.0, "angle": 0.0, "speed": 0.0, "size": 14.0}],
	[{"name": "仙女座星系", "note": "2.5 Mly", "attack": "swarm", "form": "spiral", "style": 4, "weapon": "仙女座阵列", "at": Vector2(590, 410), "size": 16.0, "disc": false}, {"name": "三角座星系", "note": "2.7 Mly", "attack": "wave", "form": "spiral", "style": 2, "weapon": "三角座防御阵列", "at": Vector2(408, 420), "size": 13.0, "disc": false}, {"name": "室女座星系团", "note": "54 Mly", "attack": "infall", "form": "cluster", "style": 2, "weapon": "室女座引擎", "at": Vector2(305, 210), "size": 16.0, "disc": false}, {"name": "后发座星系团", "note": "320 Mly", "attack": "darkmine", "form": "cluster", "style": 5, "weapon": "后发座引擎", "at": Vector2(735, 170), "size": 16.0, "disc": false}, {"name": "巨引源", "note": "250 Mly", "attack": "gravity", "form": "attractor", "style": 4, "weapon": "巨引源引擎", "at": Vector2(205, 470), "size": 14.0, "disc": false}, {"name": "拉尼亚凯亚超星系团", "note": "520 Mly", "attack": "quake", "form": "node", "style": 5, "weapon": "超星系团引擎", "at": Vector2(800, 455), "size": 12.0, "disc": false}],
	[{"name": "斯隆长城", "note": "1.4 Gly", "attack": "wall", "form": "wall", "style": 5, "weapon": "长城引擎", "node": 5, "size": 8.0, "disc": false}, {"name": "武仙－北冕座长城", "note": "10 Gly", "attack": "wave", "form": "wall", "style": 3, "weapon": "武仙长城引擎", "node": 9, "size": 8.0, "disc": false}, {"name": "极远类星体", "note": "13 Gly", "attack": "quasar", "form": "quasar", "style": 2, "weapon": "类星体喷流", "node": 14, "size": 8.0, "disc": false}, {"name": "宇宙微波背景", "note": "46.5 Gly", "attack": "ring", "form": "cmb", "style": 4, "weapon": "背景辐射炮", "node": 20, "size": 9.0, "disc": false}, {"name": "宇宙微波背景冷斑", "note": "3 Gly", "attack": "gravity", "form": "void", "style": 5, "weapon": "冷斑引擎", "node": 26, "size": 9.0, "disc": false}, {"name": "牧夫座空洞", "note": "700 Mly", "attack": "meteor", "form": "void", "style": 1, "weapon": "虚空引擎", "node": 31, "size": 9.0, "disc": false}],
	[{"name": "第五维", "attack": "chrono", "form": "calabi", "style": 5, "weapon": "第五维共振器", "orbit": 236.0, "angle": 0.52, "speed": 0.01, "size": 10.0, "disc": false}, {"name": "第六维", "attack": "ghost", "form": "calabi", "style": 2, "weapon": "第六维共振器", "orbit": 236.0, "angle": 1.57, "speed": 0.01, "size": 10.0, "disc": false}, {"name": "第七维度", "attack": "goo", "form": "calabi", "style": 3, "weapon": "七维共振器", "orbit": 236.0, "angle": 2.62, "speed": 0.01, "size": 10.0, "disc": false}, {"name": "第八维", "attack": "wave", "form": "calabi", "style": 4, "weapon": "第八维共振器", "orbit": 236.0, "angle": 3.67, "speed": 0.01, "size": 10.0, "disc": false}, {"name": "第九维", "attack": "gravity", "form": "calabi", "style": 1, "weapon": "第九维共振器", "orbit": 236.0, "angle": 4.71, "speed": 0.01, "size": 10.0, "disc": false}, {"name": "第十维", "attack": "ring", "form": "calabi", "style": 0, "weapon": "第十维共振器", "orbit": 236.0, "angle": 5.76, "speed": 0.01, "size": 10.0, "disc": false}],
]
const WAVE_GROUPS: Array[int] = [32, 48, 64, 80, 104, 128, 160, 192, 224, 256]
# Waves hold three times the threats at a third of the bounty each: a flood on
# screen with the same economy.
const WAVE_SCALE: int = 3
# Extra volume per wave (full HP and bounty per threat): the flood lasts longer.
const WAVE_VOLUME: int = 1
# Threats arrive as one continuous flood: a steady stream that is topped up at
# once whenever the field thins out, so a stronger defense simply devours it faster.
var catalog = Catalog.new()
var rng := RandomNumberGenerator.new()
var mode: String = "title"
var stage: int = 0
var wave: int = 1
var money: float = 0.0
var health: float = 100.0
var landing_source: String = "main"
var burst_style: String = ""  # which look the next shell_burst takes (TODO 364); "" is the plain blast ring
var credit: String = ""  # "body" / "turret" while their hits land, so the breakdown names them apart from the guns
# Material of the threat behind the latest hit/destroyed signal (rock, metal, energy, exotic).
var event_mat: String = "rock"
# Archetypes already introduced to the player (saved), and work queued during the enemy pass.
var introduced: Array = []
var pending_splits: Array[Dictionary] = []
var pending_minions: Array[Dictionary] = []
var arch_norm_cache: Dictionary = {}
var levels: Dictionary = {"damage": 0, "speed": 0, "reload": 0, "crit": 0, "area": 0, "pierce": 0, "targets": 0, "turrets": 0}
var owned: Array[bool] = [true, false, false, false, false, false, false, false, false, false]
var automation: bool = false
var paused: bool = false
var manual_held: bool = false
var manual_queued: bool = false
var priority_id: int = -1
var elapsed: float = 0.0
var wave_elapsed: float = 0.0
var mode_time: float = 0.0
var spawn_clock: float = 0.0
# Converted celestial bodies: one bitmask per scale.
var bodies: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var wells: Array[Dictionary] = []
var arsenal: Array[Dictionary] = []  # named body weapons in flight (body_arsenal.gd)
var arsenal_usec: int = 0  # time spent advancing them (perf captures read it)
var ult_charge: float = 0.0
var ult_deaths: int = 0
var ult: Dictionary = {}
var reward_batches: Array[Dictionary] = []
var external_reward_clock: bool = false
var deferred_kill: bool = false
var boss_reward_queued: bool = false
var spawn_hold: float = 0.0
# Space threats materialise along the visible edge of the screen; the view
# reports its visible field rectangle here (the default matches a 16:9 window).
var spawn_rect: Rect2 = Rect2(-250, -10, 1500, 640)
# Right after a scale jump the field is topped up one group at a time, so the
# new scale fills in as a stream instead of a sudden ring of threats.
var topup_clock: float = 0.0
# Seconds since a doomsday weapon's spawn hold ended: the field refills gradually.
var refill: float = 99.0
# Seconds of calm after a scale jump before the first threat may spawn.
var grace: float = 0.0
const STAGE_GRACE: float = 4.0
# Boss escorts: every boss brings its own retinue and keeps launching more.
# Main guns stay on the boss; turrets and celestial cannons clear escorts.
# An escort that reaches the core shortens the boss's impact countdown.
const ESCORT_OPENING: Array[int] = [10, 12, 13, 14, 15, 16, 18, 20, 22, 24]
const ESCORT_BATCH: Array[int] = [3, 4, 4, 5, 5, 5, 6, 6, 7, 7]
const ESCORT_PERIOD: Array[float] = [3.2, 3.0, 2.9, 2.8, 2.7, 2.6, 2.5, 2.4, 2.2, 2.1]
const ESCORT_PENALTY: float = 0.6
var escort_clock: float = 0.0
var boss_penalty: float = 0.0
signal boss_launched(point: Vector2, count: int)
# Boss skills: a readable wind-up, then a signature attack. Some can be broken
# by dealing enough damage during the wind-up. Below half HP the boss enrages.
signal boss_skill(event: String, kind: String, point: Vector2)
const BOSS_SKILLS: Array[String] = ["meteor_rain", "tidal_shield", "summon", "siege_beam", "meteor_rain", "corona", "magnetic_field", "summon", "devour", "siege_beam"]
const SKILL_NAMES: Dictionary = {"tidal_tear": "潮汐撕裂", "tidal_tear3": "潮汐撕裂", "meteor_rain": "陨石雨", "tidal_shield": "潮汐护盾", "siege_beam": "攻城主炮", "corona": "日冕物质抛射", "summon": "舰队增援", "devour": "吞噬", "magnetic_field": "磁场偏转", "slab_drop": "断块坠击", "suppress_pulse": "压制脉冲", "barrage": "饱和轰炸", "coma_shield": "彗发屏蔽", "tail_sweep": "彗尾扫荡", "circuit_cut": "熔断电路", "ring_quake": "环形星震", "summon_ii": "舰队增援·二型", "mirror_nave": "镜面拱门", "time_dilation": "时间膨胀", "siege_beam_ii": "攻城主炮·二型", "echo_collapse": "碰撞共振"}
const SKILL_WINDUP: Dictionary = {"tidal_tear": 2.2, "tidal_tear3": 2.4, "meteor_rain": 1.6, "tidal_shield": 1.2, "siege_beam": 2.4, "corona": 1.8, "summon": 1.8, "devour": 2.6, "magnetic_field": 1.4, "slab_drop": 1.8, "suppress_pulse": 2.0, "barrage": 1.6, "coma_shield": 1.2, "tail_sweep": 1.4, "circuit_cut": 1.8, "ring_quake": 1.6, "summon_ii": 1.8, "mirror_nave": 2.0, "time_dilation": 1.8, "siege_beam_ii": 3.0, "echo_collapse": 3.0}
const SKILL_ACTIVE: Dictionary = {"tidal_tear": .8, "tidal_tear3": 1.4, "meteor_rain": 1.2, "tidal_shield": 3.0, "siege_beam": 1.0, "corona": 1.4, "summon": 1.0, "devour": 1.2, "magnetic_field": 3.6, "slab_drop": .6, "suppress_pulse": .4, "barrage": 1.2, "coma_shield": 3.0, "tail_sweep": 1.5, "circuit_cut": 4.0, "ring_quake": 1.0, "summon_ii": 1.0, "mirror_nave": 4.0, "time_dilation": 5.0, "siege_beam_ii": 1.2, "echo_collapse": .8}
# Magnetar: while its field is up, rounds flying at it are bent away and miss.
# Instant attacks (lances, beams, webs, waves, sweeps) are not deflected.
const MAGNET_FIELD: float = 2.6
const MAGNET_DEFLECT: float = 0.65
signal shot_deflected(point: Vector2, heading: Vector2, turned: float)
const SKILL_BREAKABLE: Array[String] = ["siege_beam", "devour", "siege_beam_ii", "echo_collapse"]
const SKILL_BREAK_SHARE: float = 0.04
var skill: Dictionary = {}
var skill_clock: float = 6.0
var enraged: bool = false
# Signature moves (scripts/boss_moves.gd): the opening after a break, this fight's tally, phase.
var boss_open: float = 0.0
var boss_breaks: int = 0
var boss_bigs: int = 0
var boss_moves_used: int = 0
var boss_phase: int = 1
const TOPUP_GAP: float = 0.14
# Wave opening (TODO 372): a space wave no longer floods in at once. Threats come in batches of
# 1, 2, 3, 4 ... groups, RAMP_GAP apart, until the field holds its usual number; then the
# schedule and the top-up take over as before. Ramp groups come out of the wave's own budget.
const RAMP_GAP: float = 0.8
const RAMP_MAX: int = 9
var ramp_on: bool = false
var ramp_batch: int = 1
var ramp_clock: float = 0.0
const FLOOD_GAP: float = 0.05
# Developer switches: no cooldown (always charged, re-fire mid-strike) and a
# forced weapon so any scale's doomsday weapon can be tested anywhere.
var ult_unlimited: bool = false
var ult_override: String = ""
var spawn_left: int = 0
var wave_total: int = 0
var wave_killed: int = 0
var kills: int = 0
var attempts: int = 0
# Breach rewind (TODO 379): when the line breaks, the core winds time back to the start of the
# wave. Threat positions are a function of age, so every threat flies back along its own path to
# where it came in while the defense refills; then the field is empty and the result card comes
# up. Each rewind leaves a crack in the core for the rest of the chapter (drawn only).
const REWIND_TIME := 1.8
# Auto operation (TODO 379): 0 everything by hand; 1 the field's machines (lever, cord, hammer,
# knife, the neutrino code) go off by themselves when their window runs out, at AUTO_POWER; 2 the
# ultimate too, AUTO_ULT_WAIT s after it is ready. By hand is always the full effect. Set by main
# from the player's settings; machine_power is the share the machine now going off works at.
const AUTO_POWER := .6
# Calling the wave early (TODO 379): in a space wave the player can bring the rest of the wave's
# threats in now (CALL_RATE times as fast). The flood's income for the wave, which waiting would
# have earned, is paid at once, no more and no less; the time saved earns nothing extra.
const CALL_RATE := 8.0
# Difficulty peaks (TODO 379): the chapter's curve is a saw with three teeth. Wave 4 brings an elite
# pack from one edge, wave 7 a vanguard (the chapter's colossus, smaller, launching escorts), wave
# 10 the colossus itself. Each is warned PEAK_WARN s ahead. The pack and the vanguard are sized
# to the defense as it stands (seconds of the larger of its nominal fire and the damage it has
# really dealt this wave), cannot be slowed, and lose at most a share of their life a second
# (PACK_CAP, VAN_CAP): a defense of any strength cannot simply erase them. What reaches the core
# takes the line in proportion to the life it still has (PACK_HIT, VAN_HIT at full life), so a
# strong defense loses a third to a half of its line and rarely falls.
const PEAK_WAVES := {4: "pack", 7: "vanguard"}
const PEAK_AT := .3  # share of the wave's schedule
const PEAK_WARN := 3.0
const PACK_COUNT := 8
const PACK_SECONDS := 6.0
const PACK_LIFE := 12.0
const PACK_CAP := .06
const PACK_HIT := 15.0
const VAN_SECONDS := 4.0
const VAN_LIFE := 20.0
const VAN_CAP := .045  # TODO 396: with the ultimate fired it can just be brought down; without, it barely reaches the core
const VAN_HIT := 70.0
const VAN_GAP := 3.2  # its one move: a ring of escorts, this often
const VAN_ESCORTS := 3
const VAN_BOUNTY := .25  # of the wave's income, for bringing it down
const ULT_PEAK_SHARE := .35  # of a peak threat's life, per doomsday strike
const PEAK_HIT_SHARE := .2  # of its life, from the knife or the core's burst
static var PEAK_SCALE: float = 1.0  # (tests: one knob on both peaks' strength)
# 6.3 (user 11-29, A): peaks follow a FIXED design curve — never the player's live DPS. Each chapter's
# factor is a typical sharp player's nominal DPS over the wave's plain-threat reference (100 x
# hp_scale), measured by tests/difficulty_probe.gd before the big upgrades were strengthened
# (chapters 4 and 7's vanguard filled in log-space between neighbours). Index = stage (1 = chapter 2).
const PEAK_K := {
	"pack": [0, 814.8, 3.108e+06, 9.654e+06, 6.372e+07, 5.079e+08, 8.1e+08, 5.79e+09, 5.343e+12, 4.605e+13],
	"van": [0, 2978, 3.339e+04, 1.716e+06, 1.562e+06, 1.624e+07, 2.323e+07, 1.208e+09, 2.464e+11, 1.632e+12],
}
const PACK_T := 8.0   # the whole pack: seconds of that typical DPS, all on it
const VAN_T := 16.0   # the vanguard: seconds of it (life 20 s: the ultimate makes it comfortable)
var peak_state: int = 0  # 0 not yet, 1 warned, 2 came
var peak_from: Vector2 = Vector2.ZERO
var van: Dictionary = {}
var van_id: int = -1
var van_leaked: bool = false
signal peak_warned(kind: String, from: Vector2)
signal peak_came(kind: String, from: Vector2)
signal vanguard_down(at: Vector2, bounty: float)
# Scale-jump refactor (TODO 399): research, the civilization network's nodes, the energy split (civ.gd).
var research: float = 0.0
var nodes: Dictionary = {}  # "stage" -> level
var energy_split: Array = [1.0, 0.0, 0.0]  # firepower / research / autonomy
var protocol: String = ""  # the main protocol: volley / arc / blast (civ.gd)
var body_roles: Dictionary = {}  # "stage:slot" -> clear / pierce / support (step 6)
var modules_off: Array = []  # autonomy modules the player switched off (TODO 399 step 5)
var spec_spent: float = 0.0      # research paid into this protocol's specialisations (refunded on a change)
var node_base: float = 0.0       # 6.3: the node price anchor, set as each chapter begins
var spec_state: Dictionary = {}   # 6.2 running counters: streak target/count, arc hits
var auto_body_rate: float = 1.0  # V3.0.1: spare autonomy energy speeds the bodies (Civ.tick sets it)
var split_seen: bool = false
# Zones (TODO 417): every wave of a chapter is a place to hold; zone_max[stage] = the highest wave
# held there (11 once its colossus is down). auto_push off = the wave just held runs again.
var zone_max: Dictionary = {}
var frontier: int = -1   # the furthest chapter reached, while the core is back in an earlier one
signal stage_changed()   # the core jumped to another chapter (not a scale jump forward)
signal zone_opened(stage_index: int, wave_index: int)  # a new zone just opened (11 = the colossus)
var auto_push: bool = true  # TODO 429: the player's switch (on by default from chapter 2); chapter 1 always pushes until the first breach
var farm_open: bool = false  # TODO 429: the first breach opened going back to farm (and the switch in chapter 1)
var mastery_zone: String = ""  # TODO 429: the zone whose fast clears are stacking
var mastery: int = 0           # its stacks: +5% bounty each, at most 10
var quick_break: bool = false  # the wave just held fell inside FAST_CLEAR: no report, a short breath
var manual_picks: int = 0      # tutorial: the player has picked a target by hand  # the chapter-4 "split is open" hint has been answered
var specs: Array = []      # its specialisations owned
signal protocol_changed(p: String)
signal research_gained(amount: float)
signal node_added(stage_index: int)

func peak_kind() -> String:
	if stage <= 0 or siege or mode != "wave":
		return ""
	return str(PEAK_WAVES.get(wave, ""))

func peak_left() -> float:
	return maxf(0.0, wave_seconds() * PEAK_AT - wave_elapsed) if peak_state == 1 else -1.0

func peak_hp(kind: String) -> float:
	# The fixed curve (6.3): the wave's plain-threat reference times the chapter's factor and time.
	var k: Array = PEAK_K[kind]
	var factor: float = float(k[clampi(stage, 0, k.size() - 1)])
	return maxf(1.0, 100.0 * hp_scale() * factor * (PACK_T if kind == "pack" else VAN_T) * PEAK_SCALE)

func update_peak(delta: float) -> void:
	var kind: String = peak_kind()
	if kind != "" and peak_state < 2:
		var due: float = wave_seconds() * PEAK_AT
		if peak_state == 0 and (wave_elapsed >= due - PEAK_WARN or called_early):
			peak_state = 1
			var away: Vector2 = defense_position() + Vector2.from_angle(rng.randf() * TAU) * 4000.0
			peak_from = (away - defense_position()).limit_length(4000.0) + defense_position()
			peak_from = edge_toward(peak_from)
			peak_warned.emit(kind, peak_from)
		if peak_state == 1 and (wave_elapsed >= due or called_early):
			peak_state = 2
			spawn_peak(kind)
			peak_came.emit(kind, peak_from)
	update_vanguard(delta)

func edge_toward(far: Vector2) -> Vector2:
	# Where a line from the core toward a far point leaves the spawn rectangle.
	var c: Vector2 = defense_position()
	var d: Vector2 = (far - c).normalized()
	var t: float = 1e9
	var r: Rect2 = spawn_rect
	if absf(d.x) > .0001:
		t = minf(t, ((r.end.x if d.x > 0 else r.position.x) - c.x) / d.x)
	if absf(d.y) > .0001:
		t = minf(t, ((r.end.y if d.y > 0 else r.position.y) - c.y) / d.y)
	return c + d * maxf(0.0, t)

func spawn_peak(kind: String) -> void:
	var core: Vector2 = defense_position()
	var inward: Vector2 = (core - peak_from).normalized()
	if kind == "pack":
		var each: float = peak_hp("pack") / PACK_COUNT
		for i in range(PACK_COUNT):
			var origin: Vector2 = peak_from + inward.orthogonal() * (i - (PACK_COUNT - 1) * .5) * 46.0 - inward * rng.randf_range(0.0, 70.0)
			add_peak_enemy(origin.clamp(spawn_rect.position, spawn_rect.end), each, PACK_LIFE * rng.randf_range(.92, 1.08), 21.0, {"hit_full": PACK_HIT})
	else:
		var hp: float = peak_hp("van")
		var radius: float = (68.0 + stage * 4.0) * .55
		van = add_peak_enemy(peak_from, hp, VAN_LIFE, radius, {"vanguard": str(stage_data().boss_kind), "van_max": hp, "van_t": 2.0, "hit_full": VAN_HIT})
		van_id = int(van.id)
		van_leaked = false

func add_peak_enemy(origin: Vector2, hp: float, life: float, radius: float, extra: Dictionary) -> Dictionary:
	var e: Dictionary = enemy_pool.pop_back() if not enemy_pool.is_empty() else {}
	e.clear()
	serial += 1
	var roster: Dictionary = ROSTER[clampi(stage, 0, LAST_STAGE)]
	var entry: Array = roster.get("armored", roster.swarm)
	var alien: bool = str(entry[1]) == "metal"
	var end: Vector2 = defense_position() + (origin - defense_position()).normalized() * 68.0
	e.merge({"id": serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": life / proto.mult("speed"), "members": 1, "initial_members": 1, "unit_hp": hp, "hp": hp, "kind": "elite_ship" if alien else "heavy", "elite": true, "seed": rng.randi_range(1, 99999), "reserved": 0.0, "radius": radius, "boss": false, "dead": false})
	e.merge({"arch": "armored", "mat": str(entry[1]), "title": TranslationServer.translate("先锋舰") if extra.has("vanguard") else str(entry[0]), "base_hp": hp, "art": "%d_armored" % clampi(stage, 0, LAST_STAGE), "peak": true})
	e.merge(extra)
	enemies.append(e)
	enemies_by_id[int(e.id)] = e
	return e

func update_vanguard(delta: float) -> void:
	if van_id < 0:
		return
	var gone: bool = van.is_empty() or int(van.get("id", -1)) != van_id or bool(van.get("dead", true))
	if gone:
		if not van_leaked:
			var bounty: float = maxi(1, wave_total) * member_reward() * VAN_BOUNTY
			money += bounty
			Civ.earn(self, Civ.R_VANGUARD)
			vanguard_down.emit(Vector2(van.get("pos", defense_position())) if int(van.get("id", -1)) == van_id else defense_position(), bounty)
		van_id = -1
		van = {}
		return
	# Its one move: every VAN_GAP s a ring of escorts leaves it for the core.
	van.van_t = float(van.van_t) - delta
	if float(van.van_t) <= 0.0 and float(van.age) / float(van.lifetime) < .85:
		van.van_t = VAN_GAP
		var at: Vector2 = Vector2(van.pos)
		for j in range(VAN_ESCORTS):
			spawn_enemy(group_size())
			var e: Dictionary = enemies.back()
			var out: Vector2 = Vector2.from_angle(j * TAU / VAN_ESCORTS + float(van.age)) * float(van.radius) * 1.2
			e.start = at + out
			e.pos = e.start
			e.end = defense_position() + (Vector2(e.start) - defense_position()).normalized() * 68.0
			e.age = 0.0
			e.lifetime = float(e.lifetime) * .7
		minion_launched.emit(at)
var called_early: bool = false
signal wave_called(amount: float)

func can_call_wave() -> bool:
	return mode == "wave" and stage > 0 and not siege and spawn_left > 0 and not called_early and not paused

func call_wave() -> bool:
	if not can_call_wave():
		return false
	called_early = true
	ramp_on = false
	spawn_clock = minf(spawn_clock, .1)
	var owed: float = maxf(0.0, wave_total * member_reward() - flood_paid)
	money += owed
	flood_paid += owed
	wave_called.emit(owed)
	return true
const AUTO_ULT_WAIT := 6.0
var auto_ops: int = 1
var machine_power: float = 1.0
var rewind_t: float = -1.0
var rewind_health: float = 0.0
var rewind_boss: Dictionary = {}
var wave_rewinds: int = 0

func rewinding() -> bool:
	return mode == "failed" and rewind_t >= 0.0 and rewind_t < REWIND_TIME

func rewind_k() -> float:
	var u: float = clampf(rewind_t / REWIND_TIME, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

func fail_health() -> float:
	# The defense as it broke (the rewind refills the bar on screen).
	return rewind_health if mode == "failed" and rewind_t >= 0.0 else health

func fail_boss() -> Dictionary:
	return rewind_boss if mode == "failed" and rewind_t >= 0.0 else boss_actor()

func chapter_cracks() -> int:
	return maxi(0, attempts - int(chapter_mark.get("attempts", attempts)))

func start_rewind() -> void:
	rewind_t = 0.0
	rewind_health = health
	rewind_boss = boss_actor().duplicate()
	wave_rewinds += 1
	for e in enemies:
		e.rw_age = float(e.age)
	# Everything in flight is gone at once: only the threats run back.
	for p in shots:
		shot_pool.append(p)
	shots.clear()
	for list in [slugs, wells, arsenal, sweeps, lenses, echoes, pending_strikes, frost_fields, storm_calls, pending_splits, pending_minions]:
		list.clear()
	ult = {}

func rewind_step(delta: float) -> void:
	if rewind_t >= REWIND_TIME:
		return
	rewind_t += delta
	var k: float = rewind_k()
	health = lerpf(rewind_health, 100.0, k)
	for e in enemies:
		if not e.has("rw_age"):
			continue
		e.age = float(e.rw_age) * (1.0 - k)
		e.pos = enemy_point(e, clampf(float(e.age) / maxf(.001, float(e.lifetime)), 0.0, 1.0))
	if rewind_t >= REWIND_TIME:
		enemies_by_id.clear()
		for e in enemies:
			enemy_pool.append(e)
		enemies.clear()
		grid_ready = false
var stage_bosses: int = 0
var serial: int = 0
var boss_remaining: float = 0.0
var transition_from: int = 0
var transition_length: float = 7.0
var cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var enemies: Array[Dictionary] = []
var enemies_by_id: Dictionary = {}
var shots: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var enemy_pool: Array[Dictionary] = []
var shot_pool: Array[Dictionary] = []
var effect_pool: Array[Dictionary] = []
var weapon_damage: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
# Per-chapter record for the ending: one entry per chapter cleared, and the counters as the
# current chapter began (chapter_mark). Saved with the campaign.
var chapter_log: Array = []
var chapter_mark: Dictionary = {}

func mark_chapter() -> void:
	chapter_mark = {"stage": stage, "elapsed": elapsed, "kills": kills, "attempts": attempts, "damage": weapon_damage.duplicate(), "boss_at": -1.0}

func log_chapter() -> void:
	# The chapter just cleared: its time, kills, retries, boss fight and strongest weapon.
	if chapter_mark.is_empty() or int(chapter_mark.get("stage", -1)) != stage:
		return
	var before: Array = chapter_mark.get("damage", [])
	var best: int = -1
	var best_damage: float = 0.0
	for i in range(weapon_damage.size()):
		var gained: float = weapon_damage[i] - (float(before[i]) if i < before.size() else 0.0)
		if gained > best_damage:
			best_damage = gained
			best = i
	var boss_at: float = float(chapter_mark.get("boss_at", -1.0))
	chapter_log.append({"stage": stage, "seconds": elapsed - float(chapter_mark.elapsed), "kills": kills - int(chapter_mark.kills), "retries": attempts - int(chapter_mark.attempts), "weapon": best, "damage": best_damage, "boss_seconds": elapsed - boss_at if boss_at >= 0.0 else -1.0, "breaks": boss_breaks, "bigs": boss_bigs})
var last_reward: float = 0.0
var boss_spawned: int = 0

func _init() -> void:
	rng.seed = 4262026
	for i in range(200):
		enemy_pool.append({})
	for i in range(512):
		shot_pool.append({})
	for i in range(180):
		effect_pool.append({})

func stage_data() -> Resource:
	return catalog.stages[stage]

func start_new(seed_value: int = 4262026) -> void:
	city_mode = 0
	city_mode_next = 0
	body_modes.reset()
	Campaign.start_new(self, seed_value)

func defense_position() -> Vector2:
	return defense_position_at(stage)

func defense_position_at(view_stage: int) -> Vector2:
	return Vector2(500.0, 572.0) if view_stage == 0 else Vector2(500.0, 325.0)

func weapon_origin(index: int) -> Vector2:
	return weapon_origin_at(index, stage)

func weapon_origin_at(index: int, view_stage: int) -> Vector2:
	if view_stage == 0:
		return Vector2(380.0 + index * 48.0, 565.0)
	var angle: float = -PI * 0.15 + index * TAU / STAGE_COUNT
	var radius: float = 108.0 + index * 7.0
	return defense_position_at(view_stage) + Vector2(cos(angle), sin(angle)) * radius

func damage_multiplier() -> float:
	return Growth.damage_multiplier(self)

func launcher_count() -> int:
	return Growth.launcher_count(self)

# Weapon numbers depend only on levels, owned guns, the chapter and the protocol, none of
# which change inside a step; every turret and body shot asks for them, so a step keeps them.
var calc: Dictionary = {}  # int key (kind, stage, index) -> value; cleared at each step

func calc_get(key: int):
	return calc.get(key + stage * 64) if in_step else null

func calc_put(key: int, value):
	if in_step:
		calc[key + stage * 64] = value
	return value

func shot_interval(index: int) -> float:
	var v = calc_get(1000 + index)
	return v if v != null else calc_put(1000 + index, Growth.shot_interval(self, index))

func salvo_packets(index: int) -> float:
	return Growth.salvo_packets(self, index)

func shot_damage(index: int) -> float:
	var v = calc_get(2000 + index)
	return v if v != null else calc_put(2000 + index, Growth.shot_damage(self, index))

func coverage(index: int) -> int:
	var v = calc_get(3000 + index)
	return v if v != null else calc_put(3000 + index, Growth.coverage(self, index))

var crit_turn: int = 0

func roll_crit() -> bool:
	# Double Tap (TODO 388, Twin Mount + Deadly Crits): every second round is a critical hit.
	if proto.fx("twincrit") > 0.0:
		crit_turn += 1
		if crit_turn % 2 == 0:
			return true
	return rng.randf() < crit_chance()

func crit_chance() -> float:
	var v = calc_get(4000)
	return v if v != null else calc_put(4000, Growth.crit_chance(self))

func crit_multiplier() -> float:
	var v = calc_get(4001)
	return v if v != null else calc_put(4001, Growth.crit_multiplier(self))

func nominal_dps() -> float:
	return Growth.nominal_dps(self)

func upgrade_cost(index: int, count: int = 1) -> float:
	return Growth.upgrade_cost(self, index, count)

func buy_upgrade(index: int, requested: int = 1) -> int:
	return Growth.buy_upgrade(self, index, requested)

func automation_available() -> bool:
	return Growth.automation_available(self)

func buy_automation() -> bool:
	return Growth.buy_automation(self)

func buy_weapon() -> bool:
	return Growth.buy_weapon(self)

func clear_battle() -> void:
	pending_strikes.clear()
	lanes_cache.clear()
	lanes_ready = false
	body_modes.pending.clear()
	frost_fields.clear()
	storm_calls.clear()
	hair_trigger = 0.0
	slugs.clear()
	sling = {}
	lenses.clear()
	echoes.clear()
	city_aim_point = Vector2.INF
	city_aim_held = false
	pending_splits.clear()
	pending_minions.clear()
	enemies_by_id.clear()
	for e in enemies:
		enemy_pool.append(e)
	enemies.clear()
	grid_ready = false
	for p in shots:
		shot_pool.append(p)
	shots.clear()
	wells.clear()
	arsenal.clear()
	sweeps.clear()
	ult = {}
	spawn_hold = 0.0
	priority_id = -1
	jammed = {}
	bastions.clear()
	weak = {}
	weak_clock = 6.0
	boss_stun = 0.0
	boss_open = 0.0
	special_clock = 6.0
	overload_t = 0.0
	lever_wait = 0.0
	lever_busy = false
	knock_cd = 0.0
	LateGame.Machines.reset(self)
	execute_t = 0.0
	manual_held = false

func start_wave() -> void:
	Campaign.start_wave(self)

# How tough threats are, per chapter and wave, and each chapter's colossus: data/difficulty.json,
# tuned by tools/tune_difficulty.py with tests/difficulty_probe.gd so that a sharp player (Circuit
# chips lit as they open, the ultimate fired when charged) only just holds through waves 4-7 and
# 10, crushes waves 8-9, and downs the colossus late in its window. Never touches income.
const DIFFICULTY_PATH := "res://data/difficulty.json"
static var WAVE_HP: Array = []
static var BOSS_HP: Array = []

static func load_difficulty(path: String = DIFFICULTY_PATH) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	WAVE_HP = data.waves if data is Dictionary and data.has("waves") else []
	BOSS_HP = data.boss if data is Dictionary and data.has("boss") else []

func wave_mult(w: int) -> float:
	if WAVE_HP.is_empty():
		load_difficulty()
	var s: int = clampi(stage, 0, LAST_STAGE)
	if s >= WAVE_HP.size():
		return 1.0
	var row: Array = WAVE_HP[s]
	return float(row[clampi(w - 1, 0, row.size() - 1)]) if not row.is_empty() else 1.0

func boss_mult() -> float:
	if BOSS_HP.is_empty():
		load_difficulty()
	var s: int = clampi(stage, 0, LAST_STAGE)
	return float(BOSS_HP[s]) if s < BOSS_HP.size() else 1.0

func hp_scale(at_wave: int = -1) -> float:
	var w: int = wave if at_wave < 0 else at_wave
	return float(stage_data().hp_base_scale) * pow(float(stage_data().hp_growth), w - 1) * proto.mult("hp") * wave_mult(w)

func reward_scale() -> float:
	# Doom HP must not raise income, so rewards follow the base curve; cards scale cash.
	return pow(hp_scale() / proto.mult("hp") / wave_mult(wave), REWARD_HP_EXPONENT) * proto.mult("cash")

func wave_seconds() -> float:
	if stage > 0:
		return 22.0 + 4.5 * (wave - 1)
	return 25.0 + 7.0 * (wave - 1)

func min_alive() -> int:
	# The manual city opening stays a gentle trickle; space scales flood the field.
	if stage == 0:
		return 0 if wave <= 5 else 3
	return 16 + wave * 2 + siege_extra

func ramped_min_alive() -> int:
	# The first wave of a scale builds up over a few seconds after the zoom-out.
	var k: float = clampf(refill / 6.0, 0.0, 1.0)
	if wave == 1:
		k = minf(k, clampf(wave_elapsed / 6.0, 0.0, 1.0))
	return int(min_alive() * k)

func ramp_step(delta: float) -> void:
	# One batch of the opening ramp: `ramp_batch` groups at once, each the wave's usual size.
	ramp_clock -= delta
	if ramp_clock > 0.0:
		return
	for j in range(ramp_batch):
		if spawn_left > 0:
			var members: int = mini(spawn_left, group_size())
			if (serial + 1) % elite_period() == 0:
				members = 1
			spawn_enemy(members)
			spawn_left -= members
		else:
			spawn_enemy(1 if (serial + 1) % elite_period() == 0 else group_size())
			enemies.back()["flood"] = true
	ramp_batch += 1
	ramp_clock = RAMP_GAP
	if living_count() >= min_alive() or ramp_batch > RAMP_MAX:
		end_ramp()

func end_ramp() -> void:
	ramp_on = false
	spawn_clock = spawn_interval(group_size())
	topup_clock = TOPUP_GAP

func living_count() -> int:
	var n: int = 0
	for e in enemies:
		if not bool(e.dead):
			n += 1
	return n

# Money already earned from flood groups this wave (capped at the wave's budget).
var flood_paid: float = 0.0

var reward_cache: float = -1.0  # member_reward() for this step; dropped at the start of each step

func member_reward() -> float:
	if reward_cache >= 0.0 and not reward_cache_stale():
		return reward_cache
	reward_cache = 10.0 * float(stage_data().reward_multiplier) / wave_density() / (WAVE_SCALE if stage > 0 else 1) * reward_scale() * mastery_mult()
	reward_cache_key = reward_key()
	return reward_cache

var reward_cache_key: String = ""

func reward_key() -> String:
	return "%d|%d|%s|%s|%d" % [stage, wave, proto.mult("cash"), proto.mult("hp"), mastery_stacks()]

# --- TODO 429: pushing on, and farming what was held -------------------------------------------
const FAST_CLEAR := 40.0     # a wave held inside this: no report, straight on
const MASTERY_STEP := .05
const MASTERY_MAX := 10

func push_on() -> bool:
	# Chapter 1 runs on by itself until the first breach opens the choice; after that, the switch.
	return auto_push or (home() == 0 and not farm_open)

func zone_key() -> String:
	return "%d_%d" % [stage, wave]

func mastery_stacks() -> int:
	return mastery if mastery_zone == zone_key() and mode != "boss" else 0

func mastery_mult() -> float:
	return 1.0 + MASTERY_STEP * mastery_stacks()

func note_clear(seconds: float) -> void:
	# Each clear inside FAST_CLEAR in the same zone adds a stack; another zone starts again.
	quick_break = seconds < FAST_CLEAR
	var key: String = zone_key()
	if key != mastery_zone:
		mastery_zone = key
		mastery = 0
	if quick_break:
		mastery = mini(MASTERY_MAX, mastery + 1)
	reward_cache = -1.0

func drop_mastery() -> void:
	mastery = 0
	mastery_zone = ""
	reward_cache = -1.0

func break_time() -> float:
	return 1.0 if quick_break else BREAK_TIME

func reward_cache_stale() -> bool:
	# Within a step only kills ask; outside one (shop, UI) check the inputs.
	return not in_step and reward_cache_key != reward_key()

func wave_size() -> int:
	return int(stage_data().wave_members[wave - 1]) * int(stage_data().count_multiplier) * wave_density() * (WAVE_SCALE * WAVE_VOLUME if stage > 0 else 1)

func group_size() -> int:
	if stage == 0:
		return 1
	return maxi(1, ceili(float(wave_total) / WAVE_GROUPS[wave - 1]))

func wave_density() -> int:
	return 1 if stage==0 else int(stage_data().wave_density[wave-1])

func spawn_interval(members: int) -> float:
	return wave_seconds() * members / maxf(1.0, float(wave_total))

func arch_weights(view_stage: int) -> Dictionary:
	# Swarm is the backbone; specials share SPECIAL_SHARE, the chapter's new one doubled.
	var roster: Dictionary = ROSTER[clampi(view_stage, 0, LAST_STAGE)]
	var specials: Dictionary = {}
	var total: float = 0.0
	for a in ARCHES:
		if a != "swarm" and roster.has(a):
			specials[a] = 2.0 if a == NEW_ARCH[clampi(view_stage, 0, LAST_STAGE)] else 1.0
			total += float(specials[a])
	var share: float = SPECIAL_SHARE[clampi(view_stage, 0, LAST_STAGE)] if total > 0.0 else 0.0
	var out: Dictionary = {"swarm": 1.0 - share}
	for a in specials:
		out[a] = share * float(specials[a]) / total
	return out

func arch_norm(view_stage: int) -> Array:
	# [hp, lifetime] multipliers that keep a wave's expected HP and arrival time unchanged.
	if not arch_norm_cache.has(view_stage):
		var w: Dictionary = arch_weights(view_stage)
		var hp: float = 0.0
		var life: float = 0.0
		for a in w:
			hp += float(w[a]) * (float(ARCH_HP[a]) + float(ARCH_EXTRA[a]))
			life += float(w[a]) * float(ARCH_LIFE[a])
		arch_norm_cache[view_stage] = [1.0 / hp, 1.0 / life]
	return arch_norm_cache[view_stage]

func pick_arch() -> String:
	var w: Dictionary = arch_weights(stage)
	var roll: float = rng.randf()
	for a in w:
		roll -= float(w[a])
		if roll <= 0.0:
			return a
	return "swarm"

func enemy_point(e: Dictionary, ratio: float) -> Vector2:
	# Every threat flies start -> end; darts swing out in an S that settles onto the core.
	var p: Vector2 = Vector2(e.start).lerp(e.end, ratio)
	if e.has("toss"):
		# Thrown crust: flung out sideways first, then falling onto the defense.
		p += Vector2(e.toss) * sin(ratio * PI) * (1.0 - ratio * .35)
	if str(e.get("arch", "")) == "dart":
		var d: Vector2 = Vector2(e.end) - Vector2(e.start)
		var amp: float = minf(190.0, d.length() * .32) * float(e.get("swerve", 1.0))
		p += d.orthogonal().normalized() * amp * sin(ratio * TAU) * (1.0 - ratio)
	return p

func child_seed(e: Dictionary) -> Dictionary:
	# The few parent values a split piece or minion inherits, copied (never a live reference).
	return {"left": float(e.lifetime) - float(e.age), "base_hp": float(e.get("base_hp", e.unit_hp)), "mat": str(e.get("mat", "rock"))}

func spawn_child(parent: Dictionary, at: Vector2, members: int, hp_share: float, offset: Vector2) -> void:
	# Split pieces and launched minions: swarm-like, never split again, pay half.
	serial += 1
	var e: Dictionary = enemy_pool.pop_back() if not enemy_pool.is_empty() else {}
	e.clear()
	var core: Vector2 = defense_position()
	var origin: Vector2 = (at + offset).clamp(spawn_rect.position, spawn_rect.end)
	var end: Vector2 = core + (origin - core).normalized() * 68.0
	var left: float = maxf(2.5, float(parent.left) * .85)
	var unit_hp: float = float(parent.base_hp) * hp_share
	var roster: Dictionary = ROSTER[clampi(stage, 0, LAST_STAGE)]
	e.merge({"id": serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": left, "members": members, "initial_members": members, "unit_hp": unit_hp, "hp": unit_hp, "kind": "ship" if str(parent.get("mat", "")) == "metal" else "rock", "elite": false, "seed": rng.randi_range(1, 99999), "reserved": 0.0, "radius": 9.0 + (minf(14.0, log(float(members)) * 2.5) if members > 1 else 0.0), "boss": false, "dead": false})
	e.merge({"arch": "swarm", "mat": str(parent.get("mat", "rock")), "title": str(roster.swarm[0]), "child": true, "base_hp": unit_hp, "art": "%d_swarm" % clampi(stage, 0, LAST_STAGE)})
	enemies.append(e)
	enemies_by_id[int(e.id)] = e

func process_offspring() -> void:
	for split in pending_splits:
		var members: int = maxi(1, int(split.members) / 2)
		for j in range(2):
			var side: Vector2 = Vector2.from_angle(float(split.heading) + PI * .5 + j * PI) * 14.0
			spawn_child(split.parent, split.pos, members, float(ARCH_EXTRA.splitter), side)
		enemy_split.emit(split.pos, 2)
	pending_splits.clear()
	for mother in pending_minions:
		if bool(mother.dead):
			continue
		var members: int = maxi(1, int(mother.members) / MOTHER_LAUNCHES)
		spawn_child(child_seed(mother), mother.pos, members, float(ARCH_EXTRA.mother), Vector2.from_angle(rng.randf() * TAU) * 10.0)
		minion_launched.emit(mother.pos)
	pending_minions.clear()

func spawn_enemy(members: int) -> void:
	var e: Dictionary = enemy_pool.pop_back() if not enemy_pool.is_empty() else {}
	e.clear()
	serial += 1
	var elite: bool = stage >= 1 and serial % elite_period() == 0
	if elite and siege and enemies.filter(func(o): return bool(o.elite) and not bool(o.dead)).size() >= SIEGE_ELITES + siege_heat:
		# Core Siege: no more than a few hard ones up at once, or a slower hand is simply buried.
		elite = false
	if elite:
		members=1
	var arch: String = "armored" if elite else pick_arch()
	var roster: Dictionary = ROSTER[clampi(stage, 0, LAST_STAGE)]
	var entry: Array = roster.get(arch, roster.swarm)
	var alien: bool = str(entry[1]) == "metal"
	var kind: String = "ship" if alien else "rock"
	if elite:
		kind = "elite_ship" if alien else "heavy"
	var origin: Vector2
	var end: Vector2
	if stage == 0:
		origin = Vector2(rng.randf_range(130.0, 870.0), minf(-20.0, spawn_rect.position.y))
		end = Vector2(origin.x + rng.randf_range(-70.0, 70.0), 570.0)
	else:
		origin = edge_point(rng.randf())
		end = defense_position() + (origin - defense_position()).normalized() * 68.0
	var lifetime: float = rng.randf_range(16.0, 22.0) if stage == 0 else rng.randf_range(17.0, 23.0)
	if stage > 0:
		# Same feel of speed from every edge: farther starts take a little longer.
		lifetime *= clampf(sqrt(origin.distance_to(defense_position()) / 480.0), 0.85, 1.6)
	if elite:
		lifetime *= 0.74
	lifetime /= proto.mult("speed")
	if siege:
		# Core Siege: a hand held at full overload meets a faster field.
		lifetime *= 1.0 - .12 * siege_heat
	var norm: Array = arch_norm(stage)
	if not elite:
		lifetime *= float(ARCH_LIFE[arch]) * float(norm[1])
	# Flood waves split the same total HP across WAVE_SCALE times the threats.
	var base_hp: float = (300.0 if elite else 100.0) * hp_scale() / (WAVE_SCALE if stage > 0 else 1)
	var unit_hp: float = base_hp if elite else base_hp * float(ARCH_HP[arch]) * float(norm[0])
	e.merge({"id": serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": lifetime, "members": members, "initial_members": members, "unit_hp": unit_hp, "hp": unit_hp, "kind": kind, "elite": elite, "seed": rng.randi_range(1, 99999), "reserved": 0.0, "radius": 12.0 + (8.0 if elite else 0.0) + (minf(22.0, log(float(members)) * 3.0) if members > 1 else 0.0), "boss": false, "dead": false})
	e.merge({"arch": arch, "mat": str(entry[1]), "title": str(entry[0]), "base_hp": base_hp * float(norm[0]), "art": "%d_%s" % [clampi(stage, 0, LAST_STAGE), arch]})
	match arch:
		"dart":
			e.radius = float(e.radius) - 2.0
			e["swerve"] = 1.0 if rng.randf() < .5 else -1.0
		"armored":
			e.radius = float(e.radius) + 5.0
		"shielded":
			e["shield"] = float(members) * unit_hp * float(ARCH_EXTRA.shielded) / float(ARCH_HP.shielded)
			e["shield_max"] = e.shield
		"mother":
			e.radius = float(e.radius) + 9.0
			e["launch_t"] = 2.0
			e["launched"] = 0
	enemies.append(e)
	if not elite and arch == NEW_ARCH[clampi(stage, 0, LAST_STAGE)] and not introduced.has(arch):
		introduced.append(arch)
		arch_introduced.emit(arch, str(entry[0]), int(e.id))
	enemies_by_id[int(e.id)] = e

func edge_point(u: float) -> Vector2:
	# A point on the perimeter of the spawn rectangle, uniform by length.
	var r: Rect2 = spawn_rect
	var d: float = u * 2.0 * (r.size.x + r.size.y)
	if d < r.size.x:
		return r.position + Vector2(d, 0)
	d -= r.size.x
	if d < r.size.y:
		return r.position + Vector2(r.size.x, d)
	d -= r.size.y
	if d < r.size.x:
		return r.end - Vector2(d, 0)
	d -= r.size.x
	return Vector2(r.position.x, r.end.y - d)

func start_boss() -> void:
	Campaign.start_boss(self)

func aim_point(target: Dictionary) -> Vector2:
	# Where rounds aimed at a target strike: a colossus's focused part (the city fissure, a
	# signature move's glowing part), otherwise the target itself.
	if bool(target.get("boss", false)):
		if CityBoss.available(target) and bool(target.rift_selected):
			return CityBoss.point(target)
		if BossMoves.part_focused(self):
			return BossMoves.part_point(self, target)
	return target.pos

# --- spatial grid ---
# Range queries (arcs, blasts, pierce, named weapons) would otherwise walk every threat. Living
# threats are bucketed once per step, after they move; indices into `enemies` stay valid until
# the dead are cleared at the end of the step, which drops the grid.
const GRID_CELL := 128.0
var grid: Dictionary = {}  # Vector2i cell -> Array of indices into enemies
var grid_pos := PackedVector2Array()
var grid_ready: bool = false
var grid_max_radius: float = 0.0

func build_grid() -> void:
	grid.clear()
	grid_max_radius = 0.0
	grid_pos.resize(enemies.size())
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		if bool(e.dead):
			continue
		var p: Vector2 = e.pos
		grid_pos[i] = p
		grid_max_radius = maxf(grid_max_radius, float(e.radius))
		var cell := Vector2i(floori(p.x / GRID_CELL), floori(p.y / GRID_CELL))
		var bucket = grid.get(cell)
		if bucket == null:
			grid[cell] = [i]
		else:
			bucket.append(i)
	grid_ready = true

func near_indices(at: Vector2, radius: float) -> PackedInt32Array:
	# Indices of living threats whose centre lies within radius of at, in `enemies` order.
	if not grid_ready:
		build_grid()
	var out := PackedInt32Array()
	var r2: float = radius * radius
	var n: int = mini(grid_pos.size(), enemies.size())
	for cx in range(floori((at.x - radius) / GRID_CELL), floori((at.x + radius) / GRID_CELL) + 1):
		for cy in range(floori((at.y - radius) / GRID_CELL), floori((at.y + radius) / GRID_CELL) + 1):
			var bucket = grid.get(Vector2i(cx, cy))
			if bucket == null:
				continue
			for i in bucket:
				if i < n and grid_pos[i].distance_squared_to(at) <= r2:
					out.append(i)
	out.sort()
	return out

func find_enemy(id: int) -> Dictionary:
	var e: Dictionary = enemies_by_id.get(id, {})
	if not e.is_empty() and not bool(e.dead):
		return e
	return {}

func select_city_part(rift: bool) -> bool:
	var boss: Dictionary = boss_actor()
	if not CityBoss.available(boss) or (rift and float(boss.rift_hp) <= 0.0):
		return false
	boss.rift_selected = rift
	priority_id = int(boss.id)
	if not automation: manual_queued = true
	return true

func set_city_mode(value: int) -> void:
	city_mode_next = clampi(value, 0, 1)
	if mode not in ["wave", "boss"]:
		city_mode = city_mode_next

func enemy_at(point: Vector2) -> int:
	# The live enemy a press at point would lock (select_target's reach), without selecting it.
	var nearest: float = INF
	var result: int = -1
	for e in enemies:
		if bool(e.dead):
			continue
		var distance: float = point.distance_to(e.pos)
		if distance < nearest and distance < maxf(60.0, float(e.radius) + 12.0):
			nearest = distance
			result = int(e.id)
	return result

func select_target(point: Vector2) -> int:
	manual_picks += 1
	var city: Dictionary = boss_actor()
	if BossMoves.select_part(self, point):
		if not automation: manual_queued = true
		return int(city.id)
	if CityBoss.available(city) and float(city.rift_hp) > 0.0 and point.distance_to(CityBoss.point(city)) <= CityBoss.hit_radius(city):
		select_city_part(true)
		return int(city.id)
	var nearest: float = INF
	var result: int = -1
	for e in enemies:
		if bool(e.dead):
			continue
		var distance: float = point.distance_to(e.pos)
		if distance < nearest and distance < maxf(60.0, float(e.radius) + 12.0):
			nearest = distance
			result = int(e.id)
	if result >= 0:
		if CityBoss.available(city): city.rift_selected = false
		priority_id = result
		focus_shots(find_enemy(result))
	return result

# Launch direction is immutable even after several focus changes or a save.
func shot_launch(p: Dictionary) -> float:
	if not p.has("launch_angle"):
		p.launch_angle = (Vector2(p.end) - Vector2(p.from)).angle()
	return float(p.launch_angle)

func shot_can_follow(p: Dictionary, target: Dictionary) -> bool:
	if bool(p.beam):
		return true
	var launch: float = shot_launch(p)
	var heading: Vector2 = (Vector2(p.end) - Vector2(p.from)).normalized()
	var here: Vector2 = p.pos
	var goal: Vector2 = target.pos
	return Guidance.accepts(here, Guidance.control(here, heading, goal), goal, launch, PROJECTILE_SPEED)

func focus_shots(target: Dictionary) -> void:
	if target.is_empty():
		return
	for p in shots:
		if bool(p.get("distributed", false)) or int(p.target) == int(target.id) or bool(p.get("stray", false)) or int(p.get("turns", 0)) >= MAX_RETARGETS or not shot_can_follow(p, target):
			continue
		var old: Dictionary = find_enemy(int(p.target))
		if not old.is_empty():
			old.reserved = maxf(0.0, float(old.reserved) - float(p.effective))
		p.turns = int(p.get("turns", 0)) + 1
		p.target = int(target.id)
		p.from = p.pos
		p.age = minf(0.0, float(p.age))
		p.end = aim_point(target)
		p.duration = 0.05 if bool(p.beam) else maxf(0.035, Vector2(p.pos).distance_to(p.end) / PROJECTILE_SPEED)
		p.effective = float(p.damage) if bool(target.boss) else minf(float(p.damage), int(p.coverage) * float(target.unit_hp))
		target.reserved = float(target.reserved) + float(p.effective)
	focused.emit(int(target.id))

func pending_hp(e: Dictionary) -> float:
	return float(e.hp) + (int(e.members) - 1) * float(e.unit_hp) - float(e.reserved)

func boss_actor() -> Dictionary:
	for e in enemies:
		if bool(e.boss) and not bool(e.dead):
			return e
	return {}

func spawn_escorts(count: int, opening: bool) -> void:
	var boss: Dictionary = boss_actor()
	if boss.is_empty():
		return
	var core: Vector2 = defense_position()
	var anchors: Array = [boss] + BossMoves.sats(self)
	for i in range(count):
		# With satellites up, the retinue pours in from every side of the ring.
		var from: Dictionary = anchors[i % anchors.size()]
		var at: Vector2 = from.pos
		var r: float = float(from.radius) * (1.0 if from == boss else 1.8)
		serial += 1
		var e: Dictionary = enemy_pool.pop_back() if not enemy_pool.is_empty() else {}
		e.clear()
		# Opening retinue fans out wide around the boss; later waves leave its flanks.
		var a: float = (i + .5) * TAU / count + rng.randf_range(-.25, .25) if opening else rng.randf_range(-PI, PI)
		var spread: float = r * (2.2 + rng.randf() * 1.6) if opening else r * (1.1 + rng.randf() * .6)
		var origin: Vector2 = at + Vector2(cos(a), sin(a) * (.55 if stage == 0 else .8)) * spread
		origin = origin.clamp(spawn_rect.position, spawn_rect.end)
		var end: Vector2 = core + (origin - core).normalized() * 68.0
		var life: float = rng.randf_range(10.0, 14.0) * (1.3 if opening else 1.0)
		var unit_hp: float = 220.0 * hp_scale(10) / (WAVE_SCALE if stage > 0 else 1)
		e.merge({"id": serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": life, "members": 1, "initial_members": 1, "unit_hp": unit_hp, "hp": unit_hp, "kind": "escort", "escort": stage, "elite": false, "seed": rng.randi_range(1, 99999), "reserved": 0.0, "radius": 13.0, "boss": false, "dead": false})
		enemies.append(e)
		enemies_by_id[int(e.id)] = e

func boss_skill_windup(kind: String) -> float:
	# The first boss gives enough time to read and try the optional fissure.
	return 2.6 if stage == 0 and kind == "meteor_rain" and CityBoss.available(boss_actor()) else float(SKILL_WINDUP[kind])

func update_boss_skill(delta: float) -> void:
	var boss: Dictionary = boss_actor()
	if boss.is_empty():
		skill = {}
		return
	var max_hp: float = boss_max_hp()
	if not enraged and float(boss.hp) < max_hp * .5:
		enraged = true
		boss_skill.emit("enrage", "", boss.pos)
	BossMoves.tick(self, delta)
	if CityBoss.update_aim(self,boss,delta): return
	if skill.is_empty():
		skill_clock -= delta
		if skill_clock <= 0.0:
			var kind: String = pick_boss_skill()
			skill = {"kind": kind, "phase": "windup", "age": 0.0, "hp": float(boss.hp)}
			BossMoves.on_windup(self, kind)
			boss_skill.emit("windup", kind, boss.pos)
		return
	skill.age = float(skill.age) + delta
	var kind: String = skill.kind
	if str(skill.phase) == "windup":
		if BossMoves.can_break(kind, SKILL_BREAKABLE) and BossMoves.break_progress(self) >= 1.0:
			break_skill()
			return
		if float(skill.age) >= boss_skill_windup(kind):
			skill.phase = "active"
			skill.age = 0.0
			fire_boss_skill(kind, boss)
			boss_skill.emit("fire", kind, boss.pos)
	else:
		BossMoves.active_tick(self, boss)
		if float(skill.age) >= float(SKILL_ACTIVE[kind]):
			end_skill()

func pick_boss_skill() -> String:
	# The colossus's next move. (TODO 468: a hook for the expedition, which may give a scale its own
	# moves; the campaign's choice is BossMoves'.)
	return BossMoves.next_skill(self)

func break_skill() -> void:
	# A broken windup opens the colossus: it reels, its countdown holds and it takes double damage.
	var boss: Dictionary = boss_actor()
	var kind: String = str(skill.get("kind", ""))
	boss_skill.emit("broken", kind, BossMoves.part_point(self, boss) if BossMoves.is_big(kind) and not boss.is_empty() else (Vector2(boss.pos) if not boss.is_empty() else defense_position()))
	BossMoves.on_break(self, kind)
	end_skill()

func end_skill() -> void:
	skill = {}
	skill_clock = rng.randf_range(8.0, 11.0) * (.7 if enraged else 1.0) * proto.mult("skillcd")

func fire_boss_skill(kind: String, boss: Dictionary) -> void:
	match kind:
		"tidal_tear", "tidal_tear3":
			BossMoves.fire(self, kind, boss)
		"meteor_rain":
			# Fast fragments drop from across the sky straight at the defenses.
			var core: Vector2 = defense_position()
			var rain: int = CityBoss.rain_count(boss)
			for i in range(rain):
				spawn_escorts(1, false)
				var e: Dictionary = enemies.back()
				e.start = Vector2(lerpf(spawn_rect.position.x + 60, spawn_rect.end.x - 60, (i + .5) / float(rain)), spawn_rect.position.y + 10)
				e.pos = e.start
				e.end = Vector2(core.x + (e.start.x - core.x) * .15, core.y)
				e.lifetime = rng.randf_range(4.5, 6.0)
				e["fast"] = true
		"siege_beam":
			boss_penalty += 2.5
		"corona":
			# The ejected shell erases rounds in flight and seeds plasma orbs.
			var at: Vector2 = boss.pos
			for i in range(shots.size() - 1, -1, -1):
				var p: Dictionary = shots[i]
				if Vector2(p.pos).distance_to(at) < 420.0 and not p.has("body"):
					var t: Dictionary = find_enemy(int(p.target))
					if not t.is_empty():
						t.reserved = maxf(0.0, float(t.reserved) - float(p.effective))
					shot_pool.append(p)
					shots.remove_at(i)
			spawn_escorts(6, false)
		"summon":
			spawn_escorts(12, true)
		"devour":
			boss.hp = minf(boss_max_hp(), float(boss.hp) + boss_max_hp() * .05)

func siege_floor() -> float:
	# Core Siege: what breaks through takes at most SIEGE_WAVE_LOSS of the core in one wave (an enemy core's blows are apart).
	return maxf(0.0, siege_wave_health - SIEGE_WAVE_LOSS)

func breach_damage(e: Dictionary) -> float:
	if e.has("peak"):
		return float(e.hit_full) * clampf(float(e.hp) / maxf(1.0, float(e.base_hp)), 0.0, 1.0) * proto.mult("breach")
	var fraction: float = float(e.members) / maxi(1, int(e.initial_members))
	return maxf(1.0, (25.0 if int(e.initial_members) > 1 or bool(e.elite) else 10.0) * fraction) * proto.mult("breach") * float(e.get("breach_x", 1.0)) * (SIEGE_BREACH * (.6 if wave <= 3 else 1.0) * SIEGE_MERCY[clampi(siege_tier, 0, 3)] if siege else 1.0)

func update_escorts(delta: float) -> void:
	if boss_actor().is_empty():
		return
	update_boss_skill(delta)
	if not boss_actor().is_empty():
		BossMoves.approach(self, boss_actor())
	escort_clock -= delta
	if escort_clock <= 0.0:
		var first: bool = escort_clock < -50.0
		var n: int = ESCORT_OPENING[stage] if first else ESCORT_BATCH[stage]
		escort_clock = ESCORT_PERIOD[stage]
		spawn_escorts(n, first)
		boss_launched.emit(boss_actor().pos, n)
	# Hostile escorts damage the defense as well as hastening the boss impact.
	for e in enemies:
		if not bool(e.dead) and not bool(e.boss) and float(e.age) >= float(e.lifetime):
			e.dead = true
			if bool(e.get("fragment", false)):
				add_effect(e.pos, "impact", 8.0)
				continue
			if e.has("sat"):
				continue  # a satellite rides the colossus's countdown; it never breaches
			if e.has("hit"):
				# A signature move's projectile: its share of the move's blow, no countdown penalty.
				health = maxf(0.0, health - float(e.hit) * proto.mult("breach"))
				add_effect(e.pos, "breach", 30.0)
				boss_skill.emit("struck", "", e.pos)
				if health <= 0.0:
					fail_stage()
					return
				continue
			health = maxf(siege_floor() if siege else 0.0, health - breach_damage(e))
			boss_penalty += ESCORT_PENALTY
			add_effect(e.pos, "breach", 25.0)
			if health <= 0.0:
				fail_stage()
				return

func target_for_weapon() -> Dictionary:
	# A focus-fire target draws every gun while it lives (spare rounds swerve on).
	var explicit: Dictionary = find_enemy(priority_id)
	if not explicit.is_empty():
		return explicit
	# During a boss fight the heavy guns stay on the boss; escorts are for turrets.
	if mode == "boss":
		var boss: Dictionary = boss_actor()
		if not boss.is_empty():
			return boss
	var best: Dictionary = {}
	var remaining: float = INF
	# Threat sort (autonomy module): elites, packs and vanguards count as if three times as close.
	var sort: bool = Civ.module_on(self, "threat")
	for e in enemies:
		if bool(e.dead) or pending_hp(e) <= 0.0001:
			continue
		var t: float = float(e.lifetime) - float(e.age)
		if sort and (bool(e.get("elite", false)) or e.has("peak") or e.has("vanguard")):
			t *= .33
		if t < remaining:
			remaining = t
			best = e
	return best

# Every chapter's main weapon attacks in its own way. The primary target always
# takes the full volley; the geometry decides who else is caught and for how much.
const WEAPON_MODES: Array[String] = ["missile", "rod", "driver", "well", "shotgun", "sling", "resonance", "lens", "echo", "fold"]
const ROD_FALL: float = 0.34
const SWEEP_ARC: float = 0.3
const SWEEP_TIME: float = 0.22
const SWEEP_SHARE: float = 0.45
const WELL_RADIUS: float = 105.0
const WELL_SHARE: float = 0.5
const WELL_PUSH: float = 0.7
const SHARD_COUNT: int = 6
const SHARD_SHARE: float = 0.3
const LANCE_SHARE: float = 0.55
const BURN_SHARE: float = 0.12
# Pulsar beacon: a rhythmic train of light pulses straight at the target.
const PULSE_COUNT: int = 4
const PULSE_GAP: float = 0.07
const PULSE_SPLASH: float = 46.0
const PULSE_SHARE: float = 0.35
const JET_LENGTH: float = 430.0
const JET_SHARE: float = 0.5
const WEB_SHARE: float = 0.45
const STANDING_WAVELENGTH: float = 250.0
const STANDING_SHARE: float = 0.4
var sweeps: Array[Dictionary] = []

func make_shot(target: Dictionary, from: Vector2, duration: float, amount: float, critical: bool, cap: int, index: int, extra: Dictionary) -> void:
	var p: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
	p.clear()
	var effective: float = amount if bool(target.boss) else minf(amount, cap * float(target.unit_hp))
	p.merge({"target": int(target.id), "from": from, "pos": from, "end": aim_point(target), "age": 0.0, "duration": maxf(0.035, duration), "damage": amount, "effective": effective, "coverage": cap, "weapon": index, "crit": critical, "beam": false})
	p.merge(extra)
	target.reserved = float(target.reserved) + effective
	if fold_shot(p):
		return
	shots.append(p)

# --- crowd thinning (TODO 328) ---
# A crowded sky on a machine already falling behind (the field sets thin_ok when frames run under
# 55 fps): past THIN_AT[0] rounds in flight every third light round, past THIN_AT[1] every second,
# is folded into one of the same kind already flying at the same threat. Fewer rounds are simulated
# and drawn; the folded one's damage rides on the other, so the damage dealt is the same.
const THIN_AT: Array[int] = [150, 220]
const THIN_KINDS: Array[String] = ["turret", "swarm", "overdrive", "shard"]  # the light, many rounds
var thin_ok: bool = false
var thin_n: int = 0
var thinned: int = 0  # rounds folded so far (tests read it)

func shot_kind(p: Dictionary) -> String:
	if p.has("turret"):
		return "turret"
	if p.has("body"):
		return str(p.get("attack", ""))
	return str(p.get("mode", "missile"))

func fold_shot(p: Dictionary) -> bool:
	if not thin_ok or shots.size() < THIN_AT[0]:
		return false
	var kind: String = shot_kind(p)
	if not kind in THIN_KINDS:
		return false
	thin_n += 1
	if thin_n % (2 if shots.size() >= THIN_AT[1] else 3) != 0:
		return false
	var tid: int = int(p.target)
	var aim: Dictionary = find_enemy(tid)
	# Only onto a threat with health to spare for both: one that the first would finish would waste
	# the second's damage, which as its own round would have swerved onto the next threat.
	if aim.is_empty() or (not bool(aim.boss) and pending_hp(aim) < 0.0):
		return false
	for i in range(shots.size() - 1, maxi(-1, shots.size() - 80), -1):
		var q: Dictionary = shots[i]
		if int(q.target) != tid or int(q.weapon) != int(p.weapon) or float(q.age) < 0.0 or float(q.age) > float(q.duration) * .6 or shot_kind(q) != kind:
			continue
		q.damage = float(q.damage) + float(p.damage)
		q.effective = float(q.effective) + float(p.effective)
		q.crit = bool(q.crit) or bool(p.crit)
		q.coverage = int(q.coverage) + int(p.coverage)  # it can break as many as the two would have
		thinned += 1
		p.clear()
		shot_pool.append(p)
		return true
	return false

func line_hits(a: Vector2, b: Vector2, width: float, skip: Dictionary, limit: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in enemies:
		if out.size() >= limit:
			break
		if e == skip or bool(e.dead):
			continue
		if Geometry2D.get_closest_point_to_segment(e.pos, a, b).distance_to(e.pos) <= width + float(e.radius) * .5:
			out.append(e)
	return out

func fire_weapon(index: int, target: Dictionary) -> void:
	var mode: String = WEAPON_MODES[index]
	if mode != "missile":
		fire_special(mode, index, target)
		return
	if city_mode == 1:
		var targets: Array[Dictionary] = [target]
		for candidate in turret_lanes():
			if targets.size() >= 3: break
			if int(candidate.id) != int(target.id): targets.append(candidate)
		for chosen in targets:
			fire_city_missile(index, chosen, 1.0 / 3.0)
	else:
		fire_city_missile(index, target, 1.0)

# --- overdrive ---
# Fire rate is capped at one volley per VOLLEY_GAP; beyond that it used to fold silently into
# damage. Now it also shows: each volley throws extra heavy rounds at other threats, more the
# faster the gun. Total damage is unchanged; the rounds take a share of the volley.
const OVERDRIVE_MAX := 8
const OVERDRIVE_INHERITED := 1
var volley_keep: float = 1.0  # share of a volley left to the weapon's own attack
var quiet_fire: bool = false  # TODO 480: a batched round that only settles (no muzzle flash)
var hit_units: float = 1.0    # TODO 480: how many logical shots the hit being settled stands for (heavy armour judges one)
var sim_profile: Dictionary = {}  # usec per advance() section, filled only while profiling
var profiling: bool = false

func sim_mark(key: String, since: int) -> int:
	if not profiling:
		return since
	var now: int = Time.get_ticks_usec()
	sim_profile[key] = int(sim_profile.get(key, 0)) + now - since
	return now

var challenge: int = -1  # chapter being replayed as a stand-alone challenge, -1 in the campaign
var siege: bool = false  # Core Siege (core_siege.gd): no guns, no cards
const SIEGE_ELITES := 3  # Core Siege: hard ones up at once, at most (an enemy core counts)
const SIEGE_BREACH := .4  # Core Siege: a threat reaching the core does this much of what it would
var siege_hard: float = .3  # what a Core Siege blast takes off an elite, by the overload tier
var siege_hold: bool = false  # Core Siege: the wave waits while an enemy core is up, and at the last wave
const SIEGE_MERCY := [.5, .75, 1.0, 1.0]  # Core Siege: a struggling hand (low overload) takes less from what gets through
var siege_tier: int = 0
const SIEGE_WAVE_LOSS := 30.0
var siege_wave_health: float = 100.0  # the core's health as this wave began
var siege_heat: int = 0  # Core Siege: the overload tier; the field grows fiercer with it
var siege_fallen: bool = false  # Core Siege: the core is down; core_siege.gd offers the revive
var siege_extra: int = 0  # Core Siege's practice room: this many more kept alive on the field
var overdrive_enabled: bool = true  # perf captures switch it off for A/B frame timings

func overdrive_rounds(index: int) -> int:
	if index == 0 or not overdrive_enabled:
		return 0  # the city silo already widens its own barrage with fire rate
	var packets: float = salvo_packets(index)
	if packets <= 1.05:
		return 0
	var n: int = clampi(int(ceil(log(packets) / log(2.0) * 1.5)), 1, int(OVERDRIVE_MAX * (1.0 + proto.fx("odcap"))))
	return n if index == stage else mini(n, OVERDRIVE_INHERITED)

func overdrive_share(rounds: int) -> float:
	return 0.0 if rounds <= 0 else minf(0.6 * (1.0 + .5 * proto.fx("odcap")), 0.2 + 0.035 * rounds)

func fire_overdrive(index: int, target: Dictionary, rounds: int, share: float) -> void:
	var lanes: Array[Dictionary] = turret_lanes()
	if lanes.is_empty():
		lanes = [target]
	var each: float = shot_damage(index) * share / rounds
	var cap: int = maxi(1, int(ceil(coverage(index) * share / rounds)))
	var origin: Vector2 = weapon_origin(index)
	var start: int = rng.randi() % lanes.size()
	for j in range(rounds):
		var aim: Dictionary = lanes[(start + j * 3) % lanes.size()]
		var amount: float = each
		var critical: bool = roll_crit()
		if critical:
			amount *= crit_multiplier()
		var from: Vector2 = origin + Vector2.from_angle(j * TAU / rounds + elapsed * 3.0) * 10.0
		make_shot(aim, from, maxf(.12, from.distance_to(aim.pos) / (PROJECTILE_SPEED * 1.25)), amount, critical, cap, index, {"mode": "overdrive", "lane": j})

func fire_city_missile(index: int, target: Dictionary, share: float) -> void:
	var p: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
	p.clear()
	var amount: float = shot_damage(index) * share * volley_keep
	var critical: bool = roll_crit()
	if critical:
		amount *= crit_multiplier()
	var cap: int = maxi(1, int(ceil(coverage(index) * share)))
	var effective: float = amount if bool(target.boss) else minf(amount, cap * float(target.unit_hp))
	var origin: Vector2 = weapon_origin(index)
	var destination: Vector2 = aim_point(target)
	var speed: float = PROJECTILE_SPEED
	var duration: float = origin.distance_to(destination) / speed
	if bool(catalog.weapons[index].beam):
		duration = 0.12
	p.merge({"target": int(target.id), "from": origin, "pos": origin, "end": destination, "age": 0.0, "duration": maxf(0.035, duration), "damage": amount, "effective": effective, "coverage": cap, "weapon": index, "crit": critical, "beam": bool(catalog.weapons[index].beam)})
	p["distributed"] = share < 1.0
	p["city_rift"] = CityBoss.available(target) and bool(target.rift_selected)
	target.reserved = float(target.reserved) + effective
	shots.append(p)
	if not quiet_fire:
		fired.emit(index,origin,destination,critical)

func fire_special(mode: String, index: int, target: Dictionary) -> void:
	var amount: float = shot_damage(index) * volley_keep
	var critical: bool = roll_crit()
	if critical:
		amount *= crit_multiplier()
	var cap: int = coverage(index)
	var origin: Vector2 = weapon_origin(index)
	var destination: Vector2 = aim_point(target)
	var aim: float = (destination - origin).angle()
	var points := PackedVector2Array()
	var dealt: float = 0.0
	if not quiet_fire:
		fired.emit(index, origin, destination, critical)
	match mode:
		"rod":
			# A tungsten rod dropped from orbit straight down onto the target.
			var top := Vector2(destination.x + 24.0, spawn_rect.position.y - 40.0)
			make_shot(target, top, ROD_FALL, amount, critical, cap, index, {"mode": "rod"})
			return
		"well":
			make_shot(target, origin, origin.distance_to(destination) / BODY_SPEED, amount, critical, cap, index, {"mode": "well"})
			return
		"shotgun":
			# A cone of comet shards, each locked onto its own threat in the cone.
			var picks: Array[Dictionary] = []
			var reach: float = origin.distance_to(destination) * 1.35 + 60.0
			for e in enemies:
				if picks.size() >= SHARD_COUNT - 1:
					break
				if e == target or bool(e.dead):
					continue
				var rel: Vector2 = Vector2(e.pos) - origin
				if rel.length() <= reach and absf(angle_difference(aim, rel.angle())) <= .42:
					picks.append(e)
			make_shot(target, origin, origin.distance_to(destination) / SWARM_SPEED, amount, critical, cap, index, {"mode": "shard", "shard": 0})
			for j in range(picks.size()):
				var e: Dictionary = picks[j]
				make_shot(e, origin, origin.distance_to(e.pos) / SWARM_SPEED, amount * SHARD_SHARE, critical, cap, index, {"mode": "shard", "shard": j + 1})
			return
		"resonance":
			# Tick, tick, tick, tick: pulses leave a beat apart and race to the target.
			for j in range(PULSE_COUNT):
				make_shot(target, origin, origin.distance_to(destination) / (PROJECTILE_SPEED * 2.4), amount / PULSE_COUNT, critical, cap, index, {"mode": "resonance", "age": -j * PULSE_GAP, "pulse": j})
			return
		"driver":
			fire_driver(index, target, origin, amount, critical, cap)
			return
		"lens":
			# A gravity lens opens on the target and gathers everything near it. At high fire rates
			# only LENS_MAX fields stay open: further shots bank their damage into the youngest one.
			if lenses.size() >= LENS_MAX:
				lenses.back().amount = float(lenses.back().amount) + amount
				return
			lenses.append({"pos": Vector2(target.pos), "age": 0.0, "dur": LENS_TIME, "amount": amount, "cap": cap, "weapon": index, "crit": critical, "tick": 0.0})
			weapon_strike.emit("lens", index, origin, target.pos, points, critical)
			return
		"echo":
			# The strike lands now, and the same strike is replayed a moment later.
			source_damage.main += apply_damage(target, amount * ECHO_FIRST, cap, index, critical)
			echoes.append({"target": int(target.id), "pos": Vector2(target.pos), "age": 0.0, "amount": amount, "cap": cap, "weapon": index, "crit": critical})
			weapon_strike.emit("echo", index, origin, target.pos, points, critical)
			return
		"fold":
			fold_space(index, target, origin, amount, critical, cap)
			return
		"sling":
			if sling.is_empty():
				start_sling(index, amount, critical, cap)
				sling.target = int(target.id)
			return
	source_damage.main += dealt

# --- Mass Driver (chapter 3), Orbital Slingshot (chapter 6), Resonance Breaker (chapter 7) ---
const DRIVER_SPEED := 1500.0
const DRIVER_RANGE := 1700.0
const DRIVER_WIDTH := 18.0
const DRIVER_DECAY := 0.88  # each threat pierced leaves this share for the next
const DRIVER_PIERCE := 16
const SLING_LAPS := 3
const SLING_GAIN := 0.35  # extra damage per lap completed
const SLING_PERIOD := 1.2  # seconds per lap
const SLING_RADIUS := 150.0
const SLING_SPLASH := 110.0
const SLING_SHARE := 0.5
const FATIGUE_MAX := 10
const FATIGUE_AMP := 0.04  # every hit on a fatigued threat, per stack
const FATIGUE_TIME := 6.0
const FATIGUE_BREAK := 5.0  # the break deals this many pulses' worth at once
var slugs: Array[Dictionary] = []
var sling: Dictionary = {}

func fire_driver(index: int, target: Dictionary, origin: Vector2, amount: float, critical: bool, cap: int) -> void:
	# A slug down the line through the target: whatever stands behind it on that line is pierced too.
	var dir: Vector2 = (Vector2(target.pos) - origin).normalized()
	slugs.append({"pos": origin, "from": origin, "dir": dir, "travelled": 0.0, "amount": amount, "cap": cap, "weapon": index, "crit": critical, "hit": {}, "pierced": 0})

func update_slugs(delta: float) -> void:
	for i in range(slugs.size() - 1, -1, -1):
		var s: Dictionary = slugs[i]
		var a: Vector2 = s.pos
		var b: Vector2 = a + Vector2(s.dir) * DRIVER_SPEED * delta
		for e in enemies:
			if bool(e.dead) or s.hit.has(int(e.id)):
				continue
			var reach: float = DRIVER_WIDTH + float(e.radius)
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(e.pos), a, b)
			if q.distance_squared_to(e.pos) > reach * reach:
				continue
			s.hit[int(e.id)] = true
			var share: float = pow(DRIVER_DECAY, int(s.pierced))
			source_damage.main += apply_damage(e, float(s.amount) * share, int(s.cap), int(s.weapon), bool(s.crit) and int(s.pierced) == 0)
			s.pierced = int(s.pierced) + 1
			status_fx.emit("slug", Vector2(e.pos), Vector2(s.dir))
			if int(s.pierced) >= DRIVER_PIERCE:
				break
		s.pos = b
		s.travelled = float(s.travelled) + DRIVER_SPEED * delta
		if float(s.travelled) >= DRIVER_RANGE or int(s.pierced) >= DRIVER_PIERCE:
			slugs.remove_at(i)

func start_sling(index: int, amount: float, critical: bool, cap: int) -> void:
	# The mass banks one volley for every shot interval it spends in orbit, and each full lap adds speed.
	sling = {"weapon": index, "amount": amount, "crit": critical, "cap": cap, "age": 0.0, "period": SLING_PERIOD, "release": false}

static func curve_point(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	var u: float = 1.0 - t
	return a * u * u + c * 2.0 * u * t + b * t * t

static func curve_tangent(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	var d: Vector2 = (c - a) * 2.0 * (1.0 - t) + (b - c) * 2.0 * t
	return d.normalized() if d.length() > .001 else (b - a).normalized()

func sling_laps() -> float:
	return float(sling.age) / float(sling.period) if not sling.is_empty() else 0.0

func sling_point() -> Vector2:
	if sling.is_empty():
		return Vector2.INF
	# The mass circles the star at the heart of the defense, gathering speed every lap.
	return defense_position() + Vector2.from_angle(sling_laps() * TAU - PI * .5) * SLING_RADIUS

func release_sling() -> bool:
	# Released early by the player: it flies with whatever it has gathered.
	if sling.is_empty() or sling_laps() < 0.5:
		return false
	sling.release = true
	return true

func update_sling(delta: float) -> void:
	if sling.is_empty():
		return
	sling.age = float(sling.age) + delta
	if sling_laps() < SLING_LAPS and not bool(sling.release):
		return
	# Thrown at what it locked on to; failing that the boss, the focus, or the threat closest to breaking through.
	var target: Dictionary = find_enemy(int(sling.get("target", -1)))
	if target.is_empty():
		target = boss_actor() if mode == "boss" else find_enemy(priority_id)
	if target.is_empty():
		var worst: float = -1.0
		for e in enemies:
			if bool(e.dead):
				continue
			var near: float = float(e.age) / maxf(0.01, float(e.lifetime))
			if near > worst:
				worst = near
				target = e
	if target.is_empty():
		return
	var laps: float = minf(float(SLING_LAPS), floor(sling_laps()))
	var volleys: float = maxf(1.0, float(sling.age) / shot_interval(int(sling.weapon)))
	var amount: float = float(sling.amount) * volleys * (1.0 + SLING_GAIN * laps)
	var from: Vector2 = sling_point()
	# It leaves along the direction it was circling (the orbit's tangent), then curves in.
	var orbit_angle: float = sling_laps() * TAU - PI * .5
	var tangent: Vector2 = Vector2.from_angle(orbit_angle + PI * .5)
	var reach: float = from.distance_to(target.pos)
	var ctrl: Vector2 = from + tangent * maxf(140.0, reach * .7)
	var arc_len: float = reach * 1.35
	make_shot(target, from, arc_len / (PROJECTILE_SPEED * 1.6), amount, bool(sling.crit), int(sling.cap), int(sling.weapon), {"mode": "sling", "laps": laps, "ctrl": ctrl})
	fired.emit(int(sling.weapon), from, target.pos, bool(sling.crit))
	sling = {}

func add_fatigue(e: Dictionary, amount: float, cap: int, index: int, critical: bool, visuals: bool) -> float:
	# Each pulse lands, then adds a stack of structural fatigue; a full set breaks the threat apart.
	var dealt: float = 0.0
	if bool(e.dead):
		return 0.0
	e.fatigue = mini(FATIGUE_MAX, int(e.get("fatigue", 0)) + 1)
	e.fatigue_t = FATIGUE_TIME
	if int(e.fatigue) < FATIGUE_MAX:
		return 0.0
	e.erase("fatigue")
	e.erase("fatigue_t")
	var at: Vector2 = e.pos
	var points := PackedVector2Array()
	dealt += apply_damage(e, amount * FATIGUE_BREAK, 1 << 20, index, critical)
	for other in enemies:
		if points.size() >= 10:
			break
		if other == e or bool(other.dead) or Vector2(other.pos).distance_to(at) > 120.0:
			continue
		points.append(other.pos)
		dealt += apply_damage(other, amount * FATIGUE_BREAK * 0.4, cap, index)
	if visuals:
		weapon_strike.emit("resonance", index, at, at, points, critical)
	return dealt

# --- Gravity Lens (chapter 8), Causal Echo (chapter 9), Fold Engine (chapter 10) ---
const LENS_TIME := 2.4
const LENS_RADIUS := 160.0
const LENS_PULL := 90.0  # px per second toward the centre, at the rim
const LENS_SLOW := 0.55  # threats inside move this much slower
const LENS_TICK := 0.3
const LENS_TICK_SHARE := 0.05
const LENS_GATHER := 0.12  # collapse damage grows this much per threat gathered
const ECHO_DELAY := 1.2
const ECHO_FIRST := 0.6
const ECHO_REPLAY := 0.9
const ECHO_CHAIN := 3
const ECHO_CHAIN_SHARE := 0.4
const FOLD_RADIUS := 90.0
const FOLD_BACK := 0.45  # share of the flight path a folded threat is sent back
const FOLD_SHARE := 0.6
const FOLD_GAP := 1.5
const LENS_MAX := 2
var fold_last: float = -100.0
var lenses: Array[Dictionary] = []
var echoes: Array[Dictionary] = []

func lens_slow(e: Dictionary) -> float:
	for l in lenses:
		if Vector2(e.pos).distance_squared_to(l.pos) <= LENS_RADIUS * LENS_RADIUS:
			return 1.0 - LENS_SLOW
	return 1.0

func update_lenses(delta: float) -> void:
	for i in range(lenses.size() - 1, -1, -1):
		var l: Dictionary = lenses[i]
		l.age = float(l.age) + delta
		l.tick = float(l.tick) + delta
		var center: Vector2 = l.pos
		var ticking: bool = float(l.tick) >= LENS_TICK
		if ticking:
			l.tick = 0.0
		for e in enemies:
			if bool(e.dead) or bool(e.boss):
				continue
			var rel: Vector2 = center - Vector2(e.pos)
			var d: float = rel.length()
			if d > LENS_RADIUS or d < 1.0:
				continue
			# Bend the whole flight line toward the lens: the swarm is drawn into one knot.
			var pull: Vector2 = rel / d * minf(d, LENS_PULL * delta * (0.4 + 0.6 * d / LENS_RADIUS))
			e.start = Vector2(e.start) + pull
			e.end = Vector2(e.end) + pull
			if ticking:
				source_damage.main += apply_damage(e, float(l.amount) * LENS_TICK_SHARE, int(l.cap), int(l.weapon))
		if float(l.age) >= float(l.dur):
			# Collapse: everything gathered takes the hit, harder for every threat caught.
			var caught: Array[Dictionary] = []
			for e in enemies:
				if not bool(e.dead) and Vector2(e.pos).distance_squared_to(center) <= LENS_RADIUS * LENS_RADIUS:
					caught.append(e)
			var points := PackedVector2Array()
			var hit: float = float(l.amount) * (1.0 + LENS_GATHER * mini(caught.size(), 20))
			for e in caught:
				points.append(e.pos)
				source_damage.main += apply_damage(e, hit, int(l.cap), int(l.weapon), bool(l.crit))
			weapon_strike.emit("lens_collapse", int(l.weapon), center, center, points, bool(l.crit))
			lenses.remove_at(i)

func update_echoes(delta: float) -> void:
	for i in range(echoes.size() - 1, -1, -1):
		var ec: Dictionary = echoes[i]
		ec.age = float(ec.age) + delta
		var target: Dictionary = find_enemy(int(ec.target))
		if not target.is_empty():
			ec.pos = Vector2(target.pos)
		if float(ec.age) < ECHO_DELAY:
			continue
		echoes.remove_at(i)
		if target.is_empty():
			# The original is gone: the echo lands on whatever now stands nearest.
			var best: float = 160.0 * 160.0
			for e in enemies:
				if not bool(e.dead) and Vector2(e.pos).distance_squared_to(ec.pos) < best:
					best = Vector2(e.pos).distance_squared_to(ec.pos)
					target = e
		if target.is_empty():
			continue
		var points := PackedVector2Array()
		source_damage.main += apply_damage(target, float(ec.amount) * ECHO_REPLAY, int(ec.cap), int(ec.weapon), bool(ec.crit))
		var near: Array = []
		for e in enemies:
			if e != target and not bool(e.dead):
				var d: float = Vector2(e.pos).distance_squared_to(target.pos)
				if d < 220.0 * 220.0:
					near.append([d, e])
		near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for pair in near.slice(0, ECHO_CHAIN):
			var e: Dictionary = pair[1]
			points.append(e.pos)
			source_damage.main += apply_damage(e, float(ec.amount) * ECHO_CHAIN_SHARE, int(ec.cap), int(ec.weapon))
		weapon_strike.emit("echo_replay", int(ec.weapon), Vector2(ec.pos), Vector2(target.pos), points, bool(ec.crit))

func fold_space(index: int, target: Dictionary, origin: Vector2, amount: float, critical: bool, cap: int) -> void:
	# Space folds at most once per FOLD_GAP; shots in between only strike their target.
	if elapsed >= fold_last and elapsed - fold_last < FOLD_GAP:
		source_damage.main += apply_damage(target, amount, cap, index, critical)
		return
	fold_last = elapsed
	# Fold the space around the threat closest to the line: it and its neighbours are sent back
	# along their own flight path. A colossal threat cannot be moved; it takes a heavier blow.
	var center: Vector2 = target.pos
	var worst: float = float(target.age) / maxf(0.01, float(target.lifetime))
	for e in enemies:
		if bool(e.dead) or bool(e.boss):
			continue
		var near: float = float(e.age) / maxf(0.01, float(e.lifetime))
		if near > worst and Vector2(e.pos).distance_squared_to(origin) < 900.0 * 900.0:
			worst = near
			center = e.pos
	var points := PackedVector2Array()
	var sent := PackedVector2Array()
	for e in enemies:
		if bool(e.dead) or Vector2(e.pos).distance_squared_to(center) > FOLD_RADIUS * FOLD_RADIUS:
			continue
		points.append(e.pos)
		if bool(e.boss):
			source_damage.main += apply_damage(e, amount * 1.5, cap, index, critical)
			continue
		if push_back(e, float(e.lifetime) * FOLD_BACK):
			e.pos = enemy_point(e, clampf(float(e.age) / float(e.lifetime), 0.0, 1.0))
		else:
			BodyArsenal.hold(e, PACE_FLOOR, 3.0)
		sent.append(e.pos)
		source_damage.main += apply_damage(e, amount * FOLD_SHARE, cap, index, critical)
	if not bool(target.dead) and not points.has(Vector2(target.pos)):
		source_damage.main += apply_damage(target, amount * FOLD_SHARE, cap, index, critical)
	weapon_strike.emit("fold", index, center, sent[0] if not sent.is_empty() else center, sent, critical)

# --- Build skills: one hand-cast ability per opened build (key cards), each on its own cooldown ---
const SKILLS: Dictionary = {
	"burn": {"n": ["烈焰爆破", "Inferno"], "d": ["引爆全场燃烧目标，立即结算剩余灼烧伤害的 150%，并对周围敌人造成爆炸伤害。", "Every burning threat erupts: 1.5× its remaining burn at once, and bursts"], "cd": 20.0, "aim": false},
	"frost": {"n": ["极寒领域", "Frost Field"], "d": ["指定区域部署冰封力场 · 持续 6 秒，大幅降低范围内敌人的移动速度，并持续叠加冰霜层数", "Click the field: a 6 s frost zone that slows hard and keeps chilling"], "cd": 24.0, "aim": true},
	"shock": {"n": ["雷霆召唤", "Call Lightning"], "d": ["指定打击区域 · 2 秒内连续降下 10 道落雷", "Click the field: 10 bolts strike there over 2 s"], "cd": 22.0, "aim": true},
	"blast": {"n": ["全引信激活", "Hair Trigger"], "d": ["连锁爆破 · 接下来 4 秒内，所有被击毁的敌人均会触发爆炸", "For 4 s, every threat destroyed explodes"], "cd": 25.0, "aim": false},
	"cull": {"n": ["致命标记", "Death Mark"], "d": ["指定目标 · 施加 8 秒死亡标记，处决阈值提升至 30%，受到的伤害 +50%", "Click a threat: for 8 s its cull line is 30% and it takes 50% more"], "cd": 18.0, "aim": true},
}
const FROST_FIELD_TIME := 6.0
const FROST_FIELD_RADIUS := 130.0
const STORM_CALL_BOLTS := 10
const STORM_CALL_TIME := 2.0
const HAIR_TRIGGER_TIME := 4.0
const DEATH_MARK_TIME := 8.0
var skill_cd: Dictionary = {}  # build -> seconds left
var frost_fields: Array[Dictionary] = []
var storm_calls: Array[Dictionary] = []
var hair_trigger: float = 0.0
var breakdown: Dictionary = {}  # damage source -> damage this chapter
var damage_tag: String = ""  # set around build/skill damage so the breakdown can name it

func skills_open() -> Array[String]:
	var open: Array[String] = []
	if not roguelite:
		return open
	for tag in Protocol.TAG_ORDER:
		for id in Protocol.CARDS:
			if str(Protocol.CARDS[id].t) == tag and bool(Protocol.CARDS[id].get("key", false)) and id in proto.held:
				open.append(tag)
				break
	return open

func skill_ready(tag: String) -> bool:
	return float(skill_cd.get(tag, 0.0)) <= 0.0 and tag in skills_open() and mode in ["wave", "boss"]

func cast_skill(tag: String, point: Vector2 = Vector2.INF) -> bool:
	if not skill_ready(tag):
		return false
	var dps: float = nominal_dps()
	match tag:
		"burn":
			var lit: int = 0
			damage_tag = "skill"
			for e in enemies:
				if bool(e.dead) or not e.has("burn_t"):
					continue
				lit += 1
				var stored: float = float(e.burn_dps) * maxf(0.0, float(e.burn_t)) * 1.5
				status_fx.emit("skill_inferno", Vector2(e.pos), Vector2(e.pos))
				status_tick = true
				apply_damage(e, maxf(stored, dps * 0.15), 1 << 20, clampi(stage, 0, STAGE_COUNT - 1))
				status_tick = false
				if not bool(e.dead):
					queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": float(e.unit_hp) * 0.6, "weapon": clampi(stage, 0, STAGE_COUNT - 1)})
			damage_tag = ""
			if lit == 0:
				return false
		"frost":
			if point == Vector2.INF:
				return false
			frost_fields.append({"pos": point, "age": 0.0})
			status_fx.emit("skill_frost", point, point)
		"shock":
			if point == Vector2.INF:
				return false
			storm_calls.append({"pos": point, "age": 0.0, "left": STORM_CALL_BOLTS, "clock": 0.0, "dmg": dps * 0.35})
		"blast":
			hair_trigger = HAIR_TRIGGER_TIME
			status_fx.emit("skill_trigger", defense_position(), defense_position())
		"cull":
			var target: Dictionary = {}
			var best: float = 60.0 * 60.0
			for e in enemies:
				if not bool(e.dead) and Vector2(e.pos).distance_squared_to(point) < best:
					best = Vector2(e.pos).distance_squared_to(point)
					target = e
			if target.is_empty():
				return false
			target.mark_t = DEATH_MARK_TIME
			status_fx.emit("skill_mark", Vector2(target.pos), Vector2(target.pos))
	skill_cd[tag] = float(SKILLS[tag].cd)
	return true

func update_skills(delta: float) -> void:
	for tag in skill_cd.keys():
		skill_cd[tag] = maxf(0.0, float(skill_cd[tag]) - delta)
	hair_trigger = maxf(0.0, hair_trigger - delta)
	for i in range(frost_fields.size() - 1, -1, -1):
		var f: Dictionary = frost_fields[i]
		f.age = float(f.age) + delta
		if float(f.age) >= FROST_FIELD_TIME:
			frost_fields.remove_at(i)
			continue
		for e in enemies:
			if bool(e.dead) or Vector2(e.pos).distance_squared_to(f.pos) > FROST_FIELD_RADIUS * FROST_FIELD_RADIUS:
				continue
			e.chill = minf(float(FREEZE_STACKS), float(e.get("chill", 0.0)) + delta * 2.5)
			e.chill_t = CHILL_HOLD
	for i in range(storm_calls.size() - 1, -1, -1):
		var c: Dictionary = storm_calls[i]
		c.clock = float(c.clock) - delta
		if float(c.clock) > 0.0:
			continue
		c.clock = STORM_CALL_TIME / STORM_CALL_BOLTS
		c.left = int(c.left) - 1
		var spot: Vector2 = Vector2(c.pos) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 90.0)
		var target: Dictionary = {}
		var best: float = 110.0 * 110.0
		for e in enemies:
			if not bool(e.dead) and Vector2(e.pos).distance_squared_to(spot) < best:
				best = Vector2(e.pos).distance_squared_to(spot)
				target = e
		if not target.is_empty():
			spot = target.pos
			damage_tag = "skill"
			apply_damage(target, float(c.dmg), 1 << 20, clampi(stage, 0, STAGE_COUNT - 1))
			damage_tag = ""
		status_fx.emit("bolt", spot + Vector2(0, -340), spot)
		if int(c.left) <= 0:
			storm_calls.remove_at(i)

func frost_field_slow(e: Dictionary) -> float:
	for f in frost_fields:
		if Vector2(e.pos).distance_squared_to(f.pos) <= FROST_FIELD_RADIUS * FROST_FIELD_RADIUS:
			return 0.3
	return 1.0

const WEAPON_TAGS: Array[String] = ["w0", "w1", "w2", "w3", "w4", "w5", "w6", "w7", "w8", "w9"]

func damage_source(weapon_index: int) -> String:
	# Build and skill damage carries its own name; everything else belongs to the weapon that fired.
	if damage_tag != "":
		return damage_tag
	return credit if credit != "" else WEAPON_TAGS[clampi(weapon_index, 0, STAGE_COUNT - 1)]

func note_damage(tag: String, amount: float, critical: bool = false) -> void:
	if amount > 0.0:
		breakdown[tag] = float(breakdown.get(tag, 0.0)) + amount
		wave_damage[tag] = float(wave_damage.get(tag, 0.0)) + amount
		var kind: String = damage_kind(tag, critical)
		wave_kinds[kind] = float(wave_kinds.get(kind, 0.0)) + amount
		var at: int = series_at()
		wave_series[at + 1] += amount
		wave_series[at + 2 + SERIES_CAT.get(tag, 0)] += amount

# The wave report's chart (TODO 371): one row a second of the wave, flat, SERIES_STRIDE wide:
# kills, damage, then damage by SERIES_KINDS (physical, the four elements, reactions, skills).
const SERIES_KINDS: Array[String] = ["physical", "burn", "frost", "shock", "blast", "reaction", "skill"]
const SERIES_CAT := {"burn": 1, "frost": 2, "shock": 3, "blast": 4, "reaction": 5, "skill": 6}
const SERIES_STRIDE := 9
const SERIES_SECONDS := 600
var wave_series := PackedFloat64Array()

func series_at() -> int:
	var at: int = mini(int(wave_elapsed), SERIES_SECONDS) * SERIES_STRIDE
	if wave_series.size() < at + SERIES_STRIDE:
		wave_series.resize(at + SERIES_STRIDE)
	return at

var wave_damage: Dictionary = {}  # source tag -> damage this wave
var wave_kinds: Dictionary = {}   # direct / crit / element / reaction / skill -> damage this wave

static func damage_kind(tag: String, critical: bool) -> String:
	# Kinds cut across the sources: a celestial or turret hit is still a direct or a critical one.
	if tag in ["reaction", "skill"]:
		return tag
	if tag in ["burn", "frost", "shock", "blast"]:
		return "element"
	return "crit" if critical else "direct"

func close_wave_report() -> Dictionary:
	# The wave just ended, packed for the report card; the counts start again for the next one.
	var report: Dictionary = {"stage": stage, "wave": wave, "time": wave_elapsed, "kills": wave_killed, "damage": wave_damage.duplicate(), "kinds": wave_kinds.duplicate(), "series": wave_series.duplicate(), "rewinds": wave_rewinds}
	wave_rewinds = 0
	wave_damage.clear()
	wave_kinds.clear()
	wave_series.clear()
	return report

func breakdown_top(count: int = 4) -> Array:
	# [[tag, share], ...] largest first.
	var total: float = 0.0
	for tag in breakdown:
		total += float(breakdown[tag])
	var rows: Array = []
	for tag in breakdown:
		rows.append([tag, float(breakdown[tag]) / maxf(1.0, total)])
	rows.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	return rows.slice(0, count)

func update_sweeps(delta: float) -> void:
	for i in range(sweeps.size() - 1, -1, -1):
		var sw: Dictionary = sweeps[i]
		var before: float = clampf(float(sw.age) / float(sw.dur), 0, 1)
		sw.age = float(sw.age) + delta
		var after: float = clampf(float(sw.age) / float(sw.dur), 0, 1)
		var a0: float = lerpf(float(sw.from), float(sw.to), before)
		var a1: float = lerpf(float(sw.from), float(sw.to), after)
		var at: Vector2 = sw.origin
		for e in enemies:
			if bool(e.dead) or sw.hit.has(int(e.id)):
				continue
			var rel: Vector2 = Vector2(e.pos) - at
			if rel.length() > float(sw.reach):
				continue
			for offset in sw.beams:
				var d0: float = angle_difference(a0 + float(offset), rel.angle())
				var d1: float = angle_difference(a1 + float(offset), rel.angle())
				# Crossed when the beam passes the threat's bearing this tick.
				if (d0 >= 0.0 and d1 <= 0.0) or (d0 <= 0.0 and d1 >= 0.0) or absf(d1) < .02:
					if absf(d0) < 1.0 and absf(d1) < 1.0:
						sw.hit[int(e.id)] = true
						var primary: bool = int(e.id) == int(sw.primary)
						source_damage.main += apply_damage(e, float(sw.amount) * (1.0 if primary else float(sw.share)), int(sw.cap), int(sw.weapon), bool(sw.crit) and primary)
						break
		if float(sw.age) >= float(sw.dur):
			# A primary the beam somehow missed (it moved) still takes the volley.
			var primary_e: Dictionary = find_enemy(int(sw.primary))
			if not primary_e.is_empty() and not sw.hit.has(int(sw.primary)):
				source_damage.main += apply_damage(primary_e, float(sw.amount), int(sw.cap), int(sw.weapon), bool(sw.crit))
			sweeps.remove_at(i)

func land_special(p: Dictionary, target: Dictionary, visuals: bool) -> float:
	# Arrival effects of the projectile-borne chapter weapons.
	var dealt: float = 0.0
	var at: Vector2 = target.pos
	var index: int = int(p.weapon)
	var points := PackedVector2Array()
	match str(p.mode):
		"rod":
			for e in enemies:
				if points.size() >= 12:
					break
				if e == target or bool(e.dead) or Vector2(e.pos).distance_to(at) > 70.0:
					continue
				points.append(e.pos)
				dealt += apply_damage(e, float(p.damage) * .4, int(p.coverage), index)
			if visuals:
				weapon_strike.emit("rod", index, p.from, at, points, bool(p.crit))
		"well":
			# Gravity first drags the swarm together, then flings it back outward.
			for e in enemies:
				if points.size() >= 16:
					break
				if e == target or bool(e.dead) or Vector2(e.pos).distance_to(at) > WELL_RADIUS:
					continue
				points.append(e.pos)
				dealt += apply_damage(e, float(p.damage) * WELL_SHARE, int(p.coverage), index)
				if not bool(e.dead) and not bool(e.boss):
					if not push_back(e, WELL_PUSH):
						BodyArsenal.hold(e, .5, 1.0)
			if visuals:
				weapon_strike.emit("well", index, p.from, at, points, bool(p.crit))
		"resonance":
			dealt += add_fatigue(target, float(p.damage), int(p.coverage), index, bool(p.crit), visuals)
		"sling":
			# The slung mass lands: the target takes it all, the area takes half.
			for e in enemies:
				if points.size() >= 14:
					break
				if e == target or bool(e.dead) or Vector2(e.pos).distance_to(at) > SLING_SPLASH:
					continue
				points.append(e.pos)
				dealt += apply_damage(e, float(p.damage) * SLING_SHARE, int(p.coverage), index)
			if visuals:
				weapon_strike.emit("sling", index, p.from, at, points, bool(p.crit))

	return dealt

# Damage actually landed per source (main arsenal / turret ring / bodies).
var source_damage: Dictionary = {"main": 0.0, "turret": 0.0, "body": 0.0}

func turret_count() -> int:
	return mini(TURRET_SLOTS, int(levels.get("turrets", 0)))

func turret_position(slot: int) -> Vector2:
	return turret_position_at(slot, stage)

func turret_position_at(slot: int, view_stage: int) -> Vector2:
	if view_stage == 0:
		var side: float = -1.0 if slot % 2 == 0 else 1.0
		return Vector2(500.0 + side * (56.0 + (slot / 2) * 24.0), 586.0)
	var count: int = turret_count()
	var placed: int = 0
	var radius: float = 74.0
	for ring in range(TURRET_RINGS.size()):
		var in_ring: int = mini(TURRET_RINGS[ring], count - placed)
		if slot < placed + in_ring:
			var a: float = (slot - placed) * TAU / in_ring + ring * 0.3
			return defense_position_at(view_stage) + Vector2(cos(a), sin(a)) * radius
		placed += in_ring
		radius += 12.0
	return defense_position_at(view_stage)

func arsenal_rate(value: Callable) -> float:
	var total: float = 0.0
	for i in range(STAGE_COUNT):
		if owned[i]:
			total += float(value.call(i)) / shot_interval(i)
	return total

func turret_shot_damage() -> float:
	var v = calc_get(5000)
	return v if v != null else calc_put(5000, turret_shot_damage_now())

func turret_shot_damage_now() -> float:
	return (0.05 + proto.fx("turret") + Growth.fold_sum(self, "turret")) * int(levels.get("turrets", 0)) * arsenal_rate(shot_damage) * TURRET_PERIOD / maxi(1, turret_count())

func turret_coverage() -> int:
	var v = calc_get(5001)
	return v if v != null else calc_put(5001, turret_coverage_now())

func turret_coverage_now() -> int:
	return maxi(1, int(0.05 * int(levels.get("turrets", 0)) * arsenal_rate(coverage) * TURRET_PERIOD / maxi(1, turret_count())))

var lanes_cache: Array[Dictionary] = []
var lanes_ready: bool = false

func turret_lanes() -> Array[Dictionary]:
	# Living threats, soonest to land first. Sorted natively on packed keys (time left in
	# microseconds, index in the low bits) and kept for the rest of the step.
	if lanes_ready:
		var alive: Array[Dictionary] = []
		for e in lanes_cache:
			if not bool(e.dead):
				alive.append(e)
		return alive
	var keys := PackedInt64Array()
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		if not bool(e.dead):
			keys.append((int(maxf(0.0, float(e.lifetime) - float(e.age)) * 1000000.0) << 16) | i)
	keys.sort()
	lanes_cache.clear()
	for k in keys:
		lanes_cache.append(enemies[k & 0xFFFF])
	lanes_ready = true
	return lanes_cache.duplicate()

func body_converted_at(body_stage: int, slot: int) -> bool:
	return (bodies[body_stage] >> slot) & 1 == 1

func converted_count(body_stage: int) -> int:
	var n: int = 0
	for k in range(BODIES[body_stage].size()):
		if body_converted_at(body_stage, k):
			n += 1
	return n

func total_bodies() -> int:
	var n: int = 0
	for s in range(body_reach() + 1):
		n += converted_count(s)
	return n

func body_reach() -> int:
	# The furthest scale whose converted bodies fire here (the campaign: the one it stands in; TODO 480: the
	# expedition's celestial fleet lets the first scale's gun fire in the city too).
	return stage

func body_cost() -> float:
	var base: float = 80.0 if stage == 0 else float(stage_data().weapon_price) * 2.0
	return base * pow(BODY_PRICE_GROWTH, converted_count(stage)) * proto.mult("bodycost")

func convert_body(slot: int) -> bool:
	if slot < 0 or slot >= BODIES[stage].size() or body_converted_at(stage, slot) or mode in ["title", "transition", "victory"]:
		return false
	var price: float = body_cost()
	if money + 0.00001 < price:
		return false
	money -= price
	bodies[stage] |= 1 << slot
	body_converted.emit(stage, slot)
	notice.emit(TranslationServer.translate(str(BODIES[stage][slot].name)) + TranslationServer.translate("天体改造完成 · ") + TranslationServer.translate(str(BODIES[stage][slot].weapon)) + TranslationServer.translate("系统上线"))
	checkpoint.emit()
	return true

func scene_body_position(body_stage: int, slot: int) -> Vector2:
	# Where the body sits in its own scale's scene (orbits follow game time).
	var spec: Dictionary = BODIES[body_stage][slot]
	var c := Vector2(500.0, 325.0)
	if spec.has("at"):
		return spec.at
	if spec.has("node"):
		var i: int = int(spec.node)
		var r: float = sqrt(float(i) / 34.0) * 290.0
		return c + Vector2(cos(i * 2.399), sin(i * 2.399)) * r
	var a: float = float(spec.angle) + elapsed * float(spec.speed)
	return c + Vector2(cos(a), sin(a)) * float(spec.orbit)

func body_position(body_stage: int, slot: int) -> Vector2:
	return body_position_at(body_stage, slot, stage)

func body_orbit_radius(view_stage: int = -1) -> float:
	return BODY_ORBIT_RADII[stage if view_stage < 0 else view_stage]

# Chapters whose centre is still the Sun: the Dyson sphere stays wrapped round it there
# instead of joining the inherited orbit.
const SUN_CENTRED: Array[int] = [3, 4, 5]

func body_on_sun(body_stage: int, slot: int, view_stage: int) -> bool:
	return body_stage != view_stage and view_stage in SUN_CENTRED and str(BODIES[body_stage][slot].get("form", "")) == "dyson"

# Each inherited gun's place in the orbit, per viewed chapter, rebuilt only when the converted set
# changes (TODO 369: ranking afresh on every query was 50 x 50 steps a frame, in draw and in fire).
var rank_cache: Dictionary = {}

func body_rank(view_stage: int) -> Dictionary:
	var sig: int = bodies.hash()
	var cached: Dictionary = rank_cache.get(view_stage, {})
	if not cached.is_empty() and int(cached.sig) == sig:
		return cached
	var index: Dictionary = {}
	var count: int = 0
	for s in range(view_stage):
		for k in range(BODIES[s].size()):
			if not body_converted_at(s, k) or body_on_sun(s, k, view_stage):
				continue
			index[s * 16 + k] = count
			count += 1
	cached = {"sig": sig, "index": index, "count": count}
	rank_cache[view_stage] = cached
	return cached

func body_position_at(body_stage: int, slot: int, view_stage: int) -> Vector2:
	if body_stage == view_stage:
		return scene_body_position(body_stage, slot)
	if body_on_sun(body_stage, slot, view_stage):
		return defense_position_at(view_stage)
	# Rank only the guns actually inherited. A fixed angular increment wrapped
	# every nine slots and put later guns beside earlier ones, leaving large gaps.
	var rank: Dictionary = body_rank(view_stage)
	var index: int = int(rank.index.get(body_stage * 16 + slot, -1))
	var count: int = int(rank.count)
	# Also allow a read-only position query before a body has been converted.
	if index < 0:
		index = count
		count += 1
	var step: float = TAU / maxi(1, count)
	var rotation: float = fposmod(elapsed * .25, TAU)
	var a: float = fposmod(index * step + rotation, TAU)
	return defense_position_at(view_stage) + Vector2.from_angle(a) * body_orbit_radius(view_stage)

var body_stars: Dictionary = {}  # "stage:slot" -> stars 0..3
var firing_star: int = 0  # the star of the body whose attack is being cast right now
var echoing: bool = false  # this cast is a third star's second cast
var star_echoes: Array = []  # third-star second casts waiting: {t, s, k}
const STAR_ECHO_DELAY := .35
const STAR_ECHO_SHARE := .6  # the second cast hits for this share
var salvo_clock: float = 0.0

func star_of(body_stage: int, slot: int) -> int:
	return int(body_stars.get("%d:%d" % [body_stage, slot], 0))

func star_scale(body_stage: int, slot: int) -> float:
	# TODO 358: star 1 and star 3 each multiply the damage; star 2 is cadence instead.
	var n: int = star_of(body_stage, slot)
	return (STAR_GAIN if n >= 1 else 1.0) * (STAR_GAIN if n >= 3 else 1.0) * Civ.role_damage(self, body_stage, slot)

# Attacks whose third star is not a second cast but a change of their own (done where they fire).
const STAR_ECHO_SKIP: Array[String] = ["swarm", "meteor", "quake", "chrono", "shell"]

func split_missile(p: Dictionary, host: Dictionary) -> void:
	var best: Dictionary = {}
	var near: float = 160.0
	for x in enemies:
		if bool(x.dead) or x == host:
			continue
		var d: float = Vector2(x.pos).distance_to(host.pos)
		if d < near:
			near = d
			best = x
	if best.is_empty():
		return
	var m: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
	m.clear()
	m.merge(p, true)
	var each: float = float(p.damage) * .5
	m.merge({"target": int(best.id), "from": Vector2(host.pos), "pos": Vector2(host.pos), "end": Vector2(best.pos), "age": 0.0, "duration": maxf(0.05, near / SWARM_SPEED), "damage": each, "effective": each, "split": false}, true)
	shots.append(m)

func run_echoes(step: float) -> void:
	for i in range(star_echoes.size() - 1, -1, -1):
		var e: Dictionary = star_echoes[i]
		e.t = float(e.t) - step
		if float(e.t) > 0.0:
			continue
		star_echoes.remove_at(i)
		if not body_converted_at(int(e.s), int(e.k)) or enemies.is_empty():
			continue
		# The next threat over: the one nearest the body that is not already spoken for.
		var from: Vector2 = body_position(int(e.s), int(e.k))
		var best: Dictionary = {}
		var near: float = INF
		for x in enemies:
			if bool(x.dead):
				continue
			var d: float = Vector2(x.pos).distance_squared_to(from) * (1.6 if int(x.id) == priority_id else 1.0)
			if d < near:
				near = d
				best = x
		if best.is_empty():
			continue
		echoing = true
		fire_body_once(int(e.s), int(e.k), best)
		echoing = false

# Third-star awakenings (TODO 358): one of a body's own, named on its card. Chapter by chapter.
const AWAKENINGS := {
	"0:0": ["锁定接力", "Relay Lock", "导弹锁定的目标被击毁后，仍在飞行的导弹会立即转向距离最近的其他敌人。", "When a missile's target is destroyed, missiles still in flight turn at once to the nearest other threat."],
	"0:1": ["城市警报", "City Alarm", "每轮齐射结束后的 3 秒内，所有城市炮台的射击速度提高 25%。", "For 3 s after each salvo, every city gun fires 25% faster."],
	"0:2": ["地基共振", "Bedrock Resonance", "被震波命中的敌人会停止行动 0.4 秒。", "Threats hit by the shock waves stop moving for 0.4 s."],
	"1:0": ["大潮", "Spring Tide", "敌人被拖回后再次开始移动时，速度会降低 30%，持续 3 秒。", "Once dragged back, threats move 30% slower for 3 s when they set off again."],
	"1:1": ["凯斯勒连锁", "Kessler Cascade", "碎片环每消灭一个敌人，持续时间就会延长 0.5 秒，最多延长至原来的 2 倍。", "Each threat the debris ring destroys keeps it up 0.5 s longer, up to twice its time."],
	"1:2": ["感应网络", "Induction Net", "被磁脉冲锁定的敌人会额外受到 25% 的武器伤害。", "Threats locked by the magnetic pulse take 25% more weapon damage."],
	"2:0": ["近日高温", "Perihelion Heat", "子弹命中后会在落点形成一片高温区域，经过这里的敌人会受到燃烧伤害。", "Each bomblet leaves a patch of searing heat where it lands; threats crossing it burn."],
	"2:1": ["酸云", "Acid Clouds", "波前经过时会削弱敌人 30% 的装甲防御，并优先破坏敌人的护盾。", "The wavefront eats 30% of a threat's armour and goes for its shield first."],
	"2:2": ["火卫坠落", "Phobos Falls", "每发动 5 次陨石雨，就会额外召来一颗巨大的火卫一撞击战场。", "Every fifth meteor shower, the huge moon Phobos is brought down on the field as well."],
	"2:3": ["小行星采矿", "Asteroid Mining", "被该天体击杀的敌人会额外掉落 20% 的资金。", "Threats this body destroys drop 20% more funds."],
	"2:4": ["日冕抛射", "Coronal Mass Ejection", "每隔 20 秒会出现一次覆盖全屏的耀斑，对所有敌人造成伤害。", "Every 20 s a flare sweeps the whole screen, damaging every threat."],
	"3:0": ["大红斑", "Great Red Spot", "敌人在引力井中心停留的时间越长，每秒受到的伤害就越高。伤害每秒翻倍，直到达到上限。", "The longer a threat stays at the heart of the well, the more it takes each second: double every second, up to a limit."],
	"3:1": ["卡西尼缝", "Cassini Division", "冲击环会留出一道缺口，进入缺口的敌人如果生命值低于 15%，就会被直接消灭。", "The shock ring keeps a gap; a threat in the gap under 15% health is destroyed outright."],
	"3:2": ["钻石雨", "Diamond Rain", "晶体破碎时会向周围飞出钻石碎片，被碎片击中的敌人也会逐渐长出晶体。", "When a crystal shatters, diamond shards fly out, and the threats they hit start growing crystals too."],
	"3:3": ["逆行海卫", "Retrograde Triton", "风暴结束时，海卫一会沿着风暴范围旋转一圈，撞击范围内的所有敌人。", "As the storm dies, Triton sweeps once round it and strikes every threat inside."],
	"3:4": ["潮汐锁定", "Tidal Lock", "被流星锤缠绕过的敌人会永久降低 20% 的移动速度。", "Threats the bola has wrapped move 20% slower for good."],
	"4:0": ["金唱片", "Golden Record", "航迹经过的敌人会被标记，这些敌人死亡时会发生爆炸并伤害周围的其他敌人。", "Threats the path passes are marked; when a marked threat dies it explodes and hurts the threats around it."],
	"4:1": ["深寒", "Deep Cold", "震波命中敌人后，会将其冻结 1 秒。", "The shock waves freeze the threats they hit for 1 s."],
	"4:2": ["彗尾", "Comet Tail", "陨石落地后会形成一条持续造成伤害的彗尾，经过彗尾的敌人会受到伤害。", "Each meteor leaves a burning tail where it lands; threats crossing it take damage."],
	"4:3": ["爱因斯坦环", "Einstein Ring", "透镜范围内的敌人被击杀后，放大效果会自动转移到距离最近的其他敌人身上。", "When a threat dies inside the lens, the lens moves on to the nearest other threat."],
	"4:4": ["彗核召唤", "Comet Call", "每次攻击都有 25% 的概率额外召来一颗彗核，从屏幕外撞入战场。", "Each attack has a 25% chance to call one more comet nucleus crashing in from off-screen."],
	"5:0": ["乱纪元", "Chaotic Era", "位于三角形范围内的敌人会暂时失去方向判断，移动方向被打乱 1 秒。", "Threats inside the triangle lose their bearings: their course is thrown off for 1 s."],
	"5:1": ["猎犬嗅迹", "Scent of the Hound", "白矮星会优先撞击精英敌人，对精英造成的伤害提高 50%。", "The white dwarf goes for elites first and deals 50% more to them."],
	"5:2": ["自行", "Proper Motion", "导弹的飞行距离越远，命中时造成的伤害就越高，最多提高 60%。", "The further a missile flies, the harder it hits: up to 60% more."],
	"5:3": ["鹊桥", "Magpie Bridge", "能量网收紧时会把范围内的敌人集中到一起，让范围攻击更容易同时命中多个目标。", "As the net closes it gathers the threats inside into one spot, so area attacks catch more of them at once."],
	"5:4": ["晕环", "Halo", "震波范围内的友方炮台会获得 20% 的射速加成，持续 4 秒。", "Friendly guns inside the shock waves fire 20% faster for 4 s."],
	"6:0": ["超新星", "Supernova", "每发动 10 次震波，第 10 次就会变成超新星爆发，攻击范围扩大至原来的 3 倍。", "Every tenth quake goes supernova: three times the reach."],
	"6:1": ["精准计时", "Pulsar Timing", "连续发射的 8 颗子弹全部命中敌人后，下一轮连射造成的伤害翻倍。", "When every pulse of a train hits, the next train deals double damage."],
	"6:2": ["星团连线", "Cluster Lines", "子弹落点之间会形成连接线，接触这些线路的敌人会受到伤害。", "Lines join where the bomblets land; threats touching the lines take damage."],
	"6:3": ["潮汐尾", "Tidal Tail", "陨石雨会产生引力效果，将攻击范围内的敌人逐渐拉向中心。", "The meteor shower pulls the threats in its area slowly toward its centre."],
	"6:4": ["星流", "Star Stream", "导弹命中后会在落点留下一股星流，经过星流的敌人会降低 20% 的移动速度。", "Each missile leaves a star stream where it hits; threats crossing it move 20% slower."],
	"6:5": ["事件视界", "Event Horizon", "位于引力井正中心的普通敌人会被立即消灭。", "Ordinary threats at the very heart of the well are destroyed at once."],
	"7:0": ["星系碰撞", "Galaxy Collision", "攻击带有护盾的敌人时，造成的伤害翻倍。", "Double damage against shielded threats."],
	"7:1": ["三角测量", "Triangulation", "每次释放波前时，都会同时向三个不同方向发动攻击。", "Each wavefront goes out in three directions at once."],
	"7:2": ["并合", "Merger", "合并闪光结束后，会在原来的位置形成一个小型引力井，持续 2 秒。", "After the merger flash, a small gravity well stays on the spot for 2 s."],
	"7:3": ["暗物质晕", "Dark Matter Halo", "爆炸范围内的敌人会进入易伤状态，在接下来的 5 秒内额外受到 40% 的伤害。", "Threats in the blast are left exposed: they take 40% more damage for 5 s."],
	"7:4": ["大吸引", "Great Pull", "每次生成引力井时，都会将屏幕内的所有敌人向引力井中心拉动一小段距离。", "Each new well pulls every threat on screen a little toward its centre."],
	"7:5": ["宇宙流", "Cosmic Flow", "震波会将命中的敌人朝远离核心的方向击退一段距离。", "The shock waves knock the threats they hit back, away from the core."],
	"8:0": ["长城加固", "Wall Reinforced", "被墙体阻挡的敌人会额外受到 30% 的伤害，墙体的持续时间也会延长至原来的 1.5 倍。", "Threats held by the wall take 30% more damage, and the wall stands half as long again."],
	"8:1": ["伽马暴", "Gamma-Ray Burst", "波前命中精英敌人时，会额外造成相当于目标当前生命值 10% 的伤害。", "When the wavefront hits an elite it also deals 10% of the elite's current health."],
	"8:2": ["相对论喷流", "Relativistic Jets", "喷流可以贯穿所有目标，不再受到贯穿数量限制。", "The jets go through every target, with no limit."],
	"8:3": ["各向同性", "Isotropy", "释放冲击环时，屏幕的四个角落也会各自发生一次爆炸。", "Each shock ring also sets off a blast in each corner of the screen."],
	"8:4": ["超空洞", "Supervoid", "位于引力井范围内的敌人会失去护盾效果，并且无法恢复生命值。", "Threats inside the well lose their shields and cannot heal."],
	"8:5": ["虚无", "Nothingness", "被陨石击杀的敌人不会再触发分裂或召唤效果。", "Threats the meteors destroy do not split or summon."],
	"9:0": ["时间回溯", "Time Rewind", "解除锚点的冻结效果时，会按照敌人在冻结期间累计受到伤害的 2 倍进行结算。", "When the anchor lets go, the threats pay twice what they took while frozen."],
	"9:1": ["镜像", "Mirror", "被劫持的敌人会额外复制出一个分身，两个目标会一起发动冲撞攻击。", "A hijacked threat gets a mirror twin, and the two ram together."],
	"9:2": ["自我复制", "Self-Replication", "纳米虫每次跳跃后，造成的伤害都会提高 10%，可以无限叠加。", "Each jump the nanites make adds 10% to their damage, with no limit."],
	"9:3": ["弦振", "String Vibration", "波前到达边缘后会沿原路反弹，最多可以往返 2 次。", "The wavefront bounces back from the edge along its path, up to twice."],
	"9:4": ["卷曲维度", "Curled Dimension", "引力井会将范围内的普通敌人直接传送回它们的出生位置。", "The well sends the ordinary threats inside straight back to where they appeared."],
	"9:5": ["膜碰撞", "Brane Collision", "冲击环与其他天体的攻击发生交叉时，会在交叉位置额外引发一次爆炸。", "Where the shock ring crosses another body's attack, a further blast goes off."],
}
const WALL_AMP := 1.3
const DARK_AMP := 1.4
var nova_count: int = 0
var pulse_bonus: bool = false  # the Crab's Pulsar Timing: the next train hits twice as hard
var golden_marks: Dictionary = {}  # Voyager's Golden Record: enemy id -> blast damage when it dies
var halo_until: Dictionary = {}  # Arcturus's Halo: "stage:slot" -> elapsed time the boost lasts to
const ACID_AMP := 1.0 / 0.7  # Venus's acid: 30% of the armour gone
const PHOBOS_EVERY := 5
const CORONA_EVERY := 20.0
var phobos_count: int = 0
var corona_t: float = 0.0
var mining_boost: float = 1.0  # Vesta's mining: set while its missiles land
const INDUCT_AMP := 1.25
var city_alarm_t: float = 0.0  # Central tower's awakening: city guns run faster while it lasts

func golden_bursts() -> void:
	var blasts: Array = []
	for id in golden_marks.keys():
		var e: Dictionary = find_enemy(int(id))
		if e.is_empty() or bool(e.dead):
			var at: Variant = e.get("pos") if not e.is_empty() else null
			if at == null:
				var gone: Dictionary = enemies_by_id.get(int(id), {})
				at = gone.get("pos")
			if at != null:
				blasts.append([Vector2(at), float(golden_marks[id])])
			golden_marks.erase(id)
	credit = "body"
	for b in blasts:
		for x in enemies:
			if not bool(x.dead) and Vector2(x.pos).distance_to(b[0]) <= 80.0:
				apply_damage(x, float(b[1]), body_coverage(), 4)
		burst_style = "golden"
		shell_burst.emit(b[0], 80.0, 4, false)
		burst_style = ""
	credit = ""

func gather(e: Dictionary, to: Vector2, share: float) -> void:
	# Vega's Magpie Bridge: shift the whole flight line so the threat stands nearer the spot.
	if bool(e.boss) or bool(e.dead):
		return
	var d: Vector2 = (to - Vector2(e.pos)) * share
	e.start = Vector2(e.start) + d
	e.end = Vector2(e.end) + d
	e.pos = Vector2(e.pos) + d

func halo_rate(body_stage: int, slot: int) -> float:
	return 1.2 if float(halo_until.get("%d:%d" % [body_stage, slot], -1.0)) > elapsed else 1.0

func blast_at(at: Vector2, radius: float, amount: float, cap: int, weapon_index: int) -> void:
	credit = "body"
	for e in enemies:
		if not bool(e.dead) and Vector2(e.pos).distance_to(at) <= radius:
			apply_damage(e, amount, cap, weapon_index)
	credit = ""
	shell_burst.emit(at, radius, weapon_index, false)

func coronal_flare() -> void:
	# The whole screen: one strike on every threat, from the Sun.
	var amount: float = body_shot_damage() * star_scale(2, 4) * 3.0
	var cap: int = body_coverage() * star_cover(2, 4)
	credit = "body"
	for e in enemies.duplicate():
		if not bool(e.dead):
			apply_damage(e, amount, cap, 2)
	credit = ""
	burst_style = "corona"
	shell_burst.emit(body_position(2, 4), 1400.0, 2, true)
	burst_style = ""

func cassini(origin: Vector2, radius: float, weapon_index: int) -> void:
	# Saturn's Cassini Division: a gap turns round the ring; a weak threat caught in it is cut down.
	var gap: float = elapsed * .8
	for e in enemies:
		if bool(e.dead) or bool(e.boss) or int(e.members) > 1:
			continue
		var rel: Vector2 = Vector2(e.pos) - origin
		if rel.length() > radius or absf(angle_difference(gap, rel.angle())) > .3:
			continue
		if float(e.hp) < float(e.unit_hp) * .15:
			credit = "body"
			apply_damage(e, float(e.hp) * 2.0 + 1.0, 1, weapon_index)
			credit = ""

func corrode(e: Dictionary) -> void:
	# Venus's Acid Clouds: the shield goes first (half of it at a touch), then the armour softens.
	if float(e.get("shield", 0.0)) > 0.0:
		e.shield = float(e.shield) * .5
	e.acid_t = 4.0

func awake(body_stage: int, slot: int) -> bool:
	return star_of(body_stage, slot) >= 3 and AWAKENINGS.has("%d:%d" % [body_stage, slot])

func star_rate(body_stage: int, slot: int) -> float:
	return (STAR_RATE if star_of(body_stage, slot) >= 2 else 1.0) * Civ.role_rate(self, body_stage, slot) * auto_body_rate

func star_cover(body_stage: int, slot: int) -> int:
	return (2 if star_of(body_stage, slot) >= 3 else 1) * Civ.role_cover(self, body_stage, slot)

func star_cost(body_stage: int, slot: int) -> float:
	var n: int = star_of(body_stage, slot)
	if n >= STAR_MAX:
		return INF
	var base: float = 80.0 if stage == 0 else float(stage_data().weapon_price) * 2.0
	return base * STAR_PRICE[n] * proto.mult("bodycost")

func raise_star(body_stage: int, slot: int) -> bool:
	if not body_converted_at(body_stage, slot) or star_of(body_stage, slot) >= STAR_MAX or mode in ["title", "transition", "victory"]:
		return false
	var price: float = star_cost(body_stage, slot)
	if money + 0.00001 < price:
		return false
	money -= price
	body_stars["%d:%d" % [body_stage, slot]] = star_of(body_stage, slot) + 1
	body_starred.emit(body_stage, slot, star_of(body_stage, slot))
	checkpoint.emit()
	return true

func body_period() -> float:
	return BODY_PERIOD / proto.mult("bodyrate")

func body_shot_damage() -> float:
	var v = calc_get(5002)
	return v if v != null else calc_put(5002, BODY_SHARE * proto.mult("body") * arsenal_rate(shot_damage) * BODY_PERIOD)

func body_coverage() -> int:
	var v = calc_get(5003)
	return v if v != null else calc_put(5003, maxi(1, int(BODY_SHARE * arsenal_rate(coverage) * BODY_PERIOD * proto.mult("bodycov"))))

func body_attack(body_stage: int, slot: int) -> String:
	return str(BODIES[body_stage][slot].get("attack", "shell"))

# Read-only base volley values shared with the inspection card. Special attacks
# keep their existing splash/chaining multipliers and crits in fire_body_special.
func body_weapon_stats(body_stage: int, slot: int) -> Dictionary:
	var attack: String = body_attack(body_stage, slot)
	var every: int = int(ATTACK_EVERY.get(attack, 1))
	var stats: Dictionary = {"attack": attack, "damage": body_shot_damage() * every * star_scale(body_stage, slot), "interval": body_period() * every / star_rate(body_stage, slot), "coverage": body_coverage() * star_cover(body_stage, slot), "stars": star_of(body_stage, slot)}
	if stage==0 and body_stage==0:
		stats.merge({"shots":body_modes.count(body_stage,slot),"volley_damage":body_shot_damage()*every*body_modes.count(body_stage,slot)*body_modes.shot_share(body_stage,slot)})
	return stats

func set_body_shots(body_stage: int, slot: int, count: int) -> bool:
	return body_modes.configure(self,body_stage,slot,count)

func fire_body(body_stage: int, slot: int, target: Dictionary, lanes: Array[Dictionary] = [], beat: int = 0) -> void:
	fire_body_once(body_stage,slot,target,lanes,beat)
	body_modes.enqueue(self,body_stage,slot,int(target.id),beat)

func fire_body_once(body_stage: int, slot: int, target: Dictionary, lanes: Array[Dictionary] = [], beat: int = 0) -> void:
	var attack: String = body_attack(body_stage, slot)
	firing_star = star_of(body_stage, slot)
	if attack == "wave" and body_stage == 9 and slot == 3 and awake(9, 3) and not echoing:
		# String Vibration: the wavefront comes back along its path, twice.
		star_echoes.append({"t": .45, "s": body_stage, "k": slot})
		star_echoes.append({"t": .9, "s": body_stage, "k": slot})
	if firing_star >= 3 and not echoing and not attack in STAR_ECHO_SKIP:
		# Third star: the attack comes again a moment later, on the next threat over.
		star_echoes.append({"t": STAR_ECHO_DELAY, "s": body_stage, "k": slot})
	if attack not in ["shell", "cluster"]:
		credit = "body"
		fire_body_special(attack, body_stage, slot, target, lanes, beat)
		credit = ""
		return
	var p: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
	p.clear()
	var amount: float = body_shot_damage() * int(ATTACK_EVERY.get(attack, 1)) * body_modes.shot_share(body_stage, slot) * star_scale(body_stage, slot) * (STAR_ECHO_SHARE if echoing else 1.0)
	var critical: bool = roll_crit()
	if critical:
		amount *= crit_multiplier()
	var cap: int = body_coverage() * star_cover(body_stage, slot)
	var effective: float = amount if bool(target.boss) else minf(amount, cap * float(target.unit_hp))
	var origin: Vector2 = body_position(body_stage, slot)
	var destination: Vector2 = target.pos
	p.merge({"target": int(target.id), "from": origin, "pos": origin, "end": destination, "age": 0.0, "duration": maxf(0.035, origin.distance_to(destination) / BODY_SPEED), "damage": amount, "effective": effective, "coverage": cap, "weapon": body_stage, "crit": critical, "beam": false, "body": slot, "body_stage": body_stage, "attack": attack})
	target.reserved = float(target.reserved) + effective
	shots.append(p)
	if body_stage == 4 and slot == 4 and awake(4, 4) and not echoing and rng.randf() < .25:
		var q: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
		q.clear()
		q.merge(p, true)
		var edge: Vector2 = destination + Vector2.from_angle(rng.randf() * TAU) * 1100.0
		q.merge({"from": edge, "pos": edge, "duration": maxf(0.035, edge.distance_to(destination) / (BODY_SPEED * 1.4)), "called": true}, true)
		shots.append(q)
	body_fired.emit(body_stage, slot, origin, destination, critical)

# A round may change target at most this many times; after that it flies on
# straight and leaves the screen instead of circling round the field.
const MAX_RETARGETS: int = 3

func magnet_field_radius() -> float:
	# The magnetar's deflecting field, or 0 when it is not up.
	if skill.is_empty() or str(skill.kind) != "magnetic_field" or str(skill.phase) != "active":
		return 0.0
	var boss: Dictionary = boss_actor()
	return 0.0 if boss.is_empty() else float(boss.radius) * MAGNET_FIELD

func make_stray(p: Dictionary, turn: float = 0.0) -> void:
	# No damage any more: keep the current heading and leave the visible field.
	var from: Vector2 = p.pos
	var heading: Vector2 = Vector2(p.end) - Vector2(p.from)
	if heading.length() < .01:
		heading = Vector2.UP
	var launch: float = shot_launch(p)
	heading = Vector2.from_angle(launch + clampf(wrapf(heading.angle() + turn - launch, -PI, PI), -Guidance.HALF_CONE, Guidance.HALF_CONE))
	var speed: float = maxf(PROJECTILE_SPEED * .6, Vector2(p.from).distance_to(p.end) / maxf(.01, float(p.duration)))
	p.stray = true
	p.target = -1
	p.from = from
	p.end = from + heading.normalized() * 1500.0
	p.age = 0.0
	p.duration = 1500.0 / speed

func retarget_shot(p: Dictionary) -> Dictionary:
	if int(p.get("turns", 0)) >= MAX_RETARGETS and not bool(p.get("relay", false)):
		return {}
	var here: Vector2 = p.pos
	var best: Dictionary = {}
	var nearest: float = INF
	for e in enemies:
		if bool(e.dead):
			continue
		var d: float = here.distance_to(e.pos)
		if d < nearest and shot_can_follow(p, e):
			nearest = d
			best = e
	if best.is_empty():
		return best
	var old: int = int(p.target)
	p.turns = int(p.get("turns", 0)) + 1
	p.target = int(best.id)
	p.from = here
	p.end = best.pos
	p.age = 0.0
	p.duration = 0.05 if bool(p.beam) else maxf(0.035, nearest / (SWARM_SPEED if p.has("swarm") else (BODY_SPEED if p.has("body") else PROJECTILE_SPEED)))
	p.effective = float(p.damage) if bool(best.boss) else minf(float(p.damage), int(p.coverage) * float(best.unit_hp))
	best.reserved = float(best.reserved) + float(p.effective)
	retargeted.emit(old, int(best.id))
	return best

func burst_at(here: Vector2, radius: float, share: float, p: Dictionary, skip: Dictionary, visuals: bool) -> float:
	var dealt: float = 0.0
	var count: int = 0
	for other in enemies:
		if count >= 12:
			break
		if other == skip or bool(other.dead) or Vector2(other.pos).distance_to(here) > radius:
			continue
		dealt += apply_damage(other, share, int(p.coverage), int(p.weapon))
		count += 1
	if visuals:
		shell_burst.emit(here, radius, int(p.get("body_stage", p.weapon)), bool(p.crit))
	return dealt

func fire_body_special(attack: String, body_stage: int, slot: int, target: Dictionary, lanes: Array[Dictionary], beat: int) -> void:
	var amount: float = body_shot_damage() * int(ATTACK_EVERY.get(attack, 1)) * body_modes.shot_share(body_stage, slot) * star_scale(body_stage, slot) * (STAR_ECHO_SHARE if echoing else 1.0)
	var critical: bool = roll_crit()
	if critical:
		amount *= crit_multiplier()
	var cap: int = body_coverage() * star_cover(body_stage, slot)
	var weapon_index: int = body_stage
	var origin: Vector2 = body_position(body_stage, slot)
	var destination: Vector2 = aim_point(target)
	body_fired.emit(body_stage, slot, origin, destination, critical)
	if BodyArsenal.handles(attack):
		BodyArsenal.fire(self, attack, body_stage, slot, target, lanes, beat, amount, critical, cap, origin)
		return
	var points := PackedVector2Array()
	var dealt: float = 0.0
	match attack:
		"swarm":
			# A rack of micro-missiles, each on its own threat.
			for j in range(SWARM_COUNT + (SWARM_COUNT / 2 if firing_star >= 2 else 0)):
				var aim: Dictionary = target if j == 0 or lanes.is_empty() else lanes[(beat * 5 + j * 3) % lanes.size()]
				var m: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
				m.clear()
				var each: float = amount * 0.3
				var eff: float = each if bool(aim.boss) else minf(each, cap * float(aim.unit_hp))
				m.merge({"target": int(aim.id), "from": origin, "pos": origin, "end": aim.pos, "age": 0.0, "duration": maxf(0.05, origin.distance_to(aim.pos) / SWARM_SPEED), "damage": each, "effective": eff, "coverage": cap, "weapon": weapon_index, "crit": critical, "beam": false, "body": slot, "body_stage": body_stage, "attack": "swarm", "swarm": j, "split": firing_star >= 3 and not echoing, "relay": awake(body_stage, slot) and body_stage == 0 and slot == 0, "proper": awake(body_stage, slot) and body_stage == 5 and slot == 2, "stream": awake(body_stage, slot) and body_stage == 6 and slot == 4, "collide": awake(body_stage, slot) and body_stage == 7 and slot == 0})
				aim.reserved = float(aim.reserved) + eff
				if not fold_shot(m):
					shots.append(m)
			return
		"beam", "rail":
			# Beam: a lance to the target that scorches anything along it.
			# Rail: an instant slug through the target to the edge of space.
			var reach: Vector2 = destination if attack == "beam" else origin + (destination - origin).normalized() * 1400.0
			var width: float = 18.0 if attack == "beam" else 12.0
			var share: float = 0.6 if attack == "beam" else 0.8
			dealt += apply_damage(target, amount, cap, weapon_index, critical)
			var count: int = 0
			for e in enemies:
				if count >= (24 if attack == "beam" else 40):
					break
				if e == target or bool(e.dead):
					continue
				if Geometry2D.get_closest_point_to_segment(e.pos, origin, reach).distance_to(e.pos) <= width + float(e.radius) * .5:
					dealt += apply_damage(e, amount * share, cap, weapon_index)
					points.append(e.pos)
					count += 1
			body_strike.emit(attack, body_stage, slot, origin, reach, points, critical)
		"chain":
			# Lightning hops from threat to threat, weakening a little each jump.
			var current: Dictionary = target
			var visited: Array = []
			points.append(origin)
			for hop in range(7):
				points.append(current.pos)
				visited.append(current)
				dealt += apply_damage(current, amount * pow(0.82, hop), cap, weapon_index, critical and hop == 0)
				var next: Dictionary = {}
				var best: float = 170.0
				for e in enemies:
					if bool(e.dead) or visited.has(e):
						continue
					var d: float = Vector2(e.pos).distance_to(current.pos)
					if d < best:
						best = d
						next = e
				if next.is_empty():
					break
				current = next
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
		"gravity":
			# A gravity well opens on the target and grinds everything nearby.
			var well_r: float = 115.0 * (1.35 if firing_star >= 2 else 1.0)
			wells.append({"kind": "gravity", "pos": destination, "age": 0.0, "dur": 1.6, "radius": well_r, "tick": 0.0, "step": 0.2, "damage": amount / 8.0, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "spot": body_stage == 3 and slot == 0 and awake(3, 0), "horizon": body_stage == 6 and slot == 5 and awake(6, 5), "supervoid": body_stage == 8 and slot == 4 and awake(8, 4), "curl": body_stage == 9 and slot == 4 and awake(9, 4)})
			if body_stage == 7 and slot == 4 and awake(7, 4):
				for e in enemies:
					gather(e, destination, .12)
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
		"quake":
			# Three seismic shocks on the same spot, each ring wider than the last.
			var quake_r: float = 90.0
			if body_stage == 6 and slot == 0 and awake(6, 0) and not echoing:
				nova_count += 1
				if nova_count % 10 == 0:
					quake_r = 270.0
			wells.append({"kind": "quake", "pos": destination, "age": 0.0, "dur": 1.2 if firing_star >= 2 else 0.9, "radius": quake_r, "flow": body_stage == 7 and slot == 5 and awake(7, 5), "tick": 0.0, "step": 0.3, "damage": amount * 0.45, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "pin": .4 if awake(body_stage, slot) and body_stage == 0 and slot == 2 else 0.0, "freeze": body_stage == 4 and slot == 1 and awake(4, 1)})
			if body_stage == 5 and slot == 4 and awake(5, 4):
				# Arcturus's Halo: friendly guns inside the shocks' reach fire faster for 4 s.
				var reach: float = 90.0 + 40.0 * (4 if firing_star >= 2 else 3)
				for hs in range(stage + 1):
					for hk in range(BODIES[hs].size()):
						if body_converted_at(hs, hk) and body_position(hs, hk).distance_to(destination) <= reach + 60.0:
							halo_until["%d:%d" % [hs, hk]] = elapsed + 4.0
			if firing_star >= 3:
				for j in range(3):
					var crack: Vector2 = Vector2.from_angle(float(beat) + j * TAU / 3.0) * 130.0
					wells.append({"kind": "burn", "pos": destination, "to": destination + crack, "age": 0.0, "dur": 2.0, "radius": 10.0, "tick": 0.0, "step": 0.25, "damage": amount * 0.06, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "fissure": true})
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
		"meteor":
			# A meteor shower called down around the target: six delayed impacts.
			var spin: float = float(beat % 7)
			var rocks: int = 9 if firing_star >= 2 else 6
			for j in range(rocks):
				var spot: Vector2 = destination + (Vector2.ZERO if j == 0 else Vector2.from_angle(spin + j * 1.3) * (40.0 + j * 14.0))
				wells.append({"kind": "meteor", "pos": spot, "age": -(0.06 + j * 0.08), "dur": 0.42, "radius": 48.0, "tick": 0.42, "step": 1.0, "damage": amount * 0.4, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "void": body_stage == 8 and slot == 5 and awake(8, 5)})
				if body_stage == 4 and slot == 2 and awake(4, 2):
					var tail: Vector2 = (spot - origin).normalized() * 110.0
					wells.append({"kind": "burn", "pos": spot, "to": spot + tail, "age": -(0.48 + j * 0.08), "dur": 2.4, "radius": 14.0, "tick": 0.0, "step": 0.3, "damage": amount * 0.07, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "tail": true})
				points.append(spot)
			if body_stage == 6 and slot == 3 and awake(6, 3):
				wells.append({"kind": "gravity", "pos": destination, "age": 0.0, "dur": 1.4, "radius": 130.0, "tick": 0.0, "step": 0.2, "damage": 0.0, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "pull": .05, "quiet": true})
			if body_stage == 2 and slot == 2 and awake(2, 2) and not echoing:
				phobos_count += 1
				if phobos_count % PHOBOS_EVERY == 0:
					wells.append({"kind": "meteor", "pos": destination, "age": -(0.5 + rocks * 0.08), "dur": 0.8, "radius": 170.0, "tick": 0.8, "step": 1.0, "damage": amount * 2.5, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "great": true, "phobos": true})
			if firing_star >= 3 and not echoing:
				wells.append({"kind": "meteor", "pos": destination, "age": -(0.1 + rocks * 0.08), "dur": 0.6, "radius": 110.0, "tick": 0.6, "step": 1.0, "damage": amount * 1.2, "coverage": cap, "weapon": weapon_index, "stage": body_stage, "slot": slot, "great": true, "void": body_stage == 8 and slot == 5 and awake(8, 5)})
				points.append(destination)
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
		"wave":
			# A wavefront rolls out in a cone toward the target.
			var aim_axis: float = (destination - origin).angle()
			var count: int = 0
			dealt += apply_damage(target, amount, cap, weapon_index, critical)
			var axes: Array = [aim_axis]
			if body_stage == 7 and slot == 1 and awake(7, 1):
				axes = [aim_axis, aim_axis + TAU / 3.0, aim_axis - TAU / 3.0]
				for extra in [1, 2]:
					body_strike.emit(attack, body_stage, slot, origin, origin + Vector2.from_angle(float(axes[extra])) * origin.distance_to(destination), PackedVector2Array(), false)
			for e in enemies:
				if count >= 40 * axes.size():
					break
				if e == target or bool(e.dead):
					continue
				var rel: Vector2 = Vector2(e.pos) - origin
				var axis: float = aim_axis
				for ax in axes:
					if absf(angle_difference(float(ax), rel.angle())) < absf(angle_difference(axis, rel.angle())):
						axis = float(ax)
				if rel.length() <= 560.0 and absf(angle_difference(axis, rel.angle())) <= (0.55 if firing_star >= 2 else 0.38):
					if body_stage == 2 and slot == 1 and awake(2, 1):
						corrode(e)
					if body_stage == 8 and slot == 1 and awake(8, 1) and bool(e.elite):
						dealt += apply_damage(e, (float(e.hp) + (int(e.members) - 1) * float(e.unit_hp)) * .1, cap, weapon_index)
					dealt += apply_damage(e, amount * 0.55, cap, weapon_index)
					points.append(e.pos)
					count += 1
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
		"prism":
			# A beam that refracts at the target into a fan of four more.
			dealt += apply_damage(target, amount, cap, weapon_index, critical)
			points.append(destination)
			var picked: Array = [target]
			for j in range(4):
				var next: Dictionary = {}
				var best: float = 260.0
				for e in enemies:
					if bool(e.dead) or picked.has(e):
						continue
					var d: float = Vector2(e.pos).distance_to(destination)
					if d < best:
						best = d
						next = e
				if next.is_empty():
					break
				picked.append(next)
				points.append(next.pos)
				dealt += apply_damage(next, amount * 0.5, cap, weapon_index)
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
		"ring":
			# A shock ring bursts out of the body itself.
			var radius: float = 300.0 if firing_star >= 2 else 240.0
			var count: int = 0
			if body_stage == 3 and slot == 1 and awake(3, 1):
				cassini(origin, radius, weapon_index)
			if body_stage == 8 and slot == 3 and awake(8, 3):
				var corners: Array = [spawn_rect.position, Vector2(spawn_rect.end.x, spawn_rect.position.y), Vector2(spawn_rect.position.x, spawn_rect.end.y), spawn_rect.end]
				for c in corners:
					blast_at(Vector2(c) + (Vector2(spawn_rect.get_center()) - Vector2(c)).normalized() * 90.0, 140.0, amount * .6, cap, weapon_index)
			if body_stage == 9 and slot == 5 and awake(9, 5):
				for w2 in wells.duplicate():
					if int(w2.get("stage", -1)) != 9 or int(w2.get("slot", -1)) != 5:
						if Vector2(w2.pos).distance_to(origin) <= radius:
							blast_at(Vector2(w2.pos), 70.0, amount * .5, cap, weapon_index)
				for a2 in arsenal.duplicate():
					if a2.has("pos") and Vector2(a2.pos).distance_to(origin) <= radius:
						blast_at(Vector2(a2.pos), 70.0, amount * .5, cap, weapon_index)
			dealt += apply_damage(target, amount, cap, weapon_index, critical)
			for e in enemies:
				if count >= 40:
					break
				if e == target or bool(e.dead) or Vector2(e.pos).distance_to(origin) > radius:
					continue
				dealt += apply_damage(e, amount * 0.5, cap, weapon_index)
				points.append(e.pos)
				count += 1
			body_strike.emit(attack, body_stage, slot, origin, destination, points, critical)
	source_damage.body += dealt

func update_wells(delta: float) -> void:
	for i in range(wells.size() - 1, -1, -1):
		var w: Dictionary = wells[i]
		w.age = float(w.age) + delta
		while float(w.tick) <= float(w.age) and float(w.tick) <= float(w.dur):
			var shock: int = int(round(float(w.tick) / float(w.step)))
			w.tick = float(w.tick) + float(w.step)
			# Quakes widen with every shock; gravity and meteors keep their radius.
			var radius: float = float(w.radius) + (40.0 * shock if str(w.kind) == "quake" else 0.0)
			var count: int = 0
			var burn: bool = str(w.kind) == "burn"
			for e in enemies:
				if count >= 30:
					break
				if bool(e.dead):
					continue
				if burn:
					if Geometry2D.get_closest_point_to_segment(e.pos, w.pos, w.to).distance_to(e.pos) > radius + float(e.radius) * .5:
						continue
				elif Vector2(e.pos).distance_to(w.pos) > radius:
					continue
				if bool(w.get("horizon", false)) and not bool(e.boss) and not bool(e.elite) and Vector2(e.pos).distance_to(w.pos) <= radius * .25:
					# Sagittarius A*'s Event Horizon: an ordinary threat at the heart is gone.
					credit = "body"
					apply_damage(e, float(e.hp) + float(e.members) * float(e.unit_hp) + 1.0, int(e.members), int(w.weapon))
					credit = ""
					count += 1
					continue
				if bool(w.get("supervoid", false)):
					e.shield = 0.0
					e.noheal = true
				if bool(w.get("curl", false)) and not bool(e.boss) and not bool(e.elite) and not bool(e.get("curled", false)):
					# The Curled Dimension: an ordinary threat is sent back to where it came in.
					e.curled = true
					e.age = 0.0
					e.pos = Vector2(e.start)
					count += 1
					continue
				if bool(w.get("void", false)):
					e.nosplit = true
				if float(w.get("pull", 0.0)) > 0.0:
					gather(e, w.pos, float(w.pull))
				if float(w.get("slow", 0.0)) > 0.0:
					BodyArsenal.hold(e, float(w.slow), .6)
				if bool(w.get("flow", false)):
					push_back(e, float(e.lifetime) * .04)
				var bite: float = float(w.damage)
				if bool(w.get("spot", false)) and Vector2(e.pos).distance_to(w.pos) <= radius * .35:
					# The Great Red Spot: at the heart, the damage doubles every second it holds (to x8).
					bite *= pow(2.0, minf(float(w.age), 3.0))
				credit = "body"
				source_damage.body += apply_damage(e, bite, int(w.coverage), int(w.weapon))
				credit = ""
				if float(w.get("pin", 0.0)) > 0.0:
					BodyArsenal.hold(e, 0.0, float(w.pin))
				if bool(w.get("freeze", false)) and not bool(e.boss):
					e.frozen_t = maxf(float(e.get("frozen_t", 0.0)), 1.0)
				count += 1
		if float(w.age) >= float(w.dur):
			wells.remove_at(i)

# ---------------- Doomsday weapons ----------------
func ultimate_kind() -> String:
	return ult_override if ult_override != "" else ULT_KINDS[mini(stage, ULT_KINDS.size() - 1)]

func ultimate_name() -> String:
	return TranslationServer.translate(ULT_NAMES[ULT_KINDS.find(ultimate_kind())])

func ultimate_ready() -> bool:
	if ult_unlimited:
		return mode in ["wave", "boss"] and not paused
	return ult_charge >= 1.0 and ult.is_empty() and mode in ["wave", "boss"] and not paused

func enemy_time_rate() -> float:
	if ult.is_empty():
		return 1.0
	var age: float = float(ult.age)
	match str(ult.kind):
		"lightspeed":
			if age >= LIGHTSPEED_IMPACT:
				return 1.0
			# Sources keep moving as FTL wakes gradually seal the low-light-speed domain.
			return lerpf(1.0, .035, smoothstep(0.0, LIGHT_DOMAIN_SEAL, age))
		"droplet":
			# From the pass until the last detonation everything hangs still.
			if age < DROPLET_PASS:
				return 1.0 - .7 * smoothstep(.2, DROPLET_PASS, age)
			if age < float(ult.get("cascade_end", DROPLET_PASS + 1.5)):
				return 0.0
			return 1.0
		"fourier":
			# Sampled: the swarm holds still while the curve is drawn through it.
			var end: float = FOURIER_TRACE + float(ult.get("trace_dur", 3.0)) + .15
			if age >= end:
				return 1.0
			return 1.0 - smoothstep(0.0, FOURIER_SAMPLE, age)
		"strings":
			# Reduced to strings, threats crawl while the extra dimensions shake.
			if age >= STRINGS_IMPACT:
				return 1.0
			return lerpf(1.0, .18, smoothstep(.6, STRINGS_REVEAL + .4, age))
	return 1.0

func densest_point() -> Vector2:
	var best: Vector2 = defense_position() + Vector2(0, -170)
	var most: int = -1
	for e in enemies:
		if bool(e.dead):
			continue
		var n: int = 0
		for o in enemies:
			if not bool(o.dead) and Vector2(o.pos).distance_to(e.pos) < 150.0:
				n += int(o.members)
		if n > most:
			most = n
			best = e.pos
	return best

func fire_ultimate(point: Vector2 = Vector2.INF) -> bool:
	if not ultimate_ready():
		return false
	var kind: String = ultimate_kind()
	if kind in ["photoid", "prime", "lightspeed", "pi", "droplet", "fourier", "mandelbrot", "strings"]:
		point = defense_position()
	elif point == Vector2.INF:
		point = densest_point()
	ult_charge = 1.0 if ult_unlimited else clampf(proto.fx("ultrefund"), 0.0, 0.95)
	ult = {"kind": kind, "age": 0.0, "point": point, "step": 0, "boss_hit": false}
	if mode == "boss" and not skill.is_empty() and str(skill.phase) == "windup" and BossMoves.can_break(str(skill.kind), SKILL_BREAKABLE):
		break_skill()  # an ultimate always breaks a windup
	match kind:
		"photoid":
			spawn_hold = 5.0 + PHOTOID_IMPACT
		"foil":
			spawn_hold = 6.2
		"prime":
			spawn_hold = 3.6
		"lightspeed":
			spawn_hold = LIGHTSPEED_IMPACT + 1.6
		"pi":
			spawn_hold = 4.0
		"droplet":
			spawn_hold = 4.2
		"fourier":
			spawn_hold = 5.4
		"mandelbrot":
			spawn_hold = 4.6
		"strings":
			spawn_hold = 5.8
		_:
			spawn_hold = 1.6
	ultimate_fired.emit(kind, point)
	checkpoint.emit()
	return true

func foil_half(age: float) -> float:
	# The square opens unhurriedly until it covers the whole visible screen,
	# however close to an edge it landed (half-width to the farthest corner).
	if ult.is_empty() or age < FOIL_OPEN:
		return 0.0
	var at: Vector2 = ult.point
	var r: Rect2 = spawn_rect.grow(120)
	var need: float = maxf(maxf(absf(r.position.x - at.x), absf(r.end.x - at.x)), maxf(absf(r.position.y - at.y), absf(r.end.y - at.y)))
	var k: float = clampf((age - FOIL_OPEN) / FOIL_GROW, 0.0, 1.0)
	return need * (1.0 - pow(1.0 - k, 2.2))

func ult_strike(e: Dictionary, weapon_index: int) -> float:
	if bool(e.dead):
		return 0.0
	var power: float = float(ult.get("power", 1.0))
	if bool(e.boss):
		return ult_boss_hit(e, power, weapon_index)
	if e.has("peak"):
		# A peak's threats (TODO 379) are not deleted by a doomsday strike: it takes a share, past the
		# per-second allowance (TODO 396: the allowance used to swallow all but ~2% of it).
		var share: float = float(e.base_hp) * ULT_PEAK_SHARE * power
		return apply_damage(e, share, 1, weapon_index, false, true)
	if power < 1.0:
		# Fired on its own: the strike takes this share of everything it touches.
		var whole: float = float(e.hp) + (int(e.members) - 1) * float(e.unit_hp)
		return apply_damage(e, whole * power, maxi(1, int(ceil(int(e.members) * power))), weapon_index, false, true)
	return apply_damage(e, float(e.hp) + (int(e.members) - 1) * float(e.unit_hp) + 1.0, int(e.members), weapon_index, false, true)

func ult_boss_hit(e: Dictionary, part: float, weapon_index: int) -> float:
	# An ultimate takes a fixed share of a colossus (bonuses do not stack on it), less with
	# every ultimate it has already taken: it helps the fight, it never ends it alone.
	var landed: float = float(e.get("ult_landed", 0.0))
	var share: float = ULT_BOSS_SHARE * pow(ULT_BOSS_FADE, floorf(landed)) * part
	e["ult_landed"] = landed + part
	fixed_boss_hit = true
	var dealt: float = apply_damage(e, boss_max_hp() * share, 1, weapon_index, false, true)
	fixed_boss_hit = false
	return dealt

func queue_ultimate_reward(point: Vector2, members: int, reward: float) -> void:
	var batch: Dictionary = ult.get("loot", {})
	if batch.is_empty() or bool(batch.released):
		batch = {"age": 0.0, "released": false, "kind": ult.get("kind", ultimate_kind()), "reward": 0.0, "drops": []}
		reward_batches.append(batch)
		if not ult.is_empty():
			ult.loot = batch
	# All kills in the same clear burst together one second after the last kill.
	batch.age = 0.0
	batch.reward = float(batch.reward) + reward
	batch.drops.append({"pos": point, "members": members})

func update_rewards(delta: float) -> void:
	for i in range(reward_batches.size() - 1, -1, -1):
		var batch: Dictionary = reward_batches[i]
		batch.age = float(batch.age) + delta
		if not bool(batch.released) and float(batch.age) >= ULT_LOOT_DELAY:
			batch.released = true
			for drop in batch.drops:
				ultimate_loot.emit(drop.pos, int(drop.members), maxf(.01, ULT_LOOT_DELAY + ULT_LOOT_FLIGHT - float(batch.age)))
		if float(batch.age) >= ULT_LOOT_DELAY + ULT_LOOT_FLIGHT:
			money += float(batch.reward)
			notice.emit("%s · + $%s" % [TranslationServer.translate(ULT_NAMES[ULT_KINDS.find(str(batch.kind))]), Catalog.number(float(batch.reward))])
			reward_batches.remove_at(i)

func ult_sweep(center: Vector2, radius: float, include_boss: bool) -> void:
	var w: int = stage
	for e in enemies.duplicate():
		if bool(e.dead) or Vector2(e.pos).distance_to(center) > radius + float(e.radius):
			continue
		if bool(e.boss) and not include_boss:
			continue
		ult_strike(e, w)

func crossed(at: float, delta: float) -> bool:
	var age: float = float(ult.age)
	return age >= at and age - delta < at

func update_ultimate(delta: float) -> void:
	if mode in ["wave", "boss"] and ult.is_empty():
		var from_kills: float = minf(ult_deaths * ULT_PER_KILL, ULT_KILL_RATE_CAP * delta)
		ult_charge = minf(1.0, ult_charge + (delta / ULT_TIME + from_kills) * proto.mult("ult"))
	ult_deaths = 0
	update_wells(delta)
	if ult.is_empty():
		return
	ult.age = float(ult.age) + delta
	var kind: String = ult.kind
	var at: Vector2 = ult.point
	var w: int = stage
	match kind:
		"nuke":
			if crossed(NUKE_IMPACT, delta):
				ult_sweep(at, NUKE_RADIUS, true)
				ultimate_impact.emit(kind, at)
		"photoid":
			if crossed(PHOTOID_IMPACT, delta):
				ult_sweep(at, 5000.0, true)
				ultimate_impact.emit(kind, at)
		"foil":
			# The foil unfolds into a plane that flattens everything it reaches.
			if crossed(FOIL_OPEN, delta):
				ultimate_impact.emit(kind, at)
			if float(ult.age) >= FOIL_OPEN:
				# Square sheet: everything inside its half-width (on both axes) is reduced.
				var radius: float = foil_half(float(ult.age))
				for e in enemies.duplicate():
					var rel: Vector2 = Vector2(e.pos) - at
					if bool(e.dead) or maxf(absf(rel.x), absf(rel.y)) > radius:
						continue
					if bool(e.boss):
						if not bool(ult.boss_hit):
							ult.boss_hit = true
							ult_strike(e, w)
						continue
					var spot: Vector2 = e.pos
					var silhouette: int = 3 if str(e.kind).contains("ship") else 4
					var heading: float = (Vector2(e.end) - Vector2(e.start)).angle() if silhouette == 3 else int(e.seed)
					var radius_before: float = float(e.radius)
					var members_before: int = int(e.members)
					ult_strike(e, w)
					flattened.emit(spot, radius_before, silhouette, heading, members_before)
		"prime":
			# Ten pulses: the n-th prime p erases p threats at once.
			var step: int = int(ult.step)
			if step < PRIMES.size() and float(ult.age) >= 0.5 + step * 0.28:
				ult.step = step + 1
				var prime: int = PRIMES[step]
				var targets: Array[Dictionary] = turret_lanes()
				var points := PackedVector2Array()
				var taken: int = 0
				for e in targets:
					if taken >= prime:
						break
					if bool(e.boss):
						ult_boss_hit(e, 1.0 / PRIMES.size(), w)
						points.append(e.pos)
						continue
					points.append(e.pos)
					ult_strike(e, w)
					taken += 1
				prime_strike.emit(prime, points)
		"lightspeed":
			if crossed(LIGHTSPEED_IMPACT, delta):
				ult_sweep(at, 5000.0, true)
				ultimate_impact.emit(kind, at)
		"pi":
			if crossed(PI_IMPACT, delta):
				ult_sweep(at, 5000.0, true)
				ultimate_impact.emit(kind, at)
		"droplet":
			update_droplet(delta, w)
		"fourier":
			update_fourier(delta, w)
		"mandelbrot":
			if float(ult.age) >= MANDEL_START:
				var reach: float = mandel_radius(float(ult.age))
				for e in enemies.duplicate():
					if bool(e.dead) or Vector2(e.pos).distance_to(at) > reach + float(e.radius) * .5:
						continue
					if bool(e.boss):
						if not bool(ult.boss_hit):
							ult.boss_hit = true
							ult_strike(e, w)
						continue
					ult_strike(e, w)
			if crossed(MANDEL_COVER, delta):
				ultimate_impact.emit(kind, at)
		"strings":
			if crossed(STRINGS_IMPACT, delta):
				var snapped := PackedVector2Array()
				for e in enemies:
					if not bool(e.dead):
						snapped.append(e.pos)
				string_snap.emit(snapped)
				ult_sweep(at, 5000.0, true)
				ultimate_impact.emit(kind, at)
	if float(ult.age) >= float(ULT_DURATION.get(kind, 3.0)):
		ult = {}

func droplet_travel(stops: int) -> float:
	return clampf(.1 + stops * .0015, .12, .22)

func update_droplet(delta: float, w: int) -> void:
	var at: Vector2 = ult.point
	if crossed(DROPLET_PASS, delta):
		# One unbroken thread: nearest-neighbour order from the core.
		var left: Array[Dictionary] = []
		for e in enemies:
			if not bool(e.dead):
				left.append(e)
		var path := PackedVector2Array([at])
		var ids: Array[int] = []
		var here: Vector2 = at
		while not left.is_empty() and ids.size() < 400:
			var best: int = 0
			var nearest: float = INF
			for i in range(left.size()):
				var d: float = here.distance_squared_to(left[i].pos)
				if d < nearest:
					nearest = d
					best = i
			var e: Dictionary = left[best]
			left.remove_at(best)
			ids.append(int(e.id))
			here = e.pos
			path.append(here)
		var travel: float = droplet_travel(ids.size())
		ult["threaded"] = ids
		ult["travel"] = travel
		ult["shatter_at"] = DROPLET_PASS + travel + DROPLET_HOLD
		ult["cascade_end"] = DROPLET_PASS + travel + DROPLET_HOLD + DROPLET_CASCADE + .05
		ult.step = 0
		droplet_pass.emit(path)
		ultimate_impact.emit("droplet", at)
	if ult.has("travel") and crossed(DROPLET_PASS + float(ult.travel), delta):
		var path_end: Dictionary = find_enemy(int(ult.threaded.back())) if not ult.threaded.is_empty() else {}
		droplet_arrive.emit(path_end.pos if not path_end.is_empty() else Vector2(ult.point))
	if not ult.has("shatter_at") or float(ult.age) < float(ult.shatter_at):
		return
	# Detonations run down the path in the order the drop passed through.
	var ids: Array = ult.threaded
	var made: int = int(ult.get("made", 0))
	var span: float = DROPLET_CASCADE / maxf(1.0, float(ids.size() - 1))
	while int(ult.step) < ids.size() and float(ult.age) >= float(ult.shatter_at) + int(ult.step) * span:
		var k: int = int(ult.step)
		ult.step = k + 1
		var e: Dictionary = find_enemy(int(ids[k]))
		if e.is_empty():
			continue
		var spot: Vector2 = e.pos
		var radius: float = float(e.radius)
		if bool(e.boss):
			ult_strike(e, w)
			droplet_shatter.emit(spot, radius, 10, true)
			for j in range(10):
				if made < DROPLET_FRAGMENT_CAP:
					spawn_fragment(spot, radius * 1.4, j * TAU / 10.0 + .3)
					made += 1
			continue
		if bool(e.get("fragment", false)):
			# Fragments break only once: hit again, they are simply gone.
			ult_strike(e, w)
			droplet_shatter.emit(spot, radius, 0, false)
			continue
		var pieces: int = clampi(2 + int(log(float(maxi(1, int(e.members)))) / log(4.0)), 2, 5)
		ult_strike(e, w)
		droplet_shatter.emit(spot, radius, pieces, false)
		var spin: float = float(int(e.seed) % 628) * .01
		for j in range(pieces):
			if made >= DROPLET_FRAGMENT_CAP:
				break
			spawn_fragment(spot, radius, spin + j * TAU / pieces)
			made += 1
	ult["made"] = made

func spawn_fragment(from: Vector2, radius: float, angle: float) -> void:
	# A small body thrown off a shattered threat: weak and worth a little, but it
	# never harms the defense if it gets through (the droplet must stay a clear win).
	serial += 1
	var e: Dictionary = enemy_pool.pop_back() if not enemy_pool.is_empty() else {}
	e.clear()
	var core: Vector2 = defense_position()
	var origin: Vector2 = (from + Vector2.from_angle(angle) * (radius + 6.0)).clamp(spawn_rect.position, spawn_rect.end)
	var end: Vector2 = core + (origin - core).normalized() * 68.0
	var unit_hp: float = 25.0 * hp_scale() / (WAVE_SCALE if stage > 0 else 1)
	e.merge({"id": serial, "pos": origin, "start": origin, "end": end, "age": 0.0, "lifetime": rng.randf_range(9.0, 12.0), "members": 1, "initial_members": 1, "unit_hp": unit_hp, "hp": unit_hp, "kind": "fragment", "fragment": true, "elite": false, "seed": rng.randi_range(1, 99999), "reserved": 0.0, "radius": 7.0, "boss": false, "dead": false, "shard_angle": angle})
	enemies.append(e)
	enemies_by_id[int(e.id)] = e

func update_fourier(delta: float, w: int) -> void:
	var at: Vector2 = ult.point
	if crossed(FOURIER_SAMPLE, delta):
		# The tour: nearest neighbour from the core through every living threat.
		var left: Array[Dictionary] = []
		for e in enemies:
			if not bool(e.dead):
				left.append(e)
		var points := PackedVector2Array([at])
		var ids: Array[int] = [-1]
		var here: Vector2 = at
		while not left.is_empty() and ids.size() <= FOURIER_TOUR_CAP:
			var best: int = 0
			var nearest: float = INF
			for i in range(left.size()):
				var d: float = here.distance_squared_to(left[i].pos)
				if d < nearest:
					nearest = d
					best = i
			var e: Dictionary = left[best]
			left.remove_at(best)
			ids.append(int(e.id))
			here = e.pos
			points.append(here)
		# Arc-length fraction at which the drawing tip reaches each stop (closed loop).
		var total: float = 0.0
		var lengths := PackedFloat32Array([0.0])
		for i in range(1, points.size()):
			total += points[i - 1].distance_to(points[i])
			lengths.append(total)
		total += points[points.size() - 1].distance_to(points[0])
		var fractions := PackedFloat32Array()
		for i in range(points.size()):
			fractions.append(lengths[i] / maxf(1.0, total))
		ult["tour"] = ids
		ult["fractions"] = fractions
		ult["trace_dur"] = clampf(1.4 + points.size() * .016, 1.6, 3.6)
		ult.step = 1
		fourier_tour.emit(points, fractions)
	if not ult.has("tour") or float(ult.age) < FOURIER_TRACE:
		return
	var progress: float = (float(ult.age) - FOURIER_TRACE) / float(ult.trace_dur)
	var ids: Array = ult.tour
	var fractions: PackedFloat32Array = ult.fractions
	while int(ult.step) < ids.size() and fractions[int(ult.step)] <= progress:
		var k: int = int(ult.step)
		ult.step = k + 1
		var e: Dictionary = find_enemy(int(ids[k]))
		if e.is_empty():
			continue
		fourier_hit.emit(e.pos, k, ids.size() - 1)
		ult_strike(e, w)
	if progress >= 1.0 and not bool(ult.get("closed", false)):
		ult.closed = true
		ultimate_impact.emit("fourier", at)

func mandel_radius(age: float) -> float:
	# Bloom from the core until the boundary has passed the farthest visible corner.
	if ult.is_empty() or age < MANDEL_START:
		return 0.0
	var at: Vector2 = ult.point
	var r: Rect2 = spawn_rect.grow(80)
	var need: float = 0.0
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		need = maxf(need, at.distance_to(corner))
	var k: float = clampf((age - MANDEL_START) / (MANDEL_COVER - MANDEL_START), 0.0, 1.0)
	return need * pow(k, 1.7)

func shell_burst_at(center: Dictionary, p: Dictionary, visuals: bool) -> float:
	# The heavy shell detonates: every other threat inside the blast takes a share.
	var share: float = float(p.damage) * BODY_SPLASH_SHARE
	var dealt: float = 0.0
	var count: int = 0
	var here: Vector2 = center.pos
	for other in enemies:
		if count >= BODY_SPLASH_LIMIT:
			break
		if other == center or bool(other.dead) or Vector2(other.pos).distance_to(here) > BODY_SPLASH:
			continue
		dealt += apply_damage(other, share, int(p.coverage), int(p.weapon))
		count += 1
	if visuals:
		shell_burst.emit(here, BODY_SPLASH, int(p.get("body_stage", p.weapon)), bool(p.crit))
	return dealt

func fire_turret(slot: int, target: Dictionary) -> void:
	var p: Dictionary = shot_pool.pop_back() if not shot_pool.is_empty() else {}
	p.clear()
	var amount: float = turret_shot_damage()
	var critical: bool = roll_crit()
	if critical:
		amount *= crit_multiplier()
	var cap: int = turret_coverage()
	var effective: float = amount if bool(target.boss) else minf(amount, cap * float(target.unit_hp))
	var origin: Vector2 = turret_position(slot)
	var destination: Vector2 = aim_point(target)
	var speed: float = PROJECTILE_SPEED
	p.merge({"target": int(target.id), "from": origin, "pos": origin, "end": destination, "age": 0.0, "duration": maxf(0.035, origin.distance_to(destination) / speed), "damage": amount, "effective": effective, "coverage": cap, "weapon": 0, "crit": critical, "beam": false, "turret": slot})
	target.reserved = float(target.reserved) + effective
	if fold_shot(p):
		return
	shots.append(p)
	turret_fired.emit(slot, origin, destination, critical)

func add_effect(point: Vector2, kind: String, amount: float = 0.0, weapon: int = 0) -> void:
	if effects.size() >= 160:
		return
	var f: Dictionary = effect_pool.pop_back() if not effect_pool.is_empty() else {}
	f.clear()
	f.merge({"pos": point, "kind": kind, "age": 0.0, "duration": 0.8 if kind != "reward" else 1.3, "amount": amount, "weapon": weapon})
	effects.append(f)

func apply_damage(e: Dictionary, amount: float, cap: int, weapon_index: int, critical: bool=false, defer_reward: bool=false, target_part: bool=false) -> float:
	if bool(e.dead):
		return 0.0
	var fixed: bool = fixed_boss_hit and bool(e.boss)
	# V3.0.1: no per-second allowance on peak threats any more — they take hits like any other.
	if not fixed:
		amount *= status_amp(e)
		if e.has("fatigue"):
			amount *= 1.0 + FATIGUE_AMP * float(e.fatigue)
		if e.has("mark_t"):
			amount *= 1.5
		if e.has("amp_t"):
			amount *= BodyArsenal.AMP
		if e.has("ind_t"):
			amount *= INDUCT_AMP
		if e.has("acid_t"):
			amount *= ACID_AMP
		if e.has("dm_t"):
			amount *= DARK_AMP
		if e.has("wall_t"):
			amount *= WALL_AMP
		amount *= spec_hit_amp(e, weapon_index, amount)
	if bool(e.boss):
		if target_part:
			amount = CityBoss.damage(self, e, amount)
		if not skill.is_empty() and str(skill.kind) == "tidal_shield" and str(skill.phase) == "active":
			amount *= .3
		if not fixed:
			amount *= proto.mult("bossdmg")
			if critical and proto.fx("bosscrit") > 0.0:
				amount *= 1.0 + proto.fx("bosscrit")  # Weak Point (6.2): crits on colossi
			if (proto.fx("execute") > 0.0 or e.has("mark_t")) and float(e.hp) < boss_max_hp() * 0.2:
				amount *= 1.0 + maxf(proto.fx("execute"), 1.0 if e.has("mark_t") else 0.0)
		amount = BossMoves.on_boss_damage(self, amount)
		var used: float = minf(float(e.hp), amount)
		e.hp = maxf(0.0, float(e.hp) - amount)
		if float(e.hp) <= 0.0 and execute_on and not execute_fire:
			# Held at a sliver until the player lands the last blow (LateGame.execute).
			e.hp = boss_max_hp() * 1e-6
			if execute_t <= 0.0:
				execute_t = LateGame.EXECUTE_WAIT
		e["flash"]=.09
		var impact: Vector2 = CityBoss.point(e) if target_part and CityBoss.available(e) else (BossMoves.part_point(self, e) if BossMoves.part_focused(self) else Vector2(e.pos))
		hit.emit(impact,weapon_index,used,critical,true,str(e.kind))
		weapon_damage[weapon_index] += used
		note_damage(damage_source(weapon_index), used, critical)
		# A fixed share (an ultimate's, a weak point's) is the whole of that blow: it never seeds
		# burns or reactions, which scale with the hit and would take the rest of the colossus.
		if float(e.hp) > 0.0 and not fixed:
			after_hit(e, used, critical, weapon_index)
		if float(e.hp) <= 0.0:
			e.dead = true
			add_effect(e.pos,"boss_burst",e.radius,weapon_index)
			if defer_reward:
				queue_ultimate_reward(e.pos, 1, float(stage_data().boss_reward) * reward_scale())
				boss_reward_queued = true
			deferred_kill = defer_reward
			destroyed.emit(e.pos,weapon_index,1,true,str(e.kind))
			deferred_kill = false
		return used
	var mat = e.get("mat")
	event_mat = str(mat) if mat != null else ("metal" if str(e.kind).contains("ship") else "rock")
	if not bastions.is_empty():
		amount *= LateGame.shield_factor(self, e)
	if critical and proto.fx("chain") > 0.0 and weapon_index >= 0 and weapon_index < STAGE_COUNT and rng.randf() < proto.fx("chain"):
		queue_strike({"kind": "arc", "from": e.pos, "id": int(e.id), "amount": amount * 0.5, "weapon": weapon_index})
	var shield: float = float(e.get("shield", 0.0))
	if shield > 0.0:
		var absorbed: float = minf(shield, amount)
		e.shield = shield - absorbed
		amount -= absorbed
		e["flash"] = .12
		weapon_damage[weapon_index] += absorbed
		if float(e.shield) <= 0.0:
			shield_broken.emit(e.pos, float(e.radius))
		if amount <= 0.0:
			hit.emit(e.pos, weapon_index, absorbed, critical, false, str(e.kind))
			return absorbed
	var budget: float = minf(amount, float(cap) * float(e.unit_hp))
	var initial_budget: float = budget
	var old_count: int = int(e.members)
	# Compare total HP before division: at later scales, floor((total - hp) /
	# unit_hp) can round down and leave one member alive after a lethal strike.
	var full_clear: bool = cap >= old_count and amount >= float(e.hp) + (old_count - 1) * float(e.unit_hp)
	e["flash"]=.12
	hit.emit(e.pos,weapon_index,minf(amount,float(old_count)*float(e.unit_hp)),critical,false,str(e.kind))
	if budget < float(e.hp):
		e.hp = float(e.hp) - budget
		weapon_damage[weapon_index] += budget
		note_damage(damage_source(weapon_index), budget, critical)
		after_hit(e, budget, critical, weapon_index)
		return budget
	budget -= float(e.hp)
	var removed: int = old_count if full_clear else mini(old_count, 1 + int(floor(budget / float(e.unit_hp))))
	removed = mini(removed, cap)
	e.members = old_count - removed
	var consumed: float = float(e.hp) + (removed - 1) * float(e.unit_hp)
	if int(e.members) > 0:
		var remainder: float = minf(maxf(0.0, budget - (removed - 1) * float(e.unit_hp)), float(e.unit_hp) - 0.00001)
		e.hp = float(e.unit_hp) - remainder
		consumed += remainder
	else:
		e.hp = 0.0
		e.dead = true
		ult_deaths += 1
	var reward: float = removed * member_reward() * mining_boost * (2.0 * (1.0 + proto.fx("elite")) if bool(e.elite) else 1.0) * (FRAGMENT_REWARD if bool(e.get("fragment", false)) else 1.0) * (CHILD_REWARD if bool(e.get("child", false)) else 1.0) * (1.0 + proto.fx("cashkill"))
	if bool(e.get("flood", false)):
		# Flood groups pay until they have matched the wave's own budget once.
		reward = minf(reward, maxf(0.0, wave_total * member_reward() - flood_paid))
		flood_paid += reward
	if defer_reward:
		queue_ultimate_reward(e.pos, removed, reward)
	else:
		money += reward
	last_reward = reward
	kills += removed
	late_kills += removed
	if removed>1 and not bool(e.dead):members_removed.emit(e.pos,weapon_index,removed,str(e.kind))
	wave_killed += removed
	wave_series[series_at()] += removed
	weapon_damage[weapon_index] += minf(initial_budget, consumed)
	note_damage(damage_source(weapon_index), minf(initial_budget, consumed), critical)
	var chained: bool = bool(e.dead) and burst_depth >= 0 and burst_depth < int(proto.fx("burstchain")) and weapon_index >= 0 and weapon_index < STAGE_COUNT
	if chained:
		# Chain Reaction (6.2): a threat a blast destroys blows up in turn, at most 3 deep.
		queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": float(e.unit_hp) * 0.6 * (1.0 + proto.fx("burstdmg")), "weapon": weapon_index, "depth": burst_depth + 1})
	elif bool(e.dead) and (proto.fx("burst") > 0.0 or hair_trigger > 0.0) and weapon_index >= 0 and weapon_index < STAGE_COUNT and (hair_trigger > 0.0 or rng.randf() < proto.fx("burst")):
		queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": float(e.unit_hp) * 0.6 * (1.0 + proto.fx("burstdmg")), "weapon": weapon_index, "depth": maxi(0, burst_depth + 1)})
	if bool(e.dead) and proto.fx("shockarc") > 0.0 and (e.has("volt_t") or e.has("shock_t")) and weapon_index >= 0 and weapon_index < STAGE_COUNT:
		# Afterdischarge (6.2): a charged threat throws one more arc as it goes.
		queue_strike({"kind": "arc", "from": e.pos, "id": int(e.id), "amount": float(e.unit_hp) * proto.fx("shockarc"), "weapon": weapon_index})
	if bool(e.dead):
		if str(e.get("arch", "")) == "splitter" and not defer_reward and not bool(e.get("child", false)) and not bool(e.get("nosplit", false)):
			# Copy what the pieces need: the dead entity is recycled before they spawn.
			pending_splits.append({"parent": child_seed(e), "pos": e.pos, "members": int(e.initial_members), "heading": (Vector2(e.end) - Vector2(e.start)).angle()})
		Civ.on_kill(self, e)
		deferred_kill = defer_reward
		destroyed.emit(e.pos,weapon_index,int(e.initial_members),false,str(e.kind))
		deferred_kill = false
		add_effect(e.pos, "burst", float(e.radius), weapon_index)
		if not defer_reward:
			add_effect(e.pos, "reward", reward, weapon_index)
		if weapon_index >= 0 and weapon_index < STAGE_COUNT and proto.any_status():
			on_status_kill(e, weapon_index)
	else:
		after_hit(e, minf(initial_budget, consumed), critical, weapon_index)
	return minf(initial_budget, consumed)

var in_step: bool = false  # inside advance(): per-step caches (reward, grid, lanes) are trusted

func advance(delta: float, visuals: bool = true) -> void:
	in_step = true
	advance_step(delta, visuals)
	in_step = false

func advance_step(delta: float, visuals: bool = true) -> void:
	if paused or mode == "title":
		return
	if not external_reward_clock:
		update_rewards(delta)
	if mode == "failed" and rewind_t >= 0.0:
		rewind_step(delta)
	if mode in ["failed", "victory"]:
		return
	elapsed += delta
	reward_cache = -1.0
	calc.clear()
	grid_ready = false
	lanes_ready = false
	# Turret and body beats: in step with elapsed, twice as fast during a core overload.
	fire_clock += delta * LateGame.fire_rate(self)
	mode_time += delta
	for i in range(effects.size() - 1, -1, -1):
		var fx: Dictionary = effects[i]
		fx.age = float(fx.age) + delta
		if float(fx.age) >= float(fx.duration) or not visuals:
			effect_pool.append(fx)
			effects.remove_at(i)
	if Campaign.advance_phase(self):
		return
	if mode not in ["wave", "boss"]:
		return
	wave_elapsed += delta
	# A new scale opens with a quiet deployment window before any threat arrives.
	if grace > 0.0:
		grace = maxf(0.0, grace - delta)
		refill = 0.0
	if spawn_hold > 0.0:
		refill = 0.0
	else:
		refill += delta
	spawn_hold = maxf(0.0, spawn_hold - delta)
	var pt0: int = Time.get_ticks_usec()
	update_ultimate(delta)
	pt0 = sim_mark("ultimate", pt0)
	resolve_strikes()
	pt0 = sim_mark("strikes", pt0)
	if mode not in ["wave", "boss"]:
		return
	update_storm(delta)
	pt0 = sim_mark("storm", pt0)
	var fire_step: float = delta * LateGame.fire_rate(self)
	LateGame.update(self, delta)
	pt0 = sim_mark("late", pt0)
	if mode == "boss":
		update_escorts(delta)
		if mode != "boss":
			return
	Civ.tick(self, delta)
	if mode == "wave" and stage > 0 and not siege:
		update_peak(delta)
	if mode == "wave" and ramp_on and stage > 0 and spawn_hold <= 0.0 and grace <= 0.0:
		ramp_step(delta)
	elif mode == "wave" and stage > 0 and spawn_left > 0 and spawn_hold <= 0.0 and grace <= 0.0:
		# Space chapters: the wave keeps its schedule however fast the defense is.
		# When the field thins, extra flood groups arrive on top of the budget, so a
		# stronger defense harvests more instead of skipping ahead. Core Siege's held
		# overload runs the schedule faster: a sure hand gets through, and meets more.
		spawn_clock -= delta * (1.0 + .4 * siege_heat if siege else (CALL_RATE if called_early else 1.0))
		topup_clock -= delta
		var burst: int = 0
		while spawn_left > 0 and burst < 6 and spawn_clock <= 0.0:
			var members: int = mini(spawn_left, group_size())
			if (serial + 1) % 9 == 0:
				members = 1
			spawn_enemy(members)
			spawn_left -= members
			burst += 1
			spawn_clock = maxf(spawn_clock, 0.0) + spawn_interval(members)
		# The flood holds its numbers: every group destroyed is replaced at once, so
		# a stronger defense spreads its fire over a full screen instead of emptying it.
		# (While a scale or a cleared field ramps back up, groups arrive staggered.)
		# Replacement is capped (FLOOD_GAP) so an overwhelming defense does not churn
		# hundreds of spawns a second; the field then thins, which reads as power.
		var ramping: bool = (wave == 1 and wave_elapsed < 8.0) or refill < 8.0
		if topup_clock <= 0.0 and living_count() < ramped_min_alive() and not called_early:
			topup_clock = TOPUP_GAP if ramping else FLOOD_GAP
			spawn_enemy(1 if (serial + 1) % elite_period() == 0 else group_size())
			enemies.back()["flood"] = true
	elif mode == "wave" and spawn_left > 0 and spawn_hold <= 0.0 and grace <= 0.0:
		# Speed clear: a field you have emptied brings the rest of the wave in faster.
		var rushing: bool = living_count() <= (0 if stage == 0 else RUSH_ALIVE)
		spawn_clock -= delta * (RUSH_RATE if rushing else 1.0)
		var burst: int = 0
		topup_clock -= delta
		while spawn_left > 0 and burst < 6 and (spawn_clock <= 0.0 or (living_count() < ramped_min_alive() and topup_clock <= 0.0)):
			if spawn_clock > 0.0 and ((wave == 1 and wave_elapsed < 8.0) or refill < 8.0):
				topup_clock = TOPUP_GAP
			var members: int = mini(spawn_left, group_size())
			if stage >= 1 and (serial + 1) % elite_period() == 0:
				members = 1
			spawn_enemy(members)
			spawn_left -= members
			burst += 1
			spawn_clock = maxf(spawn_clock, 0.0) + spawn_interval(members)
	var pt: int = sim_mark("spawn", pt0)
	var statuses: bool = proto.any_status()
	var time_rate: float = enemy_time_rate()
	for e in enemies:
		if bool(e.dead):
			continue
		e["flash"]=maxf(0,float(e.get("flash",0))-delta)
		if e.has("mark_t"):
			e.mark_t = float(e.mark_t) - delta
			if float(e.mark_t) <= 0.0:
				e.erase("mark_t")
		if e.has("fatigue_t"):
			e.fatigue_t = float(e.fatigue_t) - delta
			if float(e.fatigue_t) <= 0.0:
				e.erase("fatigue_t")
				e.erase("fatigue")
		if statuses and (e.has("burn_t") or e.has("frozen_t") or e.has("chill_t") or e.has("shock_t") or e.has("thaw_t") or e.has("volt_t") or e.has("brittle_t") or e.has("react_cd") or e.has("crack_cd")):
			tick_status(e, delta)
			if bool(e.dead):
				continue
		var pace: float = enemy_rate(e, time_rate)
		if e.has("ar_t"):
			# Named body weapons slow a threat for a moment (never below PACE_FLOOR).
			e.ar_t = float(e.ar_t) - delta
			if float(e.ar_t) <= 0.0:
				e.erase("ar_t")
				e.erase("ar_rate")
		if e.has("ind_t"):
			e.ind_t = float(e.ind_t) - delta
			if float(e.ind_t) <= 0.0:
				e.erase("ind_t")
		if e.has("acid_t"):
			e.acid_t = float(e.acid_t) - delta
			if float(e.acid_t) <= 0.0:
				e.erase("acid_t")
		if e.has("dm_t"):
			e.dm_t = float(e.dm_t) - delta
			if float(e.dm_t) <= 0.0:
				e.erase("dm_t")
		if e.has("wall_t"):
			e.wall_t = float(e.wall_t) - delta
			if float(e.wall_t) <= 0.0:
				e.erase("wall_t")
		if e.has("amp_t"):
			e.amp_t = float(e.amp_t) - delta
			if float(e.amp_t) <= 0.0:
				e.erase("amp_t")
		if (e.has("special") and LateGame.holding(e)) or (bool(e.boss) and (boss_stun > 0.0 or boss_open > 0.0)):
			pace = 0.0
		e.age = maxf(0.0, float(e.age) + delta * pace)
		var ratio: float = clampf(float(e.age) / float(e.lifetime), 0.0, 1.0)
		e.pos = enemy_point(e, ratio)
		if e.has("tug"):
			# Core Siege's well drags a threat off its line for a while.
			e.pos = Vector2(e.pos) + Vector2(e.tug)
		if str(e.get("arch", "")) == "mother" and int(e.get("launched", 0)) < MOTHER_LAUNCHES and ratio < .85:
			e.launch_t = float(e.launch_t) - delta * enemy_time_rate()
			if float(e.launch_t) <= 0.0:
				e.launch_t = MOTHER_GAP
				e.launched = int(e.launched) + 1
				pending_minions.append(e)
	if not pending_splits.is_empty() or not pending_minions.is_empty():
		process_offspring()
	grid_ready = false
	lanes_ready = false
	pt = sim_mark("move", pt)
	# Ready heavy weapons reserve group damage first; fast legacy launchers fill gaps.
	for i in range(LAST_STAGE, -1, -1):
		cooldowns[i] -= fire_step
		if not owned[i] or cooldowns[i] > 0.0 or jammed.has(i):
			continue
		if automation or manual_held or manual_queued:
			var target: Dictionary = target_for_weapon() if automation else find_enemy(priority_id)
			if not target.is_empty() and pending_hp(target)<=0:
				target={}
			if not target.is_empty():
				# Overdrive: past the volley cap, extra fire rate leaves as visible heavy rounds.
				var extra: int = overdrive_rounds(i)
				var share: float = overdrive_share(extra)
				volley_keep = 1.0 - share
				fire_weapon(i, target)
				volley_keep = 1.0
				if extra > 0:
					fire_overdrive(i, target, extra, share)
				cooldowns[i] = shot_interval(i)
				manual_queued = false
	pt = sim_mark("weapons", pt)
	body_modes.advance(self)
	# Stateless staggered beat: turret k fires when its phase crosses a period
	# boundary, so saves need no turret cooldowns and replay deterministically.
	# Turrets are automatic and always busy: turret k takes the k-th soonest
	# living threat (ignoring damage the main guns have already reserved), so
	# the whole array sweeps every group at once instead of idling.
	var turret_total: int = turret_count()
	if turret_total > 0:
		var lanes: Array[Dictionary] = []
		var lanes_built: bool = false
		# The Central tower's City Alarm speeds the city's turrets as well as its bodies.
		var turret_period: float = TURRET_PERIOD / (1.25 if stage == 0 and city_alarm_t > 0.0 else 1.0)
		for k in range(turret_total):
			var phase: float = turret_period * k / turret_total
			if floor((fire_clock + phase) / turret_period) > floor((fire_clock - fire_step + phase) / turret_period):
				var target: Dictionary = {}
				if not lanes_built:
					lanes = turret_lanes()
					lanes_built = true
				var explicit: Dictionary = find_enemy(priority_id)
				if not explicit.is_empty() and not (stage == 0 and bool(explicit.boss)):
					target = explicit
				elif not lanes.is_empty():
					target = lanes[k % lanes.size()]
				if not target.is_empty():
					fire_turret(k, target)
	# Converted bodies keep a staggered beat of their own, fanned like turrets.
	pt = sim_mark("turrets", pt)
	var body_total: int = total_bodies()
	if body_total > 0:
		var body_lanes: Array[Dictionary] = []
		var body_lanes_built: bool = false
		var beat: int = 0
		var period: float = body_period()
		# The salvo chip: now and then every body fires at once, on top of its own beat.
		var salvo: bool = false
		if proto.fx("body_salvo") > 0.0:
			salvo_clock += fire_step
			if salvo_clock >= SALVO_EVERY:
				salvo_clock -= SALVO_EVERY
				salvo = true
		for s in range(body_reach() + 1):
			for k in range(BODIES[s].size()):
				if not body_converted_at(s, k):
					continue
				var own: float = period / star_rate(s, k) / (1.25 if s == 0 and city_alarm_t > 0.0 else 1.0) / halo_rate(s, k)
				var phase: float = own * beat / body_total
				beat += 1
				var tick_now: float = floor((fire_clock + phase) / own)
				var every: int = int(ATTACK_EVERY.get(body_attack(s, k), 1))
				if salvo or (tick_now > floor((fire_clock - fire_step + phase) / own) and int(tick_now) % every == 0):
					if not body_lanes_built:
						body_lanes = turret_lanes()
						body_lanes_built = true
					var focus: Dictionary = find_enemy(priority_id)
					if not focus.is_empty() and not (stage == 0 and bool(focus.boss)):
						fire_body(s, k, focus, body_lanes, beat)
					elif not body_lanes.is_empty():
						fire_body(s, k, body_lanes[(beat * 3) % body_lanes.size()], body_lanes, beat)
	run_echoes(fire_step)
	if awake(2, 4) and stage >= 2:
		corona_t += fire_step
		if corona_t >= CORONA_EVERY:
			corona_t = 0.0
			coronal_flare()
	city_alarm_t = maxf(0.0, city_alarm_t - fire_step)
	pt = sim_mark("bodies", pt)
	update_sweeps(delta)
	pt = sim_mark("sp_sweeps", pt)
	update_slugs(delta)
	update_sling(delta)
	update_lenses(delta)
	pt = sim_mark("sp_slug_sling_lens", pt)
	if not arsenal.is_empty():
		var arsenal_started: int = Time.get_ticks_usec()
		BodyArsenal.update(self, delta)
		arsenal_usec += Time.get_ticks_usec() - arsenal_started
	pt = sim_mark("sp_arsenal", pt)
	update_echoes(delta)
	update_skills(delta)
	pt = sim_mark("specials", pt)
	# Each round's fields are read once into locals: this loop runs for every round in flight,
	# every step. The launch cone check is Guidance.within inlined.
	var stray_bounds: Rect2 = spawn_rect.grow(200)
	var cone: float = Guidance.HALF_CONE + 0.000001
	for i in range(shots.size() - 1, -1, -1):
		var p: Dictionary = shots[i]
		var stray: bool = bool(p.get("stray", false))
		var beam: bool = bool(p.beam)
		var from: Vector2 = p.from
		var age: float = float(p.age) + delta
		p.age = age
		if stray:
			var t_stray: float = clampf(age / float(p.duration), 0.0, 1.0)
			p.pos = from.lerp(p.end, t_stray)
			if t_stray >= 1.0 or not stray_bounds.has_point(p.pos):
				shot_pool.append(p)
				shots.remove_at(i)
			continue
		var launch: float = 0.0
		if not beam:
			var cached = p.get("launch_angle")
			if cached == null:
				launch = (Vector2(p.end) - from).angle()
				p.launch_angle = launch
			else:
				launch = cached
		var target: Dictionary = find_enemy(int(p.target))
		if target.is_empty():
			# A queued pulse waits at the muzzle until its turn to leave.
			if age < 0.0:
				continue
			# Target died in flight: the round swerves onto the nearest living
			# threat and still deals its damage there (at most MAX_RETARGETS times).
			target = retarget_shot(p)
			if target.is_empty():
				make_stray(p)
				continue
			# The swerve relaunches the round from where it is: origin and clock start over.
			from = p.from
			age = float(p.age)
		var curved: bool = p.has("ctrl")
		if not target.is_empty():
			var tpos: Vector2 = target.pos
			if not beam and not curved:
				var dir: Vector2 = tpos - from
				if not (dir.length_squared() > 0.000001 and absf(wrapf(dir.angle() - launch, -PI, PI)) <= cone):
					target.reserved = maxf(0.0, float(target.reserved) - float(p.effective))
					make_stray(p)
					continue
			var boss_target: bool = bool(target.boss)
			if p.has("city_rift") and bool(p.city_rift) and CityBoss.available(target) and float(target.rift_hp) > 0.0:
				p.end = CityBoss.point(target)
			elif boss_target and BossMoves.part_focused(self):
				p.end = BossMoves.part_point(self, target)
			else:
				p.end = tpos
			# Magnetar field: a round entering it is likely bent away from the boss.
			var field: float = magnet_field_radius() if boss_target else 0.0
			if field > 0.0 and not p.has("field_checked") and Vector2(p.pos).distance_to(tpos) <= field:
				p["field_checked"] = true
				if rng.randf() < MAGNET_DEFLECT:
					target.reserved = maxf(0.0, float(target.reserved) - float(p.effective))
					var side: float = 1.0 if rng.randf() < .5 else -1.0
					var turn: float = side * rng.randf_range(.9, 1.5)
					shot_deflected.emit(p.pos, (Vector2(p.end) - from).normalized(), turn)
					make_stray(p, turn)
					continue
		var t: float = clampf(age / float(p.duration), 0.0, 1.0)
		if curved:
			# Curved flight (the slingshot): leaves along its orbit, bends onto the target.
			p.pos = curve_point(from, p.ctrl, p.end, t)
		else:
			p.pos = from.lerp(p.end, t)
		if t >= 1.0 or target.is_empty():
			if not target.is_empty():
				target.reserved = maxf(0.0, float(target.reserved) - float(p.effective))
				# Who landed this hit, for listeners of `hit` (turret rounds carry weapon 0).
				landing_source = "turret" if p.has("turret") else ("body" if p.has("body") else "main")
				credit = "turret" if p.has("turret") else ("body" if p.has("body") else "")
				mining_boost = 1.2 if p.has("body") and int(p.get("body_stage", -1)) == 2 and int(p.body) == 3 and awake(2, 3) else 1.0
				if bool(p.get("collide", false)) and float(target.get("shield", 0.0)) > 0.0:
					p.damage = float(p.damage) * 2.0
				if bool(p.get("stream", false)):
					wells.append({"kind": "burn", "pos": Vector2(target.pos), "to": Vector2(target.pos) + Vector2(1, 0), "age": 0.0, "dur": 2.5, "radius": 34.0, "tick": 0.0, "step": 0.3, "damage": 0.0, "coverage": 1, "weapon": 6, "stage": 6, "slot": 4, "slow": .8})
				if bool(p.get("proper", false)):
					# Proper Motion: 60% more at 900 px of flight or beyond.
					p.damage = float(p.damage) * (1.0 + minf(.6, Vector2(p.from).distance_to(target.pos) / 900.0 * .6))
				hit_units = float(p.get("units", 1.0))
				var spent: float = apply_damage(target, float(p.damage), int(p.coverage), int(p.weapon),bool(p.crit),false,bool(p.get("city_rift",false)))
				hit_units = 1.0
				landing_source = "main"
				source_damage["turret" if p.has("turret") else ("body" if p.has("body") else "main")] += spent
				if bool(p.get("split", false)):
					split_missile(p, target)
				if p.has("mode"):
					source_damage.main += land_special(p, target, visuals)
				if p.has("body"):
					var attack_kind: String = str(p.get("attack", "shell"))
					if attack_kind == "shell":
						source_damage.body += shell_burst_at(target, p, visuals)
					elif attack_kind == "cluster":
						# The shell splits into four bomblets that land in a cross.
						var spin: float = float(int(p.target) % 7)
						for j in range(4):
							var at: Vector2 = Vector2(target.pos) + Vector2.from_angle(spin + j * TAU / 4) * 48.0
							source_damage.body += burst_at(at, 62.0, float(p.damage) * 0.45, p, target, visuals)
							if int(p.get("body_stage", -1)) == 6 and int(p.body) == 2 and awake(6, 2):
								var next_at: Vector2 = Vector2(target.pos) + Vector2.from_angle(spin + (j + 1) * TAU / 4) * 48.0
								wells.append({"kind": "burn", "pos": at, "to": next_at, "age": 0.0, "dur": 1.6, "radius": 8.0, "tick": 0.0, "step": 0.3, "damage": float(p.damage) * 0.06, "coverage": int(p.coverage), "weapon": 6, "stage": 6, "slot": 2, "line": true})
							# Mercury's Perihelion Heat: every bomblet leaves a hot patch behind.
							if int(p.get("body_stage", -1)) == 2 and int(p.body) == 0 and awake(2, 0):
								wells.append({"kind": "burn", "pos": at, "to": at + Vector2(1, 0), "age": 0.0, "dur": 2.5, "radius": 40.0, "tick": 0.0, "step": 0.3, "damage": float(p.damage) * 0.08, "coverage": int(p.coverage), "weapon": 2, "stage": 2, "slot": 0, "heat": true})
				credit = ""
				mining_boost = 1.0
				if stage >= 3 and int(levels.pierce) > 0 and float(p.damage) > spent:
					var spare: float = float(p.damage) - spent
					var radius: float = 55.0 + int(levels.area) * 2.0
					var traced: int=0
					for j in near_indices(target.pos, radius):
						var other: Dictionary = enemies[j]
						if other != target and not bool(other.dead) and Vector2(other.pos).distance_to(target.pos) < radius:
							spare -= apply_damage(other, spare, int(p.coverage), int(p.weapon))
							if visuals and traced<3:
								pierced.emit(target.pos,other.pos,int(p.weapon))
								traced+=1
							if spare <= 0.0:
								break
				if visuals:
					add_effect(p.end, "impact", 10.0 if not bool(p.crit) else 20.0, int(p.weapon))
			shot_pool.append(p)
			shots.remove_at(i)
	if mode == "boss":
		var chilled: Dictionary = boss_actor()
		if not chilled.is_empty() and float(chilled.get("chill", 0.0)) > 0.0:
			# Ice on a colossal threat slows its approach: up to 40% of the countdown is given back.
			boss_penalty -= delta * minf(0.4, float(chilled.chill) * BOSS_CHILL_SLOW)
		boss_remaining = maxf(0.0, float(stage_data().boss_window) - wave_elapsed - boss_penalty)
		var defeated: bool = false
		for e in enemies:
			if bool(e.boss) and bool(e.dead):
				defeated = true
		if defeated:
			finish_boss()
			return
		if boss_remaining <= 0.0:
			fail_stage()
			return
	else:
		for e in enemies:
			if not bool(e.dead) and float(e.age) >= float(e.lifetime):
				if bool(e.get("fragment", false)):
					# Droplet debris is spent matter: it burns up on the shield, harmless.
					e.dead = true
					if visuals:
						add_effect(e.pos, "impact", 8.0)
					continue
				health = maxf(siege_floor() if siege else 0.0, health - breach_damage(e))
				note_leak(e)
				e.dead = true
				if visuals:
					add_effect(e.pos, "breach", 25.0)
				if health <= 0.0:
					fail_stage()
					return
	pt = sim_mark("shots", pt)
	if not golden_marks.is_empty():
		golden_bursts()
	for i in range(enemies.size() - 1, -1, -1):
		if bool(enemies[i].dead):
			enemies_by_id.erase(int(enemies[i].id))
			enemy_pool.append(enemies[i])
			enemies.remove_at(i)
	grid_ready = false
	lanes_ready = false
	if siege and mode == "wave" and spawn_left == 0 and wave < 10 and not siege_hold:
		# Core Siege keeps its flood: its own pick of three is the breath between waves.
		pay_speed_clear()
		Campaign.next_wave(self)
	elif mode == "wave" and spawn_left == 0 and enemies.is_empty() and not siege_hold and (peak_kind() == "" or peak_state >= 2):
		# A wave is done when its last threat falls: then a quiet spell (BREAK_TIME) to
		# upgrade and breathe before the next one (TODO 353).
		if wave < 10 and not siege:
			pay_speed_clear()
		Civ.earn(self, Civ.R_CITY_WAVE if stage == 0 else Civ.R_WAVE)
		note_clear(wave_elapsed)
		if not siege and challenge < 0:
			var first: bool = wave > int(zone_max.get(str(stage), 0))
			zone_max[str(stage)] = maxi(int(zone_max.get(str(stage), 0)), wave)
			if first and not push_on():
				zone_opened.emit(stage, wave + 1)
		wave_closed.emit(close_wave_report())
		mode = "intermission"
		body_modes.pending.clear()
		mode_time = 0.0
		# The field is empty and the sim stops ticking rounds until the boss: anything
		# still in flight would hang mid-air, so retire it now.
		for p in shots:
			shot_pool.append(p)
		shots.clear()
		wells.clear()
		arsenal.clear()
		sweeps.clear()
		if not siege:
			# Core Siege keeps its wounds: only its repair card mends the core.
			health = 100.0
		manual_held = false
		notice.emit(TranslationServer.translate("第 %d 波已完成 · 防线恢复完毕") % wave)
		checkpoint.emit()

func finish_boss() -> void:
	if not siege and challenge < 0 and stage < home():
		# An earlier chapter's colossus again (the core jumped back): its bounty, then the zone
		# runs on — no node, no research, no jump forward.
		money += float(stage_data().boss_reward) * reward_scale()
		clear_battle()
		health = 100.0
		mode = "intermission"
		mode_time = 0.0
		notice.emit(TranslationServer.translate("巨型威胁已击毁 · 赏金已到账"))
		checkpoint.emit()
		return
	if not siege and challenge < 0:
		zone_max[str(stage)] = 11
	Campaign.finish_boss(self)

func home() -> int:
	# The furthest chapter reached (stage can be an earlier one the core jumped back to).
	return maxi(frontier, stage)

func zone_open(s: int, w: int) -> bool:
	# A wave is open once the one before it was held; the colossus (w = 11) once wave 10 was.
	# Chapters before the furthest reached are open whole (they were cleared to get there).
	if s > home() or s < 0 or siege or challenge >= 0:
		return false
	if s < home():
		return w <= 11
	return w <= int(zone_max.get(str(s), 0)) + 1

func travel_zone(s: int, w: int) -> bool:
	# Anywhere open: within the chapter, or across scales to another chapter (TODO 419, step 4).
	if s == stage:
		return travel_wave(w)
	if not zone_open(s, w) or not mode in ["wave", "intermission", "failed"]:
		return false
	frontier = home()
	clear_battle()
	stage = s
	reward_cache = -1.0
	calc.clear()
	stage_changed.emit()
	return travel_wave(w)

func travel_wave(w: int) -> bool:
	# Within the chapter: go to wave w (11 = the colossus). The field clears and it begins.
	if not zone_open(stage, w) or not mode in ["wave", "intermission", "failed"]:
		return false
	if "%d_%d" % [stage, mini(w, 10)] != mastery_zone:
		drop_mastery()  # another zone: the streak starts again
	quick_break = false
	paused = false
	if w >= 11:
		wave = 10
		start_boss()
	else:
		wave = w
		start_wave()
	return true

func fail_stage() -> void:
	if siege:
		# Core Siege ends its own way: a revive, then its own result.
		health = 0.0
		siege_fallen = true
		paused = true
		return
	# Last Light card: once per chapter the breach is stopped and the defense recovers.
	if proto.fx("phoenix") > 0.0 and not proto.phoenix_used and mode in ["wave", "boss"]:
		proto.phoenix_used = true
		health = 50.0
		add_effect(defense_position(), "boss_burst", 120.0, stage)
		notice.emit(TranslationServer.translate("最后的光 · 防线耐久恢复至 50%"))
		checkpoint.emit()
		return
	Campaign.fail_stage(self)

# --- Last Light Protocol ---

# --- build mechanics: burn, frost, shock and cull (Last Light Protocol archetypes) ---
# Statuses live on the enemy dictionary and are cleared with it when the pool recycles it.
# Ticks and follow-up strikes set status_tick so they never re-apply statuses themselves.
const BURN_TIME := 3.0
const BURN_SHARE_PER_STACK := 0.45  # each stack burns this share of the igniting hit over BURN_TIME
const BURN_STACKS := 3
const BURN_TICK := 0.3
const CHILL_SLOW := 0.12  # per stack
const CHILL_HOLD := 2.5
const FREEZE_STACKS := 5
const FREEZE_TIME := 1.5
const PACE_FLOOR := 0.35  # slowest a threat can be made to move by any stack of control
const THAW_GUARD := 1.5  # after a freeze ends, chill cannot build for this long
const SHOCK_TIME := 3.0
const ZAP_SHARE := 0.6
const STORM_GAP := 1.5
const STORM_SHARE := 0.4
var status_tick: bool = false
var culling: bool = false
var storm_clock: float = STORM_GAP

const VOLT_TIME := 3.0
const REACT_GAP := 1.0  # a threat reacts at most once per this many seconds
var reactions: Dictionary = {}  # reaction id -> times seen this session (for the run summary)
var reaction_last: String = ""

func reaction_seen(e: Dictionary, id: String) -> void:
	reaction_last = id
	reactions[id] = int(reactions.get(id, 0)) + 1
	status_fx.emit("react_" + id, Vector2(e.pos), Vector2(e.pos))

func ignite_from(e: Dictionary, total: float, weapon_index: int) -> void:
	e.burn_s = maxi(1, int(e.get("burn_s", 0)))
	e.burn_dps = maxf(float(e.get("burn_dps", 0.0)), total / BURN_TIME)
	e.burn_t = BURN_TIME * (1.0 + proto.fx("burntime"))
	e.burn_w = weapon_index
	if not e.has("burn_tick"):
		e.burn_tick = BURN_TICK

func react(e: Dictionary, a: String, b: String, dealt: float, weapon_index: int) -> bool:
	# Two elements meet on one threat: both are spent and the reaction lands.
	var pair: Array = [a, b]
	var boost: float = 1.0 + proto.fx("react")
	e.react_cd = REACT_GAP
	if "burn" in pair and "frost" in pair:
		var stored: float = float(e.get("burn_dps", 0.0)) * maxf(0.0, float(e.get("burn_t", 0.0)))
		var burst: float = (stored * 3.0 + dealt * 1.5) * boost * (1.0 + proto.fx("vapor"))
		clear_elements(e)
		reaction_seen(e, "vaporize")
		status_tick = true
		damage_tag = "reaction"
		apply_damage(e, burst, 1 << 20, weapon_index)
		damage_tag = ""
		status_tick = false
		return true
	if "burn" in pair and "shock" in pair:
		var blast: float = dealt * 1.2 * boost * (1.0 + proto.fx("overload"))
		var push: float = 1.5 * (1.0 + proto.fx("overload") * 0.5)
		clear_elements(e)
		reaction_seen(e, "overload")
		status_tick = true
		for j in near_indices(e.pos, 120.0):
			var other: Dictionary = enemies[j]
			if bool(other.dead) or Vector2(other.pos).distance_squared_to(e.pos) > 120.0 * 120.0:
				continue
			if not bool(other.boss) and not push_back(other, push):
				BodyArsenal.hold(other, .5, 1.0)
			damage_tag = "reaction"
			apply_damage(other, blast, 1 << 20, weapon_index)
			damage_tag = ""
		status_tick = false
		return true
	if "frost" in pair and "shock" in pair:
		var reach: float = 140.0 * (1.0 + proto.fx("supercon"))
		clear_elements(e)
		reaction_seen(e, "superconduct")
		for j in near_indices(e.pos, reach):
			var other: Dictionary = enemies[j]
			if not bool(other.dead) and Vector2(other.pos).distance_squared_to(e.pos) <= reach * reach:
				other.brittle_t = 4.0
		return true
	return false

func clear_elements(e: Dictionary) -> void:
	for key in ["burn_t", "burn_s", "burn_dps", "burn_tick", "burn_w", "chill", "chill_t", "frozen_t", "volt_t"]:
		e.erase(key)

func status_amp(e: Dictionary) -> float:
	# Damage taken while burning, frozen or shocked.
	if not proto.any_status():
		return 1.0
	var fx: Dictionary = proto.table()
	var k: float = 1.0
	if e.has("burn_t"):
		k *= 1.0 + float(fx.get("vsburn", 0.0))
	if float(e.get("frozen_t", 0.0)) > 0.0:
		k *= 1.0 + float(fx.get("vsfrozen", 0.0))
	if float(e.get("shock_t", 0.0)) > 0.0:
		k *= 1.0 + float(fx.get("shocked", 0.0))
	if float(e.get("brittle_t", 0.0)) > 0.0:
		k *= 1.4 + float(fx.get("supercon", 0.0))
	return k

func push_back(e: Dictionary, seconds: float) -> bool:
	# A threat can be knocked back along its path once; after that, control only slows it.
	if bool(e.boss) or bool(e.get("pushed", false)):
		return false
	e.pushed = true
	e.age = maxf(0.0, float(e.age) - seconds)
	return true

func enemy_rate(e: Dictionary, time_rate: float = -1.0) -> float:
	# Control only slows: frozen, held, chilled, lensed and frost-fielded threats all
	# keep advancing at PACE_FLOOR or faster. Ultimates' time stops are separate.
	var pace: float = 1.0
	if quake_t > 0.0 and not bool(e.boss):
		return 0.0  # pinned by the hammer's shock (machines.gd): the one thing that stops a threat dead
	if e.has("peak"):
		return enemy_time_rate() if time_rate < 0.0 else time_rate  # a peak's threats cannot be slowed
	if not bool(e.boss):
		if float(e.get("frozen_t", 0.0)) > 0.0:
			pace = 0.0
		else:
			var chill: float = float(e.get("chill", 0.0))
			if chill > 0.0:
				pace *= 1.0 - minf(0.7, chill * (CHILL_SLOW + proto.fx("chillpow")))
		if e.has("ar_t"):
			pace *= float(e.ar_rate)
		if e.has("bola_lock"):
			pace *= .8
	if not lenses.is_empty():
		pace *= lens_slow(e)
	if not frost_fields.is_empty():
		pace *= frost_field_slow(e)
	return (enemy_time_rate() if time_rate < 0.0 else time_rate) * maxf(PACE_FLOOR, pace)

func elements_on(e: Dictionary) -> Array[String]:
	var on: Array[String] = []
	if e.has("burn_t"):
		on.append("burn")
	if float(e.get("chill", 0.0)) > 0.0 or float(e.get("frozen_t", 0.0)) > 0.0:
		on.append("frost")
	if float(e.get("volt_t", 0.0)) > 0.0:
		on.append("shock")
	return on

func apply_status(e: Dictionary, dealt: float, critical: bool, weapon_index: int) -> void:
	if dealt <= 0.0 or bool(e.dead):
		return
	# Plain flags, not arrays: this runs on every hit of a build. Effect totals read straight
	# from the table (one lookup each, no call per key).
	var fx: Dictionary = proto.table()
	var in_fire: bool = float(fx.get("burn", 0.0)) > 0.0
	var in_ice: bool = float(fx.get("chill", 0.0)) > 0.0
	if (in_fire or in_ice) and float(e.get("react_cd", 0.0)) <= 0.0:
		var has_fire: bool = e.has("burn_t")
		var has_ice: bool = float(e.get("chill", 0.0)) > 0.0 or float(e.get("frozen_t", 0.0)) > 0.0
		var has_volt: bool = float(e.get("volt_t", 0.0)) > 0.0
		if in_fire and (has_ice or has_volt) and react(e, "frost" if has_ice else "shock", "burn", dealt, weapon_index):
			return
		if in_ice and (has_fire or has_volt) and react(e, "burn" if has_fire else "shock", "frost", dealt, weapon_index):
			return
	if float(fx.get("burn", 0.0)) > 0.0:
		var cap: int = BURN_STACKS + int(float(fx.get("burnstack", 0.0))) + (3 if bool(e.boss) else 0)
		var old: int = int(e.get("burn_s", 0))
		var stacks: int = cap if float(fx.get("burnfull", 0.0)) > 0.0 else mini(cap, old + 1)
		var per_stack: float = dealt * BURN_SHARE_PER_STACK * (1.0 + float(fx.get("burnpow", 0.0))) / BURN_TIME
		if old > 0:
			per_stack = maxf(per_stack, float(e.burn_dps) / old)
		e.burn_s = stacks
		e.burn_dps = per_stack * stacks
		e.burn_t = BURN_TIME * (1.0 + float(fx.get("burntime", 0.0)))
		e.burn_w = weapon_index
		if not e.has("burn_tick"):
			e.burn_tick = BURN_TICK
	if float(fx.get("chill", 0.0)) > 0.0 and float(e.get("frozen_t", 0.0)) <= 0.0 and float(e.get("thaw_t", 0.0)) <= 0.0:
		var flash_freeze: float = float(fx.get("flashfreeze", 0.0))
		if flash_freeze > 0.0 and not bool(e.elite) and not bool(e.boss):
			freeze(e, flash_freeze)
		else:
			e.chill = minf(float(FREEZE_STACKS), float(e.get("chill", 0.0)) + 1.0)
			e.chill_t = CHILL_HOLD
			if not bool(e.boss) and float(e.chill) >= maxf(2.0, FREEZE_STACKS + float(fx.get("freezeat", 0.0)) - target_hops()):
				freeze(e, FREEZE_TIME + float(fx.get("freezetime", 0.0)))
			elif bool(e.boss) and float(e.chill) >= FREEZE_STACKS and float(fx.get("shatter", 0.0)) > 0.0 and float(e.get("crack_cd", 0.0)) <= 0.0:
				# Ice Spikes on a colossal threat: a full set of marks cracks off in one heavy hit.
				e.crack_cd = 2.0
				e.chill = 0.0
				status_fx.emit("shatter", Vector2(e.pos), Vector2(e.pos))
				status_tick = true
				apply_damage(e, dealt * 4.0 * (1.0 + float(fx.get("vsfrozen", 0.0))), 1 << 20, weapon_index)
				status_tick = false
	if float(fx.get("zap", 0.0)) > 0.0 and rng.randf() < float(fx.get("zap", 0.0)) + crit_arc_bonus():
		queue_arc(e, dealt * ZAP_SHARE, weapon_index, 2 + int(float(fx.get("hops", 0.0))) + target_hops())

func freeze(e: Dictionary, seconds: float) -> void:
	e.frozen_t = seconds
	e.chill = 0.0
	status_fx.emit("freeze", Vector2(e.pos), Vector2(e.pos))

func queue_arc(e: Dictionary, amount: float, weapon_index: int, hops: int) -> void:
	queue_strike({"kind": "arc", "from": e.pos, "id": int(e.id), "amount": amount * (1.0 + proto.fx("arcdmg")), "weapon": weapon_index, "hops": hops})

const STATUS_TIMERS: Array[String] = ["shock_t", "volt_t", "brittle_t", "react_cd", "crack_cd"]
const STRIKE_TAGS := {"arc": "shock", "spread": "burn", "shatter": "frost", "pierce": "pierce"}
const ARCSTORM_GAP := 3.0
const STRIKE_QUEUE := 40
func queue_strike(strike: Dictionary) -> void:
	# 6.4.4 (V3.0.1): a full queue never drops damage. Past STRIKE_QUEUE the blow folds into the
	# newest queued strike of its kind (or the newest at all): fewer effects, the same damage.
	if pending_strikes.size() < STRIKE_QUEUE:
		pending_strikes.append(strike)
		return
	for i in range(pending_strikes.size() - 1, -1, -1):
		if str(pending_strikes[i].kind) == str(strike.kind):
			pending_strikes[i].amount = float(pending_strikes[i].amount) + float(strike.amount)
			return
	pending_strikes[-1].amount = float(pending_strikes[-1].amount) + float(strike.amount)
var burst_depth: int = -1  # the chain depth of the blast being resolved (-1: not a blast)

func spec_hit_amp(e: Dictionary, weapon_index: int, amount: float) -> float:
	# Specialisations on a hit (6.2): Armour Bane, Lock-on, and on direct gun hits Rapid Chain and
	# Penetrator. Direct = no strike tag, not a body's or turret's own credit.
	var k: float = 1.0
	if bool(e.get("elite", false)) and proto.fx("elitedmg") > 0.0:
		k *= 1.0 + proto.fx("elitedmg")
	if int(e.id) == priority_id and proto.fx("focusdmg") > 0.0:
		k *= 1.0 + proto.fx("focusdmg")
	if damage_tag != "" or credit != "" or weapon_index < 0 or weapon_index >= STAGE_COUNT:
		return k
	var sk: float = proto.fx("streak")
	if sk > 0.0:
		var n: int = int(spec_state.get("st_n", 0)) + 1 if int(spec_state.get("st_id", -1)) == int(e.id) else 0
		spec_state["st_id"] = int(e.id)
		spec_state["st_n"] = n
		k *= 1.0 + minf(.4, sk * n)
	if proto.fx("pierceplus") > 0.0:
		queue_strike({"kind": "pierce", "from": e.pos, "id": int(e.id), "amount": amount * .6, "weapon": weapon_index})
	return k

func spec_arc_hit(target: Dictionary, amount: float, weapon_index: int) -> void:
	# Arc Burst: a small blast where the arc lands (three neighbours at most, one effect).
	# Thunderhead: every N arc hits call a heavy storm.
	var ab: float = proto.fx("arcburst")
	if ab > 0.0:
		var n: int = 0
		damage_tag = "shock"
		# 6.4.1: like every other chained blow it seeds no statuses — before, its hits rolled the
		# arc chance again and arcs fed bursts that fed arcs (the arc build's runaway late on).
		status_tick = true
		for j in near_indices(target.pos, 70.0):
			var other: Dictionary = enemies[j]
			if n >= 3:
				break
			if bool(other.dead) or bool(other.boss) or int(other.id) == int(target.id) or Vector2(other.pos).distance_squared_to(target.pos) > 70.0 * 70.0:
				continue
			apply_damage(other, amount * ab, 1 << 20, weapon_index)
			n += 1
		damage_tag = ""
		status_tick = false
		if n > 0:
			shell_burst.emit(target.pos, 42.0, -1, false)
	var every: float = proto.fx("arcstorm")
	if every > 0.0:
		spec_state["arc_n"] = int(spec_state.get("arc_n", 0)) + 1
		if int(spec_state.arc_n) >= int(every) and elapsed >= float(spec_state.get("arc_ready", 0.0)):
			# 6.4.1: arcs land dozens of times a second late on, so the heavy storm keeps a 3 s
			# cooldown (it used to fall several times a second, all of it on a lone vanguard).
			spec_state["arc_n"] = 0
			spec_state["arc_ready"] = elapsed + ARCSTORM_GAP
			storm_strike(6, STORM_SHARE)

func tick_status(e: Dictionary, delta: float) -> void:
	if e.has("burn_t"):
		e.burn_t = float(e.burn_t) - delta
		e.burn_tick = float(e.burn_tick) - delta
		if float(e.burn_tick) <= 0.0:
			e.burn_tick = float(e.burn_tick) + BURN_TICK
			status_tick = true
			damage_tag = "burn"
			apply_damage(e, float(e.burn_dps) * BURN_TICK * (1.0 + proto.fx("burnamp")), 1 << 20, int(e.burn_w))
			damage_tag = ""
			status_tick = false
		if float(e.get("burn_t", 0.0)) <= 0.0:
			for key in ["burn_t", "burn_s", "burn_dps", "burn_tick", "burn_w"]:
				e.erase(key)
	if e.has("frozen_t"):
		e.frozen_t = float(e.frozen_t) - delta
		if float(e.frozen_t) <= 0.0:
			e.erase("frozen_t")
			e.thaw_t = THAW_GUARD
	if e.has("thaw_t"):
		e.thaw_t = float(e.thaw_t) - delta
		if float(e.thaw_t) <= 0.0:
			e.erase("thaw_t")
	if e.has("chill_t"):
		e.chill_t = float(e.chill_t) - delta
		if float(e.chill_t) <= 0.0:
			e.erase("chill_t")
			e.erase("chill")
	for key in STATUS_TIMERS:
		if e.has(key):
			e[key] = float(e[key]) - delta
			if float(e[key]) <= 0.0:
				e.erase(key)

func on_status_kill(e: Dictionary, weapon_index: int) -> void:
	# What a dying threat leaves behind: spreading fire, a fire burst, ice shards.
	if pending_strikes.size() >= 40:
		return
	if e.has("burn_t"):
		var spread: int = int(proto.fx("spread"))
		if spread > 0:
			queue_strike({"kind": "spread", "from": e.pos, "id": int(e.id), "amount": float(e.burn_dps) * BURN_TIME * 0.5, "weapon": weapon_index, "hops": spread})
		if proto.fx("burnblast") > 0.0:
			queue_strike({"kind": "burst", "from": e.pos, "id": int(e.id), "amount": float(e.unit_hp) * 0.8 * (1.0 + proto.fx("burstdmg")), "weapon": weapon_index})
	if float(e.get("frozen_t", 0.0)) > 0.0 and proto.fx("shatter") > 0.0:
		queue_strike({"kind": "shatter", "from": e.pos, "id": int(e.id), "amount": float(e.unit_hp) * 1.2 * (1.0 + proto.fx("vsfrozen")), "weapon": weapon_index})

# Builds lean on the shop: crit feeds arcs and the cull line, area feeds blasts, targets feed hops and freezes.
func crit_arc_bonus() -> float:
	return minf(0.15, int(levels.crit) * 0.002)

func cull_crit_bonus() -> float:
	return minf(0.08, int(levels.crit) * 0.001)

func blast_area_bonus() -> float:
	return minf(1.0, int(levels.area) * 0.02)

func target_hops() -> int:
	return mini(3, int(levels.targets) / 10)

func cull_threshold(critical: bool) -> float:
	var line: float = proto.fx("cull")
	if line > 0.0:
		line += cull_crit_bonus()
	if critical and proto.fx("critcull") > 0.0:
		line *= 2.0
	return minf(0.5, line)

func update_storm(delta: float) -> void:
	var bolts: int = int(proto.fx("storm"))
	if bolts <= 0 or enemies.is_empty():
		return
	storm_clock -= delta
	if storm_clock > 0.0:
		return
	storm_clock = STORM_GAP
	storm_strike(bolts, STORM_SHARE)

func storm_strike(bolts: int, share: float) -> void:
	if enemies.is_empty():
		return
	var damage: float = nominal_dps() * share
	var boss_target: Dictionary = boss_actor() if mode == "boss" else {}
	for i in range(bolts):
		var target: Dictionary = boss_target if not boss_target.is_empty() and i % 2 == 0 else enemies[rng.randi() % enemies.size()]
		if bool(target.dead):
			continue
		status_fx.emit("bolt", Vector2(target.pos) + Vector2(0, -320), Vector2(target.pos))
		damage_tag = "shock"
		status_tick = true  # 6.4.1: a bolt seeds no new arcs (no storm-arc loop)
		apply_damage(target, damage, 1 << 20, clampi(stage, 0, STAGE_COUNT - 1))
		status_tick = false
		damage_tag = ""

func after_hit(e: Dictionary, dealt: float, critical: bool, weapon_index: int) -> void:
	# A threat that survived a hit: statuses take hold, and the cull line finishes the weak.
	if weapon_index < 0 or weapon_index >= STAGE_COUNT or (not proto.any_status() and not e.has("mark_t")):
		return
	if not status_tick:
		apply_status(e, dealt, critical, weapon_index)
	var marked: bool = e.has("mark_t")
	if culling or bool(e.boss) or e.has("peak") or bool(e.dead) or (proto.fx("cull") <= 0.0 and not marked):
		return
	if float(e.hp) < float(e.unit_hp) * maxf(cull_threshold(critical), 0.3 if marked else 0.0):
		culling = true
		var previous_tag: String = damage_tag
		damage_tag = "cull"
		apply_damage(e, float(e.hp) + 0.001, 1, weapon_index)
		damage_tag = previous_tag
		if proto.fx("cullcash") > 0.0:
			money += member_reward() * proto.fx("cullcash")
		status_fx.emit("cull", Vector2(e.pos), Vector2(e.pos))
		culling = false

func resolve_strikes() -> void:
	# Arcs and chain reactions from protocol cards. Each strike may queue more,
	# so the queue is drained with a per-frame budget instead of recursing.
	var budget: int = 24
	if pending_strikes.is_empty():
		return
	var burst_reach: float = 95.0 * (1.0 + proto.fx("burstrad") + blast_area_bonus())
	var burst_boss: bool = proto.fx("burstboss") > 0.0
	while not pending_strikes.is_empty() and budget > 0:
		budget -= 1
		var strike: Dictionary = pending_strikes.pop_front()
		var origin: Vector2 = strike.from
		var kind: String = str(strike.kind)
		var reach: float = burst_reach
		var hits: int = 4
		match kind:
			"arc":
				reach = 230.0
				hits = 1
			"spread":
				reach = 160.0
				hits = int(strike.get("hops", 1))
			"shatter":
				reach = 110.0
				hits = 5
			"pierce":
				reach = 170.0
				hits = 1
		var reach_sq: float = reach * reach
		var boss_ok: bool = kind == "arc" or kind == "pierce" or (kind == "burst" and burst_boss)
		var skip_id: int = int(strike.id)
		var prev_id: int = int(strike.get("prev", -1))  # 6.4.1: an arc never bounces straight back
		var victims: Array[Dictionary] = []
		var nearest: Dictionary = {}
		var nearest_d: float = INF
		for j in near_indices(origin, reach):
			var e: Dictionary = enemies[j]
			if bool(e.dead) or int(e.id) == skip_id or int(e.id) == prev_id or (bool(e.boss) and not boss_ok):
				continue
			var d: float = Vector2(e.pos).distance_squared_to(origin)
			if d > reach_sq:
				continue
			if hits == 1:
				# Arcs only need the nearest threat: no list, no sort.
				if d < nearest_d:
					nearest_d = d
					nearest = e
			else:
				victims.append(e)
		if hits == 1:
			if not nearest.is_empty():
				victims.append(nearest)
		elif victims.size() > hits:
			victims.sort_custom(func(a, b): return Vector2(a.pos).distance_squared_to(origin) < Vector2(b.pos).distance_squared_to(origin))
		for i in range(mini(hits, victims.size())):
			var target: Dictionary = victims[i]
			var amount: float = float(strike.amount)
			reaction_last = ""
			if kind == "arc":
				if proto.fx("arccrit") > 0.0 and rng.randf() < crit_chance():
					amount *= crit_multiplier()  # Storm Crits (TODO 388): arcs crit too
				status_fx.emit("zap", origin, target.pos)
				if proto.fx("shocked") > 0.0:
					target.shock_t = SHOCK_TIME
				# A charged threat already carrying fire or ice reacts to the arc.
				var carried: Array[String] = elements_on(target)
				if float(target.get("react_cd", 0.0)) <= 0.0:
					for old in carried:
						if old != "shock" and react(target, old, "shock", amount, int(strike.weapon)):
							break
				if not bool(target.dead):
					target.volt_t = VOLT_TIME
			elif kind == "burst":
				# Explosions react with whatever the threat carries.
				var on: Array[String] = elements_on(target)
				if "burn" in on:
					amount *= 1.5
					reaction_seen(target, "flashfire")
				elif "frost" in on:
					amount *= 2.0
					reaction_seen(target, "fracture")
				elif "shock" in on and not bool(target.boss):
					reaction_seen(target, "pulse")
					for j in near_indices(target.pos, 90.0):
						var other: Dictionary = enemies[j]
						if not bool(other.dead) and not bool(other.boss) and Vector2(other.pos).distance_squared_to(target.pos) < 90.0 * 90.0:
							other.frozen_t = maxf(float(other.get("frozen_t", 0.0)), 0.8)
					target.erase("volt_t")
			elif kind == "spread":
				status_fx.emit("spread", origin, target.pos)
			if kind == "burst" and (target.has("peak") or target.has("escort")) and proto.fx("packburst") > 0.0:
				# Sweep (6.2): packs and escorts take double blast damage.
				amount *= 1.0 + proto.fx("packburst")
			status_tick = kind != "spread"
			damage_tag = STRIKE_TAGS.get(kind, "blast") if reaction_last == "" else "reaction"
			burst_depth = int(strike.get("depth", 0)) if kind == "burst" else -1
			apply_damage(target, amount, 1 << 20, int(strike.weapon))
			burst_depth = -1
			damage_tag = ""
			status_tick = false
			if kind == "arc":
				spec_arc_hit(target, amount, int(strike.weapon))
			if kind == "burst" and not bool(target.dead) and proto.fx("burn") > 0.0 and amount > 0.0 and reaction_last == "flashfire":
				ignite_from(target, float(strike.amount) * 0.4, int(strike.weapon))
			if kind == "spread" and not bool(target.dead) and proto.fx("burn") > 0.0:
				# The fire takes: the neighbour starts burning at the dying threat's rate.
				target.burn_s = maxi(1, int(target.get("burn_s", 0)))
				target.burn_dps = maxf(float(target.get("burn_dps", 0.0)), float(strike.amount) / BURN_TIME)
				target.burn_t = BURN_TIME * (1.0 + proto.fx("burntime"))
				target.burn_w = int(strike.weapon)
				if not target.has("burn_tick"):
					target.burn_tick = BURN_TICK
			if kind == "arc" and int(strike.get("hops", 1)) > 1 and not bool(target.dead):
				queue_strike({"kind": "arc", "from": target.pos, "id": int(target.id), "amount": float(strike.amount) * 0.85, "weapon": int(strike.weapon), "hops": int(strike.hops) - 1, "prev": skip_id})
		if kind == "burst":
			shell_burst.emit(origin, 70.0 * (1.0 + proto.fx("burstrad")), -1, false)
		elif kind == "shatter":
			status_fx.emit("shatter", origin, origin)

func take_card(id: String) -> bool:
	if not proto.take(id):
		return false
	var windfall: float = float(Protocol.CARDS[id].fx.get("windfall", 0.0))
	if windfall > 0.0:
		money += windfall * maxi(1, wave_total) * member_reward()
	checkpoint.emit()
	return true

func draft(reason: String, quality: String = "normal") -> void:
	# Offers a protocol draft; the UI pauses the battle until a card is taken.
	# Each chapter drafts once per reason, so retrying a wave never deals extra cards.
	if not roguelite or siege:
		return
	var key: String = "open" if reason == "open" else "%d:%s" % [stage, reason]
	if key in proto.drafted:
		return
	proto.drafted.append(key)
	proto.draw(rng, quality)
	if quality == "supply":
		proto.rerolls_left += 1
	if not proto.offer.is_empty():
		draft_ready.emit(reason)

const RUSH_ALIVE := 3  # space waves rush in when this few threats are left on the field
const RUSH_RATE := 4.0
const SPEED_CLEAR_SHARE := 0.3  # of the wave's income, scaled by the share of time saved

const BREAK_TIME := 10.0  # seconds of quiet between waves, and before the colossus

func skip_break() -> void:
	# The player is ready: the next wave comes now.
	if mode == "intermission":
		mode_time = maxf(mode_time, break_time())

func break_left() -> float:
	return maxf(0.0, break_time() - mode_time) if mode == "intermission" else 0.0

func pay_speed_clear() -> void:
	# Finishing a wave early pays for the time saved, so a strong build moves faster and earns more.
	if called_early:
		return  # (a called wave was paid its income when it was called)
	var planned: float = wave_seconds()
	var saved: float = clampf(1.0 - wave_elapsed / maxf(1.0, planned), 0.0, 0.75)
	if saved < 0.15:
		return
	var bonus: float = maxi(1, wave_total) * member_reward() * SPEED_CLEAR_SHARE * saved
	money += bonus
	speed_clear.emit(bonus, saved)

const BOSS_CHILL_SLOW := 0.08  # per ice mark on a colossal threat
var leaks: Dictionary = {}  # what broke through this wave, by kind, weighted by defense damage

func note_leak(e: Dictionary) -> void:
	if e.has("vanguard"):
		van_leaked = true
	var kind: String = "elite" if bool(e.elite) else str(e.get("special", e.get("arch", "swarm")))
	leaks[kind] = float(leaks.get(kind, 0.0)) + breach_damage(e)

func leak_report() -> Dictionary:
	# The largest share of this wave's breaches, for the failure review.
	var total: float = 0.0
	var worst: String = ""
	for kind in leaks:
		total += float(leaks[kind])
		if worst == "" or float(leaks[kind]) > float(leaks[worst]):
			worst = kind
	return {"kind": worst, "share": float(leaks.get(worst, 0.0)) / maxf(0.001, total)}

func elite_period() -> int:
	if siege:
		# Core Siege wants hard ones, more as it goes: what only the single-target attacks can finish.
		return maxi(4, (9 if wave <= 3 else (7 if wave <= 6 else 6)) - siege_heat)
	var period: int = int(proto.fx("elite_every"))
	return period if period >= 2 else 9

func wave_began() -> void:
	# Each new wave: pay out the route just finished, then open a fork or roll an event.
	proto.clear_wave()
	if not roguelite or siege:
		# Core Siege has its own pick between waves: no forks, no wave events.
		return
	var finished: int = wave - 1
	if proto.route != "" and proto.route_wave == finished:
		var reward: String = str(Protocol.ROUTES[proto.route].reward)
		proto.route = ""
		draft("route%d" % finished, reward)
	elif stage == 0 and wave == 4:
		# The city teaches the draft before its first fork.
		draft("wave")
	if wave in Protocol.FORK_WAVES and not (stage == 0 and wave == 3):
		offer_fork()
	elif stage >= 1 and wave > 1 and rng.randf() < Protocol.EVENT_CHANCE:
		var event: String = proto.roll_event(rng, stage)
		if event != "":
			proto.set_wave(event, Protocol.EVENTS[event].fx)
			wave_event.emit(event)

func offer_fork() -> void:
	var key: String = "%d:fork%d" % [stage, wave]
	if key in proto.drafted:
		return
	proto.drafted.append(key)
	proto.fork = proto.fork_options(rng, stage)
	if not proto.fork.is_empty():
		fork_ready.emit()

func choose_route(id: String) -> bool:
	if not id in proto.fork:
		return false
	proto.fork.clear()
	proto.route = id
	proto.route_wave = wave
	proto.set_wave(id, Protocol.ROUTES[id].fx)
	checkpoint.emit()
	return true

func wave_interest() -> void:
	var rate: float = proto.fx("interest")
	if rate <= 0.0:
		return
	var income: float = maxi(1, wave_total) * member_reward()
	money += minf(money * rate, income * 2.0)

func retry() -> void:
	drop_mastery()  # a breach ends the streak
	quick_break = false
	Campaign.retry(self)

func progress() -> float:
	return Campaign.progress(self)

func encode_entity(e: Dictionary) -> Dictionary:
	var out: Dictionary = e.duplicate(true)
	for key in ["pos", "start", "end", "from"]:
		if out.has(key) and out[key] is Vector2:
			var p: Vector2 = out[key]
			out[key] = [p.x, p.y]
	# Other vectors are written as "(x, y)" text explicitly (decode_entity reads them back).
	for key in out:
		if out[key] is Vector2:
			var q: Vector2 = out[key]
			out[key] = "(%s, %s)" % [str(q.x), str(q.y)]
	return out

func decode_entity(e: Dictionary) -> Dictionary:
	var out: Dictionary = e.duplicate()
	for key in ["pos", "start", "end", "from"]:
		if out.has(key) and out[key] is Array:
			out[key] = Vector2(float(out[key][0]), float(out[key][1]))
	# Any other Vector2 (a sling's "ctrl", ...) went through JSON as "(x, y)": read it back.
	for key in out:
		if out[key] is String:
			var v: Variant = vector_text(str(out[key]))
			if v != null:
				out[key] = v
	return out

static func vector_text(text: String) -> Variant:
	if not (text.begins_with("(") and text.ends_with(")")):
		return null
	var parts: PackedStringArray = text.substr(1, text.length() - 2).split(",")
	if parts.size() != 2 or not parts[0].strip_edges().is_valid_float() or not parts[1].strip_edges().is_valid_float():
		return null
	return Vector2(parts[0].strip_edges().to_float(), parts[1].strip_edges().to_float())

func snapshot() -> Dictionary:
	var out: Dictionary = base_snapshot()
	out["battle_runtime"] = BattleSnapshot.capture(self)
	return out

func base_snapshot() -> Dictionary:
	var actors: Array = []
	var projectiles: Array = []
	var loot: Array = []
	for batch in reward_batches:
		var saved_batch: Dictionary = batch.duplicate(true)
		for i in range(saved_batch.drops.size()):
			saved_batch.drops[i] = encode_entity(saved_batch.drops[i])
		loot.append(saved_batch)
	for e in enemies:
		actors.append(encode_entity(e))
	for p in shots:
		projectiles.append(encode_entity(p))
	return {"protocol": proto.snapshot(), "body_fire_modes": body_modes.snapshot(), "city_mode": city_mode, "city_mode_next": city_mode_next, "boss_skill_state": skill.duplicate(true), "boss_skill_clock": skill_clock, "boss_enraged": enraged, "boss_moves": {"open": boss_open, "breaks": boss_breaks, "bigs": boss_bigs, "used": boss_moves_used, "phase": boss_phase}, "escort_clock": escort_clock, "reward_batches": loot, "boss_reward_queued": boss_reward_queued, "game": "skyguard", "version": SAVE_VERSION, "stage": stage, "wave": wave, "mode": "transition" if mode == "gate" else mode, "money": money, "health": health, "levels": levels.duplicate(), "owned": owned.duplicate(), "automation": automation, "elapsed": elapsed, "wave_elapsed": wave_elapsed, "mode_time": mode_time, "spawn_clock": spawn_clock, "bodies": bodies.duplicate(), "body_stars": body_stars.duplicate(), "ult_charge": ult_charge, "spawn_left": spawn_left, "wave_total": wave_total, "wave_killed": wave_killed, "kills": kills, "attempts": attempts, "stage_bosses": stage_bosses, "boss_spawned": boss_spawned, "serial": serial, "boss_remaining": boss_remaining, "boss_penalty": boss_penalty, "transition_from": transition_from, "priority_id": priority_id, "cooldowns": cooldowns.duplicate(), "weapon_damage": weapon_damage.duplicate(), "rng_state": str(rng.state), "flood_paid": flood_paid, "introduced": introduced.duplicate(), "chapter_log": chapter_log.duplicate(true), "chapter_mark": chapter_mark.duplicate(true), "late": {"charge": overload_charge, "t": overload_t, "cd": overload_cd, "fire_clock": fire_clock, "special_clock": special_clock, "weak": weak.duplicate(true), "weak_clock": weak_clock, "stun": boss_stun, "machines": LateGame.Machines.snapshot(self)}, "enemies": actors, "shots": projectiles, "civ": Civ.save(self)}

# Version 2: ten chapters. Version 1 saves (six chapters) are migrated on load.
const SAVE_VERSION: int = 2
const V1_STAGE: Array[int] = [0, 1, 2, 6, 7, 8]
const V1_WEAPON: Array[int] = [0, 1, 2, 5, 7, 8]
# Old chapter -> per body slot: [new chapter, new slot] (dropped bodies map to -1).
const V1_BODIES: Array = [
	[[0, 0], [0, 1], [0, 2]],
	[[1, 0], [1, 1], [1, 2]],
	[[2, 0], [2, 1], [2, 2], [3, 0], [3, 1], [2, 4]],
	[[5, 1], [6, 0], [5, 3], [5, 4], [6, 5]],
	[[7, 0], [7, 1], [6, 3], [6, 4], [-1, -1], [-1, -1], [-1, -1]],
	[[8, 0], [7, 2], [7, 3], [7, 4], [7, 5], [8, 5]],
]

func saved_stage(data: Dictionary) -> int:
	# The chapter a save will resume in (old six-chapter saves are mapped forward).
	var raw: int = int(data.get("stage", 0))
	if int(data.get("version", SAVE_VERSION)) == 1:
		var old_mode: String = str(data.get("mode", "wave"))
		if old_mode == "victory":
			return LAST_STAGE
		return V1_STAGE[clampi(raw + (1 if old_mode == "transition" else 0), 0, 5)]
	return clampi(raw, 0, LAST_STAGE)

static func migrate_v1(old: Dictionary) -> Dictionary:
	# Old six-chapter campaigns resume at the matching new chapter. Battle state is
	# dropped (the wave restarts) and every weapon of a passed chapter is granted.
	var data: Dictionary = old.duplicate(true)
	var old_stage: int = clampi(int(old.get("stage", 0)), 0, 5)
	var old_mode: String = str(old.get("mode", "wave"))
	var stage_now: int = V1_STAGE[old_stage]
	var wave_now: int = clampi(int(old.get("wave", 1)), 1, 10)
	var mode_now: String = "wave"
	match old_mode:
		"boss", "intermission":
			mode_now = "intermission"
			wave_now = 10
		"transition":
			stage_now = V1_STAGE[mini(old_stage + 1, 5)]
			wave_now = 1
		"victory":
			# The old ending was the observable universe: the brane awaits.
			stage_now = LAST_STAGE
			wave_now = 1
	var money: float = float(old.get("money", 0.0))
	for batch in old.get("reward_batches", []):
		if batch is Dictionary:
			money += maxf(0.0, float(batch.get("reward", 0.0)))
	var owned_now: Array = []
	var cool_now: Array = []
	var damage_now: Array = []
	for i in range(STAGE_COUNT):
		owned_now.append(i <= stage_now and i < stage_now)
		cool_now.append(0.0)
		damage_now.append(0.0)
	var old_owned: Array = old.get("owned", [])
	var old_damage: Array = old.get("weapon_damage", [])
	for i in range(mini(6, old_owned.size())):
		if bool(old_owned[i]):
			owned_now[V1_WEAPON[i]] = true
		if i < old_damage.size():
			damage_now[V1_WEAPON[i]] = float(old_damage[i])
	owned_now[0] = true
	var bodies_now: Array = []
	for i in range(STAGE_COUNT):
		bodies_now.append(0)
	var old_bodies: Array = old.get("bodies", [])
	for s in range(mini(6, old_bodies.size())):
		var mask: int = int(old_bodies[s])
		for k in range(V1_BODIES[s].size()):
			var to: Array = V1_BODIES[s][k]
			if (mask >> k) & 1 == 1 and int(to[0]) >= 0 and int(to[0]) <= stage_now:
				bodies_now[int(to[0])] |= 1 << int(to[1])
	data.merge({"version": SAVE_VERSION, "stage": stage_now, "wave": wave_now, "mode": mode_now, "money": money, "owned": owned_now, "cooldowns": cool_now, "weapon_damage": damage_now, "bodies": bodies_now, "reward_batches": [], "boss_reward_queued": false, "enemies": [], "shots": [], "mode_time": 0.0, "wave_elapsed": 0.0, "boss_remaining": 0.0, "boss_penalty": 0.0, "priority_id": -1, "transition_from": stage_now, "migrated": true}, true)
	return data

func restore(data: Dictionary) -> bool:
	if data.has("battle_runtime") and not BattleSnapshot.accepts(data.battle_runtime):
		return false
	if str(data.get("game", "")) != "skyguard" or int(data.get("version", 0)) not in [1, SAVE_VERSION]:
		return false
	if int(data.get("version", 0)) == 1:
		if int(data.get("stage", -1)) not in range(6) or not data.get("levels", {}) is Dictionary:
			return false
		data = migrate_v1(data)
	if int(data.get("stage", -1)) not in range(STAGE_COUNT) or int(data.get("wave", 0)) not in range(1, 11):
		return false
	var saved_modes: Variant = data.get("body_fire_modes", {})
	if data.has("body_fire_modes") and not body_modes.accepts(self,saved_modes,int(data.stage),float(data.get("elapsed",0))): return false
	var saved_skill: Variant = data.get("boss_skill_state", {})
	if not saved_skill is Dictionary: return false
	var saved_protocol: Variant = data.get("protocol", {})
	proto.restore(saved_protocol if saved_protocol is Dictionary else {})
	if not saved_skill.is_empty():
		if str(saved_skill.get("kind", "")) not in SKILL_WINDUP or str(saved_skill.get("phase", "")) not in ["windup", "active"]: return false
		for key in ["age", "hp"]:
			if not is_finite(float(saved_skill.get(key, -1))) or float(saved_skill.get(key, -1)) < 0: return false
	for key in ["boss_skill_clock", "escort_clock"]:
		if not is_finite(float(data.get(key, 0))): return false
	if str(data.get("mode", "")) not in ["wave", "intermission", "boss", "transition", "failed", "victory"]:
		return false
	if not data.get("levels", {}) is Dictionary or not data.get("owned", []) is Array or data.get("owned", []).size() != STAGE_COUNT:
		return false
	for key in levels:
		# Saves from before the turret upgrade simply start it at zero.
		if key == "turrets" and not data.levels.has(key):
			continue
		if not data.levels.has(key) or int(data.levels[key]) < 0 or int(data.levels[key]) > 1000:
			return false
	var saved_money: float = float(data.get("money", -1))
	if not is_finite(saved_money) or saved_money < 0.0:
		return false
	var saved_loot: Variant = data.get("reward_batches", [])
	if not saved_loot is Array or saved_loot.size() > 10000:
		return false
	for batch in saved_loot:
		if not batch is Dictionary or not batch.get("drops") is Array or str(batch.get("kind", "")) not in ULT_KINDS:
			return false
		if not is_finite(float(batch.get("reward", -1))) or float(batch.get("reward", -1)) < 0 or not is_finite(float(batch.get("age", -1))) or float(batch.get("age", -1)) < 0:
			return false
		for drop in batch.drops:
			if not drop is Dictionary or not drop.get("pos") is Array or drop.pos.size() != 2 or int(drop.get("members", 0)) <= 0:
				return false
	for key in ["health","elapsed","wave_elapsed","mode_time","spawn_clock","spawn_left","wave_total","wave_killed","kills","attempts","stage_bosses","serial","boss_remaining","transition_from","priority_id","rng_state","automation"]:
		if not data.has(key):
			return false
	for key in ["cooldowns","weapon_damage"]:
		if not data.get(key) is Array or data[key].size()!=STAGE_COUNT:
			return false
	for key in ["enemies","shots"]:
		if not data.get(key) is Array or data[key].size()>10000:
			return false
		for entity in data[key]:
			if not entity is Dictionary:
				return false
			var required: Array = ["id","pos","start","end","age","lifetime","members","initial_members","unit_hp","hp","kind","elite","seed","reserved","radius","boss","dead"] if key=="enemies" else ["target","from","pos","end","age","duration","damage","effective","coverage","weapon","crit","beam"]
			for field_name in required:
				if not entity.has(field_name):
					return false
			for vector_key in (["pos","start","end"] if key=="enemies" else ["from","pos","end"]):
				if not entity[vector_key] is Array or entity[vector_key].size()!=2:
					return false
			if key=="shots" and int(entity.weapon) not in range(STAGE_COUNT):
				return false
			if key=="enemies" and entity.has("rift_hp"):
				if not entity.has("rift_max") or not entity.has("rift_selected"): return false
				var part_hp: float = float(entity.rift_hp)
				var part_max: float = float(entity.rift_max)
				if not is_finite(part_hp) or not is_finite(part_max) or part_max <= 0 or part_hp < 0 or part_hp > part_max: return false
			if key=="enemies" and (float(entity.lifetime)<=0 or int(entity.members)<0):
				return false
	clear_battle()
	reward_batches.clear()
	for batch in saved_loot:
		var restored_batch: Dictionary = batch.duplicate(true)
		restored_batch.released = bool(batch.get("released",false))
		for i in range(restored_batch.drops.size()):
			restored_batch.drops[i] = decode_entity(restored_batch.drops[i])
			restored_batch.drops[i]["members"]=int(restored_batch.drops[i].members)
		reward_batches.append(restored_batch)
	boss_reward_queued = bool(data.get("boss_reward_queued", false))
	stage = int(data.stage)
	wave = int(data.wave)
	mode = str(data.mode)
	money = saved_money
	Civ.load_from(self, data)
	health = clampf(float(data.health), 0.0, 100.0)
	for key in levels:
		levels[key] = int(data.levels.get(key, 0))
	for i in range(STAGE_COUNT):
		owned[i] = bool(data.owned[i])
		cooldowns[i] = float(data.cooldowns[i])
		weapon_damage[i] = float(data.weapon_damage[i])
	owned[0] = true
	automation = bool(data.automation)
	elapsed = float(data.elapsed)
	wave_elapsed = float(data.wave_elapsed)
	mode_time = float(data.mode_time)
	spawn_clock = float(data.spawn_clock)
	spawn_left = int(data.spawn_left)
	var saved_bodies: Variant = data.get("bodies", [])
	for s in range(STAGE_COUNT):
		bodies[s] = int(saved_bodies[s]) if saved_bodies is Array and saved_bodies.size() == STAGE_COUNT else 0
	body_stars.clear()
	var saved_stars: Variant = data.get("body_stars", {})
	if saved_stars is Dictionary:
		for key in saved_stars:
			body_stars[str(key)] = clampi(int(saved_stars[key]), 0, STAR_MAX)
	ult_charge = clampf(float(data.get("ult_charge", 0.0)), 0.0, 1.0)
	wave_total = int(data.wave_total)
	wave_killed = int(data.wave_killed)
	kills = int(data.kills)
	attempts = int(data.attempts)
	stage_bosses = int(data.stage_bosses)
	boss_spawned = int(data.get("boss_spawned", 0))
	flood_paid = maxf(0.0, float(data.get("flood_paid", 0.0)))
	introduced = Array(data.get("introduced", []))
	serial = int(data.serial)
	boss_remaining = float(data.boss_remaining)
	boss_penalty = float(data.get("boss_penalty", 0.0))
	escort_clock = float(data.get("escort_clock",1.0))
	city_mode = clampi(int(data.get("city_mode",0)),0,1)
	city_mode_next = clampi(int(data.get("city_mode_next",city_mode)),0,1)
	skill = data.get("boss_skill_state",{}).duplicate(true)
	skill_clock = float(data.get("boss_skill_clock",6.0))
	enraged = bool(data.get("boss_enraged",false))
	var moves: Dictionary = data.get("boss_moves", {}) if data.get("boss_moves", {}) is Dictionary else {}
	boss_open = clampf(float(moves.get("open", 0.0)), 0.0, BossMoves.OPEN_TIME)
	boss_breaks = maxi(0, int(moves.get("breaks", 0)))
	boss_bigs = maxi(0, int(moves.get("bigs", 0)))
	boss_moves_used = maxi(0, int(moves.get("used", 0)))
	boss_phase = clampi(int(moves.get("phase", 1)), 1, 3)
	transition_from = int(data.transition_from)
	gate_wait = false
	priority_id = int(data.priority_id)
	chapter_log = (data.get("chapter_log", []) as Array).duplicate(true) if data.get("chapter_log", []) is Array else []
	chapter_mark = (data.get("chapter_mark", {}) as Dictionary).duplicate(true) if data.get("chapter_mark", {}) is Dictionary else {}
	var late: Dictionary = data.get("late", {}) if data.get("late", {}) is Dictionary else {}
	overload_charge = clampf(float(late.get("charge", 0.0)), 0.0, 1.0)
	overload_t = clampf(float(late.get("t", 0.0)), 0.0, LateGame.OVERLOAD_TIME + 2.0)
	overload_cd = clampf(float(late.get("cd", 0.0)), 0.0, LateGame.OVERLOAD_COOLDOWN)
	LateGame.Machines.restore(self, late.get("machines", {}))
	fire_clock = float(late.get("fire_clock", elapsed))
	special_clock = float(late.get("special_clock", 6.0))
	weak = (late.get("weak", {}) as Dictionary).duplicate(true) if late.get("weak", {}) is Dictionary and (late.get("weak", {}) as Dictionary).get("angles", []).size() == 3 else {}
	weak_clock = float(late.get("weak_clock", 6.0))
	boss_stun = clampf(float(late.get("stun", 0.0)), 0.0, LateGame.Machines.STUN_MAX + 1.0)
	jammed = {}
	late_kills = 0
	rng.state = int(str(data.rng_state))
	for e in data.get("enemies", []):
		var restored_enemy: Dictionary = decode_entity(e)
		if CityBoss.available(restored_enemy): restored_enemy["rift_track"] = 0.0
		enemies.append(restored_enemy)
		enemies_by_id[int(restored_enemy.id)] = restored_enemy
	for p in data.get("shots", []):
		shots.append(decode_entity(p))
	body_modes.restore(saved_modes)
	if data.has("battle_runtime"):
		BattleSnapshot.apply(self,data.battle_runtime)
	paused = false
	manual_held = false
	if bool(data.get("migrated", false)):
		if mode == "wave":
			start_wave()
		else:
			clear_battle()
	return true

func boss_max_hp() -> float:
	# The colossus has its own chapter multiplier, apart from the waves'.
	var base: float = hp_scale(10) / wave_mult(10)
	return float(stage_data().boss_hp) * base * proto.mult("bosshp") * boss_mult()
