extends Control
# Expedition (TODO 465, user 459: "升级动画 → 购买 → 引擎启动 → 继续"): between two scales, after the
# supply stop's 出发, the core's engine is started by hand — the campaign's own machine
# (core_forge.gd), not a copy. This is only its host: core_forge asks its game for the sim, the
# field, the audio, the screen's size, where the core is on screen, and three calls (dive_to,
# hide_hud, engage_jump); the campaign's main.gd answers them for the campaign, this answers them
# for the expedition (run_main.gd), and nothing of the campaign's is changed.
#
# The work is the campaign's for the scale being left (core_forge builds by sim.stage): going out
# to Earth orbit the player starts the engine the campaign starts when it leaves the city, and so
# on. When the engine has caught and the shells have locked (core_forge calls engage_jump), the
# expedition goes on: the jump's warp (zone_warp.gd) into the new scale's first fight.

const Forge = preload("res://scripts/core_forge.gd")

var run_main: Control = null
var sim = null
var field: Node2D = null
var audio = null
var menu: String = ""          # (core_forge waits while a menu is up: the expedition's pause stops the sim instead)
var forge: Node2D = null
var on_done: Callable
var done: bool = false
var dive: float = 0.0          # 0 on the battlefield .. 1 deep in the core (the light flooding the screen)
var dive_from: float = 0.0
var dive_goal: float = 0.0
var dive_len: float = 1.0
var dive_t: float = 1.0

class Mute:
	# No sound (a test with no host): the calls core_forge makes, answered with nothing.
	func mech(_name: String, _db: float = 0.0, _pitch: float = 1.0) -> void:
		pass
	func music_bed_to(_level: float, _time: float) -> void:
		pass
	func engine(_level: float, _pitch: float) -> void:
		pass

func setup(host_main: Control, stage_left: int, finished: Callable) -> void:
	run_main = host_main
	sim = host_main.sim
	field = host_main.field
	audio = host_main.audio if host_main.audio != null else Mute.new()
	on_done = finished
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	forge = Forge.new()
	add_child(forge)
	forge.setup(self)
	# (the campaign's gate: the machine finishes when it drops. The machine is built here at once
	# for the scale just left, and the field goes on standing in the new one behind it.)
	var standing: int = int(sim.stage)
	sim.paused = false
	sim.gate_wait = true
	sim.stage = stage_left
	forge.begin()
	sim.stage = standing

# --- what core_forge asks of its game ---

func dive_to(goal: float, length: float) -> void:
	dive_from = dive
	dive_goal = goal
	dive_len = maxf(length, .05)
	dive_t = 0.0

func hide_hud(hidden: bool) -> void:
	var hud: Control = run_main.hud
	if run_main.ui_motion:
		var fade := hud.create_tween()
		fade.tween_property(hud, "modulate:a", 0.0 if hidden else 1.0, .35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		hud.modulate.a = 0.0 if hidden else 1.0

func engage_jump() -> void:
	# The engine has caught and the core has its new shell: on to the jump.
	sim.gate_wait = false
	field.punch = maxf(field.punch, 1.0)
	field.trauma = minf(.9, field.trauma + .4)
	finish_soon()

func field_core_screen() -> Vector2:
	return run_main.field_core_screen()

# --- skipping, and handing over ---

func skip() -> void:
	# The jump's own skip key: the machine stops where it is and the jump goes on.
	if done:
		return
	if forge.active():
		forge.finish()
	sim.gate_wait = false
	finish_soon()

func finish_soon() -> void:
	if done:
		return
	done = true
	run_main.hud.modulate.a = 1.0
	call_deferred("emit_done")

func emit_done() -> void:
	if on_done.is_valid():
		on_done.call()

func _process(delta: float) -> void:
	if dive_t < 1.0:
		dive_t = minf(1.0, dive_t + delta / dive_len)
		var k: float = dive_t * dive_t * (3.0 - 2.0 * dive_t)
		dive = lerpf(dive_from, dive_goal, k)
	queue_redraw()

func _draw() -> void:
	# The core's light floods the screen as the camera dives into it (as main.gd draw_dive_glow).
	if dive <= .003 or not field.visible:
		return
	var p: Vector2 = field_core_screen()
	var e: float = sqrt(dive)
	for i in 4:
		var r: float = (90.0 + 1700.0 * e) * (1.0 - i * .22)
		draw_circle(p, r, Color(1, .8, .45, .1 * e))
	draw_circle(p, 30.0 + 420.0 * e, Color(1, .93, .8, .5 * e))
