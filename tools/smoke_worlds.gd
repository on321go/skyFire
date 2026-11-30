extends SceneTree
## Smoke test of the worlds of a game (tech spec M6 section 3 and step 2), run by
## tools/check.sh, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_worlds.gd -- --save
## A game on home: a tile dug, a pickup on the ground, ore in the pack. To another world
## (the planet of milestones 1 to 4 stands in for one until space is made) and nothing of
## home is there but what the astronaut carries; a tile dug and pickups left there; saved
## there. Back to home: all of home is as it was left and nothing of the other world is
## in it. Then the game is left and opened again from the save: it opens in the world it
## was saved in, with both worlds whole.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_worlds"
const OTHER := &"home_m4"

var _game: Node
var _save: Node
var _surf: Node2D
var _tick := 0
var _phase := 0
var _since := 0
var _fails: Array[String] = []
var _dug_home := Vector2i.ZERO
var _dug_other := Vector2i.ZERO
var _at_home := Vector2.ZERO
var _at_other := Vector2.ZERO
var _home_gen := ""
var _home_seed := 0
var _on_home := 0                 # the pickups lying on home when it was left (the dug tile may have dropped one too)
var _on_other := 0


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _scene() -> void:
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)
	current_scene = _surf
	_since = 0


func _close() -> void:
	root.remove_child(_surf)
	_surf.free()
	_surf = null


## As Save.go_to_world, by hand: keep, close, the world, its scene.
func _go(id: StringName) -> void:
	_save.call("keep_scene")
	_close()
	_check(bool(_save.call("use_world", id)), "the world %s can be gone to" % id)
	_scene()


func _man() -> CharacterBody2D:
	return _surf.get_node("Astronaut")


func _edits() -> WorldEdits:
	return _game.get("edits")


func _pickups() -> Array:
	return _surf.get_node("Pickups").get("list")


## A solid tile a little under the astronaut that a laser may cut.
func _dig_under() -> Vector2i:
	var cell := WorldCoords.px_to_cell(_man().position)
	for y in range(cell.y + 1, cell.y + 40):
		var c := Vector2i(cell.x + 9, y)
		if bool(_game.call("is_solid", c)) and int(_game.call("tier_at", c)) <= 1:
			_game.call("set_tile", c, WorldGen.Tile.AIR, 0)
			return c
	return Vector2i(0, -99999)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	_since += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_worlds: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 7)
		_scene()
		return false
	var planet := _game.get("planet") as PlanetDef
	if _phase == 0 and _since == 90:                 # home: a tile dug, a pickup, ore in the pack
		_check(StringName(_game.get("world")) == &"home" and planet.id == &"home", "the game begins on home")
		_home_seed = int(_game.get("world_seed"))
		_home_gen = WorldGen.fingerprint(planet, _home_seed)
		_dug_home = _dig_under()
		_check(_dug_home.y > -99999 and _edits().is_edited(_dug_home), "home: a tile is dug (%s)" % _dug_home)
		(_man().get("pack") as Pack).add_resource(&"ore", 4)
		_surf.get_node("Pickups").call("drop_resource", &"ice", 2, _man().position + Vector2(40.0, -8.0))
	if _phase == 0 and _since == 150:
		_at_home = _man().position
		_on_home = _pickups().size()
		_check(_on_home >= 1, "home: a pickup lies on the ground (%d)" % _on_home)
		var before := _edits().edit_count()
		_go(OTHER)
		_check(StringName(_game.get("world")) == OTHER and (_game.get("planet") as PlanetDef).id == OTHER, "now in the other world, on its planet")
		_check(int(_game.get("world_seed")) != _home_seed and int(_game.get("world_seed")) == int(_game.call("world_seed_of", OTHER)), "with a seed of its own, worked out of the game's (%d)" % int(_game.get("world_seed")))
		_check(int(_game.call("game_seed")) == _home_seed, "the game's seed is still home's")
		_check(_edits().edit_count() == 0 and before > 0, "nothing dug there (%d edits; home had %d)" % [_edits().edit_count(), before])
		_phase = 1
		return false
	if _phase == 1 and _since == 90:                 # the other world: nothing of home but what he carries
		_check(_pickups().is_empty(), "the other world: nothing lies on its ground (%d)" % _pickups().size())
		_check((_man().get("pack") as Pack).resource(&"ore") == 4, "the astronaut still carries his 4 ore (%d)" % (_man().get("pack") as Pack).resource(&"ore"))
		_dug_other = _dig_under()
		_check(_dug_other.y > -99999 and _edits().edit_count() == 1, "a tile is dug there (%s, %d edits)" % [_dug_other, _edits().edit_count()])
		_surf.get_node("Pickups").call("drop_resource", &"crystal", 1, _man().position + Vector2(-40.0, -8.0))
		_surf.get_node("Pickups").call("drop_resource", &"ore", 1, _man().position + Vector2(40.0, -8.0))
		_man().position.x += 320.0                    # and he walks off a way
	if _phase == 1 and _since == 150:
		_at_other = _man().position
		_on_other = _pickups().size()
		_check(_on_other >= 2, "the other world: its pickups lie there (%d)" % _on_other)
		_save.call("save_now")                       # saved in the other world
		var dir := String(_save.call("slot_dir", 0))
		var meta := SaveIO.read_meta(dir)
		_check(int(meta.get("version", 0)) == 6 and meta.get("world") == String(OTHER), "the save is version 6 and names the world in play (%s, %s)" % [meta.get("version"), meta.get("world")])
		_check(int(meta.get("seed", 0)) == _home_seed and meta.get("gen") == _home_gen and meta.get("planet") == "home", "its seed, planet and fingerprint are still home's")
		_check((meta.get("ground", []) as Array).size() == _on_home, "home's pickups are saved as home's (%d of %d)" % [(meta.get("ground", []) as Array).size(), _on_home])
		var entry: Dictionary = (meta.get("worlds", {}) as Dictionary).get(String(OTHER), {})
		_check((entry.get("ground", []) as Array).size() == _on_other and (entry.get("at", []) as Array).size() == 1, "the other world has its pickups and the astronaut's place there")
		_check(absf(float(meta["players"][0]["x"]) - _at_home.x) < 0.5, "the player's place at the top of the save is his place on home (%.0f, %.0f)" % [float(meta["players"][0]["x"]), _at_home.x])
		_check(FileAccess.file_exists(dir.path_join("edits.bin")) and FileAccess.file_exists(dir.path_join("edits_%s.bin" % OTHER)), "a file of edits a world")
		print("smoke_worlds: saved in the other world: version %s, world %s, %d other world in the save" % [meta.get("version"), meta.get("world"), (meta.get("worlds", {}) as Dictionary).size()])
		_go(&"home")
		_phase = 2
		return false
	if _phase == 2 and _since == 90:                 # home again: as it was left
		_check(StringName(_game.get("world")) == &"home" and planet.id == &"home" and int(_game.get("world_seed")) == _home_seed, "home again, its own seed")
		_check(_edits().is_edited(_dug_home) and int(_game.call("tile", _dug_home)) == WorldGen.Tile.AIR, "the tile dug on home is still dug")
		_check(not _edits().is_edited(_dug_other) or _dug_other == _dug_home, "the tile dug in the other world is not dug here")
		var ice := 0
		for p: Pickup in _pickups():
			ice += p.count if p.resource == &"ice" else 0
		_check(_pickups().size() == _on_home and ice >= 2, "home's pickups lie where they lay, the 2 ice among them (%d of %d, %d ice)" % [_pickups().size(), _on_home, ice])
		_check(_man().position.distance_to(_at_home) < 24.0, "the astronaut is where he stood on home (%.0f px off)" % _man().position.distance_to(_at_home))
		_check((_man().get("pack") as Pack).resource(&"ore") == 4, "and still carries his ore")
		print("smoke_worlds: home again: its tile dug, its pickup, the astronaut %.0f px from where he stood" % _man().position.distance_to(_at_home))
		# the game left without another save, and opened again: it was saved in the other world
		_close()
		_save.call("leave_game")
		_check(StringName(_game.get("world")) == &"home" and (_game.call("other_worlds") as Dictionary).is_empty(), "left: no world of the game is kept")
		_save.call("open_slot", 0)
		_scene()
		_phase = 3
		return false
	if _phase == 3 and _since == 90:
		_check(StringName(_game.get("world")) == OTHER and planet.id == OTHER, "opened again: in the world it was saved in (%s)" % _game.get("world"))
		_check(_edits().is_edited(_dug_other) and _edits().edit_count() == 1, "its tile is dug (%d edits)" % _edits().edit_count())
		_check(_pickups().size() == _on_other, "its pickups lie there (%d of %d)" % [_pickups().size(), _on_other])
		_check(_man().position.distance_to(_at_other) < 24.0, "the astronaut is where he stood there (%.0f px off)" % _man().position.distance_to(_at_other))
		_go(&"home")
		_phase = 4
		return false
	if _phase == 4 and _since == 90:
		_check(_edits().is_edited(_dug_home) and _pickups().size() == _on_home, "and home, from the save: its tile dug, its pickups (%d of %d)" % [_pickups().size(), _on_home])
		_check(WorldGen.fingerprint(planet, int(_game.get("world_seed"))) == _home_gen, "home's world is the world it was")
		print("smoke_worlds: opened again from the save in the other world, then home: both whole")
		for f in _fails:
			printerr("smoke_worlds: FAIL ", f)
		print("smoke_worlds: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
