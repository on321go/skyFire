class_name FlightInput extends RefCounted
## One ship's controls for one physics tick. The flight model reads this, never the Input
## singleton (the same rule as PlayerInput on foot).

var turn: float = 0.0          # -1 (anticlockwise) to 1
var throttle: float = 0.0      # 0 to 1
var stabilise: bool = true     # assist: releasing the stick stops the rotation
var land_assist: bool = true   # assist: turns the ship upright when low and descending
