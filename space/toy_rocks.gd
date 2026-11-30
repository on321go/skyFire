class_name ToyRocks extends Node2D
## The space toy's stand-ins (tech spec M6 step 1): rocks that are not tiles, at the
## spacing the real field is to have, so the feel of flying among them, bumping them and
## docking can be settled before any of the real space is built. Fixed rocks stay put (the
## real ones will be tiles); loose ones drift, are knocked about with inertia and break
## open at a hard blow (section 5b); canisters give fuel. One zone's worth: the west half
## as thick as a belt, the east half sparse, and the barrier round it.
## Everything here is thrown away when the real field comes (steps 3, 4 and 7).

class Rock extends RefCounted:
	var pos := Vector2.ZERO
	var radius: float = 0.0
	var shape := PackedVector2Array()    # its outline, round its middle

class Drifter extends RefCounted:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var radius: float = 0.0
	var weight: float = 0.0
	var turn: float = 0.0
	var spin: float = 0.0
	var shape := PackedVector2Array()

const TILE := 16.0
const CLEAR_START := 700.0        # px round the start kept free of fixed rocks
const BARRIER_PX := 48.0

var field: float = 12288.0        # px a side: one zone
var def: SpaceFlightDef
var rocks: Array[Rock] = []
var loose: Array[Drifter] = []
var canisters: PackedVector2Array = []
var broken: int = 0               # loose rocks broken open so far
var scooped: int = 0              # canisters taken
var line_px: float = 1.0          # how thick a line is drawn, in world px: the scene sets it from the zoom
var _bursts: Array[Dictionary] = []      # { at, age }: a loose rock just broken


## Makes the field from a seed. `start`: where the ship begins.
func make(rng_seed: int, start: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	rocks.clear()
	loose.clear()
	canisters = PackedVector2Array()
	# fixed, by size: [how many west, how many east, least radius, most radius] in tiles
	var share := (field / (768.0 * TILE)) * (field / (768.0 * TILE))      # as many again as the zone is bigger: the spacing is kept
	for row: Array in [[1, 1, 44.0, 70.0], [18, 4, 5.0, 15.0], [70, 14, 1.5, 4.0]]:
		for side in 2:
			for i in roundi(float(row[side]) * share):
				for attempt in 60:
					var r := rng.randf_range(row[2], row[3]) * TILE
					var at := Vector2(rng.randf_range(0.0, field * 0.5) + side * field * 0.5, rng.randf_range(0.0, field))
					if _free(at, r, start):
						var rock := Rock.new()
						rock.pos = at
						rock.radius = r
						rock.shape = _lumpy(rng, r, 18 if r > 80.0 else 10, 0.1)
						rocks.append(rock)
						break
	for side in 2:
		for i in roundi(float([70, 24][side]) * share):
			var l := Drifter.new()
			l.radius = rng.randf_range(10.0, 42.0)
			l.weight = l.radius * l.radius / 40.0
			for attempt in 40:
				l.pos = Vector2(rng.randf_range(0.0, field * 0.5) + side * field * 0.5, rng.randf_range(0.0, field))
				if push_out(l.pos, l.radius + 8.0) == Vector2.ZERO and l.pos.distance_to(start) > 260.0:
					break
			l.vel = Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(0.0, 28.0)
			l.spin = rng.randf_range(-0.6, 0.6)
			l.shape = _lumpy(rng, l.radius, 7, 0.22)
			loose.append(l)
	for i in roundi(10.0 * share):
		for attempt in 40:
			var at := Vector2(rng.randf_range(300.0, field - 300.0), rng.randf_range(300.0, field - 300.0))
			if push_out(at, 60.0) == Vector2.ZERO:
				canisters.append(at)
				break


## A loose rock put in by hand (the checks): at rest at `pos`.
func add_loose(pos: Vector2, radius: float) -> Drifter:
	var l := Drifter.new()
	l.pos = pos
	l.radius = radius
	l.weight = radius * radius / 40.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pos)
	l.shape = _lumpy(rng, radius, 7, 0.22)
	loose.append(l)
	return l


func _free(at: Vector2, r: float, start: Vector2) -> bool:
	if at.x - r < BARRIER_PX or at.y - r < BARRIER_PX or at.x + r > field - BARRIER_PX or at.y + r > field - BARRIER_PX:
		return false
	if at.distance_to(start) < CLEAR_START + r:
		return false
	for other in rocks:
		if at.distance_to(other.pos) < r + other.radius + 4.0 * TILE:
			return false
	return true


static func _lumpy(rng: RandomNumberGenerator, r: float, points: int, rough: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var a := rng.randf_range(0.0, TAU)
	var b := rng.randf_range(0.0, TAU)
	for i in points:
		var t := TAU * i / points
		out.append(Vector2.from_angle(t) * r * (1.0 - rough + rough * sin(3.0 * t + a) * 0.6 + rough * sin(5.0 * t + b) * 0.4))
	return out


## SpaceFlightDef.obstacle: how far a ball at `pos` must move to be clear of every fixed
## rock and of the barrier; ZERO if it is clear.
func push_out(pos: Vector2, radius: float) -> Vector2:
	var out := Vector2.ZERO
	var edge := BARRIER_PX + radius
	if pos.x < edge:
		out.x = edge - pos.x
	elif pos.x > field - edge:
		out.x = field - edge - pos.x
	if pos.y < edge:
		out.y = edge - pos.y
	elif pos.y > field - edge:
		out.y = field - edge - pos.y
	for rock in rocks:
		var off := pos + out - rock.pos
		var reach := rock.radius + radius
		if absf(off.x) < reach and absf(off.y) < reach and off.length_squared() < reach * reach:
			var far := off.length()
			out += (off / far if far > 0.0 else Vector2.UP) * (reach - far)
	return out


## The point of a fixed rock's outline nearest to `from` (where a cord takes hold).
func skin_point(rock_index: int, from: Vector2) -> Vector2:
	var rock := rocks[rock_index]
	var best := rock.pos
	var best_d := INF
	for i in rock.shape.size():
		var p := Geometry2D.get_closest_point_to_segment(from, rock.pos + rock.shape[i], rock.pos + rock.shape[(i + 1) % rock.shape.size()])
		var d := p.distance_squared_to(from)
		if d < best_d:
			best_d = d
			best = p
	return best


## The fixed rock to dock on from `pos`: the nearest by its skin that is big enough and
## within the assist's range; -1 for none.
func dock_rock(pos: Vector2, ship_radius: float) -> int:
	var best := -1
	var best_d := INF
	for i in rocks.size():
		var rock := rocks[i]
		if rock.radius < def.dock_least:
			continue
		var d := pos.distance_to(rock.pos) - rock.radius - ship_radius
		if d < def.dock_range and d < best_d:
			best_d = d
			best = i
	return best


## One tick of everything loose: drifting, striking the fixed rocks, one another and the
## ship (`ship`: its state, changed in place; speed is shared out by weight), and the
## canisters the ship has flown into. Only what is near the ship is alive.
func step(delta: float, ship: SpaceState, ship_radius: float) -> void:
	var alive_px := 3200.0
	var keep := exp(-def.loose_drag * delta)
	var awake: Array[Drifter] = []
	for l in loose:
		if absf(l.pos.x - ship.pos.x) > alive_px or absf(l.pos.y - ship.pos.y) > alive_px:
			continue
		awake.append(l)
		l.vel *= keep
		l.pos += l.vel * delta
		l.turn += l.spin * delta
		var out := push_out(l.pos, l.radius)
		if out != Vector2.ZERO:
			l.pos += out
			var n := out.normalized()
			var into := l.vel.dot(n)
			if into < 0.0:
				if -into > def.loose_break:
					_break(l)
					continue
				l.vel -= n * (into * (1.0 + def.loose_bounce))
	for i in awake.size():
		var a := awake[i]
		if not loose.has(a):
			continue
		# the ship
		var hit := _knock(ship.pos, ship.vel, ship_radius, def.weight, a)
		if hit.x != INF:
			ship.vel = hit
			if not loose.has(a):
				continue
		for j in range(i + 1, awake.size()):
			var b := awake[j]
			if absf(a.pos.x - b.pos.x) > a.radius + b.radius or not loose.has(b):
				continue
			var got := _knock(a.pos, a.vel, a.radius, a.weight, b)
			if got.x != INF:
				a.vel = got
	var left := PackedVector2Array()
	for at in canisters:
		if at.distance_to(ship.pos) < ship_radius + 26.0:
			ship.fuel = minf(ship.fuel + def.canister_fuel * def.fuel_max, def.fuel_max)
			scooped += 1
		else:
			left.append(at)
	canisters = left
	for burst in _bursts:
		burst["age"] = float(burst["age"]) + delta
	_bursts = _bursts.filter(func(b: Dictionary) -> bool: return float(b["age"]) < 0.6)
	queue_redraw()


## A ball (a place, a speed, a radius, a weight) against the loose rock `b`: if they touch
## and are closing, they part with their speed shared out by weight, `b` is changed in
## place (or broken open by a hard enough blow) and the ball's new speed is given back.
## Not touching: Vector2(INF, INF).
func _knock(pos: Vector2, vel: Vector2, radius: float, weight: float, b: Drifter) -> Vector2:
	var off := b.pos - pos
	var reach := radius + b.radius
	if off.length_squared() >= reach * reach:
		return Vector2(INF, INF)
	var far := off.length()
	var n := off / far if far > 0.0 else Vector2.RIGHT
	b.pos += n * (reach - far)                       # the lighter thing gives way
	var closing := (vel - b.vel).dot(n)
	if closing <= 0.0:
		return vel
	var j := (1.0 + def.loose_bounce) * closing / (1.0 / weight + 1.0 / b.weight)
	b.vel += n * (j / b.weight)
	b.spin += (vel - b.vel).cross(n) * 0.002
	if closing > def.loose_break:
		_break(b)
	return vel - n * (j / weight)


func _break(l: Drifter) -> void:
	loose.erase(l)
	broken += 1
	_bursts.append({"at": l.pos, "age": 0.0, "r": l.radius})


func _draw() -> void:
	var t := Game.t
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var half := get_viewport_rect().size / cam.zoom * 0.5 + Vector2(200.0, 200.0)
	var mid := cam.get_screen_center_position()
	var view := Rect2(mid - half, half * 2.0)
	var fill := t.color_bg.lerp(t.color_dim, 0.35)
	for rock in rocks:
		if not view.grow(rock.radius).has_point(rock.pos):
			continue
		draw_set_transform(rock.pos)
		draw_colored_polygon(rock.shape, fill)
		var edge := rock.shape.duplicate()
		edge.append(edge[0])
		draw_polyline(edge, t.color_line, line_px * 1.5)
	for l in loose:
		if not view.grow(l.radius).has_point(l.pos):
			continue
		draw_set_transform(l.pos, l.turn)
		draw_colored_polygon(l.shape, t.color_bg)
		var edge := l.shape.duplicate()
		edge.append(edge[0])
		draw_polyline(edge, t.color_common, line_px)
	draw_set_transform(Vector2.ZERO)
	for at in canisters:
		if not view.has_point(at):
			continue
		draw_rect(Rect2(at - Vector2(9.0, 15.0), Vector2(18.0, 30.0)), t.color_bg)
		draw_rect(Rect2(at - Vector2(9.0, 15.0), Vector2(18.0, 30.0)), t.color_astronaut, false, line_px)
		draw_line(at - Vector2(5.0, 0.0), at + Vector2(5.0, 0.0), t.color_astronaut, line_px)
		draw_line(at - Vector2(0.0, 5.0), at + Vector2(0.0, 5.0), t.color_astronaut, line_px)
	for burst in _bursts:
		var age := float(burst["age"]) / 0.6
		var at: Vector2 = burst["at"]
		for k in 8:
			var dir := Vector2.from_angle(TAU * k / 8.0 + at.x)
			draw_line(at + dir * float(burst["r"]) * (0.5 + age * 2.5), at + dir * float(burst["r"]) * (0.9 + age * 3.2), Color(t.color_astronaut, 1.0 - age), line_px * 1.5)
	# the barrier: a wall of light round the field
	var wall := Color(t.color_epic, 0.55)
	draw_rect(Rect2(Vector2.ZERO, Vector2(field, field)), wall, false, line_px * 3.0)
	draw_rect(Rect2(Vector2(BARRIER_PX, BARRIER_PX), Vector2(field - BARRIER_PX * 2.0, field - BARRIER_PX * 2.0)), wall, false, line_px)
	var step_px := 96.0
	var k0 := floori(view.position.x / step_px)
	for k in range(k0, k0 + ceili(view.size.x / step_px) + 2):
		var x := clampf(k * step_px, 0.0, field)
		if view.position.y < BARRIER_PX:
			draw_line(Vector2(x, 0.0), Vector2(minf(x + BARRIER_PX, field), BARRIER_PX), wall, line_px)
		if view.end.y > field - BARRIER_PX:
			draw_line(Vector2(x, field), Vector2(minf(x + BARRIER_PX, field), field - BARRIER_PX), wall, line_px)
	k0 = floori(view.position.y / step_px)
	for k in range(k0, k0 + ceili(view.size.y / step_px) + 2):
		var y := clampf(k * step_px, 0.0, field)
		if view.position.x < BARRIER_PX:
			draw_line(Vector2(0.0, y), Vector2(BARRIER_PX, minf(y + BARRIER_PX, field)), wall, line_px)
		if view.end.x > field - BARRIER_PX:
			draw_line(Vector2(field, y), Vector2(field - BARRIER_PX, minf(y + BARRIER_PX, field)), wall, line_px)
