extends "res://tests/suite.gd"
## Milestone 4, step 2: the placed finds (the laser ladder), and that blue and better
## lasers come from nowhere else.

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 123456]

var _planet := load("res://data/planets/home.tres") as PlanetDef
var _table := load("res://data/loot/loot_table.tres") as LootTable
var _finds := load("res://data/loot/placed_finds.tres") as PlacedFinds


func test_every_world_has_them_where_they_belong() -> void:
	var ring := _planet.ring_tiles()
	for world_seed in SEEDS:
		var sampler := WorldGen.Sampler.new(_planet, world_seed)
		var gen := LootGen.new(_planet, world_seed, sampler, _table, _finds)
		eq(gen.showpieces.size(), _finds.finds.size(), "seed %d has every placed find" % world_seed)
		var base := sampler.structures.find(&"base")
		var home := base.cell.x + base.size.x / 2
		for find in _finds.finds:
			var cell := Vector2i(0, LootGen.NOWHERE)
			for c: Vector2i in gen.showpieces:
				if gen.showpieces[c].same_as(find.item()):
					cell = c
			var what := "seed %d: the %s %s" % [world_seed, Rarity.NAMES[find.rarity], find.type]
			check(cell.y != LootGen.NOWHERE, what + " exists")
			if cell.y == LootGen.NOWHERE:
				continue
			var id := sampler.tile(cell)
			check(id == WorldGen.Tile.DIRT or id == WorldGen.Tile.ROCK, what + " lies in dirt or rock")
			var dist := absi(posmod(cell.x - home + ring / 2, ring) - ring / 2)
			check(dist >= find.near and dist <= find.far, what + " is %d tiles from the base" % dist)
			var down := cell.y - sampler.surface_y(cell.x)
			check(down >= find.shallow and down <= find.deep, what + " is %d tiles down" % down)
			eq(gen.locks.get(cell, 0), find.lock_tier, what + " carries its lock")
			check(find.item().same_as(gen.at(cell)), what + ": at() finds it")
			if find.guarded:
				check(gen.guarded.has(cell), what + " is on the guards' list")
				check(CreaturePosts.guard_post(cell, ring, sampler).y != LootGen.NOWHERE, what + " has open cave for its guard")


func test_same_twice() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 5)
	var a := LootGen.new(_planet, 5, sampler, _table, _finds)
	var b := LootGen.new(_planet, 5, sampler, _table, _finds)
	eq(a.showpieces.keys(), b.showpieces.keys(), "the same cells twice")


func test_nothing_placed_without_a_list() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 1)
	eq(LootGen.new(_planet, 1, sampler, _table).showpieces.size(), 0, "no list, no placed finds")


## The ladder: each placed laser comes out with the laser below it.
func test_locks_form_a_ladder() -> void:
	var worn := 1                        # a bare suit's laser tier
	for find in _finds.finds:
		check(find.lock_tier <= worn, "the %s laser can be cut free with the laser before it" % Rarity.NAMES[find.rarity])
		worn = SuitStats.LASER_TIER[find.rarity]


## No roll, in any layer, is a blue or better laser; grey and green lasers still turn up.
func test_no_rolled_big_laser() -> void:
	var small := 0
	for layer: Array in [[WorldGen.Tile.DIRT, 10], [WorldGen.Tile.ROCK, 60], [WorldGen.Tile.HARD_ROCK, 150], [WorldGen.Tile.HARD_ROCK, 260]]:
		for i in 200000:
			var item := LootGen.roll(_table, 1, Vector2i(i % 1216 + (i / 48640) * 5000, int(layer[1]) + i / 1216 % 40), int(layer[0]))
			if item != null and item.type == &"laser":
				check(item.rarity < Rarity.RARE, "a rolled laser is grey or green")
				small += 1
	check(small > 50, "grey and green lasers still turn up (%d)" % small)


## The same rule for anything else that draws a kind (a popped Lure).
func test_kind_for() -> void:
	var kinds: Dictionary[StringName, int] = {}
	for draw in 5000:
		for rarity in Rarity.COUNT:
			var kind := LootGen.kind_for(draw * 7919, rarity)
			check(LootGen.DROP_TYPES.has(kind), "a real kind")
			if rarity >= Rarity.RARE:
				check(kind != &"laser", "no blue or better laser from a draw")
				kinds[kind] = kinds.get(kind, 0) + 1
	eq(kinds.size(), LootGen.DROP_TYPES.size() - 1, "every other kind turns up at blue and better")


## The home planet's ground holds no orange: its table has none, and a table that did
## would be capped by the planet.
func test_no_orange_on_the_home_planet() -> void:
	eq(_planet.max_rarity, Rarity.EPIC, "the home planet stops at purple")
	eq(_table.mix_hard[Rarity.LEGENDARY] + _table.mix_deep[Rarity.LEGENDARY], 0, "no orange in the table")
	var orange := LootTable.new()
	orange.mix_deep = [0, 0, 0, 0, 100]
	var capped := 0
	for i in 50000:
		var cell := Vector2i(i % 1216, 260 + i / 1216)
		var free := LootGen.roll(orange, 1, cell, WorldGen.Tile.HARD_ROCK)
		var item := LootGen.roll(orange, 1, cell, WorldGen.Tile.HARD_ROCK, _planet.max_rarity)
		if free != null:
			eq(free.rarity, Rarity.LEGENDARY, "the table alone gives orange")
			eq(item.rarity, Rarity.EPIC, "the planet caps it at purple")
			capped += 1
	check(capped > 100, "the sample held parts (%d)" % capped)


## The purple laser is not placed in the ground any more: it is in the loot wreck's hold
## (M4D step 13), which a blue laser opens, as a blue laser cut its tile free.
func test_the_purple_laser_is_in_the_wreck() -> void:
	eq(_finds.finds.size(), 2, "two placed finds: the green and the blue laser")
	for find in _finds.finds:
		check(find.type == &"laser" and find.rarity < Rarity.EPIC, "neither is purple")
	for world_seed in SEEDS:
		var hold := WreckHold.contents(world_seed, _planet.max_rarity)
		var lasers := 0
		var modules := 0
		for item in hold:
			check(item.rarity <= _planet.max_rarity, "seed %d: nothing in the hold is better than purple" % world_seed)
			if item.type == &"laser":
				lasers += 1
				eq(item.rarity, Rarity.EPIC, "seed %d: the hold's laser is the purple one" % world_seed)
			else:
				modules += 1
				check(Item.SHIP_TYPES.has(item.type), "seed %d: the rest are ship modules (%s)" % [world_seed, item.type])
		eq([lasers, modules], [1, 6], "seed %d: one laser and six modules" % world_seed)
	check(WreckHold.opens(SuitStats.LASER_TIER[Rarity.RARE]) and not WreckHold.opens(SuitStats.LASER_TIER[Rarity.UNCOMMON]), "a blue laser opens the hold, a green one does not")
	check(SuitStats.LASER_TIER[Rarity.RARE] < Gate.PART_TIER[Rarity.EPIC], "and a blue laser still frees no purple part from the ground")
	var twice: Array = []
	for n in 2:
		var arrays := []
		for item in WreckHold.contents(5):
			arrays.append(item.to_array())
		twice.append(arrays)
	eq(twice[0], twice[1], "the same seed, the same hold")
