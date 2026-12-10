extends RefCounted
# Expedition (TODO 489, user's pick a): the supply packs as real 3D crystals, rendered in a SubViewport
# and laid onto the 2D shelf and the opening. One crystal per pack kind, built here as faceted meshes:
# the gun pack a hexagonal quartz prism pointed at both ends, the chip pack a broad octagonal wafer,
# the rare pack a brilliant cut with a gold crown. Cold clear glass (a fresnel rim, a darker inside, a
# gold core light), its cut edges drawn as fine white lines (the game's line art, now in depth), a
# gold girdle where it splits. Each crystal is two halves (above and below the girdle), so opening
# really splits the mesh.

const GOLD := Color("ffc94d")

# rings from top to bottom: [height, radius, turn (in steps of the side angle)]; the girdle is the
# ring at index `cut`. sides: facets round; squash: depth over width (the wafer is flat).
const CUTS := {
	"weapon": {"sides": 6, "squash": 1.0, "cut": 2, "rings": [[1.15, 0.0, 0.0], [.62, .5, 0.0], [.18, .5, 0.0], [-.62, .5, 0.0], [-1.15, 0.0, 0.0]]},
	"module": {"sides": 8, "squash": .62, "cut": 2, "rings": [[.46, .52, 0.0], [.36, .8, 0.0], [.12, .98, 0.0], [-.3, .8, 0.0], [-.52, .48, 0.0]]},
	"rare": {"sides": 8, "squash": 1.0, "cut": 2, "rings": [[.9, .5, 0.0], [.7, .78, .5], [.36, .96, 0.0], [-.12, .6, .5], [-1.1, 0.0, 0.0]]},
}

static func kind_of(id: String) -> String:
	var k: String = id.trim_prefix("pack_")
	return k if CUTS.has(k) else "weapon"

# --- the meshes ---

static func ring_points(r: Array, sides: int, squash: float) -> Array:
	var out: Array = []
	for i in sides:
		var a: float = TAU * (float(i) + float(r[2])) / float(sides)
		out.append(Vector3(cos(a) * float(r[1]), float(r[0]), sin(a) * float(r[1]) * squash))
	return out

static func half_mesh(kind: String, upper: bool) -> Dictionary:
	# The faces (flat: each triangle its own normal) and the cut edges (lines) of one half.
	var spec: Dictionary = CUTS[kind]
	var sides: int = spec.sides
	var rings: Array = spec.rings
	var cut: int = spec.cut
	var idx: Array = range(0, cut + 1) if upper else range(cut, rings.size())
	var tris := PackedVector3Array()
	var lines := PackedVector3Array()
	var pts: Array = []
	for i in idx:
		pts.append(ring_points(rings[i], sides, spec.squash))
	for j in range(pts.size() - 1):
		var a: Array = pts[j]
		var b: Array = pts[j + 1]
		var ra: float = float(rings[idx[j]][1])
		var rb: float = float(rings[idx[j + 1]][1])
		for i in sides:
			var i2: int = (i + 1) % sides
			if ra <= 0.0001:
				tris.append_array([a[0], b[i2], b[i]])
				lines.append_array([a[0], b[i]])
			elif rb <= 0.0001:
				tris.append_array([a[i], a[i2], b[0]])
				lines.append_array([a[i], b[0]])
			else:
				# an antiprism band when the rings are turned against each other: triangles both ways
				tris.append_array([a[i], a[i2], b[i]])
				tris.append_array([a[i2], b[i2], b[i]])
				lines.append_array([a[i], b[i]])
				if absf(float(rings[idx[j]][2]) - float(rings[idx[j + 1]][2])) > .01:
					lines.append_array([a[i2], b[i]])
	# the rings themselves
	for j in pts.size():
		if float(rings[idx[j]][1]) <= 0.0001:
			continue
		var p: Array = pts[j]
		for i in sides:
			lines.append_array([p[i], p[(i + 1) % sides]])
	# the flat ends: the table on top, the cut face at the girdle (it glows when the halves part)
	var cap := PackedVector3Array()
	var end_ring: Array = pts[0] if upper else pts[pts.size() - 1]
	var far_ring: Array = pts[pts.size() - 1] if upper else pts[0]
	var end_r: float = float(rings[idx[0]][1]) if upper else float(rings[idx[idx.size() - 1]][1])
	if end_r > 0.0001:
		var c: Vector3 = Vector3(0, end_ring[0].y, 0)
		for i in sides:
			if upper:
				tris.append_array([c, end_ring[(i + 1) % sides], end_ring[i]])
			else:
				tris.append_array([c, end_ring[i], end_ring[(i + 1) % sides]])
	var gc: Vector3 = Vector3(0, far_ring[0].y, 0)
	for i in sides:
		if upper:
			cap.append_array([gc, far_ring[i], far_ring[(i + 1) % sides]])
		else:
			cap.append_array([gc, far_ring[(i + 1) % sides], far_ring[i]])
	return {"tris": tris, "lines": lines, "cap": cap, "girdle": pts[pts.size() - 1] if upper else pts[0]}

static func tri_mesh(tris_in: PackedVector3Array, inner: Vector3) -> ArrayMesh:
	# Flat faces, each turned to face away from `inner` (a point inside the closed half), whatever
	# order the triangle came in.
	var tris := tris_in.duplicate()
	var normals := PackedVector3Array()
	normals.resize(tris.size())
	for i in range(0, tris.size(), 3):
		var n: Vector3 = (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i]).normalized()
		var fc: Vector3 = (tris[i] + tris[i + 1] + tris[i + 2]) / 3.0
		# (Godot's front faces wind clockwise: the cross product of a front face points in, its normal out)
		if n.dot(fc - inner) > 0.0:
			var t: Vector3 = tris[i + 1]
			tris[i + 1] = tris[i + 2]
			tris[i + 2] = t
		else:
			n = -n
		normals[i] = n
		normals[i + 1] = n
		normals[i + 2] = n
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = tris
	arr[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func line_mesh(lines: PackedVector3Array) -> ArrayMesh:
	# each point carries the way out from the crystal's middle, so the shader can dim the far edges
	var normals := PackedVector3Array()
	for v in lines:
		normals.append(Vector3(v.x, v.y * .45, v.z).normalized() if v.length() > .001 else Vector3.UP)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = lines
	arr[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	return m

# --- the materials ---

const GLASS := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;
uniform vec3 tint = vec3(.8, .9, 1.06);
uniform float glow = .4;
uniform vec3 gold = vec3(1.0, .74, .22);
uniform float small = 0.0;
uniform float sides = 8.0;
uniform float rim = 0.0;
varying vec3 mn;
varying vec3 mp;
void vertex() {
	mn = NORMAL;
	mp = VERTEX;
}
float rnd(vec3 v) {
	return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void fragment() {
	// Cut glass on black, as light only. Facets go round in a rhythm (one lit, one dark), a few
	// catch a soft box nearly white and a few stay almost black; light falls across each facet; a
	// narrow bright sheen slides over the crystal as it turns; a hard key glint; a cold rim; and some
	// facets throw the core's light back as gold (the fire inside).
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.6);
	vec3 r = reflect(-v, n);
	float b1 = pow(max(dot(r, normalize(vec3(-.6, .62, .5))), 0.0), 10.0);
	float b2 = pow(max(dot(r, normalize(vec3(.7, .35, .62))), 0.0), 12.0);
	float b3 = pow(max(dot(r, normalize(vec3(.1, .95, .3))), 0.0), 8.0);
	float b4 = pow(max(dot(r, normalize(vec3(-.2, -.3, .93))), 0.0), 16.0);
	float key = pow(max(dot(r, normalize(vec3(-.45, .7, .55))), 0.0), 120.0);
	float sky = pow(smoothstep(.1, 1.0, r.y), 2.0);
	float id = rnd(floor(mn * 7.0 + .5));
	float ang = atan(mn.z, mn.x);
	float alt = mod(floor((ang + 3.14159) / 6.28318 * sides * 2.0 + .5), 2.0);
	float rhythm = mix(.3, 1.35, alt) * (.85 + .3 * id);
	vec3 fire = vec3(.92 + .2 * n.x, .97, 1.06 - .2 * n.x);
	float across = clamp(.62 + dot(VERTEX.xy, vec2(-.35, .45)), .2, 1.3);
	float band = smoothstep(.07, 0.0, abs(dot(VERTEX.xy, normalize(vec2(1.0, 1.25))) - .12));
	float table = step(.95, mn.y);
	float boxes = (b1 * .55 + b2 * .34 + b3 * .28 + b4 * .2) * rhythm * across;
	vec3 c = tint * (.0015 + .04 * sky) + fire * boxes;
	c += vec3(1.0) * step(.9, id) * (1.0 - f) * .12 * across;          // (a facet or two near white)
	c *= mix(1.0, .12, step(id, .14));                                 // (a facet or two near black)
	c += tint * band * .34 * (1.0 - f) + tint * table * (.1 + .14 * band);
	c += tint * f * (.3 + .25 * small + rim);
	c += vec3(1.0) * key * 3.0;
	c += gold * glow * step(.8, id) * (1.0 - f) * (.1 + .12 * smoothstep(-1.0, .5, mp.y));
	ALBEDO = c * (1.0 + .6 * small);
}
"""
const INSIDE := """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_front, unshaded;
uniform vec3 tint = vec3(.55, .66, .85);
uniform float glow = .4;
uniform vec3 gold = vec3(1.0, .74, .22);
uniform vec3 core_at = vec3(0.0, -.1, 0.0);
varying vec3 mn;
varying vec3 mp;
void vertex() {
	mn = NORMAL;
	mp = VERTEX;
}
float rnd(vec3 v) {
	return fract(sin(dot(v, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
void fragment() {
	// the far faces through the glass: dim, lit gold around the core (the core lights the inside),
	// and a few of them hold a bright gold patch, graded from its foot to its top
	float id = rnd(floor(mn * 7.0 + .5));
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float near = exp(-length(mp - core_at) * 2.6);
	float grade = .5 + .5 * smoothstep(-1.1, .4, mp.y);
	ALBEDO = tint * .004 + gold * glow * (.004 + .05 * near + .06 * step(.8, id) * grade) * f;
}
"""
const EDGE := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;
uniform vec4 col : source_color = vec4(.93, .95, 1.0, .5);
void fragment() {
	// the near edges bright, the far ones (seen through the glass) faint
	float front = smoothstep(-.2, .3, dot(normalize(NORMAL), normalize(VIEW)));
	float d = dot(normalize(NORMAL), normalize(VIEW));
	vec3 fire = col.rgb * vec3(1.0 + .18 * sin(d * 9.0), 1.0, 1.0 + .18 * cos(d * 9.0));
	ALBEDO = fire * col.a * col.a * mix(.1, 1.0, front);
}
"""
const CORE := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_back;
uniform vec3 gold = vec3(1.0, .7, .18);
uniform float glow = .4;
void fragment() {
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = gold * glow * f * 1.5;
}
"""

const CUT := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_back;
uniform vec3 gold = vec3(1.0, .7, .18);
uniform float glow = .4;
varying vec3 mp;
void vertex() {
	mp = VERTEX;
}
void fragment() {
	// a cut face, lit from inside: brightest at its heart, falling off to the rim, with fine
	// parallel scoring across it (the crystal's grain)
	float rr = length(mp.xz);
	float grad = mix(1.0, .3, smoothstep(.05, .95, rr));
	float grain = .82 + .18 * sin((mp.x * .8 + mp.z * .6) * 64.0);
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = gold * glow * grad * grain * (.35 + .65 * f) * .8;
}
"""
const LIVE_ALPHA := """
shader_type canvas_item;
void fragment() {
	// the live view (light on black) laid on with ordinary blending: alpha = its brightest channel
	float m = COLOR.a;
	vec4 c = texture(TEXTURE, UV);
	float a = max(c.r, max(c.g, c.b));
	COLOR = vec4(a > .002 ? c.rgb / a : vec3(0.0), a * m);
}
"""
const BAND := """
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, cull_disabled;
uniform vec3 gold = vec3(1.0, .74, .22);
void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = gold * (.22 + .5 * f);
}
"""

static var shaders: Dictionary = {}   # code -> Shader (compiled once a session, shared by every crystal)

static func shader_mat(code: String, priority: int) -> ShaderMaterial:
	if not shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = shaders[code]
	m.render_priority = priority
	return m

# --- the crystal ---

static func build(id: String) -> Node3D:
	# root (spins) > top, bottom (the halves: each glass outside, inside, cut edges, its cut face) > core, girdle
	var kind: String = kind_of(id)
	var root := Node3D.new()
	root.name = "crystal"
	root.set_meta("kind", kind)
	var mats := {"glass": shader_mat(GLASS, 2), "glass_top": shader_mat(GLASS, 2), "inside": shader_mat(INSIDE, 0), "edge": shader_mat(EDGE, 3), "cut": shader_mat(CUT, 1), "core": shader_mat(CORE, 1), "core_img": shader_mat(CORE, 1), "band": shader_mat(BAND, 5)}
	var edge_gold: ShaderMaterial = shader_mat(EDGE, 4)
	edge_gold.set_shader_parameter("col", Color(1.0, .8, .32, .95))
	root.set_meta("mats", mats)
	mats.glass.set_shader_parameter("sides", float(CUTS[kind].sides))
	mats.glass_top.set_shader_parameter("sides", float(CUTS[kind].sides))
	if kind == "module":
		# the chip pack's core: smaller and colder (its gold kept apart from the rare pack's)
		for k in ["core", "core_img"]:
			mats[k].set_shader_parameter("gold", Vector3(1.0, .88, .62))
	for upper in [true, false]:
		var h: Dictionary = half_mesh(kind, upper)
		var inner := Vector3.ZERO
		for v in h.tris:
			inner += v
		inner /= float(maxi(1, h.tris.size()))
		var half := Node3D.new()
		half.name = "top" if upper else "bottom"
		root.add_child(half)
		var inside := MeshInstance3D.new()
		inside.mesh = tri_mesh(h.tris, inner)
		inside.material_override = mats.inside
		half.add_child(inside)
		var glass := MeshInstance3D.new()
		glass.mesh = tri_mesh(h.tris, inner)
		glass.material_override = mats.glass_top if upper else mats.glass   # (the top half its own: a cold rim once it lifts)
		half.add_child(glass)
		var edges := MeshInstance3D.new()
		edges.mesh = line_mesh(h.lines)
		edges.material_override = mats.edge
		half.add_child(edges)
		if kind == "rare" and upper:
			# the crown: its table ring in gold
			var t0: Array = ring_points(CUTS.rare.rings[0], CUTS.rare.sides, 1.0)
			var tl := PackedVector3Array()
			for i in t0.size():
				tl.append_array([t0[i], t0[(i + 1) % t0.size()]])
			var crown := MeshInstance3D.new()
			crown.mesh = line_mesh(tl)
			crown.material_override = edge_gold
			half.add_child(crown)
		var cap := MeshInstance3D.new()
		cap.name = "cut"
		cap.mesh = tri_mesh(h.cap, inner)
		cap.material_override = mats.cut
		half.add_child(cap)
		if upper:
			# the gold girdle: a fine ring just outside the cut
			var g: Array = h.girdle
			var band := PackedVector3Array()
			var hb: float = .026 if kind == "weapon" else .018
			for i in g.size():
				var p0: Vector3 = Vector3(g[i].x * 1.02, g[i].y, g[i].z * 1.02)
				var p1: Vector3 = Vector3(g[(i + 1) % g.size()].x * 1.02, g[i].y, g[(i + 1) % g.size()].z * 1.02)
				band.append_array([p0 + Vector3(0, hb, 0), p1 + Vector3(0, hb, 0), p1 - Vector3(0, hb, 0)])
				band.append_array([p0 + Vector3(0, hb, 0), p1 - Vector3(0, hb, 0), p0 - Vector3(0, hb, 0)])
			var girdle := MeshInstance3D.new()
			girdle.name = "girdle"
			girdle.mesh = tri_mesh(band, Vector3(0, g[0].y, 0))
			girdle.material_override = mats.band
			root.add_child(girdle)
	# the core: a small light inside, under the girdle
	var core := MeshInstance3D.new()
	core.name = "core"
	var sm := SphereMesh.new()
	sm.radius = .17 if kind != "module" else .1
	sm.height = sm.radius * 2.0
	core.mesh = sm
	core.material_override = mats.core
	core.position = Vector3(0, -.15 if kind != "module" else .02, 0)
	root.add_child(core)
	# the core seen again through two facets: smaller, dimmer images of it (the cut breaks it up)
	for q in 2:
		var img := MeshInstance3D.new()
		var im := SphereMesh.new()
		im.radius = sm.radius * .4
		im.height = im.radius * 2.0
		img.mesh = im
		img.material_override = mats.core_img
		img.position = core.position + Vector3((-1.0 if q == 0 else 1.0) * .2, .1 * (1 - q) - .05, .25)
		core.get_parent().add_child(img)
	mats.inside.set_shader_parameter("core_at", core.position)
	return root

static func pose(root: Node3D, spin: float, tilt: float, open: float, glow: float, small: bool = false) -> void:
	# spin: turn about the upright (radians); open 0..1: the halves part at the girdle; glow: the core.
	# small: drawn for the shelf (the rim stronger, the inner lines fainter: the outline must carry it).
	var kind: String = root.get_meta("kind")
	root.rotation = Vector3(tilt + (.42 if kind == "module" else 0.0) + .34 * open, spin, 0.0)
	var lift: Array = {"weapon": [.85, 0.0], "module": [.55, -.3], "rare": [.72, .06]}[kind]
	var top: Node3D = root.get_node("top")
	var bottom: Node3D = root.get_node("bottom")
	top.position = Vector3(0, float(lift[0]) * open, 0)
	top.rotation = Vector3(float(lift[1]) * open, 0.0, float(lift[1]) * .3 * open)
	bottom.position = Vector3(0, -.12 * open, 0)
	var girdle: Node3D = root.get_node("girdle")
	# on the shelf the band is drawn twice as broad (it must still read at 2 px)
	var k: float = 3.0 if small else 1.0
	var gy: float = float(CUTS[kind].rings[CUTS[kind].cut][0])
	girdle.scale = Vector3(1, k, 1)
	girdle.position = Vector3(0, -.12 * open + gy * (1.0 - k), 0)
	var mats: Dictionary = root.get_meta("mats")
	var rare: float = 1.4 if kind == "rare" else 1.0
	for g in ["glass", "glass_top"]:
		mats[g].set_shader_parameter("glow", glow * rare)
	mats.glass_top.set_shader_parameter("rim", .35 * open)
	mats.inside.set_shader_parameter("glow", glow * rare)
	var cg: float = (glow + 1.2 * open) * rare * (.55 if small else 1.0)
	mats.core.set_shader_parameter("glow", cg)
	mats.core_img.set_shader_parameter("glow", cg * .45)
	mats.cut.set_shader_parameter("glow", 2.2 * open * rare)   # (the cut faces light only once they part)
	for g in ["glass", "glass_top"]:
		mats[g].set_shader_parameter("small", 1.0 if small else 0.0)
	mats.edge.set_shader_parameter("col", Color(.93, .95, 1.0, .38 if small else .5))

static func stage(px: Vector2i, dist: float = 5.2) -> SubViewport:
	# A transparent viewport of its own world: a camera, three lights (warm key, cool fill, white rim),
	# a sky only for reflections (the background stays clear).
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = false   # (black: the glass is light only and is laid on additively, or baked to alpha)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, .35 + (dist - 5.2) * .12, dist)   # (further back while it opens: the halves need the room)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0))
	vp.add_child(cam)
	for l in [[Vector3(-35, -40, 0), Color(1, .94, .84), 1.6], [Vector3(-10, 60, 0), Color(.7, .8, 1.0), .7], [Vector3(20, 170, 0), Color(1, 1, 1), 1.3]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(.55, .62, .8)
	sm.sky_horizon_color = Color(.9, .85, .75)
	sm.ground_bottom_color = Color(.02, .02, .03)
	sm.ground_horizon_color = Color(.3, .28, .25)
	sky.sky_material = sm
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.2, .22, .28)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	return vp

static func light_to_alpha(img: Image) -> Image:
	# A render on black -> the same light as a straight-alpha image (alpha = brightest channel), so it
	# can be drawn over anything as if added (the shelf's baked icons).
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = img.get_pixel(x, y)
			var a: float = maxf(c.r, maxf(c.g, c.b))
			img.set_pixel(x, y, Color(c.r / a, c.g / a, c.b / a, a) if a > .002 else Color(0, 0, 0, 0))
	return img

static func points_2d(vp: SubViewport, root: Node3D) -> Dictionary:
	# Where the crystal's tips and girdle land on the viewport (for the 2D glints and the light).
	var cam: Camera3D = vp.get_camera_3d()
	var spec: Dictionary = CUTS[root.get_meta("kind")]
	var top: Node3D = root.get_node("top")
	var rings: Array = spec.rings
	var tip: Vector3 = top.to_global(Vector3(0, float(rings[0][0]), 0))
	var gird: Vector3 = root.get_node("girdle").to_global(Vector3(0, float(rings[spec.cut][0]), 0))
	var core: Vector3 = root.get_node("core").global_position
	var side: Vector3 = root.get_node("girdle").to_global(ring_points(rings[spec.cut], spec.sides, spec.squash)[1])
	return {"tip": cam.unproject_position(tip), "girdle": cam.unproject_position(gird), "core": cam.unproject_position(core), "side": cam.unproject_position(side)}

# --- in the game: the shelf's icons are baked once (no live viewport on the shelf); the opening has
# one live viewport of its own (run_shop.gd) ---

const TO_ALPHA := """
shader_type canvas_item;
render_mode blend_disabled;
void fragment() {
	// light on black -> straight alpha (alpha = the brightest channel), written as it is
	vec4 c = texture(TEXTURE, UV);
	float a = max(c.r, max(c.g, c.b));
	COLOR = a > .002 ? vec4(c.rgb / a, a) : vec4(0.0);
}
"""
static var icons: Dictionary = {}     # kind -> {tex, pts (in the icon's pixels), px}
static var baking: Dictionary = {}

static func live() -> bool:
	# a real screen to render on (headless runs and checks draw the line crystal instead)
	return DisplayServer.get_name() != "headless"

static func icon(id: String, tree: SceneTree) -> Dictionary:
	# The baked shelf icon of this pack, or {} while it is being baked (the caller draws the line
	# crystal meanwhile: a frame or three, once a session).
	var kind: String = kind_of(id)
	if icons.has(kind):
		return icons[kind]
	if not baking.has(kind) and tree != null and live():
		baking[kind] = true
		bake(kind, tree)
	return {}

static func bake(kind: String, tree: SceneTree) -> void:
	var vp: SubViewport = stage(Vector2i(300, 300))
	tree.root.add_child(vp)
	var cr: Node3D = build(kind)
	vp.add_child(cr)
	pose(cr, .5, .12, 0.0, .5, true)
	var conv := SubViewport.new()
	conv.size = Vector2i(300, 300)
	conv.transparent_bg = true
	conv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.size = Vector2(300, 300)
	var sh := Shader.new()
	sh.code = TO_ALPHA
	var m := ShaderMaterial.new()
	m.shader = sh
	tr.material = m
	conv.add_child(tr)
	tree.root.add_child(conv)
	for i in 5:   # (the 3D view renders first, then the pass that turns its light into alpha)
		await tree.process_frame
	await RenderingServer.frame_post_draw
	var img: Image = conv.get_texture().get_image()
	var pts: Dictionary = points_2d(vp, cr)
	vp.queue_free()
	conv.queue_free()
	if img == null or img.is_empty():
		baking.erase(kind)
		return
	img.resize(100, 100, Image.INTERPOLATE_LANCZOS)
	for k in pts:
		pts[k] = pts[k] / 3.0
	icons[kind] = {"tex": ImageTexture.create_from_image(img), "pts": pts, "px": 100.0}
	baking.erase(kind)

static func glint(ci: CanvasItem, at: Vector2, s: float, a: float) -> void:
	# a soft four-point star: a halo, four tapering rays (bright at the heart, gone at the tips)
	ci.draw_texture_rect(preload("res://assets/glow.svg"), Rect2(at - Vector2.ONE * s * 1.1, Vector2.ONE * s * 2.2), false, Color(1, .97, .9, .45 * a))
	for k in 4:
		var d: Vector2 = Vector2.from_angle(k * PI * .5 - PI * .5) * s * (1.0 if k % 2 == 0 else .62)
		var w: Vector2 = d.orthogonal().normalized() * maxf(.8, s * .07)
		ci.draw_polygon(PackedVector2Array([at - w, at + d, at + w]), PackedColorArray([Color(1, 1, 1, .95 * a), Color(1, 1, 1, 0), Color(1, 1, 1, .95 * a)]))
	ci.draw_circle(at, maxf(1.0, s * .09), Color(1, 1, 1, a))
