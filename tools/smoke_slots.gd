extends SceneTree
## Headless smoke test of the save slots and the slot picker (docs/tech-spec-m5.md step 8),
## run by tools/check.sh with saves on: `-- --save`. **It keeps its saves in a folder of
## its own (user://smoke_slots), never the player's slots.**
## Three empty cards; the second slot opened as a new game on a seed of its own; the
## digging scene in it, in that slot's astronaut; a tile dug and the game saved; the card
## now says so and the other two are still empty; the save is version 5 with its ship in
## a list; a save of another world shows as one; DELETE empties a slot.
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_slots.gd -- --save

const ROOT := "user://smoke_slots"
const SEED := 1                   # the seed a tool's world is built for (ArtProvider builds it before a script can choose): in play a new game draws one at random

var _game: Node
var _save: Node
var _picker: Control
var _surf: Node2D
var _tick := 0
var _fails: Array[String] = []


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)                          # before anything can be saved or read


## Once the autoloads are ready (they are not yet in _initialize).
func _begin() -> bool:
	if not bool(_game.get("saves_enabled")):
		printerr("smoke_slots: run with -- --save")
		quit(1)
		return false
	for n in 3:
		_save.call("delete_slot", n)
	_picker = (load("res://ui/slot_picker.tscn") as PackedScene).instantiate()
	root.add_child(_picker)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _card(n: int) -> String:
	return String((_picker.get("_texts") as Array)[n].text).strip_edges().replace("\n", " / ")


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1 and not _begin():
		return true
	if _tick == 5:
		print("smoke_slots: three slots at the start: \"%s\", \"%s\", \"%s\"" % [_card(0), _card(1), _card(2)])
		for n in 3:
			_check(_card(n) == "SLOT %d /  / NEW GAME" % (n + 1), "card %d offers a new game (%s)" % [n + 1, _card(n)])
			_check(not bool((_picker.get("_deletes") as Array)[n].visible), "an empty slot has nothing to delete")
		# the second card: a new game (on the seed given here)
		_save.call("open_slot", 1, SEED)
		_check(int(_game.get("world_seed")) == SEED and int(_save.get("slot")) == 1, "the slot's world is the game's")
		_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_surf)
		current_scene = _surf
	if _tick == 60:
		var man := _surf.get_node("Astronaut")
		_check(int(man.get("look")) == 0, "the second slot's astronaut is the blue one (%d)" % int(man.get("look")))
		var at := Vector2i(Vector2(man.get("position")) / 16.0) + Vector2i(0, 3)
		_game.call("set_tile", at, WorldGen.Tile.AIR, 0)
		(_game.get("ship") as Ship).fuel = 7.25
		_save.call("save_now")
		_picker.call("refresh")
		var meta := SaveIO.read_meta(String(_save.call("slot_dir", 1)))
		print("smoke_slots: after a new game in slot 2, a tile dug and a save: \"%s\", \"%s\", \"%s\"; the save is version %d, seed %d, %d ship(s) in its list with %.2f fuel, look %s" % [
				_card(0), _card(1), _card(2), int(meta.get("version", 0)), int(meta.get("seed", 0)), (meta.get("ships", []) as Array).size(),
				float(meta["ships"][0]["fuel"]) if not (meta.get("ships", []) as Array).is_empty() else -1.0, meta["players"][0].get("look")])
		_check(_card(1) == "SLOT 2 / PLANET %d / PLAYED 0 MIN / NO SHIP YET / MOUNTAINS" % SEED, "the second card tells of its game (%s)" % _card(1))
		_check(_card(0) == "SLOT 1 /  / NEW GAME" and _card(2) == "SLOT 3 /  / NEW GAME", "the others are still empty")
		_check(int(meta.get("version", 0)) == 5 and int(meta.get("seed", 0)) == SEED and not meta.has("ship"), "a version 5 save of that world")
		_check((meta.get("ships", []) as Array).size() == 1 and is_equal_approx(float(meta["ships"][0]["fuel"]), 7.25), "its ship in the list, with its fuel")
		_check(int(meta["players"][0].get("look", -1)) == 0, "and its astronaut's look")
		_check(not SaveIO.read(String(_save.call("slot_dir", 1)))["edits"].is_empty(), "and what was dug")
		_check(bool((_picker.get("_deletes") as Array)[1].visible), "a slot with a save can be deleted")
		# a save of another world in the third slot
		SaveIO.write(String(_save.call("slot_dir", 2)), {"seed": 9, "gen": "an-older-world", "played_s": 5400.0}, PackedByteArray())
		_picker.call("refresh")
		_check(_card(2) == "SLOT 3 / A SAVE FROM AN / OLDER WORLD / NEW GAME", "a save of an older world is shown as one (%s)" % _card(2))
		# DELETE held: both go
		_save.call("delete_slot", 1)
		_save.call("delete_slot", 2)
		_picker.call("refresh")
		print("smoke_slots: with an older world's save in slot 3 it read \"%s\"; after DELETE on both: \"%s\", \"%s\"" % ["SLOT 3 / A SAVE FROM AN OLDER WORLD / NEW GAME", _card(1), _card(2)])
		_check(_card(1) == "SLOT 2 /  / NEW GAME" and _card(2) == "SLOT 3 /  / NEW GAME", "deleted, they offer a new game again")
		# TRY THE NEW PLANET: the other planet and slots of its own, and back (nothing is written there)
		_picker.call("toggle_new_planet")
		var there := "%s in %s" % [(_game.get("planet") as PlanetDef).id, _save.get("root")]
		_check(there == "home5 in user://slots_home5", "TRY THE NEW PLANET is home5 in its own slots (%s)" % there)
		_check(String(_picker.get("_try").text) == "BACK TO TODAY'S PLANET", "and the button offers the way back")
		_picker.call("toggle_new_planet")
		var back := "%s in %s" % [(_game.get("planet") as PlanetDef).id, _save.get("root")]
		_check(back == "home in " + ROOT, "and back again (%s)" % back)
		print("smoke_slots: TRY THE NEW PLANET: %s; back: %s" % [there, back])
		_check(not DirAccess.dir_exists_absolute("user://slots/slot_1") or SaveIO.read_meta("user://slots/slot_1").get("seed", 0) != SEED, "the player's own slots were not touched")
		for f in _fails:
			printerr("smoke_slots: FAILED: " + f)
		print("smoke_slots: %d failures" % _fails.size())
		quit(mini(_fails.size(), 125))
		return true
	return false
