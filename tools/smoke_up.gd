extends SceneTree
## Smoke test of the join between the planet and space (tech spec M6 section 7, step 6),
## run by tools/check.sh, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_up.gd -- --save
## The Hauler is built at home and lifts off. Flown straight up with the engines full it
## leaves the planet: the view pulls back and space opens, the ship north of home's disc
## (home's zone is at the top of the round planet) with the fuel it had. It flies north
## into THE BELT, burning that fuel, and comes to rest: the game is saved as it floats.
## The game is left and opened again: it opens in space, the ship where it floated. It
## flies back into the disc from the north and the planet's flight view opens, the ship
## (set down north of the disc and flown south into it)
## high over home's zone, coming down, with its fuel. Up again, and with the tank run dry
## TOW BACK takes it to the pad it left, empty.
## With `--shots` (under xvfb, not headless) it also writes debug_out/join_up.png and
## join_down.png: the last clear frame before each change and the first clear one after
## it, side by side (between them the screen is dark for about two thirds of a second).
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_up"
const MOST_TICKS := 9000
const TILE := float(WorldCoords.TILE_PX)

var _ore_was := 0
var _out_at := Vector2.ZERO
var _out_energy := 0.0
var _game: Node
var _save: Node
var _tick := 0
var _step := 0
var _since := 0
var _fails: Array[String] = []
var _shots := false
var _before: Image
var _fuel_up := -1.0
var _fuel_arrived := -1.0
var _fuel_rest := -1.0
var _fuel_down := -1.0
var _rest_at := Vector2.ZERO
var _was_far := false
var _trips := 0
var _shot_in := -1
var _fuel_sub := 0                # step 13's part of step 5: 0 not begun, 1 ice aboard, 2 the pump running
var _fuel_before := 0.0


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)
	_shots = "--shots" in OS.get_cmdline_user_args()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _next() -> void:
	_step += 1
	_since = 0


func _dig() -> Node:
	return current_scene if current_scene != null and current_scene.has_node("Drones") else null


func _toy() -> Node:
	return current_scene if current_scene != null and current_scene.name == &"LaunchToy" else null


func _space() -> Node:
	return current_scene if current_scene != null and current_scene.name == &"Space" and current_scene.get("field") != null else null


func _flight() -> Dictionary:
	return _game.get("flight")


func _tank() -> float:
	return (_game.call("ship_now") as Ship).fuel


func _grab() -> Image:
	return root.get_texture().get_image() if _shots else null


## Two pictures side by side, the first on the left.
func _pair(left: Image, right: Image, name: String) -> void:
	if not _shots or left == null or right == null:
		return
	var out := Image.create_empty(left.get_width() + right.get_width() + 12, maxi(left.get_height(), right.get_height()), false, Image.FORMAT_RGB8)
	out.fill(Color.WHITE)
	left.convert(Image.FORMAT_RGB8)
	right.convert(Image.FORMAT_RGB8)
	out.blit_rect(left, Rect2i(Vector2i.ZERO, left.get_size()), Vector2i.ZERO)
	out.blit_rect(right, Rect2i(Vector2i.ZERO, right.get_size()), Vector2i(left.get_width() + 12, 0))
	out.save_png("res://debug_out/%s.png" % name)
	print("smoke_up: wrote debug_out/%s.png" % name)


## Flies the ship in space toward `goal` (px), round whatever is in the way.
func _steer(space: Node, goal: Vector2) -> void:
	var field: SpaceField = space.get("field")
	var ship := space.get_node("Ship")
	var s: SpaceState = ship.get("state")
	var inp: SpaceInput = ship.get("input")
	var here := s.pos / TILE
	var want := (goal - s.pos).normalized()
	var aim := want
	var best := -INF
	for turn: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2, 1.5, -1.5, 2.0, -2.0, 2.6, -2.6, PI]:
		var way := want.rotated(turn)
		var clear := 0.0
		while clear < 60.0 and not field.any_in(Rect2i(Vector2i((here + way * (clear + 11.0)).floor()) - Vector2i(8, 8), Vector2i(16, 16))):
			clear += 10.0
		var score := clear * (0.35 + cos(turn)) - absf(turn) * 4.0 + (12.0 if way.dot(inp.aim) > 0.9 else 0.0)
		if clear <= 0.0:
			score = -1000.0 - absf(turn)
		if score > best:
			best = score
			aim = way
	inp.has_face = false
	inp.brake = true
	inp.aim = aim
	inp.throttle = 1.0


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_up: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 1)
		change_scene_to_file("res://surface/surface.tscn")
	if _tick < 60:
		return false
	_since += 1
	if _shot_in >= 0:
		_shot_in -= 1
		if _shot_in == 0:
			_pair(_before, _grab(), "join_up")
	if _since > MOST_TICKS:
		printerr("smoke_up: step %d did not finish in %d ticks (flight %s)" % [_step, MOST_TICKS, _flight()])
		for f in _fails:
			printerr("smoke_up: FAIL ", f)
		quit(1)
		return true
	match _step:
		0:      # the Hauler is built at home
			var dig := _dig()
			if dig == null:
				return false
			var drones := dig.get_node("Drones")
			var sections := _game.get("sections") as SectionState
			for id: StringName in [&"nose", &"cargo", &"engines"]:
				sections.advance(id, SectionState.DUG_OUT)
			drones.call("_wake", false)
			drones.call("debug_give_parts")
			var screen := dig.get_node("Fabricator")
			screen.call("set_free", true)
			(dig.get_node("Astronaut") as Node2D).position += Vector2(800.0, -200.0)
			if not bool(screen.call("lay_out", &"hauler")) or not bool(screen.call("build")):
				printerr("smoke_up: the Hauler could not be built")
				quit(1)
			_next()
		1:      # LAUNCH
			var drones := _dig().get_node("Drones")
			if not bool(_game.call("ship_assembled")):
				for cell: Vector2i in drones.call("_assembly_blocked"):
					_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
				return false
			_game.set("hand", null)
			_check(bool(drones.call("lift_off")), "LAUNCH: the Hauler lifts off from the pad")
			_next()
		2, 10:  # straight up with the engines full, until the planet is left
			if _space() != null:
				return _arrived()
			var toy := _toy()
			if toy == null:
				return false
			var ship := toy.get_node("Ship")
			var inp: FlightInput = ship.get("input")
			(toy.get("_input_source") as Node).set("enabled", false)
			inp.aim = Vector2.UP
			inp.throttle = 1.0
			var st: FlightState = ship.get("state")
			if _step == 10 and st.fuel < 4.0:
				st.fuel = (toy.get("def") as FlightDef).fuel_max      # (the second climb is only to get to the tow: a full tank by hand)
			if bool(toy.get("leaving")):
				_fuel_up = st.fuel
				_check(not bool((toy.get_node("Camera") as Camera2D).get("planet_view")) and float((toy.get_node("Camera") as Camera2D).get("far")) < 0.01, "leaving, the view stays on the ship: no round planet")
			elif float(toy.get("_escaping_s")) > 1.6:
				_before = _grab()                        # (the last clear frame before the dark)
			if _since == 30 and _step == 2:
				_check(bool(toy.call("can_leave")), "a joined flight from home can go on into space")
			return false
		3:      # space: north of home's disc, with its fuel; then north into THE BELT
			var space := _space()
			if space == null:
				return false
			var ship := space.get_node("Ship")
			var s: SpaceState = ship.get("state")
			var field: SpaceField = space.get("field")
			(space.get("_input_source") as Node).set("enabled", false)
			var belt := field.def.zone_at(1, 0)
			_steer(space, SpaceZones.middle(field.def, belt) * TILE + Vector2(-300.0, 250.0) * TILE)
			if int(space.get("zone")) != belt or _since < 200:
				return false
			_check(s.fuel < _fuel_arrived - 0.05, "flying burned its own fuel, and nothing filled it (%.2f, arrived with %.2f)" % [s.fuel, _fuel_arrived])
			print("smoke_up: north into THE BELT in %d ticks: %.2f fuel left of %.2f; %d knocks" % [_since, s.fuel, _fuel_arrived, int(space.get("bumps"))])
			_next()
		4:      # at rest: the game is saved as it floats
			var space := _space()
			var ship := space.get_node("Ship")
			var s: SpaceState = ship.get("state")
			var inp: SpaceInput = ship.get("input")
			inp.aim = Vector2.ZERO
			inp.throttle = 0.0
			inp.brake = true
			if s.vel.length() > 0.0 or s.tumble > 0.0 or _since < 120:
				return false
			_rest_at = s.pos
			_fuel_rest = s.fuel
			var meta: Dictionary = SaveIO.read_meta("%s/slot_0" % ROOT)
			var kept: Dictionary = meta.get("flight", {}) if meta.get("flight") is Dictionary else {}
			_check(str(meta.get("world", "")) == "space" and kept.has("pos"), "come to rest, the game is saved in space with its flight (world %s, flight %s)" % [meta.get("world"), kept])
			_check(kept.has("pos") and Vector2(float(kept["pos"][0]), float(kept["pos"][1])).distance_to(_rest_at) < 2.0, "where it floats")
			_check(int(kept.get("ship", 0)) == -1 and int(kept.get("from", -1)) == 0 and str(kept.get("place", "")) == "build", "the pad's ship, from home's pad")
			# the game is left and opened again
			root.remove_child(space)
			space.free()
			_save.call("leave_game")
			_check(StringName(_game.get("world")) == &"home" and _flight().is_empty(), "left: nothing of the game is kept")
			_save.call("open_slot", 0)
			_check(String(_save.call("scene_now")) == "res://space/space.tscn", "opened again, it is a game in space (%s)" % _save.call("scene_now"))
			change_scene_to_file(String(_save.call("scene_now")))
			_next()
		5:      # opened again in space, where it floated
			var space := _space()
			if space != null and _since == 30:           # a bit of ore set on the ship by hand (step 7): a built ship's goes into the game's store
				_ore_was = int((_game.get("stored") as Dictionary).get(&"ore", 0))
				var things: LooseField = space.get_node("Loose").get("things")
				things.add(LooseField.Kind.ORE, (space.get_node("Ship").get("state") as SpaceState).pos, LooseField.BIT_PX)
			if space == null or (_since < 60 and _fuel_sub == 0):
				return false
			var s: SpaceState = space.get_node("Ship").get("state")
			if _fuel_sub > 0:                            # step 13: FUEL from the ice in her store, at rest
				var stored: Dictionary = _game.get("stored")
				var per := float((_game.get("t") as Tunables).fuel_per_ice)
				var full := (_game.call("ship_now") as Ship).hull.fuel
				var button := space.get("_fuel_btn") as Button
				if _fuel_sub == 1:
					if _since < 5:
						return false
					_check(button.visible and not button.disabled and button.text.begins_with("FUEL: ") and button.text.contains("ICE"), "at rest with ice aboard and room in the tank, FUEL is offered (\"%s\")" % button.text)
					if _shots:
						root.get_texture().get_image().save_png("res://debug_out/space_fuel.png")
						print("smoke_up: wrote debug_out/space_fuel.png")
					var inp: SpaceInput = space.get_node("Ship").get("input")
					inp.throttle = 1.0
					_check(not bool(space.call("begin_fuel")), "not with the engines on")
					inp.throttle = 0.0
					_check(bool(space.call("begin_fuel")) and bool(space.get("fuelling")), "FUEL starts the pump")
					_fuel_sub = 2
					return false
				if bool(space.get("fuelling")) and _since < 600:
					return false
				var want := minf(_fuel_before + 2.0 * per, full)
				var used := ceili((want - _fuel_before) / per - 0.0001)
				_check(not bool(space.get("fuelling")) and is_equal_approx(s.fuel, want) and is_equal_approx(_tank(), want), "the tank took what two ice make, or filled (%.2f, was %.2f, want %.2f of %.2f)" % [s.fuel, _fuel_before, want, full])
				_check(int(stored.get(&"ice", 0)) == 2 - used, "and the ice it took is gone from her store (%d left of 2, %d used)" % [int(stored.get(&"ice", 0)), used])
				_check(not bool(space.call("begin_fuel")), "with no ice left, or a full tank, FUEL does nothing")
				print("smoke_up: FUEL at rest in space: %d ice made %.2f fuel (%.2f to %.2f of %.2f) in %d ticks" % [used, s.fuel - _fuel_before, _fuel_before, s.fuel, full, _since])
				_fuel_rest = s.fuel
				stored[&"ice"] = 0
				_next()
				return false
			_check(int((_game.get("stored") as Dictionary).get(&"ore", 0)) == _ore_was + 1, "a bit of ore the built ship flies into is in the game's store (%d, was %d)" % [int((_game.get("stored") as Dictionary).get(&"ore", 0)), _ore_was])
			_check(StringName(_game.get("world")) == &"space" and bool(space.get("joined")), "the game opens in space, in its own ship")
			_check(s.pos.distance_to(_rest_at) < 2.0 and s.vel.length() < 1.0, "at rest where it floated (%.0f px off)" % s.pos.distance_to(_rest_at))
			_check(is_equal_approx(s.fuel, _fuel_rest), "with the fuel it had (%.2f, was %.2f)" % [s.fuel, _fuel_rest])
			_check(bool(_game.call("ship_assembled")) and (_game.get("parked") as Array).is_empty(), "and it is still the one ship of the game: none stands on the pad or a berth beside it")
			print("smoke_up: saved at rest in THE BELT; left and opened again: in space, %.0f px from where it floated, %.2f fuel" % [s.pos.distance_to(_rest_at), s.fuel])
			(_game.get("stored") as Dictionary)[&"ice"] = 2
			_fuel_before = s.fuel
			_fuel_sub = 1
			_since = 0
		6:      # EXIT from the built ship (step 10): saved with him out; left and opened again
			var space := _space()
			if space == null:
				return false
			if _since == 10:
				_check(bool(space.call("suit_out")), "EXIT: out of the built ship at rest")
				(space.get("_suit_input") as Node).set("input", null)
				_check((_game.get("players") as Array).size() == 1 and not bool(_save.get("hold")), "he is the game's player, and the game goes on being saved")
			if _since < 10:
				return false
			var man: CharacterBody2D = space.get("suit")
			var hands: PlayerInput = man.get("input")
			hands.move = (man.position - (space.get_node("Ship") as Node2D).position).normalized() if _since <= 130 else Vector2.ZERO      # straight away from the hull, two seconds
			if _since < 170:
				return false
			_out_at = man.position
			_out_energy = float(man.get("energy"))
			_check(not bool(space.call("near_ship")) and not bool(space.call("suit_in")), "far from the hull there is no going aboard (%.0f px from its middle)" % _out_at.distance_to(_rest_at))
			_save.call("save_now")
			var meta: Dictionary = SaveIO.read_meta("%s/slot_0" % ROOT)
			var kept: Dictionary = meta.get("flight", {}) if meta.get("flight") is Dictionary else {}
			var there: Array = (meta.get("worlds", {}) as Dictionary).get("space", {}).get("at", [])
			_check(str(meta.get("world", "")) == "space" and kept.has("pos") and bool(kept.get("out", false)), "saved with him out: a game in space, its flight, and that he is out (%s)" % [kept])
			_check(there.size() == 1 and Vector2(float(there[0][0]), float(there[0][1])).distance_to(_out_at) < 1.0, "and where he is (%s)" % [there])
			root.remove_child(space)
			space.free()
			_save.call("leave_game")
			_check((_game.get("players") as Array).is_empty(), "left: nobody")
			_save.call("open_slot", 0)
			change_scene_to_file(String(_save.call("scene_now")))
			_next()
		7:      # opened again with him out, where he was; back to the hull and aboard
			var space := _space()
			if space == null or _since < 60:
				return false
			var man: CharacterBody2D = space.get("suit")
			if _since == 60:
				_check(man != null and (_game.get("players") as Array).size() == 1, "opened again, he is out of the ship")
				if man == null:
					_since = MOST_TICKS                      # (nothing more can be checked: the step is given up)
					return false
				(space.get("_suit_input") as Node).set("input", null)
				var s: SpaceState = space.get_node("Ship").get("state")
				_check(man.position.distance_to(_out_at) < 2.0, "where he was (%.1f px off)" % man.position.distance_to(_out_at))
				_check(absf(float(man.get("energy")) - _out_energy) < 4.0, "with the energy he had (%.0f, was %.0f)" % [float(man.get("energy")), _out_energy])
				_check(s.pos.distance_to(_rest_at) < 2.0 and is_equal_approx(s.fuel, _fuel_rest), "and the ship where it floated, with its fuel")
				_check(not bool(_save.get("hold")), "the game is saved as ever")
				man.position = man.get("hatch")          # (the way back is flying, not this test's)
				return false
			if _since == 62:
				_check(bool(space.call("near_ship")) and bool(space.call("suit_in")), "at the hull: BOARD")
				_check(space.get("suit") == null and (_game.get("players") as Array).is_empty() and bool(_save.call("afloat")), "aboard: nobody is out, the ship afloat")
				var meta: Dictionary = SaveIO.read_meta("%s/slot_0" % ROOT)
				var kept: Dictionary = meta.get("flight", {}) if meta.get("flight") is Dictionary else {}
				_check(kept.has("pos") and not bool(kept.get("out", false)) and ((meta.get("worlds", {}) as Dictionary).get("space", {}).get("at", []) as Array).is_empty(), "and the save has him aboard again (%s)" % [kept])
				print("smoke_up: EXIT from the built ship, %.0f px off; saved with him out, left and opened again: out where he was (energy %.0f); BOARD at the hull: afloat again" % [_out_at.distance_to(_rest_at), _out_energy])
				_next()
			return false
		8:      # back to home's disc from the north: down
			var space := _space()
			if space == null:
				return _down()
			(space.get("_input_source") as Node).set("enabled", false)
			var field: SpaceField = space.get("field")
			var disc: SpaceField.Disc = field.discs[int(space.call("disc_of", &"home"))]
			var s: SpaceState = space.get_node("Ship").get("state")
			if _since == 1:                              # (set down north of the disc: the way back through the islands is flying, not the join)
				space.get_node("Ship").call("put", (disc.mid + Vector2(0.0, -(disc.radius + disc.air + 60.0))) * TILE)
			if int(space.get("going_down")) < 0:
				var inp: SpaceInput = space.get_node("Ship").get("input")
				inp.has_face = false
				inp.brake = true
				inp.aim = Vector2.DOWN
				inp.throttle = 1.0
				_fuel_down = s.fuel
				if (s.pos / TILE).distance_to(disc.mid) < disc.radius + disc.air + 14.0:
					_before = _grab()                    # (the last clear frame before the dark)
			return false
		9:      # the flight view: high over home's zone, coming down, with its fuel
			var toy := _toy()
			if toy == null:
				return false
			var ship := toy.get_node("Ship")
			var st: FlightState = ship.get("state")
			var def: FlightDef = toy.get("def")
			if _since == 2:
				_check(bool(toy.get("joined")) and StringName(_game.get("world")) == &"home", "down through the disc: the planet's flight view, joined, on home")
				_check(FlightModel.altitude(def, st) > def.atmo_height and st.vel.dot(st.pos) < 0.0 and st.from_space, "high above the air, coming down, back from space (%.0f px up)" % FlightModel.altitude(def, st))
				_check(int(toy.call("zone_now")) == 0, "over home's zone: it flew in from the north (zone %d)" % int(toy.call("zone_now")))
				_check(absf(st.fuel - _fuel_down) < 0.05, "with the fuel it had in space (%.2f, was %.2f)" % [st.fuel, _fuel_down])
				_check(float((toy.get_node("Camera") as Camera2D).get("far")) < 0.01 and absf((toy.get_node("Camera") as Camera2D).zoom.x - 0.2) < 0.03, "the view on the ship at 20%%, as the space view was: no round planet (zoom %.3f)" % (toy.get_node("Camera") as Camera2D).zoom.x)
				_check(float(toy.get("_veil")) > 0.8, "out of the dark")
				_check(Vector2.from_angle(st.heading).dot(st.pos.normalized()) < -0.8, "still nose first, as it flew in: nothing turned over in the dark")
				print("smoke_up: into the disc from the north: the flight view opened %.0f px up over zone %d, nose first, coming down at %.0f px/s, %.2f fuel" % [FlightModel.altitude(def, st), int(toy.call("zone_now")), st.vel.length(), st.fuel])
			if _since == 40:
				_pair(_before, _grab(), "join_down")
				_check(float(toy.get("_veil")) < 0.01, "which has cleared")
			if _since < 120:
				return false
			_next()
		11:      # in space again; the tank run dry: TOW BACK
			var space := _space()
			if space == null:
				return false
			var s: SpaceState = space.get_node("Ship").get("state")
			if _since < 90:
				return false
			s.fuel = 0.0
			if _since < 100:
				return false
			_check((space.get("_tow") as Button).visible, "out of fuel in space: TOW BACK is offered")
			space.call("tow_back")
			_next()
		12:     # the digging world: the ship on the pad it left, empty
			var dig := _dig()
			if dig == null or not _flight().is_empty() or _since < 240:
				return false
			var drones := dig.get_node("Drones")
			if bool(drones.call("moving")):
				return false
			_check(StringName(_game.get("world")) == &"home", "towed: the world in play is home")
			_check(bool(_game.call("ship_assembled")) and (_game.get("parked") as Array).is_empty(), "the ship stands on its pad again")
			_check(is_zero_approx(_tank()), "empty (%.2f)" % _tank())
			_check(not bool(_game.get("fly_built")), "and the flight is over")
			print("smoke_up: TOW BACK from space: the digging world, the ship on its pad with %.2f fuel" % _tank())
			for f in _fails:
				printerr("smoke_up: FAIL ", f)
			print("smoke_up: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
			quit(0 if _fails.is_empty() else 1)
			return true
	return false


## Space has opened after a climb.
func _arrived() -> bool:
	var space := _space()
	var ship := space.get_node("Ship")
	var s: SpaceState = ship.get("state")
	var field: SpaceField = space.get("field")
	var disc: SpaceField.Disc = field.discs[int(space.call("disc_of", &"home"))]
	var off := s.pos / TILE - disc.mid
	_trips += 1
	if _trips == 1:
		_fuel_arrived = s.fuel
		_shot_in = 40
		_check(StringName(_game.get("world")) == &"space" and bool(space.get("joined")), "up and away: space opens, in the ship that was flown")
		_check(off.length() > disc.radius + disc.air and off.length() < disc.radius + disc.air + 40.0, "beside home's disc, clear of its air (%.0f tiles from its middle)" % off.length())
		_check(absf(angle_difference(off.angle(), -PI / 2.0)) < 0.35, "on its north side: it left over home's zone, which is the top of the round planet (%.0f degrees off north)" % rad_to_deg(angle_difference(off.angle(), -PI / 2.0)))
		_check(s.vel.dot(off) > 0.0, "going outward")
		_check(absf(s.fuel - _fuel_up) < 0.2 and is_equal_approx(s.fuel, _tank()), "with the fuel it had (%.2f; %.2f at the change)" % [s.fuel, _fuel_up])
		_check(not (space.get("_pick") as Button).visible and not (space.get_node("SceneSwitch") as CanvasLayer).visible, "SHIP and BACK TO DIGGING are put away: this is the ship, and its ways home are down or a tow")
		_check(float(space.get("_veil")) > 0.8 and absf((space.get_node("Camera") as Camera2D).zoom.x - 0.2) < 0.03, "out of the dark, the view on the ship at 20%%, as the flight view was (zoom %.3f)" % (space.get_node("Camera") as Camera2D).zoom.x)
		print("smoke_up: up from home's pad: space opened after %d ticks of flight, the ship %.0f tiles from the disc's middle, %.0f degrees off north, going out at %.0f px/s, %.2f fuel" % [
			_since, off.length(), rad_to_deg(angle_difference(off.angle(), -PI / 2.0)), s.vel.length(), s.fuel])
		_step = 3
	else:
		_step = 11
	_since = 0
	return false


## The flight view has opened after going down.
func _down() -> bool:
	if _toy() == null:
		return false
	_step = 9
	_since = 0
	return false
