extends Control
# Expedition (TODO 500): the chain receipt (连锁结算单). After a fight won, the fight's biggest shot is run back
# from its base: the chips along the strip light up left to right, each pushing the number on (its +X or ×Y),
# then the scale's power, and the total lands. About a second after a fight; the whole of it (3-4 s) when a
# colossus falls. A click or Space jumps to the total (then on); the fight's speed plays it faster; with the
# reduced motion setting only the total is shown.
# The numbers are the pipeline's own record of that shot (run_combat.gd best_shot), never worked out again.
const D = preload("res://scripts/run/run_data.gd")
const INK := Color("ededed")
const DIM := Color("9a9a9a")
const FAINT := Color("5e5e5e")
const GOLD := Color("ffc94d")
const VW := 1600.0
const VH := 900.0
const SHORT_TIME := 1.0       # the whole short receipt, at speed 1
const FULL_TIME := 3.6        # ... the colossus's
const HOLD_SHORT := .35       # the total held before going on
const HOLD_FULL := 1.0

var game = null
var shot: Dictionary = {}
var full: bool = false
var font: Font
var df: Font
var tiles: Array = []         # {name, op, after, dim}
var clock: float = 0.0
var step_time: float = .1
var hold: float = .35
var lit: int = -1             # the last tile lit
var landed: bool = false      # the total is down
var land_t: float = -1.0
var shown_value: float = 0.0
var pop: float = 0.0
var on_done: Callable
var finished: bool = false
var rate: float = 1.0

static func tiles_of(s: Dictionary) -> Array:
	# The receipt's lines from the record: the base, each chip's step in the strip's order, the scale's power,
	# the orbital support. "after" is the number once that line is in.
	var out: Array = [{"name": D.t("基础伤害"), "op": "", "after": float(s.base), "dim": false}]
	for st in s.get("steps", []):
		var id: String = str(st.id)
		var nm: String = str(D.MODULES[id].name) if D.MODULES.has(id) else id
		if bool(st.get("to_rate", false)):
			out.append({"name": nm, "op": D.t("→ 射速"), "after": float(st.after), "dim": true})
			continue
		var op: String = ("+" + D.num_text(float(st.v))) if str(st.op) == "+" else ("×" + mult_text(float(st.v)))
		out.append({"name": nm, "op": op, "after": float(st.after), "dim": false})
	var v: float = float(s.value)
	if float(s.get("power", 1.0)) > 1.0:
		v *= float(s.power)
		out.append({"name": D.t("尺度"), "op": "×" + mult_text(float(s.power)), "after": v, "dim": false})
	if float(s.get("support", 1.0)) != 1.0:
		v *= float(s.support)
		out.append({"name": D.t("轨道支援"), "op": "×" + mult_text(float(s.support)), "after": v, "dim": false})
	return out

static func mult_text(v: float) -> String:
	if v >= 10000.0:
		return D.num_text(v)
	if v >= 100.0:
		return "%d" % int(round(v))
	return ("%.2f" % v).rstrip("0").trim_suffix(".")

static func total_of(s: Dictionary) -> float:
	var t: Array = tiles_of(s)
	return float(t[t.size() - 1].after)

func setup(g, record: Dictionary, whole: bool, speed: float, motion: bool, done: Callable) -> void:
	game = g
	shot = record
	full = whole
	on_done = done
	rate = maxf(1.0, speed)
	font = g.get_theme_default_font() if g != null else ThemeDB.fallback_font
	df = g.display_font if g != null and g.get("display_font") != null else font
	size = Vector2(VW, VH)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tiles = tiles_of(shot)
	var total_t: float = FULL_TIME if full else SHORT_TIME
	hold = HOLD_FULL if full else HOLD_SHORT
	step_time = (total_t - hold) / float(tiles.size() + 1)
	shown_value = float(tiles[0].after)
	if not motion:
		jump_to_total()

func jump_to_total() -> void:
	lit = tiles.size() - 1
	shown_value = float(tiles[lit].after)
	if not landed:
		landed = true
		land_t = clock
		pop = 1.0
		play("quake_boom" if full else "upgrade", -10.0 if full else -14.0, 1.0)

func skip() -> void:
	# The first click lands the total; one more goes on.
	if not landed:
		jump_to_total()
		hold = minf(hold, .35)
	else:
		finish()

func finish() -> void:
	if finished:
		return
	finished = true
	if on_done.is_valid():
		on_done.call()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip()
		accept_event()

func _process(delta: float) -> void:
	clock += delta * rate
	pop = maxf(0.0, pop - delta * 3.0)
	if not landed:
		var want: int = mini(tiles.size() - 1, int(clock / step_time))
		while lit < want:
			lit += 1
			shown_value = float(tiles[lit].after)
			pop = .6
			play("code_key", -12.0, .85 + .07 * lit)
		if lit >= tiles.size() - 1 and clock >= step_time * tiles.size():
			jump_to_total()
	elif clock - land_t >= hold:
		finish()
	queue_redraw()

func play(key: String, db: float, pitch: float) -> void:
	if game != null and game.get("audio") != null:
		game.audio.sfx(key, db, pitch, true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, .58))
	var cy: float = 360.0
	var who: String = gun_name()
	draw_string(font, Vector2(0, cy - 150.0), (D.t("Boss 已击败 · ") if full else "") + D.t("本场最强一击 · ") + who, HORIZONTAL_ALIGNMENT_CENTER, VW, 18, Color(INK, .8))
	# the running number, pushed up by each line; gold when it lands
	var big: int = 84 if full else 64
	var s: float = 1.0 + .22 * pop
	var txt: String = D.num_text(shown_value)
	var col: Color = GOLD if landed else INK
	draw_set_transform(Vector2(VW * .5, cy), 0.0, Vector2(s, s))
	draw_string(df, Vector2(-VW * .5, big * .35), txt, HORIZONTAL_ALIGNMENT_CENTER, VW, big, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the lines, left to right: lit ones bright, the one just lit lifted
	var n: int = tiles.size()
	var w: float = minf(150.0, (VW - 160.0) / n - 10.0)
	var x0: float = VW * .5 - (n * (w + 10.0) - 10.0) * .5
	var ty: float = cy + 110.0
	for i in n:
		var t: Dictionary = tiles[i]
		var on: bool = i <= lit
		var lift: float = 8.0 * pop if i == lit and not landed else 0.0
		var x: float = x0 + i * (w + 10.0)
		var fill: Color = Color(1, 1, 1, .10 if on else .04)
		draw_rect(Rect2(x, ty - lift, w, 62.0), fill)
		var name_col: Color = Color(INK, .9) if on else Color(FAINT, .8)
		draw_string(font, Vector2(x, ty + 22.0 - lift), str(t.name), HORIZONTAL_ALIGNMENT_CENTER, w, 14, name_col)
		var op_col: Color = (Color(DIM, .9) if bool(t.dim) else GOLD) if on else Color(FAINT, .6)
		var op: String = str(t.op) if str(t.op) != "" else D.num_text(float(t.after))
		draw_string(font, Vector2(x, ty + 48.0 - lift), op, HORIZONTAL_ALIGNMENT_CENTER, w, 18, op_col)
	draw_string(font, Vector2(0, ty + 120.0), D.t("点击或按空格跳过"), HORIZONTAL_ALIGNMENT_CENTER, VW, 12, Color(FAINT, .9))

func gun_name() -> String:
	var g: int = int(shot.get("gun", 0))
	if g >= 100:
		return D.t("天体炮")
	return str(D.WEAPONS[g].name) if D.WEAPONS.has(g) else ""
