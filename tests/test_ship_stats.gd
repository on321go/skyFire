extends "res://tests/suite.gd"
## Milestone 4, step 14: a hull, what is fitted in it, and what that ship can do.
## (Rewritten 2026-11-20: a bare hull flies, and modules only ever add.)

var _hull := load("res://data/ships/anvil.tres") as HullDef
var _defs := ComponentDef.load_all()
var _flight := load("res://data/flight/launch_toy.tres") as FlightDef


func _stats(ship: Ship) -> ShipStats:
	return ShipStats.from(ship, _defs, _flight)


func _with(engines: Array, open: Array) -> Ship:
	var ship := Ship.new(_hull)
	for i in engines.size():
		ship.fit(i, Item.make(&"engine", int(engines[i])))
	for i in open.size():
		ship.fit(_hull.engine_slots + i, open[i])
	return ship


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


## Joey, 2026-11-20: the Anvil with no modules flies, roughly, at 1,500 thrust.
func test_a_bare_hull_flies_roughly() -> void:
	var s := _stats(Ship.new(_hull))
	check(s.can_fly(), "it flies with nothing fitted")
	near(s.def.thrust, 1500.0, 0.001, "on the hull's own 1,500")
	check(s.lift > 1.3 and s.lift < 1.6, "lift about one and a half (%.2f)" % s.lift)
	eq(s.lift_word(), "STRAINS", "the gauge says it strains")
	near(s.burn_s, _flight.fuel_max / _flight.burn_rate, 0.001, "the toy's fuel, lasting as long as the toy's")
	eq(s.range_word(), "SPACE", "enough to reach space")
	near(s.turn, _flight.turn_accel, 0.0001, "and it turns as the toy does")
	eq(s.handling_word(), "STEADY", "steady")


## "A couple lower level modules gets them to the 3.14 pretty quick": three grey engines
## are about the free toy's Anvil; blue is well past it, purple twice it and more.
func test_the_engine_ladder() -> void:
	var toy := _flight.thrust / ((_flight.dry_mass + _flight.fuel_max) * _flight.flight_gravity)
	var grey := _stats(_with([0, 0, 0], []))
	check(absf(grey.lift - toy) < 0.3, "three grey engines are about the toy (%.2f against %.2f)" % [grey.lift, toy])
	eq(grey.lift_word(), "FLIES WELL", "and fly well")
	var one := _stats(_with([0], []))
	near(one.def.thrust, 2000.0, 0.001, "the first grey engine alone is felt: 1,500 to 2,000")
	var last := 0.0
	for r in Rarity.COUNT:
		var s := _stats(_with([r, r, r], []))
		check(s.def.thrust > last, "%s engines beat the colour before (%d)" % [Rarity.NAMES[r], s.def.thrust])
		last = s.def.thrust
	check(_stats(_with([2, 2, 2], [])).def.thrust > _flight.thrust * 1.3, "blue is well past the toy")
	check(_stats(_with([3, 3, 3], [])).def.thrust >= _flight.thrust * 2.0, "purple is twice the toy")
	eq(_stats(_with([3, 3, 3], [])).lift_word(), "ROCKET", "and is a rocket")
	check(_stats(_with([4, 4, 4], [])).def.thrust >= _stats(_with([3, 3, 3], [])).def.thrust * 1.2, "orange is a clear step on")


func test_each_module_moves_only_its_own_gauge() -> void:
	var a := _stats(Ship.new(_hull))
	var b := _stats(_with([1], []))
	check(b.lift > a.lift, "an engine: more lift")
	near(b.burn_s, a.burn_s, 0.0001, "the same burn")
	near(b.turn, a.turn, 0.0001, "the same turning")
	b = _stats(_with([], [Item.make(&"tank", Rarity.COMMON)]))
	near(b.burn_s, a.burn_s * 1.25, 0.001, "a grey tank: the fuel lasts a quarter longer")
	near(b.lift, a.lift, 0.0001, "and the ship is no heavier for it")
	near(b.def.fuel_max, a.def.fuel_max, 0.0001, "it carries the same fuel")
	near(b.turn, a.turn, 0.0001, "the same turning")
	b = _stats(_with([], [Item.make(&"gyro", Rarity.COMMON)]))
	near(b.turn, _hull.turn_accel * 1.25, 0.0001, "a grey gyro: it turns a quarter faster")
	near(b.def.max_spin, _hull.max_spin * 1.24, 0.0001, "and spins faster")
	near(b.lift, a.lift, 0.0001, "the same lift")
	near(b.burn_s, a.burn_s, 0.0001, "the same burn")
	# nothing fitted ever makes a ship worse
	var full := _stats(_with([0, 0, 0], [Item.make(&"tank", 0), Item.make(&"tank", 0), Item.make(&"gyro", 0), Item.make(&"gyro", 0), Item.make(&"tank", 3), Item.make(&"gyro", 3)]))
	check(full.lift > a.lift and full.burn_s > a.burn_s and full.turn > a.turn, "a full ship beats a bare one on every gauge")
	eq(full.range_word(), "SPACE AND BACK", "three tanks: space and back")
	eq(full.handling_word(), "NIMBLE", "three gyros: nimble")


func test_only_those_numbers_change() -> void:
	var d := _stats(_with([0, 0, 0], [Item.make(&"tank", 1)])).def
	check(d != _flight, "the toy's own numbers are not written on")
	for name: String in ["ring_px", "flight_gravity", "atmo_height", "drag", "space_thrust", "space_burn", "reentry_pull", "safe_speed", "aim_gain"]:
		eq(d.get(name), _flight.get(name), "%s is the toy's" % name)


func test_round_trip() -> void:
	var ship := _with([0, 0, 0], [Item.make(&"tank", 0)])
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


## Flown by the flight model itself, straight up at full throttle: every build leaves the
## pad, the bare hull reaches space on its own fuel, and better engines get there sooner.
func test_they_fly() -> void:
	var times: Array[float] = []
	for engines: Array in [[], [0, 0, 0], [3, 3, 3]]:
		var d := _stats(_with(engines, [])).def
		var state := FlightModel.on_pad(d)
		var inp := FlightInput.new()
		inp.throttle = 1.0
		var t := 0.0
		while t < 150.0 and FlightModel.altitude(d, state) < d.atmo_height:
			FlightModel.step(d, state, inp, 1.0 / 60.0)
			t += 1.0 / 60.0
		check(FlightModel.altitude(d, state) >= d.atmo_height, "%d engines: it reaches space (in %.0f s)" % [engines.size(), t])
		check(state.fuel > 0.0, "%d engines: with fuel left (%.0f%%)" % [engines.size(), state.fuel / d.fuel_max * 100.0])
		times.append(t)
	check(times[1] < times[0] and times[2] < times[1], "better engines get there sooner (%.0f, %.0f, %.0f s)" % [times[0], times[1], times[2]])
