class_name CallButton extends CanvasLayer
## CALL DRONES: over the SCAN button, only while the player stands beside a dug-out
## section the drones could fetch (Drones.call_state). It reads CALL DRONES, or why not:
## NEED n ORE, OUT OF RANGE. Also C on the keyboard and Y on a gamepad (`call_drones`).

const MARGIN := 3.0
const BUTTON_MM := Vector2(20.0, 9.0)
const SCAN_MM := 9.0              # the SCAN button's height: this one sits over it
const LOOK_TICKS := 6

var player_id: int = 0

var _button := Button.new()
var _index := -1
var _tick := 0


func _ready() -> void:
	layer = 15
	if not InputMap.has_action(&"call_drones"):
		InputMap.add_action(&"call_drones")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_C
		InputMap.action_add_event(&"call_drones", key)
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_Y
		InputMap.action_add_event(&"call_drones", pad)
	_button.focus_mode = Control.FOCUS_NONE
	_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	SceneSwitch.dress(_button)
	_button.visible = false
	_button.pressed.connect(_on_pressed)
	add_child(_button)
	Game.scale_changed.connect(_place)
	get_viewport().size_changed.connect(_place)
	_place()


func _on_pressed() -> void:
	var drones := get_node_or_null(^"../Drones") as Drones
	if drones != null and _index >= 0 and drones.call_to(_index):
		_button.visible = false
		_index = -1


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"call_drones") and _button.visible and not _button.disabled:
		_on_pressed()
	_tick += 1
	if _tick % LOOK_TICKS != 0:
		return
	var drones := get_node_or_null(^"../Drones") as Drones
	var state := {"index": -1, "text": "", "ok": false}
	for p in Game.players:
		if p.player_id == player_id and drones != null:
			state = drones.call_state(p)
	_index = state["index"]
	_button.visible = _index >= 0
	_button.disabled = not state["ok"]
	if _button.text != state["text"]:
		_button.text = state["text"]


## Bottom-right, over the SCAN button, inside the display's safe area.
func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2.ZERO
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		inset = Vector2(maxf(DisplayServer.window_get_size().x - safe.end.x, 0.0), maxf(DisplayServer.window_get_size().y - safe.end.y, 0.0)) / Game.pixel_scale
	_button.custom_minimum_size = BUTTON_MM * Game.px_per_mm
	_button.size = _button.custom_minimum_size
	_button.position = view - inset - Vector2(MARGIN, MARGIN) - _button.size - Vector2(0.0, SCAN_MM * Game.px_per_mm + MARGIN)
