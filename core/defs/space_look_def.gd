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


## The counts in a fixed order: part of space's fingerprint.
func counts() -> PackedInt32Array:
	return [islands, small_rocks, rocks, giants, junk, derelicts, ship_pieces, canisters, loose, roundi(belt * 1000.0)]
