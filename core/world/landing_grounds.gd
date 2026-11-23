class_name LandingGrounds
## The landing grounds (tech spec M5 section 4): at the middle of every zone a stretch of
## flat ground, made with the world and floored with the tile PAD that cannot be dug. On
## it, side by side: the teleport pad's place is at its east end, then a berth, the build
## pad with the fabricator's place on its west side, and a berth. Pure: where things are.
## Only a planet of looks has them. The ships, the drones and the pads that use these
## places come in later steps (16, 17, 20); this is the ground and its layout.

const SLOT := FabricatorSite.GRID_TILES.x     # 28: the widest ship the blueprint allows
const FAB_STRIP := 5                          # west of the build pad: FabricatorSite's keep-out (2) and the machine (3)
const GAP := 2                                # between a berth and what is beside it
const TELEPORT := 4                           # the pad's width
const REACH := 50                             # the layout reaches this far either side of its centre
const RAMP := 24                              # tiles over which the flat ground meets the ground as it was, either end
const LEVEL_MAX := 10                         # a ground lies within this many rows of row 0, whatever the hills round it


static func has(planet: PlanetDef) -> bool:
	return planet.zone_count > 0 and not planet.looks.is_empty()


## How far column `x` is from the middle of its zone, tiles (0 at the middle).
static func from_middle(planet: PlanetDef, x: int) -> int:
	var ring := planet.ring_tiles()
	return absi(posmod(x - planet.zone_middle(planet.zone_of(x)) + ring / 2, ring) - ring / 2)


## True on the flat: within landing_half_tiles of a zone's middle.
static func on_flat(planet: PlanetDef, x: int) -> bool:
	return has(planet) and from_middle(planet, x) <= planet.landing_half_tiles


## The column a ground's layout is centred on: a zone's middle; at home the middle of
## the pad the ship stands on, which is where the base came down.
static func centre(planet: PlanetDef, zone: int, structures: Structures = null) -> int:
	var base := structures.find(&"base") if structures != null else null
	if zone == 0 and base != null:
		return base.cell.x + Structures.SHIP_FROM_BASE.x + Structures.ANVIL_TILES.x / 2
	return planet.zone_middle(zone)


## The places on a ground centred on column `c`, each (first column, width): "build",
## "fabricator", "berth_0" (west), "berth_1" (east), "teleport".
static func places(c: int) -> Dictionary[StringName, Vector2i]:
	var pad_w := c - SLOT / 2
	return {
		&"build": Vector2i(pad_w, SLOT),
		&"fabricator": Vector2i(pad_w - FAB_STRIP, FAB_STRIP),
		&"berth_0": Vector2i(pad_w - FAB_STRIP - GAP - SLOT, SLOT),
		&"berth_1": Vector2i(pad_w + SLOT + GAP, SLOT),
		&"teleport": Vector2i(pad_w + SLOT + GAP + SLOT + GAP, TELEPORT),
	}


## The top-left tile of a ship's footprint standing on a place of a zone's ground, its
## feet on the floor and its middle on the place's (tech spec M5 section 4, step 16).
## `hang`: rows of the ship's picture that hang under its footprint (its engines): on a
## planet of grounds it stands that much higher, on them, since the floor cannot be dug
## to make room. The build pad at home is where it always was (Structures.ship_cell_for),
## raised the same way on a planet of grounds; with none, the engines' row is dug out of
## the ground at the build, as ever.
static func ship_cell(planet: PlanetDef, zone: int, place: StringName, fp_size: Vector2i, sampler: WorldGen.Sampler, hang: int = 0) -> Vector2i:
	var base := sampler.structures.find(&"base")
	if zone == 0 and place == &"build" and base != null:
		return Structures.ship_cell_for(base, fp_size) - Vector2i(0, hang if has(planet) else 0)
	var at: Vector2i = places(centre(planet, zone, sampler.structures))[place]
	var middle := at.x + at.y / 2
	return Vector2i(middle - fp_size.x / 2, sampler.surface_y(middle) - fp_size.y - hang)


## True if the drones, docked at column `dock_x`, fetch something at column `x` (tech
## spec M5 section 4): on a planet of zones, anything in the dock's own zone, edge to
## edge; with no zones, anything within `range_tiles` of the dock, as it was.
static func drones_reach(planet: PlanetDef, dock_x: int, x: int, range_tiles: int) -> bool:
	if planet.zone_count > 0:
		return planet.zone_of(x) == planet.zone_of(dock_x)
	var ring := planet.ring_tiles()
	return absi(posmod(x - dock_x + ring / 2, ring) - ring / 2) <= range_tiles


## Where the fabricator stands on a zone's ground away from home: the west three columns
## of its strip beside the build pad, its feet on the floor (its top-left tile).
static func fabricator_cell(planet: PlanetDef, zone: int, sampler: WorldGen.Sampler) -> Vector2i:
	var at: Vector2i = places(centre(planet, zone, sampler.structures))[&"fabricator"]
	return Vector2i(posmod(at.x, planet.ring_tiles()), sampler.surface_y(at.x + 1) - FabricatorSite.SIZE.y)


## The astronaut is put this many tiles east of his ship's hull when it comes down from
## a flight (step 18): near enough that the landing is in his view, clear of where it stands.
const STAND_CLEAR := 3


## The middle column of a zone's teleport pad.
static func teleport_column(planet: PlanetDef, zone: int, structures: Structures) -> int:
	var at: Vector2i = places(centre(planet, zone, structures))[&"teleport"]
	return at.x + at.y / 2
