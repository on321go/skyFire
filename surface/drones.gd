class_name Drones extends Node2D
## The little robot drones that carry the big ship parts (Joey, 2026-11-19; tech spec M4
## section 4). They sleep inside the crashed ship's base section until all three buried
## sections are dug out (SectionState), then lift out of it one after another and set the
## fabricator down beside it (FabricatorSite, FabricatorState; tech spec M4D section 3): a
## small machine that stays for good, drawn here, their dock from then on, and a recharge
## and unload point. One node moves and draws them all.
##
## Called to a dug-out section (the CALL DRONES button, CallButton), some of them fly to
## it, straight through anything: they are small and they hover. One job at a time (until a
## part is actually lifted they can be called away to another):
##   GOING      on their way
##   STANDING   the part is carried at its narrowest (LiftPath), so it must first be stood
##              up where it lies: they wait over it and light the ground in the way
##   RISING     it is out of the ground's grip (SectionState.IN_BEAM, its tiles gone) and
##              rises in their levitation beams as far as the shaft over it is open,
##              waiting one tile under any roof while they light what has to be dug
##   SHRINKING  open sky over it and clear of the ground: they shrink it into a crate
##              (CrateBuilder; tech spec M4D section 3), so nothing large flies over the land
##   CLIMBING   the crate goes up to carrying height, two drones on it
##   CRUISING   along over the surface to the base
##   LOWERING   down into the fabricator's hopper (SectionState.AT_BASE; the fabricator holds it)
## The lamp: every tile in the way pulses bright, in the colour of the laser it needs if
## the player's cannot cut it, and one drone's lamp sweeps over them in turn.
## Each part the fabricator holds lights a socket on it, dim until repaired. Its screen
## (ui/fabricator.gd, FABRICATOR on the drones' button at the machine) places the parts,
## has them repaired here for resources from the ship's store (Tunables.repair_cost), and
## with all of them repaired has the ship assembled on the pad (Structures.ship_cell): the
## ground inside its footprint is lit until it is dug and everyone stands clear, then they
## build it in their beams, a section at a time from the bottom up (BuildStep; about six
## seconds, held up while anyone is in the way): the standing base is lifted to its place
## the first time, and every other section is drawn in from its lower edge. Until the
## last is done the sections are only pictures; then they become the whole ship (tiles,
## with its own art), SectionState.ASSEMBLED. A game closed mid-build opens with a bare
## pad and the parts in the fabricator, ready to build again.
## take_apart() undoes it: the ship's tiles go and its parts are in the fabricator again.
## Where a part was lifted they leave a small generator (SectionState.beacons; tech spec
## M4D section 4), drawn here standing on the floor under where the part lay; the dug-out
## section's recharge and unload point (Salvage) stays with it.
## Whether they are awake, and a part's stage and how far it has risen, are read from the
## sections, so nothing else of theirs is saved: a game closed mid-lift picks the part up
## in its shaft at the height it had reached.
## Sits after Creatures in the scene, so they draw over the terrain and the base.

enum Phase { GOING, STANDING, PACKING, RISING, SHRINKING, CLIMBING, CRUISING, LOWERING }

const QUIET_TICKS := 30           # awake this early is a loaded game: no scene, no sound
const CHECK_TICKS := 10           # how often the sections are looked at while asleep
const STAGGER_S := 0.5            # coming out of the base, one starts this long after the one before
const HOVER_TILES := 4.0          # how far out from the top middle of the base they hang, sideways
const HOVER_FLAT := 0.4           # and how much of that upward: a low, wide fan, so they are in view from the ground beside the ship
const HOVER_CLEAR_PX := 9.0       # the lowest of them clears the hull by this much
const FAN_DEG := 70.0             # they fan out this far either side of straight up
const BOB_PX := 2.0
const SWAY_PX := 5.0
const BLINK_EVERY_S := 3.7
const BLINK_S := 0.12
const DRONE_SPEED := 320.0        # px/s at most, flying to a job or home (the astronaut flies at 130): the engines are 150 tiles out, about 8 s
const DRONE_EASE := 3.0           # they slow as they arrive: this share of what is left, a second
const ARRIVED_PX := 5.0
const OVER_LOAD_PX := 8.0         # a working drone's middle is this far over the top of its load
const LOOK_TICKS := 6             # how often the ground in the way is looked at
const SHRINK_S := 1.0             # how long a part takes to shrink into its crate
const CRATE_WORKERS := 2          # drones on a crate
const REST_ORDER: Array[StringName] = [&"cargo", &"engines", &"nose"]     # the order they are repaired in
const GROUND_SCAN_ROWS := 120     # how far from generation's surface line the real ground is looked for
const UNFOLD_S := 0.9             # the fabricator unfolding out of the ground when it is set down
const GENERATOR_DROP_ROWS := 24   # a generator stands on the first floor within this many rows under where its part's middle was
const LEG_ROWS := 8               # its feet reach this far down to ground that has been dug from under it
const BEAM_SPREAD_PX := 9.0
const BUILD_STEP_S := 1.5         # a section drawn in by the beams
const BUILD_MOST_S := 8.0         # a ship of many parts is drawn faster, a part: the whole build takes no longer than this
const BASE_LIFT_S := 0.8          # the standing base lifted to its place in the ship, the first time
const BUILD_WORKERS := 2
const BUILD_OUT_PX := 12.0        # a building drone hangs this far out from the section's side ...
const BUILD_UP_PX := 10.0         # ... and this far over the line being drawn
const BUILD_NEAR_PX := 40.0       # its beam is on once it is this near its place
const LIFT_RESOURCE := &"ore"      # what a lift is paid in (Tunables.lift_ore of it), from the ship's store
const BEAM_LEN_PX := 22.0
const CRATE_BEAM_PX := 11.0


class Drone extends RefCounted:
	var home: Vector2             # its place, from the dock
	var pos: Vector2              # where it is, in world px
	var phase: float
	var out_s: float              # seconds since it started out of the base; negative: still inside
	var slot := -1                # which place over the load it has on the job; -1: not on it


class BuildStep extends RefCounted:
	var id: StringName
	var from_s: float             # when it begins, seconds into the build
	var length_s: float
	var lift: bool                # the standing base, raised whole; otherwise drawn in from the bottom
	var layer: int                # its part's place in the plan's list: the order the pictures are drawn in


class Job extends RefCounted:
	var index: int                # the section's place in Structures.placements
	var id: StringName
	var phase: int
	var start: Rect2i             # where it stands before rising (LiftPath.start_rect), cells
	var carry: Vector2i           # its size as carried, tiles
	var rise: float               # tiles risen from `start`
	var pos: Vector2              # the middle of the load, world px
	var cruise_y: float
	var workers: int
	var shrink: float             # 0: the part as it is; 1: a crate
	var whole: bool               # a whole ship: shrunk to its crate where it lies (PACKING), and the crate rises
	var lying: Vector2            # its middle as it lies, world px (PACKING shrinks it from there to its crate's place)
	var blocked: Array[Vector2i] = []


var list: Array[Drone] = []
var awake: bool = false
var job: Job
var assembling: bool = false      # ASSEMBLE has been pressed: waiting for the ship's footprint to be clear
var _lit: Array[Vector2i] = []    # the ground in the way of the assembly
var _build: Array[BuildStep] = []     # the build under way; empty: none
var _build_s := 0.0               # seconds into it
var _places: Dictionary[StringName, Vector2i] = {}     # each part's top-left hull cell in the ship, from the plan
var _ship_rect: Rect2i            # the assembled ship's footprint, cells
var _ship_solid: PackedByteArray
var _ship_drawn: Array[Vector2i] = []      # tiles, from the footprint's corner, that a whole ship draws in without being solid there (_refresh_pad)
var _base_mid: Vector2            # the middle of the base section: "at the ship" is measured from here
var _fanfare := AudioStreamPlayer.new()
var _dock: Vector2                # the top middle of the base section, world px
var _unfold_s := UNFOLD_S         # seconds since the fabricator was set down in front of the player; negative: not yet
var _fab_point: RechargePoint
var _ids: Array[StringName] = []
var _tick := 0
var _chime := AudioStreamPlayer.new()
var _chimed := 0


func _ready() -> void:
	_chime.stream = SfxBuilder.chime()
	add_child(_chime)
	var st := Game.edits.sampler.structures
	for i in range(1, Structures.SECTIONS):
		_ids.append(st.placements[i].id)
	var base := st.find(&"base")
	_refresh_base()
	_refresh_pad()
	_fanfare.stream = SfxBuilder.fanfare()
	add_child(_fanfare)
	if Game.fabricator.is_set and not FabricatorSite.clear_of(_ship_rect, Game.planet.ring_tiles(), Game.fabricator.cell):
		# set down when ships could be no wider than 8 cells: it moves out, clear of the widest there can be now
		Game.fabricator.set_down(FabricatorSite.find(_ship_rect, Game.planet.ring_tiles(), _ground_y))
	_set_dock()
	if Game.fabricator.is_set:
		_add_fab_point()
	if LandingGrounds.has(Game.planet) and Game.fabricator.ship_built and not (Game.flight.has("from") and Game.flight.get("ship") == null):     # (not while the pad's ship is away on a flight: it comes down in a moment)
		# A game saved before the pad's ship stood on its engines (step 16b) has its hull where it was built, lower: those tiles go.
		var old := Structures.ship_cell_for(base, _ship_rect.size)
		if old != _ship_rect.position and Game.fabricator.zone == 0:
			for y in _ship_rect.size.y:
				for x in _ship_rect.size.x:
					var cell := old + Vector2i(x, y)
					if _ship_solid[y * _ship_rect.size.x + x] != 0 and not _in_ship(cell) and Game.tile(cell) == WorldGen.Tile.WRECK and st.index_at(cell) < 0:
						Game.set_tile(cell, WorldGen.Tile.AIR, -1)
		_stand_on_pad()                              # and a game saved while the drones carried a ship to the pad: it stands (nothing changes if it stood already)
	Events.ship_changed.connect(_refresh_ship_points)
	_refresh_ship_points()


## "At the ship" is measured from the middle of the foot of the build pad: at home the
## middle of the base section, as ever; on another zone's ground the pad's middle, just
## over the floor.
func _refresh_base() -> void:
	var base := Game.edits.sampler.structures.find(&"base")
	_base_mid = WorldCoords.cell_to_px(base.cell) + Vector2(base.size * WorldCoords.TILE_PX) * 0.5
	if Game.fabricator.zone != 0 and LandingGrounds.has(Game.planet):
		var pad: Vector2i = LandingGrounds.places(LandingGrounds.centre(Game.planet, Game.fabricator.zone, Game.edits.sampler.structures))[&"build"]
		var mid := pad.x + pad.y / 2
		_base_mid = Vector2(mid, Game.surface_y(mid) - 2) * float(WorldCoords.TILE_PX)


## True if this player stands at the build pad (where its ship's BUILD is offered).
func at_pad(player: Astronaut) -> bool:
	return Game.ring_distance(player.position, _base_mid) <= Game.t.recharge_radius_px


## True if the drones fetch what lies at world x (px): LandingGrounds.drones_reach.
func in_reach(x_px: float) -> bool:
	var tile := float(WorldCoords.TILE_PX)
	return LandingGrounds.drones_reach(Game.planet, floori(_dock.x / tile), floori(x_px / tile), Game.t.drone_range_tiles)


## True while the drones are carrying a part: a ship is not launched from under them.
func lifting() -> bool:
	return job != null and job.phase > Phase.STANDING


# ---- the base moves (tech spec M5 section 4, step 17) ----

## Why the fabricator cannot be moved to a zone's ground now; "" if it can.
func base_refusal(zone: int) -> String:
	if not LandingGrounds.has(Game.planet) or zone < 0 or zone >= Game.planet.zone_count:
		return "NO GROUND THERE"
	if not awake or not Game.fabricator.is_set:
		return "THE DRONES ARE ASLEEP"
	if zone == Game.fabricator.zone:
		return "THE FABRICATOR IS HERE"
	if assembling or moving() or fuelling or lifting():
		return "THE DRONES ARE BUSY"
	if Game.fabricator.ship_built and Game.free_berth(Game.fabricator.zone) == &"":
		return "NO BERTH FOR THE SHIP ON THE PAD"
	return ""


## The drones bring the fabricator, with its parts and the blueprint on its grid, to
## another zone's landing ground and set it down beside the build pad there: when a ship
## touches down in a zone it is not in (step 18 calls this). A ship still standing on the
## build pad it leaves is put on a berth of that ground first, so the pad the fabricator
## comes back to is always bare. `with_scene`: they are seen coming down, one after
## another, and the machine unfolds (five seconds at most); without, it is simply there.
func move_base(zone: int, with_scene: bool = true) -> bool:
	if base_refusal(zone) != "":
		return false
	if Game.fabricator.ship_built and not move_to_berth(false):
		return false
	job = null                                       # called to a part and not yet at it: they are needed elsewhere
	for d in list:
		d.slot = -1
	Game.fabricator.zone = zone
	ArtProvider.rebuild_ship()                       # the pad is that ground's now (no ship stands on it)
	_refresh_pad()
	_refresh_base()
	if zone == 0:
		Game.fabricator.set_down(FabricatorSite.find(_ship_rect, Game.planet.ring_tiles(), _ground_y))
	else:
		Game.fabricator.set_down(LandingGrounds.fabricator_cell(Game.planet, zone, Game.edits.sampler))
	_set_dock()
	var ring := float(Game.planet.ring_px())
	for i in list.size():                            # out of the sky over it, in a row
		var d := list[i]
		d.pos = Vector2(fposmod(_dock.x + (i - (list.size() - 1) * 0.5) * 36.0, ring), _dock.y - 420.0)
		d.out_s = -STAGGER_S * i if with_scene else 0.0
		if not with_scene:
			d.pos = Vector2(fposmod(_dock.x + d.home.x, ring), _dock.y + d.home.y)
	_chimed = 0 if with_scene else list.size()
	_unfold_s = -STAGGER_S * list.size() if with_scene else UNFOLD_S
	_add_fab_point()
	Events.fabricator_set_down.emit()
	Events.section_moved.emit(&"base")               # worth a save
	Events.ship_changed.emit()
	Events.drone_news.emit("THE BASE IS IN %s" % Zones.title(zone))
	return true


## The dock is the top of the fabricator's hopper; until it is set down, the top middle of
## the base section.
func _set_dock() -> void:
	var base := Game.edits.sampler.structures.find(&"base")
	_dock = WorldCoords.cell_to_px(base.cell) + Vector2(base.size.x * WorldCoords.TILE_PX * 0.5, 0.0)
	if Game.fabricator.is_set:
		_dock = _fab_px() + Vector2(FabricatorBuilder.HOPPER.x, 0.0)


## The ship's footprint on the pad and each part's place in it, from Game.plan. At the
## start, and again whenever a build begins: the plan may have changed since. Never while
## a ship stands (taking it apart needs the footprint it was built with).
func _refresh_pad() -> void:
	var plan := Game.pad_plan()
	var fp := ShipSpecs.footprint(plan.spec())
	_ship_rect = Rect2i(ArtProvider.pad_cell(plan), fp["size"])
	_ship_solid = fp["solid"]
	var origin := plan.bounds().position
	_places.clear()
	for p in plan.parts:
		_places[p.id] = (p.at - origin) * 2 + Vector2i(1 if p.half else 0, 0)     # in half cells: a part may sit half a cell over (ShipPlan.Part.half)
	# What a whole ship from Joey's art draws outside its solid tiles (wing tips, guns, the
	# engines under its cells): ground there would hide it, so it is in the way of the build too.
	_ship_drawn.clear()
	for p in plan.parts:
		if not p.spec.has("image"):
			continue
		var img := ArtProvider.section_texture(p.id).get_image()
		var tile := WorldCoords.TILE_PX
		var per := HullBuilder.CELL / tile
		for ty in ceili(img.get_height() / float(tile)):
			for tx in img.get_width() / tile:
				var region := Rect2i(tx * tile, ty * tile, tile, mini(tile, img.get_height() - ty * tile))
				if img.get_region(region).is_invisible():
					continue
				var at := (p.at - origin) * per + Vector2i(img.get_width() / tile - 1 - tx if p.flip else tx, ty) + Vector2i(per / 2 if p.half else 0, 0)
				var inside := at.x >= 0 and at.y >= 0 and at.x < _ship_rect.size.x and at.y < _ship_rect.size.y
				if not (inside and _ship_solid[at.y * _ship_rect.size.x + at.x] != 0):
					_ship_drawn.append(at)


## A tester's short cut (the tuning panel's Give parts, Shift+G in a debug build; Joey,
## 2026-11-20: "test some parts and build a ship without going to find parts"). Every
## buried part still in the ground is dug out where it lies, taken out of the ground with
## its generator left behind, and put in the fabricator as a crate, exactly as if it had
## been found, dug out and lifted: no lift is paid for. With them comes the test set of
## extra parts (ShipSpecs.test_parts), which exist nowhere else yet. The ship's store is topped up to
## DEBUG_STORE of each resource and DEBUG_MODULES go into it. Parts already lifted, a part
## in the beam, and a ship that already stands are left as they are. Returns how many
## parts it moved.
const DEBUG_STORE := 200
const DEBUG_MODULES: Array[Array] = [[&"engine", 1], [&"engine", 1], [&"engine", 2], [&"tank", 1], [&"tank", 0], [&"gyro", 1]]
func debug_give_parts() -> int:
	var st := Game.edits.sampler.structures
	var moved := 0
	for i in range(1, Structures.SECTIONS):
		var p := st.placements[i]
		if Game.sections.stage(p.id) >= SectionState.IN_BEAM or (job != null and job.index == i):
			continue
		for d in p.around:                           # dug out all round, as the player would leave it: Salvage counts it found
			Game.set_tile(p.cell + d, WorldGen.Tile.AIR, -1)
		Game.sections.advance(p.id, SectionState.DUG_OUT)
		Game.sections.advance(p.id, SectionState.IN_BEAM)
		Game.sections.add_beacon(WorldCoords.wrap_cell(p.cell + p.size / 2, Game.planet.ring_tiles()))
		for y in p.size.y:
			for x in p.size.x:
				if p.solid[y * p.size.x + x] != 0:
					Game.set_tile(p.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
		Game.sections.advance(p.id, SectionState.AT_BASE)
		Game.fabricator.hold(p.id)
		Events.section_lifted.emit(i)
		Events.section_moved.emit(p.id)
		moved += 1
	for spec in ShipSpecs.given_parts():             # the test set, Joey's whole ships and the pieces of those that are cut, unless in the list or in the standing ship already
		if not (Game.ship_assembled() and Game.plan.find(spec["id"]) != null) and Game.fabricator.hold(spec["id"]):
			moved += 1
	for kind in Pack.RESOURCES:
		Game.stored[kind] = maxi(int(Game.stored.get(kind, 0)), DEBUG_STORE)
	for m: Array in DEBUG_MODULES:
		Game.ship_parts.add(Item.make(m[0], m[1]))
	Events.resources_stored.emit(0)
	Events.drone_news.emit("TEST: %d PARTS IN THE FABRICATOR" % moved if moved > 0 else "TEST: RESOURCES AND MODULES ADDED")
	return moved


## The fabricator's top-left corner, world px.
## A tool's short cut until ships can be moved or flown to a berth (steps 16b and 18): one
## of the catalogue's ships (ShipCatalogue: "hauler", "heavy", "anvil" ...), new, stands on
## the first free berth of home's ground. False if there is none, or no such ship.
func debug_park(ship_id: StringName) -> bool:
	var e := ShipCatalogue.entry(ship_id)
	var berth := Game.free_berth(Game.fabricator.zone)
	if e.is_empty() or berth == &"":
		return false
	var have: Array[StringName] = []
	have.assign(e["parts"])
	var plan := ShipCatalogue.plan(e, have, ShipSpecs.library())
	return plan != null and Game.park(StandingShip.make(plan, Game.fabricator.zone, berth))


## A tool's short cut until a ship can land in another zone (step 18): the base moves there.
func debug_move_base(zone: int, with_scene: bool = true) -> bool:
	return move_base(zone, with_scene)


func _fab_px() -> Vector2:
	return WorldCoords.cell_to_px(Game.fabricator.cell)


## Sets the fabricator down if it is not there yet: beside the pad, on the flatter side
## (FabricatorSite), on the ground as it is now. It holds the base from the start, unless
## the ship already stands.
func _set_fabricator_down(with_scene: bool) -> void:
	var fab := Game.fabricator
	if not fab.is_set:
		fab.set_down(FabricatorSite.find(_ship_rect, Game.planet.ring_tiles(), _ground_y))
		if not Game.ship_assembled():
			fab.hold(&"base")
		_unfold_s = -STAGGER_S * list.size() if with_scene else UNFOLD_S
		_add_fab_point()
		Events.fabricator_set_down.emit()
		Events.section_moved.emit(&"base")           # worth a save
	_set_dock()


func _add_fab_point() -> void:
	if _fab_point != null:
		return
	_fab_point = RechargePoint.new()
	_fab_point.position = _fab_px() + Vector2(FabricatorBuilder.SIZE) * 0.5
	add_child(_fab_point)


## The row of the highest solid tile in column `x` as the ground is now: generation's
## surface line, corrected for what has been dug or stands over it.
func _ground_y(x: int) -> int:
	var line := Game.surface_y(x)
	var y := line
	while Game.is_solid(Vector2i(x, y - 1)) and y > line - GROUND_SCAN_ROWS:
		y -= 1
	while not Game.is_solid(Vector2i(x, y)) and y < line + GROUND_SCAN_ROWS:
		y += 1
	return y


## FUEL (the Constructor): the drones run a hose from the fabricator to the ship and the
## tank fills while ice lasts in the ship's store (tech spec M5 section 7). False if there
## is nothing to do: no ship standing, a full tank, no ice.
var fuelling := false
var _fuel := Fuelling.new()
var _fuel_ship: StandingShip          # the parked ship being fuelled; null: the build pad's
## Why the ship in hand cannot be fuelled where it stands, in a few words for the FUEL
## button itself; "" if the hose reaches it. (The Constructor covers the HUD's line, so a
## press that only said why there looked like a button that did nothing: Joey, 2026-11-29.)
func fuel_refusal() -> String:
	var s: StandingShip = Game.hand if Game.parked.has(Game.hand) else null
	if s != null and s.place == StandingShip.OPEN:
		return "MOVE IT TO A BERTH"
	if s != null and s.zone != Game.fabricator.zone:                # the hose runs from the fabricator
		return "NO FABRICATOR HERE"
	return ""


func begin_fuel() -> bool:
	if not awake or fuelling or moving() or not (Game.ship_assembled() or Game.parked.has(Game.hand)):
		return false
	_fuel_ship = Game.hand if Game.parked.has(Game.hand) else null
	if _fuel_ship != null and _fuel_ship.place == StandingShip.OPEN:
		Events.drone_news.emit("NO HOSE REACHES IT HERE: MOVE IT TO A BERTH TO FUEL IT")
		return false
	if _fuel_ship != null and _fuel_ship.zone != Game.fabricator.zone:      # the hose runs from the fabricator
		Events.drone_news.emit("THE FABRICATOR IS IN %s: NO FUEL HERE" % Zones.title(Game.fabricator.zone))
		return false
	var ship := Game.ship_now()
	if ship.fuel >= ship.hull.fuel:
		Events.drone_news.emit("THE TANK IS FULL")
		return false
	if int(Game.stored.get(&"ice", 0)) <= 0:
		Events.drone_news.emit("NO ICE IN THE SHIP: DIG SOME FOR FUEL")
		return false
	fuelling = true
	Events.drone_news.emit("FUELLING")
	return true


func _work_fuel(delta: float) -> void:
	var had := int(Game.stored.get(&"ice", 0))
	var ship := _fuel_ship.ship if _fuel_ship != null else Game.ship
	var there := Game.parked.has(_fuel_ship) if _fuel_ship != null else Game.ship_assembled()
	if not there or not _fuel.step(ship, Game.stored, Game.t.fuel_per_ice, Game.t.fuel_fill_s, delta):
		fuelling = false
		var share := roundi(ship.fuel / ship.hull.fuel * 100.0)
		Events.drone_news.emit("THE TANK IS FULL" if share >= 100 else "OUT OF ICE: THE TANK IS AT %d%%" % share)
		Save.request_save()
	if int(Game.stored.get(&"ice", 0)) != had:
		Events.resources_stored.emit(0)
	Events.ship_changed.emit()
	queue_redraw()


func _physics_process(delta: float) -> void:
	_tick += 1
	if fuelling:
		_work_fuel(delta)
	if _tick % CHECK_TICKS == 0:
		# An astronaut who reaches a dark teleport pad lights it, however he came: on foot, by
		# jetpack (Joey, 2026-11-26: "if I fly in the jet pack to the mesa, I don't unlock the
		# area. I have to be in a ship. We should fix that"). A ship landing there still does.
		# Home's is lit from the first moment, so a pad he reaches always has one to go to
		# (Joey, 2026-11-26, twice: NO OTHER PAD LIT at the Mesas' pad; not reproduced here).
		Game.light_pad(0)
		for p in Game.players:
			var zone := pad_zone(p)
			if zone >= 0 and Game.light_pad(zone):
				Events.drone_news.emit("TELEPORT PAD LIT IN %s" % Zones.title(zone))
				_play(1.2)
				Save.request_save()
	if not awake:
		if _tick % CHECK_TICKS == 0 and Game.sections.count(_ids, SectionState.DUG_OUT) > 0:     # the first of the wreck's sections dug out wakes them (Joey, 2026-11-24: "Let's call drones when each piece is found. Going back to find them is unnecessary grind"; it was all three)
			_wake(_tick > QUIET_TICKS)
		return
	if job != null:
		_work(delta)
	if Game.flight_arriving() and not Game.flight.has("landing") and not moving() and LandingGrounds.has(Game.planet):
		_begin_arrival()
	if moving():
		_work_move(delta)
	if not _build.is_empty():
		_work_build(delta)
	elif assembling and _tick % LOOK_TICKS == 0:
		_try_assemble()
	if _unfold_s < UNFOLD_S:
		var before := _unfold_s
		_unfold_s += delta
		if before < 0.0 and _unfold_s >= 0.0:        # the last drone is out: the machine comes up
			_play(0.6)
			Events.drone_news.emit("FABRICATOR SET DOWN")
	if _fab_point != null:                           # its recharge ring at whichever copy of it is nearest the view
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			_fab_point.position = _near(_fab_px() + Vector2(FabricatorBuilder.SIZE) * 0.5, cam.get_screen_center_position(), float(Game.planet.ring_px()))
			for s: StandingShip in _ship_points:
				_ship_points[s].position = _near(_foot_px(s), cam.get_screen_center_position(), float(Game.planet.ring_px()))
	for i in list.size():
		var d := list[i]
		d.out_s += delta
		if d.out_s < 0.0:
			continue
		if i >= _chimed:                             # a rising note as each one comes out
			_chimed = i + 1
			_play(1.0 + 0.18 * i)
		if d.slot >= 0 and job != null and job.phase >= Phase.CLIMBING:
			d.pos = _goal(d)                         # holding a crate: they move as one with it (chasing it, they trailed below)
			d.pos.x = fposmod(d.pos.x, float(Game.planet.ring_px()))
		else:
			_fly(d, _goal(d), delta)
	queue_redraw()


## `with_scene`: they are seen and heard coming out. Without it (a loaded game in which
## the sections were dug out long ago) they are simply at their places, and a part that
## was in the beam when the game was closed is picked up where it had got to.
func _wake(with_scene: bool) -> void:
	awake = true
	Game.light_pad(0)                                # home's teleport pad lights when the drones wake
	Game.light_pad(Game.fabricator.zone)             # (and, for a save from before the pads, wherever a ship has plainly landed: the base followed it there)
	for s in Game.parked:
		if StandingShip.BERTHS.has(s.place):
			Game.light_pad(s.zone)
	var n := maxi(Game.t.drone_count, 1)
	for i in n:
		var d := Drone.new()
		var a := deg_to_rad(lerpf(-FAN_DEG, FAN_DEG, 0.5 if n == 1 else float(i) / (n - 1)))
		var reach := HOVER_TILES * WorldCoords.TILE_PX * (1.0 if i % 2 == 0 else 0.72)     # two rows, so they do not sit in a line
		d.home = Vector2(sin(a) * reach, -cos(a) * reach * HOVER_FLAT - HOVER_CLEAR_PX)
		d.phase = i * 1.7
		d.out_s = -STAGGER_S * i if with_scene else 0.0
		list.append(d)
	var from := _dock                                # they come out of the base ...
	_set_fabricator_down(with_scene)                 # ... and from now on the fabricator is their dock
	for d in list:
		d.pos = from if with_scene else _dock + d.home
	_chimed = 0 if with_scene else n
	if with_scene:
		Events.drones_woke.emit()
		return
	var st := Game.edits.sampler.structures
	for i in range(1, st.placements.size()):
		if Game.sections.stage(st.placements[i].id) == SectionState.IN_BEAM:
			_begin(i, Phase.RISING, Game.sections.rise(st.placements[i].id))
			for d in list:
				if d.slot >= 0:
					d.pos = _goal(d)
			break


# ---- being called ----

## What the CALL DRONES button should say to this player: {"index": the section it would
## send them to (-1: no button), "text", "ok": whether a press does anything}.
func call_state(player: Astronaut) -> Dictionary:
	var none := {"index": -1, "text": "", "ok": false}
	if not awake:
		return none
	var busy := job != null and job.phase > Phase.STANDING       # a part in the beam is seen through; until then they can be called elsewhere
	var t := Game.t
	var st := Game.edits.sampler.structures
	var cell := WorldCoords.px_to_cell(player.position)
	var best := -1
	var too_big := -1                                # a dug-out site beside him that is not a part: the pod, the loot wreck
	for i in range(1, st.placements.size()):
		if (job == null or job.index != i) and Game.sections.stage(st.placements[i].id) == SectionState.DUG_OUT and st.distance_to(i, cell) <= t.find_radius_tiles:
			if not liftable(i):
				too_big = i
			elif best < 0 or st.distance_to(i, cell) < st.distance_to(best, cell):
				best = i
	if best < 0:
		return none if too_big < 0 else {"index": too_big, "text": "TOO BIG FOR THE DRONES", "ok": false}
	if busy:
		# They are carrying another part: say so, and how long, instead of showing nothing
		# (Joey, 2026-11-21: "we just get no button and the game looks like its broken ...
		# Lets show a timer if the drones are still in use")
		var left := busy_seconds()
		return {"index": best, "text": "DRONES BUSY\n%d:%02d" % [int(left) / 60, int(left) % 60] if left >= 0.0 else "DRONES BUSY\nAT THEIR SHAFT", "ok": false}
	var p := st.placements[best]
	var mid := WorldCoords.cell_to_px(p.cell) + Vector2(p.size * WorldCoords.TILE_PX) * 0.5
	if not in_reach(mid.x):
		if Game.planet.zone_count > 0:               # their reach is the zone their dock stands in
			return {"index": best, "text": "THE DRONES ARE IN\n%s:\nBRING A SHIP" % Zones.title(Game.fabricator.zone), "ok": false}
		return {"index": best, "text": "OUT OF RANGE", "ok": false}
	var cost := lift_cost(best)
	var short := PackedStringArray()
	for kind: StringName in cost:
		if int(Game.stored.get(kind, 0)) < cost[kind]:
			short.append("%d %s" % [cost[kind], String(kind).to_upper()])
	if not short.is_empty():
		return {"index": best, "text": "NEED %s" % " ".join(short), "ok": false}
	if p.part == &"pod":
		return {"index": best, "text": "REPAIR AND LIFT POD", "ok": true}
	return {"index": best, "text": "REPAIR AND LIFT\n%s" % p.title if crated_where_it_lies(best) else "CALL DRONES", "ok": true}


## Seconds until the drones are free again: what is left of the rise, the shrinking, the
## climb, the flight home and the lowering, at the speeds they move at. -1 when it cannot
## be said: the part is waiting in its shaft for ground to be dug out of its way.
func busy_seconds() -> float:
	if job == null or job.phase <= Phase.STANDING:
		return 0.0
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var speed := maxf(t.drone_carry_speed_tiles * tile, 1.0)
	var left := 0.0
	var cruise := job.cruise_y if job.phase >= Phase.CLIMBING else _cruise_y()
	var rest := rest_px(job.id)
	if job.phase == Phase.PACKING:                   # the crate's shaft is still to come: from where it lies to the ground over it
		left += maxf(job.start.end.y - Game.surface_y(job.start.position.x), 0) / maxf(t.lift_speed_tiles, 0.1)
	if job.phase == Phase.RISING:
		if not job.blocked.is_empty():
			return -1.0
		var out := LiftPath.risen(job.start, floori(job.rise))
		var ground := 1000000
		for x in range(out.position.x, out.end.x):
			ground = mini(ground, Game.surface_y(x))
		left += maxf(out.end.y - ground, 0) / maxf(t.lift_speed_tiles, 0.1)
	if job.phase <= Phase.SHRINKING:
		left += (1.0 - job.shrink) * SHRINK_S
	if job.phase <= Phase.CLIMBING:
		left += maxf(job.pos.y - cruise, 0.0) / speed
	if job.phase <= Phase.CRUISING:
		left += absf(_ring_dx(rest.x, job.pos.x)) / speed
	left += absf(rest.y - (cruise if job.phase < Phase.LOWERING else job.pos.y)) / (speed * 0.6)
	return left


## What calling the drones to placement `index` takes from the ship's store: the lift, and
## for the pod and for one of Joey's whole ships its repair as well (tech spec M4D section 7: "repaired where it lies"; it
## is mended and lifted in one call, so there is no half-repaired pod to remember).
func lift_cost(index: int) -> Dictionary[StringName, int]:
	var t := Game.t
	var all: Dictionary[StringName, int] = {LIFT_RESOURCE: t.lift_ore}
	var part := Game.edits.sampler.structures.placements[index].part
	var repair: Dictionary[StringName, int] = {}
	if part == &"pod" or bool(ShipSpecs.site_spec(part).get("whole", false)):      # the pod, or one of Joey's whole ships: mended where it lies
		repair = t.whole_repair_cost(part)
	for kind: StringName in repair:
		all[kind] = int(all.get(kind, 0)) + repair[kind]
	var cost: Dictionary[StringName, int] = {}
	for kind: StringName in all:
		if all[kind] > 0:
			cost[kind] = all[kind]
	return cost


## What the drones' button should offer this player: {"show", "text", "ok" (a press does
## something), "do" (&"call", &"fabricator" or &"build"), "arg"}. At the fabricator, its
## screen; at the rebuilt ship, the Constructor (whichever is nearer if he is at both);
## elsewhere, a call.
func button_state(player: Astronaut) -> Dictionary:
	var none := {"show": false, "text": "", "ok": false, "do": &"", "arg": null}
	var on_pad := teleport_zone(player)
	if on_pad >= 0:                                  # on a lit teleport pad: the map, to choose another lit ground
		var others := Game.lit_pads.size() > 1
		return {"show": true, "text": "TELEPORT" if others else "TELEPORT\nNO OTHER PAD LIT", "ok": others, "do": &"teleport", "arg": on_pad}
	var reach := Game.t.recharge_radius_px
	var to_ship := Game.ring_distance(player.position, _base_mid) if Game.ship_assembled() and not moving() else INF
	var beside: StandingShip = null                  # a ship on a berth he stands nearer to than to the pad's
	for s in Game.parked:
		var d := Game.ring_distance(player.position, _foot_px(s))
		if not s.arriving and d < to_ship:
			to_ship = d
			beside = s
	var to_fab := Game.ring_distance(player.position, _fab_px() + Vector2(FabricatorBuilder.SIZE) * 0.5) if awake and Game.fabricator.is_set else INF
	if to_fab <= reach and to_fab <= to_ship and not assembling:
		return {"show": true, "text": "FABRICATOR", "ok": true, "do": &"fabricator", "arg": null}
	if to_ship <= reach:                             # a standing ship: BOARD opens its Constructor, where LAUNCH is (Joey, 2026-11-23: "the button says build, even though the ship is already built ... 'Enter ship' Or 'Board'")
		return {"show": true, "text": "BOARD", "ok": true, "do": &"build", "arg": beside}
	if not awake or assembling:
		return none
	var state := call_state(player)                  # with a ship standing too: the sites' parts are fetched after it is built
	if state["index"] < 0:
		return none
	return {"show": true, "text": state["text"], "ok": state["ok"], "do": &"call", "arg": state["index"]}


## The zone whose lit teleport pad this player stands on; -1: none.
const TELEPORT_REACH_TILES := 3.0
func teleport_zone(player: Astronaut) -> int:
	var zone := pad_zone(player)
	return zone if Game.lit_pads.has(zone) else -1


## The zone whose teleport pad, lit or dark, this player stands on; -1: none.
func pad_zone(player: Astronaut) -> int:
	if not LandingGrounds.has(Game.planet):
		return -1
	var tile := float(WorldCoords.TILE_PX)
	var zone := Game.planet.zone_of(floori(player.position.x / tile))
	var col := LandingGrounds.teleport_column(Game.planet, zone, Game.edits.sampler.structures)
	var at := Vector2(col + 0.5, Game.surface_y(col) - 1.0) * tile
	return zone if Game.ring_distance(player.position, at) <= TELEPORT_REACH_TILES * tile else -1


## Moves a player to a zone's teleport pad, if it is lit: astronauts only, with what is in
## the pack (tech spec M5 section 4). False if that pad is dark.
func teleport(player: Astronaut, zone: int) -> bool:
	if not LandingGrounds.has(Game.planet) or not Game.lit_pads.has(zone):
		return false
	var col := LandingGrounds.teleport_column(Game.planet, zone, Game.edits.sampler.structures)
	player.position = WorldCoords.cell_to_px(Vector2i(WorldCoords.wrap_x(col, Game.planet.ring_tiles()), Game.surface_y(col))) + Vector2(WorldCoords.TILE_PX * 0.5, -(Astronaut.HALF_H + 1.0))
	player.velocity = Vector2.ZERO
	Events.drone_news.emit("TELEPORTED TO %s" % Zones.title(zone))
	_play(1.6)
	Save.request_save()
	return true


## A press of the button, with what button_state gave. False if nothing came of it.
func press(what: StringName, arg: Variant) -> bool:
	match what:
		&"call":
			return call_to(int(arg))
		&"fabricator":
			Events.fabricator_requested.emit()
			return true
		&"teleport":
			Events.teleport_requested.emit()
			return true
		&"build":
			Game.hand = arg as StandingShip          # the ship he is beside: one on a berth, or (null) the build pad's
			Events.constructor_requested.emit()
			return true
	return false


## Pays for the repair of a part on the blueprint out of the ship's store (the
## fabricator's screen has placed it). A part that costs nothing is simply ready. False if
## it is not waiting for one or the store is short.
func repair(id: StringName) -> bool:
	if Game.fabricator.state(id) != FabricatorState.PLACED:
		return false
	var cost := Game.t.repair_cost(id)
	for kind: StringName in cost:
		if int(Game.stored.get(kind, 0)) < cost[kind]:
			return false
	for kind: StringName in cost:
		Game.stored[kind] = int(Game.stored.get(kind, 0)) - cost[kind]
	Game.fabricator.repair(id)
	if _ids.has(id):
		Game.sections.advance(id, SectionState.REPAIRED)
	Events.section_moved.emit(id)
	if not cost.is_empty():
		Events.resources_stored.emit(0)              # the HUD shows the ship's totals, now lower
		Events.drone_news.emit("%s REPAIRED" % _title(id))
		_play(1.1)
	return true


## True when the blueprint may be built: the plan breaks no rule and every part on it is
## paid for.
func plan_ready() -> bool:
	if not Game.plan.ok():
		return false
	for p in Game.plan.parts:
		if Game.fabricator.state(p.id) != FabricatorState.REPAIRED:
			return false
	return true


## ASSEMBLE: from now on the ship goes together the moment its footprint is clear.
func start_assembly() -> bool:
	if assembling or job != null or Game.ship_assembled() or not plan_ready():
		return false
	_refresh_pad()                                   # the plan as it is now: its footprint is what must be clear
	assembling = true
	_try_assemble()
	return true


## TAKE APART (the fabricator's screen): the standing ship goes back into the fabricator
## as its parts, repaired, for nothing; its fitted modules go back to the store; the pad is
## bare. False if no ship stands.
func take_apart() -> bool:
	if not Game.ship_assembled() or assembling or moving():      # `assembling` covers a build under way
		return false
	var in_ship: Array[StringName] = []              # the crashed ship's sections that are in this one
	for id in _ids:
		if Game.sections.stage(id) == SectionState.ASSEMBLED and (Game.parked.is_empty() or Game.plan.find(id) != null):     # (another may hold them, on a berth)
			in_ship.append(id)
	Game.sections.take_apart(in_ship)
	Game.fabricator.ship_built = false
	for y in _ship_rect.size.y:
		for x in _ship_rect.size.x:
			if _ship_solid[y * _ship_rect.size.x + x] != 0:
				Game.set_tile(_ship_rect.position + Vector2i(x, y), WorldGen.Tile.AIR, -1)
	for i in Game.ship.hull.slot_count():
		var module := Game.ship.remove(i)
		if module != null:
			Game.ship_parts.add(module)
	Game.fabricator.base_taken = true
	for p in Game.plan.parts:                        # every part of it, paid for; the plan stays on the blueprint
		Game.fabricator.hold_repaired(p.id)
	Events.section_lifted.emit(Game.edits.sampler.structures.placements.size())     # the ship's art goes
	for id in _ids:
		Events.section_moved.emit(id)
	Events.ship_changed.emit()
	Events.drone_news.emit("SHIP TAKEN APART")
	_play(0.8)
	return true


## The ground inside the ship's footprint that is not the base itself, and the ground
## where a whole ship's picture reaches past its solid tiles (_ship_drawn).
func _assembly_blocked() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var st := Game.edits.sampler.structures
	for y in _ship_rect.size.y:
		for x in _ship_rect.size.x:
			var cell := _ship_rect.position + Vector2i(x, y)
			if _ship_solid[y * _ship_rect.size.x + x] != 0 and Game.is_solid(cell) and st.index_at(cell) != 0:
				out.append(cell)
	for at in _ship_drawn:
		var cell := WorldCoords.wrap_cell(_ship_rect.position + at, Game.planet.ring_tiles())
		if Game.is_solid(cell) and st.index_at(cell) != 0:
			out.append(cell)
	return out


func _try_assemble() -> void:
	_lit = _assembly_blocked()
	if not _lit.is_empty() or _someone_in_the_way():
		if _tick % 180 < LOOK_TICKS:                 # said again every three seconds
			Events.drone_news.emit("CLEAR THE LIT GROUND" if not _lit.is_empty() else "STAND CLEAR OF THE SHIP")
		return
	_start_build()


## True while a player is in or right beside the ship's footprint.
func _someone_in_the_way() -> bool:
	var tile := float(WorldCoords.TILE_PX)
	var keep_out := Rect2(Vector2(_ship_rect.position) * tile, Vector2(_ship_rect.size) * tile).grow(tile)
	for p in Game.players:
		if keep_out.has_point(Vector2(_base_mid.x + _ring_dx(p.position.x, _base_mid.x), p.position.y)):
			return true
	return false


## The pad is clear: the build begins. The base, if it still stands as the world made it,
## leaves the ground for good (its tiles go; from here it is a picture in the beams, and
## the pad is as a ship taken apart leaves it) and is lifted to its place first; then each
## other section is drawn in, bottom first.
func _start_build() -> void:
	var st := Game.edits.sampler.structures
	var base := st.placements[0]
	var standing := not Game.fabricator.base_taken
	var lifted := standing and Game.plan.find(&"base") != null     # into the ship; otherwise it is simply crated
	if standing:
		for y in base.size.y:
			for x in base.size.x:
				if base.solid[y * base.size.x + x] != 0:
					Game.set_tile(base.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
		Game.fabricator.base_taken = true
		Events.section_lifted.emit(0)                # the base's art goes from the terrain
		Events.section_moved.emit(&"base")
	_build.clear()
	_build_s = 0.0
	_lit.clear()
	var at := 0.0
	var by_height: Array[ShipPlan.Part] = Game.plan.parts.duplicate()      # from the bottom up, left to right
	by_height.sort_custom(func(a: ShipPlan.Part, b: ShipPlan.Part) -> bool:
		var low_a := a.at.y + a.size().y
		var low_b := b.at.y + b.size().y
		return low_a > low_b or (low_a == low_b and a.at.x < b.at.x))
	var order: Array[StringName] = []
	for p in by_height:
		order.append(p.id)
	if lifted:                                       # the base first, whole
		order.erase(&"base")
		order.push_front(&"base")
	for id in order:
		var step := BuildStep.new()
		step.id = id
		step.from_s = at
		step.lift = lifted and id == &"base"
		step.layer = Game.plan.parts.find(Game.plan.find(id))
		step.length_s = BASE_LIFT_S if step.lift else minf(BUILD_STEP_S, BUILD_MOST_S / order.size())
		at += step.length_s
		_build.append(step)
	for i in list.size():
		list[i].slot = i if i < BUILD_WORKERS else -1
	_play(0.9)
	Events.drone_news.emit("BUILDING THE SHIP")


## The build goes on while nobody is in the way; when the last section is done the
## pictures become the ship.
func _work_build(delta: float) -> void:
	if _someone_in_the_way():
		if _tick % 180 == 0:
			Events.drone_news.emit("STAND CLEAR OF THE SHIP")
		return
	var before := _build_step()
	_build_s += delta
	var last := _build[_build.size() - 1]
	if _build_s >= last.from_s + last.length_s:
		_finish_build()
	elif _build_step() != before:
		_play(1.0 + 0.15 * _build.find(_build_step()))   # a rising note as each section begins


## The step being worked on now.
func _build_step() -> BuildStep:
	var now := _build[0]
	for step in _build:
		if _build_s >= step.from_s:
			now = step
	return now


## How far a step has got, 0 to 1.
func _build_done(step: BuildStep) -> float:
	return clampf((_build_s - step.from_s) / step.length_s, 0.0, 1.0)


## Where a section's hull is in the standing ship: its top-left, world px.
func _built_px(id: StringName) -> Vector2:
	return Vector2(_ship_rect.position) * float(WorldCoords.TILE_PX) + Vector2(_places[id]) * (HullBuilder.CELL * 0.5)


## The pictures become the whole ship: tiles, with its own art.
func _finish_build() -> void:
	var st := Game.edits.sampler.structures
	_build.clear()
	for d in list:
		d.slot = -1
	var in_ship: Array[StringName] = []              # the crashed ship's sections that are in this one
	var gone: Array[StringName] = []
	for p in Game.plan.parts:
		gone.append(p.id)
		if _ids.has(p.id):
			in_ship.append(p.id)
	Game.sections.assemble(in_ship)
	Game.fabricator.release(gone)                    # those parts are the ship now; the rest stay in the list
	Game.fabricator.ship_built = true
	ArtProvider.rebuild_ship()                       # the plan drawn as one hull, cut into the ship's tiles
	Game.refresh_ship_hull()                         # and its slots and numbers
	Game.ship.fresh = false                          # built: from here its fuel is what is in its tank
	for y in _ship_rect.size.y:
		for x in _ship_rect.size.x:
			if _ship_solid[y * _ship_rect.size.x + x] != 0:
				Game.set_tile(_ship_rect.position + Vector2i(x, y), WorldGen.Tile.WRECK, -1)
	assembling = false
	_set_dock()
	Events.section_lifted.emit(st.placements.size()) # the ship's art is drawn
	for id in _ids:
		Events.section_moved.emit(id)
	Events.ship_assembled.emit()
	Events.drone_news.emit("SHIP REBUILT")
	_fanfare.volume_db = Game.t.sfx_volume_db
	_fanfare.play()


func _in_ship(cell: Vector2i) -> bool:
	var d := Vector2i(posmod(cell.x - _ship_rect.position.x, Game.planet.ring_tiles()), cell.y - _ship_rect.position.y)
	return d.x < _ship_rect.size.x and d.y >= 0 and d.y < _ship_rect.size.y and _ship_solid[d.y * _ship_rect.size.x + d.x] != 0


## True if the drones can lift placement `index`: one of the crashed ship's buried
## sections, a site that holds a part (M4D step 16), or the pod (step 15). Not the base or the loot wreck.
func liftable(index: int) -> bool:
	var placed := Game.edits.sampler.structures.placements
	if index < 1 or index >= placed.size():
		return false
	return not Structures.is_site(index) or ShipSpecs.is_part_kind(placed[index].part)


## True if placement `index` is a whole ship of Joey's: the drones shrink it to its crate
## where it lies and the crate goes up a narrow shaft, instead of the whole thing rising
## up one as wide as itself (docs/tech-spec-ships.md section 4). The pod is not: it is in
## saves, and its shaft is only 4 wide.
func crated_where_it_lies(index: int) -> bool:
	var p := Game.edits.sampler.structures.placements[index]
	return ShipSpecs.crated(ShipSpecs.site_spec(p.part))


## A part's name in the player's words: a section's or a site's title, or its id.
func _title(id: StringName) -> String:
	var placed := Game.edits.sampler.structures.find(id)
	if placed != null:
		return placed.title
	return String((ShipSpecs.library().get(id, {}) as Dictionary).get("name", String(id).to_upper()))


## Sends them to section `index` (as call_state gave it). False if they cannot go.
func call_to(index: int) -> bool:
	var st := Game.edits.sampler.structures
	if not awake or (job != null and (job.phase > Phase.STANDING or job.index == index)) or not liftable(index) \
			or Game.sections.stage(st.placements[index].id) != SectionState.DUG_OUT:
		return false
	if Game.planet.zone_count > 0 and not in_reach((st.placements[index].cell.x + st.placements[index].size.x * 0.5) * WorldCoords.TILE_PX):
		return false                                 # in another zone than their dock (on a planet with none, the button alone says OUT OF RANGE, as it was)
	_begin(index, Phase.GOING, 0.0)
	_play(1.5)
	Events.drone_news.emit("DRONES COMING")
	return true


func _begin(index: int, phase: int, rise: float) -> void:
	var p := Game.edits.sampler.structures.placements[index]
	job = Job.new()
	job.index = index
	job.id = p.id
	job.phase = phase
	job.start = LiftPath.start_rect(p.cell, p.size)
	if crated_where_it_lies(index):                  # its crate's place and shaft, not its own
		job.whole = true
		job.start = LiftPath.crate_rect(p.cell, p.size)
		job.lying = WorldCoords.cell_to_px(p.cell) + Vector2(p.size * WorldCoords.TILE_PX) * 0.5
		job.shrink = 1.0 if phase >= Phase.RISING else 0.0     # picked up mid-lift, it is its crate already
	job.carry = job.start.size
	job.rise = rise
	job.workers = clampi(job.carry.x, 2, list.size())
	for i in list.size():
		list[i].slot = i if i < job.workers else -1
	_place_load()


# ---- the job ----

func _work(delta: float) -> void:
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var top_row := -Game.planet.highest_ground() - 2
	match job.phase:
		Phase.GOING:
			var there := true
			for d in list:
				var goal := _goal(d)                   # the short way round: the base and the part may be either side of the seam
				there = there and (d.slot < 0 or Vector2(_ring_dx(goal.x, d.pos.x), goal.y - d.pos.y).length() <= ARRIVED_PX)
			if there:
				job.phase = Phase.STANDING
		Phase.STANDING:
			if _tick % LOOK_TICKS == 0:
				job.blocked = LiftPath.blocked(job.start, t.lift_look_rows, _in_the_way)
				if LiftPath.fits(job.start, _in_the_way):
					_lift_out()
		Phase.PACKING:                               # a whole ship shrinks to its crate where it lies
			job.shrink = minf(job.shrink + delta / SHRINK_S, 1.0)
			var crate_at := (Vector2(job.start.position) + Vector2(job.start.size) * 0.5) * tile
			job.pos = job.lying.lerp(crate_at, smoothstep(0.0, 1.0, job.shrink))
			if job.shrink >= 1.0:
				job.phase = Phase.RISING
				_place_load()
				Events.drone_news.emit("%s PACKED" % _title(job.id))
		Phase.RISING:
			var rect := LiftPath.risen(job.start, floori(job.rise))
			if _tick % LOOK_TICKS == 0:
				job.blocked = LiftPath.blocked(rect, t.lift_look_rows, _in_the_way)
			var target := floorf(job.rise) + LiftPath.may_rise(rect, t.lift_clearance, 1, top_row, _in_the_way)
			if target > job.rise:
				var before := floori(job.rise)
				job.rise = minf(job.rise + t.lift_speed_tiles * delta, target)
				Game.sections.set_rise(job.id, job.rise)
				if floori(job.rise) != before:
					Events.section_moved.emit(job.id)                # worth a save: it is a tile further up
			_place_load()
			var out := LiftPath.risen(job.start, floori(job.rise))
			var ground := 1000000                                    # the highest ground under it
			for x in range(out.position.x, out.end.x):
				ground = mini(ground, Game.surface_y(x))
			if out.end.y <= ground and LiftPath.open_sky(out, top_row, _in_the_way):
				job.blocked.clear()
				job.phase = Phase.SHRINKING
				_play(1.8)
		Phase.SHRINKING:
			job.shrink = minf(job.shrink + delta / SHRINK_S, 1.0)
			if job.shrink >= 1.0:                    # a crate: two drones take it, the rest go home
				job.workers = mini(CRATE_WORKERS, list.size())
				for d in list:
					if d.slot >= job.workers:
						d.slot = -1
				job.cruise_y = _cruise_y()
				job.phase = Phase.CLIMBING
				if not job.whole:                    # a whole ship was packed before it rose
					Events.drone_news.emit("%s PACKED" % _title(job.id))
		Phase.CLIMBING:
			job.pos.y = maxf(job.pos.y - t.drone_carry_speed_tiles * tile * delta, job.cruise_y)
			if job.pos.y <= job.cruise_y:
				job.phase = Phase.CRUISING
		Phase.CRUISING:
			var dx := _ring_dx(rest_px(job.id).x, job.pos.x)
			var step := t.drone_carry_speed_tiles * tile * delta
			job.pos.x = fposmod(job.pos.x + clampf(dx, -step, step), float(Game.planet.ring_px()))
			if absf(dx) <= step:
				job.phase = Phase.LOWERING
		Phase.LOWERING:
			var rest := rest_px(job.id)
			job.pos.x = fposmod(job.pos.x + _ring_dx(rest.x, job.pos.x), float(Game.planet.ring_px()))
			job.pos.y = move_toward(job.pos.y, rest.y, t.drone_carry_speed_tiles * tile * 0.6 * delta)
			if is_equal_approx(job.pos.y, rest.y):
				_deliver()


## The part is stood up and taken out of the ground: its tiles go, it is in the beam, the
## lift is paid for, and a beacon marks where it lay.
func _lift_out() -> void:
	var st := Game.edits.sampler.structures
	var p := st.placements[job.index]
	Game.sections.advance(job.id, SectionState.IN_BEAM)
	var cost := lift_cost(job.index)
	for kind: StringName in cost:
		Game.stored[kind] = maxi(int(Game.stored.get(kind, 0)) - cost[kind], 0)
	Game.sections.add_beacon(WorldCoords.wrap_cell(p.cell + p.size / 2, Game.planet.ring_tiles()))
	for y in p.size.y:
		for x in p.size.x:
			if p.solid[y * p.size.x + x] != 0:
				Game.set_tile(p.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
	job.phase = Phase.PACKING if job.whole else Phase.RISING
	job.blocked.clear()
	if job.whole:
		job.pos = job.lying
	_place_load()
	_play(0.7)
	Events.section_lifted.emit(job.index)
	Events.section_moved.emit(job.id)
	Events.drone_news.emit("LIFTING THE %s" % _title(job.id))


func _deliver() -> void:
	Game.sections.advance(job.id, SectionState.AT_BASE)
	Game.fabricator.hold(job.id)
	Events.section_moved.emit(job.id)
	Events.drone_news.emit("%s IN THE FABRICATOR" % _title(job.id))
	_play(1.25)
	job = null
	for d in list:
		d.slot = -1


## Solid ground for the lift: the world as it is, less the part's own tiles (they go with it).
func _in_the_way(cell: Vector2i) -> bool:
	return Game.is_solid(cell) and Game.edits.sampler.structures.index_at(cell) != job.index


## The load's middle while it is in its shaft, from how far it has risen.
func _place_load() -> void:
	if job.phase > Phase.RISING or job.phase == Phase.PACKING:
		return
	var tile := float(WorldCoords.TILE_PX)
	job.pos = Vector2(job.start.position) * tile + Vector2(job.start.size) * tile * 0.5 - Vector2(0.0, job.rise * tile)


## The height to carry at: Tunables.drone_carry_height tiles clear of the highest ground
## between the shaft and the base, the short way round.
func _cruise_y() -> float:
	var tile := WorldCoords.TILE_PX
	var from := floori(job.pos.x / tile)
	var span := roundi(_ring_dx(rest_px(job.id).x, job.pos.x) / tile)
	var highest := Game.surface_y(from)
	for i in range(0, absi(span) + 1, 2):
		highest = mini(highest, Game.surface_y(from + i * signi(span)))
	return minf((highest - Game.t.drone_carry_height) * tile - _load_px().y * 0.5, job.pos.y)


## The load's size as it is now, px: the part as carried, shrinking to its crate.
func _load_px() -> Vector2:
	if job.whole and job.phase <= Phase.PACKING:     # the whole ship as it lies, shrinking
		return (Vector2(Game.edits.sampler.structures.placements[job.index].size) * float(WorldCoords.TILE_PX)).lerp(Vector2(CrateBuilder.SIZE), job.shrink)
	return (Vector2(job.carry) * float(WorldCoords.TILE_PX)).lerp(Vector2(CrateBuilder.SIZE), job.shrink)


## The ship standing on the pad, or being built there, as it is drawn: its footprint and
## the engines under it, world px. No area when the pad is bare. What the camera frames.
## With ships on the berths too: the one nearest `near` (a player's place).
func ship_frame(near: Vector2 = Vector2.INF) -> Rect2:
	var tile := float(WorldCoords.TILE_PX)
	var out := Rect2()
	var best := INF
	if (Game.ship_assembled() or assembling) and not moving():
		out = Rect2(Vector2(_ship_rect.position) * tile, Vector2(_ship_rect.size) * tile + Vector2(0.0, 24.0))
		best = Game.ring_distance(near, out.get_center()) if near != Vector2.INF else 0.0
	for s in Game.parked:
		if s.arriving or near == Vector2.INF:
			continue
		var box := Rect2(Vector2(s.cell) * tile, Vector2(s.footprint()["size"]) * tile + Vector2(0.0, 24.0))
		var d := Game.ring_distance(near, box.get_center())
		if d < best:
			best = d
			out = box
	return out


# ---- a ship moved between the build pad and a berth (tech spec M5 step 16; Joey's choice, 2026-11-22) ----

const MOVE_S := 3.0               # the carry, pad to berth or back
const MOVE_UP_TILES := 6.0        # how high over the straight line it is carried at the middle of the way
var _move: Dictionary = {}        # the carry under way: {"s", "to_pad", "from", "to" (the picture's top-left, world px), "tex", "t"}; empty: none


func moving() -> bool:
	return not _move.is_empty()


## Where a parked ship's Constructor is opened from and its recharge ring is: the middle
## of the foot of its hull, world px.
func _foot_px(s: StandingShip) -> Vector2:
	var size: Vector2i = s.footprint()["size"]
	return (Vector2(s.cell) + Vector2(size.x * 0.5, size.y - 2.0)) * float(WorldCoords.TILE_PX)


## Why the ship on the build pad cannot be moved to a berth now; "" if it can.
func berth_refusal() -> String:
	if not LandingGrounds.has(Game.planet):
		return "NO BERTHS HERE"
	if not Game.fabricator.ship_built or assembling or moving():
		return "NO SHIP ON THE PAD"
	if job != null and job.phase > Phase.STANDING:
		return "THE DRONES ARE BUSY"
	if fuelling:
		return "FUELLING"
	if Game.free_berth(Game.fabricator.zone) == &"":
		return "BOTH BERTHS ARE TAKEN"
	return ""


## MOVE SHIP TO BERTH (the fabricator's screen): the drones carry the ship that stands
## on the build pad to the first free berth, as it is: its modules and its fuel stay in
## it. The pad is bare and the blueprint empty, for the next ship. False if it cannot be.
## `carried` false: it is simply there (the base is leaving this ground: move_base).
func move_to_berth(carried: bool = true) -> bool:
	var why := berth_refusal()
	if why != "":
		Events.drone_news.emit(why)
		return false
	var tile := float(WorldCoords.TILE_PX)
	var s := StandingShip.new()
	s.plan = Game.plan
	s.ship = Game.ship
	s.zone = Game.fabricator.zone
	s.place = Game.free_berth(s.zone)
	ArtProvider.add_parked(s)                        # its own picture and where it will stand
	if carried and _someone_in(Rect2i(s.cell, s.footprint()["size"])):
		Events.drone_news.emit("STAND CLEAR OF THE BERTH")
		return false
	var from := Vector2(_ship_rect.position) * tile - Vector2(ArtProvider.ship_origin())
	# off the pad: its tiles go, as when a ship is taken apart, but nothing comes back to the fabricator
	Game.fabricator.ship_built = false
	Game.fabricator.base_taken = true
	for y in _ship_rect.size.y:
		for x in _ship_rect.size.x:
			if _ship_solid[y * _ship_rect.size.x + x] != 0:
				Game.set_tile(_ship_rect.position + Vector2i(x, y), WorldGen.Tile.AIR, -1)
	Events.section_lifted.emit(Game.edits.sampler.structures.placements.size())     # the pad's art goes
	Game.plan = ShipPlan.new()                       # the blueprint is empty, and a new ship is the fabricator's
	Game.ship = Ship.new(s.ship.hull)
	Game.ship.fresh = true                           # whatever is built next starts with a full tank
	Game.refresh_ship_hull()
	if Game.hand == null:
		Game.hand = s                                # a Constructor that is open goes on showing this ship
	if not Game.park(s, carried):
		push_error("the ship could not be given its berth")
	if not carried:
		return true
	_move = {"s": s, "to_pad": false, "from": from, "to": Vector2(s.cell) * tile - Vector2(ArtProvider.parked_origin(s)), "tex": ArtProvider.parked_texture(s), "t": 0.0}
	for id in _ids:
		Events.section_moved.emit(id)                # worth a save
	Events.drone_news.emit("MOVING THE SHIP TO %s" % _berth_name(s.place))
	_play(0.9)
	return true


func _berth_name(place: StringName) -> String:
	return "BERTH %d" % (StandingShip.BERTHS.find(place) + 1)


## Why a ship on a berth cannot be moved to the build pad now; "" if it can.
func pad_refusal(s: StandingShip) -> String:
	if not Game.parked.has(s) or s.arriving or moving():
		return "NO SUCH SHIP"
	if s.zone != Game.fabricator.zone:
		return "THE FABRICATOR IS IN %s" % Zones.title(Game.fabricator.zone)
	if Game.ship_assembled() or assembling:
		return "A SHIP IS ON THE PAD"
	if not Game.plan.parts.is_empty():
		return "CLEAR THE BLUEPRINT FIRST"
	if job != null and job.phase > Phase.STANDING:
		return "THE DRONES ARE BUSY"
	if fuelling:
		return "FUELLING"
	return ""


## MOVE TO BUILD PAD (a parked ship's Constructor): the drones carry it back to the pad,
## where it is the fabricator's ship again and can be taken apart. The pad must be bare
## and the blueprint empty. Whatever was fitted in the fabricator's own (unbuilt) ship
## goes back to the store.
func move_to_pad(s: StandingShip) -> bool:
	var why := pad_refusal(s)
	if why != "":
		Events.drone_news.emit(why)
		return false
	var tile := float(WorldCoords.TILE_PX)
	var from := Vector2(s.cell) * tile - Vector2(ArtProvider.parked_origin(s))
	var tex := ArtProvider.parked_texture(s)
	Game.unpark(s)
	for i in Game.ship.hull.slot_count():
		var module := Game.ship.remove(i)
		if module != null:
			Game.ship_parts.add(module)
	Game.plan = s.plan
	Game.ship = s.ship
	if Game.hand == s:
		Game.hand = null                             # it is the pad's ship now
	Game.fabricator.ship_built = true
	ArtProvider.pad_hidden = true                    # until it is set down
	ArtProvider.rebuild_ship()
	_refresh_pad()
	if _someone_in_the_way():
		Events.drone_news.emit("STAND CLEAR OF THE PAD")     # it comes down all the same: he is pushed out as by any ship that is built
	_move = {"s": s, "to_pad": true, "from": from, "to": Vector2(_ship_rect.position) * tile - Vector2(ArtProvider.ship_origin()), "tex": tex, "t": 0.0}
	Events.ship_changed.emit()
	Events.drone_news.emit("MOVING THE SHIP TO THE BUILD PAD")
	_play(0.9)
	return true


## The pad's ship stands as its plan says: every solid tile of it. At the end of a move
## to the pad, and for a loaded game saved in the middle of one.
func _stand_on_pad() -> void:
	ArtProvider.pad_hidden = false
	for y in _ship_rect.size.y:
		for x in _ship_rect.size.x:
			if _ship_solid[y * _ship_rect.size.x + x] != 0:
				Game.set_tile(_ship_rect.position + Vector2i(x, y), WorldGen.Tile.WRECK, -1)
	_set_dock()
	Events.section_lifted.emit(Game.edits.sampler.structures.placements.size())
	Events.ship_changed.emit()


func _work_move(delta: float) -> void:
	_move["t"] = float(_move["t"]) + delta
	if float(_move["t"]) < _move_s():
		return
	var s: StandingShip = _move["s"]
	var to_pad: bool = _move["to_pad"]
	_move = {}
	if to_pad:
		_stand_on_pad()
		Events.drone_news.emit("THE SHIP IS ON THE BUILD PAD")
	else:
		Game.arrive(s)
		Events.drone_news.emit("THE SHIP IS ON %s" % _berth_name(s.place))
		if Game.light_pad(s.zone):                   # carried to a ground no ship had stood on: its pad lights, as for a landing
			Events.drone_news.emit("TELEPORT PAD LIT IN %s" % Zones.title(s.zone))
		if s.zone != Game.fabricator.zone and base_refusal(s.zone) == "":
			move_base(s.zone)                        # and the base follows it there
	for id in _ids:
		Events.section_moved.emit(id)                # worth a save
	_play(1.2)


func _move_s() -> float:
	return MOVE_S


# ---- the join: leaving for a flight, and touchdown in the digging world (tech spec M5 section 5, step 18) ----



## Why a ship cannot be launched now; "" if it can. `s`: a parked ship, or null: the pad's.
func launch_refusal(s: StandingShip) -> String:
	if not LandingGrounds.has(Game.planet):
		return "NO GROUND"
	if moving() or assembling or fuelling:
		return "THE DRONES ARE BUSY"
	if lifting():
		return "THE DRONES ARE BUSY WITH A LIFT"
	if s == null and not Game.fabricator.ship_built:
		return "NO SHIP ON THE PAD"
	if s != null and (not Game.parked.has(s) or s.arriving):
		return "NO SUCH SHIP"
	return ""


## LAUNCH (the Constructor), on a planet of zones: the ship in hand leaves the digging
## world. Its tiles go and the flight scene opens at once with it standing on the ground
## of the zone it left (Game.flight), for the player to launch. It is still the
## pad's ship, or still in Game.parked, all the while: a game closed in flight comes back
## with it standing where it was.
func lift_off() -> bool:
	var s: StandingShip = Game.hand if Game.parked.has(Game.hand) else null
	var why := launch_refusal(s)
	if why != "":
		Events.drone_news.emit(why)
		return false
	if s != null:
		var fp := s.footprint()
		s.arriving = true                            # not drawn on its berth while it is away
		for y in int(fp["size"].y):
			for x in int(fp["size"].x):
				if (fp["solid"] as PackedByteArray)[y * int(fp["size"].x) + x] != 0:
					Game.set_tile(s.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
		Events.section_lifted.emit(s.art - 1)
		Game.flight = {"ship": s, "from": s.zone, "place": s.place, "col": s.cell.x + int(fp["size"].x) / 2}
	else:
		ArtProvider.pad_hidden = true
		for y in _ship_rect.size.y:
			for x in _ship_rect.size.x:
				if _ship_solid[y * _ship_rect.size.x + x] != 0:
					Game.set_tile(_ship_rect.position + Vector2i(x, y), WorldGen.Tile.AIR, -1)
		Events.section_lifted.emit(Game.edits.sampler.structures.placements.size())
		Game.flight = {"ship": null, "from": Game.fabricator.zone, "place": StandingShip.BUILD}
	# Straight to the flight, the ship on the ground there for the player to launch himself
	# (Joey, 2026-11-23: a lift-off shown here first "puts the player in a launch that
	# hasn't been done yet").
	Events.ship_changed.emit()
	Game.fly_built = true
	get_tree().change_scene_to_file.call_deferred("res://space/launch_toy.tscn")
	return true


## Back from a flight (Game.flight_arriving): the ship stands on its place, with the fuel
## it landed with. Nothing is shown of it coming down: that was the flight's to show, and
## a flight left before lift-off has no landing at all (Joey, 2026-11-23). In the zone it left that is where it stood.
## In another it is a berth of that zone's ground: the pad's ship becomes a parked one
## there, and the fabricator's next ship is a new one. Once it stands, the base follows it.
func _begin_arrival() -> void:
	var f := Game.flight
	var s: StandingShip = f.get("ship")
	var zone := int(f["to"])
	var at: StringName = f["at"]
	f["landing"] = true
	if s != null and not Game.parked.has(s):
		s = null                                     # (it cannot be: a parked ship in flight stays in the list)
	var ship := s.ship if s != null else Game.ship
	ship.fuel = clampf(float(f.get("fuel", ship.fuel)), 0.0, ship.hull.fuel)
	var to_pad := s == null and at == StandingShip.BUILD and zone == Game.fabricator.zone
	if to_pad:                                       # the pad's ship, back on its pad
		pass
	else:
		if s == null:                                # the pad's ship lands away: it is a parked ship from here
			s = StandingShip.new()
			s.plan = Game.plan
			s.ship = Game.ship
			Game.fabricator.ship_built = false
			Game.fabricator.base_taken = true
			ArtProvider.pad_hidden = false
			Game.plan = ShipPlan.new()
			Game.ship = Ship.new(s.ship.hull)
			Game.ship.fresh = true
			Game.refresh_ship_hull()
			s.arriving = true
			Game.parked.append(s)
			Game.hand = s
			f["ship"] = s
		if at == StandingShip.OPEN and f.has("x"):   # it came down in the open: it stands there
			s.zone = zone
			s.place = at
			s.col = int(f["x"])
			s.placed = false
			s.art = -1
		elif s.zone != zone or s.place != at or s.art < 0:
			s.zone = zone
			s.place = at
			s.art = -1                               # a picture standing in its new place
		s.arriving = true
		ArtProvider.add_parked(s)
		_stand_clear(Rect2i(s.cell, s.footprint()["size"]))
	if bool(f.get("towed", false)):
		Events.drone_news.emit("TOWED BACK TO %s" % Zones.title(zone))
	_landed(s, to_pad)                               # it simply stands there: the landing was seen in the flight (Joey, 2026-11-23)


## A player standing where a ship is about to stand is put beside it, on the ground east of it.
func _stand_clear(cells: Rect2i) -> void:
	var tile := float(WorldCoords.TILE_PX)
	for p in Game.players:
		var at := Vector2i(floori(p.position.x / tile), floori(p.position.y / tile))
		var dx := posmod(at.x - cells.position.x + 2, Game.planet.ring_tiles())
		if dx < cells.size.x + 4 and at.y >= cells.position.y - 2 and at.y <= cells.end.y + 4:
			var col := cells.end.x + LandingGrounds.STAND_CLEAR
			p.position = WorldCoords.cell_to_px(Vector2i(WorldCoords.wrap_x(col, Game.planet.ring_tiles()), Game.ground_row(col))) + Vector2(tile * 0.5, -(Astronaut.HALF_H + 1.0))
			p.velocity = Vector2.ZERO


# ---- RECALL: a ship in the open is brought to a berth (step 22b; Joey, 2026-11-23: "a recall button to the berthing area that lets a user get the ship back") ----

## The ships that stand in the open, the nearest to the fabricator first.
func open_ships() -> Array[StandingShip]:
	var out: Array[StandingShip] = []
	for s in Game.parked:
		if s.place == StandingShip.OPEN and not s.arriving:
			out.append(s)
	var tile := float(WorldCoords.TILE_PX)
	out.sort_custom(func(a: StandingShip, b: StandingShip) -> bool:
		return absf(_ring_dx(a.cell.x * tile, _dock.x)) < absf(_ring_dx(b.cell.x * tile, _dock.x)))
	return out


## Why no ship can be recalled now; "" if one can.
func recall_refusal() -> String:
	if open_ships().is_empty():
		return "NO SHIP IN THE OPEN"
	if not awake or assembling or moving() or fuelling or lifting():
		return "THE DRONES ARE BUSY"
	if Game.free_berth(Game.fabricator.zone) == &"":
		return "BOTH BERTHS ARE TAKEN"
	return ""


## RECALL (the fabricator's screen): the drones bring the nearest ship that stands in the
## open, from wherever on the planet it is, to a free berth of the fabricator's ground,
## as it is: its modules and its fuel. Free.
func recall() -> bool:
	var why := recall_refusal()
	if why != "":
		Events.drone_news.emit(why)
		return false
	_carry_to_berth(open_ships()[0], Game.fabricator.zone)
	return true


## Why a ship that stands in the open cannot be carried to a berth of the zone it is in;
## "" if it can.
func berth_here_refusal(s: StandingShip) -> String:
	if s == null or not Game.parked.has(s) or s.arriving or s.place != StandingShip.OPEN:
		return "NO SUCH SHIP"
	if not awake or assembling or moving() or fuelling or lifting():
		return "THE DRONES ARE BUSY"
	if Game.free_berth(s.zone) == &"":
		return "BOTH BERTHS ARE TAKEN"
	return ""


## MOVE TO BERTH (the Constructor of a ship in the open; Joey, 2026-11-29: his ship stood
## empty on the rocks beside a ground the base had never come to, with no fuel to be had
## and no way to a berth but a teleport home and RECALL): the drones carry it to a free
## berth of the zone it stands in, as it is. Free. The base follows it there, as it
## follows a landing, so it can be fuelled.
func to_berth_here(s: StandingShip) -> bool:
	var why := berth_here_refusal(s)
	if why != "":
		Events.drone_news.emit(why)
		return false
	_carry_to_berth(s, s.zone)
	return true


## A ship in the open is taken up and carried to a free berth of `zone`.
func _carry_to_berth(s: StandingShip, zone: int) -> void:
	var tile := float(WorldCoords.TILE_PX)
	var fp := s.footprint()
	for y in int(fp["size"].y):
		for x in int(fp["size"].x):
			if (fp["solid"] as PackedByteArray)[y * int(fp["size"].x) + x] != 0:
				Game.set_tile(s.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
	Events.section_lifted.emit(s.art - 1)
	s.arriving = true
	s.zone = zone
	s.place = Game.free_berth(s.zone)
	s.art = -1
	ArtProvider.add_parked(s)                        # a picture standing on its berth
	_stand_clear(Rect2i(s.cell, fp["size"]))
	var to := Vector2(s.cell) * tile - Vector2(ArtProvider.parked_origin(s))
	_move = {"s": s, "to_pad": false, "from": to + Vector2(-34.0 * tile, -26.0 * tile), "to": to, "tex": ArtProvider.parked_texture(s), "t": 0.0}     # in from the sky to the west, carried
	Events.ship_changed.emit()
	for id in _ids:
		Events.section_moved.emit(id)                # worth a save
	Events.drone_news.emit("RECALLING THE SHIP TO %s" % _berth_name(s.place))
	_play(0.9)


## It is down: it stands, and the base comes to it if it is in another zone.
func _landed(s: StandingShip, to_pad: bool) -> void:
	var zone := int(Game.flight.get("to", Game.fabricator.zone))
	Game.flight = {}
	Game.fly_built = false
	if to_pad:
		_stand_on_pad()
	else:
		Game.arrive(s)
	_play(1.2)
	var open := s != null and s.place == StandingShip.OPEN
	if not open and Game.light_pad(zone):            # the first ship to land on this ground lights its teleport pad
		Events.drone_news.emit("TELEPORT PAD LIT IN %s" % Zones.title(zone))
	if zone != Game.fabricator.zone and not open:    # the base follows a ship to a ground, not into the open
		var why := base_refusal(zone)
		if why == "":
			move_base(zone)
		else:
			Events.drone_news.emit("THE BASE STAYS IN %s: %s" % [Zones.title(Game.fabricator.zone), why])
	for id in _ids:
		Events.section_moved.emit(id)                # worth a save
	Save.request_save()


## Where the carried ship's picture is now (its top-left, world px): an arc from where it
## stood to where it will stand, eased at both ends.
func _move_px() -> Vector2:
	var from: Vector2 = _move["from"]
	var to: Vector2 = _move["to"]
	var k := smoothstep(0.0, 1.0, clampf(float(_move["t"]) / _move_s(), 0.0, 1.0))
	return Vector2(from.x + _ring_dx(to.x, from.x) * k, lerpf(from.y, to.y, k) - sin(k * PI) * MOVE_UP_TILES * WorldCoords.TILE_PX)


## True while a player is inside or right beside a rectangle of cells.
func _someone_in(cells: Rect2i) -> bool:
	var tile := float(WorldCoords.TILE_PX)
	var keep_out := Rect2(Vector2(cells.position) * tile, Vector2(cells.size) * tile).grow(tile)
	for p in Game.players:
		if keep_out.has_point(Vector2(keep_out.get_center().x + _ring_dx(p.position.x, keep_out.get_center().x), p.position.y)):
			return true
	return false


## A recharge ring at every ship on a berth, as at the pad's: made and taken away as the
## ships come and go.
var _ship_points: Dictionary[StandingShip, RechargePoint] = {}
func _refresh_ship_points() -> void:
	for s: StandingShip in _ship_points.keys():
		if not Game.parked.has(s) or s.arriving:
			_ship_points[s].queue_free()
			_ship_points.erase(s)
	for s in Game.parked:
		if not s.arriving and not _ship_points.has(s):
			var point := RechargePoint.new()
			point.position = _foot_px(s)
			add_child(point)
			_ship_points[s] = point


## Where a crate is taken: its middle as it goes into the fabricator's hopper, world px.
func rest_px(_id: StringName) -> Vector2:
	var ring := float(Game.planet.ring_px())
	var at := _fab_px() + FabricatorBuilder.HOPPER
	return Vector2(fposmod(at.x, ring), at.y)


# ---- flying ----

## Where a drone wants to be: over its end of the load if it is on the job, else its
## place in the fan over the base.
func _goal(d: Drone) -> Vector2:
	if not _build.is_empty() and d.slot >= 0:        # building: one either side of the section, just over the line being drawn
		var step := _build_step()
		var core := ArtProvider.section_core(step.id).size
		var at := _built_px(step.id)
		var line_y := at.y + core.y * (1.0 - _build_done(step)) if not step.lift else at.y
		return Vector2(at.x - BUILD_OUT_PX if d.slot == 0 else at.x + core.x + BUILD_OUT_PX, line_y - BUILD_UP_PX)
	if moving():                                     # over the ship they are carrying
		var tex: Texture2D = _move["tex"]
		return _move_px() + Vector2(tex.get_width() * 0.5, -OVER_LOAD_PX) + d.home * 0.5
	if job == null or d.slot < 0:
		return _dock + d.home
	var tile := float(WorldCoords.TILE_PX)
	var width := _load_px().x
	var top := job.pos.y - _load_px().y * 0.5
	var mid_x := job.pos.x
	if job.phase <= Phase.STANDING:                  # still lying where it was dug out
		var p := Game.edits.sampler.structures.placements[job.index]
		width = p.size.x * tile
		top = p.cell.y * tile
		mid_x = p.cell.x * tile + width * 0.5
	return Vector2(mid_x - width * 0.5 + width * (d.slot + 0.5) / job.workers, top - OVER_LOAD_PX)


func _fly(d: Drone, goal: Vector2, delta: float) -> void:
	var to := Vector2(_ring_dx(goal.x, d.pos.x), goal.y - d.pos.y)
	var dist := to.length()
	if dist < 0.01:
		return
	d.pos += to / dist * minf(dist, clampf(dist * DRONE_EASE, 30.0, DRONE_SPEED) * delta)
	d.pos.x = fposmod(d.pos.x, float(Game.planet.ring_px()))


## The short way round the ring from `from` to `to`, in px (signed).
func _ring_dx(to: float, from: float) -> float:
	var ring := float(Game.planet.ring_px())
	return fposmod(to - from + ring * 0.5, ring) - ring * 0.5


func _play(pitch: float) -> void:
	_chime.volume_db = Game.t.sfx_volume_db
	_chime.pitch_scale = pitch
	_chime.play()


# ---- drawing ----

func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or not awake:
		return
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var ring := float(Game.planet.ring_px())
	var centre := cam.get_screen_center_position()
	var now := Game.now()
	_draw_fabricator(centre, ring, now)
	if fuelling:
		_draw_hose(centre, ring, now)
	if not _build.is_empty():
		_draw_build(centre, ring, now)
	if moving():                                     # the ship being carried, and a beam from each drone to it
		var tex: Texture2D = _move["tex"]
		var at := _near(_move_px(), centre, ring)
		draw_texture(tex, at)
		for d in list:
			var from := _near(d.pos, centre, ring)
			draw_line(from, Vector2(clampf(from.x, at.x + 4.0, at.x + tex.get_width() - 4.0), at.y + 6.0), Color(t.color_astronaut, 0.6), 1.0)
	# the load in the beam
	if job != null and job.phase >= Phase.PACKING:
		var at := _near(job.pos, centre, ring)
		var core := ArtProvider.section_core(job.id).size
		var packed := smoothstep(0.6, 1.0, job.shrink)       # the crate comes up through the last of the shrinking
		if packed < 1.0 and job.whole:                       # a whole ship: as it lies, turned and mirrored as its placement is
			var lies := Game.edits.sampler.structures.placements[job.index]
			_draw_part(job.id, at, lies.turns * PI * 0.5, Color(1.0, 1.0, 1.0, 1.0 - packed),
					lerpf(1.0, CrateBuilder.SIZE.x / maxf(core.x, core.y), job.shrink * job.shrink * (3.0 - 2.0 * job.shrink)), lies.flip)
		elif packed < 1.0:
			_draw_part(job.id, at, 0.0 if Vector2i(core / tile) == job.carry else PI * 0.5,
					Color(1.0, 1.0, 1.0, 1.0 - packed), lerpf(1.0, CrateBuilder.SIZE.x / maxf(core.x, core.y), job.shrink * job.shrink * (3.0 - 2.0 * job.shrink)))
		if packed > 0.0:
			_draw_crate(job.id, at, Color(1.0, 1.0, 1.0, packed))
	# the generators left where a part was lifted: each stands on the floor under where the
	# part lay, its lamp blinking, with a slow ring
	var gen := Vector2(GeneratorBuilder.SIZE)
	for cell in Game.sections.beacons:
		var floor_y := cell.y
		while floor_y < cell.y + GENERATOR_DROP_ROWS and not Game.is_solid(Vector2i(cell.x, floor_y)):
			floor_y += 1
		var foot := _near(Vector2((cell.x + 0.5) * tile, floor_y * tile), centre, ring)
		var lamp := foot + Vector2(0.0, -gen.y + 1.0)
		var beat := fmod(now * 0.7 + cell.x * 0.13, 1.0)
		draw_arc(lamp, 3.0 + 9.0 * beat, 0.0, TAU, 16, Color(t.color_line, 0.7 * (1.0 - beat)), 1.0)
		var frame := GeneratorBuilder.Frame.BRIGHT if beat < 0.6 else GeneratorBuilder.Frame.DIM
		draw_texture_rect_region(ArtProvider.texture(ArtProvider.GENERATOR), Rect2((foot - Vector2(gen.x * 0.5, gen.y)).round(), gen), Rect2(frame * gen.x, 0.0, gen.x, gen.y))
	# the ground in the way: every tile pulses, in the colour of the laser it needs if the
	# player's cannot cut it; one drone's lamp sweeps over them in turn
	var in_the_way: Array[Vector2i] = job.blocked if job != null else _lit
	if not in_the_way.is_empty():
		var pulse := 0.5 + 0.5 * sin(now * 7.0)
		var worn := Game.players[0].stats.laser_tier if not Game.players.is_empty() else 1
		for cell in in_the_way:
			var need := Game.tier_at(cell)
			var c := t.color_astronaut if need <= worn else Rarity.color(t, maxi(SuitStats.rarity_for_tier(need), 0))
			var at := _near(WorldCoords.cell_to_px(cell), centre, ring)
			draw_rect(Rect2(at, Vector2(tile, tile)), Color(c, 0.3 + 0.4 * pulse))
			draw_rect(Rect2(at + Vector2(0.5, 0.5), Vector2(tile - 1.0, tile - 1.0)), Color(c, 0.5 + 0.5 * pulse), false, 1.0)
		var swept := in_the_way[int(now * 4.0) % in_the_way.size()]
		for d in list:
			if d.slot == 0 or (job == null and d == list[0]):
				draw_dashed_line(_near(d.pos, centre, ring), _near(WorldCoords.cell_center_px(swept), centre, ring), t.color_astronaut, 1.0, 3.0)
	for d in list:
		if d.out_s < 0.0:
			continue
		var hover := Vector2(SWAY_PX * sin(now * 0.6 + d.phase), BOB_PX * sin(now * 1.9 + d.phase * 2.0)) if d.slot < 0 else Vector2(0.0, sin(now * 5.0 + d.phase))
		var at := _near(d.pos, centre, ring) + hover
		if d.slot >= 0 and job != null and job.phase >= Phase.PACKING and _build.is_empty():      # its levitation beam: a cone with a dotted heart
			var from := at + Vector2(0.0, DroneBuilder.SIZE.y * 0.5)
			var faint := Color(t.color_line, 0.45)
			var reach := lerpf(BEAM_LEN_PX, CRATE_BEAM_PX, job.shrink)      # a crate is held on a short beam
			var spread := BEAM_SPREAD_PX * reach / BEAM_LEN_PX
			draw_line(from, from + Vector2(-spread, reach), faint, 1.0)
			draw_line(from, from + Vector2(spread, reach), faint, 1.0)
			draw_dashed_line(from, from + Vector2(0.0, reach), Color(t.color_astronaut, 0.6 + 0.4 * sin(now * 9.0 + d.phase)), 1.0, 2.0)
		var size := Vector2(DroneBuilder.SIZE)
		var frame := DroneBuilder.Frame.BLINK if fmod(now + d.phase, BLINK_EVERY_S) < BLINK_S else DroneBuilder.Frame.OPEN
		draw_texture_rect_region(ArtProvider.texture(ArtProvider.DRONE), Rect2((at - size * 0.5).round(), size), Rect2(frame * size.x, 0.0, size.x, size.y))


## The ship being built: the sections done so far whole, the one in hand either rising
## to its place (the base, the first time) or drawn up to a bright line from its lower
## edge, with the two builders' beams on the ends of that line.
func _draw_build(centre: Vector2, ring: float, now: float) -> void:
	var t := Game.t
	var base := Game.edits.sampler.structures.placements[0]
	var layered: Array[BuildStep] = _build.duplicate()   # drawn in the plan's order, as the built ship is: where parts overlap, the later is on top
	layered.sort_custom(func(a: BuildStep, b: BuildStep) -> bool: return a.layer < b.layer)
	for step in layered:
		var done := _build_done(step)
		if _build_s < step.from_s:
			continue
		var tex := ArtProvider.section_texture(step.id)
		var core := ArtProvider.section_core(step.id)
		var part := Game.plan.find(step.id)
		var mirrored := part != null and part.flip
		var upended := part != null and part.flip_v
		if mirrored:                                     # where its hull is in the picture, seen mirrored
			core.position.x = tex.get_width() - core.end.x
		if upended:
			core.position.y = tex.get_height() - core.end.y
		var at := _near(_built_px(step.id), centre, ring)
		if step.lift:
			var from := _near(WorldCoords.cell_to_px(base.cell), centre, ring)
			at = from.lerp(at, smoothstep(0.0, 1.0, done))
			_draw_mirrored(tex, Rect2((at - core.position).round(), tex.get_size()), Rect2(Vector2.ZERO, tex.get_size()), mirrored, upended)
		else:
			var size := tex.get_size()
			var shown := roundf(size.y * done)           # rows of the picture drawn so far, from the bottom
			var top_left := (at - core.position).round()
			_draw_mirrored(tex, Rect2(top_left + Vector2(0.0, size.y - shown), Vector2(size.x, shown)), Rect2(0.0, size.y - shown, size.x, shown), mirrored, upended)
			if done < 1.0:
				var line_y := top_left.y + size.y - shown
				draw_line(Vector2(top_left.x, line_y), Vector2(top_left.x + size.x, line_y), Color(t.color_astronaut, 0.7 + 0.3 * sin(now * 20.0)), 1.0)
		if done < 1.0:                                   # the builders' beams
			var left := at.x if step.lift else at.x - core.position.x
			var right := left + (core.size.x if step.lift else tex.get_size().x)
			var y := at.y + (core.size.y if step.lift else core.size.y * (1.0 - done))
			for d in list:
				var goal := _goal(d)
				if d.slot < 0 or Vector2(_ring_dx(goal.x, d.pos.x), goal.y - d.pos.y).length() > BUILD_NEAR_PX:
					continue                             # no beam until it is at its place: they start out at the fabricator
				var from := _near(d.pos, centre, ring) + Vector2(0.0, DroneBuilder.SIZE.y * 0.5)
				var to := Vector2(left if d.slot == 0 else right, y)
				draw_line(from, to, Color(t.color_line, 0.45), 1.0)
				draw_dashed_line(from, to.lerp(Vector2((left + right) * 0.5, y), 0.3), Color(t.color_astronaut, 0.6 + 0.4 * sin(now * 9.0 + d.phase)), 1.0, 2.0)


## A section's picture with the middle of its hull at `at`, turned by `turn`, at `scale`.
func _draw_part(id: StringName, at: Vector2, turn: float, tint: Color = Color.WHITE, scale: float = 1.0, mirrored: bool = false) -> void:
	var core := ArtProvider.section_core(id)
	draw_set_transform(at.round(), turn, Vector2(-scale if mirrored else scale, scale))
	draw_texture(ArtProvider.section_texture(id), -(core.position + core.size * 0.5).round(), tint)
	draw_set_transform(Vector2.ZERO)


## A piece of a picture, left for right if `mirrored` (a flipped part), top for bottom if
## `upended`: `from` is then the piece as it is seen, measured from the top of the picture turned over.
func _draw_mirrored(tex: Texture2D, to: Rect2, from: Rect2, mirrored: bool, upended: bool = false) -> void:
	if upended:
		from.position.y = tex.get_height() - from.end.y
	if mirrored or upended:
		draw_set_transform(Vector2(to.position.x * 2.0 + to.size.x if mirrored else 0.0, to.position.y * 2.0 + to.size.y if upended else 0.0),
			0.0, Vector2(-1.0 if mirrored else 1.0, -1.0 if upended else 1.0))
	draw_texture_rect_region(tex, to, from)
	draw_set_transform(Vector2.ZERO)


## The fabricator: it unfolds upward from its feet when it is set down; its feet reach
## down to ground dug from under them; a socket is lit for each part it holds, dim until
## the part is repaired.
## The hose while the tank fills: from the fabricator's top to the ship's side near its
## foot (where a hull is widest), sagging between them, with bright beads running along
## it to the ship.
const HOSE_STEPS := 16
const HOSE_SAG := 14.0
func _draw_hose(centre: Vector2, ring: float, now: float) -> void:
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var from := _near(_fab_px(), centre, ring) + Vector2(FabricatorBuilder.SIZE.x * 0.5, 2.0)
	var box := _ship_rect if _fuel_ship == null else Rect2i(_fuel_ship.cell, _fuel_ship.footprint()["size"])
	var ship := Rect2(_near(Vector2(box.position) * tile, centre, ring), Vector2(box.size) * tile)
	var to := Vector2(ship.position.x + 10.0 if from.x < ship.get_center().x else ship.end.x - 10.0, ship.position.y + ship.size.y * 0.85)      # a little inside its box: onto the hull
	var line := PackedVector2Array()
	for i in HOSE_STEPS + 1:
		var k := i / float(HOSE_STEPS)
		line.append(from.lerp(to, k) + Vector2(0.0, sin(k * PI) * HOSE_SAG))
	draw_polyline(line, t.color_line, 2.0)
	for i in 4:                                      # the fuel on its way
		var k := fposmod(now * 1.5 + i * 0.25, 1.0)
		draw_circle(from.lerp(to, k) + Vector2(0.0, sin(k * PI) * HOSE_SAG), 1.5, t.color_astronaut)


func _draw_fabricator(centre: Vector2, ring: float, now: float) -> void:
	var fab := Game.fabricator
	if not fab.is_set or _unfold_s <= 0.0:
		return
	var t := Game.t
	var tile := float(WorldCoords.TILE_PX)
	var size := Vector2(FabricatorBuilder.SIZE)
	var at := _near(_fab_px(), centre, ring)
	var up := smoothstep(0.0, 1.0, clampf(_unfold_s / UNFOLD_S, 0.0, 1.0))
	for foot in FabricatorBuilder.FEET:                  # legs down to whatever ground is left under each foot
		var col := fab.cell.x + floori(foot / tile)
		var drop := 0
		while drop < LEG_ROWS and not Game.is_solid(Vector2i(col, fab.cell.y + FabricatorSite.SIZE.y + drop)):
			drop += 1
		if drop > 0:
			draw_rect(Rect2(at + Vector2(foot - 1.0, size.y), Vector2(2.0, drop * tile)), t.color_line)
	draw_texture_rect(ArtProvider.texture(ArtProvider.FABRICATOR), Rect2(at + Vector2(0.0, size.y * (1.0 - up)), Vector2(size.x, size.y * up)), false)
	if up < 1.0:
		return
	var ids := fab.ids()
	for i in mini(ids.size(), FabricatorBuilder.SOCKETS.size()):
		var lit := t.color_astronaut if fab.state(ids[i]) == FabricatorState.REPAIRED or ids[i] == &"base" else t.color_line.lerp(t.color_bg, 0.25 + 0.25 * sin(now * 3.0 + i))
		draw_rect(Rect2(at + Vector2(FabricatorBuilder.SOCKETS[i]) + Vector2.ONE, Vector2.ONE * (FabricatorBuilder.SOCKET_PX - 2)), lit)


## A part's crate with its middle at `at`.
func _draw_crate(id: StringName, at: Vector2, tint: Color = Color.WHITE) -> void:
	var size := Vector2(CrateBuilder.SIZE)
	draw_texture_rect_region(ArtProvider.texture(ArtProvider.CRATE), Rect2((at - size * 0.5).round(), size), Rect2(CrateBuilder.frame(id) * size.x, 0.0, size.x, size.y), tint)


## `pos` at whichever copy of it round the ring is nearest the view.
func _near(pos: Vector2, centre: Vector2, ring: float) -> Vector2:
	return Vector2(pos.x + roundf((centre.x - pos.x) / ring) * ring, pos.y)
