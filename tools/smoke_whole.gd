extends SceneTree
## Headless smoke test of Joey's whole ships (docs/tech-spec-ships.md step 2), run by
## tools/check.sh: boots the surface scene, has the parts given, lays the Anvil out from the
## catalogue, then puts one whole ship alone on the fabricator's blueprint (LAY OUT), presses BUILD, digs what the drones light, and
## checks that it stands on the pad as its picture says: solid where its tiles are, open
## inside its cells where they are not, drawn from the ship's own picture down to its
## engines. Then takes it apart and does the same with the biggest. Last, on a planet that
## has one in the ground (-- --planet=home5: the DELTA INTERCEPTOR at home), a whole ship is
## crated where it lies and its crate brought home up a narrow shaft (step 5).
##   godot --headless --path . --fixed-fps 60 -s res://tools/smoke_whole.gd [-- --planet=home5]
## As tools/smoke.gd: nothing here may name a class that uses Game or ArtProvider.

const SHIPS: Array[StringName] = [&"interceptor", &"hauler", &"heavy"]      # the Heavy is found in four pieces (docs/tech-spec-m5.md step 3)
const START := 90
const MOST_TICKS := 1500

var _surf: Node2D
var _game: Node
var _tick := 0
var _i := -1                      # which of SHIPS is being built; -1: not begun
var _since := 0
var _bad := 0
var _crate_i := -1                # the placement crated where it lies
var _crate_cost: Dictionary = {}
var _ore_before := 0
var _saw_packing := 0             # ticks it was seen shrinking where it lay
var _packed_inside := true        # and all that time its middle was inside where it lay
var _widest := 0                  # the most columns of ground the drones lit at once
var _dug := 0


func _initialize() -> void:
	_surf = (load("res://surface/surface.tscn") as PackedScene).instantiate()
	root.add_child(_surf)
	_game = root.get_node("Game")


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick < START:
		return false
	var drones := _surf.get_node("Drones")
	var screen := _surf.get_node("Fabricator")
	if _i < 0:
		var sections := _game.get("sections") as SectionState
		for id: StringName in [&"nose", &"cargo", &"engines"]:
			sections.advance(id, SectionState.DUG_OUT)
		drones.call("_wake", false)
		drones.call("debug_give_parts")
		screen.call("set_free", true)
		# the catalogue (step 4): the Anvil, all here, is laid out in one press, snapped; the pod is not found
		var laid := bool(screen.call("lay_out", &"anvil"))
		var anvil: ShipPlan = _game.get("plan")
		print("smoke_whole: the catalogue laid the Anvil out in one press: %s (%d parts, the Anvil's own plan: %s, SNAP: %s); the pod is %s" % [laid, anvil.parts.size(), anvil.is_anvil(), not bool(screen.get("free")),
				["NOT FOUND", "FOUND", "HERE"][int(screen.call("ship_state", &"pod"))]])
		if not laid or not anvil.is_anvil() or bool(screen.get("free")) or int(screen.call("ship_state", &"pod")) != ShipCatalogue.NOT_FOUND or int(screen.call("ship_state", &"heavy")) != ShipCatalogue.HERE \
				or bool(screen.call("lay_out", &"pod")):
			printerr("smoke_whole: the catalogue did not lay the Anvil out, or laid out a ship that is not here")
			_bad += 1
		_begin(0)
		return false
	_since += 1
	if _i >= SHIPS.size():
		return _watch_crate()
	if not bool(_game.call("ship_assembled")):
		for cell: Vector2i in drones.call("_assembly_blocked"):      # the player digs what they light
			_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
	else:
		_check(SHIPS[_i])
		if _i + 1 < SHIPS.size():
			if not bool(screen.call("take_apart")):
				printerr("smoke_whole: %s could not be taken apart" % SHIPS[_i])
				_bad += 1
			_begin(_i + 1)
			return false
		_fuel_check()
		_i = SHIPS.size()                            # and last, a whole ship crated where it lies
		if not _start_crate():
			print("smoke_whole: no whole ship lies in this planet's ground: nothing to crate")
			print("smoke_whole: %d failures" % _bad)
			quit(1 if _bad > 0 else 0)
			return true
		return false
	if _since > MOST_TICKS:
		printerr("smoke_whole: %s was not built in %d ticks" % [SHIPS[_i], MOST_TICKS])
		quit(1)
		return true
	return false


## FUEL (docs/tech-spec-m5.md step 4): with the last ship standing, an empty tank and five
## ice in the store, the drones' hose pumps ten of fuel and stops.
func _fuel_check() -> void:
	var drones := _surf.get_node("Drones")
	var ship := _game.get("ship") as Ship
	var stored: Dictionary = _game.get("stored")
	ship.fuel = 0.0
	stored[&"ice"] = 5
	var began := bool(drones.call("begin_fuel"))
	var ticks := 0
	while bool(drones.get("fuelling")) and ticks < 2000:
		drones.call("_work_fuel", 1.0 / 60.0)
		ticks += 1
	print("smoke_whole: FUEL with five ice in the store: %.2f of %.2f in the tank after %d ticks, %d ice left" % [ship.fuel, ship.hull.fuel, ticks, int(stored[&"ice"])])
	if not began or not is_equal_approx(ship.fuel, 10.0) or int(stored[&"ice"]) != 0 or bool(drones.get("fuelling")) or bool(drones.call("begin_fuel")):
		printerr("smoke_whole: the tank was not filled as far as the ice lasted")
		_bad += 1


## Crated where it lies (step 5): the DELTA INTERCEPTOR buried at home on a planet of zones
## (docs/tech-spec-m5.md step 14). It is dug round as a player would leave it and the
## drones are called to it. False: this planet has none.
func _start_crate() -> bool:
	var drones := _surf.get_node("Drones")
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	for i in st.placements.size():
		if st.placements[i].part == &"interceptor":
			_crate_i = i
	if _crate_i < 0:
		return false
	var p := st.placements[_crate_i]
	for d in p.around:
		_game.call("set_tile", p.cell + d, WorldGen.Tile.AIR, -1)
	(_game.get("sections") as SectionState).advance(p.id, SectionState.DUG_OUT)
	_since = 0
	_crate_cost = drones.call("lift_cost", _crate_i)
	_ore_before = int((_game.get("stored") as Dictionary).get(&"ore", 0))
	var state: Dictionary = drones.call("call_state", _surf.get_node("Astronaut"))
	if not bool(drones.call("crated_where_it_lies", _crate_i)) or not bool(drones.call("call_to", _crate_i)):
		printerr("smoke_whole: the drones could not be called to the ship to be crated (%s)" % state)
		quit(1)
	return true


## The drones at it: the ground they light is dug, as the player would; what they do is noted.
func _watch_crate() -> bool:
	var drones := _surf.get_node("Drones")
	var st := (_game.get("edits") as WorldEdits).sampler.structures
	var p := st.placements[_crate_i]
	var job: RefCounted = drones.get("job")
	var packing: int = (drones.get_script() as Script).get_script_constant_map()["Phase"]["PACKING"]
	if job != null:
		if int(job.get("phase")) == packing:
			_saw_packing += 1
			var at: Vector2 = job.get("pos")
			var lies := Rect2(Vector2(p.cell) * 16.0, Vector2(p.size) * 16.0)
			_packed_inside = _packed_inside and lies.grow(1.0).has_point(at)
		var columns := {}
		for cell: Vector2i in job.get("blocked"):
			columns[cell.x] = true
			if int(_game.call("tile", cell)) != WorldGen.Tile.AIR:
				_dug += 1
			_game.call("set_tile", cell, WorldGen.Tile.AIR, -1)
		_widest = maxi(_widest, columns.size())
	var fab := _game.get("fabricator") as FabricatorState
	if fab.state(p.id) != FabricatorState.NONE:
		var gone := true
		for y in p.size.y:
			for x in p.size.x:
				gone = gone and st.index_at(p.cell + Vector2i(x, y)) != _crate_i or int(_game.call("tile", p.cell + Vector2i(x, y))) == WorldGen.Tile.AIR
		var paid := _ore_before - int((_game.get("stored") as Dictionary).get(&"ore", 0))
		print("smoke_whole: the %s crated where it lies: packed in place over %d ticks, its crate up a shaft %d tiles wide (%d tiles dug for it; its own shaft would be %d wide); in the fabricator after %d ticks; %d ore paid" % [
				p.title, _saw_packing, _widest, _dug, LiftPath.carry(p.size)["size"].x, _since, paid])
		if _saw_packing < 30 or not _packed_inside or _widest > LiftPath.CRATE_TILES.x or _dug == 0 or not gone or paid != int(_crate_cost.get(&"ore", 0)) or job != null:
			printerr("smoke_whole: the whole ship was not packed where it lay and brought home up a narrow shaft")
			_bad += 1
		print("smoke_whole: %d failures" % _bad)
		quit(1 if _bad > 0 else 0)
		return true
	if _since > 6000:
		printerr("smoke_whole: the crated ship did not reach the fabricator (phase %s)" % (str(job.get("phase")) if job != null else "none"))
		quit(1)
		return true
	return false


## The next ship alone on the blueprint, put down by taps, and BUILD pressed.
func _begin(i: int) -> void:
	_i = i
	_since = 0
	var screen := _surf.get_node("Fabricator")
	var plan: ShipPlan = _game.get("plan")
	var on: Array[StringName] = []
	for p in plan.parts:
		on.append(p.id)
	for id in on:
		screen.call("lift", id)
	var pieces := ShipSpecs.pieces_of(SHIPS[i]).size()
	if i == 0 or pieces > 0:                         # the first by the catalogue's LAY OUT, as is a ship in pieces; a whole one after that by taps
		screen.call("lay_out", SHIPS[i])
	else:
		screen.call("tap", SHIPS[i])
		screen.call("tap_cell", Vector2i(7, 8))
	plan = _game.get("plan")
	if plan.parts.size() != maxi(pieces, 1) or (pieces == 0 and plan.find(SHIPS[i]) == null) or not plan.ok() or not bool(screen.call("build")):
		printerr("smoke_whole: %s could not be put on the blueprint and built: %s" % [SHIPS[i], plan.problems()])
		quit(1)


## The ship stands as its picture says.
func _check(id: StringName) -> void:
	var drones := _surf.get_node("Drones")
	var art_of := root.get_node("ArtProvider")
	var rect: Rect2i = drones.get("_ship_rect")
	var spec := ShipSpecs.whole_ship(id)
	var plan: ShipPlan = _game.get("plan")
	var want := ShipSpecs.footprint(plan.spec())
	var solid: PackedByteArray = want["solid"]
	var wrong := 0
	var filled := 0
	var undrawn := 0
	for y in rect.size.y:
		for x in rect.size.x:
			var cell := rect.position + Vector2i(x, y)
			var is_hull := int(_game.call("tile", cell)) == WorldGen.Tile.WRECK
			var should := solid[y * rect.size.x + x] != 0
			filled += 1 if should else 0
			if is_hull != should:
				wrong += 1
				if OS.has_environment("SMOKE_DEBUG"):
					print("  wrong at %s: tile %s, should be solid %s, structure %d" % [Vector2i(x, y), WorldGen.Tile.keys()[int(_game.call("tile", cell))], should, (_game.get("edits") as WorldEdits).sampler.structures.index_at(cell)])
			var art: Vector3i = art_of.call("wreck_art", cell)
			if should and (art.x <= 0 or not bool(art_of.call("is_ship_art", art.x))):
				undrawn += 1
	# under its cells: its engines are drawn there (never solid), and no ground hides them
	var under := 0
	var hidden := 0
	for x in rect.size.x:
		var cell := rect.position + Vector2i(x, rect.size.y)
		if (art_of.call("wreck_art", cell) as Vector3i).x > 0:
			under += 1
			if int(_game.call("tile", cell)) != WorldGen.Tile.AIR:
				hidden += 1
	var hull: HullDef = (_game.get("ship") as Ship).hull
	print("smoke_whole: the %s built %s stands %d by %d tiles: %d solid, %d wrong, %d of them not drawn from its picture; its engines are drawn in %d tiles under it, %d hidden by ground; %d engine slots, %.0f thrust" % [
			spec["name"], "alone" if plan.parts.size() == 1 else "from its %d pieces" % plan.parts.size(), rect.size.x, rect.size.y, filled, wrong, undrawn, under, hidden, hull.engine_slots, hull.thrust])
	if rect.size != Vector2i(want["size"]) or wrong > 0 or undrawn > 0 or filled == 0 or filled == rect.size.x * rect.size.y or under == 0 or hidden > 0 \
			or hull.engine_slots != int(spec["stats"]["engine_slots"]) or not is_equal_approx(hull.thrust, float(spec["stats"]["thrust"])):
		printerr("smoke_whole: the %s does not stand as its picture says" % spec["name"])
		_bad += 1
