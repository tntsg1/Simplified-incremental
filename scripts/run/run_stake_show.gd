extends Control
# Expedition (TODO 518): what a stake does when its fight is over, played on the fight's own screen before what
# comes next, in the chip table's style (TODO 519: the 战备点 are chips; black, white and gold; no frames).
#   win   — the pot comes down onto the table, the stake's multiplier slams onto it and the pile grows by what it
#           pays, then every chip flies home to the counter at the top right one by one (the counter rolling up);
#           大注's chip-card flies back to its place on the strip, 全押's cards and core go home too; a won pack
#           rises out of the pile (it is opened at the supply stop, as ever). Then the chain receipt and the
#           cash-out (whose 押注 line this has already paid).
#   loss  — 小注 / 大注 lost (a rewind spent): the pot comes down, the house's rake sweeps it off the table and the
#           chips shatter into gold; 大注's card cracks and breaks, and its place on the strip goes dark. Then the
#           rewind back to the supply stop as ever.
#   allin — 全押 lost: everything on the table — chips, cards, the core — is swept off; the core cracks with two
#           heartbeats and bursts, and the screen goes dark into the run's end page.
# It runs at the fight's speed (1x–3x), a click or a key finishes it, and with reduced motion it simply shows how it
# ends for a moment. Sounds are the run's real recordings (chips, coins, glass, the core).
#
# Timings ported from Motion Prompt (MIT):
# Motion Prompt #024 · MIT License (c) 2026 Shohei Ohtaki · https://showheyohtaki.github.io/motion-prompt/#024
#   (the slams: the frame shakes x 15·e^(−5t)·sin(2π·5t), y 11·e^(−5t)·cos(2π·6.5t), scaled per moment)
# Motion Prompt #125 · MIT License (c) 2026 Shohei Ohtaki · https://showheyohtaki.github.io/motion-prompt/#125
#   (the core's last heartbeats: 0.26·G(0.2 s, 0.065) + 0.15·G(0.44 s, 0.07))
# The pop of a chip landing follows design/小丑牌手感研究.md §2: amp·sin(50.8 t)·(1−t/0.4)³ over 0.4 s.
const D = preload("res://scripts/run/run_data.gd")
const ART = preload("res://scripts/run/run_stakes.gd")
const Backdrop = preload("res://scripts/zone_backdrop.gd")
const INK := Color("ededed")
const GOLD := Color("ffc94d")
const RED := Color("ff7f72")
const VW := 1600.0
const VH := 900.0
const PILE := Vector2(800.0, 560.0)
const CHIP_R := 25.0
const CHIP_T := 6.0
const TILT := .42
const COLS := [0, 0, 1, 0, 1, 2]
const PILES := [Vector2(-58, 0), Vector2(4, 12), Vector2(62, -6)]
const BONUS_AT := Vector2(150, 4)
const DROP_IN := .1
const T_STAMP := .75      # win: the multiplier slams onto the pile
const T_BACK := 1.3       # win: the chips start for home
const T_RAKE := .8        # loss: the house's rake
const RAKE_DUR := .45
const T_CRACK := 1.45     # allin: the core cracks
const T_BURST := 2.15     # allin: the core bursts
const T_DARK := 2.5       # allin: the screen goes dark (slowly, 1.4 s)
const FIELD_CORE := Vector2(800, 730)   # the core on the field (where 全押's core goes home)
const BACKING_R := 520.0

var game = null
var run = null
var font: Font
var df: Font
var mode: String = "win"
var info: Dictionary = {}
var done: Callable
var motion: bool = true
var t: float = 0.0
var end_t: float = 2.0
var finished: bool = false
var chips: Array = []      # {home, tone, k, t_in, bonus, landed, back_at, home_hit, swept, gone}
var tokens: Array = []     # {id, home, t_in, big, swept, gone}
var core_on: bool = false
var unit: int = 1
var counter_from: int = 0
var counter_now: int = 0
var counter_to: int = 0
var shards: Array = []     # {p, v, rot, spin, w, life, age, col}
var rings: Array = []      # {at, r0, r1, age, life, w, col}
var shake_t: float = 9.0
var shake_amp: float = 0.0
var flash_t: float = 9.0
var heard: Dictionary = {}
var crunch_t: float = -9.0
var backing: GradientTexture2D
var faded: Dictionary = {}  # strip cards dimmed by the show: id -> card
var faded_at: Dictionary = {}   # id -> when its card went dark
var off: Vector2 = Vector2.ZERO
var strip_at: float = -1.0
var final_t: float = -1.0        # win: when the counter reached its last number       # loss: when the lost chip's place goes dark (its pieces arrive)   # loss: everything a little lower (the rewind's own words stand above)

func setup(g, what: String, data: Dictionary, on_done: Callable) -> void:
	game = g
	run = g.run
	mode = what
	info = data
	done = on_done
	font = g.get_theme_default_font()
	df = g.display_font if g.display_font != null else font
	motion = bool(g.ui_motion)
	size = Vector2(VW, VH)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, .55, 1.0])
	gr.colors = PackedColorArray([Color(0, 0, 0, .78), Color(0, 0, 0, .5), Color(0, 0, 0, 0)])
	backing = GradientTexture2D.new()
	backing.gradient = gr
	backing.fill = GradientTexture2D.FILL_RADIAL
	backing.fill_from = Vector2(.5, .5)
	backing.fill_to = Vector2(1.0, .5)
	backing.width = 512
	backing.height = 512
	var pot: int = int(info.get("pot", 0))
	var bonus: int = int(info.get("bonus", 0)) if mode == "win" else 0
	unit = maxi(1, int(ceil(float(maxi(pot, bonus)) / 12.0)))
	var n_pot: int = 0 if pot <= 0 else clampi(int(ceil(float(pot) / float(unit))), 1, 14)
	for k in n_pot:
		chips.append({"home": pile_spot(k), "tone": int(COLS[k % 6]), "k": k, "t_in": DROP_IN + .03 * k, "bonus": false})
	if mode == "win" and bonus > 0:
		var n_b: int = clampi(int(ceil(float(bonus) / float(unit))), 1, 12)
		for j in n_b:
			chips.append({"home": PILE + BONUS_AT + Vector2(0, -j * CHIP_T), "tone": 2, "k": 20 + j, "t_in": T_STAMP + .06 + .028 * j, "bonus": true})
	var cards_on: Array = info.get("cards", [])
	var n: int = cards_on.size()
	for i in n:
		var home: Vector2 = PILE + Vector2(0, 52) if n == 1 else PILE + Vector2((float(i) - float(n - 1) * .5) * 62.0, 62.0)
		tokens.append({"id": str(cards_on[i]), "home": home, "t_in": DROP_IN + .15 + .06 * i, "big": n == 1})
	core_on = mode == "allin" or (mode == "win" and str(info.get("stake", "")) == "all")
	counter_from = int(info.get("cash0", run.money))
	counter_now = counter_from
	counter_to = counter_from + (pot + bonus if mode == "win" else 0)
	off = Vector2(0, 40) if mode == "loss" else Vector2.ZERO
	match mode:
		"win":
			end_t = T_BACK + .035 * chips.size() + .42 + 1.4   # (the counter held a moment at its new number)
			if str(info.get("drop", "")) != "":
				end_t = maxf(end_t, T_BACK + 3.15)
		"loss":
			end_t = T_RAKE + RAKE_DUR + 1.0
		"allin":
			end_t = T_DARK + 3.9
	if not motion:
		end_t = 1.3
	set_counter(counter_now)
	play("chip_stack", -8.0, 1.0)
	# (the fight's last numbers are gone at once: the show's words are the only ones)
	Backdrop.hush = 0.0
	if mode == "loss" and str(info.get("chip", "")) != "":
		var st = game.get("chips")
		if st != null and is_instance_valid(st):
			st.hold_modules = run.modules.size() + 1
	var fx = game.get("fx")
	if fx != null and is_instance_valid(fx) and fx.get("numbers") != null:
		fx.numbers.clear()
	var fld = game.get("field")
	if fld != null and is_instance_valid(fld) and fld.get("numbers") != null:
		fld.numbers.clear()

func _exit_tree() -> void:
	Backdrop.hush = 1.0

func pile_spot(k: int) -> Vector2:
	var col: int = int(COLS[k % 6])
	var row: int = 0
	for j in k:
		if int(COLS[j % 6]) == col:
			row += 1
	return PILE + PILES[col] + Vector2((float((k * 37) % 5) - 2.0) * .7, -row * CHIP_T)

func counter_at() -> Vector2:
	var c = game.get("cash_text")
	if c != null and is_instance_valid(c):
		return c.global_position - global_position + c.size * Vector2(.3, .55)
	return Vector2(1530, 40)

func card_rect(id: String) -> Rect2:
	# Where a chip-card is on the fight's strip (its card there), in this show's space.
	var st = game.get("chips")
	if st != null and is_instance_valid(st) and st.cards.has(id) and is_instance_valid(st.cards[id]):
		var c: Control = st.cards[id]
		return Rect2(c.global_position - global_position, c.size)
	return Rect2(Vector2(560, 840), Vector2(134, 48))

func set_counter(v: int) -> void:
	game.cash_shown = v
	game.refresh_status()

func play(key: String, db: float, pitch: float) -> void:
	if game != null and game.audio != null:
		game.audio.sfx(key, db, pitch, true)

func once(key: String, at: float) -> bool:
	# True the first frame the clock passes `at` (each beat of the show sounds once).
	if heard.has(key) or t < at:
		return false
	heard[key] = true
	return true

func finish() -> void:
	if finished:
		return
	finished = true
	if mode == "win":
		set_counter(counter_to)
	for id in faded:
		if is_instance_valid(faded[id]):
			faded[id].modulate.a = 1.0
	Backdrop.hush = 1.0
	var st = game.get("chips")
	if st != null and is_instance_valid(st):
		st.hold_modules = -1
	if done.is_valid():
		done.call()
	queue_free()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		skip()
		get_viewport().set_input_as_handled()

func skip() -> void:
	# Straight to how it ends: the counter where it ends, the losses broken, then on.
	if t < end_t - .35:
		t = end_t - .35
		shards.clear()
		if mode == "win":
			counter_now = counter_to
			set_counter(counter_to)

func _process(delta: float) -> void:
	if finished:
		return
	var rate: float = float(game.speed) if game.get("speed") != null else 1.0
	var dt: float = delta * rate
	t += dt
	shake_t += dt
	flash_t += dt
	match mode:
		"win":
			step_win()
		"loss", "allin":
			step_loss()
	for i in range(shards.size() - 1, -1, -1):
		var s: Dictionary = shards[i]
		s.age = float(s.age) + dt
		if s.has("to"):
			var q: float = clampf(float(s.age) / float(s.life), 0.0, 1.0)
			var e: float = q * q
			s.p = Vector2(s.from).lerp(Vector2(s.to), e) + Vector2(0, -60.0 * sin(q * PI))
		else:
			s.v = Vector2(s.v) * (1.0 - 1.2 * dt) + Vector2(0, float(s.get("g", 900.0))) * dt
			s.p = Vector2(s.p) + Vector2(s.v) * dt
		s.rot = float(s.rot) + float(s.spin) * dt
		if float(s.age) >= float(s.life):
			shards.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		rings[i].age = float(rings[i].age) + dt
		if float(rings[i].age) >= float(rings[i].life):
			rings.remove_at(i)
	queue_redraw()
	if t >= end_t:
		finish()

# --- win ---

func step_win() -> void:
	for c in chips:
		if not c.has("landed") and t >= float(c.t_in) + .28:
			c.landed = t
			if not bool(c.bonus) and int(c.k) % 3 == 0:
				play("chip_drop", -10.0, .95 + .02 * int(c.k))
	if once("stamp", T_STAMP + .16):
		play("coin_jackpot", -6.0, 1.0)
		play("chip_clink", -6.0, .8)
		kick(.7)
		rings.append({"at": PILE + Vector2(0, 8), "r0": 60.0, "r1": 380.0, "age": 0.0, "life": .55, "w": 4.0, "col": GOLD})
		rings.append({"at": PILE + Vector2(0, 8), "r0": 40.0, "r1": 240.0, "age": -.05, "life": .45, "w": 2.0, "col": INK})
		for c in chips:
			if c.has("landed") and not bool(c.bonus):
				c.landed = t   # (the piles jump under the blow)
	if once("bonus", T_STAMP + .06) and int(info.get("bonus", 0)) > 0:
		play("chip_stack", -6.0, 1.2)
	# home, one by one, from the last on: the counter rolls up as each lands
	var nc: int = chips.size()
	for j in nc:
		var c: Dictionary = chips[nc - 1 - j]
		c.back_at = T_BACK + .035 * j
		if not c.has("home_hit") and t >= float(c.back_at) + .42:
			c.home_hit = true
			counter_now = mini(counter_to, counter_now + unit)
			set_counter(counter_now)
			if j % 2 == 0:
				play("chip_drop", -9.0, 1.0 + .015 * j)
			var cc = game.get("cash_text")
			if cc != null and is_instance_valid(cc) and motion:
				cc.pivot_offset = cc.size * Vector2(1.0, .5)
				cc.scale = Vector2.ONE * minf(1.55, cc.scale.x + .09)
				var tw: Tween = cc.create_tween()
				tw.tween_property(cc, "scale", Vector2.ONE, .35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				rings.append({"at": counter_at() + Vector2(20, 0), "r0": 10.0, "r1": 46.0, "age": 0.0, "life": .3, "w": 2.0, "col": GOLD, "flat": true})
	if t >= T_BACK + .035 * nc + .45 and counter_now != counter_to:
		counter_now = counter_to
		set_counter(counter_to)
	for i in tokens.size():
		if once("tok%d" % i, T_BACK + .65 + .08 * i):
			play("chip_clink", -8.0, 1.15)
	if once("pack", T_BACK + .45) and str(info.get("drop", "")) != "":
		play("coin_jackpot", -4.0, 1.25)

func kick(amp: float) -> void:
	if motion:
		shake_t = 0.0
		shake_amp = amp
		flash_t = 0.0

# --- loss ---

func rake_x() -> float:
	var u: float = clampf((t - T_RAKE) / RAKE_DUR, 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	return lerpf(PILE.x + 300.0, PILE.x - 250.0, u)

func step_loss() -> void:
	for c in chips:
		if not c.has("landed") and t >= float(c.t_in) + .28:
			c.landed = t
			if int(c.k) % 3 == 0:
				play("chip_drop", -10.0, .95 + .02 * int(c.k))
	if once("rake", T_RAKE):
		play("chip_push", -3.0, 1.1)
	if t >= T_RAKE:
		var rx: float = rake_x()
		for c in chips:
			if not c.has("swept") and rx <= Vector2(c.home).x + 8.0:
				c.swept = t
		for tk in tokens:
			if not tk.has("swept") and rx <= Vector2(tk.home).x + 8.0:
				tk.swept = t
	# a swept chip slides with the rake for a moment, then breaks into gold
	for c in chips:
		if c.has("swept") and not c.has("gone") and t >= float(c.swept) + .06:
			var at: Vector2 = chip_pos(c)
			c.gone = true
			shatter(at, int(c.tone), 9, 1.0, Vector2(-560, -240))
			if t - crunch_t > .08:
				crunch_t = t
				play("drop_shatter", -12.0, 1.1 + randf() * .2)
	for tk in tokens:
		if tk.has("swept") and not tk.has("gone") and t >= float(tk.swept) + (.04 if bool(tk.big) else .1):
			var at: Vector2 = token_pos(tk)
			tk.gone = true
			shatter(at, 3, 30 if bool(tk.big) else 8, 1.3 if bool(tk.big) else 1.0)
			play("duel_crack", -5.0 if bool(tk.big) else -12.0, 1.0)
			if bool(tk.big):
				kick(.5)
				# a few of its pieces fly down to its place on the strip, which then goes dark
				var to: Vector2 = card_rect(str(tk.id)).get_center() - off
				for k in 6:
					var d: Vector2 = (to - at)
					shards.append({"p": at, "from": at + Vector2(randf_range(-8, 8), randf_range(-4, 4)), "to": to + Vector2(randf_range(-30, 30), randf_range(-8, 8)), "v": Vector2.ZERO, "rot": randf() * TAU, "spin": randf_range(-10, 10), "w": randf_range(6.0, 9.0), "life": .36, "age": 0.0, "col": GOLD if k % 2 else Color.WHITE})
				strip_at = t + .35
	# the lost chip's place on the strip goes dark
	if mode == "loss" and str(info.get("chip", "")) != "" and strip_at > 0.0 and once("strip", strip_at):
		go_dark(str(info.chip))
	if mode == "allin":
		if once("beat1", T_CRACK):
			play("prime_beat", -4.0, .8)
			rings.append({"at": core_pos(), "r0": 50.0, "r1": 190.0, "age": 0.0, "life": .45, "w": 3.0, "col": Color(1, .55, .3)})
		if once("beat2", T_CRACK + .38):
			play("prime_beat", -3.0, .75)
			rings.append({"at": core_pos(), "r0": 50.0, "r1": 230.0, "age": 0.0, "life": .45, "w": 3.5, "col": Color(1, .55, .3)})
		var ids: Array = info.get("cards", [])
		for i in ids.size():
			if once("strip%d" % i, T_RAKE + .45 + .12 * i):
				go_dark(str(ids[i]))
				play("duel_crack", -14.0, 1.1 + .05 * i)
		if once("crack", T_CRACK + .1):
			play("duel_crack", -4.0, .8)
		if once("burst", T_BURST):
			play("ending_shatter", -2.0, .9)
			play("quake_boom", -6.0, .7)
			kick(1.0)
			shatter(core_pos(), 3, 120, 2.4)
			for k in 30:
				var a: float = randf() * TAU
				shards.append({"p": core_pos(), "v": Vector2(cos(a), sin(a) * .7) * randf_range(300, 900), "rot": randf() * TAU, "spin": randf_range(-14, 14), "w": randf_range(5.0, 10.0), "life": randf_range(.5, 1.1), "age": 0.0, "col": Color.WHITE})
			rings.append({"at": core_pos(), "r0": 40.0, "r1": 700.0, "age": 0.0, "life": .8, "w": 2.6, "col": GOLD})
			rings.append({"at": core_pos(), "r0": 60.0, "r1": 1000.0, "age": -.12, "life": .9, "w": 1.6, "col": Color(1, .6, .35)})
			rings.append({"at": core_pos(), "r0": 20.0, "r1": 420.0, "age": -.06, "life": .6, "w": 2.5, "col": INK})

func go_dark(id: String) -> void:
	# A chip lost from the strip: its card flashes red, cracks and goes dark.
	var st = game.get("chips")
	if st != null and is_instance_valid(st) and st.cards.has(id) and is_instance_valid(st.cards[id]):
		var card: Control = st.cards[id]
		faded[id] = card
		faded_at[id] = t
		if motion:
			var tw: Tween = card.create_tween()
			tw.tween_property(card, "modulate", Color(2.2, 1.9, 1.3, 1.0), .05)
			tw.tween_property(card, "modulate", Color(1, .45, .4, 1.0), .1)
			tw.tween_property(card, "modulate", Color(1, 1, 1, .12), .55)
			var x0: float = card.position.x
			var sh: Tween = card.create_tween()
			for k in 4:
				sh.tween_property(card, "position:x", x0 + (6.0 if k % 2 == 0 else -6.0) * (1.0 - k * .22), .035)
			sh.tween_property(card, "position:x", x0, .035)
		var stp = game.get("chips")
		if stp != null and is_instance_valid(stp):
			stp.hold_modules = -1   # (now it is counted off)
		else:
			card.modulate.a = .12

func shatter(at: Vector2, tone: int, n: int, power: float = 1.0, bias: Vector2 = Vector2.ZERO) -> void:
	if not motion:
		return
	var face: Color = Color("141414")
	var ins: Color = GOLD
	if tone < 3:
		face = Color(ART.TONES[tone].face)
		ins = Color(ART.TONES[tone].ins)
	for i in n:
		var a: float = -PI + randf() * PI * 1.2
		var col: Color = [face, ins, GOLD][i % 3]
		shards.append({"p": at + Vector2(randf_range(-10, 10), randf_range(-4, 4)), "v": Vector2(cos(a) * randf_range(120, 380), sin(a) * randf_range(160, 420) - 120.0) * power, "rot": randf() * TAU, "spin": randf_range(-14, 14), "w": randf_range(6.0, 12.0) * (1.0 + .25 * (power - 1.0)), "life": randf_range(.5, 1.0) * (1.6 if bias != Vector2.ZERO else 1.0), "age": 0.0, "col": col, "g": 300.0 if bias != Vector2.ZERO else 900.0})
		if bias != Vector2.ZERO:
			shards[-1].v = Vector2(shards[-1].v) * .4 + bias * randf_range(.7, 1.3)

# --- where things are ---

func pop(age: float, amp: float) -> float:
	if age < 0.0 or age >= .4:
		return 0.0
	return amp * sin(50.8 * age) * pow(1.0 - age / .4, 3.0)

func chip_pos(c: Dictionary) -> Vector2:
	var home: Vector2 = c.home
	if t < float(c.t_in):
		return Vector2(-999, -999)
	var u: float = clampf((t - float(c.t_in)) / .28, 0.0, 1.0)
	var p: Vector2
	if bool(c.bonus):
		p = home + Vector2(0, 26.0 * (1.0 - u))   # (springs up out of the table)
	else:
		p = home - Vector2(0, 170.0 * (1.0 - u * u))
	if c.has("landed"):
		p.y -= 8.0 * pop(t - float(c.landed), .7)
	if c.has("back_at") and t >= float(c.back_at):
		var v: float = clampf((t - float(c.back_at)) / .42, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - v, 3.0)
		var to: Vector2 = counter_at()
		var mid: Vector2 = Vector2(to.x + 60.0, home.y - 120.0)   # (up the right side, into the counter from below)
		p = home.lerp(mid, e).lerp(mid.lerp(to, e), e)
	if c.has("swept"):
		p.x = minf(p.x, rake_x() - 6.0) - 20.0 * clampf((t - float(c.swept)) / .06, 0.0, 1.0)
	return p

func token_pos(tk: Dictionary) -> Vector2:
	var home: Vector2 = tk.home
	if t < float(tk.t_in):
		return Vector2(-999, -999)
	var u: float = clampf((t - float(tk.t_in)) / .3, 0.0, 1.0)
	var p: Vector2 = home - Vector2(0, 150.0 * (1.0 - u * u))
	p.y -= 6.0 * pop(t - float(tk.t_in) - .3, .6)
	if mode == "win" and t >= T_BACK + .15:
		var i: int = tokens.find(tk)
		var v: float = clampf((t - T_BACK - .15 - .08 * i) / .5, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - v, 3.0)
		var cr: Rect2 = card_rect(str(tk.id))
		var to: Vector2 = cr.position + cr.size * Vector2(.84, .72)
		var mid: Vector2 = (home + to) * .5 + Vector2(0, -180)
		p = home.lerp(mid, e).lerp(mid.lerp(to, e), e)
	if tk.has("swept") and not bool(tk.big):
		p.x = minf(p.x, rake_x() - 6.0)
	return p

func token_home_hit(tk: Dictionary) -> bool:
	if mode != "win":
		return false
	var i: int = tokens.find(tk)
	var at: float = T_BACK + .15 + .08 * i + .5
	if t >= at and not tk.has("landed_home"):
		tk.landed_home = true
		var st = game.get("chips")
		if st != null and is_instance_valid(st) and st.cards.has(str(tk.id)) and is_instance_valid(st.cards[str(tk.id)]) and motion:
			var card: Control = st.cards[str(tk.id)]
			card.pivot_offset = card.size * .5
			var tw: Tween = card.create_tween()
			tw.tween_property(card, "scale", Vector2(1.12, 1.12), .07)
			tw.tween_property(card, "scale", Vector2.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return t >= at

func core_pos() -> Vector2:
	var home: Vector2 = PILE + (Vector2(-215, -4) if mode == "win" else Vector2(0, -128))
	var u: float = clampf((t - DROP_IN - .35) / .32, 0.0, 1.0)
	var p: Vector2 = home - Vector2(0, 150.0 * (1.0 - u * u))
	if mode == "allin":
		# (pulled up out of the field's own core)
		var v: float = clampf((t - .05) / .5, 0.0, 1.0)
		var e0: float = 1.0 - pow(1.0 - v, 3.0)
		p = (FIELD_CORE - off).lerp(home, e0)
	if mode == "win" and t >= T_BACK + .3:
		var v: float = clampf((t - T_BACK - .3) / .5, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - v, 3.0)
		var mid: Vector2 = (home + FIELD_CORE) * .5 + Vector2(0, -120)
		p = home.lerp(mid, e).lerp(mid.lerp(FIELD_CORE, e), e)
	return p

func shake() -> Vector2:
	if shake_t >= 1.0 or not motion:
		return Vector2.ZERO
	var e: float = exp(-5.0 * shake_t) * shake_amp
	var ph: float = TAU * 5.0 * shake_t
	return Vector2(15.0 * e * sin(ph), 11.0 * e * cos(ph * 1.3))

func beat() -> float:
	var x: float = fmod(t, .82) * (1.175 / .82)
	return .26 * exp(-pow((x - .2) / .065, 2.0)) + .15 * exp(-pow((x - .44) / .07, 2.0))

# --- drawing ---

func _draw() -> void:
	if not motion:
		draw_still()
		return
	var appear: float = clampf(t / .25, 0.0, 1.0)
	var leave: float = clampf((end_t - t) / .3, 0.0, 1.0)
	var veil: float = appear if mode == "allin" else appear * leave
	draw_texture_rect(backing, Rect2(PILE + off - Vector2(BACKING_R * 1.4, BACKING_R * .9), Vector2(BACKING_R * 2.8, BACKING_R * 1.8)), false, Color(1, 1, 1, veil))
	if mode == "allin" and t >= .05:
		# the field's core has been pulled up onto the table: its place is empty (there is only one core)
		var hex := PackedVector2Array()
		for i in 6:
			var a: float = TAU * i / 6.0 + PI / 6.0
			hex.append(FIELD_CORE + Vector2(cos(a), sin(a)) * 27.0)
		draw_colored_polygon(hex, Color("0a0a0a"))
		hex.append(hex[0])
		for i in 6:
			draw_line(hex[i], hex[i].lerp(hex[i + 1], .45), Color(GOLD, .5), 1.2, true)
	draw_set_transform(shake() + off, 0.0, Vector2.ONE)
	var ring_a: float = .45 * veil
	if mode == "win" and str(info.get("stake", "")) == "all":
		ring_a *= 1.0 - clampf((t - T_STAMP + .3) / .25, 0.0, 1.0)
	elif mode == "win" and str(info.get("drop", "")) != "":
		ring_a *= 1.0 - clampf((t - T_BACK - .45) / .4, 0.0, 1.0)
	elif mode == "win":
		ring_a *= 1.0 - clampf((t - T_BACK - .035 * chips.size()) / .4, 0.0, 1.0)   # (empty once the chips are home)
	line_oval(PILE + Vector2(0, 14), 300.0, 96.0, Color(GOLD, ring_a), 1.4)
	# the pile's shadows, the chips, the cards, the core
	if t >= DROP_IN:
		for col in 3:
			fill_oval(PILE + PILES[col] + Vector2(3, CHIP_T + 3), CHIP_R * 1.15, CHIP_R * TILT * 1.2, Color(0, 0, 0, .5 * veil * pile_left(col)))
	for c in chips:
		if c.has("gone") or c.has("home_hit"):
			continue
		var p: Vector2 = chip_pos(c)
		if p.x < -500:
			continue
		ART.paint_chip(self, p, CHIP_R, float(c.k) * .9, 1.0, int(c.tone), t)
	for tk in tokens:
		if tk.has("gone") or token_home_hit(tk):
			continue
		var p: Vector2 = token_pos(tk)
		if p.x < -500:
			continue
		var crack: float = clampf((t - float(tk.get("swept", 99.0))) / .3, 0.0, 1.0) if bool(tk.big) else 0.0
		draw_token(p, str(tk.id), 2.4 if bool(tk.big) else 1.0, crack)
	if core_on and (t >= DROP_IN + .35 or mode == "allin") and not (mode == "allin" and t >= T_BURST) and not (mode == "win" and t >= T_BACK + .8):
		draw_core(core_pos(), 2.2 if mode == "allin" else 1.0)
	if mode == "win":
		draw_stamp()
		draw_pack()
		for tk in tokens:
			if token_home_hit(tk):
				var r: Rect2 = card_rect(str(tk.id))
				var q: float = clampf((t - T_BACK - .65 - .08 * tokens.find(tk)) / .5, 0.0, 1.0)
				if q < 1.0:
					line_oval(r.get_center(), r.size.x * .42, r.size.y * .42, Color(GOLD, 1.0 - q), 1.8)
	if mode != "win" and t >= T_RAKE and t <= T_RAKE + RAKE_DUR + .15:
		draw_rake()
	for s in shards:
		var a: float = 1.0 - float(s.age) / float(s.life)
		var w: float = float(s.w)
		var pts := PackedVector2Array()
		for k in 3:
			var ang: float = float(s.rot) + TAU * k / 3.0
			pts.append(Vector2(s.p) + Vector2(cos(ang), sin(ang) * .7) * w * (1.5 if k == 0 else 1.0))
		draw_colored_polygon(pts, Color(Color(s.col), a))
	for r in rings:
		if float(r.age) < 0.0:
			continue
		var q: float = clampf(float(r.age) / float(r.life), 0.0, 1.0)
		var rr: float = lerpf(float(r.r0), float(r.r1), 1.0 - pow(1.0 - q, 3.0))
		line_oval(Vector2(r.at), rr, rr * (1.0 if r.has("flat") else .5), Color(r.col, (1.0 - q) * .8), float(r.w) * (1.0 - .6 * q))
	draw_titles(veil)   # (over the rings and the gold: nothing crosses the words)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if mode == "win":
		draw_counter_line()
	elif mode == "loss" and int(info.get("pot", 0)) > 0 and t >= T_RAKE:
		var la: float = clampf((t - T_RAKE) / .2, 0.0, 1.0) * clampf((end_t - t) / .3, 0.0, 1.0)
		var line: String = "%d → %d  −%d" % [counter_from + int(info.pot), counter_from, int(info.pot)]
		draw_string(df, Vector2(1280, 162), line, HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color(0, 0, 0, .6 * la))
		draw_string(df, Vector2(1279, 160), line, HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color(Color("ff9d92"), la))
	# the lost chips' places on the strip: cracked, going dark
	for id in faded_at:
		var r: Rect2 = card_rect(str(id))
		var q: float = clampf((t - float(faded_at[id])) / .3, 0.0, 1.0)
		var p0: Vector2 = r.position + r.size * Vector2(.38, 0)
		var pts := PackedVector2Array([p0, r.position + r.size * Vector2(.52, .34), r.position + r.size * Vector2(.41, .62), r.position + r.size * Vector2(.57, 1.0)])
		var n: int = 1 + int(3.0 * q)
		draw_polyline(pts.slice(0, n + 1), Color(GOLD, .95), 3.2, true)
		draw_line(r.position + Vector2(0, r.size.y), r.position + r.size, Color(RED, .85 * q), 3.0, true)
	# the flash of a slam (a few frames, warm white, kept to the pile)
	if mode == "allin" and t >= T_BURST and t < T_BURST + .25:
		var wf: float = 1.0 if t < T_BURST + .05 else 1.0 - (t - T_BURST - .05) / .2
		draw_rect(Rect2(Vector2(-40, -40), Vector2(VW + 80, VH + 80)), Color(1, 1, 1, .92 * wf))
	if flash_t < .12:
		var k: float = (1.0 - flash_t / .12) * shake_amp
		draw_circle((core_pos() if mode == "allin" else PILE + off + Vector2(0, -20)), 50.0 * (1.0 + flash_t * 3.0), Color(1, .97, .88, .55 * k))
		draw_circle((core_pos() if mode == "allin" else PILE + off + Vector2(0, -20)), 18.0, Color(1, 1, 1, .9 * k))
	if mode == "allin":
		var dark: float = clampf((t - T_DARK) / 1.4, 0.0, 1.0)
		if dark > 0.0:
			draw_rect(Rect2(Vector2(-40, -40), Vector2(VW + 80, VH + 80)), Color(0, 0, 0, dark))
		var w: float = clampf((t - T_DARK - .9) / .6, 0.0, 1.0)
		if w > 0.0:
			var swell: float = 1.0 + .1 * clampf((t - T_DARK - .9) / 1.5, 0.0, 1.0)
			var out_a: float = clampf((end_t - t) / .35, 0.0, 1.0)
			draw_set_transform(Vector2(VW * .5, 430) * (1.0 - swell), 0.0, Vector2.ONE * swell)
			draw_string(df, Vector2(0, 466), D.t("远征结束"), HORIZONTAL_ALIGNMENT_CENTER, VW, 104, Color(INK, w * out_a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_string(font, Vector2(0, 540), D.t("全押失败 · 失去战备点、芯片和核心"), HORIZONTAL_ALIGNMENT_CENTER, VW, 26, Color(Color("ff9d92"), w * clampf((end_t - t) / .35, 0.0, 1.0)))

func title_fade() -> float:
	# 全押 lost: the words step back just before the core bursts (nothing crosses them).
	if mode != "allin":
		return 1.0
	return clampf((T_BURST - .05 - t) / .25, 0.0, 1.0)

func pile_left(col: int) -> float:
	for c in chips:
		if not bool(c.bonus) and int(c.tone) == col and not c.has("gone") and not c.has("home_hit") and t >= float(c.t_in) and not (c.has("back_at") and t >= float(c.back_at)):
			return 1.0
	return 0.0

func draw_titles(a: float) -> void:
	var sid: String = str(info.get("stake", ""))
	var nm: String = str(D.STAKES[sid].name) if D.STAKES.has(sid) else ""
	var mult: String = ("%.1f" % float(D.STAKES[sid].cash)).trim_suffix(".0") if D.STAKES.has(sid) else ""
	var title: String = ""
	var sub: String = ""
	var col: Color = GOLD
	match mode:
		"win":
			title = D.t("押注胜利 · ") + nm
			var own: int = int(info.get("own", 0))
			var paid: String = D.t("本场收益 %d → %d（×%s）") % [own, own + int(info.get("bonus", 0)), mult]
			if int(info.get("pot", 0)) > 0:
				sub = D.t("返还战备点 ✦ %d · %s") % [int(info.pot), paid]
			else:
				sub = D.t("返还芯片「%s」 · %s") % [chip_name(str(info.get("chip", ""))), paid]
		"loss":
			title = D.t("押注失败 · ") + nm
			col = INK
			if str(info.get("chip", "")) != "":
				sub = D.t("失去芯片「%s」") % chip_name(str(info.chip))
			else:
				sub = D.t("失去押注的战备点 ✦ %d") % int(info.get("pot", 0))
		"allin":
			title = D.t("全押失败")
			col = INK
			sub = D.t("失去战备点 ✦ %d、全部芯片和核心") % int(info.get("pot", 0))
	var pt: float = pop(t - .05, .5)
	draw_string(df, Vector2(0, 300.0 - 6.0 * pt), title, HORIZONTAL_ALIGNMENT_CENTER, VW, 44, Color(col, a))
	if sub != "":
		var sa: float = clampf((t - (.35 if mode == "win" else T_RAKE)) / .2, 0.0, 1.0) * a
		if not motion:
			sa = 1.0
		if mode == "loss":
			draw_string(font, Vector2(0, 390), D.t("已回溯至补给站 · 剩余 %d 次回溯") % int(run.rewinds), HORIZONTAL_ALIGNMENT_CENTER, VW, 18, Color(INK, .7 * sa))
		draw_string(font, Vector2(1, 352), sub, HORIZONTAL_ALIGNMENT_CENTER, VW, 26, Color(0, 0, 0, .6 * sa))
		draw_string(font, Vector2(0, 350), sub, HORIZONTAL_ALIGNMENT_CENTER, VW, 26, Color(GOLD.lerp(INK, .25) if mode == "win" else Color("ff9d92"), sa))

func chip_name(id: String) -> String:
	return str(D.MODULES.get(id, {}).get("name", id))

func draw_stamp() -> void:
	# The stake's multiplier slams onto the pile.
	if t < T_STAMP:
		return
	var sid: String = str(info.get("stake", ""))
	if not D.STAKES.has(sid):
		return
	var u: float = clampf((t - T_STAMP) / .16, 0.0, 1.0)
	var s: float = lerpf(2.8, 1.0, u * u) * (1.0 + pop(t - T_STAMP - .16, .25))
	var a: float = clampf(u * 2.0, 0.0, 1.0) * clampf((T_BACK + .5 - t) / .3, 0.0, 1.0)
	if a <= 0.0:
		return
	var txt: String = "×" + ("%.1f" % float(D.STAKES[sid].cash)).trim_suffix(".0")
	draw_set_transform(PILE + Vector2(0, -78.0 - 140.0 * (1.0 - u)) + shake(), 0.0, Vector2.ONE * s)
	draw_string(df, Vector2(-120, 22), txt, HORIZONTAL_ALIGNMENT_CENTER, 240, 64, Color(0, 0, 0, .6 * a))
	draw_string(df, Vector2(-120, 20), txt, HORIZONTAL_ALIGNMENT_CENTER, 240, 64, Color(GOLD, a))
	draw_set_transform(shake(), 0.0, Vector2.ONE)
	# what the stake adds, over its own pile
	var bonus: int = int(info.get("bonus", 0))
	if bonus > 0 and t >= T_STAMP + .3 and t < T_BACK + .2:
		var ba: float = clampf((t - T_STAMP - .3) / .2, 0.0, 1.0) * clampf((T_BACK + .2 - t) / .2, 0.0, 1.0)
		var top: Vector2 = PILE + BONUS_AT + Vector2(0, -CHIP_T * 12.0 - 30.0)
		draw_string(df, top + Vector2(-80, 2), "+ ✦ %d" % bonus, HORIZONTAL_ALIGNMENT_CENTER, 160, 26, Color(0, 0, 0, .6 * ba))
		draw_string(df, top + Vector2(-80, 0), "+ ✦ %d" % bonus, HORIZONTAL_ALIGNMENT_CENTER, 160, 26, Color(GOLD, ba))

func draw_counter_line() -> void:
	# The counter's before and after, by it, while the chips come home
	if counter_to > counter_from and t >= T_BACK + .3:
		var ca: float = clampf((t - T_BACK - .3) / .25, 0.0, 1.0) * clampf((end_t - t) / .3, 0.0, 1.0)
		var pre: int = counter_from + int(info.get("pot", 0))
		var net: int = counter_to - pre
		var line: String = "%d → %d" % [pre, counter_to]
		var x_end: float = 1580.0 if net <= 0 else 1500.0
		draw_string(df, Vector2(x_end - 300, 162), line, HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color(0, 0, 0, .6 * ca))
		draw_string(df, Vector2(x_end - 301, 160), line, HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Color(GOLD, ca))
		if net > 0:
			# the stake's own gain: it pops in big when the counter reaches its last number
			if counter_now >= counter_to and final_t < 0.0:
				final_t = t
			var age: float = t - final_t if final_t >= 0.0 else -1.0
			var s: float = (1.0 + pop(age, .9)) if age >= 0.0 else .0
			if s > 0.0:
				draw_set_transform(Vector2(1546, 152) * (1.0 - s), 0.0, Vector2.ONE * s)
				draw_string(df, Vector2(1508, 166), "+%d" % net, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0, 0, 0, .6 * ca))
				draw_string(df, Vector2(1506, 164), "+%d" % net, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(GOLD.lerp(Color.WHITE, clampf(.6 - age, 0.0, .5)), ca))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func draw_pack() -> void:
	# A won pack rises out of the pile: a turning gold crystal, its name under it; it is opened at the supply stop.
	var drop: String = str(info.get("drop", ""))
	if drop == "" or t < T_BACK + .45:
		return
	var u: float = clampf((t - T_BACK - .45) / .7, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - u, 3.0)
	var at: Vector2 = PILE + Vector2(0, -30.0 - 100.0 * e)
	var a: float = clampf(u * 3.0, 0.0, 1.0) * clampf((end_t - t) / .3, 0.0, 1.0)
	var r: float = 46.0 * (.6 + .4 * e)
	var spin: float = t * 1.6
	if drop == "legend":
		# 全押's prize: three crystals fanned out, the middle one bigger and brighter (three to choose from)
		draw_crystal(at + Vector2(-78, 16) * e, r * .7, spin + 1.0, a * .9)
		draw_crystal(at + Vector2(78, 16) * e, r * .7, spin + 2.0, a * .9)
		draw_crystal(at, r * 1.15, spin, a)
	else:
		draw_crystal(at, r, spin, a)
	var nm: String = str(D.PACKS.get(drop, {}).get("name", drop))
	draw_string(df, Vector2(at.x - 260, at.y + r + 34), nm, HORIZONTAL_ALIGNMENT_CENTER, 520, 26, Color(GOLD, a))
	draw_string(font, Vector2(at.x - 260, at.y + r + 62), (D.t("最高稀有度芯片 · 三选一 · 在补给站开启") if drop == "legend" else D.t("在补给站开启")), HORIZONTAL_ALIGNMENT_CENTER, 520, 20, Color(INK, .85 * a))

func draw_crystal(at: Vector2, r: float, spin: float, a: float) -> void:
	# A turning faceted gold crystal: top and bottom points, a turning belt.
	var top: Vector2 = at + Vector2(0, -r)
	var bot: Vector2 = at + Vector2(0, r)
	var belt := PackedVector2Array()
	for i in 6:
		var ang: float = spin + TAU * i / 6.0
		belt.append(at + Vector2(cos(ang) * r * .62, sin(ang) * r * .2))
	for i in 6:
		var mid: float = spin + TAU * (i + .5) / 6.0
		if sin(mid) < -0.1:
			continue
		var lit: float = .55 + .45 * cos(mid)
		draw_colored_polygon(PackedVector2Array([top, belt[i], belt[(i + 1) % 6]]), Color(GOLD.lerp(Color.WHITE, .5 * lit), a * (.55 + .4 * lit)))
		draw_colored_polygon(PackedVector2Array([bot, belt[i], belt[(i + 1) % 6]]), Color(Color("8a6a22").lerp(GOLD, lit * .6), a * (.6 + .3 * lit)))

func draw_rake() -> void:
	# The house's rake: a toothed gold head as deep as the table, on a long handle, swept from the right.
	var rx: float = rake_x()
	var a: float = clampf((T_RAKE + RAKE_DUR + .15 - t) / .15, 0.0, 1.0)
	var top := Vector2(rx + 26, PILE.y - 96)
	var bot := Vector2(rx - 26, PILE.y + 96)
	for k in range(3, 0, -1):
		var o := Vector2(26.0 * k, 0)
		draw_line(top + o, bot + o, Color(GOLD, .16 * a / k), 8.0, true)
	draw_line(Vector2(rx, PILE.y), Vector2(rx + 280, PILE.y - 74), Color(GOLD.lerp(INK, .35), .85 * a), 5.0, true)
	draw_line(top, bot, Color(GOLD, a), 8.0, true)
	draw_line(top + Vector2(3, 0), bot + Vector2(3, 0), Color(1, 1, 1, .55 * a), 1.6, true)
	for k in 10:
		var p: Vector2 = top.lerp(bot, (float(k) + .5) / 10.0)
		draw_line(p, p + Vector2(-16, 2), Color(GOLD, a), 3.0, true)

func draw_token(at: Vector2, id: String, scale: float, crack: float) -> void:
	var r: float = 15.0 * scale
	fill_oval(at + Vector2(2, 4), r * 1.1, r * TILT * 1.2, Color(0, 0, 0, .55))
	fill_oval(at + Vector2(0, 2.5 * minf(scale, 1.4)), r, r * TILT, Color("4e3910"))
	fill_oval(at, r, r * TILT, Color("141414"))
	line_oval(at, r, r * TILT, Color(GOLD, .9), 1.2)
	var s: float = r * .55
	draw_polyline(PackedVector2Array([at + Vector2(-s, -s * TILT), at + Vector2(s, -s * TILT), at + Vector2(s, s * TILT), at + Vector2(-s, s * TILT), at + Vector2(-s, -s * TILT)]), GOLD, maxf(1.2, s * .18), true)
	fill_oval(at, s * .32, s * .32 * TILT, GOLD)
	if crack > 0.0:
		# cracks run out from the middle
		var rng := RandomNumberGenerator.new()
		rng.seed = 518
		for k in 5:
			var ang: float = TAU * k / 5.0 + rng.randf() * .5
			var p0: Vector2 = at
			for seg in 3:
				var p1: Vector2 = p0 + Vector2(cos(ang + rng.randf_range(-.5, .5)), sin(ang) * TILT) * r * .38 * crack
				draw_line(p0, p1, Color(1, 1, 1, .9), 1.6, true)
				p0 = p1
	if scale > 1.5:
		draw_string(font, Vector2(at.x - 80, at.y + r * TILT + 24), chip_name(id), HORIZONTAL_ALIGNMENT_CENTER, 160, 17, Color(GOLD.lerp(INK, .3), .95))

func draw_core(at: Vector2, scale: float = 1.0) -> void:
	var r: float = 26.0 * scale
	var hex := PackedVector2Array()
	for i in 6:
		var a: float = TAU * i / 6.0 + PI / 6.0
		hex.append(at + Vector2(cos(a), sin(a) * .78) * r)
	draw_colored_polygon(hex, Color("121212"))
	hex.append(hex[0])
	draw_polyline(hex, GOLD, 1.8, true)
	var b: float = beat() if mode == "allin" and t >= T_CRACK else 0.0
	draw_circle(at, r * (.24 + .6 * b), Color(GOLD.lerp(Color.WHITE, b), .9))
	if mode == "allin" and t >= T_CRACK + .1:
		var c: float = clampf((t - T_CRACK - .1) / (T_BURST - T_CRACK - .1), 0.0, 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for k in 6:
			var ang: float = TAU * k / 6.0 + rng.randf() * .4
			var p0: Vector2 = at
			for seg in 3:
				var p1: Vector2 = p0 + Vector2(cos(ang + rng.randf_range(-.6, .6)), sin(ang) * .78) * r * .4 * c
				draw_line(p0, p1, Color(1, 1, 1, .95), 1.8, true)
				p0 = p1
	draw_string(font, Vector2(at.x - 40, at.y + r * .8 + 20), D.t("核心"), HORIZONTAL_ALIGNMENT_CENTER, 80, 14 if scale < 1.5 else 18, Color(INK, .85))

func draw_still() -> void:
	# Reduced motion: how it ends, held a moment (no flying, no shaking, no shards).
	draw_texture_rect(backing, Rect2(PILE - Vector2(BACKING_R * 1.4, BACKING_R * .9), Vector2(BACKING_R * 2.8, BACKING_R * 1.8)), false, Color(1, 1, 1, 1))
	draw_titles(1.0)
	if mode == "win" and str(info.get("drop", "")) != "":
		var nm: String = str(D.PACKS.get(str(info.drop), {}).get("name", ""))
		draw_string(df, Vector2(0, 420), nm + D.t(" · 在补给站开启"), HORIZONTAL_ALIGNMENT_CENTER, VW, 22, GOLD)
	if mode == "allin":
		draw_rect(Rect2(Vector2(-40, -40), Vector2(VW + 80, VH + 80)), Color(0, 0, 0, .7))
		draw_string(df, Vector2(0, 450), D.t("远征结束"), HORIZONTAL_ALIGNMENT_CENTER, VW, 52, INK)

func fill_oval(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a: float = TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func line_oval(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 65:
		var a: float = TAU * i / 64.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w, true)
