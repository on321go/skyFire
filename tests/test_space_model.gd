extends "res://tests/suite.gd"
## Flight in space (tech spec M6 section 6 and step 1): the ship goes where the stick
## points, stops when it is let go, turns about quickly; and the docking assist sets
## every ship down beside a rock.

const DEF: FlightDef = preload("res://data/flight/launch_toy.tres")
const SPACE: SpaceFlightDef = preload("res://data/flight/space.tres")
const DT := 1.0 / 60.0


func _test_ship() -> SpaceFlightDef:
	return SPACE.for_ship(DEF, 60.0)


## Each ship there is, bare: its name and its numbers in space.
func _ships() -> Array:
	var lib := ShipSpecs.library()
	var out: Array = [["the Anvil", ShipPlan.anvil()]]
	for id: StringName in [&"pod.6", &"interceptor", &"hauler", &"prong", &"rocket", &"needle", &"heavy"]:
		var spec: Dictionary = lib[id] if lib.has(id) else ShipSpecs.whole_ship(id)
		var plan := ShipPlan.new()
		if lib.has(id):
			plan.add(spec, Vector2i(4, 2))
		else:
			var have: Array[StringName] = []
			for piece in ShipSpecs.pieces_of(id):
				have.append(piece["id"])
			plan = ShipCatalogue.plan(ShipCatalogue.entry(id), have, lib)
		out.append(["the " + String(spec["name"]), plan])
	for entry: Array in out:
		var flight := ShipStats.from(Ship.new((entry[1] as ShipPlan).hull_def()), {} as Dictionary[StringName, ComponentDef], DEF).def
		entry.append(SPACE.for_ship(flight, 70.0))
	return out


func _run(d: SpaceFlightDef, s: SpaceState, inp: SpaceInput, seconds: float) -> void:
	for i in roundi(seconds / DT):
		SpaceModel.step(d, s, inp, DT)


func test_the_test_ship_has_the_numbers_as_written() -> void:
	var d := _test_ship()
	near(d.top, SPACE.top_speed, 2.0, "the free test ship's top speed is the dial's")
	near(d.accel, SPACE.accel_base, 3.0, "and its acceleration")


func test_it_goes_where_the_stick_points() -> void:
	var d := _test_ship()
	var s := SpaceModel.at_rest(d, Vector2.ZERO)
	var inp := SpaceInput.new()
	inp.aim = Vector2.RIGHT
	inp.throttle = 1.0
	_run(d, s, inp, 2.0)
	near(s.vel.x, d.top, 1.0, "two seconds of full push: at top speed, along the stick")
	near(s.vel.y, 0.0, 1.0, "and none of it sideways")
	check(s.fuel < d.fuel_max and s.fuel > d.fuel_max * 0.98, "the engines burnt a little fuel (%.2f of %.1f)" % [s.fuel, d.fuel_max])
	inp.throttle = 0.5
	_run(d, s, inp, 1.5)
	near(s.vel.x, d.top * 0.5, 2.0, "half the stick is half the speed")


func test_it_stops_when_the_stick_is_let_go() -> void:
	var d := _test_ship()
	var s := SpaceModel.at_rest(d, Vector2.ZERO)
	s.vel = Vector2(d.top, 0.0)
	var inp := SpaceInput.new()
	var ticks := 0
	while s.vel != Vector2.ZERO and ticks < 600:
		SpaceModel.step(d, s, inp, DT)
		ticks += 1
	var limit := SpaceModel.stopping_px(d, d.top)
	check(s.pos.x <= limit + 1.0, "from top speed it stops inside %.0f px (it took %.0f)" % [limit, s.pos.x])
	check(ticks * DT <= d.top / d.brake + 0.05, "in %.2f s" % (ticks * DT))
	check(limit < 340.0, "which with these dials is under 340 px, about a fifth of the screen at the flying view (%.0f)" % limit)
	# with the assist off it coasts
	s = SpaceModel.at_rest(d, Vector2.ZERO)
	s.vel = Vector2(d.top, 0.0)
	inp.brake = false
	_run(d, s, inp, 1.0)
	near(s.vel.x, d.top, 0.001, "stop assist off: it coasts")


func test_a_turn_about_is_quick() -> void:
	var d := _test_ship()
	var s := SpaceModel.at_rest(d, Vector2.ZERO)
	s.heading = 0.0
	s.vel = Vector2(d.top, 0.0)
	var inp := SpaceInput.new()
	inp.aim = Vector2.LEFT
	inp.throttle = 1.0
	var ticks := 0
	while s.vel.x > -0.9 * d.top and ticks < 600:
		SpaceModel.step(d, s, inp, DT)
		ticks += 1
	check(ticks * DT <= 2.0, "flat out one way to nine tenths of flat out the other in two seconds or less (%.2f s)" % (ticks * DT))
	# a right-angle turn: the old speed is gone in well under a second
	s = SpaceModel.at_rest(d, Vector2.ZERO)
	s.heading = 0.0
	s.vel = Vector2(d.top, 0.0)
	inp.aim = Vector2.UP
	_run(d, s, inp, 0.8)
	check(absf(s.vel.x) < d.top * 0.08, "0.8 s into a right-angle turn under a twelfth of the old speed is left (%.0f px/s)" % s.vel.x)
	check(s.vel.y < -0.6 * d.top, "and it is well on its new way (%.0f px/s)" % s.vel.y)


func test_an_empty_tank_still_moves_and_stops() -> void:
	var d := _test_ship()
	var s := SpaceModel.at_rest(d, Vector2.ZERO)
	s.fuel = 0.0
	var inp := SpaceInput.new()
	inp.aim = Vector2.DOWN
	inp.throttle = 1.0
	_run(d, s, inp, 2.0)
	near(s.vel.y, d.booster_top, 1.0, "on the boosters alone it reaches their own slow speed")
	inp.aim = Vector2.ZERO
	inp.throttle = 0.0
	_run(d, s, inp, 1.0)
	eq(s.vel, Vector2.ZERO, "and they still stop it")


func test_a_rock_in_the_way() -> void:
	var d := _test_ship()
	var rock := Vector2(600.0, 0.0)
	d.obstacle = func(pos: Vector2, radius: float) -> Vector2:
		var away := pos - rock
		var reach := 150.0 + radius
		return away.normalized() * (reach - away.length()) if away.length() < reach else Vector2.ZERO
	var s := SpaceModel.at_rest(d, Vector2.ZERO)
	s.heading = 0.0
	var inp := SpaceInput.new()
	inp.aim = Vector2.RIGHT
	inp.throttle = 1.0
	var hit := 0.0
	var nearest := INF
	for i in 240:
		SpaceModel.step(d, s, inp, DT)
		hit = maxf(hit, s.bump)
		nearest = minf(nearest, s.pos.distance_to(rock))
	check(hit > 100.0, "flown into a rock it strikes it (%.0f px/s)" % hit)
	check(nearest >= 150.0 + d.radius - 0.01, "and is never inside it (nearest %.1f)" % nearest)


func test_better_engines_are_faster_and_no_ship_is_helpless() -> void:
	var ships := _ships()
	eq(ships.size(), 8, "eight ships")
	for entry: Array in ships:
		var d: SpaceFlightDef = entry[2]
		check(d.top >= SPACE.top_speed * SPACE.ratio_least - 0.01 and d.top <= SPACE.top_speed * SPACE.ratio_most + 0.01, "%s: a top speed within the dials' bounds (%.0f)" % [entry[0], d.top])
	var strong := DEF.duplicate() as FlightDef
	strong.thrust *= 2.0
	check(SPACE.for_ship(strong, 60.0).top > _test_ship().top * 1.3, "twice the thrust is a good deal faster")


func test_the_docking_assist_sets_every_ship_down() -> void:
	var rock := Vector2(900.0, 300.0)
	var rock_radius := 160.0
	for entry: Array in _ships():
		var d: SpaceFlightDef = entry[2]
		d.obstacle = func(pos: Vector2, radius: float) -> Vector2:
			var off := pos - rock
			var reach := rock_radius + radius
			return off.normalized() * (reach - off.length()) if off.length() < reach else Vector2.ZERO
		for start: Array in [[Vector2.ZERO, Vector2.ZERO], [Vector2(200.0, -500.0), Vector2(-180.0, 90.0)], [Vector2(1500.0, 900.0), Vector2(0.0, d.top)]]:
			var s := SpaceModel.at_rest(d, start[0])
			s.vel = start[1]
			var inp := SpaceInput.new()
			var phase := DockPilot.Phase.FLY
			var ticks := 0
			var struck := 0.0
			while phase != DockPilot.Phase.DOCKED and ticks < 60 * 20:
				phase = DockPilot.fly(d, s, rock, rock_radius, inp)
				SpaceModel.step(d, s, inp, DT)
				struck = maxf(struck, s.bump)
				ticks += 1
			var what := "%s from %s at %s" % [entry[0], start[0], start[1]]
			eq(phase, DockPilot.Phase.DOCKED, "%s: it docks" % what)
			check(ticks * DT < 15.0, "%s: in under fifteen seconds (%.1f)" % [what, ticks * DT])
			check(s.vel.length() <= DockPilot.REST_SPEED, "%s: at rest" % what)
			near(s.pos.distance_to(rock), rock_radius + d.radius + d.dock_gap, DockPilot.NEAR_PX + 0.5, "%s: a gap off the rock's skin" % what)
			check(absf(angle_difference(s.heading, (s.pos - rock).angle())) <= DockPilot.FACE_RAD + 0.001, "%s: its feet to the rock" % what)
			check(struck < 60.0, "%s: without striking the rock hard (%.0f px/s)" % [what, struck])
