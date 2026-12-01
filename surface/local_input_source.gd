class_name LocalInputSource extends Node
## Fills a PlayerInput from Input Map actions once per physics tick. Touch sticks, keyboard
## and gamepad all arrive as the same actions, so this is the only code path.
## Runs before gameplay nodes (negative physics priority).

var input: PlayerInput
var enabled: bool = true
## Keyboard debug: while the left mouse button is held, aim from this node toward the cursor.
## Left null on touch devices, where touches would otherwise count as mouse clicks.
var mouse_aim_origin: Node2D
## Touch: pushing the move stick up past Tunables.stick_jump_threshold is the jump button
## (press to jump, keep holding for the jetpack). Off for gamepad and keyboard.
var stick_jump: bool = false

## Where nothing falls (space) the move stick is the way he flies, any way: no small push
## sideways is made a full one (a diagonal would bend), and pushing it up is no jump.
var adrift: bool = false

var _stick_up: bool = false


func _init() -> void:
	process_physics_priority = -100


func _physics_process(_delta: float) -> void:
	if input == null:
		return
	if not enabled:
		input.clear()
		_stick_up = false
		return
	input.move = Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"move_up", &"move_down"))
	input.aim = Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	if touch_sticks() and not adrift:                # a thumb on glass: a small push sideways is a full run (up and down keep their own thresholds)
		input.move.x = InputCurve.full_early(input.move.x, Game.t.move_full_at)
	if mouse_aim_origin != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Game.pointer_over_ui:
		input.aim = (mouse_aim_origin.get_global_mouse_position() - mouse_aim_origin.global_position).normalized()
	var was_up := _stick_up
	# Hysteresis: release a little below the press point so a thumb resting on the edge does not chatter.
	var need := Game.t.stick_jump_threshold * (Game.t.stick_jump_release if was_up else 1.0)
	_stick_up = stick_jump and not adrift and -input.move.y >= need
	input.jump_pressed = Input.is_action_just_pressed(&"jump") or (_stick_up and not was_up)
	input.jump_held = Input.is_action_pressed(&"jump") or _stick_up
	input.interact_pressed = Input.is_action_just_pressed(&"interact")


## True while the on-screen sticks are what moves him (ui/touch_layer.gd shows them then).
static func touch_sticks() -> bool:
	return (DisplayServer.is_touchscreen_available() or Game.t.debug_touch_on_desktop) and Input.get_connected_joypads().is_empty()
