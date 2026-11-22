class_name Zones
## The planet's zones (tech spec M5 section 2): the ring cut into COUNT equal stretches,
## each with a look of its own, a landing ground at its middle, and the drones' working
## area. Pure, and in any unit: `ring` is the distance round the planet and `first` where
## zone 0 begins, both in px or both in tiles; zones are numbered eastward from it.
## In flight zone 0 has the launch pad at its middle (first = -ring / (2 * COUNT)).

const COUNT := 6
## Each zone's look, eastward from home: no look beside itself, and east and west meet
## them in a different order.
const LOOKS: Array[StringName] = [&"mountains", &"mesas", &"ice_spires", &"mushroom_forest", &"mesas", &"ice_spires"]
## The looks' names for the player (working names: Joey's to change).
const NAMES: Dictionary[StringName, String] = {&"mountains": "MOUNTAINS", &"mesas": "MESAS", &"ice_spires": "ICE SPIRES", &"mushroom_forest": "MUSHROOM FOREST"}


static func width(ring: float, count: int = COUNT) -> float:
	return ring / count


## Where zone 0 begins when `home` (the launch pad, the base) is at its middle.
static func first_for(ring: float, home: float = 0.0, count: int = COUNT) -> float:
	return home - width(ring, count) * 0.5


## The zone that holds `x` (any lap of the ring).
static func of(ring: float, first: float, x: float, count: int = COUNT) -> int:
	return mini(floori(fposmod(x - first, ring) / width(ring, count)), count - 1)


## A zone's middle, in [0, ring): where its landing ground is.
static func middle(ring: float, first: float, zone: int, count: int = COUNT) -> float:
	return fposmod(first + (zone + 0.5) * width(ring, count), ring)


## 0 inside a zone, rising to 1 on a border, over the last `blend` before it: for mixing
## two looks so that no wall shows.
static func border_share(ring: float, first: float, x: float, blend: float, count: int = COUNT) -> float:
	var w := width(ring, count)
	var into := fposmod(x - first, w)
	return clampf(1.0 - minf(into, w - into) / maxf(blend, 0.0001), 0.0, 1.0)


## How many zones east (positive) or west (negative) the shortest way from one zone to another is.
static func hops(from: int, to: int, count: int = COUNT) -> int:
	var d := posmod(to - from, count)
	return d if d * 2 <= count else d - count


static func look(zone: int) -> StringName:
	return LOOKS[posmod(zone, LOOKS.size())]


## A zone's name for the player: its look's.
static func title(zone: int) -> String:
	return NAMES[look(zone)]
