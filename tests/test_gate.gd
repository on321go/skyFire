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


func test_parts_are_locked_one_colour_down() -> void:
	var dirt := WorldGen.Tile.DIRT
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.COMMON), 1, "a grey part comes out with any laser")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.UNCOMMON), 1, "so does a green one")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.RARE), 2, "a blue part wants a green laser")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.EPIC), 3, "a purple part wants a blue laser")
	eq(Gate.tier(1, dirt, 10, DEPTHS, Rarity.LEGENDARY), 4, "an orange part wants a purple laser")
	eq(Gate.tier(2, HARD, 280, DEPTHS, Rarity.COMMON), 5, "the ground's own tier still counts when it is higher")


## The ladder has no dead end: each colour of laser can cut free a part of the next colour,
## and never one two colours up.
func test_each_laser_opens_the_next_colour() -> void:
	for r in Rarity.COUNT - 1:
		var mine := SuitStats.LASER_TIER[r]
		check(mine >= Gate.PART_TIER[r + 1], "a %s laser cuts a %s part free" % [Rarity.NAMES[r], Rarity.NAMES[r + 1]])
		if r + 2 < Rarity.COUNT:
			check(mine < Gate.PART_TIER[r + 2], "but not a %s one" % Rarity.NAMES[r + 2])
	for i in DEPTHS.size() + 1:
		var band_tier := 2 + i
		eq(SuitStats.rarity_for_tier(band_tier), Rarity.UNCOMMON + i, "band %d wants its own colour" % i)
	check(SuitStats.LASER_TIER[Rarity.LEGENDARY] > SuitStats.LASER_TIER[Rarity.EPIC], "legendary cuts what purple cannot")
