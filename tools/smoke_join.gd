extends SceneTree
## Headless smoke test of the join (docs/tech-spec-m5.md step 18), run by tools/check.sh on
## the planet of zones, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_join.gd -- --save
## The Hauler is built at home and LAUNCH pressed: the flight opens at once with it standing
## on home's ground. The autopilot hops it to the next zone; the soft landing
## ends the flight and the digging world opens there: the ship stands on a berth with
## the fuel it landed with, the astronaut beside it, and the base follows. Then from there:
## a zone whose berths are taken cannot be chosen, and landing in it tows the ship back
## with its fuel; a tow for an empty tank brings it back empty. Last (step 22b): it comes
## down in the open in a zone whose berths are full and stands there; RECALL brings it back.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_join"
const MOST_TICKS := 14000         # the longest step is the hop: about 150 s of flight

var _game: Node
var _save: Node
var _tick := 0
var _step := 0
var _since := 0
var _fails: Array[String] = []
var _fuel_landed := -1.0
var _ship: StandingShip
var _open_col := 0
var _pads_before: Array = []
var _old_cell := Vector2i.ZERO
var _lines := {}                  # the hop tutorial's lines seen while the autopilot flew


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _next() -> void:
	_step += 1
	_since = 0


## The scene that is up, if it is the digging world (it has the drones) or the flight (it has `joined`).
func _dig() -> Node:
	return current_scene if current_scene != null and current_scene.has_node("Drones") else null


func _toy() -> Node:
	return current_scene if current_scene != null and current_scene.get("joined") != null else null


func _flight() -> Dictionary:
	return _game.get("flight")


## The digging world is up and the ship is down: nothing in flight, nothing being carried, the fabricator unfolded.
func _settled() -> bool:
	var dig := _dig()
	if dig == null or not _flight().is_empty():
		return false
	var drones := dig.get_node("Drones")
	return bool(drones.get("awake")) and not bool(drones.call("moving")) and float(drones.get("_unfold_s")) >= 0.9


func _tiles_of(s: StandingShip) -> Array:
	var fp := s.footprint()
	var size: Vector2i = fp["size"]
	var solid := 0
	var right := 0
	for y in size.y:
		for x in size.x:
			if (fp["solid"] as PackedByteArray)[y * size.x + x] != 0:
				solid += 1
				if int(_game.call("tile", s.cell + Vector2i(x, y))) == WorldGen.Tile.WRECK:
					right += 1
	return [solid, right]


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var planet := _game.get("planet") as PlanetDef
	if _tick == 1:
		if not bool(_game.get("saves_enabled")) or planet.zone_count <= 0:
			printerr("smoke_join: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		change_scene_to_file("res://surface/surface.tscn")
	if _tick < 60:
		return false
	_since += 1
	if _since > MOST_TICKS:
		printerr("smoke_join: step %d did not finish in %d ticks (flight %s)" % [_step, MOST_TICKS, _flight()])
		quit(1)
		return true
	var fab := _game.get("fabricator") as FabricatorState
	match _step:
		0:      # the Hauler is built at home
			var dig := _dig()
			if dig == null:
				return false
			var drones := dig.get_node("Drones")
			var sections := _game.get("sections") as SectionState
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				sections.advance(id, SectionState.DUG_OUT)
			drones.call("_wake", false)
			drones.call("debug_give_parts")
			var screen := dig.get_node("Fabricator")
			screen.call("set_free", true)
			(dig.get_node("Astronaut") as Node2D).position += Vector2(800.0, -200.0)       # clear of the pad
			if not bool(screen.call("lay_out", &"hauler")) or not bool(screen.call("build")):
				printerr("smoke_join: the Hauler could not be built")
				quit(1)
			_next()
		1:      # LAUNCH: it lifts off here
			var drones := _dig().get_node("Drones")
			if not bool(_game.call("ship_assembled")):
				for cell: Vector2i in drones.call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				return false
			_game.set("hand", null)
			_check(String(drones.call("launch_refusal", null)) == "" and bool(drones.call("lift_off")), "LAUNCH: the Hauler lifts off from the pad")
			var rect: Rect2i = drones.get("_ship_rect")
			var left := 0
			for y in rect.size.y:
				for x in rect.size.x:
					if int(_game.call("tile", rect.position + Vector2i(x, y))) == WorldGen.Tile.WRECK:
						left += 1
			_check(left == 0 and not bool(drones.call("moving")) and _flight().get("from") == 0 and _flight().get("place") == &"build" and not bool(_game.call("flight_arriving")), "its tiles are gone, with nothing shown of a lift-off here; the flight is from home's build pad (%s)" % _flight())
			_check(bool(_game.call("ship_assembled")), "it is still the pad's ship (a game closed now comes back with it standing there)")
			_next()
		2:      # the flight opens over home's ground; the autopilot hops to the next zone
			var toy := _toy()
			if toy == null:
				return false
			var first := float(toy.get("zone_first"))
			var def: FlightDef = toy.get("def")
			var ship := toy.get_node("Ship")
			_check(bool(toy.get("joined")) and int(toy.call("zone_now")) == 0 and absf(float((ship.get("strip") as Vector2).x) - Zones.middle(def.ring_px, first, 0)) < 1.0, "the flight is joined and begins on home's ground")
			_check(is_equal_approx((ship.get("state") as FlightState).fuel, (_game.call("ship_now") as Ship).fuel), "with what is in its tank")
			toy.call("set_destination", 1)
			toy.call("_process", 0.016)
			_check(String(toy.call("tutorial_text")) == "PRESS AUTOPILOT TO WATCH A HOP" and String((toy.get("_auto") as Button).text) == "AUTOPILOT\nWATCH A HOP", "the first destination: AUTOPILOT is pointed at (\"%s\")" % toy.call("tutorial_text"))
			_check(bool(toy.call("start_autopilot")), "the autopilot takes it to the next zone")
			print("smoke_join: LAUNCH at home's pad; the flight opened over zone %d after %d ticks; AUTOPILOT TO %s" % [toy.call("zone_now"), _since, Zones.title(1)])
			_next()
		3:      # the soft landing ends the flight
			if _toy() != null:                           # the hop tutorial: each of the autopilot's moves is named as it makes it
				var line := String(_toy().call("tutorial_text"))
				if line != "" and not _lines.has(line):
					_lines[line] = _lines.size()
			if bool(_game.call("flight_arriving")) and _fuel_landed < 0.0:
				_fuel_landed = float(_flight()["fuel"])
				_check(_flight()["to"] == 1 and _flight()["at"] == &"berth_0" and not bool(_flight()["towed"]), "the flight ended in zone 1, bound for its first berth (%s)" % _flight())
				print("smoke_join: landed in zone %d after %d ticks of flight with %.2f fuel" % [_flight()["to"], _since, _fuel_landed])
			if not _settled():
				return false
			var dig := _dig()
			var parked: Array = _game.get("parked")
			_check(parked.size() == 1, "one ship on a berth (%d)" % parked.size())
			if parked.size() != 1:
				quit(1)
				return true
			_ship = parked[0]
			var got := _tiles_of(_ship)
			var man := dig.get_node("Astronaut") as Node2D
			var man_zone := planet.zone_of(floori(man.position.x / 16.0))
			print("smoke_join: in the digging world: the ship on %s of zone %d at %s, %s of %s hull tiles, %.2f fuel; the astronaut in zone %d; the fabricator in zone %d at %s" % [
					_ship.place, _ship.zone, _ship.cell, got[1], got[0], _ship.ship.fuel, man_zone, fab.zone, fab.cell])
			_check(_ship.zone == 1 and _ship.place == &"berth_0" and not _ship.arriving and int(got[0]) > 0 and got[0] == got[1] and planet.zone_of(_ship.cell.x) == 1, "the Hauler stands on zone 1's first berth")
			_check(is_equal_approx(_ship.ship.fuel, _fuel_landed) and _fuel_landed > 0.0 and _fuel_landed < _ship.ship.hull.fuel, "with the fuel it landed with (%.2f, landed with %.2f of %.2f)" % [_ship.ship.fuel, _fuel_landed, _ship.ship.hull.fuel])
			_check(man_zone == 1 and absf(man.position.x - (_ship.cell.x + _ship.footprint()["size"].x * 0.5) * 16.0) < 30.0 * 16.0, "the astronaut is beside it")
			_check(fab.zone == 1 and planet.zone_of(fab.cell.x) == 1 and not bool(_game.call("ship_assembled")), "the base followed: the fabricator is in zone 1, its pad bare")
			_check((_game.get("plan") as ShipPlan).parts.is_empty(), "and the blueprint is empty for the next ship")
			# the hop tutorial (step 22): the four lines, in order, each once; then never again
			var told: Dictionary = _game.get("tutorial")
			print("smoke_join: the hop tutorial named the autopilot's moves: %s" % [_lines.keys()])
			_check(_lines.keys() == ["CLIMB TO THE BRIGHT CLOUDS", "LEAN TOWARDS MESAS", "ENGINES OFF: COAST", "TURN ROUND AND BURN TO LAND"], "the autopilot's four moves were named in order (%s)" % [_lines.keys()])
			_check(told.has("watch") and told.has("auto") and not told.has("hand"), "AUTOPILOT was pointed at and its hop named: both are done, the hop by hand is not (%s)" % told)
			# the teleport pads (step 20): home's lit when the drones woke, zone 1's by this landing
			var lit: Array = _game.get("lit_pads")
			var drones := dig.get_node("Drones")
			var map := dig.get_node("DigMap")
			_check(lit == [0, 1], "two teleport pads are lit: home's and zone 1's (%s)" % [lit])
			var st := (_game.get("edits") as WorldEdits).sampler.structures
			var pad_col := LandingGrounds.teleport_column(planet, 1, st)
			man.position = Vector2(pad_col + 0.5, float(_game.call("surface_y", pad_col)) - 1.5) * 16.0
			var button: Dictionary = drones.call("button_state", man)
			_check(button["do"] == &"teleport" and bool(button["ok"]) and int(drones.call("teleport_zone", man)) == 1, "on zone 1's pad the button is TELEPORT (%s)" % button)
			_check(bool(drones.call("press", button["do"], button["arg"])) and bool(map.get("is_open")) and bool(map.get("choosing")), "it opens the map to choose a ground")
			_check(not bool(map.call("teleport_to", 2)) and not bool(map.call("teleport_to", 1)) and bool(map.get("is_open")), "a dark pad, or the one he stands on, is not a choice")
			_check(bool(map.call("teleport_to", 0)) and not bool(map.get("is_open")), "home's is: the map closes")
			var home_col := LandingGrounds.teleport_column(planet, 0, st)
			_check(absf(man.position.x - posmod(home_col, planet.ring_tiles()) * 16.0) < 32.0 and int(drones.call("teleport_zone", man)) == 0, "and he stands on home's teleport pad (%s)" % man.position)
			map.call("_process", 0.016)                  # the banner (step 21): crossing into a zone names it across the screen
			_check(String((map.get("_banner") as Label).text) == "MOUNTAINS" and float(map.get("_banner_s")) < 0.1, "the zone's name is shown on crossing into it (\"%s\")" % (map.get("_banner") as Label).text)
			map.call("toggle")                           # the map opens on the zone he is in, and shows the whole planet at a press
			_check(bool(map.get("is_open")) and not bool(map.get("whole")) and map.call("_on_map", Vector2(pad_col, 0.0)) == map.get("OFF_MAP") and map.call("_on_map", Vector2(home_col, 0.0)) != map.get("OFF_MAP"), "the map opens on his zone: home's pad is on it, zone 1's is not")
			map.set("whole", true)
			_check(map.call("_on_map", Vector2(pad_col, 0.0)) != map.get("OFF_MAP"), "WHOLE PLANET: zone 1's pad is on the map too")
			map.call("toggle")
			_save.call("save_now")
			_check(SaveIO.read_meta(String(_save.call("slot_dir", 0))).get("pads") == [0.0, 1.0], "the lit pads are saved (%s)" % [SaveIO.read_meta(String(_save.call("slot_dir", 0))).get("pads")])
			print("smoke_join: teleport pads lit %s; from zone 1's pad to home's: the astronaut at %s" % [lit, man.position])
			# zone 2 is full: two ships stand on its berths
			for berth: StringName in [&"berth_0", &"berth_1"]:
				var e := ShipCatalogue.entry(&"interceptor")
				var have: Array[StringName] = []
				have.assign(e["parts"])
				_check(bool(_game.call("park", StandingShip.make(ShipCatalogue.plan(e, have, ShipSpecs.library()), 2, berth))), "a ship stood on %s of zone 2" % berth)
			# LAUNCH from the berth
			_game.set("hand", _ship)
			_check(bool(dig.get_node("Drones").call("lift_off")) and _flight().get("from") == 1 and _flight().get("place") == &"berth_0" and int(_tiles_of(_ship)[1]) == 0, "LAUNCH from the berth: it lifts off, its tiles gone (%s)" % _flight())
			_next()
		4:      # a full zone cannot be chosen; landing in it tows the ship back with its fuel
			var toy := _toy()
			if toy == null:
				return false
			_check(int(toy.call("zone_now")) == 1, "the flight begins on zone 1's ground")
			toy.call("set_destination", 2)
			_check(int(toy.get("destination")) == -1 and String(toy.call("_message_text")).contains("IS FULL"), "zone 2 is full: it cannot be chosen (\"%s\")" % toy.call("_message_text"))
			toy.call("set_destination", 3)
			_check(int(toy.get("destination")) == 3, "zone 3 can")
			toy.call("_process", 0.016)
			_check(String(toy.call("tutorial_text")) == "" and String((toy.get("_auto") as Button).text) == "AUTOPILOT\nTO MUSHROOM FOREST", "the second time AUTOPILOT is not pointed at")
			var state := (toy.get_node("Ship")).get("state") as FlightState
			state.landed = false                         # in the air by hand: the first of the four lines prompts him
			_check(String(toy.call("tutorial_text")) == "CLIMB TO THE BRIGHT CLOUDS", "a hop by hand is prompted (\"%s\")" % toy.call("tutorial_text"))
			state.landed = true
			var fuel := ((toy.get_node("Ship")).get("state") as FlightState).fuel
			toy.set("_lifted", true)
			toy.call("end_flight", 2, false)             # as if it had come down softly in zone 2
			_check(_flight().get("to") == 1 and _flight().get("at") == &"berth_0" and bool(_flight().get("towed")) and is_equal_approx(float(_flight()["fuel"]), fuel), "landing in the full zone: towed back to the berth it left, with its fuel (%s)" % _flight())
			print("smoke_join: zone 2 full: \"%s\"; a landing there is towed back: %s" % [toy.call("_message_text"), _flight()])
			_next()
		5:
			if not _settled():
				return false
			var got := _tiles_of(_ship)
			_check(_ship.zone == 1 and _ship.place == &"berth_0" and got[0] == got[1] and (_game.get("parked") as Array).size() == 3, "it stands on its berth again (%s of %s tiles)" % [got[1], got[0]])
			_check(fab.zone == 1, "the base has not moved")
			# once more, and the tank runs dry: TOW BACK
			_game.set("hand", _ship)
			_check(bool(_dig().get_node("Drones").call("lift_off")), "LAUNCH again")
			_next()
		6:
			var toy := _toy()
			if toy == null:
				return false
			toy.set("_lifted", true)
			toy.call("_tow_home")
			_check(_flight().get("to") == 1 and bool(_flight().get("towed")) and is_zero_approx(float(_flight()["fuel"])), "TOW BACK: to the ground it left, empty (%s)" % _flight())
			_next()
		7:
			if not _settled():
				return false
			var got := _tiles_of(_ship)
			_check(_ship.zone == 1 and got[0] == got[1] and is_zero_approx(_ship.ship.fuel), "towed back, it stands on its berth with an empty tank (%.2f)" % _ship.ship.fuel)
			print("smoke_join: towed back to zone %d: %s of %s hull tiles, %.2f fuel" % [_ship.zone, got[1], got[0], _ship.ship.fuel])
			# landing anywhere (step 22b): once more, and down in the open in zone 2, whose berths are full
			_ship.ship.fuel = 9.0
			_pads_before = (_game.get("lit_pads") as Array).duplicate()      # (zone 2's is lit too by now: the two ships stood on its berths count as having landed there)
			_game.set("hand", _ship)
			_check(bool(_dig().get_node("Drones").call("lift_off")), "LAUNCH once more")
			_next()
		8:
			var toy := _toy()
			if toy == null:
				return false
			var def: FlightDef = toy.get("def")
			var ship := toy.get_node("Ship")
			ship.call("to_ground", Zones.middle(def.ring_px, float(toy.get("zone_first")), 2) + 150.0 * 16.0)      # 150 tiles east of zone 2's ground
			(ship.get("state") as FlightState).fuel = 6.5
			toy.set("_lifted", true)
			_open_col = int(toy.call("land_col"))
			_check(not bool(toy.call("over_ground")) and planet.zone_of(_open_col) == 2, "150 tiles from zone 2's middle is not over its landing ground")
			# the real ground from the air (step 23b): it stands as high in the flight as the digging world's ground is there
			var stands := -float((ship.get("strip") as Vector2).y)
			var half := ceili(float(ship.get("_half_wide")) / 16.0)
			var highest := -INF
			var rows := 1 << 30
			for c in range(_open_col - half, _open_col + half + 1):
				highest = maxf(highest, float(toy.call("ground_px", c)))
				rows = mini(rows, int(_game.call("ground_row", c)))
			var line := float(toy.call("ground_px", _open_col)) / 16.0 + float(_game.call("ground_row", _open_col))      # the row the strip's ground line is on here
			print("smoke_join: the real ground from the air: at column %d the ship stands %.0f px over the ground line (row %.2f); the highest ground under it is row %d" % [_open_col, stands, line, rows])
			_check(is_equal_approx(stands, highest) and absf((line - rows) * 16.0 - stands) < 1.0, "in the flight it stands on the highest ground under it, as high as the digging world has it (%.1f px; %.1f)" % [stands, (line - rows) * 16.0])
			toy.call("end_flight", int(toy.call("zone_now")), false)
			_check(_flight().get("at") == StandingShip.OPEN and _flight().get("to") == 2 and _flight().get("x") == _open_col and not bool(_flight().get("towed")), "a soft landing there: the ship stands in the open, in zone 2 (%s)" % _flight())
			_next()
		9:
			if not _settled():
				return false
			var dig := _dig()
			var fp := _ship.footprint()
			var size: Vector2i = fp["size"]
			var got := _tiles_of(_ship)
			var top := 1 << 30
			for x in size.x:
				top = mini(top, int(_game.call("ground_row", _ship.cell.x + x)))
			var man := dig.get_node("Astronaut") as Node2D
			print("smoke_join: landed in the open: the ship at %s (wanted its middle on column %d), %s of %s hull tiles, its hull %d rows over the highest ground under it, %.1f fuel; the fabricator still in zone %d; pads lit %s" % [
					_ship.cell, _open_col, got[1], got[0], top - (_ship.cell.y + size.y), _ship.ship.fuel, fab.zone, _game.get("lit_pads")])
			_check(_ship.place == StandingShip.OPEN and _ship.zone == 2 and got[0] == got[1] and int(got[0]) > 0, "it stands in the open in zone 2 (%s of %s tiles)" % [got[1], got[0]])
			_check(absi(_ship.cell.x + size.x / 2 - _open_col) <= 1, "where it came down (column %d, wanted %d)" % [_ship.cell.x + size.x / 2, _open_col])
			_check(top - (_ship.cell.y + size.y) >= 0 and top - (_ship.cell.y + size.y) <= 3, "on the highest ground under it, on its engines (%d rows over it)" % (top - (_ship.cell.y + size.y)))
			_check(is_equal_approx(_ship.ship.fuel, 6.5), "with the fuel it landed with")
			_check(fab.zone == 1 and _game.get("lit_pads") == _pads_before, "the base did not follow it and no pad was lit by it: those are for landing grounds (%s)" % [_game.get("lit_pads")])
			_check(absf(man.position.x - (_ship.cell.x + size.x) * 16.0) < 12.0 * 16.0 and planet.zone_of(floori(man.position.x / 16.0)) == 2, "the astronaut is beside it")
			_save.call("save_now")
			var saved: Array = SaveIO.read_meta(String(_save.call("slot_dir", 0))).get("ships", [])
			var found := false
			for entry: Variant in saved:
				if entry is Dictionary and entry.get("place") == "open":
					found = entry.get("cell") == [float(_ship.cell.x), float(_ship.cell.y)]
			_check(found, "it is saved in the open, with the cell it stands on")
			var drones := dig.get_node("Drones")
			_game.set("hand", _ship)
			_check(not bool(drones.call("begin_fuel")), "no hose reaches a ship in the open")
			_check((drones.call("open_ships") as Array).size() == 1 and String(drones.call("recall_refusal")) == "", "RECALL is offered: one ship in the open")
			_old_cell = _ship.cell
			_check(bool(drones.call("lift_off")), "LAUNCH from the open")
			_next()
		10:
			var toy := _toy()
			if toy == null:
				return false
			var ship := toy.get_node("Ship")
			_check(absi(int(toy.call("land_col")) - _open_col) <= 1 and not bool(toy.call("over_ground")), "the flight starts where the ship stood, not on a pad (column %d, it stood on %d)" % [int(toy.call("land_col")), _open_col])
			ship.call("to_ground", float((ship.get("strip") as Vector2).x) + 60.0 * 16.0)      # a hop of 60 tiles east
			(ship.get("state") as FlightState).fuel = 6.5
			toy.set("_lifted", true)
			_open_col = int(toy.call("land_col"))
			toy.call("end_flight", int(toy.call("zone_now")), false)
			_next()
		11:
			if not _settled():
				return false
			var size: Vector2i = _ship.footprint()["size"]
			var got := _tiles_of(_ship)
			var left := 0
			for y in size.y:
				for x in size.x:
					if bool(_game.call("is_ship_hull", _old_cell + Vector2i(x, y))):
						left += 1
			_check(_ship.place == StandingShip.OPEN and absi(_ship.cell.x + size.x / 2 - _open_col) <= 1 and got[0] == got[1] and left == 0, "open to open: it stands 60 tiles on (column %d, wanted %d; %s of %s tiles), nothing left where it was (%d)" % [_ship.cell.x + size.x / 2, _open_col, got[1], got[0], left])
			_old_cell = _ship.cell
			_check(bool(_dig().get_node("Fabricator").call("recall")) and bool(_dig().get_node("Drones").call("moving")), "RECALL: the drones bring it")
			_next()
		12:
			if not _settled():
				return false
			var got := _tiles_of(_ship)
			var size: Vector2i = _ship.footprint()["size"]
			var left := 0
			for y in size.y:
				for x in size.x:
					if bool(_game.call("is_ship_hull", _old_cell + Vector2i(x, y))):
						left += 1
			_check(_ship.zone == 1 and StandingShip.BERTHS.has(_ship.place) and got[0] == got[1] and left == 0, "recalled: it stands on a berth of the fabricator's ground (%s, zone %d), nothing left where it was (%d)" % [_ship.place, _ship.zone, left])
			_check(is_equal_approx(_ship.ship.fuel, 6.5) and (_dig().get_node("Drones").call("open_ships") as Array).is_empty(), "with its fuel; no ship is in the open now")
			print("smoke_join: RECALL brought it to %s of zone %d in %d ticks" % [_ship.place, _ship.zone, _since])
			_save.call("delete_slot", 0)
			for f in _fails:
				printerr("smoke_join: FAILED: " + f)
			print("smoke_join: %d failures" % _fails.size())
			quit(mini(_fails.size(), 125))
			return true
	return false
