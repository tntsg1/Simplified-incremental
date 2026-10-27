extends SceneTree
# Short look at one colossus fight from a chapter-opening snapshot: every signature move, where
# its projectiles went (shot down / landed) and the defense health through the fight.
# Usage: -s res://tests/boss_moves_probe.gd -- <snapshot.json> [click|idle] [stage]
#   the snapshot gives the loadout; stage (0-based) picks the colossus (default: the snapshot's).
#   click = the bot clicks the glowing part as soon as a big move winds up.
const Combat = preload("res://scripts/combat.gd")
const Route = preload("res://tests/purchase_route.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var click: bool = args.size() > 1 and args[1] == "click"
	var c = Combat.new()
	c.start_new(1)
	if not c.restore(JSON.parse_string(FileAccess.get_file_as_string(args[0]))):
		print("BAD_SNAPSHOT")
		quit(1)
		return
	if args.size() > 2:
		c.stage = int(args[2])
	var stage0: int = c.stage
	c.start_boss()  # straight into the fight with the snapshot's loadout
	var chunks: Dictionary = {}
	var landed: int = 0
	var low: float = 100.0
	var last_kind: String = ""
	for tick in range(60 * 60 * 30):
		if tick % 60 == 0 and c.mode in ["wave", "boss", "intermission"]:
			Route.buy(c, "balanced")
		c.manual_held = not c.automation
		if not c.automation:
			var t: Dictionary = c.target_for_weapon()
			if not t.is_empty():
				c.priority_id = int(t.id)
		if c.mode == "boss":
			var sk: Dictionary = c.skill
			if not sk.is_empty() and str(sk.kind) + str(sk.phase) != last_kind:
				print("t=%.1f skill %s %s hp=%.2f health=%.0f" % [c.wave_elapsed, sk.kind, sk.phase, float(c.boss_actor().hp) / c.boss_max_hp(), c.health])
				last_kind = str(sk.kind) + str(sk.phase)
			if click and c.BossMoves.charging_big(c) and not bool(c.skill.get("part", false)):
				c.BossMoves.select_part(c, c.BossMoves.part_point(c, c.boss_actor()))
			for e in c.enemies:
				if e.has("crust") and not chunks.has(int(e.id)):
					chunks[int(e.id)] = e
			low = minf(low, c.health)
		var before: float = c.health
		c.advance(1.0 / 60, false)
		if c.mode == "boss" and c.health < before - 1.0:
			landed += 1
		if c.mode == "failed":
			print("FAILED t=%.1f" % c.wave_elapsed)
			break
		if c.stage != stage0 or c.mode in ["transition", "victory"]:
			break
	var shot: int = 0
	for e in chunks.values():
		if float(e.get("age", 0.0)) < float(e.get("lifetime", 1.0)) - .05: shot += 1
	print("BOSS_PROBE shot_down=%d" % shot)
	print("BOSS_PROBE chunks=%d landed_hits=%d low=%.0f breaks=%d/%d mode=%s" % [chunks.size(), landed, low, c.boss_breaks, c.boss_bigs, c.mode])
	quit()
