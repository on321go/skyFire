extends "res://tests/suite.gd"
## The crashed ship's four hull sections: footprints, placement rules, determinism, the seam.
## The buried sites that follow them in Structures.placements are tests/test_sites.gd's.

const WRECK := WorldGen.Tile.WRECK
const AIR := WorldGen.Tile.AIR
const SEEDS: PackedInt32Array = [1, 2, 3, 99, 123456]

var _planet: PlanetDef = load("res://data/planets/home.tres")


func _count(solid: PackedByteArray) -> int:
	return solid.size() - solid.count(0)


func test_footprints() -> void:
	var specs := ShipSpecs.anvil_sections()
	eq(specs.size(), 4, "four sections")
	var want_size: Array[Vector2i] = [Vector2i(6, 4), Vector2i(12, 4), Vector2i(6, 4), Vector2i(12, 4 / 2)]
	var want_tiles: PackedInt32Array = [24, 36, 24, 24]      # the nose: four 45 degree wedge cells at 3 tiles each
	for i in specs.size():
		var fp := ShipSpecs.footprint(specs[i])
		eq(fp["size"], want_size[i], "%s size" % specs[i]["id"])
		eq(_count(fp["solid"]), want_tiles[i], "%s solid tiles" % specs[i]["id"])


func test_turned() -> void:
	var size := Vector2i(3, 2)
	var grid := PackedByteArray([1, 0, 0,
			1, 1, 0])
	eq(Structures.turned(size, grid, 0, false), [size, grid], "no turn")
	eq(Structures.turned(size, grid, 1, false), [Vector2i(2, 3), PackedByteArray([1, 1, 1, 0, 0, 0])], "quarter turn clockwise")
	eq(Structures.turned(size, grid, 2, false), [size, PackedByteArray([0, 1, 1, 0, 0, 1])], "half turn")
	eq(Structures.turned(size, grid, 0, true), [size, PackedByteArray([0, 0, 1, 0, 1, 1])], "mirrored")
	eq(Structures.turned(size, grid, 4, false), [size, grid], "four turns is none")


func test_placed_in_the_world() -> void:
	for world_seed in SEEDS:
		var s := WorldGen.Sampler.new(_planet, world_seed)
		var st := s.structures
		check(st.placements.size() > Structures.SECTIONS, "seed %d: the four sections, then the sites" % world_seed)
		var filled := 0
		var wrong := 0
		for i in Structures.SECTIONS:
			var p := st.placements[i]
			for y in p.size.y:
				for x in p.size.x:
					var cell := p.cell + Vector2i(x, y)
					if p.solid[y * p.size.x + x] == 0:
						continue
					filled += 1
					if s.tile(cell) != WRECK or st.index_at(cell) != i:
						wrong += 1
		eq(filled, 24 + 36 + 24 + 24, "seed %d: every section whole" % world_seed)
		eq(wrong, 0, "seed %d: every footprint tile is WRECK and belongs to its own section" % world_seed)


func test_placement_rules() -> void:
	var ring := _planet.ring_tiles()
	for world_seed in SEEDS:
		var s := WorldGen.Sampler.new(_planet, world_seed)
		var st := s.structures
		var base := st.find(&"base")
		var base_x := base.cell.x + base.size.x / 2
		check(absi(posmod(base_x - _planet.crash_x + ring / 2, ring) - ring / 2) <= _planet.crash_scan, "seed %d: base within crash_scan of crash_x" % world_seed)
		check(s.terrain(Vector2i(base.cell.x, base.cell.y + base.size.y - 1)) == AIR \
				or s.terrain(Vector2i(base.cell.x + base.size.x - 1, base.cell.y + base.size.y - 1)) == AIR \
				or s.surface_y(base_x) == base.cell.y + base.size.y, "seed %d: base stands on the lowest ground under it" % world_seed)
		var grounded := 0
		for x in base.size.x:
			if s.terrain(Vector2i(base.cell.x + x, base.cell.y + base.size.y)) != AIR:
				grounded += 1
		eq(grounded, base.size.x, "seed %d: ground under the whole base" % world_seed)
		# distance from the base, the short way round
		var ids: Array[StringName] = [&"nose", &"cargo", &"engines"]
		for i in ids.size():
			var p := st.find(ids[i])
			var d := posmod(p.cell.x + p.size.x / 2 - base_x + ring / 2, ring) - ring / 2
			var slack := _planet.wreck_jitter + Structures.X_SCAN + 1
			check(absi(absi(d) - _planet.wreck_dist[i]) <= slack, "seed %d: %s is %d tiles from the base" % [world_seed, ids[i], d])
		# the nose shows above ground; the other two are hidden with a margin of ground all round
		var nose := st.find(&"nose")
		var showing := 0
		for x in nose.size.x:
			if nose.cell.y < s.surface_y(nose.cell.x + x) and nose.solid[x] + nose.solid[nose.size.x + x] > 0:
				showing += 1
		check(showing >= 2, "seed %d: the nose has a tip above ground (%d columns)" % [world_seed, showing])
		for id: StringName in [&"cargo", &"engines"]:
			var p := st.find(id)
			var open := 0
			var m := Structures.HIDE_MARGIN
			for y in range(p.cell.y - m, p.cell.y + p.size.y + m):
				for x in range(p.cell.x - m, p.cell.x + p.size.x + m):
					if s.terrain(Vector2i(x, y)) == AIR:
						open += 1
			eq(open, 0, "seed %d: %s is fully buried, no air within %d tiles" % [world_seed, id, m])
			check(p.cell.y > s.surface_y(p.cell.x + p.size.x / 2) + m, "seed %d: %s is below the surface" % [world_seed, id])


func test_deterministic_and_seeded() -> void:
	var a := _layout(1)
	Structures.clear_cache()
	eq(_layout(1), a, "same seed, rebuilt from scratch")
	check(_layout(2) != a, "seed 2 differs from seed 1")


func _layout(world_seed: int) -> Array:
	var out := []
	for p in WorldGen.Sampler.new(_planet, world_seed).structures.placements:
		out.append([p.id, p.cell, p.size, p.turns, p.flip, p.solid])
	return out


func test_across_the_seam() -> void:
	var planet := _planet.duplicate() as PlanetDef
	planet.crash_x = 1                               # the base now spans the ring seam
	planet.crash_scan = 0
	planet.crash_apron = 0
	var s := WorldGen.Sampler.new(planet, 1)
	var base := s.structures.find(&"base")
	var ring := planet.ring_tiles()
	eq(base.cell.x, ring - 2, "base starts two tiles before the seam")
	var y := base.cell.y + 1
	eq(s.tile(Vector2i(ring - 2, y)), WRECK, "west of the seam")
	eq(s.tile(Vector2i(-2, y)), WRECK, "west of the seam, unwrapped x")
	eq(s.tile(Vector2i(3, y)), WRECK, "east of the seam")
	eq(s.tile(Vector2i(ring + 3, y)), WRECK, "east of the seam, x past the ring")
	check(s.tile(Vector2i(4, y)) != WRECK, "one past the base")
	var last := planet.ring_chunks - 1
	var cy := floori(y / 32.0)
	var west := WorldGen.gen_chunk(planet, 1, Vector2i(last, cy))
	var east := WorldGen.gen_chunk(planet, 1, Vector2i(0, cy))
	var mismatches := 0
	for ly in 32:
		if west[WorldGen.apron_index(Vector2i(32, ly))] != east[WorldGen.apron_index(Vector2i(0, ly))]:
			mismatches += 1
		if east[WorldGen.apron_index(Vector2i(-1, ly))] != west[WorldGen.apron_index(Vector2i(31, ly))]:
			mismatches += 1
	eq(mismatches, 0, "aprons agree across the seam with a section on it")


func test_reveal() -> void:
	var e := WorldEdits.new(_planet, 1)
	var st := e.sampler.structures
	var base := st.find(&"base")
	check(e.wreck_shows(base.cell + Vector2i(base.size.x / 2, base.size.y - 1)), "the base always shows")
	var cargo := st.find(&"cargo")
	var corner := cargo.cell                          # the cargo block is a full square: every tile is hull
	check(not e.wreck_shows(corner), "buried cargo is hidden")
	check(not e.wreck_shows(corner + Vector2i(-1, 0)), "ground beside it is not hull")
	e.set_tile(corner + Vector2i(-3, 0), AIR)
	check(not e.wreck_shows(corner), "air three tiles away: still hidden")
	e.set_tile(corner + Vector2i(-2, 0), AIR)
	check(e.wreck_shows(corner), "air two tiles away: shows")
	check(e.wreck_shows(corner + Vector2i(0, 2)), "and two tiles down the same edge")
	check(not e.wreck_shows(corner + Vector2i(0, 3)), "but not three")
	check(not e.wreck_shows(corner + Vector2i(1, 0)), "nor a tile further in")


func test_found_and_uncovered() -> void:
	var e := WorldEdits.new(_planet, 1)
	var st := e.sampler.structures
	var i := st.placements.find(st.find(&"cargo"))
	var cargo := st.placements[i]
	eq(cargo.around.size(), 8 * 6 - 6 * 4, "a 6 x 4 block has 24 cells round it")
	check(not e.section_showing(i), "buried: nothing shows")
	near(e.section_uncovered(i), 0.0, 0.0001, "buried: 0 uncovered")
	e.set_tile(cargo.cell + Vector2i(-1, 0), AIR)
	check(e.section_showing(i), "one tile dug beside it: it shows")
	near(e.section_uncovered(i), 1.0 / 24.0, 0.0001, "one of 24 open")
	for d in cargo.around:
		e.set_tile(cargo.cell + d, AIR)
	near(e.section_uncovered(i), 1.0, 0.0001, "all round it open")
	var nose := st.placements.find(st.find(&"nose"))
	check(e.section_showing(nose), "the nose shows from the start")
	check(e.section_uncovered(nose) < 0.8, "but is not dug out")
	var bad := 0
	for d in st.placements[nose].around:                  # a wedge-cornered shape: check the rule, not a count
		var c := st.placements[nose].cell + d
		var touching := false
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				touching = touching or st.index_at(c + Vector2i(dx, dy)) == nose
		if st.index_at(c) >= 0 or not touching:
			bad += 1
	eq(bad, 0, "nose: every cell round it is outside the hull and touches it")


func test_distance_to() -> void:
	var planet := _planet.duplicate() as PlanetDef
	planet.crash_x = 1
	planet.crash_scan = 0
	planet.crash_apron = 0
	var st := WorldGen.Sampler.new(planet, 1).structures     # base spans x -2..3, across the seam
	var base := st.find(&"base")
	var ring := planet.ring_tiles()
	var y := base.cell.y
	eq(st.distance_to(0, Vector2i(0, y)), 0, "inside")
	eq(st.distance_to(0, Vector2i(ring - 2, y + 3)), 0, "inside, west of the seam")
	eq(st.distance_to(0, Vector2i(4, y)), 1, "one tile east")
	eq(st.distance_to(0, Vector2i(ring - 3, y)), 1, "one tile west, across the seam")
	eq(st.distance_to(0, Vector2i(9, y - 2)), 6, "the larger of the two gaps")
	eq(st.distance_to(0, Vector2i(2, y + 3 + 9)), 9, "below")


## M4D step 8: a hull drawn lying down, stood on its tail.
func test_on_tail() -> void:
	var lying := {"name": "X", "rows": ["1A#2", "#ED3"], "shapes": [[4.0, 0.0, 5.0, 1.0, 4.0, 2.0]],
		"features": [{"type": "thruster", "x": 0.1, "y": 0.5, "len": 0.5}, {"type": "thruster", "x": 0.1, "y": 1.5, "len": 0.5},
			{"type": "bell", "x": 1.5, "y": 2.0}, {"type": "leg", "x": 2.5, "y": 2.0}, {"type": "port", "x": 3.0, "y": 1.0},
			{"type": "cannon", "x": 2.0, "y": 0.0, "r": 0.3, "deg": -90.0}]}
	var up := ShipSpecs.on_tail(lying, Vector2(1.0, 0.5))
	eq(up["rows"], ["12", "#D", "##", "4#"], "the front column is the top row; wedges turn with it; the belly's bell and the antenna are plain hull")
	eq(up["shapes"][0], [0.0, 0.0, 1.0, -1.0, 2.0, 0.0], "the nose points up")
	eq(up["shapes"].size(), 2, "and the one bell mounted higher than the others has a pylon")
	var want: Array = [1.0 - ShipSpecs.PYLON_HALF, 3.5 - ShipSpecs.PYLON_ROOT, 1.0 + ShipSpecs.PYLON_HALF, 3.5 - ShipSpecs.PYLON_ROOT, 1.0 + ShipSpecs.PYLON_HALF, 3.9, 1.0 - ShipSpecs.PYLON_HALF, 3.9]
	for i in want.size():
		near(float(up["shapes"][1][i]), float(want[i]), 0.0001, "the pylon runs from where it is mounted down to the others' height (%d)" % i)
	var bells := 0
	for f: Dictionary in up["features"]:
		check(f["type"] != "thruster" and f["type"] != "leg", "no thruster or leg is left (%s)" % f["type"])
		if f["type"] == "bell":
			bells += 1
			near(float(f["y"]), 3.9, 0.0001, "every bell hangs at the height of the lowest")
		if f["type"] == "cannon":
			eq([f["x"], f["y"], f["deg"]], [0.0, 2.0, -180.0], "a gun that pointed up points back along the roof, now the left side")
		if f["type"] == "port":
			eq([f["x"], f["y"]], [1.0, 1.0], "a porthole moves with the hull")
	eq(bells, 3, "two thrusters and the third asked for, as bells; the belly's own is gone")
	eq(ShipSpecs.footprint(up)["size"], Vector2i(4, 8), "two cells wide, four tall, in tiles")


## A new game draws its seed at random (Save.open_slot: 2 to 999,999): a world is made for any of them.
func test_any_seed_a_new_game_may_draw() -> void:
	for world_seed: int in [2, 7, 48213, 500000, 999999]:
		var st := WorldGen.Sampler.new(_planet, world_seed).structures
		eq(st.placements.size(), Structures.SECTIONS + Sites.list(world_seed, _planet).size(), "seed %d: every section and site has a place" % world_seed)
		check(st.find(&"base") != null, "seed %d: the base stands" % world_seed)
