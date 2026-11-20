extends "res://tests/suite.gd"
## Milestone 4, step 14: a hull, what is fitted in it, and what that ship can do.

var _hull := load("res://data/ships/anvil.tres") as HullDef
var _defs := ComponentDef.load_all()
var _flight := load("res://data/flight/launch_toy.tres") as FlightDef


func _stats(ship: Ship) -> ShipStats:
	return ShipStats.from(ship, _defs, _flight)


func test_the_anvil() -> void:
	eq(_hull.id, &"anvil", "the hull's id")
	eq(_hull.engine_slots, 3, "three engine slots: its three bells")
	eq(_hull.slot_count(), 9, "nine slots in all")
	check(_hull.is_engine_slot(0) and _hull.is_engine_slot(2) and not _hull.is_engine_slot(3), "the engine slots come first")


func test_what_fits_where() -> void:
	var ship := Ship.new(_hull)
	var engine := Item.make(&"engine", Rarity.COMMON)
	var tank := Item.make(&"tank", Rarity.UNCOMMON)
	check(ship.can_fit(0, engine) and not ship.can_fit(3, engine), "an engine only in an engine slot")
	check(ship.can_fit(3, tank) and not ship.can_fit(0, tank), "a tank only in an open slot")
	check(not ship.can_fit(3, Item.make(&"laser", 1)), "a suit part nowhere")
	check(not ship.can_fit(3, Item.make(&"warp", 1)), "nor a module that is not built yet")
	check(not ship.can_fit(9, tank) and not ship.can_fit(-1, tank), "nor past the slots")
	check(ship.fit(3, tank) == null, "into an empty slot: nothing comes back")
	check(ship.fit(3, Item.make(&"gyro", 0)).same_as(tank), "into a full one: the old module comes back")
	check(ship.fit(0, tank).same_as(tank), "refused: the module itself comes back")
	check(ship.item(0) == null, "and the slot is untouched")
	check(ship.remove(3).same_as(Item.make(&"gyro", 0)) and ship.item(3) == null, "remove empties the slot")
	check(ship.remove(3) == null, "an empty slot gives nothing")


func test_an_empty_hull_cannot_fly() -> void:
	var s := _stats(Ship.new(_hull))
	check(not s.can_fly(), "no engine, no fuel")
	eq(s.lift_word(), "NO ENGINE", "the lift gauge says why")
	eq(s.range_word(), "NO FUEL", "and the range gauge")
	eq(s.handling_word(), "SLUGGISH", "and with no gyro it turns badly")
	near(s.def.dry_mass, _hull.mass, 0.0001, "it weighs what the hull weighs")


## The repaired sections' modules (Joey, 2026-11-19): it flies at once, and strains.
func test_the_starting_kit() -> void:
	var ship := Ship.new(_hull)
	ship.fit_starting_kit()
	eq(ship.modules().size(), 4, "three engines and a tank")
	var s := _stats(ship)
	check(s.can_fly(), "it flies")
	check(s.lift >= 1.15 and s.lift <= 1.3, "lift between 1.15 and 1.3 (%.2f)" % s.lift)
	eq(s.lift_word(), "STRAINS", "the gauge says so")
	near(s.def.thrust, 1260.0, 0.001, "three grey engines")
	near(s.def.fuel_max, 8.0, 0.001, "one grey tank")
	eq(s.range_word(), "HOP", "eight fuel is a hop")


func test_each_module_moves_its_own_gauge() -> void:
	var base := Ship.new(_hull)
	base.fit_starting_kit()
	var a := _stats(base)
	# a better engine: more thrust, the same fuel and turning
	var ship := Ship.new(_hull)
	ship.fit_starting_kit()
	ship.fit(0, Item.make(&"engine", Rarity.EPIC))
	var b := _stats(ship)
	near(b.def.thrust, a.def.thrust + 420.0, 0.001, "a purple engine is two grey ones")
	check(b.lift > a.lift, "more lift")
	near(b.def.fuel_max, a.def.fuel_max, 0.0001, "the fuel is untouched")
	near(b.turn, a.turn, 0.0001, "and the turning")
	near(b.def.dry_mass, a.def.dry_mass, 0.0001, "and a better engine weighs no more")
	# another tank: more range, more weight, so less lift
	ship = Ship.new(_hull)
	ship.fit_starting_kit()
	ship.fit(4, Item.make(&"tank", Rarity.COMMON))
	b = _stats(ship)
	near(b.burn_s, a.burn_s * 2.0, 0.001, "twice the burn")
	check(b.lift < a.lift, "and heavier: less lift (%.2f)" % b.lift)
	near(b.def.thrust, a.def.thrust, 0.0001, "the thrust is untouched")
	# a gyro: turning, and its own small weight
	ship = Ship.new(_hull)
	ship.fit_starting_kit()
	ship.fit(4, Item.make(&"gyro", Rarity.COMMON))
	b = _stats(ship)
	near(b.turn, _hull.turn_accel * 1.25, 0.0001, "a grey gyro turns it a quarter faster")
	near(b.def.max_spin, _hull.max_spin * 1.24, 0.0001, "and spins it faster")
	near(b.def.dry_mass, a.def.dry_mass + 0.5, 0.0001, "for half a unit of weight")
	near(b.def.fuel_max, a.def.fuel_max, 0.0001, "the fuel is untouched")


func test_only_those_numbers_change() -> void:
	var ship := Ship.new(_hull)
	ship.fit_starting_kit()
	var d := _stats(ship).def
	check(d != _flight, "the toy's own numbers are not written on")
	for name: String in ["ring_px", "flight_gravity", "atmo_height", "drag", "burn_rate", "space_thrust", "space_burn", "reentry_pull", "safe_speed", "aim_gain"]:
		eq(d.get(name), _flight.get(name), "%s is the toy's" % name)


func test_verdict_bands() -> void:
	# too many tanks for grey engines
	var ship := Ship.new(_hull)
	ship.fit_starting_kit()
	for i in range(4, 6):
		ship.fit(i, Item.make(&"tank", Rarity.COMMON))
	var s := _stats(ship)
	check(not s.can_fly(), "three full grey tanks are too much for three grey engines (lift %.2f)" % s.lift)
	eq(s.lift_word(), "TOO HEAVY TO LIFT OFF", "and the gauge says so")
	eq(s.range_word(), "SPACE AND BACK", "though the range would be there")
	# purple engines carry them
	for i in 3:
		ship.fit(i, Item.make(&"engine", Rarity.EPIC))
	s = _stats(ship)
	check(s.can_fly(), "purple engines lift it (%.2f)" % s.lift)
	# the best a home-planet ship can be with one tank
	ship = Ship.new(_hull)
	for i in 3:
		ship.fit(i, Item.make(&"engine", Rarity.EPIC))
	ship.fit(3, Item.make(&"tank", Rarity.COMMON))
	ship.fit(4, Item.make(&"gyro", Rarity.EPIC))
	ship.fit(5, Item.make(&"gyro", Rarity.EPIC))
	s = _stats(ship)
	eq(s.lift_word(), "FLIES WELL", "three purple engines and one tank (lift %.2f)" % s.lift)
	eq(s.handling_word(), "NIMBLE", "two purple gyros (%.1f)" % s.turn)


func test_round_trip() -> void:
	var ship := Ship.new(_hull)
	ship.fit_starting_kit()
	ship.fit(5, Item.make(&"gyro", Rarity.RARE))
	var json := JSON.new()
	eq(json.parse(JSON.stringify(ship.to_data())), OK, "it is JSON")
	var back := Ship.new(_hull)
	back.load_data(json.data)
	eq(back.to_data(), ship.to_data(), "the same ship again")
	check(back.item(5).same_as(Item.make(&"gyro", Rarity.RARE)) and back.item(4) == null, "module and gap in their slots")
	back.load_data({"hull": "anvil", "slots": [["tank", 0], ["engine", 9], "x", ["laser", 1]]})
	check(back.item(0) == null, "a tank saved in an engine slot is left out")
	check(back.item(1).same_as(Item.make(&"engine", Rarity.LEGENDARY)), "an engine in its slot is kept")
	check(back.item(2) == null and back.item(3) == null, "rubbish and suit parts are left out")
