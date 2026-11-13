extends CanvasLayer
## On-screen controls (tech spec section 8): two engine VirtualJoysticks and a jump button.
## They emit ordinary input actions, so gameplay has one code path for touch, gamepad and
## keyboard. Sizes are in millimetres. Hidden when there is no touchscreen or a gamepad is
## connected.

@onready var _move: VirtualJoystick = $Root/MoveStick
@onready var _aim: VirtualJoystick = $Root/AimStick
@onready var _jump: TouchScreenButton = $Jump


func _ready() -> void:
	_move.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
	_move.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	_move.action_left = &"move_left"
	_move.action_right = &"move_right"
	_move.action_up = &"move_up"       # unused on foot; PlayerInput.move.y is for jetpack steer later
	_move.action_down = &"move_down"
	_aim.joystick_mode = VirtualJoystick.JOYSTICK_FOLLOWING
	_aim.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	_aim.action_left = &"aim_left"
	_aim.action_right = &"aim_right"
	_aim.action_up = &"aim_up"
	_aim.action_down = &"aim_down"
	_jump.action = &"jump"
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
	var view := get_viewport().get_visible_rect().size
	_move.anchor_right = t.stick_zone
	_aim.anchor_left = 1.0 - t.stick_zone
	# The jump button owns the strip above the aim zone.
	var jump_r := t.jump_button_mm * 0.5 * mm
	var jump_at := Vector2(view.x - (t.jump_button_inset_mm + t.jump_button_mm * 0.5) * mm, view.y * t.jump_button_y)
	_aim.anchor_top = minf(0.9, (jump_at.y + jump_r * t.jump_button_hit_scale) / view.y)
	for stick: VirtualJoystick in [_move, _aim]:
		stick.joystick_size = t.joystick_mm * mm
		stick.tip_size = t.joystick_mm * mm * 0.5
	_move.deadzone_ratio = t.move_deadzone
	_aim.deadzone_ratio = t.aim_deadzone
	var d := maxi(4, roundi(jump_r * 2.0))
	_jump.texture_normal = ImageTexture.create_from_image(TouchArtBuilder.ring(d, t.color_line, Color(t.color_line, 0.0)))
	_jump.texture_pressed = ImageTexture.create_from_image(TouchArtBuilder.ring(d, t.color_astronaut, Color(t.color_line, 0.35)))
	var shape := CircleShape2D.new()
	shape.radius = jump_r * t.jump_button_hit_scale
	_jump.shape = shape
	_jump.shape_centered = true
	_jump.position = jump_at - Vector2(d, d) * 0.5


func _on_joy_changed(_device: int, _connected: bool) -> void:
	_refresh_visible()


func _refresh_visible() -> void:
	var touch := DisplayServer.is_touchscreen_available() or Game.t.debug_touch_on_desktop
	visible = touch and Input.get_connected_joypads().is_empty()
	# A hidden CanvasLayer still receives input: switch the controls off as well.
	_move.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	_aim.process_mode = _move.process_mode
	_jump.process_mode = _move.process_mode
	$Root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ring_style(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Game.t.color_line, 0.3 if filled else 0.0)
	sb.border_color = Game.t.color_line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1024)
	sb.anti_aliasing = false
	return sb
