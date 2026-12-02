class_name SpaceField extends RefCounted
## Everything that is placed in space (tech spec M6 sections 4, 5 and 5b): the bodies of
## tiles (small rocks, rocks, giants, junk, the lumps ship pieces lie in), the room kept for
## derelicts, the planets' discs, the clear lanes, the canisters, and where the loose
## things begin. A pure function of (the space world's planet, its seed), as Structures is
## of a planet: nothing is stored, and a save stays a table of edits. One a world, built
## once, then shared read-only between threads (WorldGen.Sampler asks for it).
##
## A place is in tiles from the field's north-west corner, which is the world's cell
## (0, 0). The world's ring is a zone wider than the field, so its wrap is never met.
##
## The rules, each held by tests/test_space_field.gd:
##   1. no two bodies touch (SpaceDef.apart_tiles of open space between them);
##   2. a lane at least SpaceDef.lane_tiles wide runs through every row of zones and every
##      column, from barrier to barrier, with nothing fixed on it;
##   3. nothing fixed lies within SpaceDef.planet_clear_tiles of a planet's air;
##   4. a body lies wholly in one zone, and clear of the barrier;
##   5. no long stretch is empty: wherever a ship flies, something fixed comes into the
##      WIDE view within a few seconds (Joey, 2026-11-29: 14 s at WIDE with no rock in
##      sight "is way too long"). Islands are spread through every zone (each is put, of
##      several places tried, where it is furthest from every other), and then every box
##      of SpaceDef.sight_box that is still empty is given a rock with small ones round it.
##
## A body's shape is worked out, not stored: a rock is an outline by angle round its
## middle (`radii`), junk a few plates (`boxes`). What a cell of it is made of is the
## sampler's (WorldGen.Sampler), from how deep in the body the cell lies.

enum Kind { SMALL, ROCK, GIANT, JUNK, DERELICT, PIECE }
const KIND_NAMES: PackedStringArray = ["small rock", "rock", "giant", "junk", "derelict", "ship piece"]
## The columns of `asked` and `placed`: the six kinds, then these two.
const CANISTERS := 6
const LOOSE := 7
const COUNTS := 8

const BUCKET := WorldCoords.CHUNK_TILES    # bodies are looked up by the chunk-sized square they reach into
const EDGE := 2.0                # tiles kept between a body and its zone's border
## A lane wanders, so the room kept beside it is measured straight up or across and made
## this much more: its slope is never over 0.4, and 1.08 is over sqrt(1 + 0.4 * 0.4).
const LANE_SLACK := 1.08
const LANE_WANDER := 19.0        # tiles a lane strays from its line at most: the two waves below
const TRIES := 80                # places tried for one body before it is given up


class Body extends RefCounted:
	var kind: int
	var zone: int
	var mid: Vector2             # tiles
	var reach: float             # no cell of it has its middle further than this from `mid`
	var cell: Vector2i           # its box: top-left tile
	var size: Vector2i
	var radii := PackedFloat32Array()      # a rock's outline: its radius by angle, from west round by north
	var boxes: Array[Rect2i] = []          # junk: its plates. A derelict: the room kept for its hull
	var salt: int = 0            # its own roll, for what it is made of

	## How many tiles in from its skin `at` lies (measured along the line from its middle);
	## 0 or less outside it. Junk and a derelict's room: 1 inside.
	func depth(at: Vector2i) -> float:
		if kind == Kind.DERELICT and not boxes.is_empty():
			# A derelict lies buried in an asteroid of its own (Joey, 2026-12-01: "I would much
			# rather have them buried in an asteroid so the user has to dig them out ... parts of
			# a ship popping out of the asteroid as a clue"): a lumpy slab of rock that fills its
			# room, a tile or more of it over the hull's long sides (in space a hull tile shows only
			# with open space beside it: Structures.reveal),
			# ragged at its ends, and with a bite out of each long side, placed by the body's own
			# roll, where a patch of hull shows.
			var room := boxes[0]
			var half := Vector2(room.size) * 0.5
			var off := Vector2(at.x + 0.5, at.y + 0.5) - (Vector2(room.position) + half)
			var n := Vector2(off.x / half.x, off.y / half.y)
			var far := sqrt(sqrt(n.x * n.x * n.x * n.x + n.y * n.y * n.y * n.y))      # rounder than a box, squarer than a ball
			if far >= 1.0:
				return 0.0
			var lying := half.x >= half.y
			var angle := atan2(n.y, n.x)
			var along := cos(angle) if lying else sin(angle)                       # 1 at the ends, 0 over the long sides
			var roll_a := float(salt % 628) * 0.01
			var roll_b := float((salt / 628) % 628) * 0.01
			var skin := 0.92 - 0.035 * (1.0 + sin(3.0 * angle + roll_a)) - 0.07 * along * along * (1.0 + sin(5.0 * angle + roll_b))
			var bite := (PI * 0.5 if lying else 0.0) + (PI if (salt / 394384) % 2 == 1 else 0.0) + (float((salt / 788768) % 41) - 20.0) * 0.01
			skin -= 0.42 * pow(absf(cos(angle - bite)), 30.0)                     # and its twin on the far side: a hull is not whole on both
			return maxf((skin - far) * minf(half.x, half.y), 0.0)
		if not boxes.is_empty():
			for b in boxes:
				if b.has_point(at):
					return 1.0
			return 0.0
		var dx := at.x + 0.5 - mid.x
		var dy := at.y + 0.5 - mid.y
		var dd := dx * dx + dy * dy
		if dd >= reach * reach:
			return 0.0
		var n := radii.size()
		var t := (atan2(dy, dx) + PI) / TAU * n
		var i := int(t) % n
		return lerpf(radii[i], radii[(i + 1) % n], t - floorf(t)) - sqrt(dd)

	## False only if no cell of a rock can lie in `box` (tiles): the square is further from
	## its middle than the outline reaches anywhere in the square's direction.
	func may_reach(box: Rect2) -> bool:
		var nearest := mid.clamp(box.position, box.end)
		var dd := mid.distance_squared_to(nearest)
		if dd >= reach * reach:
			return false
		if dd <= 1.0:
			return true                              # its middle is in the square, or beside it
		var toward := (box.get_center() - mid).angle()
		var lo := 0.0
		var hi := 0.0
		for corner: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
			var off := angle_difference(toward, (corner - mid).angle())
			lo = minf(lo, off)
			hi = maxf(hi, off)
		var n := radii.size()
		var from := floori((toward + lo + PI) / TAU * n) - 1
		var to := ceili((toward + hi + PI) / TAU * n) + 1
		var far := sqrt(dd) - 1.0                    # a cell counts by its middle: a tile of slack
		for i in range(from, to + 1):
			if radii[posmod(i, n)] > far:
				return true
		return false

	## True for a body the generator makes tiles for: every kind (a derelict is the asteroid its hull lies buried in).
	func has_tiles() -> bool:
		return true


## A planet in the field: a disc at its zone's middle, drawn and not tiles.
class Disc extends RefCounted:
	var zone: int
	var planet: StringName
	var mid: Vector2
	var radius: float
	var air: float               # how far its air reaches beyond the disc
	var keep: float              # nothing fixed has any part nearer its middle than this


## A clear way through the field, from barrier to barrier.
class Lane extends RefCounted:
	var across: bool             # true: it runs west to east through a row of zones; false: north to south through a column
	var index: int               # which row, or column
	var base: float              # the row (or column) it keeps to, tiles
	var a1: float
	var l1: float
	var p1: float
	var a2: float
	var l2: float
	var p2: float

	## Its middle, tiles, where it is `along` tiles from the field's west (or north) edge.
	func at(along: float) -> float:
		return base + a1 * sin(TAU * along / l1 + p1) + a2 * sin(TAU * along / l2 + p2)


## Where a loose thing begins (section 5b). Px, as everything that moves is.
class Drift extends RefCounted:
	var zone: int
	var kind: int = 0             # LooseField.Kind: a rock, debris, a crate
	var salt: int = 0             # its own roll: its outline, and how it breaks
	var pos: Vector2
	var vel: Vector2
	var spin: float
	var radius: float
	var weight: float


var def: SpaceDef
var size: Vector2i               # the field, tiles
var bodies: Array[Body] = []
var discs: Array[Disc] = []
var lanes: Array[Lane] = []
var canisters := PackedVector2Array()      # tiles
var canister_zones := PackedInt32Array()
var loose: Array[Drift] = []
var asked: Array[PackedInt32Array] = []    # a zone: how many of each its look asks for (COUNTS columns)
var placed: Array[PackedInt32Array] = []   # and how many found room
var made_ms: int = 0             # how long it took to make

var _ring: int
var _cols: int                   # buckets across
var _rows: int
var _buckets: Array[PackedInt32Array] = []
var _inset: Array[Rect2] = []    # a zone: the square a body must lie wholly inside
var _bands: Array[Vector3] = []  # a zone: its belt's angle (x) and half width (y); z: 1 if it has one
var hearts := PackedVector2Array()         # the middle of every island (a big rock's, a giant's), tiles
var filled: int = 0              # how many bare stretches were given a rock of their own (rule 5)

static var _cache: Dictionary[String, SpaceField] = {}
static var _lock := Mutex.new()


## The field of one world of space. Keyed by the PlanetDef instance, as Structures is.
static func for_world(planet: PlanetDef, world_seed: int) -> SpaceField:
	var key := "%d:%d" % [planet.get_instance_id(), world_seed]
	_lock.lock()
	var f: SpaceField = _cache.get(key)
	if f == null:
		f = make(planet, world_seed)
		_cache[key] = f
	_lock.unlock()
	return f


static func clear_cache() -> void:
	_lock.lock()
	_cache.clear()
	_lock.unlock()


## A field made afresh, not kept (for_world is the one to ask).
static func make(planet: PlanetDef, world_seed: int) -> SpaceField:
	var f := SpaceField.new()
	var t0 := Time.get_ticks_usec()
	f._build(planet, world_seed)
	f.made_ms = int((Time.get_ticks_usec() - t0) / 1000)
	return f


## The body that has (or keeps) this cell, as an index into `bodies`, or -1. x may be on any lap.
func index_at(cell: Vector2i) -> int:
	var x := posmod(cell.x, _ring)
	if x >= size.x or cell.y < 0 or cell.y >= size.y:
		return -1
	var at := Vector2i(x, cell.y)
	for i in _buckets[(cell.y / BUCKET) * _cols + x / BUCKET]:
		if bodies[i].depth(at) > 0.0:
			return i
	return -1


## How many tiles in from its body's skin `cell` lies; 0 outside every body of tiles.
func depth_at(cell: Vector2i) -> float:
	var at := Vector2i(posmod(cell.x, _ring), cell.y)
	if at.x >= size.x or at.y < 0 or at.y >= size.y:
		return 0.0
	for i in _buckets[(at.y / BUCKET) * _cols + at.x / BUCKET]:
		if bodies[i].has_tiles():
			var d := bodies[i].depth(at)
			if d > 0.0:
				return d
	return 0.0


## The bodies that may reach into the chunk-sized square `cell` is in (indices into
## `bodies`): for a caller that wants each one's depth itself. x in the field, not wrapped.
func near(cell: Vector2i) -> PackedInt32Array:
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return PackedInt32Array()
	return _buckets[(cell.y / BUCKET) * _cols + cell.x / BUCKET]


## True when any body of tiles reaches into the square of `side` tiles whose top-left is
## `origin`: a rock by its outline toward the square (Body.may_reach), junk by its plates.
## A chunk this is false for is empty space, and need never be made. (True does not
## quite promise a tile in the square: the outline is taken at its widest there.)
func touches(origin: Vector2i, side: int) -> bool:
	var x0 := posmod(origin.x, _ring)
	if x0 + side > _ring and _touches(Vector2i(0, origin.y), x0 + side - _ring, side):
		return true                               # the square runs over the ring's seam: its far part
	return _touches(Vector2i(x0, origin.y), side, side)


## True if a planet's disc reaches into `box` (tiles).
func planet_in(box: Rect2i) -> bool:
	for d in discs:
		if d.mid.distance_to(d.mid.clamp(Vector2(box.position), Vector2(box.end))) < d.radius:
			return true
	return false


## True if any body of tiles reaches into `box` (tiles; in the field, not wrapped).
func any_in(box: Rect2i) -> bool:
	return _touches(box.position, box.size.x, box.size.y)


func _touches(origin: Vector2i, wide: int, tall: int) -> bool:
	var box := Rect2i(origin, Vector2i(wide, tall)).intersection(Rect2i(Vector2i.ZERO, size))
	if box.size.x <= 0 or box.size.y <= 0:
		return false
	for by in range(box.position.y / BUCKET, (box.end.y - 1) / BUCKET + 1):
		for bx in range(box.position.x / BUCKET, (box.end.x - 1) / BUCKET + 1):
			for i in _buckets[by * _cols + bx]:
				var b := bodies[i]
				if not b.has_tiles():
					continue
				if b.boxes.is_empty():
					if b.may_reach(Rect2(box)):
						return true
				else:
					for plate in b.boxes:
						if plate.intersects(box):
							return true
	return false


## The disc whose air `pos` (tiles) is in, as an index into `discs`, or -1.
func disc_at(pos: Vector2) -> int:
	for i in discs.size():
		if pos.distance_to(discs[i].mid) < discs[i].radius + discs[i].air:
			return i
	return -1


## Everything that makes the tiles of space, as bytes: for the fingerprint, and to tell
## two fields apart.
func signature() -> PackedByteArray:
	var out := []
	for b in bodies:
		out.append([b.kind, b.zone, b.mid, b.reach, b.cell, b.size, b.radii, b.boxes, b.salt])
	for d in discs:
		out.append([String(d.planet), d.mid, d.radius, d.air])
	return var_to_bytes(out)


## The rest of it (lanes, canisters, the loose things' beginnings), the same way.
func signature_of_the_rest() -> PackedByteArray:
	var out := []
	for l in lanes:
		out.append([l.across, l.index, l.base, l.a1, l.l1, l.p1, l.a2, l.l2, l.p2])
	out.append(canisters)
	for d in loose:
		out.append([d.zone, d.kind, d.salt, d.pos, d.vel, d.spin, d.radius, d.weight])
	return var_to_bytes(out)


func _build(planet: PlanetDef, world_seed: int) -> void:
	def = planet.space
	_ring = planet.ring_tiles()
	size = def.field_tiles()
	_cols = ceili(size.x / float(BUCKET))
	_rows = ceili(size.y / float(BUCKET))
	_buckets.resize(_cols * _rows)
	var zones := def.cells.size()
	# the square a body must keep inside: its zone, less the barrier on a side that has one
	for z in zones:
		var r := Rect2(SpaceZones.rect(def, z))
		var grow := PackedFloat32Array([EDGE, EDGE, EDGE, EDGE])
		for side in SpaceZones.STEPS.size():
			if SpaceZones.barred(def, z, side):
				grow[side] += def.barrier_tiles
		_inset.append(Rect2(r.position + Vector2(grow[SpaceZones.Side.WEST], grow[SpaceZones.Side.NORTH]),
			r.size - Vector2(grow[SpaceZones.Side.WEST] + grow[SpaceZones.Side.EAST], grow[SpaceZones.Side.NORTH] + grow[SpaceZones.Side.SOUTH])))
		asked.append(PackedInt32Array())
		asked[z].resize(COUNTS)
		placed.append(PackedInt32Array())
		placed[z].resize(COUNTS)
	# 1. the planets
	for z in zones:
		var c := def.cells[z]
		if c.planet != &"":
			var d := Disc.new()
			d.zone = z
			d.planet = c.planet
			d.mid = SpaceZones.middle(def, z)
			d.radius = c.disc_tiles
			d.air = c.air_tiles
			d.keep = d.radius + d.air + def.planet_clear_tiles
			discs.append(d)
	# 2. the lanes: one through every row of zones and one through every column
	var grid := def.grid()
	for across: bool in [true, false]:
		for i in (grid.y if across else grid.x):
			lanes.append(_lane(world_seed, across, i))
	# 3. the bodies, a zone at a time, the biggest first
	for z in zones:
		var look := def.cells[z].look
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "space", z])
		_bands.append(Vector3(rng.randf_range(-0.5, 0.5), def.belt_half * def.zone_tiles(), 1.0 if look.belt > 0.0 else 0.0))
		asked[z][Kind.GIANT] = look.giants
		for i in look.giants:
			_place_island(rng, z, Kind.GIANT, look.belt)
		asked[z][Kind.DERELICT] = look.derelicts
		for i in look.derelicts:
			_place_derelict(rng, z)
		asked[z][Kind.PIECE] = look.ship_pieces
		for i in look.ship_pieces:
			_place_rock(rng, z, Kind.PIECE, rng.randi_range(def.piece_size.x, def.piece_size.y), 0.0, TRIES)
		for i in look.islands:
			_place_island(rng, z, Kind.ROCK, 0.0)
		asked[z][Kind.ROCK] += look.rocks
		for i in look.rocks:
			_place_rock(rng, z, Kind.ROCK, rng.randi_range(def.rock_size.x, def.rock_size.y), look.belt, TRIES)
		asked[z][Kind.JUNK] = look.junk
		for i in look.junk:
			_place_junk(rng, z)
		asked[z][Kind.SMALL] += look.small_rocks
		var left := look.small_rocks
		while left > 0:                              # in clusters
			var n := mini(left, rng.randi_range(def.cluster_size.x, def.cluster_size.y))
			left -= n
			var heart := _spot(rng, z, look.belt)
			for attempt in TRIES:                    # a cluster begins where a small rock has room
				if _fits(heart, def.small_size.y * 0.5, z):
					break
				heart = _spot(rng, z, look.belt)
			for i in n:
				_place_rock(rng, z, Kind.SMALL, rng.randi_range(def.small_size.x, def.small_size.y), 0.0, TRIES, heart)
	# 3b. no long stretch is empty (rule 5): a rock and a few small ones wherever a box is still bare
	var fill := RandomNumberGenerator.new()
	fill.seed = hash([world_seed, "space fill"])
	for box_size: Vector2i in [def.sight_box, Vector2i(def.sight_box.y, def.sight_box.x)]:
		for y in range(0, size.y - box_size.y + 1, def.sight_step):
			for x in range(0, size.x - box_size.x + 1, def.sight_step):
				var box := Rect2i(x, y, box_size.x, box_size.y)
				if any_in(box) or planet_in(box):
					continue
				for attempt in TRIES * 4:
					var at := Vector2(fill.randi_range(box.position.x + 14, box.end.x - 14), fill.randi_range(box.position.y + 14, box.end.y - 14)) + Vector2(0.5, 0.5)
					var z := SpaceZones.of(def, at)
					var b := _new_rock(fill, maxi(z, 0), Kind.ROCK, fill.randi_range(def.rock_size.x, (def.rock_size.x + def.rock_size.y) / 2))
					if z < 0 or not _fits(at, b.reach, z):
						continue
					asked[z][Kind.ROCK] += 1
					_settle(b, at)
					hearts.append(at)
					filled += 1
					var smalls := fill.randi_range(def.cluster_size.x, def.cluster_size.y)
					asked[z][Kind.SMALL] += smalls
					for i in smalls:
						_place_rock(fill, z, Kind.SMALL, fill.randi_range(def.small_size.x, def.small_size.y), 0.0, TRIES, at, b.reach, b.reach + def.cluster_spread)
					break
	# 4. what is not tiles, from rolls of its own: a change to it moves no body
	for z in zones:
		var look := def.cells[z].look
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "space loose", z])
		asked[z][CANISTERS] = look.canisters
		for i in look.canisters:
			for attempt in TRIES:
				var at := _spot(rng, z, 0.0)
				if _fits(at, 3.0, z, false, def.apart_tiles - def.planet_clear_tiles):
					canisters.append(at)
					canister_zones.append(z)
					placed[z][CANISTERS] += 1
					break
		asked[z][LOOSE] = look.loose
		for i in look.loose:
			var d := Drift.new()
			d.zone = z
			d.salt = rng.randi() & 0x7fffffff
			# what it is: where there is junk, a good share is debris off it, and crates; elsewhere nearly all are rocks
			var junky := clampf(look.junk / 40.0, 0.0, 1.0)
			var roll := rng.randf()
			d.kind = 2 if roll < lerpf(0.05, 0.12, junky) else (1 if roll < lerpf(0.12, 0.5, junky) else 0)
			d.radius = rng.randf_range(def.loose_radius.x, def.loose_radius.y)
			if d.kind == 2:
				d.radius = 16.0                      # a crate: one size
			d.weight = d.radius * d.radius / 40.0
			d.vel = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, def.loose_speed)
			d.spin = rng.randf_range(-0.6, 0.6)
			for attempt in TRIES:
				var at := _spot(rng, z, look.belt)
				if _fits(at, d.radius / WorldCoords.TILE_PX, z, false, 1.0 - def.planet_clear_tiles, 1.0):
					d.pos = at * WorldCoords.TILE_PX
					loose.append(d)
					placed[z][LOOSE] += 1
					break
	# 5. more drifting rocks (SpaceDef.drift_rocks), after everything else: the ones above keep their places in the list
	for z in zones:
		var look := def.cells[z].look
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "space drift rocks", z])
		var more := roundi(look.loose * def.drift_rocks)
		asked[z][LOOSE] += more
		for i in more:
			var d := Drift.new()
			d.zone = z
			d.salt = rng.randi() & 0x7fffffff
			d.radius = rng.randf_range(def.loose_radius.x, def.loose_radius.y)
			d.weight = d.radius * d.radius / 40.0
			d.vel = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, def.loose_speed)
			d.spin = rng.randf_range(-0.6, 0.6)
			for attempt in TRIES:
				var at := _spot(rng, z, look.belt)
				if _fits(at, d.radius / WorldCoords.TILE_PX, z, false, 1.0 - def.planet_clear_tiles, 1.0):
					d.pos = at * WorldCoords.TILE_PX
					loose.append(d)
					placed[z][LOOSE] += 1
					break


## A lane through row (or column) `index` of the grid: a line a fifth of the way into the
## zones or four fifths, clear of any planet there, and wandering a little.
func _lane(world_seed: int, across: bool, index: int) -> Lane:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "space lane", across, index])
	var side := float(def.zone_tiles())
	var l := Lane.new()
	l.across = across
	l.index = index
	l.a1 = 12.0
	l.l1 = rng.randf_range(380.0, 520.0)
	l.p1 = rng.randf_range(0.0, TAU)
	l.a2 = LANE_WANDER - l.a1
	l.l2 = rng.randf_range(230.0, 300.0)
	l.p2 = rng.randf_range(0.0, TAU)
	var room := def.lane_tiles * 0.5 * LANE_SLACK + LANE_WANDER + 2.0
	for attempt in 40:
		var share := rng.randf_range(0.13, 0.25)
		if rng.randf() < 0.5:
			share = 1.0 - share
		l.base = (index + share) * side
		var clear := true
		for d in discs:
			if absf((d.mid.y if across else d.mid.x) - l.base) < d.radius + d.air + room:
				clear = false
		if clear:
			break
	return l


## A place in a zone to try: anywhere in it, or (with the chance `belt`) in its band.
func _spot(rng: RandomNumberGenerator, zone: int, belt: float) -> Vector2:
	var r := _inset[zone]
	if belt > 0.0 and rng.randf() < belt:
		var band := _bands[zone]
		var dir := Vector2.from_angle(band.x)
		var mid := r.get_center()
		for attempt in 20:
			var at := mid + dir * rng.randf_range(-0.75, 0.75) * r.size.x + dir.orthogonal() * (rng.randf() + rng.randf() - 1.0) * band.y
			if r.has_point(at):
				return at.floor() + Vector2(0.5, 0.5)
	return Vector2(floorf(rng.randf_range(r.position.x, r.end.x)), floorf(rng.randf_range(r.position.y, r.end.y))) + Vector2(0.5, 0.5)


## True where a round thing of `reach` tiles about `mid` breaks none of the rules.
## `on_lanes`: it must keep off the lanes (everything fixed must). `planet_extra`: tiles
## added to the room kept round a planet's air (negative for what may lie nearer).
## `apart`: the open space kept to any body (SpaceDef.apart_tiles if not given).
func _fits(mid: Vector2, reach: float, zone: int, on_lanes: bool = true, planet_extra: float = 0.0, apart: float = -1.0) -> bool:
	var r := _inset[zone]
	if mid.x - reach < r.position.x or mid.y - reach < r.position.y or mid.x + reach > r.end.x or mid.y + reach > r.end.y:
		return false
	for d in discs:
		if mid.distance_to(d.mid) < d.keep + planet_extra + reach:
			return false
	if on_lanes:
		for l in lanes:
			var off := absf((mid.y if l.across else mid.x) - l.at(mid.x if l.across else mid.y))
			if off < (reach + def.lane_tiles * 0.5 + 1.0) * LANE_SLACK:
				return false
	if apart < 0.0:
		apart = def.apart_tiles
	var far := reach + apart
	for by in range(maxi(floori((mid.y - far) / BUCKET), 0), mini(floori((mid.y + far) / BUCKET), _rows - 1) + 1):
		for bx in range(maxi(floori((mid.x - far) / BUCKET), 0), mini(floori((mid.x + far) / BUCKET), _cols - 1) + 1):
			for i in _buckets[by * _cols + bx]:
				var b := bodies[i]
				if mid.distance_to(b.mid) < far + b.reach:
					return false
	return true


func _add(b: Body) -> void:
	var i := bodies.size()
	bodies.append(b)
	placed[b.zone][b.kind] += 1
	# by its reach, not its box: a body of boxes reaches further than its box does, and _fits looks for it there
	for by in range(maxi(floori((b.mid.y - b.reach) / BUCKET), 0), mini(floori((b.mid.y + b.reach) / BUCKET), _rows - 1) + 1):
		for bx in range(maxi(floori((b.mid.x - b.reach) / BUCKET), 0), mini(floori((b.mid.x + b.reach) / BUCKET), _cols - 1) + 1):
			_buckets[by * _cols + bx].append(i)


## An island: a big rock at its heart (or a giant), put where it is furthest from every
## other island and planet of several places tried, then rocks and small rocks round it.
func _place_island(rng: RandomNumberGenerator, zone: int, kind: Kind, belt: float) -> void:
	var giant := kind == Kind.GIANT
	var b := _new_rock(rng, zone, kind, rng.randf_range(def.giant_size.x, def.giant_size.y) if giant else float(rng.randi_range((def.rock_size.x + def.rock_size.y) / 2, def.rock_size.y)))
	if not giant:
		asked[zone][Kind.ROCK] += 1
	var best := Vector2(INF, INF)
	var best_far := -1.0
	for attempt in def.island_tries * (4 if giant else 1):
		var at := _spot(rng, zone, belt)
		if not _fits(at, b.reach, zone):
			continue
		var far := INF                               # to the nearest island's heart, or planet's edge
		for h in hearts:
			far = minf(far, at.distance_to(h))
		for d in discs:
			far = minf(far, at.distance_to(d.mid) - d.radius)
		if far > best_far:
			best_far = far
			best = at
		if giant and attempt >= def.island_tries and best_far >= 0.0:
			break
	if best.x == INF:
		return
	_settle(b, best)
	hearts.append(best)
	var rocks := rng.randi_range(def.giant_rocks.x, def.giant_rocks.y) if giant else rng.randi_range(def.island_rocks.x, def.island_rocks.y)
	var smalls := rng.randi_range(def.giant_smalls.x, def.giant_smalls.y) if giant else rng.randi_range(def.island_smalls.x, def.island_smalls.y)
	var spread := def.giant_spread if giant else def.island_spread
	asked[zone][Kind.ROCK] += rocks
	asked[zone][Kind.SMALL] += smalls
	for i in rocks:                                  # the rocks nearer in, and none bigger than the middle of their size
		_place_rock(rng, zone, Kind.ROCK, rng.randi_range(def.rock_size.x, (def.rock_size.x + def.rock_size.y) / 2), 0.0, TRIES, best, b.reach, b.reach + spread * 0.7)
	for i in smalls:
		_place_rock(rng, zone, Kind.SMALL, rng.randi_range(def.small_size.x, def.small_size.y), 0.0, TRIES, best, b.reach, b.reach + spread)


## A rock of `across` tiles at its widest, with its outline, not yet anywhere.
func _new_rock(rng: RandomNumberGenerator, zone: int, kind: Kind, across: float) -> Body:
	var b := Body.new()
	b.kind = kind
	b.zone = zone
	b.salt = rng.randi() & 0x7fffffff
	b.reach = across * 0.5
	match kind:
		Kind.GIANT:
			b.radii = _outline(rng, b.reach, 192, 6, 0.34, rng.randf_range(1.0, 1.35))
		Kind.SMALL:
			b.radii = _outline(rng, b.reach, 16, 2, 0.22, rng.randf_range(1.0, 1.25))
		_:
			b.radii = _outline(rng, b.reach, 48, 4, 0.26, rng.randf_range(1.0, 1.3))
	return b


## Puts a rock at `at` and into the field.
func _settle(b: Body, at: Vector2) -> void:
	b.mid = at
	b.cell = Vector2i(floori(at.x - b.reach), floori(at.y - b.reach))
	b.size = Vector2i(ceili(at.x + b.reach), ceili(at.y + b.reach)) - b.cell
	_add(b)


## A body of rock `across` tiles at its widest, where there is room for it. `heart`: the
## middle of the cluster or island it belongs to, or INF for anywhere in the zone; with a
## heart it lies between `near` and `far` tiles from it (further, if it is crowded there).
func _place_rock(rng: RandomNumberGenerator, zone: int, kind: Kind, across: float, belt: float, tries: int, heart := Vector2(INF, INF), near: float = 0.0, far: float = -1.0) -> void:
	var b := _new_rock(rng, zone, kind, across)
	if far < 0.0:
		far = def.cluster_spread
	for attempt in tries:
		var at := _spot(rng, zone, belt)
		if heart.x != INF:
			at = (heart + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(near, far * (1.0 + float(attempt) / tries))).floor() + Vector2(0.5, 0.5)   # a crowded cluster spreads
		if _fits(at, b.reach, zone):
			_settle(b, at)
			return


## A rock's outline: `points` radii round its middle, the widest of them `reach`. A sum of
## a few waves on an oval `stretch` times as long as it is wide.
static func _outline(rng: RandomNumberGenerator, reach: float, points: int, waves: int, rough: float, stretch: float) -> PackedFloat32Array:
	var amp := PackedFloat32Array()
	var phase := PackedFloat32Array()
	for k in waves:
		amp.append(rough * rng.randf_range(0.5, 1.0) / pow(k + 1.0, 0.7))
		phase.append(rng.randf_range(0.0, TAU))
	var lie := rng.randf_range(0.0, TAU)
	var out := PackedFloat32Array()
	out.resize(points)
	var most := 0.0
	for i in points:
		var t := TAU * i / points - PI
		var r := 1.0
		for k in waves:
			r += amp[k] * sin((k + 2) * t + phase[k])
		var c := cos(t - lie) / stretch
		var s := sin(t - lie) * stretch
		r = maxf(r, 0.4) / sqrt(c * c + s * s)
		out[i] = r
		most = maxf(most, r)
	for i in points:
		out[i] *= reach / most
	return out


## A piece of junk: one to three plates of scrap that share their middle tile.
func _place_junk(rng: RandomNumberGenerator, zone: int) -> void:
	var across := rng.randi_range(def.junk_size.x, def.junk_size.y)
	var heart := across / 2
	var plates: Array[Rect2i] = []
	var box := Rect2i()
	for p in rng.randi_range(1, 3):
		var w := rng.randi_range(maxi(1, across / 3), across)
		var h := rng.randi_range(1, maxi(1, across / 2))
		if rng.randf() < 0.5:
			var swap := w
			w = h
			h = swap
		var plate := Rect2i(rng.randi_range(maxi(0, heart - w + 1), mini(heart, across - w)), rng.randi_range(maxi(0, heart - h + 1), mini(heart, across - h)), w, h)
		plates.append(plate)
		box = plate if p == 0 else box.merge(plate)
	_place_boxes(rng, zone, Kind.JUNK, plates, box)


## The room for a derelict's hull: lying along or standing, by a roll.
func _place_derelict(rng: RandomNumberGenerator, zone: int) -> void:
	var box := Rect2i(Vector2i.ZERO, def.derelict_box if rng.randf() < 0.7 else Vector2i(def.derelict_box.y, def.derelict_box.x))
	_place_boxes(rng, zone, Kind.DERELICT, [box], box)


## A body of boxes (given from (0, 0); `box` is the box round them all), where there is room.
func _place_boxes(rng: RandomNumberGenerator, zone: int, kind: Kind, boxes: Array[Rect2i], box: Rect2i) -> void:
	var b := Body.new()
	b.kind = kind
	b.zone = zone
	b.salt = rng.randi() & 0x7fffffff
	b.size = box.size
	b.reach = Vector2(box.size).length() * 0.5
	for attempt in TRIES:
		var corner := Vector2i(_spot(rng, zone, 0.0).floor()) - box.size / 2
		var mid := Vector2(corner) + Vector2(box.size) * 0.5
		if _fits(mid, b.reach, zone):
			b.mid = mid
			b.cell = corner
			for part in boxes:
				b.boxes.append(Rect2i(corner + part.position - box.position, part.size))
			_add(b)
			return
