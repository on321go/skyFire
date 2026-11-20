class_name Structures extends RefCounted
## Structures placed on top of the generated terrain. For now: the crashed Anvil's four hull
## sections (ShipSpecs.anvil_sections()). The base sits on level ground with gentle
## ground either side, near PlanetDef.crash_x; the nose, cargo and engines are buried at growing distance and depth.
##
## Placements are a pure function of (planet, world_seed), like the terrain: nothing is
## stored, and saves stay a table of edits. One instance per world, built once, then shared
## read-only between threads (WorldGen.Sampler asks for it).
##
## A placed section occupies whole tiles (its "solid" grid). Sections are only ever turned by
## quarter turns or mirrored, never tilted, so they sit exactly on the tile grid.

const REVEAL_TILES := 2       # a buried hull tile shows once open air is this close (WorldEdits.wreck_shows)
const HIDE_MARGIN := 3        # tiles of unbroken ground kept all round a buried section
const CAVE_REACH := 10        # the engines look for a spot with a cave this close
const BASE_LEVEL_WEIGHT := 4  # level ground under the base matters this much more than a gentle apron
const TIP_SCAN := 6           # how far sideways the nose may move to find flat ground
const X_SCAN := 24            # how far sideways from the wanted spot a buried section may move
const DEPTH_SCAN := 10        # how far up or down from the wanted depth
## Where the rebuilt ship's top-left tile is, from the base section's (tech spec M4 section
## 4). In the Anvil's plan the base is 4 tiles in from the left and 4 down; the engines go
## under it, so it is raised by their 2 tiles and the ship's feet stand where the base's did.
const SHIP_FROM_BASE := Vector2i(-4, -6)
const ANVIL_TILES := Vector2i(12, 10)     # the Anvil's footprint


class Placement extends RefCounted:
	var id: StringName          # the section's id in ShipSpecs.anvil_sections()
	var cell: Vector2i          # top-left tile; x is canonical, the section may run across the seam
	var size: Vector2i          # in tiles, after turning
	var solid: PackedByteArray  # size.x * size.y, row-major: 1 where the hull fills the tile
	var turns: int              # quarter turns clockwise
	var flip: bool              # mirrored left-right before turning
	var shown: bool             # always drawn as hull, never hidden as ground (the base)
	var around: Array[Vector2i] # the cells touching the hull (corners count), relative to `cell`: dig these out to uncover it


var placements: Array[Placement] = []
var _ring: int

static var _cache: Dictionary[String, Structures] = {}
static var _lock := Mutex.new()


## The structures of one world. `sampler` is only used to read terrain while placing.
## Keyed by the PlanetDef instance: changing a planet's dials at runtime needs clear_cache().
static func for_world(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler) -> Structures:
	var key := "%d:%d" % [planet.get_instance_id(), world_seed]
	_lock.lock()
	var s: Structures = _cache.get(key)
	if s == null:
		s = Structures.new()
		s._build(planet, world_seed, sampler)
		_cache[key] = s
	_lock.unlock()
	return s


static func clear_cache() -> void:
	_lock.lock()
	_cache.clear()
	_lock.unlock()


## The top-left tile of any ship's footprint on the pad (tech spec M4D section 6): its
## bottom middle is where the Anvil's is, so every ship's feet stand at the same height
## and it is centred on the same column. `fp_size`: its footprint, tiles.
static func ship_cell_for(base: Placement, fp_size: Vector2i) -> Vector2i:
	var foot := base.cell + SHIP_FROM_BASE + Vector2i(ANVIL_TILES.x / 2, ANVIL_TILES.y)
	return Vector2i(foot.x - fp_size.x / 2, foot.y - fp_size.y)


## The top-left tile of the assembled ship's footprint (ShipSpecs.footprint(ShipSpecs.anvil())).
static func ship_cell(base: Placement) -> Vector2i:
	return base.cell + SHIP_FROM_BASE


## Index into `placements` of the section filling this cell (x wraps), or -1.
func index_at(cell: Vector2i) -> int:
	for i in placements.size():
		var p := placements[i]
		var dy := cell.y - p.cell.y
		if dy < 0 or dy >= p.size.y:
			continue
		var dx := posmod(cell.x - p.cell.x, _ring)
		if dx < p.size.x and p.solid[dy * p.size.x + dx] != 0:
			return i
	return -1


## True when any section reaches into the square of `side` tiles whose top-left is `origin`.
func touches(origin: Vector2i, side: int) -> bool:
	for p in placements:
		if p.cell.y >= origin.y + side or p.cell.y + p.size.y <= origin.y:
			continue
		if posmod(p.cell.x - origin.x, _ring) < side or posmod(origin.x - p.cell.x, _ring) < p.size.x:
			return true
	return false


## How many tiles from `cell` to the nearest edge of section `i`'s rectangle (0 inside it;
## corners count as one step; the short way round the ring).
func distance_to(i: int, cell: Vector2i) -> int:
	var p := placements[i]
	var dx := posmod(cell.x - p.cell.x, _ring)                # 0..size.x-1 is inside
	var x_gap := 0 if dx < p.size.x else mini(dx - p.size.x + 1, _ring - dx)
	var y_gap := maxi(maxi(p.cell.y - cell.y, cell.y - (p.cell.y + p.size.y - 1)), 0)
	return maxi(x_gap, y_gap)


static func _filled(p: Placement, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < p.size.x and y < p.size.y and p.solid[y * p.size.x + x] != 0


func find(id: StringName) -> Placement:
	for p in placements:
		if p.id == id:
			return p
	return null


## A tile grid turned `turns` quarter turns clockwise, mirrored left-right first if `flip`.
## Returns [size, solid].
static func turned(size: Vector2i, solid: PackedByteArray, turns: int, flip: bool) -> Array:
	var w := size.x
	var h := size.y
	var grid := solid.duplicate()
	if flip:
		for y in h:
			for x in w:
				grid[y * w + x] = solid[y * w + (w - 1 - x)]
	for k in posmod(turns, 4):
		var out := PackedByteArray()
		out.resize(w * h)
		for y in w:                      # the turned grid is h wide and w tall
			for x in h:
				out[y * h + x] = grid[(h - 1 - x) * w + y]
		grid = out
		var t := w
		w = h
		h = t
	return [Vector2i(w, h), grid]


func _build(planet: PlanetDef, world_seed: int, sampler: WorldGen.Sampler) -> void:
	_ring = planet.ring_tiles()
	var specs := ShipSpecs.anvil_sections()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "wrecks"])
	# Every random choice is drawn up front, so the search below cannot change what later sections get.
	var side := 1 if rng.randi() % 2 == 0 else -1
	var dirs: PackedInt32Array = [side, -side, 1 if rng.randi() % 2 == 0 else -1]
	var offsets: PackedInt32Array = []
	var turns: PackedInt32Array = []
	var flips: PackedInt32Array = []
	for i in 3:
		offsets.append(rng.randi_range(-planet.wreck_jitter, planet.wreck_jitter))
		turns.append(rng.randi() % 4)
		flips.append(rng.randi() % 2)

	# The base: near crash_x, where the ground under it is most level and the ground either
	# side (the apron: the player starts there) is gentlest. It stands on the lowest ground
	# under it, so it never floats and is dug in wherever the ground is higher.
	var base := _section(specs[0], 0, false)
	var want := planet.crash_x - base.size.x / 2
	var best := 1000000
	for step in planet.crash_scan * 2 + 1:
		var left := want + _outward(step)
		var score := _height_range(left, base.size.x, sampler) * BASE_LEVEL_WEIGHT \
				+ _height_range(left - planet.crash_apron, base.size.x + planet.crash_apron * 2, sampler)
		if score < best:
			best = score
			base.cell.x = left
	var low := -1000000
	for x in base.size.x:
		low = maxi(low, sampler.surface_y(base.cell.x + x))
	base.cell.y = low - base.size.y
	base.shown = true
	_add(base)

	for i in 3:
		var nose := i == 0                               # the nose stays upright: its roof is the tip that shows
		var p := _section(specs[i + 1], 0 if nose else turns[i], false if nose else flips[i] == 1)
		var want_x := base.cell.x + base.size.x / 2 + dirs[i] * (planet.wreck_dist[i] + offsets[i]) - p.size.x / 2
		if nose:
			_place_tip(p, want_x, planet.wreck_depth[i], sampler)
		else:
			_place_buried(p, want_x, planet.wreck_depth[i], i == 2, sampler)
		_add(p)


func _section(spec: Dictionary, turns: int, flip: bool) -> Placement:
	var fp := ShipSpecs.footprint(spec)
	var grid := turned(fp["size"], fp["solid"], turns, flip)
	var p := Placement.new()
	p.id = spec["id"]
	p.size = grid[0]
	p.solid = grid[1]
	p.turns = turns
	p.flip = flip
	return p


func _add(p: Placement) -> void:
	p.cell.x = posmod(p.cell.x, _ring)
	for y in range(-1, p.size.y + 1):
		for x in range(-1, p.size.x + 1):
			if _filled(p, x, y):
				continue
			var touching := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					touching = touching or _filled(p, x + dx, y + dy)
			if touching:
				p.around.append(Vector2i(x, y))
	placements.append(p)


## Partly above ground: picks the flattest stretch near `want_x`, then sets the top `depth`
## tiles below the surface at its middle (negative: that many tiles stick out).
func _place_tip(p: Placement, want_x: int, depth: int, sampler: WorldGen.Sampler) -> void:
	var x := _flattest(want_x, p.size.x, TIP_SCAN, sampler)
	p.cell = Vector2i(x, sampler.surface_y(x + p.size.x / 2) + depth)


## The left column, within `scan` tiles of `want_x`, of the `width` columns whose surface
## varies least in height. Ties go to the one nearest `want_x`.
func _flattest(want_x: int, width: int, scan: int, sampler: WorldGen.Sampler) -> int:
	var best_x := want_x
	var best_range := 1000000
	for step in scan * 2 + 1:
		var left := want_x + _outward(step)
		var height_range := _height_range(left, width, sampler)
		if height_range < best_range:
			best_range = height_range
			best_x = left
	return best_x


## Highest minus lowest surface row over `width` columns from `left`.
func _height_range(left: int, width: int, sampler: WorldGen.Sampler) -> int:
	var lo := 1000000
	var hi := -1000000
	for x in width:
		var y := sampler.surface_y(left + x)
		lo = mini(lo, y)
		hi = maxi(hi, y)
	return hi - lo


## Fully buried, with HIDE_MARGIN tiles of unbroken ground all round so nothing shows in a
## cave. Scans outward from the wanted spot; `near_cave` first asks for a cave within reach.
func _place_buried(p: Placement, want_x: int, depth: int, near_cave: bool, sampler: WorldGen.Sampler) -> void:
	for pass_i in (2 if near_cave else 1):
		for step_x in X_SCAN * 2 + 1:
			var x := want_x + _outward(step_x)
			var surface := sampler.surface_y(x + p.size.x / 2)
			for step_y in DEPTH_SCAN * 2 + 1:
				var cell := Vector2i(x, surface + depth + _outward(step_y))
				if not _all_ground(cell, p.size, HIDE_MARGIN, sampler):
					continue
				if near_cave and pass_i == 0 and not _has_air(cell, p.size, CAVE_REACH, sampler):
					continue
				p.cell = cell
				return
	# Nowhere fully hidden: take the spot with the least open air around it.
	var least := 1000000
	for step_x in X_SCAN * 2 + 1:
		var x := want_x + _outward(step_x)
		var surface := sampler.surface_y(x + p.size.x / 2)
		for step_y in DEPTH_SCAN * 2 + 1:
			var cell := Vector2i(x, surface + depth + _outward(step_y))
			var open := _count_air(cell, p.size, HIDE_MARGIN, sampler)
			if open < least:
				least = open
				p.cell = cell


## 0, 1, -1, 2, -2, ...
static func _outward(step: int) -> int:
	return (step + 1) / 2 * (1 if step % 2 == 1 else -1)


func _all_ground(cell: Vector2i, size: Vector2i, margin: int, sampler: WorldGen.Sampler) -> bool:
	for y in range(cell.y - margin, cell.y + size.y + margin):
		for x in range(cell.x - margin, cell.x + size.x + margin):
			if sampler.terrain(Vector2i(x, y)) == WorldGen.Tile.AIR:
				return false
	return true


func _count_air(cell: Vector2i, size: Vector2i, margin: int, sampler: WorldGen.Sampler) -> int:
	var n := 0
	for y in range(cell.y - margin, cell.y + size.y + margin):
		for x in range(cell.x - margin, cell.x + size.x + margin):
			if sampler.terrain(Vector2i(x, y)) == WorldGen.Tile.AIR:
				n += 1
	return n


func _has_air(cell: Vector2i, size: Vector2i, reach: int, sampler: WorldGen.Sampler) -> bool:
	for y in range(cell.y - reach, cell.y + size.y + reach, 2):
		for x in range(cell.x - reach, cell.x + size.x + reach, 2):
			if sampler.terrain(Vector2i(x, y)) == WorldGen.Tile.AIR:
				return true
	return false
