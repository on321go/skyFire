extends SceneTree
## Debug: real pictures of the looks of space (tech spec M6 step 5). Needs a GL context:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_looks.gd
## The ship is put in a zone of each look, a little after entering it so its name is
## crossing the screen: debug_out/look_<id>.png. Then on the border between THE BELT and
## SPIRAL GALAXY (look_border.png) and 32 tiles into the belt from it (look_border_in.png),
## and the small map (look_map.png).
## A still shows layout and art, not motion: the name's crossing and the fade need a person.
var _scene: Node2D
var _ship: Node2D
var _tick := 0
var _field: SpaceField
var _stops: Array = []            # [name, place in tiles]
var _at := 0


func _initialize() -> void:
	root.get_node("Save").call("use_world", &"space")
	_scene = (load("res://space/space.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_ship = _scene.get_node("Ship")


## A place near `want` (tiles) with nothing fixed within 12 tiles of it.
func _free(want: Vector2) -> Vector2:
	for ring in 30:
		for k in 8:
			var at := want + Vector2.from_angle(TAU * k / 8.0) * ring * 14.0
			if not _field.any_in(Rect2i(Vector2i(at) - Vector2i(12, 12), Vector2i(24, 24))) and _field.disc_at(at) < 0:
				return at
	return want


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		(_scene.get("_input_source") as Node).set("enabled", false)
		_field = _scene.get("field")
		var def := _field.def
		var seen := {}
		for z in def.cells.size():
			var id := String(def.cells[z].look.id)
			if not seen.has(id):
				seen[id] = true
				_stops.append([id, _free(SpaceZones.middle(def, z) + Vector2(-230.0, 150.0))])
		var y := SpaceZones.middle(def, def.zone_at(0, 0)).y
		_stops.append(["border", _free(Vector2(def.zone_tiles(), y)) * Vector2(0.0, 1.0) + Vector2(def.zone_tiles(), 0.0)])
		_stops.append(["border_in", Vector2(def.zone_tiles() + 32.0, (_stops[-1][1] as Vector2).y)])
		_stops.append(["map", SpaceZones.middle(def, def.zone_at(1, 0)) + Vector2(-230.0, 150.0)])
		return false
	var step := (_tick - 2) % 70
	if step == 0 and _at < _stops.size():
		_ship.call("put", (_stops[_at][1] as Vector2) * WorldCoords.TILE_PX)
		if String(_stops[_at][0]) == "map":
			_scene.call("toggle_map")
	if step == 62 and _at < _stops.size():
		root.get_texture().get_image().save_png("res://debug_out/look_%s.png" % _stops[_at][0])
		print("shot_looks: wrote debug_out/look_%s.png" % _stops[_at][0])
		_at += 1
		if _at >= _stops.size():
			quit(0)
			return true
	return false
