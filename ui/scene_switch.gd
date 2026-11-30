class_name SceneSwitch extends CanvasLayer
## A small button in the bottom-left corner that swaps between the digging game and a
## toy (the launch toy; from milestone 6 the space-flight toy too, beside it) (Joey, 2026-11-16: the editor's run-this-scene key was not a usable way in).
## Each scene has one, pointing at the other. The digging game is saved before it is left.
## Stands in for the tuning panel's "Launch toy" button of tech spec M2 step 10.

const FONT_SIZE := 8
const MARGIN := 3.0

@export_file("*.tscn") var target_scene: String
@export var label: String = ""
## How far right of the corner this button stands, px: a second button beside the first (SPACE TOY beside LAUNCH TOY).
@export var shift: float = 0.0

## Set: the scene is of another world (tech spec M6 section 3), and the button goes there
## by Save.go_to_world. The way into space and back until the join is built (step 6).
@export var world: StringName = &""

var _button := Button.new()


func _ready() -> void:
	layer = 15                                   # over the touch sticks, under the tuning panel
	_button.text = label
	_button.focus_mode = Control.FOCUS_NONE      # Space and Enter stay with the game
	_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	dress(_button)
	_button.pressed.connect(_on_pressed)
	add_child(_button)
	Game.scale_changed.connect(_place)
	_button.resized.connect(_place)
	_place()


## The game's plain button look: blueprint outline, white text. Shared with the launch toy.
static func dress(button: Button) -> void:
	var t := Game.t
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	button.add_theme_color_override(&"font_color", t.color_astronaut)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(t.color_dim if state != &"normal" else t.color_bg, 0.9)
		box.border_color = t.color_line
		box.set_border_width_all(1)
		box.set_content_margin_all(3.0)
		button.add_theme_stylebox_override(state, box)


## Bottom-left, inside the display's safe area (rounded corners, home indicator).
func _place() -> void:
	var view := get_viewport().get_visible_rect().size
	var inset := Vector2(Game.safe_inset().x, 0.0)
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		inset.y = maxf(DisplayServer.window_get_size().y - safe.end.y, 0.0) / Game.pixel_scale
	_button.position = Vector2(inset.x + MARGIN + shift, view.y - inset.y - MARGIN - _button.size.y)


func _on_pressed() -> void:
	if target_scene.ends_with("launch_toy.tscn") and not Game.flight.is_empty():
		return                                       # a built ship is lifting off or coming down here: the test ship waits
	Save.save_now()                              # does nothing unless a dig scene with players is running
	Game.fly_built = false                       # this button's flight is the toy's own test ship
	if world != &"":
		Save.go_to_world(world, target_scene)
		return
	get_tree().change_scene_to_file.call_deferred(target_scene)
