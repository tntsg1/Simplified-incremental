extends RefCounted
# Expedition (TODO 492, the user's pick b): each fleet's flagship in 3D on its 出征准备 card, made the way the
# packs' crystals are (run_pack_3d.gd): procedural meshes and our own shaders in a SubViewport. Five silhouettes
# that tell the fleets apart at a glance: a balanced three-turret frigate (standard), a lance — one great gun
# through the whole hull (slim), a smuggler's freighter under stacked containers with a pack crystal at its side
# (market), a carrier with the moon orbiting ahead of its bow (celestial), a hull wrapped in layer on layer of
# scrap plates with growth rings round it (snowball). Cold white and graphite metal in clear panels, a cold rim,
# gold only where something burns (muzzles, engines, window lines, the orbit ring). Black, no frames.
const Pack3D = preload("res://scripts/run/run_pack_3d.gd")
const D = preload("res://scripts/run/run_data.gd")

# (linear albedo: the screen's sRGB lifts the dark end, so the graphite is kept very low)
const GRAPHITE := Color(.045, .05, .06)
const STEEL := Color(.12, .13, .15)
const WHITE := Color(.62, .64, .68)
const DARK := Color(.022, .024, .028)

# --- building: flat faces, each with its outward normal and a tint ---

static func mesh_new() -> Dictionary:
	# faces (v, n, c) and the panel edges drawn over them as fine cold lines (e)
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "e": PackedVector3Array()}

static func edge(m: Dictionary, a: Vector3, b: Vector3, ctr: Vector3) -> void:
	# a hair outside the face, so the line sits on it without flicker
	m.e.append_array([ctr + (a - ctr) * 1.006, ctr + (b - ctr) * 1.006])

static func tri(m: Dictionary, a: Vector3, b: Vector3, c: Vector3, inner: Vector3, col: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length() < 1e-9:
		return
	n = n.normalized()
	var fc: Vector3 = (a + b + c) / 3.0
	# (Godot's front faces wind clockwise: the cross product of a front face points in, its normal out)
	if n.dot(fc - inner) > 0.0:
		m.v.append_array([a, c, b])
	else:
		m.v.append_array([a, b, c])
		n = -n
	m.n.append_array([n, n, n])
	m.c.append_array([col, col, col])

static func quad(m: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inner: Vector3, col: Color) -> void:
	tri(m, a, b, c, inner, col)
	tri(m, a, c, d, inner, col)

static func box(m: Dictionary, center: Vector3, size: Vector3, col: Color, yaw: float = 0.0, roll: float = 0.0) -> void:
	var h: Vector3 = size * .5
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, roll)
	var p: Array = []
	for i in 8:
		var o := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
		p.append(center + basis * o)
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		quad(m, p[f[0]], p[f[1]], p[f[2]], p[f[3]], center, col)
	for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
		edge(m, p[e[0]], p[e[1]], center)

static func cyl(m: Dictionary, a: Vector3, b: Vector3, ra: float, rb: float, sides: int, col: Color, caps: bool = true) -> void:
	var axis: Vector3 = (b - a).normalized()
	var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized()
	var w: Vector3 = axis.cross(u).normalized()
	var mid: Vector3 = (a + b) * .5
	var ring_a: Array = []
	var ring_b: Array = []
	for i in sides:
		var th: float = TAU * i / sides
		var d: Vector3 = u * cos(th) + w * sin(th)
		ring_a.append(a + d * ra)
		ring_b.append(b + d * rb)
	for i in sides:
		var j: int = (i + 1) % sides
		quad(m, ring_a[i], ring_a[j], ring_b[j], ring_b[i], mid, col)
		edge(m, ring_a[i], ring_a[j], mid)
		edge(m, ring_b[i], ring_b[j], mid)
	if caps:
		for i in sides:
			var j: int = (i + 1) % sides
			if ra > 0.0:
				tri(m, a, ring_a[i], ring_a[j], mid, col)
			if rb > 0.0:
				tri(m, b, ring_b[j], ring_b[i], mid, col)

static func hull(m: Dictionary, sections: Array, col: Color, deck_col: Color = Color(0, 0, 0, 0)) -> void:
	# a hull from cross-sections along x: [x, half width, top, bottom]; eight points round each (a faceted
	# hull: deck, shoulders, sides, bilge, keel), joined into panels, closed at both ends
	var rings: Array = []
	var inner := Vector3.ZERO
	for s in sections:
		var x: float = s[0]
		var w: float = s[1]
		var top: float = s[2]
		var bot: float = s[3]
		var mid: float = lerpf(bot, top, .55)
		var r: Array = [Vector3(x, top, -w * .72), Vector3(x, top, w * .72), Vector3(x, lerpf(mid, top, .55), w), Vector3(x, mid, w),
			Vector3(x, lerpf(bot, mid, .45), w * .82), Vector3(x, bot, w * .38), Vector3(x, bot, -w * .38), Vector3(x, lerpf(bot, mid, .45), -w * .82),
			Vector3(x, mid, -w), Vector3(x, lerpf(mid, top, .55), -w)]
		rings.append(r)
		for p in r:
			inner += p
	inner /= float(rings.size() * 10)
	inner.y = lerpf(sections[0][3], sections[0][2], .5)
	for k in range(rings.size() - 1):
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		for i in 10:
			var j: int = (i + 1) % 10
			var c: Color = deck_col if (i == 0 and deck_col.a > 0.0) else col
			quad(m, a[i], a[j], b[j], b[i], inner, c)
			edge(m, a[i], b[i], inner)
	for r in rings:
		for i in 10:
			edge(m, r[i], r[(i + 1) % 10], inner)
	for e in [rings[0], rings[rings.size() - 1]]:
		var ctr := Vector3.ZERO
		for p in e:
			ctr += p
		ctr /= 10.0
		for i in 10:
			tri(m, ctr, e[i], e[(i + 1) % 10], inner, col)

static func line_mesh(lines: PackedVector3Array) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = lines
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return am

static func array_mesh(m: Dictionary) -> ArrayMesh:
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = m.v
	arr[Mesh.ARRAY_NORMAL] = m.n
	arr[Mesh.ARRAY_COLOR] = m.c
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

# --- the materials ---

const HULL := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform float lit = 1.0;
varying vec3 mp;
varying vec3 mn;
void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}
float rnd(vec3 v) {
	return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void fragment() {
	// metal in panels: each panel a touch lighter or darker, fine seams between them, a cold rim at the edge
	vec3 base = COLOR.rgb;
	float id = rnd(floor(mp * vec3(3.0, 4.0, 3.0)) + floor(mn * 2.0 + .5));
	base *= .84 + .26 * id;
	vec3 g = abs(fract(mp * vec3(3.4, 5.0, 3.4)) - .5);
	float seam = smoothstep(.465, .5, max(g.x, g.z));
	base *= 1.0 - .4 * seam;
	// each face shaded, not flat: lighter toward the top of the ship, and the studio's soft boxes reflected
	// in it as cold bands that slide over the plates as the ship turns
	base *= mix(.55, 1.18, smoothstep(-.45, .55, mp.y));
	ALBEDO = base * lit;
	METALLIC = .35;
	ROUGHNESS = .42 + .2 * id;
	SPECULAR = .5 * lit;
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	vec3 r = reflect(-v, n);
	float band = pow(max(dot(r, normalize(vec3(-.55, .6, .58))), 0.0), 14.0) + .6 * pow(max(dot(r, normalize(vec3(.6, .35, .7))), 0.0), 22.0);
	float sheen = smoothstep(.08, 0.0, abs(dot(VERTEX.xy, normalize(vec2(1.0, 1.6))) - .1));
	EMISSION = (vec3(.7, .82, 1.0) * (f * .55 + band * .22 + sheen * .05)) * lit * (.6 + .4 * id);
}
"""
const EDGE := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float lit = 1.0;
void fragment() {
	ALBEDO = vec3(.62, .7, .82) * .17 * lit;
}
"""
const GLOW := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 gold = vec3(1.0, .76, .28);
uniform float power = 1.5;
uniform float lit = 1.0;
void fragment() {
	ALBEDO = gold * power * lit;
}
"""

static var shaders: Dictionary = {}   # code -> Shader (one compile a session: a new ship never stalls a frame)

static func mat(code: String) -> ShaderMaterial:
	if not shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = shaders[code]
	return m

# --- the five flagships (length along x, the bow at +x) ---

static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "flagship"
	root.set_meta("id", id)
	var ship := Node3D.new()
	ship.name = "ship"
	root.add_child(ship)
	var m: Dictionary = mesh_new()   # the metal
	var g: Dictionary = mesh_new()   # what burns
	var engines: Array = []
	match id:
		"standard":
			# a balanced frigate: two big twin turrets forward, one aft, a stepped bridge between, a lit window line
			hull(m, [[-1.5, .34, .18, -.28], [-1.1, .44, .28, -.36], [.35, .46, .28, -.36], [1.15, .32, .22, -.24], [1.62, .06, .12, -.06]], GRAPHITE, STEEL)
			box(m, Vector3(-.2, .44, 0), Vector3(.62, .32, .5), STEEL)
			box(m, Vector3(-.26, .68, 0), Vector3(.42, .18, .42), WHITE)
			box(m, Vector3(-.3, .84, 0), Vector3(.22, .12, .3), STEEL)
			cyl(m, Vector3(-.3, .9, 0), Vector3(-.3, 1.12, 0), .018, .01, 5, WHITE)
			for tp in [[1.0, .3, 1.0], [.48, .38, 1.0], [-1.0, .32, -1.0]]:
				var c := Vector3(tp[0], tp[1] + .06, 0)
				var dir: float = tp[2]
				cyl(m, c + Vector3(0, -.08, 0), c + Vector3(0, .07, 0), .29, .26, 12, STEEL)
				box(m, c + Vector3(-.04 * dir, .17, 0), Vector3(.44, .21, .38), WHITE)
				for side in [-.09, .09]:
					cyl(m, c + Vector3(.14 * dir, .18, side), c + Vector3(.76 * dir, .2, side), .062, .05, 8, STEEL)
					cyl(g, c + Vector3(.76 * dir, .2, side), c + Vector3(.8 * dir, .2, side), .055, .055, 8, Color.WHITE)
			for side in [-1.0, 1.0]:
				box(g, Vector3(-.26, .7, .212 * side), Vector3(.34, .035, .006), Color.WHITE)
				box(g, Vector3(.1, .08, .455 * side), Vector3(1.6, .018, .006), Color.WHITE)
				box(m, Vector3(-.05, -.05, .45 * side), Vector3(2.5, .055, .012), WHITE)   # (the bright waist line)
			for z in [-.2, .2]:
				cyl(m, Vector3(-1.72, -.04, z), Vector3(-1.36, -.04, z), .14, .17, 12, STEEL)
				engines.append(Vector3(-1.74, -.04, z))
		"slim":
			# the lance: one great gun from stern to past the bow, the narrow hull clamped round it, energy rings
			ship.position.x = -.12
			ship.scale = Vector3.ONE * .86   # (the longest of the five: kept inside its card at every turn)
			hull(m, [[-1.2, .16, .12, -.18], [-.8, .24, .18, -.26], [.3, .2, .16, -.22], [.8, .1, .1, -.12]], GRAPHITE, STEEL)
			cyl(m, Vector3(-1.9, .2, 0), Vector3(2.25, .2, 0), .16, .11, 14, STEEL)
			for x in [-1.2, -.5, .2]:
				for k in 6:
					var ang: float = TAU * k / 6.0
					box(m, Vector3(x, .2 + cos(ang) * .24, sin(ang) * .24), Vector3(.18, .04, .1), WHITE, 0.0, ang)
			cyl(m, Vector3(2.25, .2, 0), Vector3(2.42, .2, 0), .15, .18, 14, WHITE)
			cyl(g, Vector3(2.42, .2, 0), Vector3(2.45, .2, 0), .14, .14, 14, Color.WHITE)
			cyl(m, Vector3(-2.1, .2, 0), Vector3(-1.9, .2, 0), .22, .2, 14, STEEL)
			for i in 3:
				var rx: float = .9 + i * .45
				var rr := MeshInstance3D.new()
				var tmr := TorusMesh.new()
				var br: float = .16 - .05 * (rx + 1.9) / 4.15   # (the barrel's radius there)
				tmr.inner_radius = br - .005
				tmr.outer_radius = br + .045
				tmr.rings = 32
				rr.mesh = tmr
				rr.rotation = Vector3(0, 0, PI * .5)
				rr.position = Vector3(rx, .2, 0)
				rr.material_override = mat(GLOW)
				rr.set_meta("glow", true)
				ship.add_child(rr)
			box(m, Vector3(-.5, .44, 0), Vector3(.34, .16, .2), WHITE)
			box(g, Vector3(-.5, .45, .101), Vector3(.2, .028, .004), Color.WHITE)
			for side in [-1.0, 1.0]:
				box(m, Vector3(-.9, -.08, .3 * side), Vector3(.6, .04, .32), STEEL, 0.0, .3 * side)
			cyl(m, Vector3(-1.42, -.02, 0), Vector3(-1.18, -.02, 0), .14, .17, 10, STEEL)
			engines.append(Vector3(-1.44, -.02, 0))
			engines.append(Vector3(2.47, .2, 0))   # (the muzzle burns like an engine)
		"market":
			# the smuggler: a blunt hull under ribbed containers of every shade (a few trimmed in gold), a pack
			# crystal slung on cables at the starboard side
			hull(m, [[-1.35, .44, .12, -.3], [-.9, .52, .18, -.36], [.7, .52, .18, -.36], [1.25, .36, .12, -.24], [1.5, .12, .02, -.1]], DARK, STEEL)
			var tints := [WHITE, GRAPHITE, STEEL.lerp(WHITE, .45), Color(.08, .1, .16)]
			var k := 0
			for x in [-.92, -.46, 0.0, .46]:
				for z in [-.22, .22]:
					var hgt: float = .28 + .12 * ((k * 7) % 3)
					var ctr := Vector3(x, .18 + hgt * .5, z)
					box(m, ctr, Vector3(.44, hgt, .43), tints[k % 4])
					for rib in 5:
						box(m, ctr + Vector3(-.16 + rib * .08, 0, .205 * signf(z)), Vector3(.025, hgt * .9, .012), tints[(k + 1) % 4])
					if k % 3 == 1:
						box(g, ctr + Vector3(0, hgt * .5 + .005, 0), Vector3(.42, .012, .4), Color.WHITE)
					if (k % 3) == 0:
						box(m, ctr + Vector3(0, hgt * .5 + .1, 0), Vector3(.38, .2, .36), tints[(k + 2) % 4])
					k += 1
			box(m, Vector3(.98, .36, 0), Vector3(.32, .36, .42), WHITE)
			for side in [-1.0, 1.0]:
				box(g, Vector3(.98, .44, .212 * side), Vector3(.22, .03, .004), Color.WHITE)
			for z in [-.28, 0.0, .28]:
				cyl(m, Vector3(-1.55, -.06, z), Vector3(-1.3, -.06, z), .11, .13, 10, STEEL)
				engines.append(Vector3(-1.57, -.06, z))
			# a boom out over the side, two cables, the crystal hanging from them clear of the hull
			for bx in [-.32, .12]:
				box(m, Vector3(bx, .5, .82), Vector3(.07, .06, .64), STEEL)
				box(m, Vector3(bx, .36, .56), Vector3(.06, .3, .06), STEEL)
				cyl(m, Vector3(bx, .47, 1.1), Vector3(-.1 + (bx + .1) * .35, .26, 1.12), .024, .024, 6, WHITE)
			var crys: Node3D = Pack3D.build("module")
			crys.name = "crystal"
			crys.scale = Vector3.ONE * .58
			crys.position = Vector3(-.1, .04, 1.12)
			ship.add_child(crys)
			Pack3D.pose(crys, .4, .0, 0.0, 2.2)
			root.set_meta("crystal_at", Vector3(-.1, .04, 1.12))
		"celestial":
			# a carrier: a broad flight deck with its centre line and markings, the island to port, a lift aft;
			# the moon on a gold ring ahead of the bow
			ship.position.x = -.66
			ship.scale = Vector3.ONE * .8
			hull(m, [[-1.65, .4, .06, -.3], [-1.2, .5, .12, -.36], [1.05, .5, .12, -.34], [1.6, .36, .1, -.2], [1.85, .2, .06, -.08]], GRAPHITE, STEEL)
			box(m, Vector3(.1, .15, 0), Vector3(3.55, .045, .96), STEEL)
			box(m, Vector3(-.25, .178, .12), Vector3(2.0, .006, .03), WHITE, .17)   # (the angled deck)
			box(m, Vector3(1.45, .178, 0), Vector3(.5, .006, .02), WHITE)
			for x in range(-14, 15, 2):
				box(g, Vector3(x * .1, .176, 0), Vector3(.12, .006, .04), Color.WHITE)
			for side in [-1.0, 1.0]:
				box(m, Vector3(.1, .177, .44 * side), Vector3(3.35, .006, .02), WHITE)
			box(m, Vector3(-1.0, .175, .22), Vector3(.34, .006, .3), DARK)
			box(m, Vector3(-.35, .4, -.4), Vector3(.5, .44, .16), WHITE)
			box(m, Vector3(-.38, .66, -.4), Vector3(.28, .16, .12), STEEL)
			cyl(m, Vector3(-.38, .74, -.4), Vector3(-.38, .98, -.4), .02, .012, 5, WHITE)
			box(g, Vector3(-.35, .5, -.316), Vector3(.36, .03, .004), Color.WHITE)
			for z in [-.24, .24]:
				cyl(m, Vector3(-1.86, -.06, z), Vector3(-1.58, -.06, z), .13, .16, 10, STEEL)
				engines.append(Vector3(-1.88, -.06, z))
			var orbit := Node3D.new()
			orbit.name = "orbit"
			orbit.position = Vector3(1.28, .32, 0)
			root.add_child(orbit)
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = .5
			tm.outer_radius = .54
			tm.rings = 64
			ring.mesh = tm
			ring.rotation = Vector3(1.15, .35, 0)
			ring.material_override = mat(GLOW)
			ring.set_meta("glow", true)
			orbit.add_child(ring)
			var pivot := Node3D.new()
			pivot.name = "pivot"
			pivot.rotation = ring.rotation
			orbit.add_child(pivot)
			var moon := MeshInstance3D.new()
			moon.name = "moon"
			var sm := SphereMesh.new()
			sm.radius = .3
			sm.height = .6
			sm.radial_segments = 32
			sm.rings = 16
			moon.mesh = sm
			moon.material_override = mat(MOON)
			moon.position = Vector3(.52, 0, 0)
			pivot.add_child(moon)
		"snowball":
			# armour plates in rows from stern to bow, each row bigger and stood further out than the last,
			# two broad gold growth rings round the hull
			hull(m, [[-1.35, .34, .2, -.28], [-.9, .42, .28, -.34], [.6, .42, .28, -.34], [1.2, .28, .2, -.22], [1.5, .1, .08, -.08]], GRAPHITE, STEEL)
			# five armour shells round the hull, each one a size up and standing proud of the one behind it
			# (the front lip of every shell catches the light: the stack reads row by row)
			for row in 5:
				var x0: float = -1.18 + row * .34
				var r: float = .46 + row * .035
				cyl(m, Vector3(x0, -.03, 0), Vector3(x0 + .4, -.03, 0), r * .9, r, 8, [STEEL, WHITE.darkened(.3)][row % 2])
				cyl(m, Vector3(x0 + .38, -.03, 0), Vector3(x0 + .41, -.03, 0), r + .012, r + .012, 8, WHITE)
			box(m, Vector3(.92, .4, 0), Vector3(.3, .2, .28), WHITE)
			for side in [-1.0, 1.0]:
				box(g, Vector3(.92, .43, .142 * side), Vector3(.2, .03, .004), Color.WHITE)
			for z in [-.22, .22]:
				cyl(m, Vector3(-1.55, -.02, z), Vector3(-1.3, -.02, z), .12, .15, 10, STEEL)
				engines.append(Vector3(-1.57, -.02, z))
			for i in 2:
				var ring2 := MeshInstance3D.new()
				var tm2 := TorusMesh.new()
				tm2.inner_radius = .72
				tm2.outer_radius = .78
				tm2.rings = 48
				ring2.mesh = tm2
				ring2.rotation = Vector3(.0, .0, PI * .5)   # (upright, evenly spaced: growth rings)
				ring2.position = Vector3(-.5 + i * .7, -.03, 0)
				ring2.material_override = mat(GLOW)
				ring2.set_meta("glow", true)
				ship.add_child(ring2)
	var hm := MeshInstance3D.new()
	hm.name = "hull"
	hm.mesh = array_mesh(m)
	hm.material_override = mat(HULL)
	ship.add_child(hm)
	if m.e.size() > 0:
		var lm := MeshInstance3D.new()
		lm.name = "edges"
		lm.mesh = line_mesh(m.e)
		lm.material_override = mat(EDGE)
		ship.add_child(lm)
	if g.v.size() > 0:
		var gm := MeshInstance3D.new()
		gm.name = "lights"
		gm.mesh = array_mesh(g)
		gm.material_override = mat(GLOW)
		gm.set_meta("glow", true)
		ship.add_child(gm)
	# the engines: gold discs at the stern (and a 2D glow over them on the card)
	for e in engines:
		var em := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = .12
		cm.bottom_radius = .12
		cm.height = .02
		cm.radial_segments = 12
		em.mesh = cm
		em.rotation = Vector3(0, 0, PI * .5)
		em.position = e
		em.material_override = mat(GLOW)
		em.set_meta("glow", true)
		em.set_meta("engine", true)
		ship.add_child(em)
	root.set_meta("engines", engines)
	return root

const MOON := """
shader_type spatial;
render_mode cull_back;
uniform float lit = 1.0;
varying vec3 mp;
void vertex() {
	mp = VERTEX;
}
void fragment() {
	// a grey moon with darker maria and a few craters
	// (the craters sit on the surface: radius .3)
	vec3 q = normalize(mp);
	float maria = smoothstep(.15, .55, sin(q.x * 4.0 + 1.3) * sin(q.y * 3.4 + .2) * sin(q.z * 3.8 + .4) + .3);
	vec3 base = mix(vec3(.6, .61, .63), vec3(.2, .21, .23), maria);
	float cr = 0.0;
	float rim = 0.0;
	for (int i = 0; i < 11; i++) {
		vec3 c = normalize(vec3(sin(float(i) * 2.3 + .5), cos(float(i) * 1.7), sin(float(i) * 3.1 + 1.0)));
		float rad = .16 + .1 * fract(float(i) * .618);
		float d = distance(q, c);
		cr += smoothstep(rad, rad * .6, d) * .45;
		rim += smoothstep(rad * .7, rad, d) * smoothstep(rad * 1.25, rad, d) * .35;
	}
	ALBEDO = base * clamp(1.0 - cr + rim, .35, 1.3) * lit;
	ROUGHNESS = .9;
	METALLIC = 0.0;
}
"""

const SWAY := TAU / 16.0   # (the rest sway: one swing each way and back in 16 s; the moon goes round once in it)

static func pose(root: Node3D, ph: float, live: float, a: float) -> void:
	# ph: the ship's own phase. It swings slowly about a three-quarter view (never shows its bow or stern
	# square on); live 0..1 (picked / hovered): engines brighter. a: 1 normal, low dims.
	root.rotation = Vector3(0, -.62 + .34 * sin(ph), 0)
	var lit: float = lerpf(.12, 1.0, a)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mm = mi.material_override
		if mm is ShaderMaterial:
			mm.set_shader_parameter("lit", lit)
			if mi.get_meta("engine", false):
				mm.set_shader_parameter("power", (1.2 + .9 * live) * a)
	var orbit = root.get_node_or_null("orbit")
	if orbit != null:
		orbit.get_node("pivot").rotation.y = ph

static func stage(px: Vector2i, fov: float = 28.0) -> SubViewport:
	# a transparent view of its own: the camera a little above, three lights (warm key, cool fill, white rim
	# behind for the silhouette), a sky only for the metal's reflections
	var vp := SubViewport.new()
	vp.size = px * 2   # (drawn at twice the size and taken down: the panels and edges stay crisp at card size)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.fov = fov
	cam.look_at_from_position(Vector3(0, 2.05, 7.0), Vector3(0, .05, 0))
	vp.add_child(cam)
	for l in [[Vector3(-38, -35, 0), Color(1, .95, .88), 1.25], [Vector3(-15, 70, 0), Color(.66, .76, 1.0), .45], [Vector3(-10, 165, 0), Color(1, 1, 1), 1.9]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sk := ProceduralSkyMaterial.new()
	sk.sky_top_color = Color(.22, .26, .34)
	sk.sky_horizon_color = Color(.4, .38, .35)
	sk.ground_bottom_color = Color(.02, .02, .03)
	sk.ground_horizon_color = Color(.25, .24, .22)
	sky.sky_material = sk
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.2, .22, .28)
	env.ambient_light_energy = .35
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	return vp

static func points_2d(vp: SubViewport, root: Node3D) -> Array:
	# where the engines land on the view (for the card's 2D glow over them)
	var cam: Camera3D = vp.get_camera_3d()
	var out: Array = []
	var ship: Node3D = root.get_node("ship")
	for e in root.get_meta("engines", []):
		out.append(cam.unproject_position(ship.to_global(e)))
	return out

# --- on the 出征准备 page (TODO 492) ---
# Every ship is baked once a session into a ring of frames over its sway (N of them, crossfaded when drawn);
# the one card hovered (else the one picked) runs a live view instead. Headless runs have neither: the page
# draws its line icons then.

const N := 40
const ICON := Vector2i(262, 172)
const FOV := 22.0
static var frames: Dictionary = {}   # id -> [{tex, eng}] (grows while baking)
static var baking: Dictionary = {}

static func live_ok() -> bool:
	return DisplayServer.get_name() != "headless"

static func bake(id: String, tree: SceneTree) -> void:
	baking[id] = true
	frames[id] = []
	var vp: SubViewport = stage(ICON, FOV)
	tree.root.add_child(vp)
	var ship: Node3D = build(id)
	vp.add_child(ship)
	pose(ship, 0.0, 0.0, 1.0)
	for i in 3:   # (the shaders compile)
		await tree.process_frame
	for i in N:
		pose(ship, TAU * i / N, 0.0, 1.0)
		await tree.process_frame
		await RenderingServer.frame_post_draw
		if not is_instance_valid(vp):
			break
		var img: Image = vp.get_texture().get_image()
		if img == null or img.is_empty():
			break
		img.resize(ICON.x, ICON.y, Image.INTERPOLATE_BILINEAR)
		var eng: Array = points_2d(vp, ship).map(func(q): return q * .5)
		frames[id].append({"tex": ImageTexture.create_from_image(img), "eng": eng})
	if is_instance_valid(vp):
		vp.queue_free()
	baking.erase(id)

class Deck extends Node:
	# The page's five ships: each card's own phase (a picked or hovered one turns faster), the lift and
	# the light under it, the one live view. The page adds one and draws each card through draw_card.
	const F3 = preload("res://scripts/run/run_fleet_3d.gd")
	const GLOW = preload("res://assets/glow.svg")
	var cards: Dictionary = {}     # id -> the card (Button)
	var open: Dictionary = {}      # id -> bool
	var picked: String = ""
	var phase: Dictionary = {}
	var lv: Dictionary = {}        # id -> 0..1, eased
	var t: float = 0.0
	var live_id: String = ""
	var vp: SubViewport = null
	var ship: Node3D = null
	var live_eng: Array = []

	func add(id: String, card: Control, is_open: bool, is_picked: bool) -> void:
		cards[id] = card
		open[id] = is_open
		if is_picked:
			picked = id
		phase[id] = F3.stage_phase(id)
		lv[id] = 1.0 if is_picked else 0.0

	func _ready() -> void:
		for id in cards:
			if not F3.frames.has(id) and not F3.baking.has(id):
				F3.bake(id, get_tree())

	var hover_test: String = ""   # (tests: a card taken as hovered, the pointer never moved)

	func focus() -> String:
		if hover_test != "":
			return hover_test
		for id in cards:
			if open[id] and cards[id].is_hovered():
				return id
		return picked

	func _process(dt: float) -> void:
		t += dt
		var f: String = focus()
		for id in cards:
			var want: float = 1.0 if (id == f or id == picked) and open[id] else 0.0
			lv[id] = move_toward(float(lv[id]), want, dt * 3.0)
			phase[id] = float(phase[id]) + dt * F3.SWAY * (1.0 + .8 * float(lv[id]))
			F3.phases[id] = phase[id]
		if f != live_id:
			live_id = f
			if ship != null:
				ship.queue_free()
				ship = null
			if live_id != "":
				if vp == null:
					vp = F3.stage(F3.ICON, F3.FOV)
					add_child(vp)
				ship = F3.build(live_id)
				vp.add_child(ship)
		if ship != null:
			F3.pose(ship, float(phase[live_id]), float(lv[live_id]), 1.0)
			live_eng = F3.points_2d(vp, ship).map(func(q): return q * .5)
		for id in cards:
			cards[id].queue_redraw()

	func draw_card(c: CanvasItem, id: String, center: Vector2) -> void:
		var l: float = float(lv.get(id, 0.0))
		var e: float = l * l * (3.0 - 2.0 * l)
		var o: Vector2 = center - Vector2(F3.ICON) * .5 + Vector2(0, -9.0 * e + 2.0 * e * sin(t * 2.0))
		var is_open: bool = open.get(id, false)
		var a: float = 1.0 if is_open else .3
		if e > 0.0:   # (a warm light under the picked or hovered ship)
			c.draw_texture_rect(GLOW, Rect2(center + Vector2(-110, 30), Vector2(220, 56)), false, Color(1, .8, .4, .15 * e))
		var mod: Color = Color(.9, .9, .92) if is_open else Color(.2, .21, .24)
		var eng: Array = []
		if id == live_id and ship != null and vp != null and is_open:
			c.draw_texture_rect(vp.get_texture(), Rect2(o, Vector2(F3.ICON)), false, mod)
			eng = live_eng
		else:
			var fr: Array = F3.frames.get(id, [])
			if fr.is_empty():
				return
			var x: float = fposmod(float(phase.get(id, 0.0)), TAU) / TAU * F3.N
			var i: int = int(x)
			var k: float = x - i
			var f0: Dictionary = fr[mini(i, fr.size() - 1)]
			c.draw_texture_rect(f0.tex, Rect2(o, Vector2(F3.ICON)), false, mod)
			if fr.size() == F3.N and k > .02:
				var f1: Dictionary = fr[(i + 1) % F3.N]
				c.draw_texture_rect(f1.tex, Rect2(o, Vector2(F3.ICON)), false, Color(mod, k))
			eng = f0.eng
		for q in eng:
			var gr: float = 20.0 + 8.0 * e
			c.draw_texture_rect(GLOW, Rect2(o + Vector2(q) - Vector2.ONE * gr, Vector2.ONE * gr * 2.0), false, Color(1, .78, .35, (.45 + .25 * e) * a))

static var phases: Dictionary = {}   # id -> the last phase each ship had (a rebuilt page carries on from it)

static func stage_phase(id: String) -> float:
	return float(phases.get(id, D.FLEET_ORDER.find(id) * 1.3))
