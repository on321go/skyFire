class_name DockPilot
## The docking assist (tech spec M6, section 6; Joey, 2026-11-26: "a docking assist that
## allows ships to dock or land on an asteroid like a quick autopilot landing"). From the
## ship's numbers, its state and a rock (a middle and a radius) it gives the same
## SpaceInput a player's hands would, so it flies by the same model: straight in to the
## rock toward its nearest side, to rest a cord's length off its skin, pointing as it was.
## (The cord itself is the scene's: Joey, 2026-11-29. Until then the assist set the ship
## down engines to the rock, which looked wrong on a small one.)
## It keeps no memory, so it can be switched on anywhere. Pure.

enum Phase { FLY, DOCKED }

const NEAR_PX := 4.0              # this near its place it stops flying
const REST_SPEED := 6.0           # px/s: slower than this is at rest
const EASE := 0.6                 # it plans its braking with this share of the boosters, so it never overshoots


## Where the ship's middle comes to rest: on the line from the rock's middle through the
## ship, a gap off the rock's skin.
static func place(d: SpaceFlightDef, ship_pos: Vector2, rock: Vector2, rock_radius: float) -> Vector2:
	var away := ship_pos - rock
	if away == Vector2.ZERO:
		away = Vector2.UP
	return rock + away.normalized() * (rock_radius + d.radius + d.dock_gap)


## Where the straight line from `from` to a body's middle `mid` (px) first meets a solid
## tile: the point of its skin that a cord from there takes hold of. Vector2.INF if the
## line meets none (the body has been dug away there). `solid`: Callable(cell) -> bool.
static func skin(from: Vector2, mid: Vector2, solid: Callable) -> Vector2:
	var far := from.distance_to(mid)
	if far <= 0.0:
		return mid if solid.call(WorldCoords.px_to_cell(mid)) else Vector2.INF
	var way := (mid - from) / far
	var at := 0.0
	while at <= far:
		var p := from + way * at
		if solid.call(WorldCoords.px_to_cell(p)):
			return p
		at += 2.0
	return Vector2.INF


## Fills `inp` for this tick and says which phase the docking is in.
static func fly(d: SpaceFlightDef, s: SpaceState, rock: Vector2, rock_radius: float, inp: SpaceInput) -> int:
	inp.aim = Vector2.ZERO
	inp.throttle = 0.0
	inp.brake = true
	inp.has_face = false
	var to := place(d, s.pos, rock, rock_radius) - s.pos
	var dist := to.length()
	var speed := s.vel.length()
	if dist <= NEAR_PX and speed <= REST_SPEED * 4.0:
		return Phase.DOCKED if speed <= REST_SPEED else Phase.FLY      # the boosters are bringing it to rest
	var want_speed := minf(d.dock_speed, sqrt(2.0 * d.brake * EASE * dist))
	var want := to / maxf(dist, 0.001) * want_speed
	var need := want - s.vel
	if need.dot(to) <= 0.0 or need.length() < 6.0:
		return Phase.FLY                         # fast enough that way already: the boosters brake it
	inp.aim = need.normalized()
	inp.throttle = clampf(want_speed / maxf(d.top, 1.0), 0.05, 1.0)
	return Phase.FLY
