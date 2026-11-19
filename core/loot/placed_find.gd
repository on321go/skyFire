class_name PlacedFind extends Resource
## One find the world puts in a set place instead of rolling it (tech spec M4 section 3):
## the laser ladder. Placed by LootGen from the seed, so nothing is stored.

@export var type: StringName = &"laser"
@export var rarity: int = Rarity.UNCOMMON
## The laser tier its own tile needs (SuitStats.LASER_TIER: grey 1, green 2, blue 3 ...).
## Its own number, not Gate.PART_TIER: a placed laser must come out with the laser below it.
@export var lock_tier: int = 1
@export_group("Where")
@export var near: int = 8                 # tiles from the base, nearest and furthest
@export var far: int = 25
@export var shallow: int = 2              # tiles below the local surface
@export var deep: int = 6
@export var in_wall: bool = false         # must have open air beside it
@export var guarded: bool = false         # must have open cave close by for a Zapper to guard it from
## Which 250-tile stretch of the ring it belongs to; -1 measures from the base. Not read
## yet: milestone 5's biomes each add their own entries.
@export var span: int = -1
@export var salt: int = 11                # its own number, so adding a find never moves the others


func item() -> Item:
	return Item.make(type, rarity)
