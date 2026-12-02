extends "res://tests/suite.gd"
## Space as it is made (tech spec M6 step 3): the grid of zones (SpaceDef, SpaceZones), the
## field's four rules and that a seed always gives the same field (SpaceField), and the
## generator's space branch (WorldGen).

const SEEDS: PackedInt32Array = [1, 2, 99]
const MANY_SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 99, 1234, 123456]      # for the rule that is a matter of chance
const AIR := WorldGen.Tile.AIR
## The grid as section 4 has it, north row first.
const NAMES: Array[String] = [
	"SPIRAL GALAXY", "THE BELT", "MANY MOONS",
	"SHIP GRAVEYARD", "HOME ORBIT", "BINARY STAR",
	"THE BELT", "SPIRAL GALAXY", "SHIP GRAVEYARD"]

## Space, seed 1: what is dug in space rests on this from M6 step 10 on. Changing it sets
## aside what was dug in space (a save's edits_space.bin; home is untouched): Joey is told first.
const SPACE_GEN := "dbffa528e71d"

var _p: PlanetDef = load("res://data/planets/space.tres")
var _fields := {}


func _field(world_seed: int) -> SpaceField:
	if not _fields.has(world_seed):
		_fields[world_seed] = SpaceField.for_world(_p, world_seed)
	return _fields[world_seed]


func test_the_space_world() -> void:
	var d := _p.space
	check(d != null, "space.tres carries a SpaceDef")
	eq(d.zone_tiles(), 1088, "a zone is 1,088 tiles a side")
	eq(d.grid(), Vector2i(3, 3), "three by three")
	eq(d.field_tiles(), Vector2i(3264, 3264), "so the field is 3,264 tiles a side")
	eq(_p.ring_tiles(), d.field_tiles().x + d.zone_tiles(), "the world's ring is a zone wider than the field: its wrap is never met")
	check(_p.depth_tiles() >= d.field_tiles().y, "and it is as deep as the field is tall")
	eq(_p.gravity, 0.0, "nothing falls")
	eq(_p.zone_count, 0, "it has no zones of a planet's sort")


func test_the_grid() -> void:
	var d := _p.space
	var side := float(d.zone_tiles())
	for row in 3:
		for col in 3:
			var z := d.zone_at(col, row)
			check(z >= 0, "there is a zone at column %d, row %d" % [col, row])
			eq(SpaceZones.title(d, z), NAMES[row * 3 + col], "column %d, row %d" % [col, row])
			eq(SpaceZones.of(d, Vector2(col + 0.5, row + 0.5) * side), z, "its middle is in it")
			eq(SpaceZones.middle(d, z), Vector2(col + 0.5, row + 0.5) * side, "and is its middle")
			eq(SpaceZones.of(d, Vector2(col * side, row * side)), z, "its first tile")
			eq(SpaceZones.of(d, Vector2((col + 1) * side - 1.0, (row + 1) * side - 1.0)), z, "and its last")
			for s in SpaceZones.STEPS.size():
				var other := SpaceZones.beside(d, z, s)
				if other >= 0:
					check(SpaceZones.look(d, other) != SpaceZones.look(d, z), "%s is not beside itself (column %d, row %d, side %d)" % [NAMES[row * 3 + col], col, row, s])
	eq(SpaceZones.of(d, Vector2(-1.0, 500.0)), -1, "west of the field is no zone")
	eq(SpaceZones.of(d, Vector2(500.0, 3264.0)), -1, "nor south of it")
	var looks := {}
	for c in d.cells:
		looks[c.look.id] = true
	eq(looks.size(), 6, "six looks on nine zones")
	var home := d.zone_of_planet(&"home")
	eq(d.cells[home].at, Vector2i(1, 1), "home is in the middle")
	eq(SpaceZones.title(d, home), "HOME ORBIT", "in HOME ORBIT")
	for s in SpaceZones.STEPS.size():
		check(not SpaceZones.barred(d, home, s), "with space on every side of it")
	var moon := d.zone_of_planet(&"moon")
	eq(d.cells[moon].at, Vector2i(2, 0), "the moon is in the north-east corner")
	check(SpaceZones.barred(d, moon, SpaceZones.Side.NORTH) and SpaceZones.barred(d, moon, SpaceZones.Side.EAST), "against the barrier on two sides")
	check(not SpaceZones.barred(d, moon, SpaceZones.Side.WEST) and not SpaceZones.barred(d, moon, SpaceZones.Side.SOUTH), "and open on the other two")


func test_the_fade_at_a_border() -> void:
	var d := _p.space
	var home := d.zone_of_planet(&"home")
	var mid := SpaceZones.middle(d, home)
	eq(SpaceZones.border_share(d, mid), 0.0, "no fade in a zone's middle")
	near(SpaceZones.border_share(d, Vector2(1088.0, mid.y)), 1.0, 0.001, "all of it on the border")
	near(SpaceZones.border_share(d, Vector2(1088.0 + 32.0, mid.y)), 0.5, 0.001, "half of it 32 tiles in")
	eq(SpaceZones.border_share(d, Vector2(1088.0 + 64.0, mid.y)), 0.0, "none from 64 tiles in")
	eq(SpaceZones.across(d, Vector2(1088.0 + 10.0, mid.y)), d.zone_at(0, 1), "west of home, fading toward the zone to the west")
	eq(SpaceZones.across(d, Vector2(mid.x, 2176.0 - 10.0)), d.zone_at(1, 2), "and south toward the one to the south")
	eq(SpaceZones.border_share(d, Vector2(2.0, 2.0)), 0.0, "no fade at the barrier: there is nothing to fade to")
	near(SpaceZones.border_share(d, Vector2(2.0, 1088.0 - 16.0)), 0.75, 0.001, "but the border along it still fades")


func test_backgrounds_fade_with_no_jump() -> void:
	var d := _p.space
	var home := d.zone_of_planet(&"home")
	var west := d.zone_at(0, 1)
	var y := SpaceZones.middle(d, home).y
	eq(SpaceZones.shares(d, SpaceZones.middle(d, home)), [[home, 1.0]], "in a zone's middle only its own background shows")
	eq(SpaceZones.shares(d, Vector2(1088.0 + 64.0, y)), [[home, 1.0]], "and from 64 tiles in")
	eq(SpaceZones.shares(d, Vector2(1088.0 + 32.0, y)), [[home, 1.0], [west, 0.5]], "32 tiles from the border the next one is half in")
	var east_of := SpaceZones.shares(d, Vector2(1088.0 + 0.001, y))
	var west_of := SpaceZones.shares(d, Vector2(1088.0 - 0.001, y))
	eq(east_of[0][0], home, "just east of the border: in home")
	eq(west_of[0][0], west, "just west: in the zone to the west")
	near(east_of[1][1], 1.0, 0.001, "and on both sides both are whole: nothing jumps on crossing")
	near(west_of[1][1], 1.0, 0.001, "(the other side)")
	eq(west_of[1][0], home, "(home, seen from the west)")
	eq(SpaceZones.shares(d, Vector2(2.0, y)).size(), 1, "nothing fades in from the barrier")
	eq(SpaceZones.shares(d, Vector2(1088.0 + 16.0, 1088.0 + 16.0)).size(), 3, "near a corner the two zones beside it both show")
	eq(SpaceZones.shares(d, Vector2(-5.0, y)), [], "and outside the field there is none")


func test_space_is_the_space_that_was() -> void:
	eq(WorldGen.fingerprint(_p, 1), SPACE_GEN, "space's fingerprint for seed 1 is what it was: nothing dug in space is set aside")


func test_the_same_seed_gives_the_same_field() -> void:
	var a := SpaceField.make(_p, 1)
	var b := SpaceField.make(_p, 1)
	print("      (space for seed 1 is made in %d ms: %d bodies, %d canisters, %d loose things; fingerprint %s)" % [a.made_ms, a.bodies.size(), a.canisters.size(), a.loose.size(), WorldGen.fingerprint(_p, 1)])
	check(a.bodies.size() > 500, "a field has bodies in it (%d)" % a.bodies.size())
	eq(a.signature(), b.signature(), "made twice, every body is the same")
	eq(a.signature_of_the_rest(), b.signature_of_the_rest(), "and the lanes, the canisters and the loose things")
	check(a.signature() != SpaceField.make(_p, 2).signature(), "another seed is another field")
	eq(WorldGen.fingerprint(_p, 1), WorldGen.fingerprint(_p, 1), "its fingerprint is the same every time")
	check(WorldGen.fingerprint(_p, 1) != WorldGen.fingerprint(_p, 2), "and another seed's is another")
	var chunk := WorldCoords.cell_to_chunk(Vector2i(a.bodies[0].mid.floor()))
	eq(WorldGen.gen_chunk(_p, 1, chunk), WorldGen.gen_chunk(_p, 1, chunk), "a chunk of it too")


func test_every_look_gets_what_it_asks_for() -> void:
	var d := _p.space
	for world_seed in SEEDS:
		var f := _field(world_seed)
		for z in d.cells.size():
			for k: int in [SpaceField.Kind.GIANT, SpaceField.Kind.DERELICT, SpaceField.Kind.PIECE, SpaceField.Kind.JUNK, SpaceField.CANISTERS, SpaceField.LOOSE]:
				eq(f.placed[z][k], f.asked[z][k], "seed %d, %s: every one of kind %d found room" % [world_seed, SpaceZones.title(d, z), k])
			for k: int in [SpaceField.Kind.ROCK, SpaceField.Kind.SMALL]:      # round a crowded island one may find none
				check(f.placed[z][k] * 20 >= f.asked[z][k] * 19, "seed %d, %s: nineteen in twenty of kind %d found room (%d of %d)" % [world_seed, SpaceZones.title(d, z), k, f.placed[z][k], f.asked[z][k]])
			check(f.asked[z][SpaceField.Kind.ROCK] >= d.cells[z].look.islands * 3, "seed %d, %s: its islands have rocks round them" % [world_seed, SpaceZones.title(d, z)])
		var home := d.zone_of_planet(&"home")
		eq(f.asked[home][SpaceField.Kind.DERELICT], 0, "HOME ORBIT has no derelict")
		for z in d.cells.size():
			check(f.placed[z][SpaceField.Kind.GIANT] >= 2, "seed %d, %s: at least two giants to explore (Joey, 2026-11-29)" % [world_seed, SpaceZones.title(d, z)])
	# sizes
	var f1 := _field(1)
	var size_of := [d.small_size, d.rock_size, d.giant_size, d.junk_size, Vector2i(d.derelict_box.y, d.derelict_box.x), d.piece_size]
	for b in f1.bodies:
		var most := maxi(b.size.x, b.size.y)
		var want: Vector2i = size_of[b.kind]
		check(most <= want.y + 1 and most >= mini(want.x, 2) - 1, "a %s of %d tiles is within its size (%d to %d)" % [SpaceField.KIND_NAMES[b.kind], most, want.x, want.y])


## Rule 1: no two bodies touch. Every pair's reach, and then cell by cell for every body
## of two zones (the thickest, THE BELT, and SHIP GRAVEYARD).
func test_no_two_bodies_touch() -> void:
	var d := _p.space
	for world_seed in SEEDS:
		var f := _field(world_seed)
		var bad := 0
		for i in f.bodies.size():
			var a := f.bodies[i]
			for j in range(i + 1, f.bodies.size()):
				var b := f.bodies[j]
				if absf(a.mid.x - b.mid.x) < 240.0 and a.mid.distance_to(b.mid) < a.reach + b.reach + d.apart_tiles:
					bad += 1
		eq(bad, 0, "seed %d: every two bodies have %d tiles of open space between their reaches" % [world_seed, d.apart_tiles])
	var f1 := _field(1)
	var touching := 0
	var beyond := 0
	var cells := 0
	for i in f1.bodies.size():
		var b := f1.bodies[i]
		if b.kind == SpaceField.Kind.GIANT or (b.zone != d.zone_at(1, 0) and b.zone != d.zone_at(0, 1)):
			continue
		for y in range(b.cell.y - 2, b.cell.y + b.size.y + 2):
			for x in range(b.cell.x - 2, b.cell.x + b.size.x + 2):
				var at := Vector2i(x, y)
				if b.depth(at) <= 0.0:
					continue
				cells += 1
				if not Rect2i(b.cell, b.size).has_point(at) or (Vector2(at) + Vector2(0.5, 0.5)).distance_to(b.mid) > b.reach:
					beyond += 1
				eq(f1.index_at(at), i, "a body's cell is its own")
				for step: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
					var other := f1.index_at(at + step)
					if other >= 0 and other != i:
						touching += 1
	check(cells > 5000, "the two zones' bodies were walked cell by cell (%d cells)" % cells)
	eq(beyond, 0, "no cell of a body lies outside its box or beyond its reach")
	eq(touching, 0, "and none has another body's cell beside it, corners counted")
	# a giant keeps inside its reach too: the ring of cells just past it is empty of it
	for b in f1.bodies:
		if b.kind != SpaceField.Kind.GIANT:
			continue
		var ring := 0
		for k in 720:
			var at := Vector2i((b.mid + Vector2.from_angle(TAU * k / 720.0) * (b.reach + 1.0)).floor())
			if b.depth(at) > 0.0:
				ring += 1
		eq(ring, 0, "a giant has no cell past its reach")


## Rule 2: a clear lane through every row of zones and every column, barrier to barrier.
func test_a_lane_runs_through_every_zone_both_ways() -> void:
	var d := _p.space
	var half := ceili(d.lane_tiles * 0.5 * SpaceField.LANE_SLACK)       # measured straight across a lane that slopes a little
	for world_seed in SEEDS:
		var f := _field(world_seed)
		eq(f.lanes.size(), 6, "three lanes west to east and three north to south")
		var rows := {}
		var cols := {}
		var blocked := 0
		var steep := 0.0
		for l in f.lanes:
			(rows if l.across else cols)[l.index] = true
			var zone_from := l.index * d.zone_tiles()
			for along in (f.size.x if l.across else f.size.y):
				var mid := l.at(along + 0.5)
				steep = maxf(steep, absf(l.at(along + 1.5) - mid))
				check(mid - half > zone_from + d.barrier_tiles and mid + half < zone_from + d.zone_tiles() - d.barrier_tiles, "seed %d: a lane keeps to its own row of zones" % world_seed)
				for off in range(-half, half + 1):
					var at := Vector2i(along, floori(mid) + off) if l.across else Vector2i(floori(mid) + off, along)
					if f.index_at(at) >= 0:
						blocked += 1
				for disc in f.discs:
					var p := Vector2(along + 0.5, mid) if l.across else Vector2(mid, along + 0.5)
					check(p.distance_to(disc.mid) > disc.radius + disc.air + half, "seed %d: a lane goes round a planet and its air, not through" % world_seed)
		eq(rows.size(), 3, "seed %d: every row of zones has its lane" % world_seed)
		eq(cols.size(), 3, "and every column")
		eq(blocked, 0, "seed %d: nothing fixed lies on a lane, %d tiles either side of its middle, from barrier to barrier" % [world_seed, half])
		check(steep <= 0.4, "seed %d: a lane never slopes by more than 0.4 (%.2f): %d tiles straight across it is %d tiles wide" % [world_seed, steep, half * 2 + 1, d.lane_tiles])


## Rule 3: nothing fixed within 45 tiles of a planet's air, all the way round.
func test_nothing_fixed_lies_near_a_planet() -> void:
	var d := _p.space
	for world_seed in SEEDS:
		var f := _field(world_seed)
		eq(f.discs.size(), 2, "two planets in the field: home and the moon")
		for disc in f.discs:
			eq(disc.mid, SpaceZones.middle(d, disc.zone), "a planet's disc is at its zone's middle")
			var clear := disc.radius + disc.air + d.planet_clear_tiles
			eq(disc.keep, clear, "what is kept clear is its disc, its air and %d tiles more" % d.planet_clear_tiles)
			for b in f.bodies:
				check(b.mid.distance_to(disc.mid) - b.reach >= clear, "seed %d: a %s keeps %d tiles from %s's air" % [world_seed, SpaceField.KIND_NAMES[b.kind], d.planet_clear_tiles, disc.planet])
			var found := 0
			for r in range(0, int(clear), 3):                 # and by the cells themselves, on rings out from the middle
				for k in 360:
					if f.index_at(Vector2i((disc.mid + Vector2.from_angle(TAU * k / 360.0) * (r + 0.5)).floor())) >= 0:
						found += 1
			eq(found, 0, "seed %d: no cell of anything inside it (%s)" % [world_seed, disc.planet])
			for at in f.canisters:
				check(at.distance_to(disc.mid) > disc.radius + disc.air, "seed %d: no canister in a planet's air" % world_seed)
			for l in f.loose:
				check((l.pos / WorldCoords.TILE_PX).distance_to(disc.mid) > disc.radius + disc.air, "seed %d: no loose thing begins in a planet's air" % world_seed)
		eq(f.disc_at(f.discs[0].mid + Vector2(f.discs[0].radius + 1.0, 0.0)), 0, "a place in a planet's air is told as that planet's")
		eq(f.disc_at(f.discs[0].mid + Vector2(f.discs[0].keep, 0.0)), -1, "and one clear of it as none")


## Rule 4: a body lies wholly in one zone, and clear of the barrier.
func test_a_body_lies_wholly_in_one_zone() -> void:
	var d := _p.space
	for world_seed in SEEDS:
		var f := _field(world_seed)
		var edge := Rect2i(Vector2i.ZERO, f.size).grow(-d.barrier_tiles)
		for b in f.bodies:
			var box := Rect2i(b.cell, b.size)
			eq(SpaceZones.of(d, b.mid), b.zone, "seed %d: a body's middle is in its zone" % world_seed)
			check(SpaceZones.rect(d, b.zone).encloses(box), "seed %d: and all of its box (a %s at %s)" % [world_seed, SpaceField.KIND_NAMES[b.kind], b.cell])
			check(edge.encloses(box), "seed %d: no body lies in the barrier" % world_seed)
		for i in f.canisters.size():
			eq(SpaceZones.of(d, f.canisters[i]), f.canister_zones[i], "seed %d: a canister is in its zone" % world_seed)
			eq(f.index_at(Vector2i(f.canisters[i].floor())), -1, "and not inside a body")
		for l in f.loose:
			eq(SpaceZones.of(d, l.pos / WorldCoords.TILE_PX), l.zone, "seed %d: a loose thing begins in its zone" % world_seed)
			eq(f.index_at(Vector2i((l.pos / WorldCoords.TILE_PX).floor())), -1, "and not inside a body")


## THE BELT: its rocks lie thick in a band across the zone.
func test_the_belt_is_a_band() -> void:
	var d := _p.space
	var f := _field(1)
	for z in d.cells.size():
		if d.cells[z].look.belt <= 0.0:
			continue
		var mid := SpaceZones.middle(d, z)
		var dir := Vector2.from_angle(f._bands[z].x)
		var inside := 0
		var all := 0
		for b in f.bodies:
			if b.zone == z and b.kind == SpaceField.Kind.ROCK:
				all += 1
				if absf((b.mid - mid).dot(dir.orthogonal())) <= f._bands[z].y:
					inside += 1
		var share := 2.0 * d.belt_half                                 # of the zone, at most: the band is cut short at the corners
		var thick := (inside / share) / maxf((all - inside) / (1.0 - share), 0.001)
		check(thick >= 1.7, "a belt's band is well over half again as thick with rocks as the rest of its zone (%.1f times: %d of %d rocks in %.0f%% of it)" % [thick, inside, all, share * 100.0])


## Rule 5: no long stretch is empty (Joey, 2026-11-29: 14 s at WIDE with no rock in sight
## "is way too long"). A screen at WIDE is 300 by 169 tiles and a ship does 35 tiles a
## second: a box a WIDE screen high and SIGHT_S seconds of flight longer than it is wide,
## laid anywhere in the field either way up, has something fixed in it, or a planet. So
## flying straight west to east or north to south, the screen is never empty for longer.
const WIDE_SCREEN := Vector2i(300, 169)
const SIGHT_S := 4.0
func test_no_long_stretch_is_empty() -> void:
	var d := _p.space
	var long := WIDE_SCREEN.x + roundi(SIGHT_S * 35.0)
	for world_seed in MANY_SEEDS:
		var f := _field(world_seed)
		var empty := 0
		var boxes := 0
		for size: Vector2i in [Vector2i(long, WIDE_SCREEN.y), Vector2i(WIDE_SCREEN.y, long)]:
			for y in range(0, f.size.y - size.y + 1, 40):
				for x in range(0, f.size.x - size.x + 1, 40):
					var box := Rect2i(x, y, size.x, size.y)
					boxes += 1
					if f.any_in(box):
						continue
					if not f.planet_in(box):
						empty += 1
		eq(empty, 0, "seed %d: of %d boxes of %d by %d tiles laid over the field, none is empty" % [world_seed, boxes, long, WIDE_SCREEN.y])
	eq(_field(1).hearts.size() > 100, true, "the field has islands (%d)" % _field(1).hearts.size())


## The generator's space branch: empty space is AIR and is never made; a body is its tiles.
func test_the_generator_makes_space() -> void:
	var d := _p.space
	var f := _field(1)
	var s := WorldGen.Sampler.new(_p, 1)
	check(s.space == f, "the sampler has the world's field")
	eq(s.structures.sections, 0, "no crashed ship in space: every placement is a site")
	check(not s.landforms.any(), "and no landforms")
	var kinds := {}
	for i in f.bodies.size():
		var b := f.bodies[i]
		if kinds.has(b.kind):
			continue
		kinds[b.kind] = true
		var solid := 0
		var tiles := {}
		for y in range(b.cell.y, b.cell.y + b.size.y):
			for x in range(b.cell.x, b.cell.x + b.size.x):
				var t := s.tile(Vector2i(x, y))
				if t != AIR:
					solid += 1
					tiles[t] = true
				if f.index_at(Vector2i(x, y)) < 0 and t != WorldGen.Tile.WRECK:      # a derelict's hull shows in the bites out of its rock
					eq(t, AIR, "outside every body there is nothing")
		match b.kind:
			SpaceField.Kind.DERELICT:
				check(tiles.has(WorldGen.Tile.WRECK) and tiles.has(WorldGen.Tile.ROCK), "a derelict is a hull in an asteroid of its own")
			SpaceField.Kind.JUNK:
				check(solid > 0 and tiles.keys() == [WorldGen.Tile.SCRAP], "junk is scrap, all of it")
			SpaceField.Kind.GIANT:
				check(tiles.has(WorldGen.Tile.ROCK) and tiles.has(WorldGen.Tile.HARD_ROCK), "a giant is rock with a hard core")
			_:
				check(solid > 0, "a %s has tiles" % SpaceField.KIND_NAMES[b.kind])
		eq(s.tile(Vector2i(b.cell.x + _p.ring_tiles(), b.cell.y + b.size.y / 2)), s.tile(Vector2i(b.cell.x, b.cell.y + b.size.y / 2)), "a lap on it is itself")
	eq(kinds.size(), 6, "all six kinds are in the field")
	# chunks: one no body reaches into is all AIR and is told as empty; one with a body is not
	var empty := 0
	var full := 0
	for cy in range(0, 102, 3):
		for cx in range(-2, 106, 3):
			var chunk := Vector2i(cx, cy)
			var data := WorldGen.gen_chunk(_p, 1, chunk)
			var any := data.count(0) != data.size()
			if WorldGen.is_empty_space(_p, 1, chunk):
				empty += 1
				check(not any, "a chunk told as empty space is all AIR (%s)" % chunk)
			else:
				full += 1
	check(empty > full, "most of space is empty: %d of the %d chunks tried need never be made" % [empty, empty + full])
	check(full > 20, "and some are not (%d)" % full)
	var home := load("res://data/planets/home.tres") as PlanetDef
	check(not WorldGen.is_empty_space(home, 1, Vector2i(0, -40)), "no chunk of a planet is told as empty space")
	eq(s.tile(Vector2i(-5, 200)), AIR, "west of the field is nothing")
	eq(s.tile(Vector2i(3264 + 500, 200)), AIR, "and east of it")
	eq(s.tile(Vector2i(500, -3)), AIR, "and north")
	eq(s.tile(Vector2i(500, 3264 + 3)), AIR, "and south")


## Step 11: what a body is made of goes by the look of its zone.
func test_what_rocks_hold_goes_by_the_look() -> void:
	var f := _field(1)
	var s := WorldGen.Sampler.new(_p, 1)
	var share := {}                  # look id -> { tile: n } over its rocks and small rocks (no giants: their cores are all alike)
	var small := {}                  # look id -> [ice right through, with ore, with crystal, bare] of its small rocks
	for b in f.bodies:
		if b.kind != SpaceField.Kind.ROCK and b.kind != SpaceField.Kind.SMALL:
			continue
		var id := f.def.cells[b.zone].look.id
		if not share.has(id):
			share[id] = {}
			small[id] = [0, 0, 0, 0]
		var had := {}
		for y in range(b.cell.y, b.cell.y + b.size.y):
			for x in range(b.cell.x, b.cell.x + b.size.x):
				var t := s.tile(Vector2i(x, y))
				if t != AIR:
					share[id][t] = int(share[id].get(t, 0)) + 1
					had[t] = true
		if b.kind == SpaceField.Kind.SMALL:
			var which := 0 if had.keys() == [WorldGen.Tile.ICE] else (1 if had.has(WorldGen.Tile.ORE) else (2 if had.has(WorldGen.Tile.CRYSTAL) else 3))
			small[id][which] += 1
	var of := func(id: StringName, tile: int) -> float:
		var all := 0
		for t: int in share[id]:
			all += int(share[id][t])
		return float(share[id].get(tile, 0)) / maxf(all, 1.0)
	eq(share.size(), 6, "every look has rocks")
	check(of.call(&"belt", WorldGen.Tile.ORE) > of.call(&"home_orbit", WorldGen.Tile.ORE) * 1.3, "THE BELT's rocks hold more ore than HOME ORBIT's (%.1f%% to %.1f%%)" % [100.0 * of.call(&"belt", WorldGen.Tile.ORE), 100.0 * of.call(&"home_orbit", WorldGen.Tile.ORE)])
	check(of.call(&"belt", WorldGen.Tile.ICE) > of.call(&"home_orbit", WorldGen.Tile.ICE) * 1.3, "and more ice")
	check(of.call(&"binary_star", WorldGen.Tile.ICE) > of.call(&"belt", WorldGen.Tile.ICE), "BINARY STAR's hold the most ice (%.1f%%)" % (100.0 * of.call(&"binary_star", WorldGen.Tile.ICE)))
	for id: StringName in [&"spiral_galaxy", &"binary_star"]:
		check(of.call(id, WorldGen.Tile.CRYSTAL) > 0.02, "%s has crystal in ordinary rock (%.1f%%)" % [id, 100.0 * of.call(id, WorldGen.Tile.CRYSTAL)])
	for id: StringName in [&"home_orbit", &"belt", &"ship_graveyard", &"many_moons"]:
		eq(of.call(id, WorldGen.Tile.CRYSTAL), 0.0, "%s has none outside a giant's core" % id)
	for id: StringName in share:
		eq(of.call(id, WorldGen.Tile.HARD_ROCK), 0.0, "no hard rock but in a giant (%s)" % id)
	# small rocks: about the look's own shares of six
	for c in f.def.cells:
		var l := c.look
		var got: Array = small[l.id]
		var all := float(got[0] + got[1] + got[2] + got[3])
		near(got[0] / all, l.small_ice / 6.0, 0.08, "%s: its share of small rocks that are ice right through" % l.id)
		if l.small_crystal == 0:
			eq(got[2], 0, "%s: no small rock with crystal" % l.id)
		else:
			check(got[2] > 0, "%s: small rocks with crystal" % l.id)
		if l.small_ore == 0:
			eq(got[1], 0, "%s: no small rock with ore" % l.id)


## Step 11: how hard a tile is goes by how deep it lies in its body, not by its row.
func test_hardness_by_depth_into_the_body() -> void:
	var f := _field(1)
	var d := _p.space
	var giant: SpaceField.Body
	for b in f.bodies:
		if b.kind == SpaceField.Kind.GIANT and (giant == null or b.reach > giant.reach):
			giant = b
	var mid := Vector2i(giant.mid.floor())
	check(f.depth_at(mid) > d.gate_depths[0], "the biggest giant's middle is deeper than the first gate (%.0f tiles in; the gate at %d)" % [f.depth_at(mid), d.gate_depths[0]])
	eq(f.depth_at(Vector2i(mid.x + ceili(giant.reach) + 2, mid.y)), 0.0, "outside it: no depth")
	eq(f.depth_at(Vector2i(mid.x + _p.ring_tiles(), mid.y)), f.depth_at(mid), "a lap on is the same place")
	var last := INF
	for step in range(0, int(giant.reach), 4):       # walking out from the middle, never deeper
		var depth := f.depth_at(mid + Vector2i(step, 0))
		check(depth <= last + 4.5, "depth falls away toward the skin (%d out: %.1f)" % [step, depth])
		last = depth
	# the same tile of hard rock, at three depths, by space's gates
	var hard := WorldGen.Tile.HARD_ROCK
	eq(Gate.tier(2, hard, d.gate_depths[0] - 1, d.gate_depths, -1), 2, "hard rock short of the first gate: a green laser")
	eq(Gate.tier(2, hard, d.gate_depths[0], d.gate_depths, -1), 3, "at it: blue")
	eq(Gate.tier(2, hard, d.gate_depths[1], d.gate_depths, -1), 4, "at the second: purple")
	eq(Gate.tier(2, hard, d.gate_depths[2], d.gate_depths, -1), 5, "at the third: orange")
	eq(Gate.tier(1, WorldGen.Tile.ROCK, 500, d.gate_depths, -1), 1, "plain rock is plain rock however deep")
	# a row far down the field (south zones) is not deep: a small rock there is as soft as one in the north
	var south: SpaceField.Body
	for b in f.bodies:
		if b.kind == SpaceField.Kind.SMALL and b.mid.y > 3000.0:
			south = b
			break
	check(south != null and f.depth_at(Vector2i(south.mid.floor())) < 5.0, "a small rock at row %d is no deeper than its own few tiles" % int(south.mid.y))


## Step 11: the parts in space's rocks: space's own tables, thicker in some looks, modules in scrap.
func test_what_lies_in_the_rocks() -> void:
	var f := _field(1)
	var s := WorldGen.Sampler.new(_p, 1)
	var table := load("res://data/loot/space_table.tres") as LootTable
	var modules := load("res://data/loot/space_modules.tres") as LootTable
	var gen := LootGen.new(_p, 1, s, table, null, modules)
	eq(gen.showpieces.size(), 0, "nothing is placed in space: the laser ladder is the planets'")
	var parts := {}                  # look id -> [parts, rock tiles]
	var in_scrap := 0
	var scrap := 0
	var orange := 0
	var hidden := 0
	for b in f.bodies:
		if not b.has_tiles() or b.kind == SpaceField.Kind.GIANT:
			continue
		var id := f.def.cells[b.zone].look.id
		if not parts.has(id):
			parts[id] = [0, 0]
		for y in range(b.cell.y, b.cell.y + b.size.y):
			for x in range(b.cell.x, b.cell.x + b.size.x):
				var at := Vector2i(x, y)
				var t := s.tile(at)
				if t == AIR:
					continue
				var part := gen.at(at)
				if part != null and not gen.maybe(at):
					hidden += 1
				if t == WorldGen.Tile.SCRAP:
					scrap += 1
					if part != null:
						in_scrap += 1
						check(Item.SHIP_TYPES.has(part.type), "what lies in scrap is a ship's module (%s)" % part.type)
				elif t == WorldGen.Tile.ROCK:
					parts[id][1] += 1
					if part != null and not Item.SHIP_TYPES.has(part.type):
						parts[id][0] += 1
						if part.rarity == Rarity.LEGENDARY:
							orange += 1
				elif t != WorldGen.Tile.HARD_ROCK:
					check(part == null, "ice, ore and crystal hold no part")
	eq(hidden, 0, "the quick filter never hides a part")
	check(scrap > 1000 and in_scrap > scrap / 20 and in_scrap < scrap / 5, "about one tile of scrap in ten holds a module (%d of %d)" % [in_scrap, scrap])
	check(orange > 0, "there is orange in space's rock (%d parts)" % orange)
	var rate := func(id: StringName) -> float: return float(parts[id][0]) / maxf(parts[id][1], 1.0)
	check(rate.call(&"binary_star") > rate.call(&"belt") * 1.25, "BINARY STAR's rock holds parts thicker than THE BELT's (one in %.0f to one in %.0f)" % [1.0 / rate.call(&"binary_star"), 1.0 / rate.call(&"belt")])
	check(rate.call(&"home_orbit") < rate.call(&"belt") * 0.8, "and HOME ORBIT's thinner (one in %.0f)" % (1.0 / rate.call(&"home_orbit")))


## Step 12: a part of the kit in every ship piece's lump, the loot wreck's hull in every derelict's room.
func test_what_is_placed_in_space() -> void:
	var f := _field(1)
	var s := WorldGen.Sampler.new(_p, 1)
	var st := s.structures
	var pieces := 0
	var derelicts := 0
	for b in f.bodies:
		pieces += 1 if b.kind == SpaceField.Kind.PIECE else 0
		derelicts += 1 if b.kind == SpaceField.Kind.DERELICT else 0
	eq(st.placements.size(), pieces + derelicts, "one placement a ship piece and a derelict (%d and %d)" % [pieces, derelicts])
	eq(st.first, 0, "all of them are watched: there is no base to leave out")
	check(is_same(st, WorldGen.Sampler.new(_p, 1).structures), "made once for a world")
	var lib := ShipSpecs.library()
	var ids := {}
	var kinds := {}
	var at := 0
	var total_hull := 0
	var total_showing := 0
	for b in f.bodies:
		if b.kind != SpaceField.Kind.PIECE and b.kind != SpaceField.Kind.DERELICT:
			continue
		var p := st.placements[at]
		at += 1
		check(not ids.has(p.id), "its id is its own (%s)" % p.id)
		ids[p.id] = true
		check(int(String(p.id).get_slice(".", 1)) >= Structures.SPACE_FIRST, "numbered clear of every planet's sites (%s)" % p.id)
		check(st.site(at - 1), "it is a site")
		var mid := Vector2(p.cell) + Vector2(p.size) * 0.5
		if b.kind == SpaceField.Kind.PIECE:
			check(lib.has(p.id) and ShipSpecs.is_part_kind(p.part), "a ship piece is a part the fabricator knows (%s)" % p.id)
			kinds[p.part] = true
			check(mid.distance_to(b.mid) < 1.5, "at the middle of its lump")
			var buried := 0
			var solid := 0
			for y in p.size.y:
				for x in p.size.x:
					if p.solid[y * p.size.x + x] != 0:
						solid += 1
						eq(s.tile(p.cell + Vector2i(x, y)), WorldGen.Tile.WRECK, "its tiles are hull")
						if s.terrain(p.cell + Vector2i(x, y)) != AIR:
							buried += 1
			check(buried * 2 >= solid, "at least half of it lies in the rock (%d of %d tiles: %s)" % [buried, solid, p.part])
		else:
			eq(p.part, &"wreck", "a derelict is the loot wreck's hull")
			var room := b.boxes[0]
			check(Rect2i(p.cell, p.size).intersection(room) == Rect2i(p.cell, p.size), "inside its room (%s in %s)" % [Rect2i(p.cell, p.size), room])
			eq(p.size.x > p.size.y, room.size.x > room.size.y, "lying or standing as the room does")
			# buried (Joey, 2026-12-01): most of its hull lies in rock, and the rock keeps to the room
			var in_rock := 0
			var hull := 0
			for y in p.size.y:
				for x in p.size.x:
					if p.solid[y * p.size.x + x] != 0:
						hull += 1
						if s.terrain(p.cell + Vector2i(x, y)) != AIR:
							in_rock += 1
			check(in_rock * 10 >= hull * 8, "eight tenths or more of its hull is buried (%d of %d tiles, %s)" % [in_rock, hull, p.id])
			var hidden := 0
			for d in p.around:
				if s.terrain(p.cell + d) != AIR:
					hidden += 1
			check(hidden * 10 >= p.around.size() * 6, "and most of the way round it is rock to dig (%d of %d cells)" % [hidden, p.around.size()])
			# what shows as found: hull with open space beside it (Structures.reveal, 1 in space)
			var shows := 0
			var r := st.reveal
			for y in p.size.y:
				for x in p.size.x:
					if p.solid[y * p.size.x + x] == 0:
						continue
					var seen := false
					for dy in range(-r, r + 1):
						for dx in range(-r, r + 1):
							seen = seen or s.terrain(p.cell + Vector2i(x + dx, y + dy)) == AIR
					shows += 1 if seen else 0
			check(shows > 0 and shows * 4 < hull, "a patch of its hull shows as a clue, and no more than a quarter of it (%d of %d tiles, %s)" % [shows, hull, p.id])
			total_hull += hull
			total_showing += shows
			for ry in range(room.position.y - 1, room.end.y + 1):
				for rx: int in [room.position.x - 1, room.end.x]:
					eq(s.terrain(Vector2i(rx, ry)), AIR, "its asteroid keeps inside its room")
		check(not WorldGen.is_empty_space(_p, 1, WorldCoords.cell_to_chunk(Vector2i(mid.floor()))), "its chunk is not empty space")
	check(total_showing > 0 and total_showing * 6 < total_hull, "over the field, under a sixth of the derelicts' hull shows (%d of %d tiles)" % [total_showing, total_hull])
	check(kinds.size() >= mini(pieces, 8), "the pieces are of many kinds, dealt from the bag (%d kinds in %d)" % [kinds.size(), pieces])
	# the holds: each derelict its own, modules only, blue or better
	var a := WreckHold.derelict(1, 3)
	var b2 := WreckHold.derelict(1, 4)
	eq(a.size(), 6, "six things in a derelict's hold")
	var same := true
	var orange := 0
	for i in a.size():
		check(Item.SHIP_TYPES.has(a[i].type) and a[i].rarity >= Rarity.RARE, "a ship's module, blue or better")
		same = same and a[i].same_as(WreckHold.derelict(1, 3)[i])
	check(same, "the same every time")
	for n in range(0, 60):
		for item in WreckHold.derelict(1, n):
			orange += 1 if item.rarity == Rarity.LEGENDARY else 0
	check(orange > 5 and orange < 80, "now and then an orange one (%d in 60 holds)" % orange)
	check(not (a[0].same_as(b2[0]) and a[1].same_as(b2[1]) and a[2].same_as(b2[2]) and a[3].same_as(b2[3])), "another derelict, another hold")
	eq(WreckHold.derelict(1, 3, Rarity.EPIC).filter(func(item: Item) -> bool: return item.rarity > Rarity.EPIC).size(), 0, "nothing better than a world's best colour")
