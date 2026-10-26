extends SceneTree
# Ultimates never one-shot a colossus: with every boss-damage bonus stacked (star chart,
# cards, statuses), each ultimate kind takes at most its share on the first hit, and
# eight in a row take at most half the boss. Headless sim only.
const Combat = preload("res://scripts/combat.gd")
const Protocol = preload("res://scripts/protocol.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("ULT_FAIL ", message)

func _initialize() -> void:
	var lit: Array = ["core"] + Protocol.branch_ids("f") + Protocol.branch_ids("u")
	for kind in Combat.ULT_KINDS:
		var c = Combat.new()
		c.start_new()
		c.proto.reset(lit, 0)
		for card in ["armor_piercer", "counter_battery", "high_explosive", "execution"]:
			c.proto.held.append(card)
		c.proto.cache.clear()
		c.stage = 5
		c.wave = 10
		for i in range(6):
			c.owned[i] = false
		c.levels.turrets = 0
		c.automation = false
		c.start_boss()
		var boss: Dictionary = c.boss_actor()
		boss["mark_t"] = 99.0
		boss["amp_t"] = 99.0
		var full: float = c.boss_max_hp()
		var first_loss: float = 0.0
		for n in range(8):
			var before: float = float(boss.hp)
			c.ult_override = kind
			c.ult_charge = 1.0
			c.skill = {}
			c.skill_clock = 999.0
			c.fire_ultimate(Vector2(boss.pos))
			for i in range(600):
				c.health = 100.0
				c.skill_clock = 999.0
				boss.age = minf(float(boss.age), 5.0)
				c.advance(1.0 / 60.0)
				if c.ult.is_empty():
					break
			if n == 0:
				first_loss = (before - float(boss.hp)) / full
		var total: float = 1.0 - float(boss.hp) / full
		check(first_loss > 0.05 and first_loss <= Combat.ULT_BOSS_SHARE + 0.001, "%s: first ultimate takes its share (%.3f)" % [kind, first_loss])
		check(not bool(boss.dead) and total <= 0.5 + 0.001, "%s: eight ultimates leave the colossus standing (%.3f)" % [kind, total])
		print("ULT %s first=%.3f eight=%.3f" % [kind, first_loss, total])
	print("ULT_BOSS checks=", checks, " failures=", failures)
	quit(failures)
