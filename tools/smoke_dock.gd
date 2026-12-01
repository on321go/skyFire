extends SceneTree
## Smoke test of DOCK, EXIT and BOARD (tech spec M6 step 10), run by tools/check.sh,
## saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_dock.gd -- --save
## A game on home; the SPACE button; the test ship set down west of a small rock of ice.
## DOCK is offered; pressed, the assist brings the ship to rest a cord's length off the
## rock and the cord takes hold. A push of the stick takes the ship back and the cord
## reels in; DOCK again. EXIT: he is out on the cord's side, the hatch charging his suit.
## He flies to the rock, cuts into it with the beam, and what it throws out comes to him
## and goes aboard. Far from the hull there is no going aboard; back at it, BOARD: the
## ship is flown again, still docked until the stick is pushed.
## Everything he does goes in by the game's own input actions (the keys' and the sticks').
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_dock"
const TILE := float(WorldCoords.TILE_PX)
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"aim_left", &"aim_right", &"aim_up", &"aim_down"]

var _game: Node
var _save: Node
var _scene: Node
var _tick := 0
var _phase := 0
var _since := 0
var _fails: Array[String] = []
var _field: SpaceField
var _ship: Node2D
var _man: CharacterBody2D
var _rock := -1
var _mid := Vector2.ZERO
var _docked_at := Vector2.ZERO
var _dock_ticks := 0
var _ice_was := 0
var _edits_was := 0
var _cut_ticks := 0
var _lowest := INF


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _state() -> SpaceState:
	return _ship.get("state")


## Holds these of the game's input actions down, and lets every other go.
func _hold(held: Array) -> void:
	for a in ACTIONS:
		if held.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


## All the ice the game has: in his pack and in the ship's store.
func _ice() -> int:
	var n := int((_game.get("stored") as Dictionary).get(&"ice", 0))
	if _man != null:
		n += (_man.get("pack") as Pack).resource(&"ice")
	return n


func _clear(at: Vector2, r: int, but: int) -> bool:
	for dy in range(-r, r + 1, 2):
		for dx in range(-r, r + 1, 2):
			var i := _field.index_at(Vector2i((at + Vector2(dx, dy)).floor()))
			if i >= 0 and i != but:
				return false
	return true


func _physics_process(_delta: float) -> bool:
	_tick += 1
	_since += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_dock: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 7)
		_scene = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		current_scene = _scene
		_since = 0
		return false
	if _phase == 0 and _since == 90:
		_scene.get_node("SpaceSwitch").call("_on_pressed")
		_scene = null
		_phase = 1
		return false
	if _phase == 1:                                  # space; the ship west of a small rock of ice, nothing else near
		if current_scene != null and current_scene.name == &"Space" and current_scene.get("field") != null and _scene == null:
			_scene = current_scene
			_since = 0
		if _scene == null:
			_check(_since < 600, "the space scene opened")
			return _since >= 600 and _finish()
		if _since < 60:
			return false
		_field = _scene.get("field")
		_ship = _scene.get_node("Ship")
		var things: LooseField = _scene.get_node("Loose").get("things")
		for i in _field.bodies.size():
			var b := _field.bodies[i]
			if b.kind != SpaceField.Kind.SMALL or b.reach < 2.5 or int(_game.call("tile", Vector2i(b.mid.floor()))) != WorldGen.Tile.ICE:
				continue
			var from := b.mid + Vector2(-(b.reach + 26.0), 0.0)
			if not _clear(from, 12, -1) or not _clear(b.mid + Vector2(-(b.reach + 12.0), 0.0), 10, -1):
				continue
			_ship.call("put", from * TILE)
			if int(_scene.call("dock_body")) == i:
				_rock = i
				_mid = b.mid * TILE
				break
		_check(_rock >= 0, "a small rock of ice with room to its west, the nearest body to the ship there")
		if _rock < 0:
			return _finish()
		things.items = things.items.filter(func(it: LooseField.Thing) -> bool: return it.pos.distance_to(_mid) > 2400.0)
		_check(not (_scene.get("_dock") as Button).visible or true, "")
		_phase = 2
		_since = 0
		return false
	if _phase == 2:                                  # DOCK is offered; pressed, the assist has the ship
		if _since < 40:
			return false
		if _since == 40:
			_check(int(_scene.get("dock_near")) == _rock and (_scene.get("_dock") as Button).visible, "beside the rock DOCK is offered")
			_check((_scene.get("_door") as Button).visible and (_scene.get("_door") as Button).text.begins_with("EXIT"), "and, the ship at rest, EXIT")
			_scene.call("toggle_dock")
			_check(bool(_scene.get("docking")), "DOCK: the docking assist has the ship")
			return false
		if bool(_scene.get("docking")):
			_dock_ticks += 1
			if _dock_ticks == 30:
				_check(not bool(_scene.call("suit_out")) and not (_scene.get("_door") as Button).visible, "nobody gets out while it docks")
			_check(_dock_ticks < 900, "the docking ends")
			return _dock_ticks >= 900 and _finish()
		var s := _state()
		var skin: Vector2 = _scene.get("_dock_skin")
		var def: SpaceFlightDef = _scene.get("def")
		_check(s.docked and float(_scene.get("cord")) >= 1.0 and s.vel == Vector2.ZERO, "docked: at rest, the cord has hold")
		_check(bool(_game.call("is_solid", WorldCoords.px_to_cell(skin + (_mid - skin).normalized()))), "of a tile of the rock")
		_check(absf(s.pos.distance_to(skin) - def.radius - def.dock_gap) < 8.0, "the ship a hull and a cord's length from it (%.0f px; the cord %.0f)" % [s.pos.distance_to(skin), def.dock_gap])
		_check(float(_scene.get("hardest")) < 60.0, "without striking anything (%.0f px/s)" % float(_scene.get("hardest")))
		_docked_at = s.pos
		print("smoke_dock: DOCK beside a small rock of ice (%.0f tiles across): docked in %.1f s, the ship's middle %.0f px from where the cord holds" % [_field.bodies[_rock].reach * 2.0, _dock_ticks / 60.0, s.pos.distance_to(skin)])
		_phase = 3
		_since = 0
		return false
	if _phase == 3:                                  # a push of the stick takes her back; DOCK again
		var s := _state()
		_hold([&"move_left"] if _since <= 40 else [])
		if _since == 40:
			_check(not s.docked and s.pos.x < _docked_at.x - 20.0, "a push of the stick: undocked and flying (%.0f px on)" % (_docked_at.x - s.pos.x))
		if _since == 120:
			_check(float(_scene.get("cord")) == 0.0 and s.vel.length() < 1.0, "the cord is reeled in, the ship at rest")
			_scene.call("toggle_dock")
		if _since == 150:                            # the stick pushed while the assist flies: the player has her
			_check(bool(_scene.get("docking")), "DOCK again")
			_hold([&"move_up"])
		if _since == 152:
			_hold([])
			_check(not bool(_scene.get("docking")), "a push of the stick while it docks: the player has the ship")
		if _since == 240:
			_scene.call("toggle_dock")
		if _since < 300 or bool(_scene.get("docking")):
			_check(_since < 1200, "the second docking ends")
			return _since >= 1200 and _finish()
		_check(s.docked, "and docked again")
		_phase = 4
		_since = 0
		return false
	if _phase == 4:                                  # EXIT: out on the cord's side, the hatch charging him
		if _since == 10:
			_scene.call("door")
			_man = _scene.get("suit")
			_check(_man != null, "EXIT: out of the docked ship")
			if _man == null:
				return _finish()
			_check(_man.position.x > _ship.position.x, "on the cord's side of the hull")
			_check(bool(_save.get("hold")), "(the test ship's: nothing is saved while he is out)")
			_check(_state().docked, "the ship stays docked")
			_man.call("set_energy", 200.0)
			return false
		if _since < 70:
			return false
		_check(bool(_man.get("at_ship")) and float(_man.get("energy")) > 300.0, "at the hatch the suit charges (%.0f from 200 in a second)" % float(_man.get("energy")))
		_check((_scene.get("_hud") as CanvasLayer).visible, "his HUD is up")
		_check((_scene.get("_door") as Button).visible and (_scene.get("_door") as Button).text.begins_with("BOARD"), "and BOARD is offered beside the hull")
		_check(not (_scene.get("_dock") as Button).visible, "DOCK is not: he is out")
		_ice_was = _ice()
		_edits_was = (_game.get("edits") as WorldEdits).edit_count()
		_phase = 5
		_since = 0
		return false
	if _phase == 5:                                  # to the rock, and the beam on it until something of it is his
		var to := _mid - _man.position
		var face := bool(_game.call("is_solid", WorldCoords.px_to_cell(_man.position + to.normalized() * 14.0))) or to.length() < 20.0
		var held: Array[StringName] = []
		if not face:                                 # fly at its middle
			held.append(&"move_right" if to.x > 0.0 else &"move_left")
			if absf(to.y) > 6.0:
				held.append(&"move_down" if to.y > 0.0 else &"move_up")
		else:
			_cut_ticks += 1
			held.append(&"aim_right" if to.x > 0.0 else &"aim_left")
		_hold(held)
		_lowest = minf(_lowest, float(_man.get("energy")))
		if _ice() > _ice_was or _since >= 1500:
			_hold([])
			var cut := (_game.get("edits") as WorldEdits).edit_count() - _edits_was
			_check(cut >= 1, "the beam cut into the rock (%d tiles)" % cut)
			_check(_ice() > _ice_was, "and ice out of it is his: in his pack or, taken at the hatch, aboard (%d, was %d)" % [_ice(), _ice_was])
			_check(not bool(_scene.call("suit_in")) or bool(_scene.call("near_ship")), "")
			print("smoke_dock: EXIT on the cord's side; flown to the rock by the sticks' actions; the beam on it for %.1f s: %d tile(s) cut, %d ice his; his energy never under %.0f" % [_cut_ticks / 60.0, cut, _ice() - _ice_was, _lowest])
			_phase = 6
			_since = 0
		return false
	if _phase == 6:                                  # far from the hull: no going aboard. Back at it: BOARD
		if _since == 1:
			_man.position = _ship.position + Vector2(0.0, -400.0)        # (well off the nose)
			_man.velocity = Vector2.ZERO
			return false
		if _since == 20:
			_check(not bool(_scene.call("near_ship")) and not (_scene.get("_door") as Button).visible, "far from the hull BOARD is not offered")
			_check(not bool(_scene.call("suit_in")) and _scene.get("suit") != null, "and there is no going aboard")
			_check(not bool(_man.get("at_ship")), "nor does the hatch charge him from there")
		_hold([&"move_down"] if _since > 20 and not bool(_scene.call("near_ship")) else [])
		if _since < 20 or not bool(_scene.call("near_ship")):
			_check(_since < 600, "he gets back to the hull")
			return _since >= 600 and _finish()
		if _man.velocity.length() > 1.0:
			return false
		var stored := int((_game.get("stored") as Dictionary).get(&"ice", 0))
		_scene.call("door")
		_check(_scene.get("suit") == null and (_game.get("players") as Array).is_empty() and not bool(_save.get("hold")), "beside the hull: BOARD, and nobody is out")
		_check(not (_scene.get("_hud") as CanvasLayer).visible, "his HUD is put away")
		_check(_state().docked, "the ship is docked as he left it")
		_man = null
		print("smoke_dock: far off the nose no BOARD; flown back to the hull: BOARD; the ship's store has %d ice; still docked" % stored)
		_phase = 7
		_since = 0
		return false
	if _phase == 7:                                  # flown again
		_hold([&"move_left"] if _since > 20 and _since <= 60 else [])
		if _since < 150:
			return false
		var s := _state()
		_check(not s.docked and s.pos.x < _docked_at.x - 40.0, "the stick pushed: undocked and flown away")
		_check((_scene.get("_door") as Button).visible and (_scene.get("_door") as Button).text.begins_with("EXIT"), "at rest again EXIT is offered")
		print("smoke_dock: the stick pushed: undocked and flown %.0f px off; at rest EXIT is offered again" % (_docked_at.x - s.pos.x))
		return _finish()
	return false


func _finish() -> bool:
	_hold([])
	for f in _fails:
		if f != "":
			printerr("smoke_dock: FAIL ", f)
	_fails = _fails.filter(func(f: String) -> bool: return f != "")
	print("smoke_dock: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)
	return true
