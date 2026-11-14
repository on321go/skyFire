extends CanvasLayer
## HUD (tech spec section 8): one energy bar top-left; under it the count of ship parts dug
## out with the detector's signal bars beside it, and, next to a part that still needs
## digging, its name and how far along it is; the seed in debug builds.
## Follows one player id; listens to Events and never polls the astronaut.

const BAR_SIZE := Vector2(48.0, 6.0)
const MARGIN := 4.0

var player_id: int = 0

const SIGNAL_BARS := 5          # must match Salvage.SIGNAL_BARS
const SIGNAL_AT := Vector2(70.0, 3.0)    # from the top-left of the parts line: just right of "SHIP PARTS 0/3"
const PARTS_FLASH_S := 2.0      # the count turns white this long after a part is dug out

var _fraction: float = 1.0
var _flash: Tween
var _done: int = 0
var _total: int = 0
var _bars: int = 0              # detector signal, 0 to SIGNAL_BARS; -1 hides it (no parts left)
var _beside := ""               # "NOSE 45%" while next to a part that is not dug out yet

@onready var _bar: Control = $Bar
@onready var _seed: Label = $Seed
@onready var _parts: Label = $Parts
@onready var _signal: Control = $Signal


func _ready() -> void:
	Events.energy_changed.connect(_on_energy_changed)
	Game.scale_changed.connect(_layout)
	Events.section_uncovered.connect(_on_section_uncovered)
	Events.section_progress.connect(_on_section_progress)
	Events.section_signal.connect(_on_section_signal)
	_signal.draw.connect(_draw_signal)
	_bar.draw.connect(_draw_bar)
	_parts.add_theme_color_override(&"font_color", Game.t.color_line)
	_total = Game.edits.sampler.structures.placements.size() - 1     # every section but the base
	_show_parts()
	_seed.visible = OS.is_debug_build()
	_seed.text = "seed %d" % Game.world_seed
	_seed.add_theme_color_override(&"font_color", Game.t.color_dim.lightened(0.3))
	_layout()


func _layout() -> void:
	var at := Game.safe_inset() + Vector2(MARGIN, MARGIN)
	_bar.position = at
	_bar.size = BAR_SIZE
	_seed.position = at + Vector2(BAR_SIZE.x + 4.0, -3.0)
	_parts.position = at + Vector2(0.0, BAR_SIZE.y - 1.0)
	_signal.position = _parts.position + SIGNAL_AT


func _show_parts() -> void:
	_parts.text = "SHIP PARTS %d/%d" % [_done, _total]
	if _beside != "":
		_parts.text += "\n" + _beside


func _on_section_progress(player: int, id: StringName, progress: float) -> void:
	if player != player_id:
		return
	_beside = "" if id == &"" else "%s %d%%" % [String(id).to_upper(), floori(progress * 100.0)]
	_show_parts()


func _on_section_signal(player: int, bars: int) -> void:
	if player != player_id:
		return
	_bars = bars
	_signal.queue_redraw()


## Five rising bars, like a phone's: lit ones in line colour, the rest dim.
func _draw_signal() -> void:
	if _bars < 0:
		return
	for i in SIGNAL_BARS:
		var h := 2.0 + i
		_signal.draw_rect(Rect2(i * 3.0, 6.0 - h, 2.0, h), Game.t.color_line if i < _bars else Game.t.color_dim)


func _on_section_uncovered(_id: StringName, done: int, total: int) -> void:
	_done = done
	_total = total
	_show_parts()
	if _flash != null:
		_flash.kill()
	_parts.add_theme_color_override(&"font_color", Game.t.color_astronaut)
	_flash = create_tween()
	_flash.tween_interval(PARTS_FLASH_S)
	_flash.tween_callback(_parts.add_theme_color_override.bind(&"font_color", Game.t.color_line))


func _on_energy_changed(player: int, value: float) -> void:
	if player != player_id:
		return
	_fraction = value / Game.t.energy_max
	_bar.queue_redraw()


func _draw_bar() -> void:
	var line := Game.t.color_line
	_bar.draw_rect(Rect2(Vector2(0.5, 0.5), BAR_SIZE - Vector2.ONE), line, false, 1.0)
	var inner := BAR_SIZE - Vector2(4.0, 4.0)
	var low := _fraction <= Game.t.energy_low
	_bar.draw_rect(Rect2(Vector2(2.0, 2.0), Vector2(roundf(inner.x * _fraction), inner.y)), Game.t.color_astronaut if low else line)
