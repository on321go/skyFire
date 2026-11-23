class_name FlightModel
## Newtonian flight round one planet (tech spec M2, section 4). One function, step(), moves
## a FlightState forward by dt. The game calls it at 60 Hz; the trajectory line calls the
## same function with the engine off, which is why the line can be trusted.
## Semi-implicit Euler: velocity first, then position. No scene or autoload access.

const REST_SPEED := 4.0        # px/s: a bounce slower than this is over


## A full ship standing on the launch pad at the top of the planet.
static func on_pad(d: FlightDef) -> FlightState:
	var s := FlightState.new()
	s.pos = Vector2(0.0, -d.radius())
	s.heading = s.pos.angle()                  # nose straight up
	s.fuel = d.fuel_max
	s.landed = true
	return s


static func mass(d: FlightDef, s: FlightState) -> float:
	return d.dry_mass + s.fuel


static func altitude(d: FlightDef, s: FlightState) -> float:
	return s.pos.length() - d.radius()


## How far the ground under `pos` stands above the planet's round (FlightDef.ground): 0
## where nothing is known of it, and for anything flying above the highest of it.
static func ground_at(d: FlightDef, pos: Vector2) -> float:
	if not d.ground.is_valid() or pos.length() > d.radius() + d.ground_top:
		return 0.0
	return float(d.ground.call(StripMap.to_strip(d, pos).x))


## Air density at a height above the ground: 1 at the ground, 0 at the top of the air and above.
static func air_density(d: FlightDef, alt: float) -> float:
	if alt >= d.atmo_height:
		return 0.0
	return pow(1.0 - maxf(alt, 0.0) / d.atmo_height, d.air_falloff)


## The extra pull toward the planet on a ship coming down out of space, px/s^2: strongest as
## it crosses into the air, fading to nothing reentry_band lower. Only while it is descending,
## and only for a ship that has been in space since it last landed.
static func reentry_pull(d: FlightDef, s: FlightState) -> float:
	var depth := d.atmo_height - altitude(d, s)              # how far below the top of the air
	if not s.from_space or depth <= 0.0 or depth >= d.reentry_band or s.vel.dot(s.pos) >= 0.0:
		return 0.0
	return d.reentry_pull * (1.0 - depth / d.reentry_band)


## 0 to 1: how hard a ship back from space is burning through the air, for the glow and the
## shake. It lasts while the ship is in the air, coming down, and still fast.
static func reentry_heat(d: FlightDef, s: FlightState) -> float:
	var alt := altitude(d, s)
	if not s.from_space or s.landed or alt >= d.atmo_height or s.vel.dot(s.pos) >= 0.0:
		return 0.0
	var edge := clampf((d.atmo_height - alt) / 120.0, 0.0, 1.0)      # it builds over the first stretch of air
	return edge * clampf(inverse_lerp(d.reentry_glow_speed, d.reentry_glow_full, s.vel.length()), 0.0, 1.0)


## The share of the full drag the ship feels for the way it is pointing: `streamline` when
## the nose leads exactly, 1 when it is sideways-on or going backwards.
static func nose_drag(d: FlightDef, s: FlightState) -> float:
	var speed := s.vel.length()
	if speed <= 0.0:
		return 1.0
	var lead := maxf(s.vel.dot(Vector2.from_angle(s.heading)) / speed, 0.0)      # 1: nose straight into the wind
	return lerpf(1.0, d.streamline, lead * lead)


## 0 in the air, 1 in space, changing over the last space_blend px below the top of the air.
static func space_share(d: FlightDef, alt: float) -> float:
	return smoothstep(d.atmo_height - d.space_blend, d.atmo_height, alt)


## Full-throttle thrust at a height: the engine's own, times space_thrust once in space.
static func thrust_at(d: FlightDef, alt: float) -> float:
	return d.thrust * lerpf(1.0, d.space_thrust, space_share(d, alt))


## Fuel burnt per second at full throttle at a height.
static func burn_at(d: FlightDef, alt: float) -> float:
	return d.burn_rate * lerpf(1.0, d.space_burn, space_share(d, alt))


## Speed of a circular orbit at distance r from the centre.
static func orbital_speed(d: FlightDef, r: float) -> float:
	return sqrt(d.mu() / r)


static func escape_speed(d: FlightDef, r: float) -> float:
	return sqrt(2.0 * d.mu() / r)


## Energy per unit mass: negative means bound to the planet, zero or more means escaping.
static func energy(d: FlightDef, s: FlightState) -> float:
	return s.vel.length_squared() * 0.5 - d.mu() / s.pos.length()


## How far the nose is from pointing straight up, in radians (0 = upright).
static func tilt(s: FlightState) -> float:
	return absf(angle_difference(s.heading, s.pos.angle()))


## Moves `s` forward by dt under the controls `inp`. Changes `s` in place.
static func step(d: FlightDef, s: FlightState, inp: FlightInput, dt: float) -> void:
	s.impact = FlightState.Impact.NONE
	var throttle := clampf(inp.throttle, 0.0, 1.0) if s.fuel > 0.0 else 0.0

	# 0. ignition: on the ground the engines spool up while the ship is held down
	if s.landed:
		if throttle > 0.0:
			s.ignition = minf(s.ignition + dt / d.ignite_s, 1.0)
		else:
			s.ignition = maxf(s.ignition - 3.0 * dt / d.ignite_s, 0.0)
			s.fuel = minf(s.fuel + d.fuel_max * dt / d.refuel_s, d.fuel_max)
		if s.ignition < 1.0:
			return
		if throttle * d.thrust / mass(d, s) <= d.mu() / s.pos.length_squared():
			# lit, but not enough throttle to lift its weight: it stands there burning
			s.fuel = maxf(s.fuel - throttle * d.burn_rate * dt, 0.0)
			return
		s.landed = false                           # released
	else:
		s.ignition = 1.0 if throttle > 0.0 else 0.0

	var r := s.pos.length()
	var up := s.pos / r
	var alt := r - d.radius()
	if alt >= d.atmo_height:
		s.from_space = true

	# 1. rotation
	if inp.aim != Vector2.ZERO:
		# Point the nose where the player points: "up" for them is away from the planet.
		var want := up.angle() + inp.aim.angle() + PI / 2.0
		s.spin = clampf(angle_difference(s.heading, want) * d.aim_gain, -d.max_spin, d.max_spin)
	elif inp.turn != 0.0:
		s.spin = clampf(s.spin + inp.turn * d.turn_accel * dt, -d.max_spin, d.max_spin)
	elif inp.land_assist and alt < d.assist_height and s.vel.dot(up) < 0.0 \
			and absf(s.vel.dot(Vector2(-up.y, up.x))) < d.assist_max_drift:      # coming down, not flying along
		s.spin = clampf(angle_difference(s.heading, up.angle()) * 4.0, -d.max_spin, d.max_spin)
	elif inp.stabilise:
		s.spin = move_toward(s.spin, 0.0, d.turn_accel * dt)
	s.heading = wrapf(s.heading + s.spin * dt, -PI, PI)

	# 2. thrust along the heading; fuel burns, so the ship gets lighter
	var acc := Vector2.ZERO
	if throttle > 0.0:
		acc += Vector2.from_angle(s.heading) * (throttle * thrust_at(d, alt) / mass(d, s))
		s.fuel = maxf(s.fuel - throttle * burn_at(d, alt) * dt, 0.0)
	# 3. gravity toward the centre, weakening with distance, and the pull of re-entry
	acc -= up * (d.mu() / (r * r) + reentry_pull(d, s))
	# 4. drag in the atmosphere
	if alt < d.atmo_height:
		acc -= s.vel * (d.drag * nose_drag(d, s) * air_density(d, alt) * s.vel.length())
	# 5. velocity, then position
	s.vel += acc * dt
	s.pos += s.vel * dt

	# 6. ground: the planet's round, or the real hills over it where the flight scene knows them
	var ground_r := d.radius() + ground_at(d, s.pos)
	if s.pos.length() >= ground_r:
		return
	up = s.pos.normalized()
	s.pos = up * ground_r
	if s.vel.dot(up) > 0.0:
		return                                     # leaving the ground, not arriving
	var too_fast := s.vel.length() > d.safe_speed
	var tipped := tilt(s) > deg_to_rad(d.safe_tilt_deg)
	if not too_fast and not tipped:
		s.impact = FlightState.Impact.SOFT
		_rest(s, up)
		return
	s.impact = FlightState.Impact.TOO_FAST if too_fast else FlightState.Impact.TIPPED
	s.vel = (s.vel - up * (2.0 * s.vel.dot(up))) * d.bounce      # bounce back up, most of the speed lost
	if s.vel.length() < REST_SPEED:
		_rest(s, up)


static func _rest(s: FlightState, up: Vector2) -> void:
	s.landed = true
	s.from_space = false
	s.vel = Vector2.ZERO
	s.spin = 0.0
	s.heading = up.angle()
	s.ignition = 0.0
