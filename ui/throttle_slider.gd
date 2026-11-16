class_name ThrottleSlider extends Control
## The launch toy's throttle on a touchscreen (tech spec M2 section 7): a tall slider at the
## right edge that stays where the thumb leaves it. It follows fingers itself, by touch
## index, so it works while another finger is on the turn stick. It writes straight into
## the ship's FlightInput, the same number the keyboard's W and S move, and draws whatever
## that number is, so the two never disagree.

const HIT_GROW := 10.0         # px: touches this far outside the track still count
const CUT_BELOW := 0.06        # letting go this near the bottom is "engines off"

var input: FlightInput

var _finger: int = -1          # the touch index holding the slider, or -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _input(event: InputEvent) -> void:
	if input == null or not is_visible_in_tree():
		return
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed and _finger == -1 and get_global_rect().grow(HIT_GROW).has_point(touch.position):
			_finger = touch.index
			set_from_y(touch.position.y)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _finger:
			_finger = -1
			if input.throttle < CUT_BELOW:
				input.throttle = 0.0
			get_viewport().set_input_as_handled()
		return
	var drag := event as InputEventScreenDrag
	if drag != null and drag.index == _finger:
		set_from_y(drag.position.y)
		get_viewport().set_input_as_handled()


## Sets the throttle from a height on screen: the top of the track is full, the bottom is off.
func set_from_y(y: float) -> void:
	var rect := get_global_rect()
	input.throttle = clampf((rect.end.y - y) / rect.size.y, 0.0, 1.0)


func _draw() -> void:
	if input == null:
		return
	var t := Game.t
	var held := _finger != -1
	var level := clampf(input.throttle, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(t.color_bg, 0.45))
	var fill_h := (size.y - 2.0) * level
	draw_rect(Rect2(1.0, size.y - 1.0 - fill_h, size.x - 2.0, fill_h), Color(t.color_line, 0.55 if held else 0.35))
	draw_rect(Rect2(Vector2.ZERO, size), t.color_line, false, 1.0)
	for i in range(1, 4):                                    # quarter marks
		var y := size.y * i / 4.0
		draw_line(Vector2(0.0, y), Vector2(size.x * 0.3, y), t.color_line, 1.0)
	# the handle
	var hy := clampf(size.y - 1.0 - fill_h, 1.0, size.y - 1.0)
	draw_rect(Rect2(-2.0, hy - 1.5, size.x + 4.0, 3.0), t.color_astronaut)
