extends "res://tests/suite.gd"
## SaveIO: round trip, overwrite, missing and broken saves, migration, set-aside.

const DIR := "user://_test_save/slot_t"

var _planet: PlanetDef = load("res://data/planets/home.tres")


func _meta() -> Dictionary:
	return {"seed": 7, "planet": "home", "gen": "abc123", "played_s": 812.5,
		"players": [{"x": 9120.0, "y": -48.0, "energy": 74.0}]}


func _clean() -> void:
	SaveIO.wipe(DIR)
	DirAccess.remove_absolute(DIR)
	DirAccess.remove_absolute(DIR.get_base_dir())


func test_round_trip() -> void:
	_clean()
	var e := WorldEdits.new(_planet, 1)
	for x in range(90, 120, 3):
		e.set_tile(Vector2i(x, e.sampler.surface_y(x) + 2), WorldGen.Tile.AIR)
	eq(SaveIO.write(DIR, _meta(), e.to_bytes()), OK, "write")
	var got := SaveIO.read(DIR)
	check(got["ok"], "read ok")
	var meta: Dictionary = got["meta"]
	eq(int(meta["version"]), SaveIO.VERSION, "version stamped")
	eq(int(meta["seed"]), 7, "seed")
	eq(String(meta["gen"]), "abc123", "gen")
	near(float(meta["played_s"]), 812.5, 0.001, "played_s")
	var players: Array = meta["players"]
	eq(players.size(), 1, "one player")
	near(float(players[0]["x"]), 9120.0, 0.001, "player x")
	near(float(players[0]["y"]), -48.0, 0.001, "player y")
	near(float(players[0]["energy"]), 74.0, 0.001, "player energy")
	eq(got["edits"], e.to_bytes(), "edits bytes")
	var b := WorldEdits.new(_planet, 1)
	b.load_bytes(got["edits"])
	eq(b.edit_count(), e.edit_count(), "edits load back")
	check(not FileAccess.file_exists(DIR.path_join("meta.json.tmp")) and not FileAccess.file_exists(DIR.path_join("edits.bin.tmp")), "no temp files left")
	_clean()


func test_overwrite() -> void:
	_clean()
	SaveIO.write(DIR, _meta(), PackedByteArray([1, 2, 3]))
	var second := _meta()
	second["played_s"] = 900.0
	eq(SaveIO.write(DIR, second, PackedByteArray([4, 5])), OK, "second write over the first")
	var got := SaveIO.read(DIR)
	near(float(got["meta"]["played_s"]), 900.0, 0.001, "newer meta")
	eq(got["edits"], PackedByteArray([4, 5]), "newer edits")
	_clean()


func test_missing_and_broken() -> void:
	_clean()
	check(not SaveIO.read(DIR)["ok"], "no save: not ok")
	check(SaveIO.read_meta(DIR).is_empty(), "no save: empty meta")
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR.path_join("meta.json"), FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	check(not SaveIO.read(DIR)["ok"], "broken json: not ok")
	f = FileAccess.open(DIR.path_join("meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": SaveIO.VERSION + 1, "seed": 1}))
	f.close()
	check(not SaveIO.read(DIR)["ok"], "a newer version: not ok")
	_clean()


func test_version_0_migrates() -> void:
	_clean()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR.path_join("meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"seed": 3, "planet": "home", "played_s": 10, "x": 100.0, "y": -20.0, "energy": 55.0}))
	f.close()
	var got := SaveIO.read(DIR)
	check(got["ok"], "version 0 fixture reads")
	var meta: Dictionary = got["meta"]
	eq(int(meta["version"]), SaveIO.VERSION, "migrated to the current version")
	var players: Array = meta["players"]
	eq(players.size(), 1, "one player")
	near(float(players[0]["x"]), 100.0, 0.001, "x moved into players")
	near(float(players[0]["energy"]), 55.0, 0.001, "energy moved into players")
	check(not meta.has("x"), "top-level x gone")
	eq(got["edits"], PackedByteArray(), "no edits file: empty")
	_clean()


## A milestone 1 or 2 save (version 1): tunnels and position kept, an empty pack, a bare
## suit, nothing in the ship or on the ground.
func test_version_1_migrates() -> void:
	_clean()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR.path_join("meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "seed": 1, "planet": "home", "gen": "abc", "played_s": 300,
		"players": [{"x": 500.0, "y": 80.0, "energy": 410.0}]}))
	f.close()
	f = FileAccess.open(DIR.path_join("edits.bin"), FileAccess.WRITE)
	f.store_buffer(PackedByteArray([7, 7, 7]))
	f.close()
	var got := SaveIO.read(DIR)
	check(got["ok"], "version 1 fixture reads")
	var meta: Dictionary = got["meta"]
	eq(int(meta["version"]), SaveIO.VERSION, "migrated to the current version")
	eq(String(meta["gen"]), "abc", "the world fingerprint is left alone")
	eq(got["edits"], PackedByteArray([7, 7, 7]), "the tunnels are left alone")
	var player: Dictionary = meta["players"][0]
	near(float(player["x"]), 500.0, 0.001, "position kept")
	near(float(player["energy"]), 410.0, 0.001, "energy kept")
	var pack := Pack.new()
	pack.load_data(player["pack"])
	eq(pack.items.size(), 0, "an empty pack")
	var suit := Suit.new()
	suit.load_data(player["suit"])
	for type in Item.TYPES:
		check(suit.item(type) == null, "nothing worn in %s" % type)
	eq((meta["stored"] as Dictionary).size(), 0, "nothing in the ship")
	eq((meta["ground"] as Array).size(), 0, "nothing on the ground")
	_clean()


## Version 2's additions go through a write and a read.
func test_loot_round_trip() -> void:
	_clean()
	var pack := Pack.new()
	pack.set_capacity(12, 100)
	pack.add_resource(&"ore", 40)
	pack.add_item(Item.make(&"scanner", Rarity.RARE))
	var suit := Suit.new()
	suit.equip(Item.make(&"laser", Rarity.EPIC))
	var meta := _meta()
	meta["players"][0]["pack"] = pack.to_data()
	meta["players"][0]["suit"] = suit.to_data()
	meta["stored"] = {"ore": 157, "ice": 12}
	meta["ground"] = [{"x": 320.5, "y": 88.0, "res": "ice", "n": 1}, {"x": 400.0, "y": 96.0, "item": ["battery", 4]}]
	eq(SaveIO.write(DIR, meta, PackedByteArray()), OK, "write")
	var got: Dictionary = SaveIO.read(DIR)["meta"]
	var pack2 := Pack.new()
	pack2.load_data(got["players"][0]["pack"])
	eq(pack2.resource(&"ore"), 40, "the pack's ore")
	check(pack2.items.size() == 1 and pack2.items[0].same_as(Item.make(&"scanner", Rarity.RARE)), "the pack's scanner")
	var suit2 := Suit.new()
	suit2.load_data(got["players"][0]["suit"])
	check(suit2.item(&"laser").same_as(Item.make(&"laser", Rarity.EPIC)), "the worn laser")
	eq(int(got["stored"]["ore"]), 157, "the ship's ore")
	var ground: Array = got["ground"]
	eq(ground.size(), 2, "two things on the ground")
	near(float(ground[0]["x"]), 320.5, 0.001, "where the ice lay")
	check(Item.from_array(ground[1]["item"]).same_as(Item.make(&"battery", Rarity.LEGENDARY)), "the orange battery on the ground")
	_clean()


func test_set_aside() -> void:
	_clean()
	SaveIO.write(DIR, _meta(), PackedByteArray([9]))
	SaveIO.set_aside(DIR)
	check(not SaveIO.read(DIR)["ok"], "set aside: nothing to load")
	check(FileAccess.file_exists(DIR.path_join("meta.stale.json")) and FileAccess.file_exists(DIR.path_join("edits.stale.bin")), "kept under stale names")
	_clean()
	check(not DirAccess.dir_exists_absolute(DIR), "cleaned up")


func test_fingerprint() -> void:
	var a := WorldGen.fingerprint(_planet, 1)
	eq(a, WorldGen.fingerprint(_planet, 1), "same world, same fingerprint")
	check(a != WorldGen.fingerprint(_planet, 2), "another seed differs")
	var moved := _planet.duplicate() as PlanetDef
	moved.wreck_dist = PackedInt32Array([40, 90, 300])
	check(a != WorldGen.fingerprint(moved, 1), "moving a hull section changes it")


## A milestone 3 save (version 2): everything kept, and no section has gone anywhere.
func test_version_2_migrates() -> void:
	_clean()
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR.path_join(SaveIO.META), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "seed": 1, "planet": "home", "gen": "abc", "played_s": 900,
		"players": [{"x": 10.0, "y": 20.0, "energy": 300.0, "pack": {"resources": {"ore": 4}, "items": [["laser", 1]]}, "suit": []}],
		"stored": {"ore": 57}, "ship_parts": {"laser:2": 4}, "ground": []}))
	f.close()
	var got := SaveIO.read(DIR)
	check(got["ok"], "version 2 fixture reads")
	var meta: Dictionary = got["meta"]
	eq(int(meta["version"]), SaveIO.VERSION, "migrated to the current version")
	eq(meta["sections"], {}, "no section has been moved")
	eq(meta["beacons"], [], "no beacons")
	eq(int(meta["stored"]["ore"]), 57, "the ship's ore is kept")
	eq(int(meta["ship_parts"]["laser:2"]), 4, "and its parts")
	var s := SectionState.new()
	s.load_data(meta["sections"], meta["beacons"])
	eq(s.stage(&"engines"), SectionState.BURIED, "every section starts where the world put it")
	_clean()


func test_sections_round_trip() -> void:
	_clean()
	var s := SectionState.new()
	s.advance(&"cargo", SectionState.DUG_OUT)
	s.advance(&"cargo", SectionState.IN_BEAM)
	s.set_rise(&"cargo", 4.5)
	s.add_beacon(Vector2i(1121, 30))
	eq(SaveIO.write(DIR, {"seed": 1, "sections": s.to_data(), "beacons": s.beacons_to_data()}, PackedByteArray()), OK, "write")
	var meta: Dictionary = SaveIO.read(DIR)["meta"]
	var back := SectionState.new()
	back.load_data(meta["sections"], meta["beacons"])
	eq(back.stage(&"cargo"), SectionState.IN_BEAM, "the cargo is still in the beam")
	near(back.rise(&"cargo"), 4.5, 0.0001, "where it had got to")
	eq(back.beacons, [Vector2i(1121, 30)] as Array[Vector2i], "and its beacon")
	_clean()


## A version 3 save with parts hanging over the base: they are crates in the fabricator,
## the base with them, and the machine has no place yet.
func test_version_3_migrates() -> void:
	var m := SaveIO.migrate({"version": 3, "seed": 1, "sections": {"cargo": {"stage": SectionState.REPAIRED},
		"nose": {"stage": SectionState.AT_BASE}, "engines": {"stage": SectionState.IN_BEAM, "rise": 3.0}}, "beacons": [[5, 6]]}, 3)
	eq(int(m["version"]), SaveIO.VERSION, "migrated to the current version")
	var fab := FabricatorState.new()
	fab.load_data(m["fabricator"])
	check(not fab.is_set, "where it stands waits for the scene")
	eq(fab.ids(), [&"base", &"cargo", &"nose"] as Array[StringName], "the base first, then what had been delivered")
	eq(fab.state(&"base"), FabricatorState.HELD, "the base is a crate in the list")
	eq(fab.state(&"cargo"), FabricatorState.REPAIRED, "a repaired section is on the blueprint, paid for")
	eq(fab.state(&"nose"), FabricatorState.HELD, "one waiting for repair is in the list")
	eq(fab.state(&"engines"), FabricatorState.NONE, "one still in the beam is not there yet")
	eq(m["sections"]["engines"]["rise"], 3.0, "and the sections themselves are untouched")
	check(not fab.base_taken, "the base still stands on the pad")


## A version 3 save whose ship already stands: the fabricator is empty.
func test_version_3_with_a_ship_migrates() -> void:
	var sections := {}
	for id: String in ["nose", "cargo", "engines"]:
		sections[id] = {"stage": SectionState.ASSEMBLED}
	var m := SaveIO.migrate({"version": 3, "seed": 1, "sections": sections, "beacons": []}, 3)
	var fab := FabricatorState.new()
	fab.load_data(m["fabricator"])
	eq(fab.ids(), [] as Array[StringName], "the parts are in the ship")
	check(not fab.is_set, "and the machine is set down when the scene starts")
	check(fab.base_taken, "the base is part of that ship: it no longer stands alone")


func test_fabricator_round_trip() -> void:
	_clean()
	var fab := FabricatorState.new()
	fab.set_down(Vector2i(1218, 13))
	fab.hold(&"base")
	fab.hold(&"cargo")
	fab.place(&"cargo")
	eq(SaveIO.write(DIR, {"seed": 1, "fabricator": fab.to_data()}, PackedByteArray()), OK, "write")
	var back := FabricatorState.new()
	back.load_data(SaveIO.read(DIR)["meta"]["fabricator"])
	check(back.is_set, "it stands")
	eq(back.cell, Vector2i(1218, 13), "where it stood")
	eq(back.ids(), [&"base", &"cargo"] as Array[StringName], "holding what it held")
	eq(back.state(&"cargo"), FabricatorState.PLACED, "as it was")
	_clean()


func test_plan_round_trip() -> void:
	_clean()
	var plan := ShipPlan.anvil()
	plan.find(&"cargo").at = Vector2i(2, 2)
	plan.find(&"cargo").flip = true
	plan.find(&"base").at = Vector2i(1, 4)
	plan.find(&"engines").at = Vector2i(0, 6)
	eq(SaveIO.write(DIR, {"seed": 1, "plan": plan.to_data()}, PackedByteArray()), OK, "write")
	var back := ShipPlan.new()
	back.load_data(SaveIO.read(DIR)["meta"]["plan"], ShipSpecs.library())
	eq(back.rows(), plan.rows(), "the same ship comes back from the file")
	check(back.find(&"cargo").flip, "with its flipped part")
	check(not SaveIO.migrate({"version": 3, "seed": 1}, 3).has("plan"), "a save from before plans has none: the game takes that as the Anvil")
	_clean()


## A version 4 save (milestone 4): its one ship is the first of the list (tech spec M5 section 9).
func test_version_4_migrates() -> void:
	var m := SaveIO.migrate({"version": 4, "seed": 7, "ship": {"hull": "anvil", "fuel": 9.5, "slots": [["engine", 1], null]},
		"fabricator": {"parts": [], "ship_built": true, "base_taken": true}, "players": [{"x": 1.0, "y": 2.0, "energy": 3.0}]}, 4)
	eq(int(m["version"]), SaveIO.VERSION, "migrated to the current version")
	check(not m.has("ship") and (m["ships"] as Array).size() == 1, "its ship is the first of the ships")
	eq(float(m["ships"][0]["fuel"]), 9.5, "with its fuel")
	eq(m["ships"][0]["slots"], [["engine", 1], null], "and what was fitted")
	eq(int(m["summary"]["ships"]), 1, "the picker's card: one ship stands")
	eq(int(m["summary"]["zone"]), 0, "at home")
	check(not (m["players"][0] as Dictionary).has("look"), "no look was saved: the game's own is worn")
	var bare := SaveIO.migrate({"version": 4, "seed": 7}, 4)
	eq(bare["ships"], [], "a save with no ship has none")
	eq(int(bare["summary"]["ships"]), 0, "and its card says so")
	var now := SaveIO.migrate({"version": 5, "seed": 7, "ships": [{"hull": "pod"}], "summary": {"ships": 2, "zone": 3}}, 5)
	eq(int(now["summary"]["zone"]), 3, "a version 5 save is left as it is")


func test_three_slots_keep_apart() -> void:
	var dirs: Array[String] = []
	for n in 3:
		dirs.append("user://test_slots/slot_%d" % n)
		SaveIO.wipe(dirs[n])
	check(SaveIO.read_meta(dirs[1]).is_empty(), "an empty slot reads as nothing")
	eq(SaveIO.write(dirs[0], {"seed": 11, "played_s": 60.0}, PackedByteArray([1])), OK, "the first slot is written")
	eq(SaveIO.write(dirs[2], {"seed": 33, "played_s": 7200.0}, PackedByteArray([3, 3])), OK, "and the third")
	eq(int(SaveIO.read_meta(dirs[0])["seed"]), 11, "the first slot is its own world")
	check(SaveIO.read_meta(dirs[1]).is_empty(), "the second is still empty")
	eq(int(SaveIO.read_meta(dirs[2])["seed"]), 33, "the third is another world")
	eq(SaveIO.read(dirs[2])["edits"], PackedByteArray([3, 3]), "with its own edits")
	SaveIO.wipe(dirs[0])
	check(SaveIO.read_meta(dirs[0]).is_empty(), "deleting the first empties it")
	eq(int(SaveIO.read_meta(dirs[2])["seed"]), 33, "and leaves the third alone")
	SaveIO.wipe(dirs[2])


## A whole Rocket, Needle or Heavy in a save becomes its four pieces (tech spec M5 step 14):
## on the blueprint where the whole ship stood, in the fabricator's list in its state.
func test_a_retired_whole_ship_becomes_its_pieces() -> void:
	var lib := ShipSpecs.library()
	var meta := _meta()
	meta["version"] = SaveIO.VERSION
	meta["plan"] = [{"id": "heavy", "at": [3, 2], "flip": false}, {"id": "delta", "at": [1, 9], "flip": true}]
	meta["fabricator"] = {"parts": [["heavy", FabricatorState.REPAIRED], ["delta", FabricatorState.PLACED], ["rocket", FabricatorState.HELD], ["hauler", FabricatorState.HELD]]}
	var m := SaveIO.migrate(meta, SaveIO.VERSION)
	var plan := ShipPlan.new()
	plan.load_data(m["plan"], lib)
	eq(plan.parts.size(), 5, "the Heavy's four pieces and the fin")
	eq(plan.find(&"delta").at, Vector2i(1, 9), "the fin is where it was")
	var have: Array[StringName] = []
	for piece in ShipSpecs.pieces_of(&"heavy"):
		have.append(piece["id"])
		eq(plan.find(piece["id"]).at, Vector2i(3, 2) + Vector2i(piece["at"]), "%s is where it was in the whole ship" % piece["id"])
	var laid := ShipCatalogue.plan(ShipCatalogue.entry(&"heavy"), have, lib)
	plan.remove(&"delta")
	eq(plan.bounds().size, laid.bounds().size, "together they are the ship the catalogue lays out")
	eq(plan.problems(), PackedStringArray(), "and it may be built")
	var whole := ShipSpecs.whole_ship(&"heavy")
	check(is_equal_approx(plan.hull_def().thrust, float(whole["stats"]["thrust"])), "with the whole ship's thrust")
	var fab := FabricatorState.new()
	fab.load_data(m["fabricator"])
	eq(fab.ids().size(), 4 + 1 + 4 + 1, "the list: four pieces for the Heavy, the fin, four for the Rocket, the Hauler as it was")
	for piece in ShipSpecs.pieces_of(&"heavy"):
		eq(fab.state(piece["id"]), FabricatorState.REPAIRED, "%s is paid for, as the whole ship was" % piece["id"])
	for piece in ShipSpecs.pieces_of(&"rocket"):
		eq(fab.state(piece["id"]), FabricatorState.HELD, "%s is a crate in the list" % piece["id"])
	eq([fab.state(&"heavy"), fab.state(&"rocket"), fab.state(&"hauler")], [FabricatorState.NONE, FabricatorState.NONE, FabricatorState.HELD], "nothing whole is left of the two; the Hauler is untouched")
	eq(SaveIO.migrate(m, SaveIO.VERSION)["plan"], m["plan"], "done twice, it changes nothing more")
	# flipped left for right: mirrored with it
	meta["plan"] = [{"id": "rocket", "at": [4, 1], "flip": true}]
	var flipped := ShipPlan.new()
	flipped.load_data(SaveIO.migrate(meta, 4)["plan"], lib)
	eq(flipped.parts.size(), 4, "a flipped Rocket: four pieces")
	eq(flipped.problems(), PackedStringArray(), "which may be built")
	eq(flipped.bounds().position, Vector2i(4, 1), "where it stood")


## A version 5 save (milestone 5): one world. It is home, and there are no others (tech spec M6 section 3).
func test_version_5_migrates() -> void:
	var m := SaveIO.migrate({"version": 5, "seed": 7, "planet": "home", "gen": "abc", "ground": [{"x": 1.0, "y": 2.0, "res": "ore", "n": 3}],
		"players": [{"x": 9120.0, "y": -48.0, "energy": 74.0}], "ships": [{"hull": "anvil"}]}, 5)
	eq(int(m["version"]), SaveIO.VERSION, "migrated to the current version")
	eq(m["world"], "home", "the world in play is home")
	eq(m["worlds"], {}, "and there is no other")
	eq(int(m["seed"]), 7, "the seed is untouched")
	eq(float(m["players"][0]["x"]), 9120.0, "the player's place is home's, as it was")
	eq((m["ground"] as Array).size(), 1, "and what lay on the ground")
	eq((m["ships"] as Array).size(), 1, "and the ship")


## Every other world's edits are a file of their own, read back by the worlds the meta names.
func test_other_worlds_round_trip() -> void:
	_clean()
	var meta := _meta()
	meta["world"] = "space"
	meta["worlds"] = {"space": {"planet": "space", "seed": 99, "gen": "s1", "at": [[10.0, 20.0]], "ground": [], "nests": {}},
		"moon": {"planet": "moon", "seed": 5, "gen": "m1", "at": [], "ground": [], "nests": {}}}
	eq(SaveIO.write(DIR, meta, PackedByteArray([1]), {"space": PackedByteArray([7, 7, 7])}), OK, "write with one other world's edits")
	var got := SaveIO.read(DIR)
	check(got["ok"], "read ok")
	eq(got["edits"], PackedByteArray([1]), "home's edits are home's")
	eq(got["others"]["space"], PackedByteArray([7, 7, 7]), "space's are space's")
	eq(got["others"]["moon"], PackedByteArray(), "a world with nothing dug reads as nothing")
	eq(got["meta"]["world"], "space", "the world in play")
	eq(float(got["meta"]["worlds"]["space"]["at"][0][1]), 20.0, "where the player stood there")
	# one world made by another generator: its edits alone are set aside
	SaveIO.set_aside_world(DIR, "space")
	got = SaveIO.read(DIR)
	check(got["ok"], "the save still reads")
	eq(got["others"]["space"], PackedByteArray(), "space's edits are set aside")
	eq(got["edits"], PackedByteArray([1]), "home's are untouched")
	check(FileAccess.file_exists(DIR.path_join("edits_space.stale.bin")), "and kept on disk")
	# the whole save set aside takes every world's file with it; a wipe leaves nothing
	SaveIO.write(DIR, meta, PackedByteArray([1]), {"space": PackedByteArray([8])})
	SaveIO.set_aside(DIR)
	check(not SaveIO.read(DIR)["ok"], "set aside: nothing to load")
	check(not FileAccess.file_exists(DIR.path_join("edits_space.bin")), "nor any world's edits")
	SaveIO.write(DIR, meta, PackedByteArray([1]), {"space": PackedByteArray([8])})
	SaveIO.wipe(DIR)
	eq(DirAccess.get_files_at(DIR).size(), 0, "a wipe leaves no file (%s)" % [DirAccess.get_files_at(DIR)])
	_clean()
