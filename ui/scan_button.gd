class_name ScanButton extends CanvasLayer
## The scanner's button, bottom-right (Joey, 2026-11-18: scanning should be "something
## users want to physically press and activate"). It presses the `interact` action (E on
## the keyboard, X on a gamepad), so it reaches the astronaut the same way every other
## control does. While the scanner runs the button shows the seconds left and a press does
## nothing; when it stops, it is SCAN again.

const MARGIN := 3.0
const BUTTON_MM := Vector2(13.0, 9.0)

var player_id: int = 0

var _button := Button.new()
var _release_in: int = 0


func _ready() -> void:
	layer = 15                                   # over the touch sticks, under the hub and the tuning panel
	_button.focus_mode = Control.FOCUS_NONE
	_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	SceneSwitch.dress(_button)
	_button.text = "SCAN"
	_button.pressed.connect(_on_pressed)
	add_child(_button)
	Game.scale_changed.connect(_place)
	get_viewport().size_changed.connect(_place)
	_place()


func _on_pressed() -> void:
	Input.action_press(&"interact")
	_release_in = 3                              # held for a few ticks so the input source sees it


func _physics_process(_delta: float) -> void:
	if _release_in > 0:
		_release_in -= 1
		if _release_in == 0:
			Input.action_release(&"interact")
	var left := 0.0
	for p in Game.players:
		if p.player_id == player_id:
			left = p.scan_left
	var text := "SCAN" if left <= 0.0 else "%d" % ceili(left)
	if _button.text != text:
		_button.text = text                      # a press while it runs does nothing: the astronaut ignores it


## Bottom-right, inside the display's safe area.
func _place() -> void:
	if not is_inside_tree():                         # (the space scene changes how the screen is drawn as it closes)
		return
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2.ZERO
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		inset = Vector2(maxf(DisplayServer.window_get_size().x - safe.end.x, 0.0), maxf(DisplayServer.window_get_size().y - safe.end.y, 0.0)) / Game.pixel_scale
	_button.custom_minimum_size = BUTTON_MM * Game.px_per_mm
	_button.size = _button.custom_minimum_size
	_button.position = view - inset - Vector2(MARGIN, MARGIN) - _button.size
