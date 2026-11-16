extends SceneTree
## Headless smoke test of the launch toy, run by tools/check.sh: boots space/launch_toy.tscn
## and flies the ship through a scripted FlightInput. Build step 4's check: it holds through
## ignition, lifts off, tips over and falls back.
## Exits non-zero on a failure; check.sh also fails on any script error in the log.
## Scripts run with -s compile before autoloads exist, so the scene's nodes are reached
## through Node and get() (see tools/smoke.gd).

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


func _initialize() -> void:
	_toy = (load("res://space/launch_toy.tscn") as PackedScene).instantiate()
	root.add_child(_toy)
	_ship = _toy.get_node("Ship")
	_cam = _toy.get_node("Camera")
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


func _physics_process(_delta: float) -> bool:
	_tick += 1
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
	if _tick > 330 and _hit_at < 0 and s.impact != FlightState.Impact.NONE:
		_hit = s.impact
		_hit_at = _tick
	if _tick < 3000 and _hit_at < 0:
		return false
	_check(_hit_at > 0, "fell back to the ground")
	_check(_hit != FlightState.Impact.SOFT, "and that was not a soft landing")
	_check((_ship.get("strip") as Vector2).x > 20.0, "came down to the right of the pad")
	print("smoke_flight: released at tick %d, top %.0f px, shake on the pad %.1f px, back on the ground at tick %d (%s), %d failures" % [
		_left_pad_at, _top, _shake_pad, _hit_at, ["none", "soft", "too fast", "tipped"][_hit], _fails.size()])
	for f in _fails:
		printerr("smoke_flight: FAILED: ", f)
	quit(mini(_fails.size(), 125))
	return true
