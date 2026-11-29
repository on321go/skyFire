class_name SpaceInput extends RefCounted
## One ship's controls in space for one physics tick. The model reads this, never the
## Input singleton (the same rule as FlightInput and PlayerInput).

## Point the nose this way, as the player sees it (x right, y down). Zero: not pointing.
var aim := Vector2.ZERO
## 0 to 1: how hard the engines push along the nose, and so how fast the ship goes.
var throttle: float = 0.0
## The boosters bring the ship to rest while the engines are off (the stop assist, or an autopilot's asking).
var brake: bool = true
## With nothing pointed at: turn the nose to `face` (the docking assist setting the ship feet to the rock).
var has_face: bool = false
var face: float = 0.0
