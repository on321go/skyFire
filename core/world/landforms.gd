class_name Landforms
## Landforms and border ridges (tech spec M5 section 3; the landforms are Joey's idea,
## 2026-11-21): shapes like the skyline's, standing on the ground, of the tile LANDFORM
## that no laser cuts. A pure function of (planet, seed, what is placed): built once and
## shared read-only, as Structures is. Only a planet of looks has any.
##
## The rules, each tested (tests/test_landforms.gd):
##  1. a landform is at most MAX_WIDE tiles wide;
##  2. at least GAP tiles of ordinary ground lie between two, and between one and a ridge;
##  3. its root goes at most MAX_ROOT tiles into the ground: it can always be tunnelled under;
##  4. nothing placed is buried in a landform's columns (the Anvil's sections, sites;
##     LootGen keeps its placed finds out too), so every drone shaft is clear to the sky;
##  5. none stands on a landing ground (PlanetDef.landing_half_tiles either side of a zone's middle).
## A border ridge is a taller landform RIDGE_WIDE tiles wide astride each border: rules 3
## and 4 hold for it; it is climbed over or tunnelled under.

const MAX_WIDE := 32
const GAP := 12
const MAX_ROOT := 6
const MAX_TALL := 18             # the tallest any stands above the lowest ground under it (PlanetDef.highest_ground)
const RIDGE_WIDE := 40
const CLEAR := 3                 # columns kept clear either side of anything placed
const TRIES := 300

enum Shape { PEAKS, MESAS, SPIRES, CAPS, RIDGE }       # the first four are BackgroundBuilder.Shape: a look's landforms are its skyline's shape
## For each shape: narrowest, widest, lowest, tallest.
const SIZES: Array[Vector4i] = [Vector4i(10, 24, 6, 14), Vector4i(14, 32, 5, 11), Vector4i(6, 14, 9, 16), Vector4i(9, 21, 7, 13)]


class Form extends RefCounted:
	var x: int                   # its first column (any lap of the ring)
	var wide: int
	var tall: int                # tiles above the lowest ground under it
	var root: int                # tiles into the ground
	var shape: int
	var salt: int                # what its outline is drawn from
	var zone: int                # a ridge: the zone east of it


var forms: Array[Form] = []
var _at := PackedInt32Array()    # per wrapped column: the form standing there + 1, or 0
var _ring: int

static var _cache := {}
static var _lock := Mutex.new()


static func for_world(planet: PlanetDef, world_seed: int, structures: Structures) -> Landforms:
	var key := "%d:%d" % [planet.get_instance_id(), world_seed]
	_lock.lock()
	var l: Landforms = _cache.get(key)
	if l == null:
		l = Landforms.new()
		l._build(planet, world_seed, structures)
		_cache[key] = l
	_lock.unlock()
	return l


static func clear_cache() -> void:
	_lock.lock()
	_cache.clear()
	_lock.unlock()


func any() -> bool:
	return not forms.is_empty()


## The form standing on column x (any lap), as an index into `forms`, or -1.
func index_at(x: int) -> int:
	return _at[posmod(x, _ring)] - 1 if not forms.is_empty() else -1


func covers(x: int) -> bool:
	return index_at(x) >= 0


func _build(planet: PlanetDef, world_seed: int, structures: Structures) -> void:
	_ring = planet.ring_tiles()
	if planet.looks.is_empty() or planet.zone_count <= 0:
		return
	_at.resize(_ring)
	var blocked := PackedByteArray()             # columns of something placed: no landform tile ever stands there
	blocked.resize(_ring)
	var taken := PackedByteArray()               # columns no new landform may come within GAP of, or stand on
	taken.resize(_ring)
	for p in structures.placements:
		for x in range(p.cell.x - CLEAR, p.cell.x + p.size.x + CLEAR):
			blocked[posmod(x, _ring)] = 1
			taken[posmod(x, _ring)] = 2            # as a landing ground: a landform may be near it, not on it (with ten sites a zone, GAP round each left no room)
	var wide := planet.zone_tiles()
	for z in planet.zone_count:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "ridge", z])
		var ridge := Form.new()
		ridge.x = planet.zone_first() + z * wide - RIDGE_WIDE / 2
		ridge.wide = RIDGE_WIDE
		ridge.tall = rng.randi_range(12, MAX_TALL)
		ridge.root = rng.randi_range(4, MAX_ROOT)
		ridge.shape = Shape.RIDGE
		ridge.salt = rng.randi()
		ridge.zone = z
		forms.append(ridge)
		for x in range(ridge.x, ridge.x + ridge.wide):
			taken[posmod(x, _ring)] = 1
		var mid := planet.zone_middle(z)
		for x in range(mid - planet.landing_half_tiles, mid + planet.landing_half_tiles + 1):
			taken[posmod(x, _ring)] = 2            # 2: a landing ground; a landform may be near it, not on it
	for z in planet.zone_count:
		var look := planet.look_of(z)
		var size := SIZES[look.skyline]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "landforms", z])
		var made := 0
		for attempt in TRIES:
			if made >= look.landforms:
				break
			var w := rng.randi_range(size.x, size.y)
			var x := planet.zone_first() + z * wide + rng.randi_range(0, wide - w)
			var tall := rng.randi_range(size.z, size.w)
			var root := rng.randi_range(3, MAX_ROOT)
			var salt := rng.randi()
			var free := true
			for c in range(x - GAP, x + w + GAP):
				var t := taken[posmod(c, _ring)]
				if t == 1 or (t == 2 and c >= x and c < x + w):
					free = false
					break
			if not free:
				continue
			var f := Form.new()
			f.x = x
			f.wide = w
			f.tall = tall
			f.root = root
			f.shape = look.skyline
			f.salt = salt
			f.zone = z
			forms.append(f)
			made += 1
			for c in range(x, x + w):
				taken[posmod(c, _ring)] = 1
	for i in forms.size():
		for c in range(forms[i].x, forms[i].x + forms[i].wide):
			if blocked[posmod(c, _ring)] == 0:
				_at[posmod(c, _ring)] = i + 1


## A form's outline at its column `i` (0 to wide - 1), in tiles above the lowest ground
## under it: (under, top, rooted). It is solid from `under` up to `top` (not counting
## `top`); `rooted` 1: it also goes down from there into the ground (under is 0). A cap's
## overhang is not rooted: it hangs from its stem. top 0: nothing on this column.
static func profile(f: Form, i: int) -> Vector3i:
	if i < 0 or i >= f.wide:
		return Vector3i.ZERO
	match f.shape:
		Shape.PEAKS:
			var apex := (0.35 + 0.3 * _roll(f.salt, 0)) * (f.wide - 1)
			var share := i / apex if i <= apex else (f.wide - 1 - i) / (f.wide - 1 - apex)
			return Vector3i(0, maxi(1, roundi(f.tall * share + _roll(f.salt, 10 + i / 2) * 1.5)), 1)
		Shape.MESAS:
			var e := mini(i, f.wide - 1 - i)
			return Vector3i(0, f.tall if e >= 4 else (maxi(2, roundi(f.tall * 0.75)) if e >= 2 else maxi(1, roundi(f.tall * 0.45))), 1)
		Shape.SPIRES:
			var top := 0.0
			var n := 2 + int(_roll(f.salt, 1) * 2.0)
			for k in n:
				var c := floorf((k + 0.25 + 0.5 * _roll(f.salt, 20 + k)) * f.wide / n) + 0.5      # on a column's middle: its tip is whole
				var r := 1.6 + _roll(f.salt, 30 + k)
				top = maxf(top, f.tall * (1.0 if k == 0 else 0.5 + 0.4 * _roll(f.salt, 40 + k)) * (1.0 - absf(i + 0.5 - c) / r))
			return Vector3i(0, roundi(top), 1) if top >= 0.5 else Vector3i.ZERO
		Shape.CAPS:
			var rx := f.wide * 0.5
			var ry := maxf(2.0, f.tall * 0.35)
			var under := f.tall - roundi(ry)
			var dx := i + 0.5 - rx
			if absf(dx) < 1.0 + _roll(f.salt, 2):                    # the stem: one or two columns, to the cap's top
				return Vector3i(0, f.tall, 1)
			return Vector3i(under, under + maxi(1, roundi(ry * sqrt(maxf(0.0, 1.0 - dx * dx / (rx * rx))))), 0)
	# a border ridge: a jagged wall, lowest at its two feet
	var arch := pow(sin(PI * (i + 0.5) / f.wide), 0.6)
	return Vector3i(0, maxi(2, roundi(f.tall * arch * (0.6 + 0.4 * _roll(f.salt, 50 + i / 2)))), 1)


## A stable number in 0..1 from a form's salt.
static func _roll(salt: int, n: int) -> float:
	var h := (salt ^ (n * 374761393)) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return ((h ^ (h >> 16)) & 0xffff) / 65535.0
