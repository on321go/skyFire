class_name Chunk extends TileMapLayer
## One 32 x 32 block of terrain. Pooled and reused by ChunkManager.
## `data` is the 34 x 34 apron array from WorldGen.gen_chunk (with edits applied over it).

const N := WorldCoords.CHUNK_TILES
const STRIDE := WorldGen.APRON_TILES
const GLOW_DIM := Color(0.38, 0.38, 0.42)      # a spent glow crystal is drawn this much darker (GlowCharge)

var coord: Vector2i            # canonical chunk coordinate (x wrapped)
var data: PackedByteArray

var _wreck_art: bool                   # a hull section's art reaches into this chunk: cells must ask for it
var _patterns := PackedByteArray()      # per column: the pattern its ground is drawn in (PlanetDef.pattern_at)
var _ground_rows: PackedInt32Array     # per column: first row (chunk-local, 0..32) that is below the generated surface
var _backing := Node2D.new()           # opaque underground backdrop, so the sky never shows through caves
## Space: the bodies of tiles that reach into this chunk. Where one of them is and no tile
## is (dug away, or a giant's cave), the backing is drawn as the body's husk (M6 step 11;
## Joey, 2026-12-01: "leave behind a husk or background to represent that the asteroid
## was there, and we mined it already").
var _bodies: Array[SpaceField.Body] = []
const HUSK := 0.55                     # how far from the background's colour toward the dim line's the husk is
const HUSK_LINE := 0.45                # and its outline: this far from the background's colour toward a tile's own line (Joey, 2026-12-01: "a darker version of the outline they start with")
var _inside := PackedByteArray()       # per cell of `data` (the apron too): 1 where a body of tiles is, tile or no tile. Found when the husk is first drawn


func _init() -> void:
	_backing.show_behind_parent = true
	_backing.draw.connect(_draw_backing)
	add_child(_backing)


## `surface_rows` is WorldGen.surface_rows for this chunk's columns (world rows).
func show_data(p_coord: Vector2i, p_data: PackedByteArray, surface_rows: PackedInt32Array) -> void:
	coord = p_coord
	data = p_data
	_ground_rows = surface_rows.duplicate()
	for lx in N:
		_ground_rows[lx] = clampi(surface_rows[lx] - coord.y * N, 0, N)
	_bodies.clear()
	_inside = PackedByteArray()
	var field := Game.edits.sampler.space
	if field != null:
		for i in field.near(WorldCoords.chunk_to_cell(coord)):
			if field.bodies[i].has_tiles():
				_bodies.append(field.bodies[i])
	_backing.queue_redraw()
	_patterns.resize(N)
	for lx in N:
		_patterns[lx] = Game.planet.pattern_at(coord.x * N + lx)
	_wreck_art = ArtProvider.wreck_near(WorldCoords.chunk_to_cell(coord), N)
	for ly in N:
		var i := (ly + 1) * STRIDE + 1
		for lx in N:
			_draw_cell(Vector2i(lx, ly), i)       # the node is recycled: every cell is rewritten
			i += 1
	enabled = true


func _draw_backing() -> void:
	var tile := WorldCoords.TILE_PX
	var c := Game.t.color_bg
	if Game.planet.space != null:                # space: no ground line. The husk of each body, where it has no tile
		if _bodies.is_empty() or data.is_empty():
			return
		if _inside.is_empty():
			_find_inside()
		var husk := c.lerp(Game.t.color_dim, HUSK)
		var line := c.lerp(Game.t.color_line, HUSK_LINE)
		var last := tile - 1
		for ly in N:
			var row := (ly + 1) * STRIDE + 1
			var from := -1
			for x in N + 1:                          # runs of husk along the row, each one rect
				var here := x < N and data[row + x] == WorldGen.Tile.AIR and _inside[row + x] == 1
				if here and from < 0:
					from = x
				elif not here and from >= 0:
					_backing.draw_rect(Rect2(from * tile, ly * tile, (x - from) * tile, tile), husk)
					from = -1
			# its outline, as a tile's own: a line on every side that faces open space, and
			# every convex corner rounded by a pixel (TileAtlasBuilder, 3 and 3b), in a darker line
			for x in N:
				var i := row + x
				if data[i] != WorldGen.Tile.AIR or _inside[i] == 0:
					continue
				var up := _inside[i - STRIDE] == 0
				var down := _inside[i + STRIDE] == 0
				var left := _inside[i - 1] == 0
				var right := _inside[i + 1] == 0
				if not (up or down or left or right):
					continue
				var o := Vector2(x * tile, ly * tile)
				if up:
					_backing.draw_rect(Rect2(o.x, o.y, tile, 1.0), line)
				if down:
					_backing.draw_rect(Rect2(o.x, o.y + last, tile, 1.0), line)
				if left:
					_backing.draw_rect(Rect2(o.x, o.y, 1.0, tile), line)
				if right:
					_backing.draw_rect(Rect2(o.x + last, o.y, 1.0, tile), line)
				for corner: Array in [[up and left, 0, 0, 1, 1], [up and right, last, 0, -1, 1], [down and left, 0, last, 1, -1], [down and right, last, last, -1, -1]]:
					if not corner[0]:
						continue
					var cx: int = corner[1]
					var cy: int = corner[2]
					var sx: int = corner[3]
					var sy: int = corner[4]
					_backing.draw_rect(Rect2(o.x + minf(cx, cx + sx), o.y + cy, 2.0, 1.0), c)
					_backing.draw_rect(Rect2(o.x + cx, o.y + cy + sy, 1.0, 1.0), c)
					_backing.draw_rect(Rect2(o.x + cx + sx, o.y + cy + sy, 1.0, 1.0), line)
					_backing.draw_rect(Rect2(o.x + cx + sx * 2, o.y + cy, 1.0, 1.0), line)
					_backing.draw_rect(Rect2(o.x + cx, o.y + cy + sy * 2, 1.0, 1.0), line)
		return
	var lx := 0
	while lx < N:                                # merge runs of equal height into one rect
		var run := lx
		while run < N and _ground_rows[run] == _ground_rows[lx]:
			run += 1
		if _ground_rows[lx] < N:
			_backing.draw_rect(Rect2(lx * tile, _ground_rows[lx] * tile, (run - lx) * tile, (N - _ground_rows[lx]) * tile), c)
		lx = run


## Space: where the bodies of this chunk are, cell by cell, the apron included (a cell
## with a tile is in one; one without is asked of each body's outline).
func _find_inside() -> void:
	_inside.resize(STRIDE * STRIDE)
	var origin := WorldCoords.chunk_to_cell(coord) - Vector2i.ONE
	for ay in STRIDE:
		for ax in STRIDE:
			var i := ay * STRIDE + ax
			var inside := data[i] != WorldGen.Tile.AIR
			if not inside:
				var at := origin + Vector2i(ax, ay)
				for b in _bodies:
					if absf(at.y + 0.5 - b.mid.y) < b.reach and b.depth(at) > 0.0:
						inside = true
						break
			_inside[i] = 1 if inside else 0


## A tile changed at `local` (-1..32 on each axis: the apron counts). Updates the data and
## redraws that cell and its four neighbours, whose edge masks may have changed.
func write(local: Vector2i, id: int) -> void:
	data[WorldGen.apron_index(local)] = id
	if not _bodies.is_empty():
		_backing.queue_redraw()                  # a tile dug out of a body: its husk shows there
	redraw(local)
	redraw(local + Vector2i.UP)
	redraw(local + Vector2i.RIGHT)
	redraw(local + Vector2i.DOWN)
	redraw(local + Vector2i.LEFT)


## A spent glow crystal is the same tile drawn dark, until it regrows. The engine asks
## these two for every cell it draws; ChunkManager says when the answer has changed.
func _use_tile_data_runtime_update(coords: Vector2i) -> bool:
	if not Game.glow.any_dim() or data.is_empty() or coords.x < 0 or coords.y < 0 or coords.x >= N or coords.y >= N:
		return false
	return data[WorldGen.apron_index(coords)] == WorldGen.Tile.GLOW \
			and Game.glow.is_dim(WorldCoords.wrap_cell(WorldCoords.chunk_local_to_cell(coord, coords), Game.planet.ring_tiles()), Game.now(), Game.t.glow_regrow_s)


func _tile_data_runtime_update(_coords: Vector2i, tile_data: TileData) -> void:
	tile_data.modulate = GLOW_DIM


## Draws one cell again from the chunk's data (cells outside the chunk are ignored).
func redraw(local: Vector2i) -> void:
	if local.x < 0 or local.y < 0 or local.x >= N or local.y >= N:
		return
	_draw_cell(local, WorldGen.apron_index(local))


## A hull's art reaches into this chunk from now on (ChunkManager: a ship of a new shape).
func has_wreck_art() -> void:
	_wreck_art = true



## Draws one cell from `data[i]`: a tile with its edge mask and look, or, in an air cell,
## sometimes a small decoration standing on the floor or hanging from the ceiling.
## Hull sections: a WRECK tile shows its piece of the section's art once it is uncovered
## (WorldEdits.wreck_shows) and is drawn as the ground it lies in until then; the parts that
## hang off a section (fins, bells, legs) show wherever their cell is open air.
func _draw_cell(local: Vector2i, i: int) -> void:
	var id := data[i]
	var cell := WorldCoords.chunk_local_to_cell(coord, local)
	if _wreck_art and (id == WorldGen.Tile.AIR or id == WorldGen.Tile.WRECK):
		var art := ArtProvider.wreck_art(cell)
		if art.x >= 0 and not Game.section_gone(art.x - 1) and (id == WorldGen.Tile.AIR or ArtProvider.is_ship_art(art.x) or Game.edits.wreck_shows(cell) or Game.hold_open(art.x - 1)):
			set_cell(local, art.x, Vector2i(art.y, art.z))
			return
	if id == WorldGen.Tile.WRECK:
		id = Game.edits.sampler.terrain(cell)
	if id != WorldGen.Tile.AIR:
		set_cell(local, 0, TileAtlasBuilder.atlas_coords(id, _mask(i), TileAtlasBuilder.variant_for(id, cell), _patterns[local.x]))
		return
	if Game.planet.space != null:                    # space has no up or down: nothing stands on a rock or hangs from one
		erase_cell(local)
		return
	var h := TileAtlasBuilder.cell_hash(cell)
	var below := data[i + STRIDE]
	var above := data[i - STRIDE]
	var roofed := above != WorldGen.Tile.AIR                 # something overhead: we are in a cave
	var decor := -1
	if below == WorldGen.Tile.DIRT:
		if roofed and h % 4 == 0:
			decor = TileAtlasBuilder.Decor.MUSHROOM
		elif h % 5 == 0:
			decor = TileAtlasBuilder.Decor.TUFT if (h >> 5) % 2 == 0 else TileAtlasBuilder.Decor.TUFT_TALL
		elif h % 19 == 1:
			decor = TileAtlasBuilder.Decor.SPROUT
	elif below == WorldGen.Tile.ROCK or below == WorldGen.Tile.HARD_ROCK:
		if h % 6 == 0:
			decor = TileAtlasBuilder.Decor.STALAGMITE
		elif h % 6 == 1:
			decor = TileAtlasBuilder.Decor.PEBBLE
	if decor < 0 and roofed and above != WorldGen.Tile.GLOW and h % 3 == 0:
		decor = TileAtlasBuilder.Decor.STALACTITE_LONG if (h >> 4) % 3 == 0 else TileAtlasBuilder.Decor.STALACTITE
	if decor >= 0:
		set_cell(local, 0, TileAtlasBuilder.decor_coords(decor, WorldGen.Tile.size() - 1))
	else:
		erase_cell(local)


func release() -> void:
	enabled = false
	data = PackedByteArray()


## Edge mask for the apron index `i`: a bit per neighbour that is AIR.
func _mask(i: int) -> int:
	var m := 0
	if data[i - STRIDE] == WorldGen.Tile.AIR:
		m |= TileAtlasBuilder.UP
	if data[i + 1] == WorldGen.Tile.AIR:
		m |= TileAtlasBuilder.RIGHT
	if data[i + STRIDE] == WorldGen.Tile.AIR:
		m |= TileAtlasBuilder.DOWN
	if data[i - 1] == WorldGen.Tile.AIR:
		m |= TileAtlasBuilder.LEFT
	return m
