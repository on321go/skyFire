extends "res://tests/suite.gd"
## Milestone 4, step 8: where each buried section is on its way home.

const IDS: Array[StringName] = [&"nose", &"cargo", &"engines"]


func test_unknown_is_buried() -> void:
	var s := SectionState.new()
	eq(s.stage(&"nose"), SectionState.BURIED, "a section nobody has touched")
	eq(s.count(IDS, SectionState.DUG_OUT), 0, "none dug out")
	check(not s.all(IDS, SectionState.DUG_OUT), "so not all")
	eq(s.to_data(), {}, "and nothing to save")


func test_one_stage_at_a_time() -> void:
	var s := SectionState.new()
	check(not s.advance(&"nose", SectionState.IN_BEAM), "buried cannot be lifted")
	check(not s.advance(&"nose", SectionState.BURIED), "nor stay put")
	for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE, SectionState.REPAIRED]:
		check(not s.advance(&"nose", to + 1), "%s cannot be skipped" % SectionState.NAMES[to])
		check(s.advance(&"nose", to), "on to %s" % SectionState.NAMES[to])
		check(not s.advance(&"nose", to), "but not twice")
		eq(s.stage(&"nose"), to, "it is %s" % SectionState.NAMES[to])
	check(not s.advance(&"nose", SectionState.ASSEMBLED), "one section cannot be assembled alone")
	check(not s.advance(&"nose", SectionState.DUG_OUT), "and nothing goes back")
	eq(s.stage(&"cargo"), SectionState.BURIED, "the others are untouched")


func test_rise_only_in_the_beam() -> void:
	var s := SectionState.new()
	s.set_rise(&"cargo", 5.0)
	near(s.rise(&"cargo"), 0.0, 0.0001, "a buried section has not risen")
	s.advance(&"cargo", SectionState.DUG_OUT)
	s.advance(&"cargo", SectionState.IN_BEAM)
	s.set_rise(&"cargo", 12.5)
	near(s.rise(&"cargo"), 12.5, 0.0001, "in the beam it has")
	s.set_rise(&"cargo", -3.0)
	near(s.rise(&"cargo"), 0.0, 0.0001, "never below where it lay")
	s.set_rise(&"cargo", 20.0)
	s.advance(&"cargo", SectionState.AT_BASE)
	near(s.rise(&"cargo"), 0.0, 0.0001, "delivered: the rise is forgotten")


func test_assemble_needs_all_three_repaired() -> void:
	var s := SectionState.new()
	for id in IDS:
		for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE]:
			s.advance(id, to)
	eq(s.count(IDS, SectionState.AT_BASE), 3, "all three delivered")
	check(not s.assemble(IDS), "not before they are repaired")
	s.advance(&"nose", SectionState.REPAIRED)
	s.advance(&"cargo", SectionState.REPAIRED)
	check(not s.assemble(IDS), "not with one still to repair")
	eq(s.stage(&"nose"), SectionState.REPAIRED, "and a failed try changes nothing")
	s.advance(&"engines", SectionState.REPAIRED)
	check(s.assemble(IDS), "then all at once")
	check(s.all(IDS, SectionState.ASSEMBLED), "every one is part of the ship")
	check(not s.assemble(IDS), "and only once")
	check(not s.assemble([] as Array[StringName]), "nothing is not a ship")


func test_beacons() -> void:
	var s := SectionState.new()
	s.add_beacon(Vector2i(1121, 30))
	s.add_beacon(Vector2i(1060, 70))
	s.add_beacon(Vector2i(1121, 30))
	eq(s.beacons, [Vector2i(1121, 30), Vector2i(1060, 70)] as Array[Vector2i], "two, in order; the same cell once")


## Through the save's own form and through JSON, which turns every number into a float.
func test_round_trip() -> void:
	var s := SectionState.new()
	s.advance(&"nose", SectionState.DUG_OUT)
	for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM]:
		s.advance(&"cargo", to)
	s.set_rise(&"cargo", 7.25)
	for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE, SectionState.REPAIRED]:
		s.advance(&"engines", to)
	s.add_beacon(Vector2i(1060, 70))
	var json := JSON.new()
	eq(json.parse(JSON.stringify({"sections": s.to_data(), "beacons": s.beacons_to_data()})), OK, "it is JSON")
	var back := SectionState.new()
	back.load_data(json.data["sections"], json.data["beacons"])
	eq(back.stage(&"nose"), SectionState.DUG_OUT, "nose")
	eq(back.stage(&"cargo"), SectionState.IN_BEAM, "cargo")
	near(back.rise(&"cargo"), 7.25, 0.0001, "and how far it had risen")
	eq(back.stage(&"engines"), SectionState.REPAIRED, "engines")
	eq(back.beacons, [Vector2i(1060, 70)] as Array[Vector2i], "the beacon")
	eq(back.to_data(), s.to_data(), "the same again")


func test_bad_data_is_skipped() -> void:
	var s := SectionState.new()
	s.load_data({"nose": {"stage": 99}, "cargo": "lifted", "engines": {"stage": 0}, "hat": {"stage": 3}}, [[1, 2, 3], "x", [5, 6]])
	eq(s.stage(&"nose"), SectionState.BURIED, "a stage that does not exist")
	eq(s.stage(&"cargo"), SectionState.BURIED, "an entry that is not a dictionary")
	eq(s.stage(&"engines"), SectionState.BURIED, "buried is the default")
	eq(s.stage(&"hat"), SectionState.AT_BASE, "an id is not checked here: the world knows which sections it has")
	eq(s.beacons, [Vector2i(5, 6)] as Array[Vector2i], "only the well-formed beacon")
	s.clear()
	eq(s.stage(&"hat"), SectionState.BURIED, "clear forgets everything")
	eq(s.beacons.size(), 0, "beacons too")


func test_take_apart() -> void:
	var s := SectionState.new()
	for id in IDS:
		for to: int in [SectionState.DUG_OUT, SectionState.IN_BEAM, SectionState.AT_BASE, SectionState.REPAIRED]:
			s.advance(id, to)
	check(not s.take_apart(IDS), "a ship that does not stand cannot be taken apart")
	check(s.assemble(IDS), "assembled")
	check(s.take_apart(IDS), "taken apart")
	eq(s.count(IDS, SectionState.REPAIRED), 3, "every part is repaired, as it was before the build")
	eq(s.count(IDS, SectionState.ASSEMBLED), 0, "and none is in a ship")
	check(s.assemble(IDS), "and it can be built again")
