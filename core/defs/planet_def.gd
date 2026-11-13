class_name PlanetDef extends Resource
## One planet's generation dials. Instances live in data/planets/*.tres.

@export var id: StringName
@export var ring_chunks: int = 38      # 38 * 32 = 1216 tiles around
@export var depth_chunks: int = 10     # 320 tiles down
@export var sky_chunks: int = 2
@export var gravity: float = 900.0     # px/s^2
@export var surface_amp: float = 14.0  # tiles
@export var layer_depths: PackedInt32Array = [40, 140, 260]
@export var cave_threshold: float = 0.32

@export_group("Generation dials")
# Changing any of these changes the generated world, so saved edits no longer line up.
@export var freq_surface: float = 0.012
@export var freq_cave: float = 0.024
@export var freq_ore: float = 0.09
@export var freq_ice: float = 0.06
@export var freq_layer: float = 0.006
@export var cave_min_depth: float = 12.0   # tiles below the local surface before any cave
@export var cave_ease_depth: float = 40.0  # full cave density from here down
@export var cave_y_scale: float = 1.7      # above 1 flattens caverns into walkable galleries
@export var freq_tunnel: float = 0.012
@export var tunnel_width: float = 0.07     # 0 disables; noise band half-width that carves worm tunnels
@export var layer_wobble: float = 9.0      # tiles; how far layer boundaries wander
@export var ice_threshold: float = 0.62
@export var ore_threshold: float = 0.66
@export var crystal_threshold: float = 0.55


func ring_tiles() -> int:
	return ring_chunks * WorldCoords.CHUNK_TILES


func ring_px() -> int:
	return ring_chunks * WorldCoords.CHUNK_PX


func depth_tiles() -> int:
	return depth_chunks * WorldCoords.CHUNK_TILES
