extends SceneTree
# Every chapter's own ultimate against its colossus at full health: how much does one ultimate
# take, with and without the arsenal firing alongside? (No override: each chapter's real kind.)
const Combat = preload("res://scripts/combat.gd")
const Protocol = preload("res://scripts/protocol.gd")

func _initialize() -> void:
	var lit: Array = ["core"] + Protocol.branch_ids("f") + Protocol.branch_ids("u")
	for stage in range(10):
		for armed in [false, true]:
			var c = Combat.new()
			c.start_new()
			c.proto.reset(lit, 0)
			c.proto.cache.clear()
			c.stage = stage
			c.wave = 10
			for i in range(Combat.STAGE_COUNT):
				c.owned[i] = armed and i <= stage
			c.levels.turrets = 0
			c.automation = armed
			c.start_boss()
			var boss: Dictionary = c.boss_actor()
			var full: float = c.boss_max_hp()
			# Let the colossus arrive, then fire.
			for i in range(120):
				c.health = 100.0
				c.skill_clock = 999.0
				c.advance(1.0 / 60.0, false)
			var before: float = float(boss.hp)
			c.ult_charge = 1.0
			var kind: String = c.ultimate_kind()
			c.fire_ultimate(Vector2(boss.pos))
			var t: float = 0.0
			while not c.ult.is_empty() and t < 12.0:
				c.health = 100.0
				c.skill_clock = 999.0
				c.advance(1.0 / 60.0, false)
				t += 1.0 / 60.0
			var taken: float = (before - maxf(0.0, float(boss.hp))) / full
			print("ULTPROBE stage=%d kind=%s armed=%s took=%.3f dead=%s mode=%s secs=%.1f" % [stage, kind, str(armed), taken, str(bool(boss.dead)), c.mode, t])
	quit()
