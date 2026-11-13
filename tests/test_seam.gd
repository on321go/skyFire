extends "res://tests/suite.gd"

var _planet: PlanetDef = load("res://data/planets/home.tres")


func test_surface_height_across_seam() -> void:
	var last := _planet.ring_tiles() - 1
	for world_seed: int in [1, 2, 3, 99, 123456]:
		var s := WorldGen.Sampler.new(_planet, world_seed)
		check(absi(s.surface_y(last) - s.surface_y(0)) <= 2, "seed %d: x=%d vs x=0 within 2 tiles" % [world_seed, last])


func test_x_is_periodic() -> void:
	var s := WorldGen.Sampler.new(_planet, 1)
	var ring := _planet.ring_tiles()
	var mismatches := 0
	for y in range(-20, 330, 7):
		for x in range(-40, 40):
			if s.tile(Vector2i(x, y)) != s.tile(Vector2i(x + ring, y)) or s.tile(Vector2i(x, y)) != s.tile(Vector2i(x - ring, y)):
				mismatches += 1
	eq(mismatches, 0, "tile(x) == tile(x +/- ring)")


func test_apron_matches_across_seam() -> void:
	var last := _planet.ring_chunks - 1
	for cy in range(-1, _planet.depth_chunks):
		var west := WorldGen.gen_chunk(_planet, 1, Vector2i(last, cy))
		var east := WorldGen.gen_chunk(_planet, 1, Vector2i(0, cy))
		var mismatches := 0
		for ly in 32:
			# right apron of the last chunk is the first column of chunk 0, and vice versa
			if west[WorldGen.apron_index(Vector2i(32, ly))] != east[WorldGen.apron_index(Vector2i(0, ly))]:
				mismatches += 1
			if east[WorldGen.apron_index(Vector2i(-1, ly))] != west[WorldGen.apron_index(Vector2i(31, ly))]:
				mismatches += 1
		eq(mismatches, 0, "aprons agree across the seam, chunk row %d" % cy)
	# unwrapped chunk indices generate the same bytes as their canonical twin
	eq(WorldGen.gen_chunk(_planet, 1, Vector2i(-1, 2)), WorldGen.gen_chunk(_planet, 1, Vector2i(last, 2)), "chunk -1 == chunk 37")
	eq(WorldGen.gen_chunk(_planet, 1, Vector2i(last + 1, 2)), WorldGen.gen_chunk(_planet, 1, Vector2i(0, 2)), "chunk 38 == chunk 0")
