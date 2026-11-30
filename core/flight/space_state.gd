class_name SpaceState extends RefCounted
## Everything that moves about a ship in space. `pos` is the ship's middle, in the space
## world's own pixels.

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var heading: float = -PI / 2.0    # radians; the way the nose points (Vector2.from_angle). Up the screen to begin
var fuel: float = 0.0
var docked: bool = false          # at rest beside a rock, put there by the docking assist; any push of the engines undocks
var bump: float = 0.0             # set for the one step in which the ship struck something fixed: how fast, px/s
var bump_n := Vector2.ZERO        # and which way it was thrown back (a unit vector), that step
## A crash (SpaceFlightDef.crash_speed or harder): the ship is thrown off spinning and for
## `tumble` seconds nothing flies it; `tumbled` is how long that crash's tumble is in all.
var crashed: bool = false         # set for the one step in which a blow was a crash
var tumble: float = 0.0
var tumbled: float = 0.0
var spin: float = 0.0             # rad/s, while it tumbles and as it rights itself


func copy() -> SpaceState:
	var s := SpaceState.new()
	s.pos = pos
	s.vel = vel
	s.heading = heading
	s.fuel = fuel
	s.docked = docked
	s.bump = bump
	s.bump_n = bump_n
	s.crashed = crashed
	s.tumble = tumble
	s.tumbled = tumbled
	s.spin = spin
	return s
