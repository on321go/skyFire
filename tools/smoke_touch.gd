extends SceneTree
## Smoke test of what Joey's iPad and iPhone showed on 2026-11-25 and 26, run by
## tools/check.sh on the planet of zones, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_touch.gd -- --save
## 1. One tap on a part in the fabricator's list (FREE) leaves it in hand. A touch screen
##    sends every tap twice, as a touch and as the click the engine makes of it; the panel
##    took both, so the tap that picked a part up put it back. Both events are given to the
##    panel here in one frame, as the engine gives them (seen under xvfb with a real touch).
## 2. The SHIPS page's question (which ships are found) costs next to nothing asked again.
## 3. Home's teleport pad is lit from the start, and an astronaut who reaches a dark pad
##    lights it; then the button there reads TELEPORT, and the touch that presses it
##    leaves the map open (it closed it: the same double event as 1).
## 4. A scanner pulse lights the wreck's nearest buried section (SiteGlow) and no site.
## 5. A glow crystal three tiles off recharges him at 60 a second, with the beam drawn.
## 6. A part is dragged from its tile onto the grid, and dragged again where it lies.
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
var _glow_at := -1
var _dragged := &""
var _was := Vector2i.ZERO
var _from := Vector2.ZERO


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


## A drag as a mouse or a finger gives it to the panel: pressed, moved in steps, let go.
func _drag(from: Vector2, to: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = from
	click.pressed = true
	_fab.set("_tap_frame", -1)                       # (several presses in one frame here; a person's are frames apart)
	_fab.call("_on_panel_input", click)
	for i in range(1, 9):
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, i / 8.0)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		_fab.call("_on_panel_input", motion)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	up.pressed = false
	_fab.call("_on_panel_input", up)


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
		_check(pads == [0], "a new game: home's pad is lit, and no other (%s)" % [pads])
		_check(not bool(_drones.get("awake")), "a new game: the drones asleep")
	if _tick >= 60 and _tick < 90:
		_on_pad(0)
	if _tick == 89:
		_check(pads == [0], "on home's pad, the drones asleep: still the one (%s)" % [pads])
		var b: Dictionary = _drones.call("button_state", _man)
		_check(b["show"] and not b["ok"] and String(b["text"]).contains("NO OTHER PAD"), "one pad lit: the button says so (%s)" % [b["text"]])
	if _tick >= 90 and _tick < 120:
		_on_pad(1)
	if _tick == 119:
		_check(pads == [0, 1], "on the next zone's pad: it lights (%s)" % [pads])
		var b: Dictionary = _drones.call("button_state", _man)
		_check(b["show"] and b["ok"] and b["do"] == &"teleport" and String(b["text"]) == "TELEPORT", "two lit: TELEPORT (%s)" % [b["text"]])
		# the press that opens the map is a click; the touch it was made of then falls on the map, in the same frame
		var map := _surf.get_node("DigMap")
		_drones.call("press", &"teleport", 1)
		var touch := InputEventScreenTouch.new()
		touch.position = Vector2(400.0, 200.0)
		touch.pressed = true
		map.call("_on_panel_input", touch)
		_check(bool(map.get("is_open")) and bool(map.get("choosing")), "TELEPORT pressed by a touch: the map is open to choose from, not closed by the same touch")
		if bool(map.get("is_open")):
			map.call("toggle")
		_check(bool(_drones.call("teleport", _man, 0)), "and it takes him home")
		_check(planet.zone_of(floori(_man.position.x / 16.0)) == 0, "he is at home")
	# 4. the scanner lights the wreck's nearest section from the surface over it, and no site
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var nose := st.placements[1]
	var over := Vector2i(nose.cell.x + nose.size.x / 2, int(_game.call("surface_y", nose.cell.x + nose.size.x / 2)) - 1)
	if _tick >= 120 and _tick < 300:
		_man.position = (Vector2(over) + Vector2(0.5, 0.0)) * 16.0
		_man.set("velocity", Vector2.ZERO)
	if _tick == 281:
		_man.set("scan_left", 5.0)
	if _tick == 297:
		var glow := _surf.get_node("LootGlints").get_child(-1)
		var lit: Array = glow.call("lit")
		var sites := 0
		for i: int in lit:
			sites += 1 if Structures.is_site(i) else 0
		_check(lit.has(1) and sites == 0, "a scan over the nose lights it and no site (%s)" % [lit])
		print("smoke_touch: a scan lights %s" % [lit])
		var marked: Array = _surf.get_node("LootGlints").get_child(-2).call("marked")      # AnvilMarks: the crashed ship's pieces that show, and never a site's spare part
		var spare := 0
		for i: int in marked:
			spare += 1 if Structures.is_site(i) else 0
		_check(marked.has(1) and spare == 0, "the nose, which shows, is marked as the ship's own and no spare part is (%s)" % [marked])
	# 5. a glow crystal three tiles off recharges him at 60 a second through a beam
	if _tick >= 122 and _glow_at < 0 and not bool(_man.get("frozen")):      # once the ground there is loaded
		_glow_at = _tick
		_game.call("set_tile", over + Vector2i(3, -2), WorldGen.Tile.GLOW, -1)
		_man.call("set_energy", 5.0)
	if _glow_at >= 0 and _tick == _glow_at + 38:
		var e := float(_man.get("energy"))
		var tether := _man.get_child(-1)
		_check(e > 5.0 + 60.0 * 0.4, "38 ticks beside a crystal: energy %.1f from 5" % e)
		_check(bool(tether.call("showing")), "and the beam is drawn")
		print("smoke_touch: beside a crystal: energy 5 to %.1f in 38 ticks; the beam %s" % [e, tether.call("showing")])
		_game.call("set_tile", over + Vector2i(3, -2), WorldGen.Tile.AIR, -1)
	if _tick == 300:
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
	if _tick == 320:
		_fab.call("toggle")
		_fab.call("set_free", true)
	if _tick == 330:
		var listed: Array = _fab.call("_listed")
		var id: StringName = listed[6]
		_tap((_fab.call("_row_rect", _fab.call("_slot", 6)) as Rect2).get_center())
		_check(_fab.get("_hand") == id, "one tap on %s: in hand (hand '%s')" % [id, _fab.get("_hand")])
	if _tick == 332:                                 # a frame later: a second tap on its tile keeps it in hand (REMOVE puts it back)
		_tap((_fab.call("_row_rect", _fab.call("_slot", 6)) as Rect2).get_center())
		_check(_fab.get("_hand") != &"", "a second tap on its tile: still in hand")
	# 6. the drag: the part in hand is pressed on its tile, pulled over the grid and let go there;
	#    then pressed where it lies, pulled three cells right and let go; a tap on it does not take it off
	if _tick == 333:
		var id: StringName = _fab.get("_hand")
		var grid: Rect2 = _fab.call("_grid_rect")
		var cell := float(_fab.call("_cell_px"))
		var tile: Vector2 = (_fab.call("_row_rect", _fab.call("_slot", 6)) as Rect2).get_center()
		var a := grid.position + Vector2(4.5, 6.5) * cell
		_check((_fab.call("_pointer", Vector2(100.0, 100.0)) as Vector2).y < 100.0, "after a touch, a dragged part is drawn above the finger")
		_fab.set("_touched", false)                      # the drags below are a mouse's: the part goes where the pointer is
		_drag(tile, a)
		var plan := _game.get("plan") as ShipPlan
		_check(plan.find(id) != null and _fab.get("_hand") == &"", "dragged from its tile and let go over the grid: on the blueprint (%s)" % [_fab.get("_said")])
		_dragged = id
		if plan.find(id) != null:
			_was = plan.find(id).at
			_from = grid.position + (Vector2(_was) + Vector2(0.5, 0.5)) * cell
			for c: Vector2i in plan.find(id).hull_cells():       # a cell of its hull to take it by
				_from = grid.position + (Vector2(c) + Vector2(0.5, 0.5)) * cell
				break
	if _tick == 335 and _dragged != &"":
		var plan := _game.get("plan") as ShipPlan
		var cell := float(_fab.call("_cell_px"))
		_drag(_from, _from + Vector2(3.0, 0.0) * cell)
		_check(plan.find(_dragged) != null and plan.find(_dragged).at == _was + Vector2i(3, 0), "pressed where it lies and pulled three cells right: it moved (%s to %s)" % [_was, plan.find(_dragged).at if plan.find(_dragged) != null else null])
	if _tick == 337 and _dragged != &"":
		var plan := _game.get("plan") as ShipPlan
		var cell := float(_fab.call("_cell_px"))
		_tap(_from + Vector2(3.0, 0.0) * cell)
	if _tick == 339 and _dragged != &"":
		var plan := _game.get("plan") as ShipPlan
		var cell := float(_fab.call("_cell_px"))
		_tap(_from + Vector2(3.0, 0.0) * cell)
		_check(plan.find(_dragged) != null and _fab.get("_sel") == _dragged, "tapped twice where it lies: chosen, still on the blueprint")
		_fab.call("clear_all")
	if _tick == 342:
		_fab.call("set_catalogue", true)
		var r: Rect2 = _fab.call("_ship_rect", 1)
		_tap(r.get_center())
		_check(_fab.get("_ship_sel") != &"", "a tap on a ship of the SHIPS page chooses it")
	if _tick == 280:
		_check(_glow_at >= 0, "the ground over the nose was loaded in time for the crystal")
	if _tick == 350:
		for f in _fails:
			printerr("smoke_touch: FAIL ", f)
		print("smoke_touch: %s" % ("OK" if _fails.is_empty() else "%d FAILED" % _fails.size()))
		quit(0 if _fails.is_empty() else 1)
		return true
	return false
