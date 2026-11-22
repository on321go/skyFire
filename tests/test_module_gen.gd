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


## M4D step 14: modules lie thick in the ground beside a buried site, and nowhere else.
func test_thick_round_the_sites() -> void:
	var planet := load("res://data/planets/home.tres") as PlanetDef
	var table := load("res://data/loot/loot_table.tres") as LootTable
	var modules := load("res://data/loot/module_table.tres") as LootTable
	eq(modules.one_in_site, 14, "one module in fourteen tiles beside a site")
	var beside := 0
	var found := 0
	var missed := 0
	var sites_with := 0
	for world_seed: int in [1, 2, 3]:
		var sampler := WorldGen.Sampler.new(planet, world_seed)
		var gen := LootGen.new(planet, world_seed, sampler, table, null, modules)
		var st := sampler.structures
		for i in range(Structures.SECTIONS, st.placements.size()):
			var p := st.placements[i]
			var here := 0
			for y in range(-LootGen.SITE_REACH, p.size.y + LootGen.SITE_REACH):
				for x in range(-LootGen.SITE_REACH, p.size.x + LootGen.SITE_REACH):
					var cell := p.cell + Vector2i(x, y)
					var id := sampler.tile(cell)
					if id != WorldGen.Tile.DIRT and id != WorldGen.Tile.ROCK and id != WorldGen.Tile.HARD_ROCK:
						continue
					check(gen.near_site(cell), "a tile within reach of %s is near a site" % p.id)
					beside += 1
					var item := gen.at(cell)
					if item != null and Item.SHIP_TYPES.has(item.type):
						found += 1
						here += 1
						check(item.rarity <= planet.max_rarity, "nothing better than the planet holds")
						if not gen.maybe(cell):
							missed += 1
			if here > 0:
				sites_with += 1
		# the crashed ship's own sections get no more than anywhere
		var cargo := st.find(&"cargo")
		check(not gen.near_site(cargo.cell + Vector2i(-1, 0)), "seed %d: beside the cargo is not beside a site" % world_seed)
		check(not gen.near_site(st.placements[Structures.SECTIONS].cell + Vector2i(-LootGen.SITE_REACH - 1, 0)), "seed %d: a tile further than reach is not near" % world_seed)
	var rate := float(beside) / maxi(found, 1)
	check(rate > 9.0 and rate < 20.0, "about one in fourteen of the %d tiles beside sites holds a module (one in %.1f)" % [beside, rate])
	eq(missed, 0, "the quick filter lets every one of them through")
	check(sites_with >= 50, "nearly every one of the sixty sites has at least one (%d)" % sites_with)
	modules = modules.duplicate() as LootTable
	modules.one_in_site = 0
	var plain := LootGen.new(planet, 1, WorldGen.Sampler.new(planet, 1), table, null, modules)
	var none := 0
	var fin := WorldGen.Sampler.new(planet, 1).structures.placements[Structures.SECTIONS]
	for y in range(-3, fin.size.y + 3):
		for x in range(-3, fin.size.x + 3):
			var item := plain.at(fin.cell + Vector2i(x, y))
			if item != null and Item.SHIP_TYPES.has(item.type):
				none += 1
	check(none <= 1, "with the rate at 0 the ground beside a site is as any other (%d)" % none)
