extends SceneTree
## Debug: real pictures of derelicts and ship pieces in space (tech spec M6 step 12).
## Needs a GL context; on the assistant's shell:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_wrecks.gd
## Stills, all debug_out/wrecks_*.png:
##   derelict       a derelict's asteroid from the test ship beside it, the view at rest:
##                  what shows of the hull through the rock
##   derelict_shut  the astronaut beside it, the scanner on: the hull's glow in the rock
##   derelict_sealed  dug out all round with a grey laser: the hull dotted round in blue, the laser its hold wants
##   derelict_open  dug out all round, a blue laser worn: the hold open, its modules lying about
##   piece_buried   a ship piece in its lump of rock, as found (the scanner on)
##   piece_free     dug free all round
##   piece_crate    the crate on its way to the ship
##   piece_gone     the lump after: the part's husk
## A still shows layout and art, not motion or feel: those need a person.
const TILE := float(WorldCoords.TILE_PX)

var _game: Node
var _scene: Node2D
var _ship: Node2D
var _man: CharacterBody2D
var _tick := 0
var _field: SpaceField
var _st: Structures
var _jobs: Array = []


func _initialize() -> void:
	_game = root.get_node("Game")
	root.get_node("Save").call("use_world", &"space")
	_scene = (load("res://space/space.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_ship = _scene.get_node("Ship")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://debug_out/wrecks_%s.png" % name)
	print("shot_wrecks: wrote debug_out/wrecks_%s.png" % name)


func _clear(at: Vector2, r: int) -> bool:
	return not _field.any_in(Rect2i(Vector2i(at.floor()) - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1)))


func _spot(i: int, off: float) -> Vector2:
	var p := _st.placements[i]
	var mid := Vector2(p.cell) + Vector2(p.size) * 0.5
	for k in 16:
		var at := mid + Vector2.from_angle(PI + k * PI / 8.0) * off
		if _clear(at, 9) and _st.distance_to(i, Vector2i(at.floor())) > 8:
			return at * TILE
	return Vector2.INF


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


func _scan() -> void:
	(_man.get("input") as PlayerInput).interact_pressed = true


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		(_scene.get("_input_source") as Node).set("enabled", false)
		_field = _scene.get("field")
		_st = (_game.get("edits") as WorldEdits).sampler.structures
		(_scene.get_node("Loose").get("things") as LooseField).items.clear()
		var wreck := -1
		var piece := -1
		for i in _st.placements.size():
			var is_wreck := _st.placements[i].part == &"wreck"
			if _spot(i, 22.0 if is_wreck else 15.0) == Vector2.INF:
				continue
			if is_wreck and wreck < 0:
				wreck = i
			elif not is_wreck and piece < 0:
				piece = i
		var w := _st.placements[wreck]
		var p := _st.placements[piece]
		var tier := int((_game.get("t") as Tunables).laser_tier)
		_jobs = [
			[5, func() -> void: _ship.call("put", (Vector2(w.cell) + Vector2(w.size) * 0.5 + (Vector2(0.0, -13.0) if w.size.x > w.size.y else Vector2(-16.0, 0.0))) * TILE)],
			[200, _shot.bind("derelict")],
			[210, func() -> void: _out_at(((Vector2(w.cell) + Vector2(w.size.x * 0.5, -5.0)) if w.size.x > w.size.y else (Vector2(w.cell) + Vector2(-5.0, w.size.y * 0.5))) * TILE)],
			[300, _scan],
			[440, _shot.bind("derelict_shut")],
			[445, func() -> void:
				for d in w.around:
					_game.call("set_tile", w.cell + d, WorldGen.Tile.AIR, -1)
				for d in w.around:
					if (d.y == -1 and d.x == w.size.x / 2) or (d.x == -1 and d.y == w.size.y / 2):
						_man.position = WorldCoords.cell_center_px(w.cell + d)],
			[530, _shot.bind("derelict_sealed")],
			[535, func() -> void: (_game.get("t") as Tunables).laser_tier = 3],
			[620, _shot.bind("derelict_open")],
			[625, func() -> void:
				(_game.get("t") as Tunables).laser_tier = tier
				_aboard()],
			[635, func() -> void: _ship.call("put", _spot(piece, 15.0))],
			[650, func() -> void: _out_at(Vector2(p.cell.x - 3.0, p.cell.y + p.size.y * 0.5 - 4.0) * TILE)],
			[740, _scan],
			[900, _shot.bind("piece_buried")],
			[905, func() -> void:
				(_ship.get("state") as SpaceState).vel = Vector2(2.0, 0.0)      # (not at rest for a moment: the still of it free, before her drones take it)
				for d in p.around:
					_game.call("set_tile", p.cell + d, WorldGen.Tile.AIR, -1)
				for y in range(-2, p.size.y + 2):
					for x in range(-3, 0):
						_game.call("set_tile", p.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)],
			[918, _shot.bind("piece_free")],
			[980, _shot.bind("piece_crate")],
			[1200, func() -> void:
				_shot("piece_gone")
				quit(0)],
		]
		return false
	if _tick > 905 and _tick < 912:
		(_ship.get("state") as SpaceState).vel = Vector2(2.0, 0.0)
	for job: Array in _jobs:
		if int(job[0]) == _tick:
			(job[1] as Callable).call()
	return false
