extends "res://tests/suite.gd"
## Several ships (tech spec M5 section 4, step 16): a ship standing on a berth as data,
## and where on a landing ground it stands.

var _p5: PlanetDef = load("res://data/planets/home.tres")


func _plan_of(ship: StringName) -> ShipPlan:
	var e := ShipCatalogue.entry(ship)
	var have: Array[StringName] = []
	have.assign(e["parts"])
	return ShipCatalogue.plan(e, have, ShipSpecs.library())


func test_saved_and_loaded() -> void:
	var lib := ShipSpecs.library()
	var s := StandingShip.make(_plan_of(&"heavy"), 3, &"berth_1")
	eq(s.ship.hull.engine_slots, 3, "the Heavy from its pieces: its own hull, three engine slots")
	near(s.ship.fuel, s.ship.hull.fuel, 0.0001, "new: a full tank")
	s.ship.fuel = 12.5
	check(s.ship.fit(0, Item.make(&"engine", 2)) == null, "an engine fitted")
	var data := s.to_data()
	eq([data["zone"], data["place"], (data["plan"] as Array).size()], [3, "berth_1", 4], "saved with its zone, its place and its four pieces")
	var back := StandingShip.from_data(JSON.parse_string(JSON.stringify(data)), lib)
	check(back != null, "read back from the save's text")
	eq([back.zone, back.place], [3, &"berth_1"], "where it stood")
	eq(back.plan.to_data(), s.plan.to_data(), "to its plan")
	near(back.ship.fuel, 12.5, 0.0001, "with its fuel")
	eq([back.ship.item(0).type, back.ship.item(0).rarity], [&"engine", 2], "and what was fitted")
	eq(back.ship.hull.engine_slots, 3, "its hull is its plan's")
	eq(StandingShip.make(ShipPlan.anvil(ShipPlan.SNAP_AT), 0, &"berth_0").ship.hull.id, &"anvil", "the Anvil is still called the Anvil")
	# in the open (step 22b): saved with the cell it stands on
	var field := StandingShip.make(_plan_of(&"interceptor"), 2, StandingShip.OPEN)
	field.cell = Vector2i(1403, -7)
	field.placed = true
	var out := field.to_data()
	eq([out["place"], out["cell"]], ["open", [1403, -7]], "a ship in the open is saved with where it stands")
	var again := StandingShip.from_data(JSON.parse_string(JSON.stringify(out)), lib)
	check(again != null and again.place == StandingShip.OPEN and again.cell == Vector2i(1403, -7) and again.placed and again.zone == 2, "and read back standing there")
	out.erase("cell")
	check(StandingShip.from_data(out, lib) == null, "one in the open with no cell is not a ship that stands anywhere")
	check(not out.has("cell") and not s.to_data().has("cell"), "a ship on a berth saves no cell: its berth says where it is")
	# what is not a ship on a berth
	check(StandingShip.from_data({"hull": "anvil", "fuel": 3.0, "slots": []}, lib) == null, "the build pad's entry (no plan, no place) is not one")
	var bad := data.duplicate(true)
	bad["place"] = "build"
	check(StandingShip.from_data(bad, lib) == null, "nor is one whose place is no berth")
	bad = data.duplicate(true)
	bad["plan"][0]["id"] = "a_part_there_is_not"
	check(StandingShip.from_data(bad, lib) == null, "nor one with a part nobody knows")


## On a berth: inside its 28 columns, on the flat, its feet (or its engines) on the floor.
func test_where_it_stands() -> void:
	for world_seed: int in [1, 2, 77]:
		var s := WorldGen.Sampler.new(_p5, world_seed)
		for zone in _p5.zone_count:
			var places := LandingGrounds.places(LandingGrounds.centre(_p5, zone, s.structures))
			var rects: Array[Rect2i] = []
			for berth in StandingShip.BERTHS:
				for ship: StringName in [&"interceptor", &"heavy"]:
					var size: Vector2i = ShipSpecs.footprint(_plan_of(ship).spec())["size"]
					for hang: int in [0, 2]:
						var cell := LandingGrounds.ship_cell(_p5, zone, berth, size, s, hang)
						var at: Vector2i = places[berth]
						check(cell.x >= at.x and cell.x + size.x <= at.x + at.y, "seed %d zone %d %s: the %s is inside its berth's columns" % [world_seed, zone, berth, ship])
						check(absi((cell.x * 2 + size.x) - (at.x * 2 + at.y)) <= 1, "seed %d zone %d %s: on its middle" % [world_seed, zone, berth])
						var open := true
						for x in size.x:
							check(LandingGrounds.on_flat(_p5, cell.x + x), "seed %d zone %d %s: on the flat" % [world_seed, zone, berth])
							eq(s.surface_y(cell.x + x), cell.y + size.y + hang, "seed %d zone %d %s: the floor is %d rows under its hull" % [world_seed, zone, berth, hang])
							for y in size.y + hang:
								open = open and s.tile(cell + Vector2i(x, y)) == WorldGen.Tile.AIR
						check(open, "seed %d zone %d %s: open sky where the %s stands" % [world_seed, zone, berth, ship])
				rects.append(Rect2i(places[berth].x, 0, places[berth].y, 1))
			rects.append(Rect2i(places[&"build"].x, 0, places[&"build"].y, 1))
			for a in rects.size():
				for b in a:
					check(not rects[a].intersects(rects[b]), "seed %d zone %d: the pad and the berths do not overlap" % [world_seed, zone])
		var base := s.structures.find(&"base")
		eq(LandingGrounds.ship_cell(_p5, 0, &"build", Vector2i(12, 10), s), Structures.ship_cell_for(base, Vector2i(12, 10)), "seed %d: the build pad at home is where it always was" % world_seed)
		eq(LandingGrounds.ship_cell(_p5, 0, &"build", Vector2i(12, 10), s, 2), Structures.ship_cell_for(base, Vector2i(12, 10)) - Vector2i(0, 2), "seed %d: and a ship stands on its engines there too, two rows higher" % world_seed)
	var home: PlanetDef = load("res://data/planets/home_m4.tres")
	var sh := WorldGen.Sampler.new(home, 1)
	eq(LandingGrounds.ship_cell(home, 0, &"build", Vector2i(12, 10), sh, 2), Structures.ship_cell_for(sh.structures.find(&"base"), Vector2i(12, 10)), "today's planet: the pad's ship is where it always was, its engines in the ground")


## Step 17: the drones' reach is the zone their dock stands in; with no zones, 250 tiles.
func test_the_drones_reach() -> void:
	var home: PlanetDef = load("res://data/planets/home_m4.tres")
	check(LandingGrounds.drones_reach(home, 10, 260, 250) and LandingGrounds.drones_reach(home, 10, 1216 - 230, 250), "today's planet: within 250 tiles, either way round")
	check(not LandingGrounds.drones_reach(home, 10, 261, 250) and not LandingGrounds.drones_reach(home, 10, 600, 250), "and no further")
	var first := _p5.zone_first()
	var wide := _p5.zone_tiles()
	check(LandingGrounds.drones_reach(_p5, 13, first, 250) and LandingGrounds.drones_reach(_p5, 13, first + wide - 1, 250), "a planet of zones: the dock's whole zone, edge to edge (more than 250 tiles)")
	check(not LandingGrounds.drones_reach(_p5, 13, first - 1, 250) and not LandingGrounds.drones_reach(_p5, 13, first + wide, 250), "and not a tile into the next, however near")
	check(LandingGrounds.drones_reach(_p5, _p5.zone_middle(3), _p5.zone_middle(3) + 200, 250) and not LandingGrounds.drones_reach(_p5, _p5.zone_middle(3), 13, 250), "docked on the far side: that zone, and not home")
	check(LandingGrounds.drones_reach(_p5, first + 5 - _p5.ring_tiles(), first + 20, 250), "columns a lap apart are the same place")
	# where the fabricator stands on another ground: on the flat, on the floor, clear of the build pad and the berth
	for world_seed: int in [1, 77]:
		var s := WorldGen.Sampler.new(_p5, world_seed)
		for zone in range(1, _p5.zone_count):
			var cell := LandingGrounds.fabricator_cell(_p5, zone, s)
			var places := LandingGrounds.places(LandingGrounds.centre(_p5, zone, s.structures))
			var x := cell.x if cell.x < _p5.ring_tiles() / 2 or zone > 2 else cell.x
			eq(_p5.zone_of(cell.x), zone, "seed %d: zone %d's fabricator is in its zone" % [world_seed, zone])
			for i in FabricatorSite.SIZE.x:
				check(LandingGrounds.on_flat(_p5, cell.x + i), "seed %d zone %d: on the flat" % [world_seed, zone])
				eq(s.surface_y(cell.x + i), cell.y + FabricatorSite.SIZE.y, "seed %d zone %d: its feet on the floor" % [world_seed, zone])
			var left := posmod(cell.x - places[&"fabricator"].x + _p5.ring_tiles() / 2, _p5.ring_tiles()) - _p5.ring_tiles() / 2
			check(left >= 0 and left + FabricatorSite.SIZE.x <= places[&"fabricator"].y - FabricatorSite.MARGIN, "seed %d zone %d: in its strip, two tiles clear of the build pad (%d, x %d)" % [world_seed, zone, left, x])
	var fab := FabricatorState.new()
	fab.set_down(Vector2i(600, 4))
	fab.zone = 1
	var back := FabricatorState.new()
	back.load_data(JSON.parse_string(JSON.stringify(fab.to_data())))
	eq([back.zone, back.cell, back.is_set], [1, Vector2i(600, 4), true], "the fabricator's zone is saved with it")
	back.load_data({"cell": [3, 4], "parts": []})
	eq(back.zone, 0, "a save from before: at home")
