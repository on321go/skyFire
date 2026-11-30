class_name SpaceJoin
## Between a planet's own flight view and space (tech spec M6 section 7). In the field a
## planet is a disc; **an angle round the disc is the same angle round the planet**
## (StripMap: the launch pad at the top, east clockwise), so a ship that leaves over a
## zone comes out on that side of the disc, and one that flies into the disc comes down
## over the zone on the side it flew in on. Pure.

const OUT_TILES := 8.0            # how far beyond the disc's air a ship comes out, tiles
const REENTRY_OVER := 300.0       # px above the top of the air where a ship comes back in
const REENTRY_SPEED := 220.0      # px/s down, at the least, to begin with
const REENTRY_MOST := 340.0       # and at the most, however fast it flew in


## The angle round the planet (and so round its disc) over a zone's middle.
static func angle_over(d: FlightDef, zone_first: float, zone: int) -> float:
	return wrapf(StripMap.PAD_ANGLE + Zones.middle(d.ring_px, zone_first, zone) / d.radius(), -PI, PI)


## The zone of the planet under an angle round it.
static func zone_under(d: FlightDef, zone_first: float, angle: float) -> int:
	return Zones.of(d.ring_px, zone_first, fposmod(angle - StripMap.PAD_ANGLE, TAU) * d.radius())


## Where in the field (tiles) a ship that left the planet at `angle` comes out: beside
## the disc, on that side, clear of its air.
static func out_place(disc_mid: Vector2, disc_radius: float, air: float, angle: float) -> Vector2:
	return disc_mid + Vector2.from_angle(angle) * (disc_radius + air + OUT_TILES)


## The angle round the disc of a ship at `pos` (tiles): the side it is on.
static func side_of(disc_mid: Vector2, pos: Vector2) -> float:
	return (pos - disc_mid).angle()


## A ship back from space, high over the side it flew in on, coming down, **pointing as
## it pointed in space and going the way it was going** (both views have the same up and
## down, so nothing turns over in the dark between them): `heading` and `vel` are the
## ship's in space. It comes down at REENTRY_SPEED at the least and REENTRY_MOST at the
## most, with what it had sideways. The fuel is the caller's to set.
static func reentry(d: FlightDef, angle: float, heading: float, vel: Vector2) -> FlightState:
	var s := FlightState.new()
	var up := Vector2.from_angle(angle)
	s.pos = up * (d.radius() + d.atmo_height + REENTRY_OVER)
	var down := clampf(-vel.dot(up), REENTRY_SPEED, REENTRY_MOST)
	var across := up.orthogonal()
	s.vel = -up * down + across * clampf(vel.dot(across), -REENTRY_MOST, REENTRY_MOST)
	s.heading = heading
	s.from_space = true
	return s

