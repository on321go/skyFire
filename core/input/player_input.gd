class_name PlayerInput extends RefCounted
## One player's input for one physics tick. Gameplay reads this, never the Input singleton.
## A source (LocalInputSource now, RemoteInputSource in co-op) fills it before the tick.

var move: Vector2        # x used on foot; both axes for jetpack steer later
var aim: Vector2         # zero when not aiming; length is stick deflection
var jump_pressed: bool   # true for exactly one tick
var jump_held: bool
var interact_pressed: bool


func firing(threshold: float) -> bool:
	return aim.length() >= threshold


func clear() -> void:
	move = Vector2.ZERO
	aim = Vector2.ZERO
	jump_pressed = false
	jump_held = false
	interact_pressed = false
