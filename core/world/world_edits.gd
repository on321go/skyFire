class_name WorldEdits extends RefCounted
## The sparse table of tile changes on top of the generated world. Nothing untouched is
## stored. Stored per chunk as flat (local_index, tile_id) pairs: that is the save format.
## All cells are canonicalised (x wrapped) on the way in.

var sampler: WorldGen.Sampler

var _ring: int
var _edits: Dictionary[Vector2i, PackedInt32Array] = {}   # chunk coord -> [local_index, tile_id, ...]
var _lookup: Dictionary[Vector2i, int] = {}               # canonical cell -> tile id; mirrors _edits for O(1) reads
var _showing: Dictionary[int, bool] = {}                  # section index -> section_showing's answer, kept until a tile near that section changes


func _init(planet: PlanetDef, world_seed: int) -> void:
	sampler = WorldGen.Sampler.new(planet, world_seed)
	_ring = planet.ring_tiles()


## Edited value if present, else the generated value.
func tile(cell: Vector2i) -> int:
	var c := WorldCoords.wrap_cell(cell, _ring)
	var edited: int = _lookup.get(c, -1)
	return edited if edited >= 0 else sampler.tile(c)


## True once a cell has been changed from what the world generated there.
func is_edited(cell: Vector2i) -> bool:
	return _lookup.has(WorldCoords.wrap_cell(cell, _ring))


## Whether the hull tile at `cell` is drawn as hull or still hidden as the ground it lies in.
## It shows once open air is within Structures.REVEAL_TILES of it, so a section comes into
## view as the dirt beside it is cleared. Derived from the tiles: nothing extra to save.
func wreck_shows(cell: Vector2i) -> bool:
	var c := WorldCoords.wrap_cell(cell, _ring)
	var at := sampler.structures.index_at(c)
	if at < 0:
		return false
	if sampler.structures.placements[at].shown or sampler.terrain(c) == WorldGen.Tile.AIR:
		return true
	var r := sampler.structures.reveal
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if tile(c + Vector2i(dx, dy)) == WorldGen.Tile.AIR:
				return true
	return false


## True when any hull tile of section `i` shows (see wreck_shows).
## The answer is kept (set_tile forgets it for the sections a changed tile is near): worked
## out anew for all 62 buried things it is a few hundred thousand tile samples, which the
## fabricator's SHIPS page asked for eight times a draw and the dig map every frame
## (Joey, 2026-11-25: taps there took seconds to answer on the iPhone and the iPad).
func section_showing(i: int) -> bool:
	if _showing.has(i):
		return _showing[i]
	var p := sampler.structures.placements[i]
	var shows := false
	for y in p.size.y:
		for x in p.size.x:
			if p.solid[y * p.size.x + x] != 0 and wreck_shows(p.cell + Vector2i(x, y)):
				shows = true
				break
		if shows:
			break
	_showing[i] = shows
	return shows


## Forgets section_showing's kept answer for every section with a tile within
## Structures.REVEAL_TILES of `c` (canonical): only those can have changed.
func _forget_showing(c: Vector2i) -> void:
	var r := sampler.structures.reveal
	for i: int in _showing.keys():
		var p := sampler.structures.placements[i]
		var dy := c.y - (p.cell.y - r)
		if dy >= 0 and dy < p.size.y + 2 * r and posmod(c.x - (p.cell.x - r), _ring) < p.size.x + 2 * r:
			_showing.erase(i)


## How far section `i` is dug out: the share, 0 to 1, of the cells touching its hull that are open air.
func section_uncovered(i: int) -> float:
	var p := sampler.structures.placements[i]
	var open := 0
	for d in p.around:
		if tile(p.cell + d) == WorldGen.Tile.AIR:
			open += 1
	return float(open) / p.around.size()


## Records the diff and returns the old id. Setting a cell back to its generated value
## removes the diff, so the table never holds redundant entries.
func set_tile(cell: Vector2i, id: int) -> int:
	var c := WorldCoords.wrap_cell(cell, _ring)
	var old := tile(c)
	if old == id:
		return old
	var chunk := WorldCoords.cell_to_chunk(c)
	var index := WorldCoords.local_to_index(WorldCoords.cell_to_local(c))
	var pairs: PackedInt32Array = _edits.get(chunk, PackedInt32Array())
	var at := -1
	for i in range(0, pairs.size(), 2):
		if pairs[i] == index:
			at = i
			break
	if id == sampler.tile(c):
		if at >= 0:
			pairs.remove_at(at + 1)
			pairs.remove_at(at)
		_lookup.erase(c)
	else:
		if at >= 0:
			pairs[at + 1] = id
		else:
			pairs.append(index)
			pairs.append(id)
		_lookup[c] = id
	if pairs.is_empty():
		_edits.erase(chunk)
	else:
		_edits[chunk] = pairs
	_forget_showing(c)
	return old


func chunk_edits(chunk: Vector2i) -> PackedInt32Array:
	return _edits.get(chunk, PackedInt32Array())


func edit_count() -> int:
	return _lookup.size()


func to_bytes() -> PackedByteArray:
	return var_to_bytes(_edits)


func load_bytes(bytes: PackedByteArray) -> void:
	_edits.clear()
	_lookup.clear()
	_showing.clear()
	if bytes.is_empty():
		return
	var raw: Variant = bytes_to_var(bytes)
	if not raw is Dictionary:
		return
	var dict: Dictionary = raw
	for key: Variant in dict:
		if not (key is Vector2i and dict[key] is PackedInt32Array):
			continue
		var chunk: Vector2i = key
		var pairs: PackedInt32Array = dict[key]
		_edits[chunk] = pairs
		for i in range(0, pairs.size() - 1, 2):
			_lookup[WorldCoords.chunk_local_to_cell(chunk, WorldCoords.index_to_local(pairs[i]))] = pairs[i + 1]
