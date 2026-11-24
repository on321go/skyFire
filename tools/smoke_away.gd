extends SceneTree
## Smoke test of the wreck's own ship gone from its pad (Joey, 2026-11-24, on his iPad: he
## flew the Anvil to the mesas, came down in the open, restarted, flew it on to a berth,
## restarted, and "had 2 Anvils on the Mesa berth pads"; and the game ran at 5 frames a
## second from the moment the Anvil stood away from its pad):
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_away.gd -- --save
## In a save slot of its own (user://smoke_away). First: the drones wake when one section
## is dug out, not all three. Then the Anvil is built from the wreck's
## sections, launched and brought down in the open in zone 1. Then: a tick of the digging
## world costs what it did before the ship stood there (its footprint is not made anew
## several times a tick); the game is saved and loaded, and there is one Anvil, where it
## stood, and none on home's pad.

const ROOT := "user://smoke_away"

var _game: Node
var _save: Node
var _tick := 0
var _step := 0
var _since := 0
var _last := 0
var _on_pad_ms := 0.0
var _fails: PackedStringArray = []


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
	_last = Time.get_ticks_usec()


func _dig() -> Node:
	return current_scene if current_scene != null and current_scene.has_node("Drones") else null


func _hull_tiles_at_home() -> int:
	var n := 0
	var planet := _game.get("planet") as PlanetDef
	var mid := planet.zone_middle(0)
	for x in range(mid - 60, mid + 60):
		for y in range(-40, 20):
			if bool(_game.call("is_ship_hull", Vector2i(x, y))):
				n += 1
	return n


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var planet := _game.get("planet") as PlanetDef
	if _tick == 1:
		if not bool(_game.get("saves_enabled")) or planet.zone_count <= 0:
			printerr("smoke_away: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		change_scene_to_file("res://surface/surface.tscn")
	if _tick < 60:
		return false
	_since += 1
	if _tick > 20000:
		printerr("smoke_away: did not finish (step %d)" % _step)
		quit(1)
		return true
	var dig := _dig()
	var toy := current_scene if current_scene != null and current_scene.get("joined") != null else null
	match _step:
		0:
			# one section found is enough to wake the drones (Joey, 2026-11-24: "Let's call drones when each piece is found")
			var drones := dig.get_node("Drones")
			var sections := _game.get("sections") as SectionState
			if _since == 1:
				_check(not bool(drones.get("awake")), "the drones sleep until a section is dug out")
				sections.advance(&"nose", SectionState.DUG_OUT)
			if not bool(drones.get("awake")):
				if _since > 600:
					_check(false, "the drones wake when the first section is dug out")
					drones.call("_wake", false)
				return false
			print("smoke_away: the drones woke %d ticks after the nose alone was dug out (cargo and engines still buried)" % _since)
			_check(sections.stage(&"cargo") == SectionState.BURIED and sections.stage(&"engines") == SectionState.BURIED, "with the other two still buried")
			for id: StringName in [&"cargo", &"engines"]:
				sections.advance(id, SectionState.DUG_OUT)
			drones.call("debug_give_parts")
			dig.get_node("Fabricator").call("lay_out", &"anvil")
			_next()
		1:
			var drones := dig.get_node("Drones")
			if not bool(_game.call("ship_assembled")):
				if not bool(drones.get("assembling")) and _tick % 30 == 0:
					for part in (_game.get("plan") as ShipPlan).parts:
						dig.get_node("Fabricator").call("repair", part.id)
					dig.get_node("Fabricator").call("build")
				for cell: Vector2i in drones.call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				_last = Time.get_ticks_usec()
				_since = 0
				return false
			if _since == 300:                        # built and still: what a tick costs with the Anvil on its pad
				_last = Time.get_ticks_usec()
			if _since == 600:
				_on_pad_ms = (Time.get_ticks_usec() - _last) / 300000.0
				_game.set("hand", null)
				_check(bool(drones.call("lift_off")), "LAUNCH")
				_next()
		2:
			if toy == null:
				return false
			if _since > 40:
				var def: FlightDef = toy.get("def")
				toy.get_node("Ship").call("to_ground", Zones.middle(def.ring_px, float(toy.get("zone_first")), 1) + 170.0 * 16.0)
				toy.set("_lifted", true)
				toy.call("end_flight", int(toy.call("zone_now")), false)
				_next()
		3:
			if dig == null or not (_game.get("flight") as Dictionary).is_empty():
				_since = 0
				return false
			if _since == 120:
				_last = Time.get_ticks_usec()
			if _since == 420:
				var away_ms := (Time.get_ticks_usec() - _last) / 300000.0
				var parked: Array = _game.get("parked")
				print("smoke_away: a tick of the digging world: %.2f ms with the Anvil on its pad, %.2f ms with it standing in the open in zone 1" % [_on_pad_ms, away_ms])
				_check(away_ms < _on_pad_ms * 2.5 + 1.0, "a tick costs no more with the Anvil away from its pad (%.2f ms; %.2f ms on it)" % [away_ms, _on_pad_ms])
				_check(parked.size() == 1 and (parked[0] as StandingShip).place == StandingShip.OPEN and not bool(_game.call("ship_assembled")), "the Anvil stands in the open and the pad is bare")
				_check(_hull_tiles_at_home() == 0, "no hull is left at home (%d tiles)" % _hull_tiles_at_home())
				_save.call("save_now")
				(_game.get("parked") as Array).clear()       # as the game is when it has just been started: it knows of no ship yet
				(_game.get("fabricator") as FabricatorState).ship_built = false
				_check(bool(_save.call("load_slot", 0)), "the save loads")
				parked = _game.get("parked")
				var fab := _game.get("fabricator") as FabricatorState
				print("smoke_away: saved and loaded: %d ship(s) parked, a ship on the pad: %s, the blueprint holds %d parts, %d hull tiles at home" % [
						parked.size(), fab.ship_built, (_game.get("plan") as ShipPlan).parts.size(), _hull_tiles_at_home()])
				_check(parked.size() == 1 and (parked[0] as StandingShip).place == StandingShip.OPEN, "loaded: one Anvil, in the open where it stood")
				_check(not fab.ship_built and not bool(_game.call("ship_assembled")) and (_game.get("plan") as ShipPlan).parts.is_empty(), "loaded: no second Anvil on home's pad (ship_built %s, %d parts on the blueprint)" % [fab.ship_built, (_game.get("plan") as ShipPlan).parts.size()])
				_check(_hull_tiles_at_home() == 0, "loaded: no hull at home (%d tiles)" % _hull_tiles_at_home())
				_save.call("delete_slot", 0)
				for f in _fails:
					printerr("smoke_away: FAILED: " + f)
				print("smoke_away: %d failures" % _fails.size())
				quit(mini(_fails.size(), 125))
				return true
	return false
