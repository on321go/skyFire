extends "res://tests/suite.gd"
## Fuel is kept with the ship, and the tank is filled from the ice in its store (tech spec
## M5 section 7 and step 4).


func _ship(tank: float) -> Ship:
	var hull := HullDef.new()
	hull.fuel = tank
	return Ship.new(hull)


func test_a_new_ship_is_full_and_fuel_is_saved() -> void:
	var ship := _ship(24.0)
	eq(ship.fuel, 24.0, "a new ship has a full tank")
	ship.fuel = 7.5
	var back := _ship(24.0)
	back.load_data(ship.to_data())
	eq(back.fuel, 7.5, "what is in the tank is saved with the ship")
	back.load_data({"hull": "anvil", "slots": []})
	eq(back.fuel, 24.0, "a save from before fuel was kept comes back full")
	back.load_data({"fuel": 99.0})
	eq(back.fuel, 24.0, "never more than the tank holds")
	back.load_data({"fuel": -3})
	eq(back.fuel, 0.0, "nor less than none")


func test_another_hull_keeps_the_fuel_it_can_hold() -> void:
	var ship := _ship(24.0)
	ship.fuel = 20.0
	var small := HullDef.new()
	small.fuel = 12.0
	ship.set_hull(small)
	eq(ship.fuel, 12.0, "a smaller tank holds what it can")
	var big := HullDef.new()
	big.fuel = 44.0
	ship.set_hull(big)
	eq(ship.fuel, 12.0, "a bigger one is not filled by being built")


func test_ice_fills_the_tank() -> void:
	var ship := _ship(24.0)
	ship.fuel = 0.0
	eq(Fuelling.ice_to_fill(ship, 2.0), 12, "a tank of 24 is twelve ice")
	var store: Dictionary[StringName, int] = {&"ice": 20, &"ore": 5}
	var pump := Fuelling.new()
	var ticks := 0
	while pump.step(ship, store, 2.0, 4.0, 1.0 / 60.0) and ticks < 10000:
		ticks += 1
	eq(ship.fuel, 24.0, "it fills")
	eq(store[&"ice"], 8, "for twelve ice")
	eq(store[&"ore"], 5, "and nothing else")
	check(ticks >= 238 and ticks <= 242, "in four seconds (%d ticks)" % ticks)
	check(not pump.step(ship, store, 2.0, 4.0, 1.0 / 60.0) and store[&"ice"] == 8, "a full tank takes no more")
	eq(Fuelling.ice_to_fill(ship, 2.0), 0, "and asks for none")


func test_it_fills_as_far_as_the_ice_lasts() -> void:
	var ship := _ship(44.0)
	ship.fuel = 3.0
	var store: Dictionary[StringName, int] = {&"ice": 5}
	var pump := Fuelling.new()
	var ticks := 0
	while pump.step(ship, store, 2.0, 4.0, 1.0 / 60.0) and ticks < 10000:
		ticks += 1
	check(is_equal_approx(ship.fuel, 13.0), "five ice are ten of fuel (%.3f)" % ship.fuel)
	eq(store[&"ice"], 0, "and the store is out of ice")
	check(not pump.step(ship, {} as Dictionary[StringName, int], 2.0, 4.0, 1.0), "with no ice nothing is pumped")
	# the last ice tops it off: an odd half is not kept
	ship.fuel = 43.0
	store[&"ice"] = 3
	eq(Fuelling.ice_to_fill(ship, 2.0), 1, "one more ice fills it")
	pump = Fuelling.new()
	while pump.step(ship, store, 2.0, 4.0, 1.0 / 60.0):
		pass
	eq(ship.fuel, 44.0, "full")
	eq(store[&"ice"], 2, "for one ice")
