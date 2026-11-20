extends "res://tests/suite.gd"
## Milestone 4D, step 9: a ship as a plan of parts, what may be built, and its numbers.


func _section(id: StringName) -> Dictionary:
	for s in ShipSpecs.anvil_sections():
		if s["id"] == id:
			return s
	return {}


func test_the_anvil_is_a_plan() -> void:
	var plan := ShipPlan.anvil()
	eq(plan.parts.size(), 4, "four sections")
	eq(plan.rows(), PackedStringArray(ShipSpecs.anvil()["rows"]), "which together are the whole ship's rows")
	eq(plan.bounds(), Rect2i(0, 0, 6, 5), "six cells by five")
	eq(plan.cell_count(), 28, "28 hull cells")
	eq(plan.bells(), 3, "three bells")
	eq(plan.problems(), PackedStringArray(), "and nothing wrong with it")
	check(plan.ok(), "so it may be built")
	eq(ShipSpecs.footprint({"rows": plan.rows()})["size"], ShipSpecs.footprint(ShipSpecs.anvil())["size"], "the same footprint as the ship that stands today")


func test_the_anvil_flies_as_it_does() -> void:
	var def := ShipPlan.anvil().hull_def(&"anvil", "ANVIL")
	var real := load("res://data/ships/anvil.tres") as HullDef
	near(def.thrust, real.thrust, 0.001, "thrust")
	near(def.mass, real.mass, 0.001, "mass")
	near(def.fuel, real.fuel, 0.001, "fuel")
	near(def.turn_accel, real.turn_accel, 0.001, "turning")
	near(def.max_spin, real.max_spin, 0.001, "top spin")
	eq(def.engine_slots, real.engine_slots, "engine slots")
	eq(def.open_slots, real.open_slots, "open slots")


func test_numbers_scale_with_size() -> void:
	# twice the Anvil's cells, five bells
	var plan := ShipPlan.new()
	plan.add({"id": &"big", "cabin": true, "rows": ["########", "########", "########", "########", "########", "########", "EE#EE#E#"]}, Vector2i.ZERO)
	eq(plan.cell_count(), 56, "56 cells: twice the Anvil")
	var def := plan.hull_def()
	eq(def.engine_slots, 5, "a slot for each bell")
	near(def.thrust, 2500.0, 0.001, "500 a bell")
	near(def.mass, 20.0, 0.001, "twice the weight")
	near(def.fuel, 48.0, 0.001, "twice the fuel")
	eq(def.open_slots, 12, "a slot for every five cells, rounded up")
	near(def.turn_accel, 6.0 / sqrt(2.0), 0.001, "turning falls with the square root of size")
	var small := ShipPlan.new()
	small.add({"id": &"pod", "cabin": true, "rows": ["##", "EE"]}, Vector2i.ZERO)
	check(small.hull_def().turn_accel > 6.0 * 2.0, "a small ship is nimble")
	eq(small.hull_def().open_slots, 1, "with a slot")


func test_one_piece() -> void:
	var plan := ShipPlan.anvil()
	plan.find(&"nose").at = Vector2i(0, -3)          # lifted clear of the rest
	eq(plan.problems(), PackedStringArray([ShipPlan.OUTSIDE, ShipPlan.APART]), "off the grid and touching nothing")
	plan = ShipPlan.anvil()
	for p in plan.parts:
		p.at += Vector2i(4, 4)                       # room above
	plan.find(&"nose").at = Vector2i(4, 1)           # a clear row between it and the rest
	eq(plan.problems(), PackedStringArray([ShipPlan.APART]), "apart")
	plan.find(&"nose").at = Vector2i(4, 5)           # an odd Anvil: the nose a row lower, over the cargo and base
	check(plan.problems().has(ShipPlan.OVERLAP), "two parts in the same cells")
	var corner := ShipPlan.new()
	corner.add({"id": &"a", "cabin": true, "rows": ["#"]}, Vector2i(0, 0))
	corner.add({"id": &"b", "rows": ["E"]}, Vector2i(1, 1))
	eq(corner.problems(), PackedStringArray([ShipPlan.APART]), "corners do not join")
	corner.find(&"b").at = Vector2i(0, 1)
	check(corner.ok(), "an edge does")
	# two pairs, each joined, the pairs apart: still not one ship
	var two := ShipPlan.new()
	for i in 4:
		two.add({"id": StringName("p%d" % i), "cabin": i == 0, "rows": ["#" if i % 2 == 0 else "E"]}, Vector2i(i / 2 * 4, i % 2))
	eq(two.problems(), PackedStringArray([ShipPlan.APART]), "two ships are not one")


func test_cabin_and_engines() -> void:
	var plan := ShipPlan.anvil()
	plan.remove(&"base")
	check(plan.problems().has(ShipPlan.NO_CABIN), "no cabin without the base")
	check(not plan.remove(&"base"), "it was only there once")
	plan = ShipPlan.anvil()
	plan.remove(&"engines")
	eq(plan.problems(), PackedStringArray([ShipPlan.NO_ENGINES]), "no engines")
	# the engines on top of the ship: everything is under them
	plan = ShipPlan.anvil()
	for p in plan.parts:
		p.at += Vector2i(0, 1)
	plan.find(&"engines").at = Vector2i(0, 0)
	plan.find(&"nose").at = Vector2i(0, 1)
	check(plan.problems() == PackedStringArray([ShipPlan.BLOCKED]), "nothing can be under an engine: %s" % plan.problems())
	check(not plan.ok(), "so it may not be built")
	check(not ShipPlan.new().ok(), "nor may nothing at all")


func test_flip() -> void:
	var plan := ShipPlan.new()
	var p := plan.add({"id": &"x", "rows": ["1#.", "E#4"]}, Vector2i(2, 3), true)
	eq(p.rows(), PackedStringArray([".#2", "3#E"]), "mirrored, wedges and all")
	eq(p.cells().get(Vector2i(4, 4)), "E", "the bell is at the other end")
	eq(plan.rows(), PackedStringArray(["#2", "3#E"].map(func(r: String) -> String: return r if r.length() == 3 else "." + r)), "and the plan's rows start at its bounds")
	# the Anvil's cargo, flipped, on the right of a mirrored ship
	var cargo := ShipPlan.new().add(_section(&"cargo"), Vector2i.ZERO, true)
	eq(cargo.rows(), PackedStringArray(["S#", "S#"]), "the cargo's dense panels change sides")


func test_round_trip() -> void:
	var library: Dictionary[StringName, Dictionary] = {}
	for s in ShipSpecs.anvil_sections():
		library[s["id"]] = s
	var plan := ShipPlan.anvil()
	plan.find(&"cargo").flip = true
	plan.find(&"nose").at = Vector2i(3, 0)
	var back := ShipPlan.new()
	back.load_data(plan.to_data() + [{"id": "ghost", "at": [0, 0]}, "x", {"id": "nose", "at": [9, 9]}], library)
	eq(back.parts.size(), 4, "four parts: one it does not know, rubbish and a second nose are skipped")
	eq(back.find(&"nose").at, Vector2i(3, 0), "where they were")
	check(back.find(&"cargo").flip and not back.find(&"base").flip, "flipped as they were")
	eq(back.rows(), plan.rows(), "the same ship")
