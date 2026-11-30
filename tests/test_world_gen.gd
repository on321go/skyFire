extends "res://tests/suite.gd"

# Golden hashes for seed 1 on the home planet. Update deliberately whenever generation is
# changed on purpose (run the test; the failure message prints the new value).
# If these differ between the Mac and an iOS debug build, noise is not bit-portable:
# see tech spec section 10, risk 2.
const GOLDEN_SURFACE := "208d48db8a1711b3a4b8ec853b1aa7b6"   # chunk (0, 0): surface, dirt, ice
const GOLDEN_CAVES := "24d59d226b4ef9a113c261854f71b26c"     # chunk (5, 3): rock, caves, tunnels, ore, glow

var _planet: PlanetDef = load("res://data/planets/home.tres")


func test_shape_and_range() -> void:
	var data := WorldGen.gen_chunk(_planet, 1, Vector2i(5, 3))
	eq(data.size(), 34 * 34, "34 x 34 with apron")
	var bad := 0
	for b in data:
		if b >= WorldGen.Tile.size():
			bad += 1
	eq(bad, 0, "all ids are valid tiles")


func test_deterministic() -> void:
	for chunk: Vector2i in [Vector2i(0, 0), Vector2i(5, 3), Vector2i(37, 9), Vector2i(-1, -1)]:
		eq(WorldGen.gen_chunk(_planet, 1, chunk), WorldGen.gen_chunk(_planet, 1, chunk), "same seed twice %s" % chunk)


func test_seeds_differ() -> void:
	check(WorldGen.gen_chunk(_planet, 1, Vector2i(0, 0)) != WorldGen.gen_chunk(_planet, 2, Vector2i(0, 0)), "seed 1 vs 2 at (0,0)")
	check(WorldGen.gen_chunk(_planet, 1, Vector2i(5, 3)) != WorldGen.gen_chunk(_planet, 2, Vector2i(5, 3)), "seed 1 vs 2 at (5,3)")


func test_golden_hash() -> void:
	eq(WorldGen.chunk_md5(_planet, 1, Vector2i(0, 0)), GOLDEN_SURFACE, "seed 1 chunk (0,0)")
	eq(WorldGen.chunk_md5(_planet, 1, Vector2i(5, 3)), GOLDEN_CAVES, "seed 1 chunk (5,3)")


func test_chunk_matches_sampler() -> void:
	var sampler := WorldGen.Sampler.new(_planet, 7)
	var chunk := Vector2i(12, 2)
	var data := WorldGen.gen_chunk(_planet, 7, chunk)
	var mismatches := 0
	for ly in range(-1, 33):
		for lx in range(-1, 33):
			var local := Vector2i(lx, ly)
			if data[WorldGen.apron_index(local)] != sampler.tile(WorldCoords.chunk_local_to_cell(chunk, local)):
				mismatches += 1
	eq(mismatches, 0, "gen_chunk equals per-cell sampling, apron included")


func test_sky_and_bedrock() -> void:
	var sky := WorldGen.gen_chunk(_planet, 1, Vector2i(3, -2))
	eq(sky.count(WorldGen.Tile.AIR), sky.size(), "chunk row -2 is all air")
	var below := WorldGen.gen_chunk(_planet, 1, Vector2i(3, _planet.depth_chunks + 1))
	eq(below.count(WorldGen.Tile.BEDROCK), below.size(), "below the world is all bedrock")
	var sampler := WorldGen.Sampler.new(_planet, 1)
	for x in range(0, _planet.ring_tiles(), 61):
		eq(sampler.tile(Vector2i(x, _planet.depth_tiles())), WorldGen.Tile.BEDROCK, "bedrock at depth, x=%d" % x)
		# terrain(), not tile(): a wreck section may stand above the surface line
		var over := sampler.terrain(Vector2i(x, sampler.surface_y(x) - 1))      # a landform may stand there
		check(over == WorldGen.Tile.AIR or over == WorldGen.Tile.LANDFORM, "air or a landform above surface, x=%d (%d)" % [x, over])
		check(sampler.terrain(Vector2i(x, sampler.surface_y(x))) != WorldGen.Tile.AIR, "solid at surface, x=%d" % x)


func test_every_tile_type_exists() -> void:
	# Coarse sample of the whole planet: every material the generator claims to make shows up.
	var sampler := WorldGen.Sampler.new(_planet, 1)
	var seen: Dictionary[int, bool] = {}
	for y in range(-8, _planet.depth_tiles() + 1, 2):
		for x in range(0, _planet.ring_tiles(), 5):
			seen[sampler.tile(Vector2i(x, y))] = true
	for id: int in WorldGen.Tile.values():
		if id == WorldGen.Tile.SCRAP:
			continue                                 # space's alone (tests/test_space_field.gd)
		check(seen.has(id), "generator produces %s" % WorldGen.Tile.keys()[id])      # landforms and landing pads too, since the switch (step 23)

