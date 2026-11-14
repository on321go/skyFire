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
