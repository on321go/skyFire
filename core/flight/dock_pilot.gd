class_name DockPilot
## The docking assist (tech spec M6, section 6; Joey, 2026-11-26: "a docking assist that
## allows ships to dock or land on an asteroid like a quick autopilot landing"). From the
## ship's numbers, its state and a rock (a middle and a radius) it gives the same
## SpaceInput a player's hands would, so it flies by the same model: straight in to the
## nearest point of the rock's skin, to rest there, then the ship turned feet to the rock.
## It keeps no memory, so it can be switched on anywhere. Pure.

enum Phase { FLY, TURN, DOCKED }

const NEAR_PX := 4.0              # this near its place it stops flying and turns
const REST_SPEED := 6.0           # px/s: slower than this is at rest
const FACE_RAD := 0.04            # this near its facing it is docked
const EASE := 0.6                 # it plans its braking with this share of the boosters, so it never overshoots


## Where the ship's middle comes to rest: on the line from the rock's middle through the
## ship, a gap off the rock's skin.
static func place(d: SpaceFlightDef, ship_pos: Vector2, rock: Vector2, rock_radius: float) -> Vector2:
	var away := ship_pos - rock
	if away == Vector2.ZERO:
		away = Vector2.UP
	return rock + away.normalized() * (rock_radius + d.radius + d.dock_gap)


## Fills `inp` for this tick and says which phase the docking is in.
static func fly(d: SpaceFlightDef, s: SpaceState, rock: Vector2, rock_radius: float, inp: SpaceInput) -> int:
	inp.aim = Vector2.ZERO
	inp.throttle = 0.0
	inp.brake = true
	inp.has_face = false
	var away := s.pos - rock
	if away == Vector2.ZERO:
		away = Vector2.UP
	var to := place(d, s.pos, rock, rock_radius) - s.pos
	var dist := to.length()
	var speed := s.vel.length()
	if dist <= NEAR_PX and speed <= REST_SPEED * 4.0:
		inp.has_face = true
		inp.face = away.angle()                  # nose away from the rock: its feet to it
		if speed <= REST_SPEED and absf(angle_difference(s.heading, inp.face)) <= FACE_RAD:
			return Phase.DOCKED
		return Phase.TURN
	var want_speed := minf(d.dock_speed, sqrt(2.0 * d.brake * EASE * dist))
	var want := to / maxf(dist, 0.001) * want_speed
	var need := want - s.vel
	if need.dot(to) <= 0.0 or need.length() < 6.0:
		return Phase.FLY                         # fast enough that way already: the boosters brake it
	inp.aim = need.normalized()
	inp.throttle = clampf(want_speed / maxf(d.top, 1.0), 0.05, 1.0)
	return Phase.FLY
