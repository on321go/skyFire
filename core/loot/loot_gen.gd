class_name LootGen extends RefCounted
## Which ground tiles hold a component (tech spec M3 section 4). A pure function of the
## world seed and the cell: an integer hash, no noise, so it is the same on every platform
## and nothing is stored. Only dirt, rock and hard rock hold components; the tile stays
## that tile, and breaking it frees the part. Whether a tile has since been broken is not
## this class's business: it describes the world as generated (Game.loot_at adds that).
##
## Each world also has its placed finds (PlacedFinds; tech spec M4 section 3): the laser
## ladder. A green laser near the base, a blue one guarded in a cave further out, the purple
## one far from the start. Blue and better lasers come from nowhere else: a roll that comes
## up as one becomes another kind of part (kind_for).

## What the ground can hold: every kind of part. (The shield joined at step 10, when the
## Zapper gave it something to block; that reshuffled which kind each buried part is.)
const DROP_TYPES: Array[StringName] = [&"laser", &"jetpack", &"boots", &"battery", &"shield", &"scanner", &"pack"]
const SHOWPIECE_TRIES := 6000
const NOWHERE := -99999         # the y of a cell that was not found
const DRAW := 1000000            # the "is there one here" draw is a number below this

var showpieces: Dictionary[Vector2i, Item] = {}       # canonical cell -> the placed part
var locks: Dictionary[Vector2i, int] = {}             # canonical cell -> the laser tier that placed part's tile needs
var guarded: Array[Vector2i] = []                     # the placed parts a Zapper guards
var _finds: PlacedFinds
var _modules: LootTable                               # the ship modules' own table (ModuleGen); null: none in the ground
var _table: LootTable
var _seed: int
var _ring: int
var _max_rarity: int
var _sampler: WorldGen.Sampler
var _planet: PlanetDef
## Space (M6 step 11): the field, whose looks say how thick the parts lie (SpaceLookDef.loot)
## and in whose bodies "deep" is tiles in from the skin, not a row. Null on a planet.
var _space: SpaceField
var _most: float = 1.0                                # the thickest any look has them


## `finds` null: a world with nothing placed. `modules` null: no ship modules in the ground.
func _init(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler, table: LootTable, finds: PlacedFinds = null, modules: LootTable = null) -> void:
	_table = table
	_finds = finds
	_modules = modules
	_seed = world_seed
	_ring = planet.ring_tiles()
	_max_rarity = planet.max_rarity
	_sampler = sampler
	_planet = planet
	_space = sampler.space
	if _space != null:
		for c in _space.def.cells:
			_most = maxf(_most, c.look.loot)
	_place_showpieces()


## The component the generated world holds at a cell, or null. x wraps.
func at(cell: Vector2i) -> Item:
	var c := WorldCoords.wrap_cell(cell, _ring)
	if showpieces.has(c):
		return showpieces[c]
	if not maybe(c):
		return null                      # the cheap test first: the tile is only looked at for the few that pass
	var tile_id := _sampler.tile(c)
	if _space != null:                               # space: the look's own share, and depth into the body for a row
		var zone := SpaceZones.of(_space.def, Vector2(c))
		var deep := floori(_space.depth_at(c))
		var part_here := roll(_table, _seed, c, tile_id, _max_rarity, deep, _space.def.cells[zone].look.loot if zone >= 0 else 1.0)
		if part_here == null and _modules != null:
			return ModuleGen.roll(_modules, _seed, c, tile_id, _max_rarity, false, null, deep)
		return part_here
	var part := roll(_table, _seed, c, tile_id, _max_rarity)
	if part == null and _modules != null:            # a ship module only where the suit's roll left nothing
		return ModuleGen.roll(_modules, _seed, c, tile_id, _max_rarity, near_site(c), CreaturePosts.look_at(_planet, c.x))
	return part


## True for the few cells whose hash could hold a component if their tile allows it. A
## quick filter for scanning many cells: never false for a cell that at() fills.
func maybe(cell: Vector2i) -> bool:
	if _hash(_seed, cell, 1) % DRAW < (DRAW / _commonest_one_in() if _most == 1.0 else ceili(DRAW / _commonest_one_in() * _most)) or (_modules != null and ModuleGen.maybe(_modules, _seed, cell)):
		return true
	# beside a buried site the modules lie thick: the draw first (it lets few cells by), then the look for a site
	return _modules != null and _modules.one_in_site > 0 and ModuleGen.maybe(_modules, _seed, cell, true) and near_site(cell)


## True if the cell is within SITE_REACH tiles of a buried site (Sites: a part, the pod,
## the loot wreck; not the crashed ship's own sections), where ship modules lie thick
## (tech spec M4D section 7: "Modules lie thick in the ground touching any site").
const SITE_REACH := 3
func near_site(cell: Vector2i) -> bool:
	var st := _sampler.structures
	if st == null or not st.touches(cell - Vector2i(SITE_REACH, SITE_REACH), SITE_REACH * 2 + 1):
		return false
	for i in range(Structures.SECTIONS, st.placements.size()):
		if st.distance_to(i, cell) <= SITE_REACH:
			return true
	return false


func _commonest_one_in() -> int:
	return maxi(1, mini(mini(_table.one_in_dirt, _table.one_in_rock), mini(_table.one_in_hard, _table.one_in_deep)))


## The roll itself: seed, cell and the tile there in, a component or null out.
## A roll above `max_rarity` (PlanetDef.max_rarity) comes out as that colour.
## `row`: what counts as how deep the cell is for the table's deep layer (NOWHERE: its own
## row; space gives tiles in from the body's skin). `share`: this place's share of the
## table's rate (1: the table's own; space's looks differ).
static func roll(table: LootTable, world_seed: int, cell: Vector2i, tile_id: int, max_rarity: int = Rarity.LEGENDARY, row: int = NOWHERE, share: float = 1.0) -> Item:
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
			var deep := (cell.y if row == NOWHERE else row) >= table.deep_from
			one_in = table.one_in_deep if deep else table.one_in_hard
			mix = table.mix_deep if deep else table.mix_hard
		_:
			return null
	# One draw decides whether, against the layer's own rate. A lower rate is a lower bar on
	# the same draw, so every cell that passes here also passes the quick filter (maybe).
	if one_in <= 0 or _hash(world_seed, cell, 1) % DRAW >= (DRAW / one_in if share == 1.0 else int(DRAW / one_in * share)):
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
	rarity = mini(rarity, max_rarity)
	return Item.make(kind_for(_hash(world_seed, cell, 3), rarity), rarity)


## Which kind of part a draw gives at a rarity. Blue and better lasers are only ever placed
## (Joey, 2026-11-19), so such a draw is one of the other kinds, by the draw's higher bits.
static func kind_for(draw: int, rarity: int) -> StringName:
	var type := DROP_TYPES[draw % DROP_TYPES.size()]
	if type != &"laser" or rarity < Rarity.RARE:
		return type
	var others := DROP_TYPES.filter(func(t: StringName) -> bool: return t != &"laser")
	return others[(draw >> 8) % others.size()]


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
	if _finds == null:
		return
	var base := _sampler.structures.find(&"base")
	var home := 0 if base == null else base.cell.x + base.size.x / 2
	for find in _finds.finds:
		var cell := _spot(find, home)
		if cell.y == NOWHERE:
			continue
		showpieces[cell] = find.item()
		locks[cell] = find.lock_tier
		if find.guarded:
			guarded.append(cell)


## Tries seeded spots until one fits. If none does, the first with air beside it (no cave
## for a guard), and failing that the first in diggable ground, so every world has them all.
func _spot(find: PlacedFind, home: int) -> Vector2i:
	var unguarded := Vector2i(0, NOWHERE)
	var fallback := Vector2i(0, NOWHERE)
	for i in SHOWPIECE_TRIES:
		var h := _hash(_seed, Vector2i(i, find.salt), 7)
		var side := 1 if h & 1 == 0 else -1
		var x := home + side * (find.near + (h >> 1) % (find.far - find.near + 1))
		if _sampler.landforms.covers(x):
			continue                     # nothing is buried under a landform (Landforms rule 4)
		var y := _sampler.surface_y(x) + find.shallow + (h >> 12) % (find.deep - find.shallow + 1)
		var cell := WorldCoords.wrap_cell(Vector2i(x, y), _ring)
		var id := _sampler.tile(cell)
		if (id != WorldGen.Tile.DIRT and id != WorldGen.Tile.ROCK) or showpieces.has(cell):
			continue                     # never in hard rock: its lock_tier alone decides what cuts it free
		var wall_ok := not find.in_wall or _beside_air(cell)
		if wall_ok and (not find.guarded or CreaturePosts.guard_post(cell, _ring, _sampler).y != NOWHERE):
			return cell
		if wall_ok and unguarded.y == NOWHERE:
			unguarded = cell
		if fallback.y == NOWHERE:
			fallback = cell
	return unguarded if unguarded.y != NOWHERE else fallback


func _beside_air(cell: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if _sampler.tile(cell + d) == WorldGen.Tile.AIR:
			return true
	return false
