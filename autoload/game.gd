extends Node
## Game: current slot, seed, PlanetDef, Tunables, list of players (tech spec section 3).
## So far: Game.t, Game.planet, Game.world_seed, Game.tile_defs, Game.players,
## Game.edits, Game.tile(), Game.set_tile().

var t: Tunables = preload("res://data/tunables.tres")
## The project's own tunables, untouched by the tuning panel (what Reset goes back to).
var t_defaults: Tunables
## True while the pointer is over a panel, so a click on it does not also fire the laser.
var pointer_over_ui: bool = false
var planet: PlanetDef = preload("res://data/planets/home.tres")
var world_seed: int = 1   # the spec's Game.seed; `seed` shadows a global function

## ---- Worlds (tech spec M6, section 3). A game has several: the home planet, space, the
## moon. One is in play at a time and `planet`, `world_seed`, `edits`, `loot`, `glow` and
## `nests` are that one's, so everything that reads them goes on reading them. The others
## wait in `_worlds` as they were left. Everything else here (the ships, the fabricator,
## the stores, the sections, the pads) is the game's, not a world's, until milestone 6's
## step 16 gives each ship and pad its world.
const HOME := &"home"
## The world in play. HOME is the planet the game begins on, whichever planet file that is
## (a tool's `-- --planet=`); any other id is the name of its file in data/planets.
var world: StringName = HOME
var _worlds: Dictionary[StringName, WorldState] = {}
## Set by use_world for whoever places the players and the pickups (Save): where the
## players stood in the world just arrived in, and what lay on its ground.
var arrived_at: Array = []
var arrived_ground: Array = []


## The game's own seed, the slot's: the home world's, whichever world is in play.
func game_seed() -> int:
	return world_seed if world == HOME else _worlds[HOME].seed


## A world's seed, worked out of the game's and the world's name: the same game always
## has the same space and the same moon.
func world_seed_of(id: StringName) -> int:
	return game_seed() if id == HOME else 2 + (hash([game_seed(), String(id)]) & 0x3fffffff)


## True for the world in play and for any that has been left and kept.
func has_world(id: StringName) -> bool:
	return id == world or _worlds.has(id)


## The worlds that are not in play, by id (for the save).
func other_worlds() -> Dictionary[StringName, WorldState]:
	return _worlds


## A world read from a save, put among those not in play.
func put_world(id: StringName, state: WorldState) -> void:
	if id != world:
		_worlds[id] = state


## Makes another world the one in play. The world left is kept as it is, with where the
## players stood in it (`at`) and what lay on its ground (`ground`); the one arrived in
## is as it was left, or new, from its planet file and its seed. False (and nothing
## changed) if there is no such planet. **No scene of the world left may be running, and
## the caller sees to the world's art** (Save.use_world does both).
func use_world(id: StringName, at: Array = [], ground: Array = []) -> bool:
	if id == world:
		return true
	var to: WorldState = _worlds.get(id)
	if to == null:
		var path := "res://data/planets/%s.tres" % id
		if not ResourceLoader.exists(path):
			return false
		to = WorldState.new()
		to.planet = load(path) as PlanetDef
		to.seed = world_seed_of(id)
	var left := WorldState.new()
	left.planet = planet
	left.seed = world_seed
	left.edits = edits
	left.glow = glow
	left.nests = nests
	left.at = at
	left.ground = ground
	_worlds[world] = left
	_worlds.erase(id)
	world = id
	planet = to.planet
	world_seed = to.seed
	edits = to.edits                                 # null: made when it is first asked for
	loot = null                                      # made anew from the world and its seed: it holds nothing of its own
	glow = to.glow if to.glow != null else GlowCharge.new()
	nests = to.nests
	arrived_at = to.at
	arrived_ground = to.ground
	return true

## False in headless runs (checks, smoke test) unless the command line has `-- --save`:
## they must never read or write a player's save. Set in _ready, before Save loads.
var saves_enabled: bool = false

## Indexed by WorldGen.Tile. Explicit list: res:// directory scans do not survive export.
var tile_defs: Array[TileDef] = [
	preload("res://data/tiles/air.tres"),
	preload("res://data/tiles/dirt.tres"),
	preload("res://data/tiles/rock.tres"),
	preload("res://data/tiles/hard_rock.tres"),
	preload("res://data/tiles/ice.tres"),
	preload("res://data/tiles/ore.tres"),
	preload("res://data/tiles/crystal.tres"),
	preload("res://data/tiles/bedrock.tres"),
	preload("res://data/tiles/glow.tres"),
	preload("res://data/tiles/wreck.tres"),
	preload("res://data/tiles/landform.tres"),
	preload("res://data/tiles/pad.tres"),
	preload("res://data/tiles/scrap.tres"),
]

## Fired after apply_scale() changes the pixel scale or the view size.
signal scale_changed

## k: whole device pixels per canvas pixel, chosen so a tile is about Tunables.tile_mm wide.
var pixel_scale: int = 1
## Canvas pixels per physical millimetre (for sizing touch controls).
var px_per_mm: float = 16.0 / 4.4
var reported_dpi: int = 0

## Milestone 1 has one entry. Nothing may assume there is exactly one.
var players: Array[Astronaut] = []

## Things a player recharges next to (the crash pod now; ships and bases later).
var recharge_points: Array[Node2D] = []

## What the ship holds of each resource: packs are unloaded into it at any recharge point,
## and it has no limit (Joey, 2026-11-18). Not saved until M3 step 6.
var stored: Dictionary[StringName, int] = {}

## The seven kinds of suit component, by type.
var component_defs: Dictionary[StringName, ComponentDef] = ComponentDef.load_all()

## Which ground tiles hold a component, as the world was generated (LootGen).
const LOOT_OVERRIDE_PATH := "user://loot_override.json"   # the tuning panel's saved loot rates
var loot_table: LootTable = preload("res://data/loot/loot_table.tres")
## The project's own loot rates, untouched by the tuning panel.
var loot_table_defaults: LootTable
var placed_finds: PlacedFinds = preload("res://data/loot/placed_finds.tres")
const MODULE_OVERRIDE_PATH := "user://module_override.json"
## How often the ground holds a ship module (ModuleGen), and its untouched copy.
var module_table: LootTable = preload("res://data/loot/module_table.tres")
var module_table_defaults: LootTable
## Space's own: more blue and purple than home's ground, and orange (section 5: "Space is
## where orange is"); modules in scrap. Not in the tuning panel yet.
var space_table: LootTable = preload("res://data/loot/space_table.tres")
var space_modules: LootTable = preload("res://data/loot/space_modules.tres")
var loot: LootGen:
	get:
		if loot == null:
			if planet.space != null:                     # space: its own tables, nothing placed (M6 step 11)
				loot = LootGen.new(planet, world_seed, edits.sampler, space_table, null, space_modules)
			else:
				loot = LootGen.new(planet, world_seed, edits.sampler, loot_table, placed_finds, module_table)
		return loot

## What the Magpies have taken, by nest ("x,y" of the nest's cell -> { kind: count }).
## Saved, so nothing stolen is ever lost: going to the nest gives it back.
var nests: Dictionary[String, Dictionary] = {}

## The rebuilt ship: its hull and what is fitted in its slots (the Constructor). Saved.
var ship := Ship.new(preload("res://data/ships/anvil.tres") as HullDef)

## The ships that stand off the build pad, on the berths of a landing ground (tech spec
## M5 section 4, step 16): each with its plan, its modules and its fuel. Only on a planet
## of landing grounds. The ship on the build pad is still `ship` and `plan`. Saved.
var parked: Array[StandingShip] = []


## The parked ship whose Constructor is open, which is fuelled or flown (LAUNCH); null:
## the build pad's. Set when BUILD is pressed beside a ship (Drones.press).
var hand: StandingShip


## The ship the Constructor, FUEL and LAUNCH are working on: the one in hand, else the pad's.
func ship_now() -> Ship:
	return hand.ship if hand != null and parked.has(hand) else ship


## And its plan (the pad's: the blueprint's, or the Anvil while that is empty).
func plan_now() -> ShipPlan:
	return hand.plan if hand != null and parked.has(hand) else pad_plan()


## Every ship that stands: the build pad's first, if one is built, then the parked ones.
## (The pad's is handed out as a StandingShip that shares Game.plan and Game.ship.)
func standing() -> Array[StandingShip]:
	var out: Array[StandingShip] = []
	if ship_assembled():
		var on_pad := StandingShip.new()
		on_pad.plan = pad_plan()
		on_pad.ship = ship
		on_pad.place = StandingShip.BUILD
		out.append(on_pad)
	out.append_array(parked)
	return out


## The first berth of a zone's ground that no ship stands on; &"" if both are taken (or
## the planet has no grounds).
func free_berth(zone: int) -> StringName:
	if not LandingGrounds.has(planet):
		return &""
	for berth in StandingShip.BERTHS:
		var taken := false
		for s in parked:
			taken = taken or (s.zone == zone and s.place == berth)
		if not taken:
			return berth
	return &""


## Stands a ship on its berth: its picture is made, its hull's tiles are set, the chunks
## it reaches into are drawn afresh. False (and nothing done) on a planet with no grounds,
## for a place that is not a free berth, or if ground or anything else is in the way.
## `carried`: the drones are bringing it (Drones.move_to_berth): it is in `parked` from
## now, and stands when arrive() sets it down.
func park(s: StandingShip, carried: bool = false) -> bool:
	if not LandingGrounds.has(planet) or not StandingShip.BERTHS.has(s.place) or parked.has(s):
		return false
	for other in parked:
		if other.zone == s.zone and other.place == s.place:
			return false
	ArtProvider.add_parked(s)
	if s.art < 0:
		return false
	var fp := s.footprint()
	var size: Vector2i = fp["size"]
	var solid: PackedByteArray = fp["solid"]
	for y in size.y:
		for x in size.x:
			if solid[y * size.x + x] != 0 and is_solid(s.cell + Vector2i(x, y)):
				return false
	parked.append(s)
	s.arriving = carried
	if not carried:
		arrive(s)
	return true


## True if the tile at a cell is a standing ship's hull: WRECK that is no buried section or site.
func is_ship_hull(cell: Vector2i) -> bool:
	return edits.tile(cell) == WorldGen.Tile.WRECK and edits.sampler.structures.index_at(cell) < 0


## The row of the highest solid tile in column x that is not a ship's hull, as the world
## is now: hills, landforms, a ridge, the floor of a hole that has been dug. From well
## above the generated surface down.
const GROUND_SCAN := 60
func ground_row(x: int) -> int:
	var line := surface_y(x)
	for y in range(line - GROUND_SCAN, line + GROUND_SCAN):
		var cell := Vector2i(x, y)
		if is_solid(cell) and not is_ship_hull(cell):
			return y
	return line + GROUND_SCAN


## Where a ship of this footprint stands in the open with its middle on column `col`
## (step 22b): on the highest ground under it, flat or not, a landform or a ridge too
## ("stand anywhere it lands, no sliding"), raised by the rows of engine that hang under
## its hull. The one thing it gives way to is another ship or a landing ground's flat:
## then it stands as near as there is room, east or west.
const OPEN_CLEAR := 2             # columns kept between two ships
const OPEN_NUDGE := 80            # how far it looks for room
func open_cell(col: int, size: Vector2i, hang: int) -> Vector2i:
	var left := col - size.x / 2
	for step in OPEN_NUDGE * 2 + 1:
		var at := col - size.x / 2 + (step + 1) / 2 * (1 if step % 2 == 1 else -1)
		var free := true
		for x in range(at - OPEN_CLEAR, at + size.x + OPEN_CLEAR):
			if LandingGrounds.on_flat(planet, x):
				free = false
				break
			var line := surface_y(x)
			for y in range(line - GROUND_SCAN, line + 4):
				if is_ship_hull(Vector2i(x, y)):
					free = false
					break
			if not free:
				break
		if free:
			left = at
			break
	var top := 1 << 30
	for x in size.x:
		top = mini(top, ground_row(left + x))
	return Vector2i(left, top - size.y - hang)


## Sets a parked ship down on its berth: its hull's tiles, and its picture drawn. Also
## for a loaded game, where a ship saved while it was being carried has no tiles yet.
func arrive(s: StandingShip) -> void:
	s.arriving = false
	var fp := s.footprint()
	var size: Vector2i = fp["size"]
	var solid: PackedByteArray = fp["solid"]
	for y in size.y:
		for x in size.x:
			if solid[y * size.x + x] != 0:
				set_tile(s.cell + Vector2i(x, y), WorldGen.Tile.WRECK, -1)
	Events.section_lifted.emit(s.art - 1)            # its art is drawn
	Events.ship_changed.emit()


## Takes a parked ship out of the world: its tiles go, and it is no longer in `parked`.
## What is fitted in it stays in it (the caller's to keep or hand to the store).
func unpark(s: StandingShip) -> bool:
	if not parked.has(s):
		return false
	var fp := s.footprint()
	var size: Vector2i = fp["size"]
	var solid: PackedByteArray = fp["solid"]
	for y in size.y:
		for x in size.x:
			if solid[y * size.x + x] != 0:
				set_tile(s.cell + Vector2i(x, y), WorldGen.Tile.AIR, -1)
	parked.erase(s)
	Events.section_lifted.emit(s.art - 1)            # and what hung off its hull
	Events.ship_changed.emit()
	return true


## The launch toy flies the built ship (LAUNCH in the Constructor), not its own test ship
## (the free LAUNCH TOY button, which Joey kept, 2026-11-19).
var fly_built: bool = false

## The zones whose teleport pad is lit (tech spec M5 section 4, step 20): home's when the
## drones wake, another's the first time a ship lands on its ground; and any pad when an
## astronaut reaches it, on foot or by jetpack (Joey, 2026-11-26). Saved.
var lit_pads: Array[int] = []


## Lights a zone's teleport pad. True if it was dark.
func light_pad(zone: int) -> bool:
	if not LandingGrounds.has(planet) or zone < 0 or zone >= planet.zone_count or lit_pads.has(zone):
		return false
	lit_pads.append(zone)
	lit_pads.sort()
	Events.ship_changed.emit()
	return true


## The hop tutorial's flags (tech spec M5 section 6, step 22), each set once a slot:
## "watch": AUTOPILOT has been pointed at; "auto": the autopilot's four moves have been
## named as it flew them; "hand": the same four lines have prompted a hop flown by hand. Saved.
var tutorial: Dictionary = {}


## A built ship's flight on a planet of zones, handed between the digging world and the
## flight scene (tech spec M5 section 5); empty: none. Not saved: a game closed in flight
## comes back with the ship on the ground it left.
##   "ship"   the parked ship that flies (StandingShip), or null: the build pad's
##   "from"   the zone it left, and "place" where it stood there (&"build" or a berth)
## and once the flight has ended (the flight scene sets these, then the digging world opens):
##   "to"     the zone it is in now: where it landed, or `from` again (a tow; a zone with no berth)
##   "at"     the place it comes down on: a free berth, or in the zone it left, where it stood
##   "fuel"   what is in its tank
##   "towed"  it was brought back
## and between a planet and space (tech spec M6 section 7):
##   "space"    it is in space: { "planet": the world it left, "angle": the side of that
##              planet it left over, "speed" } on the way up; once there also "pos" [x, y] and
##              "heading", kept as it flies, for the save
##   "reentry"  it is coming back down: { "angle": the side of the planet it flew in on,
##              "heading" and "vel": how it pointed and flew in space }
var flight: Dictionary = {}
## The loose things of space that are no more (LooseField.gone: ids from the seed, broken
## or taken). All a save keeps of them; where the rest have drifted to is kept only while
## the game runs (space/loose.gd).
var loose_gone: Array[int] = []
## The ship's hold (tech spec M6 section 9, step 12): the parts its drones have crated in
## space, by their ids, on their way to the fabricator. Saved.
var hold: Array[StringName] = []


## The hold is emptied into the fabricator (the ship is down on a landing ground, or the
## free test ship is back): each part is held there as one the drones had fetched.
## Returns how many went.
func deliver_hold() -> int:
	var went := 0
	for id in hold:
		sections.advance(id, SectionState.AT_BASE)
		if fabricator.hold(id):
			went += 1
	hold.clear()
	return went


## A flight that is in space ends in a tow (the tank is empty): back to the ground it
## left, empty; a ship that stood in the open is set on a berth of that zone if one is
## free, as a tow over the planet does. The digging world is the caller's to open.
func tow_flight_from_space() -> void:
	var from := int(flight["from"])
	flight.erase("space")
	flight.erase("reentry")
	flight.erase("x")
	flight["to"] = from
	flight["at"] = flight["place"]
	if flight["place"] == StandingShip.OPEN:
		for berth in StandingShip.BERTHS:
			var taken := false
			for s in parked:
				taken = taken or (s.zone == from and s.place == berth and not s.arriving)
			if not taken:
				flight["at"] = berth
				break
	flight["fuel"] = 0.0
	flight["towed"] = true
	ship_now().fuel = 0.0


## True if the flight has ended and the ship is still to come down in the digging world.
func flight_arriving() -> bool:
	return flight.has("to")


## Where each of the crashed ship's buried sections has got to, and the drones' beacons. Saved.
var sections := SectionState.new()

## The ship as a plan of parts (ShipPlan): the parts on the fabricator's blueprint and
## where, which is what stands on the pad once it is built. Empty until parts are placed.
var plan := ShipPlan.new()

## The ship's hull follows the plan: its slots and the numbers it flies with (ShipPlan.hull_def).
## After a plan is loaded, and when a ship is built. A module that no longer has a slot goes
## back to the store. The crashed ship's own layout is still called the Anvil.
func refresh_ship_hull() -> void:
	var is_anvil := plan.parts.is_empty() or plan.is_anvil()
	var is_pod: bool = plan.parts.size() == 1 and StringName(plan.parts[0].spec.get("kind", &"")) == &"pod"      # the pod alone is a ship with a name of its own
	var def := pad_plan().hull_def(&"anvil" if is_anvil else (&"pod" if is_pod else &"custom"), "ANVIL" if is_anvil else ("POD" if is_pod else "YOUR OWN SHIP"))
	for module in ship.set_hull(def):
		ship_parts.add(module)
	Events.ship_changed.emit()


## The plan to draw and measure a ship from: the blueprint's, or the Anvil while nothing
## is on the blueprint (the pad still needs a size and the ship a picture).
func pad_plan() -> ShipPlan:
	return plan if not plan.parts.is_empty() else ShipPlan.anvil(ShipPlan.SNAP_AT)


## Brings a loaded game's plan into step with its fabricator. A save from before free
## placing had the whole Anvil in its plan whatever had been delivered: parts that are not
## on the blueprint come off the plan, and one that is on the blueprint without a place
## gets its place in the Anvil (or goes back to the list if it has none). A standing ship
## with no plan is the Anvil.
func reconcile_plan() -> void:
	var unknown: Array[StringName] = []              # parts of a test kit that is no more
	for id in fabricator.ids():
		if not ShipSpecs.library().has(id):
			unknown.append(id)
	fabricator.release(unknown)
	if ship_assembled():
		fabricator.ship_built = true
		if plan.parts.is_empty():
			plan = ShipPlan.anvil(ShipPlan.SNAP_AT)
		return
	if plan.to_data() == ShipPlan.anvil().to_data():     # as old saves had it: at the grid's corner. To where SNAP puts it
		plan.shift(ShipPlan.SNAP_AT)
	for p: ShipPlan.Part in plan.parts.duplicate():
		if fabricator.state(p.id) < FabricatorState.PLACED:
			plan.remove(p.id)
	var places := ShipSpecs.anvil_blueprint()
	for id in fabricator.ids():
		if fabricator.state(id) != FabricatorState.PLACED or plan.find(id) != null:
			continue                                 # a paid-for part off the plan is simply back in the list
		if places.has(id) and ShipSpecs.library().has(id):
			plan.add(ShipSpecs.library()[id], ShipPlan.SNAP_AT + places[id])
		else:
			fabricator.unplace(id)


## The fabricator the drones set down beside the base: where it stands and the parts it holds. Saved.
var fabricator := FabricatorState.new()

## Which glow crystals are run down (not saved: all are full on load).
var glow := GlowCharge.new()

## The ship's store of components (unloaded packs; fusing happens here). Saved.
var ship_parts := PartStore.new()

var edits: WorldEdits:
	get:
		if edits == null:
			edits = WorldEdits.new(planet, world_seed)
		return edits


## Everything of the game in play is forgotten, as when the app was just opened: for going
## back to the slot picker to play another slot, or the same one again (Joey, 2026-11-26:
## "to stop the game or load another save I have to close the app and reopen"). The
## caller saves first. Save.forget and ArtProvider.forget_world do their own share.
func forget_game() -> void:
	if world != HOME:                                # back to the planet the game begins on, before its worlds are forgotten
		planet = _worlds[HOME].planet
	world = HOME
	_worlds.clear()
	arrived_at = []
	arrived_ground = []
	nests = {}
	stored.clear()
	nests.clear()
	parked.clear()
	hand = null
	fly_built = false
	flight = {}
	loose_gone = []                                  # a new list, not the old one emptied: Loose knows its things by it
	hold.clear()
	lit_pads.clear()
	tutorial = {}
	sections.clear()
	plan = ShipPlan.new()
	fabricator.clear()
	glow.clear()
	ship_parts.load_data({})
	ship = Ship.new(preload("res://data/ships/anvil.tres") as HullDef)
	loot = null                                      # made anew from the next slot's seed, as edits is
	edits = null
	pointer_over_ui = false


## Another planet for this run: its file in data/planets (use_planet("home5")). Before the
## world is asked for: nothing made for the planet there was is carried over.
func use_planet(id: String) -> bool:
	var path := "res://data/planets/%s.tres" % id
	if not ResourceLoader.exists(path):
		return false
	planet = load(path) as PlanetDef
	return true


func _ready() -> void:
	saves_enabled = DisplayServer.get_name() != "headless" or "--save" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():           # `-- --planet=home5`: the tools' way to another planet (tech spec M5 section 10)
		if arg.begins_with("--planet=") and not use_planet(arg.get_slice("=", 1)):
			push_error("no planet %s" % arg.get_slice("=", 1))
	t_defaults = t.duplicate() as Tunables
	loot_table_defaults = loot_table.duplicate(true) as LootTable
	module_table_defaults = module_table.duplicate(true) as LootTable
	if saves_enabled:
		# What the tuning panel saved, then the saved world's seed, before anything is generated or drawn from it (Save loads the rest).
		TunableOverrides.apply(t, TunableOverrides.read("user://tunables_override.json"))
		TunableOverrides.apply(loot_table, TunableOverrides.read(LOOT_OVERRIDE_PATH))
		TunableOverrides.apply(module_table, TunableOverrides.read(MODULE_OVERRIDE_PATH))
		# The world's seed is the chosen slot's (Save.open_slot, from the slot picker): nothing
		# may ask for Game.edits or the world's art before then.
	for i in tile_defs.size():
		assert(tile_defs[i].id == i, "tile_defs must be in WorldGen.Tile order")
	get_tree().root.size_changed.connect(apply_scale)
	apply_scale()


## Picks the integer pixel scale from the screen's physical size (tech spec section 8), so
## a tile is about the same number of millimetres on every device and a tablet sees more world.
func apply_scale() -> void:
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or win.y <= 0:
		return                                   # headless
	reported_dpi = DisplayServer.screen_get_dpi()
	var device_px_per_mm := reported_dpi / 25.4
	var k: int
	if OS.has_feature("mobile"):
		k = roundi(t.tile_mm * device_px_per_mm / WorldCoords.TILE_PX)
	else:
		k = roundi(win.y / float(t.desktop_view_height))   # desktop DPI is not meaningful
	k = clampi(k, 1, maxi(1, win.y / t.min_view_height_px))  # never fewer than min_view_height_px rows
	var size := win / k
	var mm := device_px_per_mm / k if OS.has_feature("mobile") else WorldCoords.TILE_PX / t.tile_mm
	var root := get_tree().root
	if k == pixel_scale and root.content_scale_size == size and is_equal_approx(mm, px_per_mm):
		return
	pixel_scale = k
	px_per_mm = mm
	root.content_scale_size = size
	print("[scale] window %s  dpi %d  k %d  view %s  tile %.2f mm  canvas px/mm %.2f" % [
		win, reported_dpi, k, size, WorldCoords.TILE_PX * k / device_px_per_mm, px_per_mm])
	scale_changed.emit()


func tile_def(id: int) -> TileDef:
	return tile_defs[id]


## Tile id at any cell (x wraps): the edit if there is one, else the generated tile.
func tile(cell: Vector2i) -> int:
	return edits.tile(cell)


func is_solid(cell: Vector2i) -> bool:
	return tile_defs[edits.tile(cell)].solid


## The only way a tile changes. Records the diff and tells everyone (renderer, save,
## later pickups, network, creature AI). Returns the old id.
func set_tile(cell: Vector2i, id: int, by_player: int) -> int:
	var old := edits.set_tile(cell, id)
	if old != id:
		Events.tile_changed.emit(WorldCoords.wrap_cell(cell, planet.ring_tiles()), old, id, by_player)
	return old


## True once placed section `index` has been lifted out of the ground by the drones: its
## art is no longer part of the terrain.
func section_gone(index: int) -> bool:
	var placed := edits.sampler.structures.placements
	if index >= placed.size():
		return false                     # the assembled ship's own art
	if index == 0 and edits.sampler.structures.sections > 0:
		return ship_assembled() or fabricator.base_taken     # the base goes when the ship is rebuilt round it, and never stands alone again
	return sections.stage(placed[index].id) >= SectionState.IN_BEAM


## True if placed thing `index` is the loot wreck with its hold open: it is dug out, so
## all of its hull is drawn, not only the tiles beside open air.
func hold_open(index: int) -> bool:
	var placed := edits.sampler.structures.placements
	return index >= 0 and index < placed.size() and placed[index].part == &"wreck" and sections.stage(placed[index].id) >= SectionState.DUG_OUT


## The laser tier to tell the player about at a hull tile of a loot wreck or derelict whose
## hold is still shut (WreckHold.OPENS_WITH), else 0. Nothing cuts hull, so tier_at says
## 99 and the gate's dots and the HUD's NEEDED would say nothing; and a shut wreck's inner
## hull is drawn as the ground it lies in, which reads as rock that will not dig (Joey,
## 2026-12-01: "I wasn't able to dig through the dirt inside the hull ... we need the same
## way we indicate that on the planet"). Only hull that shows, or all of it once it is dug
## out all round: a buried hull is not given away through its rock.
func sealed_tier(cell: Vector2i) -> int:
	var c := WorldCoords.wrap_cell(cell, planet.ring_tiles())
	var st := edits.sampler.structures
	var i := st.index_at(c)
	if i < 0 or st.placements[i].part != &"wreck" or edits.tile(c) != WorldGen.Tile.WRECK or hold_open(i):
		return 0
	return WreckHold.OPENS_WITH if edits.wreck_shows(c) or edits.section_uncovered(i) >= 1.0 else 0


## True once the drones have put the crashed ship back together.
func ship_assembled() -> bool:
	if fabricator.ship_built:
		return true
	for s in parked:                                 # the Anvil's sections stay ASSEMBLED in a ship that has left the pad
		if s.plan.find(&"nose") != null:
			return false
	return sections.stage(&"nose") == SectionState.ASSEMBLED     # a save from before ships of any plan


## Seconds on the game's clock, for things that run down and come back.
func now() -> float:
	return Time.get_ticks_msec() / 1000.0


## The component still buried at a cell, or null: a buried part exists exactly as long as
## its tile has not been broken.
func loot_at(cell: Vector2i) -> Item:
	if edits.is_edited(cell):
		return null
	return loot.at(cell)


## The laser tier needed to cut the tile at a cell as it is now (Gate): its type, how deep
## it is, and any part still buried in it. 99 for ground nothing cuts.
func tier_at(cell: Vector2i) -> int:
	var c := WorldCoords.wrap_cell(cell, planet.ring_tiles())
	var id := edits.tile(c)
	var def_tier := tile_defs[id].min_laser_tier
	if id == WorldGen.Tile.AIR or def_tier >= Gate.UNBREAKABLE:
		return def_tier
	var rarity := -1
	var lock := 0                        # a placed find's tile has its own lock, not its colour's
	if loot.showpieces.has(c) or loot.maybe(c):
		var part := loot_at(c)
		if part != null:
			lock = loot.locks.get(c, 0)
			rarity = part.rarity if lock == 0 else -1
	if planet.space != null:                         # space: how deep is tiles in from the body's skin
		return maxi(Gate.tier(def_tier, id, floori(edits.sampler.space.depth_at(c)), planet.space.gate_depths, rarity), lock)
	return maxi(Gate.tier(def_tier, id, c.y, planet.gate_depths, rarity), lock)


## First non-sky row at column x in the generated world (ignores edits).
func surface_y(x: int) -> int:
	return edits.sampler.surface_y(x)


## Distance between two world positions the short way round the ring.
func ring_distance(a: Vector2, b: Vector2) -> float:
	var ring := float(planet.ring_px())
	var dx := absf(fposmod(a.x - b.x + ring * 0.5, ring) - ring * 0.5)
	return Vector2(dx, a.y - b.y).length()


## Top-left safe-area inset in canvas pixels (notch, rounded corners). Zero on desktop.
func safe_inset() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	return Vector2(DisplayServer.get_display_safe_area().position) / pixel_scale
