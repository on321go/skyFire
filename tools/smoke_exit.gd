extends SceneTree
## Smoke test of SAVE AND EXIT (Joey, 2026-11-26), run by tools/check.sh, saves on, in a
## folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_exit.gd -- --save
## A game in slot 1 (seed 1): a section dug out, the drones awake, the next zone's pad lit,
## ore in the ship. Saved and left as the hub's button leaves it. Slot 2 opened, a new
## game on another seed: nothing of the first is in it and its world is its own. Left
## again, slot 1 opened again: everything of the first game is back.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_exit"

var _game: Node
var _save: Node
var _art: Node
var _surf: Node2D
var _tick := 0
var _phase := 0
var _since := 0
var _fails: Array[String] = []
var _nose_cell := Vector2i.ZERO
var _sources := 0


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_art = root.get_node("ArtProvider")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _open(slot: int, world_seed: int) -> void:
	_save.call("open_slot", slot, world_seed)
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)
	current_scene = _surf
	_since = 0


## As the hub's SAVE AND EXIT and the slot picker after it.
func _leave() -> void:
	_save.call("save_now")
	root.remove_child(_surf)
	_surf.free()
	_surf = null
	_save.call("leave_game")


func _physics_process(_delta: float) -> bool:
	_tick += 1
	_since += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_exit: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("delete_slot", 1)
		_open(0, 1)
		return false
	var planet := _game.get("planet") as PlanetDef
	if _phase == 0 and _since == 60:
		var st := (_game.get("edits") as WorldEdits).sampler.structures
		_nose_cell = st.placements[1].cell
		(_game.get("sections") as SectionState).advance(&"nose", SectionState.DUG_OUT)
		(_game.get("stored") as Dictionary)[&"ore"] = 37
		_game.call("light_pad", 1)
	if _phase == 0 and _since == 200:
		_check(bool(_surf.get_node("Drones").get("awake")), "slot 1: the drones woke")
		_sources = (_art.call("tileset") as TileSet).get_source_count()
		_leave()
		_check((_art.call("tileset") as TileSet).get_source_count() == 1, "left: only the ground's own tiles remain in the tile set (%d sources)" % (_art.call("tileset") as TileSet).get_source_count())
		_check((_game.get("players") as Array).is_empty() and (_game.get("lit_pads") as Array).is_empty() and (_game.get("stored") as Dictionary).is_empty(), "left: nothing of the game is kept")
		_phase = 1
		_open(1, 5)
		return false
	if _phase == 1 and _since == 120:
		var st := (_game.get("edits") as WorldEdits).sampler.structures
		_check(int(_game.get("world_seed")) == 5 and st.placements[1].cell != _nose_cell, "slot 2: its own world (seed %s, the nose at %s)" % [_game.get("world_seed"), st.placements[1].cell])
		_check((_game.get("sections") as SectionState).stage(&"nose") < SectionState.DUG_OUT, "slot 2: its nose is in the ground")
		_check(not bool(_surf.get_node("Drones").get("awake")), "slot 2: its drones are asleep")
		_check(_game.get("lit_pads") == [0] and (_game.get("stored") as Dictionary).is_empty() and not (_game.get("fabricator") as FabricatorState).is_set, "slot 2: one pad lit, nothing in the ship, no fabricator (%s)" % [_game.get("lit_pads")])
		_check((_art.call("tileset") as TileSet).get_source_count() == _sources, "slot 2: its world's art is made (%d sources, the first had %d)" % [(_art.call("tileset") as TileSet).get_source_count(), _sources])
		_leave()
		_phase = 2
		_open(0, -1)
		return false
	if _phase == 2 and _since == 120:
		var st := (_game.get("edits") as WorldEdits).sampler.structures
		_check(int(_game.get("world_seed")) == 1 and st.placements[1].cell == _nose_cell, "slot 1 again: its world")
		_check((_game.get("sections") as SectionState).stage(&"nose") >= SectionState.DUG_OUT and bool(_surf.get_node("Drones").get("awake")), "slot 1 again: the nose dug out, the drones awake")
		_check(_game.get("lit_pads") == [0, 1] and int((_game.get("stored") as Dictionary).get(&"ore", 0)) == 37, "slot 1 again: two pads lit and 37 ore in the ship (%s, %s)" % [_game.get("lit_pads"), _game.get("stored")])
		_check((_game.get("fabricator") as FabricatorState).is_set, "slot 1 again: the fabricator stands")
		for f in _fails:
			printerr("smoke_exit: FAIL ", f)
		print("smoke_exit: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
