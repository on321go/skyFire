extends "res://tests/suite.gd"
## A ball against the tiles of space and the barrier (SpaceBump), and through the flight
## model: a ship that flies into a rock of tiles stops at its face and bounces.

const TILE := float(WorldCoords.TILE_PX)
const FIELD := Vector2(4000.0, 4000.0)
const BARRIER := 48.0

var _solid := {}


func _is_solid(cell: Vector2i) -> bool:
	return _solid.has(cell)


## A block of solid tiles: columns x0 to x1 and rows y0 to y1.
func _block(x0: int, x1: int, y0: int, y1: int) -> void:
	_solid.clear()
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_solid[Vector2i(x, y)] = true


func test_clear_of_everything() -> void:
	_block(100, 110, 100, 110)
	eq(SpaceBump.push_out(Vector2(800.0, 800.0), 80.0, _is_solid, FIELD, BARRIER), Vector2.ZERO, "nothing near: no push")
	eq(SpaceBump.push_out(Vector2(100.0 * TILE - 80.5, 1680.0), 80.0, _is_solid, FIELD, BARRIER), Vector2.ZERO, "half a px off a rock's face: no push")


func test_a_rock_of_tiles_pushes_a_ball_out() -> void:
	_block(100, 110, 100, 110)
	var face := 100.0 * TILE
	var out := SpaceBump.push_out(Vector2(face - 70.0, 1680.0), 80.0, _is_solid, FIELD, BARRIER)
	near(out.x, -10.0, 0.01, "ten px into the west face: pushed ten px west")
	near(out.y, 0.0, 0.01, "and not along it")
	out = SpaceBump.push_out(Vector2(1680.0, 111.0 * TILE + 75.0), 80.0, _is_solid, FIELD, BARRIER)
	near(out.y, 5.0, 0.01, "five px into the south face: pushed five px south")
	# a corner: pushed away from it, along the line from the corner to the ball
	var corner := Vector2(face, face)
	var at := corner + Vector2(-40.0, -40.0)
	out = SpaceBump.push_out(at, 80.0, _is_solid, FIELD, BARRIER)
	near((at + out).distance_to(corner), 80.0, 0.5, "off a corner the ball ends a radius from it")
	near(out.angle(), Vector2(-1.0, -1.0).angle(), 0.01, "pushed straight away from the corner")
	# put well into the rock's edge (its middle not in a solid tile), it ends clear
	for start: Vector2 in [Vector2(face - 2.0, face + 88.0), Vector2(111.0 * TILE + 3.0, face - 20.0), Vector2(face - 30.0, face - 1.0)]:
		var p := start
		for i in 8:
			p += SpaceBump.push_out(p, 80.0, _is_solid, FIELD, BARRIER)
		eq(SpaceBump.push_out(p, 80.0, _is_solid, FIELD, BARRIER), Vector2.ZERO, "a ball begun at %s is pushed clear" % start)


func test_the_barrier_holds_a_ball() -> void:
	_solid.clear()
	eq(SpaceBump.push_out(Vector2(100.0, 2000.0), 80.0, _is_solid, FIELD, BARRIER), Vector2(28.0, 0.0), "the west wall: 48 px thick, then the ball's 80")
	eq(SpaceBump.push_out(Vector2(2000.0, 3990.0), 80.0, _is_solid, FIELD, BARRIER), Vector2(0.0, -118.0), "the south wall")
	eq(SpaceBump.push_out(Vector2(3950.0, 20.0), 80.0, _is_solid, FIELD, BARRIER), Vector2(-78.0, 108.0), "a corner: both")


## Through the model: flat out into a rock, the ship stops at the face, bounces off it and
## is never inside it; along a face it slides.
func test_a_ship_bumps_a_rock_of_tiles() -> void:
	_block(100, 130, 20, 130)
	var d := (load("res://data/flight/space.tres") as SpaceFlightDef).duplicate() as SpaceFlightDef
	d.radius = 80.0
	d.obstacle = func(pos: Vector2, radius: float) -> Vector2: return SpaceBump.push_out(pos, radius, _is_solid, FIELD, BARRIER)
	var s := SpaceModel.at_rest(d, Vector2(600.0, 1680.0))
	var inp := SpaceInput.new()
	inp.aim = Vector2.RIGHT
	inp.throttle = 1.0
	var hardest := 0.0
	var deepest := 0.0
	var thrown := 0.0
	for i in 185:
		SpaceModel.step(d, s, inp, 1.0 / 60.0)
		hardest = maxf(hardest, s.bump)
		deepest = maxf(deepest, s.pos.x + d.radius - 100.0 * TILE)
		if hardest > 0.0:
			thrown = maxf(thrown, 100.0 * TILE - d.radius - s.pos.x)
	check(hardest > 400.0, "it struck the rock near its top speed (%.0f px/s)" % hardest)
	check(deepest <= 0.01, "and was never inside it (%.2f px)" % deepest)
	check(thrown > 200.0, "a crash: it is thrown back off the face (%.0f px)" % thrown)
	inp.throttle = 0.25                              # then eased up to it, under the crash speed
	for i in 420:
		SpaceModel.step(d, s, inp, 1.0 / 60.0)
		deepest = maxf(deepest, s.pos.x + d.radius - 100.0 * TILE)
	inp.throttle = 1.0
	check(deepest <= 0.01, "eased up to it, still never inside")
	check(s.tumble <= 0.0 and s.pos.x + d.radius <= 100.0 * TILE + 0.01 and s.pos.x > 100.0 * TILE - d.radius - 40.0, "held gently against it, it stays at the face (x %.0f)" % s.pos.x)
	# along the face
	inp.aim = Vector2(0.3, -1.0).normalized()
	var y0 := s.pos.y
	for i in 120:
		SpaceModel.step(d, s, inp, 1.0 / 60.0)
	check(s.pos.y < y0 - 300.0, "pushed along the face and a little into it, it slides along (%.0f px)" % (y0 - s.pos.y))
	check(s.pos.x + d.radius <= 100.0 * TILE + 0.01, "still outside the rock")


## A hull is as long and as wide as it is: nose on, it stops with its nose at the face;
## side on, it comes as near as it is wide.
func test_a_hull_is_long_and_narrow() -> void:
	_block(100, 130, 20, 130)
	var face := 100.0 * TILE
	var out := SpaceBump.push_out_hull(Vector2(face - 100.0, 1680.0), 0.0, 124.0, 48.0, _is_solid, FIELD, BARRIER)
	near(out.x, -24.0, 0.01, "nose on, 100 px off the face: its nose (124 px long) is 24 px in, and is pushed out")
	eq(SpaceBump.push_out_hull(Vector2(face - 100.0, 1680.0), PI / 2.0, 124.0, 48.0, _is_solid, FIELD, BARRIER), Vector2.ZERO, "side on at the same place it is clear")
	out = SpaceBump.push_out_hull(Vector2(face - 40.0, 1680.0), PI / 2.0, 124.0, 48.0, _is_solid, FIELD, BARRIER)
	near(out.x, -8.0, 0.01, "side on, 40 px off: 8 px in")
	out = SpaceBump.push_out_hull(Vector2(face - 100.0, 1680.0), PI, 124.0, 48.0, _is_solid, FIELD, BARRIER)
	near(out.x, -24.0, 0.01, "tail on: the same as nose on")
	# a hull wider than it is long (the Anvil): nose on it stops at its nose, side on at its side
	out = SpaceBump.push_out_hull(Vector2(face - 90.0, 1680.0), 0.0, 92.0, 96.0, _is_solid, FIELD, BARRIER)
	near(out.x, -2.0, 0.01, "a wide hull nose on, 90 px off: its nose (92 px) is 2 px in")
	out = SpaceBump.push_out_hull(Vector2(face - 90.0, 1680.0), PI / 2.0, 92.0, 96.0, _is_solid, FIELD, BARRIER)
	near(out.x, -6.0, 0.01, "and side on (96 px to its side): 6 px in")
	_solid.clear()
	out = SpaceBump.push_out_hull(Vector2(150.0, 2000.0), PI, 124.0, 48.0, _is_solid, FIELD, BARRIER)
	near(out.x, 22.0, 0.01, "the barrier holds a hull by its nose")
	near(out.y, 0.0, 0.01, "and does not move it along the wall")



## Docking on a body of tiles (M6 step 10): the cord's hold is where the line from the
## ship to the body's middle first meets a tile, and the assist brings the ship to rest
## a cord's length off that, without striking the body.
func test_docking_on_a_body_of_tiles() -> void:
	_block(100, 119, 100, 109)                       # 20 tiles wide, 10 tall: its middle at tile (110, 105)
	var mid := Vector2(110.0, 105.0) * TILE
	near(DockPilot.skin(Vector2(900.0, mid.y), mid, _is_solid).x, 100.0 * TILE, 2.0, "from the west the cord takes hold of the west face")
	near(DockPilot.skin(Vector2(mid.x, 2600.0), mid, _is_solid).y, 110.0 * TILE, 2.0, "from the south, of the south face")
	_solid.erase(Vector2i(100, 105))
	_solid.erase(Vector2i(101, 105))
	near(DockPilot.skin(Vector2(900.0, mid.y + 1.0), mid, _is_solid).x, 102.0 * TILE, 2.0, "where two tiles are dug away, of the tile behind them")
	_solid.clear()
	eq(DockPilot.skin(Vector2(900.0, mid.y), mid, _is_solid), Vector2.INF, "a body dug away: nothing to take hold of")
	_block(100, 119, 100, 109)
	var space := load("res://data/flight/space.tres") as SpaceFlightDef
	var d := space.for_ship(load("res://data/flight/launch_toy.tres") as FlightDef, 110.0)
	d.obstacle = func(pos: Vector2, _radius: float) -> Vector2:
		return SpaceBump.push_out_hull(pos, -PI / 2.0, 124.0, 96.0, _is_solid, FIELD, BARRIER)
	for start: Vector2 in [Vector2(900.0, mid.y), Vector2(mid.x + 40.0, 2700.0), Vector2(1100.0, 1100.0), Vector2(2500.0, 1500.0)]:
		var s := SpaceModel.at_rest(d, start)
		var skin := DockPilot.skin(s.pos, mid, _is_solid)
		var radius := mid.distance_to(skin)
		var inp := SpaceInput.new()
		var phase := DockPilot.Phase.FLY
		var ticks := 0
		var struck := 0.0
		while phase != DockPilot.Phase.DOCKED and ticks < 60 * 20:
			phase = DockPilot.fly(d, s, mid, radius, inp)
			SpaceModel.step(d, s, inp, 1.0 / 60.0)
			struck = maxf(struck, s.bump)
			ticks += 1
		eq(phase, DockPilot.Phase.DOCKED, "from %s it docks" % start)
		near(s.pos.distance_to(skin), d.radius + d.dock_gap, DockPilot.NEAR_PX + 1.0, "its middle a hull and a cord's length from where the cord holds (from %s)" % start)
		check(struck < 60.0, "without striking the body hard (%.0f px/s)" % struck)
		eq(SpaceBump.push_out_hull(s.pos, -PI / 2.0, 124.0, 96.0, _is_solid, FIELD, BARRIER), Vector2.ZERO, "and clear of it")
