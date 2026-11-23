extends "res://tests/suite.gd"

var _planet: PlanetDef = load("res://data/planets/home.tres")
const AIR := WorldGen.Tile.AIR
const ORE := WorldGen.Tile.ORE


func _solid_cell(e: WorldEdits, x: int) -> Vector2i:
	return Vector2i(x, e.sampler.surface_y(x) + 2)


func test_set_and_read_back() -> void:
	var e := WorldEdits.new(_planet, 1)
	var cell := _solid_cell(e, 100)
	var generated := e.tile(cell)
	check(generated != AIR, "picked a solid cell")
	eq(e.set_tile(cell, AIR), generated, "set returns the old id")
	eq(e.tile(cell), AIR, "reads back the edit")
	eq(e.edit_count(), 1, "one edit")
	eq(e.tile(cell + Vector2i(1, 0)), e.sampler.tile(cell + Vector2i(1, 0)), "neighbour untouched")


func test_overwrite_and_restore() -> void:
	var e := WorldEdits.new(_planet, 1)
	var cell := _solid_cell(e, 100)
	var generated := e.tile(cell)
	e.set_tile(cell, AIR)
	eq(e.set_tile(cell, ORE), AIR, "overwrite returns previous edit")
	eq(e.tile(cell), ORE, "overwritten value")
	eq(e.edit_count(), 1, "still one edit")
	eq(e.chunk_edits(WorldCoords.cell_to_chunk(cell)).size(), 2, "one pair stored")
	e.set_tile(cell, generated)
	eq(e.tile(cell), generated, "restored to generated")
	eq(e.edit_count(), 0, "restoring removes the diff")
	eq(e.chunk_edits(WorldCoords.cell_to_chunk(cell)).size(), 0, "no pairs left")
	eq(e.set_tile(cell, generated), generated, "no-op set")
	eq(e.edit_count(), 0, "no-op stores nothing")


func test_pairs_format() -> void:
	var e := WorldEdits.new(_planet, 1)
	var cell := Vector2i(70, 50)          # chunk (2, 1), local (6, 18)
	var to := AIR if e.tile(cell) == ORE else ORE     # whatever the ground there is, an edit changes it
	e.set_tile(cell, to)
	var pairs := e.chunk_edits(Vector2i(2, 1))
	eq(pairs, PackedInt32Array([18 * 32 + 6, to]), "(local_index, tile_id)")


func test_wraps_x() -> void:
	var e := WorldEdits.new(_planet, 1)
	var ring := _planet.ring_tiles()
	var cell := _solid_cell(e, 0)
	e.set_tile(Vector2i(cell.x - ring, cell.y), AIR)
	eq(e.tile(cell), AIR, "edit at x - ring lands on canonical x")
	eq(e.tile(Vector2i(cell.x + ring, cell.y)), AIR, "and reads back at x + ring")
	eq(e.chunk_edits(Vector2i(0, WorldCoords.cell_to_chunk(cell).y)).size(), 2, "stored under canonical chunk")
	var last := Vector2i(-1, e.sampler.surface_y(-1) + 2)
	e.set_tile(last, AIR)
	eq(e.chunk_edits(Vector2i(_planet.ring_chunks - 1, WorldCoords.cell_to_chunk(last).y)).size(), 2, "x = -1 stored in the last chunk")


func test_serialise_round_trip() -> void:
	var a := WorldEdits.new(_planet, 1)
	for x in range(90, 140, 3):
		a.set_tile(_solid_cell(a, x), AIR)
	a.set_tile(Vector2i(300, 100), ORE)
	a.set_tile(Vector2i(-5, 200), AIR)
	var b := WorldEdits.new(_planet, 1)
	b.load_bytes(a.to_bytes())
	eq(b.edit_count(), a.edit_count(), "same number of edits")
	eq(b.to_bytes(), a.to_bytes(), "bytes equal after round trip")
	var mismatches := 0
	for y in range(-10, 220):
		for x in range(-8, 310, 2):
			if a.tile(Vector2i(x, y)) != b.tile(Vector2i(x, y)):
				mismatches += 1
	eq(mismatches, 0, "every sampled cell equal")
	b.load_bytes(PackedByteArray())
	eq(b.edit_count(), 0, "empty bytes load as no edits")
