extends ColorRect
# A short bend of the whole picture (ending_warp.gdshader) for the zone map's entry and exit
# (TODO 424). "in": the battle is drawn into the core and darkens (then the map opens from that
# point); "out": the battle pushes out from the core and settles (after the map dives in).

var kind: String = "in"
var t: float = 0.0
var length: float = .32
var done: Callable
var fired: bool = false

func setup(k: String, seconds: float, callback: Callable = Callable()) -> void:
	kind = k
	length = seconds
	done = callback
	mouse_filter = Control.MOUSE_FILTER_STOP if k == "in" else Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/ending_warp.gdshader")
	material = sm
	color = Color.WHITE

func _process(delta: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	t += delta
	var q: float = clampf(t / length, 0.0, 1.0)
	var sm: ShaderMaterial = material
	sm.set_shader_parameter("aspect", Vector2(size.x / maxf(1.0, size.y), 1.0))
	if kind == "in":
		var e: float = q * q * q
		sm.set_shader_parameter("pull", 1.1 * e)
		sm.set_shader_parameter("twist", .9 * e)
		sm.set_shader_parameter("chroma", 2.5 * e)
		sm.set_shader_parameter("hole", 1.0 * e)
	else:
		var f: float = pow(1.0 - q, 3.0)
		sm.set_shader_parameter("pull", -.9 * f)
		sm.set_shader_parameter("twist", -.5 * f)
		sm.set_shader_parameter("chroma", 2.0 * f)
		sm.set_shader_parameter("hole", 0.0)
	if q >= 1.0 and not fired:
		fired = true
		if done.is_valid():
			done.call()
		queue_free()
