extends Node
# The new-player guide (TODO 429): a few one-line steps, each shown once, each gone the moment the
# player does it. Chapter 1: fire by hand → spend on an upgrade → what holding a wave gives.
# After the first breach: going back to farm (main.gd starts that one). Never pauses the fight.

const GuideTip = preload("res://scripts/guide_tip.gd")

var game: Control
var tip: Control = null

func setup(g: Control) -> void:
	game = g

func seen(k: String) -> bool:
	return k in game.tutorials_seen

func busy() -> bool:
	return is_instance_valid(tip) or is_instance_valid(game.zone_guide)

func show_tip(k: String, l1: String, l2: String) -> Control:
	var g: Control = GuideTip.new()
	game.ui.add_child(g)
	g.setup(game, k, l1, l2)
	tip = g
	return g

func nearest_enemy_point() -> Vector2:
	var sim = game.sim
	var best: Vector2 = Vector2.INF
	var d: float = INF
	var core: Vector2 = sim.defense_position()
	for e in sim.enemies:
		if bool(e.dead):
			continue
		var p: Vector2 = e.pos
		if p.distance_to(core) < d:
			d = p.distance_to(core)
			best = p
	if best.x == INF:
		return best
	return game.field.get_global_transform_with_canvas() * best

func _process(_delta: float) -> void:
	if game == null or not game.tutorials_on or busy():
		return
	var sim = game.sim
	if sim.siege or sim.challenge >= 0 or game.menu != "" or sim.mode == "title":
		return
	if sim.stage == 0 and sim.home() == 0:
		if not seen("fire") and sim.mode == "wave" and not sim.automation and nearest_enemy_point().x != INF:
			var g: Control = show_tip("fire", game.words("点击或长按来袭目标", "Click or hold on a target"), game.words("导弹会朝它发射 · 先打离核心最近的", "Your missiles fly at it · take the nearest first"))
			g.point_fn = nearest_enemy_point
			g.done_fn = func(): return sim.manual_picks > 0
			g.timeout = 30.0
			return
		if seen("fire") and not seen("upgrade") and sim.money >= sim.upgrade_cost(0):
			var shop: Control = game.ui.get_node("Bottom/ShopButton")
			var g2: Control = show_tip("upgrade", game.words("钱够了 · 升级防线", "Enough to upgrade"), game.words("打开防线升级 [U] · 打开时战斗自动暂停", "Open the upgrades [U] · the fight pauses while it is open"))
			g2.target = shop
			g2.done_fn = func(): return game.menu == "shop"
			g2.timeout = 40.0
			return

func wave_held() -> void:
	# The first wave held: what it gave, and that chapter 1 runs on by itself.
	if not game.tutorials_on or seen("wave") or busy() or game.sim.stage != 0:
		return
	var g: Control = show_tip("wave", game.words("守住一波 · 赏金到账、防线修复", "Wave held · bounty paid, the line repaired"), game.words("第一章会自动接着打下一波 · 越往后赏金越高", "Chapter 1 goes on by itself · later waves pay more"))
	g.target = game.money_label
	g.timeout = 7.0

func breached() -> void:
	# The first breach: going back is now open.
	if not game.tutorials_on or seen("farm"):
		return
	if is_instance_valid(tip):
		tip.queue_free()
	var g: Control = show_tip("farm", game.words("打不过？回到守过的区域刷钱", "Can't hold it? Go back and farm"), game.words("同一区域 40 秒内速通叠熟练，每层赏金 +5% · 区域地图 [M] · 自动推进 [P]", "Fast clears (under 40 s) in one zone stack mastery, +5% bounty each · zone map [M] · auto push [P]"))
	g.target = game.map_button
	g.done_fn = func(): return is_instance_valid(game.zone_map)
	g.timeout = 45.0
