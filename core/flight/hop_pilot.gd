class_name HopPilot
## The autopilot (tech spec M5 section 6; Joey, 2026-11-22: "a autopilot with the dotted
## line. As an early way to show people how to hop"): flies a ship to a place on the ring
## and lands it there. Pure: each tick it reads the ship's state and fills the same
## FlightInput a player's hands would, so it flies by the same physics, burns the same
## fuel, and can be flown ahead of time in its head (rehearse()).
##
## How it flies a hop, each a thing a player can copy:
##   CLIMB  straight up through the air, easing off so as to stop a little above it;
##   LEAN   above the air, where the engines are strong and thrifty, over toward the place
##          and up to nearly the speed that would stay up by itself;
##   COAST  engines all but off, round the planet;
##   BRAKE  turned round, burning to stop over the place;
##   DOWN   nose up, falling: the air slows it; one burn at the foot to land softly.
## It keeps no memory: the phase follows from where the ship is and how it moves, so it
## can be switched on anywhere, in the air or on the ground.

enum Phase { CLIMB, LEAN, COAST, BRAKE, DOWN, LANDED }

const CRUISE_OVER := 250.0        # px above the top of the air: the height it crosses the planet at
const SPEED_SHARE := 0.95         # of the speed that orbits at that height: gravity still holds it down, just
const SIDE_ACCEL := 60.0          # px/s^2: the most it pushes sideways (the engines above the air could do far more)
const BRAKE_ACCEL := 40.0         # px/s^2: the braking it plans its stop by
const NEAR := 1200.0              # px along the ground: above the air, this near the place and moving slower than SLOW, it goes down
const SLOW := 12.0                # px/s sideways
const NEAR_IN_AIR := 2400.0       # px along the ground: in the air and this near, it goes down however it is moving (it cannot cross the planet down there, and the air stops its drift)
const LAND_BRAKE := 12.0          # px/s^2: the hardest it plans to brake at the foot of the fall
const LAND_SPEED := 20.0          # px/s: what it touches down at (FlightDef.safe_speed is 40)
const BURN_BELOW := 600.0         # px: under this it sinks no faster than its engines alone could stop; above, the air is trusted to slow it
const TILT_SHARE := 0.3           # landing: sideways push as a share of the upward one (17 degrees at most; 25 tips it over)
const IDLE := 0.015               # a push smaller than this share of the engines' most is not worth lighting them for
const MAX_S := 420.0              # rehearse(): a hop that has not landed by now has failed


## Fills `inp` for this tick so that the ship in state `s` flies to `target_x` (px along the
## strip, any lap) and lands. Returns the Phase it is in.
static func control(d: FlightDef, s: FlightState, target_x: float, inp: FlightInput) -> int:
	inp.turn = 0.0
	inp.stabilise = true
	inp.land_assist = false
	var r := s.pos.length()
	var up := s.pos / r
	var east := Vector2(-up.y, up.x)                 # the way the strip's x runs, up here
	var h := r - d.radius()
	var dx := StripMap.dx(d, StripMap.to_strip(d, s.pos).x, target_x)      # along the ground, the shorter way
	if s.landed and absf(dx) < NEAR:
		inp.throttle = 0.0
		inp.aim = Vector2.ZERO
		return Phase.LANDED
	var vy := s.vel.dot(up)
	var vx := s.vel.dot(east)
	var m := FlightModel.mass(d, s)
	var g := d.mu() / (r * r)
	var most := FlightModel.thrust_at(d, h) / m      # the engines' push here, px/s^2
	var push := Vector2.ZERO                         # what it wants of them: x eastward, y upward
	var phase := Phase.CLIMB
	if (absf(dx) < NEAR and absf(vx) < SLOW) or (h < d.atmo_height - 100.0 and absf(dx) < NEAR_IN_AIR):
		phase = Phase.DOWN
		# as fast as three quarters of its engines' spare push at the ground could still stop;
		# a strong ship brakes no harder than LAND_BRAKE, so every landing is a gentle one to watch
		var spare := clampf(0.75 * (d.thrust / m - d.flight_gravity), 2.0, LAND_BRAKE)
		var may := sqrt(LAND_SPEED * LAND_SPEED + 2.0 * spare * maxf(h - 12.0, 0.0))
		if h >= BURN_BELOW:                          # high up the air will slow it for nothing: only a fall well past what the air allows is checked
			var thin := FlightModel.air_density(d, h)
			may = maxf(may, 1.3 * sqrt(g / (d.drag * thin)) if thin > 0.0 else INF)
		push.y = maxf(g + 3.0 * (-may - vy), 0.0) if is_finite(may) else 0.0
		push.x = clampf(-1.5 * vx, -TILT_SHARE * push.y, TILT_SHARE * push.y)      # only to stop its drift: anywhere near the place will do
	else:
		var cruise := d.atmo_height + CRUISE_OVER
		# up no faster than gravity alone will stop by the cruising height; above it, gently back down
		var rise := minf(sqrt(2.0 * 0.7 * g * (cruise - h)), 500.0) if h < cruise else maxf(-0.6 * (h - cruise), -120.0)
		push.y = maxf(g - vx * vx / r + 2.0 * (rise - vy), 0.0)
		if h >= d.atmo_height - 100.0:               # sideways only above the air
			var along := absf(dx) * r / d.radius()   # the way still to go, at this height
			var want := signf(dx) * minf(SPEED_SHARE * sqrt(d.mu() / r), sqrt(2.0 * BRAKE_ACCEL * maxf(along - NEAR * 0.3, 0.0)))
			push.x = clampf(2.0 * (want - vx), -SIDE_ACCEL, SIDE_ACCEL)
			phase = Phase.BRAKE if absf(want) < absf(vx) - 5.0 else (Phase.LEAN if absf(vx) < absf(want) - 20.0 else Phase.COAST)
	if push.length() < IDLE * most:
		inp.throttle = 0.0
		inp.aim = Vector2.UP                         # nose up while it waits: tail to the air on the way down
		return phase
	var way := (east * push.x + up * push.y).angle()
	var off := absf(angle_difference(s.heading, way))
	inp.throttle = clampf(push.length() / most, 0.0, 1.0) * (clampf(cos(off), 0.0, 1.0) if off > 0.35 else 1.0)      # no burn while the nose is still coming round
	inp.aim = Vector2.from_angle(way - up.angle() - PI * 0.5)
	return phase


## The hop flown ahead of time, from `from` (not changed) to `target_x`, at the game's own
## step: {"ok": it lifted off and landed softly, "x": where, along the strip, "fuel": left
## in the tank, "seconds": how long it took, "dry": it ran out of fuel on the way}.
static func rehearse(d: FlightDef, from: FlightState, target_x: float) -> Dictionary:
	var s := from.copy()
	var inp := FlightInput.new()
	var dt := Trajectory.GAME_DT
	var flown := not s.landed
	var dry := false
	var ok := false
	var ticks := 0
	while ticks < int(MAX_S / dt):
		ticks += 1
		if control(d, s, target_x, inp) == Phase.LANDED:
			ok = flown or true                       # standing at the place already
			break
		FlightModel.step(d, s, inp, dt)
		flown = flown or not s.landed
		dry = dry or (s.fuel <= 0.0 and not s.landed)
		if s.impact == FlightState.Impact.TOO_FAST or s.impact == FlightState.Impact.TIPPED:
			break
		if s.landed and flown:
			ok = s.impact == FlightState.Impact.SOFT or absf(StripMap.dx(d, StripMap.to_strip(d, s.pos).x, target_x)) < NEAR
			break
		if s.landed and not flown and ticks > 600:   # ten seconds on the ground: it cannot lift
			break
	return {"ok": ok, "x": StripMap.to_strip(d, s.pos).x, "fuel": s.fuel, "seconds": ticks * dt, "dry": dry}
