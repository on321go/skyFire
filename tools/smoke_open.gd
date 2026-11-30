extends SceneTree
## Smoke test of a ship left in the open beside a ground the base has never come to
## (Joey, 2026-11-29: his stood empty on the rocks in ICE SPIRES with no fuel to be had),
## run by tools/check.sh, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_open.gd -- --save
## A ship in the open two zones from the base: FUEL says why not; MOVE TO BERTH carries
## it to that zone's berth, the pad there lights, the base follows and FUEL is offered.
## A second, lifted off and towed: it is set on the other berth, not back in the open.
## A third, with both berths taken: no berth to move to, and its tow puts it back where it stood.
## A fourth, in the next zone: from the open on to that zone's ground by a soft landing: a berth, and the base comes.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_open"
const MOST_TICKS := 3000
const ZONE := 2

var _game: Node
var _save: Node
var _tick := 0
var _step := 0
var _since := 0
var _fails: Array[String] = []
var _ships: Array[StandingShip] = []
var _stood := Vector2i.ZERO


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _next() -> void:
	_step += 1
	_since = 0


func _dig() -> Node:
	return current_scene if current_scene != null and current_scene.has_node("Drones") else null


func _toy() -> Node:
	return current_scene if current_scene != null and current_scene.get("joined") != null else null


func _settled() -> bool:
	var dig := _dig()
	if dig == null or not (_game.get("flight") as Dictionary).is_empty():
		return false
	var drones := dig.get_node("Drones")
	return bool(drones.get("awake")) and not bool(drones.call("moving")) and float(drones.get("_unfold_s")) >= 0.9


## A Hauler set down in the open, `out` tiles east of the zone's middle.
func _ship_in_the_open(out: int) -> StandingShip:
	var planet := _game.get("planet") as PlanetDef
	var plan := ShipPlan.new()
	plan.add(ShipSpecs.library()[&"hauler"], Vector2i(4, 2))
	var s := StandingShip.make(plan, ZONE, StandingShip.OPEN)
	s.col = planet.zone_middle(ZONE) + out
	(_game.get("parked") as Array).append(s)
	root.get_node("ArtProvider").call("add_parked", s)
	_game.call("arrive", s)
	_ships.append(s)
	return s


func _whole(s: StandingShip) -> bool:
	var fp := s.footprint()
	var size: Vector2i = fp["size"]
	for y in size.y:
		for x in size.x:
			if (fp["solid"] as PackedByteArray)[y * size.x + x] != 0 and int(_game.call("tile", s.cell + Vector2i(x, y))) != WorldGen.Tile.WRECK:
				return false
	return true


func _physics_process(_delta: float) -> bool:
	_tick += 1
	var planet := _game.get("planet") as PlanetDef
	if _tick == 1:
		if not bool(_game.get("saves_enabled")) or planet.zone_count <= 0:
			printerr("smoke_open: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		change_scene_to_file("res://surface/surface.tscn")
	if _tick < 60:
		return false
	_since += 1
	if _since > MOST_TICKS:
		printerr("smoke_open: step %d did not finish in %d ticks" % [_step, MOST_TICKS])
		quit(1)
		return true
	var fab := _game.get("fabricator") as FabricatorState
	match _step:
		0:      # the drones awake, the base at home; a ship in the open in ICE SPIRES
			var dig := _dig()
			if dig == null:
				return false
			var drones := dig.get_node("Drones")
			var sections := _game.get("sections") as SectionState
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				sections.advance(id, SectionState.DUG_OUT)
			drones.call("_wake", false)
			_next()
		1:
			if not _settled():
				return false
			var drones := _dig().get_node("Drones")
			var s := _ship_in_the_open(150)
			_game.set("hand", s)
			_check(s.place == StandingShip.OPEN and planet.zone_of(s.cell.x) == ZONE and _whole(s), "a ship stands in the open in zone %d" % ZONE)
			_check(fab.zone == 0 and not (_game.get("lit_pads") as Array).has(ZONE), "the base is at home and that zone's pad is dark")
			_check(String(drones.call("fuel_refusal")) == "MOVE IT TO A BERTH" and not bool(drones.call("begin_fuel")), "FUEL says why not: %s" % drones.call("fuel_refusal"))
			_check(String(drones.call("berth_here_refusal", s)) == "" and bool(drones.call("to_berth_here", s)), "MOVE TO BERTH is offered and taken")
			_next()
		2:      # carried to that zone's berth; the pad lights; the base follows
			if not _settled() or fab.zone != ZONE:
				return false
			var drones := _dig().get_node("Drones")
			var s := _ships[0]
			_check(StandingShip.BERTHS.has(s.place) and s.zone == ZONE and _whole(s), "it stands on a berth of zone %d (%s)" % [ZONE, s.place])
			_check((_game.get("lit_pads") as Array).has(ZONE), "that zone's teleport pad is lit (%s)" % [_game.get("lit_pads")])
			_check(fab.zone == ZONE, "the base has followed it (the fabricator is in zone %d)" % fab.zone)
			_game.set("hand", s)
			_check(String(drones.call("fuel_refusal")) == "", "and the hose reaches it now")
			print("smoke_open: a ship in the open in zone %d was moved to %s there; pads lit %s; the fabricator now in zone %d; FUEL offered: %s" % [ZONE, s.place, _game.get("lit_pads"), fab.zone, String(drones.call("fuel_refusal")) == ""])
			# a second, lifted off and towed
			var t := _ship_in_the_open(190)
			_stood = t.cell
			t.ship.fuel = 1.0
			_game.set("hand", t)
			_check(bool(drones.call("lift_off")), "a second ship lifts off from the open")
			_next()
		3:
			var toy := _toy()
			if toy == null or _since < 30:
				return false
			toy.set("_lifted", true)
			toy.call("end_flight", ZONE, true)           # TOW BACK
			var f: Dictionary = _game.get("flight")
			_check(StandingShip.BERTHS.has(f.get("at")) and bool(f.get("towed")) and float(f.get("fuel", 1.0)) == 0.0, "its tow is to a berth, empty (%s)" % [f])
			_next()
		4:
			if not _settled():
				return false
			var t := _ships[1]
			_check(StandingShip.BERTHS.has(t.place) and t.place != _ships[0].place and t.zone == ZONE and _whole(t), "towed, it stands on the other berth (%s), not back in the open" % t.place)
			_check(t.ship.fuel == 0.0, "with an empty tank")
			print("smoke_open: a ship that lifted off from the open and was towed stands on %s, empty; the fabricator is in zone %d" % [t.place, fab.zone])
			# a third: both berths are taken
			var drones := _dig().get_node("Drones")
			var u := _ship_in_the_open(-170)
			_stood = u.cell
			u.ship.fuel = 1.0
			_game.set("hand", u)
			_check(String(drones.call("berth_here_refusal", u)) == "BOTH BERTHS ARE TAKEN" and not bool(drones.call("to_berth_here", u)), "with both berths taken there is no berth to move to (%s)" % drones.call("berth_here_refusal", u))
			_check(bool(drones.call("lift_off")), "the third lifts off")
			_next()
		5:
			var toy := _toy()
			if toy == null or _since < 30:
				return false
			toy.set("_lifted", true)
			toy.call("end_flight", ZONE, true)
			_next()
		6:
			if not _settled():
				return false
			var u := _ships[2]
			_check(u.place == StandingShip.OPEN and u.cell == _stood and _whole(u), "towed with no berth free, it is back where it stood in the open (%s, it stood at %s)" % [u.cell, _stood])
			print("smoke_open: with both berths taken a towed ship is back in the open where it stood: %s" % (u.place == StandingShip.OPEN))
			# what he did: from the open, a short flight on to the flat of the same zone's ground, landed softly
			var drones := _dig().get_node("Drones")
			var v := _ship_in_the_open(608 + 150)        # the next zone east: its berths are free and the base has never been there
			_check(planet.zone_of(v.cell.x) == ZONE + 1, "a fourth ship stands in the open in zone %d" % (ZONE + 1))
			v.zone = ZONE + 1
			v.ship.fuel = 5.0
			_game.set("hand", v)
			_check(bool(drones.call("lift_off")), "it lifts off")
			_next()
		7:
			var toy := _toy()
			if toy == null or _since < 30:
				return false
			var mid := planet.zone_middle(ZONE + 1) - 30
			toy.get_node("Ship").call("to_ground", float(toy.call("_strip_of", mid)))
			toy.set("_lifted", true)
			_check(bool(toy.call("over_ground")), "flown on to the flat of that zone's ground")
			toy.call("end_flight", ZONE + 1, false)      # a soft landing there
			var f: Dictionary = _game.get("flight")
			_check(StandingShip.BERTHS.has(f.get("at")) and not bool(f.get("towed")), "it comes down on a berth (%s)" % [f])
			_next()
		8:
			if not _settled() or fab.zone != ZONE + 1:
				return false
			var v := _ships[3]
			_check(StandingShip.BERTHS.has(v.place) and v.zone == ZONE + 1 and _whole(v), "from the open on to the same zone's ground: it stands on a berth (%s at %s)" % [v.place, v.cell])
			_check((_game.get("lit_pads") as Array).has(ZONE + 1) and fab.zone == ZONE + 1, "the pad is lit and the base has come")
			print("smoke_open: from the open on to the same zone's ground by a soft landing: it stands on %s, the base came: %s" % [v.place, fab.zone == ZONE + 1])
			for f in _fails:
				printerr("smoke_open: FAIL ", f)
			print("smoke_open: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
			quit(0 if _fails.is_empty() else 1)
			return true
	return false
