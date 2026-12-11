extends Control
# Expedition (TODO 446-447): one card — a gun, a module, an upgrade, a supply crate, a standing
# order — drawn the expedition's own way: a dark card with a window onto the dusk, the thing
# itself cut out of it in the field's silhouette language (run_fx.gd icon mode), the name under it.
# It is a physical thing: it sways a little, lifts and leans toward the pointer, jumps when it
# fires (the damped wobble), and says what it did over its head.
const D = preload("res://scripts/run/run_data.gd")
const GunArt = preload("res://scripts/run/run_gun_art.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const RunFx = preload("res://scripts/run/run_fx.gd")
const GLOW = preload("res://assets/glow.svg")
const GREY = preload("res://assets/run_grey.gdshader")
const TechTree = preload("res://scripts/tech_tree.gd")
# A module is a chip of the classic Defense Circuit (TODO 449, user 12-05): its branch tint, its
# line glyph, its raised block. Each module borrows the branch whose mark fits it.
const MODULE_BRANCH := {"warhead": "damage", "overclock": "reload", "scope": "crit", "opener": "pierce", "aftershock": "area",
	"bonds": "econ", "capacitor": "econ", "scrap": "machines", "focus": "crit", "lone": "targets", "full": "turrets", "chain": "area",
	"lens": "bodies", "echo": "reload", "parallel": "pierce", "streak": "react", "bounty": "targets", "actuary": "econ",
	"relay": "react", "devour": "machines", "resonator": "react", "gravshot": "bodies", "dash": "deploy", "salvo": "auto",
	"gambler": "crit", "roulette": "reload", "lottery": "econ", "fuse": "area", "dice": "targets", "jackpot": "econ"}
const RARITY_NAMES_ZH := ["普通", "罕见", "稀有", "传奇"]
const RunModules = preload("res://scripts/run/run_modules.gd")
static var glyphs = null      # a TechTree (never in the tree) to borrow draw_glyph from
static var _disc: ImageTexture = null   # TODO 520: a soft white disc, drawn tinted for every small dot

static func disc() -> Texture2D:
	if _disc == null:
		var n: int = 32
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d: float = Vector2(x + .5 - n * .5, y + .5 - n * .5).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(n * .5 - d, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	return _disc

static func dot(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	# A small round dot. (TODO 520: a tinted picture, not a circle shape: dots drawn one after another are one
	# draw call between them, where each circle was its own.)
	ci.draw_texture_rect(disc(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)
static var field_ref = null   # the battlefield: guns on cards are drawn by its classic rooftop arsenal
const BODY_PREF := {0: 1, 4: 0, 1: 2, 3: 2}   # gun -> its rooftop (run_combat.gd BODY_PREF first pick)
var body_art: Node2D
const INK := Color("ededed")
const DIM := Color("8a8a8a")
const GOLD := Color("ffc94d")
# Black and white (user 12-05): kinds told apart by their words and art, not by colour; the
# brighter the tab, the more it shapes the build.
const KIND_COL := {"add": Color(.72, .72, .7), "mult": Color(.95, .95, .92), "rule": Color(.85, .85, .82), "econ": Color(.72, .72, .7), "skill": Color(.85, .85, .82),
	"weapon": Color(.95, .95, .92), "upgrade": Color(.95, .95, .92), "repair": Color(.78, .78, .76), "pack": Color(.78, .78, .76), "order": Color(.9, .9, .87)}
# TODO 525: these tables are read in the game's language: each NAME_ZH keeps the Chinese (the key),
# the table of the same name is its translated copy, rebuilt by relocalize() when the language changes.
static var KIND_NAMES = D.localized(KIND_NAMES_ZH)
static var RARITY_NAMES = D.localized(RARITY_NAMES_ZH)
static var WARN: String = D.localized(WARN_ZH)

const KIND_NAMES_ZH := {"add": "加法", "mult": "乘法", "rule": "特殊规则", "econ": "经济", "skill": "主动", "kill": "击毁时", "grow": "成长", "adj": "相邻", "count": "计数", "gamble": "赌博", "body": "天体"}
const JUICE_T := .4
static var test_mouse: Vector2 = Vector2.INF   # screenshots: the pointer here (global, canvas space)
static var run_ref = null       # the run (module readouts and the gun's formula read it)

# --- module words: the module table, its rarity, the live readouts, the gun's formula (TODO 457) ---

static func mod_info(id: String) -> Dictionary:
	if id == "scale":
		return {"name": D.t("尺度倍率"), "kind": "", "text": ""}
	return D.MODULES.get(id, {"name": id, "kind": "", "text": ""})

static func rarity_of(id: String) -> int:
	return clampi(int(mod_info(id).get("rarity", 0)), 0, 3)

static func rarity_col(r: int, a: float = 1.0) -> Color:
	# Gold, deeper to brighter: the only mark of rarity (no frame, no colour).
	return Color([Color("dcb35c"), Color("ecbd45"), Color("ffd45e"), Color("fff0b8")][clampi(r, 0, 3)], a)

static func mod_readout(id: String) -> Dictionary:
	# {"now": "×1.50" / "+24" / "", "progress": [have, total] / []}
	if run_ref == null:
		return {"now": "", "progress": []}
	return RunModules.display(run_ref, id)

static func formula_steps(run, gun: int) -> Array:
	# gun is the weapon's number (run.weapons[i].idx), as RunModules wants it.
	return RunModules.preview(run, gun)

static func fmt_num(v: float) -> String:
	if absf(v) >= 1000.0:
		return D.num_text(v)
	return ("%.1f" % v) if absf(v * 10.0 - roundf(v * 10.0)) < .01 else ("%.2f" % v)

static func step_text(st: Dictionary) -> String:
	var v: float = float(st.v)
	if bool(st.get("to_rate", false)):
		return D.t("→ 射速")   # (TODO 480: the swap chip turned this one's added shot into fire rate)
	if str(st.op) == "+":
		return ("+%d" % int(roundf(v))) if absf(v - roundf(v)) < .01 else "+" + fmt_num(v)
	return "×" + fmt_num(v)

static func formula_text(steps: Array) -> String:
	# Line 1: the ordinary target, "26 → +10 → ×2.0 = 52" (conditional chips left out); line 2, if any
	# chip is conditional, the best case with them all met; then one line per chip in order.
	if steps.is_empty():
		return ""
	var parts: Array = [D.num_text(float(steps[0].v))]
	var lines: Array = []
	var cond_names: Array = []
	var best: float = float(steps[0].v)
	var rate_v: float = 0.0
	for i in range(1, steps.size()):
		var st: Dictionary = steps[i]
		var nm: String = str(mod_info(str(st.id)).get("name", st.id))
		if st.has("kind"):
			nm += "·" + str(D.BODY_CAT_NAMES.get(str(st.kind), ""))   # (the lineage chip: which kind gave the step)
		if bool(st.get("to_rate", false)):
			# (turned into fire rate: no part of the number; said after it, and on its own line)
			var r1: float = float(st.v) / float(D.ENGINE.swap.per) * float(D.ENGINE.swap.step)
			rate_v += r1
			lines.append(D.t("%s\t→ 射速\t射速 +%d%%") % [nm, int(round(100.0 * minf(D.SWAP_CAP, r1)))])
			continue
		if st.has("copy"):
			nm += D.t("（复制") + str(mod_info(str(st.copy)).get("name", st.copy)) + D.t("）")
		var cond: bool = bool(st.get("cond", st.get("conditional", false)))
		best = best + float(st.v) if str(st.op) == "+" else best * float(st.v)
		if cond:
			cond_names.append(nm + " " + step_text(st))
		else:
			parts.append(step_text(st))
		# (tab-separated: the popup sets chip, step and result in three columns)
		if cond:
			lines.append(D.t("%s（条件）\t%s\t条件满足时生效") % [nm, step_text(st)])
		else:
			lines.append("%s\t%s\t= %s" % [nm, step_text(st), D.num_text(float(st.get("after", 0.0)))])
	var final: float = float(steps[steps.size() - 1].get("after", steps[0].v))
	var out: String = " → ".join(parts) + " = " + D.num_text(final) + ((D.t("   射速 +%d%%") % int(round(100.0 * minf(D.SWAP_CAP, rate_v)))) if rate_v > 0.0 else "") + "\n" + "\n".join(lines)
	if not cond_names.is_empty():
		out += D.t("\n条件全满足：") + D.t("、").join(cond_names) + D.t(" → 最高 = ") + D.num_text(best)
	return out

var card: Dictionary = {}      # {type: weapon/module/upgrade/repair/pack/order, idx/id/level ...}
var title: String = ""
var tag: String = ""            # the small kind line
var tag_col: Color = INK
var body_text: String = ""      # shown when big (the shop), or on hover
var price: int = -1             # >= 0: a price tag hangs over the card
var price_ok: bool = true
var short_by: int = 0
var big: bool = false
var font: Font
var rim: Color = Color(.72, .5, .9)
var on_click: Callable
var locked: bool = false
var dim: bool = false           # can't afford / sold: the card steps back
var shade: float = 1.0          # a card shown but out of reach (a lock in the codex): drawn this much
var recede: float = 0.0         # 0..1: another card has the pointer, this one steps back a little
var lockable: bool = false      # a lock in the top corner (click it to keep the card on offer)
var on_lock: Callable

var clock: float = 0.0
var phase: float = 0.0
var hot: float = 0.0            # hover, eased
var juice_t: float = -1.0
var juice_amt: float = .4
var juice_rot: float = 1.0
var floats: Array = []          # {text, age, col}
var born: float = 0.0           # materialize: 0 -> 1 as the card forms
var window: Control
var art: Node2D
var top_layer: Control           # over the window: the words a card says when it fires
var chip: bool = false          # a module: drawn as a classic circuit chip, not a card
var loud: bool = false          # a card laid out for a choice: its words larger and brighter
var still: bool = false         # no idle bob or sway (cards laid out side by side for a choice)
var held: bool = false          # a chip already in the build (its lit state: amber edge)

# The card as a thing in the hand (TODO 451, after the deckbuilder's Moveable/Card code): it
# follows where it should be on a spring (and leans with its own speed), turns in perspective
# toward the pointer, catches the light, forms out of specks and breaks into them. A click picks it
# up (it rises and shows what can be done with it underneath); it can be dragged and dropped.
const CARD_SHADER = preload("res://assets/run_card.gdshader")
static var audio_ref = null     # the game's audio (hover ticks, pick-up, put-down)
var home: Vector2 = Vector2.INF # where it rests (parent space)
var vel: Vector2 = Vector2.ZERO
var draggable: bool = false
var dragging: bool = false
var press_at: Vector2 = Vector2.INF
var grab: Vector2 = Vector2.ZERO
var selected: bool = false
var actions: Array = []         # [{text, ok, cb}] buttons under the card while it is picked
var act_press: int = -1
var act_clicked: Dictionary = {} # action index -> clock of its click (the press shows a moment)
var on_drop: Callable           # func(global point) -> bool: dropped somewhere that takes it
var dying: bool = false         # breaking into specks (sold, refreshed away)
var gone: float = 0.0
var specks: Array = []          # {p, v, age, life, col, r}
var was_over: bool = false
var was_born: bool = false
var mat: ShaderMaterial
var popup_side: int = 0         # 1 right, -1 left, 0 above (decided by where the card stands)
var popup_on: bool = true
var base_z: int = 0            # raised while it flies across other layers (bought)
var actions_up: bool = false    # its buttons above it (a chip in the strip along the screen's foot)
var on_drag: Callable           # func(global point): called every frame while it is dragged (the others make room)
var formula_fn: Callable        # a gun in the strip: func() -> Array of RunModules.preview steps (shown on hover)
var warn_fn: Callable           # a gun at the supply stop: func() -> a red line ("" none), read live on hover
var rate_fn: Callable           # TODO 480: a gun at the supply stop: func() -> "每发 N；每秒 M 发" (and the volley past the floor)
const WARN_ZH := "单发伤害低于装甲门槛，伤害 -75%"

func setup(c: Dictionary, use_font: Font, rim_col: Color, is_big: bool) -> void:
	card = c
	font = use_font
	rim = rim_col
	big = is_big
	phase = randf() * TAU
	mat = ShaderMaterial.new()
	mat.shader = CARD_SHADER
	mat.set_shader_parameter("seed", randf())
	material = mat
	size = Vector2(196, 290) if big else Vector2(112, 156)
	pivot_offset = size * .5
	mouse_filter = Control.MOUSE_FILTER_STOP
	describe()
	window = Control.new()
	window.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.position = Vector2(8, 8)
	window.size = Vector2(size.x - 16, size.y * (.56 if big else .6))
	window.draw.connect(draw_window)
	add_child(window)
	art = RunFx.new()
	art.icon = icon_spec()
	art.icon_rim = rim
	var grey := ShaderMaterial.new()
	grey.shader = GREY
	art.material = grey
	window.add_child(art)
	if str(card.type) in ["weapon", "upgrade"] and field_ref != null and is_instance_valid(field_ref):
		# The gun as the campaign draws it on its rooftop (battlefield draw_form, through its pen),
		# with the stars of its level.
		art.visible = false
		body_art = Node2D.new()
		body_art.draw.connect(draw_body_gun)
		window.add_child(body_art)
	top_layer = Control.new()
	top_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_layer.size = size
	top_layer.draw.connect(draw_floats)
	add_child(top_layer)
	fit_art()
	# Every card is a classic Defense Circuit chip now (TODO 449, user 12-05): one look everywhere.
	chip = true
	window.visible = false
	if body_art != null:
		# (In a chip a gun wears the circuit's turret mark; its real drawing stands on the rooftop.)
		body_art.queue_free()
		body_art = null
	resize(Vector2(240, 124) if big else Vector2(160, 58))

func draw_body_gun() -> void:
	var f = field_ref
	if f == null or not is_instance_valid(f):
		return
	var idx: int = int(card.idx)
	var k: int = int(BODY_PREF.get(idx, 0))
	var lv: int = int(card.get("level", 1)) + (1 if str(card.type) == "upgrade" else 0)
	var stars: int = clampi(lv - 1, 0, 3)
	var spec: Dictionary = f.sim.BODIES[0][k]
	var radius: float = (float(spec.size) + 7.0) * 1.5
	# Its rooftop under it, as on the field: a dark block with a lit edge and a few windows.
	var top_y: float = radius * .42
	if chip:
		top_y = 99999.0  # (no building in the chip's icon well)
	body_art.draw_rect(Rect2(Vector2(-radius * 1.05, top_y), Vector2(radius * 2.1, 220.0)), Color(.035, .035, .04))
	body_art.draw_line(Vector2(-radius * 1.05, top_y), Vector2(radius * 1.05, top_y), Color(.8, .8, .78, .45), 1.2)
	for wy in (0 if chip else 4):
		for wx in 5:
			if (wx * 7 + wy * 3 + k) % 4 != 0:
				body_art.draw_rect(Rect2(Vector2(-radius * .8 + wx * radius * .38, top_y + 10.0 + wy * 12.0), Vector2(2.5, 4.0)), Color(1, .9, .7, .35))
	f.pen = body_art.get_canvas_item()
	f.draw_form(str(spec.get("form", "node")), Vector2.ZERO, radius * (1.0 + .05 * stars), 0.0, k, false, Vector2.UP, 1.0, 1.0, stars, "0:%d" % k)
	f.pen = RID()

func resize(v: Vector2) -> void:
	size = v
	pivot_offset = size * .5
	if mat != null:
		mat.set_shader_parameter("card_size", size)
	window.size = Vector2(size.x - 16, size.y * (.56 if big else .6))
	top_layer.size = size
	fit_art()

func describe() -> void:
	match str(card.type):
		"weapon":
			var w: Dictionary = D.WEAPONS[int(card.idx)]
			title = str(w.name)
			tag = D.t("武器") if int(card.get("level", 1)) <= 1 else D.t("武器 · Lv%d") % int(card.level)
			tag_col = KIND_COL.weapon
			body_text = D.t("%s\n弱点：%s") % [w.note, w.weak]
		"upgrade":
			title = D.t("%s 升级") % D.weapon_name(int(card.idx))
			tag = "Lv%d → Lv%d" % [int(card.get("level", 1)), int(card.get("level", 1)) + 1]
			tag_col = KIND_COL.upgrade
			body_text = D.t("伤害 ×%s") % str(D.LEVEL_MULT)
		"module":
			var m: Dictionary = mod_info(str(card.id))
			title = str(m.name)
			tag = D.t("模块 · ") + str(KIND_NAMES.get(str(m.get("kind", "")), ""))
			tag_col = KIND_COL.get(str(m.get("kind", "")), INK)
			body_text = str(m.text) + ((D.t("\n期望 ") + str(m.expect)) if m.has("expect") else "")
		"repair":
			title = D.t("抢修")
			tag = D.t("核心 +%d") % int(D.REPAIR_AMOUNT)
			tag_col = KIND_COL.repair
			body_text = D.t("核心立即恢复 %d 点生命值") % int(D.REPAIR_AMOUNT)
		"pack":
			var pk: Dictionary = D.PACKS[str(card.id)]
			title = str(pk.name)
			tag = D.t("补充包 · 挑 1 个")
			tag_col = KIND_COL.pack
			body_text = str(pk.text)
		"order":
			var o: Dictionary = D.ORDERS[str(card.id)]
			title = str(o.name)
			tag = D.t("永久强化")
			tag_col = KIND_COL.order
			body_text = str(o.text)
		"perk":
			# A carry-over perk (TODO 463-②, run_profile.gd): what its next level gives.
			var pk2: Dictionary = RunProfile.perk_def(str(card.id))
			var lv: int = int(card.get("level", 0))
			title = str(pk2.name)
			tag = D.t("局外 · Lv%d/%d") % [lv, int(pk2.max)]
			tag_col = KIND_COL.order
			body_text = ("→ " + RunProfile.perk_text(str(card.id), lv + 1)) if lv < int(pk2.max) else (D.t("已满 · ") + RunProfile.perk_text(str(card.id), lv))
		"body", "body_up":
			# A planetary gun (TODO 461): a classic body, in a socket of its own.
			var key: String = "%d:%d" % [int(card.stage), int(card.slot)]
			var lv: int = int(card.get("level", 1))
			title = str(D.BODY_NAMES.get(key, D.t("天体炮"))) + (D.t(" 升星") if str(card.type) == "body_up" else "")
			tag = (D.t("天体炮 · Lv%d") % lv) if str(card.type) == "body" else "Lv%d → Lv%d" % [lv, lv + 1]
			tag_col = KIND_COL.weapon
			body_text = str(D.BODY_TEXT.get(key, "")) if str(card.type) == "body" else D.t("星级 +1：提升伤害或射速")

func icon_spec() -> Dictionary:
	match str(card.type):
		"weapon", "upgrade":
			return {"weapon": int(card.idx), "level": int(card.get("level", 1)) + (1 if str(card.type) == "upgrade" else 0)}
		"module":
			return {"module": str(card.id)}
		"repair":
			return {"module": "repair"}
		"pack":
			return {"module": "pack_" + str(card.id)}
		"order":
			return {"module": "order"}
		"body", "body_up":
			return {"module": ""}
	return {"module": ""}

func fit_art() -> void:
	# Stand the thing on the window's ground line, scaled to fit the window.
	var wsz: Vector2 = window.size
	if body_art != null:
		if chip:
			# The gun stands in the chip's icon well, left.
			var well: float = minf(size.y - 16.0, 64.0)
			body_art.scale = Vector2.ONE * (well / 78.0)
			body_art.position = Vector2(10.0 + well * .5, size.y * .5 + (0.0 if big else 2.0))
		else:
			var kk: float = minf(wsz.x, wsz.y) / 110.0
			body_art.scale = Vector2.ONE * kk
			body_art.position = Vector2(wsz.x * .5, wsz.y * .5)
	var k: float = 1.0
	if art.icon.has("weapon"):
		var lv: int = int(art.icon.level)
		var s0: float = 1.7 + .2 * (lv - 1)
		var tall: float = ((30.0 + 12.0 * lv) * s0 + 60.0) if int(art.icon.weapon) == 1 else (60.0 * s0 + 30.0)
		var wide: float = 70.0 * s0
		k = minf(wsz.y * .82 / tall, wsz.x * .86 / wide)
	else:
		k = minf(wsz.y / 70.0, wsz.x / 80.0) * .95
	art.scale = Vector2.ONE * k
	art.position = Vector2(wsz.x * .5, wsz.y - 10.0)

func juice(text: String, col: Color = Color(-1, 0, 0), amount: float = -1.0) -> void:
	juice_t = 0.0
	juice_amt = amount if amount >= 0.0 else (.055 if chip and not big else .11)
	juice_rot = 1.0 if randf() < .5 else -1.0
	if floats.size() < 3 and text != "":
		floats.append({"text": text, "age": 0.0, "col": tag_col if col.r < 0.0 else col})

func _process(delta: float) -> void:
	clock += delta
	born = minf(1.0, born + delta / .45)
	var mp: Vector2 = pointer()
	var over: bool = Rect2(Vector2.ZERO, size).has_point(mp) and is_visible_in_tree() and pointer_reaches()
	hot = move_toward(hot, 1.0 if over else 0.0, delta * 7.0)
	z_index = maxi(base_z, 10 if hot > .05 or dragging else 0)  # the card under the pointer (and its popover) on top
	if juice_t >= 0.0:
		juice_t += delta
		if juice_t > JUICE_T:
			juice_t = -1.0
	for f in floats:
		f.age = float(f.age) + delta
	floats = floats.filter(func(f): return float(f.age) < .85)
	# Where it should be: home, lifted under the pointer, higher when picked; under the pointer
	# while dragged. It follows on a spring (exp(-50 dt) damping, 35/s pull) and leans with its
	# own sideways speed.
	if home == Vector2.INF:
		home = position
	if has_meta("rest_y"):
		home.y = float(get_meta("rest_y"))
	var form: float = 1.0 - pow(1.0 - clampf(born, 0.0, 1.0), 3.0)
	var target: Vector2 = home + Vector2(0.0, -10.0 * hot - (24.0 if selected else 0.0) + (0.0 if still else 2.0 * sin(clock * 1.1 + phase)) + (1.0 - form) * 26.0)
	if dragging:
		target = parent_mouse() - grab
		if on_drag.is_valid():
			on_drag.call(mouse_global())
	var e: float = exp(-50.0 * delta)
	vel = vel * e + (1.0 - e) * (target - position) * 35.0 * delta
	var vmax: float = 4200.0 * delta
	if vel.length() > vmax:
		vel = vel.normalized() * vmax
	position += vel
	if (target - position).length() < .2 and vel.length() < .2:
		position = target
		vel = Vector2.ZERO
	var sway: float = 0.0 if still else .012 * sin(clock * 1.7 + phase)
	var rot: float = sway + clampf(vel.x * .012, -.4, .4)
	var sc: float = 1.0 + (.03 if chip and not big else .05) * hot + (.1 if dragging else 0.0)
	if juice_t >= 0.0:
		var left: float = maxf(0.0, 1.0 - juice_t / JUICE_T)
		sc += juice_amt * sin(50.8 * juice_t) * pow(left, 3.0)
		rot += 2.0 * .4 * .4 * juice_amt * juice_rot * sin(40.8 * juice_t) * pow(left, 2.0)
	sc *= lerpf(.9, 1.0, form)
	scale = Vector2.ONE * sc
	rotation = rot
	# The turn toward the press: the pointer's place on the card, or a slow circle at rest; while
	# dragged, against its motion.
	var amb: float = clock * (1.56 + fmod(phase, 1.0)) + phase
	var tv: Vector2 = Vector2(cos(amb), sin(amb))
	var amount: float = .07
	if hot > 0.0:
		var mt: Vector2 = ((mp - size * .5) / (size * .5)).clamp(Vector2(-1, -1), Vector2(1, 1))
		tv = tv.lerp(mt, hot)
		amount = lerpf(.07, .42, hot)
	if dragging:
		tv = (-vel / 14.0).clamp(Vector2(-1, -1), Vector2(1, 1))
		amount = .35
	# Breaking up, forming: the specks along a noise edge.
	if dying:
		gone = minf(1.0, gone + delta / .38)
		if gone >= 1.0:
			queue_free()
	var dis: float = gone if dying else (1.0 - smoothstep(0.0, 1.0, clampf(born / .9, 0.0, 1.0)) if born < 1.0 else 0.0)
	if born <= 0.0 and not dying:
		dis = 1.0
	if mat != null:
		mat.set_shader_parameter("tilt", tv)
		mat.set_shader_parameter("amt", amount)
		mat.set_shader_parameter("sheen", (.3 + .7 * hot) if not dim else .1)
		mat.set_shader_parameter("dissolve", dis)
		mat.set_shader_parameter("edge_col", chip_tint() if chip else GOLD)
	if born > 0.0 and not was_born:
		was_born = true
		spray(14, chip_tint(), 60.0)
	for sp in specks:
		sp.age = float(sp.age) + delta
		sp.p = Vector2(sp.p) + Vector2(sp.v) * delta
		sp.v = Vector2(sp.v) * exp(-2.5 * delta) + Vector2(0, -20.0) * delta
	specks = specks.filter(func(sp): return float(sp.age) < float(sp.life))
	# The hover tick: a tiny jump and a soft click, a little different each time.
	if over and not was_over and born >= 1.0 and not dying and not dragging:
		juice("", Color(-1, 0, 0), .02)
		if audio_ref != null:
			audio_ref.sfx("code_key", -21.0, randf_range(.9, 1.1), false)
	was_over = over
	var sh: float = lerpf(shade, 1.0, hot)   # (pointed at, a shaded card comes up to be read)
	modulate.a = form * ((.92 if short_by <= 2 else .8) if dim else 1.0) * sh
	var rec: float = (1.0 - .4 * recede) * lerpf(.55, 1.0, sh)
	modulate.r = rec
	modulate.g = rec
	modulate.b = rec
	queue_redraw()
	window.queue_redraw()
	top_layer.queue_redraw()
	if body_art != null:
		body_art.queue_redraw()
		if chip:
			var lit2: float = maxf(0.0, 1.0 - juice_t / JUICE_T) if juice_t >= 0.0 else 0.0
			var well2: float = minf(size.y - 16.0, 64.0)
			body_art.position = Vector2(10.0 + well2 * .5, size.y * .5 + (0.0 if big else 2.0) - (8.0 + 12.0 * hot + 16.0 * lit2))

func pointer_reaches() -> bool:
	# Only when nothing stands between the pointer and this card (a pause veil, an overlay).
	if test_mouse != Vector2.INF or dragging:
		return true
	var hc: Control = get_viewport().gui_get_hovered_control()
	return hc == self or (hc != null and is_ancestor_of(hc))

func mouse_global() -> Vector2:
	return test_mouse if test_mouse != Vector2.INF else get_global_mouse_position()

func parent_mouse() -> Vector2:
	# The pointer in the parent's space (screenshots feed it through test_mouse).
	if test_mouse != Vector2.INF:
		return get_parent().get_global_transform_with_canvas().affine_inverse() * test_mouse
	return get_parent().get_local_mouse_position()

func pointer() -> Vector2:
	if test_mouse != Vector2.INF:
		return get_global_transform_with_canvas().affine_inverse() * test_mouse
	return get_local_mouse_position()

func lock_rect() -> Rect2:
	return Rect2(Vector2(size.x - 34, -4), Vector2(32, 30)) if chip else Rect2(Vector2(14, 14), Vector2(28, 28))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if lockable and on_lock.is_valid() and lock_rect().grow(4.0).has_point(event.position):
				on_lock.call()
				accept_event()
				return
			var ai: int = action_at(event.position)
			if ai >= 0:
				act_press = ai
				accept_event()
				return
			press_at = event.position
			grab = parent_mouse() - position
			accept_event()
		else:
			if act_press >= 0:
				var ai2: int = act_press
				act_press = -1
				if action_at(event.position) == ai2 and ai2 < actions.size():
					act_clicked[ai2] = clock
					var act: Dictionary = actions[ai2]
					if bool(act.get("ok", true)):
						(act.cb as Callable).call()
					else:
						juice("", Color(-1, 0, 0), .06)
						if audio_ref != null:
							audio_ref.ui("ui_deny")
				accept_event()
				return
			if dragging:
				dragging = false
				var taken: bool = on_drop.is_valid() and bool(on_drop.call(mouse_global()))
				if not taken and audio_ref != null:
					audio_ref.sfx("card_miss", -16.0, randf_range(.95, 1.05), false)
			elif press_at != Vector2.INF and on_click.is_valid():
				on_click.call()
			press_at = Vector2.INF
			accept_event()
	elif event is InputEventMouseMotion and press_at != Vector2.INF and draggable and not dragging:
		if event.position.distance_to(press_at) > 9.0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			dragging = true
			selected = false
			if audio_ref != null:
				audio_ref.sfx("card_pick", -14.0, randf_range(1.05, 1.15), false)

func _has_point(point: Vector2) -> bool:
	# The buttons under a picked card belong to it.
	return Rect2(Vector2.ZERO, size).has_point(point) or action_at(point) >= 0 or (lockable and lock_rect().grow(4.0).has_point(point))

func action_rect(i: int) -> Rect2:
	var n: int = actions.size()
	var w: float = size.x if n == 1 else (size.x - 10.0 * (n - 1)) / n
	var x0: float = size.x * .5 - (w * n + 10.0 * (n - 1)) * .5
	if actions_up:
		return Rect2(Vector2(x0 + i * (w + 10.0), -chip_h() - 54.0), Vector2(w, 42.0))
	return Rect2(Vector2(x0 + i * (w + 10.0), size.y + 12.0), Vector2(w, 42.0))

func action_at(point: Vector2) -> int:
	if not selected:
		return -1
	for i in actions.size():
		if action_rect(i).has_point(point):
			return i
	return -1

func spray(n: int, col: Color, speed: float) -> void:
	# Specks off the card's edge (forming, bought, broken).
	if not is_inside_tree():
		return
	for i in n:
		var side: int = i % 4
		var t: float = randf()
		var p: Vector2 = [Vector2(t * size.x, 0), Vector2(size.x, t * size.y), Vector2(t * size.x, size.y), Vector2(0, t * size.y)][side]
		var out: Vector2 = (p - size * .5).normalized()
		specks.append({"p": p, "v": out * speed * randf_range(.5, 1.4) + Vector2(randf_range(-20, 20), randf_range(-30, 10)), "age": 0.0, "life": randf_range(.4, .8), "col": col, "r": randf_range(1.2, 2.6)})

func break_up() -> void:
	dying = true
	gone = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	spray(18, chip_tint(), 90.0)

func box(c: Color, r: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	return s

func chip_tint() -> Color:
	# Black and white with gold: the kinds differ in brightness only (KIND_COL), never in hue.
	return Color(tag_col, 1.0)

func branch() -> String:
	match str(card.type):
		"weapon", "upgrade":
			return "turrets"
		"body", "body_up":
			return "bodies"
		"pack":
			return "deploy"
		"order":
			return "core"
		"perk":
			return str({"cash": "econ", "core": "core", "refresh": "deploy", "slot": "machines", "rewind": "reload"}.get(str(card.id), "core"))
	return str(MODULE_BRANCH.get(str(card.get("id", "")), "react"))

func chip_sub() -> String:
	match str(card.type):
		"module":
			return str(KIND_NAMES.get(str(mod_info(str(card.id)).get("kind", "")), ""))
		"weapon":
			return D.t("武器 · Lv%d") % int(card.get("level", 1))
		"upgrade":
			return D.t("升级 · Lv%d → Lv%d") % [int(card.get("level", 1)), int(card.get("level", 1)) + 1]
		"body":
			return (D.t("天体炮 · Lv%d") if big else D.t("天体 Lv%d")) % int(card.get("level", 1))
		"body_up":
			return D.t("升星 · Lv%d → Lv%d") % [int(card.get("level", 1)), int(card.get("level", 1)) + 1]
		"pack":
			return D.t("补充包")
		"order":
			return D.t("永久强化")
		"perk":
			return tag
	return tag

func chip_h() -> float:
	# How high the chip's face stands over its rect (its side shows under it).
	var lit: float = maxf(0.0, 1.0 - juice_t / JUICE_T) if juice_t >= 0.0 else 0.0
	return 5.0 + 3.0 * hot + 6.0 * lit

func draw_title(at: Vector2, w: float, fs: int, ink: Color, line_gap: float) -> void:
	# A long name is never cut off: first a smaller size, then two lines (TODO 476).
	if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, w, fs, ink)
		return
	var small: int = maxi(11, fs - 4)
	if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x <= w:
		draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, w, small, ink)
		return
	if not D.is_zh():
		# (TODO 525: in the other languages a name tries two sizes smaller still before it takes two lines)
		for s in [small - 1, small - 2]:
			if s >= 11 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= w:
				draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, w, s, ink)
				return
	var ls: PackedStringArray = wrap_text(title, small, w)
	for i in mini(2, ls.size()):
		draw_string(font, at + Vector2(0, -line_gap * .5 + i * line_gap), ls[i], HORIZONTAL_ALIGNMENT_LEFT, w, small, ink)

func draw_chip_block() -> void:
	# The classic Defense Circuit chip (tech_tree.gd draw_block / draw_chip_face): a block standing
	# on the board, the branch tint down its left edge, its mark (a gun stands in the well for
	# guns), its name. It rises under the pointer and jumps when it fires.
	# No outline (user: no frames): the face reads by light and shade — a lit top edge, a shaded
	# foot — and a solder point at each end of the lit edge, gold once the chip is in the build.
	if glyphs == null:
		glyphs = TechTree.new()
	if glyphs.cfont == null:
		glyphs.cfont = font  # (the econ mark writes its coin's sign with the board font)
	var lit: float = maxf(0.0, 1.0 - juice_t / JUICE_T) if juice_t >= 0.0 else 0.0
	var tint: Color = chip_tint()
	var base := Rect2(Vector2.ZERO, size)
	var h: float = chip_h()
	var top := Rect2(base.position - Vector2(0, h), base.size)
	draw_rect(Rect2(base.position + Vector2(4, 7), base.size), Color(0, 0, 0, .4))
	var on: bool = held or lit > 0.0
	var gold_edge: bool = on  # (gold means "in the build", as on the classic board)
	draw_rect(Rect2(Vector2(top.position.x, top.end.y - 4), Vector2(top.size.x, h + 4)), Color(.17, .13, .07) if on else Color(.08, .08, .075))
	draw_line(Vector2(top.position.x, base.end.y), base.end, Color(0, 0, 0, .5), 1.0)
	var bg: Color = Color(.12, .1, .065, .97) if on else (Color(.085, .085, .08, .95) if not dim else Color(.06, .06, .06, .94))
	if selected or hot > 0.0:
		bg = bg.lerp(Color(.2, .17, .11, bg.a) if on else Color(.15, .15, .14, bg.a), .6 * maxf(hot, 1.0 if selected else 0.0))
	draw_style_box(TechTree.box(bg, Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 7), top)
	# Light from above: a bright line along the top edge (short of the rounded corners), a shaded
	# foot along the bottom.
	var edge_a: float = (.62 + .38 * lit) if gold_edge else ((.95 if selected else .2 + .45 * hot) if not dim else .1)
	var edge_c: Color = GOLD if gold_edge else (Color.WHITE if selected else INK)
	draw_line(top.position + Vector2(9, 1), Vector2(top.end.x - 9, top.position.y + 1), Color(edge_c, edge_a), 1.5, true)
	draw_line(Vector2(top.position.x + 8, top.end.y - 1.5), Vector2(top.end.x - 8, top.end.y - 1.5), Color(0, 0, 0, .55), 1.5, true)
	# A solder point at each end of the lit edge.
	var pad_c: Color = Color(GOLD, .75 + .25 * lit) if gold_edge else Color(1, 1, 1, (.3 + .3 * hot) if not dim else .1)
	for px in [top.position.x + 9.0, top.end.x - 9.0]:
		dot(self, Vector2(px, top.position.y + 1.5), 2.2, pad_c)
	if lit > 0.0:
		draw_texture_rect(GLOW, top.grow(18.0), false, Color(GOLD, .3 * lit))
	var hum: float = .55 + .35 * sin(clock * 4.0 + phase)
	var stripe_a: float = (.8 + .2 * hum if on else .7) * (1.0 if not dim else .55)
	draw_rect(Rect2(top.position + Vector2(2, 5), Vector2(3, top.size.y - 10)), Color(GOLD if on else Color(.9, .9, .88), stripe_a))
	var well: float = minf(top.size.y - 16.0, 64.0)
	var die_c: Vector2 = top.position + Vector2(10.0 + well * .5, top.size.y * .5)
	if body_art == null:
		var icon_r: float = clampf(well * .32, 7.0, 18.0)
		if on:
			dot(self, die_c, icon_r * 1.25, Color(GOLD, .08 + .22 * lit))
		var gcol := Color(tint.lerp(GOLD, .55) if on else tint, (.95 if on or not dim else .55))
		if str(card.type) == "pack":
			# A sealed supply pack (TODO 486, direction C): a line crystal, its gold girdle, what it holds below.
			# TODO 489: the 3D crystal, baked once into a small image (the line crystal until it is ready)
			var p3 = preload("res://scripts/run/run_pack_3d.gd")
			var ic: Dictionary = p3.icon(str(card.id), get_tree() if is_inside_tree() else null)
			if ic.is_empty():
				var pa = preload("res://scripts/run/run_pack_art.gd")
				pa.draw(self, str(card.id), die_c, minf(minf(well * .6, (top.size.y - 16.0) * .46), (well * .5 + 2.0) / pa.reach(str(card.id))), 0.0, false, 1.0 if not dim else .55)
			else:
				var isz: float = minf(well * 1.56, top.size.y - 4.0)
				var io: Vector2 = die_c - Vector2.ONE * isz * .5
				var ik: float = isz / float(ic.px)
				var ia: float = 1.0 if not dim else .55
				draw_texture_rect(GLOW, Rect2(io + Vector2(ic.pts.core) * ik - Vector2.ONE * isz * .14, Vector2.ONE * isz * .28), false, Color(1, .74, .25, .14 * ia))
				draw_texture_rect(ic.tex, Rect2(io, Vector2(isz, isz)), false, Color(1, 1, 1, ia))
				p3.glint(self, io + Vector2(ic.pts.tip) * ik, isz * .07, .7 * ia)
		else:
			if str(card.type) in ["body", "body_up"] and field_ref != null and is_instance_valid(field_ref):
				# A planetary gun wears its own classic shape (battlefield draw_form), not the branch mark.
				var spec: Dictionary = field_ref.sim.BODIES[int(card.stage)][int(card.slot)]
				var stars: int = clampi(int(card.get("level", 1)) - 1, 0, 3)
				field_ref.pen = get_canvas_item()
				field_ref.draw_form(str(spec.get("form", "node")), die_c, icon_r * (1.45 if big else 1.0) * float({"quasar": .55, "comet": .45, "pulsar": .7, "wall": .8, "probe": .85, "sedna": .8}.get(str(spec.get("form", "node")), 1.0)), .35 if on else 0.0, int(card.slot), false, Vector2.UP, 1.0, 1.0, stars, "%d:%d" % [int(card.stage), int(card.slot)])
				field_ref.pen = RID()
			elif str(card.type) in ["weapon", "upgrade"] and D.GUN_LOOK.has(int(card.get("idx", -1))) and field_ref != null and is_instance_valid(field_ref):
				# A chapter gun (TODO 462) wears its own outline, as it stands on the field, in the other
				# guns' mark colour and size.
				GunArt.draw(self, int(card.idx), die_c, icon_r, -PI * .5, 0.0, gcol, maxf(1.25, icon_r * .13))
			else:
				glyphs.draw_glyph(self, branch() if branch() != "core" else "react", die_c, icon_r, gcol)
	else:
		draw_style_box(TechTree.box(Color(0, 0, 0, .35), Color(tint, .25), 0, Color(0, 0, 0, 0), 6), Rect2(die_c - Vector2.ONE * well * .5, Vector2.ONE * well))
	var tx: float = top.position.x + 18.0 + well
	var w: float = top.end.x - tx - 8.0
	var ink := Color(INK, .95 if not dim else .62)
	var fs: int = 15 if not big else 19
	if str(card.type) == "module":
		# Rarity: one to three small gold dots, brighter gold the rarer (no frame, no colour).
		var rar: int = rarity_of(str(card.id))
		var dy: float = (top.position.y + 45.0) if big else (top.end.y - top.size.y * .16 - 4.0)
		for k in mini(rar + 1, 3):
			var dp := Vector2(top.end.x - 18.0 - k * 12.0, dy)
			dot(self, dp, 7.5, Color(rarity_col(rar), (.1 + .08 * rar) * (1.0 if not dim else .5)))
			dot(self, dp, 5.6, Color(0, 0, 0, .55))   # (a dark seat: the dot reads on any face)
			dot(self, dp, 4.4, rarity_col(rar, 1.0 if not dim else .55))
			dot(self, dp + Vector2(-1.2, -1.2), 1.4, Color(1, 1, 1, .45 if not dim else .2))
	if big:
		draw_title(Vector2(tx, top.position.y + 30), w - (22.0 if lockable else 0.0), fs, ink, 17.0)   # (TODO 525: clear of the lock)
		draw_string(font, Vector2(tx, top.position.y + 50), chip_sub(), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(GOLD if on else tint.lerp(INK, .4), .9 if not dim else .5))
		var lines: PackedStringArray = wrap_text(body_text.replace("\n", " "), 13, w)
		if str(card.type) == "module" and mod_info(str(card.id)).has("expect"):
			# (TODO 474: a gambling chip's words, then its expected worth on a line of its own)
			var said: PackedStringArray = wrap_text(str(mod_info(str(card.id)).text), 13, w)
			lines = PackedStringArray([said[0] if said.size() > 0 else "", D.t("期望 ") + str(mod_info(str(card.id)).expect)])
		# TODO 477: a card that answers the colossus's rule: a gold corner, and its own gold line
		var answer: String = ""
		if str(card.get("counter", "")) != "" and D.RULES.has(str(card.counter)):
			var next_scale: bool = run_ref != null and run_ref.round_over()
			answer = (D.t("克制下一尺度 Boss：") if next_scale else D.t("克制本尺度 Boss：")) + str(D.RULES[str(card.counter)].name)
			lines = PackedStringArray([lines[0] if lines.size() > 0 else ""])
			draw_colored_polygon(PackedVector2Array([top.position + Vector2(0, 1), top.position + Vector2(26, 1), top.position + Vector2(0, 27)]), Color(GOLD, .95 if not dim else .55))
		var face_fs: int = 15 if loud else 13
		var face_gap: float = 22.0 if loud else 19.0
		var face_y: float = 76.0
		var face_max: int = 2
		if not loud and lines.size() > 2 and not (str(card.type) == "module" and mod_info(str(card.id)).has("expect")):
			# (TODO 476: the words are longer now: three lines at a size smaller, the rest on hover)
			face_fs = 12
			face_gap = 16.0
			face_y = 72.0
			face_max = 3
			lines = wrap_text(body_text.replace("
", " "), 12, w)
		for i in mini(face_max, lines.size()):
			var t2: String = lines[i] if not (i == face_max - 1 and lines.size() > face_max) else lines[i].left(maxi(0, lines[i].length() - 1)) + "…"
			draw_string(font, Vector2(tx, top.position.y + face_y + i * face_gap), t2, HORIZONTAL_ALIGNMENT_LEFT, w, face_fs, Color(INK, (.92 if loud else .72) if not dim else .5))
		if answer != "":
			var afs: int = 13
			while afs > 9 and font.get_string_size(answer, HORIZONTAL_ALIGNMENT_LEFT, -1, afs).x > w:
				afs -= 1   # (a longer rule name: the line goes a size smaller, not off the card)
			draw_string(font, Vector2(tx, top.position.y + face_y + (face_gap if lines.size() > 0 else 0.0)), answer, HORIZONTAL_ALIGNMENT_LEFT, w, afs, Color(GOLD, .98 if not dim else .55))
		if str(card.type) == "body" and field_ref != null and is_instance_valid(field_ref) and field_ref.sim.has_method("body_hit_base"):
			# One figure to weigh the gun by: its hit before the chips and the scale's multiplier.
			var hit: float = float(field_ref.sim.body_hit_base(int(card.stage), int(card.slot)))
			if lines.size() < 2:
				draw_string(font, Vector2(tx, top.position.y + 76 + 22), D.t("基础单发伤害 ") + D.num_text(hit), HORIZONTAL_ALIGNMENT_LEFT, w, 15, Color(GOLD, .9 if not dim else .5))
				var hw: float = font.get_string_size(D.t("基础单发伤害 ") + D.num_text(hit), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8.0
				draw_string(font, Vector2(tx + hw, top.position.y + 76 + 22), D.t("未计入芯片效果和尺度倍率"), HORIZONTAL_ALIGNMENT_LEFT, w - hw, 13, Color(INK, .78 if not dim else .45))
			else:
				draw_string(font, Vector2(tx, top.position.y + 50), D.t("基础单发伤害 ") + D.num_text(hit), HORIZONTAL_ALIGNMENT_RIGHT, w, 13, Color(GOLD, .9 if not dim else .5))
	else:
		draw_title(Vector2(tx, top.position.y + top.size.y * .46), w, fs, ink, 12.0)
		draw_string(font, Vector2(tx, top.end.y - top.size.y * .14), chip_sub(), HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(GOLD if on else Color(INK, .85), .98 if not dim else .55))

func _draw() -> void:
	if chip:
		draw_chip_block()
		draw_price_tag()
		if lockable:
			var lr: Rect2 = Rect2(Vector2(size.x - 30, 2 - chip_h()), Vector2(26, 22))
			var lc: Vector2 = lr.get_center() + Vector2(0, 3)
			var lcol: Color = Color(GOLD, .95) if locked else Color(INK, (.35 + .4 * hot) * (1.0 if price_ok else .5))
			draw_rect(Rect2(lc + Vector2(-6, -3), Vector2(12, 9)), lcol)
			draw_arc(lc + Vector2(0, -3), 4.2, PI, TAU if locked else TAU - .9, 10, lcol, 1.7, true)
		return
	var r := Rect2(Vector2.ZERO, size)
	var lit: float = maxf(0.0, 1.0 - juice_t / JUICE_T) if juice_t >= 0.0 else 0.0
	# Shadow under the lifted card; a warm glow when it fires.
	draw_style_box(box(Color(0, 0, 0, .35 + .3 * hot)), Rect2(r.position + Vector2(4, 8 + 12 * hot), r.size))
	if hot > 0.0 and not dim:
		draw_texture_rect(GLOW, r.grow(26.0), false, Color(1, 1, 1, .16 * hot))
	if lit > 0.0:
		draw_texture_rect(GLOW, r.grow(30.0), false, Color(GOLD, .4 * lit))  # firing: a gold event
	draw_style_box(box(Color(.058, .058, .066).lerp(Color(tag_col.r * .2, tag_col.g * .2, tag_col.b * .2), .6 * lit)), r)
	# The kind's tab of colour along the top (a tab, not a frame).
	# The tab along the top: the card's weight in the build; it flashes gold as the card fires.
	var tab_col: Color = tag_col.lerp(GOLD, lit) if lit > 0.0 else tag_col
	draw_rect(Rect2(Vector2(size.x * .28, 0), Vector2(size.x * .44, 4.0)), Color(tab_col, .95))
	var ty: float = window.position.y + window.size.y
	var fs: int = 17 if big else 14
	var name_w: float = size.x - 16.0
	draw_string(font, Vector2(8, ty + (26 if big else 20)), title, HORIZONTAL_ALIGNMENT_CENTER, name_w, fs, INK.lerp(Color.WHITE, hot))
	draw_string(font, Vector2(8, ty + (46 if big else 36)), tag, HORIZONTAL_ALIGNMENT_CENTER, name_w, 12 if big else 11, Color(tag_col, .95))
	if big and body_text != "":
		var lines: PackedStringArray = wrap_text(body_text, 13, name_w - 8)
		for i in mini(4, lines.size()):
			draw_string(font, Vector2(8, ty + 70 + i * 18), lines[i], HORIZONTAL_ALIGNMENT_CENTER, name_w, 13, Color(INK, .7))
	draw_price_tag()
	if hot > .05 and not big and body_text != "":
		# Small cards say what they do when the pointer rests on them.
		var lines2: PackedStringArray = wrap_text(body_text, 13, 230.0)
		var bh: float = 30.0 + lines2.size() * 18.0
		var bx := Rect2(Vector2(size.x * .5 - 125.0, -bh - 14.0), Vector2(250.0, bh))
		draw_style_box(box(Color(.04, .04, .045, .96 * hot), 10), bx)
		draw_string(font, bx.position + Vector2(10, 20), title, HORIZONTAL_ALIGNMENT_LEFT, 230, 14, Color(tag_col, hot))
		for i in lines2.size():
			draw_string(font, bx.position + Vector2(10, 40 + i * 18), lines2[i], HORIZONTAL_ALIGNMENT_LEFT, 230, 13, Color(INK, .8 * hot))

func draw_price_tag() -> void:
	if price < 0:
		return
	# The price: a pin label on the chip's foot, like a part's marking on a board (while the card is
	# picked up, its buy button carries the price instead).
	if selected and not actions.is_empty() and not actions_up:
		return
	var pt: String = ("✦ %d" % price) if price > 0 else D.t("免费")
	var pw: float = font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 26.0
	var pr := Rect2(Vector2(size.x * .5 - pw * .5, size.y + 3.0), Vector2(pw, 24))
	var col: Color = GOLD if price_ok else Color(1, .55, .5)
	# Three pins from the chip down into the label.
	for k in 3:
		var px: float = pr.position.x + 8.0 + k * (pw - 16.0) / 2.0
		draw_rect(Rect2(Vector2(px - 1.5, size.y - 1.0), Vector2(3, 5)), Color(col, .5))
	if price_ok:
		var br: float = .5 + .5 * sin(clock * 2.4 + phase)
		draw_texture_rect(GLOW, pr.grow(8.0), false, Color(GOLD, (.05 + .05 * br) * (1.0 + 2.0 * hot)))
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(5)
	sb.bg_color = Color(.09, .085, .07, .97) if price_ok else Color(.13, .07, .065, .95)
	draw_style_box(sb, pr)
	draw_line(pr.position + Vector2(6, .5), Vector2(pr.end.x - 6, pr.position.y + .5), Color(col, .55 + .35 * hot), 1.2, true)  # (lit edge, no frame)
	draw_string(font, pr.position + Vector2(0, 17), pt, HORIZONTAL_ALIGNMENT_CENTER, pw, 15, col)
	if not price_ok and short_by > 0:
		draw_string(font, Vector2(pr.end.x + 8.0, pr.position.y + 17), D.t("还需 %d") % short_by, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, .62, .56))

func draw_floats() -> void:
	var tl: Control = top_layer
	# Specks (forming, breaking, bought).
	for sp in specks:
		var k: float = float(sp.age) / float(sp.life)
		tl.draw_rect(Rect2(Vector2(sp.p) - Vector2.ONE * float(sp.r), Vector2.ONE * float(sp.r) * 2.0), Color(Color(sp.col), (1.0 - k) * .9))
	# The buttons under a picked card: raised blocks that sink into their shadow when pressed.
	if selected and not dragging:
		for i in actions.size():
			var act: Dictionary = actions[i]
			var r: Rect2 = action_rect(i)
			var ok: bool = bool(act.get("ok", true))
			var mp2: Vector2 = pointer()
			var over: bool = r.has_point(mp2)
			var down: bool = (act_press == i and over) or clock - float(act_clicked.get(i, -9.0)) < .1
			var depth: float = 0.0 if down else 5.0
			var face: Color = (GOLD.lightened(.12 if over else 0.0) if ok else Color(.22, .12, .11))
			tl.draw_style_box(box(face.darkened(.55), 12), Rect2(r.position + Vector2(0, 5), r.size))
			var fr := Rect2(r.position + Vector2(0, 5.0 - depth), r.size)
			tl.draw_style_box(box(face, 12), fr)
			tl.draw_string(font, fr.position + Vector2(0, 28), str(act.text), HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, 17, Color("141414") if ok else Color(1, .6, .55))
	# What it is and does, beside the card while the pointer rests on it (a popup that belongs to
	# the card: it moves and lifts with it).
	if popup_on and hot > .05 and not dragging and body_text != "" and born >= 1.0:
		draw_popup(tl)
	# What it just did, over its head.
	for f in floats:
		var ft: float = float(f.age) / .85
		# Big cards say it over their heads; small ones (under the guns, in the fight) say it across
		# their own window, so the words never land on the guns' name plates.
		var y: float = (-10.0 - 30.0 * (1.0 - pow(1.0 - ft, 2.0)) - (34.0 if price >= 0 else 0.0)) if big else ((-38.0 if chip else -6.0) - 8.0 * (1.0 - pow(1.0 - ft, 2.0)))
		var fz: int = int((22.0 if not big else 30.0) * (1.0 + .3 * maxf(0.0, 1.0 - ft * 5.0)))
		var tw: float = font.get_string_size(str(f.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fz).x
		var a: float = 1.0 - smoothstep(.6, 1.0, ft)
		var at := Vector2(size.x * .5 - tw * .5, y)
		top_layer.draw_string_outline(font, at, str(f.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fz, 5, Color(0, 0, 0, .85 * a))
		top_layer.draw_string(font, at, str(f.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fz, Color(Color(f.col).lerp(Color.WHITE, .15), a))


func popup_text() -> String:
	# The card's words, plus what lives on it: a module's current value and count, a gun's formula.
	var t: String = body_text
	if str(card.type) == "module":
		var ro: Dictionary = mod_readout(str(card.id))
		if str(ro.get("now", "")) != "":
			t += D.t("\n当前  %s") % str(ro.now)
		var pr: Array = ro.get("progress", [])
		if pr.size() == 2:
			t += D.t("\n进度  %d / %d") % [int(pr[0]), int(pr[1])]
		if str(card.id) == "lineage":
			# (each kind and what it gives; the ones held marked)
			var held: Dictionary = RunModules.body_kinds(run_ref) if run_ref != null else {}
			for kind in ["rock", "giant", "made", "star", "dense", "galaxy", "cosmos"]:
				t += D.t("\n%s %s：%s") % ["◆" if held.has(kind) else "◇", str(D.BODY_CAT_NAMES[kind]), str(D.LINEAGE[kind].text)]
		if run_ref != null and str(run_ref.fleet) == "snowball" and D.GROWTH.has(str(card.id)):
			t += D.t("\n每通关一个尺度，已积累的成长值 +10%")   # (TODO 480: the snowball fleet)
	elif formula_fn.is_valid():
		var ft: String = formula_text(formula_fn.call())
		if ft != "":
			t += D.t("\n\n算式 · 一般目标（电路栏左 → 右）\n") + ft
		if rate_fn.is_valid() and str(rate_fn.call()) != "":
			t += "\n" + str(rate_fn.call())
	if warn_fn.is_valid() and str(warn_fn.call()) != "":
		t += "
" + str(warn_fn.call())
	return t

func draw_popup(tl: Control) -> void:
	var a0: float = clampf((hot - .05) / .6, 0.0, 1.0)
	var pw: float = 340.0 if formula_fn.is_valid() else 320.0
	var ptext: String = popup_text()
	var lines: Array = rich_lines(ptext, 14, pw - 28.0)
	var ph: float = 80.0 + lines.size() * 21.0 + (14.0 if ptext.ends_with(WARN) else 0.0)
	var side: int = popup_side
	if side == 0:
		side = 2 if big else 0  # (a big chip already says it on its face: the full story goes under it)
	var pw2: float = maxf(pw, size.x)
	if side == 2:
		pw = pw2
		lines = rich_lines(ptext, 14, pw - 28.0)
		ph = 74.0 + lines.size() * 21.0 + (14.0 if ptext.ends_with(WARN) else 0.0)
	var at: Vector2
	if side == 2:
		at = Vector2(size.x * .5 - pw * .5, size.y + (80.0 if selected and not actions.is_empty() else (40.0 if price >= 0 else 22.0)))
	elif side == 1:
		at = Vector2(size.x + 18.0, -10.0)
	elif side == -1:
		at = Vector2(-pw - 18.0, -10.0)
	else:
		at = Vector2(size.x * .5 - pw * .5, -ph - 26.0 - (60.0 if actions_up and selected and not actions.is_empty() else 0.0))
	at.x = clampf(at.x, -get_global_rect().position.x + 12.0, 1600.0 - get_global_rect().position.x - pw - 12.0)
	at.y += (1.0 - a0) * 8.0
	var bx := Rect2(at, Vector2(pw, ph))
	tl.draw_style_box(box(Color(0, 0, 0, .45 * a0), 14), Rect2(bx.position + Vector2(5, 7), bx.size))
	tl.draw_style_box(box(Color(.047, .043, .035, .98 * a0), 14), bx)
	# Wired to its card like a part on the board: a trace up to it.
	if side == 0:
		var cx: float = clampf(size.x * .5, bx.position.x + 20.0, bx.end.x - 20.0)
		tl.draw_line(Vector2(cx, bx.end.y), Vector2(cx, -chip_h() - 2.0), Color(GOLD, .4 * a0), 1.5)
		tl.draw_circle(Vector2(cx, bx.end.y), 2.6, Color(GOLD, .7 * a0))
		tl.draw_circle(Vector2(cx, -chip_h() - 2.0), 2.2, Color(GOLD, .7 * a0))
	if side == 2:
		var tx0: float = size.x * .5 + (size.x * .5 - 26.0) * (1.0 if not (selected and not actions.is_empty()) else 1.0)
		tl.draw_line(Vector2(tx0, size.y + 4.0), Vector2(tx0, bx.position.y), Color(GOLD, .35 * a0), 1.5)
		tl.draw_circle(Vector2(tx0, bx.position.y), 2.6, Color(GOLD, .6 * a0))
	var tint: Color = chip_tint()
	tl.draw_rect(Rect2(bx.position + Vector2(16, 0), Vector2(56, 3)), Color(tint.lerp(GOLD, .5), .9 * a0))
	tl.draw_string(font, bx.position + Vector2(16, 30), title, HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 17, Color(INK, a0))
	tl.draw_string(font, bx.position + Vector2(16, 50), chip_sub(), HORIZONTAL_ALIGNMENT_LEFT, pw - 28.0, 13, Color(tint.lerp(INK, .35), .9 * a0))
	if str(card.type) == "module":
		var rar: int = rarity_of(str(card.id))
		tl.draw_string(font, bx.position + Vector2(0, 50), RARITY_NAMES[rar], HORIZONTAL_ALIGNMENT_RIGHT, pw - 16.0, 14, rarity_col(rar, a0))
	for i in lines.size():
		var x: float = bx.position.x + 16.0
		var whole: String = ""
		for run in lines[i]:
			whole += str(run.t)
		# (TODO 525: the headings as they read in the player's language)
		var head: bool = whole == D.t("\n\n算式 · 一般目标（电路栏左 → 右）\n").strip_edges()   # the formula's heading: quiet
		var best: bool = whole.begins_with(D.t("\n条件全满足：").strip_edges())      # the best case: all gold
		if whole == WARN:
			# Heavy armour ahead and this gun's one hit too light for it: one red line, a red rule.
			var wy: float = bx.position.y + 76.0 + i * 21.0 + 12.0
			tl.draw_line(Vector2(bx.position.x + 16.0, wy - 18.0), Vector2(bx.end.x - 16.0, wy - 18.0), Color(1.0, .36, .32, .35 * a0), 1.0)
			tl.draw_circle(Vector2(bx.position.x + 21.0, wy - 6.0), 4.0, Color(1.0, .36, .32, a0))
			tl.draw_string(font, Vector2(bx.position.x + 32.0, wy), WARN, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, .42, .38, a0))
			continue
		var cols: Array = [16.0, pw * .57, pw * .79]       # a formula line: chip | step | result
		var col: int = 0
		if whole.contains("\t"):
			for run in lines[i]:
				var pieces: PackedStringArray = str(run.t).split("\t")
				for pi in pieces.size():
					if pi > 0:
						col += 1
						x = bx.position.x + float(cols[mini(col, 2)])
					var piece: String = pieces[pi]
					if piece == "":
						continue
					var c3: Color = Color(GOLD if bool(run.hi) else INK, (1.0 if bool(run.hi) else .85) * a0)
					tl.draw_string(font, Vector2(x, bx.position.y + 76.0 + i * 21.0), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c3)
					x += font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			continue
		for run in lines[i]:
			# (the heading quiet but legible; the best case a step apart, bigger, bright gold)
			var fs2: int = 13 if head else (16 if best else 14)
			var col2: Color = Color(INK, .72 * a0) if head else Color(GOLD.lerp(Color.WHITE, .15) if best else (GOLD if bool(run.hi) else INK), (1.0 if (bool(run.hi) or best) else .85) * a0)
			if best and x == bx.position.x + 16.0:
				# (a thin gold rule sets the best case apart)
				tl.draw_line(Vector2(bx.position.x + 16.0, bx.position.y + 76.0 + i * 21.0 - 13.0), Vector2(bx.end.x - 16.0, bx.position.y + 76.0 + i * 21.0 - 13.0), Color(GOLD, .3 * a0), 1.0)
			tl.draw_string(font, Vector2(x, bx.position.y + 76.0 + i * 21.0 + (6.0 if best else 0.0)), str(run.t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, col2)
			x += font.get_string_size(str(run.t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x

func rich_lines(text: String, fs: int, width: float) -> Array:
	# Wrap the words, the figures in gold (×1.5, +30, 50%, 3 秒): [[{t, hi}...], ...].
	var out: Array = []
	for para in text.split("\n"):
		var line: Array = []
		var w: float = 0.0
		var i: int = 0
		var n: int = para.length()
		while i < n:
			var ch: String = para[i]
			var hi: bool = is_figure(para, i)
			var cw: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if w + cw > width and not line.is_empty():
				var carry: String = ""
				if hi and bool(line[line.size() - 1].hi) and line.size() > 1:
					carry = str(line[line.size() - 1].t)   # a figure is not broken from its sign
					line.remove_at(line.size() - 1)
				out.append(line)
				line = []
				w = 0.0
				if carry != "":
					line.append({"t": carry, "hi": true})
					w = font.get_string_size(carry, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if not line.is_empty() and bool(line[line.size() - 1].hi) == hi:
				line[line.size() - 1].t = str(line[line.size() - 1].t) + ch
			else:
				line.append({"t": ch, "hi": hi})
			w += cw
			i += 1
		if not line.is_empty():
			out.append(line)
	return out

func is_figure(t: String, i: int) -> bool:
	var ch: String = t[i]
	if ch in "0123456789":
		return true
	if ch in "×+%.x-":
		var prev: bool = i > 0 and t[i - 1] in "0123456789"
		var nxt: bool = i + 1 < t.length() and t[i + 1] in "0123456789"
		return prev or nxt
	return false


func draw_window() -> void:
	# The window onto the dusk: the district's light low on the horizon, thinning upward.
	var w: Vector2 = window.size
	# Grey dusk: brighter low on the horizon, darker up high (a light source, in black and white).
	var top := Color(.07, .072, .078)
	var low := Color(.17, .175, .18)
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(w.x, 0), Vector2(w.x, w.y * .78), Vector2(0, w.y * .78)])
	window.draw_polygon(pts, PackedColorArray([top, top, low, low]))
	window.draw_rect(Rect2(Vector2(0, w.y * .78), Vector2(w.x, w.y * .22)), Color(.045, .045, .05))
	# A far skyline along the horizon, like the field's.
	var sky := PackedVector2Array([Vector2(0, w.y * .78)])
	var sx: float = 0.0
	var sk: int = 0
	while sx < w.x:
		var bw: float = 6.0 + fmod(sk * 7.3, 9.0)
		var bh: float = 3.0 + fmod(sk * 5.7, 10.0)
		sky.append(Vector2(sx, w.y * .78 - bh))
		sky.append(Vector2(minf(w.x, sx + bw), w.y * .78 - bh))
		sx += bw
		sk += 1
	sky.append(Vector2(w.x, w.y * .78))
	window.draw_colored_polygon(sky, Color(.1, .1, .108))
	for k in 9:
		var sp := Vector2(fmod(37.0 * k + 13.0, w.x), fmod(23.0 * k * k + 7.0, w.y * .5))
		window.draw_circle(sp, .8, Color(1, .97, .9, .35))
	window.draw_line(Vector2(0, w.y - 10.0), Vector2(w.x, w.y - 10.0), Color(rim, .35), 1.0)
	if hot > .02:
		# A narrow sheen across the window that follows the pointer (the card catches the light).
		var mx: float = clampf(pointer().x / size.x, 0.0, 1.0)
		var bw: float = w.x * .18
		var cx: float = lerpf(-bw, w.x + bw, mx)
		window.draw_colored_polygon(PackedVector2Array([Vector2(cx, 0), Vector2(cx + bw, 0), Vector2(cx + bw - w.y * .35, w.y), Vector2(cx - w.y * .35, w.y)]), Color(1, 1, 1, .1 * hot))
	if juice_t >= 0.0:
		# Firing: the window flashes with the card's colour (the art stays visible under it).
		var lf: float = maxf(0.0, 1.0 - juice_t / .3)
		window.draw_texture_rect(GLOW, Rect2(Vector2(-w.x * .2, -w.y * .2), w * 1.4), false, Color(GOLD, .35 * lf))
	if str(card.type) == "weapon" and not big:
		var lv: int = int(card.get("level", 1))
		for j in D.MAX_LEVEL:
			var at := Vector2(window.size.x * .5 + (j - 2) * 9.0, window.size.y - 4.0)
			if j < lv:
				window.draw_circle(at, 2.6, GOLD)
			else:
				window.draw_arc(at, 2.4, 0, TAU, 10, Color(INK, .3), 1.0, true)
	if lockable:
		# The lock, top left: lit gold when the card is kept for the next stop.
		var lr: Rect2 = Rect2(lock_rect().position - window.position, lock_rect().size)
		window.draw_style_box(box(Color(0, 0, 0, .55), 8), lr)
		var lc: Vector2 = lr.get_center() + Vector2(0, 3)
		var lcol: Color = Color(GOLD, .95) if locked else Color(INK, (.35 + .4 * hot) * (1.0 if price_ok else .5))
		window.draw_rect(Rect2(lc + Vector2(-6, -3), Vector2(12, 9)), lcol)
		window.draw_arc(lc + Vector2(0, -3), 4.2, PI, TAU if locked else TAU - .9, 10, lcol, 1.7, true)


func wrap_text(text: String, fs: int, width: float) -> PackedStringArray:
	# Chinese and Japanese break between any two characters; words written with spaces (English, Korean and the
	# other languages, TODO 525) break only at a space, and a word wider than the line is cut where it must be.
	var out := PackedStringArray()
	for para in text.split("\n"):
		var line: String = ""
		for unit in wrap_units(para):
			if line != "" and font.get_string_size((line + unit).strip_edges(false, true), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				out.append(line.strip_edges(false, true))
				line = unit.strip_edges(true, false)
				while line.length() > 1 and font.get_string_size(line.strip_edges(false, true), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
					var cut: int = line.length() - 1
					while cut > 1 and font.get_string_size(line.left(cut), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
						cut -= 1
					out.append(line.left(cut))
					line = line.substr(cut)
			else:
				line += unit
		line = line.strip_edges(false, true)
		if line != "":
			out.append(line)
			if line.length() < 3 and out.size() >= 2 and out[out.size() - 2].length() > 5 and is_cjk(line.unicode_at(0)):
				# (a stray one- or two-character line: the word's tail comes down with it)
				var prev: String = out[out.size() - 2]
				var take: int = 3 - line.length()
				out[out.size() - 2] = prev.left(prev.length() - take)
				out[out.size() - 1] = prev.right(take) + line
	return out

static func is_cjk(c: int) -> bool:
	# Characters a line may break after: CJK ideographs, kana, full-width forms (not Hangul, which uses spaces).
	return (c >= 0x2E80 and c < 0xA000) or (c >= 0xF900 and c < 0xFB00) or (c >= 0xFF00 and c < 0xFFF0)

static func wrap_units(para: String) -> PackedStringArray:
	# The pieces a line is made of: each CJK character on its own (a closing mark stays with the one before it),
	# every other word with the space after it.
	var units := PackedStringArray()
	var word: String = ""
	for ch in para:
		var c: int = ch.unicode_at(0)
		if is_cjk(c):
			if "，。、：；！？）」』》％".contains(ch) and (word != "" or units.size() > 0):
				if word != "":
					word += ch
				else:
					units[units.size() - 1] += ch
				continue
			if word != "":
				units.append(word)
				word = ""
			units.append(ch)
		elif ch == " ":
			word += ch
			units.append(word)
			word = ""
		else:
			if word.ends_with(" "):
				units.append(word)
				word = ""
			word += ch
	if word != "":
		units.append(word)
	return units

static func relocalize() -> void:
	# TODO 525: the tables above in the language now set.
	KIND_NAMES = D.localized(KIND_NAMES_ZH)
	RARITY_NAMES = D.localized(RARITY_NAMES_ZH)
	WARN = D.localized(WARN_ZH)
