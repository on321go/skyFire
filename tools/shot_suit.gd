extends SceneTree
## Debug: real pictures of the suit where nothing falls (tech spec M6 step 9), as
## tools/shot_loose.gd makes of the loose things. Needs a GL context; on the assistant's shell:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_suit.gd
## The test ship set down beside a rock of THE BELT, and the astronaut out of it by the
## stand-in for EXIT. Stills, all debug_out/suit_*.png:
##   hatch    out of the ship, hanging at the hatch, the view closed in
##   fly_right, fly_down, fly_up_left   the stick held each way: the lean, the exhaust
##   rock     stopped at the rock's face
##   pickups  what was thrown out beside the rock, at rest where nothing falls
##   pull     flying past: they come to him
##   loose    a small loose rock shoved off, a bit, a big rock in his way
##   coming   out of energy behind the rock: the drones on their way
##   haul     carried back, through the rock
##   home     set down at the hatch
## A still shows layout and art, not motion or feel: those need a person.
const TILE := float(WorldCoords.TILE_PX)

var _game: Node
var _scene: Node2D
var _ship: Node2D
var _man: CharacterBody2D
var _inp: PlayerInput
var _tick := 0
var _field: SpaceField
var _things: LooseField
var _pickups: Node
var _rock: SpaceField.Body
var _face := Vector2.ZERO
var _far := Vector2.ZERO
var _haul_from := 0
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
	root.get_texture().get_image().save_png("res://debug_out/suit_%s.png" % name)
	print("shot_suit: wrote debug_out/suit_%s.png   %s" % [name, (_scene.get_node("Layer/Info") as Label).text.replace("\n", " | ")])


func _clear_way(a: Vector2, b: Vector2, r: int) -> bool:
	var steps := ceili(a.distance_to(b) / 2.0)
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		for dy in range(-r, r + 1, 2):
			for dx in range(-r, r + 1, 2):
				if _field.index_at(Vector2i((p + Vector2(dx, dy)).floor())) >= 0:
					return false
	return true


func _put(at: Vector2) -> void:
	_man.position = at
	_man.velocity = Vector2.ZERO


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		(_scene.get("_input_source") as Node).set("enabled", false)
		_field = _scene.get("field")
		_things = _scene.get_node("Loose").get("things")
		_pickups = _scene.get_node("Pickups")
		var belt := _field.def.zone_at(1, 0)
		for b in _field.bodies:
			if b.zone == belt and b.kind == SpaceField.Kind.ROCK and b.reach >= 8.0 and b.reach <= 16.0 \
					and _clear_way(b.mid + Vector2(-(b.reach + 40.0), 0.0), b.mid + Vector2(-(b.reach + 7.0), 0.0), 8):
				_rock = b
				break
		var x := floori(_rock.mid.x - _rock.reach - 6.0)
		var row := floori(_rock.mid.y)
		while not bool(_game.call("is_solid", Vector2i(x, row))) and x < _rock.mid.x:
			x += 1
		_face = Vector2(x * TILE, (row + 0.5) * TILE)
		var here := _rock.mid * TILE
		_things.items = _things.items.filter(func(it: LooseField.Thing) -> bool: return it.pos.distance_to(here) > 2400.0)
		_ship.call("put", _face + Vector2(-14.0 * TILE, 3.0 * TILE))
		return false
	if _tick == 20:
		_scene.call("suit_out")
		_man = _scene.get("suit")
		(_scene.get("_suit_input") as Node).set("input", null)
		_inp = _man.get("input")
		return false
	if _tick < 20:
		return false
	_inp.move = Vector2.ZERO
	_inp.aim = Vector2.ZERO
	# out, hanging at the hatch; then each way
	if _tick == 200:
		_shot("hatch")
	if _tick > 200 and _tick <= 240:
		_inp.move = Vector2.RIGHT
		if _tick == 240:
			_shot("fly_right")
	if _tick > 270 and _tick <= 310:
		_inp.move = Vector2.DOWN
		if _tick == 310:
			_shot("fly_down")
	if _tick > 340 and _tick <= 380:
		_inp.move = Vector2(-1.0, -1.0)
		if _tick == 380:
			_shot("fly_up_left")
	# at the rock's face, the stick still held at it
	if _tick == 400:
		_put(_face + Vector2(-2.0 * TILE, 0.0))
	if _tick > 430 and _tick <= 500:
		_inp.move = Vector2.RIGHT
		if _tick == 500:
			_shot("rock")
	# what is thrown out beside the rock, with him out of its reach
	if _tick == 510:
		_put(_face + Vector2(-6.0 * TILE, -3.0 * TILE))
		for i in 7:
			var kind: StringName = [&"ore", &"ice", &"crystal", &"ore", &"gel", &"ice", &"ore"][i]
			_pickups.call("drop_resource", kind, 1, _face + Vector2(-(1.6 + 0.35 * (i % 3)) * TILE, (i - 3) * 0.8 * TILE))
	if _tick == 640:
		_shot("pickups")
	if _tick > 640 and _tick <= 700:
		_inp.move = (_face + Vector2(-1.5 * TILE, 1.0 * TILE) - _man.position).normalized()
		if _tick == 672:
			_shot("pull")
	# loose things: a small rock on his line, a bit, a big rock
	if _tick == 720:
		_put(_face + Vector2(-4.0 * TILE, -8.0 * TILE))
		_things.add(LooseField.Kind.ROCK, _man.position + Vector2(-34.0, -6.0), 7.0)
		_things.add(LooseField.Kind.ORE, _man.position + Vector2(-70.0, 18.0), LooseField.BIT_PX)
		_things.add(LooseField.Kind.ICE, _man.position + Vector2(-86.0, -22.0), LooseField.BIT_PX)
		_things.add(LooseField.Kind.DEBRIS, _man.position + Vector2(-20.0, 46.0), 14.0)
		_things.add(LooseField.Kind.ROCK, _man.position + Vector2(-150.0, 0.0), 30.0)
	if _tick > 760 and _tick <= 800:
		_inp.move = Vector2.LEFT
		if _tick == 785:
			_shot("loose")
	# behind the rock, the suit dry
	if _tick == 820:
		var x := ceili(_rock.mid.x + _rock.reach) + 3
		var row := floori(_rock.mid.y)
		while _field.index_at(Vector2i(x, row)) >= 0 or _field.index_at(Vector2i(x + 1, row)) >= 0 or _field.index_at(Vector2i(x - 1, row)) >= 0:
			x += 2
		_far = Vector2((x + 0.5) * TILE, (row + 3.5) * TILE)
		_put(_far)
	if _tick == 880:
		_inp.move = Vector2.RIGHT
		_man.call("set_energy", 0.2)
	if _tick > 880:
		var haul: Weightless.Haul = _man.get("haul")
		if haul.state == Weightless.Haul.COMING and haul.drones.distance_to(_man.position) < 150.0:
			_shot("coming")
		if haul.state == Weightless.Haul.CARRYING:
			if _haul_from == 0:
				_haul_from = _tick
			if bool(_game.call("is_solid", WorldCoords.px_to_cell(_man.position))) and _man.position.x < _rock.mid.x * TILE:
				_shot("haul")
		if _haul_from > 0 and not haul.active():
			if not _shots.has("home_at"):
				_shots["home_at"] = _tick
			if _tick >= int(_shots["home_at"]) + 30:
				_shot("home")
				quit(0)
				return true
	if _tick > 3000:
		printerr("shot_suit: the haul never ended")
		quit(1)
		return true
	return false
