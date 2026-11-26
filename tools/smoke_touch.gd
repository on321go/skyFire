extends SceneTree
## Smoke test of what Joey's iPad and iPhone showed on 2026-11-25 and 26, run by
## tools/check.sh on the planet of zones, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_touch.gd -- --save
## 1. One tap on a part in the fabricator's list (FREE) leaves it in hand. A touch screen
##    sends every tap twice, as a touch and as the click the engine makes of it; the panel
##    took both, so the tap that picked a part up put it back. Both events are given to the
##    panel here in one frame, as the engine gives them (seen under xvfb with a real touch).
## 2. The SHIPS page's question (which ships are found) costs next to nothing asked again.
## 3. An astronaut who reaches a dark teleport pad lights it: home's with the drones
##    asleep, the next zone's after; then the button there reads TELEPORT and works.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_touch"

var _game: Node
var _save: Node
var _surf: Node2D
var _drones: Node
var _fab: Node
var _man: Node2D
var _tick := 0
var _fails: Array[String] = []


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


## A tap as a touch screen gives it: the touch, then the click made of it, both pressed
## and both let go, in one frame.
func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = at
		touch.pressed = down
		_fab.call("_on_panel_input", touch)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.pressed = down
		_fab.call("_on_panel_input", click)


func _on_pad(zone: int) -> void:
	var planet := _game.get("planet") as PlanetDef
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var col := LandingGrounds.teleport_column(planet, zone, st)
	_man.position = Vector2(col + 0.5, float(_game.call("surface_y", col)) - 1.0) * 16.0
	_man.set("velocity", Vector2.ZERO)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var planet := _game.get("planet") as PlanetDef
	if _tick == 1:
		if not bool(_game.get("saves_enabled")) or planet.zone_count <= 0:
			printerr("smoke_touch: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_surf)
		current_scene = _surf
	if _tick < 60:
		return false
	var pads := _game.get("lit_pads") as Array
	if _tick == 60:
		_drones = _surf.get_node("Drones")
		_fab = _surf.get_node("Fabricator")
		_man = (_game.get("players") as Array)[0]
		_check(pads.is_empty(), "a new game: no pad lit")
		_check(not bool(_drones.get("awake")), "a new game: the drones asleep")
	if _tick >= 60 and _tick < 90:
		_on_pad(0)
	if _tick == 89:
		_check(pads == [0], "on home's pad, the drones asleep: it lights (%s)" % [pads])
		var b: Dictionary = _drones.call("button_state", _man)
		_check(b["show"] and not b["ok"] and String(b["text"]).contains("NO OTHER PAD"), "one pad lit: the button says so (%s)" % [b["text"]])
	if _tick >= 90 and _tick < 120:
		_on_pad(1)
	if _tick == 119:
		_check(pads == [0, 1], "on the next zone's pad: it lights (%s)" % [pads])
		var b: Dictionary = _drones.call("button_state", _man)
		_check(b["show"] and b["ok"] and b["do"] == &"teleport" and String(b["text"]) == "TELEPORT", "two lit: TELEPORT (%s)" % [b["text"]])
		_check(bool(_drones.call("teleport", _man, 0)), "and it takes him home")
		_check(planet.zone_of(floori(_man.position.x / 16.0)) == 0, "he is at home")
	if _tick == 120:
		var edits := _game.get("edits") as WorldEdits
		_fab.call("ship_state", &"heavy")
		var t0 := Time.get_ticks_usec()
		for n in 8:
			_fab.call("ship_state", &"heavy")
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		_check(ms < 8.0, "the SHIPS page's eight questions: %.1f ms" % ms)
		print("smoke_touch: eight ship_state: %.2f ms" % ms)
		_check(not edits.section_showing(Structures.SECTIONS), "the first site is still hidden")
		_drones.call("debug_give_parts")
	if _tick == 140:
		_fab.call("toggle")
		_fab.call("set_free", true)
	if _tick == 150:
		var listed: Array = _fab.call("_listed")
		var id: StringName = listed[6]
		_tap((_fab.call("_row_rect", _fab.call("_slot", 6)) as Rect2).get_center())
		_check(_fab.get("_hand") == id, "one tap on %s: in hand (hand '%s')" % [id, _fab.get("_hand")])
	if _tick == 152:                                 # a frame later: a second tap puts it back
		_tap((_fab.call("_row_rect", _fab.call("_slot", 6)) as Rect2).get_center())
		_check(_fab.get("_hand") == &"", "a second tap: put back")
	if _tick == 154:
		_fab.call("set_catalogue", true)
		var r: Rect2 = _fab.call("_ship_rect", 1)
		_tap(r.get_center())
		_check(_fab.get("_ship_sel") != &"", "a tap on a ship of the SHIPS page chooses it")
	if _tick == 160:
		for f in _fails:
			printerr("smoke_touch: FAIL ", f)
		print("smoke_touch: %s" % ("OK" if _fails.is_empty() else "%d FAILED" % _fails.size()))
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
