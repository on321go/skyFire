extends SceneTree
## Headless smoke test of the space-flight toy (tech spec M6 step 1), run by tools/check.sh:
## boots space/space_toy.tscn and flies the ship through a scripted SpaceInput. It reaches
## top speed where the stick points and stops when it is let go; it knocks a loose rock
## away and is slowed by it; a hard blow breaks one open; a canister fills the tank; the
## docking assist brings it to rest by a rock and its cord takes hold, and docked
## the toy's tank fills; the barrier holds it in.
## Exits non-zero on a failure; check.sh also fails on any script error in the log.
## Scripts run with -s compile before autoloads exist, so the scene's nodes are reached
## through Node and get() (see tools/smoke.gd).

var _toy: Node2D
var _ship: Node2D
var _rocks: Node2D
var _src: Node
var _inp: SpaceInput
var _tick := 0
var _fails: PackedStringArray = []
var _at := Vector2.ZERO
var _speed_before := 0.0
var _loose: RefCounted
var _docked_at := -1


func _initialize() -> void:
	_toy = (load("res://space/space_toy.tscn") as PackedScene).instantiate()
	root.add_child(_toy)
	_ship = _toy.get_node("Ship")
	_rocks = _toy.get_node("Rocks")
	if _toy.get_script() == null or _ship.get_script() == null or _rocks.get_script() == null:
		printerr("smoke_space: scene scripts failed to load")
		quit(1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _state() -> SpaceState:
	return _ship.get("state")


func _def() -> SpaceFlightDef:
	return _toy.get("def")


## An open place: clear of every fixed rock for `room` px round it, searched outward from the start.
func _open_place(room: float) -> Vector2:
	var mid := Vector2.ONE * float(_rocks.get("field")) * 0.5
	for ring in range(0, 40):
		for k in 16:
			var at := mid + Vector2.from_angle(TAU * k / 16.0) * ring * 150.0
			if (_rocks.call("push_out", at, room) as Vector2) == Vector2.ZERO:
				return at
	return mid


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		_src = _toy.get("_input_source")
		_src.set("enabled", false)               # we are the input source
		_inp = _ship.get("input")
		(_rocks.get("loose") as Array).clear()   # the field's own are put where the test wants them
		return false
	var s := _state()
	var d := _def()
	_inp.has_face = false
	_inp.brake = true
	# 1. where the stick points, to top speed; let go, to rest
	if _tick == 2:
		_check(absf(float(_rocks.get("field")) - d.toy_zone_tiles * 16.0) < 0.5, "the toy's zone is the size its dial says (%.0f px for %.0f tiles)" % [float(_rocks.get("field")), d.toy_zone_tiles])
		print("smoke_space: the zone is %.0f tiles a side: %d rocks that stay put, %d canisters" % [float(_rocks.get("field")) / 16.0, (_rocks.get("rocks") as Array).size(), (_rocks.get("canisters") as PackedVector2Array).size()])
		_at = _open_place(1500.0)
		_ship.call("put", _at)
	if _tick >= 2 and _tick < 122:
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 1.0
	if _tick == 122:
		_check(absf(s.vel.x - d.top) < 2.0 and absf(s.vel.y) < 1.0, "two seconds of stick: top speed along it (%s, top %.0f)" % [s.vel, d.top])
		print("smoke_space: after two seconds of stick the ship does %.0f px/s (top %.0f); it has gone %.0f px" % [s.vel.length(), d.top, s.pos.x - _at.x])
		_at = s.pos
		_inp.aim = Vector2.ZERO
		_inp.throttle = 0.0
	if _tick == 242:
		_check(s.vel == Vector2.ZERO, "let go, it is at rest two seconds later (%s)" % s.vel)
		_check(s.pos.x - _at.x <= SpaceModel.stopping_px(d, d.top) + 12.0, "inside its stopping distance (%.0f px)" % (s.pos.x - _at.x))
		print("smoke_space: let go at top speed it stopped in %.0f px" % (s.pos.x - _at.x))
		# 2. a loose rock ahead, gently: it is knocked away and the ship slowed
		_at = _open_place(1500.0)
		_ship.call("put", _at)
		s.heading = 0.0
		_loose = _rocks.call("add_loose", _at + Vector2(260.0, 0.0), 36.0)
	if _tick > 242 and _tick < 330:
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 0.35                       # about 200 px/s: under what breaks a rock
		if (_loose.get("vel") as Vector2) == Vector2.ZERO:
			_speed_before = s.vel.x
	if _tick == 330:
		var lv: Vector2 = _loose.get("vel")
		_check(lv.x > 60.0, "a loose rock struck gently is knocked away (%s)" % lv)
		_check((_rocks.get("loose") as Array).has(_loose), "and is not broken by a gentle knock")
		_check(int(_rocks.get("broken")) == 0, "nothing broken yet")
		print("smoke_space: at %.0f px/s the ship knocked a loose rock of its own weight away at %.0f px/s" % [_speed_before, lv.x])
		# 3. flat out into another: it breaks open
		_at = _open_place(1500.0)
		_ship.call("put", _at)
		s.heading = 0.0
		(_rocks.get("loose") as Array).clear()
		_loose = _rocks.call("add_loose", _at + Vector2(700.0, 0.0), 30.0)
	if _tick > 330 and _tick < 480:
		_inp.aim = Vector2.RIGHT
		_inp.throttle = 1.0
	if _tick == 480:
		_check(int(_rocks.get("broken")) == 1, "flat out into a loose rock breaks it open (%d broken)" % int(_rocks.get("broken")))
		print("smoke_space: flat out into a loose rock: %d broken open" % int(_rocks.get("broken")))
		# 4. a canister
		_inp.aim = Vector2.ZERO
		_inp.throttle = 0.0
		_at = _open_place(600.0)
		_ship.call("put", _at)
		s.fuel = d.fuel_max * 0.5
		var cans := PackedVector2Array([_at + Vector2(10.0, 0.0)])
		_rocks.set("canisters", cans)
	if _tick == 484:
		_check(absf(s.fuel - d.fuel_max * (0.5 + d.canister_fuel)) < 0.05, "a canister gives its share of a tank (%.2f of %.1f)" % [s.fuel, d.fuel_max])
		_check((_rocks.get("canisters") as PackedVector2Array).is_empty(), "and is gone")
		print("smoke_space: a canister took the tank from half to %.0f%%" % (100.0 * s.fuel / d.fuel_max))
		# 5. the docking assist, from beside the nearest rock big enough
		var all: Array = _rocks.get("rocks")
		for i in all.size():
			var rock: RefCounted = all[i]
			if float(rock.get("radius")) >= 120.0 and float(rock.get("radius")) < 400.0:
				_docked_at = i
				var away := Vector2.from_angle(0.7) * (float(rock.get("radius")) + 420.0)
				if (_rocks.call("push_out", (rock.get("pos") as Vector2) + away, 200.0) as Vector2) == Vector2.ZERO:
					_ship.call("put", (rock.get("pos") as Vector2) + away)
					break
		_src.set("enabled", true)                # the assist flies through the scene's own input source
		_toy.call("toggle_dock")
		_check(bool(_toy.get("docking")), "DOCK beside a rock starts the assist")
	if _tick == 484 + 600:
		_check(s.docked and not bool(_toy.get("docking")), "ten seconds on, the ship is docked")
		var rock: RefCounted = (_rocks.get("rocks") as Array)[int(_toy.get("_dock_at"))]
		var gap := s.pos.distance_to(rock.get("pos")) - float(rock.get("radius")) - d.radius
		_check(absf(gap - d.dock_gap) <= DockPilot.NEAR_PX + 0.5, "a cord's length off the rock (%.1f px)" % gap)
		_check(float(_toy.get("cord")) >= 1.0, "and the cord is out and has hold (%.2f)" % float(_toy.get("cord")))
		var hold: Vector2 = _rocks.call("skin_point", int(_toy.get("_dock_at")), s.pos)
		_check(absf(hold.distance_to(rock.get("pos")) - float(rock.get("radius"))) < float(rock.get("radius")) * 0.35, "on the rock's skin")
		print("smoke_space: the docking assist brought the ship to rest %.1f px off a rock of radius %.0f and the cord took hold: %s" % [gap, float(rock.get("radius")), float(_toy.get("cord")) >= 1.0])
		s.fuel = 0.0
	if _tick == 484 + 600 + 200:
		_check(s.fuel >= d.fuel_max - 0.01, "docked, the toy's tank fills (%.1f)" % s.fuel)
		# 6. the barrier
		_src.set("enabled", false)
		_ship.call("put", Vector2(300.0, float(_rocks.get("field")) * 0.5))
		for l: RefCounted in (_rocks.get("loose") as Array).duplicate():
			(_rocks.get("loose") as Array).erase(l)
	if _tick > 1284 and _tick < 1284 + 180:
		_inp.aim = Vector2.LEFT
		_inp.throttle = 1.0
	if _tick == 1284 + 180:
		_check(s.pos.x >= 48.0 + d.radius - 0.5, "flown at the barrier, the ship is held inside it (x %.1f)" % s.pos.x)
		print("smoke_space: the barrier held the ship at x %.0f" % s.pos.x)
		for f in _fails:
			printerr("smoke_space: FAILED: ", f)
		print("smoke_space: %d failures" % _fails.size())
		quit(1 if not _fails.is_empty() else 0)
		return true
	return false
