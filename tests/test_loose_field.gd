extends "res://tests/suite.gd"
## What moves in space (LooseField; tech spec M6 section 5b and step 7).

const DT := 1.0 / 60.0
const FIELD := Vector2(8000.0, 8000.0)
const BARRIER := 48.0

var _solid := {}


func _is_solid(cell: Vector2i) -> bool:
	return _solid.has(cell)


func _def() -> SpaceFlightDef:
	var d := (load("res://data/flight/space.tres") as SpaceFlightDef).duplicate() as SpaceFlightDef
	d.weight = 34.0
	return d


func _step(f: LooseField, d: SpaceFlightDef, ship: SpaceState, ticks: int = 1) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in ticks:
		ship.pos += ship.vel * DT
		all.append_array(f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER))
	return all


func test_a_knock_shares_speed_by_weight() -> void:
	var d := _def()
	for radius: float in [36.9, 20.0, 60.0]:         # a rock of the ship's own weight (34), a light one, a heavy one
		var f := LooseField.new()
		var rock := f.add(LooseField.Kind.CRATE, Vector2(4000.0 + 60.0 + radius - 1.0, 4000.0), radius)      # (a crate's kind is not taken as a rock is knocked: so make it a rock that cannot break)
		rock.kind = LooseField.Kind.ROCK
		d.loose_chip = 100000.0                      # no breaking in this test: the knock alone
		d.loose_break = 100000.0
		var ship := SpaceModel.at_rest(d, Vector2(4000.0, 4000.0))
		ship.vel = Vector2(200.0, 0.0)
		var before := d.weight * ship.vel.x
		f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
		near(d.weight * ship.vel.x + rock.weight * rock.vel.x, before, 0.01, "a rock of weight %.0f: what the ship lost the rock gained" % rock.weight)
		check(rock.vel.x > 0.0 and ship.vel.x < 200.0, "it is knocked away and the ship slowed")
		if is_equal_approx(radius, 36.9):
			near(rock.vel.x, 160.0, 2.0, "its own weight, a springy knock (0.6): the rock leaves at four fifths of the ship's speed")
			near(ship.vel.x, 40.0, 2.0, "and the ship keeps a fifth")
		elif radius < 30.0:
			check(ship.vel.x > 120.0, "a light rock hardly slows it (%.0f px/s left)" % ship.vel.x)
		else:
			check(ship.vel.x < 0.0, "a heavy rock throws the ship back (%.0f px/s)" % ship.vel.x)


func test_a_hard_blow_breaks_a_rock_into_pieces_that_fly_on() -> void:
	var d := _def()
	var f := LooseField.new()
	var rock := f.add(LooseField.Kind.ROCK, Vector2(4000.0 + 60.0 + 39.0, 4000.0), 40.0)
	var ship := SpaceModel.at_rest(d, Vector2(4000.0, 4000.0))
	ship.vel = Vector2(520.0, 0.0)
	var events := f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
	eq(events.size(), 1, "one thing happened")
	eq(String(events[0]["what"]), "break", "flat out into a loose rock: it breaks")
	check(not f.items.has(rock), "the rock itself is no more")
	check(f.items.size() >= 2 and f.items.size() <= 4, "in its place two to four pieces (%d)" % f.items.size())
	var area := 0.0
	for p in f.items:
		eq(p.kind, int(LooseField.Kind.ROCK), "each a rock")
		check(p.radius < 40.0 and p.radius >= d.loose_least, "smaller than it was, and still a rock (%.0f px)" % p.radius)
		check(p.vel.x > 100.0, "flying on the way the blow went (%s)" % p.vel)
		eq(p.id, -1, "a piece is not one of the seed's")
		area += p.radius * p.radius
	check(area <= 40.0 * 40.0 * 1.2 and area >= 40.0 * 40.0 * 0.6, "about as much rock as there was (%.0f%%)" % (area / 16.0))
	var ys := {}
	for p in f.items:
		ys[signf(p.vel.y)] = true
	check(ys.size() >= 2, "they fly apart: some to one side, some to the other")
	# a piece struck again breaks again, down to ore and ice to pick up
	var rounds := 0
	var bits := 0
	while rounds < 8:
		rounds += 1
		var rocks: Array[LooseField.Thing] = []
		for p in f.items:
			if p.breakable():
				rocks.append(p)
		if rocks.is_empty():
			break
		for p in rocks:
			f._blow(p, Vector2.RIGHT, 500.0, d, f.items, [] as Array[Dictionary])
		f.items = f.items.filter(func(p: LooseField.Thing) -> bool: return p.radius > 0.0)
	for p in f.items:
		check(LooseField.RESOURCE.has(p.kind), "struck again and again, nothing is left but ore and ice (kind %d)" % p.kind)
		bits += 1
	check(rounds < 8 and bits >= 4, "after %d more blows: %d bits to pick up" % [rounds, bits])


func test_a_lighter_blow_knocks_a_chip_off() -> void:
	var d := _def()
	var f := LooseField.new()
	var rock := f.add(LooseField.Kind.ROCK, Vector2(4000.0 + 60.0 + 39.0, 4000.0), 40.0)
	var ship := SpaceModel.at_rest(d, Vector2(4000.0, 4000.0))
	ship.vel = Vector2(230.0, 0.0)
	var events := f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
	eq(String(events[0]["what"]), "chip", "a blow between the two speeds: a chip")
	check(f.items.has(rock) and rock.radius < 40.0 and rock.radius > 34.0, "the rock goes on whole, a little smaller (%.1f px)" % rock.radius)
	check(rock.vel.x > 100.0, "knocked away")
	check(f.items.size() >= 2 and f.items.size() <= 5, "with a chip or two beside it, or the bits of them (%d things)" % f.items.size())
	# and a gentle one does nothing but push it
	var g := LooseField.new()
	var soft := g.add(LooseField.Kind.ROCK, Vector2(4000.0 + 60.0 + 39.0, 4000.0), 40.0)
	ship = SpaceModel.at_rest(d, Vector2(4000.0, 4000.0))
	ship.vel = Vector2(90.0, 0.0)
	eq(g.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER).size(), 0, "a gentle push breaks nothing")
	check(g.items.size() == 1 and soft.radius == 40.0 and soft.vel.x > 0.0, "it only moves")


func test_a_rock_bounces_off_the_tiles_and_is_never_inside_them() -> void:
	var d := _def()
	_solid.clear()
	for y in range(200, 300):
		for x in range(300, 320):
			_solid[Vector2i(x, y)] = true
	var f := LooseField.new()
	var rock := f.add(LooseField.Kind.ROCK, Vector2(4600.0, 4000.0), 30.0, Vector2(120.0, 0.0))      # toward the wall's face at x = 4800, slowly
	var ship := SpaceModel.at_rest(d, Vector2(4500.0, 3000.0))                                        # near, so it is alive; not in the way
	var deepest := 0.0
	var turned := false
	for i in 300:
		f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
		deepest = maxf(deepest, rock.pos.x + rock.radius - 4800.0)
		turned = turned or rock.vel.x < 0.0
	check(deepest <= 0.01, "it is never inside the wall (%.2f px)" % deepest)
	check(turned and rock.vel.x < -50.0, "and comes off it (%.0f px/s)" % rock.vel.x)
	eq(f.items.size(), 1, "a slow one does not break")
	# a fast one breaks on the wall, and its pieces are not in it either
	var fast := f.add(LooseField.Kind.ROCK, Vector2(4600.0, 3800.0), 30.0, Vector2(600.0, 0.0))
	for i in 40:
		f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
	check(not f.items.has(fast) and f.items.size() >= 3, "flung at the wall it breaks on it (%d things now)" % f.items.size())
	for p in f.items:
		check(SpaceBump.push_out(p.pos, p.radius - 0.5, _is_solid, FIELD, BARRIER) == Vector2.ZERO, "no piece is inside the wall")
	# the barrier holds them too
	var edge := f.add(LooseField.Kind.CRATE, Vector2(BARRIER + 40.0, 3000.0), 16.0, Vector2(-200.0, 0.0))
	ship.pos = Vector2(600.0, 3000.0 - 400.0)
	for i in 60:
		f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
	check(edge.pos.x >= BARRIER + 16.0 - 0.01 and edge.vel.x > 0.0, "the barrier turns a crate back")
	_solid.clear()


func test_bits_crates_and_canisters_are_taken() -> void:
	var d := _def()
	var f := LooseField.new()
	f.add(LooseField.Kind.ORE, Vector2(4000.0 + 60.0 + d.scoop_reach, 4000.0), LooseField.BIT_PX)
	f.add(LooseField.Kind.ICE, Vector2(4000.0, 4000.0 + 60.0 + d.scoop_reach + 40.0), LooseField.BIT_PX)       # just out of reach
	var can := f.add(LooseField.Kind.CANISTER, Vector2(4000.0 - 70.0, 4000.0), LooseField.CANISTER_PX)
	can.id = LooseField.CANISTER_ID + 3
	var ship := SpaceModel.at_rest(d, Vector2(4000.0, 4000.0))
	var events := f.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
	var kinds := []
	for e in events:
		eq(String(e["what"]), "take", "what happens to them is being taken")
		kinds.append(int(e["kind"]))
	kinds.sort()
	eq(kinds, [int(LooseField.Kind.CANISTER), int(LooseField.Kind.ORE)], "the bit and the canister within reach are taken")
	eq(f.items.size(), 1, "the one out of reach is not")
	eq(f.gone, [LooseField.CANISTER_ID + 3] as Array[int], "a canister of the seed's is remembered as gone; a bit is nobody's")
	eq(ship.vel, Vector2.ZERO, "taking them does not knock the ship")
	# a bit thrown comes nearly to rest by itself: it is there to be caught
	var g := LooseField.new()
	var bit := g.add(LooseField.Kind.ICE, Vector2(4000.0, 4400.0), LooseField.BIT_PX, Vector2(500.0, 0.0))
	for i in 240:
		g.step(DT, d, ship, 60.0, _is_solid, Callable(), FIELD, BARRIER)
	check(bit.vel.length() < 10.0 and bit.pos.x - 4000.0 < 450.0, "a bit thrown at 500 px/s has nearly stopped within 450 px (%.0f px, %.1f px/s)" % [bit.pos.x - 4000.0, bit.vel.length()])


func test_from_the_seed_the_same_ones_and_only_the_near_are_alive() -> void:
	var p := load("res://data/planets/space.tres") as PlanetDef
	var field := SpaceField.for_world(p, 1)
	var a := LooseField.from_field(field)
	var b := LooseField.from_field(field)
	eq(a.items.size(), field.loose.size() + field.canisters.size(), "every loose thing and canister of the seed (%d)" % a.items.size())
	var same := true
	var kinds := {}
	for i in a.items.size():
		same = same and a.items[i].pos == b.items[i].pos and a.items[i].vel == b.items[i].vel and a.items[i].kind == b.items[i].kind and a.items[i].salt == b.items[i].salt and a.items[i].id == b.items[i].id
		kinds[a.items[i].kind] = int(kinds.get(a.items[i].kind, 0)) + 1
	check(same, "made twice from the seed, they are the same")
	check(int(kinds.get(LooseField.Kind.ROCK, 0)) > 300 and int(kinds.get(LooseField.Kind.DEBRIS, 0)) > 60 and int(kinds.get(LooseField.Kind.CRATE, 0)) > 20 and int(kinds.get(LooseField.Kind.CANISTER, 0)) == field.canisters.size(),
		"rocks, debris, crates and canisters among them (%s)" % [kinds])
	var graveyard := 0
	var graveyard_debris := 0
	for d in field.loose:
		if field.def.cells[d.zone].look.id == &"ship_graveyard":
			graveyard += 1
			graveyard_debris += 1 if d.kind == LooseField.Kind.DEBRIS else 0
	check(graveyard_debris >= 25 and graveyard_debris * 3 > int(kinds.get(LooseField.Kind.DEBRIS, 0)) / 3, "SHIP GRAVEYARD has debris in plenty (%d of its %d loose things; %d in the field)" % [graveyard_debris, graveyard, int(kinds.get(LooseField.Kind.DEBRIS, 0))])
	# those gone stay gone
	var gone: Array[int] = [a.items[0].id, LooseField.CANISTER_ID]
	var c := LooseField.from_field(field, gone)
	check(is_same(c.gone, gone), "and the list of those gone is the one it was given: a save holds it")
	eq(c.items.size(), a.items.size() - 2, "made again with two of them gone, they are not there")
	# only what is near the ship moves
	var d := _def()
	var ship := SpaceModel.at_rest(d, a.items[5].pos + Vector2(300.0, 300.0))
	var far: LooseField.Thing
	for it in a.items:
		if it.vel != Vector2.ZERO and it.pos.distance_to(ship.pos) > LooseField.ALIVE_PX * 3.0:
			far = it
			break
	var far_at := far.pos
	var near_at := a.items[5].pos
	for i in 60:
		a.step(DT, d, ship, 60.0, _is_solid, Callable(), Vector2(field.size) * 16.0, BARRIER)
	eq(far.pos, far_at, "one far from the ship waits where it is")
	check(a.items[5].vel == Vector2.ZERO or a.items[5].pos != near_at, "one near it drifts")
