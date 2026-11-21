extends "res://tests/suite.gd"
## The buried sites (tech spec M4D section 7, step 12): the list (Sites) and where
## Structures puts each.

const SEEDS: PackedInt32Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 99, 123456]
const WRECK := WorldGen.Tile.WRECK

var _planet: PlanetDef = load("res://data/planets/home.tres")
var _t: Tunables = load("res://data/tunables.tres")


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
