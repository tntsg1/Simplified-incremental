extends RefCounted
# Expedition (TODO 462): the four chapter guns drawn in the campaign's own gun language — white
# lines at the line weight the rooftop guns are drawn in (battlefield draw_form: 1.1, barrels 2.6x,
# both scaled with the gun), told apart by outline alone, with at most a dot or two of solid white
# or gold as a mark (as the missile battery's three pods are). The user's rule (12-06, option A):
# one language for all eight guns. Each outline comes from the campaign body it is named for
# (run_data.gd GUN_LOOK): the quasar's straight axis for the mass driver (two rails to a flared
# muzzle), Alpha Centauri's orbit for the slingshot (a tilted orbit, its mass on it),
# Sirius's five points for the breaker, the Great Attractor's space drawn in for the fold engine
# (two halves meeting at a point).
# Drawn on the field (run_fx.gd) and on the cards and chips (run_card.gd).

const INK := Color("ededed")      # the campaign's gun line (battlefield INK)
const GOLD := Color("ffc94d")
const UNIT := 28.5                # the reach a rooftop gun is drawn at, unscaled (its line is 1.1 there)

static func draw(ci: CanvasItem, gun: int, at: Vector2, r: float, aim: float, flash: float = 0.0, col: Color = INK, line: float = -1.0) -> void:
	# r: the reach the other guns fill at this size. line: the line weight (default: the campaign's,
	# scaled with the gun as its own is). aim turns only what shoots (the rail); the rest stands upright.
	var k: float = r / UNIT
	var w: float = line if line > 0.0 else maxf(.9, 1.1 * k)   # (never thinner than a pixel's worth: out in space it must still read)
	var c: Color = col.lerp(Color.WHITE, flash * .6)
	var mark: Color = GOLD.lerp(Color.WHITE, .25 + .5 * flash)
	var dot: float = maxf(r * .16, 2.8)   # (every mark one size, and still a readable dot out in space)
	# Out in space (a small reach) the outlines are drawn a little heavier and a touch larger, so the
	# new guns weigh as much on screen as the rooftop guns beside them; in the city they are as drawn.
	var heavy: float = lerpf(1.0, 1.8, clampf((24.0 - r) / 10.0, 0.0, 1.0))
	r *= lerpf(1.0, 1.2, clampf((24.0 - r) / 10.0, 0.0, 1.0))
	var ow: float = w * 1.25 * heavy   # the body's outline
	match gun:
		2:
			# Mass driver: a rail gun — two rails side by side down the line it shoots, a breech block
			# across their back, each rail's tip flared out at the muzzle, the mass (a white dot)
			# loaded at the breech. The rails turn with the aim.
			var d: Vector2 = Vector2.from_angle(aim)
			var n: Vector2 = Vector2(-d.y, d.x)
			var back: Vector2 = at - d * r * .7
			var front: Vector2 = at + d * r * .95
			for sd in [-1.0, 1.0]:
				var tip: Vector2 = front + n * sd * r * .26
				ci.draw_line(back + n * sd * r * .34, tip, c, ow * 1.35, true)
				ci.draw_line(tip, tip + n * sd * r * .2 + d * r * .14, c, ow * 1.35, true)   # (the muzzle flare)
			ci.draw_line(back + n * r * .34, back - n * r * .34, c, ow * 1.35, true)   # (the breech block)
			ci.draw_circle(back + d * r * .34, dot, c)
		5:
			# Orbital slingshot: a tilted orbit, the mass (gold) riding its outer edge — an orbit,
			# nothing at its heart.
			var tilt: float = -.42
			var pts := PackedVector2Array()
			for i in 41:
				var t: float = i * TAU / 40.0
				pts.append(at + Vector2(cos(t) * r * .92, sin(t) * r * .56).rotated(tilt))
			ci.draw_polyline(pts, c, ow, true)
			var m: Vector2 = at + Vector2(cos(-2.2) * (r * .92 + dot * .5), sin(-2.2) * (r * .56 + dot * .5)).rotated(tilt)
			ci.draw_circle(m, dot * .92, mark)   # (gold on white reads larger: drawn a touch smaller)
		6:
			# Resonance breaker: a five-point star in outline, a white heart.
			var pts2 := PackedVector2Array()
			for i in 11:
				var a: float = -PI * .5 + i * PI / 5.0
				pts2.append(at + Vector2.from_angle(a) * (r * 1.0 if i % 2 == 0 else r * .44))
			ci.draw_polyline(pts2, c, ow, true)
			ci.draw_circle(at, dot, c)
		9:
			# Fold engine: two halves of space meeting at a point (an hourglass on its side), the fold
			# point marked in gold.
			var l: PackedVector2Array = PackedVector2Array([at, at + Vector2(-r * .86, -r * .64), at + Vector2(-r * .86, r * .64), at])
			var rr: PackedVector2Array = PackedVector2Array([at, at + Vector2(r * .86, -r * .64), at + Vector2(r * .86, r * .64), at])
			ci.draw_polyline(l, c, ow, true)
			ci.draw_polyline(rr, c, ow, true)
			for sd in [-1.0, 1.0]:
				ci.draw_line(at + Vector2(sd * r * .45, -r * .3), at + Vector2(sd * r * .45, r * .3), Color(c, c.a * .7), w * heavy, true)
			ci.draw_circle(at, dot * 1.12, mark)   # (where the lines meet a dot looks smaller: drawn a touch larger)
