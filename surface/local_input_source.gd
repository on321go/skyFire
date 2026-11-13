class_name LocalInputSource extends Node
## Fills a PlayerInput from Input Map actions once per physics tick. Touch sticks, keyboard
## and gamepad all arrive as the same actions, so this is the only code path.
## Runs before gameplay nodes (negative physics priority).

var input: PlayerInput
var enabled: bool = true
## Keyboard debug: while the left mouse button is held, aim from this node toward the cursor.
## Left null on touch devices, where touches would otherwise count as mouse clicks.
var mouse_aim_origin: Node2D


func _init() -> void:
	process_physics_priority = -100


func _physics_process(_delta: float) -> void:
	if input == null:
		return
	if not enabled:
		input.clear()
		return
	input.move = Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"move_up", &"move_down"))
	input.aim = Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	if mouse_aim_origin != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		input.aim = (mouse_aim_origin.get_global_mouse_position() - mouse_aim_origin.global_position).normalized()
	input.jump_pressed = Input.is_action_just_pressed(&"jump")
	input.jump_held = Input.is_action_pressed(&"jump")
	input.interact_pressed = Input.is_action_just_pressed(&"interact")
