extends "res://tests/suite.gd"
## The planet's six zones (tech spec M5 section 2).

const RING := 58368.0             # the launch toy's ring, px (3,648 tiles)


func test_six_equal_zones_round_the_ring() -> void:
	var first := Zones.first_for(RING)
	eq(Zones.width(RING), 9728.0, "a zone is 608 tiles: 9,728 px")
	eq(first, -4864.0, "home has the pad at its middle")
	eq(Zones.of(RING, first, 0.0), 0, "the pad is in zone 0")
	eq(Zones.of(RING, first, 4863.0), 0, "to just short of its east border")
	eq(Zones.of(RING, first, 4864.0), 1, "then zone 1")
	eq(Zones.of(RING, first, -4865.0), 5, "west of home is zone 5")
	eq(Zones.of(RING, first, RING * 0.5), 3, "the far side is zone 3")
	eq(Zones.of(RING, first, 100.0 + RING * 3.0), 0, "any lap of the ring")
	eq(Zones.of(RING, first, 100.0 - RING * 2.0), 0, "either way round")
	var seen := {}
	for z in Zones.COUNT:
		var mid := Zones.middle(RING, first, z)
		check(mid >= 0.0 and mid < RING, "zone %d's middle is on the ring" % z)
		eq(Zones.of(RING, first, mid), z, "and in its own zone")
		seen[Zones.of(RING, first, z * 9728.0)] = true
	eq(seen.size(), 6, "six zones")
	eq(Zones.middle(RING, first, 0), 0.0, "home's middle is the pad")
	# in tiles as well as px, and with zone 0 beginning anywhere
	eq(Zones.of(3648.0, -288.0, 319.0), 0, "in tiles: the 19 chunks round chunk 0")
	eq(Zones.of(3648.0, -288.0, 320.0), 1, "then the next 19")
	eq(Zones.of(3648.0, -288.0, -289.0), 5, "and the 19 before")


func test_borders_and_hops() -> void:
	var first := Zones.first_for(RING)
	eq(Zones.border_share(RING, first, 0.0, 800.0), 0.0, "the middle of a zone is all its own look")
	eq(Zones.border_share(RING, first, 4864.0, 800.0), 1.0, "a border is the mix's middle")
	check(absf(Zones.border_share(RING, first, 4864.0 - 400.0, 800.0) - 0.5) < 0.001, "half way into the blend")
	check(absf(Zones.border_share(RING, first, 4864.0 + 400.0, 800.0) - 0.5) < 0.001, "the same from the other side")
	eq(Zones.border_share(RING, first, 4864.0 - 801.0, 800.0), 0.0, "outside the blend, none")
	eq(Zones.hops(0, 1), 1, "one east")
	eq(Zones.hops(0, 5), -1, "one west")
	eq(Zones.hops(0, 3), 3, "the far side is three")
	eq(Zones.hops(4, 1), 3, "from two west to one east")
	eq(Zones.hops(1, 4), 3, "and back")
	eq(Zones.hops(2, 2), 0, "nowhere")


func test_looks() -> void:
	eq(Zones.LOOKS.size(), Zones.COUNT, "a look to each zone")
	eq(Zones.title(0), "MOUNTAINS", "home is the mountains")
	eq(Zones.title(3), "MUSHROOM FOREST", "the far side has a look of its own")
	var kinds := {}
	for z in Zones.COUNT:
		kinds[Zones.look(z)] = true
		check(Zones.look(z) != Zones.look(z + 1), "zone %d's look is not its east neighbour's" % z)
		check(Zones.NAMES.has(Zones.look(z)), "and has a name")
	eq(kinds.size(), 4, "four looks")
	check(Zones.look(1) != Zones.look(5), "east and west of home differ")
