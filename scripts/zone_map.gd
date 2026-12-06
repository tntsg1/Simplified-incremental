extends Control
# The zone map (TODO 417-419): one continuous zoom through the real universe, Powers-of-Ten style,
# in true 3D (a SubViewport with its own world and bloom), labelled like a NASA chart. Each chapter
# is a layer drawn from the real sky — the city from above, Earth and its orbits, the inner solar
# system, the outer planets and the Kuiper belt, the heliosphere and the Oort cloud, the nearest
# stars at their true bearings, the Milky Way, the Local Group and Laniakea, the cosmic web, and
# the brane. Zooming out shrinks a layer into the centre of the next; the waves of a chapter are ten
# real places in its layer (the colossus an eleventh), lit when held, breathing when next. Wheel to
# zoom across scales, drag to turn, click a place to jump there (main.zone_travel). Only the scales
# reached and the next one are there to zoom to (design v2 rule 5).

const ACCENT := Color("ffc94d")
const INK := Color(.92, .92, .9)
const DIM := Color(.55, .55, .53)
const CLOSE := .6
const R := 6.0                 # each scale is this much bigger than the one inside it, on screen

# Every chapter's ten places (waves 1-10), [中文, English]. The colossus (11th) is the chapter's own.
const PLACES := [
	[["中央商务区", "Downtown"], ["港口", "Harbour"], ["北岸新区", "North Shore"], ["科技园", "Tech Park"], ["老城区", "Old Town"], ["机场", "Airport"], ["工业带", "Industrial Belt"], ["东郊", "East Fields"], ["西岭", "West Ridge"], ["卫星城", "Satellite Town"]],
	[["近地轨道", "Low Earth Orbit"], ["国际空间站", "ISS"], ["极地轨道", "Polar Orbit"], ["全球定位卫星", "GPS (MEO)"], ["地球同步轨道", "Geostationary"], ["日地 L1", "Sun-Earth L1"], ["月球轨道", "Lunar Orbit"], ["月球", "The Moon"], ["日地 L2", "Sun-Earth L2"], ["地月空间", "Cislunar Space"]],
	[["日冕", "Solar Corona"], ["水星", "Mercury"], ["金星", "Venus"], ["地球", "Earth"], ["近地小行星", "Near-Earth Asteroids"], ["火星", "Mars"], ["火卫一", "Phobos"], ["小行星带", "Main Belt"], ["灶神星", "Vesta"], ["谷神星", "Ceres"]],
	[["木星", "Jupiter"], ["木卫二", "Europa"], ["土星", "Saturn"], ["土卫六", "Titan"], ["天王星", "Uranus"], ["海王星", "Neptune"], ["海卫一", "Triton"], ["冥王星", "Pluto"], ["柯伊伯带", "Kuiper Belt"], ["阋神星", "Eris"]],
	[["终端激波", "Termination Shock"], ["日球层顶", "Heliopause"], ["旅行者 2 号", "Voyager 2"], ["旅行者 1 号", "Voyager 1"], ["引力透镜焦点", "Solar Lens Focus"], ["塞德娜", "Sedna"], ["希尔斯云", "Hills Cloud"], ["内奥尔特云", "Inner Oort Cloud"], ["外奥尔特云", "Outer Oort Cloud"], ["长周期彗星", "Long-period Comets"]],
	[["半人马座 α", "Alpha Centauri"], ["巴纳德星", "Barnard's Star"], ["沃尔夫 359", "Wolf 359"], ["拉兰德 21185", "Lalande 21185"], ["天狼星", "Sirius"], ["鲁坦 726-8", "Luyten 726-8"], ["罗斯 154", "Ross 154"], ["罗斯 248", "Ross 248"], ["天苑四", "Epsilon Eridani"], ["南河三", "Procyon"]],
	[["猎户臂", "Orion Spur"], ["英仙臂", "Perseus Arm"], ["人马臂", "Sagittarius Arm"], ["盾牌-半人马臂", "Scutum-Centaurus Arm"], ["矩尺臂", "Norma Arm"], ["银河棒", "Galactic Bar"], ["人马座 A*", "Sagittarius A*"], ["人马座矮星系", "Sagittarius Dwarf"], ["大麦哲伦云", "Large Magellanic Cloud"], ["小麦哲伦云", "Small Magellanic Cloud"]],
	[["仙女座星系", "Andromeda"], ["三角座星系", "Triangulum"], ["本星系群", "Local Group"], ["玉夫座星系群", "Sculptor Group"], ["M81 星系群", "M81 Group"], ["半人马座 A", "Centaurus A"], ["天炉座星系团", "Fornax Cluster"], ["室女座星系团", "Virgo Cluster"], ["巨引源", "Great Attractor"], ["拉尼亚凯亚", "Laniakea"]],
	[["后发座星系团", "Coma Cluster"], ["沙普利超星系团", "Shapley Supercluster"], ["武仙-北冕座长城", "Hercules-Corona Borealis Wall"], ["斯隆长城", "Sloan Great Wall"], ["牧夫座空洞", "Bootes Void"], ["巨型类星体群", "Huge-LQG"], ["宇宙微波背景冷斑", "CMB Cold Spot"], ["原初星系 GN-z11", "GN-z11"], ["宇宙微波背景", "Cosmic Microwave Background"], ["可观测宇宙边缘", "Edge of the Observable"]],
	[["我们的膜", "Our Brane"], ["膜面涟漪", "Brane Ripples"], ["体空间", "The Bulk"], ["引力泄漏点", "Gravity Leak"], ["邻膜 · 阿尔法", "Brane Alpha"], ["邻膜 · 贝塔", "Brane Beta"], ["膜间隙", "The Gap"], ["碰撞前沿", "Collision Front"], ["暴胀残迹", "Inflation Relic"], ["弦振动源", "String Source"]],
]
# What one layer spans, for the scale readout.
const SPANS := [["约 20 千米", "~20 km"], ["约 150 万千米", "~1.5 million km"], ["约 4 天文单位", "~4 AU"], ["约 60 天文单位", "~60 AU"], ["约 10 万天文单位", "~100,000 AU"], ["约 24 光年", "~24 light-years"], ["约 10 万光年", "~100,000 light-years"], ["约 2 亿光年", "~200 million light-years"], ["约 930 亿光年", "~93 billion light-years"], ["超出可观测", "beyond the observable"]]

var game: Control
var field
var sim
var clock: float = 0.0
var leaving: float = -1.0

var view: SubViewport
var container: SubViewportContainer
var overlay: Control
var push_switch: Button  # TODO 429: the auto-push switch, here too
var cam: Camera3D
var world: Node3D
var layers: Array = []          # per chapter: {root, mats: [[mat, base_a]], anchors: [Vector3 x11], markers}
var cur_mats: Array = []
var rng := RandomNumberGenerator.new()

var zoom: float = 0.0           # continuous: 2.0 = the inner solar system filling the view
var goal_zoom: float = 0.0
var yaw: float = .7
var pitch: float = .62
var goal_yaw: float = .7
var goal_pitch: float = .55
var dragging: bool = false
var drag_moved: float = 0.0
var hover_zone: int = -1
var hover_t: Dictionary = {}
var guide: bool = false   # first time (TODO 420): ring the next zone and say what to do

func setup(g: Control) -> void:
	game = g
	field = g.field
	sim = g.sim
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	build()
	goal_zoom = float(sim.stage)  # open on the chapter the core stands in
	zoom = goal_zoom - .7          # boot: it opens out of the core (from inside, growing outward)
	yaw = goal_yaw + .9
	pitch = 1.1
	game.audio.ui("ui_open")
	game.audio.sfx("upgrade", -10.0, .5, true)

func shown() -> int:
	return mini(int(sim.home()) + 1, sim.STAGE_COUNT - 1) + 1

func focus() -> int:
	return clampi(int(roundf(zoom)), 0, shown() - 1)

# --- materials and primitives (each registers its material with the layer being built) ---------
func m(col: Color, add: bool = true) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.vertex_color_use_as_albedo = true
	mt.albedo_color = col
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cur_mats.append([mt, col.a])
	return mt

func line_mesh(pts: PackedVector3Array, cols: PackedColorArray, col: Color, parent: Node3D) -> MeshInstance3D:
	var am := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m(col)
	parent.add_child(mi)
	return mi

func tri_mesh(pts: PackedVector3Array, cols: PackedColorArray, col: Color, parent: Node3D) -> MeshInstance3D:
	var am := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m(col)
	parent.add_child(mi)
	return mi

func glow(parent: Node3D, pos: Vector3, col: Color, size: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.billboard_keep_scale = true
	mt.albedo_texture = field.GlowTexture
	mt.albedo_color = col
	mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cur_mats.append([mt, col.a])
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mt
	mi.position = pos
	parent.add_child(mi)
	return mi

func orbit(parent: Node3D, r: float, a: float, tilt: float = 0.0, node: float = 0.0, ecc: float = 0.0, col: Color = Color(1, 1, 1)) -> void:
	var pts := PackedVector3Array()
	var cs := PackedColorArray()
	var basis := Basis(Vector3.UP, node) * Basis(Vector3.RIGHT, tilt)
	for k in range(128):
		for t in [k * TAU / 128.0, (k + 1) * TAU / 128.0]:
			var rr: float = r * (1.0 - ecc * ecc) / (1.0 + ecc * cos(t))
			pts.append(basis * Vector3(cos(t) * rr, 0, sin(t) * rr))
			cs.append(Color(col, a))
	line_mesh(pts, cs, Color(1, 1, 1, 1), parent)

func on_orbit(r: float, t: float, tilt: float = 0.0, node: float = 0.0, ecc: float = 0.0) -> Vector3:
	var basis := Basis(Vector3.UP, node) * Basis(Vector3.RIGHT, tilt)
	var rr: float = r * (1.0 - ecc * ecc) / (1.0 + ecc * cos(t))
	return basis * Vector3(cos(t) * rr, 0, sin(t) * rr)

func body(parent: Node3D, pos: Vector3, size: float, col: Color, halo: float = 3.0) -> void:
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	s.mesh = sm
	s.material_override = m(Color(col.r * .7, col.g * .7, col.b * .7, col.a), false)
	s.position = pos
	parent.add_child(s)
	# A thin ring facing the camera instead of a blurred halo (style review: no bokeh blobs);
	# only a star keeps a soft glow.
	var pts := PackedVector3Array()
	var cs := PackedColorArray()
	var rr: float = size * 1.7
	for k in range(48):
		pts.append(Vector3(cos(k * TAU / 48.0) * rr, sin(k * TAU / 48.0) * rr, 0))
		pts.append(Vector3(cos((k + 1) * TAU / 48.0) * rr, sin((k + 1) * TAU / 48.0) * rr, 0))
		cs.append(Color(1, 1, 1, .5)); cs.append(Color(1, 1, 1, .5))
	var ring: MeshInstance3D = line_mesh(pts, cs, Color(col.lerp(Color.WHITE, .3), .8), parent)
	(ring.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	(ring.material_override as StandardMaterial3D).billboard_keep_scale = true
	ring.position = pos
	if halo >= 4.0:
		glow(parent, pos, Color(col, .22), size * halo * 1.2)

func points(parent: Node3D, pts_in: Array, col: Color, size: float = .05) -> void:
	# Many points in one mesh: each a tiny three-axis cross.
	var pts := PackedVector3Array()
	var cs := PackedColorArray()
	for p in pts_in:
		var v: Vector3 = p[0]
		var a: float = float(p[1]) * .6   # belts and clouds as soft dust, never as glyphs (style review)
		var s: float = size * .7 * (float(p[2]) if p.size() > 2 else 1.0)
		pts.append(v - Vector3(s, 0, 0)); pts.append(v + Vector3(s, 0, 0))
		pts.append(v - Vector3(0, 0, s)); pts.append(v + Vector3(0, 0, s))
		pts.append(v - Vector3(0, s, 0)); pts.append(v + Vector3(0, s, 0))
		for k in range(6):
			cs.append(Color(col, a))
	line_mesh(pts, cs, Color(1, 1, 1, 1), parent)

func wire_globe(parent: Node3D, r: float, a: float) -> void:
	var pts := PackedVector3Array()
	var cs := PackedColorArray()
	for lat in range(1, 8):
		var y: float = cos(lat * PI / 8.0) * r
		var rr: float = sin(lat * PI / 8.0) * r
		for k in range(48):
			pts.append(Vector3(cos(k * TAU / 48.0) * rr, y, sin(k * TAU / 48.0) * rr))
			pts.append(Vector3(cos((k + 1) * TAU / 48.0) * rr, y, sin((k + 1) * TAU / 48.0) * rr))
			cs.append(Color(1, 1, 1, a)); cs.append(Color(1, 1, 1, a))
	for lon in range(12):
		var al: float = lon * TAU / 12.0
		for k in range(24):
			var t0: float = k * PI / 24.0
			var t1: float = (k + 1) * PI / 24.0
			pts.append(Vector3(sin(t0) * cos(al), cos(t0), sin(t0) * sin(al)) * r)
			pts.append(Vector3(sin(t1) * cos(al), cos(t1), sin(t1) * sin(al)) * r)
			cs.append(Color(1, 1, 1, a * .8)); cs.append(Color(1, 1, 1, a * .8))
	line_mesh(pts, cs, Color(ACCENT, 1.0), parent)

func radec(ra_deg: float, dec_deg: float, d: float) -> Vector3:
	var ra: float = deg_to_rad(ra_deg)
	var dec: float = deg_to_rad(dec_deg)
	return Vector3(cos(dec) * cos(ra), sin(dec) * .55, cos(dec) * sin(ra)) * d

# --- the layers ----------------------------------------------------------------------------------
func build_layer(s: int) -> Dictionary:
	cur_mats = []
	var root := Node3D.new()
	world.add_child(root)
	var anchors: Array = []
	var gold := ACCENT
	var white := Color(1, .97, .9)
	rng.seed = 5000 + s
	match s:
		0:  # the city from above: a street grid, a river, towers rising toward the centre
			var pts := PackedVector3Array()
			var cs := PackedColorArray()
			for i in range(-10, 11):
				pts.append(Vector3(i, 0, -10)); pts.append(Vector3(i, 0, 10))
				pts.append(Vector3(-10, 0, i)); pts.append(Vector3(10, 0, i))
				for k in range(4):
					cs.append(Color(1, 1, 1, .06))
			line_mesh(pts, cs, Color(gold, 1.0), root)
			# The city at night from above (TODO 445; the old rising tower strokes read as rain):
			# lit blocks between the streets, denser and brighter toward the centre, each split
			# into a few lots, with a scatter of single lights out in the suburbs.
			var tris := PackedVector3Array()
			var tc := PackedColorArray()
			var edge := PackedVector3Array()
			var ec := PackedColorArray()
			var lights: Array = []
			for gx in range(-10, 10):
				for gz in range(-10, 10):
					var c := Vector3(gx + .5, 0, gz + .5)
					var den: float = exp(-c.length_squared() / 34.0) + .16 * exp(-(c - Vector3(-5, 0, 3.2)).length_squared() / 5.0) + .16 * exp(-(c - Vector3(5.5, 0, -4)).length_squared() / 5.0)
					if rng.randf() > .14 + den * 1.0:
						continue
					var lots: int = 1 + int(den * 3.0 + rng.randf())
					for l in range(lots):
						var lx: float = rng.randf_range(.14, .5)
						var lz: float = rng.randf_range(.14, .5)
						var w0: float = rng.randf_range(.18, .86 - lx)
						var z0: float = rng.randf_range(.18, .86 - lz)
						var o := Vector3(gx + w0, 0, gz + z0)
						var q: Array = [o, o + Vector3(lx, 0, 0), o + Vector3(lx, 0, lz), o + Vector3(0, 0, lz)]
						var lit: float = clampf(.025 + den * .1 + rng.randf_range(-.015, .02), .015, .12)
						var warm := Color(1, .68 + .14 * rng.randf(), .38 + .22 * den, lit)
						for idx in [0, 1, 2, 0, 2, 3]:
							tris.append(q[idx]); tc.append(warm)
						if den > .45:
							for e in 4:
								edge.append(q[e]); edge.append(q[(e + 1) % 4])
								ec.append(Color(1, .86, .62, .22 * den)); ec.append(Color(1, .86, .62, .22 * den))
				if gx % 2 == 0:
					for k in range(6):
						var lp := Vector3(rng.randf_range(-9.6, 9.6), 0, rng.randf_range(-9.6, 9.6))
						lights.append([lp, rng.randf_range(.25, .7), .9])
			tri_mesh(tris, tc, Color(1, 1, 1, 1), root)
			line_mesh(edge, ec, Color(1, 1, 1, 1), root)
			points(root, lights, Color(1, .86, .6), .05)
			var river := PackedVector3Array()
			var rc := PackedColorArray()
			for k in range(40):
				var t0: float = -10.0 + k * .5
				river.append(Vector3(t0, 0, sin(t0 * .35) * 2.5 + 2.0)); river.append(Vector3(t0 + .5, 0, sin((t0 + .5) * .35) * 2.5 + 2.0))
				rc.append(Color(.7, .85, 1, .2)); rc.append(Color(.7, .85, 1, .2))
			line_mesh(river, rc, Color(1, 1, 1, 1), root)
			for d in [Vector3(0, 0, 0), Vector3(-5, 0, 3.2), Vector3(-1, 0, -6), Vector3(5.5, 0, -4), Vector3(-6, 0, -3), Vector3(7, 0, 5), Vector3(4, 0, 2.5), Vector3(8, 0, -1), Vector3(-8, 0, 6), Vector3(1, 0, 8)]:
				anchors.append(d + Vector3(0, .3, 0))
			anchors.append(Vector3(0, 3.5, 0))
		1:  # Earth and its orbits
			wire_globe(root, 1.1, .35)
			orbit(root, 1.5, .35, 0.0)
			orbit(root, 2.1, .35, deg_to_rad(51.6), .4)
			orbit(root, 2.8, .28, PI * .5, 1.2)
			orbit(root, 3.7, .28, deg_to_rad(55), 2.0)
			orbit(root, 5.1, .45)
			orbit(root, 8.6, .4, deg_to_rad(5.1), .8)
			var moon: Vector3 = on_orbit(8.6, 2.2, deg_to_rad(5.1), .8)
			body(root, moon, .3, Color(.55, .55, .53))
			var l1 := Vector3(-6.6, 0, 0)
			var l2 := Vector3(9.6, 0, 1.0)

			anchors = [on_orbit(1.5, 0.3), on_orbit(2.1, 1.7, deg_to_rad(51.6), .4), on_orbit(2.8, 3.0, PI * .5, 1.2), on_orbit(3.7, 4.3, deg_to_rad(55), 2.0), on_orbit(5.1, 5.4), l1, on_orbit(8.6, .9, deg_to_rad(5.1), .8), moon, l2, Vector3(5.5, .8, -5.5), Vector3(7.5, 1.5, 4.5)]
		2:  # the inner solar system (orbits spaced for reading, the belt pulled in)
			body(root, Vector3.ZERO, .55, Color(1, .82, .45), 4.5)
			var planets: Array = [[.39, .08, Color(.75, .7, .65), .2], [.72, .14, Color(.95, .85, .6), .03], [1.0, .15, Color(.5, .75, 1), 0.0], [1.52, .11, Color(1, .55, .35), .09]]
			var where: Array = []
			for i in range(planets.size()):
				var pl: Array = planets[i]
				var r: float = float(pl[0]) * 3.6 + .8
				orbit(root, r, .3, 0.0, 0.0, float(pl[3]))
				var p: Vector3 = on_orbit(r, 1.0 + i * 1.7, 0.0, 0.0, float(pl[3]))
				body(root, p, float(pl[1]), pl[2])
				where.append(p)
			var belt: Array = []
			for k in range(700):
				var t: float = rng.randf() * TAU
				var r2: float = rng.randf_range(8.2, 10.0)
				belt.append([Vector3(cos(t) * r2, rng.randf_range(-.25, .25), sin(t) * r2), rng.randf_range(.15, .55)])
			points(root, belt, Color(.9, .85, .75), .035)
			var neo: Array = []
			for k in range(40):
				var t2: float = rng.randf() * TAU
				neo.append([Vector3(cos(t2), 0, sin(t2)) * rng.randf_range(3.6, 5.8), .5])
			points(root, neo, Color(1, .7, .5), .05)
			var vesta: Vector3 = Vector3(cos(4.2), 0, sin(4.2)) * 8.6
			var ceres: Vector3 = Vector3(cos(5.4), 0, sin(5.4)) * 9.4
			body(root, vesta, .07, Color(.8, .78, .7))
			body(root, ceres, .09, Color(.8, .78, .7))
			anchors = [Vector3(0, .9, 0), where[0], where[1], where[2], Vector3(cos(3.5), 0, sin(3.5)) * 4.8, where[3], where[3] + Vector3(.35, .1, 0), Vector3(cos(.6), 0, sin(.6)) * 9.0, vesta, ceres, Vector3(cos(2.4), .5, sin(2.4)) * 9.6]
		3:  # the outer planets and the Kuiper belt
			body(root, Vector3.ZERO, .2, Color(1, .82, .45), 5.0)
			var giants: Array = [[2.8, .3, Color(.95, .8, .6)], [4.3, .26, Color(.95, .87, .65)], [6.2, .19, Color(.6, .9, .95)], [7.6, .18, Color(.45, .6, 1)]]
			var gw: Array = []
			for i in range(giants.size()):
				var gi: Array = giants[i]
				orbit(root, float(gi[0]), .18)
				var p: Vector3 = on_orbit(float(gi[0]), .5 + i * 1.6)
				body(root, p, float(gi[1]), gi[2])
				gw.append(p)
			var rp := PackedVector3Array()
			var rcs := PackedColorArray()
			for k in range(64):
				for rr in [.42, .5, .58]:
					rp.append(gw[1] + Basis(Vector3.RIGHT, .45) * Vector3(cos(k * TAU / 64.0) * rr, 0, sin(k * TAU / 64.0) * rr))
					rp.append(gw[1] + Basis(Vector3.RIGHT, .45) * Vector3(cos((k + 1) * TAU / 64.0) * rr, 0, sin((k + 1) * TAU / 64.0) * rr))
					rcs.append(Color(1, .9, .7, .5)); rcs.append(Color(1, .9, .7, .5))
			line_mesh(rp, rcs, Color(1, 1, 1, 1), root)
			var kb: Array = []
			for k in range(900):
				var t: float = rng.randf() * TAU
				var r2: float = rng.randf_range(8.3, 10.2)
				kb.append([Vector3(cos(t) * r2, rng.randf_range(-.5, .5), sin(t) * r2), rng.randf_range(.1, .45)])
			points(root, kb, Color(.75, .85, 1), .035)
			orbit(root, 9.0, .1, deg_to_rad(17), 1.9, .25, Color(1, .8, .7))
			var pluto: Vector3 = on_orbit(9.0, .8, deg_to_rad(17), 1.9, .25)
			body(root, pluto, .07, Color(1, .85, .75))
			var eris := Vector3(cos(3.9), 1.6, sin(3.9)) * 9.4
			body(root, eris, .07, Color(.95, .95, 1))
			anchors = [gw[0], gw[0] + Vector3(.45, .05, .1), gw[1], gw[1] + Vector3(-.5, .1, .3), gw[2], gw[3], gw[3] + Vector3(.3, .08, .2), pluto, Vector3(cos(2.0), 0, sin(2.0)) * 9.4, eris, Vector3(cos(5.0), .8, sin(5.0)) * 8.0]
		4:  # the heliosphere and the Oort cloud
			body(root, Vector3.ZERO, .08, Color(1, .82, .45), 6.0)
			var shock := PackedVector3Array()
			var shc := PackedColorArray()
			for lat in range(1, 9):
				for k in range(48):
					for kk in [k, k + 1]:
						var th: float = lat * PI / 9.0
						var ph: float = kk * TAU / 48.0
						var stretch: float = 1.0 + .35 * maxf(0.0, -cos(ph))  # the heliotail
						shock.append(Vector3(sin(th) * cos(ph) * 2.6 * stretch, cos(th) * 2.3, sin(th) * sin(ph) * 2.6))
						shc.append(Color(.7, .85, 1, .055))
			line_mesh(shock, shc, Color(1, 1, 1, 1), root)
			orbit(root, 3.1, .2, 0.0, 0.0, 0.0, Color(.7, .85, 1))
			var v1: Vector3 = radec(255, 12, 3.5)
			var v2: Vector3 = radec(300, -55, 3.25)
			glow(root, v1, Color(1, 1, 1, .9), .5)
			glow(root, v2, Color(1, 1, 1, .9), .5)
			orbit(root, 6.0, .14, deg_to_rad(12), .6, .85, Color(1, .75, .6))
			var sedna: Vector3 = on_orbit(6.0, .3, deg_to_rad(12), .6, .85)
			body(root, sedna, .06, Color(1, .6, .45))
			var hills: Array = []
			for k in range(900):
				var t: float = rng.randf() * TAU
				var r2: float = rng.randf_range(4.5, 7.0)
				hills.append([Vector3(cos(t) * r2, rng.randf_range(-.9, .9), sin(t) * r2), rng.randf_range(.08, .3)])
			points(root, hills, Color(.8, .9, 1), .035)
			var oort: Array = []
			for k in range(1400):
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
				oort.append([d * rng.randf_range(7.5, 10.0), rng.randf_range(.05, .25)])
			points(root, oort, Color(.85, .92, 1), .035)
			anchors = [Vector3(2.4, .6, 0), Vector3(-3.0, -.4, .6), v2, v1, Vector3(0, 0, 4.0), sedna, Vector3(cos(2.6), 0, sin(2.6)) * 5.6, Vector3(cos(4.4), .5, sin(4.4)) * 7.0, Vector3(cos(1.0), 3.0, sin(1.0)) * 8.0, Vector3(cos(5.6), -2.0, sin(5.6)) * 7.4, Vector3(0, 6.5, -4.5)]
		5:  # the nearest stars at their true bearings, with drop lines to the plane
			body(root, Vector3.ZERO, .12, Color(1, .82, .45), 4.0)
			var stars: Array = [[219.9, -60.8, 4.37, Color(1, .9, .7)], [269.5, 4.7, 5.96, Color(1, .6, .45)], [164.1, 7.0, 7.86, Color(1, .55, .4)], [165.8, 35.97, 8.31, Color(1, .65, .5)], [101.3, -16.7, 8.6, Color(.8, .9, 1)], [24.8, -17.95, 8.73, Color(1, .55, .45)], [282.5, -23.8, 9.69, Color(1, .6, .5)], [355.5, 44.2, 10.3, Color(1, .6, .5)], [53.2, -9.46, 10.5, Color(1, .8, .6)], [114.8, 5.2, 11.46, Color(1, .97, .9)]]
			var dp := PackedVector3Array()
			var dc := PackedColorArray()
			for k in range(1, 6):
				orbit(root, k * 1.9, .1)
			for st in stars:
				var p: Vector3 = radec(float(st[0]), float(st[1]), 1.6 + float(st[2]) * .72)
				body(root, p, .16 if float(st[2]) == 8.6 else .1, st[3], 4.0)
				dp.append(p); dp.append(Vector3(p.x, 0, p.z))
				dc.append(Color(1, 1, 1, .35)); dc.append(Color(1, 1, 1, .05))
				anchors.append(p)
			line_mesh(dp, dc, Color(gold, 1.0), root)
			anchors.append(Vector3(-3, 3.5, 6))
		6:  # the Milky Way: a barred spiral; the Sun on the Orion Spur; the Magellanic Clouds below
			var arms: Array = []
			for k in range(5200):
				var arm: int = k % 4
				var u: float = pow(rng.randf(), .7)
				var r2: float = 1.2 + u * 8.8
				var t: float = arm * PI * .5 + log(r2) * 2.6 + rng.randf_range(-.28, .28)
				arms.append([Vector3(cos(t) * r2, rng.randf_range(-.15, .15) * (1.0 - u * .6), sin(t) * r2), rng.randf_range(.12, .6) * (1.1 - u * .5)])
			points(root, arms, Color(1, .92, .78), .04)
			var bar: Array = []
			for k in range(700):
				bar.append([Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-.2, .2), rng.randf_range(-.45, .45)).rotated(Vector3.UP, .5), rng.randf_range(.3, .8)])
			points(root, bar, Color(1, .85, .6), .04)
			glow(root, Vector3.ZERO, Color(1, .85, .55, .7), 5.0)
			var sun := Vector3(cos(2.5), 0, sin(2.5)) * 6.4
			glow(root, sun, Color(1, .95, .7, .9), .6)
			var lmc := Vector3(4.0, -3.2, 6.8)
			var smc := Vector3(5.6, -3.6, 6.4)
			glow(root, lmc, Color(.85, .9, 1, .6), 1.6)
			glow(root, smc, Color(.85, .9, 1, .5), 1.1)
			var sgr := Vector3(-1.5, -1.8, 2.0)
			glow(root, sgr, Color(1, .9, .8, .35), 1.2)
			anchors = [sun, Vector3(cos(4.9), 0, sin(4.9)) * 7.6, Vector3(cos(1.2), 0, sin(1.2)) * 5.0, Vector3(cos(3.6), 0, sin(3.6)) * 4.4, Vector3(cos(0.2), 0, sin(0.2)) * 3.2, Vector3(1.2, .3, .6), Vector3(0, .4, 0), sgr, lmc, smc, Vector3(-6.5, 2.4, -5.5)]
		7:  # the Local Group out to Laniakea and the Great Attractor
			var gal: Array = []
			var groups: Array = [[Vector3.ZERO, .8, 40], [Vector3(-2.6, .4, 2.2), .6, 30], [Vector3(3.2, -.6, -1.6), .6, 30], [Vector3(-3.6, 1.0, -3.0), .6, 30], [Vector3(4.6, .5, 3.6), .7, 30], [Vector3(-5.2, -.4, 4.4), .9, 60], [Vector3(6.4, .2, -3.4), 1.6, 260], [Vector3(-1.0, -.6, -8.2), 1.4, 200]]
			for gr in groups:
				for k in range(int(gr[2])):
					gal.append([Vector3(gr[0]) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-.5, .5), rng.randf_range(-1, 1)) * float(gr[1]), rng.randf_range(.3, .9)])
			for k in range(1600):
				gal.append([Vector3(rng.randf_range(-10, 10), rng.randf_range(-2.5, 2.5), rng.randf_range(-10, 10)), rng.randf_range(.04, .2)])
			points(root, gal, Color(1, .95, .85), .045)
			var fl := PackedVector3Array()
			var fc := PackedColorArray()
			var ga := Vector3(-1.0, -.6, -8.2)
			for k in range(46):
				var p0 := Vector3(rng.randf_range(-10, 10), rng.randf_range(-1.5, 1.5), rng.randf_range(-10, 10))
				for j in range(10):
					var p1: Vector3 = p0.lerp(ga, .14)
					fl.append(p0); fl.append(p1)
					fc.append(Color(gold, .03 + .025 * j)); fc.append(Color(gold, .03 + .025 * j))
					p0 = p1
			line_mesh(fl, fc, Color(1, 1, 1, 1), root)
			glow(root, Vector3(.4, 0, .2), Color(1, .9, .7, .8), .7)
			glow(root, Vector3(-.5, .1, -.3), Color(.9, .9, 1, .8), .6)
			anchors = [Vector3(-.5, .1, -.3), Vector3(.6, .2, .5), Vector3.ZERO, Vector3(-2.6, .4, 2.2), Vector3(-3.6, 1.0, -3.0), Vector3(3.2, -.6, -1.6), Vector3(-5.2, -.4, 4.4), Vector3(6.4, .2, -3.4), ga, Vector3(8.0, 1.5, 6.0), Vector3(2.0, 3.0, -5.0)]
		8:  # the cosmic web inside the CMB sphere
			var nodes: Array = []
			while nodes.size() < 60:
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
				if d.length() <= 1.0:
					nodes.append(d * 9.0)
			var wp := PackedVector3Array()
			var wc := PackedColorArray()
			for i in range(nodes.size()):
				for j in range(i + 1, nodes.size()):
					if Vector3(nodes[i]).distance_to(nodes[j]) < 3.2:
						wp.append(nodes[i]); wp.append(nodes[j])
						wc.append(Color(1, .9, .7, .28)); wc.append(Color(1, .9, .7, .28))
			line_mesh(wp, wc, Color(1, 1, 1, 1), root)
			var dust: Array = []
			for nd in nodes:
				for k in range(14):
					dust.append([Vector3(nd) + Vector3(rng.randf_range(-.4, .4), rng.randf_range(-.4, .4), rng.randf_range(-.4, .4)), rng.randf_range(.2, .7)])
			points(root, dust, Color(1, .92, .8), .04)
			wire_globe(root, 10.0, .07)
			for i in range(8):
				anchors.append(nodes[(i * 7) % nodes.size()])
			anchors.append(Vector3(0, 9.8, 0))
			anchors.append(Vector3(9.9, 0, 0))
			anchors.append(Vector3(-4, 5, 5))
		9:  # the brane: our universe a sheet, others above and below
			for layer_i in range(-1, 2):
				var bp := PackedVector3Array()
				var bc := PackedColorArray()
				var yb: float = layer_i * 3.4
				var al: float = .32 if layer_i == 0 else .12
				for i in range(-10, 11):
					for j in range(-10, 10):
						bp.append(Vector3(i, yb + sin(i * .5 + j * .3) * .35, j)); bp.append(Vector3(i, yb + sin(i * .5 + (j + 1) * .3) * .35, j + 1))
						bp.append(Vector3(j, yb + sin(j * .5 + i * .3) * .35, i)); bp.append(Vector3(j + 1, yb + sin((j + 1) * .5 + i * .3) * .35, i))
						for k in range(4):
							bc.append(Color(1, 1, 1, al))
				line_mesh(bp, bc, Color(gold if layer_i == 0 else white, 1.0), root)
			anchors = [Vector3(0, .3, 0), Vector3(4, .5, -3), Vector3(-2, 1.7, 2), Vector3(5, 1.0, 5), Vector3(-3, 3.6, -4), Vector3(3, -3.2, 4), Vector3(-6, -1.7, -1), Vector3(7, 2.0, -6), Vector3(-7, .6, 6), Vector3(1, 2.6, 8), Vector3(0, 5.5, 0)]
	# The places: a marker on each, coloured by its state every frame.
	var markers: Array = []
	for i in range(anchors.size()):
		markers.append(glow(root, anchors[i], Color(ACCENT, .9), .32 if i < 10 else .5))
	return {"root": root, "mats": cur_mats, "anchors": anchors, "markers": markers}

func build() -> void:
	container = SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.003, .003, .006)
	env.glow_enabled = true
	env.glow_intensity = .85
	env.glow_bloom = .1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(1, 1.0)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(5, .5)
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)
	cam = Camera3D.new()
	cam.fov = 46.0
	cam.near = .05
	cam.far = 2000.0
	view.add_child(cam)
	world = Node3D.new()
	view.add_child(world)
	# Far field: faint stars all round, never scaled (the sky behind every layer).
	cur_mats = []
	var sky: Array = []
	rng.seed = 991
	for i in range(480):
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		sky.append([d * rng.randf_range(400.0, 900.0), rng.randf_range(.08, .3), 3.0])
	var sky_root := Node3D.new()
	world.add_child(sky_root)
	points(sky_root, sky, Color(1, .97, .92), .6)
	for s in range(shown()):
		layers.append(build_layer(s))
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	overlay.draw.connect(draw_overlay)
	if game.has_method("toggle_auto_push"):  # the expedition's chart (run_map.gd) has no auto-push
		push_switch = Button.new()
		push_switch.focus_mode = Control.FOCUS_NONE
		push_switch.add_theme_font_override("font", game.font)
		add_child(push_switch)
		game.bar_style(push_switch, false)
		push_switch.pressed.connect(func(): game.toggle_auto_push())

func zone_state(s: int, w: int) -> String:
	if s == int(sim.stage) and ((w == int(sim.wave) and sim.mode != "boss") or (w == 11 and sim.mode == "boss")):
		return "here"
	if s < int(sim.home()):
		return "held"
	if s == int(sim.home()) and w <= int(sim.zone_max.get(str(s), 0)):
		return "held"
	if sim.zone_open(s, w):
		return "open"
	return "locked"

func close() -> void:
	# Leaving: the camera dives into the place the core stands, then a gold-white bloom hands
	# back to the battle.
	if leaving < 0.0:
		leaving = 0.0
		goal_zoom = float(sim.stage) - .8
		game.audio.sfx("upgrade", -12.0, .7, true)

func here_index() -> int:
	return 10 if sim.mode == "boss" else clampi(int(sim.wave) - 1, 0, 9)

static func ease_out(x: float) -> float:
	var k: float = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)

func layer_fade(s: int) -> float:
	# A narrower cross-fade: the outgoing scale leaves before the next fills in (no tangle).
	# Sharp, with a faint ghost of the neighbour while between scales (never a blank gap).
	var d: float = absf(zoom - s)
	return maxf(clampf(1.0 - (d - .3) / .2, 0.0, 1.0), .42 * clampf(1.0 - d, 0.0, 1.0) * clampf(d * 4.0, 0.0, 1.0))

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	clock += delta
	if is_instance_valid(push_switch):
		push_switch.visible = is_instance_valid(game.push_button) and game.push_button.visible and leaving < 0.0 and clock > .5
		push_switch.text = game.push_button.text if is_instance_valid(game.push_button) else ""
		push_switch.add_theme_font_size_override("font_size", 15)
		push_switch.size = Vector2(maxf(150.0, game.font.get_string_size(push_switch.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 36.0), 40)
		push_switch.position = Vector2(size.x - 56.0 - push_switch.size.x, 130.0)
	if leaving >= 0.0:
		leaving += delta
		if leaving >= CLOSE:
			game.close_zone_map()
			return
	var k: float = 1.0 - exp(-delta * (2.2 if clock < 1.2 else 5.0))
	zoom = lerpf(zoom, goal_zoom, k)
	if not dragging:
		goal_yaw += delta * .035
	yaw = lerp_angle(yaw, goal_yaw, k)
	pitch = lerpf(pitch, goal_pitch, k)
	cam.position = Vector3(cos(pitch) * cos(yaw), sin(pitch), cos(pitch) * sin(yaw)) * 24.0
	cam.look_at(Vector3.ZERO, Vector3.UP)
	var out: float = ease_out(leaving / CLOSE) if leaving >= 0.0 else 0.0
	container.modulate.a = (1.0 - smoothstep(.75, 1.0, out)) * ease_out(clock / .25)
	if leaving >= 0.0 and int(sim.stage) < layers.size():
		# Slide the core's place to the centre while zooming into it.
		var L0: Dictionary = layers[int(sim.stage)]
		var local: Vector3 = Vector3(L0.anchors[here_index()]) * (L0.root as Node3D).scale.x
		world.position = world.position.lerp(-local, 1.0 - exp(-delta * 9.0))
	var f: int = focus()
	for s in range(layers.size()):
		var L: Dictionary = layers[s]
		var fade: float = layer_fade(s)
		var root: Node3D = L.root
		root.visible = fade > .002
		if not root.visible:
			continue
		root.scale = Vector3.ONE * pow(R, s - zoom)
		for pair in L.mats:
			var mt: StandardMaterial3D = pair[0]
			mt.albedo_color.a = float(pair[1]) * fade
		for i in range(L.markers.size()):
			var mk: MeshInstance3D = L.markers[i]
			var st: String = zone_state(s, i + 1)
			# Gold only for the core's place and the next zone; held places a quiet white.
			var col: Color = ACCENT if st in ["here", "open"] else (INK if st == "held" else DIM)
			var hot: float = ease_hover("z%d_%d" % [s, i], s == f and i == hover_zone, delta)
			var br: float = (.5 + .5 * sin(clock * 3.2)) if st == "open" else 0.0
			var a: float = (1.0 if st == "here" else (.3 if st == "held" else (.55 + .35 * br if st == "open" else .07))) * fade
			(mk.material_override as StandardMaterial3D).albedo_color = Color(col, a)
			var base_s: float = 1.0 if st in ["here", "open"] else (.5 if st == "held" else .35)
			mk.scale = Vector3.ONE * (base_s + .8 * hot + .5 * br + (.35 * sin(clock * 4.0) if st == "here" else 0.0))
	pick()
	overlay.queue_redraw()

func ease_hover(key: String, on: bool, delta: float) -> float:
	var v: float = move_toward(float(hover_t.get(key, 0.0)), 1.0 if on else 0.0, delta * 6.0)
	hover_t[key] = v
	return v * v * (3.0 - 2.0 * v)

func anchor_world(s: int, i: int) -> Vector3:
	var L: Dictionary = layers[s]
	return (L.root as Node3D).global_transform * Vector3(L.anchors[i])

func pick(at: Vector2 = Vector2(-1, -1)) -> void:
	hover_zone = -1
	# A press only becomes a drag once the mouse has moved: until then the place under it stays
	# picked, so a plain click lands (it used to clear on press and every click missed).
	if leaving >= 0.0 or clock < .9 or (dragging and drag_moved >= 6.0) or absf(zoom - roundf(zoom)) > .2:
		return
	var f: int = focus()
	var mpos: Vector2 = at if at.x >= 0.0 else get_local_mouse_position()
	var best: float = 26.0
	for i in range(layers[f].anchors.size()):
		var p: Vector3 = anchor_world(f, i)
		if cam.is_position_behind(p):
			continue
		var d: float = cam.unproject_position(p).distance_to(mpos)
		if d < best:
			best = d
			hover_zone = i

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and dragging:
		goal_yaw += event.relative.x * .006
		goal_pitch = clampf(goal_pitch + event.relative.y * .004, .15, 1.3)  # vertical drag inverted (user 11-29)
		drag_moved += event.relative.length()
		accept_event()
		return
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		goal_zoom = minf(float(shown() - 1), goal_zoom + .25)   # down: out to a bigger scale (user 11-29, second ask)
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		goal_zoom = maxf(0.0, goal_zoom - .25)                  # up: in to a smaller scale
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		close()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging = true
			drag_moved = 0.0
		else:
			dragging = false
			if drag_moved < 6.0:
				pick(event.position)
				click()
	accept_event()

func click() -> void:
	if hover_zone < 0:
		goal_zoom = roundf(zoom)   # settle on the nearest whole scale
		return
	var f: int = focus()
	if sim.zone_open(f, hover_zone + 1):
		game.zone_travel(f, hover_zone + 1)
	else:
		game.audio.ui("ui_deny")

func place_name(s: int, i: int) -> String:
	if i >= 10:
		return TranslationServer.translate(str(sim.catalog.stages[s].boss_title))
	return game.words(str(PLACES[s][i][0]), str(PLACES[s][i][1]))

func draw_overlay() -> void:
	var font: Font = game.font
	var w: float = size.x
	var h: float = size.y
	var out: float = ease_out(leaving / CLOSE) if leaving >= 0.0 else 0.0
	var a0: float = ease_out((clock - .5) / .5) * (1.0 - clampf(out * 2.5, 0.0, 1.0))
	if clock < .5:
		# The opening: the map comes out of a point of light where the core was.
		var ib: float = 1.0 - clock / .5
		overlay.draw_texture_rect(field.GlowTexture, Rect2(Vector2(w, h) * .5 - Vector2.ONE * w * (.15 + .6 * (1.0 - ib)), Vector2.ONE * w * (.3 + 1.2 * (1.0 - ib))), false, Color(1, .92, .75, .85 * ib * ib))
	if leaving >= 0.0:
		# The hand-back: a bloom swells from the centre and clears into the battle.
		var bloom: float = smoothstep(.45, .85, out) * (1.0 - smoothstep(.9, 1.0, out))
		overlay.draw_texture_rect(field.GlowTexture, Rect2(Vector2(w, h) * .5 - Vector2.ONE * w * .7, Vector2.ONE * w * 1.4), false, Color(1, .92, .75, .9 * bloom))
	var f: int = focus()
	var settle: float = clampf(1.0 - absf(zoom - f) / .3, 0.0, 1.0) * a0
	var english: bool = TranslationServer.get_locale().begins_with("en")
	# NASA-style labels on the scale in view: a short leader, the name, its wave, the English small.
	# Placed in screen space: each tries four corners round its point and takes the first that
	# overlaps no label already placed; the important ones go first (here, next, hovered, held),
	# and one that finds no room keeps only its marker (style review: labels piled up).
	if settle > 0.0:
		var order: Array = []
		for i in range(layers[f].anchors.size()):
			var p3: Vector3 = anchor_world(f, i)
			if cam.is_position_behind(p3):
				continue
			var sp: Vector2 = cam.unproject_position(p3)
			if sp.x < -50 or sp.x > w + 50 or sp.y < -50 or sp.y > h + 50:
				continue
			var st: String = zone_state(f, i + 1)
			var pri: int = {"here": 0, "open": 1, "held": 3, "locked": 4}[st]
			if i == hover_zone:
				pri = -1
			order.append([pri, i, sp, st])
		order.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
		var taken: Array = []
		for item in order:
			var i: int = item[1]
			var sp: Vector2 = item[2]
			var st: String = item[3]
			var hot: float = float(hover_t.get("z%d_%d" % [f, i], 0.0))
			# Hierarchy: gold only for where the core is and the next zone; held places in white.
			var key_label: bool = st in ["here", "open"] or i == hover_zone
			var col: Color = ACCENT if st in ["here", "open"] else (INK if st == "held" else DIM)
			var pname: String = place_name(f, i)
			var sub: String = "" if (i >= 10 or english or not key_label) else str(PLACES[f][i][1]).to_upper()
			var tag: String = (game.words("巨型威胁", "COLOSSUS") if i >= 10 else game.words("第 %d 波", "WAVE %d") % (i + 1)) if key_label else ""
			var fs: int = 15 + int(3.0 * hot)
			var nw: float = font.get_string_size(pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tw: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var bw: float = maxf(nw + 8.0 + tw, font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
			var bh: float = 34.0 if sub != "" else 20.0
			if st == "here":
				bh += 14.0
			var placed: bool = false
			var box := Rect2()
			var lp := Vector2.ZERO
			for off in [Vector2(18, -18), Vector2(-18, -18), Vector2(18, 26), Vector2(-18, 26)]:
				var anchor: Vector2 = sp + off
				var x0: float = anchor.x if off.x > 0.0 else anchor.x - bw
				box = Rect2(Vector2(x0, anchor.y - 16.0), Vector2(bw, bh)).grow(3.0)
				var clash: bool = false
				for r in taken:
					if Rect2(r).intersects(box):
						clash = true
						break
				if not clash:
					placed = true
					lp = Vector2(x0, anchor.y)
					break
			if not placed:
				continue
			# Crowded scales: past the sixth, only the hovered one and the key ones get words.
			if taken.size() >= 4 and not (st in ["here", "open"] or i == hover_zone):
				continue
			taken.append(box)
			var halo := Color(0, 0, 0, .75 * settle)
			var lead_to: Vector2 = Vector2(lp.x - 3.0 if lp.x > sp.x else lp.x + bw + 3.0, lp.y + 3.0)
			overlay.draw_line(sp + (lead_to - sp).normalized() * 6.0, lead_to, Color(col, (.45 + .5 * hot) * settle), 1.0, true)
			overlay.draw_string_outline(font, lp + Vector2(0, -2), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, halo)
			overlay.draw_string(font, lp + Vector2(0, -2), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, (.8 + .2 * hot) * settle))
			overlay.draw_string_outline(font, lp + Vector2(nw + 8.0, -2), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 5, halo)
			overlay.draw_string(font, lp + Vector2(nw + 8.0, -2), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(col, .65 * settle))
			if sub != "":
				overlay.draw_string_outline(font, lp + Vector2(0, 13), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 5, halo)
				overlay.draw_string(font, lp + Vector2(0, 13), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, .7 * settle * (.8 + .2 * hot)))
			if st == "here":
				overlay.draw_string_outline(font, lp + Vector2(0, 28 if sub != "" else 15), game.words("防线在此", "YOU ARE HERE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, halo)
				overlay.draw_string(font, lp + Vector2(0, 28 if sub != "" else 15), game.words("防线在此", "YOU ARE HERE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ACCENT, .95 * settle))
	# The first-time guide: the next open zone ringed, and the two things to know.
	if guide and settle > 0.0:
		for i in range(layers[f].anchors.size()):
			if zone_state(f, i + 1) != "open":
				continue
			var gp: Vector3 = anchor_world(f, i)
			if cam.is_position_behind(gp):
				continue
			var gs: Vector2 = cam.unproject_position(gp)
			var gq: float = fmod(clock * .9, 1.0)
			overlay.draw_arc(gs, 26.0 + 3.0 * sin(clock * 3.4), 0, TAU, 48, Color(ACCENT, .9 * settle), 2.0, true)
			overlay.draw_arc(gs, 26.0 + 40.0 * gq, 0, TAU, 48, Color(ACCENT, .7 * (1.0 - gq) * settle), 1.5, true)
			var gt: String = game.words("点这里跃迁到下一个区域", "Click here to jump to the next zone")
			var gw: float = font.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			overlay.draw_string_outline(font, gs + Vector2(-gw * .5, 58.0), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 8, Color(0, 0, 0, .85 * settle))
			overlay.draw_string(font, gs + Vector2(-gw * .5, 58.0), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(ACCENT, settle))
			break
	# Title, the scale in view and its span, the hint, the scale ladder, the hovered place.
	var title: String = TranslationServer.translate(str(sim.catalog.stages[f].title))
	overlay.draw_string(font, Vector2(70, 92), game.words("区域星图", "ZONE CHART"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(INK, .9 * a0))
	overlay.draw_string(font, Vector2(70, 122), game.words("滚轮向下去更大的尺度、向上回更小的 · 拖动旋转 · 点击区域跃迁", "Wheel down for a bigger scale, up for a smaller · drag to turn · click a place to jump"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, .6 * a0))
	if game.farm_hint:
		# TODO 429, after the first breach: how going back works.
		var fh: String = game.words("打不过时：点一个守过的区域回去刷钱 · 同一区域 40 秒内速通会叠熟练，每层赏金 +5%", "When you can't hold: click a zone you held to farm it · fast clears (under 40 s) in one zone stack mastery, +5% bounty each")
		overlay.draw_string_outline(font, Vector2(70, 152), fh, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0, 0, 0, .8 * a0))
		overlay.draw_string(font, Vector2(70, 152), fh, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ACCENT, (.75 + .25 * sin(clock * 3.0)) * a0))
	var head: String = "%02d  %s" % [f + 1, title]
	var hw: float = font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	overlay.draw_string(font, Vector2(w - 70.0 - hw, 92), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(ACCENT if f <= int(sim.home()) else DIM, a0))
	var span: String = game.words("视野跨度 ", "Field of view ") + game.words(str(SPANS[f][0]), str(SPANS[f][1]))
	var sw: float = font.get_string_size(span, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	overlay.draw_string(font, Vector2(w - 70.0 - sw, 116), span, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, .55 * a0))
	for s in range(shown()):
		var y: float = h * .5 + (s - (shown() - 1) * .5) * 26.0
		var on: float = clampf(1.0 - absf(zoom - s), 0.0, 1.0)
		var col2: Color = ACCENT if s <= int(sim.home()) else DIM
		if on > .5:
			overlay.draw_texture_rect(field.GlowTexture, Rect2(Vector2(w - 82.0, y - 16.0), Vector2(56.0, 32.0)), false, Color(1, .85, .5, .35 * on * a0))
		overlay.draw_line(Vector2(w - 62.0 - 12.0 * on, y), Vector2(w - 44.0, y), Color(ACCENT if on > .5 else col2, (.6 + .4 * on) * a0), 2.0 + on, true)
		if on > .5:
			var tt: String = TranslationServer.translate(str(sim.catalog.stages[s].title))
			var tw: float = font.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			overlay.draw_string(font, Vector2(w - 78.0 - tw, y + 5.0), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(col2, on * a0))
	if hover_zone >= 0:
		var st2: String = zone_state(f, hover_zone + 1)
		var tag2: String = {"here": game.words("防线在此", "You are here"), "held": game.words("已守住 · 点击跃迁", "Held · click to jump"), "open": game.words("下一个区域 · 点击跃迁", "Next zone · click to jump"), "locked": game.words("未开放", "Not open yet")}[st2]
		if f != int(sim.stage) and st2 in ["held", "open"]:
			tag2 = game.words("跨尺度跃迁 · 点击前往", "Cross-scale jump · click to go")
		var line: String = "%s · %s    %s" % [title, place_name(f, hover_zone), tag2]
		var lw: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		overlay.draw_string(font, Vector2(w * .5 - lw * .5, h - 70.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(ACCENT if st2 in ["held", "open"] else INK, a0))
