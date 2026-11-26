class_name CallButton extends CanvasLayer
## The drones' button, over the SCAN button, shown only when there is something to ask of
## them (Drones.button_state). Beside a dug-out section: CALL DRONES, or why not (NEED n
## ORE, OUT OF RANGE). At the fabricator: FABRICATOR, its screen. At the rebuilt ship:
## BUILD, the Constructor. Also C on the keyboard and Y on a gamepad (`call_drones`).

const MARGIN := 3.0
const BUTTON_MM := Vector2(20.0, 9.0)
const SCAN_MM := 9.0              # the SCAN button's height: this one sits over it
const LOOK_TICKS := 6

var player_id: int = 0

var _button := Button.new()
var _do := &""
var _arg: Variant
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
	if drones != null and _do != &"" and drones.press(_do, _arg):
		_button.visible = false
		_do = &""


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"call_drones") and _button.visible and not _button.disabled:
		_on_pressed()
	_tick += 1
	if _tick % LOOK_TICKS != 0:
		return
	var drones := get_node_or_null(^"../Drones") as Drones
	var state := {"show": false, "text": "", "ok": false, "do": &"", "arg": null}
	for p in Game.players:
		if p.player_id == player_id and drones != null:
			state = drones.button_state(p)
	_do = state["do"] if state["show"] else &""
	_arg = state["arg"]
	_button.visible = state["show"]
	_button.disabled = not state["ok"]
	if _button.text != state["text"]:
		_button.text = state["text"]
		if state["do"] == &"teleport":               # for the console, while the pads are being chased (2026-11-26)
			print("[pads] button \"%s\" on zone %s's pad; lit %s" % [String(state["text"]).replace("\n", " / "), state["arg"], Game.lit_pads])
		_place()                                     # two lines and long costs need a bigger button


## Bottom-right, over the SCAN button, inside the display's safe area.
func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2.ZERO
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		inset = Vector2(maxf(DisplayServer.window_get_size().x - safe.end.x, 0.0), maxf(DisplayServer.window_get_size().y - safe.end.y, 0.0)) / Game.pixel_scale
	_button.custom_minimum_size = BUTTON_MM * Game.px_per_mm
	_button.size = Vector2.ZERO                       # as small as its text and its minimum allow
	_button.size = _button.get_combined_minimum_size()
	_button.position = view - inset - Vector2(MARGIN, MARGIN) - _button.size - Vector2(0.0, SCAN_MM * Game.px_per_mm + MARGIN)
