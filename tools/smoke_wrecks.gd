extends SceneTree
## Smoke test of derelicts and ship pieces (tech spec M6 step 12), run by tools/check.sh,
## saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_wrecks.gd -- --save
## A game on home; the SPACE button; the test ship beside the first derelict, which lies
## buried in an asteroid of its own: even a blue laser beside it opens nothing. Dug out
## all round, with a grey laser the hold is sealed and says so. With a blue one: it opens
## and throws out its six modules, which come to rest. Then a ship piece:
## dug free with the ship out of reach it stays where it is and he is told; the ship
## brought within reach, her drones crate it and it is in her hold, its tiles gone from
## the rock. A second, dug free with the ship beside it, is crated at once. BACK TO
## DIGGING: both are in the fabricator and the hold is empty; and a hold with something
## in it is saved and loaded.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_wrecks"
const TILE := float(WorldCoords.TILE_PX)

var _game: Node
var _save: Node
var _scene: Node
var _tick := 0
var _phase := 0
var _since := 0
var _fails: Array[String] = []
var _field: SpaceField
var _st: Structures
var _ship: Node2D
var _man: CharacterBody2D
var _pickups: Node
var _wreck := -1
var _pieces: Array[int] = []
var _lying := 0
var _tier_was := 1


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _sections() -> SectionState:
	return _game.get("sections")


func _news() -> String:
	return String(_scene.get("_news"))


func _clear(at: Vector2, r: int) -> bool:
	return not _field.any_in(Rect2i(Vector2i(at.floor()) - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)))


## A clear spot for the ship `off` tiles from the middle of placement `i`, or INF.
func _spot(i: int, off: float) -> Vector2:
	var p := _st.placements[i]
	var mid := Vector2(p.cell) + Vector2(p.size) * 0.5
	for k in 16:
		var at := mid + Vector2.from_angle(PI + k * PI / 8.0) * off
		if _clear(at, 9) and _st.distance_to(i, Vector2i(at.floor())) > 8:
			return at * TILE
	return Vector2.INF


func _aboard() -> void:
	if _scene.get("suit") != null:
		_man.position = _man.get("hatch")
		_scene.call("suit_in")
		_man = null


func _dig_round(i: int) -> void:
	var p := _st.placements[i]
	for d in p.around:
		_game.call("set_tile", p.cell + d, WorldGen.Tile.AIR, -1)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	_since += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_wrecks: run with -- --save")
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
	if _phase == 1:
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
		_pickups = _scene.get_node("Pickups")
		_st = (_game.get("edits") as WorldEdits).sampler.structures
		(_scene.get("_input_source") as Node).set("enabled", false)
		(_scene.get_node("Loose").get("things") as LooseField).items.clear()
		_check(_scene.get_node_or_null("Salvage") != null, "what is placed in space is watched as on the planet")
		for i in _st.placements.size():
			var spot := _spot(i, 22.0 if _st.placements[i].part == &"wreck" else 16.0)
			if spot == Vector2.INF:
				continue
			if _st.placements[i].part == &"wreck" and _wreck < 0:
				_wreck = i
			elif _st.placements[i].part != &"wreck" and _pieces.size() < 2:
				_pieces.append(i)
		_check(_wreck >= 0 and _pieces.size() == 2, "a derelict and two ship pieces with room for the ship beside them (%d placements)" % _st.placements.size())
		if _wreck < 0 or _pieces.size() < 2:
			return _finish()
		_ship.call("put", _spot(_wreck, 22.0))
		_tier_was = int((_game.get("t") as Tunables).laser_tier)
		_phase = 2
		_since = 0
		return false
	if _phase == 2:                                  # the derelict: sealed to a grey laser, open to a blue one
		var p := _st.placements[_wreck]
		if _since == 20:
			_check(int(_scene.get("dock_near")) >= 0 and (_scene.get("_dock") as Button).visible, "beside a derelict DOCK is offered")
			_check(_sections().stage(p.id) == SectionState.BURIED and not bool(_game.call("hold_open", _wreck)), "its hold is shut")
			var edits: WorldEdits = _game.get("edits")
			var rock := 0
			for d in p.around:
				rock += 1 if bool(_game.call("is_solid", p.cell + d)) else 0
			_check(rock * 10 >= p.around.size() * 6 and edits.section_uncovered(_wreck) < 0.5, "it lies buried in its asteroid: rock most of the way round it (%d of %d cells)" % [rock, p.around.size()])
			(_game.get("t") as Tunables).laser_tier = 3      # a blue laser, as if worn: beside it buried, it does not open
			_scene.call("suit_out")
			_man = _scene.get("suit")
			(_scene.get("_suit_input") as Node).set("input", null)
			_man.position = (Vector2(p.cell) + Vector2(p.size.x * 0.5, -6.0)) * TILE if p.size.x > p.size.y else (Vector2(p.cell) + Vector2(-6.0, p.size.y * 0.5)) * TILE
			_lying = (_pickups.get("list") as Array).size()
			return false
		if _since == 44:
			_check(_sections().stage(p.id) == SectionState.BURIED and (_pickups.get("list") as Array).size() == _lying, "buried, even a blue laser beside it opens nothing: it has to be dug out")
			var given := 0
			var edits2: WorldEdits = _game.get("edits")
			for y in p.size.y:
				for x in p.size.x:
					var c := p.cell + Vector2i(x, y)
					if p.solid[y * p.size.x + x] != 0 and int(_game.call("sealed_tier", c)) != 0 and not edits2.wreck_shows(c):
						given += 1
			_check(given == 0, "buried, only the hull that shows is marked: the rest is not given away")
			(_game.get("t") as Tunables).laser_tier = _tier_was
			return false
		if _since == 50:
			_dig_round(_wreck)                           # dug out all round, as a player would leave it
			var open := p.cell + p.around[0]
			for d in p.around:                           # he floats in the trench, beside the hull
				if d.x == -1 and d.y == p.size.y / 2:
					open = p.cell + d
			_man.position = WorldCoords.cell_center_px(open)
			_man.velocity = Vector2.ZERO
			return false
		if _since == 80:
			_check(_sections().stage(p.id) == SectionState.BURIED and not bool(_game.call("hold_open", _wreck)), "dug out, beside it with a grey laser: still shut")
			var marked := 0
			var hull := 0
			for y in p.size.y:
				for x in p.size.x:
					if p.solid[y * p.size.x + x] != 0:
						hull += 1
						marked += 1 if int(_game.call("sealed_tier", p.cell + Vector2i(x, y))) == 3 else 0
			_check(marked == hull, "shut and dug out, all its hull is marked as wanting a blue laser (%d of %d tiles)" % [marked, hull])
			_check(_news().contains("SEALED"), "and he is told what opens it (\"%s\")" % _news())
			(_game.get("t") as Tunables).laser_tier = 3      # a blue laser, as if worn
			return false
		if _since < 140:
			return false
		var out: Array = _pickups.get("list")
		var modules := 0
		for pk: RefCounted in out:
			var item: Item = pk.get("item")
			if item != null and Item.SHIP_TYPES.has(item.type):
				modules += 1
		var carried := (_man.get("pack") as Pack).items.size()
		_check(_sections().stage(p.id) == SectionState.DUG_OUT and bool(_game.call("hold_open", _wreck)), "dug out and with a blue laser beside it the hold opens")
		_check(modules + carried == 6, "and throws out its six modules (%d lying, %d already his)" % [modules, carried])
		_check(int(_game.call("sealed_tier", p.cell + Vector2i(p.size.x / 2, p.size.y / 2))) == 0, "open, its hull is marked no more")
		(_game.get("t") as Tunables).laser_tier = _tier_was
		print("smoke_wrecks: a derelict (%s, %d by %d tiles) buried in its asteroid: nothing opens it until it is dug out; then shut to a grey laser (\"SEALED\" said), open to a blue one: %d modules lying, %d in his pack" % [p.id, p.size.x, p.size.y, modules, carried])
		_aboard()
		_phase = 3
		_since = 0
		return false
	if _phase == 3:                                  # a ship piece dug free with the ship too far off: it waits
		var p := _st.placements[_pieces[0]]
		if _since == 5:
			_ship.call("put", _spot(_pieces[0], 60.0) if _spot(_pieces[0], 60.0) != Vector2.INF else _spot(_pieces[0], 70.0))
			return false
		if _since == 30:
			_check(bool(_game.call("is_solid", p.cell + _first_solid(p))), "the piece lies in its rock")
			_dig_round(_pieces[0])
			return false
		if _since == 100:
			_check(_sections().stage(p.id) == SectionState.DUG_OUT and (_game.get("hold") as Array).is_empty(), "dug free with the ship %d tiles off: it stays where it is" % roundi(_ship.position.distance_to((Vector2(p.cell) + Vector2(p.size) * 0.5) * TILE) / TILE))
			_check(_news().contains("BRING THE SHIP") or String(_scene.get("_news")).contains("FREE"), "and he is told to bring the ship (\"%s\")" % _news())
			_ship.call("put", _spot(_pieces[0], 16.0))
			return false
		if _since < 260:
			return false
		_check(_sections().stage(p.id) == SectionState.IN_BEAM and (_game.get("hold") as Array) == [p.id], "the ship brought beside it: crated, and in her hold (%s)" % [_game.get("hold")])
		_check(not bool(_game.call("is_solid", p.cell + _first_solid(p))) and bool(_game.call("section_gone", _pieces[0])), "its tiles are gone from the rock")
		_check((_scene.get("_crates") as Array).is_empty(), "the crate has reached the hull")
		_check(String((_scene.get_node("Layer/Info") as Label).text).contains("HOLD: 1 PART"), "the HUD counts the hold")
		print("smoke_wrecks: a ship piece (%s) dug free with the ship out of reach: it waits, and he is told; the ship brought within reach: crated, in her hold" % p.id)
		_ship.call("put", _spot(_pieces[1], 16.0))
		_phase = 4
		_since = 0
		return false
	if _phase == 4:                                  # a second, with the ship beside it: crated at once
		var p := _st.placements[_pieces[1]]
		if _since == 20:
			_dig_round(_pieces[1])
			return false
		if _since < 200:
			return false
		_check((_game.get("hold") as Array) == [_st.placements[_pieces[0]].id, p.id], "a second, dug free beside the ship, is in the hold too (%s)" % [_game.get("hold")])
		print("smoke_wrecks: a second (%s) dug free beside the ship: crated at once; the hold: %s" % [p.id, _game.get("hold")])
		_scene.get_node("SceneSwitch").call("_on_pressed")
		_scene = null
		_phase = 5
		_since = 0
		return false
	if _phase == 5:                                  # home: the hold is in the fabricator
		if current_scene != null and current_scene.name != &"Space" and current_scene.get_node_or_null("Astronaut") != null and _scene == null:
			_scene = current_scene
			_since = 0
		if _scene == null:
			_check(_since < 600, "the digging scene opened again")
			return _since >= 600 and _finish()
		if _since < 60:
			return false
		var fab: FabricatorState = _game.get("fabricator")
		var a := _st.placements[_pieces[0]].id
		var b := _st.placements[_pieces[1]].id
		_check((_game.get("hold") as Array).is_empty(), "back on the ground the hold is empty")
		_check(fab.ids().has(a) and fab.ids().has(b), "and both parts are in the fabricator (%s)" % [fab.ids()])
		_check(_sections().stage(a) == SectionState.AT_BASE and ShipSpecs.library().has(a), "as parts it knows")
		# a hold with something in it is saved and comes back
		(_game.get("hold") as Array).append(&"hull3.99")
		_save.call("save_now")
		var meta: Dictionary = SaveIO.read_meta("%s/slot_0" % ROOT)
		_check(meta.get("hold") == ["hull3.99"], "the save has the hold (%s)" % [meta.get("hold")])
		root.remove_child(_scene)
		_scene.free()
		_save.call("leave_game")
		_check((_game.get("hold") as Array).is_empty(), "left: nothing of it is kept")
		_save.call("open_slot", 0)
		_check((_game.get("hold") as Array) == [&"hull3.99"], "opened again: the hold as it was (%s)" % [_game.get("hold")])
		var fab2: FabricatorState = _game.get("fabricator")
		_check(fab2.ids().has(a) and fab2.ids().has(b), "and the fabricator has the two parts still")
		print("smoke_wrecks: BACK TO DIGGING: the hold empty, %s and %s in the fabricator; a hold with a part in it saved, left and opened again as it was" % [a, b])
		return _finish()
	return false


## The first filled tile of a placement, from its top-left.
func _first_solid(p: Structures.Placement) -> Vector2i:
	for y in p.size.y:
		for x in p.size.x:
			if p.solid[y * p.size.x + x] != 0:
				return Vector2i(x, y)
	return Vector2i.ZERO


func _finish() -> bool:
	if _game != null and _game.get("t") != null:
		(_game.get("t") as Tunables).laser_tier = _tier_was
	_fails = _fails.filter(func(f: String) -> bool: return f != "")
	for f in _fails:
		printerr("smoke_wrecks: FAIL ", f)
	print("smoke_wrecks: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)
	return true
