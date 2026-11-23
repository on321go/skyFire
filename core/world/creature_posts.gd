class_name CreaturePosts
## Where the Zappers live (tech spec M3 section 8): a pure function of the world, like the
## hull sections and the showpieces. A post is open cave: air with air all round it, well
## below the surface. One guards each placed find that asks for it (LootGen.guarded: the
## blue and the purple laser), if there is open cave beside it; the rest are spread through the caves all round the planet (Joey,
## 2026-11-18: "more of them throughout the map"), apart from each other and away from the
## base.

const TRIES := 20000
const NEAR_SHOWPIECE := 6         # tiles: how close to a showpiece its guard's post must be
const MIN_DEPTH := 20             # tiles below the surface
const MAX_DEPTH := 110
const KEEP_FROM_BASE := 30
const APART := 28                 # tiles between posts


static func find(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler, loot: LootGen, count: int) -> Array[Vector2i]:
	var posts: Array[Vector2i] = []
	var ring := planet.ring_tiles()
	var base := sampler.structures.find(&"base")
	var home := 0 if base == null else base.cell.x + base.size.x / 2
	if count <= 0:
		return posts
	# The guards: the open cell nearest each blue or purple showpiece.
	var guarded: Array[Vector2i] = []
	guarded.assign(loot.guarded)
	guarded.sort()
	for cell in guarded:
		var best := guard_post(cell, ring, sampler)
		if best.y != -99999:
			posts.append(best)
	# The rest: seeded tries through the caves near the start.
	for i in TRIES:
		if posts.size() >= count + guarded.size():
			break
		var h := LootGen._hash(world_seed, Vector2i(i, 31), 9)
		var x := home + (h % ring) - ring / 2          # anywhere round the ring
		if absi(x - home) < KEEP_FROM_BASE:
			continue
		var y := sampler.surface_y(x) + MIN_DEPTH + (h >> 10) % (MAX_DEPTH - MIN_DEPTH + 1)
		var c := WorldCoords.wrap_cell(Vector2i(x, y), ring)
		if not _open(c, sampler):
			continue
		var clear := true
		for p in posts:
			var dx := absi(posmod(p.x - c.x + ring / 2, ring) - ring / 2)
			if dx * dx + (p.y - c.y) * (p.y - c.y) < APART * APART:
				clear = false
		if clear:
			posts.append(c)
	return posts


## The open cave cell nearest a placed find, for its guard; y is -99999 if there is none
## within NEAR_SHOWPIECE tiles.
static func guard_post(cell: Vector2i, ring: int, sampler: WorldGen.Sampler) -> Vector2i:
	var best := Vector2i(0, -99999)
	var best_d := 99999
	for dy in range(-NEAR_SHOWPIECE, NEAR_SHOWPIECE + 1):
		for dx in range(-NEAR_SHOWPIECE, NEAR_SHOWPIECE + 1):
			var c := WorldCoords.wrap_cell(cell + Vector2i(dx, dy), ring)
			var d := dx * dx + dy * dy
			if d < best_d and _open(c, sampler):
				best = c
				best_d = d
	return best


## Open cave: the cell and the eight round it are air, and it is under the ground.
static func _open(cell: Vector2i, sampler: WorldGen.Sampler) -> bool:
	if cell.y < sampler.surface_y(cell.x) + 4:
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if sampler.tile(cell + Vector2i(dx, dy)) != WorldGen.Tile.AIR:
				return false
	return true


# ---- which kind lives at a post, and the leans by look (tech spec M5 section 8, step 15) ----

## The seven kinds, in the order of Creatures.Kind.
const KINDS: Array[StringName] = [&"zapper", &"strider", &"roller", &"lure", &"magpie", &"clinger", &"burrower"]
const HOME_RING_CHUNKS := 38      # the ring the creatures' counts were set for (Tunables.zapper_count, burrower_count)


## A count set for today's planet, for this one: as many to the tile on a planet of zones.
static func scaled(count: int, planet: PlanetDef) -> int:
	return count if planet.zone_count <= 0 else count * planet.ring_chunks / HOME_RING_CHUNKS


## The look of the ground at column x; null on a planet with none.
static func look_at(planet: PlanetDef, x: int) -> LookDef:
	return planet.look_of(planet.zone_of(x)) if planet.zone_count > 0 else null


## The cave kinds' shares in a look. `shares`: Tunables' five, in KINDS' order from the
## Strider to the Clinger; what is left of one whole is the Zappers'. A favoured kind's
## share is multiplied by the look's weight and all six brought back to one whole. No
## look, or one that favours none: the shares as they are.
static func leaned(shares: PackedFloat64Array, look: LookDef) -> PackedFloat64Array:
	if look == null or look.creatures.is_empty():
		return shares
	var rest := 1.0
	for s in shares:
		rest -= s
	var all := PackedFloat64Array([maxf(rest, 0.0)])
	all.append_array(shares)
	var total := 0.0
	for k in all.size():
		if look.creatures.has(KINDS[k]):
			all[k] *= look.creature_weight
		total += all[k]
	var out := PackedFloat64Array()
	for k in range(1, all.size()):
		out.append(all[k] / total if total > 0.0 else 0.0)
	return out


## The kind a post's roll (0 to 1) asks for, as an index into KINDS: the Strider's share
## first, then the Roller's, the Lure's, the Magpie's, the Clinger's; the rest are Zappers.
static func kind_for(shares: PackedFloat64Array, roll: float) -> int:
	var upto := 0.0
	for k in shares.size():
		upto += shares[k]
		if roll < upto:
			return k + 1
	return 0


## True if try `i` for a Burrower at column x is passed over: in a zone whose look does
## not favour them, all but one in creature_weight, when some look of the planet does.
static func burrower_skipped(planet: PlanetDef, world_seed: int, i: int, x: int) -> bool:
	var look := look_at(planet, x)
	if look == null or look.creatures.has(&"burrower") or look.creature_weight <= 1.0:
		return false
	var any := false
	for other: LookDef in planet.looks:
		any = any or other.creatures.has(&"burrower")
	return any and (LootGen._hash(world_seed, Vector2i(i, 78), 41) % 1000) / 1000.0 >= 1.0 / look.creature_weight


## Where the Burrowers live: the top of a dirt tile under open sky, spread round the
## planet, away from the base and from each other. `surface_y` (column -> row) and `tile`
## (cell -> WorldGen.Tile) are the world as it is now for the game, as made for a tool.
static func burrowers(planet: PlanetDef, world_seed: int, home: int, count: int, keep_from_base: int, surface_y: Callable, tile: Callable) -> Array[Vector2i]:
	var ring := planet.ring_tiles()
	var out: Array[Vector2i] = []
	for i in scaled(400, planet):
		if out.size() >= count:
			break
		var x := home + LootGen._hash(world_seed, Vector2i(i, 77), 41) % ring - ring / 2
		if absi(x - home) < keep_from_base or burrower_skipped(planet, world_seed, i, x):
			continue
		var cell := Vector2i(WorldCoords.wrap_x(x, ring), int(surface_y.call(x)))
		if int(tile.call(cell)) != WorldGen.Tile.DIRT or int(tile.call(cell - Vector2i(0, 1))) != WorldGen.Tile.AIR:
			continue
		var crowded := false                         # not two in the same stretch of ground
		for other in out:
			crowded = crowded or absi(other.x - cell.x) < 20
		if not crowded:
			out.append(cell)
	return out
