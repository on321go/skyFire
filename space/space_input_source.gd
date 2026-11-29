class_name SpaceInputSource extends Node
## Fills a SpaceInput from Input Map actions once per physics tick, before the ship flies
## (negative physics priority), as FlightInputSource does over the planet.
## One stick (SpaceFlightDef.one_stick, the default): the touch screen's left stick, WASD
## or a gamepad's left stick is the way to go, and how far it is pushed is the speed; let
## go, the ship stops. Two sticks: that stick only points the nose, and the right stick
## pushed up (W, or the gamepad's trigger) is the engines, for as long as it is held.

const DEAD := 0.15                # a stick pushed less than this is not pushed

var input: SpaceInput
var def: SpaceFlightDef           # where the switches live (the tuning panel edits them). Set by the scene
var enabled: bool = true
## An autopilot (the docking assist): while this is set it fills the input each tick in
## the player's place. Any push of the player's takes the ship back at once.
var autopilot := Callable()
signal taken_back


func _init() -> void:
	process_physics_priority = -100


func _physics_process(_delta: float) -> void:
	if input == null or def == null or not enabled:
		return
	if autopilot.is_valid():
		if pushed():
			autopilot = Callable()
			taken_back.emit()
		else:
			autopilot.call(input)
			return
	input.has_face = false
	input.brake = def.stop_assist
	var stick := _stick()
	var far := stick.length()
	input.aim = stick / far if far > DEAD else Vector2.ZERO
	if def.one_stick:
		input.throttle = clampf(inverse_lerp(DEAD, 0.95, far), 0.0, 1.0)
	else:
		input.throttle = clampf(maxf(Input.get_action_strength(&"throttle_up"), Input.get_action_strength(&"throttle")), 0.0, 1.0)


## The way the player points: the touch stick, or the keys and the gamepad's stick.
func _stick() -> Vector2:
	var v := Input.get_vector(&"nose_left", &"nose_right", &"nose_up", &"nose_down") \
			+ Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	return v.limit_length(1.0)


## True if the player is pushing anything that flies the ship.
func pushed() -> bool:
	return _stick().length() > DEAD or Input.get_action_strength(&"throttle") > 0.0 \
			or (def != null and not def.one_stick and Input.get_action_strength(&"throttle_up") > 0.0)
