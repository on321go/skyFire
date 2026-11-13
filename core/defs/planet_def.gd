class_name PlanetDef extends Resource
## One planet's generation dials. Instances live in data/planets/*.tres.

@export var id: StringName
@export var ring_chunks: int = 38      # 38 * 32 = 1216 tiles around
@export var depth_chunks: int = 10     # 320 tiles down
@export var sky_chunks: int = 2
@export var gravity: float = 900.0     # px/s^2
@export var surface_amp: float = 14.0  # tiles
@export var layer_depths: PackedInt32Array = [40, 140, 260]
@export var cave_threshold: float = 0.42


func ring_tiles() -> int:
	return ring_chunks * WorldCoords.CHUNK_TILES


func ring_px() -> int:
	return ring_chunks * WorldCoords.CHUNK_PX


func depth_tiles() -> int:
	return depth_chunks * WorldCoords.CHUNK_TILES
