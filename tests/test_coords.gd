extends "res://tests/suite.gd"

const RING := 1216


func test_wrap_x() -> void:
	eq(WorldCoords.wrap_x(0, RING), 0, "zero")
	eq(WorldCoords.wrap_x(1215, RING), 1215, "last")
	eq(WorldCoords.wrap_x(1216, RING), 0, "one ring")
	eq(WorldCoords.wrap_x(2432, RING), 0, "two rings")
	eq(WorldCoords.wrap_x(-1, RING), 1215, "minus one")
	eq(WorldCoords.wrap_x(-1216, RING), 0, "minus one ring")
	eq(WorldCoords.wrap_x(-1217, RING), 1215, "minus one ring and one")
	eq(WorldCoords.wrap_x(3 * RING + 7, RING), 7, "multiple plus offset")
	eq(WorldCoords.wrap_cell(Vector2i(-1, -5), RING), Vector2i(1215, -5), "wrap_cell keeps y")
	eq(WorldCoords.wrap_chunk(Vector2i(-1, 3), 38), Vector2i(37, 3), "wrap_chunk negative")
	eq(WorldCoords.wrap_chunk(Vector2i(38, -2), 38), Vector2i(0, -2), "wrap_chunk one ring")
	near(WorldCoords.wrap_px_x(-0.5, 19456.0), 19455.5, 0.0001, "wrap_px_x negative")
	near(WorldCoords.wrap_px_x(19456.0, 19456.0), 0.0, 0.0001, "wrap_px_x one ring")


func test_px_cell() -> void:
	eq(WorldCoords.px_to_cell(Vector2(0, 0)), Vector2i(0, 0), "origin")
	eq(WorldCoords.px_to_cell(Vector2(15.99, 15.99)), Vector2i(0, 0), "inside first cell")
	eq(WorldCoords.px_to_cell(Vector2(16, 16)), Vector2i(1, 1), "second cell")
	eq(WorldCoords.px_to_cell(Vector2(-0.01, -0.01)), Vector2i(-1, -1), "just negative")
	eq(WorldCoords.px_to_cell(Vector2(-16, -16.01)), Vector2i(-1, -2), "negative edge")
	eq(WorldCoords.cell_to_px(Vector2i(-2, 3)), Vector2(-32, 48), "cell_to_px")
	eq(WorldCoords.cell_center_px(Vector2i(0, -1)), Vector2(8, -8), "cell_center_px")
	for cell: Vector2i in _sample_cells():
		eq(WorldCoords.px_to_cell(WorldCoords.cell_to_px(cell)), cell, "corner round-trip")
		eq(WorldCoords.px_to_cell(WorldCoords.cell_center_px(cell)), cell, "centre round-trip")


func test_cell_chunk() -> void:
	eq(WorldCoords.cell_to_chunk(Vector2i(0, 0)), Vector2i(0, 0), "origin")
	eq(WorldCoords.cell_to_chunk(Vector2i(31, 31)), Vector2i(0, 0), "last of chunk 0")
	eq(WorldCoords.cell_to_chunk(Vector2i(32, 32)), Vector2i(1, 1), "first of chunk 1")
	eq(WorldCoords.cell_to_chunk(Vector2i(-1, -1)), Vector2i(-1, -1), "sky chunk")
	eq(WorldCoords.cell_to_chunk(Vector2i(-32, -33)), Vector2i(-1, -2), "negative edge")
	eq(WorldCoords.cell_to_chunk(Vector2i(1215, 319)), Vector2i(37, 9), "last cell of the world")
	eq(WorldCoords.cell_to_local(Vector2i(-1, -1)), Vector2i(31, 31), "local of negative cell")
	eq(WorldCoords.cell_to_local(Vector2i(33, 64)), Vector2i(1, 0), "local of positive cell")
	for cell: Vector2i in _sample_cells():
		var chunk := WorldCoords.cell_to_chunk(cell)
		var local := WorldCoords.cell_to_local(cell)
		check(local.x >= 0 and local.x < 32 and local.y >= 0 and local.y < 32, "local in range %s" % cell)
		eq(WorldCoords.chunk_local_to_cell(chunk, local), cell, "chunk+local round-trip")
		eq(WorldCoords.index_to_local(WorldCoords.local_to_index(local)), local, "index round-trip")
		eq(WorldCoords.cell_to_chunk(WorldCoords.chunk_to_cell(chunk)), chunk, "chunk origin round-trip")


func test_px_chunk() -> void:
	eq(WorldCoords.chunk_to_px(Vector2i(37, -2)), Vector2(18944, -1024), "chunk_to_px")
	eq(WorldCoords.px_to_chunk(Vector2(511.9, 0)), Vector2i(0, 0), "inside chunk 0")
	eq(WorldCoords.px_to_chunk(Vector2(512, -0.1)), Vector2i(1, -1), "chunk borders")
	for cell: Vector2i in _sample_cells():
		eq(WorldCoords.px_to_chunk(WorldCoords.cell_center_px(cell)), WorldCoords.cell_to_chunk(cell), "px and cell agree on chunk")
	eq(WorldCoords.local_to_index(Vector2i(31, 31)), WorldCoords.CHUNK_CELLS - 1, "last index")


func _sample_cells() -> Array[Vector2i]:
	return [Vector2i(0, 0), Vector2i(1, 1), Vector2i(31, 31), Vector2i(32, 32), Vector2i(-1, -1),
		Vector2i(-32, -32), Vector2i(-33, -65), Vector2i(1215, 319), Vector2i(1216, -64), Vector2i(607, 150)]
