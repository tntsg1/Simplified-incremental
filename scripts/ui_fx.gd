extends RefCounted
# Hand-drawn HUD pieces that follow the battlefield's art: pointer-driven
# buttons, a segmented boss bar and the doomsday-weapon cinematic overlay.

const INK := Color("ededed")
const GREY := Color("b4b4b4")
const DIM := Color("6a6a6a")
const ACCENT := Color("ffc94d")
const BG := Color("141414")
const ButtonShader = preload("res://assets/button_fx.gdshader")


static func ease_out(t: float, power: float = 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), power)


# Overlay added to a Button: tracks the pointer and drives the shader.
class FxLayer extends Control:
	var host: Button
	var mat: ShaderMaterial
	var buffer: BackBufferCopy
	var radius: float = 0.0
	var center: Vector2 = Vector2.ZERO
	var center_target: Vector2 = Vector2.ZERO
	var spot_alpha: float = 0.0
	var hovered: bool = false
	var amber: bool = false
	var motion_enabled: Callable
	var fill_from: float = 0.0
	var fill_target: float = 0.0
	var fill_time: float = .62
	var scale_velocity: float = 0.0
	var pressed: bool = false
	var pointer: Vector2 = Vector2.ZERO

	func setup(button: Button, preference: Callable) -> void:
		host = button
		motion_enabled = preference
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mat = ShaderMaterial.new()
		mat.shader = ButtonShader
		material = mat
		visible = false
		host.mouse_entered.connect(func():
			hovered = true
			center_target = host.get_local_mouse_position()
			if radius < .5: center = center_target)
		host.mouse_exited.connect(func():
			hovered = false
			center_target = host.get_local_mouse_position().clamp(Vector2.ZERO,host.size))
		host.button_down.connect(func():
			pressed = true
			if motion_enabled.call() and not host.disabled:
				scale_velocity -= 9.0)
		host.button_up.connect(func(): pressed = false)

	# The launcher's cubic-bezier(.16, 1, .3, 1), including its X mapping.
	static func pour_ease(t: float) -> float:
		if t >= 1.0: return 1.0
		if t <= 0.0: return 0.0
		var lo: float = 0.0
		var hi: float = 1.0
		for i in range(12):
			var u: float = (lo + hi) * .5
			var x: float = 3.0 * (1.0-u) * (1.0-u) * u * .16 + 3.0 * (1.0-u) * u * u * .3 + u*u*u
			if x < t: lo = u
			else: hi = u
		return 1.0 - pow(1.0 - (lo + hi) * .5, 3.0)

	func _process(delta: float) -> void:
		if host == null:
			return
		var live: bool = hovered and not host.disabled and host.is_visible_in_tree()
		var diag: float = host.size.length() + 8.0
		var enabled: bool = motion_enabled.call()
		if not enabled:
			radius = 0.0
			fill_target = 0.0
			fill_time = .62
			spot_alpha = 0.0
			scale_velocity = 0.0
			host.scale = Vector2.ONE
			visible = false
			buffer.copy_mode = BackBufferCopy.COPY_MODE_DISABLED
			return
		var target: float = diag if live else 0.0
		if target != fill_target:
			fill_from = radius
			fill_target = target
			fill_time = 0.0
		fill_time = minf(.62, fill_time + delta)
		radius = lerpf(fill_from, fill_target, pour_ease(fill_time / .62))
		spot_alpha = lerpf(spot_alpha, 1.0 if live else 0.0, 1.0 - exp(-delta * 12.0))
		pointer = pointer.lerp(host.get_local_mouse_position(), 1.0 - exp(-delta * 40.0))
		# Integrate real seconds in short steps; retain velocity on interruption.
		# Event emphasis (ultimate ready, purchases) keeps its separate tween.
		var emphasis: Variant = host.get_meta("spring_tween") if host.has_meta("spring_tween") else null
		if not (emphasis is Tween and emphasis.is_running()):
			var left: float = minf(delta, .1)
			var value: float = host.scale.x
			while left > .00001:
				var dt: float = minf(left, 1.0 / 120.0)
				var rest: float = .96 if pressed and live else 1.0
				scale_velocity += ((rest-value)*380.0-scale_velocity*20.0)*dt
				# Allow a larger event-emphasis scale to settle continuously too.
				value = clampf(value + scale_velocity*dt, minf(.88,value), maxf(1.08,value))
				left -= dt
			host.scale = Vector2.ONE * value
		var active: bool = radius > .5 or spot_alpha > .02
		visible = active
		# Full viewport coordinates keep text inversion correct under Web canvas
		# stretch; inactive buttons perform no screen copy at all.
		buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT if active else BackBufferCopy.COPY_MODE_DISABLED
		if not active:
			return
		# Moving or reversing the pour never teleports its origin.
		center = center.lerp(center_target, 1.0-exp(-delta*12.0))
		mat.set_shader_parameter("rect_size", host.size)
		var face: StyleBox = host.get_theme_stylebox("normal")
		mat.set_shader_parameter("corner", float(face.corner_radius_top_left) if face is StyleBoxFlat else 0.0)
		mat.set_shader_parameter("fill_center", center)
		mat.set_shader_parameter("fill_radius", radius)
		mat.set_shader_parameter("spot", pointer)
		mat.set_shader_parameter("spot_alpha", spot_alpha)
		mat.set_shader_parameter("tint", Color(1, .86, .55) if amber else Color.WHITE)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


static func decorate(button: Button, preference: Callable) -> FxLayer:
	# A back-buffer copy right before the layer, so each button inverts its own pixels.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_DISABLED
	button.add_child(copy)
	var fx := FxLayer.new()
	fx.buffer = copy
	fx.setup(button, preference)
	button.add_child(fx)
	return fx


static func hovered_button(viewport: Viewport) -> Button:
	var node: Node = viewport.gui_get_hovered_control()
	while node != null:
		if node is Button: return node
		node = node.get_parent()
	return null


# One reticle for the whole UI: it carries momentum between neighboring buttons.
# Drawing outside button nodes preserves container layout and click rectangles.
class PointerFrame extends Control:
	var suppressed := false
	var motion_enabled: Callable
	var target_rect: Callable
	var over_button: Callable
	var normal_style: Callable
	var button_mix: float = 0.0
	var normal_center: Vector2 = Vector2.ZERO
	var normal_radius: float = 13.0
	var spin: float = 0.0
	var lock: float = 0.0
	var normal_ink: Color = INK
	var corners: Array[Vector2] = []
	var velocities: Array[Vector2] = []
	var dot: Vector2 = Vector2.ZERO
	var opacity: float = 0.0
	var initialized: bool = false
	# 0: the original dot. 1: a glowing arrow (tip = hotspot) with the reticle kept as it was.
	# 2: the arrow, the reticle only once it locks onto something (a target, a part, a lever).
	var style_id: int = 0
	var test_point: Vector2 = Vector2.INF  # captures place the pointer here; the real mouse stays put
	var engaged: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 100
		visible = false

	func _process(delta: float) -> void:
		var mouse: Vector2 = get_global_mouse_position() if test_point == Vector2.INF else test_point
		var animated: bool = motion_enabled.call()
		if not initialized:
			dot = mouse
			normal_center = mouse
			for i in range(4):
				corners.append(mouse)
				velocities.append(Vector2.ZERO)
			initialized = true
		dot = dot.lerp(mouse, 1.0-exp(-delta*40.0)) if animated else mouse
		# Blank space uses the original rotating reticle; actionable buttons
		# transition to the frame. Neither state exposes the system cursor.
		visible = not suppressed and get_viewport().get_visible_rect().has_point(mouse)
		opacity = 1.0 if visible else 0.0
		if not visible: return
		var rect: Rect2 = target_rect.call(mouse)
		var button: bool = over_button.call()
		button_mix = move_toward(button_mix,1.0 if button else 0.0,delta*10.0) if animated else (1.0 if button else 0.0)
		var style: Dictionary = normal_style.call()
		spin = float(style.spin)
		lock = float(style.lock)
		normal_ink = style.ink
		var normal_target: Vector2 = dot if button else rect.get_center()
		var radius_target: float = 13.0 if button else rect.size.x*.5
		normal_center = normal_center.lerp(normal_target,1.0-exp(-delta*24.0)) if animated else normal_target
		normal_radius = lerpf(normal_radius,radius_target,1.0-exp(-delta*20.0)) if animated else radius_target
		# How far the reticle has left the pointer for something it locks on (style 2 shows it then).
		# (From where it is headed, not where it lags: a reticle never flickers up mid-split.)
		var reach_out: float = 0.0 if button else clampf(maxf(rect.size.x*.5-15.0, rect.get_center().distance_to(mouse)-2.0)/8.0, 0.0, 1.0)
		engaged = move_toward(engaged, reach_out, delta*8.0) if animated else reach_out
		var targets: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
		if style_id > 0 and not button:
			# Off buttons the four pieces are the arrow itself: its corners, riding the pointer.
			for i in range(4):
				targets[i] = dot + ARROW[SPLIT[i]]
			if button_mix <= 0.0:
				corners.assign(targets)
				velocities.fill(Vector2.ZERO)
				queue_redraw()
				return
		if not animated:
			corners.assign(targets)
			velocities.fill(Vector2.ZERO)
			queue_redraw()
			return
		var left: float = minf(delta, .1)
		while left > .00001:
			var dt: float = minf(left, 1.0/120.0)
			for i in range(4):
				velocities[i] += ((targets[i]-corners[i])*260.0-velocities[i]*24.0)*dt
				corners[i] += velocities[i]*dt
			left -= dt
		queue_redraw()

	func _draw() -> void:
		if not initialized: return
		var round_alpha: float = opacity*(1.0-button_mix)
		if style_id == 2:
			round_alpha *= engaged
		if round_alpha > .001:
			for j in range(4):
				var a: float = spin + PI*.25 + j*PI*.5
				draw_arc(normal_center,normal_radius,a-.32,a+.32,8,Color(Color.BLACK,round_alpha*.8),4.0,true)
				draw_arc(normal_center,normal_radius,a-.32,a+.32,8,Color(normal_ink,round_alpha),2.0,true)
			if lock > .5:
				for j in range(4):
					var direction := Vector2.from_angle(j*PI*.5)
					draw_line(normal_center+direction*(normal_radius+3),normal_center+direction*(normal_radius+9),Color(normal_ink,round_alpha*lock),1.5,true)
		if style_id > 0:
			draw_split_arrow()
			return
		for i in range(4):
			var p: Vector2 = corners[i]
			var direction := Vector2(1 if i in [0,3] else -1, 1 if i < 2 else -1)
			var reach: float = minf(9.0, corners[0].distance_to(corners[1])*.3)
			# Dark under-stroke keeps the frame legible over bright battle effects.
			for width in [3.5,1.5]:
				var ink: Color = Color(Color.BLACK,opacity*button_mix*.8) if width > 2.0 else Color(Color.WHITE,opacity*button_mix*.85)
				draw_line(p, p+Vector2(direction.x*reach,0), ink, width, true)
				draw_line(p, p+Vector2(0,direction.y*reach), ink, width, true)
		draw_circle(dot, 3.5, Color(Color.BLACK,opacity), false, 1.5, true)
		draw_circle(dot, 2.0, Color(Color.WHITE,opacity), true, -1, true)

	const ARROW: PackedVector2Array = [Vector2(0,0), Vector2(0,19), Vector2(4.8,14.6), Vector2(8.2,22.2), Vector2(11.2,20.9), Vector2(7.9,13.5), Vector2(14,13.5)]
	const CREAM := Color("fff4dc")
	# The arrow breaks into four pieces that become the button frame's corners: each piece is
	# the arrow's outline around one vertex (top-left, top-right, bottom-right, bottom-left).
	const SPLIT: Array[int] = [0, 6, 4, 1]

	func piece(i: int) -> PackedVector2Array:
		# Arrow-side shape of corner i, relative to its vertex: [arm A, arm B].
		var v: PackedVector2Array = ARROW
		var top_mid: Vector2 = (v[6] + v[0]) * .5
		var left_mid: Vector2 = (v[0] + v[1]) * .5
		match i:
			0: return PackedVector2Array([top_mid - v[0], left_mid - v[0]])
			1: return PackedVector2Array([top_mid - v[6], v[5] - v[6]])
			2: return PackedVector2Array([v[3] - v[4], v[5] - v[4]])
			_: return PackedVector2Array([left_mid - v[1], v[2] - v[1]])

	func stroke(line: PackedVector2Array, alpha: float) -> void:
		for layer in [[11.0,.05],[7.5,.09],[4.5,.16]]:
			draw_polyline(line, Color(ACCENT, alpha*float(layer[1])), float(layer[0]), true)
		draw_polyline(line, Color(Color.BLACK, alpha*.6), 3.2, true)
		draw_polyline(line, Color(ACCENT, alpha), 1.4, true)

	func draw_split_arrow() -> void:
		var m: float = button_mix
		if m <= .001:
			draw_arrow(dot, 1.0)
			return
		# The body fades as the pieces fly off; each piece bends from its bit of the arrow's
		# outline into a corner bracket (the same frame buttons always had, in the arrow's ink).
		var body: float = opacity*pow(1.0-m, 3.0)
		if body > .002:
			var pts := PackedVector2Array()
			for v in ARROW:
				pts.append(dot + v)
			draw_colored_polygon(pts, Color(CREAM, body))
			stroke(PackedVector2Array([pts[2], pts[3]]), body)
		var reach: float = minf(9.0, corners[0].distance_to(corners[1])*.3)
		for i in range(4):
			var direction := Vector2(1 if i in [0,3] else -1, 1 if i < 2 else -1)
			var arms: PackedVector2Array = piece(i)
			var across := Vector2(direction.x*reach, 0)
			var down := Vector2(0, direction.y*reach)
			# Bottom-left's arrow piece runs up the edge first, so its arms are the other way round.
			var bracket := PackedVector2Array([down, across] if i == 3 else [across, down])
			var p: Vector2 = corners[i]
			stroke(PackedVector2Array([p + arms[0].lerp(bracket[0], m), p, p + arms[1].lerp(bracket[1], m)]), opacity)

	func draw_arrow(tip: Vector2, size: float) -> void:
		# A plain arrow that glows in the theme gold, so it can be found over a full-screen
		# barrage: soft gold halo, a dark keyline against bright effects, gold rim, cream body.
		var pts := PackedVector2Array()
		for v in ARROW:
			pts.append(tip + v*size)
		var ring := pts.duplicate()
		ring.append(pts[0])
		for layer in [[11.0,.05],[7.5,.09],[4.5,.16]]:
			draw_polyline(ring, Color(ACCENT, opacity*float(layer[1])), float(layer[0]), true)
		draw_polyline(ring, Color(Color.BLACK, opacity*.6), 3.2, true)
		draw_colored_polygon(pts, Color(CREAM, opacity))
		draw_polyline(ring, Color(ACCENT, opacity), 1.4, true)


# Helps find the pointer without touching its shape (TODO 359), in three layers:
#  A  vernier rulers hugging the bent top and left edges of the tube: a window of fine ticks
#     travels with the pointer and swells around a sprung gold needle at its x / y;
#  E  a soft shadow in the arrow's own outline, so the gold arrow reads over the brightest blasts;
#  C  on a quick shake: segmented rings (the reticle's language) close in on the arrow, a gold
#     bloom breathes under it, and ripples run along both rulers into the needles.
# Drawn just before PointerFrame (same z), so the arrow itself is never covered or altered.
class CursorFinder extends Control:
	var frame: PointerFrame
	var unmap: Callable        # scene point behind the glass -> screen (cockpit.glass_unmap)
	var map: Callable          # screen -> scene behind the glass (cockpit.glass_map)
	var active: Callable       # rulers only while the battle is on screen
	var clock: float = 0.0
	var find: float = 0.0
	var find_hold: float = 0.0
	var ping: float = 0.0      # 1 the moment a shake is recognised
	var last_mouse: Vector2 = Vector2.INF
	var stroke_dir: Vector2 = Vector2.ZERO
	var stroke_len: float = 0.0
	var stroke_start: float = 0.0
	var flips: Array[float] = []
	var shown: float = 0.0     # rulers fade with `active`
	var needle := Vector2.ZERO # sprung needle positions (scene px): x on the top ruler, y on the left
	var needle_v := Vector2.ZERO
	var needle_ready: bool = false
	var shade: ImageTexture
	var bloom: GradientTexture2D
	var trail: Array[Vector3] = []   # recent arrow positions (x, y, time) for the red wake
	const WAKE := Color("ff4a3d")
	const WAKE_HOT := Color("ffd2c4")
	const WAKE_LIFE: float = .2
	const WAKE_MAX: float = 210.0
	const SHADE_PAD := Vector2(22, 22)
	const EDGE: float = 9.0        # ruler baseline, scene px inside the tube's top / left edge
	const STEP: float = 12.0
	const WINDOW: float = 250.0
	const SHAKE_STROKE := 45.0
	const SHAKE_STROKE_TIME := 0.3
	const SHAKE_FLIPS := 3
	const SHAKE_WINDOW := 1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 100
		shade = bake_shade()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(.35, Color(1, 1, 1, .45))
		bloom = GradientTexture2D.new()
		bloom.gradient = g
		bloom.fill = GradientTexture2D.FILL_RADIAL
		bloom.fill_from = Vector2(.5, .5)
		bloom.fill_to = Vector2(1.0, .5)
		bloom.width = 128
		bloom.height = 128

	static func eo(t: float, power: float = 3.0) -> float:
		return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), power)

	static func bake_shade() -> ImageTexture:
		# The arrow's silhouette, grown by a pixel and blurred: a shadow that keeps its shape.
		var w: int = 64
		var h: int = 72
		var poly := PackedVector2Array()
		for v in PointerFrame.ARROW:
			poly.append(v + SHADE_PAD)
		var a := PackedFloat32Array()
		a.resize(w*h)
		for y in range(h):
			for x in range(w):
				var q := Vector2(x + .5, y + .5)
				var inside: bool = Geometry2D.is_point_in_polygon(q, poly)
				if not inside:
					var c: Vector2 = Geometry2D.get_closest_point_to_segment(q, poly[0], poly[1])
					for i in range(poly.size()):
						var c2: Vector2 = Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i+1) % poly.size()])
						if q.distance_to(c2) < q.distance_to(c): c = c2
					inside = q.distance_to(c) < 2.4
				a[y*w + x] = 1.0 if inside else 0.0
		for radius in [4, 4, 3]:
			a = box_blur(a, w, h, radius, true)
			a = box_blur(a, w, h, radius, false)
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			for x in range(w):
				img.set_pixel(x, y, Color(0, 0, 0, clampf(a[y*w + x]*2.5, 0.0, 1.0)))
		return ImageTexture.create_from_image(img)

	static func box_blur(src: PackedFloat32Array, w: int, h: int, r: int, horizontal: bool) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		out.resize(src.size())
		for y in range(h):
			for x in range(w):
				var s: float = 0.0
				for k in range(-r, r + 1):
					var xx: int = x + k if horizontal else x
					var yy: int = y if horizontal else y + k
					if xx >= 0 and xx < w and yy >= 0 and yy < h:
						s += src[yy*w + xx]
				out[y*w + x] = s / float(2*r + 1)
		return out

	func _process(delta: float) -> void:
		clock += delta
		var mouse: Vector2 = frame.get_global_mouse_position() if frame.test_point == Vector2.INF else frame.test_point
		track_shake(mouse, delta)
		var on: bool = active.is_valid() and bool(active.call())
		shown = move_toward(shown, 1.0 if on else 0.0, delta*4.0)
		# The needles ride a stiff spring: they keep up with the hand, overshoot a hair and settle.
		var inside: Vector2 = mouse.clamp(Vector2.ZERO, get_viewport_rect().size)
		var seen: Vector2 = map.call(inside) if map.is_valid() else inside
		if not seen.is_finite(): seen = inside
		if not needle_ready:
			needle = seen
			needle_ready = true
		var left: float = minf(delta, .1)
		while left > .00001:
			var dt: float = minf(left, 1.0/120.0)
			needle_v += ((seen - needle)*900.0 - needle_v*42.0)*dt
			needle += needle_v*dt
			left -= dt
		ping = maxf(0.0, ping - delta/.45)
		var head: Vector2 = frame.dot + Vector2(5, 9)
		if trail.is_empty() or Vector2(trail[-1].x, trail[-1].y).distance_to(head) > 1.0:
			trail.append(Vector3(head.x, head.y, clock))
		while not trail.is_empty() and clock - trail[0].z > WAKE_LIFE:
			trail.pop_front()
		visible = frame.visible
		queue_redraw()

	func track_shake(mouse: Vector2, delta: float) -> void:
		if last_mouse != Vector2.INF:
			var d: Vector2 = mouse - last_mouse
			if d.length() > .5:
				var dir: Vector2 = d.normalized()
				if stroke_dir != Vector2.ZERO and stroke_dir.dot(dir) < -.2:
					# Only long, quick strokes count: careful aiming never sets it off.
					if stroke_len >= SHAKE_STROKE and clock - stroke_start <= SHAKE_STROKE_TIME:
						flips.append(clock)
					stroke_len = 0.0
					stroke_start = clock
				elif stroke_dir == Vector2.ZERO:
					stroke_start = clock
				stroke_dir = dir
				stroke_len += d.length()
			elif clock - stroke_start > SHAKE_STROKE_TIME:
				stroke_dir = Vector2.ZERO
				stroke_len = 0.0
		last_mouse = mouse
		while not flips.is_empty() and clock - flips[0] > SHAKE_WINDOW:
			flips.pop_front()
		if flips.size() >= SHAKE_FLIPS:
			if find < .05: ping = 1.0
			find = move_toward(find, 1.0, delta*6.0)
			find_hold = .35
		elif find_hold > 0.0:
			find_hold -= delta
		else:
			find = move_toward(find, 0.0, delta*1.8)

	func screen(p: Vector2) -> Vector2:
		return unmap.call(p) if unmap.is_valid() else p

	func _draw() -> void:
		if not frame.initialized or frame.opacity <= 0.0: return
		var a: float = frame.opacity
		var tip: Vector2 = frame.dot
		var f: float = eo(find, 2.0)
		var heart: Vector2 = tip + Vector2(5, 9)   # the arrow's visual centre
		draw_wake(heart, a)
		# C: a gold bloom breathing under the arrow while it is being found.
		if f > .01:
			var br: float = (34.0 + 6.0*sin(clock*7.0) + 40.0*ping)
			draw_texture_rect(bloom, Rect2(heart - Vector2.ONE*br, Vector2.ONE*br*2.0), false, Color(ACCENT, a*f*.28))
			draw_rings(heart, a*f)
		# E: the shadow, in the arrow's outline (fades while the arrow frames a button).
		var calm: float = a*(1.0 - frame.button_mix)
		if calm > .01:
			draw_texture(shade, tip - SHADE_PAD + Vector2(1.0, 1.5), Color(1, 1, 1, calm))
		# A: the rulers live behind the glass (RulerLayer), so the tube filter treats them like the HUD.

	func draw_wake(head: Vector2, a: float) -> void:
		# A red ribbon streaming from behind the arrow: thick and hot at the arrow, thinning and
		# fading along its path; it only exists while the mouse moves and retracts within 0.2 s.
		if trail.size() < 2 or a <= .01: return
		var pts := PackedVector2Array([head])
		var ages := PackedFloat32Array([0.0])
		var total: float = 0.0
		for i in range(trail.size() - 1, -1, -1):
			var q := Vector2(trail[i].x, trail[i].y)
			var step: float = pts[-1].distance_to(q)
			if step < .5: continue
			if total + step > WAKE_MAX:
				pts.append(pts[-1].move_toward(q, WAKE_MAX - total))
				ages.append(clock - trail[i].z)
				total = WAKE_MAX
				break
			total += step
			pts.append(q)
			ages.append(clock - trail[i].z)
		if pts.size() < 2 or total < 6.0: return
		# Resample evenly (6 px) so width and glow change smoothly, then draw a seamless strip:
		# shared normals at every joint, a soft halo that fades to nothing at its sides, a hot core.
		var even := PackedVector2Array([pts[0]])
		var life := PackedFloat32Array([1.0])
		var seg_i: int = 0
		var seg_pos: float = 0.0
		var walked: float = 0.0
		while true:
			walked += 6.0
			if walked >= total: break
			var need: float = 6.0
			while seg_i < pts.size() - 1:
				var seg_len: float = pts[seg_i].distance_to(pts[seg_i+1])
				if seg_pos + need <= seg_len:
					seg_pos += need
					break
				need -= seg_len - seg_pos
				seg_i += 1
				seg_pos = 0.0
			if seg_i >= pts.size() - 1: break
			var u: float = seg_pos / maxf(pts[seg_i].distance_to(pts[seg_i+1]), .001)
			even.append(pts[seg_i].lerp(pts[seg_i+1], u))
			life.append(1.0 - clampf(lerpf(ages[seg_i], ages[seg_i+1], u)/WAKE_LIFE, 0.0, 1.0))
		even.append(pts[-1])
		life.append(0.0)
		var n: int = even.size()
		if n < 2: return
		var normals := PackedVector2Array()
		normals.resize(n)
		for i in range(n):
			var d: Vector2 = even[mini(i+1, n-1)] - even[maxi(i-1, 0)]
			normals[i] = Vector2(-d.y, d.x).normalized() if d.length() > .001 else Vector2.UP
		var grow: float = clampf(total/40.0, 0.0, 1.0)
		for i in range(n - 1):
			var k0: float = 1.0 - float(i)/float(n-1)
			var k1: float = 1.0 - float(i+1)/float(n-1)
			var f0: float = a*k0*k0*life[i]*grow
			var f1: float = a*k1*k1*life[i+1]*grow
			var w0: float = lerpf(1.0, 6.5, k0)
			var w1: float = lerpf(1.0, 6.5, k1)
			var p0: Vector2 = even[i]
			var p1: Vector2 = even[i+1]
			var n0: Vector2 = normals[i]
			var n1: Vector2 = normals[i+1]
			# Halo: centre to each side, alpha falling to zero at the rim.
			for side in [-1.0, 1.0]:
				draw_primitive(PackedVector2Array([p0, p1, p1 + n1*w1*2.6*side, p0 + n0*w0*2.6*side]),
					PackedColorArray([Color(WAKE, f0*.42), Color(WAKE, f1*.42), Color(WAKE, 0.0), Color(WAKE, 0.0)]), PackedVector2Array())
			# Core: a slim hot line, whiter toward the arrow.
			var c0: Color = Color(WAKE.lerp(WAKE_HOT, k0*k0*.55), f0)
			var c1: Color = Color(WAKE.lerp(WAKE_HOT, k1*k1*.55), f1)
			draw_primitive(PackedVector2Array([p0 - n0*w0*.38, p1 - n1*w1*.38, p1 + n1*w1*.38, p0 + n0*w0*.38]),
				PackedColorArray([c0, c1, c1, c0]), PackedVector2Array())

	func draw_rings(c: Vector2, k: float) -> void:
		# Two rings of four arcs, rotating, accelerating in from far out; each glows gold
		# over a dark keyline, and brightens as it closes on the arrow.
		for j in range(2):
			var phase: float = fposmod(clock*1.6 + j*.5, 1.0)
			var t: float = phase*phase
			var radius: float = lerpf(150.0, 24.0, t)
			var alpha: float = k*smoothstep(0.0, .2, phase)*(1.0 - smoothstep(.85, 1.0, phase))
			var span: float = lerpf(.22, .55, t)
			var turn: float = clock*(1.2 if j == 0 else -1.2) + j*.4
			for q in range(4):
				var mid: float = turn + q*PI*.5 + PI*.25
				for layer in [[9.0, .07], [5.0, .16]]:
					draw_arc(c, radius, mid - span, mid + span, 16, Color(ACCENT, alpha*float(layer[1])), float(layer[0]), true)
				draw_arc(c, radius, mid - span, mid + span, 16, Color(Color.BLACK, alpha*.55), 4.0, true)
				draw_arc(c, radius, mid - span, mid + span, 16, Color(ACCENT.lerp(Color.WHITE, t*.5), alpha), 1.8, true)
		if ping > .01:
			# The moment it is recognised: one quick ring snapping out from the arrow.
			var r2: float = lerpf(18.0, 70.0, eo(1.0 - ping, 2.0))
			draw_arc(c, r2, 0.0, TAU, 48, Color(Color.WHITE, k*ping*.8), 1.6, true)

# The rulers of CursorFinder, drawn behind the tube's glass (main puts this node just before the
# cockpit), so they bend, fringe, scan and vignette exactly like the HUD around them.
class RulerLayer extends Control:
	var finder: CursorFinder

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		visible = is_instance_valid(finder) and finder.visible and finder.shown > .01
		if visible: queue_redraw()

	func _draw() -> void:
		var a: float = finder.frame.opacity*finder.shown
		if a <= .01: return
		var f: float = CursorFinder.eo(finder.find, 2.0)
		ruler(true, a, f)
		ruler(false, a, f)

	func ruler(top: bool, a: float, f: float) -> void:
		var view: Vector2 = get_viewport_rect().size
		var at: float = finder.needle.x if top else finder.needle.y
		var limit: float = view.x if top else view.y
		var inward := Vector2(0, 1) if top else Vector2(1, 0)
		var start: float = floorf((at - CursorFinder.WINDOW)/CursorFinder.STEP)*CursorFinder.STEP
		var s: float = start
		var line := PackedVector2Array()
		var shades := PackedColorArray()
		while s <= at + CursorFinder.WINDOW:
			if s >= 30.0 and s <= limit - 30.0:
				var d: float = absf(s - at)
				var fade: float = 1.0 - (d/CursorFinder.WINDOW)*(d/CursorFinder.WINDOW)
				var near: float = exp(-(d*d)/(2.0*60.0*60.0))
				# While shaking, ripples run along the ruler into the needle.
				var ripple: float = f*maxf(0.0, sin(d/34.0 + finder.clock*13.0))*fade
				var major: bool = int(roundf(s/CursorFinder.STEP)) % 5 == 0
				var length: float = (4.0 if not major else 7.0)*(1.0 + 1.3*near) + 3.0*ripple
				var base: Vector2 = (Vector2(s, CursorFinder.EDGE) if top else Vector2(CursorFinder.EDGE, s))
				var col: Color = INK.lerp(ACCENT, clampf(near*1.2 + ripple, 0.0, 1.0))
				var alpha: float = minf(1.0, a*fade*(.32 + .65*near + .5*ripple))
				draw_line(base, base + inward*length, Color(col, alpha), 1.4 if major else 1.0, true)
				line.append(base)
				shades.append(Color(INK.lerp(ACCENT, near), a*fade*(.16 + .3*near)))
			s += CursorFinder.STEP
		# A fine baseline under the ticks, fading out with the window.
		if line.size() > 1:
			draw_polyline_colors(line, shades, 1.0, true)
		# The finder.needle: a slim gold wedge on the edge with a fine line into the screen, softly lit.
		var p: Vector2 = (Vector2(at, CursorFinder.EDGE - 3.0) if top else Vector2(CursorFinder.EDGE - 3.0, at))
		var along := Vector2(1, 0) if top else Vector2(0, 1)
		var lit: float = .55 + .45*f + .35*finder.ping
		var stretch: float = clampf(absf(finder.needle_v.x if top else finder.needle_v.y)*.004, 0.0, 6.0)
		var half: float = 6.0 + 2.0*f + stretch
		var depth: float = 10.0 + 3.0*f
		for layer in [[16.0, .05], [10.0, .09], [6.0, .16]]:
			draw_line(p, p + inward*(depth + 12.0), Color(ACCENT, a*lit*float(layer[1])), float(layer[0]), true)
		var wedge := PackedVector2Array([p - along*half, p + along*half, p + inward*depth])
		var ring := wedge.duplicate()
		ring.append(wedge[0])
		draw_polyline(ring, Color(Color.BLACK, a*.6), 3.0, true)
		draw_colored_polygon(wedge, Color(ACCENT, a*(.85 + .15*f)))
		draw_line(p + inward*depth, p + inward*(depth + 10.0 + 6.0*f), Color(ACCENT, a*.7*lit), 1.2, true)


# Segmented boss health: lights up on arrival, trails damage, sheds chunks.
class BossBar extends Control:

	static func eo(t: float, power: float = 3.0) -> float:
		return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), power)
	const SEGMENTS: int = 48
	var shown: float = 1.0
	var target: float = 1.0
	var shake: float = 0.0
	var intro: float = 0.0
	var clock: float = 0.0
	var chips: Array[Dictionary] = []
	var name_text: String = ""
	var timer_text: String = ""
	var font: Font

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		font = get_theme_font("font", "Label")

	func reset(value: float = 1.0) -> void:
		shown = clampf(value, 0.0, 1.0)
		target = shown
		shake = 0.0
		intro = 0.0
		chips.clear()

	func set_hp(value: float) -> void:
		value = clampf(value, 0.0, 1.0)
		if value < target - .001:
			var lost: float = target - value
			shake = minf(1.0, shake + lost * 18.0 + .08)
			if lost > .03:
				# A big blow breaks whole segments off the bar.
				var w: float = size.x / SEGMENTS
				var from: int = int(floor(value * SEGMENTS))
				var to: int = int(ceil(target * SEGMENTS))
				for s in range(from, to):
					chips.append({"x": s * w, "vx": randf_range(-40, 90), "vy": randf_range(-160, -60), "age": 0.0, "spin": randf_range(-6, 6)})
		target = value

	func _process(delta: float) -> void:
		clock += delta
		intro = minf(1.0, intro + delta / .9)
		shown = lerpf(shown, target, 1.0 - exp(-delta * 16.0))
		shake = maxf(0.0, shake - delta * 4.0)
		for i in range(chips.size() - 1, -1, -1):
			var c: Dictionary = chips[i]
			c.age = float(c.age) + delta
			c.vy = float(c.vy) + 520.0 * delta
			if float(c.age) > .9:
				chips.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		var jitter := Vector2(sin(clock * 90.0), cos(clock * 77.0)) * shake * 3.0
		var bar_y: float = 34.0
		var h: float = 9.0
		var w: float = size.x / SEGMENTS
		var low: bool = target < .25
		var pulse: float = .5 + .5 * sin(clock * 9.0) if low else 0.0
		# Title and countdown.
		var reveal: float = eo(intro / .6)
		draw_string(font, Vector2(0, 18) + jitter * .3, name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(INK, reveal))
		var tw: float = font.get_string_size(timer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, Vector2(size.x - tw, 18), timer_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(ACCENT, reveal))
		# Bracket frame draws in from the centre.
		var open: float = eo(intro / .5)
		var half: float = size.x * .5 * open
		var mid: float = size.x * .5
		for side in [-1.0, 1.0]:
			var x0: float = mid + side * half
			draw_line(Vector2(x0, bar_y - 5), Vector2(x0, bar_y + h + 5), Color(INK, .7 * open), 1.0)
			draw_line(Vector2(x0, bar_y - 5), Vector2(x0 - side * 8, bar_y - 5), Color(INK, .7 * open), 1.0)
			draw_line(Vector2(x0, bar_y + h + 5), Vector2(x0 - side * 8, bar_y + h + 5), Color(INK, .7 * open), 1.0)
		for s in range(SEGMENTS):
			var x: float = s * w
			var lit_at: float = float(s) / SEGMENTS
			var on: float = clampf((intro * 1.4 - lit_at) * 6.0, 0.0, 1.0)
			var rect := Rect2(Vector2(x + 1, bar_y) + jitter, Vector2(w - 2, h))
			var frac: float = (s + 1.0) / SEGMENTS
			if frac <= shown + .0001:
				var col: Color = INK.lerp(ACCENT, pulse * .7)
				draw_rect(rect, Color(col, on))
			else:
				draw_rect(rect, Color(1, 1, 1, .08 * on))
		# Quarter ticks.
		for q in [.25, .5, .75]:
			var x: float = size.x * q
			draw_line(Vector2(x, bar_y + h + 3), Vector2(x, bar_y + h + 8), Color(GREY, .6 * open), 1.0)
		# Head marker riding the edge of the remaining health.
		var head_x: float = size.x * shown
		draw_line(Vector2(head_x, bar_y - 7) + jitter, Vector2(head_x, bar_y + h + 7) + jitter, Color(1, 1, 1, .9 * open), 2.0)
		var pct: String = "%.1f%%" % (target * 100.0)
		draw_string(font, Vector2(clampf(head_x - 18, 0, size.x - 40), bar_y + h + 24), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(GREY, open))
		for c in chips:
			var k: float = float(c.age) / .9
			var p := Vector2(float(c.x) + float(c.vx) * float(c.age), bar_y + float(c.vy) * float(c.age) * .5 + 260.0 * float(c.age) * float(c.age))
			draw_set_transform(p + Vector2(w * .5, h * .5), float(c.spin) * float(c.age), Vector2.ONE)
			draw_rect(Rect2(Vector2(-w * .5 + 1, -h * .5), Vector2(w - 2, h)), Color(ACCENT, 1.0 - k))
			draw_set_transform(Vector2.ZERO)


# Full-screen cinematic for a doomsday weapon: bars, vignette, title card.
class UltOverlay extends Control:

	static func eo(t: float, power: float = 3.0) -> float:
		return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), power)
	var t: float = -1.0
	var dur: float = 3.0
	var title: String = ""
	var subtitle: String = ""
	var font: Font
	var vignette: GradientTexture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		font = get_theme_font("font", "Label")
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0))
		g.set_color(1, Color(0, 0, 0, .5))
		g.set_offset(0, .6)
		vignette = GradientTexture2D.new()
		vignette.gradient = g
		vignette.fill = GradientTexture2D.FILL_RADIAL
		vignette.fill_from = Vector2(.5, .5)
		vignette.fill_to = Vector2(1.0, .5)
		vignette.width = 256
		vignette.height = 256

	func play(name: String, english: String, length: float) -> void:
		title = name
		subtitle = english
		dur = length
		t = 0.0

	func _process(delta: float) -> void:
		if t < 0.0:
			return
		t += delta
		if t > dur + .6:
			t = -1.0
		queue_redraw()

	func _draw() -> void:
		if t < 0.0:
			return
		var w: float = size.x
		var h: float = size.y
		var inn: float = eo(t / .7)
		var out: float = eo((t - dur) / .6) if t > dur else 0.0
		var k: float = inn * (1.0 - out)
		# Narrow letterbox bars glide in; the field itself never darkens.
		var bar: float = 40.0 * k
		draw_rect(Rect2(0, 0, w, bar), Color(0, 0, 0, .96))
		draw_rect(Rect2(0, h - bar, w, bar), Color(0, 0, 0, .96))
		draw_line(Vector2(0, bar), Vector2(w, bar), Color(1, 1, 1, .25 * k), 1.0)
		draw_line(Vector2(0, h - bar), Vector2(w, h - bar), Color(1, 1, 1, .25 * k), 1.0)
		# Title card: glyphs rise one by one, then the whole card lifts away.
		var card_in: float = clampf(t / 1.1, 0.0, 1.0)
		var card_out: float = eo((t - 1.6) / .7)
		if card_out >= 1.0:
			return
		var cy: float = h * .3 - card_out * 40.0
		var size_px: int = 64
		var spacing: float = 26.0
		var glyphs: PackedStringArray = []
		for i in range(title.length()):
			glyphs.append(title.substr(i, 1))
		var widths: Array[float] = []
		var total: float = 0.0
		for g in glyphs:
			var gw: float = font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
			widths.append(gw)
			total += gw + spacing
		total -= spacing
		var x: float = w * .5 - total * .5
		for i in range(glyphs.size()):
			var local: float = clampf((t - .12 - i * .07) / .5, 0.0, 1.0)
			var e: float = eo(local, 4.0)
			var a: float = e * (1.0 - card_out)
			var lift: float = (1.0 - e) * 26.0
			draw_string_outline(font, Vector2(x, cy + lift), glyphs[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 8, Color(0, 0, 0, .6 * a))
			draw_string(font, Vector2(x, cy + lift), glyphs[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1, 1, 1, a))
			x += widths[i] + spacing
		# A hairline draws out from the centre under the title.
		var line: float = eo((t - .25) / .7) * (1.0 - card_out)
		draw_line(Vector2(w * .5 - 260 * line, cy + 26), Vector2(w * .5 + 260 * line, cy + 26), Color(1, 1, 1, .55 * line), 1.0)
		var sub_a: float = clampf((t - .5) / .5, 0.0, 1.0) * (1.0 - card_out)
		var spaced: String = ""
		for i in range(subtitle.length()):
			spaced += subtitle.substr(i, 1) + (" " if i < subtitle.length() - 1 else "")
		var sw: float = font.get_string_size(spaced, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2(w * .5 - sw * .5, cy + 52), spaced, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ACCENT, sub_a))


# Click feedback: a white flash through the button, corner brackets bursting
# outward, and sparks fired from the exact click point.
class ClickBurst extends Control:
	var t: float = 0.0
	var box: Rect2
	var hit: Vector2
	var col: Color = Color.WHITE
	var big: bool = false
	var sparks: Array[Vector2] = []

	static func eo(x: float, power: float = 3.0) -> float:
		return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), power)

	func setup(rect: Rect2, at: Vector2, amber: bool, large: bool) -> void:
		box = rect
		hit = at
		big = large
		col = Color("ffc94d") if amber else Color.WHITE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 50
		var n: int = 16 if large else 10
		for i in range(n):
			var a: float = TAU * i / n + randf_range(-.2, .2)
			sparks.append(Vector2.from_angle(a) * randf_range(60.0, 150.0) * (1.6 if large else 1.0))

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t > .6:
			queue_free()

	func _draw() -> void:
		var k: float = t / .6
		# Flash through the button body.
		var flash: float = pow(maxf(0.0, 1.0 - t / .2), 2.0)
		if flash > 0.0:
			draw_rect(box, Color(col, .55 * flash))
		# Corner brackets fly outward and fade.
		var push: float = eo(t / .45) * (22.0 if big else 14.0)
		var arm: float = 12.0
		var a: float = clampf(1.0 - t / .45, 0.0, 1.0)
		var r: Rect2 = box.grow(push + 2.0)
		var corners: Array = [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]
		for c in corners:
			var p: Vector2 = c[0]
			var d: Vector2 = c[1]
			draw_line(p, p + Vector2(d.x * arm, 0), Color(col, a), 1.6)
			draw_line(p, p + Vector2(0, d.y * arm), Color(col, a), 1.6)
		# Thin outline that races outward.
		draw_rect(box.grow(eo(t / .5) * (34.0 if big else 20.0)), Color(col, (1.0 - k) * .35), false, 1.0)
		# Sparks from the click point.
		for s in sparks:
			var travel: float = eo(t / .5, 2.5)
			var p: Vector2 = hit + s * travel
			var tail: Vector2 = hit + s * maxf(0.0, travel - .12)
			draw_line(tail, p, Color(col, (1.0 - k) * .9), 1.4)


# Screen-space cinematics for the big beats: boss entrance, boss destroyed and
# the scale jump (destroyed stamp, then hyperspace and the new chapter card).
class Cinema extends Control:
	const EndingScene = preload("res://scripts/ending_scene.gd")
	var ending_scene: Control  # the ending (ending_scene.gd) while it plays or holds its archive
	var reduced_effects := false

	func ending_active() -> bool:
		return kind == "ending" and is_instance_valid(ending_scene)

	func skip_ending() -> void:
		# Esc / Skip: jump to the Honor Archive.
		if ending_active():
			ending_scene.skip()

	func start_ending(game: Control, record: Dictionary) -> void:
		stop_ending()
		kind = "ending"
		t = 0.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		ending_scene = EndingScene.new()
		add_child(ending_scene)
		move_child(ending_scene, 0)
		ending_scene.setup(game, self, record)

	func stop_ending() -> void:
		if is_instance_valid(ending_scene):
			ending_scene.queue_free()
		ending_scene = null
		if kind == "ending":
			kind = ""
			t = -1.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()
	var kind: String = ""
	var t: float = -1.0
	var dur: float = 2.5
	var title: String = ""
	var sub: String = ""
	var extra: String = ""
	var number: String = ""
	var from_text: String = ""
	var to_text: String = ""
	var font: Font
	var vignette: GradientTexture2D
	var streaks: Array[Vector3] = []

	static func eo(x: float, power: float = 3.0) -> float:
		return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), power)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		font = get_theme_font("font", "Label")
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0))
		g.set_color(1, Color(0, 0, 0, .82))
		g.set_offset(0, .4)
		vignette = GradientTexture2D.new()
		vignette.gradient = g
		vignette.fill = GradientTexture2D.FILL_RADIAL
		vignette.fill_from = Vector2(.5, .5)
		vignette.fill_to = Vector2(1.0, .5)
		for i in range(160):
			streaks.append(Vector3(randf() * TAU, randf(), randf_range(.4, 1.0)))

	func play(what: String, length: float, a: String, b: String, c: String = "", n: String = "", from: String = "", to: String = "") -> void:
		if ending_active():
			return
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		kind = what
		dur = length
		title = a
		sub = b
		extra = c
		number = n
		from_text = from
		to_text = to
		t = 0.0

	func _process(delta: float) -> void:
		if t < 0.0:
			return
		t += delta
		if kind == "ending":
			# The ending holds on its archive until the player picks what next.
			if not is_instance_valid(ending_scene):
				t = -1.0
			return
		if t > dur + .2:
			t = -1.0
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func glyphs(text: String, center: Vector2, px: int, spacing: float, start: float, step: float, col: Color, fade: float, rise_px: float = 28.0) -> void:
		text = TranslationServer.translate(text)
		if TranslationServer.get_locale().begins_with("en"):
			spacing = minf(spacing, 3.0)
			step = minf(step, .025)
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + spacing * text.length()
			px = mini(px, maxi(22, int(px * size.x * .86 / maxf(1.0, width))))
		var widths: Array[float] = []
		var total: float = 0.0
		for i in range(text.length()):
			var gw: float = font.get_string_size(text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			widths.append(gw)
			total += gw + spacing
		total -= spacing
		var x: float = center.x - total * .5
		for i in range(text.length()):
			var e: float = eo((t - start - i * step) / .55, 4.0)
			var a: float = e * fade
			if a > .003:
				var p := Vector2(x, center.y + (1.0 - e) * rise_px)
				draw_string_outline(font, p, text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0, 0, 0, .55 * a))
				draw_string(font, p, text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, a))
			x += widths[i] + spacing

	func spaced(text: String) -> String:
		var out: String = ""
		for i in range(text.length()):
			out += text.substr(i, 1) + (" " if i < text.length() - 1 else "")
		return out

	func centered(text: String, pos: Vector2, px: int, col: Color) -> void:
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, Vector2(pos.x - w * .5, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

	func bars(k: float, height: float = 70.0) -> void:
		var h: float = height * k
		draw_rect(Rect2(0, 0, size.x, h), Color(0, 0, 0, .96))
		draw_rect(Rect2(0, size.y - h, size.x, h), Color(0, 0, 0, .96))
		draw_line(Vector2(0, h), Vector2(size.x, h), Color(1, 1, 1, .22 * k), 1.0)
		draw_line(Vector2(0, size.y - h), Vector2(size.x, size.y - h), Color(1, 1, 1, .22 * k), 1.0)

	func stamp(at: float, length: float, big: String, small: String, reward: String) -> void:
		big = TranslationServer.translate(big)
		# Slams in oversized, settles, then fades away.
		var k: float = clampf((t - at) / .32, 0.0, 1.0)
		if k <= 0.0:
			return
		var out: float = eo((t - at - length + .45) / .45)
		var fade: float = 1.0 - out
		if fade <= 0.0:
			return
		var scale: float = lerpf(1.9, 1.0, eo(k, 4.0))
		var c := Vector2(size.x * .5, size.y * .42)
		for i in range(28):
			var a: float = i * TAU / 28 + .1
			var r0: float = 120.0 + eo(k) * 60.0
			var r1: float = r0 + 40.0 + eo((t - at) / .7) * 420.0
			draw_line(c + Vector2.from_angle(a) * r0, c + Vector2.from_angle(a) * r1, Color(1, 1, 1, .22 * fade * (1.0 - eo((t - at) / 1.2))), 1.0)
		draw_set_transform(c, 0, Vector2.ONE * scale)
		var w: float = font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x
		draw_string_outline(font, Vector2(-w * .5, 18), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, 10, Color(0, 0, 0, .7 * fade * k))
		draw_string(font, Vector2(-w * .5, 18), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color(1, 1, 1, fade * k))
		draw_set_transform(Vector2.ZERO)
		var rule: float = eo((t - at - .2) / .5) * fade
		draw_line(c + Vector2(-300 * rule, 46), c + Vector2(300 * rule, 46), Color(ACCENT, .8 * rule), 1.5)
		centered(spaced(small), c + Vector2(0, 76), 14, Color(ACCENT, rule))
		if reward != "":
			centered(reward, c + Vector2(0, 112), 22, Color(1, 1, 1, eo((t - at - .45) / .4) * fade))

	func _draw() -> void:
		if t < 0.0:
			return
		if kind == "ending":
			return
		var w: float = size.x
		var h: float = size.y
		var c := Vector2(w * .5, h * .5)
		var k: float = eo(t / .4) * (1.0 - eo((t - dur + .5) / .5))
		match kind:
			"boss":
				draw_texture_rect(vignette, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, k))
				bars(k, 64.0)
				# Hazard bands with a scrolling ticker.
				for band_y in [64.0 * k - 18.0, h - 64.0 * k]:
					draw_rect(Rect2(0, band_y, w, 18), Color(0, 0, 0, .9 * k))
					var off: float = fmod(t * 120.0, 36.0)
					var x: float = -36.0 + off
					while x < w + 36.0:
						draw_colored_polygon(PackedVector2Array([Vector2(x, band_y + 18), Vector2(x + 12, band_y + 18), Vector2(x + 24, band_y), Vector2(x + 12, band_y)]), Color(ACCENT, .85 * k))
						x += 36.0
				var ticker: String = TranslationServer.translate("WARNING   ·   巨型威胁接近   ·   ")
				var tw: float = font.get_string_size(ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var tx: float = -fmod(t * 160.0, tw)
				while tx < w:
					draw_string(font, Vector2(tx, 64.0 * k + 18), ticker, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ACCENT, .9 * k))
					tx += tw
				# The edge frame pulses three times.
				var pulse: float = maxf(0.0, sin(t * 7.5)) * (1.0 - clampf(t / 1.6, 0.0, 1.0))
				draw_rect(Rect2(Vector2(6, 6), size - Vector2(12, 12)), Color(ACCENT, .6 * pulse), false, 3.0)
				var fade: float = 1.0 - eo((t - dur + .7) / .6)
				glyphs(title, Vector2(w * .5, h * .34), 66, 22.0, .25, .07, Color.WHITE, fade)
				var line: float = eo((t - .5) / .6) * fade
				draw_line(Vector2(w * .5 - 280 * line, h * .34 + 26), Vector2(w * .5 + 280 * line, h * .34 + 26), Color(ACCENT, .7 * line), 1.5)
				centered(spaced(sub), Vector2(w * .5, h * .34 + 54), 14, Color(ACCENT, line))
			"clear":
				draw_texture_rect(vignette, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, k * .8))
				bars(k, 56.0)
				stamp(.05, dur, title, sub, extra)
			"jump":
				# Phase one: the destroyed stamp. Phase two: hyperspace and the chapter card.
				draw_texture_rect(vignette, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, k))
				bars(k, 70.0)
				stamp(.05, 2.3, TranslationServer.translate("核心升级成功"), "CORE UPGRADED", extra)
				var warp: float = clampf((t - 1.6) / 1.4, 0.0, 1.0) * (1.0 - clampf((t - dur + 1.2) / 1.2, 0.0, 1.0))
				var speed: float = sin(warp * PI * .5)
				if warp > 0.0:
					for s in streaks:
						var depth: float = fmod(s.y + t * (.25 + speed * 1.6) * s.z, 1.0)
						var r: float = pow(depth, 2.2) * w * .75
						var reach: float = (14.0 + 220.0 * speed) * depth
						var p0: Vector2 = c + Vector2.from_angle(s.x) * r
						var p1: Vector2 = c + Vector2.from_angle(s.x) * (r + reach)
						draw_line(p0, p1, Color(1, 1, 1, warp * depth * .8), 1.0 + depth)
				var card: float = clampf((t - 2.6) / .5, 0.0, 1.0)
				if card > 0.0:
					var fade: float = 1.0 - eo((t - dur + .7) / .6)
					# A giant chapter number drifts behind the card.
					var drift: float = (t - 2.6) * 22.0
					var nw: float = font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 260).x
					draw_string(font, Vector2(w * .5 - nw * .5 + 80 - drift, h * .5 + 80), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 260, Color(1, 1, 1, .07 * eo(card) * fade))
					centered(spaced("SCALE  " + number), Vector2(w * .5, h * .3), 13, Color(GREY, eo(card) * fade))
					glyphs(title, Vector2(w * .5, h * .44), 84, 30.0, 2.75, .09, Color.WHITE, fade, 36.0)
					var line: float = eo((t - 3.1) / .7) * fade
					draw_line(Vector2(w * .5 - 320 * line, h * .44 + 30), Vector2(w * .5 + 320 * line, h * .44 + 30), Color(1, 1, 1, .5 * line), 1.0)
					centered(spaced(sub), Vector2(w * .5, h * .44 + 60), 14, Color(ACCENT, line))
					# The scale readout flips from the old scale to the new one.
					var flip: float = clampf((t - 3.6) / .5, 0.0, 1.0)
					var readout: String = from_text if flip < .5 else to_text
					var squash: float = absf(cos(flip * PI))
					draw_set_transform(Vector2(w * .5, h * .44 + 108), 0, Vector2(1.0, maxf(.05, squash)))
					var rw: float = font.get_string_size(readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
					draw_string(font, Vector2(-rw * .5, 9), readout, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, line))
					draw_set_transform(Vector2.ZERO)


# Continue: a short restore sequence, then a hexagonal iris opens from the
# defense core onto the live battle. Battle time is held by the caller.
class Resume extends Control:
	const LOAD := 0.7
	const OPEN := 0.8
	var t: float = -1.0
	var core := Vector2.ZERO
	var title := ""
	var sub := ""
	var font: Font

	static func eo(x: float, p: float = 3.0) -> float:
		return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), p)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		font = get_theme_font("font", "Label")

	func play(at: Vector2, chapter: String, detail: String) -> void:
		core = at
		title = chapter
		sub = detail
		t = 0.0
		show()

	func active() -> bool:
		return t >= 0.0

	# 0 while the battle is hidden, easing to 1 as the iris finishes opening.
	func time_gate() -> float:
		if t < 0.0:
			return 1.0
		return eo((t - LOAD - OPEN * .35) / (OPEN * .65), 2.0)

	func _process(delta: float) -> void:
		if t < 0.0:
			return
		t += minf(delta, .05)
		if t > LOAD + OPEN + .05:
			t = -1.0
			hide()
		queue_redraw()

	func hexagon(c: Vector2, r: float, rot: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in range(6):
			p.append(c + Vector2.from_angle(rot + i * TAU / 6) * r)
		return p

	func _draw() -> void:
		if t < 0.0:
			return
		var w: float = size.x
		var h: float = size.y
		var mid := Vector2(w * .5, h * .5)
		var open: float = eo((t - LOAD) / OPEN, 2.2)
		var reach: float = size.length() * 1.1
		var hole: float = open * reach
		var rot: float = t * .9
		var hex := hexagon(core, hole, rot)
		var far := hexagon(core, reach * 3.0, rot)
		var ink := Color(.043, .043, .043)
		if hole < 1.0:
			draw_rect(Rect2(Vector2.ZERO, size), ink)
		else:
			for i in range(6):
				var j: int = (i + 1) % 6
				draw_colored_polygon(PackedVector2Array([hex[i], hex[j], far[j], far[i]]), ink)
			var edge := hex.duplicate()
			edge.append(edge[0])
			draw_polyline(edge, Color(1, 1, 1, (1.0 - open) * .9), 2.0, true)
			var inner := hexagon(core, hole * .92, rot)
			inner.append(inner[0])
			draw_polyline(inner, Color(1, 1, 1, (1.0 - open) * .25), 1.0, true)
		# Loader, lifted away as the iris opens.
		var gone: float = eo((t - LOAD + .08) / .3)
		var a: float = (1.0 - gone)
		if a <= 0.0:
			return
		var load_k: float = eo(t / LOAD, 2.0)
		var c := mid + Vector2(0, -40 - gone * 24)
		for j in range(3):
			var r: float = lerpf(90.0 + j * 34.0, 22.0 + j * 9.0, load_k)
			var ring := hexagon(c, r, t * (2.4 if j % 2 == 0 else -1.9) + j)
			ring.append(ring[0])
			draw_polyline(ring, Color(1, 1, 1, a * (.75 - j * .2)), 1.4, true)
		draw_colored_polygon(hexagon(c, 7.0 + 3.0 * sin(t * 18.0), 0), Color(1, 1, 1, a))
		var tw: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(font, Vector2(mid.x - tw * .5, c.y + 104), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, a))
		var sw: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2(mid.x - sw * .5, c.y + 130), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, .79, .3, a))
		var bar := 260.0
		var y: float = c.y + 152
		draw_line(Vector2(mid.x - bar * .5, y), Vector2(mid.x + bar * .5, y), Color(1, 1, 1, .15 * a), 2.0)
		draw_line(Vector2(mid.x - bar * .5, y), Vector2(mid.x - bar * .5 + bar * load_k, y), Color(1, 1, 1, a), 2.0)
		draw_circle(Vector2(mid.x - bar * .5 + bar * load_k, y), 3.0, Color(1, 1, 1, a))
		var pct := "RESTORING CAMPAIGN  %d%%" % int(load_k * 100)
		var pw: float = font.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(mid.x - pw * .5, y + 22), pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(.7, .7, .7, a))
