class_name FlightInputSource extends Node
## Fills a FlightInput from Input Map actions once per physics tick, before the ship flies
## (negative physics priority), the same pattern as LocalInputSource on foot.
## Keyboard: A / D turn, W raises the throttle, S lowers it, X cuts it; the throttle stays
## where it is left. Gamepad: left stick turns, the right trigger is the throttle while it is
## held. Touch: the turn stick arrives as the same actions; the throttle slider
## (ThrottleSlider) writes the throttle itself.

const THROTTLE_RATE := 1.5     # per second while W or S is held: zero to full in two thirds of a second

var input: FlightInput
var enabled: bool = true

var _on_trigger: bool = false      # the gamepad's trigger had the throttle last tick


func _init() -> void:
	process_physics_priority = -100


func _physics_process(delta: float) -> void:
	if input == null or not enabled:
		return
	input.turn = Input.get_axis(&"move_left", &"move_right")
	var throttle := input.throttle + Input.get_axis(&"throttle_down", &"throttle_up") * THROTTLE_RATE * delta
	if Input.is_action_pressed(&"throttle_cut"):
		throttle = 0.0
	var trigger := Input.get_action_strength(&"throttle")
	if trigger > 0.0 or _on_trigger:               # the trigger is hold-to-thrust: letting go is engines off
		throttle = trigger
	_on_trigger = trigger > 0.0
	input.throttle = clampf(throttle, 0.0, 1.0)
