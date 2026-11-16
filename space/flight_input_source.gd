class_name FlightInputSource extends Node
## Fills a FlightInput from Input Map actions once per physics tick, before the ship flies
## (negative physics priority), the same pattern as LocalInputSource on foot.
## Keyboard so far: A / D turn, W raises the throttle, S lowers it, X cuts it. The throttle
## stays where it is left.

const THROTTLE_RATE := 1.5     # per second while W or S is held: zero to full in two thirds of a second

var input: FlightInput
var enabled: bool = true


func _init() -> void:
	process_physics_priority = -100


func _physics_process(delta: float) -> void:
	if input == null or not enabled:
		return
	input.turn = Input.get_axis(&"move_left", &"move_right")
	var throttle := input.throttle + Input.get_axis(&"throttle_down", &"throttle_up") * THROTTLE_RATE * delta
	if Input.is_action_pressed(&"throttle_cut"):
		throttle = 0.0
	input.throttle = clampf(throttle, 0.0, 1.0)
