class_name Chunk extends TileMapLayer
## One 32 x 32 block of terrain. Pooled and reused by ChunkManager.
## `data` is the 34 x 34 apron array from WorldGen.gen_chunk (with edits applied over it).

const N := WorldCoords.CHUNK_TILES
const STRIDE := WorldGen.APRON_TILES

var coord: Vector2i            # canonical chunk coordinate (x wrapped)
var data: PackedByteArray


func show_data(p_coord: Vector2i, p_data: PackedByteArray) -> void:
	coord = p_coord
	data = p_data
	for ly in N:
		var i := (ly + 1) * STRIDE + 1
		for lx in N:
			var id := data[i]
			if id == WorldGen.Tile.AIR:
				erase_cell(Vector2i(lx, ly))      # the node is recycled; clear what was there
			else:
				set_cell(Vector2i(lx, ly), 0, TileAtlasBuilder.atlas_coords(id, _mask(i)))
			i += 1
	enabled = true


## A tile changed at `local` (-1..32 on each axis: the apron counts). Updates the data and
## redraws that cell and its four neighbours, whose edge masks may have changed.
func write(local: Vector2i, id: int) -> void:
	data[WorldGen.apron_index(local)] = id
	_redraw(local)
	_redraw(local + Vector2i.UP)
	_redraw(local + Vector2i.RIGHT)
	_redraw(local + Vector2i.DOWN)
	_redraw(local + Vector2i.LEFT)


func _redraw(local: Vector2i) -> void:
	if local.x < 0 or local.y < 0 or local.x >= N or local.y >= N:
		return
	var i := WorldGen.apron_index(local)
	if data[i] == WorldGen.Tile.AIR:
		erase_cell(local)
	else:
		set_cell(local, 0, TileAtlasBuilder.atlas_coords(data[i], _mask(i)))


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
