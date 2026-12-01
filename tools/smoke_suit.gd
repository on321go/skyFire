extends SceneTree
## Smoke test of the suit where nothing falls (tech spec M6 step 9), run by
## tools/check.sh, saves on, in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_suit.gd -- --save
## A game on home; the SPACE button; the test ship set down beside a rock of THE BELT.
## Out of it by the stand-in for EXIT (space.gd suit_out): he hangs where he is; flies
## right, down, left and up at the jetpack's speed and stops when the stick is let go,
## ending where he began; is stopped by a rock's face and never in it (and the beam is
## held on it: what it cuts is printed, not judged: digging is step 10). What is thrown out
## beside him slows to rest, stays, and comes to him when he is near. He shoves a small
## loose rock off, takes a bit into his pack, and is thrown back by a big one. With no energy
## left on the far side of the rock the drones carry him back to the hatch through it.
## The hatch charges him and takes his pack (step 10). Aboard from beside the hull and out
## again with what he carries; and BACK TO DIGGING with him out: home has what he took,
## and what was left lying in space is kept with that world.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_suit"
const TILE := float(WorldCoords.TILE_PX)
const PUSH := 45                  # ticks the stick is held each way
const REST := 30                  # and let go
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var _game: Node
var _save: Node
var _scene: Node
var _tick := 0
var _phase := 0
var _since := 0
var _fails: Array[String] = []
var _field: SpaceField
var _ship: Node2D
var _man: CharacterBody2D
var _inp: PlayerInput
var _pack: Pack
var _things: LooseField
var _pickups: Node
var _rock: SpaceField.Body
var _face := Vector2.ZERO         # px: just west of the rock's west face, on its middle row
var _began := Vector2.ZERO
var _energy_was := 0.0
var _inside := 0
var _dropped: Array = []          # the pickups thrown out, and where from
var _from: Array[Vector2] = []
var _lay: Array[Vector2] = []
var _ore_was := 0
var _ice_was := 0
var _lying_was := 0
var _edits_was := 0
var _face2 := 0.0
var _small: LooseField.Thing
var _big: LooseField.Thing
var _bit: LooseField.Thing
var _small_fastest := 0.0
var _big_first := 0.0
var _thrown_back := 0.0
var _struck_at := 0
var _far := Vector2.ZERO
var _haul_ticks := 0
var _haul_inside := 0
var _came := 0
var _carried_from := Vector2.ZERO
var _left_lying := 0
var _ore_home := 0


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _solid(px: Vector2) -> bool:
	return bool(_game.call("is_solid", WorldCoords.px_to_cell(px)))


func _energy() -> float:
	return float(_man.get("energy"))


## True if a ball of `r` tiles can fly from `a` to `b` (tiles) with nothing fixed in its way.
func _clear_way(a: Vector2, b: Vector2, r: int) -> bool:
	var steps := ceili(a.distance_to(b) / 2.0)
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		for dy in range(-r, r + 1, 2):
			for dx in range(-r, r + 1, 2):
				if _field.index_at(Vector2i((p + Vector2(dx, dy)).floor())) >= 0:
					return false
	return true


## Out of the ship, with the smoke's hands on his stick.
func _out() -> bool:
	if not bool(_scene.call("suit_out")):
		return false
	_man = _scene.get("suit")
	(_scene.get("_suit_input") as Node).set("input", null)
	_inp = _man.get("input")
	_pack = _man.get("pack")
	return true


func _physics_process(_delta: float) -> bool:
	_tick += 1
	_since += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_suit: run with -- --save")
			quit(1)
			return true
		_save.call("delete_slot", 0)
		_save.call("open_slot", 0, 7)
		_scene = (load("res://surface/surface.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		current_scene = _scene
		_since = 0
		return false
	if _phase == 0 and _since == 90:                 # home: through the door
		_scene.get_node("SpaceSwitch").call("_on_pressed")
		_scene = null
		_phase = 1
		return false
	if _phase == 1:                                  # the scene of space; the ship beside a rock
		if current_scene != null and current_scene.name == &"Space" and current_scene.get("field") != null and _scene == null:
			_scene = current_scene
			_since = 0
		if _scene == null:
			_check(_since < 600, "the space scene opened")
			return _since >= 600 and _finish()
		if _since < 60:
			return false
		_field = _scene.get("field")
		_ship = _scene.get_node("Ship")
		_pickups = _scene.get_node("Pickups")
		_things = _scene.get_node("Loose").get("things")
		(_scene.get("_input_source") as Node).set("enabled", false)
		_check(float((_game.get("planet") as PlanetDef).gravity) == 0.0, "space has no gravity")
		_check(_scene.get("suit") == null and (_game.get("players") as Array).is_empty(), "nobody is out of the ship")
		var belt := _field.def.zone_at(1, 0)
		for b in _field.bodies:
			if b.zone == belt and b.kind == SpaceField.Kind.ROCK and b.reach >= 8.0 and b.reach <= 16.0 \
					and _clear_way(b.mid + Vector2(-(b.reach + 40.0), 0.0), b.mid + Vector2(-(b.reach + 7.0), 0.0), 8):
				_rock = b
				break
		_check(_rock != null, "a rock with clear space to its west")
		if _rock == null:
			return _finish()
		# its west face on its middle row
		var x := floori(_rock.mid.x - _rock.reach - 6.0)
		var row := floori(_rock.mid.y)
		while not bool(_game.call("is_solid", Vector2i(x, row))) and x < _rock.mid.x:
			x += 1
		_face = Vector2(x * TILE, (row + 0.5) * TILE)
		# nothing of the seed's loose things about, so that what happens here is this test's own doing
		var here := _rock.mid * TILE
		_things.items = _things.items.filter(func(it: LooseField.Thing) -> bool: return it.pos.distance_to(here) > 2400.0)
		_ship.call("put", _face + Vector2(-26.0 * TILE, 0.0))
		(_ship.get("state") as SpaceState).vel = Vector2(60.0, 0.0)
		_check(not bool(_scene.call("suit_out")), "nobody gets out of a ship that is moving")
		_ship.call("put", _face + Vector2(-26.0 * TILE, 0.0))
		_phase = 2
		_since = 0
		return false
	if _phase == 2:                                  # out: he hangs where he is
		if _since == 30:
			_check(_out(), "at rest: out of the ship")
			if _man == null:
				return _finish()
			var half: Vector2 = _ship.get("half")
			var off := _man.position - _ship.position
			_check(absf(absf(off.x) - (half.x + 12.0 + 10.0)) < 1.0 and absf(off.y) < 1.0, "he floats at the hatch, beside the hull (%s from its middle; the hull is %.0f px across)" % [off, half.x * 2.0])
			_check(not _solid(_man.position), "in open space")
			_check((_game.get("players") as Array).size() == 1 and bool(_save.get("hold")), "he is the game's player, and nothing is saved while he is out of the test ship")
			_check(bool(_man.get("weightless")), "he knows nothing falls here")
			_check(is_equal_approx(_energy(), float((_man.get("stats") as SuitStats).energy_max)), "with a full suit")
			_check(not bool(_scene.call("suit_out")), "(there is one of him)")
			_began = _man.position
			_ore_was = _pack.resource(&"ore")
			return false
		if _since < 30 + 90:
			return false
		_check(_man.position == _began and _man.velocity == Vector2.ZERO, "left alone for a second and a half he has not moved: nothing falls (%s)" % (_man.position - _began))
		_check(not bool(_man.get("jetting")), "and the jetpack is off")
		print("smoke_suit: out of the test ship beside a rock of %.0f tiles in THE BELT: he hangs at the hatch, %.0f px from the hull's middle; energy %.0f" % [_rock.reach * 2.0, (_man.position - _ship.position).length(), _energy()])
		_man.position += Vector2(0.0, -30.0 * TILE)      # well away from the ship, whose hatch charges the suit (step 10)
		_began = _man.position
		_phase = 3
		_since = -30
		return false
	if _phase == 3:                                  # each way in turn, the stick held and let go
		if _since <= 0:
			_energy_was = _energy()
			return false
		var leg := (_since - 1) / (PUSH + REST)
		var into := (_since - 1) % (PUSH + REST)
		if leg < WAYS.size():
			_inp.move = WAYS[leg] if into < PUSH else Vector2.ZERO
			if into == PUSH - 1:
				pass
			elif into == PUSH:                       # (the tick after the last push: what the push made of him)
				var top := float((_man.get("stats") as SuitStats).jet_fly_speed)
				_check(_man.velocity.distance_to(WAYS[leg] * top) < top * 0.03, "the stick held %s: flying that way at the jetpack's speed (%s, of %.0f)" % [WAYS[leg], _man.velocity.round(), top])
				_check(_energy() < _energy_was, "the jetpack drains the suit while it pushes (%.1f, was %.1f)" % [_energy(), _energy_was])
				_energy_was = _energy()
			elif into == PUSH + REST - 1:
				_check(_man.velocity == Vector2.ZERO, "let go: at rest in half a second")
				_check(_energy() >= _energy_was and _energy() < _energy_was + 2.0, "and nothing is drained while he hangs there (nor is he charged, this far from the hatch)")
				_energy_was = _energy()
			return false
		var off := _man.position.distance_to(_began)
		_check(off < 2.0, "right, down, left and up for the same time each: back where he began (%.2f px off)" % off)
		var cam := _scene.get_node("Camera") as Camera2D
		_check(cam.zoom.x > 0.9 and cam.position.distance_to(_man.position) < 2.0, "the view has closed in on him (zoom %.0f%%)" % (cam.zoom.x * 100.0))
		print("smoke_suit: right, down, left, up: each at %.0f px/s within %d ticks, at rest %d ticks after the stick is let go; back %.2f px from where he began; energy %.0f; the view at %.0f%%" % [
			float((_man.get("stats") as SuitStats).jet_fly_speed), PUSH, REST, off, _energy(), cam.zoom.x * 100.0])
		_man.position = _face + Vector2(-3.0 * TILE, 0.0)
		_man.velocity = Vector2.ZERO
		_phase = 4
		_since = 0
		_inside = 0
		return false
	if _phase == 4:                                  # into the rock's face
		_inp.move = Vector2.RIGHT if _since > 45 and _since <= 135 else Vector2.ZERO
		if _since == 45:
			_check(not bool(_man.get("frozen")), "the rock beside him is drawn and solid")
		if _solid(_man.position):
			_inside += 1
		if _since < 150:
			return false
		_check(_inside == 0, "flown at the rock he is never in a tile")
		_check(absf(_man.position.x + 5.0 - _face.x) < 1.5, "he is stopped at its face (his side %.1f px from it)" % (_face.x - _man.position.x - 5.0))
		_check(_man.velocity.length() < 1.0, "and hangs there")
		print("smoke_suit: flown at the rock: stopped %.1f px from its face, never in a tile" % (_face.x - _man.position.x - 5.0))
		_edits_was = (_game.get("edits") as WorldEdits).edit_count()
		_phase = 45
		_since = 0
		return false
	if _phase == 45:                                 # the beam held on the rock (digging in space is step 10's to check: here only that it runs, and what it did)
		_inp.aim = Vector2.RIGHT if _since <= 150 else Vector2.ZERO
		if _since < 200:
			return false
		var cut := (_game.get("edits") as WorldEdits).edit_count() - _edits_was
		print("smoke_suit: the beam held on the rock's face for 2.5 s: %d tile(s) cut, %d thing(s) thrown out of them or in his pack; energy %.0f" % [cut,
			(_pickups.get("list") as Array).size() + _pack.resource(&"ore") + _pack.resource(&"ice") + _pack.resource(&"crystal") - _ore_was, _energy()])
		# he goes off out of reach; five things are thrown out west of the rock, and one thrown hard at its face
		_man.position = Vector2((_rock.mid.x - _rock.reach - 6.0) * TILE, _face.y - 6.0 * TILE)
		_man.velocity = Vector2.ZERO
		for i in 5:
			var at := Vector2((_rock.mid.x - _rock.reach - 5.0 - 0.5 * i) * TILE, _face.y + (i - 2) * 1.5 * TILE)
			var thrown := _pickups.call("drop_resource", &"ore", 1, at) as RefCounted
			thrown.set("vel", Vector2.from_angle(1.3 * i) * 50.0)        # each its own way (the game rolls it: fixed here, so every run is the same)
			_dropped.append(thrown)
			_from.append(at)
		var x2 := floori(_rock.mid.x - _rock.reach - 6.0)        # the rock's face three rows under the one the beam cut into
		var row2 := floori(_rock.mid.y) + 3
		while not bool(_game.call("is_solid", Vector2i(x2, row2))) and x2 < _rock.mid.x:
			x2 += 1
		_face2 = x2 * TILE
		var hard := _pickups.call("drop_resource", &"ice", 1, Vector2(_face2 - 2.5 * TILE, (row2 + 0.5) * TILE)) as RefCounted
		hard.set("vel", Vector2(150.0, 0.0))
		_dropped.append(hard)
		_from.append(hard.get("pos"))
		_lying_was = (_pickups.get("list") as Array).size() - 6
		_ore_was = _pack.resource(&"ore")
		_ice_was = _pack.resource(&"ice")
		_phase = 5
		_since = 0
		_inside = 0
		return false
	if _phase == 5:                                  # what is thrown out comes to rest, and stays
		for p: RefCounted in _dropped:
			if _solid(p.get("pos")):
				_inside += 1
		if _since == 120:
			for i in _dropped.size():
				var p := _dropped[i] as RefCounted
				var went := (p.get("pos") as Vector2).distance_to(_from[i])
				_check(bool(p.get("resting")) and p.get("vel") == Vector2.ZERO, "two seconds on, a thing thrown out is at rest (%d)" % i)
				_check(went < (3.0 if i == 5 else 1.5) * TILE and went > 2.0, "not far from where it was thrown out (%d: %.0f px)" % [i, went])
				_lay.append(p.get("pos"))
			return false
		if _since < 240:
			return false
		for i in _dropped.size():
			_check((_dropped[i] as RefCounted).get("pos") == _lay[i], "and two seconds later it has not moved (%d)" % i)
		_check(_inside == 0, "none of them was ever in a tile")
		_check((_dropped[5] as RefCounted).get("pos").x < _face2, "the one thrown at the rock came off it")
		_check(_pack.resource(&"ore") == _ore_was and (_pickups.get("list") as Array).size() == _lying_was + 6, "out of his reach they are left alone")
		var furthest := 0.0
		for i in _dropped.size():
			furthest = maxf(furthest, _lay[i].distance_to(_from[i]))
		print("smoke_suit: six things thrown out where nothing falls: all at rest within 2 s, the furthest %.0f px from where it began, none in a tile, none moved in the 2 s after" % furthest)
		_phase = 6
		_since = 0
		return false
	if _phase == 6:                                  # he goes to them: they come to him
		_inp.move = Vector2.DOWN if _since <= 95 else Vector2.ZERO      # down through the middle of them
		if _since < 170:
			return false
		var got := _pack.resource(&"ore") - _ore_was
		var left := (_pickups.get("list") as Array).size()
		_check(got >= 3, "flying down past them, what lay within his reach came to him (%d ore)" % got)
		var iced := _pack.resource(&"ice") - _ice_was
		_check(got + iced + left == 6 + _lying_was, "and every one is in his pack or still lying there (%d taken, %d lying)" % [got + iced, left])
		print("smoke_suit: flown past them: %d ore in the pack, %d still lying" % [got, left])
		# loose things in his way, on the rock's middle row: a small rock, a bit of ore, a big rock
		# (well clear of the ship: it scoops up what comes within reach of its hull)
		_man.position = _face + Vector2(-4.0 * TILE, 0.0)
		_man.velocity = Vector2.ZERO
		_small = _things.add(LooseField.Kind.ROCK, _man.position + Vector2(-50.0, -9.0), 6.0)      # off his line: struck, it flies off to one side and not into the big one
		_bit = _things.add(LooseField.Kind.ORE, _man.position + Vector2(-100.0, 3.0), LooseField.BIT_PX)
		_big = _things.add(LooseField.Kind.ROCK, _man.position + Vector2(-190.0, 0.0), 30.0)
		_ore_was = _pack.resource(&"ore")
		_began = _man.position
		_phase = 7
		_since = 0
		return false
	if _phase == 7:                                  # among the loose things
		if _big_first == 0.0 and _big.vel != Vector2.ZERO:       # the tick he struck the big one
			_big_first = _big.vel.length()
			_thrown_back = _man.velocity.x
			_struck_at = _since
		_inp.move = Vector2.LEFT if _struck_at == 0 else Vector2.ZERO
		_small_fastest = maxf(_small_fastest, _small.vel.length())
		if _since < 300 and (_struck_at == 0 or _since < _struck_at + 40):
			return false
		_check(_small_fastest > 100.0 and _small.pos.distance_to(_began) > 100.0, "the small rock in his way was sent flying (%.0f px/s at its fastest)" % _small_fastest)
		_check(_pack.resource(&"ore") == _ore_was + 1 and not _things.items.has(_bit), "the bit of ore he floated into is in his pack")
		var gap := _man.position.distance_to(_big.pos) - 30.0 - 8.0
		_check(_struck_at > 0 and _man.position.x > _big.pos.x and gap > -0.5, "he struck the big rock and is outside it (%.1f px clear)" % gap)
		_check(_thrown_back > 0.0 and _big_first < 45.0, "it threw him back (%.0f px/s) and moved off slowly (%.0f px/s)" % [_thrown_back, _big_first])
		print("smoke_suit: among loose things: a rock of 6 px sent off at %.0f px/s, a bit of ore into the pack; a rock of 30 px threw him back at %.0f px/s and moved off at %.0f" % [_small_fastest, _thrown_back, _big_first])
		_things.items.erase(_small)
		_things.items.erase(_big)
		# to the far side of the rock of tiles, and the suit runs dry
		var x := ceili(_rock.mid.x + _rock.reach) + 3
		var row := floori(_rock.mid.y)
		while _field.index_at(Vector2i(x, row)) >= 0 or _field.index_at(Vector2i(x + 1, row)) >= 0 or _field.index_at(Vector2i(x - 1, row)) >= 0:
			x += 2
		_far = Vector2((x + 0.5) * TILE, (row + 0.5) * TILE)
		_man.position = _far
		_man.velocity = Vector2.ZERO
		_inp.move = Vector2.ZERO
		_phase = 8
		_since = 0
		_inside = 0
		return false
	if _phase == 8:                                  # no energy left: the drones bring him back
		var haul: Weightless.Haul = _man.get("haul")
		var hatch: Vector2 = _man.get("hatch")
		if _since == 20:
			_check(not _solid(_man.position) and not haul.active(), "on the far side of the rock, the ship out of sight behind it (%.0f px away)" % _man.position.distance_to(hatch))
			_inp.move = Vector2.RIGHT
			_man.call("set_energy", 0.3)             # a breath left: he pushes on, and it is gone
			return false
		if _since < 20:
			return false
		if not haul.active() and _came == 0 and _haul_ticks == 0:
			_check(_since < 40, "the suit ran dry and the drones set out")
			if _since >= 40:
				return _finish()
			return false
		_inp.move = Vector2.RIGHT                    # he pushes the stick all the while: it does nothing
		if haul.state == Weightless.Haul.COMING:
			_came += 1
			_carried_from = _man.position
			return false
		if haul.active():
			_haul_ticks += 1
			if _haul_ticks == 1:
				_check(_carried_from.distance_to(_far) < 2.0 * TILE, "he waited where he ran dry (%.0f px on)" % _carried_from.distance_to(_far))
				_check(not bool(_scene.call("suit_in")), "(the stand-in for BOARD does nothing while they have him)")
			if _solid(_man.position):
				_haul_inside += 1
			_check(_haul_ticks < 3600, "the haul ends")
			return _haul_ticks >= 3600 and _finish()
		_haul_ticks += 1
		_inp.move = Vector2.ZERO
		_check(_man.position.distance_to(hatch) < 1.5 and _man.velocity == Vector2.ZERO, "set down at rest at the hatch (%.2f px off)" % _man.position.distance_to(hatch))
		_check(not _solid(_man.position), "in open space")
		_check(_haul_inside > 0, "carried straight through the rock that lay between (%d ticks inside it)" % _haul_inside)
		var far := _carried_from.distance_to(hatch)
		_check(_haul_ticks / 60.0 < far / 300.0 + 1.5, "at the drones' speed (%.1f s for %.0f px)" % [_haul_ticks / 60.0, far])
		print("smoke_suit: out of energy %.0f px from the hatch behind the rock, the stick held all the while: the drones out in %.1f s, back in %.1f s, %d ticks of it through the rock; set down %.2f px from the hatch" % [
			far, _came / 60.0, _haul_ticks / 60.0, _haul_inside, _man.position.distance_to(hatch)])
		_phase = 9
		_since = 0
		return false
	if _phase == 9:                                  # at the hatch with nothing: left alone. Then in, out, in
		var haul: Weightless.Haul = _man.get("haul") if _man != null else null
		if _since == 1:
			_ore_home = _pack.resource(&"ore")       # what he carried when he was set down
			return false
		if _since == 150:
			_check(not haul.active(), "at the hatch he is left where he is")
			_check(_energy() > 300.0, "and the hatch charges his suit (%.0f, 2.5 s on)" % _energy())
			_check(_pack.resource(&"ore") == 0 and int((_game.get("stored") as Dictionary).get(&"ore", 0)) >= _ore_home, "and has taken his pack aboard (%d ore in the ship's store)" % int((_game.get("stored") as Dictionary).get(&"ore", 0)))
			_ore_home = int((_game.get("stored") as Dictionary).get(&"ore", 0))
			_man.position += Vector2(0.0, -30.0 * TILE)          # away from the hatch: a bit of ore taken there stays in his pack
			_things.add(LooseField.Kind.ORE, _man.position + Vector2(10.0, 0.0), LooseField.BIT_PX)
			return false
		if _since == 160:
			_check(_pack.resource(&"ore") == 1, "a bit taken away from the ship is in his pack")
			_check(not bool(_scene.call("suit_in")), "from there, there is no going aboard")
			_man.position = _ship.position + Vector2(-signf((_man.get("hatch") as Vector2).x - _ship.position.x) * ((_ship.get("half") as Vector2).x + 30.0), 0.0)     # beside the hull on its other side, out of the hatch's reach
			return false
		if _since == 170:
			_check(_pack.resource(&"ore") == 1 and bool(_scene.call("suit_in")), "beside the hull: BOARD")
			_check(_scene.get("suit") == null and (_game.get("players") as Array).is_empty() and not bool(_save.get("hold")), "nobody is out, and the game may be saved again")
			var kept := _save.call("player_state", 0) as Dictionary
			_check(kept.get("pack") is Dictionary and int((kept["pack"] as Dictionary).get("resources", {}).get("ore", -1)) == 1 and not kept.has("x"), "what he carries is kept, and no place (%s)" % kept.get("pack"))
			return false
		if _since == 180:
			_check(_out(), "and out again")
			_man.position = _ship.position + Vector2(-signf((_man.get("hatch") as Vector2).x - _ship.position.x) * ((_ship.get("half") as Vector2).x + 30.0), 0.0)
			_check(_pack.resource(&"ore") == 1, "with what he carried (%d ore)" % _pack.resource(&"ore"))
			_check(is_equal_approx(_energy(), float((_man.get("stats") as SuitStats).energy_max)), "and a full suit")
			_pickups.call("drop_resource", &"crystal", 2, _far)      # something left lying, far from him
			return false
		if _since < 200:
			return false
		_left_lying = (_pickups.get("list") as Array).size()
		_scene.get_node("SceneSwitch").call("_on_pressed")       # BACK TO DIGGING with him still out
		_scene = null
		_man = null
		_phase = 10
		_since = 0
		return false
	if _phase == 10:                                 # home
		if current_scene != null and current_scene.name != &"Space" and current_scene.get_node_or_null("Astronaut") != null and _scene == null:
			_scene = current_scene
			_since = 0
		if _scene == null:
			_check(_since < 600, "the digging scene opened again")
			return _since >= 600 and _finish()
		if _since < 90:
			return false
		var man := _scene.get_node("Astronaut")
		_check(StringName(_game.get("world")) == &"home" and (_game.get("players") as Array).size() == 1 and not bool(_save.get("hold")), "home: one astronaut, and the game is saved as ever")
		_check(not bool(man.get("weightless")), "who has his weight again")
		var at_home := (man.get("pack") as Pack).resource(&"ore") + int((_game.get("stored") as Dictionary).get(&"ore", 0))
		_check(at_home == _ore_home + 1, "what he took in space is the game's at home: in the ship's store and his pack (%d ore)" % at_home)
		var space: WorldState = (_game.call("other_worlds") as Dictionary).get(&"space")
		_check(space != null and _left_lying >= 1 and space.ground.size() == _left_lying, "and what he left lying in space is kept with that world (%d lying, %d left)" % [space.ground.size() if space != null else -1, _left_lying])
		_save.call("save_now")
		var meta: Dictionary = SaveIO.read_meta("%s/slot_0" % ROOT)
		_check(String(meta.get("world", "")) == "home", "the save is a game on home")
		print("smoke_suit: in, out and BACK TO DIGGING with him out: %d ore in the ship's store, with his pack unloaded at home's ship; %d pickup(s) left lying in space kept with that world; the save is a game on %s" % [_ore_home, _left_lying, meta.get("world")])
		return _finish()
	return false


func _finish() -> bool:
	for f in _fails:
		printerr("smoke_suit: FAIL ", f)
	print("smoke_suit: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)
	return true
