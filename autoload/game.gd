extends Node
## Game: current slot, seed, PlanetDef, Tunables, list of players (tech spec section 3).
## So far: Game.t, Game.planet, Game.world_seed, Game.tile_defs.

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


func _ready() -> void:
	for i in tile_defs.size():
		assert(tile_defs[i].id == i, "tile_defs must be in WorldGen.Tile order")


func tile_def(id: int) -> TileDef:
	return tile_defs[id]
