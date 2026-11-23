extends SceneTree
## Headless smoke test of several ships (docs/tech-spec-m5.md step 16), run by
## tools/check.sh on the planet of landing grounds with saves on, in a folder of its own
## (user://smoke_ships, never the player's slots):
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_ships.gd -- --save --planet=home5
## Two ships are stood on home's berths (Drones.debug_park): each is tiles drawn from its
## own picture; a third has no berth. The game is saved and loaded: both are there, with
## their plans, fuel and what was fitted. One is taken away: its tiles go and its berth
## is free. As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_ships"

var _game: Node
var _save: Node
var _surf: Node2D
var _tick := 0
var _fails: Array[String] = []


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


## How many of a parked ship's solid tiles are WRECK, drawn from a ship's own picture: [solid, right].
func _standing(s: StandingShip) -> Array:
	var art_of := root.get_node("ArtProvider")
	var fp := s.footprint()
	var size: Vector2i = fp["size"]
	var solid := 0
	var right := 0
	for y in size.y:
		for x in size.x:
			if (fp["solid"] as PackedByteArray)[y * size.x + x] == 0:
				continue
			solid += 1
			var cell := s.cell + Vector2i(x, y)
			var art: Vector3i = art_of.call("wreck_art", cell)
			if int(_game.call("tile", cell)) == WorldGen.Tile.WRECK and art.x == s.art and bool(art_of.call("is_ship_art", art.x)):
				right += 1
	return [solid, right]


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")) or not LandingGrounds.has(_game.get("planet") as PlanetDef):
			printerr("smoke_ships: run with -- --save --planet=home5")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_surf)
		current_scene = _surf
	if _tick != 60:
		return false
	var drones := _surf.get_node("Drones")
	var parked: Array = _game.get("parked")
	_check(parked.is_empty() and StringName(_game.call("free_berth", 0)) == &"berth_0", "a new game: no ship on a berth, the first is free")
	_check(bool(drones.call("debug_park", &"hauler")) and bool(drones.call("debug_park", &"heavy")), "the Hauler and the Heavy are stood on home's berths")
	_check(not bool(drones.call("debug_park", &"prong")) and StringName(_game.call("free_berth", 0)) == &"", "both berths taken: a third ship has nowhere to stand")
	_check(parked.size() == 2 and (_game.call("standing") as Array).size() == 2, "two ships stand (none on the build pad)")
	var lines := PackedStringArray()
	for s: StandingShip in parked:
		var got := _standing(s)
		lines.append("%s on %s at %s, %d of %d hull tiles standing as drawn" % [s.ship.hull.title, s.place, s.cell, got[1], got[0]])
		_check(int(got[0]) > 0 and got[0] == got[1], "%s: every hull tile is WRECK, drawn from its own picture (%s of %s)" % [s.place, got[1], got[0]])
	print("smoke_ships: " + "; ".join(lines))
	(parked[0] as StandingShip).ship.fuel = 5.5
	_check((parked[1] as StandingShip).ship.fit(0, Item.make(&"engine", 2)) == null, "an engine fitted in the second")
	var plans := [(parked[0] as StandingShip).plan.to_data(), (parked[1] as StandingShip).plan.to_data()]
	# saved, and loaded into the running game
	_save.call("save_now")
	var meta := SaveIO.read_meta(String(_save.call("slot_dir", 0)))
	var ships: Array = meta.get("ships", [])
	_check(ships.size() == 3 and not (ships[0] as Dictionary).has("place") and ships[1]["place"] == "berth_0" and ships[2]["place"] == "berth_1", "the save's ships: the build pad's first, then the two on their berths")
	_check(int(meta["summary"]["ships"]) == 2, "the slot's card counts two ships")
	parked.clear()
	_check(bool(_save.call("load_slot", 0)), "the save loads")
	parked = _game.get("parked")
	_check(parked.size() == 2, "loaded: two ships on berths (%d)" % parked.size())
	if parked.size() == 2:
		var a := parked[0] as StandingShip
		var b := parked[1] as StandingShip
		_check(a.plan.to_data() == plans[0] and b.plan.to_data() == plans[1], "with their plans")
		_check(is_equal_approx(a.ship.fuel, 5.5) and is_equal_approx(b.ship.fuel, b.ship.hull.fuel), "their fuel")
		_check(b.ship.item(0) != null and b.ship.item(0).type == &"engine" and b.ship.item(0).rarity == 2 and a.ship.item(0) == null, "and what was fitted")
		for s: StandingShip in parked:
			var got := _standing(s)
			_check(int(got[0]) > 0 and got[0] == got[1], "loaded, %s still stands as drawn (%s of %s)" % [s.place, got[1], got[0]])
		print("smoke_ships: saved and loaded: %d ships in the save, %d on berths after loading, %.1f and %.1f fuel, a %s fitted in the second" % [ships.size(), parked.size(), a.ship.fuel, b.ship.fuel, b.ship.item(0).type if b.ship.item(0) != null else &"nothing"])
		# one taken away
		var cell := a.cell
		var fp := a.footprint()
		_check(bool(_game.call("unpark", a)), "the first is taken away")
		var left := 0
		for y in int(fp["size"].y):
			for x in int(fp["size"].x):
				if (fp["solid"] as PackedByteArray)[y * int(fp["size"].x) + x] != 0 and int(_game.call("tile", cell + Vector2i(x, y))) != WorldGen.Tile.AIR:
					left += 1
		_check(left == 0 and StringName(_game.call("free_berth", 0)) == &"berth_0" and (_game.get("parked") as Array).size() == 1, "its tiles are gone and its berth is free (%d tiles left)" % left)
		print("smoke_ships: one taken away: %d of its tiles left, the free berth is %s" % [left, _game.call("free_berth", 0)])
	_save.call("delete_slot", 0)
	for f in _fails:
		printerr("smoke_ships: FAILED: " + f)
	print("smoke_ships: %d failures" % _fails.size())
	quit(mini(_fails.size(), 125))
	return true
