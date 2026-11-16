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
	var s := _at(_clear(), Vector2(_orbital(_clear()), 0.0))
	var p := Trajectory.predict(_d, s)
	eq(p.ending, Trajectory.Ending.ORBIT, "orbital speed above the air: orbit")
	check(p.closed, "drawn as a closed loop")
	near(p.points[p.points.size() - 1].distance_to(p.points[0]), 0.0, 0.5, "the loop closes exactly")
	near(p.points[0].distance_to(s.pos), 0.0, 0.5, "and starts at the ship")
	for q in p.points:
		check(absf(q.length() - s.pos.length()) < 8.0, "a circular orbit is drawn as a circle, to within 8 px in 12,000 (%.1f)" % q.length())
	check(p.points[1].x > p.points[0].x, "the loop runs the way the ship is going")
	var back := Trajectory.predict(_d, _at(_clear(), Vector2(-_orbital(_clear()), 0.0)))
	check(back.points[1].x < back.points[0].x, "and the other way for a ship going the other way")
	# a long ellipse: a lap far longer than the line could ever step, still drawn whole
	var e := _at(_clear(), Vector2(_orbital(_clear()) * 1.3, 0.0))
	check(FlightModel.energy(_d, e) < 0.0, "(test set-up: bound)")
	var long := Trajectory.predict(_d, e)
	eq(long.ending, Trajectory.Ending.ORBIT, "a long ellipse: orbit")
	check(long.closed, "closed")
	var far := 0.0
	var near_r := INF
	for q in long.points:
		far = maxf(far, q.length())
		near_r = minf(near_r, q.length())
	near(near_r, e.pos.length(), 1.0, "its lowest point is where the ship is now (it is moving level, too fast)")
	check(far > e.pos.length() * 2.0, "and it swings far out (%.0f px from the centre)" % far)


func test_orbit_that_dips_into_the_air_is_stepped() -> void:
	# lowest point inside the air: drag will change it every lap, so it is not an exact ellipse
	var s := _at(_clear(), Vector2(_orbital(_clear()) * 0.93, 0.0))
	check(Trajectory.periapsis(_d, s) < _d.radius() + _d.atmo_height and Trajectory.periapsis(_d, s) > _d.radius(), "(test set-up: dips into the air, misses the ground)")
	var p := Trajectory.predict(_d, s)
	check(not p.closed, "not drawn as a closed ellipse")


func test_ellipse_is_the_path_the_ship_flies() -> void:
	# fly a real lap of a lopsided orbit at the game's step: the ship never leaves the drawn loop
	var s := _at(_clear(), Vector2(_orbital(_clear()) * 1.12, 20.0))
	var p := Trajectory.predict(_d, s)
	check(p.closed, "(test set-up: a closed orbit)")
	var inp := Trajectory.coast_input()
	var worst := 0.0
	for k in 60 * 120:
		FlightModel.step(_d, s, inp, DT)
		if k % 30 == 0:
			worst = maxf(worst, _off_line(p.points, s.pos))
	check(worst < 4.0, "two minutes round a closed orbit, never more than 4 px off the loop (worst %.2f)" % worst)


## Distance from a point to the nearest part of a line drawn through `points`.
func _off_line(points: PackedVector2Array, at: Vector2) -> float:
	var best := INF
	for i in points.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1]).distance_to(at))
	return best


func test_escape() -> void:
	var r := _d.radius() + _clear()
	var p := Trajectory.predict(_d, _at(_clear(), Vector2(FlightModel.escape_speed(_d, r) * 1.02, 0.0)))
	eq(p.ending, Trajectory.Ending.ESCAPE, "above escape speed, above the air: escape")
	check(p.points[p.points.size() - 1].length() > r * 1.5, "the line runs a long way out")
	var under := Trajectory.predict(_d, _at(_clear(), Vector2(FlightModel.escape_speed(_d, r) * 0.98, 0.0)))
	eq(under.ending, Trajectory.Ending.ORBIT, "just under escape speed: not escape")
	check(under.closed, "but a very long closed orbit")
	# escape speed pointed at the ground is a crash, not an escape
	var down := Trajectory.predict(_d, _at(_clear(), Vector2(0.0, FlightModel.escape_speed(_d, r) * 1.2)))
	eq(down.ending, Trajectory.Ending.LANDS, "fast but aimed at the ground: lands")


func test_straight_up_and_back() -> void:
	# goes above the air, never round the planet, and is still up there when the line ends
	var p := Trajectory.predict(_d, _at(_clear(100.0), Vector2(0.0, -200.0)), 60)       # a line only 15 s long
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
	if p.closed:
		return _off_line(p.points, s.pos)              # an ellipse is not spaced by time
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
