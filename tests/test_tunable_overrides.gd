extends "res://tests/suite.gd"

const PATH := "user://_test_tunables_override.json"


func test_props() -> void:
	var names: Array[String] = []
	var groups := {}
	for p in TunableOverrides.props(Tunables.new()):
		names.append(p["name"])
		groups[p["name"]] = p["group"]
	check(names.has("run_speed") and names.has("laser_tier") and names.has("haptics"), "floats, ints and switches are listed")
	check(not names.has("color_line"), "colours are not")
	eq(groups["run_speed"], "Movement", "group of run_speed")
	eq(groups["laser_range"], "Laser", "group of laser_range")


func test_flight_numbers_too() -> void:
	# the same code serves the launch toy's FlightDef
	var names: Array[String] = []
	var groups := {}
	for p in TunableOverrides.props(FlightDef.new()):
		names.append(p["name"])
		groups[p["name"]] = p["group"]
	check(names.has("thrust") and names.has("flight_gravity") and names.has("space_thrust") and names.has("reentry_pull"), "flight numbers are listed")
	check(names.has("assist_stabilise") and names.has("assist_landing"), "and the two assist switches")
	eq(groups["thrust"], "Ship", "group of thrust")
	eq(groups["assist_landing"], "Assists", "group of the assists")
	var defaults := FlightDef.new()
	var d := FlightDef.new()
	d.thrust = 900.0
	d.assist_landing = false
	eq(TunableOverrides.diff(d, defaults), {"thrust": 900.0, "assist_landing": false}, "two changes")
	var back := FlightDef.new()
	eq(TunableOverrides.apply(back, TunableOverrides.diff(d, defaults)), 2, "applied to another")
	check(back.thrust == 900.0 and not back.assist_landing, "both arrived")


func test_diff_apply_round_trip() -> void:
	var defaults := Tunables.new()
	var t := Tunables.new()
	eq(TunableOverrides.diff(t, defaults), {}, "nothing changed")
	t.run_speed = 123.5
	t.laser_tier = 2
	t.haptics = true
	eq(TunableOverrides.diff(t, defaults), {"run_speed": 123.5, "laser_tier": 2, "haptics": true}, "three changes")
	eq(TunableOverrides.write(PATH, TunableOverrides.diff(t, defaults)), OK, "write")
	var back := Tunables.new()
	eq(TunableOverrides.apply(back, TunableOverrides.read(PATH)), 3, "three applied from the file")
	near(back.run_speed, 123.5, 0.0001, "float back")
	eq(back.laser_tier, 2, "int back, though JSON made it a float")
	eq(back.haptics, true, "switch back")
	near(back.jump_velocity, defaults.jump_velocity, 0.0001, "untouched values stay at the default")
	TunableOverrides.copy(back, defaults)
	eq(TunableOverrides.diff(back, defaults), {}, "copy resets everything")
	eq(TunableOverrides.write(PATH, {}), OK, "writing no changes")
	check(not FileAccess.file_exists(PATH), "removes the file")
	eq(TunableOverrides.read(PATH), {}, "no file: no changes")


func test_bad_values_are_skipped() -> void:
	var t := Tunables.new()
	var before := t.run_speed
	eq(TunableOverrides.apply(t, {"run_speed": "fast", "no_such_number": 3.0, "haptics": 1.0}), 0, "wrong kinds and unknown names")
	near(t.run_speed, before, 0.0001, "run_speed untouched")


## The loot rates: a list of whole numbers is one number per entry.
func test_loot_table_lists() -> void:
	var defaults := LootTable.new()
	var t := LootTable.new()
	var names: Array[String] = []
	for p in TunableOverrides.props(t):
		names.append(p["name"])
		eq(p["type"], TYPE_INT, "%s is a whole number" % p["name"])
	check(names.has("one_in_dirt") and names.has("deep_from"), "the rates are listed")
	check(names.has("mix_dirt[0]") and names.has("mix_deep[4]") and not names.has("mix_deep[5]"), "and each mix as five entries")
	eq(TunableOverrides.value(t, "mix_rock[1]"), defaults.mix_rock[1], "an entry reads its own number")
	TunableOverrides.put(t, "mix_rock[3]", 9)
	TunableOverrides.put(t, "one_in_hard", 50)
	eq(t.mix_rock[3], 9, "an entry is written")
	eq(defaults.mix_rock[3], LootTable.new().mix_rock[3], "and the defaults' own list is not touched")
	eq(TunableOverrides.diff(t, defaults), {"mix_rock[3]": 9, "one_in_hard": 50}, "two changes")
	var back := LootTable.new()
	eq(TunableOverrides.apply(back, {"mix_rock[3]": 9.0, "one_in_hard": 50.0, "mix_rock[9]": 1.0}), 2, "applied from a file; an entry that does not exist is skipped")
	eq(back.mix_rock[3], 9, "the entry arrived")
	TunableOverrides.copy(back, defaults)
	eq(TunableOverrides.diff(back, defaults), {}, "copy resets the lists too")
	# and the change is what the ground rolls from
	var all_purple := LootTable.new()
	for i in 5:
		TunableOverrides.put(all_purple, "mix_dirt[%d]" % i, 100 if i == Rarity.EPIC else 0)
	var found := 0
	for i in 20000:
		var item := LootGen.roll(all_purple, 1, Vector2i(i % 1216, i / 1216), WorldGen.Tile.DIRT)
		if item != null:
			found += 1
			eq(item.rarity, Rarity.EPIC, "a changed mix changes what is rolled")
	check(found > 20, "the sample held parts (%d)" % found)
