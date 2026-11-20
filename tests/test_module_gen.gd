extends "res://tests/suite.gd"
## Milestone 4, step 15: ship modules in the ground, on their own table.

var _planet := load("res://data/planets/home.tres") as PlanetDef
var _table := load("res://data/loot/loot_table.tres") as LootTable
var _modules := load("res://data/loot/module_table.tres") as LootTable
var _finds := load("res://data/loot/placed_finds.tres") as PlacedFinds


func test_rate_and_kinds() -> void:
	for layer: Array in [[WorldGen.Tile.DIRT, 10, _modules.one_in_dirt, "dirt"], [WorldGen.Tile.ROCK, 60, _modules.one_in_rock, "rock"], [WorldGen.Tile.HARD_ROCK, 150, _modules.one_in_hard, "hard rock"]]:
		var n := 400000
		var found := 0
		var kinds: Dictionary[StringName, int] = {}
		for i in n:
			var cell := Vector2i(i % 1216 + (i / 48640) * 5000, int(layer[1]) + i / 1216 % 40)
			var item := ModuleGen.roll(_modules, 1, cell, int(layer[0]), _planet.max_rarity)
			if item != null:
				found += 1
				kinds[item.type] = kinds.get(item.type, 0) + 1
				check(Item.SHIP_TYPES.has(item.type), "only modules")
				check(item.rarity <= Rarity.EPIC, "no orange on the home planet")
				check(ModuleGen.maybe(_modules, 1, cell), "the quick filter passes it")
		var want := float(n) / int(layer[2])
		near(found, want, want * 0.15, "%s: about one in %d" % [layer[3], layer[2]])
		eq(kinds.size(), Item.SHIP_TYPES.size(), "%s: all three kinds turn up" % layer[3])
	for id: int in [WorldGen.Tile.AIR, WorldGen.Tile.ICE, WorldGen.Tile.ORE, WorldGen.Tile.CRYSTAL, WorldGen.Tile.BEDROCK, WorldGen.Tile.GLOW, WorldGen.Tile.WRECK]:
		var any := 0
		for i in 20000:
			if ModuleGen.roll(_modules, 1, Vector2i(i % 1216, i / 1216 + 40), id) != null:
				any += 1
		eq(any, 0, "tile %d never holds a module" % id)


## The suit's parts are where they always were; a module only lies where there was nothing.
func test_suit_parts_are_not_moved_or_thinned() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 1)
	var plain := LootGen.new(_planet, 1, sampler, _table, _finds)
	var both := LootGen.new(_planet, 1, sampler, _table, _finds, _modules)
	var suit := 0
	var modules := 0
	for y in range(0, 160):
		for x in range(0, 400):
			var cell := Vector2i(x, y)
			var a := plain.at(cell)
			var b := both.at(cell)
			if a != null:
				suit += 1
				check(a.same_as(b), "the suit part at %s is unchanged" % cell)
			elif b != null:
				modules += 1
				check(Item.SHIP_TYPES.has(b.type), "what is new at %s is a module" % cell)
				check(both.maybe(cell), "and the generator's quick filter passes it")
	check(suit > 100, "the sample held suit parts (%d)" % suit)
	check(modules > 20, "and modules (%d)" % modules)
	check(modules < suit, "fewer of them than suit parts")


func test_no_table_no_modules() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 1)
	var plain := LootGen.new(_planet, 1, sampler, _table, _finds)
	for y in range(0, 60):
		for x in range(0, 300):
			var item := plain.at(Vector2i(x, y))
			check(item == null or Item.TYPES.has(item.type), "without the modules' table the ground holds suit parts only")
