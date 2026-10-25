extends SceneTree
# Records the standard start of every chapter for chapter replays: the balanced campaign
# bot (same as validate_campaign.gd) plays the whole campaign, and the full sim snapshot is
# taken the moment each chapter's first wave begins. Writes res://data/chapter_starts.json.
const Combat = preload("res://scripts/combat.gd")
const Route = preload("res://tests/purchase_route.gd")

func _initialize() -> void:
	var c = Combat.new()
	c.start_new(4262026)
	var starts: Array = [c.snapshot()]
	var last_stage: int = 0
	for tick in range(20000000):
		if tick % 120 == 0 and c.mode != "transition":
			Route.buy(c, "balanced")
		c.manual_held = not c.automation
		if not c.automation:
			var t: Dictionary = c.target_for_weapon()
			if not t.is_empty():
				c.priority_id = int(t.id)
		if c.ultimate_ready():
			c.fire_ultimate()
		if c.mode == "failed":
			c.retry()
		c.advance(1.0 / 60, false)
		if c.stage != last_stage and c.mode == "wave":
			last_stage = c.stage
			starts.append(c.snapshot())
			print("CHAPTER_START ", c.stage + 1, " money=", c.money, " damage=", c.levels.damage)
		if c.mode == "victory" or starts.size() >= c.STAGE_COUNT:
			break
	var file := FileAccess.open("res://data/chapter_starts.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(starts))
	file.close()
	print("RECORDED ", starts.size())
	quit()
