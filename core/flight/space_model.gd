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
	s.bump_n = Vector2.ZERO
	s.crashed = false
	var was_tumbling := s.tumble > 0.0
	var throttle := clampf(inp.throttle, 0.0, 1.0)
	if s.tumble > 0.0:
		# 0. after a crash: it spins and drifts, and nothing flies it. For the last third the
		#    boosters are righting it: the spin dies away.
		s.tumble = maxf(s.tumble - dt, 0.0)
		s.heading = wrapf(s.heading + s.spin * dt, -PI, PI)
		if s.tumble < s.tumbled / 3.0:
			s.spin *= exp(-9.0 * dt)
		s.vel *= exp(-d.tumble_drag * dt)
		if s.tumble <= 0.0:
			s.spin = 0.0
		throttle = 0.0
	elif inp.aim != Vector2.ZERO:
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
	elif inp.brake and s.tumble <= 0.0:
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
				s.bump_n = n
				var hard_blow := -into >= d.crash_speed and d.crash_speed > 0.0
				var on_nose := Vector2.from_angle(s.heading).dot(-n) >= cos(deg_to_rad(d.crash_angle))
				if hard_blow and on_nose and not was_tumbling:
					# a crash: on the nose and hard. Thrown back, spinning the way a glancing blow would turn it
					s.crashed = true
					var hard := clampf(inverse_lerp(d.crash_speed, maxf(d.top, d.crash_speed + 1.0), -into), 0.0, 1.0)
					var along := s.vel - n * into                # its speed along the rock's face
					s.vel -= n * (into * (1.0 + d.crash_bounce))
					var turn := along.cross(n)
					if absf(turn) < 20.0:                        # head on: by which side of its nose was struck, and failing that one way
						turn = Vector2.from_angle(s.heading).cross(n)
					s.spin = (1.0 if turn >= 0.0 else -1.0) * d.crash_spin * lerpf(0.45, 1.0, hard)
					s.tumbled = maxf(lerpf(d.tumble_least, d.tumble_most, hard), s.tumble)
					s.tumble = s.tumbled
					s.docked = false
				elif hard_blow and not was_tumbling:
					s.vel -= n * (into * (1.0 + d.side_bounce))      # a hard blow to its side: bounced off, still flown
				else:
					s.vel -= n * (into * (1.0 + d.bounce))


## How far a ship at top speed travels before the boosters have stopped it.
static func stopping_px(d: SpaceFlightDef, speed: float) -> float:
	return speed * speed / (2.0 * maxf(d.brake, 0.001))
