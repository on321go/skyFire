class_name StripMap
## The round planet unrolled into the flat strip, and back (tech spec M2, section 3).
## Flight is always simulated round the planet; this is only for drawing the low view and,
## from milestone 5, for choosing where on the ground a ship comes down.
##
## Strip: x runs along the ground, 0 at the launch pad, wrapped into [0, ring_px);
## y is 0 at the ground and negative upward, as in the digging game.
## Circle: the planet's centre is the origin and the pad is at the top, (0, -radius).
## Going right along the strip is going clockwise on screen.
##
## The strip is stretched sideways high up: strip x is the ground distance under the ship,
## so a ship at height h covers (R + h) / R px of sky for every px of strip.

const PAD_ANGLE := -PI / 2.0


static func to_circle(d: FlightDef, strip: Vector2) -> Vector2:
	return Vector2.from_angle(PAD_ANGLE + strip.x / d.radius()) * (d.radius() - strip.y)


static func to_strip(d: FlightDef, circle: Vector2) -> Vector2:
	# fposmod, not wrapf: wrapf snaps anything "approximately" at the top of its range back to
	# the bottom, which moved a point within half a pixel of the seam onto the pad.
	var x := fposmod(circle.angle() - PAD_ANGLE, TAU) * d.radius()
	var out := Vector2(x, d.radius() - circle.length())
	if out.x >= d.ring_px:                     # after rounding into the Vector2: the seam itself is x = 0
		out.x = 0.0
	return out


## A velocity at strip position `strip`, as a velocity round the planet.
static func vel_to_circle(d: FlightDef, strip: Vector2, strip_vel: Vector2) -> Vector2:
	var up := Vector2.from_angle(PAD_ANGLE + strip.x / d.radius())
	var along := Vector2(-up.y, up.x)                    # the way strip +x points up there
	return along * (strip_vel.x * (d.radius() - strip.y) / d.radius()) - up * strip_vel.y


## A velocity at `circle`, as it looks on the strip.
static func vel_to_strip(d: FlightDef, circle: Vector2, circle_vel: Vector2) -> Vector2:
	var r := circle.length()
	var up := circle / r
	var along := Vector2(-up.y, up.x)
	return Vector2(circle_vel.dot(along) * d.radius() / r, -circle_vel.dot(up))


## A heading (or any direction) at `circle`, turned so that "away from the planet" is
## straight up the strip.
static func angle_to_strip(circle: Vector2, angle: float) -> float:
	return wrapf(angle - (circle.angle() - PAD_ANGLE), -PI, PI)


static func angle_to_circle(d: FlightDef, strip: Vector2, angle: float) -> float:
	return wrapf(angle + strip.x / d.radius(), -PI, PI)


## Shortest way along the strip from x `from` to x `to`, across the seam if that is nearer.
static func dx(d: FlightDef, from: float, to: float) -> float:
	return wrapf(to - from, -d.ring_px * 0.5, d.ring_px * 0.5)
