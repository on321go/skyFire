extends SceneTree
## Debug: real pictures of DOCK, EXIT and BOARD (tech spec M6 step 10). Needs a GL
## context; on the assistant's shell:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_dock.gd
## The test ship beside a small rock of ice. Stills, all debug_out/dock_*.png:
##   offer    at rest beside the rock: DOCK and EXIT
##   cord     the assist has brought it to rest: the cord going out
##   docked   docked, the view closed in at rest
##   out      EXIT: he floats on the cord's side, the hatch's ring, his HUD, BOARD
##   mine     at the rock, the beam on it, the cord and the ship behind him
##   away     far from the hull: no BOARD
##   far      the docked ship and the rock at FAR, him a dot beside them
## A still shows layout and art, not motion or feel: those need a person.
const TILE := float(WorldCoords.TILE_PX)
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"aim_left", &"aim_right", &"aim_up", &"aim_down"]

var _game: Node
var _scene: Node2D
var _ship: Node2D
var _man: CharacterBody2D
var _tick := 0
var _field: SpaceField
var _mid := Vector2.ZERO
var _docked := 0
var _out := 0
var _mined := 0
var _aimed := 0
var _shots := {}


func _initialize() -> void:
	_game = root.get_node("Game")
	root.get_node("Save").call("use_world", &"space")
	_scene = (load("res://space/space.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_ship = _scene.get_node("Ship")


func _shot(name: String) -> void:
	if _shots.has(name):
		return
	_shots[name] = true
	root.get_texture().get_image().save_png("res://debug_out/dock_%s.png" % name)
	print("shot_dock: wrote debug_out/dock_%s.png   %s" % [name, (_scene.get_node("Layer/Info") as Label).text.replace("\n", " | ")])


func _hold(held: Array) -> void:
	for a in ACTIONS:
		if held.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


func _clear(at: Vector2, r: int) -> bool:
	for dy in range(-r, r + 1, 2):
		for dx in range(-r, r + 1, 2):
			if _field.index_at(Vector2i((at + Vector2(dx, dy)).floor())) >= 0:
				return false
	return true


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		_field = _scene.get("field")
		var things: LooseField = _scene.get_node("Loose").get("things")
		for i in _field.bodies.size():
			var b := _field.bodies[i]
			if b.kind != SpaceField.Kind.SMALL or b.reach < 2.5 or int(_game.call("tile", Vector2i(b.mid.floor()))) != WorldGen.Tile.ICE:
				continue
			var from := b.mid + Vector2(-(b.reach + 26.0), 0.0)
			if not _clear(from, 12) or not _clear(b.mid + Vector2(-(b.reach + 12.0), 0.0), 10):
				continue
			_ship.call("put", from * TILE)
			if int(_scene.call("dock_body")) == i:
				_mid = b.mid * TILE
				break
		var here := _mid
		things.items = things.items.filter(func(it: LooseField.Thing) -> bool: return it.pos.distance_to(here) > 1200.0)
		return false
	if _tick == 240:
		_shot("offer")
		_scene.call("toggle_dock")
	if _tick > 240 and _docked == 0:
		if float(_scene.get("cord")) > 0.45:
			_shot("cord")
		if bool((_ship.get("state") as SpaceState).docked):
			_docked = _tick
	if _docked > 0 and _tick == _docked + 240:
		_shot("docked")
		_scene.call("door")
		_man = _scene.get("suit")
		_out = _tick
	if _out > 0 and _mined == 0:
		if _tick == _out + 200:
			_shot("out")
		if _tick > _out + 200:
			var to := _mid - _man.position
			if bool(_game.call("is_solid", WorldCoords.px_to_cell(_man.position + to.normalized() * 14.0))):
				_hold([&"aim_right"])
				_aimed += 1
				if _aimed == 14:
					_shot("mine")
					_mined = _tick
			else:
				_hold([&"move_right"] + ([&"move_down"] if to.y > 6.0 else ([&"move_up"] if to.y < -6.0 else [])))
	if _mined > 0:
		_hold([&"move_up"] if _tick < _mined + 200 else [])
		if _tick == _mined + 260:
			_shot("away")
			_scene.call("next_view")                 # FAR does not hold while he is out: the view is his. So he goes aboard for it
		if _tick == _mined + 262:
			_man.position = _man.get("hatch")
		if _tick == _mined + 270:
			_scene.call("door")
		if _tick == _mined + 500:
			_shot("far")
			quit(0)
			return true
	if _tick > 4000:
		printerr("shot_dock: did not finish (docked %d, out %d, mined %d)" % [_docked, _out, _mined])
		quit(1)
		return true
	return false
