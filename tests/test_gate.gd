extends "res://tests/suite.gd"
## The hardness ladder: every laser has ground it stops at; only legendary cuts everything.

const DEPTHS: PackedInt32Array = [175, 220, 270]
const HARD := WorldGen.Tile.HARD_ROCK


func test_tile_type_alone() -> void:
	eq(Gate.tier(1, WorldGen.Tile.DIRT, 300, DEPTHS, -1), 1, "dirt is tier 1 at any depth")
	eq(Gate.tier(1, WorldGen.Tile.ROCK, 300, DEPTHS, -1), 1, "so is rock")
	eq(Gate.tier(99, WorldGen.Tile.BEDROCK, 330, DEPTHS, 4), 99, "nothing cuts bedrock")


func test_depth_bands() -> void:
	eq(Gate.tier(2, HARD, 140, DEPTHS, -1), 2, "upper hard rock wants green")
	eq(Gate.tier(2, HARD, 174, DEPTHS, -1), 2, "right down to the first line")
	eq(Gate.tier(2, HARD, 175, DEPTHS, -1), 3, "then blue")
	eq(Gate.tier(2, HARD, 220, DEPTHS, -1), 4, "then purple")
	eq(Gate.tier(2, HARD, 270, DEPTHS, -1), 5, "then only legendary")
	eq(Gate.tier(3, WorldGen.Tile.CRYSTAL, 255, DEPTHS, -1), 4, "crystal follows its band")
	eq(Gate.tier(3, WorldGen.Tile.CRYSTAL, 100, DEPTHS, -1), 3, "and is never below blue")
	eq(Gate.tier(2, HARD, 300, PackedInt32Array(), -1), 2, "no bands: the tile type decides")


func test_parts_are_locked() -> void:
	var dirt := WorldGen.Tile.DIRT
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.COMMON), 1, "a grey part comes out with any laser")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.UNCOMMON), 1, "so does a green one")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.RARE), 2, "a blue part wants a green laser")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.EPIC), 4, "a purple part wants the purple laser")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.LEGENDARY), 5, "an orange part wants an orange one")
	eq(Gate.tier(2, HARD, 280, DEPTHS, Rarity.COMMON), 5, "the ground's own tier still counts when it is higher")


## The ladder (Joey, 2026-11-19): a green laser frees blue parts; purple and orange parts
## wait for the laser of their own colour, and a blue laser frees neither. The placed
## lasers' own locks are what keep it from being a dead end (test_placed_finds.gd).
func test_each_laser_opens_what_it_should() -> void:
	var tier := SuitStats.LASER_TIER
	check(tier[Rarity.COMMON] < Gate.PART_TIER[Rarity.RARE], "a grey laser cannot free a blue part")
	check(tier[Rarity.UNCOMMON] >= Gate.PART_TIER[Rarity.RARE], "a green laser can")
	check(tier[Rarity.RARE] < Gate.PART_TIER[Rarity.EPIC], "a blue laser cannot free a purple part")
	check(tier[Rarity.EPIC] >= Gate.PART_TIER[Rarity.EPIC], "the purple laser can")
	check(tier[Rarity.EPIC] < Gate.PART_TIER[Rarity.LEGENDARY], "but not an orange one")
	check(tier[Rarity.LEGENDARY] >= Gate.PART_TIER[Rarity.LEGENDARY], "which the orange laser frees")
	for i in DEPTHS.size() + 1:
		var band_tier := 2 + i
		eq(SuitStats.rarity_for_tier(band_tier), Rarity.UNCOMMON + i, "band %d wants its own colour" % i)
	check(SuitStats.LASER_TIER[Rarity.LEGENDARY] > SuitStats.LASER_TIER[Rarity.EPIC], "legendary cuts what purple cannot")
