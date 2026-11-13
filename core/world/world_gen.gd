class_name WorldGen
## The world as a pure function of (planet, seed, cell). No state, no scene access.
## x is wrapped onto a circle before any noise lookup, so the ring is seamless.

enum Tile { AIR, DIRT, ROCK, HARD_ROCK, ICE, ORE, CRYSTAL, BEDROCK }

const APRON_TILES := WorldCoords.CHUNK_TILES + 2   # 34: the chunk plus a one-cell apron
const ICE_SQUASH := 2.5                            # y stretch on ice noise: flat lenses


## 34 x 34 tile ids, row-major, covering local cells -1..32 on both axes.
## Safe to call from a worker thread: builds its own noise objects.
static func gen_chunk(planet: PlanetDef, world_seed: int, chunk: Vector2i) -> PackedByteArray:
	var sampler := Sampler.new(planet, world_seed)
	var out := PackedByteArray()
	out.resize(APRON_TILES * APRON_TILES)
	var origin := WorldCoords.chunk_to_cell(chunk) - Vector2i.ONE
	var i := 0
	for ly in APRON_TILES:
		for lx in APRON_TILES:
			out[i] = sampler.tile(Vector2i(origin.x + lx, origin.y + ly))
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

	func _init(planet: PlanetDef, world_seed: int) -> void:
		_p = planet
		_ring = planet.ring_tiles()
		_radius = _ring / TAU
		_depth = planet.depth_tiles()
		_surface = _noise(world_seed, "surface", planet.freq_surface, 3)
		_layer = _noise(world_seed, "layer", planet.freq_layer, 1)
		_cave = _noise(world_seed, "cave", planet.freq_cave, 2)
		_tunnel = _noise(world_seed, "tunnel", planet.freq_tunnel, 1)
		_ice = _noise(world_seed, "ice", planet.freq_ice, 1)
		_ore = _noise(world_seed, "ore", planet.freq_ore, 1)

	## Terrain height in tiles at column x (negative is above nominal surface).
	func surface_h(x: int) -> float:
		var p := _ring_point(x)
		return _p.surface_amp * _surface.get_noise_2dv(p)

	## First row at column x that is not sky.
	func surface_y(x: int) -> int:
		return ceili(surface_h(x))

	func tile(cell: Vector2i) -> int:
		var p := _ring_point(cell.x)
		var y := cell.y
		# 1. sky
		var h := _p.surface_amp * _surface.get_noise_2dv(p)
		if y < h:
			return Tile.AIR
		# 2. bedrock
		if y >= _depth:
			return Tile.BEDROCK
		# 4. caves (checked before material: carved cells need no material lookup)
		var below := y - h
		if below >= _p.cave_min_depth:
			var ease := clampf((below - _p.cave_min_depth) / (_p.cave_ease_depth - _p.cave_min_depth), 0.0, 1.0)
			if _cave.get_noise_3d(p.x, p.y, y * _p.cave_y_scale) > lerpf(1.0, _p.cave_threshold, ease):
				return Tile.AIR
			if absf(_tunnel.get_noise_3d(p.x, p.y, y * _p.cave_y_scale)) < _p.tunnel_width * ease:
				return Tile.AIR
		# 3. base material by layer, boundaries offset by low-frequency noise
		var d := _p.layer_depths
		if y < d[0] + _wobble(p, 0):
			# 5a. ice lenses in topsoil
			if _ice.get_noise_3d(p.x, p.y, y * ICE_SQUASH) > _p.ice_threshold:
				return Tile.ICE
			return Tile.DIRT
		if y < d[1] + _wobble(p, 1):
			# 5b. ore veins in rock
			if _ore.get_noise_3d(p.x, p.y, y) > _p.ore_threshold:
				return Tile.ORE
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
