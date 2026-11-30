extends SceneTree
## Debug: real pictures of the space scene (tech spec M6 step 4), as tools/shot_space.gd
## makes of the toy. Needs a GL context; on the assistant's Linux shell a virtual display:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_field.gd
## The world is made space by hand (Save.use_world) and the scene opened. Stills, all
## debug_out/field_*.png: start (beside home, at rest); belt_far, belt_wide and belt_rest
## (in THE BELT's band, flying at FAR, at WIDE, and at rest beside a rock); giant (beside
## the first giant, at rest); crash and crash_tumble (flat out into a rock: 4 ticks after it strikes, and half a second on); barrier (at the field's west edge);
## home_west_wide (west of home at WIDE).
## --view-h=241 with --resolution 2620x1205 is a phone's view.
## A still shows layout and art, not motion or feel: those need a person.
var _scene: Node2D
var _ship: Node2D
var _inp: SpaceInput
var _tick := 0
var _field: SpaceField
var _rock: SpaceField.Body
var _giant: SpaceField.Body
var _crashed := false
var _crash_tick := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view-h="):
			(root.get_node("Game").get("t") as Tunables).desktop_view_height = a.get_slice("=", 1).to_int()
			root.get_node("Game").call("apply_scale")
	root.get_node("Save").call("use_world", &"space")
	_scene = (load("res://space/space.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	current_scene = _scene
	_ship = _scene.get_node("Ship")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://debug_out/field_%s.png" % name)
	print("shot_field: wrote debug_out/field_%s.png   %s" % [name, (_scene.get_node("Layer/Info") as Label).text.replace("\n", " | ")])


func _view(n: int) -> void:
	while int(_scene.get_script().get("_view")) != n:
		_scene.call("next_view")


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		(_scene.get("_input_source") as Node).set("enabled", false)
		_inp = _ship.get("input")
		_field = _scene.get("field")
		var belt := _field.def.zone_at(1, 0)
		for b in _field.bodies:
			if b.zone == belt and b.kind == SpaceField.Kind.ROCK and _rock == null and absf(b.mid.x - SpaceZones.middle(_field.def, belt).x) < 150.0:
				_rock = b
			if b.kind == SpaceField.Kind.GIANT and b.zone == belt and _giant == null:
				_giant = b
		return false
	var s: SpaceState = _ship.get("state")
	_inp.has_face = false
	_inp.brake = true
	_inp.aim = Vector2.ZERO
	_inp.throttle = 0.0
	var tile := float(WorldCoords.TILE_PX)
	if _tick == 90:
		_shot("start")
		_ship.call("put", (_rock.mid + Vector2(-260.0, _rock.reach + 14.0)) * tile)
		_view(1)
	if _tick > 90 and _tick < 330:
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 1.0
	if _tick == 300:
		_shot("belt_far")
		_view(2)
	if _tick == 520:
		_shot("belt_wide")
		_view(0)
		_ship.call("put", (_rock.mid + Vector2(-(_rock.reach + 9.0), 0.0)) * tile)
	if _tick == 700:
		_shot("belt_rest")
	if _tick > 700 and _tick < 760:                  # into the rock, and held there
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 1.0
	if _tick > 700 and _tick < 790 and not _crashed and (_ship.get("state") as SpaceState).tumble > 0.0:
		_crashed = true
		_crash_tick = _tick
	if _crashed and _tick == _crash_tick + 4:
		_shot("crash")
	if _crashed and _tick == _crash_tick + 30:
		_shot("crash_tumble")
	if _tick == 800:
		_ship.call("put", (_giant.mid + Vector2(-(_giant.reach + 12.0), 0.0)) * tile)
	if _tick == 940:
		_shot("giant")
		_ship.call("put", Vector2(300.0, SpaceZones.middle(_field.def, _field.def.zone_at(0, 1)).y * tile))
	if _tick > 940 and _tick < 1060:
		_inp.aim = Vector2.LEFT
		_inp.throttle = 1.0
	if _tick == 1150:
		_shot("barrier")
		var home := SpaceZones.middle(_field.def, _field.def.zone_at(1, 1))
		_ship.call("put", (home + Vector2(-380.0, 0.0)) * tile)      # west of home, where he flew 14 s at WIDE and saw no rock (2026-11-29)
		_view(2)
	if _tick == 1400:
		_shot("home_west_wide")
		quit(0)
		return true
	return false
