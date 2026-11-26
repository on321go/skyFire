extends "res://tests/suite.gd"
## The buried sites (tech spec M4D section 7, step 12): the list (Sites) and where
## Structures puts each.

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 99, 123456]
const WRECK := WorldGen.Tile.WRECK

var _planet: PlanetDef = load("res://data/planets/home_m4.tres")
var _t: Tunables = load("res://data/tunables.tres")
var _p5: PlanetDef = load("res://data/planets/home.tres")
const SEEDS5: PackedInt32Array = [1, 2, 3, 77, 48213]


func test_the_list() -> void:
	for world_seed in SEEDS:
		var list := Sites.list(world_seed)
		eq(list.size(), 20, "seed %d: twenty sites" % world_seed)
		var picked: Array[StringName] = []
		var far: Array[StringName] = []
		var ids := {}
		var sides := {1: 0, -1: 0}
		var wrecks := 0
		for i in list.size():
			var s := list[i]
			ids[s.id] = true
			eq(s.id, StringName("%s.%d" % [s.kind, i]), "seed %d: an id is the kind and the site's number" % world_seed)
			check(not ShipSpecs.site_spec(s.kind).is_empty(), "seed %d: %s is something that can be buried" % [world_seed, s.kind])
			if s.picked:
				picked.append(s.kind)
				sides[signi(s.dist)] += 1
				check(absi(s.dist) <= 210, "seed %d: %s is picked, so well inside the drones' reach (%d)" % [world_seed, s.id, s.dist])
			elif s.kind == &"wreck":
				wrecks += 1
				check(absi(s.dist) >= 325 and absi(s.dist) <= 420, "seed %d: the loot wreck is wanted 325 to 420 out (%d)" % [world_seed, s.dist])
				check(s.turns % 2 == 1, "seed %d: and lies on its side" % world_seed)
			else:
				far.append(s.kind)
				check(absi(s.dist) > Sites.SPAN, "seed %d: %s is beyond the drones' reach (%d)" % [world_seed, s.id, s.dist])
		eq(ids.size(), 20, "seed %d: every id its own" % world_seed)
		var names: Array[String] = []
		for kind in picked:
			names.append(String(kind))
		names.sort()
		eq(names, ["booster", "booster", "delta", "delta", "engine3", "hull3", "pod", "spire3"] as Array[String], "seed %d: the eight picked, as agreed" % world_seed)
		eq([sides[1], sides[-1]], [4, 4], "seed %d: four each side of the base" % world_seed)
		eq(wrecks, 1, "seed %d: one loot wreck" % world_seed)
		eq(far.size(), 11, "seed %d: eleven parts beyond reach" % world_seed)
		var seen := {}
		for kind in far:
			check(not seen.has(kind) and not picked.has(kind), "seed %d: %s has not appeared before (the bag)" % [world_seed, kind])
			seen[kind] = true
	check(_layout(1) != _layout(2), "another seed, another list")
	eq(_layout(7), _layout(7), "the same seed, the same list")


func _layout(world_seed: int) -> Array:
	var out := []
	for s in Sites.list(world_seed):
		out.append([s.id, s.dist, s.depth, s.turns, s.flip])
	return out


## What the picked sites add up to: a ship that is not the Anvil and uses none of its sections.
func test_the_picked_sites_build_a_ship() -> void:
	var plan := ShipPlan.new()
	var n := 0
	for entry: Array in [[&"spire3", Vector2i(5, 2), false], [&"hull3", Vector2i(5, 7), false], [&"engine3", Vector2i(5, 9), false],
			[&"booster", Vector2i(4, 7), false], [&"booster", Vector2i(8, 7), true], [&"delta", Vector2i(2, 6), false], [&"delta", Vector2i(9, 6), true]]:
		var spec := ShipSpecs.site_spec(entry[0])
		spec["id"] = StringName("%s.%d" % [entry[0], n])
		n += 1
		plan.add(spec, entry[1], entry[2])
	eq(plan.problems(), PackedStringArray(), "a spire on a hull on an engine block, a booster and a fin each side")
	eq(plan.bells(), 5, "three bells and two boosters")


func test_placed_in_the_world() -> void:
	var ring := _planet.ring_tiles()
	for world_seed in SEEDS:
		var s := WorldGen.Sampler.new(_planet, world_seed)
		var st := s.structures
		var list := Sites.list(world_seed)
		eq(st.placements.size(), Structures.SECTIONS + list.size(), "seed %d: the sections, then every site" % world_seed)
		var base := st.placements[0]
		var mid := base.cell.x + base.size.x / 2
		var wrong := 0
		for n in list.size():
			var i := Structures.SECTIONS + n
			var p := st.placements[i]
			var site := list[n]
			eq([p.id, p.part, p.turns, p.flip], [site.id, site.kind, site.turns, site.flip], "seed %d: %s is its site" % [world_seed, site.id])
			check(Structures.is_site(i) and p.title != "", "seed %d: %s is a site with a name" % [world_seed, site.id])
			var solid := 0
			for y in p.size.y:
				for x in p.size.x:
					if p.solid[y * p.size.x + x] != 0:
						solid += 1
						if s.tile(p.cell + Vector2i(x, y)) != WRECK or st.index_at(p.cell + Vector2i(x, y)) != i:
							wrong += 1
			check(solid > 0, "seed %d: %s has hull" % [world_seed, site.id])
			var d := posmod(p.cell.x + p.size.x / 2 - mid + ring / 2, ring) - ring / 2
			check(absi(d - site.dist) <= Structures.X_SCAN + p.size.x / 2 + 1, "seed %d: %s is %d from the base, wanted %d" % [world_seed, site.id, d, site.dist])
			if site.depth < 0:
				eq([p.cell.y - s.surface_y(p.cell.x + p.size.x / 2), p.turns], [site.depth, 0], "seed %d: %s stands upright with its top showing" % [world_seed, site.id])
			else:
				check(p.cell.y > s.surface_y(p.cell.x + p.size.x / 2), "seed %d: %s is under the ground" % [world_seed, site.id])
			if site.picked:
				check(absi(d) + p.size.x + 20 <= _t.drone_range_tiles, "seed %d: %s can be fetched: %d from the base, the drones reach %d from a dock beside it" % [world_seed, site.id, d, _t.drone_range_tiles])
				check(absi(d) >= Structures.SITE_PAD_CLEAR - p.size.x, "seed %d: %s is clear of the pad (%d)" % [world_seed, site.id, d])
				check(p.cell.y + p.size.y < _planet.layer_depths[1] - 20, "seed %d: %s lies above the hard rock (row %d)" % [world_seed, site.id, p.cell.y])
			elif site.kind == &"wreck":
				check(absi(d) >= 300 and absi(d) <= 450, "seed %d: the loot wreck is 300 to 450 tiles out (%d)" % [world_seed, d])
			else:
				check(absi(d) > _t.drone_range_tiles, "seed %d: %s is out of the drones' reach (%d)" % [world_seed, site.id, d])
			# clear of everything else that is placed
			for j in st.placements.size():
				if j == i:
					continue
				var q := st.placements[j]
				var dx := posmod(p.cell.x - q.cell.x + ring / 2, ring) - ring / 2
				var apart_x := dx >= q.size.x + Structures.SITE_APART or -dx >= p.size.x + Structures.SITE_APART
				var apart_y := p.cell.y >= q.cell.y + q.size.y + Structures.SITE_APART or q.cell.y >= p.cell.y + p.size.y + Structures.SITE_APART
				check(apart_x or apart_y, "seed %d: %s is %d tiles clear of %s" % [world_seed, site.id, Structures.SITE_APART, q.id])
		eq(wrong, 0, "seed %d: every site's hull tile is WRECK and its own" % world_seed)


## The starting area is the Anvil's alone: every picked site is at an end, past the
## engines, or far below.
func test_the_starting_area_is_the_anvils() -> void:
	var ring := _planet.ring_tiles()
	for world_seed in SEEDS:
		var s := WorldGen.Sampler.new(_planet, world_seed)
		var st := s.structures
		var mid := st.placements[0].cell.x + st.placements[0].size.x / 2
		var ends := 0
		var below := 0
		for i in range(Structures.SECTIONS, st.placements.size()):
			var p := st.placements[i]
			var d := absi(posmod(p.cell.x + p.size.x / 2 - mid + ring / 2, ring) - ring / 2)
			var down := p.cell.y - s.surface_y(p.cell.x + p.size.x / 2)
			check(d - p.size.x / 2 >= Sites.ANVIL_ZONE - 5 or down >= Sites.ANVIL_DEEP, "seed %d: %s is at an end or far below (%d out, %d down)" % [world_seed, p.id, d, down])
			if i < Structures.SECTIONS + Sites.PICKED.size():
				if d >= Sites.ANVIL_ZONE - 5:
					ends += 1
				else:
					below += 1
		eq([ends, below], [6, 2], "seed %d: six at the ends, two far below" % world_seed)
		for i in range(1, Structures.SECTIONS):
			var p := st.placements[i]
			var d := absi(posmod(p.cell.x + p.size.x / 2 - mid + ring / 2, ring) - ring / 2)
			check(d < Sites.ANVIL_ZONE + Structures.X_SCAN, "seed %d: the %s is in the starting area (%d)" % [world_seed, p.id, d])


## A site is hidden, shown and dug out by the rules a section is.
func test_a_site_is_dug_out_like_a_section() -> void:
	var e := WorldEdits.new(_planet, 1)
	var st := e.sampler.structures
	var i := Structures.SECTIONS                          # the first fin: the buried one
	var fin := st.placements[i]
	check(not e.section_showing(i), "buried: nothing shows")
	for d in fin.around:
		e.set_tile(fin.cell + d, WorldGen.Tile.AIR)
	check(e.section_showing(i), "dug round: it shows")
	near(e.section_uncovered(i), 1.0, 0.0001, "and is dug out")
	eq(fin.around.size(), 4 * 4 - 2 * 2, "a fin's hull is one cell, two tiles square: twelve tiles round it")


## section_showing keeps its answer and forgets it when a tile near that section changes:
## asked again it is the same as worked out anew, before a dig, after it, and after the
## ground is put back; a dig far away costs nothing; a loaded table starts clean.
func test_showing_is_kept_and_forgotten() -> void:
	var e := WorldEdits.new(_planet, 1)
	var st := e.sampler.structures
	var i := Structures.SECTIONS
	var fin := st.placements[i]
	for n in range(1, st.placements.size()):
		e.section_showing(n)                              # every answer kept
	var t0 := Time.get_ticks_usec()
	for n in range(1, st.placements.size()):
		e.section_showing(n)
	check(Time.get_ticks_usec() - t0 < 2000, "asked again, all of them cost next to nothing")
	e.set_tile(fin.cell + Vector2i(-40, 0), WorldGen.Tile.AIR)
	check(not e.section_showing(i), "a dig forty tiles off: still hidden")
	var hull := fin.solid.find(1)                         # its first hull tile: the leftmost of the top row that has any
	var beside := fin.cell + Vector2i(hull % fin.size.x - Structures.REVEAL_TILES, hull / fin.size.x)
	var was := e.set_tile(beside, WorldGen.Tile.AIR)
	check(e.section_showing(i), "air within reach of its hull: it shows, though the answer was kept")
	e.set_tile(beside, was)
	check(not e.section_showing(i), "the ground put back: hidden again")
	e.set_tile(beside, WorldGen.Tile.AIR)
	var other := WorldEdits.new(_planet, 1)
	check(not other.section_showing(i), "another table: hidden")
	other.load_bytes(e.to_bytes())
	check(other.section_showing(i), "loaded with the dig in it: it shows")


## Every kind that can be buried has a footprint, and nothing solid in the cells it only keeps clear.
func test_site_specs() -> void:
	for spec in ShipSpecs.part_kinds():
		var kind: StringName = spec["id"]
		var fp := ShipSpecs.footprint(ShipSpecs.site_spec(kind))
		var hull := 0
		for row: String in spec["rows"]:
			hull += row.length() - row.count(".") - row.count("_")
		check(fp["solid"].count(1) > 0 and fp["solid"].count(1) <= hull * 4, "%s: solid only where it has hull" % kind)
		check(not ShipSpecs.site_spec(kind).has("count"), "%s: a site is one thing" % kind)
	eq(ShipSpecs.footprint(ShipSpecs.pod())["size"], Vector2i(4, 8), "the pod: the Dart on its tail, two cells by four")
	eq(ShipSpecs.footprint(ShipSpecs.loot_wreck())["size"], Vector2i(8, 18), "the loot wreck: the Longhaul on its tail, four cells by nine (it is laid on its side)")
	for f: Dictionary in ShipSpecs.loot_wreck()["features"]:
		check(f["type"] != "thruster" and f["type"] != "leg", "the loot wreck is the version 5 hull: no side engine, no belly leg (%s)" % f["type"])
	for f: Dictionary in ShipSpecs.pod()["features"]:
		check(f["type"] != "thruster", "nor has the pod")
	check(bool(ShipSpecs.pod().get("cabin", false)), "the pod can be flown from")
	eq(ShipSpecs.site_spec(&"nothing"), {}, "a kind there is not")


## A planet of zones (tech spec M5 section 8, step 14): the list.
func test_the_list_by_zone() -> void:
	eq(_layout(4), _layout_of(Sites.list(4, _planet)), "a planet with no zones: today's list, whether or not it is named")
	for world_seed in SEEDS5:
		var list := Sites.list(world_seed, _p5)
		eq(list.size(), 59, "seed %d: 59 sites" % world_seed)
		var by_zone := {}
		var kinds := {}
		var bag: Array[StringName] = []
		for i in list.size():
			var s := list[i]
			eq(s.id, StringName("%s.%d" % [s.kind, i]), "seed %d: an id is the kind and the site's number" % world_seed)
			check(ShipSpecs.library().has(s.id) or s.kind == &"wreck", "seed %d: %s is a part in the library" % [world_seed, s.id])
			by_zone[s.zone] = int(by_zone.get(s.zone, 0)) + 1
			kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
			if s.zone == 0:
				continue
			var away := mini(s.zone, _p5.zone_count - s.zone)
			var depths := Sites.WRECK_DEPTH if s.kind == &"wreck" else Sites.ZONE_DEPTHS[away]
			check(s.depth >= depths.x and s.depth <= depths.y, "seed %d: %s in zone %d is %d down (%s)" % [world_seed, s.id, s.zone, s.depth, depths])
			check(absi(s.dist) >= 85 and absi(s.dist) <= 265, "seed %d: %s is wanted 85 to 265 from its zone's middle (%d)" % [world_seed, s.id, s.dist])
			if s.kind == &"wreck":
				check(s.zone == 1 or s.zone == 5, "seed %d: the loot wreck is in a zone next to home (%d)" % [world_seed, s.zone])
				check(s.turns % 2 == 1, "seed %d: and lies on its side" % world_seed)
			elif ShipSpecs.whole_ship(s.kind).is_empty() and ShipSpecs.site_spec(s.kind).get("of", &"") == &"":
				bag.append(s.kind)
		eq(by_zone, {0: 9, 1: 10, 2: 10, 3: 10, 4: 10, 5: 10}, "seed %d: nine at home, ten in every other zone" % world_seed)
		# his ships: one of each, where the spec's table has them
		var where := {}
		for s in list:
			var ship: StringName = ShipSpecs.site_spec(s.kind).get("of", s.kind if not ShipSpecs.whole_ship(s.kind).is_empty() else &"")
			if ship != &"":
				check(not where.has(ship) or where[ship] == s.zone, "seed %d: every piece of the %s is in one zone" % [world_seed, ship])
				where[ship] = s.zone
		eq(where, {&"interceptor": 0, &"hauler": 1, &"rocket": 2, &"heavy": 3, &"needle": 4, &"prong": 5}, "seed %d: his six, a zone each" % world_seed)
		for ship: StringName in [&"interceptor", &"hauler", &"prong"]:
			eq(int(kinds.get(ship, 0)), 1, "seed %d: one %s, whole" % [world_seed, ship])
		for piece in ShipSpecs.ship_pieces():
			eq(int(kinds.get(piece["id"], 0)), 1, "seed %d: one %s" % [world_seed, piece["id"]])
		for ship: StringName in [&"rocket", &"needle", &"heavy"]:
			check(not kinds.has(ship), "seed %d: the %s is nowhere whole" % [world_seed, ship])
		eq(int(kinds.get(&"wreck", 0)), 1, "seed %d: one loot wreck" % world_seed)
		eq(int(kinds.get(&"pod", 0)), 1, "seed %d: one pod" % world_seed)
		# the bag: 35 parts; the first bag is every kind but the picked ones, then every kind
		eq(bag.size(), 35, "seed %d: 35 parts from the bag" % world_seed)
		var first := {}
		for kind: StringName in bag.slice(0, 15):
			check(not first.has(kind) and not [&"delta", &"booster", &"hull3", &"spire3", &"engine3"].has(kind), "seed %d: %s has not appeared before" % [world_seed, kind])
			first[kind] = true
		var second := {}
		for kind: StringName in bag.slice(15):
			second[kind] = true
		eq(second.size(), 20, "seed %d: then every kind once" % world_seed)
	check(_layout_of(Sites.list(1, _p5)) != _layout_of(Sites.list(2, _p5)), "another seed, another list")
	eq(_layout_of(Sites.list(7, _p5)), _layout_of(Sites.list(7, _p5)), "the same seed, the same list")


func _layout_of(list: Array[Sites.Site]) -> Array:
	var out := []
	for s in list:
		out.append([s.id, s.dist, s.depth, s.turns, s.flip])
	return out


## And where Structures puts each: in its zone, on its side of the landing ground, clear
## of the flat, of the border ridges and of every other site's columns.
func test_placed_by_zone() -> void:
	var ring := _p5.ring_tiles()
	for world_seed in SEEDS5:
		var s := WorldGen.Sampler.new(_p5, world_seed)
		var st := s.structures
		var list := Sites.list(world_seed, _p5)
		eq(st.placements.size(), Structures.SECTIONS + list.size(), "seed %d: the sections, then every site" % world_seed)
		var forms := Landforms.for_world(_p5, world_seed, st)
		var base_mid := st.placements[0].cell.x + st.placements[0].size.x / 2
		for n in list.size():
			var i := Structures.SECTIONS + n
			var p := st.placements[i]
			var site := list[n]
			eq([p.id, p.part], [site.id, site.kind], "seed %d: %s is its site" % [world_seed, site.id])
			var middle := _p5.zone_middle(site.zone)
			var left := posmod(p.cell.x - middle + ring / 2, ring) - ring / 2          # its first column, from its zone's middle
			var right := left + p.size.x - 1
			eq([_p5.zone_of(p.cell.x), _p5.zone_of(p.cell.x + p.size.x - 1)], [site.zone, site.zone], "seed %d: %s lies in zone %d" % [world_seed, site.id, site.zone])
			check(left > _p5.landing_half_tiles + 3 or right < -_p5.landing_half_tiles - 3, "seed %d: %s is clear of the landing ground (%d to %d from the middle)" % [world_seed, site.id, left, right])
			check(maxi(absi(left), absi(right)) < _p5.zone_tiles() / 2 - Landforms.RIDGE_WIDE / 2 - 3, "seed %d: %s is clear of the border ridges (%d to %d)" % [world_seed, site.id, left, right])
			for x in p.size.x:
				check(not LandingGrounds.on_flat(_p5, p.cell.x + x) and not forms.covers(p.cell.x + x), "seed %d: nothing flat and no landform over %s" % [world_seed, site.id])
			check(p.cell.y > s.surface_y(p.cell.x + p.size.x / 2) or site.depth < 0, "seed %d: %s is under the ground" % [world_seed, site.id])
			check(p.cell.y + p.size.y < _p5.depth_tiles() - 20, "seed %d: %s is well above the bottom of the world (row %d)" % [world_seed, site.id, p.cell.y + p.size.y])
			if site.zone == 0:
				var d := posmod(p.cell.x + p.size.x / 2 - base_mid + ring / 2, ring) - ring / 2
				if site.kind == &"interceptor":
					check(absi(d) >= 90 and absi(d) <= 150 and p.cell.y - s.surface_y(p.cell.x + p.size.x / 2) >= Sites.ANVIL_DEEP, "seed %d: the Interceptor is about 120 from the base and far below (%d out, row %d)" % [world_seed, d, p.cell.y])
				check(absi(d) + p.size.x + 20 <= _t.drone_range_tiles, "seed %d: %s at home can be fetched (%d from the base)" % [world_seed, site.id, d])
				continue
			var want := site.dist - p.size.x / 2
			check(signi(left) == signi(site.dist) and absi(left - want) <= Structures.X_SCAN + Sites.ZONE_JITTER, "seed %d: %s is near where it was wanted, on its side (%d, wanted %d)" % [world_seed, site.id, left, want])
			for j in range(Structures.SECTIONS, st.placements.size()):      # its columns are its own: the shaft above it is clear of every other site
				if j != i:
					var q := st.placements[j]
					var dx := posmod(p.cell.x - q.cell.x + ring / 2, ring) - ring / 2
					check(dx >= q.size.x + Structures.SITE_APART or -dx >= p.size.x + Structures.SITE_APART, "seed %d: %s and %s share no column, with %d between" % [world_seed, site.id, q.id, Structures.SITE_APART])
