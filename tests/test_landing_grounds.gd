extends "res://tests/suite.gd"
## Landing grounds (tech spec M5 section 4 and step 13): flat, floored with PAD, one a
## zone, clear of landforms, with room for the pad, the fabricator, two berths and the
## teleport pad; and at home laid round the base.

const SEEDS: Array[int] = [1, 2, 3, 77, 561366]

var _home: PlanetDef = load("res://data/planets/home_m4.tres")
var _p: PlanetDef = load("res://data/planets/home.tres")


func test_todays_planet_has_none() -> void:
	check(not LandingGrounds.has(_home), "no landing ground on a planet without looks")
	check(not LandingGrounds.on_flat(_home, 14), "nothing is flattened")
	eq(WorldGen.fingerprint(_home, 1), "e1c6acac7aa5", "and its world is what it was")


func test_the_layout() -> void:
	var places := LandingGrounds.places(1000)
	var spans := []
	for id: StringName in places:
		spans.append(places[id])
		check(places[id].x >= 1000 - LandingGrounds.REACH and places[id].x + places[id].y <= 1000 + LandingGrounds.REACH, "%s is within the layout's reach" % id)
	for a: Vector2i in spans:
		for b: Vector2i in spans:
			check(a == b or a.x + a.y <= b.x or b.x + b.y <= a.x, "no two places overlap (%s, %s)" % [a, b])
	eq(places[&"build"], Vector2i(986, 28), "the build pad is the widest ship's width, centred")
	eq(places[&"berth_0"].y, 28, "a berth holds the widest ship")
	eq(places[&"berth_1"].y, 28, "both do")
	var pad := Rect2i(places[&"build"].x, 0, 28, 10)
	check(FabricatorSite.clear_of(pad, 3648, Vector2i(places[&"fabricator"].x, 0)), "the fabricator's strip is clear of the pad's keep-out")
	check(LandingGrounds.REACH + 6 <= _p.landing_half_tiles, "the flat is wider than the layout, with six tiles to spare for where the base comes down")


func test_flat_floored_and_clear() -> void:
	for world_seed in SEEDS:
		var s := WorldGen.Sampler.new(_p, world_seed)
		var half := _p.landing_half_tiles
		for z in _p.zone_count:
			var mid := _p.zone_middle(z)
			var level := s.ground_level(z)
			check(absi(level) <= LandingGrounds.LEVEL_MAX, "seed %d zone %d: the ground lies near row 0 (%d)" % [world_seed, z, level])
			var pads := 0
			for x in range(mid - half, mid + half + 1):
				eq(s.surface_y(x), level, "seed %d zone %d: flat at column %d" % [world_seed, z, x])
				check(not s.landforms.covers(x), "no landform on it")
				eq(s.tile(Vector2i(x, level - 1)), WorldGen.Tile.AIR if s.structures.index_at(Vector2i(x, level - 1)) < 0 else WorldGen.Tile.WRECK, "open sky over it but for what stands there")
				var floor_tile := s.terrain(Vector2i(x, level))
				if floor_tile == WorldGen.Tile.PAD:
					pads += 1
				check(s.terrain(Vector2i(x, level + 1)) != WorldGen.Tile.PAD, "the floor is one tile thick")
			check(pads >= (half * 2 + 1) * 3 / 4, "seed %d zone %d: floored with PAD (%d of %d columns)" % [world_seed, z, pads, half * 2 + 1])
			# its two ends meet the hills without a step
			var worst := 0
			for x in range(mid - half - LandingGrounds.RAMP - 2, mid + half + LandingGrounds.RAMP + 2):
				worst = maxi(worst, absi(s.surface_y(x) - s.surface_y(x + 1)))
			check(worst <= 5, "seed %d zone %d: no cliff where the ground meets the hills (%d)" % [world_seed, z, worst])
			# everything of the layout stands on the flat
			var c := LandingGrounds.centre(_p, z, s.structures)
			check(absi(c - mid) <= 6, "seed %d zone %d: the layout's centre is within six of the zone's middle (%d)" % [world_seed, z, c - mid])
			var places := LandingGrounds.places(c)
			for id: StringName in places:
				for x in range(places[id].x, places[id].x + places[id].y):
					check(LandingGrounds.on_flat(_p, x), "%s is on the flat" % id)
		# at home the base stands on its ground, and nothing of the Anvil is buried under the layout
		var base := s.structures.find(&"base")
		eq(base.cell.y + base.size.y, s.ground_level(0), "seed %d: the base stands on home's floor" % world_seed)
		var c0 := LandingGrounds.centre(_p, 0, s.structures)
		for i in range(1, Structures.SECTIONS):
			var p := s.structures.placements[i]
			check(p.cell.x + p.size.x <= c0 - LandingGrounds.REACH or p.cell.x >= c0 + LandingGrounds.REACH, "seed %d: the Anvil's %s is not under the layout (column %d)" % [world_seed, p.id, p.cell.x])
			eq(_p.zone_of(p.cell.x), 0, "and is still in the home zone")
		# no PAD over anything buried
		for i in range(1, s.structures.placements.size()):
			var p := s.structures.placements[i]
			for x in range(p.cell.x, p.cell.x + p.size.x):
				for y in range(-12, 12):
					check(s.terrain(Vector2i(x, y)) != WorldGen.Tile.PAD, "seed %d: no floor that cannot be dug over %s" % [world_seed, p.id])
		if world_seed == 1:
			var levels := []
			for z in _p.zone_count:
				levels.append(s.ground_level(z))
			print("      (seed 1: the six grounds lie on rows %s; home's layout is centred on column %d)" % [levels, c0])
	eq((load("res://data/tiles/pad.tres") as TileDef).min_laser_tier, 99, "no laser cuts the floor")
