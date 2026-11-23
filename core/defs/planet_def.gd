class_name PlanetDef extends Resource
## One planet's generation dials. Instances live in data/planets/*.tres.

@export var id: StringName
@export var ring_chunks: int = 38      # 38 * 32 = 1216 tiles around
@export var depth_chunks: int = 10     # 320 tiles down
@export var sky_chunks: int = 2
## How many zones the ring is cut into (Zones; tech spec M5 section 2). 0: none, a planet
## as it was before milestone 5. The zones lie on chunk lines: ring_chunks is a whole
## number of zones, and zone 0 is the chunks centred on chunk 0, where the base stands.
## Not part of world generation by itself.
@export var zone_count: int = 0
@export var gravity: float = 900.0     # px/s^2
@export var surface_amp: float = 26.0  # tiles: mountains and valleys
@export var layer_depths: PackedInt32Array = [28, 130, 250]
## The hardness ladder (Gate): rows below which hard rock and crystal need a blue laser, a
## purple one, and then only a legendary one. Above the first, hard rock needs green.
## Not part of world generation: changing these resets no save.
@export var gate_depths: PackedInt32Array = [175, 220, 270]
## The best colour of part this planet's ground holds (Rarity). The home planet stops at
## purple: orange is the reason to go to other worlds. Resets no save.
@export var max_rarity: int = Rarity.LEGENDARY
@export var cave_threshold: float = 0.32

@export_group("Generation dials")
# Changing any of these changes the generated world, so saved edits no longer line up.
@export var freq_surface: float = 0.014
@export var freq_cave: float = 0.024
@export var freq_ore: float = 0.09
@export var freq_ice: float = 0.06
@export var freq_layer: float = 0.006
@export var cave_min_depth: float = 6.0    # tiles below the local surface before any cave
@export var cave_ease_depth: float = 20.0  # full cave density from here down
@export var cave_y_scale: float = 2.2      # above 1 flattens caverns into walkable galleries
@export var freq_tunnel: float = 0.012
@export var tunnel_width: float = 0.07     # 0 disables; noise band half-width that carves worm tunnels
@export var layer_wobble: float = 13.0     # tiles; how far layer boundaries wander
@export var ice_threshold: float = 0.62
@export var ore_threshold: float = 0.66
@export var crystal_threshold: float = 0.55
# Giant caverns: huge open voids deep down, with floating hills left standing inside them.
@export var freq_cavern: float = 0.0065
@export var cavern_threshold: float = 0.27    # lower = more and bigger caverns
@export var cavern_min_depth: float = 36.0    # tiles below the local surface
@export var freq_island: float = 0.034
@export var island_threshold: float = 0.2     # lower = more floating rock inside caverns
# Boulders: rock (with its ore) embedded in the dirt layer, and dirt pockets in the rock.
@export var freq_boulder: float = 0.075
@export var boulder_threshold: float = 0.42
@export var dirt_pocket_threshold: float = 0.6
# Glow crystals: grow on cave and cavern walls. They recharge the suit.
@export var freq_glow: float = 0.1
@export var glow_band: float = 0.07           # how thick the wall shell is where they can grow
@export var glow_threshold: float = 0.3       # lower = more of them


@export_group("Crashed ship")
# The player's ship in four hull sections (Structures). Changing these moves them.
@export var crash_x: int = 14                                # tile column the base section aims for
@export var crash_scan: int = 40                             # it moves up to this far to find gentle ground
@export var crash_apron: int = 12                            # tiles each side of the base that should be gentle too
@export var wreck_dist: PackedInt32Array = [40, 90, 150]     # tiles from the base to the nose, cargo, engines
@export var wreck_jitter: int = 8                            # each distance varies by up to this, by seed
@export var wreck_depth: PackedInt32Array = [-2, 15, 40]     # top of each, in tiles below the local surface


func ring_tiles() -> int:
	return ring_chunks * WorldCoords.CHUNK_TILES


func ring_px() -> int:
	return ring_chunks * WorldCoords.CHUNK_PX


func depth_tiles() -> int:
	return depth_chunks * WorldCoords.CHUNK_TILES


## A zone's width in tiles; 0 with no zones.
func zone_tiles() -> int:
	return ring_tiles() / zone_count if zone_count > 0 else 0


## The column where zone 0 begins: on a chunk line, as many whole chunks west of chunk 0
## as east of it (19 chunks a zone: the nine before chunk 0, chunk 0, the nine after).
func zone_first() -> int:
	if zone_count <= 0:
		return 0
	return -((ring_chunks / zone_count) / 2) * WorldCoords.CHUNK_TILES


## The zone column `x` is in (any lap of the ring); 0 with no zones.
func zone_of(x: int) -> int:
	return Zones.of(float(ring_tiles()), float(zone_first()), float(x), zone_count) if zone_count > 0 else 0


## The column at a zone's middle: where its landing ground is.
func zone_middle(zone: int) -> int:
	return roundi(Zones.middle(float(ring_tiles()), float(zone_first()), zone, zone_count)) if zone_count > 0 else 0
