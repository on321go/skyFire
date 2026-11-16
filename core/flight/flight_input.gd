class_name FlightInput extends RefCounted
## One ship's controls for one physics tick. The flight model reads this, never the Input
## singleton (the same rule as PlayerInput on foot).

var turn: float = 0.0          # -1 (anticlockwise) to 1
## Point the nose this way: a direction as the player sees it, x to the right along the
## ground, y down (so straight up, away from the planet, is (0, -1)). Zero: not pointing,
## and `turn` steers. The touch stick steers this way: the nose goes where the thumb points.
var aim := Vector2.ZERO
var throttle: float = 0.0      # 0 to 1
var stabilise: bool = true     # assist: releasing the stick stops the rotation
var land_assist: bool = true   # assist: turns the ship upright when low and descending
