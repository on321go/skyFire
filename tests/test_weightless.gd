extends "res://tests/suite.gd"
## What has no weight (Weightless; tech spec M6 section 8 and step 9): the suit in space,
## a pickup thrown out where nothing falls, the pull back to the hatch; and the suit among
## the loose things (LooseField.suit; section 5b).

const DT := 1.0 / 60.0
const TILE := float(WorldCoords.TILE_PX)

var _solid := {}


func _is_solid(cell: Vector2i) -> bool:
	return _solid.has(cell)


func _def() -> SpaceFlightDef:
	return (load("res://data/flight/space.tres") as SpaceFlightDef).duplicate() as SpaceFlightDef


## Flies a suit for `ticks` with the stick held at `stick`; returns [where, how fast].
func _fly(pos: Vector2, vel: Vector2, stick: Vector2, ticks: int, d: SpaceFlightDef, top: float = 130.0) -> Array:
	for i in ticks:
		vel = Weightless.suit_vel(vel, stick, top, d.suit_accel, d.suit_brake, DT)
		pos += vel * DT
	return [pos, vel]


func test_the_suit_flies_where_the_stick_points() -> void:
	var d := _def()
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1.0, 1.0).normalized(), Vector2(-0.6, 0.8)]:
		var got := _fly(Vector2.ZERO, Vector2.ZERO, way, 60, d)
		var vel: Vector2 = got[1]
		near(vel.length(), 130.0, 0.01, "a second of the stick pushed home %s: the jetpack's own speed" % way)
		near(vel.normalized().dot(way), 1.0, 0.0001, "and the way the stick points, down as well as up")
	var half: Vector2 = _fly(Vector2.ZERO, Vector2.ZERO, Vector2(0.5, 0.0), 60, d)[1]
	near(half.x, 65.0, 0.01, "half the stick is half the speed")
	var over: Vector2 = _fly(Vector2.ZERO, Vector2.ZERO, Vector2(1.0, 1.0), 60, d)[1]
	near(over.length(), 130.0, 0.01, "two keys held at once are no faster than one")
	var fast: Vector2 = _fly(Vector2.ZERO, Vector2.ZERO, Vector2.RIGHT, 60, d, 195.0)[1]
	near(fast.x, 195.0, 0.01, "a better jetpack is a faster suit")


func test_the_suit_stops_when_the_stick_is_let_go() -> void:
	var d := _def()
	var pos := Vector2.ZERO
	var vel := Vector2(0.0, -130.0)
	var ticks := 0
	while vel != Vector2.ZERO and ticks < 600:
		vel = Weightless.suit_vel(vel, Vector2.ZERO, 130.0, d.suit_accel, d.suit_brake, DT)
		pos += vel * DT
		ticks += 1
	check(ticks * DT <= 0.35, "from full speed it is at rest in a third of a second (%.2f s)" % (ticks * DT))
	check(pos.length() <= 1.2 * TILE, "within a tile and a bit (%.1f px)" % pos.length())
	eq(Weightless.suit_vel(Vector2.ZERO, Vector2.ZERO, 130.0, d.suit_accel, d.suit_brake, DT), Vector2.ZERO, "and at rest it stays: nothing falls")
	# a turn-about: flying right, the stick thrown left
	var got := _fly(Vector2.ZERO, Vector2(130.0, 0.0), Vector2.LEFT, 30, d)
	near((got[1] as Vector2).x, -130.0, 0.01, "the stick thrown the other way: going that way at full speed inside half a second")


func test_a_thrown_pickup_comes_to_rest() -> void:
	var d := _def()
	_solid.clear()
	for way: Vector2 in [Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2(-1.0, 1.0).normalized()]:
		var pos := Vector2(800.0, 800.0)
		var vel := way * d.pickup_throw
		var rest := false
		var ticks := 0
		while not rest and ticks < 600:
			var now := Weightless.drift(pos, vel, 3.0, d.pickup_drag, 0.3, DT, _is_solid)
			pos = now[0]
			vel = now[1]
			rest = now[2]
			ticks += 1
		check(rest and vel == Vector2.ZERO, "thrown %s it comes to rest" % way)
		check(ticks * DT < 1.5, "in under a second and a half (%.2f s)" % (ticks * DT))
		var went := pos.distance_to(Vector2(800.0, 800.0))
		check(went > 0.5 * TILE and went < 1.5 * TILE, "about a tile from where it was thrown (%.1f px): within reach of whoever cut it out" % went)
		near((pos - Vector2(800.0, 800.0)).normalized().dot(way), 1.0, 0.0001, "straight the way it was thrown: nothing pulls it down")
	var still := Weightless.drift(Vector2(800.0, 800.0), Vector2.ZERO, 3.0, d.pickup_drag, 0.3, DT, _is_solid)
	check(still[2] and still[0] == Vector2(800.0, 800.0), "one at rest that is woken stays where it is")


func test_a_thrown_pickup_comes_off_rock() -> void:
	var d := _def()
	_solid.clear()
	for y in range(40, 61):                          # a wall two tiles to the right, a floor two tiles under
		_solid[Vector2i(52, y)] = true
	for x in range(40, 61):
		_solid[Vector2i(x, 52)] = true
	var from := Vector2(50.5, 50.5) * TILE
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2(1.0, 1.0).normalized()]:
		var pos := from
		var vel := way * d.pickup_throw * 2.0
		var rest := false
		var inside := 0
		var turned := false
		for i in 600:
			var now := Weightless.drift(pos, vel, 3.0, d.pickup_drag, 0.3, DT, _is_solid)
			pos = now[0]
			vel = now[1]
			rest = now[2]
			turned = turned or vel.dot(way) < 0.0
			if _is_solid(WorldCoords.px_to_cell(pos)):
				inside += 1
			if rest:
				break
		check(rest, "thrown %s at the rock it still comes to rest" % way)
		eq(inside, 0, "and is never in a tile")
		check(turned, "it came off the rock")
		check(pos.x < 52.0 * TILE and pos.y < 52.0 * TILE, "and lies on the side it was thrown from")


func test_the_place_at_the_hatch() -> void:
	_solid.clear()
	var half := Vector2(6.0, 11.0)
	var spots := PackedVector2Array([Vector2(808.0, 808.0), Vector2(600.0, 808.0), Vector2(700.0, 900.0)])
	eq(Weightless.clear_spot(spots, half, _is_solid), spots[0], "with nothing about: the first side")
	_solid[Vector2i(50, 51)] = true                  # a tile his feet would be in
	check(not Weightless.box_clear(spots[0], half, _is_solid), "a tile in the box: not clear")
	eq(Weightless.clear_spot(spots, half, _is_solid), spots[1], "rock on that side: the other")
	_solid[WorldCoords.px_to_cell(spots[1])] = true
	eq(Weightless.clear_spot(spots, half, _is_solid), spots[2], "both sides in rock: off the tail")
	_solid[WorldCoords.px_to_cell(spots[2])] = true
	eq(Weightless.clear_spot(spots, half, _is_solid), spots[0], "nowhere clear: the first, as it is")


func test_the_pull_back_to_the_hatch() -> void:
	var d := _def()
	var hatch := Vector2(5000.0, 5000.0)
	var haul := Weightless.Haul.new()
	check(not haul.call_out(hatch + Vector2(d.hatch_reach - 1.0, 0.0), hatch, d.hatch_reach), "out of energy at the hatch: left where he is")
	check(not haul.call_out(Vector2.ZERO, Vector2.INF, d.hatch_reach), "no ship to be fetched to: nothing comes")
	check(not haul.active(), "(nothing is under way)")
	for from: Vector2 in [hatch + Vector2(1500.0, -900.0), hatch + Vector2(-3000.0, 40.0), hatch + Vector2(0.0, 90.0)]:
		haul = Weightless.Haul.new()
		var pos := from
		var vel := Vector2(130.0, 0.0)               # he was flying when the suit ran dry
		check(haul.call_out(pos, hatch, d.hatch_reach), "out of energy %.0f px from the hatch: the drones set out" % from.distance_to(hatch))
		check(not haul.call_out(pos, hatch, d.hatch_reach), "(once)")
		eq(haul.state, Weightless.Haul.COMING, "they are coming")
		eq(haul.drones, hatch, "from the hatch")
		var waited := 0
		while haul.state == Weightless.Haul.COMING and waited < 3600:
			vel = haul.step(pos, vel, hatch, d.haul_speed, d.suit_brake, DT)
			pos += vel * DT
			waited += 1
		eq(haul.state, Weightless.Haul.CARRYING, "they have hold of him")
		check(pos.distance_to(from) < 1.5 * TILE, "he drifted no further than it takes to stop (%.0f px on)" % pos.distance_to(from))
		var held_still := vel == Vector2.ZERO        # (from close by they have him before he has stopped)
		check(held_still or from.distance_to(hatch) < 200.0, "and from far off he was at rest before they reached him")
		check(waited * DT <= from.distance_to(hatch) / (d.haul_speed * Weightless.HAUL_OUT) + 0.5, "they came out twice as fast as they carry (%.1f s)" % (waited * DT))
		var fastest := 0.0
		var off_line := 0.0
		var carried := 0
		var start := pos
		while haul.active() and carried < 3600:
			vel = haul.step(pos, vel, hatch, d.haul_speed, d.suit_brake, DT)
			pos += vel * DT
			fastest = maxf(fastest, vel.length())
			off_line = maxf(off_line, absf((pos - start).cross((hatch - start).normalized())))
			carried += 1
		check(not haul.active(), "and he is set down")
		eq(vel, Vector2.ZERO, "at rest")
		check(pos.distance_to(hatch) <= 1.0, "at the hatch (%.2f px off)" % pos.distance_to(hatch))
		check(fastest <= d.haul_speed + 0.01, "never faster than the drones carry (%.0f px/s)" % fastest)
		check(off_line < (1.0 if held_still else 16.0), "in a straight line (%.2f px off it)" % off_line)
		check(carried * DT <= start.distance_to(hatch) / d.haul_speed + 1.5, "in the time the distance takes and a little (%.1f s for %.0f px)" % [carried * DT, start.distance_to(hatch)])


func _suit(f: LooseField, d: SpaceFlightDef, body: SpaceState, takes: Callable, ticks: int = 1) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in ticks:
		body.pos += body.vel * DT
		all.append_array(f.suit(body, 8.0, d.suit_weight, d.suit_scoop, d, takes))
		for it in f.items:
			it.pos += it.vel * DT
	return all


func test_the_suit_among_the_loose_things() -> void:
	var d := _def()
	var yes := func(_kind: int, _salt: int) -> bool: return true
	# a small rock is shoved aside and he goes on; a big one stops him and hardly moves
	for radius: float in [6.0, 40.0]:
		var f := LooseField.new()
		var rock := f.add(LooseField.Kind.ROCK, Vector2(4000.0 + 8.0 + radius - 1.0, 4000.0), radius)
		var body := SpaceState.new()
		body.pos = Vector2(4000.0, 4000.0)
		body.vel = Vector2(130.0, 0.0)
		var before := d.suit_weight * body.vel.x
		var events := _suit(f, d, body, yes)
		near(d.suit_weight * body.vel.x + rock.weight * rock.vel.x, before, 0.01, "a knock keeps what there was of weight times speed (a rock of %.0f px)" % radius)
		check(body.pos.distance_to(rock.pos) >= 8.0 + radius - 0.01, "and they no longer overlap")
		eq(events.size(), 0, "at his speed nothing breaks")
		if radius < 10.0:
			check(rock.vel.x > 130.0 and body.vel.x > 0.0, "a small one (weight %.1f to his %.1f) is sent on ahead (%.0f px/s) and he still goes forward (%.0f)" % [rock.weight, d.suit_weight, rock.vel.x, body.vel.x])
		else:
			check(body.vel.x < 0.0 and rock.vel.x < 30.0, "a big one (weight %.0f) throws him back (%.0f px/s) and barely moves (%.0f)" % [rock.weight, body.vel.x, rock.vel.x])
	# a rock that comes at him: he is the one sent flying
	var f2 := LooseField.new()
	var big := f2.add(LooseField.Kind.ROCK, Vector2(4047.0, 4000.0), 40.0, Vector2(-200.0, 0.0))
	var him := SpaceState.new()
	him.pos = Vector2(4000.0, 4000.0)
	_suit(f2, d, him, yes)
	check(him.vel.x < -200.0 and big.vel.x < -150.0, "a big rock that strikes him at rest shoves him off (%.0f px/s) and flies on (%.0f)" % [him.vel.x, big.vel.x])
	# what he floats into goes into the pack, if there is room; a canister is the ship's
	var f3 := LooseField.new()
	var seen: Array[int] = []
	var room := func(kind: int, _salt: int) -> bool:
		seen.append(kind)
		return kind != LooseField.Kind.ICE
	f3.add(LooseField.Kind.ORE, Vector2(4020.0, 4000.0), LooseField.BIT_PX)
	f3.add(LooseField.Kind.ICE, Vector2(4000.0, 4020.0), LooseField.BIT_PX)
	f3.add(LooseField.Kind.CRATE, Vector2(3970.0, 4000.0), LooseField.CRATE_PX).id = 7
	f3.add(LooseField.Kind.CANISTER, Vector2(4000.0, 3975.0), LooseField.CANISTER_PX)
	f3.add(LooseField.Kind.ORE, Vector2(4100.0, 4000.0), LooseField.BIT_PX)
	var at := SpaceState.new()
	at.pos = Vector2(4000.0, 4000.0)
	var took := _suit(f3, d, at, room)
	var kinds: Array[int] = []
	for e in took:
		eq(String(e["what"]), "take", "floating into things only takes them")
		kinds.append(int(e["kind"]))
	kinds.sort()
	eq(kinds, [LooseField.Kind.CRATE, LooseField.Kind.ORE] as Array[int], "the bit of ore and the crate within reach are taken")
	check(not seen.has(LooseField.Kind.CANISTER), "a canister is not his to take: it is the ship's")
	eq(f3.items.size(), 3, "the ice his pack has no room for, the canister and the bit out of reach are still there")
	check(f3.gone.has(7), "and the crate of the seed's is gone from the game")
	eq(at.vel, Vector2.ZERO, "none of it shoves him")


func test_things_are_alive_round_the_suit() -> void:
	var d := _def()
	d.weight = 34.0
	var f := LooseField.new()
	f.alive_px = 1400.0
	var by_ship := f.add(LooseField.Kind.ROCK, Vector2(1000.0, 1000.0), 20.0, Vector2(50.0, 0.0))
	var by_suit := f.add(LooseField.Kind.ROCK, Vector2(6000.0, 6000.0), 20.0, Vector2(50.0, 0.0))
	var by_none := f.add(LooseField.Kind.ROCK, Vector2(6000.0, 1000.0), 20.0, Vector2(50.0, 0.0))
	var ship := SpaceModel.at_rest(d, Vector2(1300.0, 1300.0))
	f.second = Vector2(6200.0, 6100.0)
	for i in 60:
		f.step(DT, d, ship, 60.0, _is_solid, Callable(), Vector2(8000.0, 8000.0), 48.0)
	check(by_ship.pos.x > 1040.0, "a rock by the ship drifts")
	check(by_suit.pos.x > 6040.0, "and one by the suit, far from the ship")
	eq(by_none.pos, Vector2(6000.0, 1000.0), "one near neither waits")
	f.second = Vector2.INF
	var was := by_suit.pos
	f.step(DT, d, ship, 60.0, _is_solid, Callable(), Vector2(8000.0, 8000.0), 48.0)
	eq(by_suit.pos, was, "back in the ship: only the ship's are alive")
