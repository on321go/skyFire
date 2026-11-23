extends "res://tests/suite.gd"
## Milestone 4D, step 9: a ship as a plan of parts, what may be built, and its numbers.


func _section(id: StringName) -> Dictionary:
	for s in ShipSpecs.anvil_sections():
		if s["id"] == id:
			return s
	return {}


func test_the_anvil_is_a_plan() -> void:
	var plan := ShipPlan.anvil()
	eq(plan.parts.size(), 4, "four sections")
	eq(plan.rows(), PackedStringArray(ShipSpecs.anvil()["rows"]), "which together are the whole ship's rows")
	eq(plan.bounds(), Rect2i(0, 0, 6, 5), "six cells by five")
	eq(plan.cell_count(), 28, "28 hull cells")
	eq(plan.bells(), 3, "three bells")
	eq(plan.problems(), PackedStringArray(), "and nothing wrong with it")
	check(plan.ok(), "so it may be built")
	eq(ShipSpecs.footprint({"rows": plan.rows()})["size"], ShipSpecs.footprint(ShipSpecs.anvil())["size"], "the same footprint as the ship that stands today")


func test_the_anvil_flies_as_it_does() -> void:
	var def := ShipPlan.anvil().hull_def(&"anvil", "ANVIL")
	var real := load("res://data/ships/anvil.tres") as HullDef
	near(def.thrust, real.thrust, 0.001, "thrust")
	near(def.mass, real.mass, 0.001, "mass")
	near(def.fuel, real.fuel, 0.001, "fuel")
	near(def.turn_accel, real.turn_accel, 0.001, "turning")
	near(def.max_spin, real.max_spin, 0.001, "top spin")
	eq(def.engine_slots, real.engine_slots, "engine slots")
	eq(def.open_slots, real.open_slots, "open slots")


func test_numbers_scale_with_size() -> void:
	# twice the Anvil's cells, five bells
	var plan := ShipPlan.new()
	plan.add({"id": &"big", "cabin": true, "rows": ["########", "########", "########", "########", "########", "########", "EE#EE#E#"]}, Vector2i.ZERO)
	eq(plan.cell_count(), 56, "56 cells: twice the Anvil")
	var def := plan.hull_def()
	eq(def.engine_slots, 5, "a slot for each bell")
	near(def.thrust, 2500.0, 0.001, "500 a bell")
	near(def.mass, 20.0, 0.001, "twice the weight")
	near(def.fuel, 48.0, 0.001, "twice the fuel")
	eq(def.open_slots, 12, "a slot for every five cells, rounded up")
	near(def.turn_accel, 6.0 / sqrt(2.0), 0.001, "turning falls with the square root of size")
	var small := ShipPlan.new()
	small.add({"id": &"pod", "cabin": true, "rows": ["##", "EE"]}, Vector2i.ZERO)
	check(small.hull_def().turn_accel > 6.0 * 2.0, "a small ship is nimble")
	eq(small.hull_def().open_slots, ShipPlan.MIN_OPEN_SLOTS, "and five open slots besides its engines': no ship has fewer")
	eq(small.hull_def().engine_slots, 2, "its two engine slots are its bells'")
	eq(ShipPlan.anvil().hull_def().open_slots, 6, "a ship with more than five is as it was: the Anvil's six open slots")


func test_one_piece() -> void:
	var plan := ShipPlan.anvil()
	plan.find(&"nose").at = Vector2i(0, -3)          # lifted clear of the rest
	eq(plan.problems(), PackedStringArray([ShipPlan.OUTSIDE, ShipPlan.APART]), "off the grid and touching nothing")
	plan = ShipPlan.anvil()
	for p in plan.parts:
		p.at += Vector2i(4, 4)                       # room above
	plan.find(&"nose").at = Vector2i(4, 1)           # a clear row between it and the rest
	eq(plan.problems(), PackedStringArray([ShipPlan.APART]), "apart")
	plan.find(&"nose").at = Vector2i(4, 5)           # an odd Anvil: the nose a row lower, over the cargo and base
	plan.parts.append(plan.parts.pop_at(plan.parts.find(plan.find(&"nose"))))   # and on top of them
	check(plan.problems().has(ShipPlan.COVERED), "more than half of a part in another's cells")
	var corner := ShipPlan.new()
	corner.add({"id": &"a", "cabin": true, "rows": ["#"]}, Vector2i(0, 0))
	corner.add({"id": &"b", "rows": ["E"]}, Vector2i(1, 1))
	eq(corner.problems(), PackedStringArray([ShipPlan.APART]), "corners do not join")
	corner.find(&"b").at = Vector2i(0, 1)
	check(corner.ok(), "an edge does")
	# two pairs, each joined, the pairs apart: still not one ship
	var two := ShipPlan.new()
	for i in 4:
		two.add({"id": StringName("p%d" % i), "cabin": i == 0, "rows": ["#" if i % 2 == 0 else "E"]}, Vector2i(i / 2 * 4, i % 2))
	eq(two.problems(), PackedStringArray([ShipPlan.APART]), "two ships are not one")


func test_overlap() -> void:
	var lib := ShipSpecs.library()
	var plan := ShipPlan.new()
	plan.add(lib[&"capsule3"], Vector2i(5, 2))
	plan.add(lib[&"hull3"], Vector2i(5, 4))
	plan.add(lib[&"engine3"], Vector2i(5, 6))
	plan.add(lib[&"hull2"], Vector2i(4, 4))          # its right half on the hull's left column
	check(plan.ok(), "half of a part may lie on another: %s" % plan.problems())
	eq(plan.cells()[Vector2i(5, 4)], "#", "the later part is on top: its cell, not the hull's")
	eq(plan.cell_count(), 6 + 6 + 3 + 2, "a shared cell is one cell of the ship")
	plan.find(&"hull2").at = Vector2i(5, 4)
	eq(plan.problems(), PackedStringArray([ShipPlan.COVERED]), "but not all of it")
	plan.remove(&"hull2")
	plan.parts.push_front(plan.parts.pop_back())     # the engines first in the list, then a hull over them
	plan.add(lib[&"hull1"], Vector2i(6, 5))
	check(plan.problems().has(ShipPlan.ON_BELL), "a hull's foot on the engines: the cell has a bell")
	plan.remove(&"hull1")
	# it is the part on top that is judged: a fin wholly on the hull may not go down, but one
	# that was there first may be covered, and a hull may have a part half on it at each side
	plan.add(lib[&"fin"], Vector2i(5, 5))
	eq(plan.problems(), PackedStringArray([ShipPlan.COVERED]), "a fin wholly on the hull")
	plan.parts.push_front(plan.parts.pop_back())
	check(plan.ok(), "the same fin under the hull: %s" % plan.problems())
	plan.remove(&"fin")
	plan.add(lib[&"hull2"], Vector2i(4, 4))
	plan.add(lib[&"hull2b"], Vector2i(7, 4))
	check(plan.ok(), "four of the hull's six cells are under other parts, and it is still right: %s" % plan.problems())
	plan.remove(&"hull2")
	plan.remove(&"hull2b")
	# a booster: its point (kept clear) and its body may overlap, its bell end may not
	plan.add(lib[&"booster"], Vector2i(4, 3))        # point at 4,3; body 4,4; bell 4,5: beside the hull
	plan.add(lib[&"bigwing"], Vector2i(3, 2))        # .1 / 1# / ##: its hull at 4,3 4,4 3,4 and wedges 4,2 3,3
	check(plan.ok(), "a wing over a booster's point and body: %s" % plan.problems())
	plan.find(&"bigwing").at = Vector2i(3, 3)        # a row lower: 4,5 is the booster's bell end
	check(plan.problems().has(ShipPlan.ON_BELL), "not over its bell end")
	# joined by overlapping alone: a part that shares a cell and touches nothing else
	var two := ShipPlan.new()
	two.add({"id": &"a", "cabin": true, "rows": ["##"]}, Vector2i(0, 0))
	two.add({"id": &"b", "rows": ["#", "E"]}, Vector2i(1, 0))
	check(two.ok(), "sharing a cell joins: %s" % two.problems())


func test_flip_top_for_bottom() -> void:
	var lib := ShipSpecs.library()
	var plan := ShipPlan.new()
	var wing := plan.add(lib[&"bigwing"], Vector2i(2, 2), false, true)       # .1 / 1# / ## turned over: ## / 4# / .4
	eq(wing.rows(), PackedStringArray(["##", "4#", ".4"]), "rows from the bottom up, each wedge turned over")
	wing.flip = true
	eq(wing.rows(), PackedStringArray(["##", "#3", "3."]), "and mirrored as well")
	var fin := plan.add(lib[&"delta"], Vector2i(6, 2), false, true)
	eq(fin.hull_cells().keys(), [Vector2i(7, 2)], "a delta fin's one hull cell is at the top")
	check(not plan.add(lib[&"booster"], Vector2i(9, 2), false, true).flip_v, "a part with a bell is not turned over")
	check(not ShipPlan.can_upend(lib[&"engine2"]) and ShipPlan.can_upend(lib[&"spire3"]), "engines stay bell down; a nose may hang")
	var back := ShipPlan.new()
	back.load_data(plan.to_data(), lib)
	check(back.find(&"bigwing").flip_v and back.find(&"bigwing").flip and back.find(&"delta").flip_v and not back.find(&"booster").flip_v, "saved and loaded")
	eq(back.rows(), plan.rows(), "the same ship")
	check(ShipPlan.anvil().is_anvil(), "the Anvil is the Anvil")
	var odd := ShipPlan.anvil()
	odd.find(&"cargo").flip_v = true
	check(not odd.is_anvil(), "not with a part turned over")


func test_cabin_and_engines() -> void:
	var plan := ShipPlan.anvil()
	plan.remove(&"base")
	check(not plan.problems().has(ShipPlan.NO_CABIN), "the nose has a window: it is a cabin too")
	plan.remove(&"nose")
	check(plan.problems().has(ShipPlan.NO_CABIN), "no cabin without the base or the nose")
	check(not plan.remove(&"base"), "it was only there once")
	plan = ShipPlan.anvil()
	plan.remove(&"engines")
	eq(plan.problems(), PackedStringArray([ShipPlan.NO_ENGINES]), "no engines")
	# the engines on top of the ship: everything is under them
	plan = ShipPlan.anvil()
	for p in plan.parts:
		p.at += Vector2i(0, 1)
	plan.find(&"engines").at = Vector2i(0, 0)
	plan.find(&"nose").at = Vector2i(0, 1)
	check(plan.problems() == PackedStringArray([ShipPlan.BLOCKED]), "nothing can be under an engine: %s" % plan.problems())
	check(not plan.ok(), "so it may not be built")
	check(not ShipPlan.new().ok(), "nor may nothing at all")


func test_flip() -> void:
	var plan := ShipPlan.new()
	var p := plan.add({"id": &"x", "rows": ["1#.", "E#4"]}, Vector2i(2, 3), true)
	eq(p.rows(), PackedStringArray([".#2", "3#E"]), "mirrored, wedges and all")
	eq(p.cells().get(Vector2i(4, 4)), "E", "the bell is at the other end")
	eq(plan.rows(), PackedStringArray(["#2", "3#E"].map(func(r: String) -> String: return r if r.length() == 3 else "." + r)), "and the plan's rows start at its bounds")
	# the Anvil's cargo, flipped, on the right of a mirrored ship
	var cargo := ShipPlan.new().add(_section(&"cargo"), Vector2i.ZERO, true)
	eq(cargo.rows(), PackedStringArray(["#S#", "DS#"]), "the cargo's door changes sides")


func test_round_trip() -> void:
	var library: Dictionary[StringName, Dictionary] = {}
	for s in ShipSpecs.anvil_sections():
		library[s["id"]] = s
	var plan := ShipPlan.anvil()
	plan.find(&"cargo").flip = true
	plan.find(&"nose").at = Vector2i(3, 0)
	var back := ShipPlan.new()
	back.load_data(plan.to_data() + [{"id": "ghost", "at": [0, 0]}, "x", {"id": "nose", "at": [9, 9]}], library)
	eq(back.parts.size(), 4, "four parts: one it does not know, rubbish and a second nose are skipped")
	eq(back.find(&"nose").at, Vector2i(3, 0), "where they were")
	check(back.find(&"cargo").flip and not back.find(&"base").flip, "flipped as they were")
	eq(back.rows(), plan.rows(), "the same ship")


func test_parts_carry_their_own_numbers() -> void:
	var plan := ShipPlan.anvil()
	var total_mass := 0.0
	for p in plan.parts:
		total_mass += float(p.stats()["mass"])
	near(total_mass, 10.0, 0.0001, "the sections' masses are the Anvil's")
	eq(plan.find(&"engines").stats()["engine_slots"], 3, "the engines section brings the three engine slots")
	near(float(plan.find(&"engines").stats()["thrust"]), 1500.0, 0.001, "and all the bare thrust")
	near(float(plan.find(&"nose").stats()["thrust"]), 0.0, 0.001, "the nose none")
	# a special part: a tank section that carries far more fuel than its size, and is heavy
	var tank := {"id": &"tank", "rows": ["##", "##"], "stats": {"fuel": 30.0, "mass": 4.0}}
	plan.add(tank, Vector2i(6, 2))
	var def := plan.hull_def()
	near(def.fuel, 24.0 + 30.0, 0.001, "its fuel is added as its spec says")
	near(def.mass, 10.0 + 4.0, 0.001, "and its mass")
	eq(def.open_slots, 7, "its cells still count towards slots (32 cells: 6.4, rounded up)")
	near(def.turn_accel, 6.0 / sqrt(1.4), 0.001, "and the heavier ship turns more slowly")
	near(def.thrust, 1500.0, 0.001, "with no more thrust")


func test_one_hull_from_the_parts() -> void:
	var spec := ShipPlan.anvil().spec("ANVIL")
	eq(PackedStringArray(spec["rows"]), PackedStringArray(ShipSpecs.anvil()["rows"]), "the Anvil's rows")
	eq((spec["shapes"] as Array).size(), 0, "no fin on any section: the fins are parts of their own (cut C)")
	eq((spec["features"] as Array).size(), 1, "and the nose's window")
	for s in ShipSpecs.anvil_sections():
		check(not s.has("shapes"), "%s is a plain block" % s["id"])
		check(PackedStringArray(s["rows"])[0].length() == 3 or PackedStringArray(s["rows"])[0].length() == 6, "%s is three cells wide or the Anvil's six" % s["id"])
	# with its two fins put beside it the Anvil is still one ship that may be built
	var finned := ShipPlan.anvil(Vector2i(2, 0))
	var fins := ShipSpecs.anvil_fins()
	for i in fins.size():
		var fin := ShipSpecs.site_spec(&"delta")
		fin["id"] = StringName("fin%d" % i)
		finned.add(fin, Vector2i(2, 0) + (fins[i][0] as Vector2i), fins[i][1])
	eq(finned.problems(), PackedStringArray(), "the Anvil with a delta fin each side breaks no rule")
	eq(finned.bounds().size, Vector2i(8, 5), "each fin's one hull cell is beside a leg of the engines")
	# a part's fin goes where the part goes
	var with_fin := ShipPlan.new()
	with_fin.add({"id": &"c", "rows": ["#S", "#S"], "shapes": [[0.0, 0.0, -1.0, 2.0, 0.0, 2.0]]}, Vector2i(0, 2))
	eq(with_fin.spec()["shapes"][0], [0.0, 0.0, -1.0, 2.0, 0.0, 2.0], "measured from the plan's own corner")
	# flipped and moved to the right: the fin points the other way
	var plan := ShipPlan.new()
	plan.add({"id": &"cargo", "rows": ["#S", "#S"], "shapes": [[0.0, 0.0, -1.0, 2.0, 0.0, 2.0]], "features": [{"type": "cannon", "x": 0.0, "y": 1.0, "r": 0.3, "deg": -150.0}]}, Vector2i(4, 1), true)
	plan.add({"id": &"hull", "rows": ["####"]}, Vector2i(0, 0))
	var flipped := plan.spec()
	eq(flipped["shapes"][0], [2.0 + 4.0, 2.0 + 1.0, 3.0 + 4.0, 2.0 + 1.0, 2.0 + 4.0, 0.0 + 1.0], "mirrored across its two cells, moved, wound the same way")
	eq([flipped["features"][0]["x"], flipped["features"][0]["y"], flipped["features"][0]["deg"]], [6.0, 2.0, 330.0], "a gun on its left wall is on its right wall, pointing the other way")


func test_feet_on_the_same_spot() -> void:
	var base := Structures.Placement.new()
	base.cell = Vector2i(100, 50)
	eq(Structures.ship_cell_for(base, Structures.ANVIL_TILES), Structures.ship_cell(base), "the Anvil stands where it always did")
	var tall := Structures.ship_cell_for(base, Vector2i(12, 14))
	eq(tall, Structures.ship_cell(base) + Vector2i(0, -4), "a taller ship rises from the same feet")
	var wide := Structures.ship_cell_for(base, Vector2i(28, 10))
	eq(wide, Structures.ship_cell(base) + Vector2i(-8, 0), "a wider one spreads evenly either side")


func test_a_ship_changes_hull() -> void:
	var ship := Ship.new(ShipPlan.anvil().hull_def())
	check(ship.fit(0, Item.make(&"engine", 1)) == null, "an engine in the first engine slot")
	check(ship.fit(2, Item.make(&"engine", 0)) == null, "and one in the third")
	check(ship.fit(3, Item.make(&"tank", 2)) == null, "a tank in the first open slot")
	# a pod: one bell, and the five open slots every ship has at least. Slot 0 is still an engine slot, slots 1 to 5 are now open.
	var pod := ShipPlan.new()
	pod.add({"id": &"pod", "cabin": true, "rows": ["##", "#E"]}, Vector2i.ZERO)
	var loose := ship.set_hull(pod.hull_def())
	eq(ship.hull.slot_count(), 6, "six slots now: its engine's and the five open ones every ship has")
	eq(ship.item(0).rarity, 1, "the engine in slot 0 stays")
	eq(loose.size(), 1, "the other engine has no engine slot: handed back for the store")
	eq(ship.modules().size(), 2, "the first engine and the tank still fitted")
	eq(ShipSpecs.library().size(), 4 + ShipSpecs.test_parts().size() + 3 + ShipSpecs.ship_pieces().size() + (ShipSpecs.part_kinds().size() + 1 + 3 + ShipSpecs.ship_pieces().size()) * ShipSpecs.SITE_NUMBERS, "(his three ships that are one part and his pieces are found in sites too; the three whole ships that are cut are no parts) the parts library is the Anvil's four sections, the test set, Joey's whole ships and the pieces of those that are cut, and every part a site can hold, the pod among them")


func test_the_anvil_anywhere() -> void:
	var plan := ShipPlan.anvil(ShipPlan.SNAP_AT)
	check(plan.is_anvil(), "the Anvil in the middle of the grid is still the Anvil")
	check(plan.ok(), "and fits there")
	eq(plan.bounds(), Rect2i(ShipPlan.SNAP_AT, Vector2i(6, 5)), "centred: four cells in from each side, two from the top")
	plan.find(&"cargo").flip = true
	check(not plan.is_anvil(), "with a part flipped it is not")
	plan = ShipPlan.anvil()
	plan.shift(Vector2i(3, 1))
	check(plan.is_anvil() and plan.find(&"nose").at == Vector2i(3, 1), "slid, every part moves together")
	plan.remove(&"nose")
	check(not plan.is_anvil(), "three parts are not the Anvil")
	check(not ShipPlan.new().is_anvil(), "nor is nothing")


## Joey's own ships, from his art (docs/tech-spec-ships.md section 2): each a part that is a whole ship.
func test_whole_ships() -> void:
	var ships := ShipSpecs.whole_ships()
	eq(ships.size(), 6, "six of them")
	var kinds := {}
	for kind in ShipSpecs.part_kinds():
		kinds[kind["id"]] = true
	for spec in ships:
		var id := String(spec["id"])
		check(not kinds.has(spec["id"]), "%s is not a kind the sites are dealt from: the world is as it was" % id)
		if ShipSpecs.retired(spec["id"]):            # found in pieces: no part any more (docs/tech-spec-m5.md step 14)
			check(ShipSpecs.site_spec(spec["id"]).is_empty() and not ShipSpecs.is_part_kind(spec["id"]) and not ShipSpecs.library().has(spec["id"]), "%s is found in pieces: whole, it is no part and lies in no site" % id)
			eq(ShipSpecs.whole_ship(spec["id"])["name"], spec["name"], "%s whole is still known by name, for the catalogue" % id)
		else:
			check(bool(ShipSpecs.site_spec(spec["id"]).get("whole", false)) and ShipSpecs.is_part_kind(spec["id"]), "%s can lie in a site of its own, as a whole ship the drones can fetch" % id)
			check(ShipSpecs.library().has(spec["id"]) and ShipSpecs.library().has(StringName("%s.8" % id)), "%s is in the library, and by a site's id" % id)
		var rows := PackedStringArray(spec["rows"])
		var tiles := PackedStringArray(spec["tiles"])
		var cells := Vector2i(rows[0].length(), rows.size())
		for row in rows:
			eq(row.length(), cells.x, "%s: every row is as wide as the first" % id)
		check(cells.x <= ShipPlan.GRID.x and cells.y <= ShipPlan.GRID.y, "%s fits the blueprint grid (%s)" % [id, cells])
		# its solid tiles are its picture's, two to a cell each way; a cell is hull where any of its tiles is solid
		var fp := ShipSpecs.footprint(spec)
		eq(fp["size"], cells * 2, "%s: its footprint is its cells, in tiles" % id)
		for r in cells.y:
			for c in cells.x:
				var any := false
				for t in 4:
					any = any or tiles[r * 2 + t / 2][c * 2 + t % 2] == "#"
				eq(rows[r][c] != ".", any, "%s: cell %d,%d is hull where a tile of it is solid" % [id, c, r])
		# its picture is its cells exactly, with its engines hanging below them as a hull's bells do
		var picture := ShipSpecs.picture(spec, Color.WHITE, Color.GRAY, Color.BLACK, Color.YELLOW, 1)
		eq(picture.get_size(), cells * HullBuilder.CELL + Vector2i(0, 24), "%s: its picture is its cells and 24 px of engines under them" % id)
		eq(ShipSpecs.origin_px(spec), Vector2i.ZERO, "%s: its top-left cell is its picture's corner" % id)
		check(not picture.get_region(Rect2i(0, picture.get_height() - 1, picture.get_width(), 1)).is_invisible(), "%s stands on the last row of its picture" % id)
		# a flame for each engine slot, under the picture or inside it, never beside it
		var nozzles := ShipPlan.nozzles(spec)
		eq(nozzles.size(), int(spec["stats"]["engine_slots"]), "%s: a nozzle for each engine slot" % id)
		for at in nozzles:
			check(at.x > 0.0 and at.x < cells.x and at.y > 0.0 and at.y <= cells.y + 0.1, "%s: the nozzle at %s is under its hull" % [id, at])
		# alone on the blueprint it is a ship
		var plan := ShipPlan.new()
		plan.add(spec, Vector2i(2, 2))
		eq(plan.problems(), PackedStringArray(), "%s alone may be built" % id)
		var hull := plan.hull_def()
		eq(hull.engine_slots, int(spec["stats"]["engine_slots"]), "%s: its engine slots are its own" % id)
		check(is_equal_approx(hull.thrust, float(spec["stats"]["thrust"])), "%s: and its thrust" % id)
		check(not ShipPlan.can_upend(spec), "%s cannot be turned top for bottom: it has bells" % id)
	# flipped left to right it is still a ship
	var flipped := ShipPlan.new()
	flipped.add(ships[0], Vector2i(2, 2), true)
	check(flipped.ok(), "the first, flipped, may be built")
	# on the pad its solid tiles are its picture's, not its cells' (step 2): the plan's footprint
	# is the ship's own, cut to its hull cells; mirrored when it is flipped; and a part of the
	# kit built on beside it is solid by its cells, as ever
	for spec in ships:
		var id := String(spec["id"])
		var alone := ShipPlan.new()
		alone.add(spec, Vector2i(2, 2))
		var own := ShipSpecs.footprint(spec)
		var got := ShipSpecs.footprint(alone.spec())
		var cut := (alone.bounds().position - Vector2i(2, 2)) * 2      # its rows may begin with empty ones: the plan's bounds do not
		eq(got["size"], alone.bounds().size * 2, "%s: the plan's footprint is its hull cells, in tiles" % id)
		var same := true
		var filled := 0
		for y in int(got["size"].y):
			for x in int(got["size"].x):
				same = same and got["solid"][y * got["size"].x + x] == own["solid"][(y + cut.y) * own["size"].x + x + cut.x]
				filled += got["solid"][y * got["size"].x + x]
		check(same, "%s: built alone, it is solid where its picture is" % id)
		check(filled < got["size"].x * got["size"].y, "%s: and not everywhere in its cells" % id)
		var turned := ShipPlan.new()
		turned.add(spec, Vector2i(2, 2), true)
		var mirror := ShipSpecs.footprint(turned.spec())
		var mirrored := true
		for y in int(got["size"].y):
			for x in int(got["size"].x):
				mirrored = mirrored and mirror["solid"][y * got["size"].x + x] == got["solid"][y * got["size"].x + got["size"].x - 1 - x]
		check(mirrored, "%s: flipped, its solid tiles are mirrored" % id)
	var with_kit := ShipPlan.new()
	with_kit.add(ships[0], Vector2i(3, 2))                # the Interceptor, a plain hull cell beside its left wing root
	with_kit.add(ShipSpecs.library()[&"hull1"], Vector2i(3, 2))
	var both := ShipSpecs.footprint(with_kit.spec())
	var corner := Vector2i(3, 2) - with_kit.bounds().position
	check(both["solid"][corner.y * 2 * both["size"].x + corner.x * 2] == 1, "a kit part built onto a whole ship is solid by its cells")
	var plain_plan := ShipPlan.anvil()
	check(not plain_plan.spec().has("tiles"), "a ship of plain parts has no tiles of its own: its footprint is its rows', as it was")


## The catalogue of whole ships (docs/tech-spec-ships.md section 5).
func test_the_catalogue() -> void:
	var lib := ShipSpecs.library()
	var list := ShipCatalogue.entries()
	eq(list.size(), 2 + ShipSpecs.whole_ships().size(), "the Anvil, the pod and Joey's six")
	eq(list[0]["id"], &"anvil", "the Anvil first")
	eq(list[1]["id"], &"pod", "then the pod")
	var none: Array[StringName] = []
	var base_only: Array[StringName] = [&"base"]
	var anvil := ShipCatalogue.entry(&"anvil")
	var pod := ShipCatalogue.entry(&"pod")
	var heavy := ShipCatalogue.entry(&"heavy")
	# at the start: the base is all there is
	eq(ShipCatalogue.state(anvil, base_only, none, lib), ShipCatalogue.FOUND, "with only the base, the Anvil is found, not here")
	eq(ShipCatalogue.parts_here(anvil, base_only, lib), 1, "one of its four parts")
	check(ShipCatalogue.plan(anvil, base_only, lib) == null, "and cannot be laid out")
	eq(ShipCatalogue.state(pod, base_only, none, lib), ShipCatalogue.NOT_FOUND, "the pod is not found")
	eq(ShipCatalogue.state(heavy, base_only, none, lib), ShipCatalogue.NOT_FOUND, "nor the Heavy")
	# seen in the ground: found
	var seen: Array[StringName] = [&"pod", &"nose"]
	eq(ShipCatalogue.state(pod, base_only, seen, lib), ShipCatalogue.FOUND, "the pod seen in the ground is found")
	check(ShipCatalogue.plan(pod, base_only, lib) == null, "and cannot be laid out until it is fetched")
	# fetched: a site's part is of its kind
	var with_pod: Array[StringName] = [&"base", &"pod.6"]
	eq(ShipCatalogue.part_for(&"pod", with_pod, lib), &"pod.6", "the pod from its site is the pod")
	eq(ShipCatalogue.state(pod, with_pod, none, lib), ShipCatalogue.HERE, "fetched, it is here")
	var laid := ShipCatalogue.plan(pod, with_pod, lib)
	check(laid != null and laid.parts.size() == 1 and laid.parts[0].id == &"pod.6" and laid.problems().is_empty(), "and is laid out as a ship that may be built")
	# all four sections: the Anvil is here, laid out where SNAP has it
	var all_four: Array[StringName] = [&"base", &"nose", &"cargo", &"engines"]
	eq(ShipCatalogue.state(anvil, all_four, none, lib), ShipCatalogue.HERE, "all four sections: the Anvil is here")
	var snapped := ShipCatalogue.plan(anvil, all_four, lib)
	check(snapped != null and snapped.is_anvil() and snapped.bounds().position == ShipPlan.SNAP_AT, "laid out as the Anvil, where SNAP puts it")
	# each of Joey's ships, handed out whole or in its pieces: here, and laid out inside the grid
	for spec in ShipSpecs.whole_ships():
		var e := ShipCatalogue.entry(spec["id"])
		var own: Array[StringName] = []
		own.assign(e["parts"])
		eq(ShipCatalogue.state(e, own, none, lib), ShipCatalogue.HERE, "%s in the fabricator is here" % spec["id"])
		var one := ShipCatalogue.plan(e, own, lib)
		check(one != null and one.problems().is_empty(), "%s is laid out as a ship that may be built" % spec["id"])
	check(ShipCatalogue.entry(&"nothing").is_empty() and ShipCatalogue.plan({}, all_four, lib) == null, "a ship there is not is nothing")


## A part half a cell over (Joey, 2026-11-22: "a half or full click over so noses are easier to center").
func test_half_a_cell_over() -> void:
	var lib := ShipSpecs.library()
	var hull := {"id": &"h", "rows": ["####", "####"]}            # four wide
	var nose := {"id": &"n", "cabin": true, "rows": ["###"]}      # three wide: never centred on it by whole cells
	var engines := {"id": &"e", "rows": ["EEEE"]}
	var plan := ShipPlan.new()
	plan.add(hull, Vector2i(4, 3))
	plan.add(engines, Vector2i(4, 5))
	var top := plan.add(nose, Vector2i(4, 2), false, false, true)
	eq(top.x2(), 9, "its left edge is at four and a half cells")
	eq(plan.problems(), PackedStringArray(), "a nose half a cell over, centred on the hull, may be built")
	eq(plan.bounds(), Rect2i(4, 2, 4, 4), "it stays inside the hull's width")
	var fp := ShipSpecs.footprint(plan.spec())
	eq(fp["size"], Vector2i(8, 8), "the ship is eight tiles wide")
	var line := ""
	for x in 8:
		line += "#" if fp["solid"][x] != 0 else "."
	eq(line, ".######.", "and the nose's tiles are one tile in from each side: centred")
	eq(plan.hull_def().engine_slots, 4, "its numbers are its parts', as ever")
	# the rules are counted in half cells
	var apart := ShipPlan.new()
	apart.add(hull, Vector2i(4, 3))
	apart.add(nose, Vector2i(8, 3), false, false, true)           # half a cell clear of the hull's right side
	check(apart.problems().has(ShipPlan.APART), "half a cell away is not touching")
	apart.parts[1].half = false
	check(not apart.problems().has(ShipPlan.APART), "beside it, it is")
	var over := ShipPlan.new()
	over.add(hull, Vector2i(4, 3))
	over.add({"id": &"s", "rows": ["#"]}, Vector2i(7, 3), false, false, true)      # half on the hull, half off
	check(not over.overlap_problems().has(ShipPlan.COVERED), "half of a part on another is allowed")
	over.parts[1].half = false
	check(over.overlap_problems().has(ShipPlan.COVERED), "all of it is not")
	var under := ShipPlan.new()
	under.add({"id": &"c", "cabin": true, "rows": ["##"]}, Vector2i(4, 2))
	under.add({"id": &"e1", "rows": ["E"]}, Vector2i(4, 3))
	under.add({"id": &"b", "rows": ["#"]}, Vector2i(4, 4), false, false, true)      # half under the engine
	check(under.problems().has(ShipPlan.BLOCKED), "half a cell under an engine is under it")
	var edge := ShipPlan.new()
	edge.add({"id": &"w", "cabin": true, "rows": ["#E"]}, Vector2i(ShipPlan.GRID.x - 2, 2), false, false, true)
	check(edge.problems().has(ShipPlan.OUTSIDE), "half a cell off the grid is outside it")
	# an engine half a cell over: its flame is too
	var lit := ShipPlan.new()
	lit.add({"id": &"c", "cabin": true, "rows": ["##"]}, Vector2i(4, 2))
	lit.add({"id": &"e1", "rows": ["E"]}, Vector2i(4, 3), false, false, true)
	var flames := ShipPlan.nozzles(lit.spec())
	check(flames.size() == 1 and is_equal_approx(flames[0].x, 1.0) and is_equal_approx(flames[0].y, 2.0), "the flame is under the engine where it sits (%s)" % [flames])
	# saved and read back
	var back := ShipPlan.new()
	var small: Dictionary[StringName, Dictionary] = {&"h": hull, &"n": nose, &"e": engines}
	back.load_data(plan.to_data(), small)
	check(back.find(&"n").half and not back.find(&"h").half, "half a cell over is saved with the part")
	check(not plan.is_anvil(), "and such a plan is never the Anvil")
	# his screenshot: the Rocket's nose cone (three wide) on the Needle's neck (its hull two wide), centred
	var mixed := ShipPlan.new()
	mixed.add(lib[&"needle_neck"], Vector2i(5, 5))
	mixed.add(lib[&"needle_body"], Vector2i(4, 7))
	mixed.add(lib[&"needle_engines"], Vector2i(4, 12))
	mixed.add(lib[&"rocket_nose"], Vector2i(5, 2), false, false, true)
	eq(mixed.problems(), PackedStringArray(), "the Rocket's nose cone centred on the Needle may be built")
	var tiles := PackedStringArray(mixed.spec()["tiles"])
	eq(tiles[2].find("#"), tiles[2].length() - 1 - tiles[2].rfind("#"), "its solid tiles are as far from one side of the ship as from the other (%s)" % tiles[2])


## His ships that are found in pieces (docs/tech-spec-m5.md section 8 and step 3).
func test_ship_pieces() -> void:
	var lib := ShipSpecs.library()
	var kinds := {}
	for kind in ShipSpecs.part_kinds():
		kinds[kind["id"]] = true
	var cut: Array[StringName] = [&"rocket", &"needle", &"heavy"]
	eq(ShipSpecs.ship_pieces().size(), 12, "three ships in four pieces each")
	for ship in cut:
		var pieces := ShipSpecs.pieces_of(ship)
		eq(pieces.size(), 4, "%s is in four pieces" % ship)
		var whole := ShipSpecs.whole_ship(ship)
		check(ShipSpecs.retired(ship) and not lib.has(ship), "%s whole is retired: not in the library" % ship)
		var have: Array[StringName] = []
		for i in pieces.size():
			var spec := pieces[i]
			var id := String(spec["id"])
			have.append(spec["id"])
			check(lib.has(spec["id"]) and not kinds.has(spec["id"]), "%s is in the library and is not a kind the sites are dealt from" % id)
			check(ShipSpecs.is_part_kind(spec["id"]) and not bool(spec.get("whole", false)), "%s can lie in a site of its own, as a part" % id)
			eq(bool(spec.get("cabin", false)), i == 0, "%s: the top piece is the one to fly from" % id)
			var rows := PackedStringArray(spec["rows"])
			var tiles := PackedStringArray(spec["tiles"])
			var cells := Vector2i(rows[0].length(), rows.size())
			var widest := 0
			for r in cells.y:
				eq(rows[r].length(), cells.x, "%s: every row is as wide as the first" % id)
				for c in cells.x:
					var any := false
					for t in 4:
						any = any or tiles[r * 2 + t / 2][c * 2 + t % 2] == "#"
					eq(rows[r][c] != ".", any, "%s: cell %d,%d is hull where a tile of it is solid" % [id, c, r])
				var line := rows[r].replace("B", "#")
				if line.contains("#"):
					widest = maxi(widest, line.rfind("#") - line.find("#") + 1)
			eq(ShipSpecs.crated(spec), widest > 3, "%s: crated where it lies if its hull is wider than three cells (%d)" % [id, widest])
			var last := i == pieces.size() - 1
			var picture := ShipSpecs.picture(spec, Color.WHITE, Color.GRAY, Color.BLACK, Color.YELLOW, 1)
			eq(picture.get_size(), cells * HullBuilder.CELL + Vector2i(0, 24 if last else 0), "%s: its picture is its cells%s" % [id, ", and 24 px of engines under the last" if last else ""])
			eq(ShipPlan.nozzles(spec).size(), int(whole["stats"]["engine_slots"]) if last else 0, "%s: the bells are all on the last piece" % id)
			eq(ShipPlan.can_upend(spec), not last, "%s: only a piece with bells cannot be turned top for bottom" % id)
		# one piece is not a ship; the four laid out as the catalogue has them are the ship that was flown whole
		var alone := ShipPlan.new()
		alone.add(pieces[0], Vector2i(4, 2))
		check(not alone.ok(), "%s: its nose alone is not a ship" % ship)
		var e := ShipCatalogue.entry(ship)
		eq((e["parts"] as Array).size(), 4, "%s: the catalogue has it as its four pieces" % ship)
		var none: Array[StringName] = []
		var three := have.slice(0, 3)
		eq(ShipCatalogue.state(e, three, none, lib), ShipCatalogue.FOUND, "%s: three of four is found, not here" % ship)
		eq(ShipCatalogue.state(e, none, [have[2]] as Array[StringName], lib), ShipCatalogue.FOUND, "%s: a piece seen in the ground is the ship found" % ship)
		var plan := ShipCatalogue.plan(e, have, lib)
		check(plan != null and plan.parts.size() == 4, "%s: all four here, it is laid out" % ship)
		eq(plan.problems(), PackedStringArray(), "%s: and may be built" % ship)
		var own := ShipPlan.new()
		own.add(whole, Vector2i(4, 2))
		eq(plan.bounds().size, own.bounds().size, "%s: the pieces fill the cells the whole ship did" % ship)
		var hull := plan.hull_def()
		var was := own.hull_def()
		check(is_equal_approx(hull.thrust, was.thrust) and hull.engine_slots == was.engine_slots and hull.open_slots == was.open_slots, "%s: its thrust and slots are the whole ship's (%.0f, %d + %d)" % [ship, hull.thrust, hull.engine_slots, hull.open_slots])
		check(absf(hull.mass - was.mass) < 0.01 and absf(hull.fuel - was.fuel) < 0.01, "%s: and its mass and fuel (%.3f and %.3f, %.3f and %.3f)" % [ship, hull.mass, was.mass, hull.fuel, was.fuel])
		var flames := ShipPlan.nozzles(plan.spec())
		var were := ShipPlan.nozzles(own.spec())
		eq(flames.size(), were.size(), "%s: a flame for each of the whole ship's" % ship)
		for at in were:
			var near := false
			for got in flames:
				near = near or (got - at).length() < 0.05
			check(near, "%s: a flame where the whole ship has one (%s)" % [ship, at])
	# Give parts hands out the pieces, and not those three whole
	var given := {}
	for spec in ShipSpecs.given_parts():
		given[spec["id"]] = true
	for ship in cut:
		check(not given.has(ship), "%s is not handed out whole" % ship)
	check(given.has(&"interceptor") and given.has(&"heavy_engines") and given.has(&"rocket_nose"), "the whole ships and the pieces are")
	# a piece is a kit part: the Rocket's nose cone on a three-wide hull and an engine block is a ship
	var mixed := ShipPlan.new()
	mixed.add(lib[&"rocket_nose"], Vector2i(4, 2))
	for spec in ShipSpecs.test_parts():
		if spec["id"] == &"hull3":
			mixed.add(spec, Vector2i(4, 5))
		if spec["id"] == &"engine3":
			mixed.add(spec, Vector2i(4, 5 + PackedStringArray(lib[&"hull3"]["rows"]).size()))
	eq(mixed.parts.size(), 3, "a hull and an engine block from the kit")
	eq(mixed.problems(), PackedStringArray(), "the Rocket's nose cone on a ship of kit parts may be built")


func test_the_test_parts() -> void:
	var seen := {}
	for spec in ShipSpecs.test_parts():
		check(not seen.has(spec["id"]) and not ShipSpecs.anvil_blueprint().has(spec["id"]), "%s has an id of its own" % spec["id"])
		seen[spec["id"]] = true
		var width := String(spec["rows"][0]).length()
		for row: String in spec["rows"]:
			eq(row.length(), width, "%s: every row is as wide as the first" % spec["id"])
		check(HullBuilder.build(ShipSpecs.drawn(spec), Color.WHITE, Color.GRAY, Color.BLACK, Color.WHITE, 1).get_width() > 0, "%s can be drawn" % spec["id"])
	# what you see is what it fills: no picture reaches past its own cells, but for a bell underneath
	for spec in ShipSpecs.test_parts():
		var size := Vector2i(String(spec["rows"][0]).length(), (spec["rows"] as Array).size()) * HullBuilder.CELL
		var picture := HullBuilder.build(ShipSpecs.drawn(spec), Color.WHITE, Color.GRAY, Color.BLACK, Color.WHITE, 1).get_size()
		var bells := 0
		for row: String in spec["rows"]:
			bells += row.count("E")
		check(picture.x <= size.x + 2 * HullBuilder.PAD, "%s is no wider than its cells (%d px for %d)" % [spec["id"], picture.x, size.x])
		check(picture.y <= size.y + 2 * HullBuilder.PAD + (28 if bells > 0 else 0), "%s is no taller than its cells and its bell (%d px for %d)" % [spec["id"], picture.y, size.y])
		for flat: Array in spec.get("shapes", []):
			for i in range(0, flat.size() - 1, 2):
				check(float(flat[i]) >= 0.0 and float(flat[i]) <= size.x / HullBuilder.CELL and float(flat[i + 1]) >= 0.0 and float(flat[i + 1]) <= size.y / HullBuilder.CELL,
						"%s: its shape stays inside its own cells (%s, %s)" % [spec["id"], flat[i], flat[i + 1]])
	# a ship of the kit alone: a nose on a hull on a cargo bay on three engines, a big wing and a booster each side
	var lib := ShipSpecs.library()
	var plan := ShipPlan.new()
	plan.add(lib[&"capsule3"], Vector2i(5, 3))
	plan.add(lib[&"hull3"], Vector2i(5, 5))
	plan.add(lib[&"cargo3"], Vector2i(5, 7))
	plan.add(lib[&"engine3"], Vector2i(5, 9))
	check(plan.ok(), "a nose, a hull, a cargo bay and engines, all three wide, are a ship: %s" % plan.problems())
	plan.add(lib[&"bigwing"], Vector2i(3, 6))
	plan.add(lib[&"bigwingb"], Vector2i(8, 6), true)
	plan.add(lib[&"booster"], Vector2i(2, 7))
	plan.add(lib[&"boosterb"], Vector2i(10, 7))
	check(plan.ok(), "with a wing and a booster each side: %s" % plan.problems())
	eq(plan.bounds(), Rect2i(2, 3, 9, 7), "nine cells wide, seven tall")
	var def := plan.hull_def()
	eq(def.engine_slots, 5, "three bells and a booster each side")
	near(def.thrust, 2500.0, 0.001, "500 a bell")
	# a slim one from the same kit: one cell wide
	var slim := ShipPlan.new()
	slim.add(lib[&"cone1"], Vector2i(6, 1))
	slim.add(lib[&"hull1"], Vector2i(6, 3))
	slim.add(lib[&"hull1b"], Vector2i(6, 5))
	slim.add(lib[&"engine1"], Vector2i(6, 7))
	check(slim.ok(), "one cell wide is a ship too: %s" % slim.problems())
	eq(slim.bounds().size, Vector2i(1, 6), "a needle: the cone's point is in a cell it keeps clear, which is not hull")
	# a shaped part fills the box round its shape: a spire on a three-wide hull, a delta fin beside it
	var tall := ShipPlan.new()
	tall.add(lib[&"spire3"], Vector2i(5, 0))
	tall.add(lib[&"hull3"], Vector2i(5, 5))
	tall.add(lib[&"engine3"], Vector2i(5, 7))
	check(tall.ok(), "a spire on a hull on engines: %s" % tall.problems())
	eq(tall.filled().size() - tall.cells().size(), 9, "the spire keeps nine cells clear round its point")
	tall.add(lib[&"delta"], Vector2i(3, 4))
	check(tall.ok(), "a delta fin beside the hull joins by the one cell of it that is hull: %s" % tall.problems())
	tall.find(&"delta").at = Vector2i(4, 1)
	check(tall.ok(), "its box may lie in the spire's: its one hull cell is in a cell the spire only keeps clear: %s" % tall.problems())
	tall.find(&"delta").at = Vector2i(3, 1)
	eq(tall.problems(), PackedStringArray([ShipPlan.APART]), "beside the spire's clear cells it touches nothing: %s" % tall.problems())
	near(float(tall.find(&"spire3").stats()["mass"]), 10.0 * 6.0 / 28.0, 0.001, "a shaped part weighs by its hull cells, not its box")
	# the Anvil's nose is a cabin now: a nose and engines need no base
	var bare := ShipPlan.new()
	for section in ShipSpecs.anvil_sections():
		if section["id"] == &"nose" or section["id"] == &"engines":
			bare.add(section, Vector2i(4, 5 if section["id"] == &"nose" else 7))
	check(bare.ok(), "the Anvil's nose on its engines may be built: %s" % bare.problems())


## M4D step 16: a part from a buried site is its kind's spec under the site's id, and the
## Anvil with its own fins beside it is still the Anvil.
func test_parts_from_the_sites() -> void:
	var lib := ShipSpecs.library()
	check(lib.has(&"delta.0") and lib.has(&"booster.3") and lib.has(&"spire3.19"), "a site's part is in the library by the site's id")
	check(lib.has(&"pod.6") and not lib.has(&"wreck.10") and not lib.has(StringName("delta.%d" % ShipSpecs.SITE_NUMBERS)) and lib.has(&"rocket_nose.30") and lib[&"rocket_nose.30"]["kind"] == &"rocket_nose", "the pod is a part too, the wreck is not; a piece of his ships is; there are no more sites than SITE_NUMBERS")
	eq([lib[&"delta.1"]["id"], lib[&"delta.1"]["kind"], lib[&"delta.1"]["rows"]], [&"delta.1", &"delta", lib[&"delta"]["rows"]], "it is that kind of part, with an id of its own")
	check(ShipSpecs.is_part_kind(&"hull3") and ShipSpecs.is_part_kind(&"pod") and not ShipSpecs.is_part_kind(&"wreck") and not ShipSpecs.is_part_kind(&"nothing"), "which kinds the drones can lift")
	var plan := ShipPlan.anvil(ShipPlan.SNAP_AT)
	var fins := ShipSpecs.anvil_fins()
	plan.add(lib[&"delta.0"], ShipPlan.SNAP_AT + (fins[0][0] as Vector2i), fins[0][1])
	check(plan.is_anvil() and plan.ok(), "the Anvil with one of its fins is the Anvil, and may be built")
	plan.add(lib[&"delta.1"], ShipPlan.SNAP_AT + (fins[1][0] as Vector2i), fins[1][1])
	check(plan.is_anvil() and plan.ok(), "and with both")
	var back := ShipPlan.new()
	back.load_data(plan.to_data(), lib)
	eq(back.to_data(), plan.to_data(), "saved and loaded with its fins")
	plan.find(&"delta.1").at += Vector2i(0, -1)
	check(not plan.is_anvil(), "a fin anywhere else makes it a ship of the player's own")
	var other := ShipPlan.anvil()
	other.add(lib[&"booster.2"], Vector2i(-1, 2))
	check(not other.is_anvil(), "and so does any other part")
	check(not ShipPlan.new().is_anvil(), "nothing is not the Anvil")


## M4D step 15: the pod is a whole ship in one part.
func test_the_pod_is_a_ship() -> void:
	var lib := ShipSpecs.library()
	var pod: Dictionary = lib[&"pod.6"]
	eq(pod["rows"], ["##", "#D", "##", "4B"], "the Dart on its tail; its foot is the cell its bells hang from")
	eq(ShipSpecs.footprint(pod)["solid"], ShipSpecs.footprint(ShipSpecs.on_tail(ShipSpecs.dart()))["solid"], "it fills the tiles it always did: the world is as it was")
	check(not ShipSpecs.drawn(pod)["rows"][3].contains("B"), "HullBuilder is given plain hull there")
	var plan := ShipPlan.new()
	plan.add(pod, Vector2i(6, 8))
	eq(plan.problems(), PackedStringArray(), "alone on the blueprint it may be built: a cabin, engines, nothing under them")
	check(not plan.is_anvil() and plan.bells() == 1, "it is not the Anvil; one cell of it has bells")
	var def := plan.hull_def(&"pod", "POD")
	eq([def.engine_slots, def.thrust, def.fuel], [1, ShipSpecs.POD_THRUST, ShipSpecs.POD_FUEL], "one engine slot, and its own thrust and tank")
	near(def.thrust / ((def.mass + def.fuel) * 30.0), 500.0 / ((def.mass + 24.0 * 8.0 / 28.0) * 30.0), 0.01, "it lifts off as it did with the small tank and a booster's thrust")
	near(def.mass, 10.0 * 8.0 / 28.0, 0.001, "eight cells of hull: under a third of the Anvil's weight")
	check(def.thrust / def.mass > 1500.0 / 10.0 and def.turn_accel > ShipPlan.REF_TURN, "so it lifts a little better than the bare Anvil and turns faster")
	check(not ShipPlan.can_upend(pod), "it is not turned over: its bells stay down")
	plan.add(lib[&"hull1"], Vector2i(7, 12))
	check(plan.problems().has(ShipPlan.BLOCKED), "nothing may be put under its bells")
	plan.remove(&"hull1")
	plan.add(lib[&"booster.2"], Vector2i(5, 9))
	plan.add(lib[&"booster.3"], Vector2i(8, 9), true)
	eq(plan.problems(), PackedStringArray(), "parts may be put on it like on any hull: a booster each side")
	eq(plan.hull_def().engine_slots, 3, "and they count")


## A flame under every bell, whichever way the hull has them.
func test_a_flame_under_every_bell() -> void:
	var lib := ShipSpecs.library()
	eq(ShipPlan.nozzles(ShipSpecs.anvil()), PackedVector2Array([Vector2(1.5, 5.0), Vector2(3.5, 5.0), Vector2(4.5, 5.0)]), "the Anvil: under its three engine cells")
	var pod := ShipPlan.new()
	pod.add(lib[&"pod.6"], Vector2i(6, 8))
	var alone := ShipPlan.nozzles(pod.spec())
	eq(alone.size(), 3, "the pod alone: its three bells, which are features, not engine cells")
	for at in alone:
		check(at.x > 0.0 and at.x < 2.0 and at.y >= 3.5, "each under the pod's foot (%s)" % at)
	pod.add(lib[&"booster.2"], Vector2i(5, 9))
	eq(ShipPlan.nozzles(pod.spec()).size(), 4, "with a booster beside it: four")
	pod.find(&"pod.6").flip = true
	var mirrored := ShipPlan.nozzles(pod.spec())
	var under := 0
	for at in mirrored:
		if at.x > 1.0 and at.x < 3.0:
			under += 1
	eq(under, 3, "flipped, its bells are still under it (the pod is the second and third column now)")
