extends SceneTree
# How crowded the field gets (TODO 382): headless from a chapter snapshot, samples every 2 s of one
# wave the threats on the field (entries, members, elites), shots in flight and effects.
# Usage: -- <snapshot.json> <wave>
const Combat = preload("res://scripts/combat.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var c = Combat.new()
	c.proto.reset(["core"], 0)
	c.start_new(1)
	c.restore(JSON.parse_string(FileAccess.get_file_as_string(args[0])))
	c.automation = true
	c.wave = int(args[1])
	c.start_wave()
	var peak_n: int = 0
	var peak_m: int = 0
	for tick in range(60 * 80):
		c.advance(1.0 / 60, false)
		if tick % 120 == 0:
			var n: int = 0
			var m: int = 0
			var el: int = 0
			for e in c.enemies:
				if not bool(e.dead):
					n += 1
					m += int(e.members)
					if bool(e.elite):
						el += 1
			peak_n = maxi(peak_n, n)
			peak_m = maxi(peak_m, m)
			print("CROWD t=%d entries=%d members=%d elites=%d shots=%d effects=%d" % [tick / 60, n, m, el, c.shots.size(), c.effects.size() if "effects" in c else -1])
		if c.mode != "wave":
			break
	print("CROWD stage=%d wave=%d peak_entries=%d peak_members=%d" % [c.stage, c.wave, peak_n, peak_m])
	quit()
