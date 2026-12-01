extends SceneTree
## Debug: real pictures of what the rocks of space hold (tech spec M6 step 11). Needs a GL
## context; on the assistant's shell:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_rocks.gd
## Stills, all debug_out/rocks_*.png:
##   look_<id>   a rock of each look with the test ship beside it, the view at rest
##   giant_far   the biggest giant of HOME ORBIT from outside, FAR
##   giant_in    the astronaut in one of its caves: the husk behind the caves, glow
##               crystals, the scanner's glints
##   giant_core  at its hard core: the dots round ground his laser cannot cut
##   husk_half   a rock with half of it dug away: the husk where it was
##   husk_all    the same rock all dug away
##   husk_far    and from the ship, FAR
## A still shows layout and art, not motion or feel: those need a person.
const TILE := float(WorldCoords.TILE_PX)

var _game: Node
var _scene: Node2D
var _ship: Node2D
var _man: CharacterBody2D
var _tick := 0
var _field: SpaceField
var _jobs: Array = []             # [tick, Callable]
var _giant: SpaceField.Body
var _rock: SpaceField.Body


func _initialize() -> void:
	_game = root.get_node("Game")
	root.get_node("Save").call("use_world", &"space")
	_scene = (load("res://space/space.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_ship = _scene.get_node("Ship")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://debug_out/rocks_%s.png" % name)
	print("shot_rocks: wrote debug_out/rocks_%s.png" % name)


func _view(n: int) -> void:
	while int(_scene.get_script().get("_view")) != n:
		_scene.call("next_view")


func _clear(at: Vector2, r: int) -> bool:
	return not _field.any_in(Rect2i(Vector2i(at.floor()) - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)))


## A spot for the ship beside body `b`: the first of eight sides with nothing in it.
func _beside(b: SpaceField.Body, off: float) -> Vector2:
	for k in 8:
		var at := b.mid + Vector2.from_angle(PI + k * PI / 4.0) * (b.reach + off)
		if _clear(at, 9):
			return at * TILE
	return (b.mid + Vector2(-(b.reach + off), 0.0)) * TILE


func _out_at(px: Vector2) -> void:
	if _scene.get("suit") == null:
		_scene.call("suit_out")
	_man = _scene.get("suit")
	(_scene.get("_suit_input") as Node).set("input", null)
	_man.position = px
	_man.velocity = Vector2.ZERO


func _aboard() -> void:
	if _scene.get("suit") != null:
		_man.position = _man.get("hatch")
		_scene.call("suit_in")


## Digs away every tile of `b` west of column `upto` (all of it: a column past its east side).
func _dig(b: SpaceField.Body, upto: int) -> void:
	for y in range(b.cell.y, b.cell.y + b.size.y):
		for x in range(b.cell.x, mini(b.cell.x + b.size.x, upto)):
			if bool(_game.call("is_solid", Vector2i(x, y))):
				_game.call("set_tile", Vector2i(x, y), WorldGen.Tile.AIR, -1)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		(_scene.get("_input_source") as Node).set("enabled", false)
		_field = _scene.get("field")
		var things: LooseField = _scene.get_node("Loose").get("things")
		things.items.clear()                         # the rocks alone
		var t := 30
		# a rock of each look
		var seen := {}
		for b in _field.bodies:
			var id := _field.def.cells[b.zone].look.id
			if b.kind != SpaceField.Kind.ROCK or seen.has(id) or b.reach < 11.0:
				continue
			seen[id] = true
			var at := _beside(b, 16.0)
			_jobs.append([t, func() -> void:
				_view(0)
				_ship.call("put", at)])
			_jobs.append([t + 150, _shot.bind("look_%s" % id)])
			t += 160
		# the biggest giant of HOME ORBIT
		for b in _field.bodies:
			if b.kind == SpaceField.Kind.GIANT and _field.def.cells[b.zone].look.id == &"home_orbit" and (_giant == null or b.reach > _giant.reach):
				_giant = b
		var g := _giant
		var out := _beside(g, 30.0)
		_jobs.append([t, func() -> void:
			_view(1)
			_ship.call("put", out)])
		_jobs.append([t + 200, _shot.bind("giant_far")])
		# in a cave of it, well in from the skin
		var cave := Vector2.INF
		var core := Vector2.INF
		for r in range(4, int(g.reach)):
			for k in 48:
				var c := Vector2i((g.mid + Vector2.from_angle(k * TAU / 48.0) * r).floor())
				var depth := g.depth(c)
				var open := not bool(_game.call("is_solid", c)) and not bool(_game.call("is_solid", c + Vector2i.UP)) and not bool(_game.call("is_solid", c + Vector2i.DOWN))
				if cave == Vector2.INF and open and depth > 12.0 and depth < 22.0:
					cave = (Vector2(c) + Vector2(0.5, 0.5)) * TILE
				if core == Vector2.INF and open and depth > 28.0 and int(_game.call("tile", c + Vector2i(2, 0))) == WorldGen.Tile.HARD_ROCK:
					core = (Vector2(c) + Vector2(0.5, 0.5)) * TILE
		_jobs.append([t + 210, func() -> void:
			_view(0)
			_out_at(cave)])
		_jobs.append([t + 330, func() -> void: (_man.get("input") as PlayerInput).interact_pressed = true])      # SCAN
		_jobs.append([t + 480, _shot.bind("giant_in")])
		if core != Vector2.INF:
			_jobs.append([t + 490, _out_at.bind(core)])
			_jobs.append([t + 700, _shot.bind("giant_core")])
		t += 710
		# a rock dug half away, then all of it
		for b in _field.bodies:
			if b.kind == SpaceField.Kind.ROCK and _field.def.cells[b.zone].look.id == &"belt" and b.reach < 9.0 and _clear(b.mid + Vector2(-(b.reach + 16.0), 0.0), 9):
				_rock = b
				break
		var rock := _rock
		var by := (rock.mid + Vector2(-(rock.reach + 16.0), 0.0)) * TILE
		_jobs.append([t, func() -> void:
			_aboard()])
		_jobs.append([t + 10, func() -> void:
			_ship.call("put", by)
			_dig(rock, int(rock.mid.x))])
		_jobs.append([t + 20, func() -> void: _out_at((rock.mid + Vector2(-2.0, -1.5)) * TILE)])
		_jobs.append([t + 260, _shot.bind("husk_half")])
		_jobs.append([t + 270, func() -> void: _dig(rock, rock.cell.x + rock.size.x + 1)])
		_jobs.append([t + 420, _shot.bind("husk_all")])
		_jobs.append([t + 430, func() -> void:
			_aboard()
			_view(1)])
		_jobs.append([t + 680, func() -> void:
			_shot("husk_far")
			quit(0)])
		return false
	for job: Array in _jobs:
		if int(job[0]) == _tick:
			(job[1] as Callable).call()
	return false
