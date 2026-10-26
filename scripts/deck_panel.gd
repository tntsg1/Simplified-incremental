extends Control
# The HUD band's instruments (docs/COCKPIT_UI.md), drawn in place of two HUD labels' looks:
# - wave gauge: ten backlit cells, the current one filling;
# - defence gauge: a row of shield cells that drop out (and flash red) as the line is hit;
# - money readout: changed digits roll like an odometer.
# The labels stay the game's own nodes (text, logic and tests unchanged); this only paints them.

const ACCENT := Color("ffc94d")
const INK := Color("ededed")
const DIM := Color("6c6c6c")
const RED := Color("ff5a48")
const ROLL_TIME := .22
const ROLL_REST := .35   # a roll only starts after the sum has held this long

var game: Control
var clock: float = 0.0
var shown_money: String = ""
var roll_from: String = ""
var roll_t: float = 1.0
var since_roll: float = 1.0
var health_drop: float = 0.0
var last_health: float = 100.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if game == null:
		return
	clock += delta
	var sim = game.sim
	visible = game.ui.visible
	# The sum changes every frame in a fight: digits roll only when a change follows a quiet
	# spell (a purchase, a payout); while it keeps changing the readout just updates, since a
	# constant roll would show two digits at once.
	var money_text: String = str(game.money_label.text)
	since_roll += delta
	if money_text != shown_money:
		if roll_t >= 1.0 and since_roll >= ROLL_REST:
			roll_from = shown_money
			roll_t = 0.0
		else:
			roll_t = 1.0
		shown_money = money_text
		since_roll = 0.0
	roll_t = minf(1.0, roll_t + delta / ROLL_TIME)
	if float(sim.health) < last_health - .01:
		health_drop = 1.0
	last_health = float(sim.health)
	health_drop = maxf(0.0, health_drop - delta * 2.5)
	# The labels these instruments replace stay for their text; their own drawing steps back.
	game.money_label.self_modulate.a = 0.0
	game.wave_bar.self_modulate.a = 0.0
	queue_redraw()

func _draw() -> void:
	if game == null:
		return
	var sim = game.sim
	var font: Font = game.display_font
	var combat: bool = sim.mode in ["wave", "boss", "intermission"]
	if combat:
		draw_wave_gauge(sim)
		draw_shield_gauge(sim)
	draw_money(font)

func draw_wave_gauge(sim) -> void:
	# Ten cells under the wave readout: done cells lit, the current one filling.
	var wb: Control = game.wave_bar
	var at: Vector2 = wb.global_position - global_position
	var w: float = wb.size.x
	var cell: float = (w - 9.0 * 3.0) / 10.0
	var boss: bool = sim.mode == "boss"
	var progress: float = clampf(float(game.wave_shown) / 100.0, 0.0, 1.0)
	for i in range(10):
		var r := Rect2(at + Vector2(i * (cell + 3.0), -2.0), Vector2(cell, 6.0))
		var wave_i: int = i + 1
		var fill: float = 1.0 if wave_i < int(sim.wave) or boss else (progress if wave_i == int(sim.wave) else 0.0)
		draw_rect(r, Color(1, 1, 1, .07))
		if fill > 0.0:
			var col: Color = ACCENT if boss else INK
			draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), Color(col, .85))
		if wave_i == int(sim.wave) and not boss:
			# The live cell breathes.
			draw_rect(r.grow(1.5), Color(ACCENT, .35 + .25 * sin(clock * 5.0)), false, 1.0)

func draw_shield_gauge(sim) -> void:
	# Twenty shield cells after the defence readout; lost ones go dark, a hit flashes red.
	var hl: Control = game.health_label
	var at: Vector2 = Vector2(float(game.health_x), hl.position.y) - global_position + Vector2(0.0, 27.0)
	var cells: int = 20
	var cw: float = 5.0
	var lit: int = int(ceil(float(sim.health) / 100.0 * cells))
	var low: bool = float(sim.health) < 40.0
	for i in range(cells):
		var r := Rect2(at + Vector2(i * (cw + 2.0), 0.0), Vector2(cw, 6.0))
		var on: bool = i < lit
		var col: Color = (ACCENT if low else Color("9fd6ff").lerp(INK, .5)) if on else Color(1, 1, 1, .07)
		if on and low:
			col.a = .6 + .4 * sin(clock * 9.0)
		if on and health_drop > 0.0 and i >= lit - 2:
			col = col.lerp(RED, health_drop)
		draw_rect(r, col)

func draw_money(font: Font) -> void:
	# The sum in the deck's display face; changed digits roll in from below.
	var ml: Label = game.money_label
	if not ml.is_visible_in_tree():
		return
	var at: Vector2 = ml.global_position - global_position
	var px: int = 26
	var pos := Vector2(at.x, at.y + 30.0)
	var e: float = 1.0 - pow(1.0 - roll_t, 3.0)
	var pulse: float = float(game.money_pulse)
	var col: Color = INK.lerp(Color(1.0, .84, .45), clampf(pulse * .5, 0.0, 1.0))
	for i in range(shown_money.length()):
		var ch: String = shown_money[i]
		var old: String = roll_from[i] if i < roll_from.length() else ""
		var cw: float = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if ch != old and roll_t < 1.0 and ch != " ":
			# Old digit leaves upwards, new one arrives from below (clipped to the readout band).
			draw_string(font, pos + Vector2(0, -e * 14.0), old, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, 1.0 - e))
			draw_string(font, pos + Vector2(0, (1.0 - e) * 14.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(col, e))
		else:
			draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		pos.x += cw
	# An engraved underline.
	draw_line(Vector2(at.x, at.y + 37.0), Vector2(pos.x, at.y + 37.0), Color(ACCENT, .25 + .4 * clampf(pulse, 0.0, 1.0)), 1.0)
