extends SceneTree
# Wave opening ramp (TODO 372): a space wave starts with 1, 2, 3, 4 ... groups, not a flood.
# Headless: steps the sim directly and records how many groups have arrived each step.
const Combat = preload("res://scripts/combat.gd")
var fails := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("RAMP ", "ok   " if ok else "FAIL ", what)
func run_wave(stage: int, wave: int) -> Array:
	var sim = Combat.new()
	sim.stage = stage
	sim.wave = wave
	sim.automation = false
	sim.start_wave()
	sim.grace = 0.0
	var batches: Array = []
	var last: int = 0
	var t: float = 0.0
	while t < 8.0:
		sim.advance(1.0 / 60.0)
		t += 1.0 / 60.0
		var n: int = sim.serial
		if n != last:
			batches.append([snappedf(t, .01), n - last])
			last = n
	return [batches, sim]
func _initialize() -> void:
	for st in [3, 7, 9]:
		for wv in [1, 4]:
			var r: Array = run_wave(st, wv)
			var batches: Array = r[0]
			var sizes: Array = batches.map(func(x): return x[1])
			print("RAMP stage %d wave %d batches %s" % [st + 1, wv, str(batches.slice(0, 8))])
			check(sizes.size() >= 4 and sizes.slice(0, 4) == [1, 2, 3, 4], "ch%d w%d opens 1,2,3,4" % [st + 1, wv])
			var early: int = 0
			for x in batches:
				if float(x[0]) < 1.0: early += int(x[1])
			check(early <= 2, "ch%d w%d at most 2 groups in the first second (got %d)" % [st + 1, wv, early])
			check(not r[1].ramp_on, "ch%d w%d ramp hands over to the schedule" % [st + 1, wv])
	print("RAMP failures=", fails)
	quit()
