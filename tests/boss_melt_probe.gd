extends SceneTree
# Why does a colossus melt in seconds? Plays a boss fight from a copy of a save (never the real
# one: pass a path to a copied file) with and without the ultimate, and prints how fast it fell
# and which damage sources took it. Usage: -s res://tests/boss_melt_probe.gd -- <save_copy.json>
const Combat = preload("res://scripts/combat.gd")

func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	for use_ult in [false, true]:
		var c = Combat.new()
		c.start_new()
		c.restore(JSON.parse_string(FileAccess.get_file_as_string(path)))
		c.automation = true
		c.start_boss()
		var boss: Dictionary = c.boss_actor()
		var full: float = c.boss_max_hp()
		for k in c.source_damage:
			c.source_damage[k] = 0.0
		var t: float = 0.0
		var marks: Array[String] = []
		var next_mark: float = 0.5
		while t < 30.0 and c.mode == "boss":
			c.health = 100.0
			if use_ult and c.ultimate_ready():
				c.fire_ultimate(Vector2(boss.pos))
			c.advance(1.0 / 60.0, false)
			t += 1.0 / 60.0
			if t >= next_mark:
				next_mark += 0.5
				marks.append("%.1fs:%.0f%%" % [t, 100.0 * maxf(0.0, float(boss.hp)) / full])
		print("MELT ult=%s fell_after=%.2fs mode=%s" % [str(use_ult), t, c.mode])
		print("MELT hp: ", " ".join(marks.slice(0, 60).filter(func(x): return x.begins_with("5.0") or x.ends_with("0.0s") or true).slice(0, 60, 6)))
		print("MELT sources: ", c.source_damage)
		print("MELT top: ", c.breakdown_top(6) if c.has_method("breakdown_top") else "-")
	quit()
