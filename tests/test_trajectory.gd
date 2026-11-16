extends "res://tests/suite.gd"
## Trajectory: the three endings, and the predicted path against the path the game flies.

const DT := 1.0 / 60.0

var _d: FlightDef = load("res://data/flight/launch_toy.tres")


func _at(height: float, vel: Vector2) -> FlightState:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + height))       # above the pad; +x is along the ground
	s.vel = vel
	s.heading = s.pos.angle()
	return s


## A height `above` px over the top of the air.
func _clear(above: float = 200.0) -> float:
	return _d.atmo_height + above


func _orbital(height: float) -> float:
	return FlightModel.orbital_speed(_d, _d.radius() + height)


func test_comes_back_down() -> void:
	var p := Trajectory.predict(_d, _at(300.0, Vector2(60.0, -80.0)))
	eq(p.ending, Trajectory.Ending.LANDS, "a slow hop lands")
	check(p.lands_in_reach, "within the line's reach")
	near(p.lands_at.length(), _d.radius(), 0.01, "the marker is on the ground")
	check(p.lands_at.x > 0.0, "downrange of where it started")
	check(p.points.size() < Trajectory.STEPS, "the line stops at the ground")


func test_orbit() -> void:
	# one lap just above the air takes about three minutes: give the line the reach to draw all of it
	var p := Trajectory.predict(_d, _at(_clear(), Vector2(_orbital(_clear()), 0.0)), 800)
	eq(p.ending, Trajectory.Ending.ORBIT, "orbital speed above the air: orbit")
	near(p.points[p.points.size() - 1].distance_to(p.points[0]), 0.0, 80.0, "the loop closes")
	check(p.points.size() < 800, "and the line stops there")
	eq(Trajectory.predict(_d, _at(_clear(), Vector2(_orbital(_clear()), 0.0))).ending, Trajectory.Ending.ORBIT,
			"the same orbit at the line's usual reach: still called an orbit")
	# a long ellipse whose lap is longer than the line reaches is still an orbit
	var e := _at(_clear(), Vector2(_orbital(_clear()) * 1.3, 0.0))
	check(FlightModel.energy(_d, e) < 0.0, "(test set-up: bound)")
	var long := Trajectory.predict(_d, e)
	eq(long.ending, Trajectory.Ending.ORBIT, "a lap longer than 75 s: orbit")
	eq(long.points.size(), Trajectory.STEPS + 1, "drawn to the end of its reach")


func test_escape() -> void:
	var r := _d.radius() + _clear()
	var p := Trajectory.predict(_d, _at(_clear(), Vector2(FlightModel.escape_speed(_d, r) * 1.02, 0.0)))
	eq(p.ending, Trajectory.Ending.ESCAPE, "above escape speed, above the air: escape")
	check(p.points[p.points.size() - 1].length() > r * 1.5, "the line runs a long way out")
	var under := Trajectory.predict(_d, _at(_clear(), Vector2(FlightModel.escape_speed(_d, r) * 0.98, 0.0)))
	eq(under.ending, Trajectory.Ending.ORBIT, "just under escape speed: not escape")
	# escape speed pointed at the ground is a crash, not an escape
	var down := Trajectory.predict(_d, _at(_clear(), Vector2(0.0, FlightModel.escape_speed(_d, r) * 1.2)))
	eq(down.ending, Trajectory.Ending.LANDS, "fast but aimed at the ground: lands")


func test_straight_up_and_back() -> void:
	# goes above the air, never round the planet, and is still up there when the line ends
	var p := Trajectory.predict(_d, _at(_clear(100.0), Vector2(0.0, -200.0)))
	eq(p.ending, Trajectory.Ending.LANDS, "straight up without escape speed comes back down")
	check(not p.lands_in_reach, "but past the end of the line: no marker")


func test_landed_ship_has_no_line() -> void:
	var p := Trajectory.predict(_d, FlightModel.on_pad(_d))
	eq(p.points.size(), 1, "on the pad: nothing to draw")
	eq(p.ending, Trajectory.Ending.LANDS, "and it is down")


func test_does_not_change_the_ship() -> void:
	var s := _at(300.0, Vector2(60.0, -80.0))
	Trajectory.predict(_d, s)
	eq(s.pos, Vector2(0.0, -(_d.radius() + 300.0)), "position untouched")
	eq(s.vel, Vector2(60.0, -80.0), "velocity untouched")


## Flies `s` for `seconds` at the game's step, engine off, and returns how far it ends from
## where the line said it would be at that moment.
func _miss(s: FlightState, seconds: float) -> float:
	var p := Trajectory.predict(_d, s)
	var inp := Trajectory.coast_input()
	for k in roundi(seconds / DT):
		FlightModel.step(_d, s, inp, DT)
		if s.impact != FlightState.Impact.NONE:
			return s.pos.distance_to(p.lands_at)       # down before the time was up: compare landing spots
	return s.pos.distance_to(p.points[roundi(seconds / Trajectory.STEP_S)])


func test_ship_follows_the_line() -> void:
	# exit check: after 10 s, engine off, the ship is within 4 px of where the line said
	var cases: Array[FlightState] = [
		_at(_clear(), Vector2(_orbital(_clear()), 0.0)),      # in orbit
		_at(_clear(100.0), Vector2(200.0, -150.0)),               # climbing out, above the air
		_at(500.0, Vector2(150.0, -120.0)),               # climbing through the air
		_at(700.0, Vector2(40.0, 0.0)),                   # falling through the air
		_at(60.0, Vector2(120.0, -150.0)),                # just off the pad, thick air
		_at(_d.atmo_height - 10.0, Vector2(_orbital(_d.atmo_height), -6.0)),       # skimming in and out of the top of the air
	]
	for i in cases.size():
		var miss := _miss(cases[i], 10.0)
		check(miss < 4.0, "case %d: ship within 4 px of the line after 10 s (off by %.2f px)" % [i, miss])
