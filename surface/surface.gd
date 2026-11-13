extends Node2D
## The on-foot world scene. Step 5: chunk streaming under a free-fly debug camera.

const STATS_WINDOW_S := 2.0

@onready var _chunks: ChunkManager = $ChunkManager
@onready var _camera: Camera2D = $DebugCamera
@onready var _stats: Label = $DebugLayer/Stats

var _worst_ms: float = 0.0
var _shown_worst_ms: float = 0.0
var _window_s: float = 0.0


func _ready() -> void:
	var sampler := WorldGen.Sampler.new(Game.planet, Game.world_seed)
	_camera.position = WorldCoords.cell_to_px(Vector2i(0, sampler.surface_y(0)))


func _physics_process(_delta: float) -> void:
	var size := get_viewport_rect().size / _camera.zoom
	_chunks.set_view(Rect2(_camera.position - size * 0.5, size))


func _process(delta: float) -> void:
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_window_s += delta
	if _window_s >= STATS_WINDOW_S:
		_shown_worst_ms = _worst_ms
		_worst_ms = 0.0
		_window_s = 0.0
	var cell := WorldCoords.px_to_cell(_camera.position)
	_stats.text = "%d fps  worst %.1f ms (%.0fs)\nchunks %d live  %d pending  %d pooled\napply %.2f ms  max %.2f ms\ncell %d, %d  (ring x %d)  seed %d" % [
		Engine.get_frames_per_second(), _shown_worst_ms, STATS_WINDOW_S,
		_chunks.live_count, _chunks.pending_count, _chunks.pool_count,
		_chunks.last_apply_ms, _chunks.max_apply_ms,
		cell.x, cell.y, WorldCoords.wrap_x(cell.x, Game.planet.ring_tiles()), Game.world_seed]
