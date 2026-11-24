extends CanvasLayer
## On-screen controls (tech spec section 8): two engine VirtualJoysticks. There is no jump
## button: pushing the move stick up jumps, and holding it up runs the jetpack, which leaves
## the right thumb free to aim while flying (decided 2026-11-13).
## They emit ordinary input actions, so gameplay has one code path for touch, gamepad and
## keyboard. Sizes are in millimetres. Hidden when there is no touchscreen or a gamepad is
## connected.

@onready var _move: VirtualJoystick = $Root/MoveStick
@onready var _aim: VirtualJoystick = $Root/AimStick


func _ready() -> void:
	_move.joystick_mode = VirtualJoystick.JOYSTICK_FOLLOWING      # its ring follows a thumb that slides past its edge, as the aim stick's does: with a ring fixed where the thumb first came down, a thumb that had drifted had to be pushed out again and again to stay at full speed (Joey, 2026-11-24)
	_move.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	_move.action_left = &"move_left"
	_move.action_right = &"move_right"
	_move.action_up = &"move_up"       # up = jump / jetpack (LocalInputSource.stick_jump)
	_move.action_down = &"move_down"
	_aim.joystick_mode = VirtualJoystick.JOYSTICK_FOLLOWING
	_aim.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	_aim.action_left = &"aim_left"
	_aim.action_right = &"aim_right"
	_aim.action_up = &"aim_up"
	_aim.action_down = &"aim_down"
	for stick: VirtualJoystick in [_move, _aim]:
		for state: String in ["normal", "pressed"]:
			stick.add_theme_stylebox_override(state + "_joystick", _ring_style(false))
			stick.add_theme_stylebox_override(state + "_tip", _ring_style(state == "pressed"))
	if Game.t.debug_touch_on_desktop:
		Input.emulate_touch_from_mouse = true
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	Input.joy_connection_changed.connect(_on_joy_changed)
	_layout()
	_refresh_visible()


func _layout() -> void:
	var t := Game.t
	var mm := Game.px_per_mm
	_move.anchor_right = t.stick_zone
	_aim.anchor_left = 1.0 - t.stick_zone
	_aim.anchor_top = 0.0
	for stick: VirtualJoystick in [_move, _aim]:
		stick.joystick_size = t.joystick_mm * mm
		stick.tip_size = t.joystick_mm * mm * 0.5
	_move.deadzone_ratio = t.move_deadzone
	_aim.deadzone_ratio = t.aim_deadzone


func _on_joy_changed(_device: int, _connected: bool) -> void:
	_refresh_visible()


## Set while a full-screen panel (the hub) is open: the sticks go away.
var blocked: bool = false:
	set(value):
		blocked = value
		if is_node_ready():
			_refresh_visible()


func _refresh_visible() -> void:
	var touch := DisplayServer.is_touchscreen_available() or Game.t.debug_touch_on_desktop
	visible = touch and Input.get_connected_joypads().is_empty() and not blocked
	# A hidden CanvasLayer still receives input: switch the controls off as well.
	_move.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	_aim.process_mode = _move.process_mode
	$Root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ring_style(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Game.t.color_line, 0.3 if filled else 0.0)
	sb.border_color = Game.t.color_line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1024)
	sb.anti_aliasing = false
	return sb
