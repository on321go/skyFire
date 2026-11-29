class_name SpaceState extends RefCounted
## Everything that moves about a ship in space. `pos` is the ship's middle, in the space
## world's own pixels.

var pos := Vector2.ZERO
var vel := Vector2.ZERO
var heading: float = -PI / 2.0    # radians; the way the nose points (Vector2.from_angle). Up the screen to begin
var fuel: float = 0.0
var docked: bool = false          # at rest beside a rock, put there by the docking assist; any push of the engines undocks
var bump: float = 0.0             # set for the one step in which the ship struck something fixed: how fast, px/s


func copy() -> SpaceState:
	var s := SpaceState.new()
	s.pos = pos
	s.vel = vel
	s.heading = heading
	s.fuel = fuel
	s.docked = docked
	s.bump = bump
	return s
