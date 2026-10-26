extends Control
# The deck's instruments (docs/COCKPIT_UI.md), drawn over the HUD labels' places on the deck:
# - wave gauge: ten backlit cells, the current one filling, the next one primed;
# - defence gauge: a row of shield cells that drop out (and flash red) as the line is hit;
# - money readout: the digits roll like an odometer when the sum changes;
# - console keys: the speed / upgrade / pause buttons painted as the same keys as the dock,
#   with their name and engraved hotkey, sinking when pressed.
# The labels and buttons stay the game's own nodes (text, logic and tests unchanged); this only
# paints them.

const ACCENT := Color("ffc94d")
const INK := Color("ededed")
const DIM := Color("6c6c6c")
const RED := Color("ff5a48")
const ROLL_TIME := .28

var game: Control
var keys: Array[Button] = []
var clock: float = 0.0
var shown_money: String = ""
var roll_from: String = ""
var roll_t: float = 1.0
var health_drop: float = 0.0
var last_health: float = 100.0
var down: Dictionary = {}  # button -> 0..1 key travel

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func adopt_key(b: Button) -> void:
	# A console key: the Button keeps its text and click area, the deck paints it.
	var empty := StyleBoxEmpty.new()
	for key in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(key, empty)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, Color(0, 0, 0, 0))
	if b.has_meta("fx"):
		var fx: Node = b.get_meta("fx")
		b.remove_meta("fx")
		if fx.buffer != null:
			fx.buffer.queue_free()
		fx.queue_free()
	b.focus_mode = Control.FOCUS_NONE
	keys.append(b)

func _process(delta: float) -> void:
	if game == null:
		return
	clock += delta
	var sim = game.sim
	visible = game.ui.visible
	var money_text: String = str(game.money_label.text)
	if money_text != shown_money:
		roll_from = shown_money
		shown_money = money_text
		roll_t = 0.0
	roll_t = minf(1.0, roll_t + delta / ROLL_TIME)
	if float(sim.health) < last_health - .01:
		health_drop = 1.0
	last_health = float(sim.health)
	health_drop = maxf(0.0, health_drop - delta * 2.5)
	for b in keys:
		var goal: float = 1.0 if b.button_pressed or (b.is_hovered() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) else 0.0
		down[b] = lerpf(float(down.get(b, 0.0)), goal, 1.0 - exp(-30.0 * delta))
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
	var o: float = float(game.dock.open) if is_instance_valid(game.dock) else 1.0
	if combat:
		draw_wave_gauge(sim)
		draw_shield_gauge(sim)
	draw_money(font)
	for b in keys:
		if is_instance_valid(b) and b.is_visible_in_tree():
			draw_key(b, font, o)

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

func draw_key(b: Button, font: Font, o: float) -> void:
	var r := Rect2(b.global_position - global_position, b.size)
	var t: float = float(down.get(b, 0.0))
	r.position.y += 3.0 * t
	var hovered: bool = b.is_hovered()
	var lit: float = 0.0
	if is_instance_valid(game.bar_fx):
		lit = game.bar_fx.wave_light(r.get_center().x)
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(7)
	box.bg_color = Color("1b1b1b").lerp(Color("2a2110"), lit * .6)
	box.border_color = (INK if hovered else Color("3e3e3e")).lerp(ACCENT, lit)
	box.set_border_width_all(2 if hovered else 1)
	# Key travel: a shadow lip under the key that disappears as it sinks.
	box.shadow_color = Color(0, 0, 0, .55 * (1.0 - t))
	box.shadow_size = int(4.0 * (1.0 - t))
	box.shadow_offset = Vector2(0, 3.0 * (1.0 - t))
	draw_style_box(box, r)
	draw_line(r.position + Vector2(8, 2), Vector2(r.end.x - 8, r.position.y + 2), Color(1, 1, 1, .08 + .1 * float(hovered)), 1.0)
	# Name and engraved hotkey (the button's own text: "name  [key]").
	var text: String = b.text
	var key: String = ""
	var open_at: int = text.rfind("[")
	if open_at >= 0 and text.ends_with("]"):
		key = text.substr(open_at + 1, text.length() - open_at - 2)
		text = text.substr(0, open_at).strip_edges()
	var px: int = 16
	var chip_w: float = 0.0
	if key != "":
		chip_w = maxf(18.0, game.font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0)
	while px > 10 and game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - chip_w - 26.0:
		px -= 1
	var tw: float = game.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x0: float = r.get_center().x - (tw + (chip_w + 8.0 if key != "" else 0.0)) * .5
	draw_string(game.font, Vector2(x0, r.get_center().y + px * .36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(INK, .95 if not b.disabled else .4))
	if key != "":
		var chip := Rect2(Vector2(x0 + tw + 8.0, r.get_center().y - 8.0), Vector2(chip_w, 16.0))
		var cb := StyleBoxFlat.new()
		cb.set_corner_radius_all(3)
		cb.bg_color = Color(ACCENT, .9) if t > .5 else Color("0e0e0e")
		cb.border_color = Color(ACCENT if hovered or lit > .3 else DIM, .9)
		cb.set_border_width_all(1)
		draw_style_box(cb, chip)
		var kx: float = game.font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(game.font, Vector2(chip.get_center().x - kx * .5, chip.end.y - 4.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("111111") if t > .5 else (ACCENT if hovered else INK))
