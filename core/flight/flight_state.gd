class_name FlightState extends RefCounted
## Everything that moves about a ship in flight. The planet's centre is the origin.

enum Impact { NONE, SOFT, TOO_FAST, TIPPED }

var pos := Vector2.ZERO       # from the planet's centre
var vel := Vector2.ZERO
var heading: float = 0.0      # radians; the way the nose points (Vector2.from_angle)
var spin: float = 0.0         # radians per second
var fuel: float = 0.0         # mass units left
var landed: bool = false
var ignition: float = 0.0     # 0 to 1: engines spooling up on the pad before release
var from_space: bool = false  # has been above the air since it last stood on the ground: what it does next in the air is a re-entry
var impact: int = Impact.NONE # set for the one step in which the ship met the ground


func copy() -> FlightState:
	var s := FlightState.new()
	s.pos = pos
	s.vel = vel
	s.heading = heading
	s.spin = spin
	s.fuel = fuel
	s.landed = landed
	s.ignition = ignition
	s.from_space = from_space
	s.impact = impact
	return s
