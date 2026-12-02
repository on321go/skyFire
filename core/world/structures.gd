class_name Structures extends RefCounted
## Structures placed on top of the generated terrain: the crashed Anvil's four hull
## sections (ShipSpecs.anvil_sections()), then the buried sites (Sites: single parts, the
## pod, the loot wreck). The base sits on level ground with gentle ground either side, near
## PlanetDef.crash_x; the nose, cargo and engines are buried at growing distance and depth.
## `placements` holds the base first, then the three sections (SECTIONS in all), then
## every site.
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
const DEEP_SCAN := 30         # and how far a buried section may go when nothing nearer is hidden
const SECTIONS := 4           # placements[0] is the base, [1] to [3] the buried sections; the sites follow
const SITE_APART := 6         # tiles of ground kept between a site and anything else that is placed
const SITE_DEPTH_WEIGHT := 3   # a site moved a tile up or down is as far from where it was wanted as one moved this many sideways
const SITE_PAD_CLEAR := 18    # tiles from the base's middle that no site's wanted spot may be moved inside: the pad and the fabricator are there
## Where the rebuilt ship's top-left tile is, from the base section's (tech spec M4 section
## 4). In the Anvil's plan the base is 6 tiles in from the left and 4 down; the engines go
## under it, so it is raised by their 2 tiles and the ship's feet stand where the base's did.
const SHIP_FROM_BASE := Vector2i(-6, -6)
const ANVIL_TILES := Vector2i(12, 10)     # the Anvil's footprint


class Placement extends RefCounted:
	var id: StringName          # the section's id in ShipSpecs.anvil_sections(); a site's own (Sites.Site.id: "delta.0")
	var part: StringName        # what it is drawn from: a section's id again, a site's kind (ShipSpecs.site_spec)
	var title: String           # its name in the player's words: "NOSE", "DELTA FIN"
	var cell: Vector2i          # top-left tile; x is canonical, the section may run across the seam
	var size: Vector2i          # in tiles, after turning
	var solid: PackedByteArray  # size.x * size.y, row-major: 1 where the hull fills the tile
	var turns: int              # quarter turns clockwise
	var flip: bool              # mirrored left-right before turning
	var shown: bool             # always drawn as hull, never hidden as ground (the base)
	var around: Array[Vector2i] # the cells touching the hull (corners count), relative to `cell`: dig these out to uncover it


var placements: Array[Placement] = []
var _ring: int
## A planet: placements[0] is the base and [1] to [3] the crashed ship's sections
## (`sections` 4), and whoever watches what is buried begins at `first` 1. Space (M6 step
## 12) has no crashed ship: every placement is a site (`sections` 0, `first` 0).
var sections: int = SECTIONS
var first: int = 1
## A buried hull tile shows once open air is this close (WorldEdits.wreck_shows). In space 1:
## a derelict's asteroid is only a tile or two thick over its hull, and it is to stay hidden
## until the rock beside it is dug (Joey, 2026-12-01).
var reveal: int = REVEAL_TILES
## Space's ship pieces and derelicts are numbered from here on in their ids ("hull3.64"),
## clear of every planet's sites (ShipSpecs.SITE_NUMBERS covers both).
const SPACE_FIRST := 64
## Space only: which placements reach into each chunk-sized square (its x and y in such
## squares -> their indices), so that the many questions asked about a cell of space
## (every loose rock asks what is solid round it) look at none of them almost always.
var _squares: Dictionary[Vector2i, PackedInt32Array] = {}
const SQUARE := 32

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


## A world with nothing placed in it: space, until its derelicts and ship pieces come
## (tech spec M6 step 12).
static func none(ring_tiles: int) -> Structures:
	var s := Structures.new()
	s._ring = ring_tiles
	return s


## Space's placements (tech spec M6 section 9, step 12): a part of the kit in every ship
## piece's lump of rock, dealt from the bag as the planet's far sites are, and the loot
## wreck's hull in every derelict's room, lying or standing as the room does. A pure
## function of the seed and the field. Laid over the terrain: the tiles of space
## themselves do not change.
static func for_space(planet: PlanetDef, world_seed: int, field: SpaceField) -> Structures:
	var key := "space:%d:%d" % [planet.get_instance_id(), world_seed]
	_lock.lock()
	var s: Structures = _cache.get(key)
	if s == null:
		s = Structures.new()
		s._ring = planet.ring_tiles()
		s.sections = 0
		s.first = 0
		s.reveal = 1
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "space sites"])
		var bag: Array[StringName] = []
		var n := 0
		for b in field.bodies:
			var p: Placement = null
			if b.kind == SpaceField.Kind.PIECE:
				if bag.is_empty():
					bag = Sites._bag([], rng)
				var kind: StringName = bag.pop_back()
				p = s._section(ShipSpecs.site_spec(kind), rng.randi() % 4, rng.randi() % 2 == 1)
				p.id = StringName("%s.%d" % [kind, SPACE_FIRST + n])
				p.part = kind
				p.cell = Vector2i((b.mid - Vector2(p.size) * 0.5).round())
			elif b.kind == SpaceField.Kind.DERELICT and not b.boxes.is_empty():
				var room := b.boxes[0]
				var lying := room.size.x > room.size.y
				p = s._section(ShipSpecs.site_spec(&"wreck"), (1 if lying else 0) + 2 * (rng.randi() % 2), rng.randi() % 2 == 1)
				p.id = StringName("wreck.%d" % (SPACE_FIRST + n))
				p.part = &"wreck"
				p.title = "DERELICT"
				p.cell = room.position + (room.size - p.size) / 2
			if p != null:
				n += 1
				s._add(p)
		for i in s.placements.size():
			var q := s.placements[i]
			for sy in range(floori(float(q.cell.y) / SQUARE), floori(float(q.cell.y + q.size.y - 1) / SQUARE) + 1):
				for sx in range(floori(float(q.cell.x) / SQUARE), floori(float(q.cell.x + q.size.x - 1) / SQUARE) + 1):
					var sq := Vector2i(sx, sy)
					if not s._squares.has(sq):
						s._squares[sq] = PackedInt32Array()
					s._squares[sq].append(i)
		_cache[key] = s
	_lock.unlock()
	return s


## True for a placement that is a site (a part, the pod, a wreck) and not one of a crashed ship's own sections.
func site(i: int) -> bool:
	return i >= sections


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
	if sections == 0:                                # space: by its square
		var x := posmod(cell.x, _ring)
		var near: Variant = _squares.get(Vector2i(x / SQUARE, floori(float(cell.y) / SQUARE)))
		if near == null:
			return -1
		for i: int in near:
			var q := placements[i]
			var qy := cell.y - q.cell.y
			var qx := x - q.cell.x
			if qy >= 0 and qy < q.size.y and qx >= 0 and qx < q.size.x and q.solid[qy * q.size.x + qx] != 0:
				return i
		return -1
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

	# The sites, in the list's order: each takes the first hidden spot near where it is
	# wanted that is clear of everything placed before it.
	var mid := base.cell.x + base.size.x / 2
	for site in Sites.list(world_seed, planet):
		var p := _section(ShipSpecs.site_spec(site.kind), site.turns, site.flip)
		p.id = site.id
		var scan := clampi(absi(site.dist) - SITE_PAD_CLEAR, 4, X_SCAN)
		if site.picked and absi(site.dist) > Sites.ANVIL_ZONE:   # at an end: not back into the Anvil's area, not out of the drones' reach
			scan = clampi(mini(absi(site.dist) - Sites.ANVIL_ZONE, Sites.END_FAR - absi(site.dist)), 4, X_SCAN)
		var want_x := (mid if site.zone == 0 else planet.zone_middle(site.zone)) + site.dist - p.size.x / 2
		_band = _band_for(planet, site.zone, want_x + p.size.x / 2, p.size.x)
		_own_columns = site.zone != 0                # away from home no site lies over another: every shaft is clear to the sky
		want_x = clampi(want_x, _band.x, _band.y)
		if site.depth < 0:
			_place_site_tip(p, want_x, site.depth, scan, sampler)
		else:
			_place_site(p, want_x, site.depth, scan, sampler)
		_add(p)
	_band = NO_BAND
	_own_columns = false
	_air.clear()                                     # only for the placing
	_nearby.clear()
	_nearby_set = false


## On a planet of zones, the first columns a site `wide` tiles across may take: its side
## of its zone's landing ground, GROUND_CLEAR tiles clear of the flat and of the border
## ridge (tech spec M5 sections 3 and 8). (lowest, highest). Anywhere with no zones.
const GROUND_CLEAR := 4
const NO_BAND := Vector2i(-(1 << 30), 1 << 30)
var _band := NO_BAND
var _own_columns := false         # while placing: a site keeps SITE_APART columns from everything placed, however deep either lies
static func _band_for(planet: PlanetDef, zone: int, centre: int, wide: int) -> Vector2i:
	if planet.zone_count <= 0:
		return NO_BAND
	var middle := planet.zone_middle(zone)
	var flat := (planet.landing_half_tiles if LandingGrounds.has(planet) else 0) + GROUND_CLEAR
	var edge := planet.zone_tiles() / 2 - Landforms.RIDGE_WIDE / 2 - GROUND_CLEAR
	if centre >= middle:
		return Vector2i(middle + flat + 1, middle + edge - wide)
	return Vector2i(middle - edge, middle - flat - wide)


## True if section or site `i` is a site: not one of the crashed ship's own sections.
static func is_site(i: int) -> bool:
	return i >= SECTIONS


func _section(spec: Dictionary, turns: int, flip: bool) -> Placement:
	var fp := ShipSpecs.footprint(spec)
	var grid := turned(fp["size"], fp["solid"], turns, flip)
	var p := Placement.new()
	p.id = spec["id"]
	p.part = spec["id"]
	p.title = spec["name"]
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
	for pass_i in (3 if near_cave else 2):               # the last pass looks DEEP_SCAN up and down: under a cavern the usual reach finds no unbroken ground (found at the switch, step 23: 3 seeds in 22 left the engines showing)
		var deep := pass_i == (2 if near_cave else 1)
		var reach := mini(DEEP_SCAN, depth - HIDE_MARGIN - 1) if deep else DEPTH_SCAN
		for step_x in X_SCAN * 2 + 1:
			var x := want_x + _outward(step_x)
			var surface := sampler.surface_y(x + p.size.x / 2)
			for step_y in reach * 2 + 1:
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


## A site with a tip showing: as the nose (_place_tip), on the flattest stretch within
## `x_scan` that is SITE_APART clear of everything placed before it; ties go to the nearest.
func _place_site_tip(p: Placement, want_x: int, depth: int, x_scan: int, sampler: WorldGen.Sampler) -> void:
	p.cell = Vector2i(want_x, sampler.surface_y(want_x + p.size.x / 2) + depth)
	_near_placed(want_x, p.size.x, x_scan)
	var best := 1000000
	for step in x_scan * 2 + 1:
		var x := want_x + _outward(step)
		if x < _band.x or x > _band.y:
			continue
		var cell := Vector2i(x, sampler.surface_y(x + p.size.x / 2) + depth)
		var height_range := _height_range(x, p.size.x, sampler)
		if height_range < best and _clear_of_placed(cell, p.size, SITE_APART):
			best = height_range
			p.cell = cell


## A site: fully buried like a section, and SITE_APART tiles clear of everything placed
## before it. Of the spots that fit, the one nearest where it is wanted, a tile of depth
## counting as SITE_DEPTH_WEIGHT tiles sideways, so that a shallow site stays shallow.
## If none is fully hidden, the nearest clear spot with the least open air round it.
func _place_site(p: Placement, want_x: int, depth: int, x_scan: int, sampler: WorldGen.Sampler) -> void:
	p.cell = Vector2i(want_x, sampler.surface_y(want_x + p.size.x / 2) + depth)      # if nothing at all is clear
	_near_placed(want_x, p.size.x, x_scan)
	var spots: Array[Vector3i] = []                  # (cost, x, y), nearest first
	for step_x in x_scan * 2 + 1:
		var dx := _outward(step_x)
		if want_x + dx < _band.x or want_x + dx > _band.y:
			continue
		var surface := sampler.surface_y(want_x + dx + p.size.x / 2)
		for step_y in DEPTH_SCAN * 2 + 1:
			var dy := _outward(step_y)
			var cell := Vector2i(want_x + dx, surface + depth + dy)
			if _clear_of_placed(cell, p.size, SITE_APART):
				spots.append(Vector3i(absi(dx) + absi(dy) * SITE_DEPTH_WEIGHT, cell.x, cell.y))
	spots.sort()                                     # by cost, then x, then y: no ties left to chance
	for spot in spots:
		if _all_ground(Vector2i(spot.y, spot.z), p.size, HIDE_MARGIN, sampler):
			p.cell = Vector2i(spot.y, spot.z)
			return
	var least := 1000000
	for spot in spots:
		var open := _count_air(Vector2i(spot.y, spot.z), p.size, HIDE_MARGIN, sampler, least)
		if open < least:
			least = open
			p.cell = Vector2i(spot.y, spot.z)


## True if the rectangle is at least `apart` tiles from every placement's (negative: not asked).
func _clear_of_placed(cell: Vector2i, size: Vector2i, apart: int) -> bool:
	if apart < 0:
		return true
	for q in (_nearby if _nearby_set else placements):
		if not _own_columns and (cell.y >= q.cell.y + q.size.y + apart or q.cell.y >= cell.y + size.y + apart):
			continue
		var dx := posmod(cell.x - q.cell.x + _ring / 2, _ring) - _ring / 2       # how far right of q it starts, the short way round
		if dx < q.size.x + apart and -dx < size.x + apart:
			return false
	return true


## While one site is placed: the placements near enough sideways to matter to any spot
## within `scan` of `want_x`. The rest are never in its way, and there are a thousand
## spots to try for each of 59 sites.
var _nearby: Array[Placement] = []
var _nearby_set := false
func _near_placed(want_x: int, wide: int, scan: int) -> void:
	_nearby.clear()
	_nearby_set = true
	for q in placements:
		var dx := posmod(want_x - q.cell.x + _ring / 2, _ring) - _ring / 2
		if dx < q.size.x + SITE_APART + scan and -dx < wide + SITE_APART + scan:
			_nearby.append(q)


## 0, 1, -1, 2, -2, ...
static func _outward(step: int) -> int:
	return (step + 1) / 2 * (1 if step % 2 == 1 else -1)


## True if the generated ground at a cell is open air. Remembered while a world's
## structures are placed: the spots tried for one site overlap almost wholly, and a planet
## of zones places 63 things (asked afresh every time, a world took two seconds to make
## and the slot picker froze for as long a save; Joey, 2026-11-23). The answer is the
## sampler's own, so nothing is placed anywhere else for it.
var _air: Dictionary[Vector2i, bool] = {}
func _is_air(cell: Vector2i, sampler: WorldGen.Sampler) -> bool:
	var known: Variant = _air.get(cell)
	if known != null:
		return known
	var open := sampler.terrain(cell) == WorldGen.Tile.AIR
	_air[cell] = open
	return open


func _all_ground(cell: Vector2i, size: Vector2i, margin: int, sampler: WorldGen.Sampler) -> bool:
	for y in range(cell.y - margin, cell.y + size.y + margin):
		for x in range(cell.x - margin, cell.x + size.x + margin):
			if _is_air(Vector2i(x, y), sampler):
				return false
	return true


## `stop_at`: counting stops there (the caller only wants to know if it is fewer).
func _count_air(cell: Vector2i, size: Vector2i, margin: int, sampler: WorldGen.Sampler, stop_at: int = 1 << 30) -> int:
	var n := 0
	for y in range(cell.y - margin, cell.y + size.y + margin):
		for x in range(cell.x - margin, cell.x + size.x + margin):
			if _is_air(Vector2i(x, y), sampler):
				n += 1
				if n >= stop_at:
					return n
	return n


func _has_air(cell: Vector2i, size: Vector2i, reach: int, sampler: WorldGen.Sampler) -> bool:
	for y in range(cell.y - reach, cell.y + size.y + reach, 2):
		for x in range(cell.x - reach, cell.x + size.x + reach, 2):
			if _is_air(Vector2i(x, y), sampler):
				return true
	return false
