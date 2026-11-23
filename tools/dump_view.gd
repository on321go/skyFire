extends SceneTree
## Debug: a picture of what the chunks actually draw around a cell, without a window.
## Boots the surface scene, moves the astronaut there, optionally clears rectangles of
## tiles through Game.set_tile, then copies every drawn tile out of the TileSet.
##   godot --headless --path . -s res://tools/dump_view.gd -- --at=28,-17 [--size=48,30] [--dig=x,y,w,h ...] [--out=name] [--park=hauler,heavy]
## Writes debug_out/<name>.png (default view.png) at 3x. No background, sprites or effects.
## Scripts run with -s compile before autoloads exist: nodes are reached through Node and get().

const WAIT_MS := 20000

var _surf: Node2D
var _a: CharacterBody2D
var _mgr: Node
var _game: Node
var _at := Vector2i.ZERO
var _size := Vector2i(48, 30)
var _digs: Array[Rect2i] = []
var _out := "view"
var _park: Array[StringName] = []
var _tick := 0
var _dug_at := -1
var _t0 := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1).split(",")
		if arg.begins_with("--at="):
			_at = Vector2i(v[0].to_int(), v[1].to_int())
		elif arg.begins_with("--size="):
			_size = Vector2i(v[0].to_int(), v[1].to_int())
		elif arg.begins_with("--dig="):
			_digs.append(Rect2i(v[0].to_int(), v[1].to_int(), v[2].to_int(), v[3].to_int()))
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--park="):             # --park=hauler,heavy: those ships stand on home's berths (Drones.debug_park; a planet of grounds)
			for id in v:
				_park.append(StringName(id))
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)
	_a = _surf.get_node("Astronaut")
	_mgr = _surf.get_node("ChunkManager")
	_game = root.get_node("Game")
	_t0 = Time.get_ticks_msec()


func _physics_process(_delta: float) -> bool:
	_tick += 1
	(_surf.get("_input_source") as Node).set("input", null)
	_a.set_physics_process(false)                             # held in place, even inside solid ground
	_a.position = Vector2(_at * WorldCoords.TILE_PX)
	if Time.get_ticks_msec() - _t0 > WAIT_MS:
		printerr("dump_view: chunks did not load")
		quit(1)
		return true
	var cam := root.get_viewport().get_camera_2d()
	var settled := _tick > 10 and cam != null and absf(cam.position.x - _a.position.x) < 2.0 \
			and int(_mgr.get("pending_count")) == 0 and (_mgr.get("_ready_data") as Dictionary).is_empty()
	if not settled:
		return false
	if _dug_at < 0:
		for id in _park:
			if not bool(_surf.get_node("Drones").call("debug_park", id)):
				printerr("dump_view: %s could not be parked" % id)
		for r in _digs:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_game.call("set_tile", Vector2i(x, y), WorldGen.Tile.AIR, 0)
		_dug_at = _tick
		return false
	if _tick < _dug_at + 3:
		return false
	_save()
	quit()
	return true


func _save() -> void:
	var tile := WorldCoords.TILE_PX
	var t := load("res://data/tunables.tres") as Tunables
	var img := Image.create_empty(_size.x * tile, _size.y * tile, false, Image.FORMAT_RGBA8)
	img.fill(t.color_bg)
	var live: Dictionary = _mgr.get("_live")
	var ring: int = (_game.get("planet") as PlanetDef).ring_tiles()
	var sources: Dictionary[int, Image] = {}
	var missing := 0
	var top := _at - _size / 2
	for y in _size.y:
		for x in _size.x:
			var cell := WorldCoords.wrap_cell(top + Vector2i(x, y), ring)
			var coord := WorldCoords.cell_to_chunk(cell)
			if not live.has(coord):
				missing += 1
				continue
			var chunk: TileMapLayer = live[coord]
			var local := WorldCoords.cell_to_local(cell)
			var source := chunk.get_cell_source_id(local)
			if source < 0:
				continue
			if not sources.has(source):
				sources[source] = (chunk.tile_set.get_source(source) as TileSetAtlasSource).texture.get_image()
			var at := chunk.get_cell_atlas_coords(local)
			img.blend_rect(sources[source], Rect2i(at * tile, Vector2i(tile, tile)), Vector2i(x, y) * tile)
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	img.save_png("res://debug_out/%s.png" % _out)
	print("debug_out/%s.png  %s  (%d cells not loaded)" % [_out, img.get_size(), missing])
