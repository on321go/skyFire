extends "res://tests/suite.gd"
## FlightModel: determinism, energy and orbit stability, thrust and fuel, drag, landings,
## the ignition hold.

const DT := 1.0 / 60.0

var _d: FlightDef = load("res://data/flight/launch_toy.tres")


func _coast() -> FlightInput:
	var i := FlightInput.new()
	i.stabilise = false
	i.land_assist = false
	return i


func _in_orbit(height: float) -> FlightState:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + height))
	s.vel = Vector2(FlightModel.orbital_speed(_d, s.pos.length()), 0.0)
	s.heading = 0.0
	return s


func test_numbers() -> void:
	# the spec's planet, from the defaults in flight_def.gd
	var spec := FlightDef.new()
	near(spec.radius(), 3096.5, 0.1, "the spec's radius")
	near(FlightModel.orbital_speed(spec, spec.radius()), 304.8, 0.1, "the spec's orbital speed at the ground")
	near(FlightModel.escape_speed(spec, spec.radius()), 431.0, 0.1, "the spec's escape speed at the ground")
	# the toy's planet: three times round (Joey, 2026-11-16)
	near(_d.radius(), 9289.5, 0.1, "radius")
	near(FlightModel.orbital_speed(_d, _d.radius()), 527.9, 0.1, "orbital speed at the ground")
	near(FlightModel.escape_speed(_d, _d.radius()), 746.6, 0.1, "escape speed at the ground")
	var spec_lift := spec.thrust / ((spec.dry_mass + spec.fuel_max) * spec.flight_gravity)
	near(spec_lift, 1.3, 0.001, "the spec's lift on a full tank")
	# the toy's ship has far more engine for its weight: that is what made flying low fun (Joey, 2026-11-17)
	check(_d.thrust / ((_d.dry_mass + _d.fuel_max) * _d.flight_gravity) > 2.5, "the toy's lift on a full tank")
	# the sky was made taller after the spec (Joey, 2026-11-16); check the ship can still use it
	var top_speed := FlightModel.orbital_speed(_d, _d.radius() + _d.atmo_height)
	check(_d.thrust / _d.burn_rate * log((_d.dry_mass + _d.fuel_max) / _d.dry_mass) > 6.0 * top_speed, "a full tank holds several times orbital speed")


func test_air_thins_with_height() -> void:
	near(FlightModel.air_density(_d, 0.0), 1.0, 0.0001, "full density at the ground")
	eq(FlightModel.air_density(_d, _d.atmo_height), 0.0, "none at the top of the air")
	eq(FlightModel.air_density(_d, _d.atmo_height * 2.0), 0.0, "none in space")
	near(FlightModel.air_density(_d, _d.atmo_height * 0.5), pow(0.5, _d.air_falloff), 0.0001, "half way up follows air_falloff")
	check(FlightModel.air_density(_d, 400.0) > FlightModel.air_density(_d, 800.0), "thinner higher up")


func _falling_at(height: float, from_space: bool) -> FlightState:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + height))
	s.vel = Vector2(0.0, 150.0)                         # toward the planet
	s.heading = s.pos.angle()
	s.from_space = from_space
	return s


func test_reentry_pull() -> void:
	var just_in := _d.atmo_height - 10.0
	near(FlightModel.reentry_pull(_d, _falling_at(just_in, true)), _d.reentry_pull * (1.0 - 10.0 / _d.reentry_band), 0.01,
			"back from space and coming down: pulled in, hardest at the top of the air")
	eq(FlightModel.reentry_pull(_d, _falling_at(just_in, false)), 0.0, "a hop that never reached space gets no pull")
	eq(FlightModel.reentry_pull(_d, _falling_at(_d.atmo_height - _d.reentry_band - 1.0, true)), 0.0, "none below the band")
	eq(FlightModel.reentry_pull(_d, _falling_at(_d.atmo_height + 50.0, true)), 0.0, "none still in space")
	var rising := _falling_at(just_in, true)
	rising.vel = Vector2(0.0, -150.0)
	eq(FlightModel.reentry_pull(_d, rising), 0.0, "none on the way up")
	# flown: the same fall with and without the pull
	var with := _falling_at(_d.atmo_height + 5.0, false)
	var without := with.copy()
	var off: FlightDef = _d.duplicate()
	off.reentry_pull = 0.0
	for k in 240:
		FlightModel.step(_d, with, _coast(), DT)
		FlightModel.step(off, without, _coast(), DT)
	check(with.from_space, "being above the air marks the ship as coming from space")
	check(with.vel.length() > without.vel.length() + 60.0, "four seconds in, the pull has it much faster (%.0f against %.0f px/s)" % [with.vel.length(), without.vel.length()])
	check(FlightModel.reentry_heat(_d, with) > 0.5, "and it is glowing")
	eq(FlightModel.reentry_heat(_d, _falling_at(just_in - 200.0, false)), 0.0, "no glow for a ship that was never in space")
	# the mark is cleared by landing
	var s := _arriving(20.0, 0.0)
	s.from_space = true
	FlightModel.step(_d, s, _coast(), DT)
	check(s.landed and not s.from_space, "landing ends the re-entry")


func test_engines_in_space() -> void:
	near(FlightModel.thrust_at(_d, 0.0), _d.thrust, 0.0001, "on the ground: the engine's own thrust")
	near(FlightModel.burn_at(_d, 0.0), _d.burn_rate, 0.0001, "and its own burn")
	near(FlightModel.thrust_at(_d, _d.atmo_height - _d.space_blend), _d.thrust, 0.0001, "unchanged until the top of the air is near")
	near(FlightModel.thrust_at(_d, _d.atmo_height + 1.0), _d.thrust * _d.space_thrust, 0.0001, "in space: times space_thrust")
	near(FlightModel.burn_at(_d, _d.atmo_height + 1.0), _d.burn_rate * _d.space_burn, 0.0001, "and burn times space_burn")
	check(_d.space_thrust >= 1.0 and _d.space_burn <= 0.5, "the toy's ship: stronger in space, and at most half the burn (Joey, 2026-11-16)")


func test_nose_first_slips_through_the_air() -> void:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + 500.0))
	s.vel = Vector2(0.0, 200.0)                         # straight down
	s.heading = s.pos.angle() + PI                      # nose down too
	near(FlightModel.nose_drag(_d, s), _d.streamline, 0.0001, "nose into the wind: only the streamlined share of the drag")
	s.heading = s.pos.angle()                           # tail-first, the way a ship lands
	near(FlightModel.nose_drag(_d, s), 1.0, 0.0001, "tail-first: all of it")
	s.heading = s.pos.angle() + PI / 2.0
	near(FlightModel.nose_drag(_d, s), 1.0, 0.0001, "sideways-on: all of it")
	# flown: a full-throttle dive keeps far more of its speed nose-first than tail-first
	var speeds: Array[float] = []
	for turn: float in [PI, 0.0]:
		var f := FlightState.new()
		f.pos = Vector2(0.0, -(_d.radius() + 1600.0))
		f.vel = Vector2(0.0, 320.0)
		f.heading = f.pos.angle() + turn
		f.fuel = _d.fuel_max
		var inp := _coast()
		inp.throttle = 1.0 if turn == PI else 0.0       # nose down under power; tail down coasting
		while FlightModel.altitude(_d, f) > 300.0:
			FlightModel.step(_d, f, inp, DT)
		speeds.append(f.vel.length())
	check(speeds[0] > 200.0, "diving under power from 320 px/s, still above 200 at 300 px up (%.0f)" % speeds[0])
	check(speeds[1] < 100.0, "the same fall tail-first with the engine off is braked hard (%.0f)" % speeds[1])


func test_pointing_the_nose() -> void:
	# high enough, and climbing, that the landing assist has no say
	for c: Array in [[Vector2(0.0, -1.0), 0.0, "up"], [Vector2(1.0, 0.0), PI / 2.0, "right"], [Vector2(0.0, 1.0), PI, "down"],
			[Vector2(-1.0, 0.0), -PI / 2.0, "left"], [Vector2(0.26, -0.97), 0.262, "up and a little right"]]:
		var s := FlightState.new()
		s.pos = Vector2(0.0, -(_d.radius() + 900.0))
		s.vel = Vector2(0.0, -50.0)
		s.heading = s.pos.angle() + 0.4
		var inp := FlightInput.new()
		inp.aim = c[0]
		for k in 120:
			FlightModel.step(_d, s, inp, DT)
		near(angle_difference(s.pos.angle() + float(c[1]), s.heading), 0.0, 0.03, "pointing %s: the nose is there within two seconds" % c[2])
		inp.aim = Vector2.ZERO
		var held := s.heading
		for k in 60:
			FlightModel.step(_d, s, inp, DT)
		near(angle_difference(held, s.heading), 0.0, 0.03, "and stays there when the thumb lifts")
	# round the far side of the planet, "up" is still away from the ground
	var far := FlightState.new()
	far.pos = Vector2(0.0, _d.radius() + 900.0)
	far.vel = Vector2(0.0, 50.0)
	far.heading = 1.0
	var up_inp := FlightInput.new()
	up_inp.aim = Vector2(0.0, -1.0)
	for k in 180:
		FlightModel.step(_d, far, up_inp, DT)
	check(FlightModel.tilt(far) < 0.03, "pointing up means away from the planet, wherever round it the ship is")
	# pointing beats the landing assist
	var low := FlightState.new()
	low.pos = Vector2(0.0, -(_d.radius() + 150.0))
	low.vel = Vector2(0.0, 10.0)
	low.heading = low.pos.angle()
	var side := FlightInput.new()
	side.aim = Vector2(1.0, 0.0)
	for k in 90:
		FlightModel.step(_d, low, side, DT)
	check(FlightModel.tilt(low) > 1.4, "low and sinking, the player's pointing still wins over the assist")


func test_deterministic() -> void:
	var a := FlightModel.on_pad(_d)
	var b := FlightModel.on_pad(_d)
	var inp := FlightInput.new()
	for k in 600:
		inp.throttle = 1.0 if k < 400 else 0.0
		inp.turn = 0.3 if k > 150 and k < 220 else 0.0
		FlightModel.step(_d, a, inp, DT)
		FlightModel.step(_d, b, inp, DT)
	eq(a.pos, b.pos, "same inputs, same position")
	eq(a.vel, b.vel, "same velocity")
	eq(a.fuel, b.fuel, "same fuel")


func test_orbit_holds() -> void:
	var s := _in_orbit(_d.atmo_height + 200.0)                          # above the atmosphere
	var r0 := s.pos.length()
	var e0 := FlightModel.energy(_d, s)
	var period := TAU * sqrt(r0 * r0 * r0 / _d.mu())
	var worst := 0.0
	var swept := 0.0
	var last := s.pos.angle()
	for k in int(period / DT):
		FlightModel.step(_d, s, _coast(), DT)
		worst = maxf(worst, absf(s.pos.length() - r0) / r0)
		swept += angle_difference(last, s.pos.angle())
		last = s.pos.angle()
	check(worst < 0.01, "circular orbit stays within 1%% of its height (worst %.4f)" % worst)
	check(absf(FlightModel.energy(_d, s) - e0) / absf(e0) < 0.005, "energy within 0.5% after one orbit")
	near(absf(swept), TAU, 0.05, "one period is one lap")
	check(not s.landed and s.fuel == 0.0, "still flying; coasting burns nothing")


func test_thrust_and_fuel() -> void:
	var s := _in_orbit(_d.atmo_height + 200.0)
	s.vel = Vector2.ZERO
	s.fuel = _d.fuel_max
	s.heading = 0.0                                     # nose along +x; gravity is along y here
	var inp := _coast()
	inp.throttle = 1.0
	FlightModel.step(_d, s, inp, DT)
	var alt := FlightModel.altitude(_d, s)
	near(s.vel.x, FlightModel.thrust_at(_d, alt) / (_d.dry_mass + _d.fuel_max) * DT, 0.0001, "first step: thrust / mass along the nose")
	for k in 59:
		FlightModel.step(_d, s, inp, DT)
	near(s.fuel, _d.fuel_max - FlightModel.burn_at(_d, alt), 0.001, "one second at full throttle burns the burn rate for that height")
	near(FlightModel.mass(_d, s), _d.dry_mass + _d.fuel_max - FlightModel.burn_at(_d, alt), 0.001, "and the ship is that much lighter")
	s.fuel = 0.0
	var coasting := s.copy()
	FlightModel.step(_d, coasting, _coast(), DT)
	FlightModel.step(_d, s, inp, DT)
	eq(s.vel, coasting.vel, "no fuel: full throttle does the same as none")


func test_drag_caps_falling_speed() -> void:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + 700.0))
	s.heading = s.pos.angle()
	var speed_low := 0.0
	for k in 3000:
		FlightModel.step(_d, s, _coast(), DT)
		if s.impact != FlightState.Impact.NONE:
			break
		if FlightModel.altitude(_d, s) < 30.0:
			speed_low = s.vel.length()
	near(speed_low, sqrt(_d.flight_gravity / _d.drag), 6.0, "falling speed near the ground settles near sqrt(gravity / drag)")
	eq(s.impact, FlightState.Impact.TOO_FAST, "an unpowered fall is a hard landing")
	check(not s.landed and s.vel.dot(s.pos.normalized()) > 0.0, "and it bounces back up")


func _arriving(speed: float, heading_off: float) -> FlightState:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + 0.2))
	s.vel = Vector2(0.0, speed)                         # +y is toward the centre here
	s.heading = s.pos.angle() + heading_off
	return s


func test_landings() -> void:
	var soft := _arriving(20.0, 0.0)
	FlightModel.step(_d, soft, _coast(), DT)
	eq(soft.impact, FlightState.Impact.SOFT, "slow and upright: soft")
	check(soft.landed and soft.vel == Vector2.ZERO, "landed and still")
	near(FlightModel.altitude(_d, soft), 0.0, 0.001, "on the ground")
	var fast := _arriving(100.0, 0.0)
	FlightModel.step(_d, fast, _coast(), DT)
	eq(fast.impact, FlightState.Impact.TOO_FAST, "fast: too fast")
	check(not fast.landed, "not landed")
	near(fast.vel.length(), 100.0 * _d.bounce, 1.0, "bounces with a share of its speed")
	var tipped := _arriving(20.0, deg_to_rad(60.0))
	FlightModel.step(_d, tipped, _coast(), DT)
	eq(tipped.impact, FlightState.Impact.TIPPED, "slow but leaning: tipped")
	var again := _arriving(20.0, 0.0)
	FlightModel.step(_d, again, _coast(), DT)
	FlightModel.step(_d, again, _coast(), DT)
	eq(again.impact, FlightState.Impact.NONE, "impact is reported for one step only")


func test_ignition_hold_and_lift_off() -> void:
	var s := FlightModel.on_pad(_d)
	var inp := FlightInput.new()
	inp.throttle = 1.0
	for k in 30:
		FlightModel.step(_d, s, inp, DT)
	check(s.landed, "half way through ignition: still held down")
	near(s.ignition, 0.5, 0.02, "ignition half built")
	near(FlightModel.altitude(_d, s), 0.0, 0.001, "has not moved")
	eq(s.fuel, _d.fuel_max, "the hold burns no fuel")
	for k in 40:
		FlightModel.step(_d, s, inp, DT)
	check(not s.landed, "released after ignite_s")
	for k in 120:
		FlightModel.step(_d, s, inp, DT)
	check(FlightModel.altitude(_d, s) > 5.0 and s.vel.dot(s.pos.normalized()) > 0.0, "two seconds later it is climbing")
	check(s.fuel < _d.fuel_max, "and burning fuel")
	# throttle cut during the hold: winds down, stays put, refuels
	var t := FlightModel.on_pad(_d)
	t.fuel = 1.0
	for k in 30:
		FlightModel.step(_d, t, inp, DT)
	inp.throttle = 0.0
	for k in 60:
		FlightModel.step(_d, t, inp, DT)
	check(t.landed and t.ignition == 0.0, "throttle cut on the pad: engines wind down, ship stays")
	check(t.fuel > 1.0, "and it refuels while it sits")


func test_low_throttle_stays_lit_on_the_pad() -> void:
	# a throttle too low to lift a full ship (two thirds of its weight): the engines stay
	# lit, they do not release, drop back and re-ignite once a second
	var s := FlightModel.on_pad(_d)
	var inp := FlightInput.new()
	inp.throttle = 0.65 * (_d.dry_mass + _d.fuel_max) * _d.flight_gravity / _d.thrust
	for k in 240:
		FlightModel.step(_d, s, inp, DT)
		if k >= 60:
			check(s.landed and s.ignition == 1.0, "tick %d: held on the pad with the engines lit" % k)
	check(s.fuel < _d.fuel_max, "burning fuel while it stands")
	inp.throttle = 1.0
	for k in 30:
		FlightModel.step(_d, s, inp, DT)
	check(not s.landed and FlightModel.altitude(_d, s) > 0.0, "more throttle: it lifts at once, no second ignition hold")


func test_land_assist_leaves_low_flying_alone() -> void:
	# flying along the ground, nose well over, sinking a little: that is travel, not a landing
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + 150.0))
	s.vel = Vector2(90.0, 5.0)
	s.heading = s.pos.angle() + 1.2
	var inp := FlightInput.new()
	inp.throttle = 0.6
	for k in 60:
		FlightModel.step(_d, s, inp, DT)
	check(FlightModel.tilt(s) > 1.1, "the assist does not stand a ship up while it flies along (tilt %.2f)" % FlightModel.tilt(s))


func test_land_assist_turns_upright() -> void:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -(_d.radius() + 150.0))
	s.vel = Vector2(0.0, 10.0)                          # descending
	s.heading = s.pos.angle() + 1.0                     # leaning a long way over
	var inp := FlightInput.new()                        # assists on by default
	for k in 90:
		FlightModel.step(_d, s, inp, DT)
	check(FlightModel.tilt(s) < deg_to_rad(5.0), "landing assist has it upright within 1.5 s")


## The real ground (tech spec M5 step 23b): where the flight scene tells the model how high
## the ground stands, a ship comes to rest on it, not on the planet's round.
func test_real_ground() -> void:
	var d := _d.duplicate() as FlightDef
	d.ground = func(x: float) -> float: return 80.0 if x < 400.0 or x > d.ring_px - 400.0 else -48.0      # a hill over the pad, a hollow beyond
	d.ground_top = 200.0
	for case: Array in [[0.0, 80.0, "on the hill"], [1200.0, -48.0, "in the hollow"]]:
		var s := FlightState.new()
		s.pos = StripMap.to_circle(d, Vector2(float(case[0]), -150.0))
		s.heading = s.pos.angle()
		var t := 0.0
		while t < 30.0 and not s.landed:
			FlightModel.step(d, s, _coast(), DT)
			t += DT
		check(s.landed, "dropped from 150 px it comes to rest %s" % case[2])
		near(FlightModel.altitude(d, s), float(case[1]), 0.01, "%s: %d px from the planet's round" % [case[2], int(case[1])])
	var flat := _d.duplicate() as FlightDef
	var s2 := FlightState.new()
	s2.pos = Vector2(0.0, -(flat.radius() + 150.0))
	s2.heading = s2.pos.angle()
	for i in 1800:
		FlightModel.step(flat, s2, _coast(), DT)
	near(FlightModel.altitude(flat, s2), 0.0, 0.01, "with no ground given, the round is the ground")
	near(FlightModel.ground_at(d, StripMap.to_circle(d, Vector2(0.0, -5000.0))), 0.0, 0.0001, "high over the highest ground it is not asked for")
	d.ground = Callable()                            # it held `d` itself
