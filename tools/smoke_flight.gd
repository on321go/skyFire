extends SceneTree
## Headless smoke test of the launch toy, run by tools/check.sh: boots space/launch_toy.tscn
## and flies the ship through a scripted FlightInput. Build step 4's check: it holds through
## ignition, lifts off, tips over and falls back. Build step 5's: with the engine off the
## ship follows the line drawn for it. Build step 7's: it lands softly and takes off again
## three times, refuelling between, and is towed home when it runs dry in the air.
## Exits non-zero on a failure; check.sh also fails on any script error in the log.
## Scripts run with -s compile before autoloads exist, so the scene's nodes are reached
## through Node and get() (see tools/smoke.gd).

var _pod := false                 # --pod: fly the pod alone and stop
var _tower := false               # --tower: fly a ship built to another plan and stop
var _whole := &""                 # --ship=ID: fly one of Joey's whole ships alone and stop
var _auto := false                # --auto: the autopilot flies the test ship to the next zone and lands; then a push of a stick takes the ship back; then an empty tank is refused (docs/tech-spec-m5.md step 7)
var _dest := false                # --dest: a destination chosen: the dotted line, the HUD's line as the ship comes down in it and beside it, a tap on the round planet (docs/tech-spec-m5.md step 6)
var _cloud := false               # --cloud: the test ship put in a fuel cloud with half a tank: it is scooped once (docs/tech-spec-m5.md step 5)
var _fuel := false                # --fuel: the Anvil as built with half a tank: no free fuel on the pad, and what is left comes back with the ship (docs/tech-spec-m5.md step 4)
var _fuel_was := 0.0
var _pieces := false              # --pieces=ID: the same ship built from its pieces
var _toy: Node2D
var _ship: Node2D
var _cam: Camera2D
var _def: FlightDef
var _inp: FlightInput
var _tick := 0
var _fails: PackedStringArray = []
var _top := 0.0
var _shake_pad := 0.0
var _left_pad_at := -1
var _hit := 0
var _hit_at := -1
var _line: Node2D
var _off_line := 0.0
var _phase := 0
var _phase_tick := 0
var _stage := 0
var _soft := 0
var _saw_refuel := false
var _refuel_checked := false
var _drawn := PackedVector2Array()


func _initialize() -> void:
	_tower = "--tower" in OS.get_cmdline_user_args()
	if _tower:                                   # a ship built to another plan, flown as built (M4D step 10b)
		var game := root.get_node("Game")
		var plan := ShipPlan.anvil()
		game.set("plan", plan)
		plan.find(&"nose").at = Vector2i(0, 0)
		plan.find(&"cargo").at = Vector2i(2, 2)
		plan.find(&"base").at = Vector2i(1, 4)
		plan.find(&"engines").at = Vector2i(0, 6)
		game.call("refresh_ship_hull")
		game.set("fly_built", true)
	_auto = "--auto" in OS.get_cmdline_user_args()
	_dest = "--dest" in OS.get_cmdline_user_args()
	_cloud = "--cloud" in OS.get_cmdline_user_args()
	_fuel = "--fuel" in OS.get_cmdline_user_args()
	if _fuel:
		var game := root.get_node("Game")
		game.set("plan", ShipPlan.anvil())
		game.call("refresh_ship_hull")
		var built := game.get("ship") as Ship
		built.fuel = built.hull.fuel * 0.5
		_fuel_was = built.fuel
		game.set("fly_built", true)
	_pod = "--pod" in OS.get_cmdline_user_args()
	if _pod:                                     # the pod alone, built from its site's part and flown (M4D step 15)
		var game := root.get_node("Game")
		var plan := ShipPlan.new()
		plan.add(ShipSpecs.library()[&"pod.6"], Vector2i(6, 8))
		game.set("plan", plan)
		game.call("refresh_ship_hull")
		game.set("fly_built", true)
	for a in OS.get_cmdline_user_args():             # --ship=ID: one of Joey's whole ships alone, built and flown (docs/tech-spec-ships.md step 3)
		if a.begins_with("--ship="):
			_whole = StringName(a.get_slice("=", 1))
			var game := root.get_node("Game")
			var plan := ShipPlan.new()
			plan.add(ShipSpecs.library()[_whole], Vector2i(4, 2))
			game.set("plan", plan)
			game.call("refresh_ship_hull")
			game.set("fly_built", true)
		if a.begins_with("--pieces="):               # --pieces=ID: one of his ships that is found in pieces, laid out from them as the catalogue does, built and flown (docs/tech-spec-m5.md step 3)
			_whole = StringName(a.get_slice("=", 1))
			_pieces = true
			var game := root.get_node("Game")
			var have: Array[StringName] = []
			for piece in ShipSpecs.pieces_of(_whole):
				have.append(piece["id"])
			game.set("plan", ShipCatalogue.plan(ShipCatalogue.entry(_whole), have, ShipSpecs.library()))
			game.call("refresh_ship_hull")
			game.set("fly_built", true)
	_toy = (load("res://space/launch_toy.tscn") as PackedScene).instantiate()
	root.add_child(_toy)
	_ship = _toy.get_node("Ship")
	_cam = _toy.get_node("Camera")
	_line = _toy.get_node("Line")
	if _toy.get_script() == null or _ship.get_script() == null or _cam.get_script() == null:
		printerr("smoke_flight: scene scripts failed to load")
		quit(1)
		return
	_def = _toy.get("DEF")
	(_toy.get("_input_source") as Node).set("enabled", false)      # we are the input source
	_inp = _ship.get("input")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


## The pod: a flame under each of its three bells, its own numbers, and it climbs.
func _fly_pod() -> bool:
	var s: FlightState = _ship.get("state")
	var def: FlightDef = _toy.get("def")
	_inp.turn = 0.0
	_inp.throttle = 1.0
	if _tick < 360:
		return false
	var hull: HullDef = (root.get_node("Game").get("ship") as Ship).hull
	var height := FlightModel.altitude(def, s)
	var flames := int(_ship.get("nozzle_count"))
	print("smoke_flight: the pod flies: %d flames under it, thrust %.0f, %.0f px up after six seconds" % [flames, def.thrust, height])
	_check(flames == 3, "a flame under each of the pod's three bells (%d)" % flames)
	_check(hull.id == &"pod" and hull.engine_slots == 1, "it is the POD, with one engine slot")
	_check(is_equal_approx(def.thrust, ShipSpecs.POD_THRUST) and is_equal_approx(def.fuel_max, ShipSpecs.POD_FUEL), "on its own bare thrust and tank (%.0f, %.1f)" % [def.thrust, def.fuel_max])
	_check(height > 100.0, "and it climbs (%.0f px)" % height)
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


## A whole ship from Joey's art: a flame at each nozzle he drew, each under its picture
## (never beside it or over it), its own numbers, its own picture, and it climbs.
func _fly_whole() -> bool:
	var s: FlightState = _ship.get("state")
	var def: FlightDef = _toy.get("def")
	_inp.turn = 0.0
	_inp.throttle = 1.0
	if _tick < 360:
		return false
	var spec: Dictionary = ShipSpecs.whole_ship(_whole)
	var hull: HullDef = (root.get_node("Game").get("ship") as Ship).hull
	var height := FlightModel.altitude(def, s)
	var flames := int(_ship.get("nozzle_count"))
	var picture: Sprite2D
	for c in _ship.get_children():
		if c is Sprite2D:
			picture = c
	var box := Rect2(picture.position, picture.texture.get_size())       # the picture, about the ship's middle
	var under := 0
	for flame: Node2D in (_ship.get("_fx") as Node).get("_flames") as Array:
		var at := flame.position
		if at.x > box.position.x and at.x < box.end.x and at.y > box.get_center().y and at.y <= box.end.y + 1.0:
			under += 1
	print("smoke_flight: the %s%s flies: %d flames, %d of them at the foot of its picture (%s); thrust %.0f, mass %.2f; %.0f px up after six seconds" % [
			spec["name"], " from its pieces" if _pieces else "", flames, under, picture.texture.get_size(), def.thrust, hull.mass, height])
	if _pieces:                                      # the pieces together are the ship that was flown whole
		var own := ShipPlan.new()
		own.add(spec, Vector2i(4, 2))
		var was := own.hull_def()
		_check(is_equal_approx(hull.thrust, was.thrust) and absf(hull.mass - was.mass) < 0.01 and absf(hull.fuel - was.fuel) < 0.01 and hull.engine_slots == was.engine_slots and hull.open_slots == was.open_slots,
				"its numbers are the whole ship's (thrust %.0f and %.0f, mass %.2f and %.2f, fuel %.2f and %.2f, slots %d+%d and %d+%d)" % [hull.thrust, was.thrust, hull.mass, was.mass, hull.fuel, was.fuel, hull.engine_slots, hull.open_slots, was.engine_slots, was.open_slots])
	_check(flames == int(spec["stats"]["engine_slots"]) and under == flames, "a flame at each of its nozzles, in the lower half of its picture (%d of %d)" % [under, flames])
	_check(Vector2i(picture.texture.get_size()) == ShipSpecs.picture(spec, Color.WHITE, Color.GRAY, Color.BLACK, Color.YELLOW, 1).get_size(), "the launch toy flies its own picture")
	_check(is_equal_approx(box.end.y, float(_ship.get("_pivot_up"))), "it stands on the foot of its picture (%.0f, %.0f)" % [box.end.y, float(_ship.get("_pivot_up"))])
	_check(height > 100.0, "and it climbs (%.0f px)" % height)
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


## The autopilot. Stage 0: zone 1 chosen, AUTOPILOT pressed, and nobody touches anything
## until the ship stands in zone 1. Stage 1: sent on to zone 2, and three seconds up a
## stick is pushed. Stage 2: the tank emptied, AUTOPILOT refused.
var _auto_stage := 0
var _auto_from := 0
var _auto_seen: Array[int] = []
var _auto_at: Array[int] = []
var _auto_told := 0.0
func _fly_auto() -> bool:
	var s: FlightState = _ship.get("state")
	var def: FlightDef = _toy.get("def")
	var source := _toy.get("_input_source") as Node
	if _tick == 5:
		source.set("enabled", true)                  # the autopilot flies through the input source, as in play
		_toy.call("set_destination", 1)
		_cam.set("planet_view", true)                # in the map, as Joey was when he pressed it
	if _tick == 90:
		# a click on the AUTOPILOT button, which sits over the foot of the round planet: the
		# button's, not a choice of the zone under it
		var button := _toy.get("_auto") as Button
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = button.get_global_rect().get_center()
		var under := int(_toy.get_node("PlanetView").call("zone_at", _toy.get_viewport().canvas_transform.affine_inverse() * click.position))
		_toy.call("_input", click)
		print("smoke_flight: in the map, a click on AUTOPILOT (zone %d of the planet is under it): the destination is still zone %d" % [under, int(_toy.get("destination"))])
		_check(bool(button.is_visible_in_tree()) and under >= 0, "the button is up, over the planet")
		_check(int(_toy.get("destination")) == 1, "a click on the button does not choose the zone under it")
		_auto_told = float(HopPilot.rehearse(def, s, float(_toy.call("target_x")))["fuel"])
		button.pressed.emit()
		_check(bool(_toy.get("autopilot")), "AUTOPILOT is taken up, at the first press")
		_check(not bool(_cam.get("planet_view")), "and the map is left, to watch the ship go")
		_check(not bool(_line.get("shown")), "with no dotted line")
		_auto_from = _tick
	if _tick < 91:
		return false
	if _auto_stage == 0:
		var phase := int(_toy.get("auto_phase"))
		if bool(_toy.get("autopilot")) and (_auto_seen.is_empty() or _auto_seen[_auto_seen.size() - 1] != phase):
			_auto_seen.append(phase)
			_auto_at.append(_tick)
		if bool(_toy.get("autopilot")) and _tick - _auto_from < 12000:
			return false
		print("smoke_flight: the autopilot flew to zone 1: on the ground %s in zone %d after %d ticks, %.2f of %.2f fuel left (it said %.2f beforehand); its moves %s began at ticks %s" % [
				s.landed, int(_toy.call("zone_now")), _tick - _auto_from, s.fuel, def.fuel_max, _auto_told, _auto_seen, _auto_at])
		_check(s.landed and int(_toy.call("zone_now")) == 1, "it stands in the zone it was sent to")
		_check(_ship.get("last_impact") == FlightState.Impact.SOFT, "after a soft landing")
		_check(_auto_seen.slice(0, 5) == [HopPilot.Phase.CLIMB, HopPilot.Phase.LEAN, HopPilot.Phase.COAST, HopPilot.Phase.BRAKE, HopPilot.Phase.DOWN] and _auto_seen[_auto_seen.size() - 1] == HopPilot.Phase.DOWN,
				"by climb, lean, coast, brake, down (a last touch of the brake on the way down is allowed)")
		_check(s.fuel >= _auto_told - 0.05, "with the fuel it said it would have, or more for the clouds it met (%.2f, %.2f)" % [s.fuel, _auto_told])
		_check(not bool(_toy.get("autopilot")) and not bool(_line.get("shown")), "then the autopilot is off")
		_check(String(_toy.call("course_text")) == "YOU ARE IN MESAS", "and the HUD says where it is")
		_toy.call("set_destination", 2)
		_check(bool(_toy.call("start_autopilot")), "sent on to zone 2")
		_auto_stage = 1
		_auto_from = _tick
		return false
	if _auto_stage == 1:
		if _tick - _auto_from == 180:
			Input.action_press(&"move_right")            # a push of a stick
		if _tick - _auto_from < 183:
			return false
		Input.action_release(&"move_right")
		print("smoke_flight: a push of the stick three seconds up: autopilot %s, the line %s, height %.0f" % [bool(_toy.get("autopilot")), bool(_line.get("shown")), FlightModel.altitude(def, s)])
		_check(not bool(_toy.get("autopilot")) and not bool(_line.get("shown")) and not (source.get("autopilot") as Callable).is_valid(), "the ship is the player's again at once")
		_check(not s.landed, "in the air where the autopilot left it")
		s.fuel = 0.0
		_check(not bool(_toy.call("start_autopilot")) and String(_toy.call("_message_text")) == "OUT OF FUEL", "with an empty tank in the air it is not offered: the tow is")
		_auto_stage = 2
		return false
	# on the ground at home with nothing in the tank: refused, in words
	_toy.call("_tow_home")
	(_ship.get("state") as FlightState).fuel = 0.0   # (the tow put a new state on the pad)
	var started := bool(_toy.call("start_autopilot"))
	print("smoke_flight: with an empty tank on the pad: started %s; the screen says \"%s\"" % [started, String(_toy.call("_message_text"))])
	_check(not started and String(_toy.call("_message_text")) == "NOT ENOUGH FUEL FOR ICE SPIRES", "the autopilot says beforehand that the tank will not reach")
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


## A destination: zone 1 is chosen; the ship is put 300 px over its middle, falling, then
## over zone 2's; the round planet is asked what lies under each zone's middle.
var _dest_said: Array[String] = []
func _fly_dest() -> bool:
	var s: FlightState = _ship.get("state")
	var def: FlightDef = _toy.get("def")
	var first := float(_toy.get("zone_first"))
	var view := _toy.get_node("PlanetView")
	_inp.turn = 0.0
	_inp.throttle = 0.0
	if _tick == 5:
		_check(String(_toy.call("course_text")) == "" and not bool(_line.get("shown")), "with no destination there is no dotted line and nothing said")
		_toy.call("set_destination", 1)
		_check(not bool(_line.get("shown")) and int(_toy.get("destination")) == 1, "a destination chosen, and still no dotted line: that is the autopilot's")
		_dest_said.append(String(_toy.call("course_text")))            # on the pad, at home
	for put: Array in [[10, 1], [40, 2]]:
		if _tick == put[0]:
			var over := Vector2(Zones.middle(def.ring_px, first, put[1]), -300.0)
			s.pos = StripMap.to_circle(def, over)
			s.vel = Vector2.ZERO
			s.landed = false
			_ship.set("strip", over)
		if _tick == put[0] + 20:
			_dest_said.append(String(_toy.call("course_text")))
			_check(bool(_toy.call("on_course")) == (put[1] == 1), "over zone %d: on course is %s" % [put[1], put[1] == 1])
			_check(int(_toy.call("lands_in")) == put[1], "the line comes down in zone %d" % put[1])
	if _tick < 70:
		return false
	var taps := []
	for z in Zones.COUNT:
		taps.append(int(view.call("zone_at", view.call("_on_planet", Zones.middle(def.ring_px, first, z) / def.radius(), 400.0))))
	_toy.call("set_destination", 1)                  # the same zone again: none
	print("smoke_flight: a destination: on the pad \"%s\"; over it \"%s\"; over the next \"%s\"; a tap over each zone's middle on the round planet gives %s; chosen again it is cleared: %s" % [
			_dest_said[0], _dest_said[1], _dest_said[2], taps, int(_toy.get("destination")) == -1])
	_check(_dest_said[0] == "TO MESAS: 1 EAST >", "on the pad it says which way (%s)" % _dest_said[0])
	_check(_dest_said[1] == "LANDS IN: MESAS", "coming down in it (%s)" % _dest_said[1])
	_check(_dest_said[2] == "TO MESAS: 1 < WEST   LANDS IN: ICE SPIRES", "coming down beside it (%s)" % _dest_said[2])
	_check(taps == [0, 1, 2, 3, 4, 5], "each zone answers to a tap over it")
	_check(int(view.call("zone_at", Vector2(1.0e7, 0.0))) == -1, "a tap off the planet chooses nothing")
	_check(int(_toy.get("destination")) == -1 and not bool(_line.get("shown")), "the same zone chosen again: no destination, no line")
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


## In a fuel cloud with half a tank, engines off: the cloud is scooped once, for its share
## of the tank, and is gone.
func _fly_cloud() -> bool:
	var s: FlightState = _ship.get("state")
	var def: FlightDef = _toy.get("def")
	var clouds: FuelClouds = _toy.get("clouds")
	_inp.turn = 0.0
	_inp.throttle = 0.0
	if _tick == 5:
		var p := clouds.places[2]
		var feet := Vector2(p.x, -(p.y - float(_ship.get("_pivot_up"))))       # its middle in the cloud's
		s.pos = StripMap.to_circle(def, feet)
		s.vel = Vector2.ZERO
		s.landed = false
		s.fuel = def.fuel_max * 0.5
		_ship.set("strip", feet)
	if _tick < 20:
		return false
	var gained := s.fuel / def.fuel_max - 0.5
	print("smoke_flight: a fuel cloud scooped: %d of %d clouds, the third gone: %s; the tank went from 50%% to %.1f%%; the line says %s" % [
			clouds.places.size(), roundi(def.ring_px / def.cloud_spacing), not clouds.there(2), s.fuel / def.fuel_max * 100.0, (_toy.call("_message_text") as String)])
	_check(not clouds.there(2) and clouds.there(1) and clouds.there(3), "the cloud it is in is taken, and no other")
	_check(is_equal_approx(gained, def.cloud_fuel), "for its share of the tank, once (%.3f)" % gained)
	_check((_toy.call("_message_text") as String).begins_with("FUEL CLOUD"), "and the screen says so")
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


## Half a tank: it starts with that, the pad gives it nothing, it burns, and what is left
## is the ship's when the flight is over.
func _fly_fuel() -> bool:
	var s: FlightState = _ship.get("state")
	var built := root.get_node("Game").get("ship") as Ship
	_inp.turn = 0.0
	_inp.throttle = 1.0 if _tick >= 120 else 0.0
	if _tick == 119:
		_check(s.landed and is_equal_approx(s.fuel, _fuel_was), "it stands on the pad two seconds with the half tank it came with (%.2f of %.2f)" % [s.fuel, built.hull.fuel])
	if _tick < 480:
		return false
	var left := s.fuel
	var height := FlightModel.altitude(_toy.get("def"), s)
	root.remove_child(_toy)                          # the flight is over: BACK TO DIGGING frees the scene
	print("smoke_flight: fuel is kept: half a tank (%.2f) on the pad, %.2f left after six seconds of burn at %.0f px, and the ship has %.2f" % [_fuel_was, left, height, built.fuel])
	_check(left < _fuel_was - 0.5 and left > 0.0, "it burnt some")
	_check(is_equal_approx(built.fuel, left), "what was left came back with the ship")
	_toy.free()
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


## The tower: its own picture, its own numbers, and it climbs.
func _fly_tower() -> bool:
	var s: FlightState = _ship.get("state")
	var def: FlightDef = _toy.get("def")
	_inp.turn = 0.0
	_inp.throttle = 1.0
	if _tick < 360:
		return false
	var plan: ShipPlan = root.get_node("Game").get("plan")
	var want: Vector2i = (root.get_node("ArtProvider").call("ship_picture", plan)["image"] as Image).get_size()
	var got := Vector2i.ZERO
	for child in _ship.get_children():
		if child is Sprite2D:
			got = Vector2i((child as Sprite2D).texture.get_size())
	var height := FlightModel.altitude(def, s)
	print("smoke_flight: the tower flies as built: picture %s, thrust %.0f, %.0f px up after six seconds" % [got, def.thrust, height])
	_check(got == want, "the launch toy flies the tower's own picture (%s, not %s)" % [want, got])
	_check(want.y > 7 * HullBuilder.CELL, "which is seven cells tall")
	_check(is_equal_approx(def.thrust, 1500.0), "on its own bare thrust (%.0f)" % def.thrust)
	_check(height > 100.0, "and it climbs (%.0f px)" % height)
	for f in _fails:
		printerr("smoke_flight: FAILED: " + f)
	quit(mini(_fails.size(), 125))
	return true


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _whole != &"":
		return _fly_whole()
	if _pod:
		return _fly_pod()
	if _tower:
		return _fly_tower()
	if _fuel:
		return _fly_fuel()
	if _cloud:
		return _fly_cloud()
	if _dest:
		return _fly_dest()
	if _auto:
		return _fly_auto()
	var s: FlightState = _ship.get("state")
	var height := FlightModel.altitude(_def, s)
	_top = maxf(_top, height)
	_inp.turn = 0.0
	if _tick == 20:
		_check(s.landed and s.ignition == 0.0 and absf(height) < 0.01, "sits on the pad before the throttle is touched")
		_check(_cam.get("shake") == 0.0, "no shake with the engines off")
	if _tick >= 30 and _tick < 330:
		_inp.throttle = 1.0                                # full throttle, hands off the stick
	if _tick == 30 + 45:
		_check(s.landed and absf(height) < 0.01 and s.ignition > 0.5 and s.ignition < 1.0, "held on the pad during ignition")
		_check(float(_ship.call("power")) > 0.5, "flame building during ignition")
		_shake_pad = _cam.get("shake")
		_check(_shake_pad > 0.0, "shaking during ignition")
	if _left_pad_at < 0 and not s.landed:
		_left_pad_at = _tick
	if _tick == 200:
		_check(_left_pad_at >= 30 + 59 and _left_pad_at <= 30 + 63, "released after the ignition hold (tick %d)" % _left_pad_at)
		_check(height > 3.0 and s.vel.dot(s.pos) > 0.0, "climbing after release (height %.1f)" % height)
		_check(absf(_cam.position.x - _ship.position.x) < 1.0 and _cam.position.y < -3.0, "the camera rides with the ship")
	if _tick >= 200 and _tick < 235:
		_inp.turn = 1.0                                    # push it over
		_inp.land_assist = false                           # or the assist stands it back up as soon as it sinks
	if _tick == 330:
		_check(FlightModel.tilt(s) > deg_to_rad(40.0), "tipped over by the stick (tilt %.0f deg)" % rad_to_deg(FlightModel.tilt(s)))
		_inp.throttle = 0.0                                # and let it fall
		_check(float(_ship.call("power")) == 0.0, "engines off: no flame")
	if _tick == 345:
		# Build step 5's check: engine off, the ship follows the line drawn for it.
		_drawn = (_line.get("_path") as PackedVector2Array).duplicate()
		_check(_drawn.size() > 2 and _line.get("ending") == Trajectory.Ending.LANDS, "a line is drawn, and it comes back down")
	if _tick > 345 and _hit_at < 0 and _tick % 5 == 0 and _drawn.size() > 2:
		var feet: Vector2 = _ship.get("strip")
		var off := INF
		for i in _drawn.size() - 1:
			off = minf(off, Geometry2D.get_closest_point_to_segment(feet, _drawn[i], _drawn[i + 1]).distance_to(feet))
		_off_line = maxf(_off_line, off)
	if _tick > 330 and _hit_at < 0 and s.impact != FlightState.Impact.NONE:
		_hit = s.impact
		_hit_at = _tick
	if _tick < 3000 and _hit_at < 0:
		return false
	if _phase == 0:
		_check(_hit_at > 0, "fell back to the ground")
		_check(_hit != FlightState.Impact.SOFT, "and that was not a soft landing")
		_check((_ship.get("strip") as Vector2).x > 20.0, "came down to the right of the pad")
		_check(_off_line < 4.0, "engine off, the ship stayed within 4 px of its line all the way down (worst %.2f)" % _off_line)
		_check(String(_toy.call("_message_text")).ends_with("!"), "the hard landing is announced (%s)" % _toy.call("_message_text"))
		_check(float(_cam.get("kick")) > 0.0, "and jolts the camera")
		_inp.land_assist = true
		_phase = 1
		_phase_tick = _tick
	# Build step 7's check: land and take off again three times, softly, refuelling between.
	if _phase >= 1 and _phase <= 3:
		var since := _tick - _phase_tick
		if _stage == 0:                                    # wait on the ground with the engines off until the tank is full
			_inp.throttle = 0.0
			if s.landed and s.fuel >= _def.fuel_max:
				_stage = 1
			elif s.landed:
				if since == 1 and _phase == 1:
					s.fuel = _def.fuel_max * 0.3           # as if back from a long flight
				_saw_refuel = _saw_refuel or "REFUELLING" in String(_toy.call("_message_text"))
		elif _stage == 1:                                  # up
			_inp.throttle = 1.0
			if height > 60.0:
				_stage = 2
		elif _stage == 2:                                  # and down again at a walking pace, on the throttle
			var up := s.pos.normalized()
			var want := _def.mu() / s.pos.length_squared() + 3.0 * (-22.0 - s.vel.dot(up))
			_inp.throttle = clampf(want * FlightModel.mass(_def, s) / FlightModel.thrust_at(_def, height), 0.0, 1.0)
			if s.impact != FlightState.Impact.NONE:
				_check(s.impact == FlightState.Impact.SOFT, "landing %d is soft" % _phase)
				_soft += 1 if s.impact == FlightState.Impact.SOFT else 0
				_stage = 0
				_phase += 1
				_phase_tick = _tick
		if since > 3600:
			_check(false, "landing %d did not finish (stage %d, height %.0f)" % [_phase, _stage, height])
			_phase = 4
		return false
	if _phase == 4 and not _refuel_checked:
		_refuel_checked = true
		_check(_saw_refuel, "refuelling is shown while a landed ship fills")
	if _phase == 4:                                        # the tow: run dry in the air
		_inp.throttle = 1.0
		if not s.landed and height > 30.0:
			s.fuel = 0.0
			_phase = 5
			_phase_tick = _tick
		elif _tick - _phase_tick > 900:
			_check(false, "never got off the ground for the tow test")
			_phase = 6
		return false
	if _phase == 5:
		if _tick - _phase_tick < 3:
			return false
		_check(bool(_toy.call("_needs_tow")) and _toy.call("_message_text") == "OUT OF FUEL", "out of fuel in the air: a tow is offered")
		_toy.call("_tow_home")
		s = _ship.get("state")
		_check(s.landed and s.fuel == _def.fuel_max and absf((_ship.get("strip") as Vector2).x) < 0.01, "the tow puts the ship back on the pad with a full tank")
		_check(not bool(_toy.call("_needs_tow")), "and the offer goes away")
	print("smoke_flight: released at tick %d, top %.0f px, shake on the pad %.1f px, off its line by at most %.2f px, hard landing at tick %d (%s), then %d soft landings of 3 and a tow, %d failures" % [
		_left_pad_at, _top, _shake_pad, _off_line, _hit_at, ["none", "soft", "too fast", "tipped"][_hit], _soft, _fails.size()])
	for f in _fails:
		printerr("smoke_flight: FAILED: ", f)
	quit(mini(_fails.size(), 125))
	return true
