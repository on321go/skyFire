class_name WreckHold
## What the loot wreck's hold throws out when it opens (tech spec M4D section 7, step 13):
## the purple laser, which no longer lies in a cave of its own, and a handful of ship
## modules. A pure function of the seed. The hold opens when the wreck is dug out
## (Salvage's rule for any site) by a player whose laser is blue or better: the lock the
## purple laser's own tile had (PlacedFind.lock_tier 3), so the laser ladder is as agreed
## (tech spec M4 section 3: blue by about session three, purple with the first ship).

const OPENS_WITH := 3             # the laser tier that opens it (SuitStats.LASER_TIER: blue)
## The modules, by kind and colour: mostly blue, a green tank, and one purple of a kind the
## seed chooses. Six, with the laser seven things: a hold worth the walk.
const MODULES: Array[Array] = [[&"engine", Rarity.RARE], [&"engine", Rarity.RARE], [&"tank", Rarity.RARE], [&"tank", Rarity.UNCOMMON], [&"gyro", Rarity.RARE]]


## Everything in the hold, the laser first. Nothing is better than the planet's best colour.
static func contents(world_seed: int, max_rarity: int = Rarity.EPIC) -> Array[Item]:
	var out: Array[Item] = [Item.make(&"laser", mini(Rarity.EPIC, max_rarity))]
	for m in MODULES:
		out.append(Item.make(m[0], mini(int(m[1]), max_rarity)))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "wreck hold"])
	out.append(Item.make(Item.SHIP_TYPES[rng.randi() % Item.SHIP_TYPES.size()], mini(Rarity.EPIC, max_rarity)))
	return out


## A derelict's hold, in space (tech spec M6 section 9, step 12): ship modules only, five
## of them, blue and purple with now and then an orange, and one more that is purple at
## the least. Each derelict its own, by the seed and its number among space's placements.
## (Ship weapon upgrades are to be what a derelict is for: 6D. No laser: the ladder is the planets'.)
static func derelict(world_seed: int, index: int, max_rarity: int = Rarity.LEGENDARY) -> Array[Item]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "derelict hold", index])
	var out: Array[Item] = []
	for n in 5:
		var roll := rng.randi() % 100
		var rarity := Rarity.RARE if roll < 50 else (Rarity.EPIC if roll < 90 else Rarity.LEGENDARY)
		out.append(Item.make(Item.SHIP_TYPES[rng.randi() % Item.SHIP_TYPES.size()], mini(rarity, max_rarity)))
	out.append(Item.make(Item.SHIP_TYPES[rng.randi() % Item.SHIP_TYPES.size()], mini(Rarity.EPIC, max_rarity)))
	return out


## True if a laser of this tier opens the hold.
static func opens(laser_tier: int) -> bool:
	return laser_tier >= OPENS_WITH
