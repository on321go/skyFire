extends SceneTree
## Debug stills of the two helps of 2026-11-26: the beam from a glow crystal and the
## scanner's glow over a buried section. Needs a display, as tools/shot_surface.gd:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_help.gd -- --save
## Writes debug_out/help_tether.png (beside a crystal put three tiles off, over the wreck's
## nose), help_scan.png (the scanner on, there) and help_scan_far.png (40 tiles west of
## it: the arrow at the screen's edge). Saves in a folder of its own.

var _game: Node
var _save: Node
var _surf: Node2D
var _man: Node2D
var _tick := 0
var _t0 := -1


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", "user://shot_help")


func _shot(name: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug_out"))
	root.get_texture().get_image().save_png("res://debug_out/%s.png" % name)
	print("shot_help: wrote debug_out/%s.png" % name)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_surf)
		current_scene = _surf
	if _tick < 60:
		return false
	_man = (_game.get("players") as Array)[0]
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var nose := st.placements[1]
	var col := nose.cell.x + nose.size.x / 2 - (40 if _t0 >= 0 and _tick > _t0 + 200 else 0)
	var over := Vector2i(col, int(_game.call("surface_y", col)) - 1)
	_man.position = (Vector2(over) + Vector2(0.5, 0.0)) * 16.0
	_man.set("velocity", Vector2.ZERO)
	if _t0 < 0 and _tick > 70 and not bool(_man.get("frozen")):
		_t0 = _tick
		_game.call("set_tile", over + Vector2i(3, -2), WorldGen.Tile.GLOW, -1)
		_man.call("set_energy", 5.0)
	if _t0 < 0:
		return false
	if _tick == _t0 + 40:
		_shot("help_tether")
		_man.call("set_energy", 400.0)
		_man.set("scan_left", 20.0)
	if _tick == _t0 + 130:
		_shot("help_scan")
	if _tick == _t0 + 420:
		_man.set("scan_left", 20.0)
	if _tick == _t0 + 520:
		_shot("help_scan_far")
		quit(0)
	return false
