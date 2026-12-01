class_name ModuleGen
## Which ground tiles hold a ship module (tech spec M4 section 5). Its own table and its own
## draws, so the suit's parts are neither moved nor thinned: LootGen only asks here for a
## cell its own roll left empty. A pure function of the seed and the cell, like LootGen.
## The table is a LootTable (data/loot/module_table.tres): the same rates-by-layer and
## rarity mixes, with the modules' numbers in it.

const SALT := 40                 # the modules' own draws start here


## True for the few cells whose draw could hold a module if their tile allows it: never
## false for a cell that roll() fills.
## `near_site` as roll's.
static func maybe(table: LootTable, world_seed: int, cell: Vector2i, near_site: bool = false) -> bool:
	if near_site and table.one_in_site > 0:
		return LootGen._hash(world_seed, cell, SALT + 1) % LootGen.DRAW < LootGen.DRAW / table.one_in_site or maybe(table, world_seed, cell)
	var commonest := maxi(1, mini(mini(table.one_in_dirt, table.one_in_rock), mini(table.one_in_hard, table.one_in_deep)))
	if table.one_in_scrap > 0:
		commonest = mini(commonest, table.one_in_scrap)
	return LootGen._hash(world_seed, cell, SALT + 1) % LootGen.DRAW < LootGen.DRAW / commonest


## The module the generated world holds at a cell, or null. Dirt, rock and hard rock only.
## `near_site`: the cell is beside a buried site, where the table's one_in_site is the rate
## if it is the thicker (LootGen says which cells are).
## `look`: the look of the ground there, whose favoured family is commoner (tech spec M5
## section 8); null, or a look that favours none: every family alike, as it always was.
## `row`: what counts as how deep the cell is (LootGen.NOWHERE: its own row; space gives
## tiles in from the body's skin). Scrap, the junk of space, holds modules at its own rate.
static func roll(table: LootTable, world_seed: int, cell: Vector2i, tile_id: int, max_rarity: int = Rarity.LEGENDARY, near_site: bool = false, look: LookDef = null, row: int = LootGen.NOWHERE) -> Item:
	var one_in := 0
	var mix: PackedInt32Array
	match tile_id:
		WorldGen.Tile.DIRT:
			one_in = table.one_in_dirt
			mix = table.mix_dirt
		WorldGen.Tile.ROCK:
			one_in = table.one_in_rock
			mix = table.mix_rock
		WorldGen.Tile.HARD_ROCK:
			var deep := (cell.y if row == LootGen.NOWHERE else row) >= table.deep_from
			one_in = table.one_in_deep if deep else table.one_in_hard
			mix = table.mix_deep if deep else table.mix_hard
		WorldGen.Tile.SCRAP:
			one_in = table.one_in_scrap
			mix = table.mix_rock
		_:
			return null
	if near_site and table.one_in_site > 0 and (one_in <= 0 or table.one_in_site < one_in):
		one_in = table.one_in_site
	if one_in <= 0 or LootGen._hash(world_seed, cell, SALT + 1) % LootGen.DRAW >= LootGen.DRAW / one_in:
		return null
	var total := 0
	for w in mix:
		total += w
	if total <= 0:
		return null
	var pick := LootGen._hash(world_seed, cell, SALT + 2) % total
	var rarity := 0
	while pick >= mix[rarity]:
		pick -= mix[rarity]
		rarity += 1
	return Item.make(type_for(LootGen._hash(world_seed, cell, SALT + 3), look), mini(rarity, max_rarity))


## Which family a draw gives. In whole numbers: each family counts ten, the look's
## favoured one ten times its weight.
static func type_for(draw: int, look: LookDef = null) -> StringName:
	var types := Item.SHIP_TYPES
	if look == null or not types.has(look.module) or look.module_weight <= 0.0:
		return types[draw % types.size()]
	var favoured := maxi(1, roundi(look.module_weight * 10.0))
	var pick := draw % (10 * (types.size() - 1) + favoured)
	for type in types:
		var share := favoured if type == look.module else 10
		if pick < share:
			return type
		pick -= share
	return types[0]
