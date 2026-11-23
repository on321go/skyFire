class_name WorldGen
## The world as a pure function of (planet, seed, cell). No state, no scene access.
## Terrain comes from noise; placed structures (Structures: wreck hull sections) lie over it.
## x is wrapped onto a circle before any noise lookup, so the ring is seamless.

enum Tile { AIR, DIRT, ROCK, HARD_ROCK, ICE, ORE, CRYSTAL, BEDROCK, GLOW, WRECK, LANDFORM }

const APRON_TILES := WorldCoords.CHUNK_TILES + 2   # 34: the chunk plus a one-cell apron
const ICE_SQUASH := 2.5                            # y stretch on ice noise: flat lenses


## 34 x 34 tile ids, row-major, covering local cells -1..32 on both axes.
## Safe to call from a worker thread: builds its own noise objects.
static func gen_chunk(planet: PlanetDef, world_seed: int, chunk: Vector2i) -> PackedByteArray:
	var sampler := Sampler.new(planet, world_seed)
	var out := PackedByteArray()
	out.resize(APRON_TILES * APRON_TILES)
	var origin := WorldCoords.chunk_to_cell(chunk) - Vector2i.ONE
	var built := sampler.structures.touches(origin, APRON_TILES)   # almost always false: skip the per-cell lookup
	var i := 0
	for ly in APRON_TILES:
		for lx in APRON_TILES:
			var cell := Vector2i(origin.x + lx, origin.y + ly)
			out[i] = sampler.tile(cell) if built else sampler.terrain(cell)
			i += 1
	return out


## First non-sky row for each of a chunk's 32 columns (generated terrain, ignores edits).
## Thread-safe like gen_chunk.
static func surface_rows(planet: PlanetDef, world_seed: int, chunk_x: int) -> PackedInt32Array:
	var sampler := Sampler.new(planet, world_seed)
	var out := PackedInt32Array()
	out.resize(WorldCoords.CHUNK_TILES)
	for lx in WorldCoords.CHUNK_TILES:
		out[lx] = sampler.surface_y(chunk_x * WorldCoords.CHUNK_TILES + lx)
	return out


## MD5 of a generated chunk: the fingerprint the determinism test and the on-device overlay compare.
static func chunk_md5(planet: PlanetDef, world_seed: int, chunk: Vector2i) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(gen_chunk(planet, world_seed, chunk))
	return ctx.finish().hex_encode()


## A short fingerprint of everything generated for (planet, seed): two chunks of terrain and
## the structure placements. A save's edits only line up with the world that has the same one.
static func fingerprint(planet: PlanetDef, world_seed: int) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(gen_chunk(planet, world_seed, Vector2i(0, 0)))
	ctx.update(gen_chunk(planet, world_seed, Vector2i(5, 3)))
	var layout := []
	for p in Sampler.new(planet, world_seed).structures.placements:
		layout.append([String(p.id), p.cell, p.size, p.turns, p.flip, p.solid])
	ctx.update(var_to_bytes(layout))
	if not planet.looks.is_empty():                # a planet of zones: each look's dials are part of its world
		for z in planet.zone_count:
			ctx.update(planet.look_of(z).dials().to_byte_array())
		ctx.update(var_to_bytes([planet.blend_tiles, planet.zone_first()]))
		var forms := []
		for f in Sampler.new(planet, world_seed).landforms.forms:
			forms.append([f.x, f.wide, f.tall, f.root, f.shape, f.salt])
		ctx.update(var_to_bytes(forms))
	return ctx.finish().hex_encode().left(12)


## Index into a gen_chunk result for a chunk-local cell in -1..32.
static func apron_index(local: Vector2i) -> int:
	return (local.y + 1) * APRON_TILES + local.x + 1


## Holds the noise fields for one (planet, seed). One per thread; never shared.
class Sampler extends RefCounted:
	var _p: PlanetDef
	var _ring: int
	var _radius: float
	var _depth: int
	var _surface: FastNoiseLite
	var _layer: FastNoiseLite
	var _cave: FastNoiseLite
	var _tunnel: FastNoiseLite
	var _ice: FastNoiseLite
	var _ore: FastNoiseLite
	var _cavern: FastNoiseLite
	var _island: FastNoiseLite
	var _boulder: FastNoiseLite
	var _glow: FastNoiseLite
	var structures: Structures       # shared and read-only; see Structures.for_world
	var _flat: PackedFloat64Array    # the dials of a planet with no looks: the same at every column
	var landforms: Landforms         # shared and read-only; see Landforms.for_world
	var _form_rows := {}             # wrapped column -> the rows that are LANDFORM there (from, to), or ZERO
	var _form_base := {}             # form -> the lowest ground under it (its row)
	var _dials := {}                 # wrapped column -> its dials, on a planet of looks (filled as columns are asked for)

	func _init(planet: PlanetDef, world_seed: int) -> void:
		_p = planet
		_ring = planet.ring_tiles()
		_radius = _ring / TAU
		_depth = planet.depth_tiles()
		if planet.looks.is_empty():
			_flat = LookDef.of_planet(planet)
		_surface = _noise(world_seed, "surface", planet.freq_surface, 4)
		_cavern = _noise(world_seed, "cavern", planet.freq_cavern, 2)
		_island = _noise(world_seed, "island", planet.freq_island, 2)
		_boulder = _noise(world_seed, "boulder", planet.freq_boulder, 1)
		_glow = _noise(world_seed, "glow", planet.freq_glow, 1)
		_layer = _noise(world_seed, "layer", planet.freq_layer, 1)
		_cave = _noise(world_seed, "cave", planet.freq_cave, 2)
		_tunnel = _noise(world_seed, "tunnel", planet.freq_tunnel, 1)
		_ice = _noise(world_seed, "ice", planet.freq_ice, 1)
		_ore = _noise(world_seed, "ore", planet.freq_ore, 1)
		structures = Structures.for_world(planet, world_seed, self)
		landforms = Landforms.for_world(planet, world_seed, structures)

	## Terrain height in tiles at column x (negative is above nominal surface).
	func surface_h(x: int) -> float:
		var p := _ring_point(x)
		return dials(x)[LookDef.Dial.SURFACE_AMP] * _surface.get_noise_2dv(p)

	## The rows at column x that are a landform's: from x up to but not y; ZERO for none.
	## A form stands on the lowest ground under it, so it never floats; where the ground
	## is higher than its outline it does not show, and where it does it goes `root` tiles in.
	func form_rows(x: int) -> Vector2i:
		var c := posmod(x, _ring)
		if _form_rows.has(c):
			return _form_rows[c]
		var rows := Vector2i.ZERO
		var fi := landforms.index_at(c)
		if fi >= 0:
			var f := landforms.forms[fi]
			if not _form_base.has(fi):
				var low := -1000000
				for i in f.wide:
					low = maxi(low, surface_y(f.x + i))
				_form_base[fi] = low
			var base: int = _form_base[fi]
			var pr := Landforms.profile(f, posmod(c - f.x, _ring))
			var ground := surface_y(c)
			if f.shape == Landforms.Shape.RIDGE:
				base = ground                  # a ridge rides the ground: a wall of its own height wherever the border runs
			var from := base - pr.y
			var to := ground + f.root if pr.z == 1 else mini(base - pr.x, ground + f.root)
			if pr.y > 0 and from < to and not (pr.z == 1 and from >= ground):
				rows = Vector2i(from, to)
		_form_rows[c] = rows
		return rows

	## The generation dials at column x (LookDef.Dial): PlanetDef.dials_at, remembered.
	func dials(x: int) -> PackedFloat64Array:
		if not _flat.is_empty():
			return _flat
		var c := posmod(x, _ring)
		if not _dials.has(c):
			_dials[c] = _p.dials_at(c)
		return _dials[c]

	## The cave field at a column: one sample, or two mixed where two looks that stretch
	## their caves differently meet.
	## `band`: the field is used for how near zero it is (the worm tunnels), so the two
	## are mixed by size: mixed as they are they would cancel, and the border would be
	## all tunnel.
	func _stretched(n: FastNoiseLite, p: Vector2, y: int, d: PackedFloat64Array, band: bool = false) -> float:
		var v := n.get_noise_3d(p.x, p.y, y * d[LookDef.Dial.Y_SCALE])
		if d[LookDef.Dial.Y_SHARE] > 0.0:
			var w := n.get_noise_3d(p.x, p.y, y * d[LookDef.Dial.Y_SCALE_OTHER])
			v = lerpf(absf(v), absf(w), d[LookDef.Dial.Y_SHARE]) if band else lerpf(v, w, d[LookDef.Dial.Y_SHARE])
		return v

	## First row at column x that is not sky.
	func surface_y(x: int) -> int:
		return ceili(surface_h(x))

	func tile(cell: Vector2i) -> int:
		if structures.index_at(cell) >= 0:
			return Tile.WRECK
		return terrain(cell)

	## The ground alone, as if no structure were there (what a buried hull is hidden as).
	func terrain(cell: Vector2i) -> int:
		var p := _ring_point(cell.x)
		var y := cell.y
		# 1. sky
		if landforms != null and landforms.any():      # null only while Structures is being placed: it reads the ground alone
			var rows := form_rows(cell.x)
			if y >= rows.x and y < rows.y:
				return Tile.LANDFORM
		var k := dials(cell.x)
		var h := k[LookDef.Dial.SURFACE_AMP] * _surface.get_noise_2dv(p)
		if y < h:
			return Tile.AIR
		# 2. bedrock
		if y >= _depth:
			return Tile.BEDROCK
		# 4. caves (checked before material: carved cells need no material lookup)
		var below := y - h
		var wall := false                          # just inside a cave or cavern wall: glow can grow
		if below >= _p.cave_min_depth:
			var ease := clampf((below - _p.cave_min_depth) / (_p.cave_ease_depth - _p.cave_min_depth), 0.0, 1.0)
			var thr := lerpf(1.0, k[LookDef.Dial.CAVE], ease)
			var cave := _stretched(_cave, p, y, k)
			if cave > thr:
				return Tile.AIR
			wall = cave > thr - _p.glow_band
			if absf(_stretched(_tunnel, p, y, k, true)) < k[LookDef.Dial.TUNNEL] * ease:
				return Tile.AIR
		# 4b. giant caverns: open wherever the cavern field is high, except where the island
		#     field leaves rock standing, which gives floating hills and bridges inside them
		if below >= _p.cavern_min_depth:
			var open := _cavern.get_noise_3d(p.x, p.y, y) - k[LookDef.Dial.CAVERN]
			if open > 0.0:
				var keep := _island.get_noise_3d(p.x, p.y, y * 1.4) - k[LookDef.Dial.ISLAND]
				if keep <= 0.0:
					return Tile.AIR
				wall = wall or keep < _p.glow_band
			else:
				wall = wall or open > -_p.glow_band * 0.5
		if wall and _glow.get_noise_3d(p.x, p.y, y) > k[LookDef.Dial.GLOW]:
			return Tile.GLOW
		# 3. base material by layer, boundaries offset by low-frequency noise
		var d := _p.layer_depths
		var lump := _boulder.get_noise_3d(p.x, p.y, y)
		if y < d[0] + _wobble(p, 0):
			# 5a. boulders of rock (and their ore) in the dirt, then ice lenses
			if lump > k[LookDef.Dial.BOULDER]:
				return Tile.ORE if _ore.get_noise_3d(p.x, p.y, y) > k[LookDef.Dial.ORE] - 0.12 else Tile.ROCK
			if _ice.get_noise_3d(p.x, p.y, y * ICE_SQUASH) > k[LookDef.Dial.ICE]:
				return Tile.ICE
			return Tile.DIRT
		if y < d[1] + _wobble(p, 1):
			# 5b. ore veins in rock, and pockets of dirt
			if _ore.get_noise_3d(p.x, p.y, y) > k[LookDef.Dial.ORE]:
				return Tile.ORE
			if lump < -k[LookDef.Dial.DIRT_POCKET]:
				return Tile.DIRT
			return Tile.ROCK
		if y >= d[2] + _wobble(p, 2) and _ore.get_noise_3d(p.x, p.y, y) > _p.crystal_threshold:
			return Tile.CRYSTAL
		return Tile.HARD_ROCK

	func _wobble(p: Vector2, boundary: int) -> float:
		return _p.layer_wobble * _layer.get_noise_3d(p.x, p.y, boundary * 97.0)

	func _ring_point(x: int) -> Vector2:
		var a := TAU * posmod(x, _ring) / _ring
		return Vector2(cos(a), sin(a)) * _radius

	static func _noise(world_seed: int, field: String, frequency: float, octaves: int) -> FastNoiseLite:
		var n := FastNoiseLite.new()
		n.seed = hash([world_seed, field]) & 0x7fffffff
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX
		n.frequency = frequency
		if octaves > 1:
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = octaves
		else:
			n.fractal_type = FastNoiseLite.FRACTAL_NONE
		return n
