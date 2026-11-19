class_name Gate
## The hardness ladder (Joey, 2026-11-18): every colour of laser has ground it cannot cut,
## and only legendary cuts everything, so each laser is the key to the next level of parts.
## A tile's tier is the highest of three things:
##   1. its tile type's own tier (TileDef.min_laser_tier): hard rock 2, crystal 3;
##   2. how deep it is, for hard rock and crystal: below each of PlanetDef.gate_depths the
##      ground needs the next laser up (blue, then purple, then orange only);
##   3. the part buried in it, wherever it lies. A blue part needs a green laser. A purple
##      part needs the purple laser and an orange part an orange one (Joey, 2026-11-19:
##      purple arrives with the purple laser, which is placed; until then it was one colour
##      down all the way). Grey and green parts come out with any laser. A placed find
##      carries its own lock instead (PlacedFind.lock_tier), or the purple laser would
##      need itself.
## Laser tiers are SuitStats.LASER_TIER: grey 1, green 2, blue 3, purple 4, orange 5.

const UNBREAKABLE := 99
const FIRST_DEPTH_TIER := 3       # below gate_depths[0] hard ground is tier 3, below [1] tier 4, ...
## The tier of the ground a part of each rarity is locked in.
const PART_TIER: PackedInt32Array = [1, 1, 2, 4, 5]


## `part_rarity` is -1 when nothing is buried in the tile.
static func tier(def_tier: int, tile_id: int, row: int, gate_depths: PackedInt32Array, part_rarity: int) -> int:
	if def_tier >= UNBREAKABLE:
		return def_tier
	var t := def_tier
	if tile_id == WorldGen.Tile.HARD_ROCK or tile_id == WorldGen.Tile.CRYSTAL:
		for i in gate_depths.size():
			if row >= gate_depths[i]:
				t = maxi(t, FIRST_DEPTH_TIER + i)
	if part_rarity >= 0:
		t = maxi(t, PART_TIER[clampi(part_rarity, 0, Rarity.COUNT - 1)])
	return t
