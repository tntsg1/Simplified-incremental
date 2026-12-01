extends SceneTree
# V3.0.1 step 6.4.4: the battle is the same whatever the speed, and the strike queue never drops
# damage. (1) Two runs from one seed, stepped at the fixed 1/60 s the game uses at every speed (x8 only
# takes more of those steps per frame), end identical. (2) Far more chained blows than the queue holds
# all land: the damage dealt equals the damage queued. Headless.
const Combat = preload("res://scripts/combat.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("SIM_INTEGRITY ", "ok " if ok else "FAIL ", what)

func play(seed_value: int, steps: int) -> Array:
	var c := Combat.new()
	c.start_new(seed_value)
	c.automation = true
	for i in range(steps):
		if i % 60 == 0 and c.mode == "intermission":
			c.start_wave()
		c.advance(1.0 / 60.0, false)
	return [c.money, c.kills, c.health, c.wave, c.elapsed, c.serial]

func run() -> void:
	var a: Array = play(777, 60 * 90)
	var b: Array = play(777, 60 * 90)
	check(a == b, "same seed, same steps: identical (money %.1f, kills %d)" % [float(a[0]), int(a[1])])
	# The queue: 200 arc strikes on a tough lone target, 5x the queue's size.
	var c := Combat.new()
	c.start_new(5)
	c.stage = 3
	c.mode = "wave"
	c.enemies.clear()
	c.spawn_enemy(1)
	var t: Dictionary = c.enemies.back()
	for key in ["shield", "arch", "elite", "peak", "escort"]:
		t.erase(key)
	t.pos = Vector2(500, 300)
	t.hp = 1e15
	t.unit_hp = 1e15
	t.members = 1
	t.lifetime = 1000.0
	t.age = 0.0
	c.grid_ready = false
	var queued: float = 0.0
	for i in range(200):
		c.queue_strike({"kind": "arc", "from": Vector2(300, 300), "id": -1, "amount": 1000.0, "weapon": 1})
		queued += 1000.0
	check(c.pending_strikes.size() <= c.STRIKE_QUEUE, "the queue holds at most %d (has %d)" % [c.STRIKE_QUEUE, c.pending_strikes.size()])
	var total: float = 0.0
	for s in c.pending_strikes:
		total += float(s.amount)
	check(is_equal_approx(total, queued), "nothing dropped: %.0f queued, %.0f held" % [queued, total])
	var guard: int = 0
	while not c.pending_strikes.is_empty() and guard < 20:
		c.grid_ready = false
		c.resolve_strikes()
		guard += 1
	check(c.pending_strikes.is_empty(), "the queue drains (%d frames)" % guard)
	check(1e15 - float(t.hp) >= queued * .99, "the target took it all (%.0f of %.0f)" % [1e15 - float(t.hp), queued])
	# 6.4.1: an arc never bounces straight back between two threats.
	var d := Combat.new()
	d.start_new(6)
	d.stage = 3
	d.mode = "wave"
	d.enemies.clear()
	var pair: Array = []
	for x in [500.0, 560.0]:
		d.spawn_enemy(1)
		var e: Dictionary = d.enemies.back()
		for key in ["shield", "arch", "elite", "peak", "escort"]:
			e.erase(key)
		e.pos = Vector2(x, 300)
		e.hp = 1e12
		e.unit_hp = 1e12
		e.members = 1
		e.lifetime = 1000.0
		e.age = 0.0
		pair.append(e)
	d.grid_ready = false
	d.queue_strike({"kind": "arc", "from": Vector2(500, 300), "id": int(pair[0].id), "amount": 100.0, "weapon": 1, "hops": 6})
	for i in range(10):
		d.grid_ready = false
		d.resolve_strikes()
	check(is_equal_approx(1e12 - float(pair[0].hp), 0.0) and 1e12 - float(pair[1].hp) > 0.0, "an arc from A strikes B once and does not bounce back to A")
	print("SIM_INTEGRITY failures=%d" % failures)
	quit()
