extends SceneTree
## Debug: real pictures of the space-flight toy, as tools/shot_toy.gd makes of the launch toy.
## Needs a GL context; on the assistant's Linux shell that is a virtual display:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_space.gd
## The ship is put beside the biggest rock of the belt half, flown along it flat out (a
## still: space_fly.png), let go (space_stop.png, the boosters braking), flown into a
## loose rock (space_knock.png), and docked by the assist (space_docking.png, space_docked.png).
## --view-h=241 with --resolution 2620x1205 is a phone's view.
## A still shows layout and art, not motion or feel: those need a person.
var _toy: Node2D
var _ship: Node2D
var _rocks: Node2D
var _inp: SpaceInput
var _src: Node
var _tick := 0
var _rock: RefCounted


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view-h="):
			(root.get_node("Game").get("t") as Tunables).desktop_view_height = a.get_slice("=", 1).to_int()
			root.get_node("Game").call("apply_scale")
	_toy = (load("res://space/space_toy.tscn") as PackedScene).instantiate()
	root.add_child(_toy)
	_ship = _toy.get_node("Ship")
	_rocks = _toy.get_node("Rocks")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://debug_out/%s.png" % name)
	print("shot_space: wrote debug_out/%s.png" % name)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		_src = _toy.get("_input_source")
		_src.set("enabled", false)
		_inp = _ship.get("input")
		for rock: RefCounted in _rocks.get("rocks"):     # a rock of middling size in the belt half
			if float(rock.get("radius")) > 150.0 and float(rock.get("radius")) < 300.0 and (rock.get("pos") as Vector2).x < 6000.0:
				_rock = rock
				break
		_ship.call("put", (_rock.get("pos") as Vector2) + Vector2(-1500.0, float(_rock.get("radius")) + 330.0))
		return false
	var s: SpaceState = _ship.get("state")
	_inp.has_face = false
	_inp.brake = true
	_inp.aim = Vector2.ZERO
	_inp.throttle = 0.0
	if _tick < 150:
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 1.0
	if _tick == 80:
		_rocks.call("add_loose", s.pos + Vector2(620.0, 10.0), 34.0)
	if _tick == 120:
		_shot("space_fly")
	if _tick == 131:
		_shot("space_knock")
	if _tick == 165:
		_shot("space_stop")
	if _tick == 230:
		_src.set("enabled", true)
		_toy.call("toggle_dock")
	if _tick == 270:
		_shot("space_docking")
	if _tick == 700:
		_shot("space_docked")
		_toy.call("next_view")
		_toy.call("next_view")                       # WIDE
		for i in (_rocks.get("rocks") as Array).size():      # and the cord on a small rock
			var small: RefCounted = (_rocks.get("rocks") as Array)[i]
			if float(small.get("radius")) < 60.0 and float(small.get("radius")) > 30.0 and (_rocks.call("push_out", (small.get("pos") as Vector2) + Vector2(260.0, 0.0), 120.0) as Vector2) == Vector2.ZERO:
				_ship.call("put", (small.get("pos") as Vector2) + Vector2(260.0, 0.0))
				s.docked = false
				break
	if _tick == 760:
		_shot("space_wide")
		_toy.call("next_view")                       # AUTO again
		_toy.call("toggle_dock")
	if _tick == 1000:
		_shot("space_cord_small")
		quit(0)
		return true
	return false
