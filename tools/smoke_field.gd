extends SceneTree
## Smoke test of the space scene (tech spec M6 step 4), run by tools/check.sh, saves on,
## in a folder of its own:
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_field.gd -- --save
## A game on home; the SPACE button (the real way in: Save.go_to_world, a real change of
## scene); the ship beside home. Then THE BELT's band flown end to end with the stick held
## flat out: the longest tick and how many chunks were alive are printed, and the ship's
## middle is never in a solid tile. Every live chunk's drawn cells are compared with the
## world, and no chunk of empty space is alive. A rock rammed; the barrier; WIDE; loose
## things (step 7: a loose rock rammed into a rock of tiles, its pieces flying on and
## breaking, a bit of what it drops taken, a canister taken, and what is gone kept by the
## save); and BACK TO DIGGING: home as it was left.
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const ROOT := "user://smoke_field"
const TILE := float(WorldCoords.TILE_PX)

var _game: Node
var _save: Node
var _scene: Node
var _tick := 0
var _phase := 0
var _since := 0
var _fails: Array[String] = []
var _at_home := Vector2.ZERO
var _home_gen := ""
var _home_edits := 0
var _field: SpaceField
var _ship: Node2D
var _inp: SpaceInput
var _dir := Vector2.RIGHT
var _goal := Vector2.ZERO
var _last_usec := 0
var _steer_usec := 0
var _worst_ms := 0.0
var _sum_ms := 0.0
var _ticks_flown := 0
var _inside := 0
var _fastest := 0.0
var _most_pending := 0
var _rock: SpaceField.Body
var _live_far := 0
var _west_most := INF
var _things: LooseField
var _lump: LooseField.Thing
var _most_pieces := 0
var _flew_on := 0.0
var _in_tiles := 0
var _can_id := -1
var _gone_was := 0
var _fuel_was := 0.0


func _initialize() -> void:
	_game = root.get_node("Game")
	_save = root.get_node("Save")
	_save.set("root", ROOT)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails.append(what)


func _state() -> SpaceState:
	return _ship.get("state")


func _chunks() -> Node:
	return _scene.get_node("ChunkManager")


func _hold(aim: Vector2) -> void:
	_inp.has_face = false
	_inp.brake = true
	_inp.aim = aim
	_inp.throttle = 1.0 if aim != Vector2.ZERO else 0.0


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


## Every live chunk: each of its cells is drawn if and only if the world has a tile
## there. Returns [cells wrong, chunks alive that the generator calls empty space, chunks
## looked at, chunks with no tile in them (a lumpy rock's reach, or only its apron)].
func _compare() -> Array:
	var wrong := 0
	var bare := 0
	var tileless := 0
	var live: Dictionary = _chunks().get("_live")
	for coord: Vector2i in live:
		var chunk := live[coord] as TileMapLayer
		var any := false
		for ly in WorldCoords.CHUNK_TILES:
			for lx in WorldCoords.CHUNK_TILES:
				var solid := int(_game.call("tile", WorldCoords.chunk_local_to_cell(coord, Vector2i(lx, ly)))) != WorldGen.Tile.AIR
				any = any or solid
				if (chunk.get_cell_source_id(Vector2i(lx, ly)) >= 0) != solid:
					wrong += 1
		if not any:
			tileless += 1
		if WorldGen.is_empty_space(_game.get("planet") as PlanetDef, int(_game.get("world_seed")), coord):
			bare += 1
	return [wrong, bare, live.size(), tileless]


func _physics_process(_delta: float) -> bool:
	_tick += 1
	_since += 1
	if _tick == 1:
		if not bool(_game.get("saves_enabled")):
			printerr("smoke_field: run with -- --save")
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
		var planet := _game.get("planet") as PlanetDef
		_home_gen = WorldGen.fingerprint(planet, int(_game.get("world_seed")))
		_at_home = (_scene.get_node("Astronaut") as Node2D).position
		_home_edits = (_game.get("edits") as WorldEdits).edit_count()
		_scene.get_node("SpaceSwitch").call("_on_pressed")
		_scene = null
		_phase = 1
		return false
	if _phase == 1:                                  # wait for the scene of space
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
		_inp = _ship.get("input")
		(_scene.get("_input_source") as Node).set("enabled", false)
		var planet := _game.get("planet") as PlanetDef
		_check(StringName(_game.get("world")) == &"space" and planet.space != null, "through the door the world in play is space")
		_check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "the scene is drawn at the screen's own resolution")
		var home: SpaceField.Disc = _field.discs[0]
		for d in _field.discs:
			if d.planet == &"home":
				home = d
		var from_home := (_state().pos / TILE).distance_to(home.mid)
		_check(home.planet == &"home" and from_home > home.keep and from_home < home.keep + 40.0 and _state().pos.y < home.mid.y * TILE, "the ship begins north of home, just clear of it (%.0f tiles from its middle)" % from_home)
		_check(SpaceZones.title(_field.def, int(_scene.get("zone"))) == "HOME ORBIT", "in HOME ORBIT")
		_check((_game.get("edits") as WorldEdits).edit_count() == 0, "nothing is dug in space")
		_things = _scene.get_node("Loose").get("things")
		_check(_things.items.size() == _field.loose.size() + _field.canisters.size(), "the seed's loose things and canisters are all in the scene (%d of %d)" % [_things.items.size(), _field.loose.size() + _field.canisters.size()])
		_check(is_same(_things.gone, _game.get("loose_gone")), "and the list of those gone is the game's own")
		# step 5: the zone's name is crossing the screen, its own background shows, and the small map opens and shuts
		var banner := _scene.get("_banner") as Label
		_check(banner.visible and banner.text == "HOME ORBIT", "on arriving the zone's name crosses the screen (\"%s\", showing: %s)" % [banner.text, banner.visible])
		var showing: Array = (_scene.get("_backdrop") as Control).get("showing")
		_check(showing.size() == 1 and StringName(showing[0][0]) == &"home_orbit" and float(showing[0][1]) == 1.0, "and only HOME ORBIT's background shows (%s)" % [showing])
		var chart := _scene.get("_chart") as Control
		_scene.call("toggle_map")
		_check(chart.visible, "MAP opens the small map")
		_scene.call("toggle_map")
		_check(not chart.visible, "and shuts it")
		print("smoke_field: through the SPACE button: the world is space (seed %d, gen %s); the ship %.0f tiles north of home's middle; %d chunks alive" % [int(_game.get("world_seed")),
			WorldGen.fingerprint(planet, int(_game.get("world_seed"))), from_home, int(_chunks().get("live_count"))])
		# to the west end of THE BELT's band, to fly it end to end
		var belt := _field.def.zone_at(1, 0)
		var mid := SpaceZones.middle(_field.def, belt)
		_dir = Vector2.from_angle((_field.get("_bands") as Array)[belt].x)
		if _dir.x < 0.0:
			_dir = -_dir
		var half := _field.def.zone_tiles() * 0.44
		var from := mid - _dir * half
		for back in 40:                                  # a start with nothing on it
			if _field.index_at(Vector2i(from.floor())) < 0 and _clear_way(from, from + _dir * 12.0, 6):
				break
			from += _dir * 6.0
		_goal = (mid + _dir * half) * TILE
		_ship.call("put", from * TILE)
		_scene.call("next_view")                         # FAR
		_phase = 2
		_since = 0
		_last_usec = 0
		return false
	if _phase == 2:                                  # THE BELT, flat out, steering round what is in the way as a player would
		var steer_from := Time.get_ticks_usec()
		var here := _state().pos / TILE
		var aim := _dir
		var best := -INF
		for turn: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2, 1.5, -1.5, 2.0, -2.0, 2.6, -2.6, PI]:
			var way := _dir.rotated(turn)
			var clear := 0.0                             # how far that way is open, up to 60 tiles
			while clear < 60.0 and _clear_way(here + way * clear, here + way * (clear + 10.0), 9):
				clear += 10.0
			var score := clear * (0.35 + cos(turn)) - absf(turn) * 4.0 + (12.0 if way.dot(_inp.aim) > 0.9 else 0.0)      # far, forward, and not changing its mind
			if clear <= 0.0:
				score = -1000.0 - absf(turn)             # shut: only if every way is
			if score > best:
				best = score
				aim = way
		_hold(aim)
		var now := Time.get_ticks_usec()
		var steered := now - steer_from              # this script's own looking ahead: not the game's time
		if _last_usec > 0 and _since > 30:
			var ms := (now - _last_usec - _steer_usec) / 1000.0
			_worst_ms = maxf(_worst_ms, ms)
			_sum_ms += ms
			_ticks_flown += 1
		_last_usec = now
		_steer_usec = steered
		var s := _state()
		_fastest = maxf(_fastest, s.vel.length())
		_most_pending = maxi(_most_pending, int(_chunks().get("pending_count")))
		if bool(_game.call("is_solid", WorldCoords.px_to_cell(s.pos))):
			_inside += 1
		if (s.pos - _goal).dot(_dir) < 0.0 and _since < 3600:
			return false
		_check(_since < 3600, "the ship came through the belt's band (it is at %s after a minute)" % (s.pos / TILE))
		var banner := _scene.get("_banner") as Label
		_check(banner.text == "THE BELT", "in THE BELT its name was sent across (\"%s\")" % banner.text)
		var showing: Array = (_scene.get("_backdrop") as Control).get("showing")
		_check(showing.size() >= 1 and StringName(showing[0][0]) == &"belt", "and the belt's background shows (%s)" % [showing])
		_check(_inside == 0, "its middle was never in a solid tile (%d ticks)" % _inside)
		_check(_fastest > 500.0, "it reached its top speed (%.0f px/s)" % _fastest)
		_check(int(_scene.get("most_live")) > 8, "chunks were alive round it (%d at most)" % int(_scene.get("most_live")))
		print("smoke_field: THE BELT's band end to end, the stick held flat out: %d ticks (%.0f s), fastest %.0f px/s, %d knocks (hardest %.0f px/s); a tick took %.2f ms on average, the longest %.2f ms; chunks alive at most %d, waiting at most %d, the slowest to draw %.2f ms" % [
			_since, _since / 60.0, _fastest, int(_scene.get("bumps")), float(_scene.get("hardest")), _sum_ms / maxi(_ticks_flown, 1), _worst_ms,
			int(_scene.get("most_live")), _most_pending, float(_chunks().get("max_apply_ms"))])
		_hold(Vector2.ZERO)
		_phase = 3
		_since = 0
		return false
	if _phase == 3:                                  # at rest: what is drawn is what is there
		_hold(Vector2.ZERO)
		if _since < 120:
			return false
		var got := _compare()
		_check(int(got[2]) > 0, "chunks are alive at the band's end (%d)" % int(got[2]))
		_check(int(got[0]) == 0, "every cell of every live chunk is drawn if and only if the world has a tile there (%d wrong)" % int(got[0]))
		_check(int(got[1]) == 0, "no chunk of empty space is alive (%d)" % int(got[1]))
		_check(int(_chunks().get("pending_count")) == 0, "and none is still waiting")
		print("smoke_field: at rest: %d chunks alive (%d of them with no tile in them), %d cells drawn wrong, %d chunks of empty space alive" % [int(got[2]), int(got[3]), int(got[0]), int(got[1])])
		# a rock with a clear way to it from the west
		var belt := _field.def.zone_at(1, 0)
		for b in _field.bodies:
			if b.zone == belt and b.kind == SpaceField.Kind.ROCK and b.reach >= 8.0 and _clear_way(b.mid + Vector2(-(b.reach + 40.0), 0.0), b.mid + Vector2(-(b.reach + 7.0), 0.0), 6):
				_rock = b
				break
		_check(_rock != null, "a rock with a clear way to it")
		if _rock == null:
			return _finish()
		_ship.call("put", (_rock.mid + Vector2(-(_rock.reach + 40.0), 0.0)) * TILE)
		_scene.set("bumps", 0)
		_scene.set("crashes", 0)
		_scene.set("hardest", 0.0)
		_phase = 4
		_since = 0
		return false
	if _phase == 4:                                  # a rock rammed
		_hold(Vector2.RIGHT if _since < 100 else Vector2.ZERO)
		if _since < 240:
			return false
		var s := _state()
		_check(int(_scene.get("bumps")) >= 1 and float(_scene.get("hardest")) > 250.0, "flat out into a rock: a knock (%d, hardest %.0f px/s)" % [int(_scene.get("bumps")), float(_scene.get("hardest"))])
		_check(s.pos.x < _rock.mid.x * TILE and (_scene.call("_push_out", s.pos, 0.0) as Vector2).length() < 0.5, "and the ship is outside it, at rest (x %.0f, the rock's middle at %.0f)" % [s.pos.x, _rock.mid.x * TILE])
		_check(s.vel.length() < 1.0 and s.tumble <= 0.0, "stopped, and righted")
		_check(int(_scene.get("crashes")) >= 1 and s.pos.distance_to(_rock.mid * TILE) > _rock.reach * TILE + 250.0, "it was a crash: the ship was thrown well back off the rock (%.0f px from its middle)" % s.pos.distance_to(_rock.mid * TILE))
		print("smoke_field: flat out into a rock of %.0f tiles: a crash (%d knock(s), the hardest %.0f px/s); thrown back, righted, at rest %.0f px from its middle" % [_rock.reach * 2.0, int(_scene.get("bumps")), float(_scene.get("hardest")), s.pos.distance_to(_rock.mid * TILE)])
		# the barrier: the field's west edge, in the zone west of home
		var y := SpaceZones.middle(_field.def, _field.def.zone_at(0, 1)).y
		for tries in 60:
			if _clear_way(Vector2(6.0, y), Vector2(40.0, y), 6):
				break
			y += 14.0
		_ship.call("put", Vector2(520.0, y * TILE))
		_phase = 5
		_since = 0
		return false
	if _phase == 5:                                  # the barrier, then WIDE
		_hold(Vector2.LEFT if _since < 150 else Vector2.ZERO)
		if _since < 150:
			_west_most = minf(_west_most, _state().pos.x)
		if _since == 150:
			var want := _field.def.barrier_tiles * TILE + (_ship.get("half") as Vector2).y      # nose on
			_check(absf(_west_most - want) < 2.0, "the barrier stops the ship at the field's west edge (x %.1f, want %.1f)" % [_west_most, want])
			_check(int(_scene.get("crashes")) >= 2 and _state().pos.x > want + 100.0, "and flat out into it is a crash too: thrown back (to x %.0f)" % _state().pos.x)
			print("smoke_field: the barrier stopped the ship at x %.0f and threw it back to x %.0f" % [_west_most, _state().pos.x])
			var mid := SpaceZones.middle(_field.def, _field.def.zone_at(1, 0))
			for tries in 60:                             # the nearest free spot east of the zone's middle
				if _field.index_at(Vector2i(mid.floor())) < 0 and _clear_way(mid, mid + Vector2(8.0, 0.0), 8):
					break
				mid.x += 10.0
			_ship.call("put", mid * TILE)
		if _since == 330:
			_live_far = int(_chunks().get("live_count"))
			_scene.call("next_view")                     # WIDE
		if _since < 700:
			return false
		var zoom := (_scene.get_node("Camera") as Camera2D).zoom.x
		var got := _compare()
		_check(absf(zoom - 0.1) < 0.005, "WIDE: the view is at 10%% (%.3f)" % zoom)
		_check(int(got[2]) > _live_far and int(got[0]) == 0 and int(got[1]) == 0, "and more chunks are alive, all of them right (%d, were %d; %d wrong; %d empty)" % [int(got[2]), _live_far, int(got[0]), int(got[1])])
		print("smoke_field: WIDE in the middle of THE BELT: %d chunks alive (%d at FAR; %d with no tile in them), %d cells wrong" % [int(got[2]), _live_far, int(got[3]), int(got[0])])
		# loose things: every one of the seed's is there; then one put by hand between the ship and the rock of tiles
		# (the flight through the belt has already knocked some about, broken some and scooped up bits: that count starts again here)
		print("smoke_field: so far, only by flying about: %d loose things broken or chipped, %d of the seed's gone, scooped up %s" % [int(_scene.get_node("Loose").get("broken")), _things.gone.size(), _scene.get("scooped")])
		_gone_was = _things.gone.size()
		(_scene.get("scooped") as Dictionary).clear()
		_scene.get_node("Loose").set("broken", 0)
		var west := (_rock.mid + Vector2(-(_rock.reach + 34.0), 0.0)) * TILE
		_things.items = _things.items.filter(func(it: LooseField.Thing) -> bool: return it.id != -1)      # the pieces and bits left by the flight so far: swept up
		_things.items = _things.items.filter(func(it: LooseField.Thing) -> bool: return it.pos.distance_to(west) > 3000.0)      # and nothing of the seed's near: what breaks here is this rock
		_lump = _things.add(LooseField.Kind.ROCK, west, 36.0)
		_ship.call("put", west + Vector2(-34.0 * TILE, 0.0))
		_scene.set("crashes", 0)
		_phase = 7
		_since = 0
		return false
	if _phase == 7:                                  # a loose rock rammed into the rock of tiles; what it drops taken
		var s := _state()
		var loose := _scene.get_node("Loose")
		var pieces := 0
		var bit: LooseField.Thing
		var lump: LooseField.Thing
		for it in _things.items:
			if it.id != -1 or it.pos.distance_to(s.pos) > 4000.0:
				continue
			pieces += 1
			_flew_on = maxf(_flew_on, it.vel.x)
			if SpaceBump.push_out(it.pos, maxf(it.radius - 1.0, 1.0), func(c: Vector2i) -> bool: return bool(_game.call("is_solid", c)), Vector2(_field.size) * TILE, 0.0) != Vector2.ZERO:
				_in_tiles += 1
			if LooseField.RESOURCE.has(it.kind) and (bit == null or it.pos.distance_squared_to(s.pos) < bit.pos.distance_squared_to(s.pos)):
				bit = it
			if it.breakable() and (lump == null or it.pos.distance_squared_to(s.pos) < lump.pos.distance_squared_to(s.pos)):
				lump = it
		_most_pieces = maxi(_most_pieces, pieces)
		var got_some := not (_scene.get("scooped") as Dictionary).is_empty()
		if not got_some and _since < 3000:
			# after what is nearest: a bit to take, slowly; with none yet, the nearest piece, flat out
			_inp.has_face = false
			_inp.brake = true
			var to := (bit.pos if bit != null else (lump.pos if lump != null else s.pos)) - s.pos
			_inp.aim = to.normalized() if to.length() > 1.0 else Vector2.ZERO
			_inp.throttle = 0.0 if _inp.aim == Vector2.ZERO else (1.0 if bit == null else (0.35 if s.vel.length() < 160.0 else 0.0))
			return false
		_hold(Vector2.ZERO)
		var scooped: Dictionary = _scene.get("scooped")
		_check(not _things.items.has(_lump), "flat out into a loose rock: it is broken")
		_check(int(loose.get("broken")) >= 2, "it, and pieces of it after it (%d blows that broke or chipped)" % int(loose.get("broken")))
		_check(_most_pieces >= 3, "its pieces were about (%d at most)" % _most_pieces)
		_check(_flew_on > 200.0, "and flew on the way the blow went (%.0f px/s at the fastest)" % _flew_on)
		_check(_in_tiles == 0, "no piece was ever inside a tile (%d piece-ticks)" % _in_tiles)
		_check(got_some, "a bit of what it dropped was taken (%s) within %d ticks" % [scooped, _since])
		_check((_game.get("stored") as Dictionary).is_empty(), "the free test ship takes it for the HUD's count only: nothing goes into the game's store")
		_check(_things.gone.size() == _gone_was, "and none of it was the seed's: no more are counted gone")
		print("smoke_field: a loose rock of 72 px rammed toward a rock of tiles: %d blows broke or chipped, %d pieces at most, the fastest at %.0f px/s, none ever in a tile; taken after %.1f s: %s; %d crash(es) on the way" % [
			int(loose.get("broken")), _most_pieces, _flew_on, _since / 60.0, scooped, int(_scene.get("crashes"))])
		# a canister of the seed's: the tank half full, the ship beside it
		for it in _things.items:
			if it.kind == LooseField.Kind.CANISTER and it.id >= LooseField.CANISTER_ID and _clear_way(it.pos / TILE + Vector2(-30.0, 0.0), it.pos / TILE, 8):
				_can_id = it.id
				_ship.call("put", it.pos + Vector2(-400.0, 0.0))
				break
		_check(_can_id >= 0, "a canister of the seed's with a clear way to it")
		var def: SpaceFlightDef = _scene.get("def")
		s.fuel = def.fuel_max * 0.5
		_fuel_was = s.fuel
		_phase = 8
		_since = 0
		return false
	if _phase == 8:                                  # a canister taken
		var s := _state()
		var def: SpaceFlightDef = _scene.get("def")
		var taken := (_scene.get("scooped") as Dictionary).has(&"fuel")
		_inp.has_face = false
		_inp.brake = true
		_inp.aim = Vector2.ZERO if taken else Vector2.RIGHT
		_inp.throttle = 0.0 if taken or s.vel.length() > 150.0 else 0.3
		if not taken and _since < 900:
			_fuel_was = s.fuel
			return false
		if _since < 960 and s.vel.length() > 0.0:
			return false
		_check(taken, "flown into, the canister is taken")
		_check(s.fuel > _fuel_was + def.fuel_max * def.canister_fuel * 0.9, "and it is fuel: the tank went from %.0f%% to %.0f%%" % [100.0 * _fuel_was / def.fuel_max, 100.0 * s.fuel / def.fuel_max])
		_check(_things.gone.size() == _gone_was + 1 and _things.gone[-1] == _can_id and is_same(_things.gone, _game.get("loose_gone")), "it is counted gone, in the game's own list (%s)" % [_things.gone])
		print("smoke_field: a canister of the seed's taken: the tank from %.0f%% to %.0f%%; gone: %s" % [100.0 * _fuel_was / def.fuel_max, 100.0 * s.fuel / def.fuel_max, _things.gone])
		_scene.get_node("SceneSwitch").call("_on_pressed")
		_scene = null
		_phase = 6
		_since = 0
		return false
	if _phase == 6:                                  # back to digging
		if current_scene != null and current_scene.name != &"Space" and current_scene.get_node_or_null("Astronaut") != null and _scene == null:
			_scene = current_scene
			_since = 0
		if _scene == null:
			_check(_since < 600, "the digging scene opened again")
			return _since >= 600 and _finish()
		if _since < 90:
			return false
		var planet := _game.get("planet") as PlanetDef
		var man := _scene.get_node("Astronaut") as Node2D
		_check(StringName(_game.get("world")) == &"home" and planet.id == &"home", "back: the world in play is home")
		_check(WorldGen.fingerprint(planet, int(_game.get("world_seed"))) == _home_gen, "the world it was")
		_check(man.position.distance_to(_at_home) < 24.0, "the astronaut is where he stood (%.0f px off)" % man.position.distance_to(_at_home))
		_check((_game.get("edits") as WorldEdits).edit_count() == _home_edits, "nothing of home is changed (%d edits, were %d)" % [(_game.get("edits") as WorldEdits).edit_count(), _home_edits])
		_check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT, "the digging game's pixel canvas is back")
		_check((_game.call("other_worlds") as Dictionary).has(&"space"), "space is kept as a world of the game")
		print("smoke_field: BACK TO DIGGING: home as it was left, the astronaut %.0f px from where he stood" % man.position.distance_to(_at_home))
		# what is gone in space is in the save, and comes back with the game
		_save.call("save_now")
		var meta: Dictionary = SaveIO.read_meta("%s/slot_0" % ROOT)
		_check(meta.get("loose_gone") is Array and (meta["loose_gone"] as Array).size() == _gone_was + 1 and int(meta["loose_gone"][-1]) == _can_id, "the save has what is gone in space (%s)" % [meta.get("loose_gone")])
		root.remove_child(_scene)
		_scene.free()
		_save.call("leave_game")
		_check((_game.get("loose_gone") as Array).is_empty(), "left: nothing of it is kept")
		_save.call("open_slot", 0)
		_check((_game.get("loose_gone") as Array).size() == _gone_was + 1 and int((_game.get("loose_gone") as Array)[-1]) == _can_id, "opened again: the canister is still gone (%s)" % [_game.get("loose_gone")])
		var again := LooseField.from_field(_field, _game.get("loose_gone"))
		_check(again.items.size() == _field.loose.size() + _field.canisters.size() - _gone_was - 1, "and everything else is back where the seed puts it (%d things)" % again.items.size())
		print("smoke_field: saved, left and opened again: gone in space %s; %d loose things from the seed" % [_game.get("loose_gone"), again.items.size()])
		return _finish()
	return false


func _finish() -> bool:
	for f in _fails:
		printerr("smoke_field: FAIL ", f)
	print("smoke_field: %s" % ("0 failures" if _fails.is_empty() else "%d FAILED" % _fails.size()))
	quit(0 if _fails.is_empty() else 1)
	return true
