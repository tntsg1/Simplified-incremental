extends Node2D
# One threat's named drawing on its own canvas item. The battlefield moves, squashes and
# turns it every frame; the drawing itself is re-recorded only every few frames when the
# frame governor asks for it, so a crowded field keeps every threat's real art.
const MonsterArt = preload("res://scripts/monster_art.gd")
const MonsterArtFine = preload("res://scripts/monster_art_fine.gd")
const MonsterArtV3 = preload("res://scripts/monster_art_v3.gd")

var key: String = ""
var e: Dictionary = {}
var size: float = 1.0
var heading: float = 0.0
var spin: float = 0.0
var alpha: float = 1.0
var flash: float = 0.0
var open: float = 0.0
var clock: float = 0.0  # read by the art as f.clock
var drawn_frame: int = -100
var used_frame: int = -100

func stroke(a: Vector2, b: Vector2, color: Color, width: float = 1.5) -> void:
	draw_line(a, b, color, width, true)

func _draw() -> void:
	if key == "" or e.is_empty():
		return
	var _drawn: bool = MonsterArtV3.draw(self, key, e, Vector2.ZERO, size, heading, spin, alpha, flash, open) or MonsterArtFine.draw(self, key, e, Vector2.ZERO, size, heading, spin, alpha, flash, open) or MonsterArt.draw(self, key, e, Vector2.ZERO, size, heading, spin, alpha, flash, open)
