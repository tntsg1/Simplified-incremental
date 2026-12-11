extends Control
# Expedition (TODO 517 / 519): the stake table on the chart (押注). What is staked is seen as things on a table:
# the run's own 战备点 are chips — a stack of them stands by the counter at the top right, as tall as what is in
# hand — and staking takes them off that stack one by one (the counter counting down, a "−23" by it) and drops
# them in a string onto the pot at the bottom right, where they stack in three piles of black, white and gold; for
# 大注 the very chip-card it would lose comes up out of the strip at the bottom (its place there goes dark) and lies
# in the pot; for 全押 every chip, every card and the core itself, and then the whole table is gathered and shoved
# in: a held instant, a white-hot burst at the pot, the piles squashed and springing back, a ring, streaks of gold,
# the frame shaking. The four stakes are four piles to click (an empty place, a short stack, a chip-card on a chip,
# everything), each with its price under its name; the one under the pointer lifts, leans and catches the light,
# the chosen one stands in a gold ring on the table. The higher the stake the more the screen closes in (a dark
# edge breathing with a double heartbeat). Black, white and gold: lines, light, solid things; no frames, no panels.
# A key or a click finishes what is in flight; with reduced motion everything simply stands at its end. When the
# place is chosen the pot goes with the dive into the fight.
#
# The chips are drawn in 2D as solid discs seen at a tilt: a face with an inner ring and a star, inserts round the
# rim, the side band below with the inserts carried down it, a rim light and a sheen that runs over the face. Their
# sounds are real coin recordings (tools/sfx_chips.py).
#
# Timings ported from Motion Prompt (MIT):
# Motion Prompt #024 · MIT License (c) 2026 Shohei Ohtaki · https://showheyohtaki.github.io/motion-prompt/#024
#   (the 全押 push's landing: the frame shakes for 1.1 s, x 15·e^(−5t)·sin(2π·5t), y 11·e^(−5t)·cos(2π·6.5t),
#   rot 0.02·e^(−5t)·sin(2π·5t+0.6); lines and dust thrown out within 0.55 s; smaller stakes shake less)
# Motion Prompt #125 · MIT License (c) 2026 Shohei Ohtaki · https://showheyohtaki.github.io/motion-prompt/#125
#   (the heartbeat: a lub-dub each beat, 0.26·G(0.2 s, 0.065) + 0.15·G(0.44 s, 0.07))
# The pop of a pile landing follows design/小丑牌手感研究.md §2: scale = amp·sin(50.8 t)·(1−t/0.4)³ over 0.4 s;
# the held instant before the shove's burst is its hit-stop (§3).
const D = preload("res://scripts/run/run_data.gd")
const INK := Color("ededed")
const DIM := Color("9a9a9a")
const GOLD := Color("ffc94d")
const RED := Color("ff7f72")
const VW := 1600.0
const VH := 900.0
const BEAT := {"none": 0.0, "small": 1.5, "big": 1.05, "all": .82}
const VEIL := {"none": 0.0, "small": .42, "big": .6, "all": .72}
const EDGE_GLOW := {"none": 0.0, "small": .1, "big": .2, "all": .3}
const BTN_Y := 782.0           # the piles' table line (their bottom chips sit here)
const BTN_X := {"none": 1062.0, "small": 1192.0, "big": 1328.0, "all": 1474.0}
const BTN_R := 28.0            # a chip in the piles
const POT := Vector2(1290.0, 622.0)   # the bet's place on the table
const POT_RX := 132.0          # the pot's ring
const CORE_AT := Vector2(1406.0, 604.0)
const CHIP_R := 25.0           # a chip on the table
const CHIP_T := 6.0            # its side's height
const TILT := .42              # the face seen at a slant (height / width)
const MAX_CHIPS := 24          # all of the points make this many chips
const COLS := [0, 0, 1, 0, 1, 2]   # which pile the k-th chip goes on (black, white, gold: unequal piles)
const PILE := [Vector2(-50, 0), Vector2(12, 12), Vector2(68, -6)]
const COUNTER := Vector2(1484.0, 76.0)  # the stack by the counter (its bottom chip)
const COUNTER_R := 20.0
const COUNTER_ROWS := 10
const FLY := .42               # seconds a chip is in the air
const GAP := .055              # between chips leaving the counter (shorter when many)
const RITE := 1.8              # the 全押 rite: everything up, gathered, shoved (rite_t is its clock)
const PUSH_AT := 1.25          # when the shove lands
const GATHER := .25            # the gathering before it
const HOLD := .07              # the held instant at the shove
const LINES_Y := 446.0
# the chips' three colours: face, side (dark, light), inserts, ring and star
const TONES := [
	{"face": Color("141414"), "side0": Color("0b0b0b"), "side1": Color("2a2a2a"), "ins": Color("ededed"), "mark": Color("ffc94d")},
	{"face": Color("d9d6cf"), "side0": Color("7d7a74"), "side1": Color("bdbab3"), "ins": Color("161616"), "mark": Color("9c7a24")},
	{"face": Color("b8892a"), "side0": Color("4e3910"), "side1": Color("8a6a22"), "ins": Color("f3efe6"), "mark": Color("2a1f08")}]

var game = null
var run = null
var font: Font
var df: Font
var motion: bool = true
var clock: float = 0.0
var shown: String = "none"
var change_t: float = 9.0
var lines_t: float = 9.0       # since the last thing in the air landed (the lines come back up)
var rite_t: float = -1.0
var flying: Array = []         # {kind: chip/card/core, from, to, t0, dur, id, back, k}
var landed: Array = []         # chips on the table: {at, spin, pop}
var cards: Array = []          # cards on the table: {id, at, pop}
var core_on: bool = false
var core_pop: float = 9.0
var pot_shown: int = 0         # points landed on the table
var pot_target: int = 0
var denom: int = 1
var cash_seen: int = -1
var sparks: Array = []
var streaks: Array = []
var rings: Array = []          # {at, r0, r1, age, life, w, col, a}
var deltas: Array = []         # {text, age, col} by the counter
var imp_t: float = 9.0
var imp_level: int = 0
var flash_t: float = 9.0
var flash_a: float = 0.0
var hold: float = 0.0
var hover: String = ""
var hover_t: Dictionary = {}   # id -> 0..1 eased
var press_t: Dictionary = {}   # id -> seconds since chosen (the drop's pop)
var vignette: GradientTexture2D
var backing: GradientTexture2D
var burst: GradientTexture2D
var glare: Control             # drawn added onto what is under it (the shove's white heat)
var strip: Dictionary = {}     # chip id -> its button on the strip
var beat_heard: int = -1
var sound_gap: float = 0.0
var sheen_boost: float = 0.0
var leaving: float = -1.0      # the dive: the pot goes with it
var tremble: float = 9.0       # since the shove: the chart under the table trembles a few frames
var rest_at: Vector2 = Vector2.ZERO

func setup(g) -> void:
	game = g
	run = g.run
	font = g.get_theme_default_font()
	df = g.display_font if g.display_font != null else font
	motion = bool(g.ui_motion)
	size = Vector2(VW, VH)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vignette = radial([[0.0, Color(0, 0, 0, 0)], [.55, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 1)]], 1.08)
	backing = radial([[0.0, Color(0, 0, 0, .85)], [.6, Color(0, 0, 0, .6)], [1.0, Color(0, 0, 0, 0)]], 1.0)
	burst = radial([[0.0, Color(1, .97, .88, 1)], [.3, Color(1, .9, .65, .4)], [.65, Color(1, .85, .5, .1)], [1.0, Color(1, .85, .5, 0)]], 1.0)
	for id in D.STAKE_ORDER:
		hover_t[id] = 0.0
		press_t[id] = 9.0
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(float(BTN_X[id]) - 60.0, BTN_Y - 96.0)
		b.size = Vector2(120.0, 146.0)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var sid: String = id
		b.pressed.connect(func():
			if not skip():
				game.choose_stake(sid))
		b.mouse_entered.connect(func():
			hover = sid
			play("chip_lift", -14.0, 1.0 + .06 * D.STAKE_ORDER.find(sid)))
		b.mouse_exited.connect(func():
			if hover == sid:
				hover = "")
		b.name = "stake_" + id
		add_child(b)
	glare = Control.new()
	glare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glare.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glare.size = Vector2(VW, VH)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glare.material = m
	glare.draw.connect(draw_glare)
	add_child(glare)
	if get_parent() != null:
		rest_at = get_parent().position
	# a chart opened with a stake already set: its things are already on the table
	shown = str(run.stake_next)
	settle_table(shown)
	if shown == "all":
		rite_t = RITE

func radial(stops: Array, reach: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s): return float(s[0])))
	g.colors = PackedColorArray(stops.map(func(s): return s[1]))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5, .5)
	t.fill_to = Vector2(reach, .5)
	t.width = 512
	t.height = 512
	return t

# --- what a stake puts on the table ---

func pot_of(id: String) -> int:
	return int(run.pot_preview(id))

func table_cards(id: String) -> Array:
	match id:
		"big":
			return [run.stake_chip] if str(run.stake_chip) != "" else []
		"all":
			return run.modules.duplicate()
	return []

func denom_now() -> int:
	# Each chip is worth this many points: all of them make MAX_CHIPS chips, so a bigger stake is a taller pile.
	return maxi(1, int(ceil(float(run.money) / float(MAX_CHIPS))))

func chips_for(points: int) -> int:
	# How many chips the points make: all of them make MAX_CHIPS, half of them about a third (a bigger stake is
	# a much taller pile).
	if points <= 0:
		return 0
	var share: float = float(points) / float(maxi(1, int(run.money)))
	return clampi(int(ceil(float(MAX_CHIPS) * pow(share, 1.6))), 1, MAX_CHIPS)

func settle_table(id: String) -> void:
	# Everything already where it ends (a chart reopened, reduced motion, a skip).
	flying.clear()
	pot_target = pot_of(id)
	denom = maxi(1, int(ceil(float(pot_target) / float(maxi(1, chips_for(pot_target))))))
	pot_shown = pot_target
	landed.clear()
	for k in chips_for(pot_target):
		landed.append({"at": stack_spot(k), "spin": float(k) * .9, "pop": 9.0})
	cards.clear()
	var tc: Array = table_cards(id)
	for i in tc.size():
		cards.append({"id": str(tc[i]), "at": card_spot(i, tc.size()), "pop": 9.0})
	core_on = id == "all"
	core_pop = 9.0
	show_cash()

func pile_of(k: int) -> int:
	return int(COLS[k % COLS.size()])

func stack_spot(k: int) -> Vector2:
	# The k-th chip's place in the pot: three piles of unequal height, a little out of true, each chip on the one below.
	var col: int = pile_of(k)
	var row: int = 0
	for j in k:
		if pile_of(j) == col:
			row += 1
	var jitter: float = (float((k * 37) % 5) - 2.0) * .7
	return pile_base(col) + Vector2(jitter, -row * CHIP_T)

func pile_base(col: int) -> Vector2:
	return POT + Vector2(0, 6) + PILE[col]

func card_spot(i: int, n: int) -> Vector2:
	# One chip-card (大注) lies in the middle of the pot; many (全押) along its front, inside its ring.
	if n <= 1:
		return POT + Vector2(0, 2)
	var a: float = lerpf(PI * .86, PI * .14, float(i) / float(n - 1))
	return POT + Vector2(0, 8) + Vector2(cos(a) * POT_RX * .74, sin(a) * POT_RX * TILT * .74)

func counter_top() -> Vector2:
	# The top chip of the stack by the counter: where chips leave from and come home to.
	return COUNTER + Vector2(0, -4.4 * counter_rows())

func counter_rows() -> int:
	var m: int = int(run.money)
	if m <= 0:
		return 0
	return clampi(int(ceil(float(COUNTER_ROWS) * float(cash_left()) / float(m))), 0, COUNTER_ROWS)

func cash_left() -> int:
	# What is still in hand: the points landed on the table and those already in the air are not.
	var out: int = pot_shown
	for f in flying:
		if str(f.kind) == "chip" and not bool(f.back) and clock >= float(f.t0):
			out += denom
	return maxi(0, int(run.money) - mini(out, maxi(pot_target, pot_shown)))

func strip_buttons() -> Dictionary:
	# The chip-cards' buttons on the strip at the bottom, by chip id (found by their names).
	if not strip.is_empty():
		return strip
	var p: Control = get_parent()
	if p == null:
		return strip
	var names: Dictionary = {}
	for id in run.modules:
		names[str(D.MODULES.get(str(id), {}).get("name", ""))] = str(id)
	for c in p.get_children():
		if c is Button and names.has(str(c.text)):
			strip[names[str(c.text)]] = c
	return strip

func strip_at(id: String) -> Vector2:
	var b = strip_buttons().get(id)
	if b != null and is_instance_valid(b):
		return b.position + b.size * .5
	return Vector2(560, 860)

func core_home() -> Vector2:
	return Vector2(1330, 54)

func show_cash() -> void:
	# The counter shows what is left in hand.
	if game == null:
		return
	var left: int = cash_left()
	if left == cash_seen:
		return
	cash_seen = left
	game.cash_shown = left
	game.refresh_status()

func changed(_old: String) -> void:
	# The stake moved: what comes off the table flies home, what goes on flies up, one by one.
	change_t = 0.0
	shown = str(run.stake_next)
	press_t[shown] = 0.0
	sparks.clear()
	streaks.clear()
	rite_t = -1.0
	var target: int = pot_of(shown)
	var was: int = pot_target
	if target != was:
		deltas.append({"text": ("− ✦ %d" % (target - was)) if target > was else ("+ ✦ %d" % (was - target)), "age": 0.0, "col": GOLD})
	if not motion:
		settle_table(shown)
		if shown == "all":
			rite_t = RITE
		play("chip_drop", -6.0, 1.0)
		return
	flying.clear()
	var have: int = landed.size()
	var want: int = chips_for(target)
	if want != have:
		# (each chip of this move is worth its share of the points moved, so the counter moves by just that)
		denom = maxi(1, int(ceil(float(absi(target - pot_shown)) / float(absi(want - have)))))
	var t0: float = clock
	if want > have:
		var gap: float = minf(GAP, .6 / float(want - have))
		for k in range(have, want):
			flying.append({"kind": "chip", "from": counter_top(), "to": stack_spot(k), "t0": t0 + gap * (k - have), "dur": FLY, "back": false, "k": k})
		play("chip_stack", -10.0, 1.0)
	elif want < have:
		for k in range(have - 1, want - 1, -1):
			var c: Dictionary = landed[k]
			flying.append({"kind": "chip", "from": c.at, "to": counter_top(), "t0": t0 + .03 * (have - 1 - k), "dur": FLY * .8, "back": true, "k": k})
		landed.resize(want)
		play("chip_stack", -12.0, 1.15)
	pot_target = target
	# cards: those that stay stay; the rest go home to the strip, the new ones come up out of it
	var want_cards: Array = table_cards(shown)
	var keep: Array = []
	for c in cards:
		if str(c.id) in want_cards:
			keep.append(c)
		else:
			flying.append({"kind": "card", "id": str(c.id), "from": c.at, "to": strip_at(str(c.id)), "t0": t0, "dur": .38, "back": true, "k": 0})
	cards = keep
	var on_table: Array = cards.map(func(c): return str(c.id))
	var n: int = want_cards.size()
	for i in n:
		var id: String = str(want_cards[i])
		if id in on_table:
			for c in cards:
				if str(c.id) == id:
					c.at = card_spot(i, n)
			continue
		flying.append({"kind": "card", "id": id, "from": strip_at(id), "to": card_spot(i, n), "t0": t0 + .12 + .09 * i, "dur": .55, "back": false, "k": 0})
	# the core: up for 全押 only
	if shown == "all" and not core_on:
		flying.append({"kind": "core", "from": core_home(), "to": CORE_AT, "t0": t0 + .5, "dur": .45, "back": false, "k": 0})
		rite_t = 0.0
		play("lever_notch", -8.0, .8)
	elif shown != "all" and core_on:
		core_on = false
		flying.append({"kind": "core", "from": CORE_AT, "to": core_home(), "t0": t0, "dur": .35, "back": true, "k": 0})
	lines_t = 0.0
	show_cash()

func skip() -> bool:
	# A key or a click while things are in flight: everything where it ends. True when it took the input.
	if flying.is_empty() and (rite_t < 0.0 or rite_t >= RITE):
		return false
	settle_table(shown)
	if shown == "all":
		if rite_t < PUSH_AT:
			push()
			hold = 0.0
		rite_t = RITE
	return true

func play(key: String, db: float, pitch: float) -> void:
	if game != null and game.audio != null:
		game.audio.sfx(key, db, pitch, true)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if hold > 0.0:
		# the shove's held instant: everything stands, white-hot
		hold -= delta
		queue_redraw()
		glare.queue_redraw()
		return
	clock += delta
	change_t += delta
	imp_t += delta
	tremble += delta
	var host: Control = get_parent()
	if host != null:
		if tremble < .14 and motion:
			host.position = rest_at + Vector2(3.0 * sin(tremble * 95.0), 2.0 * cos(tremble * 120.0)) * (1.0 - tremble / .14)
		elif host.position != rest_at and tremble < 1.0:
			host.position = rest_at
	flash_t += delta
	sound_gap = maxf(0.0, sound_gap - delta)
	if str(run.stake_next) != shown:
		changed(shown)
	for id in hover_t:
		hover_t[id] = move_toward(float(hover_t[id]), 1.0 if hover == id else 0.0, delta * 7.0)
		press_t[id] = float(press_t[id]) + delta
	for c in landed:
		c.pop = float(c.pop) + delta
	for c in cards:
		c.pop = float(c.pop) + delta
	core_pop += delta
	# the things in the air land
	var arrived: bool = false
	for i in range(flying.size() - 1, -1, -1):
		var f: Dictionary = flying[i]
		if clock - float(f.t0) < float(f.dur):
			continue
		flying.remove_at(i)
		if bool(f.back):
			if str(f.kind) == "chip":
				pot_shown = maxi(pot_target, pot_shown - denom)
			continue
		arrived = true
		match str(f.kind):
			"chip":
				landed.append({"at": f.to, "spin": float(f.k) * .9, "pop": 0.0})
				pot_shown = mini(pot_target, pot_shown + denom)
				rings.append({"at": Vector2(f.to) + Vector2(0, 4), "r0": CHIP_R * .9, "r1": CHIP_R * 2.2, "age": 0.0, "life": .3, "w": 1.6, "col": GOLD, "a": .45})
				if sound_gap <= 0.0:
					play("chip_drop", -8.0, .92 + .03 * (landed.size() % 8))
					sound_gap = .045
			"card":
				cards.append({"id": str(f.id), "at": f.to, "pop": 0.0})
				play("chip_clink", -9.0, 1.1)
			"core":
				core_on = true
				core_pop = 0.0
				play("hammer_blow", -10.0, 1.2)
	if arrived and flying.is_empty():
		pot_shown = pot_target
		if shown == "small":
			impact(1)
		elif shown == "big":
			impact(2)
	if flying.is_empty() and pot_shown != pot_target:
		pot_shown = pot_target
	if flying.is_empty() and (shown != "all" or rite_t < 0.0 or rite_t >= PUSH_AT + .3):
		lines_t += delta
	else:
		lines_t = 0.0
	show_cash()
	if rite_t >= 0.0 and rite_t < RITE:
		var before: float = rite_t
		rite_t = minf(RITE, rite_t + delta)
		if before < PUSH_AT - GATHER and rite_t >= PUSH_AT - GATHER:
			play("chip_stack", -6.0, .8)
		if before < PUSH_AT and rite_t >= PUSH_AT:
			push()
	if shown == "all" and rite_t >= PUSH_AT and motion:
		var n: int = int(floor(clock / float(BEAT.all)))
		if n != beat_heard and rite_t < RITE:
			beat_heard = n
			play("prime_beat", -14.0, .7)
	for i in range(sparks.size() - 1, -1, -1):
		var s: Dictionary = sparks[i]
		s.age = float(s.age) + delta
		s.v = Vector2(s.v) * (1.0 - 1.6 * delta) + Vector2(0, 520.0) * delta
		s.p = Vector2(s.p) + Vector2(s.v) * delta
		if float(s.age) >= float(s.life):
			sparks.remove_at(i)
	for i in range(streaks.size() - 1, -1, -1):
		streaks[i].age = float(streaks[i].age) + delta
		if float(streaks[i].age) >= float(streaks[i].life):
			streaks.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		rings[i].age = float(rings[i].age) + delta
		if float(rings[i].age) >= float(rings[i].life):
			rings.remove_at(i)
	for i in range(deltas.size() - 1, -1, -1):
		deltas[i].age = float(deltas[i].age) + delta
		if float(deltas[i].age) >= 1.1:
			deltas.remove_at(i)
	# the strip's chip-cards that are on the table (or on their way) go dark there
	var up: Dictionary = {}
	for c in cards:
		up[str(c.id)] = true
	for f in flying:
		if str(f.kind) == "card" and not bool(f.back):
			up[str(f.id)] = true
	for id in strip_buttons():
		var b = strip[id]
		if is_instance_valid(b):
			b.modulate.a = .22 if up.has(id) else 1.0
	# the dive into the fight: the pot goes with it
	var ch = game.get("chart")
	if ch != null and is_instance_valid(ch) and float(ch.leaving) >= 0.0:
		leaving = float(ch.leaving)
	queue_redraw()
	glare.queue_redraw()

func impact(level: int) -> void:
	# A stake set down: 1 a small ring, 2 a ring, a tremor and a glint, 3 (全押) the full shove.
	imp_t = 0.0
	imp_level = level
	flash_t = 0.0
	flash_a = [0.0, 0.0, .3, 1.0][level]
	var reach: float = [0.0, 1.4, 1.8, 2.2][level]
	rings.append({"at": POT + Vector2(0, 8), "r0": POT_RX * .6, "r1": POT_RX * reach, "age": 0.0, "life": .3 + .15 * level, "w": 1.5 + 1.5 * level, "col": GOLD, "a": .5 + .15 * level})
	if level >= 2:
		rings.append({"at": POT + Vector2(0, 8), "r0": POT_RX * .4, "r1": POT_RX * (reach - .6), "age": -.06, "life": .5, "w": 1.4, "col": GOLD.lerp(Color.WHITE, .4), "a": .5})
		play("chip_clink", -6.0, .85)
	if level < 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 517 + level
		for k in [0, 7, 14][level]:
			var a: float = -PI + rng.randf() * PI
			sparks.append({"p": POT + Vector2(rng.randf_range(-50.0, 50.0), 0), "v": Vector2(cos(a), sin(a) * .7) * rng.randf_range(160.0, 380.0 + 120.0 * level), "life": rng.randf_range(.3, .6), "age": 0.0, "w": rng.randf_range(2.0, 3.0)})

func push() -> void:
	# 全押: everything on the table shoved in together — a held instant, a white-hot burst, the piles squashed,
	# streaks and sparks of gold thrown out, the table shaking, a heavy fall of coins.
	play("chip_push", -1.0, .95)
	play("quake_boom", -8.0, .7)
	impact(3)
	hold = HOLD if motion else 0.0
	# the ring that crosses the whole screen: a bright leading edge and two fainter ones trailing it
	rings.append({"at": POT + Vector2(0, 8), "r0": POT_RX, "r1": 2000.0, "age": -.02, "life": .95, "w": 4.5, "col": GOLD.lerp(Color.WHITE, .25), "a": 1.0, "all": true})
	rings.append({"at": POT + Vector2(0, 8), "r0": POT_RX, "r1": 1900.0, "age": -.07, "life": .95, "w": 2.5, "col": GOLD, "a": .55, "all": true})
	rings.append({"at": POT + Vector2(0, 8), "r0": POT_RX, "r1": 1800.0, "age": -.12, "life": .95, "w": 1.5, "col": GOLD, "a": .3, "all": true})
	slam_counter()
	for c in landed:
		c.pop = 0.0
	for c in cards:
		c.pop = 0.0
	core_pop = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 519
	for k in 5:
		var a: float = -PI + PI * (float(k) + .5) / 5.0 + rng.randf_range(-.2, .2)
		streaks.append({"ang": a, "len": rng.randf_range(40.0, 90.0), "age": 0.0, "life": rng.randf_range(.24, .36), "w": rng.randf_range(5.0, 7.0)})
	for k in 30:
		var a: float = -PI + rng.randf() * PI
		var from: Vector2 = POT + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-10.0, 6.0))
		sparks.append({"p": from, "v": Vector2(cos(a), sin(a) * .7) * rng.randf_range(300.0, 820.0), "life": rng.randf_range(.45, 1.0), "age": 0.0, "w": rng.randf_range(2.4, 4.0)})

# --- the heartbeat (Motion Prompt #125) and the shove's shake (Motion Prompt #024) ---

func slam_counter() -> void:
	# The counter, emptied, comes down hard: it swells and drops back with a thud, the chart trembles 2–3 px.
	tremble = 0.0
	var c = game.get("cash_text")
	if c == null or not is_instance_valid(c) or not motion:
		return
	c.pivot_offset = c.size * Vector2(1.0, .5)
	c.scale = Vector2.ONE * 1.6
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", Vector2(1.08, .86), .12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "scale", Vector2.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func beat(id: String) -> float:
	var period: float = float(BEAT.get(id, 0.0))
	if period <= 0.0 or not motion:
		return 0.0
	var t: float = fmod(clock, period) * (1.175 / period)
	return .26 * exp(-pow((t - .2) / .065, 2.0)) + .15 * exp(-pow((t - .44) / .07, 2.0))

func shake() -> Vector3:
	if imp_level <= 0 or not motion or imp_t >= 1.1:
		return Vector3.ZERO
	var amp: float = [0.0, .15, .4, 1.0][imp_level]
	var e: float = exp(-5.0 * imp_t) * amp
	var ph: float = TAU * 5.0 * imp_t
	return Vector3(15.0 * e * sin(ph), 11.0 * e * cos(ph * 1.3), .02 * e * sin(ph + .6))

func pop(t: float, amp: float = .4) -> float:
	# 小丑牌手感 §2: a 0.4 s spring.
	if t >= .4 or t < 0.0:
		return 0.0
	return amp * sin(50.8 * t) * pow(1.0 - t / .4, 3.0)

func rite_k() -> Vector2:
	# 全押's gather and shove: x how far drawn in (−) or thrown out (+), y how squashed the piles are.
	if shown != "all" or rite_t < PUSH_AT - GATHER or rite_t >= RITE or not motion:
		return Vector2.ZERO
	if rite_t < PUSH_AT:
		var s: float = smoothstep(PUSH_AT - GATHER, PUSH_AT, rite_t)
		return Vector2(-.16 * s, .08 * s)
	var tau: float = rite_t - PUSH_AT
	return Vector2(.12 * exp(-7.0 * tau) * cos(18.0 * tau), .16 * exp(-8.0 * tau) * cos(20.0 * tau))

func table_at(at: Vector2) -> Vector2:
	var k: Vector2 = rite_k()
	if k == Vector2.ZERO:
		return at
	var thrown: float = k.x / .12 if k.x > 0.0 else 0.0
	return POT + (at - POT) * (1.0 + k.x) + Vector2(0, (6.0 * -k.x / .16 if k.x < 0.0 else 0.0) - 18.0 * thrown)

func path_at(f: Dictionary, u: float) -> Vector2:
	# Chips swing out to the left of the scales' list on the way down; cards come low, along the bottom.
	var e: float = 1.0 - pow(1.0 - u, 3.0)
	var a: Vector2 = f.from
	var b: Vector2 = f.to
	var mid: Vector2
	match str(f.kind):
		"card":
			mid = Vector2(a.x * .35 + b.x * .65, minf(a.y, b.y) - 90.0)
		"core":
			mid = (a + b) * .5 + Vector2(-150.0, 0)
		_:
			mid = (a + b) * .5 + Vector2(-230.0, -30.0)
	return a.lerp(mid, e).lerp(mid.lerp(b, e), e)

# --- drawing ---

func _draw() -> void:
	var id: String = shown
	var sh: Vector3 = shake()
	var veil: float = float(VEIL.get(id, 0.0)) * (1.0 + .45 * beat(id))
	if veil > 0.0:
		draw_texture_rect(vignette, Rect2(Vector2(-300, -200), Vector2(VW + 600, VH + 400)), false, Color(1, 1, 1, clampf(veil, 0.0, 1.0)))
	var glow: float = float(EDGE_GLOW.get(id, 0.0)) * (1.0 + 1.2 * beat(id))
	if glow > 0.0:
		draw_texture_rect(vignette, Rect2(Vector2(-260, -170), Vector2(VW + 520, VH + 340)), false, Color(GOLD.r, GOLD.g * .85, GOLD.b * .4, glow))
	# the table: a soft dark laid over the chart's corner where the bets lie (a gradient, no edge)
	draw_texture_rect(backing, Rect2(Vector2(660, 340), Vector2(1080, 620)), false, Color(1, 1, 1, .95))
	if imp_level == 3 and imp_t < 1.2 and motion:
		draw_rect(Rect2(Vector2(-60, -60), Vector2(VW + 120, VH + 120)), Color(0, 0, 0, .32 * exp(-2.6 * imp_t)))
	draw_counter_stack()
	for d in deltas:
		var q: float = float(d.age) / 1.1
		var dy: float = 122.0 + 18.0 * q
		draw_string(df, Vector2(1340, dy + 2.0), str(d.text), HORIZONTAL_ALIGNMENT_RIGHT, 240, 28, Color(0, 0, 0, .6 * (1.0 - q * q)))
		draw_string(df, Vector2(1340, dy), str(d.text), HORIZONTAL_ALIGNMENT_RIGHT, 240, 28, Color(d.col, 1.0 - q * q))
	draw_set_transform(Vector2(sh.x, sh.y), sh.z, Vector2.ONE)
	var gone: float = clampf(leaving / .5, 0.0, 1.0) if leaving >= 0.0 else 0.0
	var pot_off: Vector2 = (Vector2(VW * .5, VH * .45) - POT) * gone * gone
	draw_pot_ring(id, 1.0 - gone)
	# the pot: the piles (each with its shadow on the table), the cards before them, the core
	var squash: float = rite_k().y
	for col in 3:
		var n: int = 0
		for k in landed.size():
			if pile_of(k) == col:
				n += 1
		if n > 0:
			fill_oval(table_at(pile_base(col)) + pot_off + Vector2(3, CHIP_T + 3), CHIP_R * 1.15, CHIP_R * TILT * 1.2, Color(0, 0, 0, .55 * (1.0 - gone)))
	for k in landed.size():
		var c: Dictionary = landed[k]
		var col: int = pile_of(k)
		var bottom: Vector2 = pile_base(col)
		var at: Vector2 = Vector2(c.at)
		at.y = bottom.y + (at.y - bottom.y) * (1.0 - squash)
		at = table_at(at) + pot_off
		at.y -= 7.0 * pop(float(c.pop), .6)
		draw_chip(at, CHIP_R * (1.0 + .5 * pop(float(c.pop), .3)), float(c.spin), 1.0 - gone, false, false, col)
	if flying.is_empty() and leaving < 0.0 and rite_k() == Vector2.ZERO and not landed.is_empty():
		draw_pile_worth(pot_off)
	for c in cards:
		var one: bool = cards.size() == 1
		draw_token(table_at(Vector2(c.at)) + pot_off, str(c.id), (2.4 if one else .85) * (1.0 + pop(float(c.pop), .5)), 1.0 - gone, false, one)
	if core_on:
		draw_core(table_at(CORE_AT) + pot_off, 1.0 + pop(core_pop, .6), 1.0 - gone, true)
	for r in rings:
		if float(r.age) < 0.0:
			continue
		var q: float = clampf(float(r.age) / float(r.life), 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - q, 3.0)
		var rr: float = lerpf(float(r.r0), float(r.r1), e)
		var pts: PackedVector2Array = oval(Vector2(r.at), rr, rr * (.62 if r.has("all") else TILT), 120 if r.has("all") else 72, true)
		var cols := PackedColorArray()
		for pt in pts:
			cols.append(Color(r.col, float(r.a) * (1.0 - q) * (1.0 if r.has("all") else clear_of_list(pt))))
		draw_polyline_colors(pts, cols, float(r.w) * (1.0 - q * .7), true)
	# what is in the air, each chip with a short trail behind it
	for f in flying:
		if clock < float(f.t0):
			continue
		var u: float = clampf((clock - float(f.t0)) / float(f.dur), 0.0, 1.0)
		var p: Vector2 = path_at(f, u)
		match str(f.kind):
			"chip":
				var trail := PackedVector2Array()
				var tcol := PackedColorArray()
				for j in 7:
					trail.append(path_at(f, maxf(0.0, u - .03 * (6 - j))))
					tcol.append(Color(GOLD, .4 * float(j) / 6.0))
				draw_polyline_colors(trail, tcol, 2.0, true)
				draw_chip(p, CHIP_R * (.85 + .25 * sin(u * PI)), u * 9.0 + float(f.k), 1.0, true, false, pile_of(int(f.k)))
			"card":
				draw_token(p, str(f.id), 1.0 + .2 * sin(u * PI), 1.0, true, false)
			"core":
				draw_core(p, 1.0 + .25 * sin(u * PI), 1.0, true)
	# the shove's streaks and sparks
	for s in streaks:
		var q: float = clampf(float(s.age) / float(s.life), 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - q, 3.0)
		var head: float = POT_RX * .7 + (float(s.len) + 110.0) * e
		var tail: float = maxf(POT_RX * .4, head - float(s.len) * (1.0 - q))
		var dir := Vector2(cos(float(s.ang)), sin(float(s.ang)) * .55)
		var off: float = clear_of_list(POT + dir * head)
		if off > 0.0:
			draw_line(POT + dir * tail, POT + dir * head, Color(GOLD.lerp(Color.WHITE, .3 * (1.0 - q)), (1.0 - q * q) * off), float(s.w) * (1.0 - .6 * q), true)
	for s in sparks:
		var al: float = (1.0 - float(s.age) / float(s.life)) * clear_of_list(Vector2(s.p))
		if al <= 0.0:
			continue
		draw_line(Vector2(s.p), Vector2(s.p) - Vector2(s.v) * .025, Color(GOLD, al * .8), float(s.w) * .6, true)
		draw_circle(Vector2(s.p), float(s.w) * .55, Color(GOLD.lerp(Color.WHITE, al * .6), al))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_buttons(id)
	draw_lines(id)

func clear_of_list(p: Vector2) -> float:
	# 1 away from the chart's list of scales (top right) and the 全押 pile, fading to 0 over them.
	return clampf((1452.0 - p.x) / 50.0, 0.0, 1.0)

func draw_pile_worth(off: Vector2) -> void:
	# What each pile is worth, printed on its top chip's face (the three add up to what is in the pot).
	var count := [0, 0, 0]
	var top := [-1, -1, -1]
	for k in landed.size():
		count[pile_of(k)] += 1
		top[pile_of(k)] = k
	var left: int = pot_shown
	var sh: Vector3 = shake()
	var base := Transform2D(sh.z, Vector2(sh.x, sh.y))
	for col in [2, 1, 0]:
		if top[col] < 0:
			continue
		var worth: int = left if col == 0 else roundi(float(pot_shown) * float(count[col]) / float(landed.size()))
		left -= worth
		var c: Dictionary = landed[top[col]]
		if float(c.pop) < .4:
			continue
		var at: Vector2 = Vector2(c.at) + off
		fill_oval(at, CHIP_R * .66, CHIP_R * TILT * .66, Color(TONES[col].face))
		draw_set_transform_matrix(base * Transform2D(0.0, Vector2(1.0, .72), 0.0, at))
		draw_string(df, Vector2(-40, 9), str(worth), HORIZONTAL_ALIGNMENT_CENTER, 80, 26, Color(TONES[col].mark))
		draw_set_transform_matrix(base)
	draw_set_transform_matrix(base)

func draw_glare() -> void:
	# The shove's white heat, added onto what is under it: held for an instant, then gone in a few frames.
	if flash_a <= 0.0 or not motion or flash_t >= .16:
		return
	var k: float = 1.0 if hold > 0.0 else 1.0 - flash_t / .16
	k *= flash_a
	# a sharp white point at the pot and thin rays out of it (no soft cloud over the piles)
	glare.draw_texture_rect(burst, Rect2(POT - Vector2(70, 30), Vector2(140, 60)), false, Color(1, 1, 1, .9 * k))
	for i in 14:
		var a: float = -PI + PI * (float(i) + .5) / 14.0 + (.08 if i % 2 else -.05)
		var len: float = (90.0 if i % 3 == 0 else 55.0) * (1.0 + 1.5 * (1.0 - k))
		var dir := Vector2(cos(a), sin(a) * .5)
		glare.draw_line(POT + dir * 26.0, POT + dir * (26.0 + len), Color(1, .95, .8, .8 * k), 1.4 if i % 3 else 2.2, true)

func fill_oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a: float = TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func line_oval(c: Vector2, rx: float, ry: float, col: Color, w: float, dashed: bool = false) -> void:
	var n: int = 64
	var pts := PackedVector2Array()
	for i in n + 1:
		var a: float = TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	if not dashed:
		draw_polyline(pts, col, w, true)
		return
	for i in range(0, n, 2):
		draw_line(pts[i], pts[i + 1], col, w, true)

func draw_pot_ring(id: String, alpha: float) -> void:
	# The pot's place on the table: a gold ellipse (dashed while empty, whole and breathing once bet on).
	var on: bool = id != "none"
	var b: float = beat(id)
	var ry: float = POT_RX * TILT
	if not on:
		return
	var lit: float = 1.0 if id == "all" and rite_t >= PUSH_AT else .6
	line_oval(POT + Vector2(0, 8), POT_RX, ry, Color(GOLD, (.5 + .8 * b) * lit * alpha), 1.4)
	if id == "all" and rite_t >= PUSH_AT:
		line_oval(POT + Vector2(0, 8), POT_RX * (1.1 + .1 * b), ry * (1.1 + .1 * b), Color(GOLD, (.25 + 1.2 * b) * alpha), 1.2)

func draw_counter_stack() -> void:
	# The 战备点 in hand as a stack of chips by the counter: as tall as what is left, shorter as chips leave.
	if int(run.money) <= 0:
		return
	var n: int = counter_rows()
	if n > 0:
		fill_oval(COUNTER + Vector2(2, 7), COUNTER_R * 1.15, COUNTER_R * TILT * 1.1, Color(0, 0, 0, .5))
	if n == 0:
		return
	for k in n:
		draw_chip(COUNTER + Vector2(0, -4.4 * k), COUNTER_R, float(k) * 1.3, 1.0, false, false, pile_of(k))

func draw_chip(at: Vector2, r: float, spin: float, alpha: float = 1.0, air: bool = false, ghost: bool = false, tone: int = 0) -> void:
	if ghost:
		line_oval(at, r * .9, r * TILT * .9, Color(GOLD, alpha * .6), 1.2)
		return
	paint_chip(self, at, r, spin, alpha, tone, clock, sheen_boost, air)

static func oval(c: Vector2, rx: float, ry: float, n: int = 40, closed: bool = false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in (n + 1 if closed else n):
		var a: float = TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

static func paint_chip(ci: CanvasItem, at: Vector2, r: float, spin: float, alpha: float, tone: int, t: float, sheen: float = 0.0, air: bool = false) -> void:
	# One chip, solid: the side band (the rim inserts carried down it), the face (an inner ring, a star), inserts
	# round the rim, the rim light, a sheen running over the face. Three colours: black, white, gold. (Static: the
	# fight's corner by the counter draws the same chips.)
	if alpha <= 0.01:
		return
	var ry: float = r * TILT
	var tn: Dictionary = TONES[clampi(tone, 0, 2)]
	var th: float = CHIP_T * r / CHIP_R
	var n: int = 24
	if air:
		ci.draw_colored_polygon(oval(at + Vector2(0, ry * 3.2), r * .7, ry * .5, 24), Color(0, 0, 0, .25 * alpha))
	# side band (the front half of the rim, carried down by the thickness)
	var side := PackedVector2Array()
	var side_c := PackedColorArray()
	for i in n + 1:
		var a: float = PI * i / n
		side.append(at + Vector2(cos(a) * r, sin(a) * ry))
		side_c.append(Color(Color(tn.side0).lerp(Color(tn.side1), .5 + .5 * cos(a - 2.2)), alpha))
	for i in range(n, -1, -1):
		var a: float = PI * i / n
		side.append(at + Vector2(cos(a) * r, sin(a) * ry + th))
		side_c.append(Color(Color(tn.side0), alpha))
	ci.draw_polygon(side, side_c)
	# the inserts down the side
	for k in 6:
		var a0: float = fposmod(spin + TAU * k / 6.0, TAU)
		if a0 > .15 and a0 < PI - .35:
			var a1: float = a0 + .3
			var q := PackedVector2Array([at + Vector2(cos(a0) * r, sin(a0) * ry), at + Vector2(cos(a1) * r, sin(a1) * ry), at + Vector2(cos(a1) * r, sin(a1) * ry + th), at + Vector2(cos(a0) * r, sin(a0) * ry + th)])
			ci.draw_colored_polygon(q, Color(Color(tn.ins), (.6 + .3 * sheen) * alpha))
	# the face
	ci.draw_colored_polygon(oval(at, r, ry), Color(Color(tn.face), alpha))
	# rim inserts on the face (short arcs round the edge)
	for k in 6:
		var a0: float = spin + TAU * k / 6.0
		var pts := PackedVector2Array()
		for j in 5:
			var a: float = a0 + .3 * j / 4.0
			pts.append(at + Vector2(cos(a) * r * .9, sin(a) * ry * .9))
		ci.draw_polyline(pts, Color(Color(tn.ins), (.75 + .25 * sheen) * alpha), maxf(1.0, r * .16), true)
	# the inner ring and star
	ci.draw_polyline(oval(at, r * .62, ry * .62, 40, true), Color(Color(tn.mark), .9 * alpha), maxf(1.0, r * .06), true)
	var st := PackedVector2Array()
	for i in 8:
		var a: float = TAU * i / 8.0 + spin * .25
		var rr: float = r * (.34 if i % 2 == 0 else .12)
		st.append(at + Vector2(cos(a) * rr, sin(a) * rr * TILT))
	ci.draw_colored_polygon(st, Color(Color(tn.mark), .95 * alpha))
	# rim light on the far edge, the sheen sweeping over
	var lit := PackedVector2Array()
	for i in 13:
		var a: float = PI + .35 + (PI - .7) * i / 12.0
		lit.append(at + Vector2(cos(a) * r, sin(a) * ry))
	ci.draw_polyline(lit, Color(1, 1, 1, (.45 + .4 * sheen) * alpha), 1.2, true)
	var sweep: float = fposmod(t * (.6 + 1.4 * sheen) + at.x * .004, 2.2) - .6
	if sweep > -.4 and sweep < 1.4:
		var sx: float = at.x - r + 2.0 * r * sweep
		ci.draw_line(Vector2(sx - r * .3, at.y - ry * .8), Vector2(sx + r * .1, at.y + ry * .8), Color(1, 1, 1, (.12 + .25 * sheen) * alpha), r * .22, true)

func draw_token(at: Vector2, id: String, scale: float, alpha: float, air: bool = false, named: bool = true) -> void:
	# A chip-card on the table: lying flat like a thin chip, a gold die on its face, its name under it (no box).
	if alpha <= 0.01:
		return
	var r: float = 15.0 * scale
	fill_oval(at + Vector2(2, 4 + (r * 2.0 if air else 0.0)), r * 1.1, r * TILT * 1.2, Color(0, 0, 0, .55 * alpha))
	fill_oval(at + Vector2(0, 2.5 * minf(scale, 1.4)), r, r * TILT, Color(Color("4e3910"), alpha))
	fill_oval(at, r, r * TILT, Color(Color("141414"), alpha))
	line_oval(at, r, r * TILT, Color(GOLD, .9 * alpha), 1.2)
	draw_die(at, r * .55, Color(GOLD, alpha))
	if named:
		var nm: String = str(D.MODULES.get(id, {}).get("name", id))
		draw_string(font, Vector2(at.x - 60, at.y + r * TILT + 22.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(GOLD.lerp(INK, .3), .95 * alpha))

func draw_die(at: Vector2, s: float, col: Color) -> void:
	# A chip's die seen on a face at the table's slant: a square with two pins on each side.
	var sq := PackedVector2Array([at + Vector2(-s, -s * TILT), at + Vector2(s, -s * TILT), at + Vector2(s, s * TILT), at + Vector2(-s, s * TILT), at + Vector2(-s, -s * TILT)])
	draw_polyline(sq, col, maxf(1.2, s * .18), true)
	for j in 2:
		var o: float = (-.4 if j == 0 else .4) * s
		draw_line(at + Vector2(o, -s * TILT), at + Vector2(o, -s * TILT * 1.6), col, 1.2, true)
		draw_line(at + Vector2(o, s * TILT), at + Vector2(o, s * TILT * 1.6), col, 1.2, true)
		draw_line(at + Vector2(-s, o * TILT), at + Vector2(-s * 1.4, o * TILT), col, 1.2, true)
		draw_line(at + Vector2(s, o * TILT), at + Vector2(s * 1.4, o * TILT), col, 1.2, true)
	fill_oval(at, s * .32, s * .32 * TILT, col)

func draw_core(at: Vector2, scale: float, alpha: float, named: bool = false) -> void:
	# The core, pulled onto the table for 全押: a gold-lined hexagon with a small beating heart.
	if alpha <= 0.01:
		return
	var r: float = 17.0 * scale
	var hex := PackedVector2Array()
	for i in 6:
		var a: float = TAU * i / 6.0 + PI / 6.0
		hex.append(at + Vector2(cos(a), sin(a) * .78) * r)
	draw_colored_polygon(hex, Color(Color("121212"), alpha))
	hex.append(hex[0])
	draw_polyline(hex, Color(GOLD, .9 * alpha), 1.4, true)
	draw_circle(at, r * (.22 + .25 * beat("all")), Color(GOLD, .85 * alpha))
	if named:
		draw_string(font, Vector2(at.x - 40, at.y + r + 15), D.t("核心"), HORIZONTAL_ALIGNMENT_CENTER, 80, 13, Color(INK, .85 * alpha))

func draw_buttons(id: String) -> void:
	# The four piles: an empty place, a short stack, a chip-card on a chip, everything; under each its name and its
	# price. The one under the pointer lifts, leans and catches the light; the chosen one stands in a gold ring on
	# the table and drops with a spring when chosen.
	for sid in D.STAKE_ORDER:
		var x: float = float(BTN_X[sid])
		var h: float = float(hover_t[sid])
		var on: bool = sid == id
		var spent: bool = sid == "all" and not run.allin_open() and not on
		var p: float = pop(float(press_t[sid]), .55)
		var lift: float = 11.0 * h + 9.0 * p
		var base := Vector2(x, BTN_Y - 14.0 - lift)
		var lean: float = 1.6 * h
		var a: float = .35 if spent else (1.0 if on or h > .01 else .8)
		# its shadow on the table (wider and softer as it lifts), and the gold ring under the chosen one
		fill_oval(Vector2(x + 2, BTN_Y + 2.0), BTN_R * 1.2 + 6.0 * h, BTN_R * TILT * 1.2 + 2.0 * h, Color(0, 0, 0, (.5 - .2 * h) * a))
		if h > .01 and not on:
			var br: float = .5 + .5 * sin(clock * 6.0)
			line_oval(Vector2(x, BTN_Y - 4.0), 40.0 + 2.0 * br, 11.5 + .6 * br, Color(INK, (.6 + .25 * br) * h), 1.4)
		if on:
			var b: float = beat(sid)
			line_oval(Vector2(x, BTN_Y - 4.0), 42.0 + 5.0 * b, 12.0 + 1.5 * b, Color(GOLD, 1.0), 2.6)
			line_oval(Vector2(x, BTN_Y - 4.0), 49.0 + 8.0 * b, 15.0 + 2.5 * b, Color(GOLD, .25 + .8 * b), 1.0)
		sheen_boost = h
		match sid:
			"none":
				# an empty place for a chip, sunk into the table: a dark well, its far wall lit, a faint rim
				var wc := Vector2(x, BTN_Y - 12.0 - lift * .4)
				fill_oval(wc, BTN_R + 2.0, (BTN_R + 2.0) * TILT, Color(0, 0, 0, .9 * a))
				var wall := PackedVector2Array()
				for i in 17:
					var ang: float = PI + PI * i / 16.0
					wall.append(wc + Vector2(cos(ang) * BTN_R, sin(ang) * BTN_R * TILT + 3.0))
				draw_polyline(wall, Color(Color("3a3a3a"), a), 3.0, true)
				line_oval(wc, BTN_R + 2.0, (BTN_R + 2.0) * TILT, Color(GOLD if on else INK, (.75 if on else .4) * a + .3 * h), 1.2)
				line_oval(wc + Vector2(0, 3), BTN_R * .55, BTN_R * TILT * .55, Color(INK, .12 * a), 1.0)
			"small":
				for k in 3:
					draw_chip(base + Vector2(lean * k, -k * CHIP_T * 1.1), BTN_R, float(k) * 1.1 + h * 2.0, a, false, false, 0 if k < 2 else 1)
			"big":
				for k in 3:
					draw_chip(base + Vector2(lean * k, -k * CHIP_T * 1.1), BTN_R, float(k) * 1.4 + h * 2.0, a, false, false, 2)
				var topc: Vector2 = base + Vector2(lean * 2.0, -2.0 * CHIP_T * 1.1)
				fill_oval(topc, BTN_R * .6, BTN_R * TILT * .6, Color(Color(TONES[2].face), a))
				draw_die(topc, BTN_R * .36, Color(Color(TONES[2].mark), a))
			"all":
				# two piles, each one colour in layers (black under white; gold), the core at their foot
				for k in 4:
					draw_chip(base + Vector2(-17 + lean * k, 2 - k * CHIP_T * 1.05), BTN_R * .82, float(k) * 1.3 + h * 2.0, a, false, false, 0 if k < 2 else 1)
				for k in 5:
					draw_chip(base + Vector2(17 + lean * k, -k * CHIP_T * 1.05), BTN_R * .82, float(k) * .8 + h * 2.0, a, false, false, 2)
				draw_core(base + Vector2(-36, 12), .5, a)
		sheen_boost = 0.0
		if spent:
			draw_line(Vector2(x - 40, BTN_Y - 52), Vector2(x + 40, BTN_Y - 4), Color(INK, .45), 1.4, true)
		var nm2: String = str(D.STAKES[sid].name)
		# (TODO 525: a longer name or price in another language comes down in size, not off its pile)
		var nfs: int = 18
		while nfs > 12 and font.get_string_size(nm2, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 120.0:
			nfs -= 1
		var pt: String = price(sid)
		var pfs: int = 18
		while pfs > 12 and font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, pfs).x > 132.0:
			pfs -= 1
		draw_string(font, Vector2(x - 60, BTN_Y + 34.0), nm2, HORIZONTAL_ALIGNMENT_CENTER, 120, nfs, Color(GOLD, 1.0) if on else Color(INK, .6 + .2 * a + .2 * h))
		draw_string(font, Vector2(x - 66, BTN_Y + 58.0), pt, HORIZONTAL_ALIGNMENT_CENTER, 132, pfs, Color(GOLD, .95) if on or h > .01 else Color(INK, .7 * a + .1))
	draw_string(font, Vector2(700, BTN_Y + 58.0), D.t("F / Shift+F 切换押注档位 · 点击筹码选择"), HORIZONTAL_ALIGNMENT_RIGHT, float(BTN_X.none) - 62.0 - 700.0, 12, Color(INK, .45))

func price(id: String) -> String:
	# What a stake costs, under its pile.
	match id:
		"small":
			return "✦ %d" % pot_of("small")
		"big":
			if str(run.stake_chip) != "":
				return D.t("芯片「%s」") % str(D.MODULES[str(run.stake_chip)].name)
			if not run.modules.is_empty():
				return D.t("一块芯片")
			return "✦ %d" % pot_of("big")
		"all":
			return D.t("✦ %d + 全部") % pot_of("all")
	return "✦ 0"

func put_up(id: String) -> String:
	# What a stake has put on the table, in words, by the pot.
	match id:
		"small":
			return D.t("押注：战备点 ✦ %d") % pot_shown
		"big":
			if str(run.stake_chip) != "":
				return D.t("押注：芯片「%s」") % str(D.MODULES[str(run.stake_chip)].name)
			return D.t("押注：一半战备点（无芯片时）")
		"all":
			return D.t("押注：全部")
	return ""

func draw_lines(id: String) -> void:
	# What the stake costs, pays and loses, above the pot (no frame; the table's dark is under it). While things are
	# in the air the lines are out of the way; they come up again once everything has landed.
	var lines: Array = stake_lines(id)
	var a: float = clampf(lines_t / .25, 0.0, 1.0)
	var lx: float = 820.0
	var rt: float = 1430.0   # (left of the chart's list of scales)
	# (TODO 525: longer scale names in another language push the list left; the lines keep clear of it)
	var widest: float = 0.0
	for nm in D.SCALE_NAMES:
		widest = maxf(widest, font.get_string_size(str(nm), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	rt = minf(rt, 1600.0 - 78.0 - widest - 14.0)
	draw_string(font, Vector2(lx, LINES_Y), str(lines[0]), HORIZONTAL_ALIGNMENT_RIGHT, rt - lx, 15, Color(INK, .8 * a))
	draw_string(font, Vector2(lx, LINES_Y + 28.0), str(lines[1]), HORIZONTAL_ALIGNMENT_RIGHT, rt - lx, 19, Color(GOLD, a))
	draw_string(df, Vector2(lx, LINES_Y + 58.0), str(lines[2]), HORIZONTAL_ALIGNMENT_RIGHT, rt - lx, 18, Color(RED if id != "none" else INK, (1.0 if id != "none" else .6) * a))
	# what is on the table, in words, to the left of the pot: what it is, then (全押) each thing a line
	var up: String = put_up(id)
	if up != "":
		var lw: float = POT.x - POT_RX - 18.0 - 600.0
		draw_string(df, Vector2(600, POT.y + 2.0), up, HORIZONTAL_ALIGNMENT_RIGHT, lw, 20, Color(GOLD, .95 * a))
		var y: float = POT.y + 26.0
		for line in pot_list(id):
			draw_string(font, Vector2(600, y), str(line), HORIZONTAL_ALIGNMENT_RIGHT, lw, 15, Color(GOLD.lerp(INK, .35), .85 * a))
			y += 20.0

func pot_list(id: String) -> Array:
	# 全押: what went on the table, one thing a line (the points, each chip-card by name, the core).
	if id != "all":
		return []
	var out: Array = [D.t("战备点 ✦ %d") % pot_shown]
	for c in cards:
		out.append(str(D.MODULES.get(str(c.id), {}).get("name", "")))
	out.append(D.t("核心"))
	return out

func stake_lines(id: String) -> Array:
	var keys: String = D.t("F / Shift+F 切换押注档位 · 点击筹码选择")
	match id:
		"small":
			return [D.t("敌人生命值 ×1.5 · 数量 +20%"), D.t("胜利：返还押注的战备点，本场获得的战备点 ×1.5"), D.t("失败：失去押注的战备点，消耗一次回溯"), keys]
		"big":
			return [D.t("敌人生命值 ×2.25 · 数量 +40%"), (D.t("胜利：稀有包 + 本场战备点 ×2") if prize_here() else D.t("胜利：本场获得的战备点 ×2，不发放稀有包")), D.t("失败：失去押注的芯片，消耗一次回溯"), keys]
		"all":
			return [D.t("敌人生命值 ×3.4 · 数量 +60% · 每个尺度限一次"), (D.t("胜利：最高稀有度芯片三选一，本场获得的战备点 ×2.5") if prize_here() else D.t("本场全押仅提供战备点奖励，获得的战备点 ×2.5")), D.t("失败：远征结束，无法回溯"), keys]
	return [D.t("正常开战"), D.t("胜利：正常结算"), D.t("失败：消耗一次回溯"), keys + ("" if run.allin_open() else D.t(" · 当前尺度已使用全押"))]

func prize_here() -> bool:
	return run.stake_prize_open()

# --- the marks on the chart's open places (run_map.gd draws them on its own canvas) ---

func stake_marks(ci: CanvasItem, points: Array) -> void:
	var id: String = shown
	if id == "none":
		return
	var appear: float = clampf(change_t / .32, 0.0, 1.0)
	var spring: float = 1.0 + (1.0 - appear) * .35 * cos(appear * 7.0)
	var b: float = beat(id)
	for p in points:
		var at: Vector2 = p
		var r: float = 19.0 * spring * (1.0 + .35 * b)
		ci.draw_arc(at, r, 0, TAU, 64, Color(GOLD, .85 * appear), 1.4 if id == "small" else 1.8, true)
		if id != "small":
			ci.draw_arc(at, r * 1.35, 0, TAU, 64, Color(GOLD, .45 * appear), 1.0, true)
		if id == "all":
			ci.draw_circle(at, r * (.22 + .5 * b), Color(GOLD, (.35 + 1.2 * b) * appear))
