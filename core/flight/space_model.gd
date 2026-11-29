class_name SpaceModel
## Flight in space (tech spec M6, section 6). One function, step(), moves a SpaceState
## forward by dt, as FlightModel does over a planet. No gravity and no air: the ship goes
## where the stick points, because its small space boosters (every ship's, burning
## nothing) take off whatever speed is not along the nose, and bring it to rest when the
## stick is let go. No scene or autoload access.


## A ship at rest at `pos` with a full tank.
static func at_rest(d: SpaceFlightDef, pos: Vector2) -> SpaceState:
	var s := SpaceState.new()
	s.pos = pos
	s.fuel = d.fuel_max
	return s


## Moves `s` forward by dt under the controls `inp`. Changes `s` in place.
static func step(d: SpaceFlightDef, s: SpaceState, inp: SpaceInput, dt: float) -> void:
	s.bump = 0.0
	var throttle := clampf(inp.throttle, 0.0, 1.0)
	# 1. the nose: to where the stick points, at once
	if inp.aim != Vector2.ZERO:
		s.heading = rotate_toward(s.heading, inp.aim.angle(), d.turn * dt)
	elif inp.has_face:
		s.heading = rotate_toward(s.heading, inp.face, d.turn * dt)
	var nose := Vector2.from_angle(s.heading)
	if throttle > 0.0:
		s.docked = false
		# 2. the engines along the nose; with an empty tank the boosters alone, slowly
		var dry := s.fuel <= 0.0
		var push := d.booster_accel if dry else d.accel
		var cap := (d.booster_top if dry else d.top) * throttle
		if not dry:
			s.fuel = maxf(s.fuel - throttle * d.burn * dt, 0.0)
		var along := s.vel.dot(nose)
		var side := s.vel - nose * along
		along += push * throttle * dt
		# 3. the boosters: sideways speed goes, backwards speed is braked, and so is any over what is asked for
		side *= exp(-d.grip * dt)
		if along < 0.0:
			along = minf(along + d.brake * dt, 0.0)
		elif along > cap:
			along = maxf(along - (push * throttle + d.brake) * dt, cap)
		s.vel = nose * along + side
	elif inp.brake:
		s.vel = s.vel.move_toward(Vector2.ZERO, d.brake * dt)
	if s.docked:
		s.vel = Vector2.ZERO
	# 4. position, then whatever is fixed and in the way
	s.pos += s.vel * dt
	if d.obstacle.is_valid():
		var out: Vector2 = d.obstacle.call(s.pos, d.radius)
		if out != Vector2.ZERO:
			s.pos += out
			var n := out.normalized()
			var into := s.vel.dot(n)
			if into < 0.0:
				s.bump = -into
				s.vel -= n * (into * (1.0 + d.bounce))


## How far a ship at top speed travels before the boosters have stopped it.
static func stopping_px(d: SpaceFlightDef, speed: float) -> float:
	return speed * speed / (2.0 * maxf(d.brake, 0.001))
