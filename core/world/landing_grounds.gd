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
