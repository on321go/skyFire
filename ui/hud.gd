extends CanvasLayer
## HUD (tech spec section 8): one energy bar top-left, and the seed in debug builds.
## Follows one player id; listens to Events.energy_changed and never polls the astronaut.

const BAR_SIZE := Vector2(48.0, 6.0)
const MARGIN := 4.0

var player_id: int = 0

var _fraction: float = 1.0

@onready var _bar: Control = $Bar
@onready var _seed: Label = $Seed


func _ready() -> void:
	Events.energy_changed.connect(_on_energy_changed)
	Game.scale_changed.connect(_layout)
	_bar.draw.connect(_draw_bar)
	_seed.visible = OS.is_debug_build()
	_seed.text = "seed %d" % Game.world_seed
	_seed.add_theme_color_override(&"font_color", Game.t.color_dim.lightened(0.3))
	_layout()


func _layout() -> void:
	var at := Game.safe_inset() + Vector2(MARGIN, MARGIN)
	_bar.position = at
	_bar.size = BAR_SIZE
	_seed.position = at + Vector2(BAR_SIZE.x + 4.0, -3.0)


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
