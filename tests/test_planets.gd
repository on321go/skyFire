extends "res://tests/suite.gd"
## The planets since the switch (tech spec M5 step 23, 2026-11-23): `home`, three times
## round with six zones, which every save now rests on; and `home_m4`, the planet of
## milestones 1 to 4, kept only so the tests still cover a planet with no zones.

const HOME_GEN := "557ae4569c31"          # home, seed 1: every save rests on this. Changing it is a reset: Joey is told first
const M4_GEN := "e1c6acac7aa5"            # home_m4, seed 1: as it always was


func test_todays_world_is_untouched() -> void:
	var home := load("res://data/planets/home_m4.tres") as PlanetDef
	eq(WorldGen.fingerprint(home, 1), M4_GEN, "the old planet's fingerprint for seed 1 is what it was")
	eq(home.zone_count, 0, "it has no zones")
	eq(home.ring_tiles(), 1216, "and is 1,216 tiles round")
	eq(home.zone_of(500), 0, "with no zones everything is zone 0")


func test_the_new_planet() -> void:
	var p := load("res://data/planets/home.tres") as PlanetDef
	eq(WorldGen.fingerprint(p, 1), HOME_GEN, "home's fingerprint for seed 1 is what it was: no save is reset")
	eq(p.ring_tiles(), 3648, "three times round: 3,648 tiles")
	eq(p.ring_px(), 58368, "the launch toy's ring, to the pixel")
	eq(p.zone_count, Zones.COUNT, "six zones")
	eq(p.zone_tiles(), 608, "of 608 tiles")
	eq(p.zone_tiles() % WorldCoords.CHUNK_TILES, 0, "whole chunks: 19")
	eq(p.zone_first(), -288, "zone 0 begins nine chunks west of chunk 0")
	eq(posmod(p.zone_first(), WorldCoords.CHUNK_TILES), 0, "on a chunk line")
	eq(p.zone_of(-288), 0, "its first column")
	eq(p.zone_of(319), 0, "its last")
	eq(p.zone_of(320), 1, "then the east")
	eq(p.zone_of(-289), 5, "and before it the west")
	eq(p.zone_of(1824), 3, "the far side")
	eq(p.zone_middle(0), 16, "home's middle is in chunk 0")
	eq(p.crash_x, 16, "and the base comes down on it")
	eq(p.zone_middle(1), 624, "the next landing ground is 608 tiles on")
	var t0 := Time.get_ticks_msec()
	var s := WorldGen.Sampler.new(p, 1)
	var ms := Time.get_ticks_msec() - t0
	print("      (the new planet's world for seed 1 is made in %d ms: %d placements)" % [ms, s.structures.placements.size()])
	var base := s.structures.find(&"base")
	eq(p.zone_of(base.cell.x), 0, "the base stands in zone 0 (column %d)" % base.cell.x)
	for i in range(1, Structures.SECTIONS):
		eq(p.zone_of(s.structures.placements[i].cell.x), 0, "and each of the Anvil's sections lies in it")
	check(WorldGen.fingerprint(p, 1) != M4_GEN, "it is another world than the old one: every save of that is set aside")
	eq(WorldGen.fingerprint(p, 1), WorldGen.fingerprint(p, 1), "and the same every time it is made")


## The ring joins up at its seam, on the bigger ring as on today's.
func test_the_new_planets_seam() -> void:
	var p := load("res://data/planets/home.tres") as PlanetDef
	var last := p.ring_chunks - 1
	eq(WorldGen.gen_chunk(p, 1, Vector2i(-1, 2)), WorldGen.gen_chunk(p, 1, Vector2i(last, 2)), "chunk -1 is chunk 113")
	eq(WorldGen.gen_chunk(p, 1, Vector2i(last + 1, 2)), WorldGen.gen_chunk(p, 1, Vector2i(0, 2)), "chunk 114 is chunk 0")
	var s := WorldGen.Sampler.new(p, 1)
	var ring := p.ring_tiles()
	var worst := 0.0
	for x in range(-3, 3):
		worst = maxf(worst, absf(s.surface_h(x) - s.surface_h(x + 1)))
		eq(s.surface_y(x), s.surface_y(x + ring), "column %d is itself a lap on" % x)
	check(worst < 3.0, "the ground does not jump at the seam (%.2f tiles a column at most)" % worst)
