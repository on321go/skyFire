extends CanvasLayer
## On-screen controls for the launch toy, as Joey set them after flying on the iPhone
## (2026-11-16): two sticks that appear under the thumbs and vanish when let go, and nothing
## else in the way.
##   left:  points the ship. The nose turns to face the way the thumb pushes: up is up,
##          right is right, down is nose down.
##   right: the throttle. Push up to raise it, down to lower it; it stays where it is left.
##          A firm push down cuts the engines at once (FlightInputSource.STICK_CUT).
## Both are the engine's VirtualJoystick, sending ordinary input actions. A small PLANET
## button sits in the top-right corner. Sizes are in millimetres. Hidden when there is no
## touchscreen or a gamepad is connected, like the digging game's touch layer.

signal planet_view_pressed

const BUTTON_INSET := 4.0      # px from the top-right of the safe area

@onready var _nose: VirtualJoystick = $Root/NoseStick
@onready var _throttle: VirtualJoystick = $Root/ThrottleStick
@onready var _planet: Button = $Root/Planet


func _ready() -> void:
	_nose.action_left = &"nose_left"
	_nose.action_right = &"nose_right"
	_nose.action_up = &"nose_up"
	_nose.action_down = &"nose_down"
	_throttle.action_up = &"throttle_up"
	_throttle.action_down = &"throttle_stick_down"   # its own action, so a firm push can cut the engines; S on the keyboard cannot
	_throttle.action_left = &"stick_spare_a"     # sideways does nothing; the joystick will not take an empty name
	_throttle.action_right = &"stick_spare_b"
	for stick: VirtualJoystick in [_nose, _throttle]:
		stick.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
		stick.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
		for state: String in ["normal", "pressed"]:
			stick.add_theme_stylebox_override(state + "_joystick", _ring_style(false))
			stick.add_theme_stylebox_override(state + "_tip", _ring_style(state == "pressed"))
	_planet.text = "PLANET"
	_planet.focus_mode = Control.FOCUS_NONE
	SceneSwitch.dress(_planet)
	_planet.pressed.connect(planet_view_pressed.emit)
	_planet.resized.connect(_layout)
	if Game.t.debug_touch_on_desktop:
		Input.emulate_touch_from_mouse = true
	Game.scale_changed.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	Input.joy_connection_changed.connect(_on_joy_changed)
	_layout()
	_refresh_visible()


func _layout() -> void:
	if not is_inside_tree():
		return
	var t := Game.t
	var mm := Game.px_per_mm
	_nose.anchor_right = t.stick_zone
	_throttle.anchor_left = 1.0 - t.stick_zone
	for stick: VirtualJoystick in [_nose, _throttle]:
		stick.joystick_size = t.joystick_mm * mm
		stick.tip_size = t.joystick_mm * mm * 0.5
		stick.deadzone_ratio = t.move_deadzone
	# Top-right, inside the display's safe area (notch, rounded corners).
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2(0.0, Game.safe_inset().y)
	if OS.has_feature("mobile"):
		inset.x = maxf(DisplayServer.window_get_size().x - DisplayServer.get_display_safe_area().end.x, 0.0) / Game.pixel_scale
	_planet.size = Vector2.ZERO
	_planet.position = Vector2(view.x - inset.x - BUTTON_INSET - _planet.size.x, inset.y + BUTTON_INSET)


func _on_joy_changed(_device: int, _connected: bool) -> void:
	_refresh_visible()


## Set while something else has the thumbs (space: the astronaut is out of the ship, and
## the digging game's sticks are up): these go away.
var blocked: bool = false:
	set(value):
		blocked = value
		if is_node_ready():
			_refresh_visible()


func _refresh_visible() -> void:
	var touch := DisplayServer.is_touchscreen_available() or Game.t.debug_touch_on_desktop
	visible = touch and Input.get_connected_joypads().is_empty() and not blocked
	# A hidden CanvasLayer still receives input: switch the sticks off as well.
	_nose.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	_throttle.process_mode = _nose.process_mode
	$Root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ring_style(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Game.t.color_line, 0.3 if filled else 0.0)
	sb.border_color = Game.t.color_line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1024)
	sb.anti_aliasing = false
	return sb
