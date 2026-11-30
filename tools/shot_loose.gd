extends SceneTree
## Debug: real pictures of the loose things of space (tech spec M6 step 7), as
## tools/shot_field.gd makes of the field. Needs a GL context; on the assistant's shell:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_loose.gd
## Stills, all debug_out/loose_*.png: drift (at rest where the seed has the most loose
## things together in SHIP GRAVEYARD, FAR); kinds (a rock, debris, a crate, a canister
## and the three bits set in a row by hand, close); break_1, break_2 and break_3 (a loose
## rock rammed flat out: 3 ticks after it breaks, 25 ticks, and 90); wide (the same, WIDE).
## A still shows layout and art, not motion or feel: those need a person.
var _scene: Node2D
var _ship: Node2D
var _inp: SpaceInput
var _tick := 0
var _field: SpaceField
var _things: LooseField
var _broke_tick := 0
var _at := Vector2.ZERO


func _initialize() -> void:
	root.get_node("Save").call("use_world", &"space")
	_scene = (load("res://space/space.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_ship = _scene.get_node("Ship")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://debug_out/loose_%s.png" % name)
	print("shot_loose: wrote debug_out/loose_%s.png   %s" % [name, (_scene.get_node("Layer/Info") as Label).text.replace("\n", " | ")])


func _view(n: int) -> void:
	while int(_scene.get_script().get("_view")) != n:
		_scene.call("next_view")


## True if nothing fixed is within `r` tiles of `at` (tiles).
func _clear(at: Vector2, r: int) -> bool:
	return not _field.any_in(Rect2i(Vector2i(at.floor()) - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)))


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var tile := float(WorldCoords.TILE_PX)
	if _tick == 1:
		(_scene.get("_input_source") as Node).set("enabled", false)
		_inp = _ship.get("input")
		_field = _scene.get("field")
		_things = _scene.get_node("Loose").get("things")
		# where the seed has the most loose things together, in SHIP GRAVEYARD, with room for the ship
		var best := 0
		for a in _field.loose:
			if _field.def.cells[a.zone].look.id != &"ship_graveyard" or not _clear(a.pos / tile + Vector2(0.0, 14.0), 9):
				continue
			var n := 0
			for b in _field.loose:
				if b.pos.distance_to(a.pos) < 700.0:
					n += 1
			if n > best:
				best = n
				_at = a.pos + Vector2(0.0, 14.0 * tile)
		_ship.call("put", _at)
		_view(1)
		print("shot_loose: %d loose things within 700 px, in SHIP GRAVEYARD at tile %s" % [best, (_at / tile).floor()])
		return false
	var s: SpaceState = _ship.get("state")
	_inp.has_face = false
	_inp.brake = true
	_inp.aim = Vector2.ZERO
	_inp.throttle = 0.0
	if _tick == 60:
		_shot("drift")
		# one of each, in a row over the ship
		_view(0)
		var x := -330.0
		for kind: int in [LooseField.Kind.ROCK, LooseField.Kind.ROCK, LooseField.Kind.DEBRIS, LooseField.Kind.DEBRIS, LooseField.Kind.CRATE, LooseField.Kind.CANISTER, LooseField.Kind.ORE, LooseField.Kind.ICE, LooseField.Kind.CRYSTAL]:
			var r := 38.0 if x < -300.0 else (22.0 if kind == LooseField.Kind.ROCK else (30.0 if x < -100.0 else (18.0 if kind == LooseField.Kind.DEBRIS else (LooseField.CRATE_PX if kind == LooseField.Kind.CRATE else (LooseField.CANISTER_PX if kind == LooseField.Kind.CANISTER else LooseField.BIT_PX)))))
			_things.add(kind, s.pos + Vector2(x, 250.0), r)
			x += 86.0
	if _tick == 150:
		_shot("kinds")
		# a loose rock to ram, east of the ship, with nothing of the seed's about
		_view(1)
		_things.items = _things.items.filter(func(it: LooseField.Thing) -> bool: return it.pos.distance_to(s.pos) > 1500.0)
		_things.add(LooseField.Kind.ROCK, s.pos + Vector2(620.0, 0.0), 44.0)
	if _tick > 150 and _broke_tick == 0:
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 1.0
		if int(_scene.get_node("Loose").get("broken")) > 0:
			_broke_tick = _tick
	if _broke_tick > 0:
		if _tick == _broke_tick + 3:
			_shot("break_1")
		if _tick == _broke_tick + 25:
			_shot("break_2")
		if _tick == _broke_tick + 90:
			_shot("break_3")
			_ship.call("put", _at)
			_view(2)
		if _tick == _broke_tick + 240:
			_shot("wide")
			quit(0)
			return true
	if _tick > 1500:
		printerr("shot_loose: nothing broke")
		quit(1)
		return true
	return false
