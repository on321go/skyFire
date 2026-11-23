class_name LookDef extends Resource
## What makes one zone's ground its own (tech spec M5 section 3): the dials of world
## generation that differ from zone to zone, and the pattern its dirt and rock are drawn
## in. Instances live in data/looks/*.tres; a planet names one a zone (PlanetDef.looks).
## Every default here is PlanetDef's: a look with nothing set is today's ground.
## Changing any dial changes the generated world of every planet that uses the look.

## The patterns of TileAtlasBuilder: one a look, and the seam's on every border.
enum Pattern { MOUNTAINS, MESAS, ICE_SPIRES, MUSHROOM_FOREST, SEAM }

@export var id: StringName
## How its dirt, rock and hard rock are drawn. Not part of world generation.
@export var pattern: Pattern = Pattern.MOUNTAINS

## Its skyline's shape (BackgroundBuilder.Shape). Not part of world generation.
@export_enum("PEAKS", "MESAS", "SPIRES", "CAPS") var skyline: int = 0

## How many landforms stand in a zone of this look (Landforms; their shape is the
## skyline's). **Part of world generation.**
@export var landforms: int = 0

## What this look leans to (tech spec M5 section 8). Neither moves the ground or
## anything buried by Sites: no save is reset by a change here.
@export_group("Leans")
## Two of the seven cave creatures (CreaturePosts.KINDS) that are commoner here.
@export var creatures: Array[StringName] = []
@export var creature_weight: float = 2.5      # a favoured kind's share is multiplied by this, then all are brought back to one whole
## The family of ship module (Item.SHIP_TYPES) that is commoner here; none: all alike.
@export var module: StringName = &""
@export var module_weight: float = 2.0        # the favoured family is this many times as likely as each other one

@export_group("Generation dials")
@export var surface_amp: float = 26.0         # tiles: how high and deep the ground rolls
@export var cave_threshold: float = 0.32      # lower = more cave
@export var cave_y_scale: float = 2.2         # above 1 flattens caves into galleries; near 1 they stand tall
@export var tunnel_width: float = 0.07        # worm tunnels; 0 for none
@export var cavern_threshold: float = 0.27    # lower = more and bigger giant caverns
@export var island_threshold: float = 0.2     # lower = more floating rock inside them
@export var boulder_threshold: float = 0.42   # lower = more rock in the dirt
@export var dirt_pocket_threshold: float = 0.6
@export var ice_threshold: float = 0.62       # lower = more ice
@export var ore_threshold: float = 0.66       # lower = more ore
@export var glow_threshold: float = 0.3       # lower = more glow crystals

## Where each dial sits in dials(): what WorldGen.Sampler reads, a column at a time.
enum Dial { SURFACE_AMP, CAVE, TUNNEL, CAVERN, ISLAND, BOULDER, DIRT_POCKET, ICE, ORE, GLOW, Y_SCALE, Y_SCALE_OTHER, Y_SHARE }
const DIALS := 13


## This look's dials, unblended: Y_SCALE_OTHER is its own and Y_SHARE 0.
func dials() -> PackedFloat64Array:
	return PackedFloat64Array([surface_amp, cave_threshold, tunnel_width, cavern_threshold, island_threshold, boulder_threshold,
			dirt_pocket_threshold, ice_threshold, ore_threshold, glow_threshold, cave_y_scale, cave_y_scale, 0.0])


## A planet's own dials in the same order: the ground of a planet with no looks.
static func of_planet(p: PlanetDef) -> PackedFloat64Array:
	return PackedFloat64Array([p.surface_amp, p.cave_threshold, p.tunnel_width, p.cavern_threshold, p.island_threshold, p.boulder_threshold,
			p.dirt_pocket_threshold, p.ice_threshold, p.ore_threshold, p.glow_threshold, p.cave_y_scale, p.cave_y_scale, 0.0])


## Two looks mixed at a border: `share` of `other` in `own` (0 to 0.5: half and half on
## the border itself, so both sides of it agree). The thresholds are mixed; the cave
## stretch is not (mixing it would smear the caves into streaks): both are kept, and the
## sampler mixes the two cave fields instead.
static func mixed(own: PackedFloat64Array, other: PackedFloat64Array, share: float) -> PackedFloat64Array:
	var out := own.duplicate()
	for i in Dial.Y_SCALE:
		out[i] = lerpf(own[i], other[i], share)
	out[Dial.Y_SCALE_OTHER] = other[Dial.Y_SCALE]
	out[Dial.Y_SHARE] = share if not is_equal_approx(own[Dial.Y_SCALE], other[Dial.Y_SCALE]) else 0.0
	return out
