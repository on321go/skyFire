extends Node
## Game: current slot, seed, PlanetDef, Tunables, list of players (tech spec section 3).
## So far: Game.t, Game.planet, Game.world_seed, Game.tile_defs, Game.players,
## Game.edits, Game.tile(), Game.set_tile().

var t: Tunables = preload("res://data/tunables.tres")
var planet: PlanetDef = preload("res://data/planets/home.tres")
var world_seed: int = 1   # the spec's Game.seed; `seed` shadows a global function

## Indexed by WorldGen.Tile. Explicit list: res:// directory scans do not survive export.
var tile_defs: Array[TileDef] = [
	preload("res://data/tiles/air.tres"),
	preload("res://data/tiles/dirt.tres"),
	preload("res://data/tiles/rock.tres"),
	preload("res://data/tiles/hard_rock.tres"),
	preload("res://data/tiles/ice.tres"),
	preload("res://data/tiles/ore.tres"),
	preload("res://data/tiles/crystal.tres"),
	preload("res://data/tiles/bedrock.tres"),
]

## Milestone 1 has one entry. Nothing may assume there is exactly one.
var players: Array[Astronaut] = []

var edits: WorldEdits:
	get:
		if edits == null:
			edits = WorldEdits.new(planet, world_seed)
		return edits


func _ready() -> void:
	for i in tile_defs.size():
		assert(tile_defs[i].id == i, "tile_defs must be in WorldGen.Tile order")


func tile_def(id: int) -> TileDef:
	return tile_defs[id]


## Tile id at any cell (x wraps): the edit if there is one, else the generated tile.
func tile(cell: Vector2i) -> int:
	return edits.tile(cell)


func is_solid(cell: Vector2i) -> bool:
	return tile_defs[edits.tile(cell)].solid


## The only way a tile changes. Records the diff and tells everyone (renderer, save,
## later pickups, network, creature AI). Returns the old id.
func set_tile(cell: Vector2i, id: int, by_player: int) -> int:
	var old := edits.set_tile(cell, id)
	if old != id:
		Events.tile_changed.emit(WorldCoords.wrap_cell(cell, planet.ring_tiles()), old, id, by_player)
	return old


## First non-sky row at column x in the generated world (ignores edits).
func surface_y(x: int) -> int:
	return edits.sampler.surface_y(x)
