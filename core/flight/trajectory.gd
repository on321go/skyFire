class_name Trajectory
## The trajectory line (tech spec M2, section 5): runs FlightModel.step() forward with the
## engine off and says how the path ends. No scene or autoload access.

enum Ending { LANDS, ORBIT, ESCAPE }

const STEPS := 300             # the bible's budget
const STEP_S := 0.25           # so the line reaches 75 s ahead: more than one low orbit
const GAME_DT := 1.0 / 60.0    # the step the game itself flies at


class Prediction extends RefCounted:
	var points := PackedVector2Array()   # from the planet's centre; points[0] is the ship now
	var ending: int = Ending.LANDS
	var lands_at := Vector2.ZERO         # where the path meets the ground
	var lands_in_reach: bool = false     # false: it comes down, but past the end of the line


## Engine-off controls: no thrust, and no assist turning the ship (a turn does not move it).
static func coast_input() -> FlightInput:
	var inp := FlightInput.new()
	inp.stabilise = false
	inp.land_assist = false
	return inp


## The path `from` follows if the engine stays off. `from` is not changed.
static func predict(d: FlightDef, from: FlightState, steps: int = STEPS, step_s: float = STEP_S) -> Prediction:
	var out := Prediction.new()
	out.points.append(from.pos)
	if from.landed:
		out.lands_at = from.pos
		out.lands_in_reach = true
		return out
	var inp := coast_input()
	var s := from.copy()
	var top := d.radius() + d.atmo_height
	var sub := maxi(roundi(step_s / GAME_DT), 1)
	var coarse := false
	var escaping := _escaping(d, from, top)
	var swept := 0.0
	var last := s.pos.angle()
	for k in steps:
		# In the air, drag changes too fast for a long step: fly it at the game's own step,
		# which makes the line exactly the path the ship will take. Above the air only
		# gravity acts and one long step per point is enough.
		if (s.pos.length() > top) != coarse:
			coarse = not coarse
			_shift_velocity(d, s, (GAME_DT - step_s) * 0.5 * (1.0 if coarse else -1.0))
		if coarse:
			FlightModel.step(d, s, inp, step_s)
		else:
			for j in sub:
				FlightModel.step(d, s, inp, GAME_DT)
				if s.impact != FlightState.Impact.NONE:
					break
		out.points.append(s.pos)
		if s.impact != FlightState.Impact.NONE:
			out.lands_at = s.pos
			out.lands_in_reach = true
			return out                             # LANDS
		escaping = escaping or _escaping(d, s, top)
		if escaping:
			continue                               # keep drawing: the line runs off the screen
		swept += angle_difference(last, s.pos.angle())
		last = s.pos.angle()
		if absf(swept) >= TAU:
			out.ending = Ending.ORBIT              # once round without meeting the ground
			return out
	if escaping:
		out.ending = Ending.ESCAPE
	elif periapsis(d, s) > d.radius():
		out.ending = Ending.ORBIT                  # a lap longer than the line reaches
	return out


## Lowest point of the engine-off, no-air orbit through `s`, as a distance from the centre.
## INF if the ship is escaping.
static func periapsis(d: FlightDef, s: FlightState) -> float:
	var e := FlightModel.energy(d, s)
	if e >= 0.0:
		return INF
	var h := s.pos.cross(s.vel)
	var a := -d.mu() / (2.0 * e)
	var ecc := sqrt(maxf(1.0 + 2.0 * e * h * h / (d.mu() * d.mu()), 0.0))
	return a * (1.0 - ecc)


## The game's velocity belongs half a game step before its position (that is what "velocity
## first" means). A longer step needs it half of *its* step before, or the line drifts from
## the ship by gravity x time x (step difference) / 2: about 35 px after 10 s. Moves the
## velocity by `t` seconds of gravity; only used above the air.
static func _shift_velocity(d: FlightDef, s: FlightState, t: float) -> void:
	var r := s.pos.length()
	s.vel -= s.pos / r * (d.mu() / (r * r) * t)


## At or above escape speed for its height, heading out, and clear of the air that could
## still slow it.
static func _escaping(d: FlightDef, s: FlightState, top: float) -> bool:
	return s.pos.length() >= top and s.vel.dot(s.pos) >= 0.0 and FlightModel.energy(d, s) >= 0.0
