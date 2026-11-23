extends SceneTree
## Headless smoke test of several ships (docs/tech-spec-m5.md step 16), run by
## tools/check.sh on the planet of landing grounds with saves on, in a folder of its own
## (user://smoke_ships, never the player's slots):
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_ships.gd -- --save --planet=home5
## As a player would: the Hauler is built on the pad and MOVE SHIP TO BERTH pressed; the
## drones carry it over with its fuel and its engine; the pad is bare and the blueprint
## empty; the Heavy is built with the Hauler still standing. BUILD beside the Hauler opens
## its own Constructor, and FUEL fills its tank, not the Heavy's. Saved and loaded: both
## are there. The Heavy goes to the second berth; a third ship has none; the Hauler is
## carried back to the pad and taken apart. As tools/smoke.gd: nothing here may name a
## class that uses Game or ArtProvider.

const ROOT := "user://smoke_ships"
const MOST_TICKS := 1500          # a build or a carry takes no longer

var _game: Node
var _save: Node
var _surf: Node2D
var _drones: Node
var _screen: Node
var _tick := 0
var _step := 0
var _since := 0
var _fails: Array[String] = []
var _hauler: StandingShip
var _heavy: StandingShip
var _uncuttable := 0               # lit ground that no laser cuts (the ground's floor): a build must never ask for it


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _parked() -> Array:
	return _game.get("parked")


## How many of a parked ship's solid tiles are WRECK, drawn from its own picture: [solid, right].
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


## How many tiles of the pad's footprint are hull.
func _pad_tiles() -> int:
	var rect: Rect2i = _drones.get("_ship_rect")
	var n := 0
	for y in rect.size.y:
		for x in rect.size.x:
			if int(_game.call("tile", rect.position + Vector2i(x, y))) == WorldGen.Tile.WRECK:
				n += 1
	return n


## A ship of the catalogue laid out on the blueprint and BUILD pressed.
func _build(ship: StringName) -> void:
	if not bool(_screen.call("lay_out", ship)) or not bool(_screen.call("build")):
		printerr("smoke_ships: the %s could not be laid out and built (%s)" % [ship, (_game.get("plan") as ShipPlan).problems()])
		quit(1)


func _next() -> void:
	_step += 1
	_since = 0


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
	if _tick < 60:
		return false
	_since += 1
	if _since > MOST_TICKS:
		printerr("smoke_ships: step %d did not finish in %d ticks" % [_step, MOST_TICKS])
		quit(1)
		return true
	var fab := _game.get("fabricator") as FabricatorState
	match _step:
		0:      # the Hauler is built on the pad
			_drones = _surf.get_node("Drones")
			_screen = _surf.get_node("Fabricator")
			var sections := _game.get("sections") as SectionState
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				sections.advance(id, SectionState.DUG_OUT)
			_drones.call("_wake", false)
			_drones.call("debug_give_parts")
			_screen.call("set_free", true)
			_check(_parked().is_empty() and String(_drones.call("berth_refusal")) == "NO SHIP ON THE PAD", "at the start no ship stands anywhere, and there is none to move")
			_build(&"hauler")
			_next()
		1, 4:   # the player digs what the drones light, until it stands
			if not bool(_game.call("ship_assembled")):
				for cell: Vector2i in _drones.call("_assembly_blocked"):
					if int(_game.call("tile", cell)) == WorldGen.Tile.PAD:
						_uncuttable += 1
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				return false
			if _step == 1:
				# MOVE SHIP TO BERTH, with half a tank and an engine in it
				var ship := _game.get("ship") as Ship
				ship.fuel = 5.5
				_check(ship.fit(0, Item.make(&"engine", 2)) == null, "an engine fitted in the Hauler")
				var plan: ShipPlan = _game.get("plan")
				var tiles := _pad_tiles()
				_check(String(_drones.call("berth_refusal")) == "" and bool(_screen.call("move_to_berth")), "MOVE SHIP TO BERTH is taken")
				_check(bool(_drones.call("moving")) and _parked().size() == 1, "the drones are carrying it, and it is one of the parked ships already (a save now keeps it)")
				_hauler = _parked()[0]
				_check(_hauler.plan == plan and _hauler.ship == ship and _hauler.place == &"berth_0" and _hauler.arriving, "the same ship: its plan, its modules and fuel; bound for the first berth")
				_check(not bool(_game.call("ship_assembled")) and _pad_tiles() == 0 and (_game.get("plan") as ShipPlan).parts.is_empty() and fab.state(&"hauler") == FabricatorState.NONE, "the pad is bare (%d of %d tiles left), the blueprint empty, nothing came back to the fabricator" % [_pad_tiles(), tiles])
				_check(int(_standing(_hauler)[1]) == 0, "it does not stand on the berth before it is set down")
				_check(not bool(_drones.call("take_apart")) and not bool(_drones.call("move_to_berth")), "nothing else can be done with it on the way")
			else:
				_check((_game.call("standing") as Array).size() == 2 and _parked().size() == 1, "the Heavy stands on the pad with the Hauler still on its berth")
				var got := _standing(_hauler)
				var heavy := _game.get("ship") as Ship
				_check(is_equal_approx(heavy.fuel, heavy.hull.fuel) and heavy.item(0) == null, "and is a new ship: a full tank (%.1f of %.1f), nothing fitted" % [heavy.fuel, heavy.hull.fuel])
				print("smoke_ships: the HEAVY built on the pad (%d hull tiles, %.0f fuel) with the HAULER on berth 1 (%s of %s hull tiles as drawn): two ships stand" % [_pad_tiles(), heavy.fuel, got[1], got[0]])
			_next()
		2:      # the carry
			if bool(_drones.call("moving")):
				return false
			var got := _standing(_hauler)
			print("smoke_ships: the HAULER carried to %s in %d ticks: %s of %s hull tiles standing as drawn, %.1f fuel, engine fitted: %s" % [_hauler.place, _since, got[1], got[0], _hauler.ship.fuel, _hauler.ship.item(0) != null])
			_check(int(got[0]) > 0 and got[0] == got[1] and not _hauler.arriving, "set down: every hull tile is WRECK, drawn from its own picture")
			_check(is_equal_approx(_hauler.ship.fuel, 5.5) and _hauler.ship.item(0) != null, "with its fuel and its engine")
			_next()
		3:      # the next ship, with the first still standing
			_build(&"heavy")
			_next()
		5:      # BUILD beside the Hauler is its own Constructor; FUEL fills its tank
			var man := _surf.get_node("Astronaut") as Node2D
			man.set_physics_process(false)
			man.position = _drones.call("_foot_px", _hauler)
			var button: Dictionary = _drones.call("button_state", man)
			_check(button["do"] == &"build" and button["arg"] == _hauler and bool(_drones.call("press", button["do"], button["arg"])), "beside the Hauler the button is BUILD, for that ship (%s)" % button)
			_check(_game.call("ship_now") == _hauler.ship and _game.call("plan_now") == _hauler.plan, "the ship in hand is the Hauler")
			var pad_fuel := (_game.get("ship") as Ship).fuel
			_hauler.ship.fuel = 0.0
			(_game.get("stored") as Dictionary)[&"ice"] = 5
			var began := bool(_drones.call("begin_fuel"))
			var ticks := 0
			while bool(_drones.get("fuelling")) and ticks < 2000:
				_drones.call("_work_fuel", 1.0 / 60.0)
				ticks += 1
			print("smoke_ships: FUEL at the Hauler with five ice: %.1f in its tank, the Heavy's is %.1f as it was" % [_hauler.ship.fuel, (_game.get("ship") as Ship).fuel])
			_check(began and is_equal_approx(_hauler.ship.fuel, 10.0) and is_equal_approx((_game.get("ship") as Ship).fuel, pad_fuel), "the Hauler's tank was filled, not the Heavy's")
			_check(String(_drones.call("pad_refusal", _hauler)) == "A SHIP IS ON THE PAD" and not bool(_drones.call("move_to_pad", _hauler)), "it cannot go back to the pad while the Heavy is on it")
			# at the pad the button is the pad's ship
			man.position = _drones.get("_base_mid")
			button = _drones.call("button_state", man)
			_check(button["do"] == &"fabricator" or (button["do"] == &"build" and button["arg"] == null), "at the pad the button is the fabricator's or the pad's ship (%s)" % button)
			man.position = (_drones.get("_base_mid") as Vector2) + Vector2(640.0, -160.0)     # and away, clear of the pad
			# saved, and loaded into the running game
			var plans := [_hauler.plan.to_data(), (_game.get("plan") as ShipPlan).to_data()]
			_save.call("save_now")
			var meta := SaveIO.read_meta(String(_save.call("slot_dir", 0)))
			var ships: Array = meta.get("ships", [])
			_check(ships.size() == 2 and not (ships[0] as Dictionary).has("place") and ships[1]["place"] == "berth_0" and int(meta["summary"]["ships"]) == 2, "the save: the pad's ship, then the Hauler on its berth; the card counts two")
			_parked().clear()
			_check(bool(_save.call("load_slot", 0)) and _parked().size() == 1, "the save loads, with one ship on a berth")
			_hauler = _parked()[0]
			var got := _standing(_hauler)
			_check(_hauler.plan.to_data() == plans[0] and (_game.get("plan") as ShipPlan).to_data() == plans[1] and bool(_game.call("ship_assembled")), "each with its plan, the Heavy on the pad")
			_check(is_equal_approx(_hauler.ship.fuel, 10.0) and _hauler.ship.item(0) != null and int(got[0]) > 0 and got[0] == got[1], "the Hauler with its fuel and engine, standing as drawn")
			print("smoke_ships: saved and loaded: %d ships in the save; the Hauler on %s with %.1f fuel, the Heavy on the pad" % [ships.size(), _hauler.place, _hauler.ship.fuel])
			# the Heavy to the second berth
			_check(bool(_drones.call("move_to_berth")), "the Heavy is moved too")
			_heavy = _parked()[1]
			_check(_heavy.place == &"berth_1", "to the second berth")
			_next()
		6:
			if bool(_drones.call("moving")):
				return false
			var got := _standing(_heavy)
			_check(int(got[0]) > 0 and got[0] == got[1], "the Heavy stands on the second berth as drawn (%s of %s)" % [got[1], got[0]])
			_check(StringName(_game.call("free_berth", 0)) == &"" and (_game.call("standing") as Array).size() == 2, "both berths are taken")
			# a third ship is built; it has nowhere to go
			_build(&"interceptor")
			_next()
		7:
			if not bool(_game.call("ship_assembled")):
				for cell: Vector2i in _drones.call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				return false
			_check((_game.call("standing") as Array).size() == 3, "three ships stand: the pad and both berths")
			_check(String(_drones.call("berth_refusal")) == "BOTH BERTHS ARE TAKEN" and not bool(_drones.call("move_to_berth")), "the third cannot be moved: both berths are taken")
			print("smoke_ships: three ships stand; the third stays on the pad (%s)" % _drones.call("berth_refusal"))
			# it is taken apart, the blueprint cleared, and the Hauler carried back
			_check(bool(_screen.call("take_apart")), "the third is taken apart")
			_check(String(_drones.call("pad_refusal", _hauler)) == "CLEAR THE BLUEPRINT FIRST", "the Hauler cannot come back while a ship is on the blueprint")
			_screen.call("clear_all")
			_check(bool(_drones.call("move_to_pad", _hauler)) and _parked().size() == 1 and bool(_drones.call("moving")), "blueprint cleared: the Hauler is carried back to the pad")
			_check(_game.get("ship") == _hauler.ship and _game.get("plan") == _hauler.plan and _pad_tiles() == 0, "it is the fabricator's ship again, not yet set down")
			_next()
		8:
			if bool(_drones.call("moving")):
				return false
			var ship := _game.get("ship") as Ship
			_check(bool(_game.call("ship_assembled")) and _pad_tiles() == (_drones.get("_ship_solid") as PackedByteArray).count(1), "the Hauler stands on the pad (%d tiles)" % _pad_tiles())
			_check(is_equal_approx(ship.fuel, 10.0) and ship.item(0) != null and StringName(_game.call("free_berth", 0)) == &"berth_0", "with its fuel and engine; its berth is free")
			_check(bool(_screen.call("take_apart")) and _pad_tiles() == 0 and fab.state(&"hauler") == FabricatorState.REPAIRED, "and can be taken apart: the Hauler is a part in the fabricator again")
			print("smoke_ships: the HAULER carried back to the pad in %d ticks and taken apart; the HEAVY stays on berth 2" % _since)
			_check(_uncuttable == 0, "no build lit ground that cannot be cut (%d tiles of the ground's floor)" % _uncuttable)
			_save.call("delete_slot", 0)
			for f in _fails:
				printerr("smoke_ships: FAILED: " + f)
			print("smoke_ships: %d failures" % _fails.size())
			quit(mini(_fails.size(), 125))
			return true
	return false
