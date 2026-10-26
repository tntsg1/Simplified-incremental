extends CanvasLayer
# Seamless screen changes: call play() just before switching screens. It freezes the frame
# on screen into a still above everything, the new screen builds underneath at once, and the
# still dissolves outward from the click behind an amber light front (assets/screen_wipe.gdshader).
# There is never an empty frame between two screens. Reduced motion: a short crossfade.

const DURATION := 0.5
const SHADER = preload("res://assets/screen_wipe.gdshader")

var still: TextureRect
var mat: ShaderMaterial
var age: float = -1.0
var duration: float = DURATION
var started_frame: int = -1
var calm: bool = false
var copy_rid := RID()  # GPU texture the frozen frame is copied into
var copy_size := Vector2i.ZERO
var gpu_tex: Texture2DRD
var preparing: bool = false

func _ready() -> void:
	layer = 120
	still = TextureRect.new()
	still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	still.stretch_mode = TextureRect.STRETCH_SCALE
	still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	still.material = mat
	still.visible = false
	add_child(still)
	set_process(false)
	get_viewport().size_changed.connect(prepare)
	prepare.call_deferred()

func active() -> bool:
	return age >= 0.0

func play(origin: Vector2 = Vector2(-1, -1), reduced: bool = false) -> void:
	# Several screen calls can chain in one click; the first one takes the picture.
	if Engine.get_process_frames() == started_frame:
		return
	var viewport: Viewport = get_viewport()
	var copy: Texture2D = gpu_still(viewport)
	if copy == null:
		# No rendering device (web / compatibility): read the frame back instead.
		var image: Image = viewport.get_texture().get_image()
		if image == null or image.is_empty():
			return
		copy = ImageTexture.create_from_image(image)
	started_frame = Engine.get_process_frames()
	still.texture = copy
	var view: Vector2 = viewport.get_visible_rect().size
	var at: Vector2 = origin if origin.x >= 0.0 else viewport.get_mouse_position()
	if at.x < 0.0 or at.y < 0.0 or at.x > view.x or at.y > view.y:
		at = view * 0.5
	calm = reduced
	duration = 0.22 if reduced else DURATION
	mat.set_shader_parameter("origin", at / view)
	mat.set_shader_parameter("aspect", view.x / maxf(1.0, view.y))
	mat.set_shader_parameter("t", 0.0)
	still.material = null if calm else mat
	still.modulate.a = 1.0
	still.visible = true
	age = 0.0
	set_process(true)

func gpu_still(viewport: Viewport) -> Texture2D:
	# Copy the last frame inside the GPU (no read-back stall). The target texture is made
	# ahead of time on the render thread (prepare); here we only queue the copy, which runs
	# before the next frame is drawn, so the still is up on the very frame of the switch.
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd == null or not copy_rid.is_valid() or copy_size != Vector2i(viewport.get_visible_rect().size):
		prepare()
		return null
	if gpu_tex == null:
		return null
	var src_tex: RID = viewport.get_texture().get_rid()
	var dst: RID = copy_rid
	var size := Vector3(copy_size.x, copy_size.y, 1)
	RenderingServer.call_on_render_thread(func():
		var src: RID = RenderingServer.texture_get_rd_texture(src_tex)
		if src.is_valid():
			rd.texture_copy(src, dst, Vector3.ZERO, Vector3.ZERO, size, 0, 0, 0, 0))
	return gpu_tex

func prepare() -> void:
	# (Re)make the GPU target with the screen's own format, on the render thread.
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd == null or preparing:
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	preparing = true
	release_copy()
	gpu_tex = null
	var src_tex: RID = viewport.get_texture().get_rid()
	RenderingServer.call_on_render_thread(func():
		var src: RID = RenderingServer.texture_get_rd_texture(src_tex)
		if src.is_valid():
			var fmt: RDTextureFormat = rd.texture_get_format(src)
			if fmt != null and (fmt.usage_bits & RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT) != 0:
				var want := RDTextureFormat.new()
				want.format = fmt.format
				want.width = fmt.width
				want.height = fmt.height
				want.texture_type = RenderingDevice.TEXTURE_TYPE_2D
				want.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
				var made: RID = rd.texture_create(want, RDTextureView.new())
				ready_target.call_deferred(made, Vector2i(fmt.width, fmt.height))
				return
		ready_target.call_deferred(RID(), Vector2i.ZERO))

func ready_target(rid: RID, size: Vector2i) -> void:
	preparing = false
	copy_rid = rid
	copy_size = size
	if rid.is_valid():
		# Bound now, long before it is shown: binding signals "changed" from the render
		# thread, which must not reach a TextureRect that is already displaying it.
		gpu_tex = Texture2DRD.new()
		gpu_tex.texture_rd_rid = rid

func release_copy() -> void:
	if copy_rid.is_valid():
		var rd: RenderingDevice = RenderingServer.get_rendering_device()
		var gone: RID = copy_rid
		copy_rid = RID()
		if rd != null:
			RenderingServer.call_on_render_thread(func(): rd.free_rid(gone))

func _exit_tree() -> void:
	still.texture = null
	gpu_tex = null
	release_copy()

func _process(delta: float) -> void:
	age += delta
	var u: float = clampf(age / duration, 0.0, 1.0)
	if calm:
		still.modulate.a = 1.0 - u
	else:
		mat.set_shader_parameter("t", u)
	if u >= 1.0:
		age = -1.0
		still.visible = false
		still.texture = null
		set_process(false)
