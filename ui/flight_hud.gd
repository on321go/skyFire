extends CanvasLayer
## The launch toy's HUD (tech spec M2 section 7): a fuel bar top-left, where the energy bar
## is on foot; height and speed as two small numbers; and one line of plain words for what
## the ship is doing. The scene sets the values every frame.

const BAR_SIZE := Vector2(48.0, 6.0)
const MARGIN := 4.0
const LOW_FUEL := 0.2

## 0 to 1.
var fuel: float = 1.0
var height: float = 0.0
var speed: float = 0.0
## 0 to 1.
var throttle: float = 0.0
var status := ""
## The destination's line (tech spec M5 section 6): empty with none chosen. `on_course`:
## the ship is coming down in the destination, and the line is bright.
var course := ""
var on_course := false
var _course: Label                 # a second label like the first, with a colour of its own

@onready var _bar: Control = $Bar
@onready var _text: Label = $Text


func _ready() -> void:
	_bar.draw.connect(_draw_bar)
	_text.add_theme_color_override(&"font_color", Game.t.color_line)
	_course = _text.duplicate() as Label
	_course.text = ""
	add_child(_course)
	Game.scale_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var at := Game.safe_inset() + Vector2(MARGIN, MARGIN)
	_bar.position = at
	_bar.size = BAR_SIZE
	_text.position = at + Vector2(0.0, BAR_SIZE.y - 1.0)


## Where the HUD ends, for anything placed under it.
func bottom() -> float:
	return _text.position.y + (40.0 if course != "" else 30.0)


func _process(_delta: float) -> void:
	_bar.queue_redraw()
	_text.text = "FUEL %d%%   THRUST %d%%\nHEIGHT %d   SPEED %d\n%s" % [
		roundi(fuel * 100.0), roundi(throttle * 100.0), roundi(height), roundi(speed), status]
	_course.visible = course != ""
	_course.text = course
	_course.position = _text.position + Vector2(0.0, 30.0)
	_course.add_theme_color_override(&"font_color", Game.t.color_astronaut if on_course else Game.t.color_line)


func _draw_bar() -> void:
	var t := Game.t
	var color := t.color_astronaut if fuel < LOW_FUEL else t.color_line
	_bar.draw_rect(Rect2(Vector2.ZERO, BAR_SIZE), Color(t.color_bg, 0.6))
	_bar.draw_rect(Rect2(1.0, 1.0, (BAR_SIZE.x - 2.0) * clampf(fuel, 0.0, 1.0), BAR_SIZE.y - 2.0), color)
	_bar.draw_rect(Rect2(Vector2.ZERO, BAR_SIZE), color, false, 1.0)
