class_name Weightless
## What has no weight (tech spec M6 section 8, build step 9): the suit where there is no
## gravity, a pickup thrown out where nothing falls, and the pull back to the hatch for a
## suit with no energy left. Rules only, pure: the Astronaut and Pickups ask them where
## the world in play has no gravity, and what is solid is asked of a Callable.

const STILL := 5.0                # px/s: a thrown thing slower than this is at rest
const HAUL_ACCEL := 700.0         # px/s^2: how the drones get a suit going, and slow it as it arrives
const HAUL_CREEP := 24.0          # px/s: the least they carry it at, so the last pixels are not for ever
const HAUL_OUT := 2.0             # the drones fly out to him this many times as fast as they carry him back
const GRIP_PX := 8.0              # px from him at which they have hold


## The suit in space: it flies where the stick points, any way, at `top` px/s with the
## stick pushed home (less far: slower), and stops when the stick is let go: the ship's
## rule, small. `stick`: the left stick (ZERO: let go).
static func suit_vel(vel: Vector2, stick: Vector2, top: float, accel: float, brake: float, delta: float) -> Vector2:
	var push := stick.limit_length(1.0)
	if push == Vector2.ZERO:
		return vel.move_toward(Vector2.ZERO, brake * delta)
	return vel.move_toward(push * top, accel * delta)


## A thrown pickup where nothing falls, one tick: it loses `drag` of its speed a second
## and, slower than STILL, is at rest where it is. It comes off anything solid with
## `bounce` of its speed, one axis at a time, as a pickup on a planet does off a wall.
## `half`: half its size, px. `solid`: Callable(cell: Vector2i) -> bool.
## Returns [where it is, how it moves, true once it is at rest].
static func drift(pos: Vector2, vel: Vector2, half: float, drag: float, bounce: float, delta: float, solid: Callable) -> Array:
	vel *= exp(-drag * delta)
	if vel.length() < STILL:
		return [pos, Vector2.ZERO, true]
	var x := pos.x + vel.x * delta
	if solid.call(WorldCoords.px_to_cell(Vector2(x + signf(vel.x) * half, pos.y))):
		vel.x = -vel.x * bounce
	else:
		pos.x = x
	var y := pos.y + vel.y * delta
	if solid.call(WorldCoords.px_to_cell(Vector2(pos.x, y + signf(vel.y) * half))):
		vel.y = -vel.y * bounce
	else:
		pos.y = y
	return [pos, vel, false]


## True if a box of `half` (half its width and height, px) round `at` has no solid tile in it.
static func box_clear(at: Vector2, half: Vector2, solid: Callable) -> bool:
	var c0 := WorldCoords.px_to_cell(at - half)
	var c1 := WorldCoords.px_to_cell(at + half - Vector2(0.01, 0.01))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			if solid.call(Vector2i(cx, cy)):
				return false
	return true


## The first of `spots` where a box of `half` is clear of every solid tile; none is: the first.
static func clear_spot(spots: PackedVector2Array, half: Vector2, solid: Callable) -> Vector2:
	for at in spots:
		if box_clear(at, half, solid):
			return at
	return spots[0]


## The pull back to the hatch (section 8: "At no energy he is drawn back to the hatch by
## the ship's drones: never stranded"). Called out when a suit has no energy left and is
## further than `reach` from the hatch: the drones fly out from the hatch to him (COMING;
## he floats where he is), take hold, and carry him back in a straight line, through
## whatever is in the way (CARRYING: whoever moves him moves him without asking what is
## solid), to rest at the hatch. Until then nothing he does counts.
class Haul extends RefCounted:
	enum { NONE, COMING, CARRYING }
	var state: int = NONE
	var drones := Vector2.ZERO    # where the drones are, for whoever draws them

	func active() -> bool:
		return state != NONE

	## He has no energy left: fetch him, unless he is within `reach` px of the hatch already
	## (or there is no hatch: Vector2.INF). True if the drones set out.
	func call_out(pos: Vector2, hatch: Vector2, reach: float) -> bool:
		if state != NONE or hatch == Vector2.INF or pos.distance_to(hatch) <= reach:
			return false
		state = COMING
		drones = hatch
		return true

	## One tick while active. `speed`: how fast they carry him, px/s; `brake`: how he comes
	## to rest while he waits for them. Returns his speed for this tick; when they have set
	## him down it is ZERO and the haul is over.
	func step(pos: Vector2, vel: Vector2, hatch: Vector2, speed: float, brake: float, delta: float) -> Vector2:
		if state == COMING:
			drones = drones.move_toward(pos, speed * HAUL_OUT * delta)
			if drones.distance_to(pos) <= GRIP_PX:
				state = CARRYING
			return vel.move_toward(Vector2.ZERO, brake * delta)
		if state != CARRYING or hatch == Vector2.INF:
			state = NONE
			return Vector2.ZERO
		var to := hatch - pos
		var far := to.length()
		if far <= maxf(HAUL_CREEP * delta, 1.0):         # there: set down at rest
			state = NONE
			drones = hatch
			return Vector2.ZERO
		drones = pos
		var want := clampf(sqrt(2.0 * HAUL_ACCEL * far), HAUL_CREEP, speed)      # as fast as can still be stopped by the hatch
		return vel.move_toward(to / far * want, HAUL_ACCEL * delta)
