extends CanvasLayer
## On-screen controls for the launch toy (tech spec M2 section 7): a turn stick for the left
## thumb (the engine's VirtualJoystick, sending the same move_left / move_right actions the
## keyboard and gamepad do), a throttle slider at the right edge, and a button for the planet
## view. Sizes are in millimetres. Hidden when there is no touchscreen or a gamepad is
## connected, like the digging game's touch layer.

signal planet_view_pressed

const SLIDER_MM := Vector2(11.0, 42.0)
const SLIDER_INSET_MM := Vector2(7.0, 9.0)     # from the right edge and the bottom, inside the safe area
const BUTTON_GAP := 4.0                        # px between the slider and the button over it

@onready var _stick: VirtualJoystick = $Root/TurnStick
@onready var _slider: ThrottleSlider = $Root/Throttle
@onready var _planet: Button = $Root/Planet

## The ship's controls. Set by the scene.
var input: FlightInput:
	set(v):
		input = v
		if is_node_ready():
			_slider.input = v


func _ready() -> void:
	_stick.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
	_stick.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	_stick.action_left = &"move_left"
	_stick.action_right = &"move_right"
	_stick.action_up = &"move_up"          # unused in flight; the joystick will not take an empty name
	_stick.action_down = &"move_down"
	for state: String in ["normal", "pressed"]:
		_stick.add_theme_stylebox_override(state + "_joystick", _ring_style(false))
		_stick.add_theme_stylebox_override(state + "_tip", _ring_style(state == "pressed"))
	_slider.input = input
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
	_stick.anchor_right = t.stick_zone
	_stick.joystick_size = t.joystick_mm * mm
	_stick.tip_size = t.joystick_mm * mm * 0.5
	_stick.deadzone_ratio = t.move_deadzone
	var view := get_viewport().get_visible_rect().size
	# Inside the display's safe area on the right and at the bottom (notch, home indicator).
	var inset := Vector2.ZERO
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var window := DisplayServer.window_get_size()
		inset = Vector2(maxf(window.x - safe.end.x, 0.0), maxf(window.y - safe.end.y, 0.0)) / Game.pixel_scale
	_slider.size = SLIDER_MM * mm
	_slider.position = view - inset - SLIDER_INSET_MM * mm - Vector2(_slider.size.x, _slider.size.y)
	_planet.size = Vector2.ZERO
	_planet.position = Vector2(_slider.position.x + _slider.size.x - _planet.size.x, _slider.position.y - _planet.size.y - BUTTON_GAP - 4.0)


func _on_joy_changed(_device: int, _connected: bool) -> void:
	_refresh_visible()


func _refresh_visible() -> void:
	var touch := DisplayServer.is_touchscreen_available() or Game.t.debug_touch_on_desktop
	visible = touch and Input.get_connected_joypads().is_empty()
	# A hidden CanvasLayer still receives input: switch the stick off as well.
	_stick.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	$Root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ring_style(filled: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Game.t.color_line, 0.3 if filled else 0.0)
	sb.border_color = Game.t.color_line
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1024)
	sb.anti_aliasing = false
	return sb
