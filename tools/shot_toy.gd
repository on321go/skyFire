extends SceneTree
## Debug: real pictures of the launch toy. Unlike --headless, this needs a GL context; on the
## assistant's Linux shell that is a virtual display with software rendering:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 \
##       --resolution 1920x1080 --fixed-fps 60 -s res://tools/shot_toy.gd -- --at=10,60,88,200,400
## Flies full throttle from tick 30, pushes the stick right for ticks 420 to 439, and writes
## debug_out/toy_<tick>.png for each tick listed in --at. With --start=H the ship begins
## H px above the pad, already climbing, to look at the sky at a height without flying there;
## add --fall to start it coming down with the engines off instead (re-entry), or
## --vel=x,y to start it coasting at that velocity (px/s, y negative is up). --map switches
## the planet view on.
## A still frame shows layout and art, not motion, shake or timing: those need a person.
var _toy: Node2D
var _tick := 0
var _shots := {}
var _want := -1
var _start := 0.0
var _fall := false
var _vel := Vector2(60.0, -90.0)
var _coast := false
var _map := false
var _dest := -1
var _auto := false                 # --auto (with --dest=N): AUTOPILOT pressed at tick 4, and nothing else touches the ship
var _cloud := -1                   # --cloud=N: the ship begins 360 px left of fuel cloud N and a little under it, with half a tank, coasting toward it at 80 px/s (it is scooped at about tick 100)
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vel="):
			_vel = Vector2(a.get_slice("=", 1).get_slice(",", 0).to_float(), a.get_slice("=", 1).get_slice(",", 1).to_float())
			_coast = true
		if a.begins_with("--cloud="):
			_cloud = a.get_slice("=", 1).to_int()
			_coast = true
		if a.begins_with("--dest="):                 # --dest=N: zone N chosen as the destination at tick 3
			_dest = a.get_slice("=", 1).to_int()
		if a == "--auto":
			_auto = true
		if a == "--map":
			_map = true
		if a == "--fall":
			_fall = true
		if a.begins_with("--start="):
			_start = a.get_slice("=", 1).to_float()
		if a.begins_with("--at="):
			for v in a.get_slice("=", 1).split(","):
				_shots[v.to_int()] = true
	if "--pod" in OS.get_cmdline_user_args() or "--pod-booster" in OS.get_cmdline_user_args():    # the pod as built (M4D step 15), alone or with a booster beside it
		var game := root.get_node("Game")
		var plan := ShipPlan.new()
		plan.add(ShipSpecs.library()[&"pod.6"], Vector2i(6, 8))
		if "--pod-booster" in OS.get_cmdline_user_args():
			plan.add(ShipSpecs.library()[&"booster.2"], Vector2i(5, 9))
		game.set("plan", plan)
		game.call("refresh_ship_hull")
		game.set("fly_built", true)
	for a in OS.get_cmdline_user_args():             # --ship=ID: one of Joey's whole ships alone, as built
		if a.begins_with("--ship="):
			var game := root.get_node("Game")
			var plan := ShipPlan.new()
			plan.add(ShipSpecs.library()[StringName(a.get_slice("=", 1))], Vector2i(4, 2))
			game.set("plan", plan)
			game.call("refresh_ship_hull")
			game.set("fly_built", true)
	_toy = (load("res://space/launch_toy.tscn") as PackedScene).instantiate()
	root.add_child(_toy)
	RenderingServer.frame_post_draw.connect(_snap)
func _physics_process(_d: float) -> bool:
	_tick += 1
	if _auto:                                        # the autopilot flies, through the input source as in play
		if _dest >= 0 and _tick == 3:
			_toy.call("set_destination", _dest)
		if _tick == 4:
			_toy.call("start_autopilot")
		if _map:
			_toy.get_node("Camera").set("planet_view", true)
		if _shots.has(_tick):
			_want = _tick
			_shots.erase(_tick)
		return false
	(_toy.get("_input_source") as Node).set("enabled", false)
	var inp: FlightInput = _toy.get_node("Ship").get("input")
	if _tick == 1:
		for a in OS.get_cmdline_user_args():         # --zone=Z: the ship stands on zone Z's landing ground (with --planet=home5: its skyline and its ground); --hold: the engines stay off
			if a.begins_with("--zone="):
				var def: FlightDef = _toy.get("def")
				var shift := 0.0                         # --shift=PX: that far east of the ground's middle (half a zone, 4,864 px on home5, is the border)
				for b in OS.get_cmdline_user_args():
					if b.begins_with("--shift="):
						shift = b.get_slice("=", 1).to_float()
				_toy.get_node("Ship").call("to_ground", Zones.middle(def.ring_px, float(_toy.get("zone_first")), a.get_slice("=", 1).to_int()) + shift)
	if _start > 0.0 and _tick == 2:
		var s: FlightState = _toy.get_node("Ship").get("state")
		s.pos = s.pos.normalized() * (s.pos.length() + _start)     # straight up from where it stands (the pad, or --zone's ground)
		s.vel = Vector2(70.0, 120.0) if _fall else _vel
		s.landed = false
	if _cloud >= 0 and _tick == 2:
		var s: FlightState = _toy.get_node("Ship").get("state")
		var def: FlightDef = _toy.get("def")
		var p: Vector2 = (_toy.get("clouds") as FuelClouds).places[_cloud]
		var strip := Vector2(p.x - 360.0, -(p.y - 30.0 - float(_toy.get_node("Ship").get("_pivot_up"))))      # its feet: its middle is 30 px under the cloud's
		s.fuel = def.fuel_max * 0.5
		s.pos = StripMap.to_circle(def, strip)
		s.vel = StripMap.vel_to_circle(def, strip, Vector2(80.0, 0.0))
		s.landed = false
		_toy.get_node("Ship").set("strip", strip)
	inp.throttle = 1.0 if (_tick >= 30 or _start > 0.0) and not _fall and not _coast and not "--hold" in OS.get_cmdline_user_args() else 0.0
	if _dest >= 0 and _tick == 3:
		_toy.call("set_destination", _dest)
	if _map:
		_toy.get_node("Camera").set("planet_view", true)
	inp.turn = 1.0 if _tick >= 420 and _tick < 440 else 0.0
	if _shots.has(_tick):
		_want = _tick
		_shots.erase(_tick)
	return false
func _snap() -> void:
	if _want < 0:
		return
	root.get_texture().get_image().save_png("res://debug_out/toy_%04d.png" % _want)
	_want = -1
	if _shots.is_empty():
		quit()
