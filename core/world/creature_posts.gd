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
