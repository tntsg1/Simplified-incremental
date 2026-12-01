extends SceneTree
# Traces a difficulty peak (TODO 379) headless from a chapter snapshot: the peak threats' life and
# distance, the defense's line, every second. Usage: -- <snapshot.json> <wave 4|7> [peak scale]
const Combat = preload("res://scripts/combat.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 2:
		Combat.PEAK_SCALE = float(args[2])
	var c = Combat.new()
	c.proto.reset(["core"], 0)
	c.start_new(1)
	c.restore(JSON.parse_string(FileAccess.get_file_as_string(args[0])))
	c.automation = true
	c.wave = int(args[1])
	c.start_wave()
	print("TRACE stage ", c.stage, " wave ", c.wave, " nominal ", c.nominal_dps(), " x", Combat.PEAK_SCALE) #c.stage, c.wave, c.nominal_dps(), Combat.PEAK_SCALE])
	var came: float = -1.0
	for tick in range(60 * 90):
		c.advance(1.0 / 60, false)
		if c.peak_state == 2 and came < 0.0:
			came = c.wave_elapsed
			var ps: Array = c.enemies.filter(func(e): return e.has("peak"))
			print("TRACE came at %.1f s: %d threats, each %.4g hp, life %.1f s" % [came, ps.size(), float(ps[0].hp) if ps.size() > 0 else 0.0, float(ps[0].lifetime) if ps.size() > 0 else 0.0])
		if came >= 0.0 and tick % 60 == 0:
			var ps: Array = c.enemies.filter(func(e): return e.has("peak") and not bool(e.dead))
			var life: float = 0.0
			var near: float = 1e9
			for e in ps:
				life += float(e.hp) / maxf(1.0, float(e.base_hp))
				near = minf(near, Vector2(e.pos).distance_to(c.defense_position()))
			print("TRACE t=%.0f alive=%d life_sum=%.2f nearest=%.0f health=%.0f" % [c.wave_elapsed - came, ps.size(), life, near if ps.size() > 0 else -1.0, c.health])
			if ps.is_empty() and c.wave_elapsed - came > 2.0:
				break
		if c.mode != "wave":
			print("TRACE mode=", c.mode)
			break
	quit()
