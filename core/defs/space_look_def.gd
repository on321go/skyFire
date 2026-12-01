class_name SpaceLookDef extends Resource
## One look of space (tech spec M6 sections 4 and 5): what a zone of it is called and how
## many of each thing it holds. Instances live in data/space_looks/*.tres. Its background
## comes with step 5.
##
## The counts are for a zone as it is (1,088 tiles a side): twice the spec's first table,
## which was for 768. **Part of the generation of space:** changing one moves the bodies,
## and what was dug in space no longer lines up.

@export var id: StringName
@export var title: String                 # the zone's name for the player (working names: Joey's to change)

@export_group("How many a zone")
## Islands (Joey, 2026-11-29, after flying the first field: "very little to see and
## explore ... clusters of asteroids around larger asteroids in the middle of the cluster.
## Like mini islands to sail to"): a big rock with rocks and small rocks round it, spread
## through the zone so that none is far from the next (SpaceField). A giant is the heart
## of an island too, a bigger one.
@export var islands: int = 0              # islands with a big rock at the heart
@export var small_rocks: int = 0          # 3 to 8 tiles, in clusters: those between the islands
@export var rocks: int = 0                # 10 to 30: those between the islands
@export var giants: int = 0               # 80 to 200: each the heart of an island
@export var junk: int = 0                 # 2 to 12: scrap
@export var derelicts: int = 0            # a hull
@export var ship_pieces: int = 0          # a part, in a lump of rock
@export var canisters: int = 0            # no tiles: fuel, flown through
@export var loose: int = 0                # no tiles: drifting rocks and debris (section 5b)
## The share of the rocks, small rocks and giants that lie in a band across the zone
## (0: spread evenly). THE BELT's.
@export_range(0.0, 1.0) var belt: float = 0.0

@export_group("What its rocks hold")
## Step 11: a look is told by what it favours (section 4's table). Each changes the tiles
## the generator makes, so each is part of space's fingerprint.
## How much wider (or, below 0, narrower) the veins of ore and the lenses of ice are in a
## rock, a giant's outer part and a ship piece's lump than the planet's own.
@export_range(-0.2, 0.3) var ore_more: float = 0.0
@export_range(-0.2, 0.3) var ice_more: float = 0.0
## Crystal at the heart of an ore vein, where the vein's own number is over this; 0: none
## outside a giant's core. Lower: more of it.
@export_range(0.0, 1.0) var crystal_heart: float = 0.0
## Of six small rocks: how many are ice right through, how many rock flecked with ore,
## how many rock flecked with crystal. The rest are bare rock.
@export_range(0, 6) var small_ice: int = 2
@export_range(0, 6) var small_ore: int = 2
@export_range(0, 6) var small_crystal: int = 0
## How many parts lie in its rocks, against the space table's own rate (1). Not part of
## the fingerprint: it moves no tile.
@export_range(0.0, 3.0) var loot: float = 1.0


## What its rocks hold, in a fixed order: part of space's fingerprint.
func holds() -> PackedInt32Array:
	return [roundi(ore_more * 1000.0), roundi(ice_more * 1000.0), roundi(crystal_heart * 1000.0), small_ice, small_ore, small_crystal]


## The counts in a fixed order: part of space's fingerprint.
func counts() -> PackedInt32Array:
	return [islands, small_rocks, rocks, giants, junk, derelicts, ship_pieces, canisters, loose, roundi(belt * 1000.0)]
