extends "res://tests/suite.gd"
## Milestone 4D, step 2: where the fabricator is set down, and what it holds.

const PAD := Rect2i(100, 20, 12, 10)      # an Anvil standing with its feet on row 30
const RING := 1216
const KEEP := 10                          # FabricatorSite.keep_out(12)


func _flat(_x: int) -> int:
	return 30


func test_clear_of_the_widest_ship() -> void:
	eq(FabricatorSite.keep_out(12), 10, "an Anvil's pad: eight tiles for the widest ship (28), two of margin")
	eq(FabricatorSite.keep_out(28), 2, "the widest ship: the margin alone")
	eq(FabricatorSite.keep_out(40), 2, "and never less")
	var cell := FabricatorSite.find(PAD, RING, _flat)
	eq(cell, Vector2i(100 - KEEP - 3, 28), "on flat ground: the nearest place, left first, its feet on the ground")
	check(FabricatorSite.clear_of(PAD, RING, cell), "which is clear of the pad")
	check(not FabricatorSite.clear_of(PAD, RING, Vector2i(100 - 4 - 3, 28)), "where it stood when ships were 8 cells wide is not")
	check(FabricatorSite.clear_of(PAD, RING, Vector2i(112 + KEEP, 28)) and not FabricatorSite.clear_of(PAD, RING, Vector2i(112 + KEEP - 1, 28)), "and the same on the right")


func test_the_flatter_side() -> void:
	# a staircase going up to the left of the pad, level ground to its right
	var cell := FabricatorSite.find(PAD, RING, func(x: int) -> int: return 30 if x >= 100 else 30 - (100 - x))
	eq(cell, Vector2i(112 + KEEP, 28), "the level side")
	# level on the left, a pit on the right
	cell = FabricatorSite.find(PAD, RING, func(x: int) -> int: return 30 if x < 112 else 45)
	eq(cell.x, 100 - KEEP - 3, "not down a pit")


func test_further_out_for_level_ground() -> void:
	# both sides step under the nearest place; three level columns begin two tiles further out on the right
	var cell := FabricatorSite.find(PAD, RING, func(x: int) -> int: return 30 if x >= 124 else (30 if x >= 100 else 20 + (x % 3) * 4) + (x % 2))
	eq(cell, Vector2i(124, 28), "it goes out to where it can stand level")


func test_never_inside_the_keep_out() -> void:
	for seed_x in 40:
		var ground := func(x: int) -> int: return 30 + ((x * 7 + seed_x * 13) % 5) - 2
		var cell := FabricatorSite.find(PAD, RING, ground)
		check(FabricatorSite.clear_of(PAD, RING, cell), "clear of the pad and the widest ship (%d)" % seed_x)
		var top := 1 << 30
		for i in FabricatorSite.SIZE.x:
			top = mini(top, int(ground.call(cell.x + i)))
		eq(cell.y, top - FabricatorSite.SIZE.y, "standing on the highest ground under it (%d)" % seed_x)


func test_across_the_seam() -> void:
	var pad := Rect2i(RING - 14, 20, 12, 10)             # its right edge two tiles short of the seam
	var cell := FabricatorSite.find(pad, RING, func(x: int) -> int: return 30 if x >= RING - 14 else 12)
	eq(cell, Vector2i(KEEP - 2, 28), "the place to its right is the other side of the seam, x wrapped")
	check(FabricatorSite.clear_of(pad, RING, cell), "and counts as clear across it")


func test_parts_go_one_way() -> void:
	var fab := FabricatorState.new()
	check(not fab.is_set, "not set down yet")
	check(not fab.ready_to_build(), "nothing to build from nothing")
	check(fab.hold(&"base"), "the base is taken in")
	check(not fab.hold(&"base"), "once")
	eq(fab.state(&"cargo"), FabricatorState.NONE, "a part it has never seen")
	check(not fab.repair(&"base"), "a crate in the list cannot be repaired")
	check(fab.place(&"base"), "it goes on the blueprint")
	check(fab.unplace(&"base"), "and can come off again")
	check(fab.place(&"base") and fab.repair(&"base"), "placed, then repaired")
	check(not fab.unplace(&"base"), "a repaired part stays")
	check(fab.ready_to_build(), "all it holds is repaired")
	fab.hold(&"nose")
	check(not fab.ready_to_build(), "until another crate comes")
	eq(fab.ids(), [&"base", &"nose"] as Array[StringName], "in the order they came")


func test_empty_keeps_the_machine() -> void:
	var fab := FabricatorState.new()
	fab.set_down(Vector2i(7, 8))
	fab.hold(&"base")
	fab.empty()
	check(fab.is_set and fab.cell == Vector2i(7, 8), "the machine stays when the ship is built")
	eq(fab.ids(), [] as Array[StringName], "its list is empty")
	fab.clear()
	check(not fab.is_set, "a new game has no machine")


func test_load_skips_rubbish() -> void:
	var fab := FabricatorState.new()
	fab.load_data({"cell": [3], "parts": [["nose", 1], ["nose", 2], ["cargo", 9], "x", ["engines", 2]]})
	check(not fab.is_set, "half a cell is no cell")
	eq(fab.ids(), [&"nose", &"engines"] as Array[StringName], "a part named twice is held once; an unknown state is skipped")
	eq(fab.state(&"nose"), FabricatorState.PLACED, "the first word on it stands")
	eq(fab.to_data(), {"parts": [["nose", 1], ["engines", 2]]}, "and it saves without a cell")


func test_a_ship_taken_apart() -> void:
	var fab := FabricatorState.new()
	check(not fab.base_taken, "the base stands until a ship is built")
	fab.base_taken = true
	for id: StringName in [&"base", &"nose"]:
		check(fab.hold_repaired(id), "%s comes back from the ship" % id)
	check(not fab.hold_repaired(&"nose"), "once")
	check(fab.ready_to_build(), "ready to build again, nothing to pay")
	var back := FabricatorState.new()
	back.load_data(fab.to_data())
	check(back.base_taken, "that the base is gone from the pad is saved")
	eq(back.state(&"nose"), FabricatorState.REPAIRED, "with the parts as they were")
	back.clear()
	check(not back.base_taken, "and a new game has its base again")


func test_blueprint_is_the_anvil() -> void:
	# the sections' rows laid at their places give the whole ship's rows
	var whole := PackedStringArray(ShipSpecs.anvil()["rows"])
	var places := ShipSpecs.anvil_blueprint()
	var sections := ShipSpecs.anvil_sections()
	eq(places.size(), sections.size(), "a place for every section")
	var filled := 0
	for s in sections:
		var at: Vector2i = places[s["id"]]
		var rows := PackedStringArray(s["rows"])
		for r in rows.size():
			for c in rows[r].length():
				if rows[r][c] != ".":
					filled += 1
					check(whole[at.y + r][at.x + c] != ".", "%s cell %d,%d is hull in the whole ship" % [s["id"], c, r])
	var hull := 0
	for row in whole:
		hull += row.length() - row.count(".")
	eq(filled, hull, "and together they are all of it")


func test_some_parts_go_into_the_ship() -> void:
	var fab := FabricatorState.new()
	for id: StringName in [&"base", &"nose", &"tank"]:
		fab.hold_repaired(id)
	fab.release([&"base", &"nose"] as Array[StringName])
	fab.ship_built = true
	eq(fab.ids(), [&"tank"] as Array[StringName], "the part that was not on the plan stays in the list")
	eq(fab.state(&"nose"), FabricatorState.NONE, "the others are in the ship")
	var back := FabricatorState.new()
	back.load_data(fab.to_data())
	check(back.ship_built, "that a ship stands is saved")
	back.clear()
	check(not back.ship_built, "and a new game has none")
