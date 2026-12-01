extends SceneTree
# TODO 399 v2 step 6.3 (user 11-29, A): the wave-4 pack and the wave-7 vanguard follow a fixed design
# curve. Their HP must not move when the player gets stronger, and must grow chapter to chapter.
# Headless.
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("PEAK_FIXED ", "ok " if ok else "FAIL ", what)

func run() -> void:
	var c := Combat.new()
	c.start_new(3)
	c.stage = 4
	c.wave = 4
	var pack: float = c.peak_hp("pack")
	c.wave = 7
	var van: float = c.peak_hp("van")
	c.levels["damage"] = int(c.levels["damage"]) + 80
	c.levels["reload"] = int(c.levels["reload"]) + 40
	c.wave = 4
	check(is_equal_approx(c.peak_hp("pack"), pack), "the pack's HP did not follow the player")
	c.wave = 7
	check(is_equal_approx(c.peak_hp("van"), van), "the vanguard's HP did not follow the player")
	var rising: bool = true
	var last: float = 0.0
	for s in range(1, 10):
		c.stage = s
		c.wave = 7
		var h: float = c.peak_hp("van")
		if h <= last:
			rising = false
		last = h
	check(rising, "the vanguard grows chapter by chapter")
	print("PEAK_FIXED failures=%d" % failures)
	quit()
