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
			near(s.pos.distance_to(rock), rock_radius + d.radius + d.dock_gap, DockPilot.NEAR_PX + 0.5, "%s: a cord's length off the rock's skin" % what)
			check(d.dock_gap >= 40.0, "%s: far enough off for a cord to be seen (%.0f px)" % [what, d.dock_gap])
			check(struck < 60.0, "%s: without striking the rock hard (%.0f px/s)" % [what, struck])


## A crash (Joey, 2026-11-29: "more bounce ... more of a crash and dramatic recovery
## needed"): flat out into something fixed the ship is thrown back nearly as fast as it
## came, spinning, and nobody flies it until the boosters have righted it.
func test_a_crash_throws_the_ship_back_tumbling() -> void:
	var d := _test_ship()
	d.obstacle = func(pos: Vector2, radius: float) -> Vector2:      # a wall across x = 2000
		return Vector2(2000.0 - radius - pos.x, 0.0) if pos.x + radius > 2000.0 else Vector2.ZERO
	var s := SpaceModel.at_rest(d, Vector2.ZERO)
	s.heading = 0.0
	var inp := SpaceInput.new()
	inp.brake = true
	inp.aim = Vector2.RIGHT
	inp.throttle = 1.0
	var struck := 0.0
	var ticks := 0
	while s.tumble <= 0.0 and ticks < 600:
		SpaceModel.step(d, s, inp, DT)
		struck = maxf(struck, s.bump)
		ticks += 1
	check(struck > d.top * 0.95, "it struck the wall flat out (%.0f px/s)" % struck)
	check(s.vel.x < -struck * 0.8, "and is thrown back at over four fifths of that (%.0f px/s)" % s.vel.x)
	near(s.tumble, d.tumble_most, 0.03, "tumbling for the longest a crash gives")
	check(absf(s.spin) > d.crash_spin * 0.9, "spinning (%.1f rad/s)" % s.spin)
	eq(s.bump_n, Vector2.LEFT, "thrown straight back off the wall")
	# the stick is still held into the wall: it does nothing until the tumble is over
	var from := s.pos.x
	var turned := 0.0
	var last := s.heading
	var fuel := s.fuel
	while s.tumble > 0.0:
		SpaceModel.step(d, s, inp, DT)
		turned += absf(angle_difference(last, s.heading))
		last = s.heading
		check(s.vel.x <= 0.0, "while it tumbles the engines do not push it back at the wall")
	check(from - s.pos.x > 300.0, "it is thrown well clear of the wall (%.0f px)" % (from - s.pos.x))
	check(turned > PI, "having turned over half a turn (%.1f rad)" % turned)
	eq(s.fuel, fuel, "and burned nothing")
	eq(s.spin, 0.0, "righted: the spin is gone")
	# and then it is the player's again
	inp.aim = Vector2.UP
	for i in 90:
		SpaceModel.step(d, s, inp, DT)
	check(s.vel.y < -d.top * 0.8 and absf(s.vel.x) < 30.0, "the stick has it again: north at speed (%s)" % s.vel)


## A light bump is only a bump: a soft bounce, no tumble. And a slower crash is a shorter one.
func test_a_light_bump_is_no_crash() -> void:
	var d := _test_ship()
	d.obstacle = func(pos: Vector2, radius: float) -> Vector2:
		return Vector2(2000.0 - radius - pos.x, 0.0) if pos.x + radius > 2000.0 else Vector2.ZERO
	var inp := SpaceInput.new()
	var s := SpaceModel.at_rest(d, Vector2(2000.0 - d.radius - 1.0, 0.0))
	s.vel = Vector2(d.crash_speed - 20.0, 0.0)
	SpaceModel.step(d, s, inp, DT)
	check(s.bump > 0.0 and s.tumble == 0.0 and s.spin == 0.0, "under the crash speed: a bump, no tumble")
	near(s.vel.x, -s.bump * d.bounce, 1.0, "and the soft bounce")
	s = SpaceModel.at_rest(d, Vector2(2000.0 - d.radius - 1.0, 0.0))
	s.heading = 0.0
	s.vel = Vector2(d.crash_speed + 10.0, 0.0)
	SpaceModel.step(d, s, inp, DT)
	check(s.tumble > 0.0 and s.tumble < d.tumble_least + 0.1, "just over it: the shortest tumble (%.2f s)" % s.tumble)
	# a glancing blow spins it the way the rock's face drags it
	s = SpaceModel.at_rest(d, Vector2(2000.0 - d.radius - 1.0, 0.0))
	s.vel = Vector2(300.0, 180.0)
	s.heading = s.vel.angle()
	SpaceModel.step(d, s, inp, DT)
	var one_way := s.spin
	s = SpaceModel.at_rest(d, Vector2(2000.0 - d.radius - 1.0, 0.0))
	s.vel = Vector2(300.0, -180.0)
	s.heading = s.vel.angle()
	SpaceModel.step(d, s, inp, DT)
	check(one_way != 0.0 and one_way * s.spin < 0.0, "a blow a little off the nose spins it one way, and from the other side the other")


## Only a blow on the nose is a crash (Joey, 2026-11-29 21:38: "only let the spin and loss
## of control happen for head on collisions ... For side swipes and other hits to the sides
## of the ship ... a bounce effect, but no spin or loss of control").
func test_only_a_blow_on_the_nose_is_a_crash() -> void:
	var d := _test_ship()
	d.obstacle = func(pos: Vector2, radius: float) -> Vector2:
		return Vector2(2000.0 - radius - pos.x, 0.0) if pos.x + radius > 2000.0 else Vector2.ZERO
	var inp := SpaceInput.new()
	inp.brake = false
	for degrees: float in [0.0, 20.0, 35.0, -35.0, 50.0, 90.0, -90.0, 135.0, 180.0]:
		var s := SpaceModel.at_rest(d, Vector2(2000.0 - d.radius - 1.0, 0.0))
		s.heading = deg_to_rad(degrees)                 # 0: nose to the wall; 90: side on; 180: tail first
		s.vel = Vector2(450.0, 0.0)
		SpaceModel.step(d, s, inp, DT)
		check(s.bump > 400.0, "nose %d degrees off the wall: it struck hard" % degrees)
		if absf(degrees) <= d.crash_angle:
			check(s.crashed and s.tumble > 0.0 and s.spin != 0.0, "nose %d degrees off: a crash" % degrees)
			near(s.vel.x, -s.bump * d.crash_bounce, 1.0, "thrown back")
		else:
			check(not s.crashed and s.tumble == 0.0 and s.spin == 0.0, "nose %d degrees off: no crash, no spin, still flown" % degrees)
			near(s.vel.x, -s.bump * d.side_bounce, 1.0, "but bounced off, harder than a light bump")
			eq(s.heading, deg_to_rad(degrees), "and pointing as it was")
	# a tumbling ship is not thrown again by what it drifts into
	var t := SpaceModel.at_rest(d, Vector2(2000.0 - d.radius - 1.0, 0.0))
	t.heading = 0.0
	t.tumble = 0.6
	t.tumbled = 1.0
	t.spin = 5.0
	t.vel = Vector2(450.0, 0.0)
	SpaceModel.step(d, t, inp, DT)
	check(not t.crashed and t.tumble < 0.6, "already tumbling, a second blow is no second crash: the tumble runs out as it was going to")
	check(t.vel.x < 0.0 and t.vel.x > -450.0 * d.bounce - 20.0, "it comes off softly (%.0f px/s)" % t.vel.x)
