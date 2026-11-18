extends "res://tests/suite.gd"
## Milestone 3, step 4: which ground tiles hold a component.

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 123456]

var _planet := load("res://data/planets/home.tres") as PlanetDef
var _table := load("res://data/loot/loot_table.tres") as LootTable


func test_same_twice() -> void:
	for i in 500:
		var cell := Vector2i(i * 37 % 1216, i % 300)
		var a := LootGen.roll(_table, 1, cell, WorldGen.Tile.ROCK)
		var b := LootGen.roll(_table, 1, cell, WorldGen.Tile.ROCK)
		check((a == null and b == null) or (a != null and a.same_as(b)), "cell %s rolls the same twice" % cell)


func test_only_ground_holds_components() -> void:
	for id: int in [WorldGen.Tile.AIR, WorldGen.Tile.ICE, WorldGen.Tile.ORE, WorldGen.Tile.CRYSTAL, WorldGen.Tile.BEDROCK, WorldGen.Tile.GLOW, WorldGen.Tile.WRECK]:
		var found := 0
		for i in 20000:
			if LootGen.roll(_table, 1, Vector2i(i % 1216, i / 1216 + 40), id) != null:
				found += 1
		eq(found, 0, "tile %d never holds a component" % id)


## Each layer's rate and rarity mix over 200,000 cells, against the table.
func test_rates_and_mix() -> void:
	var layers: Array = [
		[WorldGen.Tile.DIRT, 10, _table.one_in_dirt, _table.mix_dirt, "dirt"],
		[WorldGen.Tile.ROCK, 60, _table.one_in_rock, _table.mix_rock, "rock"],
		[WorldGen.Tile.HARD_ROCK, 150, _table.one_in_hard, _table.mix_hard, "hard rock"],
		[WorldGen.Tile.HARD_ROCK, 260, _table.one_in_deep, _table.mix_deep, "deep"],
	]
	for layer: Array in layers:
		var n := 200000
		var got: PackedInt32Array = [0, 0, 0, 0, 0]
		var types: Dictionary[StringName, int] = {}
		var found := 0
		for i in n:
			var item := LootGen.roll(_table, 1, Vector2i(i % 1216 + (i / 48640) * 5000, int(layer[1]) + i / 1216 % 40), int(layer[0]))
			if item != null:
				found += 1
				got[item.rarity] += 1
				types[item.type] = types.get(item.type, 0) + 1
		var want := float(n) / int(layer[2])
		near(found, want, want * 0.12, "%s: about one in %d" % [layer[4], layer[2]])
		var mix: PackedInt32Array = layer[3]
		for r in Rarity.COUNT:
			if mix[r] == 0:
				eq(got[r], 0, "%s: no %s" % [layer[4], Rarity.NAMES[r]])
			else:
				near(float(got[r]) / found, mix[r] / 100.0, 0.05, "%s: share of %s" % [layer[4], Rarity.NAMES[r]])
		eq(types.size(), LootGen.DROP_TYPES.size(), "%s: every type turns up" % layer[4])
		check(not types.has(&"shield"), "%s: no shields until something attacks" % layer[4])


func test_showpieces() -> void:
	for world_seed in SEEDS:
		var sampler := WorldGen.Sampler.new(_planet, world_seed)
		var gen := LootGen.new(_planet, world_seed, sampler, _table)
		eq(gen.showpieces.size(), 3, "seed %d has three showpieces" % world_seed)
		var base := sampler.structures.find(&"base")
		var home := base.cell.x + base.size.x / 2
		var ring := _planet.ring_tiles()
		var rarities: Dictionary[int, bool] = {}
		for cell: Vector2i in gen.showpieces:
			var item := gen.showpieces[cell]
			rarities[item.rarity] = true
			var id := sampler.tile(cell)
			check(id == WorldGen.Tile.DIRT or id == WorldGen.Tile.ROCK, "seed %d: the %s lies in ground a bare suit can dig" % [world_seed, Rarity.NAMES[item.rarity]])
			var dist := absi(posmod(cell.x - home + ring / 2, ring) - ring / 2)
			var band: Vector2i = {Rarity.UNCOMMON: Vector2i(8, 25), Rarity.RARE: Vector2i(30, 60), Rarity.EPIC: Vector2i(60, 100)}[item.rarity]
			check(dist >= band.x and dist <= band.y, "seed %d: the %s is %d tiles from the base" % [world_seed, Rarity.NAMES[item.rarity], dist])
			check(item.same_as(gen.at(cell)), "seed %d: at() finds it" % world_seed)
		check(rarities.has(Rarity.UNCOMMON) and rarities.has(Rarity.RARE) and rarities.has(Rarity.EPIC), "seed %d: a green, a blue and a purple" % world_seed)


func test_maybe_never_hides_a_component() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 1)
	var gen := LootGen.new(_planet, 1, sampler, _table)
	var found := 0
	for y in range(0, 120):
		for x in range(0, 200):
			var cell := Vector2i(x, y)
			var item := LootGen.roll(_table, 1, cell, sampler.tile(cell))
			if item != null:
				found += 1
				check(gen.maybe(cell), "the quick filter passes %s" % cell)
				check(item.same_as(gen.at(cell)) or gen.showpieces.has(cell), "at() agrees at %s" % cell)
	check(found > 20, "the sample held components (%d)" % found)


## The platform check: the same cells must hold the same things everywhere. Integer maths
## only, so this value is the same on Mac, iOS and Linux.
func test_recorded_hash() -> void:
	var text := ""
	for i in 20000:
		var cell := Vector2i(i * 7 % 1216, i / 40)
		var item := LootGen.roll(_table, 1, cell, WorldGen.Tile.ROCK)
		if item != null:
			text += "%d,%d,%s,%d;" % [cell.x, cell.y, item.type, item.rarity]
	eq(text.md5_text().left(8), RECORDED, "seed 1's loot fingerprint")


const RECORDED := "2f84c827"
