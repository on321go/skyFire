class_name LooseField extends RefCounted
## Everything in space that moves and is not tiles (tech spec M6 section 5b): drifting
## rocks, debris off the junk and the derelicts, crates, fuel canisters, and the bits of
## ore and ice a broken rock leaves. Data and rules, no drawing (space/loose.gd draws it).
##
## - **They have inertia.** A ship knocks them away and is slowed by the heavy ones (speed
##   is shared out by weight); they strike one another; they bounce off the tiles of space
##   and off the barrier. Nothing slows them but a faint drag.
## - **A blow breaks pieces off; it does not make a rock vanish** (Joey, 2026-11-29: "I
##   would love them to break apart and smaller pieces move around and crash into stuff,
##   or small chunks break off but the majority of the asteroid moves away from the ship
##   like a ricochet"). Harder than `loose_break`: it splits into two to four smaller rocks
##   that fly apart with the blow's speed, each able to be struck and split again, down to
##   `loose_least`, where a piece is ore or ice to pick up. Harder than `loose_chip`: a
##   chip or two is knocked off and the rest goes on whole. Debris breaks the same way.
## - **A bit, a crate or a canister is taken** by a ship that flies into it.
## - **Only what is near is alive:** within `alive_px` of the ship (ALIVE_PX at most). The rest waits.
## - **Kept:** where things have drifted to, for as long as this object is; `gone` (the
##   ids of those from the seed that were broken or taken) is all a save needs.

enum Kind { ROCK, DEBRIS, CRATE, CANISTER, ORE, ICE, CRYSTAL }
const TAKEN: Array[int] = [Kind.CRATE, Kind.CANISTER, Kind.ORE, Kind.ICE, Kind.CRYSTAL]      # what a ship takes by flying into it
## A bit's kind as the game's resource (Pack.RESOURCES).
const RESOURCE: Dictionary[int, StringName] = {Kind.ORE: &"ore", Kind.ICE: &"ice", Kind.CRYSTAL: &"crystal"}
const ALIVE_PX := 3200.0
const CANISTER_ID := 100000       # a canister's id is this and its place in SpaceField.canisters
const SLOW := 30.0                # px/s: slower than this a thing only drifts
const PAIR_PX := 128.0            # the side of a square of the grid that finds which two are touching: more than any two radii together
const BIT_PX := 6.0               # a bit's radius
const CRATE_PX := 16.0
const CANISTER_PX := 15.0


class Thing extends RefCounted:
	var id: int = -1              # its place in the seed's list (SpaceField.loose; a canister: CANISTER_ID and on); -1: a piece of something broken
	var kind: int = Kind.ROCK
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var turn: float = 0.0
	var spin: float = 0.0
	var radius: float = 0.0
	var weight: float = 0.0
	var salt: int = 0             # its own roll: its outline, and how it breaks
	var shape := PackedVector2Array()      # its outline, for whoever draws it (not this file's)

	func breakable() -> bool:
		return kind == Kind.ROCK or kind == Kind.DEBRIS


var items: Array[Thing] = []
var gone: Array[int] = []         # ids from the seed that have been broken or taken
## The ship's hull as balls of `ship_radius`: where each one's middle is from the ship's,
## in the world's axes. One at its middle unless whoever steps this says otherwise (the
## scene: three in a row along the hull, as SpaceBump.push_out_hull has it).
var hull := PackedVector2Array([Vector2.ZERO])
## How far from the ship, either way, a thing is alive. The scene sets it from its view
## (what shows and a margin: WIDE shows the most), so that close in fewer are stepped.
var alive_px: float = ALIVE_PX
## A second place round which things are alive: the suit, out of the ship (step 9).
## Vector2.INF: nobody is out.
var second := Vector2.INF
var _ticks: int = 0
var _least: float = 9.0           # SpaceFlightDef.loose_least, as the last step had it


## The loose things of a field as the seed has them, less those already `gone`.
## `gone_ids` is kept, not copied: whoever saves the game holds the same list.
static func from_field(field: SpaceField, gone_ids: Array[int] = []) -> LooseField:
	var out := LooseField.new()
	out.gone = gone_ids
	for i in field.loose.size():
		if out.gone.has(i):
			continue
		var d := field.loose[i]
		var it := Thing.new()
		it.id = i
		it.kind = d.kind
		it.pos = d.pos
		it.vel = d.vel
		it.spin = d.spin
		it.radius = d.radius
		it.weight = d.weight
		it.salt = d.salt
		out.items.append(it)
	for j in field.canisters.size():
		if out.gone.has(CANISTER_ID + j):
			continue
		out.add(Kind.CANISTER, field.canisters[j] * WorldCoords.TILE_PX, CANISTER_PX).id = CANISTER_ID + j
	return out


## One more, at rest (a piece of something broken; a test's).
func add(kind: int, pos: Vector2, radius: float, vel := Vector2.ZERO) -> Thing:
	var it := Thing.new()
	it.kind = kind
	it.pos = pos
	it.vel = vel
	it.radius = radius
	it.weight = radius * radius / 40.0
	it.salt = (hash(pos) ^ items.size() * 7919) & 0x7fffffff
	items.append(it)
	return it


## One tick. `ship`: its state, changed in place when something strikes it; `ship_radius`
## and `d.weight`: the ball and the weight it is struck as. `solid`: Callable(cell) -> bool,
## the tiles of space; `near_tiles`: Callable(Rect2i of tiles) -> bool, a cheap "is any
## body near here" asked before `solid` is (or an invalid Callable: always ask).
## Returns what happened, for whoever draws and counts:
##   { "what": "break" | "chip", "at", "n" (the way the blow went), "kind", "radius" }
##   { "what": "take", "at", "kind", "id" }
func step(dt: float, d: SpaceFlightDef, ship: SpaceState, ship_radius: float, solid: Callable, near_tiles: Callable, field_px: Vector2, barrier_px: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var awake: Array[Thing] = []
	_least = d.loose_least
	_ticks += 1
	var slow := exp(-d.loose_drag * dt)
	var slow_bit := exp(-d.bit_drag * dt)
	var born: Array[Thing] = []
	for it in items:
		if (absf(it.pos.x - ship.pos.x) > alive_px or absf(it.pos.y - ship.pos.y) > alive_px) \
				and (second == Vector2.INF or absf(it.pos.x - second.x) > alive_px or absf(it.pos.y - second.y) > alive_px):
			continue
		awake.append(it)
		if it.vel != Vector2.ZERO:
			it.vel *= slow_bit if RESOURCE.has(it.kind) else slow
			it.pos += it.vel * dt
		it.turn += it.spin * dt
		# the tiles of space and the barrier (one that only drifts is asked every other tick: it moves under a pixel in two)
		if it.vel.length_squared() < SLOW * SLOW and (_ticks + awake.size()) & 1 == 1:
			continue
		var reach := it.radius + 2.0
		var edge := it.pos.x < barrier_px + reach or it.pos.y < barrier_px + reach or it.pos.x > field_px.x - barrier_px - reach or it.pos.y > field_px.y - barrier_px - reach
		if not edge and near_tiles.is_valid():
			var c0 := WorldCoords.px_to_cell(it.pos - Vector2(reach, reach))
			var c1 := WorldCoords.px_to_cell(it.pos + Vector2(reach, reach))
			if not near_tiles.call(Rect2i(c0, c1 - c0 + Vector2i.ONE)):
				continue
		var out := SpaceBump.push_out(it.pos, it.radius, solid, field_px, barrier_px)
		if out == Vector2.ZERO:
			continue
		it.pos += out
		var n := out.normalized()
		var into := it.vel.dot(n)
		if into < 0.0:
			it.vel -= n * (into * (1.0 + d.loose_bounce))
			if it.breakable():
				_blow(it, n, -into, d, born, events)
	# the ship
	for it in awake:
		if it.radius <= 0.0:
			continue
		# the ball of the hull nearest it
		var ball := ship.pos + hull[0]
		for k in range(1, hull.size()):
			if it.pos.distance_squared_to(ship.pos + hull[k]) < it.pos.distance_squared_to(ball):
				ball = ship.pos + hull[k]
		if TAKEN.has(it.kind):
			if it.pos.distance_squared_to(ball) < (ship_radius + d.scoop_reach + it.radius) * (ship_radius + d.scoop_reach + it.radius):
				events.append({"what": "take", "at": it.pos, "kind": it.kind, "id": it.id, "salt": it.salt})
				_remove(it)
			continue
		var off := it.pos - ball
		var touch := ship_radius + it.radius
		if off.length_squared() >= touch * touch:
			continue
		var far := off.length()
		var n := off / far if far > 0.0 else Vector2.RIGHT
		it.pos += n * (touch - far)                  # the lighter thing gives way
		var closing := (ship.vel - it.vel).dot(n)
		if closing <= 0.0:
			continue
		var j := (1.0 + d.loose_bounce) * closing / (1.0 / d.weight + 1.0 / it.weight)
		it.vel += n * (j / it.weight)
		it.spin += (ship.vel - it.vel).cross(n) * 0.002
		ship.vel -= n * (j / d.weight)
		_blow(it, n, closing, d, born, events)
	# one another (rocks and debris; what is there to be taken only drifts)
	# (found by a grid of PAIR_PX squares: each is asked only about those in its own square and the eight round it)
	var grid: Dictionary[Vector2i, PackedInt32Array] = {}
	for i in awake.size():
		if awake[i].radius <= 0.0 or TAKEN.has(awake[i].kind):
			continue
		var sq := Vector2i((awake[i].pos / PAIR_PX).floor())
		if grid.has(sq):
			grid[sq].append(i)
		else:
			grid[sq] = PackedInt32Array([i])
	for i in awake.size():
		var a := awake[i]
		if a.radius <= 0.0 or TAKEN.has(a.kind):
			continue
		var sq := Vector2i((a.pos / PAIR_PX).floor())
		var beside := PackedInt32Array()
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var there: Variant = grid.get(sq + Vector2i(dx, dy))
				if there != null:
					beside.append_array(there)
		for k in beside:
			if k <= i:
				continue
			var b := awake[k]
			if b.radius <= 0.0 or absf(a.pos.x - b.pos.x) > a.radius + b.radius:
				continue
			var off := b.pos - a.pos
			var touch := a.radius + b.radius
			if off.length_squared() >= touch * touch:
				continue
			var far := off.length()
			var n := off / far if far > 0.0 else Vector2.RIGHT
			var share := a.weight / (a.weight + b.weight)
			a.pos -= n * (touch - far) * (1.0 - share)
			b.pos += n * (touch - far) * share
			var closing := (a.vel - b.vel).dot(n)
			if closing <= 0.0:
				continue
			var j := (1.0 + d.loose_bounce) * closing / (1.0 / a.weight + 1.0 / b.weight)
			a.vel -= n * (j / a.weight)
			b.vel += n * (j / b.weight)
			_blow(b, n, closing, d, born, events)
			_blow(a, -n, closing, d, born, events)
	if not born.is_empty() or events.size() > 0:
		items = items.filter(func(it: Thing) -> bool: return it.radius > 0.0)
		items.append_array(born)
	return events


## The suit among them (section 5b: "He can shove the small ones about; a big one shoves
## him"): a ball of `radius` px and `weight`, `body.pos` and `body.vel` changed in place.
## A rock or a piece of debris he touches is knocked by the ship's own rule (speed shared
## by weight), and the two give way to each other by weight, so a small one is pushed
## aside and a big one stops him. A bit of ore, ice or crystal, or a crate, within `reach`
## px of him is taken if `takes` says so (Callable(kind: int, salt: int) -> bool: is there
## room in his pack?); a canister is the ship's, and he floats through it.
## Returns what happened, as step does.
func suit(body: SpaceState, radius: float, weight: float, reach: float, d: SpaceFlightDef, takes: Callable) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var born: Array[Thing] = []
	var near := radius + reach + PAIR_PX
	for it in items:
		if it.radius <= 0.0 or absf(it.pos.x - body.pos.x) > near or absf(it.pos.y - body.pos.y) > near:
			continue
		var off := it.pos - body.pos
		if TAKEN.has(it.kind):
			var grab := radius + reach + it.radius
			if it.kind != Kind.CANISTER and off.length_squared() < grab * grab and takes.call(it.kind, it.salt):
				events.append({"what": "take", "at": it.pos, "kind": it.kind, "id": it.id, "salt": it.salt})
				_remove(it)
			continue
		var touch := radius + it.radius
		if off.length_squared() >= touch * touch:
			continue
		var far := off.length()
		var n := off / far if far > 0.0 else Vector2.RIGHT
		var share := weight / (weight + it.weight)
		it.pos += n * (touch - far) * share
		body.pos -= n * (touch - far) * (1.0 - share)
		var closing := (body.vel - it.vel).dot(n)
		if closing <= 0.0:
			continue
		var j := (1.0 + d.loose_bounce) * closing / (1.0 / weight + 1.0 / it.weight)
		it.vel += n * (j / it.weight)
		body.vel -= n * (j / weight)
		_blow(it, n, closing, d, born, events)
	if not born.is_empty() or events.size() > 0:
		items = items.filter(func(it: Thing) -> bool: return it.radius > 0.0)
		items.append_array(born)
	return events


func _remove(it: Thing) -> void:
	if it.id >= 0 and not gone.has(it.id):
		gone.append(it.id)
	it.radius = 0.0                                  # swept out at the end of the tick


## A blow of `speed` px/s along `n` has landed on `it` (its own speed is already what the
## blow made it). Hard enough, it breaks into pieces that fly on; less hard, it sheds a
## chip or two.
func _blow(it: Thing, n: Vector2, speed: float, d: SpaceFlightDef, born: Array[Thing], events: Array[Dictionary]) -> void:
	if it.radius <= 0.0 or not it.breakable() or speed < d.loose_chip:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = it.salt
	it.salt = rng.randi() & 0x7fffffff               # the next blow rolls afresh
	var side := n.orthogonal()
	if speed < d.loose_break:
		# a chip or two knocked off sideways; the rest goes on whole, a little smaller
		var chips := rng.randi_range(1, 2)
		for i in chips:
			var way := (side * (1.0 if (i + rng.randi()) % 2 == 0 else -1.0) + n * rng.randf_range(0.2, 0.9)).normalized()
			_piece(it, it.radius * rng.randf_range(0.3, 0.42), it.vel + way * speed * rng.randf_range(0.35, 0.7), way, rng, born)
		it.radius *= 0.92
		it.weight = it.radius * it.radius / 40.0
		it.shape = PackedVector2Array()
		events.append({"what": "chip", "at": it.pos, "n": n, "kind": it.kind, "radius": it.radius})
		return
	# broken: two to four pieces, about as much rock as there was, flying apart
	var pieces := rng.randi_range(2, 4)
	var each := it.radius / sqrt(float(pieces)) * 0.95
	for i in pieces:
		var across := lerpf(-1.0, 1.0, (i + 0.5) / pieces) + rng.randf_range(-0.15, 0.15)
		var way := (n * rng.randf_range(0.5, 1.0) + side * across).normalized()
		_piece(it, each * rng.randf_range(0.85, 1.12), it.vel + side * across * speed * 0.45 + way * speed * rng.randf_range(0.05, 0.25), way, rng, born)
	events.append({"what": "break", "at": it.pos, "n": n, "kind": it.kind, "radius": it.radius})
	_remove(it)


## A piece of `from`, of `radius`, flying at `vel`, set off its middle along `way`. Too
## small to be a rock, it is bits of what the rock held, to pick up.
func _piece(from: Thing, radius: float, vel: Vector2, way: Vector2, rng: RandomNumberGenerator, born: Array[Thing]) -> void:
	var at := from.pos + way * from.radius * 0.5
	if radius >= _least:
		var p := Thing.new()
		p.kind = from.kind
		p.pos = at
		p.vel = vel
		p.spin = rng.randf_range(-3.0, 3.0)
		p.radius = radius
		p.weight = radius * radius / 40.0
		p.salt = rng.randi() & 0x7fffffff
		born.append(p)
		return
	# what a rock holds: ore in three of five, ice in the rest; debris is scrap (ore, until the game has scrap) and now and then crystal
	for i in rng.randi_range(1, 2):
		var b := Thing.new()
		var roll := rng.randf()
		b.kind = (Kind.CRYSTAL if roll < 0.15 else Kind.ORE) if from.kind == Kind.DEBRIS else (Kind.ORE if roll < 0.6 else Kind.ICE)
		b.pos = at + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0))
		b.vel = vel * rng.randf_range(0.7, 1.1)
		b.spin = rng.randf_range(-4.0, 4.0)
		b.radius = BIT_PX
		b.weight = 1.0
		b.salt = rng.randi() & 0x7fffffff
		born.append(b)



