extends CanvasLayer
## HUD (tech spec section 8): one energy bar top-left, the count of ship parts found under
## it, and the seed in debug builds.
## Follows one player id; listens to Events and never polls the astronaut.

const BAR_SIZE := Vector2(48.0, 6.0)
const MARGIN := 4.0

var player_id: int = 0

const PARTS_FLASH_S := 2.0      # the count turns white this long after a find

var _fraction: float = 1.0
var _flash: Tween

@onready var _bar: Control = $Bar
@onready var _seed: Label = $Seed
@onready var _parts: Label = $Parts


func _ready() -> void:
	Events.energy_changed.connect(_on_energy_changed)
	Game.scale_changed.connect(_layout)
	Events.section_found.connect(_on_section_found)
	_bar.draw.connect(_draw_bar)
	_parts.add_theme_color_override(&"font_color", Game.t.color_line)
	_show_parts(0, Game.edits.sampler.structures.placements.size() - 1)     # every section but the base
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


func _show_parts(found: int, total: int) -> void:
	_parts.text = "SHIP PARTS %d/%d" % [found, total]


func _on_section_found(_id: StringName, found: int, total: int) -> void:
	_show_parts(found, total)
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
