class_name Sites
## The buried sites (tech spec M4D section 7): what lies where beyond the crashed ship's
## own three sections. Four in every 250 tiles of the ring, twenty in today's world:
##   - eight inside the drones' reach of the base, **picked by hand** (Joey, 2026-11-21:
##     "I like your recommendation, lets do it"; the list: "yes to 1 and 2"), so that what
##     can be fetched on the first planet adds up to a ship that is not the Anvil: the
##     Anvil's two delta fins, two boosters, a three-wide hull, a spire nose, a
##     three-wide engine block and the pod. Four each side of the base, the pairs one
##     each side; which side is which is the seed's. None is in the starting area
##     (PICKED, below): that is the Anvil's.
##   - twelve further out, six each side: the loot wreck, 300 to 450 tiles out, and eleven
##     parts dealt from a shuffled bag of every kind there is, the picked kinds left out
##     of the first bag, so that no kind repeats before every kind has appeared.
## This is only the list: which kind, how far from the base (signed, tiles), how deep, and
## how it lies. Structures finds the ground for each. Pure: a function of the seed.
##
## **Everything here is part of the world.** A change to a distance, a depth, the bag or
## the order of the draws moves what is buried, changes WorldGen.fingerprint and resets
## every save.

const SPAN := 250                 # tiles: the stretch that holds PER_SPAN sites, and how far the drones reach (Tunables.drone_range_tiles)
const PER_SPAN := 4
## The picked sites: [kind, side (1: the seed's side A, -1: the other), tiles from the
## base's middle, tiles from the surface down to its top]. A negative depth: it stands
## upright with that many tiles of its top showing above the ground, as the nose does
## (Joey, 2026-11-21: "some can poke out but other can rest below ground").
## **The starting area is the Anvil's alone** (Joey, after playing with parts near the
## base, 2026-11-21: "keep the starting area dedicated to the anvil, and move other ship
## parts either far below or to the ends of the area outside the anvil part locations.
## That way we can guide the players to assembling the anvil first, getting the repair
## drones, and then ship part finding afterwords"): nothing here lies within ANVIL_ZONE
## tiles of the base unless it is ANVIL_DEEP tiles down or more. Six lie at the ends,
## past the engines and inside the drones' reach, three each side; two far below.
const ANVIL_ZONE := 165           # tiles either side of the base's middle: the nose, cargo and engines lie inside it (PlanetDef.wreck_dist, at most 150 + 8)
const ANVIL_DEEP := 55            # tiles down: below the deepest section
const END_FAR := 216              # an end site's middle is no further out than this: it and its width are inside the drones' reach of a dock beside the pad
const PICKED: Array[Array] = [
	[&"delta", 1, 172, 8], [&"delta", -1, 174, -3],
	[&"booster", 1, 190, -2], [&"booster", -1, 191, 14],
	[&"hull3", 1, 60, 68], [&"spire3", -1, 70, 74],
	[&"pod", 1, 206, 44], [&"engine3", -1, 207, 36]]
const PICKED_JITTER := 2          # tiles either way, by seed
const FAR_FIRST := 290            # the nearest of the sites beyond reach, each side
const FAR_STEP := 55              # and the gap to the next
const FAR_EACH_SIDE := 6
const FAR_JITTER := 15
const FAR_DEPTH := Vector2i(25, 100)
const WRECK_SLOTS: PackedInt32Array = [1, 2]      # which far places the loot wreck may take: 345 or 400 out, so 300 to 450 with its jitter and Structures' search
const WRECK_DEPTH := Vector2i(55, 75)


class Site extends RefCounted:
	var id: StringName            # "<kind>.<n>": its kind and its number in the list, so two of a kind are two things
	var kind: StringName          # what lies there: ShipSpecs.site_spec(kind)
	var dist: int                 # tiles from the base's middle to its own; negative: the other way round the ring
	var depth: int                # tiles from the surface down to its top; negative: that many tiles of it show
	var turns: int                # quarter turns clockwise, as Structures.Placement
	var flip: bool
	var picked: bool              # one of the eight inside the drones' reach


## Every site of a world, the picked ones first.
static func list(world_seed: int) -> Array[Site]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "sites"])
	var side_a := 1 if rng.randi() % 2 == 0 else -1
	var out: Array[Site] = []
	for entry in PICKED:
		var s := _site(out.size(), entry[0], side_a * int(entry[1]) * (int(entry[2]) + rng.randi_range(-PICKED_JITTER, PICKED_JITTER)), entry[3], rng)
		s.picked = true
		out.append(s)
	var bag: Array[StringName] = []
	var held: Array[StringName] = []                 # the picked kinds have appeared: they wait for the second bag
	for entry in PICKED:
		held.append(entry[0])
	var wreck_side := 1 if rng.randi() % 2 == 0 else -1
	var wreck_slot := WRECK_SLOTS[rng.randi() % WRECK_SLOTS.size()]
	for side: int in [1, -1]:
		for i in FAR_EACH_SIDE:
			var dist := side * (FAR_FIRST + FAR_STEP * i + rng.randi_range(-FAR_JITTER, FAR_JITTER))
			if side == wreck_side and i == wreck_slot:
				var w := _site(out.size(), &"wreck", dist, rng.randi_range(WRECK_DEPTH.x, WRECK_DEPTH.y), rng)
				w.turns = (w.turns % 2) * 2 + 1      # drawn standing on its tail, it lies on one side or the other
				out.append(w)
				continue
			if bag.is_empty():
				bag = _bag(held, rng)
				held = []
			out.append(_site(out.size(), bag.pop_back(), dist, rng.randi_range(FAR_DEPTH.x, FAR_DEPTH.y), rng))
	return out


## Every kind of part, shuffled; `without` are left out (of the first bag).
static func _bag(without: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for spec in ShipSpecs.part_kinds():
		if not without.has(spec["id"]):
			kinds.append(spec["id"])
	for i in range(kinds.size() - 1, 0, -1):         # Fisher-Yates on our own draws: Array.shuffle() uses the global generator
		var j := rng.randi_range(0, i)
		var t := kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	return kinds


static func _site(n: int, kind: StringName, dist: int, depth: int, rng: RandomNumberGenerator) -> Site:
	var s := Site.new()
	s.id = StringName("%s.%d" % [kind, n])
	s.kind = kind
	s.dist = dist
	s.depth = depth
	s.turns = rng.randi() % 4
	s.flip = rng.randi() % 2 == 1
	if depth < 0:
		s.turns = 0                                  # showing a tip: upright
	return s
