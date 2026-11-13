class_name WorldCoords
## The only code allowed to convert between pixels, cells, chunks and wrapped x.
## Cell y is 0 at nominal surface, positive downward. Cell x wraps at ring_tiles.

const TILE_PX := 16
const CHUNK_TILES := 32
const CHUNK_PX := TILE_PX * CHUNK_TILES          # 512
const CHUNK_CELLS := CHUNK_TILES * CHUNK_TILES   # 1024


# --- wrap ---

static func wrap_x(x: int, ring_tiles: int) -> int:
	return posmod(x, ring_tiles)


static func wrap_cell(cell: Vector2i, ring_tiles: int) -> Vector2i:
	return Vector2i(posmod(cell.x, ring_tiles), cell.y)


static func wrap_chunk(chunk: Vector2i, ring_chunks: int) -> Vector2i:
	return Vector2i(posmod(chunk.x, ring_chunks), chunk.y)


static func wrap_px_x(x: float, ring_px: float) -> float:
	return fposmod(x, ring_px)


# --- pixels <-> cells ---

static func px_to_cell(px: Vector2) -> Vector2i:
	return Vector2i(floori(px.x / TILE_PX), floori(px.y / TILE_PX))


static func cell_to_px(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE_PX)   # top-left corner


static func cell_center_px(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE_PX) + Vector2(TILE_PX, TILE_PX) * 0.5


# --- cells <-> chunks ---

static func cell_to_chunk(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(cell.x / float(CHUNK_TILES)), floori(cell.y / float(CHUNK_TILES)))


static func chunk_to_cell(chunk: Vector2i) -> Vector2i:
	return chunk * CHUNK_TILES   # the chunk's top-left cell


static func chunk_to_px(chunk: Vector2i) -> Vector2:
	return Vector2(chunk * CHUNK_PX)


static func px_to_chunk(px: Vector2) -> Vector2i:
	return Vector2i(floori(px.x / CHUNK_PX), floori(px.y / CHUNK_PX))


# --- cell within its chunk ---

static func cell_to_local(cell: Vector2i) -> Vector2i:
	return Vector2i(posmod(cell.x, CHUNK_TILES), posmod(cell.y, CHUNK_TILES))


static func local_to_index(local: Vector2i) -> int:
	return local.y * CHUNK_TILES + local.x


static func index_to_local(index: int) -> Vector2i:
	return Vector2i(index % CHUNK_TILES, index / CHUNK_TILES)


static func chunk_local_to_cell(chunk: Vector2i, local: Vector2i) -> Vector2i:
	return chunk * CHUNK_TILES + local
