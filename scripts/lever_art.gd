extends RefCounted
# The overload lever's geometry, shared with assets/lever.gdshader (which draws it). Local space:
# the crescent's middle is the origin and its centre of curvature lies down +Y, turned toward the
# core by core_lever.gd. Travel t runs 0 (the thick end) to 1 (the seat at the tip).
const RADIUS := 250.0
const SPAN := 1.68  # radians of arc
const CENTER := Vector2(0.0, RADIUS)
const NOTCHES := 5
const KNOB := 32.0
const REACH := 190.0  # how far the lever spreads from its middle, for placing it
const BOUNDS := Rect2(-310.0, -120.0, 620.0, 400.0)  # the quad the shader draws on

static func angle(t: float) -> float:
	return -PI * .5 + SPAN * (.5 - t)

static func at(t: float, radius: float = RADIUS) -> Vector2:
	return CENTER + Vector2.from_angle(angle(t)) * radius

static func travel(p: Vector2) -> float:
	var a: float = (p - CENTER).angle()
	if a > PI * .5:
		a -= TAU
	return clampf(.5 - (a + PI * .5) / SPAN, 0.0, 1.0)
