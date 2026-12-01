extends SceneTree
# 炮台换代 sample sheet: one turret at Mk I / III / V, then Mk III with each part, then Mk V with all
# of them, and a strip at in-battle size. Windowed (--position 5000,5000). Args: <out png> [t=0.3]
var t: float = .3
var font: Font

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	t = float(args[1]) if args.size() > 1 else .3
	font = load("res://assets/fonts/SkyguardSC.ttf")
	root.size = Vector2i(1600, 900)
	var c := Control.new()
	c.size = Vector2(1600, 900)
	c.draw.connect(func(): paint(c))
	root.add_child(c)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()

func label(c: Control, at: Vector2, text: String, size: int, col: Color) -> void:
	c.draw_string(font, at - Vector2(150, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 300, size, col)

func paint(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, 1600, 900), TurretArt.BG)
	for x in range(0, 1600, 32):
		for y in range(0, 900, 32):
			c.draw_rect(Rect2(x, y, 1.5, 1.5), Color(1, 1, 1, .05))
	var aim: float = -PI * .5 + .35
	var gold := TurretArt.GOLD
	c.draw_string(font, Vector2(48, 58), "炮台换代 · 样图", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, TurretArt.INK)
	c.draw_string(font, Vector2(48, 90), "上排：主干总等级 → 型号     中排：Mk III + 单个大升级零件     右：Mk V 全装", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TurretArt.GREY)
	# Row 1: Mk I / III / V.
	var mks := [1, 3, 5]
	for i in range(3):
		var p := Vector2(190 + i * 300, 260)
		TurretArt.draw(c, p, 52.0, aim, mks[i], [], t)
		label(c, p + Vector2(0, 130), ["Mk I", "Mk III", "Mk V"][i], 24, gold if i > 0 else TurretArt.INK)
		label(c, p + Vector2(0, 156), ["起步", "主干 60 级", "主干 400 级"][i], 14, TurretArt.GREY)
	# Row 2: Mk III with one part each.
	var names := {"twin_mount": "双联装", "hi_ex": "高爆弹头", "deadly_crit": "致命暴击", "arc_chain": "连锁电弧", "detonation": "殉爆"}
	var k: int = 0
	for part in TurretArt.PARTS:
		var p := Vector2(130 + k * 200, 590)
		TurretArt.draw(c, p, 42.0, aim, 3, [part], t)
		label(c, p + Vector2(0, 112), str(names[part]), 20, TurretArt.INK)
		k += 1
	# Right: Mk V with everything, firing.
	var big := Vector2(1290, 330)
	TurretArt.draw(c, big, 78.0, aim, 5, TurretArt.PARTS, t)
	label(c, big + Vector2(0, 190), "Mk V · 全部零件", 24, gold)
	# Strips: in-battle size. Mk I / III / V / all parts, then Mk III with each part.
	c.draw_string(font, Vector2(1050, 630), "实战大小", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TurretArt.GREY)
	var row := [[1, []], [3, []], [5, []], [5, TurretArt.PARTS]]
	for i in range(row.size()):
		TurretArt.draw(c, Vector2(1090 + i * 125, 700), 22.0, aim, row[i][0], row[i][1], t)
	var j: int = 0
	for part in TurretArt.PARTS:
		TurretArt.draw(c, Vector2(1080 + j * 110, 820), 22.0, aim, 3, [part], t)
		j += 1
