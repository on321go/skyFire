class_name LootGen extends RefCounted
## Which ground tiles hold a component (tech spec M3 section 4). A pure function of the
## world seed and the cell: an integer hash, no noise, so it is the same on every platform
## and nothing is stored. Only dirt, rock and hard rock hold components; the tile stays
## that tile, and breaking it frees the part. Whether a tile has since been broken is not
## this class's business: it describes the world as generated (Game.loot_at adds that).
##
## Each world also has three showpieces near the start, so the first finds do not depend
## on luck: a green close by, a blue in a cave wall, a purple in a cavern wall further out.

## What the ground can hold: every kind of part. (The shield joined at step 10, when the
## Zapper gave it something to block; that reshuffled which kind each buried part is.)
const DROP_TYPES: Array[StringName] = [&"laser", &"jetpack", &"boots", &"battery", &"shield", &"scanner", &"pack"]
const SHOWPIECE_TRIES := 6000
const DRAW := 1000000            # the "is there one here" draw is a number below this

var showpieces: Dictionary[Vector2i, Item] = {}       # canonical cell -> the part
var _table: LootTable
var _seed: int
var _ring: int
var _sampler: WorldGen.Sampler


func _init(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler, table: LootTable) -> void:
	_table = table
	_seed = world_seed
	_ring = planet.ring_tiles()
	_sampler = sampler
	_place_showpieces()


## The component the generated world holds at a cell, or null. x wraps.
func at(cell: Vector2i) -> Item:
	var c := WorldCoords.wrap_cell(cell, _ring)
	if showpieces.has(c):
		return showpieces[c]
	if not maybe(c):
		return null                      # the cheap test first: the tile is only looked at for the few that pass
	return roll(_table, _seed, c, _sampler.tile(c))


## True for the few cells whose hash could hold a component if their tile allows it. A
## quick filter for scanning many cells: never false for a cell that at() fills.
func maybe(cell: Vector2i) -> bool:
	return _hash(_seed, cell, 1) % DRAW < DRAW / _commonest_one_in()


func _commonest_one_in() -> int:
	return maxi(1, mini(mini(_table.one_in_dirt, _table.one_in_rock), mini(_table.one_in_hard, _table.one_in_deep)))


## The roll itself: seed, cell and the tile there in, a component or null out.
static func roll(table: LootTable, world_seed: int, cell: Vector2i, tile_id: int) -> Item:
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
			var deep := cell.y >= table.deep_from
			one_in = table.one_in_deep if deep else table.one_in_hard
			mix = table.mix_deep if deep else table.mix_hard
		_:
			return null
	# One draw decides whether, against the layer's own rate. A lower rate is a lower bar on
	# the same draw, so every cell that passes here also passes the quick filter (maybe).
	if one_in <= 0 or _hash(world_seed, cell, 1) % DRAW >= DRAW / one_in:
		return null
	var total := 0
	for w in mix:
		total += w
	if total <= 0:
		return null
	var pick := _hash(world_seed, cell, 2) % total
	var rarity := 0
	while pick >= mix[rarity]:
		pick -= mix[rarity]
		rarity += 1
	return Item.make(DROP_TYPES[_hash(world_seed, cell, 3) % DROP_TYPES.size()], rarity)


## A well-mixed non-negative number from the seed, the cell and a salt. Integer only.
static func _hash(world_seed: int, cell: Vector2i, salt: int) -> int:
	var h := world_seed * 0x1E3779B97F4A7C15 + cell.x * 0x3F58476D1CE4E5B9 + cell.y * 0x14D049BB133111EB + salt * 0x2545F4914F6CDD1D
	h ^= (h >> 30) & 0x3FFFFFFFF
	h *= 0x3F58476D1CE4E5B9
	h ^= (h >> 27) & 0x1FFFFFFFFF
	h *= 0x14D049BB133111EB
	h ^= (h >> 31) & 0x1FFFFFFFF
	return h & 0x7FFFFFFF


func _place_showpieces() -> void:
	var base := _sampler.structures.find(&"base")
	var home := 0 if base == null else base.cell.x + base.size.x / 2
	# kind, nearest and furthest (tiles from the base), shallowest and deepest (tiles below
	# the surface), and whether it must sit in a wall with open air beside it.
	# All three are lasers: with the hardness ladder (Gate) the green one cuts the blue one
	# free and the blue one the purple, so every world has a sure way up to purple.
	_showpiece(Item.make(&"laser", Rarity.UNCOMMON), home, 8, 25, 2, 6, false, 11)
	_showpiece(Item.make(&"laser", Rarity.RARE), home, 30, 60, 8, 30, true, 12)
	_showpiece(Item.make(&"laser", Rarity.EPIC), home, 60, 100, 20, 60, true, 13)


## Tries seeded spots until one fits; if none has air beside it, the first that was at
## least diggable ground is used, so every world has all three.
func _showpiece(item: Item, home: int, near: int, far: int, shallow: int, deep: int, in_wall: bool, salt: int) -> void:
	var fallback := Vector2i(0, -99999)
	for i in SHOWPIECE_TRIES:
		var h := _hash(_seed, Vector2i(i, salt), 7)
		var side := 1 if h & 1 == 0 else -1
		var x := home + side * (near + (h >> 1) % (far - near + 1))
		var y := _sampler.surface_y(x) + shallow + (h >> 12) % (deep - shallow + 1)
		var cell := WorldCoords.wrap_cell(Vector2i(x, y), _ring)
		var id := _sampler.tile(cell)
		if (id != WorldGen.Tile.DIRT and id != WorldGen.Tile.ROCK) or showpieces.has(cell):
			continue                     # never in hard rock: a bare suit must be able to dig it out
		if not in_wall or _beside_air(cell):
			showpieces[cell] = item
			return
		if fallback.y == -99999:
			fallback = cell
	if fallback.y != -99999:
		showpieces[fallback] = item


func _beside_air(cell: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _sampler.tile(cell + d) == WorldGen.Tile.AIR:
			return true
	return false
