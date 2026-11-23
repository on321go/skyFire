extends SceneTree
## Debug: pictures of the join (docs/tech-spec-m5.md step 18), as tools/shot_surface.gd
## makes them (a GL context: xvfb-run ... --rendering-driver opengl3 --resolution 1920x1080):
##   ... --fixed-fps 60 -s res://tools/shot_join.gd -- --planet=home5
## The Hauler is built at home and launched; join_2_flight.png in the flight scene on home's ground; the flight is ended in zone 1
## (not flown: a hop takes minutes to draw here); join_3_arrived.png the moment the digging world is up (the ship simply stands),
## join_4_base.png as the base arrives, join_5_there.png when all is still.

var _game: Node
var _tick := 0
var _step := 0
var _since := 0


func _initialize() -> void:
	_game = root.get_node("Game")
	change_scene_to_file("res://surface/surface.tscn")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("res://debug_out/join_%s.png" % name)
	print("shot_join: ", name)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick < 90:
		return false
	_since += 1
	var dig := current_scene if current_scene != null and current_scene.has_node("Drones") else null
	var toy := current_scene if current_scene != null and current_scene.get("joined") != null else null
	match _step:
		0:
			var drones := dig.get_node("Drones")
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				(_game.get("sections") as SectionState).advance(id, SectionState.DUG_OUT)
			drones.call("_wake", false)
			drones.call("debug_give_parts")
			dig.get_node("Fabricator").call("set_free", true)
			dig.get_node("Fabricator").call("lay_out", &"hauler")
			dig.get_node("Fabricator").call("build")
			_step = 1
		1:
			var drones := dig.get_node("Drones")
			if not bool(_game.call("ship_assembled")):
				for cell: Vector2i in drones.call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				return false
			if _since < 400:                         # the camera settles on the built ship
				return false
			_game.set("hand", null)
			drones.call("lift_off")
			_step = 2
			_since = 0
		2:
			if toy != null:
				_step = 3
				_since = 0
		3:
			if _since == 40:
				_shot("2_flight")
				toy.set("_lifted", true)
				for arg in OS.get_cmdline_user_args():       # --open=N: it comes down N tiles east of zone 1's ground, in the open (step 22b)
					if arg.begins_with("--open="):
						var def: FlightDef = toy.get("def")
						toy.get_node("Ship").call("to_ground", Zones.middle(def.ring_px, float(toy.get("zone_first")), 1) + arg.get_slice("=", 1).to_float() * 16.0)
						toy.call("end_flight", int(toy.call("zone_now")), false)
						_step = 10
						_since = 0
						return false
				toy.call("end_flight", 1, false)
				_step = 4
				_since = 0
		10:
			if dig == null or not (_game.get("flight") as Dictionary).is_empty():
				_since = 0
				return false
			if _since == 60:
				_shot("open_1_landed")
				dig.get_node("DigMap").call("toggle")
			if _since == 80:
				_shot("open_2_map")
				dig.get_node("DigMap").call("toggle")
				var man := dig.get_node("Astronaut")
				dig.get_node("Drones").call("teleport", man, 0)
				dig.get_node("Fabricator").call("toggle")
			if _since == 140:
				_shot("open_3_recall_button")
				dig.get_node("Fabricator").call("recall")
				var s: StandingShip = (_game.get("parked") as Array)[0]
				(dig.get_node("Astronaut") as Node2D).position = Vector2((s.cell.x + s.footprint()["size"].x + 6) * 16.0 + 8.0, (dig.get_node("Astronaut") as Node2D).position.y)      # beside the berth it is coming to
				print("shot_join: window ", root.size, " ", root.content_scale_size, " ", root.content_scale_mode)
			if _since == 230:
				print("shot_join: window ", root.size, " ", root.content_scale_size, " ", root.content_scale_mode)
				_shot("open_4_recalling")
			if _since == 520:
				_shot("open_5_recalled")
				quit()
				return true
		4:
			if dig == null:
				return false
			if (_game.get("flight") as Dictionary).is_empty() and _since > 30:      # it simply stands there: nothing is shown of a landing here
				_shot("3_arrived")
				_step = 5
				_since = 0
		5:
			var drones := dig.get_node("Drones")
			if not bool(drones.call("moving")) and float(drones.get("_unfold_s")) > -0.6 and float(drones.get("_unfold_s")) < 0.9 and (_game.get("fabricator") as FabricatorState).zone == 1:
				_shot("4_base")
				_step = 6
				_since = 0
			elif _since > 900:
				printerr("shot_join: the base did not come")
				quit(1)
				return true
		6:
			if _since == 240:
				_shot("5_there")
				quit()
				return true
	return false
