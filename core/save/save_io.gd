class_name SaveIO
## Reads and writes one save slot: a folder holding
##   meta.json   { "version": 6, "seed": 1, "planet": "home", "gen": "<fingerprint>",
##                 "played_s": 812.0,
##                 "players": [ { "x": 9120.0, "y": -48.0, "energy": 74.0, "look": 1,   the astronaut worn (version 5)
##                                "pack": Pack.to_data(), "suit": Suit.to_data() } ],
##                 "ships": [ Ship.to_data() ],       every ship there is, the first the one on the pad (version 5: one ship until there are more; before it, "ship")
##                 "summary": { "ships": 1, "zone": 0 },    for the slot picker's card: ships standing, the zone the player is in (version 5)
##                 "stored": { "ore": 57 },           what the ship holds
##                 "ship_parts": { "laser:2": 4 },    and its components (PartStore.to_data(); absent in early version 2 saves)
##                 "nests": { "53,61": { "ore": 15 } },    what Magpies have taken, by nest (absent in early version 2 saves)
##                 "sections": { "cargo": { "stage": 2, "rise": 3.5 } },   SectionState.to_data(): where each buried section has got to (version 3)
##                 "ship": { "hull": "anvil", "slots": [["engine", 0], null, ...] },   Ship.to_data(): what is fitted (absent in early version 3 saves)
##                 "plan": [ { "id": "nose", "at": [0, 0], "flip": false } ],   ShipPlan.to_data(): the ship's parts and their places (absent: the Anvil as it crashed)
##                 "beacons": [ [1121, 30] ],                               and the beacons left where one was lifted
##                 "fabricator": { "cell": [1218, 13], "parts": [["base", 0]] },   FabricatorState.to_data() (version 4)
##                 "ground": [ { "x": .., "y": .., "res": "ore", "n": 1 },
##                             { "x": .., "y": .., "item": ["laser", 3] } ] }   pickups lying in the world
##   and from version 6 (tech spec M6 section 3: a game has several worlds):
##                 "world": "home",                   the world in play when it was saved
##                 "worlds": { "space": { "planet": "space", "seed": 123, "gen": "<fingerprint>",
##                                        "at": [[x, y]], "ground": [...], "nests": {...} } }
##                                                    every world but home: where each player stood there, its pickups, its nests.
##                 Home's own stay where they always were: "seed", "planet", "gen", "ground",
##                 "nests", and the players' "x" and "y" (their place on home, whichever world is in play).
##   edits.bin   WorldEdits.to_bytes(): home's
##   edits_<world>.bin   and each other world's (version 6)
## Each file is written to *.tmp and renamed over the real one, so a kill mid-write leaves
## the previous save intact (tech spec section 9). No scene or autoload access: the caller
## passes the folder.

const VERSION := 6
const META := "meta.json"
const EDITS := "edits.bin"


## The file of another world's edits.
static func edits_file(world: String) -> String:
	return "edits_%s.bin" % world


## Returns OK or the first error. `others`: every other world's edits, by world.
static func write(dir: String, meta: Dictionary, edits: PackedByteArray, others: Dictionary = {}) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var stamped := meta.duplicate()
	stamped["version"] = VERSION
	err = _write_file(dir.path_join(EDITS), edits)             # edits first: a meta without its edits would be worse
	if err != OK:
		return err
	for world: Variant in others:
		err = _write_file(dir.path_join(edits_file(str(world))), others[world])
		if err != OK:
			return err
	return _write_file(dir.path_join(META), JSON.stringify(stamped, "  ").to_utf8_buffer())


## { "ok": bool, "meta": Dictionary (migrated to VERSION), "edits": PackedByteArray,
##   "others": { world: PackedByteArray } for each world the meta names }.
## Not ok when there is no save, it cannot be parsed, or it is from a newer version.
static func read(dir: String) -> Dictionary:
	var out := {"ok": false, "meta": {}, "edits": PackedByteArray(), "others": {}}
	var meta := read_meta(dir)
	if meta.is_empty():
		return out
	out["ok"] = true
	out["meta"] = meta
	if FileAccess.file_exists(dir.path_join(EDITS)):
		out["edits"] = FileAccess.get_file_as_bytes(dir.path_join(EDITS))
	var worlds: Variant = meta.get("worlds", {})
	if worlds is Dictionary:
		for world: Variant in worlds:
			var path := dir.path_join(edits_file(str(world)))
			out["others"][str(world)] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	return out


## The slot's meta alone, migrated to VERSION; empty if there is no usable save.
static func read_meta(dir: String) -> Dictionary:
	var path := dir.path_join(META)
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()                                    # parse(), not parse_string(): no error in the log for a broken file
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var meta: Dictionary = json.data
	var version := int(meta.get("version", 0))
	if version > VERSION:
		return {}
	return migrate(meta, version)


## Brings an older save's meta up to VERSION, one version at a time.
static func migrate(meta: Dictionary, from_version: int) -> Dictionary:
	var m := meta.duplicate(true)
	if from_version < 1:
		# Version 0 (never shipped; the format before players became a list): one player's
		# x, y and energy sat at the top level.
		if not m.has("players"):
			m["players"] = [{"x": m.get("x", 0.0), "y": m.get("y", 0.0), "energy": m.get("energy", 0.0)}]
		m.erase("x")
		m.erase("y")
		m.erase("energy")
	if from_version < 2:
		# Version 1 (milestones 1 and 2): no loot. An empty pack, a bare suit, an empty ship,
		# nothing on the ground. Tunnels and positions are untouched.
		for p: Variant in m.get("players", []):
			if p is Dictionary:
				if not (p as Dictionary).has("pack"):
					p["pack"] = {"resources": {}, "items": []}
				if not (p as Dictionary).has("suit"):
					p["suit"] = []
		if not m.has("stored"):
			m["stored"] = {}
		if not m.has("ground"):
			m["ground"] = []
	if from_version < 3:
		# Version 2 (milestone 3): the sections were only ever tiles. Nothing has been lifted:
		# every section is where the world put it, and Salvage reads "dug out" from the tiles.
		if not m.has("sections"):
			m["sections"] = {}
		if not m.has("beacons"):
			m["beacons"] = []
	if from_version < 4:
		# Version 3 (milestone 4, parts 4A to 4C): delivered sections hung over the base. Now
		# they are crates in the fabricator: one waiting for repair is in its list, a repaired
		# one is on the blueprint and paid for. A ship that already stands keeps standing and
		# the fabricator is empty. Where the machine is set down is decided when the scene
		# starts (FabricatorState): it depends on the ground.
		if not m.has("fabricator"):
			var parts := []
			var built := false
			var sections: Variant = m.get("sections", {})
			if sections is Dictionary:
				for key: Variant in sections:
					var stage := int((sections[key] as Dictionary).get("stage", 0)) if sections[key] is Dictionary else 0
					built = built or stage == SectionState.ASSEMBLED
					if stage == SectionState.AT_BASE:
						parts.append([str(key), FabricatorState.HELD])
					elif stage == SectionState.REPAIRED:
						parts.append([str(key), FabricatorState.REPAIRED])
			if built:
				parts = []
			else:
				parts.push_front(["base", FabricatorState.HELD])
			m["fabricator"] = {"parts": parts}
			if built:
				m["fabricator"]["base_taken"] = true
	if from_version < 5:
		# Version 4 (milestone 4): one ship, as "ship". Now a list of them (tech spec M5
		# section 9): the one there was is the first. The astronaut's look was not saved:
		# the game's own is worn. The slot picker's summary is made from what there is.
		if not m.has("ships"):
			m["ships"] = [m["ship"]] if m.get("ship") is Dictionary else []
		m.erase("ship")
		if not m.has("summary"):
			var standing := 0
			var parts: Variant = m.get("fabricator", {})
			if parts is Dictionary and bool((parts as Dictionary).get("ship_built", false)):
				standing = 1
			m["summary"] = {"ships": standing, "zone": 0}
	if from_version < 6:
		# Version 5 (milestone 5): one world. It is home, and there is no other yet.
		if not m.has("world"):
			m["world"] = "home"
		if not m.get("worlds") is Dictionary:
			m["worlds"] = {}
	_swap_retired(m)
	m["version"] = VERSION
	return m


## A whole Rocket, Needle or Heavy in a save (handed out by Give parts before their whole
## specs were retired: ShipSpecs.retired, tech spec M5 step 14) becomes its four pieces:
## on the blueprint or in the standing ship each piece where it was in the whole ship
## (mirrored with it if it was flipped), in the fabricator's list four crates in the
## whole one's state. Any version: a save without one is left as it is.
static func _swap_retired(m: Dictionary) -> void:
	var plan: Variant = m.get("plan")
	if plan is Array:
		var out := []
		for entry: Variant in plan:
			var at: Variant = (entry as Dictionary).get("at") if entry is Dictionary else null
			if not entry is Dictionary or not ShipSpecs.retired(StringName(str(entry.get("id", "")))) or not at is Array or (at as Array).size() != 2:
				out.append(entry)
				continue
			var ship := StringName(str(entry["id"]))
			var wide := 0
			for spec in ShipSpecs.whole_ships():
				if spec["id"] == ship:
					wide = String(spec["rows"][0]).length()
			var flip := bool(entry.get("flip", false))
			for piece in ShipSpecs.pieces_of(ship):
				var off: Vector2i = piece["at"]
				var x := wide - off.x - String(piece["rows"][0]).length() if flip else off.x
				var e := {"id": String(piece["id"]), "at": [int(at[0]) + x, int(at[1]) + off.y], "flip": flip}
				if bool(entry.get("half", false)):
					e["half"] = true
				out.append(e)
		m["plan"] = out
	var fab: Variant = m.get("fabricator")
	if fab is Dictionary and (fab as Dictionary).get("parts") is Array:
		var out := []
		for entry: Variant in fab["parts"]:
			if entry is Array and (entry as Array).size() == 2 and ShipSpecs.retired(StringName(str(entry[0]))):
				for piece in ShipSpecs.pieces_of(StringName(str(entry[0]))):
					out.append([String(piece["id"]), entry[1]])
			else:
				out.append(entry)
		fab["parts"] = out


## Sets a save aside (meta.stale.json, edits.stale.bin) so a new one can start without
## destroying it: used when the save was made with a different world generator.
static func set_aside(dir: String) -> void:
	var files: Array[String] = [META, EDITS]
	for file in _world_files(dir):
		if not file.contains(".stale.") and not file.ends_with(".tmp"):
			files.append(file)
	for file in files:
		var path := dir.path_join(file)
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(path, dir.path_join(file.get_basename() + ".stale." + file.get_extension()))


## Sets one world's edits aside (edits_<world>.stale.bin): that world was made by a
## different generator, and only what was dug in it is lost to the game.
static func set_aside_world(dir: String, world: String) -> void:
	var file := edits_file(world)
	if FileAccess.file_exists(dir.path_join(file)):
		DirAccess.rename_absolute(dir.path_join(file), dir.path_join(file.get_basename() + ".stale." + file.get_extension()))


## Deletes a slot's files (the current save and any set-aside one).
static func wipe(dir: String) -> void:
	var files: Array[String] = [META, EDITS, "meta.stale.json", "edits.stale.bin", META + ".tmp", EDITS + ".tmp"]
	files.append_array(_world_files(dir))
	for file in files:
		if FileAccess.file_exists(dir.path_join(file)):
			DirAccess.remove_absolute(dir.path_join(file))


## Every file in a slot that is some other world's edits: current, set aside or half written.
static func _world_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	if DirAccess.dir_exists_absolute(dir):
		for file in DirAccess.get_files_at(dir):
			if file.begins_with("edits_"):
				out.append(file)
	return out


static func _write_file(path: String, bytes: PackedByteArray) -> Error:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(bytes)
	f.close()
	return DirAccess.rename_absolute(tmp, path)
