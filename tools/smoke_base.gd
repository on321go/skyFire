extends SceneTree
## Headless smoke test of the drones' reach and the base that moves (docs/tech-spec-m5.md
## step 17), run by tools/check.sh on the planet of zones, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_base.gd -- --save --planet=home5
## A part dug out in the next zone cannot be called for from home; one at home can. The
## base is moved there (Drones.debug_move_base; a landing does it from step 18): the
## fabricator stands on that ground's floor, the part can be called for and the one at
## home cannot. A ship is built on that ground's pad. Saved and loaded: the base is still
## there. The base goes home: the ship it left is on a berth of the ground it was built on.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_base"
const MOST_TICKS := 1500

var _game: Node
var _save: Node
var _surf: Node2D
var _drones: Node
var _man: Node2D
var _tick := 0
var _step := 0
var _since := 0
var _fails: Array[String] = []
var _away := -1                   # a part in zone 1: its index in the placements
var _near := -1                   # and one at home


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


## The button's answer for a part dug out, with him held beside it.
func _button_at(index: int) -> Dictionary:
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var p := st.placements[index]
	_man.position = Vector2(p.cell + Vector2i(p.size.x / 2, -1)) * 16.0
	return _drones.call("call_state", _man)


func _dig_out(index: int) -> void:
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var p := st.placements[index]
	for d in p.around:
		_game.call("set_tile", p.cell + d, WorldGen.Tile.AIR, -1)
	(_game.get("sections") as SectionState).advance(p.id, SectionState.DUG_OUT)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var planet := _game.get("planet") as PlanetDef
	if _tick == 1:
		if not bool(_game.get("saves_enabled")) or planet.zone_count <= 0:
			printerr("smoke_base: run with -- --save --planet=home5")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_surf)
		current_scene = _surf
	if _tick < 60:
		return false
	_since += 1
	if _since > MOST_TICKS:
		printerr("smoke_base: step %d did not finish in %d ticks" % [_step, MOST_TICKS])
		quit(1)
		return true
	var fab := _game.get("fabricator") as FabricatorState
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var sampler := (_game.get("edits") as WorldEdits).sampler
	match _step:
		0:
			_drones = _surf.get_node("Drones")
			_man = _surf.get_node("Astronaut")
			_man.set_physics_process(false)
			var sections := _game.get("sections") as SectionState
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				sections.advance(id, SectionState.DUG_OUT)
			_drones.call("_wake", false)
			(_game.get("stored") as Dictionary)[&"ore"] = 500
			(_game.get("stored") as Dictionary)[&"ice"] = 500
			for i in range(Structures.SECTIONS, st.placements.size()):
				var p := st.placements[i]
				if not bool(_drones.call("liftable", i)) or ShipSpecs.crated(ShipSpecs.site_spec(p.part)):
					continue
				if _away < 0 and planet.zone_of(p.cell.x) == 1 and planet.zone_of(p.cell.x + p.size.x) == 1:
					_away = i
				if _near < 0 and planet.zone_of(p.cell.x) == 0 and planet.zone_of(p.cell.x + p.size.x) == 0:
					_near = i
			_dig_out(_away)
			_dig_out(_near)
			var far: Dictionary = _button_at(_away)
			var here: Dictionary = _button_at(_near)
			print("smoke_base: with the base at home, beside %s in zone 1 the button reads \"%s\"; beside %s at home \"%s\"" % [st.placements[_away].id, String(far["text"]).replace("\n", " "), st.placements[_near].id, String(here["text"]).replace("\n", " ")])
			_check(fab.zone == 0 and not bool(far["ok"]) and String(far["text"]).contains("THE DRONES ARE IN") and String(far["text"]).contains("BRING A SHIP"), "the part in the next zone cannot be called for from home (%s)" % far)
			_check(not bool(_drones.call("call_to", _away)), "nor by any other way")
			_check(bool(here["ok"]), "the part at home can (%s)" % here)
			_check(String(_drones.call("base_refusal", 0)) == "THE FABRICATOR IS HERE" and not bool(_drones.call("debug_move_base", 0)), "the base is not moved to where it is")
			# the base moves to zone 1
			_check(bool(_drones.call("debug_move_base", 1)), "the base is moved to zone 1")
			var want := LandingGrounds.fabricator_cell(planet, 1, sampler)
			_check(fab.zone == 1 and fab.cell == want and planet.zone_of(fab.cell.x) == 1, "the fabricator stands on zone 1's ground (%s, wanted %s)" % [fab.cell, want])
			_check(sampler.surface_y(fab.cell.x) == fab.cell.y + FabricatorSite.SIZE.y, "its feet on the floor")
			far = _button_at(_away)
			here = _button_at(_near)
			print("smoke_base: with the base in zone 1 (the fabricator at %s): \"%s\" and \"%s\"" % [fab.cell, String(far["text"]).replace("\n", " "), String(here["text"]).replace("\n", " ")])
			_check(bool(far["ok"]) and not bool(here["ok"]) and String(here["text"]).contains("THE DRONES ARE IN"), "now the part in zone 1 can be called for and the one at home cannot")
			_man.position = Vector2(fab.cell + Vector2i(60, -30)) * 16.0          # out of the way of the pad
			# a ship is built on this ground's pad
			_drones.call("debug_give_parts")
			var screen := _surf.get_node("Fabricator")
			screen.call("set_free", true)
			if not bool(screen.call("lay_out", &"hauler")) or not bool(screen.call("build")):
				printerr("smoke_base: the Hauler could not be laid out and built in zone 1")
				quit(1)
			_step = 1
			_since = 0
		1:
			if not bool(_game.call("ship_assembled")):
				for cell: Vector2i in _drones.call("_assembly_blocked"):
					if int(_game.call("tile", cell)) == WorldGen.Tile.PAD:
						_check(false, "the build lit the ground's floor at %s" % cell)
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				return false
			var rect: Rect2i = _drones.get("_ship_rect")
			var solid: PackedByteArray = _drones.get("_ship_solid")
			var standing := 0
			for y in rect.size.y:
				for x in rect.size.x:
					if solid[y * rect.size.x + x] != 0 and int(_game.call("tile", rect.position + Vector2i(x, y))) == WorldGen.Tile.WRECK:
						standing += 1
			var pad: Vector2i = LandingGrounds.places(LandingGrounds.centre(planet, 1, st))[&"build"]
			print("smoke_base: the HAULER built on zone 1's pad in %d ticks: %d of %d hull tiles, columns %d to %d (the pad is %d to %d)" % [_since, standing, solid.count(1), rect.position.x, rect.end.x - 1, pad.x, pad.x + pad.y - 1])
			_check(standing == solid.count(1) and standing > 0 and rect.position.x >= pad.x and rect.end.x <= pad.x + pad.y and planet.zone_of(rect.position.x) == 1, "it stands whole on zone 1's build pad")
			# saved and loaded: the base is still in zone 1
			_save.call("save_now")
			var meta := SaveIO.read_meta(String(_save.call("slot_dir", 0)))
			_check(int((meta.get("fabricator", {}) as Dictionary).get("zone", 0)) == 1, "the save has the fabricator in zone 1")
			fab.zone = 0
			_check(bool(_save.call("load_slot", 0)) and (_game.get("fabricator") as FabricatorState).zone == 1 and bool(_game.call("ship_assembled")), "loaded: the base in zone 1, its ship on the pad")
			# the base goes home; the ship it leaves is on a berth of zone 1
			_check(bool(_drones.call("debug_move_base", 0, false)), "the base goes home")
			fab = _game.get("fabricator") as FabricatorState
			var parked: Array = _game.get("parked")
			_check(fab.zone == 0 and planet.zone_of(fab.cell.x) == 0 and not bool(_game.call("ship_assembled")), "the fabricator is at home, its pad bare")
			_check(parked.size() == 1 and (parked[0] as StandingShip).zone == 1 and (parked[0] as StandingShip).place == &"berth_0" and not (parked[0] as StandingShip).arriving, "the Hauler is on a berth of zone 1's ground")
			if parked.size() == 1:
				var s := parked[0] as StandingShip
				var left := 0
				for y in rect.size.y:
					for x in rect.size.x:
						if int(_game.call("tile", rect.position + Vector2i(x, y))) == WorldGen.Tile.WRECK:
							left += 1
				_check(left == 0 and int(_game.call("tile", s.cell + Vector2i(s.footprint()["size"].x / 2, s.footprint()["size"].y - 1))) == WorldGen.Tile.WRECK, "off the pad (%d tiles left there) and standing on the berth" % left)
				print("smoke_base: the base went home (the fabricator at %s); the HAULER it left is on %s of zone %d, at %s" % [fab.cell, s.place, s.zone, s.cell])
			var again: Dictionary = _button_at(_near)
			_check(bool(again["ok"]), "at home again the part at home can be called for (%s)" % again)
			_save.call("delete_slot", 0)
			for f in _fails:
				printerr("smoke_base: FAILED: " + f)
			print("smoke_base: %d failures" % _fails.size())
			quit(mini(_fails.size(), 125))
			return true
	return false
