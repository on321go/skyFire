class_name SpaceDef extends Resource
## Space's own numbers (tech spec M6 sections 4 and 5): the grid of zones and what is
## made in them. One is carried by the space world's PlanetDef (`PlanetDef.space`).
##
## The field is the box round every cell, its north-west corner at tile (0, 0); a zone is
## a cell. The grid is data: a later planet brings cells of its own.
## **Everything here but `fade_tiles` is part of the generation of space.**

@export var zone_chunks: int = 34         # a zone is 1,088 tiles a side (Joey, 2026-11-29: flown at this size)
@export var cells: Array[SpaceCellDef] = []
@export var barrier_tiles: int = 3        # the wall of light round the field is this thick; nothing lies in it
@export var fade_tiles: int = 64          # backgrounds fade one into the next over this far before a border. Drawing only
@export var lane_tiles: int = 12          # a clear lane is at least this wide
@export var planet_clear_tiles: int = 45  # nothing fixed lies this near a planet's air
@export var apart_tiles: int = 4          # open space kept between any two bodies

@export_group("Sizes, tiles across: least, most")
@export var small_size := Vector2i(3, 8)
@export var rock_size := Vector2i(10, 30)
@export var giant_size := Vector2i(80, 200)
@export var junk_size := Vector2i(2, 12)
@export var piece_size := Vector2i(14, 22)      # the lump of rock a ship piece lies in
@export var derelict_box := Vector2i(30, 12)    # the room kept for a derelict's hull until step 12 puts one there

@export_group("Small rocks")
@export var cluster_size := Vector2i(3, 7)      # small rocks to a cluster
@export var cluster_spread: float = 22.0        # tiles from a cluster's middle to its furthest rock

@export_group("The belt")
@export var belt_half: float = 0.15             # the band's half width, as a share of a zone's side

@export_group("Inside a giant")
@export var core_depth: float = 24.0            # tiles in from the skin where the hard core begins
@export var cave_skin: float = 10.0             # caves are at their fullest from this deep; nearer the skin only the widest break out

@export_group("Loose things")
@export var loose_radius := Vector2(10.0, 42.0) # px
@export var loose_speed: float = 28.0           # px/s at most, to begin with


func zone_tiles() -> int:
	return zone_chunks * WorldCoords.CHUNK_TILES


## How many columns and rows of cells the grid has.
func grid() -> Vector2i:
	var most := Vector2i.ZERO
	for c in cells:
		most = most.max(c.at + Vector2i.ONE)
	return most


## The field's size in tiles.
func field_tiles() -> Vector2i:
	return grid() * zone_tiles()


## The zone (an index into `cells`) at a place in the grid, or -1 where there is none.
func zone_at(col: int, row: int) -> int:
	for i in cells.size():
		if cells[i].at.x == col and cells[i].at.y == row:
			return i
	return -1


## The zone that holds a planet, or -1.
func zone_of_planet(planet: StringName) -> int:
	for i in cells.size():
		if cells[i].planet == planet:
			return i
	return -1


## Every number that shapes the field, in a fixed order: part of space's fingerprint.
func dials() -> Array:
	var out := [zone_chunks, barrier_tiles, lane_tiles, planet_clear_tiles, apart_tiles, small_size, rock_size, giant_size, junk_size,
		piece_size, derelict_box, cluster_size, cluster_spread, belt_half, core_depth, cave_skin]
	for c in cells:
		out.append([c.at, String(c.look.id), c.look.counts(), String(c.planet), c.disc_tiles, c.air_tiles])
	return out
